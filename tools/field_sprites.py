"""전투 초상(art/battle_ui/portraits/*.png, 128x128)을 필드용 작은 픽셀 그림으로 줄인다.

  python tools/field_sprites.py [--preview out.png]

- 128 -> SIZE 칸으로 줄이고(면적 평균), 반투명은 0 또는 255 로 자른다
- 색을 COLORS 가지로 묶고, 바깥에 한 칸 테두리(OUTLINE)를 두른다
- 결과: art/field/<이름>.png  (게임에서는 2배로 그린다: 32칸 -> 화면 64px)
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art" / "battle_ui" / "portraits"
OUT = ROOT / "art" / "field"
SIZE = 30                       # 긴 쪽 칸 수 (기본)
COLORS = 14
OUTLINE = (42, 30, 61, 255)     # 주인공 테두리와 같은 색 (palette.gd VIOLET_700)
NAMES = ["washer", "virus", "trash", "swan", "prism", "phage", "mirror", "lamp", "frog", "curry", "core",
         "butterfly", "alarm", "empty_set", "enzyme", "flies", "infinity", "photon", "venn", "exam_math"]
# 초상이 없는 것: 다른 곳의 원본  (tools/render_field_src.gd 가 코드 그림을 크게 그려 둔다)
EXTRA = {"namoji": ROOT / "art" / "portraits" / "namoji.png",
         "owl": ROOT / "art" / "src" / "field" / "owl.png",
         "robot": ROOT / "art" / "src" / "field" / "robot.png",
         "bookworm": ROOT / "art" / "src" / "field" / "bookworm.png"}
SIZES = {"namoji": 18, "core": 36, "phage": 38, "washer": 32, "lamp": 36, "mirror": 34, "flies": 26,
         "virus": 24, "photon": 26, "frog": 26, "owl": 34, "robot": 26, "bookworm": 30}


def shrink(path: Path, size: int) -> Image.Image:
    im = Image.open(path).convert("RGBA")
    a = np.asarray(im).astype(np.float32) / 255.0
    # 보이는 부분만 잘라 긴 쪽을 size 칸으로
    ys, xs = np.nonzero(a[..., 3] > 0.45)
    a = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    h, w = a.shape[:2]
    k = size / max(h, w)
    nw, nh = max(1, round(w * k)), max(1, round(h * k))
    # 미리 곱한 알파로 줄여야 가장자리가 검게 번지지 않는다
    pm = a.copy()
    pm[..., :3] *= pm[..., 3:4]
    small = np.asarray(Image.fromarray((pm * 255).astype(np.uint8), "RGBA").resize((nw, nh), Image.BOX)).astype(np.float32) / 255.0
    alpha = small[..., 3]
    rgb = np.where(alpha[..., None] > 0, small[..., :3] / np.maximum(alpha[..., None], 1e-6), 0)
    out = np.zeros((nh + 2, nw + 2, 4), np.uint8)
    keep = np.zeros((nh + 2, nw + 2), bool)
    keep[1:-1, 1:-1] = alpha > 0.45
    out[1:-1, 1:-1, :3] = np.clip(rgb * 255, 0, 255).astype(np.uint8)
    # 색 묶기
    q = np.asarray(Image.fromarray(out[..., :3], "RGB").quantize(COLORS, method=Image.Quantize.MEDIANCUT).convert("RGB"))
    out[..., :3] = q
    out[..., 3] = np.where(keep, 255, 0)
    out[~keep, :3] = 0
    # 테두리: 비어 있는 칸 중 상하좌우에 보이는 칸이 있으면
    nb = np.zeros_like(keep)
    nb[1:] |= keep[:-1]; nb[:-1] |= keep[1:]; nb[:, 1:] |= keep[:, :-1]; nb[:, :-1] |= keep[:, 1:]
    out[nb & ~keep] = OUTLINE
    return Image.fromarray(out, "RGBA")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    made = []
    srcs = {n: SRC / f"{n}.png" for n in NAMES}
    srcs.update(EXTRA)
    for n, p in srcs.items():
        if not p.exists():
            print("없음", p)
            continue
        im = shrink(p, SIZES.get(n, SIZE))
        im.save(OUT / f"{n}.png")
        made.append(im)
    if "--preview" in sys.argv:
        W = sum(m.width + 2 for m in made)
        H = max(m.height for m in made)
        bg = Image.new("RGBA", (W, H), (200, 196, 188, 255))
        x = 0
        for m in made:
            bg.paste(m, (x, H - m.height), m)
            x += m.width + 2
        bg.resize((W * 4, H * 4), Image.NEAREST).save(sys.argv[sys.argv.index("--preview") + 1])
    print("ok", len(made))


if __name__ == "__main__":
    main()
