"""[더 쓰지 않음] 지금 art/chars/player.png 는 tools/player_pixels.py 가 만든다.
이 도구를 돌리면 그 그림을 덮어쓰니 돌리지 말 것.

주인공 스프라이트 시트 만들기: 큰 시안 그림(자홍 배경, 6열×4행) → 게임용 2배 픽셀 시트.

  python tools/make_player.py [--preview 경로.png]

원본: art/src/player_sheet.png  (1536×1024, 한 칸 256×256, 배경 #FF00FF)
        1행 앞   : 대기 2 + 걷기 4
        2행 옆(오른쪽) : 대기 2 + 걷기 4
        3행 뒤   : 대기 2 + 걷기 4
        4행 앞-대각선(오른쪽 아래) : 대기 2 + 달리기 4
      art/src/player_sheet2.png (같은 규격, 없어도 된다)
        1행 앞 달리기 (1열은 선 그림, 2~5열 달리기)   2행 옆 달리기 (1~4열)
        3행 뒤 달리기 (2~5열)                        4행 뒤-대각선: 대기 2 + 걷기 2
결과: art/chars/player.png  (한 칸 24×32, 10열×5행 = 240×160. 화면에는 2배로 그린다)
        행: 0 앞 / 1 앞-대각선 / 2 옆 / 3 뒤-대각선 / 4 뒤   (왼쪽은 게임에서 좌우로 뒤집는다)
        열: 0~1 대기 / 2~5 걷기 / 6~9 달리기
      원본에 없는 칸은 가장 가까운 그림으로 채운다 (앞-대각선 걷기 = 달리기 그림, 뒤-대각선 달리기 = 걷기 그림).
      그 칸을 Aseprite 로 새로 그려 넣으면 게임에 바로 나온다. 그 뒤에는 이 도구를 다시 돌리지 말 것.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art" / "src" / "player_sheet.png"
SRC2 = ROOT / "art" / "src" / "player_sheet2.png"
OUT = ROOT / "art" / "chars" / "player.png"
CW, CH = 24, 32          # 결과 한 칸
BASE = 30                # 발이 닿는 줄 (칸 안의 y)
TALL = 28                # 캐릭터 키 (픽셀)
OUTLINE = (42, 30, 61)   # palette.gd VIOLET_700
COLORS = 20


def load_cells(path, pal=None):
    """시트 한 장을 칸으로 나눈다. pal 을 주면 그 팔레트로 색을 묶는다 (두 장의 색을 맞추려고)."""
    src = Image.open(path).convert("RGB")
    im = np.asarray(src).astype(float)
    r, g, b = im[..., 0], im[..., 1], im[..., 2]
    # 색을 먼저 묶는다 (캐릭터 픽셀만으로 팔레트를 만든다): 줄일 때 "가장 많은 색"을 고를 수 있게
    fg = (np.minimum(r, b) - g) < 60
    if pal is None:
        strip = Image.fromarray(im[fg].astype(np.uint8).reshape(1, -1, 3), "RGB")
        pal = strip.quantize(COLORS, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    im = np.asarray(src.quantize(palette=pal, dither=Image.Dither.NONE).convert("RGB")).astype(float)
    # 자홍 배경일수록 0, 캐릭터일수록 1
    key = np.clip((np.minimum(r, b) - g) / 140.0, 0, 1)
    alpha = 1.0 - key
    alpha[alpha < 0.35] = 0
    rows, cols = 4, 6
    h, w = im.shape[0] // rows, im.shape[1] // cols
    cells = []
    for j in range(rows):
        row = []
        for i in range(cols):
            a = alpha[j * h:(j + 1) * h, i * w:(i + 1) * w]
            c = im[j * h:(j + 1) * h, i * w:(i + 1) * w]
            # 가장 큰 덩어리만 (옆 칸에서 넘어온 조각 제거)
            lab, n = ndimage.label(a > 0.5)
            if n > 1:
                sizes = ndimage.sum(a > 0.5, lab, range(1, n + 1))
                a = a * (lab == (int(np.argmax(sizes)) + 1))
            row.append((c, a))
        cells.append(row)
    return cells, pal


def bbox(a):
    ys, xs = np.where(a > 0.5)
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1


def shrink(cell, scale):
    """한 칸을 줄여서 24×32 칸에 놓는다. 머리 가운데를 칸 가운데에, 발을 BASE 줄에 맞춘다."""
    c, a = cell
    x0, y0, x1, y1 = bbox(a)
    head = a[y0:y0 + int((y1 - y0) * 0.45)]
    hx = np.where(head > 0.5)[1]
    cx = (hx.min() + hx.max() + 1) / 2.0
    out = np.zeros((CH, CW, 4))
    for oy in range(CH):
        for ox in range(CW):
            # 결과 픽셀 (ox, oy) 가 덮는 원본 네모
            sx0 = cx + (ox - CW / 2.0) / scale
            sy0 = y1 + (oy - BASE) / scale
            xa, xb = int(round(sx0)), int(round(sx0 + 1 / scale))
            ya, yb = int(round(sy0)), int(round(sy0 + 1 / scale))
            xa, ya = max(xa, 0), max(ya, 0)
            if xb <= xa or yb <= ya or ya >= a.shape[0] or xa >= a.shape[1]:
                continue
            aa = a[ya:yb, xa:xb]
            if aa.size == 0 or aa.mean() < 0.5:
                continue
            cc = c[ya:yb, xa:xb].reshape(-1, 3)
            ww = aa.reshape(-1)
            # 가장 많이 나온 색 (원본을 먼저 몇 색으로 묶어 두었으므로 번지지 않는다)
            sel = cc[ww > 0.5].astype(int)
            keys = sel[:, 0] * 65536 + sel[:, 1] * 256 + sel[:, 2]
            vals, cnt = np.unique(keys, return_counts=True)
            k = int(vals[np.argmax(cnt)])
            out[oy, ox, :3] = (k >> 16, (k >> 8) & 255, k & 255)
            out[oy, ox, 3] = 255
    return out


EYE = (20, 16, 24)
TIE = (189, 45, 67)      # palette.gd SIGNAL


def is_skin(px):
    r, g, b = int(px[0]), int(px[1]), int(px[2])
    return r > 190 and g > 150 and b > 110 and r > b + 30


def touch_up(q, solid):
    """줄이면서 사라진 눈과 넥타이를 다시 찍는다. 얼굴(살색) 자리를 찾아 그 안에 놓는다."""
    for j in range(5):
        for i in range(10):
            y0, x0 = j * CH, i * CW
            skin = np.zeros((CH, CW), bool)
            for y in range(CH):
                for x in range(CW):
                    if solid[y0 + y, x0 + x] and y < 20 and is_skin(q[y0 + y, x0 + x]):
                        skin[y, x] = True
            if skin.sum() < 6 or j >= 3:          # 뒷모습에는 얼굴이 없다
                continue
            ys, xs = np.where(skin)
            top, bot, lft, rgt = ys.min(), ys.max(), xs.min(), xs.max()
            ey = top + max(1, (bot - top) // 3)
            if j == 0:        # 앞: 눈 둘, 넥타이
                for ex in (lft + 1, rgt - 1):
                    q[y0 + ey, x0 + ex] = EYE
                    q[y0 + ey + 1, x0 + ex] = EYE
                cx = (lft + rgt + 1) // 2
                for ty in (bot + 2, bot + 3):
                    q[y0 + ty, x0 + cx] = TIE
            elif j == 1:      # 앞-대각선: 눈 둘 (오른쪽으로 치우침)
                for ex in (rgt - 1, max(lft + 1, rgt - 5)):
                    q[y0 + ey, x0 + ex] = EYE
                    q[y0 + ey + 1, x0 + ex] = EYE
            else:             # 옆: 눈 하나
                q[y0 + ey, x0 + rgt - 1] = EYE
                q[y0 + ey + 1, x0 + rgt - 1] = EYE


def main():
    cells, pal = load_cells(SRC)
    x0, y0, x1, y1 = bbox(cells[0][0][1])
    scale = TALL / float(y1 - y0)
    front, side, back, diag = [[shrink(c, scale) for c in row] for row in cells]
    # 두 번째 시안 (있으면): 앞·옆·뒤 달리기와 뒤-대각선
    f_run, s_run, b_run = front[2:6], side[2:6], back[2:6]
    bd_idle, bd_walk = back[0:2], back[2:6]
    if SRC2.exists():
        cells2, _ = load_cells(SRC2, pal)
        x0, y0, x1, y1 = bbox(cells2[0][0][1])          # 1행 1열은 서 있는 그림
        scale2 = TALL / float(y1 - y0)
        r_front, r_side, r_back, bdiag = [[shrink(c, scale2) for c in row] for row in cells2]
        f_run, s_run, b_run = r_front[1:5], r_side[0:4], r_back[1:5]
        bd_idle = bdiag[0:2]
        bd_walk = [bdiag[2], bdiag[0], bdiag[3], bdiag[1]]      # 걷는 그림이 두 장뿐이라 선 그림을 사이에 끼운다
    #        대기      걷기        달리기
    layout = [
        front[0:2] + front[2:6] + f_run,          # 0 앞
        diag[0:2] + diag[2:6] + diag[2:6],        # 1 앞-대각선 (걷기도 달리기 그림)
        side[0:2] + side[2:6] + s_run,            # 2 옆
        bd_idle + bd_walk + bd_walk,              # 3 뒤-대각선 (달리기도 걷기 그림)
        back[0:2] + back[2:6] + b_run,            # 4 뒤
    ]
    sheet = np.zeros((CH * 5, CW * 10, 4))
    for j, row in enumerate(layout):
        for i, cell in enumerate(row):
            sheet[j * CH:(j + 1) * CH, i * CW:(i + 1) * CW] = cell
    solid = sheet[..., 3] > 0
    q = sheet[..., :3].astype(np.uint8)
    touch_up(q, solid)
    # 바깥 테두리: 실루엣 가장자리를 한 가지 짙은 색으로
    edge = solid & ~ndimage.binary_erosion(solid, structure=[[0, 1, 0], [1, 1, 1], [0, 1, 0]], border_value=0)
    q = q.copy()
    q[edge] = OUTLINE
    out = np.dstack([q, (solid * 255).astype(np.uint8)])
    OUT.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(out, "RGBA").save(OUT)
    if "--preview" in sys.argv:
        im = Image.fromarray(out, "RGBA")
        bg = Image.new("RGBA", im.size, (148, 141, 132, 255))
        bg.paste(im, (0, 0), im)
        bg.resize((im.width * 5, im.height * 5), Image.NEAREST).save(sys.argv[sys.argv.index("--preview") + 1])
    print("ok", out.shape)


if __name__ == "__main__":
    main()
