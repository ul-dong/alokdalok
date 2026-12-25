# [참고용, 2026-12-25부터 앱 녹음에 쓰지 않음] 지금 녹음은 두 언어 모두 tool/voice/qwen_voice.py (Qwen3-TTS) 로 만든다.
#   이 파일의 받아쓰기 판정(judge)·억양 점수(prosody, cost)·mp3 저장(encode)은 qwen_voice.py 가 가져다 쓴다.
# Supertonic 3 (Supertone, OpenRAIL-M) 화자 F3 로 놀이터 녹음을 모두 다시 만든다 ("09 슈퍼토닉F3_맑게_1반음" 시안).
#   시안 설정: 화자 F3, 빠르기 1.0, total_steps 16, silence_duration 0.1, 씨앗 0·1·2 (np.random.seed),
#             문장 끝 밝게(문장부호만: 아래 bright()), +1 반음 (Praat Change gender, 포먼트 그대로),
#             부드럽게 처리(SOFT) + gentle_trim + -16 LUFS (child_voice.normalize), mp3 44.1kHz 모노.
# 문장마다 씨앗 3개(조각 3개)를 만들고, 받아쓰기(whisper-small)가 맞고 억양이 매끈한(튐 적고, 거칠기 적고,
# 말끝이 뚝 떨어지지 않는) 조각을 고른다. 결과 표: tool/voice_report/report_<언어>.tsv (앱에는 들어가지 않음).
#
# 사용 (tts2-venv: supertonic, parselmouth, transformers, scipy):
#   python tool/voice/supertonic_voice.py run ko [--shard=0/2]   # 만들기·고르기 → 작업 폴더에 완성 wav + 부분 표
#   python tool/voice/supertonic_voice.py encode ko             # 완성 wav → assets/voice/ko/*.mp3, 표 합치기, manifest
#   새 문장만: run ko --missing → encode ko --missing (tool/gen_voice.command 가 이렇게 부른다)
# 작업 폴더: $ALOK_VOICE_WORK (기본 ~/alokdev/voice4_work). 이미 만든 조각은 건너뛰므로 멈췄다가 다시 돌려도 된다.
# manifest.json 과 파일 이름(vNNNN.mp3)은 그대로 둔다 (앱은 화면 글자 그대로의 문장으로 녹음을 찾는다).
import csv, glob, json, math, os, re, subprocess, sys, tempfile, warnings
warnings.filterwarnings("ignore")
import numpy as np, soundfile as sf

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import child_voice as cv  # gentle_trim, normalize, loudness

WORK = os.environ.get("ALOK_VOICE_WORK", os.path.expanduser("~/alokdev/voice4_work"))
WHISPER = os.environ.get("ALOK_WHISPER", os.path.expanduser("~/alokdev/whisper-small-tmp"))
VOICE, SPEED, STEPS, SEEDS, SEMI, FALLING = "F3", 1.0, 16, (0, 1, 2), 1.0, 1.0
SR, BR = 44100, "96k"
SOFT = ("highpass=f=80:poles=2,equalizer=f=250:t=q:w=1:g=1.5,deesser=i=0.3:m=0.5:f=0.5:s=o,"
        "equalizer=f=7000:t=q:w=0.9:g=-2.5,"
        "acompressor=threshold=-22dB:ratio=1.8:attack=20:release=200:knee=8:makeup=1")
TTS_LANG = {"ko": "ko", "en": "en"}

# ---------- 문장 끝 밝게 (문장부호만 바꾼다. 낱말·뜻·화면 글자는 그대로) ----------
COUNT_KO = {"하나", "둘", "셋", "넷", "다섯", "여섯", "일곱", "여덟", "아홉", "열"}
COUNT_EN = {"One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten"}
# 주의·차분한 안내는 마침표 그대로 둔다
CALM = re.compile(r"가까워|바르게|똑바로|창밖|부모님|누르고|가득 찼|screen|Sit up|Keep holding|grown-up|far away|No more room")


def spell_ko_digits(t):
    """합성 입력에서만 숫자를 한글로 적는다 (같은 말, 적는 방법만): 짧은 문장의 "10개"를 모델이 "널개"처럼 읽는다.
    개·마리·시·살 앞은 고유어(열 개), 그 밖(분·원)은 한자어(십오 분)."""
    def f(m):
        n, unit = int(m.group(1)), m.group(2)
        return (native(n, True) if unit in ("개", "마리", "시", "살") else sino(n)) + " " + unit
    return re.sub(r"(\d+)\s*(개|마리|시|살|분|원)", f, t)


def bright(text, lang):
    if lang == "ko":
        text = spell_ko_digits(text)
    if text in (COUNT_KO if lang == "ko" else COUNT_EN):
        return text + "!"
    t = text
    if not CALM.search(t):
        # 문장 끝 마침표 → 느낌표 (영어 "T. rex" 같은 약자 마침표는 그대로)
        t = re.sub(r"(?<![A-Z])\.(?=\s|$)", "!", t)
    if lang == "ko" and t.endswith("요?") :
        t = t[:-1] + "~?"  # 시안처럼 "~할까요~?"
    return t


# ---------- 받아쓰기 맞추기 ----------
NATIVE = ["", "하나", "둘", "셋", "넷", "다섯", "여섯", "일곱", "여덟", "아홉", "열"]
NATIVE_ADJ = ["", "한", "두", "세", "네", "다섯", "여섯", "일곱", "여덟", "아홉", "열"]
SINO = ["", "일", "이", "삼", "사", "오", "육", "칠", "팔", "구"]


def sino(n):
    if n == 0:
        return "영"
    out = ""
    for unit, name in ((1000, "천"), (100, "백"), (10, "십")):
        d, n = divmod(n, unit)
        if d:
            out += ("" if d == 1 else SINO[d]) + name
    return out + (SINO[n] if n else "")


def native(n, adj=False):
    if n <= 0 or n >= 100:
        return sino(n)
    tens = ["", "열", "스물", "서른", "마흔", "쉰", "예순", "일흔", "여든", "아흔"]
    t, o = divmod(n, 10)
    ones = (NATIVE_ADJ if adj else NATIVE)[o] if o else ""
    if adj and t == 2 and o == 0:
        return "스무"
    return tens[t] + ones


EN_NUM = "zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen".split()
EN_TENS = "_ _ twenty thirty forty fifty sixty seventy eighty ninety".split()


def en_words(n):
    if n < 20:
        return EN_NUM[n]
    if n < 100:
        t, o = divmod(n, 10)
        return EN_TENS[t] + ("" if not o else EN_NUM[o])
    h, r = divmod(n, 100)
    return EN_NUM[h] + "hundred" + (en_words(r) if r else "")


# 영어 받아쓰기의 같은 소리 다른 철자 (won 은 한국 돈 단위라 one 과 같은 소리)
EN_SAME = {"won": "one", "flour": "flower", "tale": "tail", "drs": "doctors", "dr": "doctor", "i": "eye",
           "mooney": "moony", "okay": "ok", "to": "two", "too": "two", "for": "four", "ate": "eight"}


def norm(t, lang):
    if lang == "ko":
        return re.sub(r"[^가-힣0-9]", "", t)
    t = t.lower().replace("o'clock", "oclock").replace("'s", "s")
    t = " ".join(EN_SAME.get(w, w) for w in re.findall(r"[a-z0-9]+", t))
    return re.sub(r"[^a-z0-9]", "", t)


def digit_forms(t, lang):
    """받아쓰기 숫자(3, 10, 120)를 말로 바꾼 여러 형태"""
    nums = re.findall(r"\d+", t)
    if not nums:
        return [t]
    if lang == "en":
        # 130 → "one thirty" (시각), 그 밖은 수 그대로 읽기
        clock = re.sub(r"\b(\d{1,2})[:.]?(\d{2})\b", lambda m: en_words(int(m.group(1))) + " " + en_words(int(m.group(2)))
                       if 0 < int(m.group(1)) <= 12 and int(m.group(2)) in (0, 30) else m.group(), t)
        word = lambda x: re.sub(r"\d+", lambda m: en_words(int(m.group())) if int(m.group()) < 1000 else m.group(), x)
        return [word(clock), word(t), t]
    outs = {t}
    for f in (lambda n: sino(n), lambda n: native(n, True), lambda n: native(n)):
        outs.add(re.sub(r"\d+", lambda m: f(int(m.group())), t))
    return list(outs)


# whisper 가 비슷한 소리를 늘 이렇게 적는 버릇 (글자 하나 바꿔치기는 맞은 것으로 본다)
HABIT_PAIRS = [("바", "봐"), ("세", "새"), ("게", "개"), ("네", "내"), ("데", "대"), ("레", "래"), ("메", "매"),
               ("베", "배"), ("제", "재"), ("체", "채"), ("케", "캐"), ("테", "태"), ("페", "패"), ("헤", "해"),
               ("둘", "툴"), ("셋", "세"), ("셋", "set"), ("넷", "냇"), ("요", "여"), ("워", "어")]
HABIT = {}
for a, b in HABIT_PAIRS:
    HABIT.setdefault(a, set()).add(b)
    HABIT.setdefault(b, set()).add(a)
WHOLE_HABIT = {"ko": {"셋": {"set", "세", "3"}, "둘": {"툴", "2"}, "넷": {"4", "냇", "넺"}, "하나": {"1"}},
               "en": {"two": {"to", "too", "2"}, "four": {"for", "4"}, "eight": {"8", "ate"}, "one": {"1", "won"}}}


def edit(a, b, habit=False):
    d = np.arange(len(b) + 1)
    for i, ca in enumerate(a, 1):
        p, d[0] = d.copy(), i
        for j, cb in enumerate(b, 1):
            sub = 0 if ca == cb or (habit and cb in HABIT.get(ca, ())) else 1
            d[j] = min(p[j] + 1, d[j - 1] + 1, p[j - 1] + sub)
    return int(d[-1])


# 받침 + ㅇ 은 소리대로 넘어간다 (놀이 → 노리, 색을 → 새글). whisper 는 소리 나는 대로 적기도 해서 양쪽을 같게 맞춘다
_JONG_TO_CHO = {1: 0, 2: 1, 4: 2, 7: 3, 8: 5, 16: 6, 17: 7, 19: 9, 20: 10, 22: 12, 23: 14, 24: 15, 25: 16, 26: 17, 27: 18}


def liaison(t):
    cs = list(t)
    for i in range(len(cs) - 1):
        a, b = ord(cs[i]) - 0xAC00, ord(cs[i + 1]) - 0xAC00
        if 0 <= a < 11172 and 0 <= b < 11172 and a % 28 in _JONG_TO_CHO and b // 588 == 11:
            cs[i] = chr(0xAC00 + a - a % 28)
            cs[i + 1] = chr(0xAC00 + _JONG_TO_CHO[a % 28] * 588 + b % 588)
    return "".join(cs)


def judge(ref, asr, lang):
    """(판정, 글자 오류율): pass=똑같음, habit=받아쓰기 버릇 차이, near=조금 다름(긴 문장), fail"""
    r = norm(ref, lang)
    raw = asr.strip()
    low = re.sub(r"[^a-z0-9가-힣]", "", raw.lower())
    if r.lower() in WHOLE_HABIT[lang] and low in WHOLE_HABIT[lang][r.lower()]:
        return "habit", 0.0
    best, kind = 9.0, "fail"
    for form in digit_forms(raw, lang):
        a = norm(form, lang)
        for rf in digit_forms(ref, lang):
            rr = norm(rf, lang)
            e = edit(rr, a) / max(1, len(rr))
            if e < best:
                best = e
            if e == 0:
                return "pass", 0.0
            if lang == "ko" and (edit(rr, a, habit=True) == 0 or edit(liaison(rr), liaison(a), habit=True) == 0):
                kind = "habit"
    if kind == "habit":
        return "habit", best
    if best <= 0.15 and len(r) >= 7:
        return "near", best
    return "fail", best


# ---------- 억양 측정 (시안 score.py 와 같은 방식) ----------
def prosody(y, sr):
    import parselmouth
    from parselmouth.praat import call
    s = parselmouth.Sound(np.asarray(y, np.float64), sampling_frequency=sr)
    pt = call(s, "To Pitch", 0.01, 100, 700)
    f = pt.selected_array["frequency"]
    t = pt.xs()
    v = f > 0
    if v.sum() < 6:
        return dict(f0=0.0, rng=0.0, jumps=0, rough=0.0, slope=0.0, hnr=0.0)
    st = 12 * np.log2(np.where(v, f, 1) / 100)
    a, b = st[:-1], st[1:]
    ok = v[:-1] & v[1:]
    jumps = int(np.sum(np.abs(b - a)[ok] > 4))
    d2 = st[2:] - 2 * st[1:-1] + st[:-2]
    ok2 = v[2:] & v[1:-1] & v[:-2]
    rough = float(np.std(d2[ok2])) if ok2.sum() > 3 else 0.0
    tv, sv = t[v], st[v]
    last = tv > tv[-1] - 0.3
    slope = float(np.polyfit(tv[last], sv[last], 1)[0]) if last.sum() > 4 else 0.0
    rng = float(np.percentile(sv, 90) - np.percentile(sv, 10))
    h = float(call(call(s, "To Harmonicity (cc)", 0.01, 100, 0.1, 1.0), "Get mean", 0, 0))
    return dict(f0=float(np.median(f[v])), rng=rng, jumps=jumps, rough=rough, slope=slope, hnr=h)


TIER = {"pass": 0, "habit": 0, "near": 1, "fail": 2}


def cost(r):
    # 시안 process2.pick 과 같은 점수 (falling=1.0) + 받아쓰기 단계
    return (TIER[r["verdict"]], 1.0 * (r["cer"] > 0) + 2 * r["jumps"] + 3 * r["rough"]
            + FALLING * max(0.0, -r["slope"]) / 10 + 2 * r["cer"])


# ---------- 처리 (시안 process2.lift / finish 와 같음) ----------
def lift(y, sr, semi=SEMI):
    import parselmouth
    from parselmouth.praat import call
    snd = parselmouth.Sound(y, sampling_frequency=sr)
    med = call(call(snd, "To Pitch", 0.0, 75, 600), "Get quantile", 0, 0, 0.5, "Hertz")
    med = 220.0 if not med or math.isnan(med) else med
    out = call(snd, "Change gender", 75, 600, 1.0, med * 2 ** (semi / 12), 1.0, 1.0)
    return np.asarray(out.values[0], dtype=np.float64)


def finish(y, sr):
    y = cv.gentle_trim(np.asarray(y, np.float64) - np.mean(y), sr)
    with tempfile.TemporaryDirectory() as d:
        pad = np.zeros(int(0.05 * sr))
        sf.write(f"{d}/a.wav", np.concatenate([pad, y, pad]), sr, subtype="FLOAT")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", f"{d}/a.wav", "-af", SOFT, "-ar", str(SR),
                        "-c:a", "pcm_f32le", f"{d}/b.wav"], check=True)
        z, _ = sf.read(f"{d}/b.wav")
    return cv.normalize(cv.gentle_trim(np.asarray(z, np.float64), SR), SR)


def enc(y, path, br=BR):
    with tempfile.TemporaryDirectory() as d:
        sf.write(f"{d}/a.wav", y, SR, subtype="FLOAT")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", f"{d}/a.wav", "-ac", "1", "-ar", str(SR),
                        "-b:a", br, path], check=True)


KEYS = ["file", "text", "spoken", "pick", "verdict", "asr", "cer", "dur", "f0", "rng", "jumps", "rough", "slope",
        "hnr", "lufs", "final_verdict", "final_asr", "takes"]


def missing(lang, lines):
    out = f"{REPO}/assets/voice/{lang}"
    return [it for it in lines if not os.path.exists(f"{out}/{it['file']}")]


def done_files(lang):
    """작업 폴더의 모든 부분 표에 이미 있는 파일 (여러 일꾼이 같은 줄을 두 번 만들지 않게)"""
    out = set()
    for p in glob.glob(f"{WORK}/report_{lang}_*.tsv"):
        out |= {l.split("\t")[0] for l in open(p, encoding="utf-8")}
    return out


def run(lang, shard="0/1", only_missing=False, reverse=False):
    import torch
    torch.set_num_threads(2)
    from scipy.signal import resample_poly
    from supertonic import TTS
    from transformers import pipeline
    k, n = (int(x) for x in shard.split("/"))
    lines = json.load(open(f"{HERE}/lines_{lang}.json", encoding="utf-8"))
    lines = (missing(lang, lines) if only_missing else lines)[k::n]
    raw_d, fin_d = f"{WORK}/raw/{lang}", f"{WORK}/final/{lang}"
    os.makedirs(raw_d, exist_ok=True)
    os.makedirs(fin_d, exist_ok=True)
    only = os.environ.get("ALOK_ONLY")  # 쉼표로 나눈 파일 이름만 (다시 만들 때)
    if only:
        lines = [it for it in lines if it["file"] in only.split(",")]
    if reverse:
        lines = lines[::-1]
    part = f"{WORK}/report_{lang}_{k}of{n}{'r' if reverse else ''}.tsv"
    done = set()
    if os.path.exists(part):
        done = {l.split("\t")[0] for l in open(part, encoding="utf-8")}
    tts = TTS()
    style = tts.get_voice_style(voice_name=VOICE)
    asr = pipeline("automatic-speech-recognition", model=WHISPER, device=os.environ.get("ALOK_ASR_DEVICE", "cpu"))

    def listen(y, sr):
        y16 = resample_poly(y, 16000, sr).astype(np.float32)
        return asr({"raw": y16, "sampling_rate": 16000},
                   generate_kwargs={"language": "ko" if lang == "ko" else "en", "task": "transcribe"})["text"].strip()

    with open(part, "a", encoding="utf-8") as fo:
        if not done:
            fo.write("\t".join(KEYS) + "\n")
        for i, it in enumerate(lines):
            if it["file"] in done or it["file"] in done_files(lang):
                continue
            spoken = bright(it["text"], lang)
            takes = []
            for seed in SEEDS:
                fn = f"{raw_d}/{it['file'][:-4]}_s{seed}.wav"
                if os.path.exists(fn):
                    y, sr = sf.read(fn)
                else:
                    np.random.seed(seed)
                    w, _ = tts.synthesize(spoken, voice_style=style, speed=SPEED, total_steps=STEPS,
                                          lang=TTS_LANG[lang], silence_duration=0.1)
                    y, sr = np.asarray(w, np.float32).reshape(-1).astype(np.float64), tts.sample_rate
                    sf.write(fn, y.astype(np.float32), sr, subtype="FLOAT")
                txt = listen(y, sr)
                v, c = judge(it["text"], txt, lang)
                takes.append(dict(seed=seed, asr=txt, verdict=v, cer=c, **prosody(y, sr)))
            best = min(takes, key=cost)
            y, sr = sf.read(f"{raw_d}/{it['file'][:-4]}_s{best['seed']}.wav")
            z = finish(lift(np.asarray(y, np.float64), sr), sr)
            sf.write(f"{fin_d}/{it['file'][:-4]}.wav", z.astype(np.float32), SR, subtype="FLOAT")
            m = prosody(z, SR)
            ftxt = listen(z, SR)
            fv, _ = judge(it["text"], ftxt, lang)
            row = dict(file=it["file"], text=it["text"], spoken=spoken, pick=f"s{best['seed']}", verdict=best["verdict"],
                       asr=best["asr"], cer=best["cer"], dur=len(z) / SR, lufs=cv.loudness(z, SR),
                       final_verdict=fv, final_asr=ftxt,
                       takes=" | ".join(f"s{t['seed']}:{t['verdict']}:{t['asr']}:j{t['jumps']}:sl{t['slope']:.0f}" for t in takes),
                       **m)
            fo.write("\t".join(f"{row[x]:.2f}" if isinstance(row[x], float) else str(row[x]).replace("\t", " ")
                               for x in KEYS) + "\n")
            fo.flush()
            print(f"{lang} {k}/{n} {i + 1}/{len(lines)} {it['file']} {spoken} → s{best['seed']} {best['verdict']} [{best['asr']}]", flush=True)


def encode(lang, br=BR, only_missing=False):
    lines = json.load(open(f"{HERE}/lines_{lang}.json", encoding="utf-8"))
    out = f"{REPO}/assets/voice/{lang}"
    report = f"{REPO}/tool/voice_report/report_{lang}.tsv"
    rows = {}
    if only_missing and os.path.exists(report):
        for r in csv.DictReader(open(report, encoding="utf-8"), delimiter="\t", quoting=csv.QUOTE_NONE):
            rows[r["file"]] = r
    for it in (missing(lang, lines) if only_missing else lines):
        y, sr = sf.read(f"{WORK}/final/{lang}/{it['file'][:-4]}.wav")
        enc(y, f"{out}/{it['file']}", br)
    for p in sorted(glob.glob(f"{WORK}/report_{lang}_*of*.tsv")):
        for r in csv.DictReader(open(p, encoding="utf-8"), delimiter="\t", quoting=csv.QUOTE_NONE):
            rows[r["file"]] = r
    os.makedirs(f"{REPO}/tool/voice_report", exist_ok=True)
    # 판정 규칙을 고쳤을 수 있으니 받아 적은 글로 다시 판정한다 (고른 조각은 그대로)
    for r in rows.values():
        v, c = judge(r["text"], r["asr"], lang)
        r["verdict"], r["cer"] = v, f"{c:.2f}"
        r["final_verdict"] = judge(r["text"], r["final_asr"], lang)[0]
    with open(report, "w", encoding="utf-8") as f:
        f.write("\t".join(KEYS) + "\n")
        for it in lines:
            if it["file"] in rows:
                f.write("\t".join(rows[it["file"]][x] for x in KEYS) + "\n")
    # manifest: 화면 글자 그대로의 문장 → 파일 (예전 내용은 지우지 않고 합친다)
    mp = f"{out}/manifest.json"
    manifest = json.load(open(mp, encoding="utf-8")) if os.path.exists(mp) else {}
    for it in lines:
        if os.path.exists(f"{out}/{it['file']}"):
            manifest[it["text"]] = it["file"]
    with open(mp, "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=0)
    print(lang, len(lines), "encoded", br)


if __name__ == "__main__":
    cmd, lang = sys.argv[1], sys.argv[2]
    opt = dict(a[2:].split("=", 1) for a in sys.argv[3:] if a.startswith("--") and "=" in a)
    if cmd == "run":
        run(lang, opt.get("shard", "0/1"), "--missing" in sys.argv, "--reverse" in sys.argv)
    elif cmd == "encode":
        encode(lang, opt.get("br", BR), "--missing" in sys.argv)
