"""학생부 선생 (이스터 에그 보스) 그림 만들기: 코드로 찍는 도트.

  python tools/hakbu_art.py

결과
  art/battle_ui/portraits/hakbu.png           전투 왼쪽 칸 초상 (128×128, 투명 배경)
  art/battle_ui/portraits/moods/hakbu/*.png   전투 표정 7가지
  art/portraits/hakbu.png, hakbu_<표정>.png   대화창 초상
  art/battle_ui/px2/mon/hakbu.png             전장에 서 있는 모습 (56×56, 온몸)
  art/cutscene/hakbu_room.png                 학생부실에서 지도받는 장면 (352×198)

생김새: 흰머리 섞인 짧은 2:8 가르마, 일자로 짙은 눈썹, 두꺼운 검은 사각 안경, 굳게 다문 입,
짙은 회색 정장 + 남색 넥타이, 팔에 빨간 '선도' 완장, 손에 원목 지시봉. 웃는 얼굴을 본 학생이 없다.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONT = str(ROOT / "assets" / "fonts" / "Galmuri11.ttf")

OUT = (42, 30, 61)
SKIN, SKIN_D, SKIN_DD, SKIN_L = (236, 196, 160), (206, 158, 124), (168, 120, 96), (248, 214, 182)
HAIR, HAIR_L, HAIR_G = (44, 44, 52), (78, 80, 90), (150, 152, 160)
SUIT, SUIT_L, SUIT_D = (66, 70, 82), (92, 98, 112), (44, 46, 56)
SHIRT, SHIRT_D = (244, 244, 240), (200, 204, 212)
TIE, TIE_D = (34, 48, 104), (22, 30, 70)
RED, RED_D = (200, 40, 48), (140, 24, 32)
GLASS = (26, 24, 30)
WOOD, WOOD_D = (176, 120, 64), (120, 78, 40)
EYE = (30, 26, 34)


def outline(img: Image.Image, col=OUT) -> Image.Image:
    a = np.asarray(img).copy()
    m = a[..., 3] > 0
    d = m.copy()
    d[1:] |= m[:-1]
    d[:-1] |= m[1:]
    d[:, 1:] |= m[:, :-1]
    d[:, :-1] |= m[:, 1:]
    edge = d & ~m
    a[edge] = (*col, 255)
    return Image.fromarray(a, "RGBA")


def portrait(mood="cold") -> Image.Image:
    im = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    P = d.polygon
    # ---- 몸 (정장)
    P([(8, 128), (12, 106), (22, 96), (44, 87), (62, 100), (80, 87), (102, 96), (112, 106), (118, 128)], SUIT)
    P([(12, 106), (22, 96), (44, 87), (40, 96), (24, 104), (16, 128), (8, 128)], SUIT_L)       # 왼쪽 어깨 빛
    P([(102, 96), (112, 106), (118, 128), (106, 128), (104, 108)], SUIT_D)                      # 오른쪽 그늘
    # 셔츠 + 넥타이
    P([(48, 86), (62, 104), (76, 86), (72, 128), (52, 128)], SHIRT)
    P([(52, 100), (62, 110), (72, 100), (72, 128), (52, 128)], SHIRT_D)
    P([(59, 96), (65, 96), (67, 104), (65, 128), (59, 128), (57, 104)], TIE)
    P([(59, 96), (65, 96), (64, 101), (60, 101)], TIE_D)
    for k in range(3):
        y = 108 + k * 7
        d.line([(58, y + 3), (66, y - 1)], TIE_D, 1)
    # 라펠
    P([(44, 87), (50, 86), (62, 108), (56, 128), (50, 128), (54, 108)], SUIT_D)
    P([(80, 87), (74, 86), (62, 108), (68, 128), (74, 128), (70, 108)], SUIT_D)
    d.line([(50, 86), (60, 106)], SUIT_L, 1)
    # 셔츠 깃
    P([(48, 86), (56, 84), (62, 96), (58, 100)], SHIRT)
    P([(76, 86), (68, 84), (62, 96), (66, 100)], SHIRT)
    # 빨간 '선도' 완장 (오른팔 = 화면 왼쪽)
    P([(10, 110), (34, 104), (37, 117), (12, 123)], RED)
    P([(10, 110), (34, 104), (35, 107), (11, 113)], RED_D)
    # 가슴의 학교 배지
    d.rectangle([84, 100, 88, 104], (230, 190, 70))
    # ---- 목
    d.rectangle([54, 74, 70, 90], SKIN_D)
    P([(54, 84), (62, 92), (70, 84), (70, 90), (54, 90)], SKIN_DD)
    # ---- 귀
    d.ellipse([37, 48, 45, 62], SKIN_D)
    d.ellipse([79, 48, 87, 62], SKIN_D)
    d.line([(40, 52), (41, 58)], SKIN_DD, 1)
    d.line([(84, 52), (83, 58)], SKIN_DD, 1)
    # ---- 얼굴 (각진 턱)
    face = [(44, 28), (80, 28), (82, 36), (84, 48), (83, 64), (79, 74), (70, 82), (54, 82), (45, 74), (41, 64), (40, 48)]
    P(face, SKIN)
    P([(76, 40), (84, 48), (83, 64), (79, 74), (70, 82), (66, 82), (75, 72), (78, 60)], SKIN_D)   # 오른쪽 그늘
    P([(45, 74), (54, 82), (62, 82), (52, 77)], SKIN_D)                                             # 턱 아래
    d.line([(46, 36), (54, 35)], SKIN_L, 1)
    # 이마 주름 (늘 찌푸리고 있어서)
    d.line([(52, 37), (60, 36)], SKIN_D, 1)
    d.line([(64, 36), (72, 37)], SKIN_D, 1)
    d.line([(55, 40), (69, 40)], SKIN_D, 1)
    # ---- 머리 (흰머리 섞인 짧은 2:8 가르마)
    P([(38, 50), (37, 32), (42, 22), (52, 15), (66, 13), (78, 16), (86, 24), (88, 36), (87, 50), (84, 44), (82, 32),
       (70, 30), (56, 31), (48, 34), (44, 40), (41, 50)], HAIR)
    P([(42, 22), (52, 15), (60, 14), (50, 22), (44, 30), (40, 36)], HAIR_L)
    d.line([(53, 16), (50, 31)], (24, 24, 30), 1)          # 가르마
    for x, y in ((60, 19), (66, 17), (72, 20), (78, 23), (82, 29), (46, 26), (40, 40), (85, 40), (69, 24), (57, 24)):
        d.point((x, y), HAIR_G)
        d.point((x + 1, y), HAIR_G)
    # 짧게 친 옆머리 (흰머리)
    d.rectangle([38, 42, 40, 50], HAIR_G)
    d.rectangle([84, 42, 86, 50], HAIR_G)
    # ---- 눈썹
    L_in, R_in = 47, 77
    if mood in ("anger", "determined"):
        bl = [(L_in, 43), (59, 48)]
        br = [(65, 48), (R_in, 43)]
    elif mood in ("sadness", "flustered"):
        bl = [(L_in, 47), (59, 43)]
        br = [(65, 43), (R_in, 47)]
    elif mood == "surprise":
        bl = [(L_in, 42), (59, 41)]
        br = [(65, 41), (R_in, 42)]
    elif mood == "joy":
        bl = [(L_in, 45), (59, 44)]
        br = [(65, 44), (R_in, 45)]
    else:
        bl = [(L_in, 44), (59, 46)]
        br = [(65, 46), (R_in, 44)]
    d.line(bl, HAIR, 3)
    d.line(br, HAIR, 3)
    if mood != "joy":
        d.line([(61, 46), (61, 49)], SKIN_DD, 1)            # 미간 세로 주름
        d.line([(63, 46), (63, 49)], SKIN_DD, 1)
    # ---- 눈 (안경 속)
    gy = 50 if mood != "surprise" else 53                    # 놀라면 안경이 흘러내린다
    if mood == "surprise":
        d.ellipse([49, 50, 56, 57], (250, 250, 250))
        d.ellipse([68, 50, 75, 57], (250, 250, 250))
        d.rectangle([52, 53, 53, 54], EYE)
        d.rectangle([71, 53, 72, 54], EYE)
    elif mood == "joy":
        d.arc([49, 52, 56, 58], 200, 340, EYE, 2)
        d.arc([68, 52, 75, 58], 200, 340, EYE, 2)
    elif mood == "sadness":
        d.line([(49, 54), (56, 55)], EYE, 2)
        d.line([(68, 55), (75, 54)], EYE, 2)
    else:
        d.line([(49, 54), (56, 54)], EYE, 2)
        d.line([(68, 54), (75, 54)], EYE, 2)
        d.rectangle([53, 53, 54, 55], EYE)
        d.rectangle([70, 53, 71, 55], EYE)
        d.line([(49, 56), (56, 56)], SKIN_D, 1)            # 눈 밑 그늘
        d.line([(68, 56), (75, 56)], SKIN_D, 1)
    # ---- 안경 (두꺼운 검은 사각테)
    d.rectangle([45, gy - 1, 59, gy + 8], outline=GLASS, width=2)
    d.rectangle([65, gy - 1, 79, gy + 8], outline=GLASS, width=2)
    d.line([(59, gy + 2), (65, gy + 2)], GLASS, 2)
    d.line([(45, gy + 1), (40, gy)], GLASS, 1)
    d.line([(79, gy + 1), (84, gy)], GLASS, 1)
    if mood in ("determined", "cold"):
        # 안경알 번뜩: 눈이 안 보인다
        d.rectangle([47, gy + 1, 57, gy + 6], (214, 232, 246) if mood == "determined" else (194, 214, 232))
        d.line([(48, gy + 5), (52, gy + 1)], (255, 255, 255), 1)
        d.line([(67, gy + 5), (71, gy + 1)], (255, 255, 255), 1)
        d.rectangle([67, gy + 1, 77, gy + 6], (214, 232, 246) if mood == "determined" else (194, 214, 232))
        d.line([(48, gy + 5), (52, gy + 1)], (255, 255, 255), 1)
        d.line([(67, gy + 5), (71, gy + 1)], (255, 255, 255), 1)
        if mood == "cold":
            d.line([(52, gy + 3), (55, gy + 3)], (120, 140, 170), 1)
            d.line([(71, gy + 3), (74, gy + 3)], (120, 140, 170), 1)
    else:
        d.point((47, gy + 1), (255, 255, 255))
        d.point((67, gy + 1), (255, 255, 255))
    # ---- 코, 팔자 주름
    d.line([(62, 58), (60, 66)], SKIN_D, 1)
    d.line([(58, 67), (65, 67)], SKIN_DD, 1)
    d.line([(55, 64), (52, 72)], SKIN_D, 1)
    d.line([(69, 64), (72, 72)], SKIN_D, 1)
    # ---- 입
    if mood == "anger":
        P([(54, 70), (70, 70), (68, 77), (56, 77)], (110, 30, 40))
        d.line([(55, 71), (69, 71)], (250, 250, 250), 2)
        d.line([(57, 76), (67, 76)], (200, 80, 90), 1)
    elif mood == "surprise":
        d.ellipse([58, 69, 66, 77], (110, 30, 40))
    elif mood == "joy":
        d.arc([55, 66, 69, 75], 20, 160, (130, 60, 60), 2)
    elif mood == "flustered":
        d.line([(55, 73), (58, 71), (61, 73), (64, 71), (67, 73), (69, 72)], (130, 60, 60), 1)
    elif mood == "sadness":
        d.arc([56, 71, 68, 79], 200, 340, (130, 60, 60), 2)
    else:
        d.line([(55, 72), (69, 72)], (120, 56, 56), 2)
        d.point((54, 73), (120, 56, 56))
        d.point((70, 73), (120, 56, 56))
    # ---- 감정 표시
    if mood == "anger":
        v = (220, 40, 50)
        for dx, dy in ((0, 0),):
            d.line([(74 + dx, 24 + dy), (78 + dx, 28 + dy)], v, 2)
            d.line([(78 + dx, 24 + dy), (74 + dx, 28 + dy)], v, 2)
    if mood == "flustered":
        P([(86, 30), (90, 38), (86, 40), (83, 37)], (140, 200, 240))
        d.point((86, 34), (230, 245, 255))
    if mood == "joy":
        d.line([(46, 64), (49, 64)], (240, 150, 150), 1)
        d.line([(75, 64), (78, 64)], (240, 150, 150), 1)
    # ---- 지시봉을 쥔 손 (화면 오른쪽)
    d.line([(100, 118), (124, 30)], WOOD_D, 4)
    d.line([(100, 118), (123, 31)], WOOD, 2)
    d.rectangle([121, 26, 125, 31], (40, 40, 46))
    d.ellipse([92, 106, 108, 122], SKIN)
    d.arc([92, 106, 108, 122], 0, 140, SKIN_D, 2)
    d.line([(95, 112), (104, 110)], SKIN_D, 1)
    d.line([(95, 116), (104, 114)], SKIN_D, 1)
    im = outline(im)
    # 완장 글씨는 테두리 뒤에 (글자가 테두리로 막히지 않게)
    d = ImageDraw.Draw(im)
    d.fontmode = "1"
    f = ImageFont.truetype(FONT, 11)
    d.text((14, 105), "선도", font=f, fill=(255, 236, 140))
    return im


MOODS = [("01-joy", "joy"), ("02-anger", "anger"), ("03-sadness", "sadness"), ("04-flustered", "flustered"),
         ("05-surprise", "surprise"), ("06-cold", "cold"), ("07-determined", "determined")]


def fullbody() -> Image.Image:
    """전장용 온몸 (56×56). 키 큰 정장 차림, 지시봉, 완장"""
    im = Image.new("RGBA", (56, 56), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cx = 26
    # 다리 + 구두
    d.rectangle([cx - 6, 38, cx - 1, 52], SUIT_D)
    d.rectangle([cx + 1, 38, cx + 6, 52], SUIT_D)
    d.rectangle([cx - 8, 52, cx - 1, 54], (20, 18, 22))
    d.rectangle([cx + 1, 52, cx + 8, 54], (20, 18, 22))
    d.point((cx - 7, 52), (90, 90, 100))
    # 몸통
    d.polygon([(cx - 10, 18), (cx + 10, 18), (cx + 9, 40), (cx - 9, 40)], SUIT)
    d.polygon([(cx - 10, 18), (cx - 4, 18), (cx - 6, 40), (cx - 9, 40)], SUIT_L)
    d.polygon([(cx - 3, 18), (cx + 3, 18), (cx, 26)], SHIRT)
    d.line([(cx, 19), (cx, 30)], TIE, 2)
    # 팔: 왼팔(화면 왼쪽)은 뒷짐, 완장
    d.rectangle([cx - 13, 19, cx - 9, 34], SUIT)
    d.rectangle([cx - 13, 23, cx - 9, 26], RED)
    # 오른팔: 지시봉
    d.rectangle([cx + 9, 19, cx + 13, 31], SUIT_D)
    d.rectangle([cx + 10, 31, cx + 14, 34], SKIN)
    d.line([(cx + 12, 34), (cx + 26, 6)], WOOD, 1)
    d.point((cx + 26, 5), (40, 40, 46))
    # 머리
    d.rectangle([cx - 6, 6, cx + 6, 17], SKIN)
    d.rectangle([cx + 2, 9, cx + 6, 17], SKIN_D)
    d.rectangle([cx - 7, 3, cx + 7, 8], HAIR)
    d.rectangle([cx - 7, 8, cx - 6, 11], HAIR_G)
    d.rectangle([cx + 6, 8, cx + 7, 11], HAIR_G)
    d.point((cx - 2, 4), HAIR_G)
    d.point((cx + 3, 5), HAIR_G)
    # 안경 + 눈썹 + 입
    d.line([(cx - 5, 9), (cx - 1, 10)], HAIR, 1)
    d.line([(cx + 1, 10), (cx + 5, 9)], HAIR, 1)
    d.rectangle([cx - 5, 11, cx - 1, 13], outline=GLASS)
    d.rectangle([cx + 1, 11, cx + 5, 13], outline=GLASS)
    d.point((cx - 4, 12), (200, 220, 240))
    d.point((cx + 2, 12), (200, 220, 240))
    d.line([(cx - 2, 15), (cx + 2, 15)], (120, 56, 56), 1)
    return outline(im)


def cutscene() -> Image.Image:
    """학생부실: 짙은 원목 책상 너머의 학생부 선생, 그 앞에 고개 숙인 주인공(뒷모습), 벽의 '바른 생활' 액자,
    서류 캐비닛, 벽시계 (밤 11시 40분), 책상 위 반성문 원고지와 벌점 카드."""
    W, H = 352, 198
    im = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    d = ImageDraw.Draw(im)
    d.fontmode = "1"
    f = ImageFont.truetype(FONT, 11)
    # 벽 (형광등 하나만 켠 밤의 사무실: 위쪽 밝고 아래로 어둡게)
    for y in range(120):
        t = y / 120
        c = tuple(int(a * (1 - t) + b * t) for a, b in zip((214, 210, 196), (160, 154, 140)))
        d.line([(0, y), (W, y)], c)
    d.rectangle([0, 96, W, 120], (120, 96, 70))                 # 원목 징두리
    d.line([(0, 96), (W, 96)], (150, 120, 88))
    # 바닥
    for y in range(120, H):
        t = (y - 120) / (H - 120)
        c = tuple(int(a * (1 - t) + b * t) for a, b in zip((120, 118, 112), (64, 62, 60)))
        d.line([(0, y), (W, y)], c)
    for x in range(-200, W, 28):
        d.line([(x + 200, 120), (x - 60, H)], (96, 94, 90))
    # 형광등 빛
    d.rectangle([140, 0, 212, 4], (250, 250, 240))
    # 벽 액자 '바른 생활 바른 마음'
    d.rectangle([132, 10, 220, 46], (90, 60, 36))
    d.rectangle([135, 13, 217, 43], (248, 244, 230))
    for k, txt in enumerate(("바른 생활", "바른 마음")):
        tw = d.textlength(txt, font=f)
        d.text((int(176 - tw / 2), 14 + k * 14), txt, font=f, fill=(40, 30, 30))
    # 벽시계 11:40
    d.ellipse([246, 14, 276, 44], (40, 40, 46))
    d.ellipse([249, 17, 273, 41], (246, 246, 240))
    d.line([(261, 29), (261, 21)], (30, 30, 30), 2)
    d.line([(261, 29), (255, 26)], (30, 30, 30), 2)
    # 왼쪽: 서류 캐비닛 + 상장/트로피
    d.rectangle([12, 50, 70, 132], (150, 156, 164))
    for k in range(4):
        y = 54 + k * 19
        d.rectangle([15, y, 67, y + 16], (178, 184, 192))
        d.rectangle([36, y + 6, 46, y + 8], (100, 104, 112))
        d.rectangle([20, y + 3, 30, y + 6], (246, 246, 240))
    d.rectangle([20, 38, 30, 50], (220, 180, 70))
    d.rectangle([23, 32, 27, 38], (220, 180, 70))
    # 오른쪽: 게시판 (벌점 현황)
    d.rectangle([292, 30, 342, 92], (150, 110, 70))
    d.rectangle([295, 33, 339, 89], (200, 170, 120))
    d.text((298, 35), "벌점", font=f, fill=(170, 30, 40))
    for k in range(4):
        d.rectangle([299, 52 + k * 9, 334, 57 + k * 9], (246, 246, 240))
        d.line([(301, 54 + k * 9), (318, 54 + k * 9)], (120, 120, 130))
    # 학생부 선생 (책상 너머 상반신): 초상 그림을 줄여 붙인다
    pt = portrait("cold").resize((112, 112), Image.NEAREST)
    im.alpha_composite(pt, (120, 44))
    # 책상
    d = ImageDraw.Draw(im)
    d.fontmode = "1"
    d.polygon([(60, 132), (292, 132), (306, 150), (46, 150)], (96, 60, 34))
    d.line([(60, 132), (292, 132)], (140, 94, 56))
    d.rectangle([46, 150, 306, 186], (78, 48, 28))
    d.line([(46, 150), (306, 150)], (60, 36, 20))
    d.rectangle([60, 156, 120, 182], (70, 42, 24))
    d.rectangle([232, 156, 292, 182], (70, 42, 24))
    d.rectangle([86, 166, 94, 169], (190, 160, 90))
    d.rectangle([258, 166, 266, 169], (190, 160, 90))
    # 명패 '학생부'
    d.polygon([(188, 116), (252, 116), (256, 136), (184, 136)], (36, 36, 40))
    d.rectangle([188, 118, 252, 134], (220, 190, 110))
    tw = d.textlength("학생부", font=f)
    d.text((int(220 - tw / 2), 120), "학생부", font=f, fill=(30, 24, 20))
    # 책상 위 반성문 원고지 + 펜, 벌점 카드
    d.polygon([(120, 136), (176, 136), (180, 148), (116, 148)], (246, 240, 226))
    for k in range(6):
        x = 124 + k * 9
        d.line([(x, 137), (x - 1, 147)], (220, 120, 110))
    d.line([(118, 142), (178, 142)], (220, 120, 110))
    d.line([(170, 134), (186, 144)], (30, 30, 36), 2)
    d.rectangle([80, 136, 96, 146], (210, 40, 48))
    d.rectangle([82, 138, 94, 140], (250, 230, 230))
    # 주인공 뒷모습 (앞쪽 아래, 고개 숙임): 교복 남색 + 검은 머리
    px = 176
    d.ellipse([px - 26, 150, px + 26, 214], (34, 44, 82))          # 어깨
    d.rectangle([px - 26, 182, px + 26, 198], (34, 44, 82))
    d.ellipse([px - 14, 128, px + 14, 160], (22, 22, 30))            # 머리 (숙임)
    d.arc([px - 14, 128, px + 14, 160], 200, 300, (60, 60, 74), 2)
    d.rectangle([px - 6, 158, px + 6, 164], (220, 184, 150))         # 목덜미
    d.rectangle([px - 22, 160, px - 16, 198], (56, 70, 120))         # 가방끈
    # 어두운 가장자리 (비네트)
    a = np.asarray(im).astype(np.float32)
    yy, xx = np.mgrid[0:H, 0:W]
    v = 1.0 - 0.45 * np.clip(((xx - W / 2) / (W / 2)) ** 2 + ((yy - H / 2) / (H / 1.6)) ** 2 - 0.25, 0, 1)
    a[..., :3] *= v[..., None]
    return Image.fromarray(a.astype(np.uint8), "RGBA").convert("RGB")


def main():
    import sys
    sys.path.insert(0, str(ROOT / "tools"))
    from make_battle_sprites import shrink   # noqa
    bp = ROOT / "art" / "battle_ui" / "portraits"
    (bp / "moods" / "hakbu").mkdir(parents=True, exist_ok=True)
    base = portrait("cold")
    base.save(bp / "hakbu.png")
    for fn, m in MOODS:
        p = portrait(m)
        p.save(bp / "moods" / "hakbu" / (fn + ".png"))
        # 대화창: 위쪽 빈 줄을 잘라 128×116 (주T 초상과 같은 크기)
        p.crop((0, 12, 128, 128)).save(ROOT / "art" / "portraits" / ("hakbu_%s.png" % m))
    base.crop((0, 12, 128, 128)).save(ROOT / "art" / "portraits" / "hakbu.png")
    fullbody().save(ROOT / "art" / "battle_ui" / "px2" / "mon" / "hakbu.png")
    cutscene().save(ROOT / "art" / "cutscene" / "hakbu_room.png")
    print("ok")


if __name__ == "__main__":
    main()
