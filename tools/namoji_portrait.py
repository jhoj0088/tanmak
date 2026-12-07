"""나머지 대화 초상화 (72×72 도트, 화면에서 2배). art.gd draw_namoji 의 마름모를 키워서 그린다.
python namoji_portrait.py <out_dir>  → namoji.png, namoji_joy/anger/sadness/flustered/surprise.png"""
import sys, os
from PIL import Image, ImageDraw

out = sys.argv[1]
S = 72
BODY = (115, 255, 209, 255)
TOP = (179, 255, 235, 255)
DARK = (26, 89, 77, 255)
EDGE = (18, 70, 62, 255)
GLOW = (115, 255, 209, 70)
WHITE = (240, 255, 250, 255)
TEAR = (150, 210, 255, 255)
CX, CY, HW, HH = 38, 34, 24, 27


def base():
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # 잔상 조각 (왼쪽 아래로 흩어진다)
    for i, (x, y, w) in enumerate([(9, 46, 6), (4, 54, 5), (1, 61, 4)]):
        a = int(255 * (0.55 - i * 0.15))
        d.rectangle((x, y, x + w - 1, y + w - 1), fill=BODY[:3] + (a,))
    # 빛 테두리, 외곽선, 몸, 윗면
    d.polygon([(CX, CY - HH - 2), (CX + HW + 2, CY), (CX, CY + HH + 2), (CX - HW - 2, CY)], fill=GLOW)
    d.polygon([(CX, CY - HH - 1), (CX + HW + 1, CY), (CX, CY + HH + 1), (CX - HW - 1, CY)], fill=EDGE)
    d.polygon([(CX, CY - HH), (CX + HW, CY), (CX, CY + HH), (CX - HW, CY)], fill=BODY)
    d.polygon([(CX, CY - HH), (CX + HW, CY), (CX - HW, CY)], fill=TOP)
    d.rectangle((CX - 9, CY - 17, CX - 7, CY - 15), fill=WHITE)      # 반짝임
    return im, d


def eyes_rect(d, h=9, w=4, y=None):
    y = CY - 5 if y is None else y
    for ex in (CX - 11, CX + 7):
        d.rectangle((ex, y, ex + w - 1, y + h - 1), fill=DARK)


def mouth(d, pts):
    for x, y in pts:
        d.point((CX + x, CY + y), fill=DARK)


def line_mouth(d, x0, x1, y, th=2):
    d.rectangle((CX + x0, CY + y, CX + x1, CY + y + th - 1), fill=DARK)


def make(name, face):
    im, d = base()
    face(d)
    im.save(os.path.join(out, name))
    print(name)


def f_default(d):
    eyes_rect(d)
    line_mouth(d, -3, 3, 9)


def f_joy(d):          # ^ ^ 눈, 웃는 입
    for ex in (CX - 11, CX + 7):
        for i, (x, y) in enumerate([(0, 3), (1, 1), (2, 0), (3, 1), (4, 3)]):
            d.rectangle((ex + x, CY - 4 + y, ex + x, CY - 4 + y + 1), fill=DARK)
    for x, y in [(-5, 7), (-4, 9), (-3, 10), (-2, 10), (-1, 10), (0, 10), (1, 10), (2, 10), (3, 9), (4, 7)]:
        d.rectangle((CX + x, CY + y, CX + x, CY + y + 1), fill=DARK)


def f_anger(d):        # 안쪽이 내려간 눈, 뒤집힌 입
    eyes_rect(d, h=7, y=CY - 3)
    d.polygon([(CX - 12, CY - 6), (CX - 7, CY - 2), (CX - 12, CY - 2)], fill=BODY)
    d.polygon([(CX + 11, CY - 6), (CX + 6, CY - 2), (CX + 11, CY - 2)], fill=BODY)
    d.line((CX - 14, CY - 10, CX - 7, CY - 6), fill=DARK, width=2)     # 안쪽으로 내려간 눈썹
    d.line((CX + 13, CY - 10, CX + 6, CY - 6), fill=DARK, width=2)
    for x, y in [(-4, 11), (-3, 10), (-2, 9), (-1, 9), (0, 9), (1, 9), (2, 10), (3, 11)]:
        d.rectangle((CX + x, CY + y, CX + x, CY + y + 1), fill=DARK)


def f_sadness(d):      # 처진 눈, 내려간 입, 눈물
    eyes_rect(d, h=6, y=CY - 1)
    d.line((CX - 14, CY - 3, CX - 8, CY - 6), fill=DARK, width=2)      # 안쪽이 올라간 눈썹
    d.line((CX + 13, CY - 3, CX + 7, CY - 6), fill=DARK, width=2)
    for x, y in [(-4, 11), (-3, 10), (-2, 9), (-1, 9), (0, 9), (1, 9), (2, 10), (3, 11)]:
        d.rectangle((CX + x, CY + y, CX + x, CY + y + 1), fill=DARK)
    d.rectangle((CX - 10, CY + 6, CX - 9, CY + 9), fill=TEAR)


def f_flustered(d):    # > < 눈, 물결 입, 땀
    for ex, flip in ((CX - 12, 1), (CX + 6, -1)):
        for i, (x, y) in enumerate([(0, 0), (2, 2), (4, 4), (2, 6), (0, 8)]):
            xx = ex + (x if flip == 1 else 4 - x)
            d.rectangle((xx, CY - 6 + y, xx + 1, CY - 6 + y + 1), fill=DARK)
    for i in range(8):
        d.point((CX - 4 + i, CY + 9 + (i % 2)), fill=DARK)
        d.point((CX - 4 + i, CY + 10 + (i % 2)), fill=DARK)
    d.polygon([(CX + 17, CY - 14), (CX + 15, CY - 9), (CX + 19, CY - 9)], fill=TEAR)
    d.rectangle((CX + 15, CY - 9, CX + 19, CY - 7), fill=TEAR)


def f_surprise(d):     # 큰 눈, O 입
    eyes_rect(d, h=11, w=4, y=CY - 7)
    d.rectangle((CX - 11, CY - 7, CX - 11, CY - 6), fill=WHITE)
    d.rectangle((CX + 7, CY - 7, CX + 7, CY - 6), fill=WHITE)
    d.ellipse((CX - 3, CY + 7, CX + 3, CY + 14), outline=DARK, width=2)


make("namoji.png", f_default)
make("namoji_joy.png", f_joy)
make("namoji_anger.png", f_anger)
make("namoji_sadness.png", f_sadness)
make("namoji_flustered.png", f_flustered)
make("namoji_surprise.png", f_surprise)
