"""컷신 그림 만들기: 큰 일러스트 → 게임용 2배 픽셀 그림.

  python tools/make_cutscene.py art/src/cutscene_corridor.png corridor
      → art/cutscene/corridor.png  (352×198. 화면에는 2배로, 320×180 칸 안에서 천천히 흘러간다)

하는 일: 16:9 로 가운데를 자르고, 352×198 로 줄이고, 색을 48가지로 묶는다 (디더 없음).
그림을 직접 그릴 때는 이 도구 없이 352×198 (또는 딱 맞게 320×180) PNG 를 art/cutscene/ 에 넣으면 된다.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
W, H = 352, 198
COLORS = 48
ACCENTS = 8


def limit_colors(im):
    """48색으로 묶되, 넓은 면적 40색 + 작은 강조색 8색. (면적만 보면 나머지의 민트색 같은 작은 색이 사라진다)"""
    px = np.asarray(im).astype(float).reshape(-1, 3)
    base = im.quantize(COLORS - ACCENTS, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    pal = np.array(base.getpalette()[:(COLORS - ACCENTS) * 3], float).reshape(-1, 3)
    def to_lab(c):      # 색상 차이를 밝기 차이보다 크게 친다
        r, g, b = c[..., 0], c[..., 1], c[..., 2]
        return np.stack([(r + g + b) / 3.0 * 0.6, (r - g) * 1.2, (b - (r + g) / 2.0) * 1.2], -1)
    lab = to_lab(px)
    for _ in range(ACCENTS):
        d = ((lab[:, None, :] - to_lab(pal)[None]) ** 2).sum(2).min(1)
        pal = np.vstack([pal, px[int(d.argmax())]])
    idx = ((lab[:, None, :] - to_lab(pal)[None]) ** 2).sum(2).argmin(1)
    return Image.fromarray(pal[idx].astype(np.uint8).reshape(H, W, 3), "RGB")


def main():
    src, name = sys.argv[1], sys.argv[2]
    im = Image.open(ROOT / src).convert("RGB")
    w, h = im.size
    if w / h > W / H:
        nw = int(h * W / H)
        im = im.crop(((w - nw) // 2, 0, (w - nw) // 2 + nw, h))
    else:
        nh = int(w * H / W)
        im = im.crop((0, (h - nh) // 2, w, (h - nh) // 2 + nh))
    small = im.resize((W, H), Image.BOX)
    small = limit_colors(small)
    out = ROOT / "art" / "cutscene" / (name + ".png")
    out.parent.mkdir(parents=True, exist_ok=True)
    small.save(out)
    print("ok", out)


if __name__ == "__main__":
    main()
