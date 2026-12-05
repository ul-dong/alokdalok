// 알록달록 꼬마 놀이터 - 오프라인 서비스 워커
// - 워커마다 자기 빌드 번호(BUILD)를 알고, 자기 캐시(alokdalok-<번호>)만 쓴다. 다른 버전과 섞이지 않는다.
// - 설치할 때 offline_files.json 에 적힌 파일을 모두 담는다. 기기에 이미 있는 파일은 내용(SHA-256)이 같으면
//   새 캐시로 옮겨 담고, 바뀐 것만 네트워크에서 받는다. 중간에 끊기면 다음에 열 때 이어서 받는다.
// - 새 버전은 다 받은 뒤 다음에 여는 화면(새로고침 포함)부터 쓴다. 그때 이미 열려 있던 화면은 닫힐 때까지
//   예전 캐시로 계속 돌려준다(pins). 화면을 새로고침시키지 않는다.
'use strict';

// tool/web_offline_list.py 가 빌드 번호로 바꿔 넣는다. 그대로면(flutter run 등) 아무것도 담거나 가로채지 않는다.
const BUILD = 'c6f9d14d4991';
const READY = !BUILD.startsWith('__');

const PREFIX = 'alokdalok-';
const CACHE = PREFIX + BUILD;
const LIST = 'offline_files.json';
const INDEX = new URL('index.html', self.registration.scope).href;
const PINS = new URL('offline_pins', self.registration.scope).href;
const PARALLEL = 8;

// 녹음 음성이 언어별 폴더(assets/voice/ko/, en/)로 옮겨졌다. 새 버전이 깔리는 동안 아직 떠 있는
// 예전 앱은 옛 자리(assets/assets/voice/v0001.mp3, manifest.json)를 찾으므로 한국어 폴더로 돌려준다.
const LEGACY_VOICE = /\/assets\/assets\/voice\/(v\d+\.mp3|manifest\.json)$/;

function legacyVoice(url) {
  const m = url.pathname.match(LEGACY_VOICE);
  if (!m) return null;
  return new URL(url.pathname.replace(LEGACY_VOICE, '/assets/assets/voice/ko/' + m[1]), url.origin);
}

async function sha256(res) {
  const sum = await crypto.subtle.digest('SHA-256', await res.arrayBuffer());
  return Array.from(new Uint8Array(sum), (b) => b.toString(16).padStart(2, '0')).join('');
}

// 같은 주소의 파일이 캐시에 있고 내용까지 같은지
async function holds(cache, url, hash) {
  try {
    const hit = await cache.match(url, { ignoreVary: true });
    return !!hit && (await sha256(hit)) === hash;
  } catch (e) {
    return false;
  }
}

async function download(cache, url, hash) {
  let error;
  // 두 번째는 브라우저에 남은 사본을 믿지 않고 처음부터 다시 받는다.
  for (const mode of ['no-cache', 'reload']) {
    try {
      const res = await fetch(url, { cache: mode });
      if (!res.ok) throw new Error('HTTP ' + res.status);
      const copy = res.clone();
      if ((await sha256(res)) !== hash) throw new Error('내용이 목록과 다름 (배포 중?)');
      await cache.put(url, copy);
      return;
    } catch (e) {
      error = e;
    }
  }
  throw new Error(url + ': ' + error);
}

async function install() {
  const res = await fetch(LIST, { cache: 'no-store' });
  const list = res.ok ? await res.json() : {};
  // 배포 중간이라 목록이 다른 빌드 것이면 그만두고, 다음에 열 때 다시 한다.
  if (list.version !== BUILD) throw new Error('목록 버전이 다름: ' + list.version + ' / ' + BUILD);

  const cache = await caches.open(CACHE);
  const others = (await caches.keys()).filter((k) => k.startsWith(PREFIX) && k !== CACHE).reverse();
  const olds = await Promise.all(others.map((k) => caches.open(k)));
  const jobs = list.files.map((f, i) => [new URL(f, self.registration.scope).href, list.sha256[i]]);

  async function store([url, hash]) {
    if (await holds(cache, url, hash)) return; // 끊긴 설치가 이미 담아 둔 것
    for (const old of olds) {
      if (!(await holds(old, url, hash))) continue;
      const hit = await old.match(url, { ignoreVary: true });
      if (!hit) continue;
      await cache.put(url, hit);
      return;
    }
    await download(cache, url, hash);
  }

  // 한꺼번에 메모리에 올리지 않게 몇 개씩만. 하나라도 실패하면 멈추고, 담은 것은 다음 설치가 이어 쓴다.
  let next = 0;
  let failed = null;
  await Promise.all(Array.from({ length: PARALLEL }, async () => {
    while (!failed && next < jobs.length) {
      try {
        await store(jobs[next++]);
      } catch (e) {
        failed = failed || e;
      }
    }
  }));
  if (failed) throw failed;

  // 설치하는 동안 예전 워커가 이 캐시를 지웠을 수 있다. 빠진 것이 있으면 설치를 실패시킨다.
  const have = new Set((await (await caches.open(CACHE)).keys()).map((r) => r.url));
  if (!jobs.every(([url]) => have.has(url))) throw new Error('담은 파일이 지워짐');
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
  event.waitUntil(install().then(() => self.skipWaiting()));
});

self.addEventListener('activate', (event) => {
  if (!READY) return;
  event.waitUntil((async () => {
    await pinOpenClients();
    await sweep();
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
      return await fetch(moved ? moved.href : req);
    } catch (e) {
      return (req.mode === 'navigate' && (await find(INDEX))) || Response.error();
    }
  })());
});
