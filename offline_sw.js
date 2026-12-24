// 알록달록 꼬마 놀이터 - 오프라인 서비스 워커
// - 워커마다 자기 빌드 번호(BUILD)를 알고, 자기 캐시(alokdalok-<번호>)만 쓴다. 다른 버전과 섞이지 않는다.
// - 설치(install)는 작게: 앱이 뜨는 데 꼭 필요한 뼈대(SHELL: index.html·main.dart.js·CanvasKit·글꼴 등)만
//   네트워크에서 받는다. 기기에 이미 있는 파일은 내용(SHA-256)이 같으면 새 캐시로 옮겨 담고, 바뀐 것만 받는다.
//   설치는 절대 예외를 던지지 않는다: 파일 하나가 끝내 실패해도 건너뛰고(화면에 'offline-error'로 알림),
//   빠진 것은 워커가 켜진 뒤 채우기(fill)가 다시 받는다. 목록을 못 받거나 다른 빌드 것이어도 마찬가지.
//   한 번에 [PARALLEL]개씩만 받고, 서버가 바쁘다(5xx·429)거나 네트워크가 끊기면 1·2·4초 쉬었다가 세 번까지 다시 받는다.
// - 뼈대가 아닌 나머지(MediaPipe 눈 지킴이 모델, 효과음 등)는 워커가 켜진 뒤 화면이 부탁하면('fill',
//   web/offline.js) [PARALLEL]개씩 천천히 받는다. 한 번에 하나의 채우기만 돈다. 끊기면 다음에 열 때 이어서.
// - 녹음 음성(assets/assets/voice/<언어>/, 2,500개쯤)은 설치 때 받지 않는다. 앱이 줄을 세워 받으면
//   (lib/services/prefetch_queue.dart, 지금 놀이·지금 언어 먼저) 워커는 지나가는 파일을 확인(SHA-256)해 캐시에 담는다.
//   예전 버전 캐시에 같은 내용이 있으면 설치 때 옮겨 담는다(네트워크 없이). 그래서 같은 파일을 두 번 받지 않는다.
// - 화면이 묻는 오프라인 준비 상태(message 'status')에 답한다 (web/offline.js, 부모님 설정 화면).
// - 새 버전은 다 받은 뒤 다음에 여는 화면(새로고침 포함)부터 쓴다. 그때 이미 열려 있던 화면은 닫힐 때까지
//   예전 캐시로 계속 돌려준다(pins). 화면을 새로고침시키지 않는다.
'use strict';

// tool/web_offline_list.py 가 빌드 번호로 바꿔 넣는다. 그대로면(flutter run 등) 아무것도 담거나 가로채지 않는다.
const BUILD = 'c65da6eb5817';
const READY = !BUILD.startsWith('__');

const PREFIX = 'alokdalok-';
const CACHE = PREFIX + BUILD;
const LIST = 'offline_files.json';
const INDEX = new URL('index.html', self.registration.scope).href;
const PINS = new URL('offline_pins', self.registration.scope).href;
const LIST_KEY = new URL('offline_list', self.registration.scope).href;
// 앱의 받기 줄(최대 4개)과 합쳐 6개를 넘지 않게
const PARALLEL = 2;
const RETRIES = 3;
const VOICE = 'assets/assets/voice/';
const VOICE_LOCALE = /^assets\/assets\/voice\/([a-z]+)\//;

// 녹음 음성이 언어별 폴더(assets/voice/ko/, en/)로 옮겨졌다. 새 버전이 깔리는 동안 아직 떠 있는
// 예전 앱은 옛 자리(assets/assets/voice/v0001.mp3, manifest.json)를 찾으므로 한국어 폴더로 돌려준다.
const LEGACY_VOICE = /\/assets\/assets\/voice\/(v\d+\.mp3|manifest\.json)$/;

function legacyVoice(url) {
  const m = url.pathname.match(LEGACY_VOICE);
  if (!m) return null;
  return new URL(url.pathname.replace(LEGACY_VOICE, '/assets/assets/voice/ko/' + m[1]), url.origin);
}

// crypto.subtle 이 없는 브라우저(https 가 아닌 주소 등)에서는 내용 확인을 건너뛴다 (null = 모름)
const CAN_HASH = !!(self.crypto && self.crypto.subtle && self.crypto.subtle.digest);

async function sha256(res) {
  if (!CAN_HASH) return null;
  const sum = await crypto.subtle.digest('SHA-256', await res.arrayBuffer());
  return Array.from(new Uint8Array(sum), (b) => b.toString(16).padStart(2, '0')).join('');
}

// 같은 주소의 파일이 캐시에 있고 내용까지 같은지
async function holds(cache, url, hash) {
  try {
    const hit = await cache.match(url, { ignoreVary: true });
    if (!hit) return false;
    const sum = await sha256(hit);
    return sum === null || sum === hash;
  } catch (e) {
    return false;
  }
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// 서버가 바쁘거나(5xx·429) 네트워크가 끊긴 것은 1·2·4초 쉬었다가 다시 받는다. 내용이 목록과 다르면
// 브라우저에 남은 사본을 믿지 않고(reload) 한 번 더 받는다. 404 같은 것은 바로 실패.
async function download(cache, url, hash) {
  let error;
  let mode = 'no-cache';
  for (let attempt = 0; attempt <= RETRIES; attempt++) {
    if (attempt > 0) await sleep(1000 * (1 << (attempt - 1)));
    let res;
    try {
      res = await fetch(url, { cache: mode });
    } catch (e) {
      error = e; // 네트워크 오류: 다시
      continue;
    }
    if (!res.ok) {
      error = new Error('HTTP ' + res.status);
      if (res.status >= 500 || res.status === 429) continue;
      break;
    }
    const copy = res.clone();
    const sum = await sha256(res);
    if (sum !== null && sum !== hash) {
      error = new Error('내용이 목록과 다름 (배포 중?)');
      if (mode === 'reload') break;
      mode = 'reload';
      continue;
    }
    await cache.put(url, copy);
    return;
  }
  throw new Error(url + ': ' + error);
}

// 이 버전의 파일 목록 (설치 때 캐시에 적어 둔다): 주소 → SHA-256
let listLoaded = null;

function fileList() {
  return listLoaded || (listLoaded = (async () => {
    const hit = await (await caches.open(CACHE)).match(LIST_KEY);
    if (!hit) {
      listLoaded = null;
      return null;
    }
    const list = await hit.json();
    return new Map(list.files.map((f, i) => [new URL(f, self.registration.scope).href, list.sha256[i]]));
  })());
}

async function fetchList() {
  let error;
  for (let attempt = 0; attempt <= RETRIES; attempt++) {
    if (attempt > 0) await sleep(1000 * (1 << (attempt - 1)));
    try {
      const res = await fetch(LIST, { cache: 'no-store' });
      if (res.ok) return await res.json();
      error = new Error('HTTP ' + res.status);
    } catch (e) {
      error = e;
    }
  }
  throw error;
}

// 앱이 뜨는 데 꼭 필요한 뼈대인지. 녹음·MediaPipe(눈 지킴이, 23MB)·효과음·라이선스 글은 켜진 뒤에 받는다.
const LATER = /^(assets\/assets\/voice\/|assets\/assets\/audio\/|mediapipe\/|assets\/NOTICES$|privacy\.html$|eye_worker\.js$)/;
const isShell = (f) => !LATER.test(f);

// 열린 화면들에 실패를 알린다 (개발자 모드 ?debug=1 에서 보인다). 알리기도 실패하면 그만.
async function report(phase, error) {
  try {
    const message = String((error && error.message) || error);
    for (const c of await self.clients.matchAll({ type: 'window', includeUncontrolled: true })) {
      c.postMessage({ type: 'offline-error', phase, message });
    }
  } catch (e) {
    // 알릴 화면이 없음
  }
}

// [PARALLEL]개씩 [work]를 돌린다. 실패는 모아 돌려준다 (던지지 않음).
async function each(items, work) {
  let next = 0;
  const failures = [];
  await Promise.all(Array.from({ length: PARALLEL }, async () => {
    while (next < items.length) {
      const item = items[next++];
      try {
        await work(item);
      } catch (e) {
        failures.push(e);
      }
    }
  }));
  return failures;
}

// 목록을 받아 이 버전 캐시에 적는다. 다른 빌드 것이면(배포 중) 적지 않고 null.
async function loadList() {
  const list = await fetchList();
  if (list.version !== BUILD) {
    throw new Error('목록 버전이 다름: ' + list.version + ' / ' + BUILD);
  }
  await (await caches.open(CACHE)).put(LIST_KEY, new Response(JSON.stringify(list)));
  listLoaded = null;
  return list;
}

// 예전 캐시에 같은 내용이 있으면 옮겨 담는다 (네트워크 없이)
async function reuseFrom(olds, cache, url, hash) {
  for (const old of olds) {
    if (!(await holds(old, url, hash))) continue;
    const hit = await old.match(url, { ignoreVary: true });
    if (!hit) continue;
    await cache.put(url, hit);
    return true;
  }
  return false;
}

async function install() {
  let list;
  try {
    list = await loadList();
  } catch (e) {
    // 목록이 없으면 담을 것도 없다. 워커는 그대로 켜지고(네트워크로만 동작), 채우기가 다시 해 본다.
    await report('install', e);
    return;
  }
  const cache = await caches.open(CACHE);
  const others = (await caches.keys()).filter((k) => k.startsWith(PREFIX) && k !== CACHE).reverse();
  const olds = await Promise.all(others.map((k) => caches.open(k)));
  const all = list.files.map((f, i) => [new URL(f, self.registration.scope).href, list.sha256[i], f]);
  const shell = all.filter(([, , f]) => isShell(f));
  const later = all.filter(([, , f]) => !isShell(f));

  // 뼈대: 이미 담긴 것 → 예전 캐시 → 네트워크. 하나가 실패해도 나머지는 계속 담는다.
  const failures = await each(shell, async ([url, hash]) => {
    if (await holds(cache, url, hash)) return; // 끊긴 설치가 이미 담아 둔 것
    if (await reuseFrom(olds, cache, url, hash)) return;
    await download(cache, url, hash);
  });
  if (failures.length) {
    await report('install', failures.length + '개 못 담음 (켜진 뒤 다시): ' + failures[0]);
  }

  // 나머지(녹음 포함): 예전 캐시에 있던 것만 옮긴다 (네트워크 없이). 없는 것은 켜진 뒤 받는다.
  if (olds.length) {
    const have = new Set((await cache.keys()).map((r) => r.url));
    for (const [url, hash] of later) {
      if (have.has(url)) continue;
      try {
        await reuseFrom(olds, cache, url, hash);
      } catch (e) {
        // 옮기지 못한 것은 다시 받으면 된다
      }
    }
  }
}

// 켜진 뒤 채우기: 녹음이 아닌 파일 중 캐시에 없는 것을 [PARALLEL]개씩 받는다.
// 녹음은 앱의 받기 줄(최대 4개)이 받고 워커는 지나가는 것을 담는다 (두 번 받지 않게).
let filling = null;

function fill() {
  return filling || (filling = (async () => {
    try {
      let files = await fileList();
      if (!files) {
        try {
          await loadList();
        } catch (e) {
          // 다른 빌드의 목록: 새 버전이 배포됐다. 업데이트를 확인하고 이 워커는 네트워크로만 동작한다.
          await report('fill', e);
          try {
            await self.registration.update();
          } catch (e2) {
            // 다음에 열 때
          }
          return;
        }
        files = await fileList();
        if (!files) return;
      }
      const cache = await caches.open(CACHE);
      const have = new Set((await cache.keys()).map((r) => r.url));
      const scope = self.registration.scope;
      const todo = [];
      for (const [url, hash] of files) {
        if (have.has(url) || url.slice(scope.length).startsWith(VOICE)) continue;
        todo.push([url, hash]);
      }
      // 뼈대에서 빠진 것을 먼저
      todo.sort((a, b) => isShell(b[0].slice(scope.length)) - isShell(a[0].slice(scope.length)));
      const failures = await each(todo, ([url, hash]) => download(cache, url, hash));
      if (failures.length) await report('fill', failures.length + '개 못 받음 (다음에 다시): ' + failures[0]);
    } catch (e) {
      await report('fill', e);
    } finally {
      filling = null;
    }
  })());
}

// 화면이 묻는 오프라인 준비 상태: 앱 뼈대 + [locale] 언어 녹음 중 몇 개를 담았는지, 빠진 녹음 주소(scope 기준)
async function status(locale) {
  const files = await fileList();
  if (!files) return { ready: true, done: 0, total: 1, missing: [] };
  const have = new Set((await (await caches.open(CACHE)).keys()).map((r) => r.url));
  const scope = self.registration.scope;
  let done = 0;
  let total = 0;
  const missing = [];
  for (const url of files.keys()) {
    const rel = url.slice(scope.length);
    const m = rel.match(VOICE_LOCALE);
    if (m && m[1] !== locale) continue; // 다른 언어 녹음은 필요할 때만 받는다
    total++;
    if (have.has(url)) done++;
    else if (m) missing.push(rel);
  }
  return { ready: true, done, total, missing };
}

self.addEventListener('message', (event) => {
  const data = event.data || {};
  if (data.type === 'fill') {
    if (READY) event.waitUntil(fill());
    return;
  }
  const port = event.ports && event.ports[0];
  if (data.type !== 'status' || !port) return;
  event.waitUntil((async () => {
    if (!READY) return port.postMessage({ ready: false });
    try {
      port.postMessage(await status(String(data.locale || 'ko')));
    } catch (e) {
      port.postMessage({ ready: true, done: 0, total: 1, missing: null });
    }
  })());
});

// 화면이 네트워크에서 받은 목록 속 파일(녹음 음성 등)을 확인해 캐시에 담는다
async function keep(url, res) {
  try {
    const files = await fileList();
    const hash = files && files.get(url);
    if (!hash) return;
    const copy = res.clone();
    const sum = await sha256(res);
    if (sum !== null && sum !== hash) return; // 배포 중이라 다른 버전 파일
    await (await caches.open(CACHE)).put(url, copy);
  } catch (e) {
    // 캐시에 못 담아도 화면은 이미 받았다
  }
}

// ---- 예전 버전으로 열려 있는 화면 ----
// 켜질 때의 기록을 자기 캐시에 적어, 워커가 꺼졌다 켜져도 남게 한다.
// clients: { 화면(또는 화면이 띄운 워커) id: 그 화면이 쓰는 캐시 이름 }, stale: 켜질 때 있던 예전 캐시 이름들
let pinsLoaded = null;

async function readPins(cacheName) {
  const hit = await (await caches.open(cacheName)).match(PINS);
  return hit ? hit.json() : null;
}

function pins() {
  return pinsLoaded || (pinsLoaded = readPins(CACHE).then((p) => p || { at: 0, clients: {}, stale: [] }));
}

async function writePins(record) {
  pinsLoaded = Promise.resolve(record);
  await (await caches.open(CACHE)).put(PINS, new Response(JSON.stringify(record)));
}

async function pinOpenClients() {
  const clients = {};
  const names = (await caches.keys()).filter((k) => k.startsWith(PREFIX));
  // 바로 전까지 쓰던 캐시: 가장 최근에 켜진 기록이 있는 것. 기록을 남기지 않는 옛 워커였다면 가장 먼저 만든 것.
  let before = { at: 0, clients: {} };
  let beforeName = names.find((k) => k !== CACHE);
  for (const name of names) {
    const p = await readPins(name);
    if (p && p.at > before.at) [before, beforeName] = [p, name];
  }
  // 처음 깔릴 때 열려 있던 화면은 네트워크로 연 것이라 묶지 않는다.
  if (beforeName && !firstInstall) {
    for (const c of await self.clients.matchAll({ type: 'all', includeUncontrolled: true })) {
      if (c.url.startsWith(self.registration.scope)) clients[c.id] = before.clients[c.id] || beforeName;
    }
  }
  await writePins({ at: Date.now(), clients, stale: names.filter((k) => k !== CACHE) });
}

// 켜질 때 있던 예전 캐시 중 아무 화면도 쓰지 않는 것을 지운다. 그 뒤에 생긴 캐시는 더 새로운 버전이 받다 만 것일 수 있어
// 이어받게 둔다. 지금 받는 중인 버전이 있으면 예전 캐시도 재료이므로 나중에 치운다.
async function sweep() {
  const record = await pins();
  if (!record.stale.length) return;
  const open = await self.clients.matchAll({ type: 'all', includeUncontrolled: true });
  const used = new Set(open.map((c) => record.clients[c.id]));
  for (const name of [...record.stale]) {
    if (self.registration.installing || self.registration.waiting) return;
    if (used.has(name)) continue;
    await caches.delete(name);
    record.stale = record.stale.filter((k) => k !== name);
    await writePins(record);
  }
}

let firstInstall = false;

self.addEventListener('install', (event) => {
  if (!READY) return;
  firstInstall = !self.registration.active;
  // install() 은 던지지 않지만, 혹시 모를 예외도 설치 실패로 번지지 않게 삼킨다
  event.waitUntil(
    install()
      .catch((e) => report('install', e))
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener('activate', (event) => {
  if (!READY) return;
  event.waitUntil((async () => {
    try {
      await pinOpenClients();
      await sweep();
    } catch (e) {
      await report('activate', e);
    }
    // 처음 깔릴 때만 이미 열린 화면을 맡는다. 업데이트 때 맡지 않던 화면은 다른 버전일 수 있다.
    if (firstInstall) await self.clients.claim();
  })());
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (!READY || req.method !== 'GET') return;
  const url = new URL(req.url);
  const sameOrigin = url.origin === self.location.origin;
  // 같은 곳의 파일과, 빠진 글자가 있을 때 Flutter 가 받는 구글 글꼴만 다룬다. 카메라 영상 등은 관여하지 않는다.
  if (!sameOrigin && url.hostname !== 'fonts.gstatic.com') return;
  if (sameOrigin && url.pathname.endsWith('/' + LIST)) return;

  event.respondWith((async () => {
    const cache = await caches.open(CACHE);
    const find = (key) => cache.match(key, { ignoreVary: true });

    if (!sameOrigin) {
      const hit = await find(req.url);
      if (hit) return hit;
      const res = await fetch(req);
      if (res.ok || res.type === 'opaque') event.waitUntil(cache.put(req.url, res.clone()));
      return res;
    }

    const path = url.origin + url.pathname;
    const moved = legacyVoice(url);

    // 예전 버전으로 열린 화면에는 예전 캐시를 준다. 그 화면이 새로 띄우는 워커도 마찬가지다.
    const pinned = req.mode !== 'navigate' && (await pins()).clients[event.clientId];
    if (pinned && pinned !== CACHE) {
      if (event.resultingClientId) {
        const record = await pins();
        record.clients[event.resultingClientId] = pinned;
        event.waitUntil(writePins(record));
      }
      const old = await caches.open(pinned);
      const hit = (await old.match(path, { ignoreVary: true })) ||
        (moved && (await old.match(moved.href, { ignoreVary: true })));
      if (hit) return hit;
    } else if (req.destination === 'script') {
      event.waitUntil(sweep()); // 새 화면이 열렸으니, 닫힌 예전 화면의 캐시를 치운다.
    }

    // 페이지도 담아 둔 것을 먼저 쓴다. 새 index.html 이 예전 main.dart.js 와 섞이지 않게 하기 위해서다.
    const hit = await find(path === self.registration.scope ? INDEX : moved ? moved.href : path);
    if (hit) return hit;
    try {
      const res = await fetch(moved ? moved.href : req);
      // 예전 버전 화면이 받은 것은 이 버전 캐시에 담지 않는다
      if (res.status === 200 && !(pinned && pinned !== CACHE)) {
        event.waitUntil(keep(moved ? moved.href : path, res.clone()));
      }
      return res;
    } catch (e) {
      return (req.mode === 'navigate' && (await find(INDEX))) || Response.error();
    }
  })());
});
