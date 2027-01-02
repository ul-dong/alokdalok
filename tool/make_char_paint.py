"""친구 색 바꾸기 칠하기 층 만들기 (2027-01-02 사용자 결정).

사용: ~/alokdev/tts2-venv/bin/python -I tool/make_char_paint.py [미리보기 폴더]
  입력: assets/chars/<id>.webp, <id>_sit.webp, <id>_outfit.webp (앱에 들어간 그림 그대로)
  결과: assets/chars/<id>_body.webp, <id>_sit_body.webp, <id>_outfit_body.webp
        미리보기 폴더를 주면 친구마다 칠할 곳(분홍) + 고른 색으로 칠한 모습 그림

칠하기 층은 탈것(tool/make_vehicle_assets.py)과 같은 식이다 (무손실 WebP, 바탕 그림과 같은 크기):
  R = 밝기 몫 A/2, G = (채도 몫 B + 1)/2, 알파 = 칠할 곳
  앱 (lib/character/friend_art.dart): 결과 = A x 새 색 + B x max(새 색) — 그늘·반짝임이 남는다.
칠할 곳 = 몸 털·피부 색 덩어리만. 눈, 볼, 선, 입, 코, 흰 배, 뿔, 날개·배 같은 다른 색은 그대로 둔다.
친구마다 고르는 색은 lib/data/friend_colors.dart 의 표 (이 파일의 PICK 과 같게 둔다).
크기를 줄이려고 층은 바탕 그림의 절반 크기로 저장한다 (몫 값은 부드럽고, 앱은 바탕 그림 크기로 늘려 그린다).
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

repo = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CHARS = os.path.join(repo, "assets", "chars")

# 층을 바탕 그림의 몇 분의 1 크기로 저장하나 (1 = 같은 크기)
SCALE = 2

# 친구마다 몸 색 덩어리 (색상 hue 0~1 범위(lo > hi 면 0을 넘어 감), 채도, 밝기, 작은 덩어리 버리는 넓이 px)
# drop: 뺄 사각형 (그림 폭·높이에 대한 비율 x0, y0, x1, y1). 그림마다 자리가 달라서 꼭 필요할 때만.
# drop_seed: 이 점(비율 x, y)이 든 덩어리를 뺀다 (양 얼굴·귀처럼 털과 같은 색인 피부).
CL = {
    "rat": dict(hue=(0.0, 1.0), s=(0.0, 0.13), v=(0.50, 0.88), minc=1500),
    "ox": dict(hue=(0.055, 0.115), s=(0.42, 1), v=(0.55, 1), minc=250),
    "tiger": dict(hue=(0.035, 0.12), s=(0.62, 1), v=(0.55, 1), minc=250),
    "rabbit": dict(hue=(0.0, 1.0), s=(0.0, 0.16), v=(0.80, 1), minc=4000),
    "dragon": dict(hue=(0.45, 0.60), s=(0.22, 1), v=(0.30, 1), minc=250),
    "snake": dict(hue=(0.68, 0.82), s=(0.22, 1), v=(0.35, 1), minc=250),
    "horse": dict(hue=(0.0, 0.062), s=(0.45, 1), v=(0.60, 1), minc=250),
    "sheep": dict(hue=(0.04, 0.20), s=(0.03, 0.34), v=(0.86, 1), minc=4000,
                  drop_seed=[(0.5, 0.42), (0.1, 0.28), (0.9, 0.28)]),
    "monkey": dict(hue=(0.04, 0.11), s=(0.40, 1), v=(0.58, 0.86), minc=250),
    "rooster": dict(hue=(0.115, 0.17), s=(0.62, 1), v=(0.60, 1), minc=250),
    "dog": dict(hue=(0.04, 0.115), s=(0.38, 1), v=(0.55, 1), minc=250),
    "pig": dict(hue=(0.86, 0.03), s=(0.07, 0.34), v=(0.84, 1), minc=1500),
    "trex": dict(hue=(0.24, 0.42), s=(0.42, 1), v=(0.35, 1), minc=250),
    "triceratops": dict(hue=(0.50, 0.66), s=(0.22, 1), v=(0.35, 1), minc=250),
    "stegosaurus": dict(hue=(0.67, 0.82), s=(0.18, 1), v=(0.35, 1), minc=250),
    "brachiosaurus": dict(hue=(0.105, 0.17), s=(0.45, 1), v=(0.55, 1), minc=250),
    "ankylosaurus": dict(hue=(0.28, 0.46), s=(0.18, 1), v=(0.35, 1), minc=250),
    "pteranodon": dict(hue=(0.95, 0.045), s=(0.22, 1), v=(0.62, 1), minc=250),
    "parasaurolophus": dict(hue=(0.60, 0.74), s=(0.25, 1), v=(0.30, 1), minc=250),
    "pachycephalosaurus": dict(hue=(0.06, 0.13), s=(0.28, 1), v=(0.45, 1), minc=250),
    "velociraptor": dict(hue=(0.97, 0.075), s=(0.55, 1), v=(0.58, 1), minc=250),
    "spinosaurus": dict(hue=(0.41, 0.53), s=(0.25, 1), v=(0.30, 1), minc=250),
    "iguanodon": dict(hue=(0.16, 0.28), s=(0.42, 1), v=(0.40, 1), minc=250),
    "dilophosaurus": dict(hue=(0.87, 0.98), s=(0.30, 1), v=(0.45, 1), minc=250),
}

# 그림 한 장만 다르게 (꾸민 모습의 모자처럼 몸과 같은 색인 물건 빼기)
CL_VAR = {
    ("pachycephalosaurus", "_outfit"): dict(drop=[(0.05, 0.0, 0.55, 0.235)], s=(0.28, 0.66)),
    ("horse", "_outfit"): dict(drop=[(0.14, 0.0, 0.47, 0.17)]),
    ("horse", "_sit"): dict(hue=(0.0, 0.088)),
    ("sheep", "_outfit"): dict(drop_seed=[(0.5, 0.42), (0.09, 0.3), (0.91, 0.3)]),
}

IDS = list(CL)

# lib/data/friend_colors.dart 와 같은 색 (미리보기용)
PAL = {"pink": "#FF8FA0", "yellow": "#FFD84D", "mint": "#5EDBB4", "sky": "#7CC4FF",
       "purple": "#C3B2FF", "peach": "#FFB27A"}
# 친구마다 고르는 색 (미리보기용, lib/data/friend_colors.dart 의 표와 같게)
PICK = {
    "rat": ["yellow", "mint", "sky", "purple"],
    "ox": ["pink", "mint", "sky", "purple"],
    "tiger": ["pink", "mint", "sky", "purple"],
    "rabbit": ["yellow", "sky", "purple"],
    "dragon": ["pink", "sky", "purple", "peach"],
    "snake": ["pink", "mint", "sky", "peach"],
    "horse": ["pink", "mint", "sky", "purple"],
    "sheep": ["pink", "mint", "sky", "purple"],
    "monkey": ["pink", "mint", "sky", "purple"],
    "rooster": ["pink", "mint", "sky", "purple"],
    "dog": ["pink", "mint", "sky", "purple"],
    "pig": ["yellow", "mint", "sky", "purple"],
    "trex": ["pink", "sky", "purple", "peach"],
    "triceratops": ["pink", "mint", "purple", "peach"],
    "stegosaurus": ["yellow", "mint", "sky", "peach"],
    "brachiosaurus": ["pink", "mint", "sky", "purple"],
    "ankylosaurus": ["pink", "sky", "purple", "peach"],
    "pteranodon": ["mint", "sky", "purple"],
    "parasaurolophus": ["pink", "yellow", "mint"],
    "pachycephalosaurus": ["pink", "mint", "sky", "purple"],
    "velociraptor": ["pink", "mint", "sky", "purple"],
    "spinosaurus": ["pink", "yellow", "sky", "purple"],
    "iguanodon": ["pink", "sky", "purple", "peach"],
    "dilophosaurus": ["mint", "sky", "purple"],
}


def hsv(a):
    r, g, b = [a[..., i] / 255.0 for i in range(3)]
    mx = a[..., :3].max(2) / 255.0
    mn = a[..., :3].min(2) / 255.0
    d = mx - mn + 1e-6
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) / 6.0
    return h, np.where(mx > 0, d / (mx + 1e-6), 0), mx


def hue_in(h, lo, hi):
    return (h >= lo) & (h <= hi) if lo <= hi else (h >= lo) | (h <= hi)


def hexc(s):
    s = s.lstrip("#")
    return [int(s[i:i + 2], 16) for i in (0, 2, 4)]


def conf(cid, suf=""):
    return {**CL[cid], **CL_VAR.get((cid, suf), {})}


def body_mask(cid, a, suf=""):
    c = conf(cid, suf)
    h, s, v = hsv(a)
    al = a[..., 3] > 20
    m = hue_in(h, *c["hue"]) & (s >= c["s"][0]) & (s <= c["s"][1]) & (v >= c["v"][0]) & (v <= c["v"][1]) & al
    H, W = m.shape
    for x0, y0, x1, y1 in c.get("drop", []):
        m[int(y0 * H):int(y1 * H), int(x0 * W):int(x1 * W)] = False
    if c.get("drop_seed"):
        # 가는 틈으로 이어진 덩어리도 나뉘게 조금 깎아서 찾고, 찾은 덩어리는 다시 넓혀 뺀다
        er = ndimage.binary_erosion(m, iterations=3)
        elab, _ = ndimage.label(er)
        for fx, fy in c["drop_seed"]:
            y, x = min(H - 1, int(fy * H)), min(W - 1, int(fx * W))
            win = elab[max(0, y - 16):y + 17, max(0, x - 16):x + 17]
            k = elab[y, x] or (np.bincount(win[win > 0]).argmax() if (win > 0).any() else 0)
            if k:
                m &= ~ndimage.binary_dilation(elab == k, iterations=5)
            else:
                print(f"  {cid}{suf}: 빼는 점 {fx, fy} 이 덩어리 밖")
    lab, n = ndimage.label(m)
    if n:
        sz = ndimage.sum(m, lab, range(1, n + 1))
        m = np.isin(lab, [i + 1 for i, z in enumerate(sz) if z > c["minc"]])
    m = ndimage.binary_closing(m, iterations=1) & al
    return m


def paint_layer(cid, a, m, suf=""):
    """칠하기 층 (RGBA uint8, 바탕 그림 크기): 덩어리 m 의 밝기·채도 비율을 A, B 로"""
    c = conf(cid, suf)
    h, s, v = hsv(a)
    al = a[..., 3] > 20
    # 선 쪽으로 1px 넓혀 테두리에 본래 색이 남지 않게, 같은 색상의 옅은 가장자리도 조금
    grow = ndimage.binary_dilation(m, iterations=1) & (v < 0.6) & al
    gray = c["hue"] == (0.0, 1.0)
    edge = np.zeros_like(m) if gray else (
        ndimage.binary_dilation(m, iterations=2) & hue_in(h, *c["hue"]) & (s > 0.3)
        & (v >= c["v"][0] * 0.9) & al)
    full = m | grow | edge
    mv = float(np.median(v[m]))
    ms = float(np.median(s[m]))
    q = v / mv
    if ms < 0.2:  # 흰·회색 털: 채도 비율은 쓰지 않음 (고른 색 그대로)
        r = np.ones_like(q)
    else:
        r = np.minimum((s / max(ms, 1e-3)) ** 0.6, 2.0)
    A = q * r
    B = q * (1 - r)
    out = np.zeros(a.shape[:2] + (4,), np.uint8)
    out[..., 0] = np.clip(A / 2 * 255 + 0.5, 0, 255)
    out[..., 1] = np.clip((B + 1) / 2 * 255 + 0.5, 0, 255)
    out[..., 3] = np.where(full, a[..., 3], 0).astype(np.uint8)
    out[out[..., 3] == 0, :3] = 0
    return out, full


def shrink(layer):
    """층을 1/SCALE 로 줄인다. 색(R, G)은 알파로 가중 평균해 가장자리가 검어지지 않게."""
    if SCALE == 1:
        return Image.fromarray(layer, "RGBA")
    im = Image.fromarray(layer, "RGBA")
    w, h = (im.width + SCALE - 1) // SCALE, (im.height + SCALE - 1) // SCALE
    # 알파 곱한 값으로 줄이기
    pm = np.asarray(Image.fromarray(layer, "RGBA").convert("RGBa")).copy()
    small = Image.fromarray(pm, "RGBa").resize((w, h), Image.BOX)
    out = np.asarray(small.convert("RGBA")).copy()
    # 알파가 없는 곳 둘레까지 색을 번지게 해서, 늘려 그릴 때 가장자리 색이 0으로 섞이지 않게
    have = out[..., 3] > 0
    if have.any():
        idx = ndimage.distance_transform_edt(~have, return_distances=False, return_indices=True)
        fill = out[idx[0], idx[1]]
        out[..., :3] = np.where(have[..., None], out[..., :3], fill[..., :3])
    return Image.fromarray(out, "RGBA")


def apply_paint(base, layer_img, color):
    """미리보기: 앱과 같은 식으로 칠해 봄 (층을 바탕 크기로 늘려서)"""
    lay = np.asarray(layer_img.resize((base.shape[1], base.shape[0]), Image.BILINEAR)).astype(np.float32)
    c = np.array(hexc(color), np.float32) / 255
    tv = c.max()
    A = lay[..., 0] / 255 * 2
    B = lay[..., 1] / 255 * 2 - 1
    rgb = np.clip(A[..., None] * c + B[..., None] * tv, 0, 1) * 255
    al = lay[..., 3:4] / 255
    o = base.astype(np.float32).copy()
    o[..., :3] = o[..., :3] * (1 - al) + rgb * al
    return o.astype(np.uint8)


def variants(cid):
    for suf in ("", "_sit", "_outfit"):
        p = os.path.join(CHARS, f"{cid}{suf}.webp")
        if os.path.exists(p):
            yield suf, p


def main():
    prev = sys.argv[1] if len(sys.argv) > 1 else None
    only = sys.argv[2].split(",") if len(sys.argv) > 2 else IDS
    if prev:
        os.makedirs(prev, exist_ok=True)
    total, count = 0, 0
    for cid in only:
        rows = []
        for suf, p in variants(cid):
            a = np.asarray(Image.open(p).convert("RGBA")).astype(np.float32)
            m = body_mask(cid, a, suf)
            layer, full = paint_layer(cid, a, m, suf)
            img = shrink(layer)
            dest = os.path.join(CHARS, f"{cid}{suf}_body.webp")
            img.save(dest, "WEBP", lossless=True, quality=100, method=6, exact=False)
            total += os.path.getsize(dest)
            count += 1
            if prev:
                base = a.astype(np.uint8)
                cols = PICK.get(cid, list(PAL))
                rows.append([base] + [apply_paint(base, img, PAL[k]) for k in cols])
        if prev:
            C = 220
            W = max(len(r) for r in rows)
            sheet = Image.new("RGB", (C * W, C * len(rows)), (205, 228, 248))
            for yi, r in enumerate(rows):
                for xi, arr in enumerate(r):
                    im = Image.fromarray(arr, "RGBA")
                    im.thumbnail((C - 6, C - 6))
                    t = Image.new("RGBA", (C, C), (205, 228, 248, 255))
                    t.alpha_composite(im, ((C - im.width) // 2, C - 3 - im.height))
                    sheet.paste(t.convert("RGB"), (xi * C, yi * C))
            sheet.save(os.path.join(prev, f"{cid}.png"))
    print(f"칠하기 층 {count}개, 합계 {total / 1024:.0f}KB")


if __name__ == "__main__":
    main()
