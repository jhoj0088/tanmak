"""컷신 그림 만들기: 큰 일러스트 → 게임용 2배 픽셀 그림.

  python tools/make_cutscene.py art/src/cutscene_corridor.png corridor
      → art/cutscene/corridor.png  (352×198. 화면에는 2배로, 320×180 칸 안에서 천천히 흘러간다)

하는 일: 16:9 로 가운데를 자르고, 352×198 로 줄이고, 색을 48가지로 묶는다 (디더 없음).
그림을 직접 그릴 때는 이 도구 없이 352×198 (또는 딱 맞게 320×180) PNG 를 art/cutscene/ 에 넣으면 된다.
"""
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
W, H = 352, 198
COLORS = 48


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
    small = small.quantize(COLORS, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    out = ROOT / "art" / "cutscene" / (name + ".png")
    out.parent.mkdir(parents=True, exist_ok=True)
    small.save(out)
    print("ok", out)


if __name__ == "__main__":
    main()
