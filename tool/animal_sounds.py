# 알록달록 꼬마 놀이터 - 캐릭터를 누르면 나는 진짜 동물 소리 만들기 (assets/audio/animals/<id>_<1|2>.mp3)
#
# 원본: Wikimedia Commons 의 퍼블릭 도메인·CC0 녹음만 쓴다 (파일·작가·라이선스·자른 곳은
#       assets/licenses/animal_sounds_sources.txt). 원본 파일은 저장소에 넣지 않는다.
# 사용: python3 tool/animal_sounds.py <원본 폴더> [id ...]
#       원본 폴더에는 아래 RECIPES 의 src 이름(확장자 빼고)으로 받은 파일이 있어야 한다.
# 처리: 자르기 → (공룡·용) 음높이 내리기·느리게·겹치기 → 잡음 줄이기 → 저역(80~140Hz 아래)·고역(4~6kHz 위) 깎기
#       → 부드러운 시작(30~80ms)·끝(150~250ms) → -19 LUFS, 최대 -3 dBFS → mp3 44.1kHz 모노 96kbps.
# 아이(만 3~4세)가 놀라지 않게: 짧게(0.6~1.5초), 시작을 부드럽게, 큰 울음은 작게, 휴대폰 스피커가
# 찌그러지지 않게 아주 낮은 소리는 깎는다.
# 필요: python3 (numpy, scipy), ffmpeg.  음량 재기는 tool/voice/child_voice.py 를 쓴다.
import os
import subprocess
import sys
import tempfile

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(HERE, "voice"))
import child_voice as cv  # noqa: E402  loudness(), normalize()

SR = 44100
OUT = os.path.join(REPO, "assets", "audio", "animals")
TARGET_LUFS = -19.0
PEAK_DB = -3.0


def L(src, ss, t, semi=0.0, tempo=1.0, gain=0.0, at=0.0, af=""):
    """겹 하나: 원본 src 의 ss초부터 t초, semi 반음 (+속도 같이), tempo 배 빠르기, gain dB, at초 뒤에 시작"""
    return dict(src=src, ss=ss, t=t, semi=semi, tempo=tempo, gain=gain, at=at, af=af)


def R(*layers, hp=100, lp=5500, fi=0.04, fo=0.2, nr=0, lufs=TARGET_LUFS, maxlen=1.5, post=""):
    return dict(layers=list(layers), hp=hp, lp=lp, fi=fi, fo=fo, nr=nr, lufs=lufs, maxlen=maxlen, post=post)


# 동물 id(Zodiac 이름) → [소리 1, 소리 2].  src 이름은 원본 파일 (출처 글의 [이름])
RECIPES = {
    # ---- 12지 동물: 진짜 울음 (짧게 자르고 다듬기만) ----
    "rat": [  # 쥐 대신 같은 설치류 기니피그의 찍찍 소리를 조금 높여서
        R(L("gpig_happy", 1.85, 0.7, semi=7), hp=300, lp=6000),
        R(L("gpig_wheek", 0.9, 0.75, semi=3), hp=300, lp=6000, fo=0.15),
    ],
    "ox": [  # 소와 같은 소과(들소)의 울음을 조금 높여 "음매"처럼
        R(L("bison_wav", 0.15, 1.6, semi=3, tempo=1.15), hp=120, lp=4500, fi=0.08, fo=0.3),
        R(L("bison_wav", 2.8, 0.75, semi=4), hp=120, lp=4500, fi=0.06),
    ],
    "tiger": [  # 무섭지 않게: 호랑이 그르릉을 짧게 잘라 높은 소리를 깎고 작게
        R(L("tiger", 23.4, 0.9), hp=150, lp=3500, fi=0.15, fo=0.35, nr=8, lufs=-22, maxlen=1.0),
        R(L("tiger", 16.64, 0.6, semi=2), hp=150, lp=3500, fi=0.1, fo=0.25, nr=8, lufs=-22, maxlen=0.8),
    ],
    "rabbit": [  # 토끼가 코로 내는 작은 꾹꾹·끽 소리
        R(L("rabbit", 20.2, 1.3), hp=300, lp=5000, fi=0.03, fo=0.2, nr=12, lufs=-21),
        R(L("rabbit", 33.0, 1.3), hp=300, lp=5000, fi=0.03, fo=0.2, nr=12, lufs=-21),
    ],
    "dragon": [  # 친근한 용: 사자 울음을 낮추고 느리게 + 부드러운 불꽃 바람 소리
        R(L("lion", 0.55, 1.2, semi=-5, tempo=0.9), L("fire_whoosh", 0.2, 1.3, gain=-9, at=0.05),
          hp=130, lp=3000, fi=0.2, fo=0.4, lufs=-20),
        R(L("fire_whoosh", 0.2, 1.2, gain=-4), L("lion", 5.0, 1.1, semi=-6, tempo=0.95, gain=-6, at=0.15),
          hp=130, lp=3000, fi=0.2, fo=0.4, lufs=-20),
    ],
    "monkey": [  # 원숭이(시아망 긴팔원숭이)의 우우 소리
        R(L("siamang", 2.0, 1.3), hp=200, lp=5000, fi=0.04, fo=0.25),
        R(L("siamang", 14.2, 1.4), hp=200, lp=5000, fi=0.06, fo=0.3),
    ],
    "horse": [
        R(L("horse_a", 0.1, 1.45), hp=150, lp=5000),
        R(L("horse_a", 0.1, 1.0, semi=1, tempo=1.1), hp=150, lp=5000),
    ],
    "sheep": [
        R(L("sheep_a", 0.6, 1.05), hp=150, lp=5500),
        R(L("sheep_a", 5.6, 1.5, tempo=1.05), hp=150, lp=5500),
    ],
    "rooster": [
        R(L("rooster_b", 2.65, 1.5), hp=200, lp=5500, fo=0.25),
        R(L("hen_a", 4.3, 1.5), hp=200, lp=5000),
    ],
    "dog": [
        R(L("dog_a", 0.0, 1.1), hp=150, lp=5000, fi=0.02),
        R(L("dog_a", 11.1, 1.2), hp=150, lp=5000, fi=0.02),
    ],
    "snake": [  # 쉬이익: 고양이가 내는 쉿 소리(바람 소리만 남기고 낮은 소리는 뺌)
        R(L("cat_hiss", 1.3, 0.75), hp=1200, lp=6000, fi=0.08, fo=0.25, nr=10),
        R(L("cat_hiss", 1.3, 0.75, semi=-2, tempo=0.75), hp=1000, lp=5500, fi=0.1, fo=0.3, nr=10),
    ],
    "pig": [  # 새끼 돼지 꽥꽥을 조금 낮춰 꿀꿀에 가깝게
        R(L("piglet", 0.45, 0.95, semi=-4), hp=150, lp=4500),
        R(L("piglet", 0.45, 0.6, semi=-7), hp=150, lp=4000),
    ],
    # ---- 공룡: 진짜 동물 녹음을 낮추고·느리게·겹쳐서 (무섭지 않게 짧고 부드럽게) ----
    "trex": [  # 악어 울음(아주 낮음)을 조금 올려 휴대폰에서도 들리게 + 사자 울음을 낮춰 살짝
        R(L("alligator_bellow2", 1.0, 1.3, semi=5), L("lion", 0.6, 1.5, semi=-6, tempo=1.1, gain=-10),
          hp=140, lp=3500, fi=0.12, fo=0.35),
        R(L("alligator_bellow2", 5.0, 1.3, semi=7, tempo=1.1), hp=140, lp=3500, fi=0.1, fo=0.3),
    ],
    "triceratops": [  # 들소 콧김·울음을 낮춰서
        R(L("bison_wav", 2.8, 0.75, semi=-5, tempo=1.2), hp=130, lp=3500, fi=0.06),
        R(L("bison_wav", 0.15, 1.2, semi=-4, tempo=1.25), hp=130, lp=3500, fi=0.08, fo=0.3),
    ],
    "stegosaurus": [  # 코끼리 나팔 소리를 많이 낮춰 부드럽게
        R(L("elephant", 0.12, 0.8, semi=-8), hp=130, lp=3000, fi=0.1, fo=0.3),
        R(L("geese_loud", 4.6, 0.7, semi=-10), hp=130, lp=3200, fi=0.06, fo=0.25),
    ],
    "brachiosaurus": [  # 목 긴 공룡: 깊은 "뿌우~" (코끼리·엘크 울음을 아주 낮게)
        R(L("elephant", 0.12, 0.8, semi=-12, tempo=0.9), hp=120, lp=2500, fi=0.15, fo=0.4, maxlen=1.5),
        R(L("elk_bellow", 0.4, 1.2, semi=-15), L("elephant", 0.12, 0.8, semi=-14, tempo=0.85, gain=-4),
          hp=120, lp=2200, fi=0.2, fo=0.4),
    ],
    "ankylosaurus": [  # 낮은 끙 소리: 들소 + 새끼 돼지를 아주 낮게
        R(L("bison_wav", 2.8, 0.6, semi=-7, tempo=1.3), hp=130, lp=3000, fi=0.05),
        R(L("piglet", 0.45, 0.6, semi=-12, tempo=1.2), hp=130, lp=2800, fi=0.05),
    ],
    "pteranodon": [  # 하늘 공룡: 갈매기 끼약
        R(L("gull1", 0.08, 0.6, semi=-3), hp=400, lp=5500, fi=0.02),
        R(L("gull2", 0.05, 0.75, semi=-3), hp=400, lp=5500, fi=0.03),
    ],
    "parasaurolophus": [  # 볏이 나팔 같은 오리주둥이 공룡: 엘크 울음을 낮춰 나팔처럼
        R(L("elk_bellow", 0.4, 1.3, semi=-7), hp=130, lp=3500, fi=0.1, fo=0.35),
        R(L("elk", 0.75, 0.9, semi=-12, tempo=1.2), L("elk_bellow", 2.2, 0.8, semi=-9, gain=-6),
          hp=130, lp=3500, fi=0.1, fo=0.3),
    ],
    "pachycephalosaurus": [  # 박치기 공룡: 칠면조 꾸르륵을 낮춰 짧게
        R(L("turkey", 0.05, 0.6, semi=-6), hp=150, lp=3500, fi=0.02),
        R(L("turkey", 4.35, 0.6, semi=-8), hp=150, lp=3500, fi=0.02),
    ],
    "velociraptor": [  # 작고 빠른 공룡: 칠면조·두루미 소리
        R(L("turkey", 0.05, 0.9, semi=-1, tempo=1.2), hp=250, lp=5000, fi=0.02),
        R(L("crane", 8.6, 0.8, semi=-2), hp=250, lp=5000, fi=0.03),
    ],
    "spinosaurus": [  # 물가 공룡: 악어 울음 + 두루미
        R(L("alligator_bellow2", 9.0, 1.3, semi=8, tempo=1.2), L("crane", 8.6, 0.8, semi=-7, gain=-8, at=0.1),
          hp=140, lp=3500, fi=0.1, fo=0.3),
        R(L("crane", 9.6, 1.0, semi=-6), hp=150, lp=4000, fi=0.05),
    ],
    "iguanodon": [  # 순한 초식 공룡: 들소의 작은 울음을 살짝 낮게, 작게
        R(L("bison_wav", 2.8, 0.7, semi=-2), hp=130, lp=3500, fi=0.08, lufs=-20),
        R(L("geese_loud", 3.55, 0.5, semi=-9), hp=130, lp=3500, fi=0.05, lufs=-20),
    ],
    "dilophosaurus": [  # 목도리 공룡: 방울뱀 딸랑 + 칠면조
        R(L("turkey", 4.35, 0.8, semi=2), L("rattlesnake", 1.0, 0.6, gain=-10), hp=250, lp=5000, fi=0.03),
        R(L("rattlesnake", 1.0, 0.7), hp=1000, lp=5500, fi=0.1, fo=0.25, lufs=-21),
    ],
}


def find_src(raw, name):
    for f in os.listdir(raw):
        if os.path.splitext(f)[0] == name:
            return os.path.join(raw, f)
    raise FileNotFoundError(name)


def decode(path, ss, t):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-ss", str(ss), "-t", str(t), "-i", path, "-ac", "1",
                          "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64)


def ff(y, chain):
    """numpy 소리에 ffmpeg 필터 줄을 건다"""
    if not chain:
        return y
    p = subprocess.run(["ffmpeg", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                        "-af", chain, "-ar", str(SR), "-ac", "1", "-f", "f32le", "-"],
                       input=y.astype(np.float32).tobytes(), capture_output=True, check=True).stdout
    return np.frombuffer(p, np.float32).astype(np.float64)


def layer(raw, l):
    y = decode(find_src(raw, l["src"]), l["ss"], l["t"])
    chain = []
    if l["semi"]:
        r = 2 ** (l["semi"] / 12)
        chain += [f"asetrate={int(SR * r)}", f"aresample={SR}"]
    tempo = l["tempo"]
    while tempo < 0.5:
        chain.append("atempo=0.5")
        tempo /= 0.5
    if abs(tempo - 1) > 1e-3:
        chain.append(f"atempo={tempo:.4f}")
    if l["af"]:
        chain.append(l["af"])
    y = ff(y, ",".join(chain))
    y = y / (np.max(np.abs(y)) + 1e-9) * 10 ** (l["gain"] / 20)
    y = fade(y.copy(), 0.01, 0.08)  # 겹마다 끝이 뚝 끊기지 않게
    return np.concatenate([np.zeros(int(l["at"] * SR)), y])


def fade(y, fi, fo):
    n_in, n_out = int(fi * SR), int(fo * SR)
    if n_in:
        y[:n_in] *= 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, n_in))
    if n_out:
        y[-n_out:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, n_out))
    return y


def trim(y, db=-40):
    """앞뒤 조용한 곳 자르기 (최대값 대비 db 아래)"""
    hop = int(SR * 0.01)
    n = len(y) // hop
    rms = np.sqrt(np.mean(y[: n * hop].reshape(n, hop) ** 2, axis=1) + 1e-12)
    on = np.where(20 * np.log10(rms / rms.max()) > db)[0]
    if not len(on):
        return y
    return y[max(0, on[0] - 2) * hop: min(n, on[-1] + 3) * hop]


def render(raw, rec):
    parts = [layer(raw, l) for l in rec["layers"]]
    n = max(len(p) for p in parts)
    y = sum(np.pad(p, (0, n - len(p))) for p in parts)
    chain = []
    if rec["nr"]:
        chain.append(f"afftdn=nr={rec['nr']}:nf=-40")
    chain += [f"highpass=f={rec['hp']}:poles=2", f"lowpass=f={rec['lp']}:poles=2",
              f"lowpass=f={rec['lp'] * 1.4:.0f}:poles=2"]
    if rec["post"]:
        chain.append(rec["post"])
    y = trim(ff(y, ",".join(chain)))
    y = y[: int(rec["maxlen"] * SR)]
    y = fade(y.copy(), rec["fi"], rec["fo"])
    y = cv.normalize(y, SR, target=rec["lufs"], peak_db=PEAK_DB)
    return y


def encode(y, path):
    with tempfile.TemporaryDirectory() as d:
        import soundfile as sf
        sf.write(f"{d}/a.wav", y.astype(np.float32), SR, subtype="FLOAT")
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", f"{d}/a.wav", "-ac", "1", "-ar", str(SR),
                        "-b:a", "96k", "-map_metadata", "-1", path], check=True)


def main():
    raw = sys.argv[1]
    only = set(sys.argv[2:])
    os.makedirs(OUT, exist_ok=True)
    for zid, recs in RECIPES.items():
        if only and zid not in only:
            continue
        for i, rec in enumerate(recs, 1):
            y = render(raw, rec)
            path = os.path.join(OUT, f"{zid}_{i}.mp3")
            encode(y, path)
            pk = 20 * np.log10(np.max(np.abs(y)) + 1e-9)
            print(f"{zid}_{i}: {len(y) / SR:.2f}s {cv.loudness(y, SR):.1f} LUFS peak {pk:.1f} dB")


if __name__ == "__main__":
    main()
