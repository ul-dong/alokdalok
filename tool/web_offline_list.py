"""웹 빌드 폴더를 훑어 오프라인 목록(offline_files.json)을 만들고, 서비스 워커에 빌드 번호를 넣는다.

사용: python3 tool/web_offline_list.py <build/web> <web/offline_sw.js>   (tool/build_web.sh 가 부른다)
목록의 files 는 예전 서비스 워커도 읽으므로 이름 배열로 두고, 해시는 같은 순서의 sha256 배열에 따로 넣는다.
"""
import hashlib
import json
import os
import sys

SKIP = {"offline_sw.js", "offline_files.json", "flutter_service_worker.js", ".last_build_id", ".DS_Store"}

root, worker = sys.argv[1:3]
sums, size = {}, 0
for folder, _, names in os.walk(root):
    for name in names:
        path = os.path.join(folder, name)
        rel = os.path.relpath(path, root).replace(os.sep, "/")
        if name in SKIP or name.endswith(".symbols"):
            continue
        # dart2js + CanvasKit 빌드라서 skwasm·wimp·webparagraph 엔진은 쓰지 않는다.
        if rel.startswith("canvaskit/") and (
            "/webparagraph/" in rel or name.startswith(("skwasm", "wimp"))):
            continue
        with open(path, "rb") as f:
            data = f.read()
        sums[rel] = hashlib.sha256(data).hexdigest()
        size += len(data)

files = sorted(sums)
hashes = [sums[f] for f in files]
version = hashlib.sha256("\n".join(f + " " + sums[f] for f in files).encode()).hexdigest()[:12]
with open(os.path.join(root, "offline_files.json"), "w", encoding="utf-8") as f:
    json.dump({"version": version, "files": files, "sha256": hashes}, f, indent=0)

with open(worker, encoding="utf-8") as f:
    source = f.read()
if source.count("'__BUILD__'") != 1:
    sys.exit("offline_sw.js 에 빌드 번호 자리('__BUILD__')가 없어요")
with open(os.path.join(root, "offline_sw.js"), "w", encoding="utf-8") as f:
    f.write(source.replace("'__BUILD__'", f"'{version}'"))

# Flutter 기본 워커(--pwa-strategy=none 이면 빈 파일): 예전 배포에서 이 워커가 등록된 기기가 업데이트를 확인하면
# 스스로 등록을 지우게 한다. 화면을 새로고침시키지는 않는다 (우리 워커는 web/offline.js 가 따로 등록한다).
FLUTTER_SW_STUB = """'use strict';
// 알록달록: Flutter 기본 서비스 워커는 쓰지 않는다 (오프라인은 offline_sw.js). 남은 등록을 스스로 지운다.
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => {
  event.waitUntil(self.registration.unregister().catch(() => {}));
});
"""
with open(os.path.join(root, "flutter_service_worker.js"), "w", encoding="utf-8") as f:
    f.write(FLUTTER_SW_STUB)

mediapipe = sum(f.startswith("mediapipe/") for f in files)
print(f"오프라인 목록: 파일 {len(files)}개, {size / 1e6:.1f}MB (MediaPipe {mediapipe}개), 버전 {version}")
