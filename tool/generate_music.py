"""배경 음악 6곡을 직접 작곡·합성한다 (외부 음원·샘플 없음, 저작권 걱정 없음).

python3 tool/generate_music.py  → assets/audio/music/{spring,summer,autumn,winter,home,shop}.mp3
(numpy, scipy, ffmpeg 필요)

멜로디는 첫 버전(사용자가 고른 곡)과 같은 음·같은 리듬이다. compose()는 바꾸지 않는다.

v4 (2026-12-06, 부모님 의견 "음악 귀 아프더라 잔잔하게"):
v3까지는 소리 힘의 절반 가까이가 1~2kHz(귀가 가장 예민한 곳 바로 아래)에 몰려 있었다.
멜로디가 C6~B6(최고 약 2kHz)에서 배음 없는 사인(오카리나·휘슬)으로 쭉 이어지고,
8분음표 반주·셰이커·우드블록·썰매 방울·새소리(2.7~5kHz)가 쉬지 않고 울렸다.
- 멜로디: 음과 리듬은 그대로, 한 옥타브 낮게 (기본 바탕음 1kHz 아래)
- 템포: 72~88 BPM (예전 96~120)
- 음색: 일렉트릭 피아노·말랑한 마림바·오르골·플루트·비브라폰처럼 둥근 소리.
  어택은 10ms 이상(플루트는 90ms), 끝은 길고 부드럽게
- 반주: 8분음표 대신 4분음표, 가운데 부분은 더 성기게. 화음은 천천히 커지는 따뜻한 패드
- 타악기: 셰이커·우드블록·방울·새소리를 모두 빼고, 여름·상점·봄만 아주 작은 부드러운 북(낮은 음)
- 잔향: 조금 길게(1.8~2.2초), 마지막에 3.4kHz 저역 통과로 높은 소리를 둥글게
- 음량: -26 LUFS (예전 -20). 앱 볼륨 0.3(웹 0.32)을 곱하면 목소리(-16 LUFS)보다 약 20dB 작다
- 이음매: 예전처럼 원형 처리(끝에서 넘친 울림을 처음에 겹침, 원형 잔향·필터)라 반복할 때 끊김이 없다
"""

import math
import os
import random
import subprocess
import tempfile
import wave

import numpy as np
from scipy.signal import butter, lfilter

SR = 44100
LUFS_TARGET = -26.0
MP3_QUALITY = "5"  # 모노 VBR. 부드러운 소리라 이 정도로 충분하다
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio", "music")

NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def _t(n):
    return np.arange(n) / SR


def _attack(t, sec):
    """끝이 둥근 어택 (클릭 없음)"""
    x = np.clip(t / max(sec, 1e-4), 0, 1)
    return 0.5 - 0.5 * np.cos(np.pi * x)


def _gate(t, dur, rel):
    """음 길이만큼 유지하고 rel초 동안 부드럽게 끝낸다"""
    x = np.clip((dur + rel - t) / rel, 0, 1)
    return 0.5 - 0.5 * np.cos(np.pi * x)


def _sin(f, t, ph=0.0):
    """높은 배음(4kHz 위)은 아예 만들지 않는다"""
    if f > 4000:
        return 0.0
    return np.sin(2 * np.pi * f * t + ph)


# ---------------- 악기 (v4: 둥글고 부드러운 소리) ----------------

def epiano(f, dur, vel=1.0):
    """일렉트릭 피아노: 사인에 약한 FM으로 따뜻한 색, 밝기는 금방 줄고 울림은 길게"""
    n = int(SR * (dur + 1.8))
    t = _t(n)
    idx = 0.55 * vel * np.exp(-t / 0.3)
    s = np.sin(2 * np.pi * f * t + idx * np.sin(2 * np.pi * f * t))
    s += 0.1 * _sin(2 * f, t) * np.exp(-t / 0.5)
    env = _attack(t, 0.02) * np.exp(-t / 1.6) * _gate(t, dur + 0.3, 0.9)
    return s * env


def soft_marimba(f, dur, vel=1.0):
    """말랑한 털실 채로 친 마림바: 높은 배음은 아주 작고 빨리 사라진다"""
    n = int(SR * (dur + 1.4))
    t = _t(n)
    dec = float(np.clip(0.7 * (262 / f) ** 0.5, 0.35, 1.1))
    s = (np.sin(2 * np.pi * f * t) * np.exp(-t / dec)
         + 0.05 * vel * _sin(3.93 * f, t) * np.exp(-t / 0.05)
         + 0.06 * _sin(2 * f, t) * np.exp(-t / (dec * 0.4)))
    return s * _attack(t, 0.02) * _gate(t, dur + 0.5, 0.8)


def music_box(f, dur, vel=1.0):
    """낮은 오르골: 맑지만 가운데 음역, 반짝임 배음은 작게"""
    n = int(SR * (dur + 1.8))
    t = _t(n)
    s = (np.sin(2 * np.pi * f * t) * np.exp(-t / 1.3)
         + 0.12 * vel * _sin(3.0 * f, t) * np.exp(-t / 0.15)
         + 0.08 * _sin(2.0 * f, t) * np.exp(-t / 0.5)
         + 0.12 * np.sin(2 * np.pi * f * 1.002 * t) * np.exp(-t / 1.0))
    return s * _attack(t, 0.018) * _gate(t, dur + 0.6, 1.0)


def flute(f, dur, vel=1.0):
    """부드러운 플루트: 천천히 부풀어 오르는 사인, 아주 작은 숨소리와 늦은 비브라토"""
    rel = 0.3
    n = int(SR * (dur + rel + 0.05))
    t = _t(n)
    depth = 2 ** (6 / 1200) - 1
    ramp = np.clip((t - 0.3) / 0.4, 0, 1)
    ph = 2 * np.pi * np.cumsum(f * (1 + depth * ramp * np.sin(2 * np.pi * 4.5 * t))) / SR
    s = np.sin(ph) + 0.1 * np.sin(2 * ph) + 0.02 * np.sin(3 * ph)
    r = np.random.default_rng(int(f * 10) + int(dur * 1000))
    b, a = butter(2, [f / (SR / 2), min(2.5 * f, 3000) / (SR / 2)], btype="band")
    s += 0.025 * lfilter(b, a, r.uniform(-1, 1, n))
    env = _attack(t, 0.09) * _gate(t, dur * 0.96, rel) * (0.9 + 0.1 * vel)
    return s * env


def vibes(f, dur, vel=1.0):
    """비브라폰: 사인에 느린 떨림(트레몰로), 금속 배음 한 줄은 작게"""
    n = int(SR * (dur + 1.8))
    t = _t(n)
    s = (np.sin(2 * np.pi * f * t)
         + 0.06 * vel * _sin(4.0 * f, t) * np.exp(-t / 0.08))
    trem = 1 - 0.12 * (0.5 - 0.5 * np.cos(2 * np.pi * 3.5 * t))
    env = _attack(t, 0.02) * np.exp(-t / 1.5) * _gate(t, dur + 0.4, 1.0) * trem
    return s * env


def harp(f, dur, vel=1.0):
    """반주용 하프: 둥근 튕김"""
    n = int(SR * (dur + 1.4))
    t = _t(n)
    s = (np.sin(2 * np.pi * f * t) * np.exp(-t / 1.0)
         + 0.2 * _sin(2 * f, t) * np.exp(-t / 0.35)
         + 0.05 * _sin(3 * f, t) * np.exp(-t / 0.15))
    return s * _attack(t, 0.018) * _gate(t, dur + 0.5, 0.8) * (0.85 + 0.15 * vel)


def warm_pad(freqs, dur):
    """따뜻한 패드: 살짝 어긋난 사인 두 줄, 천천히 커지고 천천히 사라진다"""
    rel = 1.0
    n = int(SR * (dur + rel + 0.05))
    t = _t(n)
    out = np.zeros(n)
    for f in freqs:
        for det, ph in ((-0.0025, 0.0), (0.0025, 1.3)):
            ff = f * (1 + det)
            out += np.sin(2 * np.pi * ff * t + ph) + 0.12 * _sin(2 * ff, t, ph) + 0.03 * _sin(3 * ff, t, ph)
    e = _attack(t, 0.6) * _gate(t, dur, rel)
    return out * e / (2 * len(freqs))


def round_bass(f, dur):
    """둥근 사인 베이스: 부드럽게 들어오고 부드럽게 끝난다"""
    rel = 0.3
    n = int(SR * (dur + rel + 0.05))
    t = _t(n)
    s = np.sin(2 * np.pi * f * t) + 0.15 * np.sin(4 * np.pi * f * t)
    e = _attack(t, 0.04) * _gate(t, dur * 0.9, rel) * (0.8 + 0.2 * np.exp(-t / 0.3))
    return s * e


def felt_drum():
    """아주 작은 낮은 북 (펠트 채, 딱 소리 없음)"""
    n = int(SR * 0.45)
    t = _t(n)
    f = 58 + 22 * np.exp(-t / 0.06)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * np.exp(-t / 0.16) * _attack(t, 0.02)


def soft_bell(f):
    """겨울: 멀리서 들리는 낮은 종 (가끔, 작게)"""
    n = int(SR * 4.0)
    t = _t(n)
    s = (np.sin(2 * np.pi * f * t) * np.exp(-t / 1.8)
         + 0.3 * _sin(2.0 * f, t) * np.exp(-t / 0.9)
         + 0.1 * _sin(3.0 * f, t) * np.exp(-t / 0.4))
    return s * _attack(t, 0.02)


# ---------------- 작곡 (첫 버전 그대로) ----------------

SCALE = [0, 2, 4, 5, 7, 9, 11]


def chord_tones(root_deg):
    return [SCALE[(root_deg + k) % 7] + 12 * ((root_deg + k) // 7) for k in (0, 2, 4)]


def compose(seed, key, prog, rhythms, octave=72):
    """16마디 멜로디: A(4) A'(4) B(4) A''(4). 강박은 화음음, 약박은 음계 이웃음."""
    rng = random.Random(seed)
    tonic = NOTE[key]

    def bar_melody(chord_deg, rhythm, prev):
        notes = []
        tones = chord_tones(chord_deg)
        pos = 0
        for i, d in enumerate(rhythm):
            strong = pos % 4 == 0
            if strong or rng.random() < 0.55:
                cand = [t + o for t in tones for o in (0, 12, -12)]
            else:
                cand = [s + o for s in SCALE for o in (0, 12, -12)]
            cand = [c for c in cand if -3 <= c <= 16]
            # 앞 음과 가까운 음 위주 (노래하듯 매끄럽게)
            cand.sort(key=lambda c: abs(c - prev) + rng.random() * 3)
            c = cand[0] if rng.random() < 0.7 else cand[min(1, len(cand) - 1)]
            if c == prev and rng.random() < 0.6 and len(cand) > 1:
                c = cand[1]
            notes.append((c, d))
            prev = c
            pos += d
        return notes, prev

    phrase_a, prev = [], 4
    for b in range(4):
        m, prev = bar_melody(prog[b], rhythms[b % len(rhythms)], prev)
        phrase_a.append(m)
    phrase_b, prev2 = [], 7
    for b in range(4):
        m, prev2 = bar_melody(prog[4 + b], rhythms[(b + 2) % len(rhythms)], prev2)
        phrase_b.append(m)

    def end_on_tonic(bar):
        bar = list(bar)
        c, d = bar[-1]
        bar[-1] = (0 if abs(c) < abs(c - 12) else 12, d)
        return bar

    a2 = phrase_a[:3] + [end_on_tonic(phrase_a[3])]
    a3 = phrase_a[:2] + [phrase_b[2], end_on_tonic(phrase_a[3])]
    bars = phrase_a + a2 + phrase_b + a3
    return [[(octave + tonic + c, d) for c, d in bar] for bar in bars]


# ---------------- 화성 ----------------

def pad_voicing(key_tonic, deg, prev, lo=53, hi=76, seventh=False):
    """화음 음들을 앞 화음과 가장 가깝게 이어지는 자리로 놓는다"""
    rel = chord_tones(deg)
    if seventh:
        rel = rel + [SCALE[(deg + 6) % 7] + 12 * ((deg + 6) // 7)]
    pcs = [(key_tonic + r) % 12 for r in rel]
    best, best_cost = None, 1e9
    for start in range(lo, lo + 12):
        for rot in range(len(pcs)):
            order = pcs[rot:] + pcs[:rot]
            v, cur = [], start - 1
            for pc in order:
                cur += 1
                while cur % 12 != pc:
                    cur += 1
                v.append(cur)
            if v[0] < lo or v[-1] > hi:
                continue
            if prev:
                cost = sum(min(abs(x - y) for y in prev) for x in v)
                cost += 0.3 * abs(np.mean(v) - 64)
            else:
                cost = abs(np.mean(v) - 64)
            if cost < best_cost:
                best, best_cost = v, cost
    return best


# ---------------- 소리 처리 (원형: 반복 이음매가 생기지 않게) ----------------

def circ_filter(x, b, a):
    """한 바퀴를 미리 돌려 필터 상태를 맞춘 뒤 적용 → 끝과 처음이 이어진다"""
    return lfilter(b, a, np.concatenate([x, x]))[len(x):]


def make_ir(rt60=1.5, seed=1):
    rng = np.random.default_rng(seed)
    n = int(SR * rt60 * 1.3)
    t = _t(n)
    noise = rng.standard_normal(n)
    b, a = butter(1, 3500 / (SR / 2))
    late = lfilter(b, a, noise) * np.exp(-6.9 * t / rt60)
    pre = int(0.018 * SR)
    ir = np.zeros(n + pre)
    ir[pre:] = late * _attack(t, 0.03)
    for ms, g in ((11, .5), (19, .4), (29, .35), (41, .25)):
        ir[int(ms / 1000 * SR)] += g * rng.choice([-1, 1]) * 3
    return ir / np.sqrt(np.sum(ir ** 2))


def circ_reverb(x, ir):
    """원형 합성곱: 끝의 잔향이 그대로 처음으로 이어진다"""
    n = len(x)
    return np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)


def _kweight(x, sr=SR):
    """ITU-R BS.1770 K-가중 필터"""
    f0, g, q = 1681.974450955533, 3.999843853973347, 0.7071752369554196
    k = math.tan(math.pi * f0 / sr)
    vh = 10 ** (g / 20)
    vb = vh ** 0.4996667741545416
    a0 = 1 + k / q + k * k
    b1 = [(vh + vb * k / q + k * k) / a0, 2 * (k * k - vh) / a0, (vh - vb * k / q + k * k) / a0]
    a1 = [1, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0]
    f0, q = 38.13547087602444, 0.5003270373238773
    k = math.tan(math.pi * f0 / sr)
    a0 = 1 + k / q + k * k
    a2 = [1, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0]
    return lfilter([1, -2, 1], a2, lfilter(b1, a1, x))


def lufs(x, sr=SR, loop=True):
    """통합 음량 (게이트 포함, 모노)"""
    y = _kweight(np.concatenate([x, x]), sr)[len(x):] if loop else _kweight(x, sr)
    blk, hop = int(0.4 * sr), int(0.1 * sr)
    ms = np.array([np.mean(y[i:i + blk] ** 2) for i in range(0, max(1, len(y) - blk), hop)])
    lk = -0.691 + 10 * np.log10(ms + 1e-12)
    ms = ms[lk > -70]
    rel = -0.691 + 10 * np.log10(np.mean(ms)) - 10
    lk = -0.691 + 10 * np.log10(ms + 1e-12)
    return -0.691 + 10 * np.log10(np.mean(ms[lk > rel]))


def soft_limit(x, ceil):
    """천장 근처만 부드럽게 눌러 준다 (샘플 단위, 시간에 따라 변하지 않음)"""
    thr = ceil * 0.75
    a = np.abs(x)
    over = a > thr
    y = x.copy()
    y[over] = np.sign(x[over]) * (thr + (ceil - thr) * np.tanh((a[over] - thr) / (ceil - thr)))
    return y


def write_wav(path, x):
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype(np.int16).tobytes())


def ffmpeg_lufs(path):
    r = subprocess.run(["ffmpeg", "-hide_banner", "-i", path, "-af", "ebur128", "-f", "null", "-"],
                       capture_output=True, text=True).stderr
    summary = r[r.rindex("Summary:"):]
    return float(summary.split("I:")[1].split("LUFS")[0])


# ---------------- 곡 만들기 ----------------

def render(name, *, key, bpm, prog, rhythms, lead, seed, swing=0.0,
           arp=harp, pulse=False, bass="sustain", extras=(), rt60=1.8):
    rng = np.random.default_rng(seed)
    beat = 60 / bpm
    eighth = beat / 2
    bars = 16
    bar_len = beat * 4
    total = int(round(SR * bar_len * bars))
    layers = {k: np.zeros(total + SR * 5) for k in ("lead", "arp", "pad", "bass", "perc")}

    def put(layer, sig, t, g):
        buf = layers[layer]
        i = int(round(t * SR))
        m = min(len(sig), len(buf) - i)
        buf[i:i + m] += sig[:m] * g

    def when(slot):  # 8분음표 위치 → 초 (스윙)
        t = slot * eighth
        if swing and slot % 2 == 1:
            t += eighth * swing
        return t

    full_prog = prog * 2
    # 첫 버전과 같은 멜로디, 한 옥타브 낮게 (예전 octave=72 → 60)
    melody = compose(seed, key, full_prog, rhythms, octave=60)
    tonic = NOTE[key]

    def bass_note(deg):
        m = 36 + tonic + chord_tones(deg)[0]
        while m < 40:
            m += 12
        while m > 51:
            m -= 12
        return m

    voicing = None
    for b in range(bars):
        t0 = b * bar_len
        deg = full_prog[b]
        tones = chord_tones(deg)
        section_b = 8 <= b < 12

        # 화음 패드 (ii·V는 7음 더하기), 가운데 음역
        voicing = pad_voicing(tonic, deg, voicing, lo=50, hi=69, seventh=deg in (1, 4))
        put("pad", warm_pad([hz(m) for m in voicing], bar_len), t0, 1.0)

        # 베이스: 길게 이어지거나(sustain) 1·3박에 부드럽게(step)
        root = bass_note(deg)
        fifth = root + 7 if root + 7 <= 55 else root - 5
        if bass == "step":
            pat = [(0, root, 4), (4, fifth if b % 2 == 0 else root, 4)]
        else:
            pat = [(0, root, 8)]
        for slot, m, d in pat:
            put("bass", round_bass(hz(m), eighth * d), t0 + when(slot), 1.0)

        # 분산 화음: 4분음표, 가운데 부분은 두 번만 (C4~C5 음역)
        apat = [0, 2, 1, 2]
        for k, p in enumerate(apat):
            if section_b and k % 2 == 1:
                continue
            f = hz(60 + tonic + tones[p])
            put("arp", arp(f, beat, vel=0.6), t0 + when(2 * k), 0.9 if k == 0 else 0.7)

        # 멜로디
        slot = 0
        for m, d in melody[b]:
            vel = 1.0 if slot % 4 == 0 else 0.8
            sig = lead(hz(m), eighth * d, vel)
            put("lead", sig, t0 + when(slot) + rng.uniform(0, 0.004), 0.85 + 0.15 * vel)
            slot += d

        # 아주 작은 낮은 북: 마디 첫 박 (가운데 부분은 쉼)
        if pulse and not section_b:
            put("perc", felt_drum(), t0, 1.0)
            put("perc", felt_drum(), t0 + 2 * beat, 0.6)

        # 겨울: 네 마디마다 멀리서 낮은 종
        if "bells" in extras and b % 4 == 0:
            put("arp", soft_bell(hz(60 + tonic)), t0, 0.7)

    # 끝에서 넘친 울림을 처음에 겹쳐 끊김 없이 반복
    def fold(x):
        y = x[:total].copy()
        y[: len(x) - total] += x[total:]
        return y

    L = {k: fold(v) for k, v in layers.items()}

    def rms(x):
        return np.sqrt(np.mean(x ** 2)) + 1e-12

    # 층별 크기 (멜로디 기준 dB)
    level = {"lead": 0, "arp": -10, "pad": -13, "bass": -11, "perc": -24}
    norm = {k: L[k] / rms(L[k]) * 10 ** (level[k] / 20) for k in L if np.any(L[k])}
    dry = sum(norm.values())
    send = sum(norm[k] * s for k, s in
               (("lead", .5), ("arp", .6), ("pad", .6), ("perc", .1), ("bass", .1)) if k in norm)
    # 부드러운 방 울림 (원형 합성곱이라 이음매가 없다)
    mix = dry + 0.28 * circ_reverb(send, make_ir(rt60, seed))

    # 마무리 EQ: 아주 낮은 소리를 덜고, 높은 소리는 3.4kHz부터 둥글게 깎는다
    b, a = butter(2, 40 / (SR / 2), btype="high")
    mix = circ_filter(mix, b, a)
    b, a = butter(2, 3400 / (SR / 2))
    mix = circ_filter(mix, b, a)

    # 음량 맞추기: 시간에 따라 변하지 않는 고정 배율 (이음매가 그대로 이어진다)
    mix *= 10 ** ((LUFS_TARGET - lufs(mix)) / 20)
    mix = soft_limit(mix, 10 ** (-6.0 / 20))
    mix *= 10 ** ((LUFS_TARGET - lufs(mix)) / 20)

    os.makedirs(OUT, exist_ok=True)
    fd, wav = tempfile.mkstemp(suffix=".wav")
    os.close(fd)
    write_wav(wav, mix)
    # ffmpeg(EBU R128) 측정값에 한 번 더 맞춘다 (재는 방법에 따른 작은 차이 보정)
    mix *= 10 ** ((LUFS_TARGET - ffmpeg_lufs(wav)) / 20)
    write_wav(wav, mix)
    mp3 = os.path.join(OUT, f"{name}.mp3")
    subprocess.run(
        ["ffmpeg", "-y", "-loglevel", "error", "-i", wav,
         "-ar", "44100", "-ac", "1", "-c:a", "libmp3lame", "-q:a", MP3_QUALITY, mp3],
        check=True,
    )
    if os.environ.get("KEEP_WAV"):
        os.replace(wav, os.path.join(os.environ["KEEP_WAV"], f"{name}.wav"))
    else:
        os.remove(wav)
    print(f"{name:7s} {bpm}BPM {total / SR:5.1f}s {os.path.getsize(mp3) // 1024}KB "
          f"{lufs(mix):.1f} LUFS peak {20 * np.log10(np.max(np.abs(mix))):.1f} dBFS")


if __name__ == "__main__":
    # 리듬: 8분음표 단위 길이 목록 (한 마디 = 8) — 첫 버전 그대로
    bouncy = [[1, 1, 2, 1, 1, 2], [2, 1, 1, 2, 2], [1, 1, 1, 1, 2, 2], [2, 2, 1, 1, 2]]
    island = [[1, 2, 1, 2, 2], [2, 1, 2, 1, 2], [1, 1, 2, 2, 2], [3, 1, 2, 2]]
    gentle = [[2, 2, 2, 2], [3, 1, 2, 2], [2, 1, 1, 4], [2, 2, 4]]
    jingly = [[2, 2, 2, 2], [1, 1, 2, 2, 2], [2, 2, 1, 1, 2], [2, 2, 4]]
    # 화음 진행 (음계 도수: 0=I 3=IV 4=V 5=vi 1=ii)
    # 봄: 밝은 C장조, 말랑한 마림바 + 하프
    render("spring", key="C", bpm=84, prog=[0, 4, 5, 3, 0, 4, 3, 4],
           rhythms=bouncy, lead=soft_marimba, seed=11, arp=harp, pulse=True, bass="step")
    # 여름: F장조, 비브라폰 + 마림바 반주, 작은 북
    render("summer", key="F", bpm=88, prog=[0, 3, 4, 0, 5, 3, 1, 4],
           rhythms=island, lead=vibes, seed=23, arp=soft_marimba, pulse=True, bass="step")
    # 가을: 따뜻한 G장조, 플루트 + 하프, 흔들리는 박자
    render("autumn", key="G", bpm=72, prog=[0, 5, 3, 4, 0, 5, 1, 4],
           rhythms=gentle, lead=flute, seed=37, swing=0.33, arp=harp)
    # 겨울: D장조, 낮은 오르골 + 하프 + 멀리서 종
    render("winter", key="D", bpm=76, prog=[0, 3, 0, 4, 5, 3, 1, 4],
           rhythms=jingly, lead=music_box, seed=41, arp=harp, extras=("bells",), rt60=2.2)
    # 대기화면: 일렉트릭 피아노, 가장 차분하게
    render("home", key="F", bpm=72, prog=[0, 5, 3, 4, 0, 5, 3, 4],
           rhythms=gentle, lead=epiano, seed=53, arp=harp, rt60=2.2)
    # 상점: 마림바 + 일렉트릭 피아노 반주, 살짝 통통
    render("shop", key="G", bpm=84, prog=[0, 3, 4, 0, 5, 1, 4, 0],
           rhythms=bouncy, lead=soft_marimba, seed=67, arp=epiano, pulse=True, bass="step")
