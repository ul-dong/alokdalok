// 알록달록 꼬마 놀이터 - 오프라인 서비스 워커(offline_sw.js) 등록과 상태 알림 (화면 쪽)
//
// - 등록은 Flutter 첫 화면이 그려지고(flutter-first-frame) 페이지 load 도 끝난 뒤에 한다. 첫 로딩
//   (main.dart.js·CanvasKit)과 서비스 워커 설치가 같은 순간에 네트워크를 다투지 않게 하기 위해서다.
//   첫 화면 소식이 끝내 없으면 load 뒤 20초에 한다. 등록은 한 페이지에서 한 번만 시작한다(registerOnce).
// - 이미 이 워커가 화면을 맡고 있으면 register() 를 다시 부르지 않는다. 업데이트 확인은 브라우저가
//   화면을 열 때마다 스스로 한다. 그래서 비행기 모드로 다시 열어도 "등록 실패"가 되지 않는다.
// - 등록이 실패하면(브라우저가 서비스 워커를 막음, 네트워크 오류) 같은 세션(탭)에서 모두 [MAX_TRIES]번까지만
//   해 본다 (sessionStorage 에 센다). 페이지를 열 때마다 끝없이 다시 하지 않는다. 끝내 안 되면 앱은 그대로 놀 수
//   있고, 부모님 설정에 "이 브라우저에서는 인터넷이 연결돼 있을 때만 놀 수 있어요."로 보인다.
// - Flutter 기본 워커(flutter_service_worker.js)는 쓰지 않는다 (빌드에서 --pwa-strategy=none).
//   예전 배포가 남긴 그 등록이 있으면 조용히 지운다.
// - 개발자 모드(?debug=1): 마지막 실패(단계·오류 메시지)를 콘솔에 남기고 부모님 설정 오프라인 줄에 보여 준다.
// - 앱(Dart, lib/services/web_offline_web.dart)은 window.alokOffline 으로 상태를 묻는다.
//   녹음 조각은 앱이 하나의 줄(lib/services/prefetch_queue.dart)로 받고, 서비스 워커는 지나가는 파일을
//   캐시에 담기만 한다. 그래서 같은 파일을 두 번 받지 않는다. 녹음이 아닌 나머지(MediaPipe 등)는 워커가
//   화면을 맡은 뒤 화면이 부탁하면('fill') 조금씩 받는다.
(function () {
  'use strict';
  var sw = navigator.serviceWorker;
  var MAX_TRIES = 2;
  var TRIES_KEY = 'alokOffline.tries';
  var ERROR_KEY = 'alokOffline.error';
  var debug = /[?&]debug=1(?:&|#|$)/.test(location.search);

  // unsupported: 브라우저가 서비스 워커를 못 씀, waiting: 첫 화면을 기다리는 중, registering, registered, failed
  var phase = sw ? 'waiting' : 'unsupported';
  var registration = null;
  var settledResolve;
  var settled = new Promise(function (r) { settledResolve = r; });

  function store(key, value) {
    try {
      if (value === null) sessionStorage.removeItem(key);
      else sessionStorage.setItem(key, String(value));
    } catch (e) { /* 사생활 보호 모드 등: 못 적어도 이 페이지 안에서는 MAX_TRIES 를 지킨다 */ }
  }

  function load(key) {
    try { return sessionStorage.getItem(key); } catch (e) { return null; }
  }

  // 이 세션에서 실패한 등록 시도 수 (성공하면 지운다)
  var tries = parseInt(load(TRIES_KEY) || '0', 10) || 0;
  var lastError = load(ERROR_KEY);

  function fail(where, e) {
    var what = e ? (e.name ? e.name + ': ' : '') + (e.message || String(e)) : '알 수 없음';
    lastError = where + ': ' + what;
    store(ERROR_KEY, lastError);
    if (debug) console.warn('알록달록[debug]: 오프라인 준비 실패 ' + lastError, e);
    return lastError;
  }

  function settle() {
    settledResolve(!!(sw && sw.controller));
  }

  function sleep(ms) {
    return new Promise(function (r) { setTimeout(r, ms); });
  }

  // <base href="/alokdalok/"> 기준으로 주소를 분명히 만든다 (GitHub Pages 하위 경로)
  var SCRIPT = new URL('offline_sw.js', document.baseURI).href;
  var SCOPE = new URL('./', document.baseURI).href;

  function ours(worker) {
    return !!worker && worker.scriptURL.split('?')[0] === SCRIPT;
  }

  // 예전 배포의 Flutter 기본 워커 등록을 지운다 (같은 scope 면 우리 등록이 덮어쓰지만, 다른 scope 에 남은 것까지)
  async function dropFlutterWorkers() {
    if (!sw.getRegistrations) return;
    try {
      var regs = await sw.getRegistrations();
      for (var i = 0; i < regs.length; i++) {
        var r = regs[i];
        var w = r.active || r.waiting || r.installing;
        if (w && /\/flutter_service_worker\.js(\?|$)/.test(w.scriptURL)) {
          await r.unregister();
          if (debug) console.info('알록달록[debug]: 예전 flutter_service_worker 등록을 지움', r.scope);
        }
      }
    } catch (e) { /* 못 지워도 우리 등록과는 상관없다 */ }
  }

  var started = false;
  async function registerOnce() {
    if (started) return;
    started = true;
    phase = 'registering';
    await dropFlutterWorkers();

    // 이미 이 워커가 화면을 맡고 있다: register() 없이 그 등록을 쓴다 (비행기 모드로 연 화면 포함)
    if (ours(sw.controller)) {
      try { registration = (await sw.getRegistration(SCOPE)) || null; } catch (e) { registration = null; }
      if (registration) return done();
    }

    while (!registration && tries < MAX_TRIES) {
      tries++;
      store(TRIES_KEY, tries);
      try {
        var reg = await sw.register(SCRIPT, { scope: SCOPE, updateViaCache: 'none' });
        if (!reg) throw new Error('등록 결과가 비어 있음');
        registration = reg;
      } catch (e) {
        var msg = fail('register ' + tries + '/' + MAX_TRIES, e);
        console.warn('알록달록: 오프라인 준비 실패 (' + tries + '/' + MAX_TRIES + '번째) ' + msg);
        // 스크립트를 못 받았을 뿐 예전에 깔린 워커가 있으면 그것을 쓴다
        try {
          var old = await sw.getRegistration(SCOPE);
          if (old && ours(old.active)) registration = old;
        } catch (e2) { /* 없음 */ }
        if (!registration && tries < MAX_TRIES) await sleep(3000);
      }
    }
    if (!registration) {
      phase = 'failed';
      if (debug) console.info('알록달록[debug]: 이 세션에서는 등록을 더 시도하지 않음 (' + MAX_TRIES + '번 실패)');
      return settle();
    }
    done();
  }

  function done() {
    phase = 'registered';
    tries = 0;
    store(TRIES_KEY, null);
    try {
      watch(registration);
    } catch (e) {
      fail('watch', e);
      settle();
    }
  }

  // 처음 깔릴 때: 워커가 설치를 마치고 화면을 맡으면(controllerchange) 앱이 나머지 녹음을 받기 시작한다.
  // 설치가 실패하면(redundant) 앱은 서비스 워커 없이 받는다.
  function watch(reg) {
    if (sw.controller) {
      fill();
      return settle();
    }
    sw.addEventListener('controllerchange', function () {
      fill();
      settle();
    });
    var w = reg.installing || reg.waiting;
    if (w) {
      w.addEventListener('statechange', function () {
        if (w.state === 'redundant') {
          fail('install', new Error('워커 설치가 끝나지 못함 (redundant)'));
          settle();
        }
      });
    } else if (reg.active) {
      // 활성 워커는 있는데 이 화면을 맡지 않은 경우(강력 새로고침 등): 다음에 열 때부터 맡는다
      settle();
    }
  }

  // 녹음이 아닌 남은 파일을 워커가 천천히 받게 부탁한다 (워커는 한 번에 하나의 채우기만 한다)
  function fill() {
    try {
      if (sw.controller) sw.controller.postMessage({ type: 'fill' });
    } catch (e) { /* 다음에 열 때 다시 */ }
  }

  if (sw) {
    if (sw.controller) settle(); // 이미 오프라인으로 열린 화면은 바로 받기 시작해도 된다
    // 워커가 설치·채우기 중 실패를 알려 주면 남긴다 (개발자 모드에서 보인다)
    sw.addEventListener('message', function (e) {
      var d = e.data || {};
      if (d.type === 'offline-error') fail('worker ' + (d.phase || ''), new Error(d.message));
    });

    if (tries >= MAX_TRIES && !ours(sw.controller)) {
      // 이 세션에서 이미 두 번 실패했다: 다시 시도하지 않는다 (탭을 새로 열면 다시 해 본다)
      phase = 'failed';
      if (debug) console.info('알록달록[debug]: 이 세션에서 등록 ' + MAX_TRIES + '번 실패, 다시 하지 않음. 마지막 오류: ' + lastError);
      settle();
    } else {
      var frame = false;
      var loaded = document.readyState === 'complete';
      var go = function () { if (frame && loaded) registerOnce(); };
      window.addEventListener('flutter-first-frame', function () { frame = true; go(); }, { once: true });
      var onLoad = function () {
        loaded = true;
        go();
        setTimeout(registerOnce, 20000); // 첫 화면 소식이 끝내 없을 때
      };
      if (loaded) onLoad();
      else window.addEventListener('load', onLoad, { once: true });
    }
  } else {
    lastError = 'unsupported: navigator.serviceWorker 없음 (https 가 아니거나 브라우저가 막음)';
    settle();
  }

  // 워커에게 "이 언어로 오프라인 준비가 얼마나 됐는지" 묻는다
  function ask(worker, locale) {
    return new Promise(function (resolve) {
      var channel = new MessageChannel();
      var timer = setTimeout(function () { resolve(null); }, 4000);
      channel.port1.onmessage = function (e) {
        clearTimeout(timer);
        resolve(e.data);
      };
      worker.postMessage({ type: 'status', locale: locale }, [channel.port2]);
    });
  }

  window.alokOffline = {
    /// 개발자 모드(?debug=1)인지
    debug: debug,
    /// 마지막 실패 "단계: 오류" (없으면 null)
    lastError: function () { return lastError; },
    /// 지금 단계 (unsupported | waiting | registering | registered | failed)
    phase: function () { return phase; },
    /// 이 세션에서 실패한 등록 시도 수
    tries: function () { return tries; },
    /// 이 화면이 서비스 워커를 거치는지 (그렇다면 받은 파일은 워커 캐시에 담긴다)
    controlled: function () { return !!(sw && sw.controller); },
    /// 워커가 이 화면을 맡거나, 못 맡는 것이 정해지면 끝난다 (true = 맡음)
    settled: function () { return settled; },
    /// { state: 'ready' | 'loading' | 'unavailable', done, total, controlled, missing: [주소] | null,
    ///   error: 개발자 모드에서만 "단계: 오류" }
    status: async function (locale) {
      var controlled = !!(sw && sw.controller);
      var base = {
        state: 'unavailable', done: 0, total: 0, controlled: controlled, missing: null,
        error: debug ? '[' + phase + '] ' + (lastError || '오류 없음') : null,
      };
      if (!sw || phase === 'unsupported' || phase === 'failed') return base;
      var reg = registration;
      if (!reg) {
        try { reg = await sw.getRegistration(SCOPE); } catch (e) { reg = null; }
      }
      var worker = reg && (reg.installing || reg.waiting || reg.active);
      if (!worker) {
        base.state = 'loading';
        return base;
      }
      var r = await ask(worker, locale);
      if (!r || !r.ready) {
        // 빌드 번호가 없는 개발용 워커(flutter run)거나 대답이 없음
        base.state = r && !r.ready ? 'unavailable' : 'loading';
        return base;
      }
      base.done = r.done;
      base.total = r.total;
      base.state = worker === reg.active && r.done >= r.total ? 'ready' : 'loading';
      if (base.state === 'loading' && controlled) fill();
      // "빠진 파일"은 지금 이 화면을 맡은 워커(의 캐시)에게서만 받는다
      if (controlled && reg.active && sw.controller.scriptURL === reg.active.scriptURL) {
        var a = worker === reg.active ? r : await ask(reg.active, locale);
        base.missing = a && a.ready ? a.missing : null;
      }
      return base;
    },
  };
})();
