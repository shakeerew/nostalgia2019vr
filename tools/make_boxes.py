# Рисует картинки для коробок VR-очков (art/box_q*.png). Запуск: python3 tools/make_boxes.py
import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H, S = 680, 400, 2
os.makedirs("art", exist_ok=True)
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans%s.ttf"


def font(size, bold=False):
    return ImageFont.truetype(FONT % ("-Bold" if bold else ""), size * S)


def shaded(img, box, radius, top, bottom):
    x0, y0, x1, y1 = [v * S for v in box]
    grad = Image.new("RGB", (x1 - x0, y1 - y0))
    d = ImageDraw.Draw(grad)
    for y in range(y1 - y0):
        k = y / (y1 - y0)
        d.line([(0, y), (x1 - x0, y)], fill=tuple(int(a + (b - a) * k) for a, b in zip(top, bottom)))
    mask = Image.new("L", grad.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, x1 - x0 - 1, y1 - y0 - 1], radius * S, fill=255)
    img.paste(grad, (x0, y0), mask)


def headset(kind, name):
    img = Image.new("RGB", (W * S, H * S), (246, 246, 248))
    shadow = Image.new("L", img.size, 0)
    ImageDraw.Draw(shadow).ellipse([150 * S, 300 * S, 530 * S, 335 * S], fill=90)
    img.paste((150, 150, 160), (0, 0), shadow.filter(ImageFilter.GaussianBlur(10 * S)))
    d = ImageDraw.Draw(img)
    black = kind == "q1"
    body = ((70, 72, 78), (18, 18, 22)) if black else ((255, 255, 255), (186, 188, 198))
    # ремешок и боковые дужки
    d.arc([120 * S, 90 * S, 560 * S, 250 * S], 180, 360, fill=(60, 62, 70), width=18 * S)
    shaded(img, (112, 160, 190, 200), 18, (110, 112, 120), (50, 52, 58))
    shaded(img, (490, 160, 568, 200), 18, (110, 112, 120), (50, 52, 58))
    # лицевая часть
    shaded(img, (170, 125, 510, 300), 80 if kind == "q2" else 62, *body)
    d = ImageDraw.Draw(img)
    if kind == "q3":
        for x in (268, 340, 412):  # три вертикальных блока камер
            d.rounded_rectangle([(x - 17) * S, 158 * S, (x + 17) * S, 268 * S], 17 * S, fill=(22, 22, 28))
            for y in (186, 238):
                d.ellipse([(x - 9) * S, (y - 9) * S, (x + 9) * S, (y + 9) * S], fill=(45, 60, 95), outline=(90, 95, 110), width=2 * S)
    else:
        for x, y in ((205, 160), (475, 160), (205, 265), (475, 265)):  # четыре камеры по углам
            d.ellipse([(x - 12) * S, (y - 12) * S, (x + 12) * S, (y + 12) * S], fill=(20, 22, 30), outline=(120, 122, 135), width=3 * S)
        d.text((340 * S, 212 * S), "oculus" if black else "∞", font=font(30 if black else 60), anchor="mm", fill=(200, 200, 205) if black else (120, 122, 132))
    d.text((34 * S, 30 * S), name, font=font(46, True), anchor="la", fill=(20, 20, 24))
    d.text((34 * S, 354 * S), "Держи и жми триггер", font=font(24), anchor="la", fill=(90, 90, 100))
    d.text((646 * S, 354 * S), {"q1": "64 ГБ", "q2": "128 ГБ", "q3": "512 ГБ"}[kind], font=font(26, True), anchor="ra", fill=(40, 90, 220))
    img.resize((W, H), Image.LANCZOS).save("art/box_%s.png" % kind)


headset("q1", "Oculus Quest")
headset("q2", "Meta Quest 2")
headset("q3", "Meta Quest 3")
