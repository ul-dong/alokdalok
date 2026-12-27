"""탈것 그림 에셋 만들기 (제미나이 v3 그림 → 앱용 층 그림 + 자리 자료).

사용: ~/alokdev/tts2-venv/bin/python -I tool/make_vehicle_assets.py [탈것 원본 폴더] [친구 원본 폴더] [--preview 폴더]
  탈것 원본 기본값: ~/alokdev/design_mock/vehicles/gemini/v3   (<kind>.png: 오려 낸 투명 PNG, 갈색 선)
    (소방차만 따로: ~/alokdev/design_mock/vehicles/firetruck/firetruck_90.png — 코드로 그린 그림, SRC_FILE)
  친구 원본 기본값: ~/alokdev/design_mock/chars/out             (<id>_normal.png, <id>_sit.png)
  설정: tool/vehicle/ride.json (탈것마다 자리 가운데 cx, 목 높이 neckY, 앞 조각·유리·친구 자르기 모양,
        친구 크기 배율 rider_scale: 창이 작은 탈것만, 없으면 1)

결과 (assets/vehicles/):
  <kind>.webp        바탕 그림 (기차는 창 안쪽 어두운 실내를 깔아 둠)
  <kind>_body.webp   차체 칠하기 층 (무손실). R = 밝기 몫 A/2, G = (채도 몫 B + 1)/2, 알파 = 차체 자리
  <kind>_trim.webp   포인트 칠하기 층 (같은 방식, 포인트가 있는 탈것만)
  <kind>_stk.webp    스티커 자리 (알파만 씀, 무손실). 스티커는 이 안에서만 보인다
  <kind>_glass.webp  유리 (친구 위에 반투명으로 덮는 층, 유리가 있는 탈것만)
결과 (lib/): lib/vehicle/vehicle_art_data.dart (자리·앞 조각·스티커 칸 자료, 자동 생성)

칠하기: 새 색 c, 그 색의 가장 밝은 값 tv = max(c) 일 때 결과 = A * c + B * tv.
  원본 v2/paint.py 의 "색상은 새 색, 밝기·채도는 원본과의 비율 그대로"를 한 줄 식으로 바꾼 것이라
  그늘·반짝임이 살아 있다. 앱은 이것을 ColorFilter.matrix 하나로 그린다 (lib/vehicle/vehicle_art.dart).

친구 태우기 (v3/ride.py, measure.py 를 옮김):
  - 친구 크기 = 머리 폭을 호랑이에 맞춤 (뿔·귀·수염으로 머리 폭이 부푸는 친구는 HEAD_FIX)
  - 가로 = 두 눈 가운데(눈동자 안 하얀 반짝점 두 개)를 탈것 자리 가운데 cx 에 (그림 상자 가운데가 아님)
  - 세로 = 목 높이(SIT_NECK, 그림 상자 기준 비율)를 neckY 에
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
args = [a for a in sys.argv[1:] if not a.startswith('--')]
PREVIEW = None
if '--preview' in sys.argv:
    PREVIEW = sys.argv[sys.argv.index('--preview') + 1]
    args = [a for a in args if a != PREVIEW]
SRC = args[0] if len(args) > 0 else os.path.expanduser('~/alokdev/design_mock/vehicles/gemini/v3')
CH = args[1] if len(args) > 1 else os.path.expanduser('~/alokdev/design_mock/chars/out')
OUT = os.path.join(REPO, 'assets', 'vehicles')
# 탈것 원본 폴더 밖에 있는 원본 (소방차: 직접 그린 네모난 소방차 90% 크기, 2026-12-27)
SRC_FILE = {'firetruck': os.path.expanduser('~/alokdev/design_mock/vehicles/firetruck/firetruck_90.png')}
DART = os.path.join(REPO, 'lib', 'vehicle', 'vehicle_art_data.dart')
R = json.load(open(os.path.join(REPO, 'tool', 'vehicle', 'ride.json')))

# lib/data/vehicles.dart 의 VehicleKind 순서
KINDS = ['car', 'rocket', 'firetruck', 'motorcycle', 'train', 'balloon', 'airplane']
# lib/character/zodiac.dart 의 Zodiac 순서
IDS = ['rat', 'ox', 'tiger', 'rabbit', 'dragon', 'snake', 'horse', 'sheep', 'monkey', 'rooster', 'dog', 'pig',
       'trex', 'triceratops', 'stegosaurus', 'brachiosaurus', 'ankylosaurus', 'pteranodon', 'parasaurolophus',
       'pachycephalosaurus', 'velociraptor', 'spinosaurus', 'iguanodon', 'dilophosaurus']
# tool/make_char_assets.py 와 같은 값 (앱 친구 그림 = 원본을 잘라 높이 HEIGHT, 둘레 PAD)
CHAR_HEIGHT, CHAR_PAD = 768, 12


# ---------------------------------------------------------------- 공통
def hsv(a):
    r, g, b = [a[..., i] / 255.0 for i in range(3)]
    mx = a[..., :3].max(2) / 255.0
    mn = a[..., :3].min(2) / 255.0
    d = mx - mn + 1e-6
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) / 6.0
    return h, np.where(mx > 0, d / (mx + 1e-6), 0), mx


def hue_in(h, lo, hi):
    return (h >= lo) & (h <= hi) if lo <= hi else (h >= lo) | (h <= hi)


def shape_mask(size, shapes, off=(0, 0)):
    m = Image.new('L', size, 0)
    d = ImageDraw.Draw(m)
    ox, oy = off
    for s in shapes or []:
        if s.get('all'):
            d.rectangle((0, 0) + size, fill=255)
        if 'below' in s:
            d.rectangle((0, s['below'] + oy, size[0], size[1]), fill=255)
        if 'rect' in s:
            x0, y0, x1, y1 = s['rect']
            d.rectangle((x0 + ox, y0 + oy, x1 + ox, y1 + oy), fill=255)
        if 'ellipse' in s:
            x0, y0, x1, y1 = s['ellipse']
            d.ellipse((x0 + ox, y0 + oy, x1 + ox, y1 + oy), fill=255)
        if 'circle' in s:
            cx, cy, r = s['circle']
            d.ellipse((cx - r + ox, cy - r + oy, cx + r + ox, cy + r + oy), fill=255)
        if 'poly' in s:
            d.polygon([(x + ox, y + oy) for x, y in s['poly']], fill=255)
    return np.asarray(m).astype(np.float32) / 255.0


def hexc(s):
    s = s.lstrip('#')
    return [int(s[i:i + 2], 16) for i in (0, 2, 4)]


# ---------------------------------------------------------------- 칠할 곳 (색 덩어리)
# (색상 범위, 채도 범위, 밝기 범위, 남길 사각형 목록 또는 None, 뺄 사각형 목록)
CLUSTERS = {
    'car': {
        'body': dict(hue=(0.94, 0.035), s=(0.33, 1), v=(0.35, 1)),
        'trim': dict(hue=(0.08, 0.17), s=(0.40, 1), v=(0.55, 1), keep=[(0, 276, 401, 345)]),
    },
    'motorcycle': {
        'body': dict(hue=(0.52, 0.66), s=(0.15, 1), v=(0.40, 1)),
    },
    # 소방차: 차체 = 빨간 곳 (지붕 위 빨간 경광등은 y < 100 이라 뺌), 포인트 = 가운데 흰 줄무늬.
    # 노란 전조등·주황 깜빡이·파란 경광등·사다리·흰 범퍼·바퀴는 칠하지 않는다.
    'firetruck': {
        'body': dict(hue=(0.94, 0.035), s=(0.33, 1), v=(0.35, 1), keep=[(0, 100, 412, 404)]),
        'trim': dict(hue=(0.0, 1.0), s=(0, 0.14), v=(0.80, 1), keep=[(40, 279, 372, 294)]),
    },
    'train': {
        'body': dict(hue=(0.09, 0.16), s=(0.45, 1), v=(0.72, 1), keep=[(20, 150, 275, 380)], drop=[(255, 180, 293, 250)]),
        'trim': dict(hue=(0.95, 0.03), s=(0.40, 1), v=(0.55, 1)),
    },
    'balloon': {
        'body': dict(hue=(0.90, 0.02), s=(0.18, 1), v=(0.75, 1), keep=[(0, 0, 310, 330)]),
        'trim': dict(hue=(0.06, 0.17), s=(0.05, 0.40), v=(0.85, 1), keep=[(0, 0, 310, 330)]),
    },
    'airplane': {
        'body': dict(hue=(0.04, 0.10), s=(0.55, 1), v=(0.72, 1)),
        'trim': dict(hue=(0.05, 0.15), s=(0.12, 0.55), v=(0.78, 1)),
    },
    'rocket': {
        'body': dict(hue=(0.0, 1.0), s=(0, 0.22), v=(0.82, 1), drop_circle=(141, 156, 66), keep=[(0, 0, 284, 330)]),
        'trim': dict(hue=(0.95, 0.03), s=(0.40, 1), v=(0.55, 1), keep=[(0, 0, 284, 340)]),
    },
}
# 스티커를 붙이는 곳 = 이 덩어리들 (자동차 포인트는 범퍼, 소방차 포인트는 가는 줄무늬라 빼고, 열기구·비행기는 줄무늬까지)
STICKER_FROM = {'car': ['body'], 'motorcycle': ['body'], 'firetruck': ['body'], 'train': ['body'],
                'balloon': ['body', 'trim'], 'airplane': ['body', 'trim'], 'rocket': ['body']}
# 스티커 반지름 (탈것 그림 px). 자리 넓이에 맞춤
STICKER_R = {'car': 26, 'rocket': 20, 'firetruck': 24, 'motorcycle': 18, 'train': 22, 'balloon': 26, 'airplane': 24}
GRID = 8  # 스티커 놓는 칸 크기 (탈것 그림 px)


def cluster_mask(kind, name, a):
    c = CLUSTERS[kind][name]
    h, s, v = hsv(a)
    al = a[..., 3] > 20
    m = hue_in(h, *c['hue']) & (s >= c['s'][0]) & (s <= c['s'][1]) & (v >= c['v'][0]) & (v <= c['v'][1]) & al
    H, W = m.shape
    if c.get('keep'):
        k = np.zeros_like(m)
        for x0, y0, x1, y1 in c['keep']:
            k[y0:y1, x0:x1] = True
        m &= k
    for x0, y0, x1, y1 in c.get('drop', []):
        m[y0:y1, x0:x1] = False
    if 'drop_circle' in c:
        cx, cy, r = c['drop_circle']
        yy, xx = np.mgrid[:H, :W]
        m &= ((xx - cx) ** 2 + (yy - cy) ** 2) > r ** 2
    lab, n = ndimage.label(m)
    sz = ndimage.sum(m, lab, range(1, n + 1))
    m = np.isin(lab, [i + 1 for i, z in enumerate(sz) if z > 60])  # 작은 점(반사광 조각)은 빼기
    m = ndimage.binary_closing(m, iterations=1) & al
    return m


def paint_layer(a, m, other):
    """칠하기 층: 덩어리 m 의 밝기·채도 비율을 A, B 로. 선 쪽으로 1px 넓혀 테두리 색이 남지 않게."""
    h, s, v = hsv(a)
    al = a[..., 3] > 20
    grow = ndimage.binary_dilation(m, iterations=1) & (v < 0.6) & al & ~other
    full = m | grow
    mv = float(np.median(v[m]))
    ms = float(np.median(s[m]))
    q = v / mv
    if ms < 0.2:  # 흰 차체: 채도 비율은 쓰지 않음 (색을 고르면 연한 파스텔이 아니라 그 색으로)
        r = np.ones_like(q)
    else:
        r = (s / max(ms, 1e-3)) ** 0.6
        r = np.minimum(r, 2.0)
    A = q * r
    B = q * (1 - r)
    out = np.zeros(a.shape[:2] + (4,), np.uint8)
    out[..., 0] = np.clip(A / 2 * 255 + 0.5, 0, 255)
    out[..., 1] = np.clip((B + 1) / 2 * 255 + 0.5, 0, 255)
    out[..., 3] = np.where(full, a[..., 3], 0).astype(np.uint8)
    out[out[..., 3] == 0, :3] = 0
    return out, full


def apply_paint(base, layer, color):
    """미리 보기용: 앱과 같은 식으로 칠해 봄"""
    c = np.array(hexc(color), np.float32) / 255
    tv = c.max()
    A = layer[..., 0].astype(np.float32) / 255 * 2
    B = layer[..., 1].astype(np.float32) / 255 * 2 - 1
    rgb = np.clip(A[..., None] * c + B[..., None] * tv, 0, 1) * 255
    al = layer[..., 3:4].astype(np.float32) / 255
    o = base.astype(np.float32).copy()
    o[..., :3] = o[..., :3] * (1 - al) + rgb * al
    return o


# ---------------------------------------------------------------- 친구 자리 재기 (v3/measure.py, ride.py)
SIT_NECK = {'tiger_normal': 0.46, 'rat_normal': 0.47, 'ox_normal': 0.50, 'rabbit_normal': 0.58, 'dragon_normal': 0.53,
            'snake_normal': 0.40, 'sheep_normal': 0.52, 'monkey_normal': 0.48, 'rooster_normal': 0.50,
            'dog_normal': 0.52, 'pig_normal': 0.52,
            'horse_sit': 0.56, 'trex_sit': 0.53, 'triceratops_sit': 0.56, 'stegosaurus_sit': 0.57,
            'brachiosaurus_sit': 0.46, 'ankylosaurus_sit': 0.55, 'pteranodon_sit': 0.56,
            'parasaurolophus_sit': 0.58, 'pachycephalosaurus_sit': 0.60, 'velociraptor_sit': 0.56,
            'spinosaurus_sit': 0.56, 'iguanodon_sit': 0.60, 'dilophosaurus_sit': 0.58}
HEAD_FIX = {'triceratops_sit': 1.3, 'stegosaurus_sit': 1.1, 'ankylosaurus_sit': 1.15, 'pachycephalosaurus_sit': 1.1,
            'parasaurolophus_sit': 1.0, 'dilophosaurus_sit': 1.05, 'spinosaurus_sit': 1.0, 'rat_normal': 1.25,
            'ox_normal': 1.25, 'dragon_normal': 1.35, 'sheep_normal': 1.2, 'monkey_normal': 1.1, 'dog_normal': 1.1,
            'pig_normal': 1.05}


def head_w(a):
    ys, xs = np.where(a)
    y0, y1 = ys.min(), ys.max()
    band = a[y0:y0 + int(0.45 * (y1 - y0))]
    return band.sum(1).max(), band


def eyes_arr(a):
    """두 눈 가운데 (x, y). 눈 = 진한 갈색 눈동자 안의 하얀 반짝점 두 개."""
    al = a[..., 3] > 40
    ys, xs = np.where(al)
    H = ys.max() - ys.min()
    lum = a[..., :3].mean(2)
    wh = (a[..., :3].min(2) > 228) & al
    lab, n = ndimage.label(wh)
    sz = ndimage.sum(wh, lab, range(1, n + 1))
    cand = []
    for i in range(n):
        if not (8 <= sz[i] <= 4000):
            continue
        m = lab == i + 1
        ring = ndimage.binary_dilation(m, iterations=max(3, int(np.sqrt(sz[i]) * 0.9))) & ~ndimage.binary_dilation(m, iterations=1)
        if lum[ring].mean() < 115:
            cy, cx = ndimage.center_of_mass(m)
            cand.append((sz[i], cx, cy))
    best, bd = None, 1e9
    for i in range(len(cand)):
        for j in range(i + 1, len(cand)):
            s1, x1, yy1 = cand[i]
            s2, x2, yy2 = cand[j]
            if abs(yy1 - yy2) < 0.05 * H and 0.08 * H < abs(x1 - x2) < 0.6 * H and 0.4 < s1 / s2 < 2.5:
                score = -(s1 + s2)
                if score < bd:
                    bd, best = score, ((x1 + x2) / 2, (yy1 + yy2) / 2)
    return best


def ride_name(cid):
    return f'{cid}_sit' if os.path.exists(os.path.join(CH, f'{cid}_sit.png')) else f'{cid}_normal'


def tiger_target():
    t = np.asarray(Image.open(os.path.join(CH, 'tiger_normal.png')))[..., 3] > 40
    return head_w(t)[0] * R['friend_h'] / t.shape[0]


def rider_metrics(cid, target):
    """앱 친구 그림(assets/chars/<id>[_sit].webp) 기준 비율: 눈 가운데 x, 목 y, 그리고 탈것 px 로 그릴 높이"""
    name = ride_name(cid)
    im = Image.open(os.path.join(CH, f'{name}.png')).convert('RGBA')
    a = np.asarray(im).astype(np.float32)
    al = a[..., 3] > 40
    hw, band = head_w(al)
    k = target / hw * HEAD_FIX.get(name, 1.0)           # 원본 px → 탈것 px
    ys, xs = np.where(al)
    y0, y1 = ys.min(), ys.max()
    e = eyes_arr(a)
    bx = float(np.where(band)[1].mean()) if e is None else e[0]
    neck = y0 + SIT_NECK.get(name, 0.5) * (y1 - y0)
    # 원본 → 앱 그림 (make_char_assets.py: 알파 > 0 상자로 자르고 높이 768-2*12 로, 둘레 12)
    box = im.getchannel('A').getbbox()
    s = (CHAR_HEIGHT - 2 * CHAR_PAD) / (box[3] - box[1])
    app_w = round((box[2] - box[0]) * s) + 2 * CHAR_PAD
    ex = ((bx - box[0]) * s + CHAR_PAD) / app_w
    ny = ((neck - box[1]) * s + CHAR_PAD) / CHAR_HEIGHT
    height = CHAR_HEIGHT / s * k                         # 앱 그림 전체 높이를 탈것 px 로
    return dict(name=name, sit=name.endswith('_sit'), eyeX=ex, neckY=ny, height=height, eyes=e is not None,
                app=(app_w, CHAR_HEIGHT))


def app_friend(cid, m):
    """미리 보기·자리 재기용: 앱 그림과 같은 모양의 친구 그림"""
    im = Image.open(os.path.join(CH, f"{m['name']}.png")).convert('RGBA')
    im = im.crop(im.getchannel('A').getbbox())
    inner = CHAR_HEIGHT - 2 * CHAR_PAD
    im = im.resize((max(1, round(im.width * inner / im.height)), inner), Image.LANCZOS)
    c = Image.new('RGBA', (im.width + 2 * CHAR_PAD, CHAR_HEIGHT))
    c.paste(im, (CHAR_PAD, CHAR_PAD))
    return c


# ---------------------------------------------------------------- 만들기
def save_webp(im, path, lossless=False):
    if lossless:
        im.save(path, 'WEBP', lossless=True, quality=100, method=6, exact=False)
    else:
        im.save(path, 'WEBP', quality=88, alpha_quality=90, method=6)
    return os.path.getsize(path)


def main():
    os.makedirs(OUT, exist_ok=True)
    for f in os.listdir(OUT):
        if f.endswith('.webp'):
            os.remove(os.path.join(OUT, f))
    target = tiger_target()
    riders = {cid: rider_metrics(cid, target) for cid in IDS}
    total = 0
    specs = {}
    previews = []
    for kind in KINDS:
        c = R[kind]
        src = Image.open(SRC_FILE.get(kind) or os.path.join(SRC, f'{kind}.png')).convert('RGBA')
        W, H = src.size
        base = src
        if c.get('back_fill'):  # 기차 창 안쪽: 어두운 실내를 바탕 아래에 깔아 둠
            bm = shape_mask((W, H), c['back_fill']['shapes'])
            bf = np.zeros((H, W, 4), np.uint8)
            bf[..., :3] = hexc(c['back_fill']['color'])
            bf[..., 3] = (bm * 255).astype(np.uint8)
            e = Image.fromarray(bf, 'RGBA')
            e.alpha_composite(src)
            base = e
        a = np.asarray(src).astype(np.float32)
        total += save_webp(base, os.path.join(OUT, f'{kind}.webp'))

        masks = {n: cluster_mask(kind, n, a) for n in CLUSTERS[kind]}
        layers = {}
        taken = np.zeros((H, W), bool)
        for n in ('body', 'trim'):
            if n not in masks:
                continue
            other = np.zeros((H, W), bool)
            for o, om in masks.items():
                if o != n:
                    other |= om
            lay, full = paint_layer(a, masks[n], other | taken)
            taken |= full
            layers[n] = lay
            total += save_webp(Image.fromarray(lay, 'RGBA'), os.path.join(OUT, f'{kind}_{n}.webp'), lossless=True)

        # 스티커 자리
        sm = np.zeros((H, W), bool)
        for n in STICKER_FROM[kind]:
            sm |= masks[n]
        sm = ndimage.binary_closing(sm, iterations=3)
        sm = ndimage.binary_erosion(sm, iterations=2)
        soft = ndimage.gaussian_filter(sm.astype(np.float32), 0.7)
        stk = np.zeros((H, W, 4), np.uint8)
        stk[..., :3] = 255
        stk[..., 3] = np.clip(soft * 255, 0, 255).astype(np.uint8)
        total += save_webp(Image.fromarray(stk, 'RGBA'), os.path.join(OUT, f'{kind}_stk.webp'), lossless=True)
        # 스티커 가운데를 놓을 수 있는 칸: 스티커 반지름의 절반만큼 안쪽
        r = STICKER_R[kind]
        inner = ndimage.binary_erosion(sm, iterations=max(1, int(r * 0.5)))
        gw, gh = (W + GRID - 1) // GRID, (H + GRID - 1) // GRID
        rows = []
        for gy in range(gh):
            row = ''
            for gx in range(gw):
                cell = inner[gy * GRID:(gy + 1) * GRID, gx * GRID:(gx + 1) * GRID]
                row += '#' if cell.mean() >= 0.5 else '.'
            rows.append(row)
        ys, xs = np.where(inner)
        area = (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1)

        # 유리
        has_glass = bool(c.get('glass'))
        if has_glass:
            gm = shape_mask((W, H), c['glass'])
            r_, g_, b_ = a[..., 0], a[..., 1], a[..., 2]
            blu = np.ones_like(r_, bool) if c.get('glass_any') else (((b_ - r_) > 12) & (b_ > 170))
            gl = a.copy()
            gl[..., 3] = a[..., 3] * gm * blu * c.get('glass_alpha', 0.3)
            total += save_webp(Image.fromarray(np.clip(gl, 0, 255).astype(np.uint8), 'RGBA'),
                               os.path.join(OUT, f'{kind}_glass.webp'))

        # 틀(frame): 탈것 + 24친구 모두 태운 모습을 다 담는 상자. 가로는 자리 가운데 cx 를 한가운데로
        vb = src.getchannel('A').getbbox()
        x0, y0, x1, y1 = vb
        clip = shape_mask((W + 2000, H + 2000), c.get('clip'), (1000, 1000)) if c.get('clip') else None
        for cid in IDS:
            m = riders[cid]
            f = app_friend(cid, m)
            k = m['height'] * c.get('rider_scale', 1.0) / f.height
            fw, fh = f.width * k, f.height * k
            left = c['cx'] - m['eyeX'] * fw
            top = c['neckY'] - m['neckY'] * fh
            fa = np.asarray(f.resize((max(1, round(fw)), max(1, round(fh))), Image.BILINEAR))[..., 3] > 40
            fy, fx = np.where(fa)
            px, py = fx + round(left), fy + round(top)
            if clip is not None:
                ok = clip[np.clip(py + 1000, 0, H + 1999), np.clip(px + 1000, 0, W + 1999)] > 0.5
                px, py = px[ok], py[ok]
            if len(px):
                x0, y0, x1, y1 = min(x0, px.min()), min(y0, py.min()), max(x1, px.max() + 1), max(y1, py.max() + 1)
        half = max(c['cx'] - x0, x1 - c['cx'])
        frame = (c['cx'] - half, int(y0), c['cx'] + half, int(y1))

        specs[kind] = dict(w=W, h=H, cx=c['cx'], neckY=c['neckY'], scale=c.get('rider_scale', 1.0), frame=frame,
                           front=c.get('front'), front_minus=c.get('front_minus'), clip=c.get('clip'),
                           glass=has_glass, body='body' in layers, trim='trim' in layers,
                           r=r, rows=rows, area=area)
        if PREVIEW:
            previews.append((kind, base, masks, layers, sm, inner))

    write_dart(specs, riders)
    print(f'탈것 그림 {len(os.listdir(OUT))}개, 합계 {total / 1024:.0f}KB')
    miss = [cid for cid, m in riders.items() if not m['eyes']]
    print('눈을 못 찾아 머리 칸 가운데를 쓴 친구:', ', '.join(miss) or '없음')
    if PREVIEW:
        preview(previews, specs, riders)


def dshape(s):
    if s.get('all'):
        return "ArtShape.all()"
    if 'below' in s:
        return f"ArtShape.below({s['below']})"
    if 'rect' in s:
        return 'ArtShape.rect(%s)' % ', '.join(str(v) for v in s['rect'])
    if 'circle' in s:
        return 'ArtShape.circle(%s)' % ', '.join(str(v) for v in s['circle'])
    if 'ellipse' in s:
        return 'ArtShape.ellipse(%s)' % ', '.join(str(v) for v in s['ellipse'])
    if 'poly' in s:
        return 'ArtShape.poly([%s])' % ', '.join(f'{x}, {y}' for x, y in s['poly'])
    raise ValueError(s)


def dshapes(lst):
    return '[' + ', '.join(dshape(s) for s in lst or []) + ']'


def num(v):
    return f'{float(v):.4g}' if not float(v).is_integer() else f'{float(v):.1f}'


def write_dart(specs, riders):
    L = ['// 자동 생성: tool/make_vehicle_assets.py — 손으로 고치지 말고 스크립트를 다시 돌린다.',
         '// ignore_for_file: lines_longer_than_80_chars', '',
         "import '../character/zodiac.dart';", "import '../data/vehicles.dart';", "import 'vehicle_art.dart';", '',
         '/// 탈것마다 그림 크기·자리·앞 조각·스티커 칸 (탈것 그림 px)',
         'const Map<VehicleKind, VehicleArtSpec> vehicleArtSpecs = {']
    for kind in KINDS:
        s = specs[kind]
        L.append(f'  VehicleKind.{kind}: VehicleArtSpec(')
        L.append(f"    width: {num(s['w'])},")
        L.append(f"    height: {num(s['h'])},")
        L.append(f"    seatX: {num(s['cx'])},")
        L.append(f"    neckY: {num(s['neckY'])},")
        if s['scale'] != 1.0:
            L.append(f"    riderScale: {num(s['scale'])},")
        L.append('    frame: (%s),' % ', '.join(num(v) for v in s['frame']))
        L.append(f"    front: {dshapes(s['front'])},")
        if s['front_minus']:
            L.append(f"    frontMinus: {dshapes(s['front_minus'])},")
        if s['clip']:
            L.append(f"    riderClip: {dshapes(s['clip'])},")
        L.append(f"    glass: {'true' if s['glass'] else 'false'},")
        L.append(f"    trim: {'true' if s['trim'] else 'false'},")
        L.append(f"    stickerRadius: {num(s['r'])},")
        L.append('    stickerArea: (%s),' % ', '.join(num(v) for v in s['area']))
        L.append(f'    stickerCell: {num(GRID)},')
        L.append('    stickerCells: [')
        for row in s['rows']:
            L.append(f"      '{row}',")
        L.append('    ],')
        L.append('  ),')
    L.append('};')
    L.append('')
    L.append('/// 친구마다 탈 때 쓰는 그림의 눈 가운데·목 높이 (그림 폭·높이 비율), 그릴 높이 (탈것 그림 px)')
    L.append('const Map<Zodiac, RiderSpec> riderSpecs = {')
    for cid in IDS:
        m = riders[cid]
        L.append(f"  Zodiac.{cid}: RiderSpec(sit: {'true' if m['sit'] else 'false'}, eyeX: {m['eyeX']:.4f}, "
                 f"neckY: {m['neckY']:.4f}, height: {m['height']:.1f}),")
    L.append('};')
    open(DART, 'w').write('\n'.join(L) + '\n')


def preview(previews, specs, riders):
    os.makedirs(PREVIEW, exist_ok=True)
    tiles = []
    for kind, base, masks, layers, sm, inner in previews:
        a = np.asarray(base.convert('RGBA')).astype(np.float32)
        o = a.copy()
        o[..., :3] = o[..., :3] * 0.35 + 255 * 0.65
        if 'body' in masks:
            o[layers['body'][..., 3] > 0, :3] = (230, 60, 140)
        if 'trim' in masks:
            o[layers['trim'][..., 3] > 0, :3] = (40, 120, 230)
        st = a.copy()
        st[..., :3] = st[..., :3] * 0.35 + 255 * 0.65
        st[sm, :3] = (250, 170, 60)
        st[inner, :3] = (60, 170, 90)
        p1 = apply_paint(a, layers['body'], '#1565E0')
        if 'trim' in layers:
            p1 = apply_paint(p1, layers['trim'], '#FFFFFF')
        p2 = apply_paint(a, layers['body'], '#7B3FD1')
        if 'trim' in layers:
            p2 = apply_paint(p2, layers['trim'], '#FFD000')
        p3 = apply_paint(a, layers['body'], '#2E2E36')
        row = [base] + [Image.fromarray(np.clip(x, 0, 255).astype(np.uint8), 'RGBA') for x in (o, st, p1, p2, p3)]
        tiles.append(row)
    cw = max(t.width for r in tiles for t in r) + 10
    chh = max(t.height for r in tiles for t in r) + 10
    sheet = Image.new('RGBA', (cw * 6, chh * len(tiles)), (200, 225, 245, 255))
    for i, r in enumerate(tiles):
        for j, t in enumerate(r):
            sheet.alpha_composite(t, (j * cw, i * chh))
    sheet.convert('RGB').save(os.path.join(PREVIEW, 'vehicle_masks.png'))
    print('미리 보기:', os.path.join(PREVIEW, 'vehicle_masks.png'))


if __name__ == '__main__':
    main()
