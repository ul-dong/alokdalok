'use strict';
// 알록달록: Flutter 기본 서비스 워커는 쓰지 않는다 (오프라인은 offline_sw.js). 남은 등록을 스스로 지운다.
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => {
  event.waitUntil(self.registration.unregister().catch(() => {}));
});
