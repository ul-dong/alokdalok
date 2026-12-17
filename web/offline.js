// 알록달록 꼬마 놀이터 - 오프라인 서비스 워커(offline_sw.js) 등록과 상태 알림 (화면 쪽)
//
// - 등록은 Flutter 첫 화면이 그려진 뒤에 한다 (flutter-first-frame). 첫 로딩(main.dart.js·CanvasKit)과
//   서비스 워커 설치가 같은 순간에 네트워크를 다투지 않게 하기 위해서다. 첫 화면 소식이 없으면 load 뒤 20초에 한다.
// - 등록이 실패하면(브라우저 사정, 네트워크 오류) 2·4·8초 쉬었다가 세 번까지 다시 해 본다. 끝내 안 되면
//   앱은 그대로 놀 수 있고, 부모님 설정에 "오프라인 사용 준비: 사용 불가"로만 보인다.
// - 앱(Dart, lib/services/web_offline_web.dart)은 window.alokOffline 으로 상태를 묻는다.
//   녹음 조각은 앱이 하나의 줄(lib/services/prefetch_queue.dart)로 받고, 서비스 워커는 지나가는 파일을
//   캐시에 담기만 한다. 그래서 같은 파일을 두 번 받지 않는다.
(function () {
  'use strict';
  var sw = navigator.serviceWorker;
  // unsupported: 브라우저가 서비스 워커를 못 씀, waiting: 첫 화면을 기다리는 중, registering, registered, failed
  var phase = sw ? 'waiting' : 'unsupported';
  var registration = null;
  var settledResolve;
  var settled = new Promise(function (r) { settledResolve = r; });

  function settle() {
    settledResolve(!!(sw && sw.controller));
  }

  function sleep(ms) {
    return new Promise(function (r) { setTimeout(r, ms); });
  }

  async function register() {
    if (phase !== 'waiting') return;
    phase = 'registering';
    // <base href="/alokdalok/"> 기준으로 주소를 분명히 만든다 (GitHub Pages 하위 경로)
    var script = new URL('offline_sw.js', document.baseURI).href;
    var scope = new URL('./', document.baseURI).href;
    for (var attempt = 0; attempt < 4; attempt++) {
      try {
        var reg = await sw.register(script, { scope: scope, updateViaCache: 'none' });
        if (!reg) throw new Error('등록 결과가 비어 있음');
        registration = reg;
        phase = 'registered';
        break;
      } catch (e) {
        console.warn('알록달록: 오프라인 준비 실패 (' + (attempt + 1) + '번째)', e);
        if (attempt < 3) await sleep(2000 * Math.pow(2, attempt));
      }
    }
    if (!registration) {
      phase = 'failed';
      return settle();
    }
    try {
      watch(registration);
    } catch (e) {
      settle();
    }
  }

  // 처음 깔릴 때: 워커가 설치를 마치고 화면을 맡으면(controllerchange) 앱이 나머지 녹음을 받기 시작한다.
  // 설치가 실패하면(redundant) 앱은 서비스 워커 없이 받는다.
  function watch(reg) {
    if (sw.controller) return settle();
    sw.addEventListener('controllerchange', settle);
    var w = reg.installing || reg.waiting;
    if (w) {
      w.addEventListener('statechange', function () {
        if (w.state === 'redundant') settle();
      });
    } else if (reg.active) {
      // 활성 워커는 있는데 이 화면을 맡지 않은 경우(강력 새로고침 등): 다음에 열 때부터 맡는다
      settle();
    }
  }

  if (sw) {
    if (sw.controller) settle(); // 이미 오프라인으로 열린 화면은 바로 받기 시작해도 된다
    window.addEventListener('flutter-first-frame', register, { once: true });
    window.addEventListener('load', function () { setTimeout(register, 20000); }, { once: true });
  } else {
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
    /// 이 화면이 서비스 워커를 거치는지 (그렇다면 받은 파일은 워커 캐시에 담긴다)
    controlled: function () { return !!(sw && sw.controller); },
    /// 워커가 이 화면을 맡거나, 못 맡는 것이 정해지면 끝난다 (true = 맡음)
    settled: function () { return settled; },
    /// { state: 'ready' | 'loading' | 'unavailable', done, total, controlled, missing: [주소] | null }
    status: async function (locale) {
      var controlled = !!(sw && sw.controller);
      var base = { state: 'unavailable', done: 0, total: 0, controlled: controlled, missing: null };
      if (!sw || phase === 'unsupported' || phase === 'failed') return base;
      var reg = registration;
      if (!reg) {
        try { reg = await sw.getRegistration(new URL('./', document.baseURI).href); } catch (e) { reg = null; }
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
      // "빠진 파일"은 지금 이 화면을 맡은 워커(의 캐시)에게서만 받는다
      if (controlled && reg.active && sw.controller.scriptURL === reg.active.scriptURL) {
        var a = worker === reg.active ? r : await ask(reg.active, locale);
        base.missing = a && a.ready ? a.missing : null;
      }
      return base;
    },
  };
})();
