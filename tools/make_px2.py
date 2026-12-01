"""전투 그림을 '2배 픽셀' 원본으로 바꾼다 (docs/RESTRUCTURE.md 5장, 6장).

art/battle_ui/ 의 1배 그림을 읽어 art/battle_ui/px2/ 에 절반(또는 1/3) 크기의 원본을 만든다.
게임은 px2 폴더의 그림을 화면에 2배로 그린다. 새 그림을 Aseprite 로 직접 그리면 이 변환은 필요 없다:
같은 이름으로 px2 폴더에 넣으면 그것이 쓰인다.

    python tools/make_px2.py

- 초상화(150×150): 인물이 3픽셀 덩어리로 그려져 있어 1/3 로 줄여 50×50 을 만들고,
  64×64 칸 가운데에 놓은 뒤 가장자리 한 줄을 바깥으로 이어 붙여 칸을 채운다.
- 전장의 적, 전장 배경: 2×2 칸에서 가장 많은 색을 골라 절반으로 줄인다.
- 탄: 줄이지 않고 이 파일의 칸 그림(BULLETS)으로 새로 찍는다.
"""
import os
from collections import Counter
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "art", "battle_ui")
OUT = os.path.join(ROOT, "px2")


def shrink(im, k):
    """k×k 칸마다 가장 많은 색 하나를 고른다 (투명보다 불투명을 먼저)."""
    im = im.convert("RGBA")
    w, h = im.size
    w2, h2 = (w + k - 1) // k, (h + k - 1) // k
    src = im.load()
    out = Image.new("RGBA", (w2, h2), (0, 0, 0, 0))
    dst = out.load()
    for y in range(h2):
        for x in range(w2):
            cells = [src[xx, yy] for yy in range(y * k, min(h, y * k + k)) for xx in range(x * k, min(w, x * k + k))]
            solid = [c for c in cells if c[3] > 127]
            if len(solid) * 2 >= len(cells):
                dst[x, y] = Counter(solid).most_common(1)[0][0][:3] + (255,)
    return out


def portrait(name):
    small = shrink(Image.open(os.path.join(ROOT, name + ".png")), 3)
    w, h = small.size
    out = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    ox, oy = (64 - w) // 2, 64 - h          # 아래 가운데
    out.paste(small, (ox, oy))
    px = out.load()
    # 50×50 을 64×64 칸에 맞춘다. 바깥 여백은 배경색 한 가지로 채우고,
    # 가장자리가 인물(배경과 색이 많이 다른 칸)이면 그 색을 바깥으로 이어 붙인다 (잘린 어깨가 칸 끝까지 간다).
    sp = small.load()
    border = [sp[x, y] for x in range(w) for y in (0, 1)] + [sp[x, y] for y in range(h // 2) for x in (0, w - 1)]
    bg = Counter(border).most_common(1)[0][0]

    def body(c):
        return sum(abs(c[k] - bg[k]) for k in range(3)) > 60

    for y in range(64):
        for x in range(64):
            if px[x, y][3] == 0:
                px[x, y] = bg
    for y in range(oy, oy + h):
        if body(px[ox, y]):
            for x in range(ox):
                px[x, y] = px[ox, y]
        if body(px[ox + w - 1, y]):
            for x in range(ox + w, 64):
                px[x, y] = px[ox + w - 1, y]
    for x in range(64):
        if body(px[x, oy + h - 1]):
            for y in range(oy + h, 64):
                px[x, y] = px[x, oy + h - 1]
    out.save(os.path.join(OUT, name + ".png"))
    return out.size


def half(name):
    out = shrink(Image.open(os.path.join(ROOT, name + ".png")), 2)
    out.save(os.path.join(OUT, name + ".png"))
    return out.size


# 탄은 작아서 줄이면 뭉개진다. 손으로 찍은 칸 그림으로 만든다: 밝은 심지(W) + 색 테두리.
# 어두운 전장 위에서 잘 보이도록 테두리는 밤 테마의 밝은 보라(UI_ACCENT_2)·빨강(UI_SIGNAL)을 쓴다.
PAPER = (0xfb, 0xfa, 0xf6, 255)
VIOLET = (0x94, 0x88, 0xe3, 255)
VIOLET_D = (0x6d, 0x60, 0xbf, 255)
RED = (0xe0, 0x56, 0x6a, 255)
RED_D = (0xbd, 0x2d, 0x43, 255)
BULLETS = {
    "bullet_round": (["  VVV  ", " VWWWV ", "VWWWWWV", "VWWWWWV", "VWWWWWv", " VWWWv ", "  vvv  "], {"V": VIOLET, "v": VIOLET_D, "W": PAPER}),
    "bullet_arrow": (["    V    ", "    VV   ", "VVVVVWV  ", "VWWWWWWV ", "vvvvvWv  ", "    vv   ", "    v    "], {"V": VIOLET, "v": VIOLET_D, "W": PAPER}),
    "bullet_danger": (["  R  ", " RWR ", "RWWWR", "RWWWR", "RWWWr", " RWr ", "  r  "], {"R": RED, "r": RED_D, "W": PAPER}),
}


def pixel_art(name):
    rows, cols = BULLETS[name]
    out = Image.new("RGBA", (len(rows[0]), len(rows)), (0, 0, 0, 0))
    px = out.load()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in cols:
                px[x, y] = cols[ch]
    out.save(os.path.join(OUT, name + ".png"))
    return out.size


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for n in ["bjkim_portrait", "player_portrait"]:
        print(n, portrait(n))
    for n in ["bjkim_sprite", "field_bg"]:
        print(n, half(n))
    for n in BULLETS:
        print(n, pixel_art(n))
