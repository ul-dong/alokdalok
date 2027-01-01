// 눈 지킴이 (웹): 앞카메라 + MediaPipe 얼굴 랜드마크로 거리·고개 각도를 잰다.
// 영상은 이 기기 안에서만 처리하고 저장하거나 어디로도 보내지 않는다.
// 발열을 줄이려고 낮은 해상도(320x240)·낮은 프레임(초당 5~10)으로 받고,
// 카메라를 계속 돌리지 않는다: 앱이 창을 열 때(open) video.play(), 2~3장을 detect()로 보고
// 창을 닫을 때(pause) video.pause(). 창 주기(넉넉 10초, 기준 가까이 3초, 경고 중 1.5초)는 앱이 정한다.
// 렉 줄이기: 얼굴 인식은 Web Worker(eye_worker.js)에서 한다. 웹은 화면 그리기·터치 처리와
// 자바스크립트가 한 스레드라서, 메인 스레드에서 인식하면 그동안(처음 준비는 수백 ms) 터치가 늦게 먹힌다.
// 메인 스레드는 영상 한 장을 ImageBitmap으로 떠서 넘기기만 한다.
// 아이패드 멈춤 막기 (2027-01-02): 권한 묻기(askPermission)는 카메라를 여는 데까지만 하고, 인식기 준비
// (약 13MB 내려받기 + wasm 준비)는 일꾼에서 뒤에서 한다. 준비되기 전에는 창을 열지 않고 "준비 중"으로 답한다.
// 일꾼을 못 쓰거나 준비가 실패·시간 초과되면 메인 스레드로 넘기지 않고 눈 지킴이를 끈다 (이유는 진단 칸에).
(function () {
  // MediaPipe(구글, Apache 2.0) 파일을 앱과 같은 곳(mediapipe/)에 두고 쓴다 (외부 CDN에 기대지 않게)
  const CDN = new URL('mediapipe', document.baseURI).href;
  const MODEL = CDN + '/face_landmarker.task';
  let stream = null;
  let video = null;
  // 창이 열려 있는지 (열려 있을 때만 영상을 돌린다)
  let opened = false;
  // 켜고 끌 때마다 늘어난다: 카메라를 여는 사이에 꺼졌으면 연 카메라를 바로 닫는다
  let gen = 0;

  // ---------- 일꾼 (Web Worker) ----------
  let worker = null; // null: 아직, false: 못 씀 (눈 지킴이를 끈다)
  let workerReady = null;
  let workerOk = false; // 인식기 준비가 끝났는지
  let workerFail = ''; // 못 쓰는 이유 (진단 칸)
  // 인식기 준비(내려받기 + wasm 준비)를 이만큼만 기다린다
  const INIT_TIMEOUT_MS = 60000;
  // 영상 재생(video.play)을 이만큼만 기다린다
  const PLAY_TIMEOUT_MS = 4000;
  let seq = 0;
  const waiting = new Map();

  function call(msg, transfer) {
    return new Promise((resolve, reject) => {
      const id = ++seq;
      waiting.set(id, { resolve, reject });
      msg.id = id;
      worker.postMessage(msg, transfer || []);
    });
  }

  // 일꾼을 못 쓴다: 메인 스레드로 넘기지 않는다 (아이패드 웹에서 화면이 멈췄다)
  function failWorker(reason) {
    if (worker) {
      try {
        worker.terminate();
      } catch (e) {}
    }
    worker = false;
    workerOk = false;
    workerFail = reason;
    stats.where = '못 씀: ' + reason;
    for (const w of waiting.values()) w.reject(new Error('worker'));
    waiting.clear();
  }

  // 일꾼을 띄우고 인식기 준비를 시작한다 (기다리지 않아도 된다: 준비되면 workerOk)
  function startWorker() {
    if (worker !== null) return workerReady;
    if (typeof Worker === 'undefined' || typeof createImageBitmap === 'undefined') {
      failWorker('이 브라우저는 일꾼(Web Worker)을 못 써요');
      return null;
    }
    try {
      // 보통(classic) 일꾼: MediaPipe가 안에서 importScripts를 쓰므로 module 일꾼으로는 안 된다
      worker = new Worker(new URL('eye_worker.js', document.baseURI).href);
    } catch (e) {
      failWorker('일꾼을 띄우지 못함');
      return null;
    }
    stats.where = '준비 중';
    worker.onmessage = (ev) => {
      const m = ev.data || {};
      const w = waiting.get(m.id);
      if (!w) return;
      waiting.delete(m.id);
      m.ok ? w.resolve(m) : w.reject(new Error(m.error));
    };
    worker.onerror = () => failWorker('일꾼 오류');
    const t0 = performance.now();
    const timer = setTimeout(() => {
      if (!workerOk) failWorker('얼굴 인식 준비 시간 초과');
    }, INIT_TIMEOUT_MS);
    workerReady = call({ type: 'init', base: CDN }).then(
      () => {
        clearTimeout(timer);
        if (!worker) return;
        workerOk = true;
        stats.where = '일꾼';
        stats.initMs = performance.now() - t0;
      },
      (e) => {
        clearTimeout(timer);
        if (worker) failWorker('얼굴 인식 준비 실패 (' + String((e && e.message) || e) + ')');
      },
    );
    return workerReady;
  }

  // 진단 칸에 보이는 숫자: 인식 한 번에 걸린 시간(ms), 메인 스레드를 막은 시간(ms), 어디서 인식하는지
  const stats = { where: '', lastMs: -1, maxMs: 0, mainMs: -1, initMs: -1, count: 0 };

  function note(ms, mainMs) {
    stats.lastMs = ms;
    stats.mainMs = mainMs;
    stats.count++;
    if (ms > stats.maxMs) stats.maxMs = ms;
  }

  function deg(r) {
    return (r * 180) / Math.PI;
  }

  // 홍채 4점([x, y] 0~1)과 고개 각도 행렬(4x4, 열 우선) → 크기·각도
  function measurePts(pts, mat, w, h) {
    if (!pts) return null;
    const d = (a, b) => Math.hypot((a[0] - b[0]) * w, (a[1] - b[1]) * h);
    // 홍채 지름 (양쪽 평균): 사람마다 거의 같아서(약 11.7mm) 거리 재기에 좋다
    const iris = (d(pts[0], pts[1]) + d(pts[2], pts[3])) / 2;
    let yaw = 0, pitch = 0, roll = 0;
    if (mat) {
      const R = (r, c) => mat[c * 4 + r];
      pitch = deg(Math.atan2(R(2, 1), R(2, 2)));
      yaw = deg(Math.atan2(-R(2, 0), Math.hypot(R(2, 1), R(2, 2))));
      roll = deg(Math.atan2(R(1, 0), R(0, 0)));
    }
    return { size: iris / w, yaw, pitch, roll };
  }

  // 카메라 트랙이 끝났는지 (다른 앱이 카메라를 가져감, 브라우저가 뒤에서 끊음 등)
  function ended() {
    return !stream || stream.getVideoTracks().every((t) => t.readyState !== 'live');
  }

  function release() {
    if (stream) stream.getTracks().forEach((t) => t.stop());
    stream = null;
    if (video) {
      video.pause();
      video.srcObject = null;
    }
    video = null;
  }

  function fatal(message) {
    const e = new Error(message);
    e.fatal = true;
    return e;
  }

  // 카메라 스트림을 연다 (살려 둔 것이 있으면 그대로). 그 사이에 꺼졌으면(stale) false.
  async function openStream(stale) {
    // 살려 둔 스트림이 끊겼으면 놓고 새로 연다 (멈춘 영상만 계속 보게 되지 않게)
    if (stream && ended()) release();
    if (stream) return true;
    const s = await getCamera();
    if (stale()) {
      s.getTracks().forEach((t) => t.stop());
      return false;
    }
    stream = s;
    video = document.createElement('video');
    video.setAttribute('playsinline', '');
    video.muted = true;
    video.srcObject = stream;
    return true;
  }

  // getUserMedia: 권한 거부·앞카메라 없음은 fatal 오류로
  async function getCamera() {
    if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
      throw fatal('이 브라우저는 카메라를 쓸 수 없어요');
    }
    try {
      return await navigator.mediaDevices.getUserMedia({
        video: {
          facingMode: 'user',
          width: { ideal: 320 },
          height: { ideal: 240 },
          frameRate: { ideal: 5, max: 10 },
        },
        audio: false,
      });
    } catch (e) {
      const n = e && e.name;
      if (n === 'NotAllowedError' || n === 'SecurityError') {
        throw fatal('카메라 사용을 허용해 주세요');
      }
      if (n === 'NotFoundError' || n === 'OverconstrainedError') {
        throw fatal('앞카메라가 없어요');
      }
      throw e; // NotReadableError(다른 앱이 쓰는 중) 등: 다음 창에서 다시
    }
  }

  // 일꾼을 아예 못 쓰면: 눈 지킴이를 끈다 (메인 스레드에서 인식하지 않는다)
  function workerUnusable() {
    return fatal('이 브라우저에서는 눈 지킴이를 쓸 수 없어요 (' + workerFail + ')');
  }

  // promise를 ms만큼만 기다린다
  function within(promise, ms, message) {
    let timer;
    const late = new Promise((_, reject) => {
      timer = setTimeout(() => reject(new Error(message)), ms);
    });
    return Promise.race([promise, late]).finally(() => clearTimeout(timer));
  }

  // 오류 → 앱에 넘길 답 ('!'로 시작하면 카메라를 아예 쓸 수 없음 (눈 지킴이를 멈춤), 아니면 다음 창에서 다시)
  function answer(e) {
    if (e && e.fatal) return '!' + e.message;
    return String((e && e.message) || e);
  }

  window.alokEyeGuard = {
    // 카메라 권한만 묻는다: getUserMedia가 답하면 연 카메라를 바로 놓고 끝 (부모님 카메라 안내).
    // 얼굴 인식 준비는 일꾼에서 뒤에서 시작만 하고 기다리지 않는다.
    askPermission: async function () {
      const my = gen;
      try {
        startWorker();
        const s = await getCamera();
        s.getTracks().forEach((t) => t.stop());
        if (my !== gen) return null;
        if (worker === false) throw workerUnusable();
        return null;
      } catch (e) {
        return answer(e);
      }
    },
    // 창을 연다: 처음이면 카메라를 켜고, 아니면 멈춰 둔 영상을 다시 돌린다.
    // 인식기가 아직 준비 중이면 카메라를 켜지 않고 "준비 중"으로 답한다 (앱이 잠시 뒤 다시 연다).
    // 잘 열리면 null, 실패하면 사람이 읽을 수 있는 메시지(문자열)로 resolve 한다.
    open: async function () {
      const my = gen;
      const stale = () => my !== gen;
      try {
        startWorker();
        if (worker === false) throw workerUnusable();
        if (!workerOk) return '얼굴 인식 준비 중';
        opened = true;
        if (!(await openStream(stale))) return null;
        await within(video.play(), PLAY_TIMEOUT_MS, '영상 재생 시간 초과');
        if (stale()) return null;
        return null;
      } catch (e) {
        if (stale()) return null;
        opened = false;
        release();
        return answer(e);
      }
    },
    // 지금 프레임 한 장을 본다 (Promise): [size, yaw, pitch, roll] / 얼굴 없음 [] / 아직 볼 수 없음 null
    detect: async function () {
      if (!opened || !video || video.readyState < 2) return null;
      const w = video.videoWidth, h = video.videoHeight;
      try {
        if (!workerOk) return null;
        const t0 = performance.now();
        const bmp = await createImageBitmap(video);
        const main = performance.now() - t0;
        if (!workerOk) {
          bmp.close();
          return null;
        }
        const r = await call({ type: 'detect', bitmap: bmp, ts: performance.now() }, [bmp]);
        note(r.ms, main);
        const m = measurePts(r.pts, r.mat, w, h);
        return m ? [m.size, m.yaw, m.pitch, m.roll] : [];
      } catch (e) {
        return null;
      }
    },
    // 진단 칸: [어디서, 마지막 인식 ms, 1회 최대 ms, 메인 스레드를 막은 ms, 준비 ms, 횟수]
    stats: function () {
      return [stats.where, stats.lastMs, stats.maxMs, stats.mainMs, stats.initMs, stats.count];
    },
    // 창을 닫는다: 영상을 멈춰 둔다 (카메라 스트림은 살려 두어 다음 창이 빨리 열린다)
    pause: function () {
      opened = false;
      if (video) video.pause();
    },
    // 카메라를 완전히 끈다 (놀이 화면을 벗어남, 또는 창마다 끄는 방식)
    stop: function () {
      gen++;
      opened = false;
      release();
    },
  };

  // 다른 탭으로 가면 카메라를 잠시 쉬게 한다 (배터리·발열). 돌아와도 창이 열려 있을 때만 다시 돌린다.
  document.addEventListener('visibilitychange', () => {
    if (document.hidden && video) video.pause();
    else if (!document.hidden && video && opened) video.play().catch(() => {});
  });
})();
