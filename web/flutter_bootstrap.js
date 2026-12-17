{{flutter_js}}
{{flutter_build_config}}

// 오프라인: Flutter 기본 서비스 워커(flutter_service_worker.js)는 이제 스스로 등록을 지우는 빈 껍데기라서,
// 직접 만든 offline_sw.js 를 쓴다. 등록은 web/offline.js 가 첫 화면이 그려진 뒤에 한다.

// 앱은 화면 전체를 덮는 #app-host 에 띄운다 (안전 영역은 앱이 #safe-area-probe 에서 읽는다, web/index.html 참고).
// body 대신 hostElement 를 쓰면 Flutter가 viewport 메타(viewport-fit=cover)를 바꿔 쓰지도 않는다.
_flutter.loader.load({
  onEntrypointLoaded: async function (engineInitializer) {
    const appRunner = await engineInitializer.initializeEngine({
      hostElement: document.getElementById('app-host'),
    });
    await appRunner.runApp();
  },
});
