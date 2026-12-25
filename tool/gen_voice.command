#!/bin/zsh
# 알록달록 꼬마 놀이터 - 녹음 목소리 만들기
#   한국어(ko): 음성 합성 모델 Qwen3-TTS (Alibaba Qwen, Apache-2.0) 화자 Sohee + 선생님 말투 지시문 (2026-12-25)
#   영어(en):   음성 합성 모델 Supertonic 3 (Supertone, OpenRAIL-M) 화자 F3 (2026-12-05)
# 사용: tool/gen_voice.command [언어]   언어: ko(기본) | en
# 1) 그 언어의 문장 목록(lib/l10n/<언어>/voice_lines_<언어>.dart)을 tool/voice/lines_<언어>.json 으로 내보내고
# 2) assets/voice/<언어> 에 녹음(mp3)이 없는 문장만 새로 만들어 넣은 뒤
# 3) assets/voice/<언어>/manifest.json 과 점검 표 tool/voice_report/report_<언어>.tsv 를 갱신한다 (기존 녹음은 건드리지 않는다).
# 목소리 설정은 한국어 tool/voice/qwen_voice.py, 영어 tool/voice/supertonic_voice.py 맨 위 한곳에 있다.
# 문장마다 3번 만들어 받아쓰기(whisper-small)가 맞고 억양이 매끈한 것을 고른다. 표의 verdict 가 fail 인 줄은 귀로 들어 본다.
# 전부 다시 만들려면: 그 파일의 run <언어> → encode <언어> (각 파일 맨 위 설명 참고)
# 이 녹음은 AI 합성 음성이다. 앱 설정 '부모님께'와 라이선스 화면에 고지가 있다
#   (assets/licenses/Qwen3-TTS-Apache-2.0.txt, assets/licenses/Supertonic-OpenRAIL-M.txt).
# 한국어 모델(약 4.5GB)은 ~/alokdev/voice_lab/models/Qwen3-TTS-12Hz-1.7B-CustomVoice 에 받아 둔다
#   (huggingface Qwen/Qwen3-TTS-12Hz-1.7B-CustomVoice, rev 0c0e3051f131929182e2c023b9537f8b1c68adfe). 애플 실리콘(MPS) 필요.
# (예전 MeloTTS 도구 tool/voice/gen_voice.py·child_voice.py 는 참고용으로 남겨 둔다. child_voice 의 음량·무음 자르기는 지금도 쓴다)
# 필요: Homebrew (python@3.10, ffmpeg), Flutter 는 ~/alokdev/flutter.
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"
ROOT="$HOME/alokdev"
LOCALE="ko"
case "${1:-}" in
  ko|en) LOCALE="$1"; shift ;;
esac
mkdir -p "$REPO/build"
LOG="$REPO/build/voice_log.txt"
exec > >(tee "$LOG") 2>&1
# 작업하는 동안만 맥이 잠자기/화면 꺼짐으로 넘어가지 않게 한다 (끝나면 kill 로 푼다)
caffeinate -dimsu -w $$ & CAF=$!
finish() { kill $CAF 2>/dev/null || true; [ "${ALOK_NONINTERACTIVE:-0}" = "1" ] || read -r "?창을 닫으려면 Enter를 누르세요"; }
fail() { echo ""; echo "오류: $1"; finish; exit 1; }
step() { echo ""; echo "==== $1 ===="; }
[ -x /opt/homebrew/bin/brew ] && eval "$(/opt/homebrew/bin/brew shellenv)"
command -v brew > /dev/null || fail "Homebrew가 없어요 (https://brew.sh 에서 먼저 설치)"
export PATH="$ROOT/flutter/bin:$PATH"
command -v flutter > /dev/null || fail "Flutter가 없어요 (install_and_build.command 먼저)"

step "1/4 문장 목록 내보내기 ($LOCALE)"
cd "$REPO"
flutter pub get > /dev/null || fail "pub get 실패"
flutter test --dart-define=VOICE_LOCALE="$LOCALE" tool/voice/export_lines_test.dart || fail "문장 목록 내보내기 실패"

step "2/4 파이썬과 ffmpeg, 음성 모델 (처음엔 10분 정도)"
brew list python@3.10 > /dev/null 2>&1 || brew install python@3.10 || fail "python 설치 실패"
brew list ffmpeg > /dev/null 2>&1 || brew install ffmpeg || fail "ffmpeg 설치 실패"
PY="$(brew --prefix python@3.10)/bin/python3.10"
if [ "$LOCALE" = "ko" ]; then
  VENV="$ROOT/voice_lab/envs/qwen"
  [ -x "$VENV/bin/python" ] || "$PY" -m venv "$VENV" || fail "venv 실패"
  source "$VENV/bin/activate"
  python -c "import qwen_tts, parselmouth, transformers, scipy, soundfile, torch" 2>/dev/null || \
    pip install -q "qwen-tts==0.1.1" "praat-parselmouth==0.4.7" scipy soundfile || fail "패키지 설치 실패"
  export ALOK_QWEN_MODEL="${ALOK_QWEN_MODEL:-$ROOT/voice_lab/models/Qwen3-TTS-12Hz-1.7B-CustomVoice}"
  [ -f "$ALOK_QWEN_MODEL/model.safetensors" ] || \
    python -c "from huggingface_hub import snapshot_download; snapshot_download('Qwen/Qwen3-TTS-12Hz-1.7B-CustomVoice', revision='0c0e3051f131929182e2c023b9537f8b1c68adfe', local_dir='$ALOK_QWEN_MODEL')" || fail "Qwen3-TTS 모델 받기 실패"
  ENGINE="$HERE/voice/qwen_voice.py"
  export ALOK_VOICE_WORK="${ALOK_VOICE_WORK:-$ROOT/voice_work_qwen}"
else
  VENV="$ROOT/tts2-venv"
  [ -x "$VENV/bin/python" ] || "$PY" -m venv "$VENV" || fail "venv 실패"
  source "$VENV/bin/activate"
  python -c "import supertonic, parselmouth, transformers, scipy, soundfile, torch" 2>/dev/null || \
    pip install -q supertonic "praat-parselmouth==0.4.7" transformers scipy soundfile torch || fail "패키지 설치 실패"
  ENGINE="$HERE/voice/supertonic_voice.py"
  export ALOK_VOICE_WORK="${ALOK_VOICE_WORK:-$ROOT/voice_work}"
fi
# 받아쓰기 점검 모델 (whisper-small, MIT). 앱에는 들어가지 않는다.
export ALOK_WHISPER="${ALOK_WHISPER:-$ROOT/whisper-small-tmp}"
[ -f "$ALOK_WHISPER/model.safetensors" ] || \
  python -c "from transformers import pipeline; p = pipeline('automatic-speech-recognition', model='openai/whisper-small'); p.save_pretrained('$ALOK_WHISPER')" || fail "whisper 받기 실패"

step "3/4 없는 문장만 녹음 → assets/voice/$LOCALE"
python "$ENGINE" run "$LOCALE" --missing || fail "음성 만들기 실패 (위 메시지 참고)"
python "$ENGINE" encode "$LOCALE" --missing || fail "mp3 저장 실패"

step "4/4 완료"
echo "녹음 파일 $(ls "$REPO/assets/voice/$LOCALE" | grep -c mp3)개. git status 로 새 mp3 와 manifest.json 을 확인하고 커밋하세요."
echo "확인: flutter test (음성 팩 테스트가 빠진 조각을 알려 줘요), tool/voice_report/report_$LOCALE.tsv 의 fail 줄은 귀로 듣기"
finish
