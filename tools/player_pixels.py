"""주인공 스프라이트 시트를 글자 그림에서 만든다.

  python tools/player_pixels.py [--preview 경로.png]

결과: art/chars/player.png  (한 칸 24×32, 10열×5행. 칸 배치는 scripts/world/player.gd 머리말과 같다)
      art/chars/junkyu.png  절규 (같은 칸 배치. 주인공 그림의 색을 바꾼다: 갈색 머리, 회색 후드, 하늘색 가방). 안경을 잃어버린 모습
      art/chars/junkyu_glasses.png  안경을 되찾아 쓴 절규 (짙은 남색 테)
        행: 0 앞 / 1 앞-대각선 / 2 옆(오른쪽) / 3 뒤-대각선 / 4 뒤   (왼쪽은 게임에서 좌우로 뒤집는다)
        열: 0~1 대기 / 2~5 걷기 / 6~9 달리기

그림의 출처
  각 방향의 몸은 예전 시트(tools/make_player.py 가 만든 것)의 그 방향 대기 첫 칸을 한 점씩 옮긴 것이다.
  비율과 얼굴은 그대로 두고, 줄이면서 생긴 잡티만 정리했다:
    - 비슷한 색 여러 개를 아래 PAL 의 한 색으로 묶음
    - 머리카락·교복 안의 검은 점 → 그 자리의 머리카락/교복 그늘색
    - 눈은 모든 방향에서 1px 폭, 3줄 높이
    - 뒤-대각선은 머리가 한 줄 작아서 한 줄 늘렸고, 머리카락 색을 다른 방향과 맞췄다
  다리의 걷기·달리기 칸은 원래 서 있는 다리를 고쳐서 만들었다 (한쪽 발을 들고, 달릴 때는 다리를 벌림).

규칙
  - 한 방향의 머리·몸통(0~24줄)은 모든 칸에서 똑같다. 걸을 때 바뀌는 것은 다리(25~29줄)와 손 몇 점(ARMS)뿐이다.
  - 걷기 4칸 = [두 발 벌림, 한 발 듦, 두 발 벌림, 다른 발 듦]. 발 든 칸에서 게임이 몸 전체를 1칸(화면 2px) 올린다.
  - 대기 두 칸은 같은 그림이다 (가만히 있을 때 움직이는 픽셀이 없다).
  - 모든 칸이 아래 PAL 의 색만 쓴다. 테두리는 한 가지 색(o).
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "art" / "chars" / "player.png"
CW, CH = 24, 32
LEG_Y = 25                 # 다리 그림이 시작하는 줄 (이 위는 몸)

PAL = {                    # 색은 예전 시트에서 가장 많이 쓰인 색들
    "o": (42, 30, 61),     # 테두리 (palette.gd VIOLET_700)
    "k": (37, 37, 37),     # 머리카락 그늘
    "h": (52, 53, 49),     # 머리카락
    "l": (59, 57, 54),     # 머리카락 빛
    "e": (8, 6, 8),        # 눈
    "s": (252, 201, 150),  # 살 그늘
    "S": (253, 222, 182),  # 살
    "w": (240, 230, 206),  # 셔츠
    "t": (189, 45, 67),    # 넥타이 (palette.gd SIGNAL)
    "T": (78, 33, 41),     # 넥타이 그늘
    "c": (37, 56, 115),    # 교복
    "C": (31, 41, 65),     # 교복 그늘
    "g": (166, 186, 120),  # 깃·가방
    "G": (120, 140, 90),   # 가방 그늘
    "q": (41, 75, 75),     # 가방끈
    "p": (106, 92, 80),    # 바지·가방 아래
    "P": (59, 57, 54),     # 바지 그늘
    "b": (28, 22, 26),     # 신발·다리 사이
}

# ── 앞 ─────────────────────────────────────────────
FRONT = [
    "........................",
    "........................",
    "..........ooo.oo........",
    "........oohhhokho.......",
    ".......ohhhhhhhhho......",
    "......olhhhhhhhhho......",
    ".....ohhhhhhhhhhhho.....",
    ".....ohhhhhhhhhhhhho....",
    "....ohhhhkhhhhhhhhho....",
    "....ohhhkkkkskkkhho.....",
    "....okkkkskkskkkkko.....",
    "....okkkSesSSseSkko.....",
    ".....okkSeSSSSeSkko.....",
    ".....ossSeSssSeSsso.....",
    "......ooSsSSSssSso......",
    "........osssSSsso.......",
    "........oCgSSgCo........",
    ".......ogCwTTwCgo.......",
    "......ocgCcttcCgco......",
    "......ocqcCTtCcqco......",
    "......ocqccTtccqco......",
    "......occccTTcccco......",
    "......occcccccccco......",
    "......oSccccccccSo......",
    ".......oCccCCccCo.......",
]
FRONT_STAND = [
    "........oPpPPpPo........",
    "........oppooPpo........",
    "........oppooppo........",
    "........obboobbo........",
    "........oooooooo........",
]
# 걷기 4칸 = [왼발 딛고 오른발 듦, 대기, 오른발 딛고 왼발 듦, 대기]
#   든 발은 신발이 한 줄 올라가고, 딛은 발은 대기 때와 같은 자리에 그대로 있다 (발이 미끄러지거나 뜨지 않는다).
#   발을 든 칸(0, 2)에서 게임이 몸통을 한 줄 내려 무게가 실린 느낌을 준다.
FRONT_STEP_A = [
    "........oPpPPpPo........",
    "........oppooPpo........",
    "........oppoobbo........",
    "........obbooooo........",
    "........oooo............",
]
FRONT_STEP_B = [
    "........oPpPPpPo........",
    "........oppooPpo........",
    "........obbooppo........",
    "........ooooobbo........",
    "............oooo........",
]
FRONT_LEGS = {
    "stand": FRONT_STAND,
    "walk": [FRONT_STEP_A, FRONT_STAND, FRONT_STEP_B, FRONT_STAND],
    "run": [[
        "........oPpPPpPo........",
        "........oppbbbbo........",
        "........oppooooo........",
        "........obbo............",
        "........oooo............",
    ], FRONT_STAND, [
        "........oPpPPpPo........",
        "........obbbbppo........",
        "........oooooppo........",
        "............obbo........",
        "............oooo........",
    ], FRONT_STAND],
}

# ── 앞-대각선 (오른쪽 아래를 본다) ─────────────────
DIAG_F = [
    "........................",
    "........................",
    "........................",
    ".........ooooooo........",
    "........ohhhhhhhoo......",
    "......oohhhhlhhhho......",
    ".....ohhhhhhhhhhhho.....",
    ".....ohhhhhhhhhhhhho....",
    "....ohhhhhhkhhhhkho.....",
    "....ohhhhhhkkkhhkko.....",
    "....okkkkhkkskkksko.....",
    "....okkkkhkkkskkkko.....",
    "....okkskkskeSSseSo.....",
    ".....okssksSeSSSeo......",
    "......osssSSesSSeo......",
    ".......osssssSSSo.......",
    "........oCgsSgCo........",
    "......ooggCwTwCo........",
    ".....oCccgCwtTCo........",
    ".....occcqCCtTCo........",
    ".....occcqcCtTCo........",
    ".....oCcCcccTTco........",
    ".....oCcCcccccco........",
    "......oSCcccccco........",
    "......osCcccCCco........",
]
DIAG_F_STAND = [
    ".......oPPpbPPo.........",
    ".......oppooppo.........",
    ".......oppooppo.........",
    ".......obboobbbo........",
    ".......ooooooooo........",
]
DIAG_F_STEP_A = [                  # 뒷발(왼쪽)을 든다
    ".......oPPpbPPo.........",
    ".......oppooppo.........",
    ".......obbooppo.........",
    ".......ooooobbbo........",
    "...........ooooo........",
]
DIAG_F_STEP_B = [                  # 앞발(오른쪽)을 든다
    ".......oPPpbPPo.........",
    ".......oppooppo.........",
    ".......oppoobbbo........",
    ".......obbooooooo.......",
    ".......oooo.............",
]
DIAG_F_LEGS = {
    "stand": DIAG_F_STAND,
    "walk": [DIAG_F_STEP_A, DIAG_F_STAND, DIAG_F_STEP_B, DIAG_F_STAND],
    "run": [[
        ".......oPPpbPPo.........",
        ".......oppbobbo.........",
        "......oppo.ooo..........",
        "......obbo..............",
        "......oooo..............",
    ], DIAG_F_STAND, [
        ".......oPPpbPPo.........",
        ".......obbooppo.........",
        ".......oooo.oppo........",
        "............obbo........",
        "............oooo........",
    ], DIAG_F_STAND],
}

# ── 옆 (오른쪽을 본다) ─────────────────────────────
SIDE = [
    "........................",
    "........................",
    ".........ooooooo........",
    "........ohhhhhhhoo......",
    "......oohhhhhhhhho......",
    ".....ohhhhlhhhhhhho.....",
    ".....ohhhhhhhhhhhho.....",
    ".....ohhhhhhhhkkkko.....",
    ".....ohhhhhhhkkkkko.....",
    ".....okhhkhhkksssko.....",
    ".....okkkkkkkskkso......",
    ".....okkksskssSeso......",
    ".....okkksskssSeSo......",
    "......ooksssssseSo......",
    "........oosssssso.......",
    "..........osssso........",
    ".......ooosggSo.........",
    "......oggCccqwo.........",
    "......oggcccqCo.........",
    "......ogGcccqcto........",
    "......oGGcccccto........",
    "......oGGccccco.........",
    "......oqqccCcco.........",
    ".......oossCcco.........",
    ".........oCCCCo.........",
]
SIDE_STAND = [
    ".........oPPPo..........",
    ".........opppo..........",
    ".........oPppo..........",
    ".........obbbbo.........",
    ".........oooooo.........",
]
SIDE_LEGS = {
    "stand": SIDE_STAND,
    "walk": [[
        ".........oPppo..........",
        "........oPPoppo.........",
        ".......oPPo.oppo........",
        ".......obbo..obbbo......",
        ".......oooo..ooooo......",
    ], SIDE_STAND, [
        ".........opppo..........",
        "........oppoPPo.........",
        ".......oppo.oPPo........",
        ".......obbo..obbbo......",
        ".......oooo..ooooo......",
    ], SIDE_STAND],
    "run": [[
        ".........oPppo..........",
        "........oPPoppo.........",
        "......oPPo..oppo........",
        ".....obbo....obbbo......",
        ".....oooo....ooooo......",
    ], SIDE_STAND, [
        ".........opppo..........",
        "........oppoPPo.........",
        "......oppo..oPPo........",
        ".....obbo....obbbo......",
        ".....oooo....ooooo......",
    ], SIDE_STAND],
}

# ── 뒤-대각선 (오른쪽 위를 본다) ───────────────────
DIAG_B = [
    "........................",
    "........................",
    "........................",
    "..........oooo..........",
    "........oohhhhooo.......",
    ".......ohhhhhhhhlo......",
    "......ohhhhhhhhhlo......",
    "......ohhhhhhhhhlo......",
    ".....ohhhhhhhhlllho.....",
    "......ohhhhhhllhhho.....",
    ".....ohhhhhhhhhhhho.....",
    ".....okkhhhhhhhhkko.....",
    ".....okkkkkkkkkkko......",
    "......okkkkkkkkso.......",
    ".......okkkkkksso.......",
    "........okkkkksso.......",
    ".........oCCCCso........",
    "........ogGGCqco........",
    ".......ogggoCCCco.......",
    ".......ogggqCcCco.......",
    ".......oGggqCCCco.......",
    ".......ogggCCccco.......",
    ".......oGqqCccCco.......",
    "........oCCCCcCso.......",
    ".........oPPppPo........",
]
DIAG_B_STAND = [
    ".........oPPpppo........",
    ".........oppooppo.......",
    ".........oppooppo.......",
    ".........obboobbbo......",
    ".........ooooooooo......",
]
DIAG_B_STEP_A = [
    ".........oPPpppo........",
    ".........oppooppo.......",
    ".........obbooppo.......",
    ".........ooooobbbo......",
    ".............ooooo......",
]
DIAG_B_STEP_B = [
    ".........oPPpppo........",
    ".........oppooppo.......",
    ".........oppoobbbo......",
    ".........obbooooooo.....",
    ".........oooo...........",
]
DIAG_B_LEGS = {
    "stand": DIAG_B_STAND,
    "walk": [DIAG_B_STEP_A, DIAG_B_STAND, DIAG_B_STEP_B, DIAG_B_STAND],
    "run": [[
        ".........oPpppo.........",
        ".........oPpbbo.........",
        "........oPpoooo.........",
        "........obbo............",
        "........oooo............",
    ], DIAG_B_STAND, [
        ".........oPpppo.........",
        ".........obbppo.........",
        ".........ooooppo........",
        "............obbbo.......",
        "............ooooo.......",
    ], DIAG_B_STAND],
}

# ── 뒤 ─────────────────────────────────────────────
BACK = [
    "........................",
    "........................",
    "........................",
    ".........oooooo.........",
    ".......oohhhhhhooo......",
    "......ohhhlhhhhhho......",
    ".....ohhhhhhhhhhho......",
    ".....ohhhhhhhhhhhho.....",
    ".....ohhhhhhhhhhhho.....",
    ".....okhhhhhhhhhhko.....",
    ".....okkkhhhhhhkkko.....",
    "....okkkkkkkkkkkkko.....",
    ".....okkkkkkkkkkkko.....",
    ".....okkkkkkkkkkkoo.....",
    "......okkkkkkkkko.......",
    ".......okkkkkkko........",
    "........oCkkkkCo........",
    ".......ocggCCggco.......",
    "......occCggggcco.......",
    "......occcgpppcCco......",
    "......occCpppCccco......",
    "......ocCCppppcCco......",
    "......oCCCgpppcCco......",
    "......oSccCppqccSo......",
    "......ooCccCcccoo.......",
]
BACK_STAND = [
    "........oPPbPPPo........",
    "........oppooppo........",
    "........oppooppo........",
    "........obboobbo........",
    "........oooooooo........",
]
BACK_STEP_A = [
    "........oPPbPPPo........",
    "........oppooppo........",
    "........oppoobbo........",
    "........obbooooo........",
    "........oooo............",
]
BACK_STEP_B = [
    "........oPPbPPPo........",
    "........oppooppo........",
    "........obbooppo........",
    "........ooooobbo........",
    "............oooo........",
]
BACK_LEGS = {
    "stand": BACK_STAND,
    "walk": [BACK_STEP_A, BACK_STAND, BACK_STEP_B, BACK_STAND],
    "run": [[
        "........oPPbPPo.........",
        "........oppbbbo.........",
        ".......oppoooo..........",
        ".......obbo.............",
        ".......oooo.............",
    ], BACK_STAND, [
        "........oPPbPPo.........",
        "........obbbppo.........",
        "........oooooppo........",
        "............obbo........",
        "............oooo........",
    ], BACK_STAND],
}


# ── 팔 흔들기 ──────────────────────────────────────
# 걷기 4칸 중 두 발이 벌어진 칸(0, 2)에서만 손이 한 칸 움직인다. {(y, x): 글자}. 나머지 칸은 몸 그대로.
FRONT_ARMS = [
    {(22, 7): "S", (23, 7): "c"},          # 왼손이 앞으로 (한 칸 올라감)
    None,
    {(22, 16): "S", (23, 16): "c"},        # 오른손이 앞으로
    None,
]
DIAG_F_ARMS = [
    {(22, 7): "S", (24, 7): "C"},          # 손이 앞으로
    None,
    {(23, 7): "C", (24, 7): "S"},          # 손이 뒤로 (몸에 가려 끝만 보인다)
    None,
]
SIDE_ARMS = [                              # 가까운 다리가 앞(0)일 때 가까운 팔은 뒤로
    {(23, 8): "s", (23, 9): "s", (23, 10): "c", (23, 11): "C"},
    None,
    {(23, 8): "o", (23, 9): "C", (23, 10): "C", (23, 11): "s", (23, 12): "s"},
    None,
]
DIAG_B_ARMS = [
    {(22, 15): "s", (23, 15): "c", (23, 16): "o"},   # 손이 앞으로 (몸 안쪽으로 올라감)
    None,
    None,
    None,
]
ARMS = {"front": FRONT_ARMS, "diag_f": DIAG_F_ARMS, "side": SIDE_ARMS, "diag_b": DIAG_B_ARMS, "back": FRONT_ARMS}


def patched(body, patch):
    if not patch:
        return body
    rows = [list(r) for r in body]
    for (y, x), ch in patch.items():
        rows[y][x] = ch
    return ["".join(r) for r in rows]


def build_cell(body, legs):
    rows = body + legs + ["." * CW] * (CH - len(body) - len(legs))
    assert len(rows) == CH, len(rows)
    out = np.zeros((CH, CW, 4), np.uint8)
    for y, r in enumerate(rows):
        assert len(r) == CW, (y, len(r), r)
        for x, ch in enumerate(r):
            if ch != ".":
                out[y, x, :3] = PAL[ch]
                out[y, x, 3] = 255
    return out


# 절규: 주인공 그림에서 색만 바꾼다. 머리카락 색은 바지 그늘(P)과 같은 색이 있어서 머리 부분(0~15줄)에서만 바꾼다.
JK_HEAD = {"h": (96, 66, 42), "k": (72, 50, 34), "l": (128, 92, 60)}
JK_BODY = {"c": (140, 146, 160), "C": (100, 106, 122), "w": (176, 182, 194), "t": (140, 146, 160),
           "T": (100, 106, 122), "g": (96, 160, 178), "G": (66, 116, 134), "q": (52, 84, 98)}
JK_GLASS = (214, 220, 232)


JK_FRAME = (44, 46, 66)      # 안경테 (짙은 남색)
JK_LENS = (178, 204, 232)    # 렌즈 (옅은 하늘색)


def junkyu(sheet, glasses=True):
    """절규 시트. glasses=False 는 안경을 잃어버린 모습 (이야기 앞부분), True 는 되찾아 쓴 모습."""
    out = sheet.copy()
    rgb = out[..., :3]
    ys = np.arange(out.shape[0])[:, None] % CH
    for ch, col in JK_HEAD.items():
        m = (rgb == PAL[ch]).all(-1) & (ys < 16)
        rgb[m] = col
    for ch, col in JK_BODY.items():
        m = (rgb == PAL[ch]).all(-1) & (ys < LEG_Y)
        rgb[m] = col
    if not glasses:
        return out
    # 안경: 눈(e, 1px 폭 3줄)마다 짙은 테를 두르고, 두 눈 사이는 다리(브리지)로 잇는다
    eye = (sheet[..., :3] == PAL["e"]).all(-1) & (sheet[..., 3] > 0)
    skin = ((sheet[..., :3] == PAL["S"]).all(-1) | (sheet[..., :3] == PAL["s"]).all(-1)) & (sheet[..., 3] > 0)
    H, W = eye.shape

    def paint(y, x, col):
        if 0 <= y < H and 0 <= x < W and skin[y, x]:
            rgb[y, x] = col
    done = np.zeros_like(eye)
    for y, x in zip(*np.nonzero(eye)):
        if done[y, x]:
            continue
        y1 = y
        while y1 + 1 < H and eye[y1 + 1, x]:
            y1 += 1
        done[y:y1 + 1, x] = True
        # 렌즈: 눈 바로 옆 한 칸씩 (옅은 하늘색). 테: 렌즈 위아래 한 줄 (얼굴이 작아서 옆 테는 그리지 않는다)
        for yy in range(y, y1 + 1):
            paint(yy, x - 1, JK_LENS)
            paint(yy, x + 1, JK_LENS)
        for xx in range(x - 1, x + 2):
            paint(y - 1, xx, JK_FRAME)
            paint(y1 + 1, xx, JK_FRAME)
    # 브리지: 같은 칸, 같은 줄에 눈이 둘이면 그 사이 살색을 테 색으로 (눈 가운데 줄)
    for cy in range(0, H, CH):
        for cx in range(0, W, CW):
            cell = eye[cy:cy + CH, cx:cx + CW]
            cols = sorted(set(np.nonzero(cell)[1]))
            if len(cols) >= 2:
                rows_ = np.nonzero(cell[:, cols[0]])[0]
                mid = cy + int(rows_[0])      # 렌즈 위쪽 높이에서 잇는다
                for xx in range(cx + cols[0] + 2, cx + cols[-1] - 1):
                    paint(mid, xx, JK_FRAME)
    return out


def main():
    rows = [(FRONT, FRONT_LEGS, "front"), (DIAG_F, DIAG_F_LEGS, "diag_f"), (SIDE, SIDE_LEGS, "side"),
            (DIAG_B, DIAG_B_LEGS, "diag_b"), (BACK, BACK_LEGS, "back")]
    sheet = np.zeros((CH * 5, CW * 10, 4), np.uint8)
    for j, (body, legs, name) in enumerate(rows):
        assert len(body) == LEG_Y, (j, len(body))
        frames = [legs["stand"]] * 2 + legs["walk"] + legs["run"]
        arms = [None] * 2 + ARMS[name] + [None] * 4
        for i, lg in enumerate(frames):
            sheet[j * CH:(j + 1) * CH, i * CW:(i + 1) * CW] = build_cell(patched(body, arms[i]), lg)
        # 몸은 팔이 움직인 자리 말고는 모든 칸에서 같아야 한다
        top = sheet[j * CH:j * CH + LEG_Y]
        for i in range(1, 10):
            same = (top[:, i * CW:(i + 1) * CW] == top[:, :CW]).all(-1)
            for (y, x) in (arms[i] or {}):
                same[y, x] = True
            assert same.all(), (j, i)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(sheet, "RGBA").save(OUT)
    Image.fromarray(junkyu(sheet, glasses=False), "RGBA").save(OUT.parent / "junkyu.png")
    Image.fromarray(junkyu(sheet, glasses=True), "RGBA").save(OUT.parent / "junkyu_glasses.png")
    if "--preview" in sys.argv:
        im = Image.fromarray(sheet, "RGBA")
        bg = Image.new("RGBA", im.size, (148, 141, 132, 255))
        bg.paste(im, (0, 0), im)
        bg.resize((im.width * 6, im.height * 6), Image.NEAREST).save(sys.argv[sys.argv.index("--preview") + 1])
    print("ok", sheet.shape)


if __name__ == "__main__":
    main()
