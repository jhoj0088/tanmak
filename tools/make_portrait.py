"""초상화 만들기: 자홍(#FF00FF) 배경의 큰 상반신 그림 → 대화용 96×96(투명) + 전투용 64×64(배경 있음, 좌우 반전).

  python tools/make_portrait.py art/src/portrait_player.png player
      → art/portraits/player.png , art/battle_ui/px2/player_portrait_m.png
대화창의 주인공은 왼쪽에 서서 오른쪽을 보고, 전투 칸은 오른쪽이라 왼쪽을 본다.
결과를 Aseprite 로 손봤으면 이 도구를 다시 돌리지 말 것 (덮어쓴다).
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
BG, BG2 = (70, 90, 124), (44, 60, 88)      # 전투 칸 배경
OUTLINE = (42, 30, 61)


def shrink(src, n):
    a = np.asarray(src).astype(int)
    solid = np.minimum(a[..., 0], a[..., 2]) - a[..., 1] < 70
    ys = np.where(solid.sum(1) > 20)[0]
    a, solid = a[:ys.max() - 2], solid[:ys.max() - 2]       # 아래 끝의 빈 줄을 잘라 바닥에 붙인다
    strip = Image.fromarray(a[solid].astype(np.uint8)[None], "RGB")
    pal = strip.quantize(28, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    # 넓이만 보면 사라지는 강조색
    p = pal.getpalette()[:28 * 3] + [242, 205, 89]
    pal.putpalette(p + [0] * (768 - len(p)))
    idx = np.asarray(Image.fromarray(a.astype(np.uint8), "RGB").quantize(palette=pal, dither=Image.Dither.NONE))
    table = np.array(p).reshape(-1, 3)
    H, W = solid.shape
    s = W / n
    out = np.zeros((n, n, 4), np.uint8)
    for y in range(n):
        y0 = H - (n - y) * s
        for x in range(n):
            sl = (slice(max(0, int(y0)), max(0, int(y0 + s))), slice(int(x * s), int((x + 1) * s)))
            m = solid[sl]
            if m.size == 0 or m.mean() < 0.5:
                continue
            out[y, x, :3] = table[np.bincount(idx[sl][m]).argmax()]
            out[y, x, 3] = 255
    # 배경의 자홍이 비친 가장자리 칸은 짙은 테두리색으로
    o = out.astype(int)
    pink = (o[..., 3] > 0) & (np.minimum(o[..., 0], o[..., 2]) - o[..., 1] > 45)
    out[pink, :3] = OUTLINE
    return out


def main():
    src = Image.open(ROOT / sys.argv[1]).convert("RGB")
    name = sys.argv[2]
    (ROOT / "art" / "portraits").mkdir(exist_ok=True)
    Image.fromarray(shrink(src, 96), "RGBA").save(ROOT / "art" / "portraits" / (name + ".png"))
    b = shrink(src, 64)[:, ::-1].copy()
    # 반전하면서 반대쪽 가슴으로 간 금색 배지를 제자리로
    o = b.astype(int)
    gold = (o[..., 3] > 0) & (o[..., 0] > 190) & (o[..., 1] > 150) & (o[..., 2] < 130)
    gold[:48] = False
    for y, x in zip(*np.where(gold)):
        c = b[y, x].copy()
        b[y, x] = b[y, x - 3]
        b[y, 63 - x] = c
    for y in range(64):
        for x in range(64):
            if b[y, x, 3] == 0:
                b[y, x] = (BG2 if (y > 40 or (y > 32 and (x + y) % 2 == 0)) else BG) + (255,)
    Image.fromarray(b, "RGBA").save(ROOT / "art" / "battle_ui" / "px2" / (name + "_portrait_m.png"))
    print("ok")


if __name__ == "__main__":
    main()
