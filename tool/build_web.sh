#!/bin/zsh
# 알록달록 꼬마 놀이터 - GitHub Pages 용 웹 빌드 (배포는 하지 않는다)
# 결과: build/web  (base-href /alokdalok/, CDN 없이 CanvasKit·MediaPipe 를 모두 앱 안에 담음)
# 빌드 뒤 오프라인 서비스 워커(web/offline_sw.js)가 미리 담을 파일 목록 offline_files.json(파일별 SHA-256 포함)을 만들고,
# 서비스 워커에 빌드 번호를 넣는다 (tool/web_offline_list.py).
set -e
REPO="$(cd "$(dirname "$0")/.." && pwd)"
FLUTTER="${FLUTTER:-$HOME/alokdev/flutter/bin/flutter}"
cd "$REPO"
"$FLUTTER" build web --release --base-href /alokdalok/ --no-web-resources-cdn "$@"
python3 "$REPO/tool/web_offline_list.py" "$REPO/build/web" "$REPO/web/offline_sw.js"
