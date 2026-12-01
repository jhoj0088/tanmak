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
MINI_W, MINI_H = 59, 31      # 작은 지도 (화면에서는 2배: 118×62)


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


def shrink(cls, box, w, h, lines=True):
    """box(x0, y0, x1, y1) 를 w×h 칸으로 줄인다. 한 칸 안에서 가장 많은 종류가 그 칸의 색."""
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
        floors[n] = clean(cls, dark, green)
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
        big = outline(thin(shrink(f, box, BIG_W, BIG_H)))
        mini = shrink(f, box, MINI_W, MINI_H, lines=False)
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
