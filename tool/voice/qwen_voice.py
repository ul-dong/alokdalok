# Qwen3-TTS (Alibaba Qwen, Apache-2.0) 로 놀이터 녹음을 만든다 (2026-12-25 사용자 결정).
#   한국어(ko): 화자 Sohee(소희) + 한국어 선생님 말투 지시문. 영어(en): 화자 Serena(세레나) + 영어 선생님 말투 지시문.
#   모델: Qwen/Qwen3-TTS-12Hz-1.7B-CustomVoice (rev 0c0e3051f131929182e2c023b9537f8b1c68adfe), pip qwen-tts 0.1.1
#   설정: generate_custom_voice(text, language="Korean"|"English", speaker="Sohee"|"Serena", instruct=TEACHER_KO|TEACHER_EN),
#         temperature 0.9, top_k 50,
#         MPS bfloat16 sdpa. 처리: 24k → 44.1k, gentle_trim, -16 LUFS (child_voice.normalize), mp3 96k 모노.
#         음높이 바꾸기·문장 끝 밝게·EQ 는 하지 않는다 (모델 목소리 그대로).
#   짧은 줄(한국어 3음절 이하, 영어 한 낱말): 같은 낱말을 두 번 말하게 하고("북. 북.", "Drum. Drum.") 가장 긴 쉼에서 잘라 앞 조각만 쓴다
#         (모델이 아주 짧은 글에서 딴말을 덧붙이는 버릇을 막는다). temperature 0.7, max_new_tokens 60.
#         영어는 쉼을 제대로 찾았고 자른 조각이 1.3초 이하인 조각을 먼저 고른다 (길게 늘인 "Seveeen" 막기).
#   딴말 막기: max_new_tokens 를 글 길이에 맞춰 제한하고, 너무 긴 조각은 fail 로 본다.
# 문장마다 조각 3개(씨앗 0, 한 번에 3개)를 만들고 받아쓰기(whisper-small)와 억양 점수(supertonic_voice.judge/cost)로 고른다.
# 셋 다 fail 이면 3개 더(s3–s5), 그래도 fail 이면 3개 더(s6–s8) 만들어 가장 나은 것을 쓰고 표에 verdict 를 남긴다.
# 결과 표: tool/voice_report/report_<언어>.tsv (앱에는 들어가지 않음). fail 줄은 귀로 들어 본다.
#
# 사용 (venv ~/alokdev/voice_lab/envs/qwen: qwen-tts 0.1.1, torch, transformers, praat-parselmouth, scipy, soundfile):
#   python tool/voice/qwen_voice.py run ko|en [--missing]      # 만들기·고르기 → 작업 폴더에 완성 wav + 부분 표
#   python tool/voice/qwen_voice.py encode ko|en [--missing]   # 완성 wav → assets/voice/<언어>/*.mp3, 표 합치기, manifest
# 작업 폴더: $ALOK_VOICE_WORK (기본 ~/alokdev/voice_work_qwen). 만든 조각·줄은 건너뛰므로 멈췄다가 다시 돌려도 이어서 한다.
# (예전 Supertonic 3 도구 tool/voice/supertonic_voice.py 는 참고용. 받아쓰기 판정·억양 점수·mp3 저장은 지금도 거기서 가져다 쓴다)
import json, os, re, sys, time, warnings
warnings.filterwarnings("ignore")
import numpy as np, soundfile as sf

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import child_voice as cv  # gentle_trim, normalize, loudness
import supertonic_voice as sv  # judge, prosody, cost, spell_ko_digits, encode, KEYS

WORK = os.environ.get("ALOK_VOICE_WORK", os.path.expanduser("~/alokdev/voice_work_qwen"))
WHISPER = os.environ.get("ALOK_WHISPER", os.path.expanduser("~/alokdev/whisper-small-tmp"))
MODEL = os.environ.get("ALOK_QWEN_MODEL",
                       os.path.expanduser("~/alokdev/voice_lab/models/Qwen3-TTS-12Hz-1.7B-CustomVoice"))
TEACHER_KO = "유치원 선생님이 네 살 아이에게 말하듯이, 따뜻하고 다정하고 차분하게, 미소 띤 목소리로 천천히 말해 주세요."
TWICE_KO = TEACHER_KO + " 같은 낱말을 두 번, 사이를 조금 띄워서 또박또박 말해 주세요."
TEACHER_EN = ("Speak like a kind kindergarten teacher talking to a four-year-old: warm, gentle, calm, smiling, slowly, "
              "with clear natural American English pronunciation.")
TWICE_EN = TEACHER_EN + " Say the same word twice, with a short pause in between, clearly."
# 언어별: 모델 언어, 화자, 지시문, 두 번 말하기 지시문, 받아쓰기 언어
LANG = {"ko": dict(language="Korean", speaker="Sohee", teach=TEACHER_KO, twice=TWICE_KO, asr="ko"),
        "en": dict(language="English", speaker="Serena", teach=TEACHER_EN, twice=TWICE_EN, asr="en")}
SHORT_MAX_SEC = 1.3  # 영어 짧은 줄: 자른 조각이 이보다 길면 뒤로 미룬다
TEMP, TOP_K, SHORT_TEMP, SHORT_TOKENS = 0.9, 50, 0.7, 60
TAKES, ROUNDS = 3, 3  # 한 번에 조각 3개, fail 이면 최대 3번까지 (s0–s8)
SHORT_SYL = 3
SR = 44100
FPS = 12.5  # 코덱 토큰 = 초당 12.5개


def syl(t):
    return len(re.sub(r"[^가-힣0-9]", "", t))


def size_of(text, lang):
    """글 길이: 한국어는 음절, 영어는 글자(영문·숫자) 수"""
    return syl(sv.spell_ko_digits(text)) if lang == "ko" else len(re.sub(r"[^A-Za-z0-9]", "", text))


def spoken_of(text, lang="ko"):
    """모델에 주는 글: 한국어는 숫자만 한글로 적는다 (같은 말). 짧은 줄은 두 번 말하기 글."""
    if lang == "en":
        t = text.strip()
        if len(re.findall(r"[A-Za-z0-9']+", t)) == 1:
            core = t.rstrip(".!?~ ")
            p = t[len(core):].strip() or "."
            return f"{core}{p} {core}{p}", True
        return t, False
    t = sv.spell_ko_digits(text)
    if syl(t) <= SHORT_SYL:
        core = t.rstrip(".!?~ ")
        p = t[len(core):].strip() or "."
        return f"{core}{p} {core}{p}", True
    return t, False


def token_cap(n, lang="ko"):
    if lang == "en":
        return max(36, int(FPS * (2 + 0.1 * n)))
    return max(36, int(FPS * (1.5 + 0.4 * n)))


def too_long(dur, n, lang="ko"):
    if lang == "en":
        return dur > 0.1 * n + 2.5
    return dur > 0.36 * n + 1.6


def first_of_two(y, sr):
    """두 번 말한 조각에서 가장 긴 쉼 앞부분을 돌려준다. (조각, 쉼을 찾았나)"""
    hop = int(sr * 0.01)
    n = len(y) // hop
    if n < 5:
        return y, False
    rms = np.sqrt(np.mean(y[:n * hop].reshape(n, hop) ** 2, 1))
    db = 20 * np.log10(rms / (rms.max() + 1e-9) + 1e-9)
    on = np.where(db > -35)[0]
    if len(on) < 3:
        return y, False
    gaps = [(on[i + 1] - on[i], on[i], on[i + 1]) for i in range(len(on) - 1) if on[i + 1] - on[i] > 10]
    if not gaps:
        return y, False
    g, a, b = max(gaps)
    left, right = a - on[0], on[-1] - b
    ok = left > 8 and right > 8 and 0.4 < left / max(1, right) < 2.5
    end = min(len(y), (a + 1) * hop + int(0.12 * sr))
    return y[max(0, on[0] * hop - int(0.03 * sr)):end], ok


def to44(y, sr):
    from math import gcd
    from scipy.signal import resample_poly
    y = np.asarray(y, np.float64).reshape(-1)
    if sr != SR:
        g = gcd(sr, SR)
        y = resample_poly(y, SR // g, sr // g)
    return y


def finish(y, sr):
    y = to44(y, sr)
    y = cv.gentle_trim(y - np.mean(y), SR)
    return cv.normalize(y, SR)


def missing(lang, lines):
    out = f"{REPO}/assets/voice/{lang}"
    return [it for it in lines if not os.path.exists(f"{out}/{it['file']}")]


def run(lang, only_missing=False):
    L = LANG[lang]
    import torch
    from scipy.signal import resample_poly
    from qwen_tts import Qwen3TTSModel
    from transformers import pipeline
    lines = json.load(open(f"{HERE}/lines_{lang}.json", encoding="utf-8"))
    if only_missing:
        lines = missing(lang, lines)
    only = os.environ.get("ALOK_ONLY")  # 쉼표로 나눈 파일 이름만 (다시 만들 때)
    if only:
        lines = [it for it in lines if it["file"] in only.split(",")]
    raw_d, fin_d = f"{WORK}/raw/{lang}", f"{WORK}/final/{lang}"
    os.makedirs(raw_d, exist_ok=True)
    os.makedirs(fin_d, exist_ok=True)
    part = f"{WORK}/report_{lang}_0of1.tsv"
    done = set()
    if os.path.exists(part):
        done = {l.split("\t")[0] for l in open(part, encoding="utf-8")}
    todo = [it for it in lines if it["file"] not in done]
    print(f"{lang}: {len(lines)}줄 중 {len(todo)}줄 남음", flush=True)
    if not todo:
        return
    m = Qwen3TTSModel.from_pretrained(MODEL, device_map=os.environ.get("ALOK_QWEN_DEVICE", "mps"),
                                      dtype=torch.bfloat16, attn_implementation="sdpa")
    asr = pipeline("automatic-speech-recognition", model=WHISPER, device=os.environ.get("ALOK_ASR_DEVICE", "cpu"))

    def listen(y, sr):
        pad = np.zeros(int(0.3 * sr))
        y16 = resample_poly(np.concatenate([pad, y, pad]), 16000, sr).astype(np.float32)
        return asr({"raw": y16, "sampling_rate": 16000},
                   generate_kwargs={"language": L["asr"], "task": "transcribe"})["text"].strip()

    def gen(spoken, short, rnd):
        """조각 3개 (s{3r}..s{3r+2}): 저장된 것이 있으면 읽는다"""
        names = [f"{raw_d}/{it['file'][:-4]}_s{rnd * TAKES + k}.wav" for k in range(TAKES)]
        if all(os.path.exists(p) for p in names):
            return [sf.read(p) for p in names]
        torch.manual_seed(rnd)
        n = TAKES
        kw = dict(temperature=SHORT_TEMP, top_k=TOP_K, max_new_tokens=SHORT_TOKENS) if short else \
            dict(temperature=TEMP, top_k=TOP_K, max_new_tokens=token_cap(size_of(spoken, lang), lang))
        ws, sr = m.generate_custom_voice(text=[spoken] * n, language=[L["language"]] * n, speaker=[L["speaker"]] * n,
                                         instruct=[L["twice"] if short else L["teach"]] * n, **kw)
        out = []
        for p, w in zip(names, ws):
            w = np.asarray(w, np.float32).reshape(-1)
            sf.write(p, w, sr, subtype="FLOAT")
            out.append((w.astype(np.float64), sr))
        return out

    t_start = time.time()
    with open(part, "a", encoding="utf-8") as fo:
        if not done:
            fo.write("\t".join(sv.KEYS) + "\n")
        for i, it in enumerate(todo):
            spoken, short = spoken_of(it["text"], lang)
            n = size_of(it["text"], lang)
            takes = []
            for rnd in range(ROUNDS):
                for k, (y, sr) in enumerate(gen(spoken, short, rnd)):
                    seg_ok = True
                    if short:
                        y, seg_ok = first_of_two(y, sr)
                    dur = len(y) / sr
                    txt = listen(y, sr)
                    v, c = sv.judge(it["text"], txt, lang)
                    if too_long(dur, n, lang) and v != "fail":
                        v, txt = "fail", txt + " (김)"
                    if short and lang == "en" and dur > SHORT_MAX_SEC:
                        seg_ok = False  # 길게 늘인 조각은 쉼을 못 찾은 것처럼 뒤로 미룬다
                    takes.append(dict(seed=rnd * TAKES + k, y=y, sr=sr, asr=txt, verdict=v, cer=c, seg=seg_ok,
                                      **sv.prosody(y, sr)))
                if min(takes, key=sv.cost)["verdict"] != "fail":
                    break
            # 짧은 줄은 쉼을 제대로 찾은 조각을 먼저 본다
            best = min(takes, key=lambda t: (sv.cost(t)[0], not t["seg"], sv.cost(t)[1]))
            z = finish(best["y"], best["sr"])
            sf.write(f"{fin_d}/{it['file'][:-4]}.wav", z.astype(np.float32), SR, subtype="FLOAT")
            mz = sv.prosody(z, SR)
            ftxt = listen(z, SR)
            fv, _ = sv.judge(it["text"], ftxt, lang)
            row = dict(file=it["file"], text=it["text"], spoken=spoken, pick=f"s{best['seed']}",
                       verdict=best["verdict"], asr=best["asr"], cer=best["cer"], dur=len(z) / SR,
                       lufs=cv.loudness(z, SR), final_verdict=fv, final_asr=ftxt,
                       takes=" | ".join(f"s{t['seed']}:{t['verdict']}:{t['asr']}:j{t['jumps']}:sl{t['slope']:.0f}"
                                        + ("" if t["seg"] else ":noseg") for t in takes),
                       **mz)
            fo.write("\t".join(f"{row[x]:.2f}" if isinstance(row[x], float) else str(row[x]).replace("\t", " ")
                               for x in sv.KEYS) + "\n")
            fo.flush()
            el = time.time() - t_start
            eta = el / (i + 1) * (len(todo) - i - 1) / 60
            print(f"{i + 1}/{len(todo)} {it['file']} {spoken} → s{best['seed']} {best['verdict']} [{best['asr']}]"
                  f" ({len(takes)}조각, 남은 {eta:.0f}분)", flush=True)


def encode(lang, only_missing=False):
    sv.WORK = WORK
    sv.encode(lang, sv.BR, only_missing)


if __name__ == "__main__":
    cmd, lang = sys.argv[1], sys.argv[2]
    if cmd == "run":
        run(lang, "--missing" in sys.argv)
    elif cmd == "encode":
        encode(lang, "--missing" in sys.argv)
