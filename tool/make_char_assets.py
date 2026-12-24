"""친구 그림 에셋 만들기: 원본 PNG(투명, 약 1024px)를 앱용 WebP로 바꾼다.

사용: ~/alokdev/tts2-venv/bin/python -I tool/make_char_assets.py [원본 폴더]
  원본 폴더 기본값: ~/alokdev/design_mock/chars/out  (<id>_normal.png, 앉은 그림은 <id>_sit.png)
  결과: assets/chars/<id>.webp, assets/chars/<id>_sit.webp

- 투명하지 않은 부분만 남기고 잘라(trim) 둘레에 작은 여백(PAD)을 둔다.
- 높이 HEIGHT(768px)로 맞추고, 알파를 살린 손실 WebP(QUALITY)로 저장한다.
- 앱의 발 위치 계산(lib/character/friend_art.dart 의 FriendArt.pad)은 PAD / HEIGHT 를 쓴다.
  여기서 PAD·HEIGHT를 바꾸면 그 값도 같이 바꾼다.
"""
import os
import sys

from PIL import Image

# lib/character/zodiac.dart 의 Zodiac 순서
IDS = [
    "rat", "ox", "tiger", "rabbit", "dragon", "snake", "horse", "sheep",
    "monkey", "rooster", "dog", "pig",
    "trex", "triceratops", "stegosaurus", "brachiosaurus", "ankylosaurus",
    "pteranodon", "parasaurolophus", "pachycephalosaurus", "velociraptor",
    "spinosaurus", "iguanodon", "dilophosaurus",
]
HEIGHT = 768
PAD = 12
QUALITY = 88

repo = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser(
    "~/alokdev/design_mock/chars/out")
out_dir = os.path.join(repo, "assets", "chars")
os.makedirs(out_dir, exist_ok=True)


def convert(path, dest):
    im = Image.open(path).convert("RGBA")
    box = im.getchannel("A").getbbox()
    if box is None:
        sys.exit(f"빈 그림: {path}")
    im = im.crop(box)
    inner = HEIGHT - 2 * PAD
    w = max(1, round(im.width * inner / im.height))
    im = im.resize((w, inner), Image.LANCZOS)
    canvas = Image.new("RGBA", (w + 2 * PAD, HEIGHT), (0, 0, 0, 0))
    canvas.paste(im, (PAD, PAD))
    canvas.save(dest, "WEBP", quality=QUALITY, alpha_quality=90, method=6)
    return os.path.getsize(dest)


total, count, sits = 0, 0, []
for cid in IDS:
    normal = os.path.join(src, f"{cid}_normal.png")
    if not os.path.exists(normal):
        sys.exit(f"원본이 없어요: {normal}")
    total += convert(normal, os.path.join(out_dir, f"{cid}.webp"))
    count += 1
    sit = os.path.join(src, f"{cid}_sit.png")
    if os.path.exists(sit):
        total += convert(sit, os.path.join(out_dir, f"{cid}_sit.webp"))
        count += 1
        sits.append(cid)

print(f"친구 그림 {count}개 ({len(IDS)}마리 + 앉은 그림 {len(sits)}개), 합계 {total / 1024:.0f}KB")
print("앉은 그림:", ", ".join(sits))
