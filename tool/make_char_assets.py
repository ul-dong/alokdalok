"""친구 그림 에셋 만들기: 원본 PNG(투명, 약 1024px)를 앱용 WebP로 바꾼다.

사용: ~/alokdev/tts2-venv/bin/python -I tool/make_char_assets.py [chars|decor|all] [원본 폴더]
  chars (기본): 친구 그림
    원본 폴더 기본값: ~/alokdev/design_mock/chars/out  (<id>_normal.png, 앉은 그림은 <id>_sit.png)
    결과: assets/chars/<id>.webp, assets/chars/<id>_sit.webp
  decor: 친구 전용 꾸미기 (2026-12-24 사용자 결정) — 꾸민 모습과 곁 소품
    원본: ~/alokdev/design_mock/items/out/dressed_gemini/<id>.png (꾸민 모습, 앱 색으로 다시 칠한 그림)
          ~/alokdev/design_mock/items/out/side_<id>.png         (곁 소품, 투명·잘라 둠)
          맨몸 그림은 chars 원본 폴더의 <id>_normal.png
    결과: assets/chars/<id>_outfit.webp, assets/items/<id>_side.webp,
          lib/character/friend_decor_data.dart (자리 자료, 자동 생성)
  all: 둘 다

- 투명하지 않은 부분만 남기고 잘라(trim) 둘레에 작은 여백(PAD)을 둔다.
- 높이 HEIGHT(768px)로 맞추고, 알파를 살린 손실 WebP(QUALITY)로 저장한다.
- 앱의 발 위치 계산(lib/character/friend_art.dart 의 FriendArt.pad)은 PAD / HEIGHT 를 쓴다.
  여기서 PAD·HEIGHT를 바꾸면 그 값도 같이 바꾼다.

꾸민 모습 맞추기: 꾸민 그림은 새로 그린 그림이라 맨몸 그림과 크기·자리가 조금 다르다. 모자가 키를 늘리므로
키(bbox 높이)로 맞추면 몸이 작아진다. 그래서 몸 아래쪽(발에서 키의 BAND 만큼, 모자·목 소품이 닿지 않는 곳)의
모양이 가장 잘 겹치는 배율과 가로 자리를 찾고(발 줄은 같게), 맨몸 그림과 같은 px 배율로 저장한다.
앱은 맨몸 그림 자리를 구한 뒤 자료의 사각형(맨몸 그림 px)에 꾸민 그림을 그리므로 입고 벗어도 몸이 뛰지 않는다.

곁 소품 자리 (design_mock/items/dress.py 의 규칙): 높이 = 친구 키의 SIDE_H, 발 왼쪽(꼬리 반대쪽)에
아래를 발 줄에 맞추고, 오른쪽 끝이 발 왼쪽 끝보다 gap 만큼 안으로 들어온다. 친구마다 덮어쓰기는 SIDE_OVERRIDES.
"""
import os
import sys

import numpy as np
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

# 곁 소품 그림 높이 (px). 앱에서 친구 키의 1/3쯤으로 작게 그려지므로 이 정도면 충분하다.
SIDE_HEIGHT = 256
# 곁 소품 높이 = 친구 키(발~머리)의 비율
SIDE_H = 0.32
# 기본 겹침: 소품 오른쪽 끝이 발 왼쪽 끝보다 이만큼(원본 px) 안으로
SIDE_GAP = 30
# design_mock/items/anchors.json 의 side 덮어쓰기 (맨몸 원본 px). x = 소품 가운데, dy = 아래로
SIDE_OVERRIDES = {
    "ox": {"gap": -30},
    "rooster": {"gap": -20},
    "stegosaurus": {"x": 700, "dy": 12},
    "pteranodon": {"x": -60},
    "parasaurolophus": {"gap": -60},
    "spinosaurus": {"gap": -50},
    "velociraptor": {"gap": -30},
    "ankylosaurus": {"x": 1020, "dy": 12},
}
# 꾸민 모습 맞추기: 발에서 위로 키의 이만큼을 비교한다 (모자·목 소품이 닿지 않는 몸 아래쪽)
BAND = 0.42

repo = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
home = os.path.expanduser("~/alokdev/design_mock")
out_dir = os.path.join(repo, "assets", "chars")
item_dir = os.path.join(repo, "assets", "items")
data_path = os.path.join(repo, "lib", "character", "friend_decor_data.dart")


def save_webp(im, dest):
    im.save(dest, "WEBP", quality=QUALITY, alpha_quality=90, method=6)
    return os.path.getsize(dest)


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
    return save_webp(canvas, dest)


def make_chars(src):
    os.makedirs(out_dir, exist_ok=True)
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


# ---------- 친구 전용 꾸미기 ----------


def _mask(im, thr=128):
    return np.asarray(im.getchannel("A")) > thr


def _small_mask(im, k):
    """알파 마스크를 1/k 로 줄인 것 (불리언)"""
    w, h = max(1, round(im.width / k)), max(1, round(im.height / k))
    return np.asarray(im.getchannel("A").resize((w, h), Image.BILINEAR)) > 128


def fit_outfit(bare, dressed):
    """꾸민 그림(bbox로 자른 것)을 맨몸 그림(bbox로 자른 것) 좌표로 옮기는 배율 r 과 가로 자리 tx.
    발 줄(아래 끝)은 같게 두고, 몸 아래쪽 띠의 모양이 가장 잘 겹치는 값을 고른다 (IoU)."""
    k = 4.0  # 1/4 크기에서 찾는다
    b = _small_mask(bare, k)
    hb, wb = b.shape
    band = max(8, round(hb * BAND))
    bb = b[hb - band:]
    r0 = bare.width / dressed.width
    best = (-1.0, r0, 0.0)
    for r in np.arange(r0 * 0.80, r0 * 1.25, r0 * 0.005):
        w = max(1, round(dressed.width * r / k))
        h = max(1, round(dressed.height * r / k))
        if h < band:
            continue
        d = np.asarray(dressed.getchannel("A").resize((w, h), Image.BILINEAR)) > 128
        db = d[h - band:]
        # 가로로 밀어 보며 겹침을 잰다: 넓은 캔버스에 놓고 비교
        span = round(wb * 0.25)
        c = (wb - w) / 2
        for tx in range(round(c - span), round(c + span) + 1):
            lo, hi = max(0, tx), min(wb, tx + w)
            if hi - lo < wb * 0.5:
                continue
            inter = np.logical_and(bb[:, lo:hi], db[:, lo - tx:hi - tx]).sum()
            union = bb.sum() + db.sum() - inter
            iou = inter / union if union else 0
            if iou > best[0]:
                best = (iou, r, tx * k)
    iou, r, tx = best
    return float(r), float(tx), float(iou)


def side_rect(fr, cid, s_item):
    """맨몸 원본(fr, 자르지 않은 원본 px)에서 곁 소품 사각형 (왼, 위, 폭, 높이), dress.py 와 같은 규칙"""
    a40 = fr.getchannel("A").point(lambda v: 255 if v > 40 else 0)
    x0, top, x1, fy = a40.getbbox()
    o = SIDE_OVERRIDES.get(cid, {})
    h = o.get("h", SIDE_H * (fy - top))
    w = h * s_item.width / s_item.height
    if "x" in o:
        cx = o["x"]
    else:
        band = a40.crop((0, fy - 70, fr.width, fy))
        cx = band.getbbox()[0] - w / 2 + o.get("gap", SIDE_GAP)
    bottom = fy + o.get("dy", 0)
    return cx - w / 2, bottom - h, w, h


def make_decor(src):
    dressed_dir = os.path.join(home, "items", "out", "dressed_gemini")
    side_dir = os.path.join(home, "items", "out")
    os.makedirs(out_dir, exist_ok=True)
    os.makedirs(item_dir, exist_ok=True)
    rows = []
    total_outfit = total_side = 0
    for cid in IDS:
        bare_full = Image.open(os.path.join(src, f"{cid}_normal.png")).convert("RGBA")
        bbox = bare_full.getchannel("A").getbbox()
        bare = bare_full.crop(bbox)
        s_b = (HEIGHT - 2 * PAD) / bare.height  # 맨몸 원본 px → 맨몸 에셋 px
        bare_w = round(bare.width * s_b) + 2 * PAD

        dressed = Image.open(os.path.join(dressed_dir, f"{cid}.png")).convert("RGBA")
        dressed = dressed.crop(dressed.getchannel("A").getbbox())
        r, tx, iou = fit_outfit(bare, dressed)
        s_o = r * s_b  # 꾸민 원본 px → 맨몸 에셋 px
        ow, oh = max(1, round(dressed.width * s_o)), max(1, round(dressed.height * s_o))
        im = dressed.resize((ow, oh), Image.LANCZOS)
        canvas = Image.new("RGBA", (ow + 2 * PAD, oh + 2 * PAD), (0, 0, 0, 0))
        canvas.paste(im, (PAD, PAD))
        total_outfit += save_webp(canvas, os.path.join(out_dir, f"{cid}_outfit.webp"))
        # 맨몸 에셋 px 에서 꾸민 그림(여백 포함)의 자리: 발 줄(아래 여백 위)을 같게
        o_left = PAD + tx * s_b - PAD
        o_top = (HEIGHT - PAD) - oh - PAD
        outfit = (o_left, o_top, ow + 2 * PAD, oh + 2 * PAD)

        item = Image.open(os.path.join(side_dir, f"side_{cid}.png")).convert("RGBA")
        item = item.crop(item.getchannel("A").getbbox())
        sl, st, sw, sh = side_rect(bare_full, cid, item)
        side = (PAD + (sl - bbox[0]) * s_b, PAD + (st - bbox[1]) * s_b, sw * s_b, sh * s_b)
        ih = min(SIDE_HEIGHT, item.height)
        iw = max(1, round(item.width * ih / item.height))
        total_side += save_webp(item.resize((iw, ih), Image.LANCZOS),
                                os.path.join(item_dir, f"{cid}_side.webp"))
        rows.append((cid, bare_w, outfit, side))
        print(f"{cid:20s} 배율 {r:.3f}  가로 {tx:7.1f}  겹침 {iou:.3f}  "
              f"꾸민 {ow + 2 * PAD}x{oh + 2 * PAD}  위 {o_top:.0f}")

    f = lambda v: f"{v:.1f}"
    lines = [
        "// 자동 생성: tool/make_char_assets.py decor — 손으로 고치지 말고 스크립트를 다시 돌린다.",
        "// ignore_for_file: lines_longer_than_80_chars",
        "",
        "import 'dart:ui';",
        "",
        "import 'zodiac.dart';",
        "",
        "/// 친구마다 꾸미기 그림 자리. 모두 맨몸 그림(`assets/chars/<id>.webp`, 높이 768) px 좌표.",
        "class FriendDecorSpec {",
        "  const FriendDecorSpec({",
        "    required this.bareWidth,",
        "    required this.outfit,",
        "    required this.side,",
        "  });",
        "",
        "  /// 맨몸 그림 폭 (px, 높이는 768)",
        "  final double bareWidth;",
        "",
        "  /// 꾸민 모습 그림(`<id>_outfit.webp`, 여백 포함)을 그리는 자리",
        "  final Rect outfit;",
        "",
        "  /// 곁 소품 그림(`assets/items/<id>_side.webp`)을 그리는 자리 (발 왼쪽 땅 위)",
        "  final Rect side;",
        "}",
        "",
        "const Map<Zodiac, FriendDecorSpec> friendDecorSpecs = {",
    ]
    for cid, bw, o, s in rows:
        # dart format 결과와 같은 모양으로 쓴다
        lines += [
            f"  Zodiac.{cid}: FriendDecorSpec(",
            f"    bareWidth: {bw},",
            f"    outfit: Rect.fromLTWH({', '.join(map(f, o))}),",
            f"    side: Rect.fromLTWH({', '.join(map(f, s))}),",
            "  ),",
        ]
    lines.append("};")
    with open(data_path, "w") as fh:
        fh.write("\n".join(lines) + "\n")
    print(f"꾸민 모습 {len(rows)}개 {total_outfit / 1024:.0f}KB, 곁 소품 {len(rows)}개 {total_side / 1024:.0f}KB")


def main():
    args = sys.argv[1:]
    mode = args.pop(0) if args and args[0] in ("chars", "decor", "all") else "chars"
    src = args[0] if args else os.path.join(home, "chars", "out")
    if mode in ("chars", "all"):
        make_chars(src)
    if mode in ("decor", "all"):
        make_decor(src)


if __name__ == "__main__":
    main()
