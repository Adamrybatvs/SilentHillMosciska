"""Draw the printed things of the band Czar PRL: banner, drum skin, poster, cassette, name plates. Run:
    python make_henas.py
Writes textures/henas_druk.png (2048 x 1664), which build_henas_scena.py puts on the stage and the instruments.
The regions, in pixels from the top left corner: banner 0,0,2048,560; drum 0,570,820,1390; poster 840,570,1400,1390;
cassette 1420,570,1900,870; name plate of the accordion 1420,890,1990,1010; amplifier 1420,1030,2030,1390;
price card 1420,1400,1800,1640.
"""
import random
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent
FONTS = Path("C:/Windows/Fonts")
RED, CREAM, GOLD, INK, BLUE = (164, 30, 32), (238, 224, 188), (214, 158, 46), (34, 26, 24), (38, 62, 104)
rnd = random.Random(1979)
sheet = Image.new("RGB", (2048, 1664), (120, 110, 100))


def font(name, size):
    return ImageFont.truetype(str(FONTS / name), size)


def text(d, xy, s, f, fill, spacing=0, shadow=None, anchor="mm"):
    if spacing:
        w = sum(d.textlength(c, font=f) + spacing for c in s) - spacing
        x = xy[0] - w / 2
        for c in s:
            if shadow:
                d.text((x + shadow[0], xy[1] + shadow[1]), c, font=f, fill=shadow[2], anchor="lm")
            d.text((x, xy[1]), c, font=f, fill=fill, anchor="lm")
            x += d.textlength(c, font=f) + spacing
        return
    if shadow:
        d.text((xy[0] + shadow[0], xy[1] + shadow[1]), s, font=f, fill=shadow[2], anchor=anchor)
    d.text(xy, s, font=f, fill=fill, anchor=anchor)


def star(d, c, r, fill, points=5, inner=.42):
    p = []
    for k in range(points * 2):
        a = -np.pi / 2 + k * np.pi / points
        q = r if k % 2 == 0 else r * inner
        p.append((c[0] + q * np.cos(a), c[1] + q * np.sin(a)))
    d.polygon(p, fill=fill)


def note(d, x, y, s, fill, pair=False):
    d.ellipse((x - .42 * s, y - .28 * s, x + .42 * s, y + .28 * s), fill=fill)
    d.rectangle((x + .30 * s, y - 2.1 * s, x + .42 * s, y), fill=fill)
    if pair:
        d.ellipse((x + 1.08 * s, y - .48 * s, x + 1.92 * s, y + .08 * s), fill=fill)
        d.rectangle((x + 1.80 * s, y - 2.3 * s, x + 1.92 * s, y - .2 * s), fill=fill)
        d.polygon([(x + .30 * s, y - 2.1 * s), (x + 1.92 * s, y - 2.3 * s), (x + 1.92 * s, y - 1.85 * s), (x + .30 * s, y - 1.65 * s)], fill=fill)
    else:
        d.polygon([(x + .42 * s, y - 2.1 * s), (x + 1.0 * s, y - 1.35 * s), (x + .85 * s, y - .95 * s), (x + .42 * s, y - 1.55 * s)], fill=fill)


def worn(im, amount, seed, stain=(96, 78, 58)):
    """Faded paint, weave and dirt."""
    a = np.asarray(im).astype(float)
    r = np.random.default_rng(seed)
    h, w = a.shape[:2]

    def cloud(k):
        s = Image.fromarray((r.random((max(2, h // k), max(2, w // k))) * 255).astype("uint8")).resize((w, h), Image.BICUBIC)
        return np.asarray(s).astype(float) / 255 - .5
    big, mid, fine = cloud(150), cloud(26), r.random((h, w)) - .5
    a = a * (1 + amount * (.35 * big + .22 * mid + .20 * fine))[..., None]
    dirt = np.clip(big + .5 * mid - .18, 0, 1)[..., None] * amount
    a = a * (1 - dirt) + np.array(stain) * dirt
    flake = (mid + .8 * cloud(5) > .62)[..., None] * min(1, amount)
    a = a * (1 - .35 * flake) + 214 * .35 * flake
    return Image.fromarray(np.clip(a, 0, 255).astype("uint8"))


def banner():
    im = Image.new("RGB", (2048, 560), RED)
    d = ImageDraw.Draw(im)
    d.rectangle((22, 22, 2025, 537), outline=CREAM, width=9)
    d.rectangle((40, 40, 2007, 519), outline=GOLD, width=4)
    text(d, (1024, 236), "CZAR PRL", font("COOPBL.TTF", 286), CREAM, 20, (12, 12, (84, 10, 14)))
    text(d, (1024, 462), "wesela  •  dożynki  •  poprawiny", font("georgiab.ttf", 74), GOLD, 5)
    for s in (0, 1):
        x = 150 if not s else 2048 - 150
        star(d, (x, 150), 62, GOLD)
        note(d, x - 36, 452, 48, CREAM, True)
    return worn(im, .55, 1)


def drum():
    im = Image.new("RGB", (820, 820), (206, 196, 170))
    d = ImageDraw.Draw(im)
    d.ellipse((12, 12, 807, 807), fill=(228, 219, 194))
    d.ellipse((44, 44, 775, 775), outline=RED, width=16)
    d.ellipse((70, 70, 749, 749), outline=INK, width=4)
    for k in range(24):
        a = k * np.pi / 12
        star(d, (410 + 312 * np.cos(a), 410 + 312 * np.sin(a)), 15, GOLD if k % 2 else RED)
    text(d, (410, 232), "ZESPÓŁ", font("georgiab.ttf", 62), INK, 14)
    text(d, (410, 372), "CZAR", font("COOPBL.TTF", 190), RED, 6, (6, 6, GOLD))
    text(d, (410, 526), "PRL", font("COOPBL.TTF", 170), RED, 14, (6, 6, GOLD))
    text(d, (410, 640), "MOŚCISKA", font("georgiab.ttf", 42), INK, 7)
    im = worn(im, .45, 2)
    a = np.asarray(im).astype(float)
    y, x = np.mgrid[0:820, 0:820]                 # the beater has worn a grey spot in the middle
    a -= (46 * np.exp(-((x - 424) ** 2 + (y - 455) ** 2) / 90 ** 2))[..., None]
    return Image.fromarray(np.clip(a, 0, 255).astype("uint8"))


def poster():
    im = Image.new("RGB", (560, 820), (233, 215, 170))
    d = ImageDraw.Draw(im)
    for k in range(18):                           # rising sun
        a0, a1 = np.pi + k * np.pi / 18, np.pi + (k + .5) * np.pi / 18
        d.polygon([(280, 560)] + [(280 + 900 * np.cos(a), 560 + 900 * np.sin(a)) for a in (a0, a1)], fill=(226, 176, 84))
    d.rectangle((0, 560, 560, 820), fill=RED)
    d.ellipse((130, 410, 430, 710), fill=INK)      # a record going down behind the horizon
    for r in range(60, 146, 7):
        d.ellipse((280 - r, 560 - r, 280 + r, 560 + r), outline=(66, 58, 56))
    d.ellipse((232, 512, 328, 608), fill=GOLD)
    d.ellipse((273, 553, 287, 567), fill=INK)
    text(d, (280, 72), "HENAS", font("COOPBL.TTF", 122), RED, 6, (4, 4, (120, 80, 40)))
    text(d, (280, 160), "i jego orkiestra", font("georgiaz.ttf", 48), INK)
    text(d, (280, 212), "w jednej osobie", font("georgiaz.ttf", 48), INK)
    text(d, (280, 728), "CZAR PRL", font("COOPBL.TTF", 82), CREAM, 4)
    text(d, (280, 782), "wstęp wolny", font("georgiab.ttf", 30), GOLD, 3)
    d.rectangle((8, 8, 551, 811), outline=INK, width=5)
    return worn(im, .55, 3)


def cassette():
    im = Image.new("RGB", (480, 300), CREAM)
    d = ImageDraw.Draw(im)
    for k, c in enumerate((RED, GOLD, BLUE)):
        d.rectangle((0, 214 + 26 * k, 480, 232 + 26 * k), fill=c)
    text(d, (240, 74), "CZAR PRL", font("COOPBL.TTF", 78), RED)
    text(d, (240, 150), "Największe wesela", font("georgiab.ttf", 40), INK)
    text(d, (240, 190), "strona A i B", font("georgia.ttf", 26), INK)
    return worn(im, .25, 4)


def plate():
    im = Image.new("RGB", (570, 120), (24, 20, 20))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((5, 5, 564, 114), 40, outline=(206, 184, 120), width=5)
    text(d, (285, 58), "Czar PRL", font("SCRIPTBL.TTF", 84), (226, 206, 146))
    return im


def amplifier():
    im = Image.new("RGB", (610, 360), (150, 128, 88))
    a = np.asarray(im).astype(float)
    y, x = np.mgrid[0:360, 0:610]
    a *= (.78 + .16 * ((x // 4 + y // 4) % 2) + .10 * (np.sin(x * .8) * np.sin(y * .8)))[..., None]
    im = Image.fromarray(np.clip(a, 0, 255).astype("uint8"))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, 610, 84), fill=(30, 28, 27))
    for k in range(6):
        x = 62 + 74 * k
        d.ellipse((x - 21, 21, x + 21, 63), fill=(206, 196, 170), outline=(90, 84, 74), width=3)
        b = rnd.uniform(-2.3, .5)
        d.line((x, 42, x + 17 * np.cos(b), 42 + 17 * np.sin(b)), fill=INK, width=4)
        text(d, (x, 74), ("GŁOS", "BASY", "SOPR.", "ECHO", "MIKR.", "GIT.")[k], font("arialbd.ttf", 13), (214, 206, 186))
    d.rectangle((530, 24, 580, 60), fill=(150, 26, 22))
    d.rounded_rectangle((405, 300, 595, 345), 8, fill=(206, 196, 170), outline=INK, width=2)
    text(d, (500, 322), "KRZYCZEK 25", font("arialbd.ttf", 25), INK)
    return worn(im, .4, 5)


def card():
    im = Image.new("RGB", (380, 240), (214, 196, 158))
    d = ImageDraw.Draw(im)
    f = font("segoeprb.ttf", 62)
    text(d, (190, 62), "KASETY", f, INK)
    text(d, (190, 130), "5 zł", f, RED)
    text(d, (190, 196), "autograf gratis", font("segoeprb.ttf", 36), INK)
    return worn(im, .35, 6)


for make, at in ((banner, (0, 0)), (drum, (0, 570)), (poster, (840, 570)), (cassette, (1420, 570)), (plate, (1420, 890)),
                 (amplifier, (1420, 1030)), (card, (1420, 1400))):
    sheet.paste(make(), at)
sheet.save(ROOT / "textures" / "henas_druk.png")
print("textures/henas_druk.png")
