"""학교 지도 그림 만들기: 층별 시설안내도(사진) → 2배 픽셀 지도 PNG.

  python tools/make_map.py            # art/map/floor_1f.png ~ floor_5f.png, mini_*.png, data/map_art.gd
  python tools/make_map.py --preview  # 확인용으로 tools/../art/map/_preview.png 도 만든다

원본: old/docs/reference/classrooms-1.jpg ~ 5.jpg (1~5층 시설안내도, 가로 1000px)
하는 일
  1. 색으로 칸을 나눈다: 복도(회색) / S동(하늘) / A동(주황) / 중앙 홀 빈 곳(밝은 회색) / 그 밖(투명).
     기숙사 D동(연두)은 게임의 학교 지도에 넣지 않는다.
  2. 방 번호 글자·화장실 그림처럼 작은 얼룩은 지우고 둘레 색으로 메운다. 방과 방 사이 경계선은 남긴다.
  3. S동+A동이 들어가는 같은 네모로 다섯 층을 똑같이 잘라서 (층을 넘겨도 지도가 흔들리지 않게)
     큰 지도(화면 2배 픽셀)와 작은 지도 크기로 줄인다. 색은 scripts/art/palette.gd 의 값만 쓴다.
  4. 자른 자리와 배율을 data/map_art.gd 에 적는다 (minimap.gd 가 위치 점을 찍을 때 쓴다).

사진을 고쳐 그리고 싶으면 art/map/floor_*.png 를 Aseprite 로 직접 손봐도 된다.
그 뒤에는 이 도구를 다시 돌리지 말 것 (덮어쓴다).
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "old" / "docs" / "reference"
OUT = ROOT / "art" / "map"

# 칸 종류
NONE, HALL, S_ROOM, A_ROOM, VOID, LINE = 0, 1, 2, 3, 4, 5
# palette.gd 의 색 (지도 전용 색을 새로 만들지 않는다)
COLORS = {
    HALL: "b2bcc8",    # WALL_300  복도
    S_ROOM: "4c7ed1",  # BLUE_500  S동 교실
    A_ROOM: "e19d65",  # PEACH_500 A동 교실
    VOID: "f2cd59",    # PILLAR_300 중앙 홀의 뚫린 곳
    LINE: "06080e",    # NIGHT_950 방 사이 경계선
}
BIG_W, BIG_H = 280, 176      # 큰 지도 (화면에서는 2배: 560×352)
MINI_W, MINI_H = 60, 38      # 작은 지도 (화면에서는 2배: 120×76). 큰 지도와 가로세로 비율이 같아야 위치 점이 맞는다


def rgb(hexs):
    return tuple(int(hexs[i:i + 2], 16) for i in (0, 2, 4))


def classify(path):
    a = np.asarray(Image.open(path).convert("RGB")).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mx, mn = a.max(2), a.min(2)
    cls = np.zeros(a.shape[:2], np.uint8)
    cls[(mx - mn < 22) & (mx > 120) & (mx < 190)] = HALL
    cls[(mx - mn < 22) & (mx >= 190) & (mx < 232)] = VOID
    cls[(b > r + 40) & (g > r + 20) & (b > 150) & (r > 90)] = S_ROOM
    cls[(r > b + 60) & (r > 200) & (g > 120) & (g < 205)] = A_ROOM
    green = (g > b + 25) & (g > r + 8) & (r > 130)
    dark = (mx < 120)
    cls[:, 640:] = NONE          # 오른쪽은 방 이름 목록
    dark[:, 640:] = False
    cls[:110, :200] = NONE       # 왼쪽 위의 큰 "5F 시설안내" 글자
    dark[:110, :200] = False
    return cls, dark, green


def clean(cls, dark, green):
    """글자·작은 얼룩을 지우고, 방 사이 경계선만 LINE 으로 남긴다."""
    filled = cls != NONE
    # 건물 덩어리: 칠해진 칸 + 어두운 칸을 합쳐 구멍을 메운다. 기숙사(연두)에 붙은 덩어리는 버린다.
    body = ndimage.binary_closing(filled | dark, iterations=2)
    lab, n = ndimage.label(body)
    keep = np.zeros_like(body)
    for i in range(1, n + 1):
        m = lab == i
        area = m.sum()
        if area < 3000:
            continue
        rooms = ((cls == S_ROOM) | (cls == A_ROOM))[m].sum()
        if rooms < 2000:          # 교실이 거의 없는 덩어리 = 기숙사 쪽 복도
            continue
        keep |= m
    # 기숙사 건물과 그 복도: 연두색 가까이에 있는 회색은 뺀다
    near_green = ndimage.binary_dilation(green, iterations=14)
    keep &= ~(near_green & ((cls == HALL) | (cls == NONE) | green))
    # 어느 색에도 속하지 않는 칸(선·글자) 가운데 길게 이어진 덩어리만 경계선, 나머지는 글자
    unknown = keep & (cls == NONE) & ~green
    dl, dn = ndimage.label(unknown, structure=np.ones((3, 3)))
    sizes = ndimage.sum(unknown, dl, range(1, dn + 1))
    objs = ndimage.find_objects(dl)
    line = np.zeros_like(dark)
    for i, sl in enumerate(objs):
        hgt = sl[0].stop - sl[0].start
        wid = sl[1].stop - sl[1].start
        if max(hgt, wid) >= 30 and sizes[i] >= 30:
            line |= dl == i + 1
    # 빈 칸(글자가 있던 자리 포함)을 가장 가까운 칠해진 칸의 색으로 메운다
    known = (cls != NONE) & keep
    idx = ndimage.distance_transform_edt(~known, return_distances=False, return_indices=True)
    out = cls[idx[0], idx[1]]
    out[~keep] = NONE
    # 중앙 홀의 "빈 곳"은 큰 덩어리만 인정 (밝은 회색 잡티는 복도로)
    vl, vn = ndimage.label(out == VOID)
    for i in range(1, vn + 1):
        if (vl == i).sum() < 1500:
            out[vl == i] = HALL
    # 가는 가지(기숙사로 이어지는 통로 자투리)는 깎아 낸다: 복도보다 가는 것은 사라진다
    solid = ndimage.binary_opening(out != NONE, structure=np.ones((3, 3)), iterations=3)
    out[~solid] = NONE
    out[line & keep & solid] = LINE
    # 떨어져 나온 작은 조각(기숙사 쪽 자투리)은 버린다. 1층의 별채(A110·A111)처럼 큰 덩어리는 남긴다.
    sl, sn = ndimage.label(out != NONE)
    for i in range(1, sn + 1):
        if (sl == i).sum() < 4000:
            out[sl == i] = NONE
    return out


def shrink(cls, box, w, h, lines=True, hall_first=False):
    """box(x0, y0, x1, y1) 를 w×h 칸으로 줄인다. 한 칸 안에서 가장 많은 종류가 그 칸의 색.
    hall_first: 작은 지도에서 가는 복도가 교실 색에 묻혀 끊기지 않게, 복도가 1/5 만 걸쳐도 복도로 칠한다."""
    x0, y0, x1, y1 = box
    out = np.zeros((h, w), np.uint8)
    xs = np.linspace(x0, x1, w + 1)
    ys = np.linspace(y0, y1, h + 1)
    H, W = cls.shape
    for j in range(h):
        ya, yb = int(ys[j]), max(int(ys[j]) + 1, int(np.ceil(ys[j + 1])))
        for i in range(w):
            xa, xb = int(xs[i]), max(int(xs[i]) + 1, int(np.ceil(xs[i + 1])))
            if ya < 0 or xa < 0 or yb > H or xb > W:
                continue
            blk = cls[ya:yb, xa:xb].ravel()
            cnt = np.bincount(blk, minlength=6)
            n = blk.size
            if cnt[NONE] > n * 0.5:
                continue
            if lines and cnt[LINE] >= max(2, n * 0.2):
                out[j, i] = LINE
                continue
            if hall_first and cnt[HALL] >= n * 0.2:
                out[j, i] = HALL
                continue
            cnt[NONE] = 0
            cnt[LINE] = 0
            out[j, i] = int(cnt.argmax()) if cnt.sum() > 0 else LINE
    return out


def thin(grid):
    """뭉친 선(글자 자국, 옥상 빗금)을 지운다: 둘레 8칸 중 선이 5칸 이상이면 선이 아니라 얼룩이다."""
    g = grid.copy()
    for _ in range(3):
        line = g == LINE
        near = ndimage.convolve(line.astype(int), np.ones((3, 3), int), mode="constant") - line
        blob = line & (near >= 5)
        if not blob.any():
            break
        known = (g != LINE) & (g != NONE)
        idx = ndimage.distance_transform_edt(~known, return_distances=False, return_indices=True)
        g[blob] = g[idx[0], idx[1]][blob]
    # 끝이 어디에도 닿지 않는 한 칸짜리 점도 지운다
    line = g == LINE
    near = ndimage.convolve(line.astype(int), np.ones((3, 3), int), mode="constant") - line
    lone = line & (near == 0)
    known = (g != LINE) & (g != NONE)
    idx = ndimage.distance_transform_edt(~known, return_distances=False, return_indices=True)
    g[lone] = g[idx[0], idx[1]][lone]
    return g


def extend_wing(out):
    """사진 아래 끝에 잘린 서쪽 수학 구역(S515·S517) 끝을 이어 그린다.
    사진 맨 아랫줄에 걸친 건물을 비스듬한 날개 방향으로 늘리고, 날개와 직각인 끝선으로 닫는다."""
    filled = np.where((out != NONE).any(1))[0]
    if filled.size == 0 or filled.max() < out.shape[0] - 12:
        return out              # 사진 아래 끝에 닿지 않았다 (잘리지 않았다)
    out = out[:filled.max() + 1]
    H, W = out.shape
    # 맨 아랫줄은 사진 가장자리에 걸쳐 들쭉날쭉하므로, 조금 위의 온전한 줄(r0)을 본으로 삼는다
    r0 = H - 1 - 10
    row = out[r0]
    cols = np.where(row != NONE)[0]
    if cols.size == 0:
        return out
    xl, xr = int(cols.min()), int(cols.max())
    # 날개의 기울기 (아래로 한 줄 갈 때 가로로 움직이는 칸 수): r0 위 80줄의 왼쪽 끝으로 잰다
    ys, xs = [], []
    for y in range(r0 - 80, r0 + 1):
        c = np.where(out[y, max(0, xl - 80):xr + 1] != NONE)[0]
        if c.size:
            ys.append(y)
            xs.append(c.min() + max(0, xl - 80))
    sl = float(np.polyfit(ys, xs, 1)[0]) if len(ys) > 10 else 0.0
    if sl == 0.0:
        return out
    ext = int(abs(sl) * (xr - xl)) + (H - 1 - r0) + 4
    g = np.zeros((r0 + 1 + ext, W), np.uint8)
    g[:r0 + 1] = out[:r0 + 1]
    seg = row[xl:xr + 1].copy()
    seg[seg == NONE] = HALL      # 두 줄의 방 사이 빈틈은 복도로 (끝에 홈이 파이지 않게)
    # 끝선: 원래 사진 맨 아랫줄의 왼쪽 모서리에서 날개와 직각으로 긋는다
    corner_i = H - 1 - r0
    for i in range(1, ext + 1):
        sh = int(round(sl * i))
        a, b = xl + sh, xr + 1 + sh
        if a < 0 or b > W:
            continue
        x = np.arange(a, b)
        keep = (x - sh - xl) * sl + i <= corner_i
        g[r0 + i, a:b][keep] = seg[keep]
    return g


def tidy(grid, keep_lines=True):
    """픽셀 사이 빈틈과 잡티를 없앤다.
      - 건물 안에 갇힌 투명 칸(배경이 비쳐 보이는 구멍) → 둘레에서 가장 많은 색으로 메운다
      - 상하좌우 네 이웃이 모두 다른 색인 외톨이 칸 → 이웃에서 가장 많은 색
      - 경계선(LINE) 조각 가운데 3칸 이하로 짧은 것(방 번호 글자 자국) → 둘레 색
    """
    g = grid.copy()
    solid = ndimage.binary_fill_holes(g != NONE)
    for _ in range(4):
        changed = False
        # 1) 구멍과 오목하게 파인 한 칸짜리 틈
        pad = np.pad(g, 1, constant_values=NONE)
        nb = np.stack([pad[:-2, 1:-1], pad[2:, 1:-1], pad[1:-1, :-2], pad[1:-1, 2:]])
        filled_nb = (nb != NONE).sum(0)
        hole = (g == NONE) & (solid | (filled_nb >= 3))
        # 2) 외톨이 칸 (선은 1)에서 따로 본다)
        same = (nb == g[None]).sum(0)
        lone = (g != NONE) & (same == 0) & ((g != LINE) | (not keep_lines))
        fix = hole | lone
        if fix.any():
            ys, xs = np.nonzero(fix)
            for y, x in zip(ys, xs):
                vals = [v for v in nb[:, y, x] if v != NONE and (v != LINE or not keep_lines)]
                if not vals:
                    vals = [v for v in nb[:, y, x] if v != NONE]
                if vals:
                    v = max(set(vals), key=vals.count)
                    if g[y, x] != v:
                        g[y, x] = v
                        changed = True
        if not changed:
            break
    # 3) 다른 색 방 안에 떨어진 작은 색 조각 (교실 안의 복도색 점, 복도 안의 교실색 점)
    small = 6 if keep_lines else 2
    for k in (HALL, S_ROOM, A_ROOM, VOID):
        m = g == k
        cl, cn = ndimage.label(m)
        sizes = ndimage.sum(m, cl, range(1, cn + 1))
        for i, s in enumerate(sizes):
            if s > small:
                continue
            piece = cl == i + 1
            ring = ndimage.binary_dilation(piece) & ~piece
            vals = [v for v in g[ring] if v not in (NONE, LINE, k)]
            if vals:
                g[piece] = max(set(vals), key=vals.count)
    if keep_lines:
        # 4) 빗금처럼 선이 촘촘한 곳(4층 시청각실 객석 그림 등)은 선이 아니라 무늬다 → 지운다
        line = g == LINE
        dens = ndimage.uniform_filter(line.astype(float), size=9, mode="constant")
        hatch = ndimage.binary_dilation(dens >= 0.30, iterations=3) & line
        if hatch.any():
            rooms = (g != LINE) & (g != NONE)
            idx = ndimage.distance_transform_edt(~rooms, return_distances=False, return_indices=True)
            g[hatch] = g[idx[0], idx[1]][hatch]
        line = g == LINE
        ll, ln = ndimage.label(line, structure=np.ones((3, 3)))
        sizes = ndimage.sum(line, ll, range(1, ln + 1))
        rooms = (g != LINE) & (g != NONE)
        idx = ndimage.distance_transform_edt(~rooms, return_distances=False, return_indices=True)
        for i, s in enumerate(sizes):
            if s <= 6:
                m = ll == i + 1
                g[m] = g[idx[0], idx[1]][m]
    return g


def _neighbors8(g):
    pad = np.pad(g, 1, constant_values=NONE)
    H, W = g.shape
    return np.stack([pad[1 + dy:1 + dy + H, 1 + dx:1 + dx + W]
                     for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dy or dx])


# 둘레 8칸을 시계 방향으로 (끝점 찾기: 둘레를 한 바퀴 돌며 선이 몇 번 시작되나)
_RING = [(-1, -1), (-1, 0), (-1, 1), (0, 1), (1, 1), (1, 0), (1, -1), (0, -1)]


def _ring(g):
    pad = np.pad(g, 1, constant_values=NONE)
    H, W = g.shape
    return np.stack([pad[1 + dy:1 + dy + H, 1 + dx:1 + dx + W] for dy, dx in _RING])


def prune_lines(g):
    """방 한가운데에서 끊긴 경계선(사진의 글자·그림 자국이 남긴 선)을 끝에서부터 지운다.
    선 끝 칸(둘레를 돌 때 선이 한 번만 나타나는 칸)의 둘레가 모두 같은 방 색이면
    '어디에도 닿지 않은 끝' → 그 방 색으로 바꾸고, 다음 끝으로 넘어간다."""
    g = g.copy()
    for _ in range(120):
        line = g == LINE
        nb = _ring(g)
        on = nb == LINE
        starts = (on & ~np.roll(on, 1, axis=0)).sum(0)
        end = line & (starts <= 1)
        other = np.where(on, 255, nb)
        has_none = (other == NONE).any(0)
        kinds = [(other == k).any(0) for k in (HALL, S_ROOM, A_ROOM, VOID)]
        n_kinds = np.sum(kinds, axis=0)
        free = end & ~has_none & (n_kinds == 1)
        if not free.any():
            break
        for k, m in zip((HALL, S_ROOM, A_ROOM, VOID), kinds):
            g[free & m] = k
    return g


def remove_spikes(g, size, body=150):
    """건물 밖으로 가늘게 삐져나와 어디로도 이어지지 않는 부분(사진의 기숙사 연결 통로 끝 등)을 지운다.
    size×size 네모가 들어가지 않는 가는 부분 가운데, 큰 덩어리(body 칸 이상) 하나에만 붙은 것을 지운다.
    (두 덩어리를 잇는 복도는 둔다. 가시 끝에 달린 작은 덩어리도 함께 지운다.)"""
    g = g.copy()
    for _ in range(3):
        solid = g != NONE
        opened = ndimage.binary_opening(solid, structure=np.ones((size, size), bool))
        lab_o, no = ndimage.label(opened, structure=np.ones((3, 3)))
        osz = ndimage.sum(opened, lab_o, range(1, no + 1))
        bodies = {i + 1 for i in range(no) if osz[i] >= body}
        thin_part = solid & ~opened
        lab_t, nt = ndimage.label(thin_part, structure=np.ones((3, 3)))
        removed = False
        for i in range(1, nt + 1):
            comp = lab_t == i
            if comp.sum() < 4:
                continue               # 모서리 한두 칸은 그대로 (사선 가장자리가 깎이지 않게)
            ring = ndimage.binary_dilation(comp, structure=np.ones((3, 3))) & opened
            touch = set(np.unique(lab_o[ring])) - {0}
            if len(touch & bodies) <= 1:
                g[comp] = NONE
                for j in touch - bodies:          # 끝에 달린 작은 덩어리
                    g[lab_o == j] = NONE
                removed = True
        if not removed:
            break
    # 어디에도 붙지 않은 작은 조각
    lab, n = ndimage.label(g != NONE, structure=np.ones((3, 3)))
    sz = ndimage.sum(g != NONE, lab, range(1, n + 1))
    for i in range(n):
        if sz[i] < body / 3:
            g[lab == i + 1] = NONE
    return g


def fill_notches(g, rounds=2):
    """가장자리에 한두 칸 파인 홈을 메운다: 둘레 8칸 중 5칸 이상이 건물이면 건물."""
    g = g.copy()
    for _ in range(rounds):
        nb = _neighbors8(g)
        solid_n = (nb != NONE).sum(0)
        notch = (g == NONE) & (solid_n >= 5)
        if not notch.any():
            break
        ys, xs = np.nonzero(notch)
        for y, x in zip(ys, xs):
            vals = [int(v) for v in nb[:, y, x] if v not in (NONE, LINE)]
            if vals:
                g[y, x] = max(set(vals), key=vals.count)
    return g


def match_outline(mini, big_solid):
    """작은 지도의 바깥 모양을 다듬은 큰 지도에 맞춘다: 큰 지도에서 1/4 도 안 차는 칸은 비운다.
    (큰 지도에서 지운 가시·조각이 작은 지도에만 남지 않게)"""
    h, w = mini.shape
    H, W = big_solid.shape
    out = mini.copy()
    ys = np.linspace(0, H, h + 1)
    xs = np.linspace(0, W, w + 1)
    for j in range(h):
        for i in range(w):
            blk = big_solid[int(ys[j]):max(int(ys[j]) + 1, int(np.ceil(ys[j + 1]))),
                            int(xs[i]):max(int(xs[i]) + 1, int(np.ceil(xs[i + 1])))]
            if blk.mean() < 0.25:
                out[j, i] = NONE
    return out


def polish(g, big):
    """지도를 깔끔하게: 잘린 경계선, 삐져나온 가시, 가장자리 홈."""
    g = remove_spikes(g, 5, 150) if big else remove_spikes(g, 2, 12)
    g = fill_notches(g)
    if big:
        g = prune_lines(g)
    return g


def outline(grid):
    """건물 바깥 둘레에 경계선 한 칸. (건물 안쪽 가장자리 칸을 LINE 으로 바꾼다)"""
    solid = grid != NONE
    inner = ndimage.binary_erosion(solid, structure=np.ones((3, 3)), border_value=0)
    g = grid.copy()
    g[solid & ~inner] = LINE
    return g


def to_image(grid):
    h, w = grid.shape
    im = np.zeros((h, w, 4), np.uint8)
    for k, hx in COLORS.items():
        im[grid == k] = rgb(hx) + (255,)
    return Image.fromarray(im, "RGBA")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    floors = {}
    for n in range(1, 6):
        cls, dark, green = classify(SRC / f"classrooms-{n}.jpg")
        floors[n] = extend_wing(clean(cls, dark, green))
    # 다섯 층을 모두 담는 네모 (큰 지도 비율에 맞춘다)
    x0 = min(np.where(f != NONE)[1].min() for f in floors.values()) - 6
    x1 = max(np.where(f != NONE)[1].max() for f in floors.values()) + 6
    y0 = min(np.where(f != NONE)[0].min() for f in floors.values()) - 6
    y1 = max(np.where(f != NONE)[0].max() for f in floors.values()) + 6
    # 사진마다 세로 위치가 몇 픽셀씩 다르므로, S동 복도 아래 끝(가장 아래 칸)을 기준으로 맞춘다
    base = {n: np.where(f != NONE)[0].max() for n, f in floors.items()}
    cw, ch = x1 - x0, y1 - y0
    want = BIG_W / BIG_H
    if cw / ch < want:
        pad = (ch * want - cw) / 2.0
        x0 -= pad
        x1 += pad
    else:
        pad = (cw / want - ch) / 2.0
        y0 -= pad
        y1 += pad
    sheet = []
    lines = ["extends RefCounted",
             "## 학교 지도 그림의 자리. tools/make_map.py 가 만든다 (손으로 고치지 말 것).",
             "##   crop = 원본 안내도(가로 1000px)에서 잘라 낸 네모 [x, y, w, h]. 층마다 세로로 몇 px 씩 다르다.",
             "##   big / mini = 그림 경로 (화면에는 2배로 그린다)",
             "", "const FLOORS := {"]
    for n, f in floors.items():
        dy = base[n] - base[5]
        box = (x0, y0 + dy, x1, y1 + dy)
        clean_big = polish(tidy(thin(shrink(f, box, BIG_W, BIG_H))), True)
        big = outline(clean_big)
        mini = tidy(shrink(f, box, MINI_W, MINI_H, lines=False, hall_first=True), keep_lines=False)
        mini = polish(match_outline(mini, clean_big != NONE), False)
        to_image(big).save(OUT / f"floor_{n}f.png")
        to_image(mini).save(OUT / f"mini_{n}f.png")
        sheet.append(to_image(big))
        lines.append('\t"%dF": {"crop": [%.1f, %.1f, %.1f, %.1f], "big": "res://art/map/floor_%df.png", "mini": "res://art/map/mini_%df.png"},'
                     % (n, box[0], box[1], box[2] - box[0], box[3] - box[1], n, n))
    lines += ["}", ""]
    (ROOT / "data" / "map_art.gd").write_text("\n".join(lines), encoding="utf-8", newline="\n")
    if "--preview" in sys.argv:
        pv = Image.new("RGBA", (BIG_W * 2 * 3, BIG_H * 2 * 2), (40, 44, 60, 255))
        for i, im in enumerate(sheet):
            big2 = im.resize((BIG_W * 2, BIG_H * 2), Image.NEAREST)
            pv.paste(big2, ((i % 3) * BIG_W * 2, (i // 3) * BIG_H * 2), big2)
        pv.save(sys.argv[sys.argv.index("--preview") + 1])
    print("ok", (x0, y0, x1, y1))


if __name__ == "__main__":
    main()
