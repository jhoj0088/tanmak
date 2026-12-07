"""잡몹 전투 그림: 은수 초상(art/battle_ui/portraits/<id>.png, 128×128)을 전장용 2배 픽셀 그림으로 줄인다.

  python tools/make_battle_sprites.py

결과: art/battle_ui/px2/mon/<id>.png (56×56). 전장은 절반 해상도라 이 그림이 화면에서 112×112 로 보인다.
전투 초상(왼쪽 칸)과 전장의 모습이 같아지게 하려고 만든다. 적 스크립트의 draw() 가 battle_pic() 으로 그린다.
초상을 새로 그리면 이 도구를 다시 돌린다.
"""
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art" / "battle_ui" / "portraits"
OUT = ROOT / "art" / "battle_ui" / "px2" / "mon"
SIZE = 56
IDS = ["empty_set", "venn", "swan", "flies", "butterfly", "virus", "photon", "prism", "alarm",
       "exam_math", "exam_bio", "exam_phys", "exam_hanja", "infinity", "enzyme", "curry", "mirror",
       "washer", "trash", "frog", "meteor", "lamp"]


def shrink(im: Image.Image) -> Image.Image:
    a = np.asarray(im.convert("RGBA")).astype(np.float32) / 255.0
    # 투명한 곳의 색이 섞여 테두리가 탁해지지 않게: 알파를 곱한 뒤 줄이고 다시 나눈다
    pm = a.copy()
    pm[..., :3] *= pm[..., 3:4]
    small = np.stack([np.asarray(Image.fromarray((pm[..., c] * 255).astype(np.uint8)).resize((SIZE, SIZE), Image.LANCZOS)) for c in range(4)], -1).astype(np.float32) / 255.0
    al = small[..., 3:4]
    rgb = np.where(al > 0.02, small[..., :3] / np.maximum(al, 1e-3), 0)
    out = np.zeros((SIZE, SIZE, 4), np.uint8)
    out[..., :3] = np.clip(rgb * 255, 0, 255).astype(np.uint8)
    out[..., 3] = np.where(al[..., 0] > 0.45, 255, 0)          # 도트답게 알파는 있음/없음 둘 중 하나
    img = Image.fromarray(out, "RGBA")
    # 색 수를 줄여 줄인 그림의 뭉개진 중간색을 정리한다 (투명은 그대로)
    q = img.convert("RGB").quantize(colors=24, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    res = np.asarray(q).copy()
    res = np.dstack([res, out[..., 3]])
    return Image.fromarray(res.astype(np.uint8), "RGBA")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for i in IDS:
        shrink(Image.open(SRC / (i + ".png"))).save(OUT / (i + ".png"))
    print("ok", len(IDS))


if __name__ == "__main__":
    main()
