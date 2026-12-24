"""Prints of the club Lemiesz Mościska: python make_lemiesz.py
Reads  textures/lemiesz_herb.webp (the crest as the user gave it) and writes to godot/characters/lemiesz:
  baner.png    the banner on the pitch's fence
  tablica.png  the board by the entrance, with the club's record
  stroje.png   shirts of the eight players: 8 columns, fronts above, backs below (build_lemiesz.py makes the UVs)
  siatka.png   one tile of the goal net (alpha)
Numbers on the board, nicknames on the backs and the slogan are made up; true are the name, the crest and the one win."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent
OUT = ROOT / "godot/characters/lemiesz"
OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(2026)
GREEN, DARK, YELLOW, WHITE, INK = (18, 84, 42), (9, 44, 24), (244, 196, 26), (246, 244, 234), (16, 20, 18)
# back of the shirt: number and nickname; the last two lie in front
TEAM = [(5, "BETON"), (8, "KAC"), (9, "PUDŁO"), (4, "KOSA"), (10, "SAMOBÓJ"), (1, "SITO"), (7, "SPALONY"), (3, "KLOC")]



def font(name, size):
    return ImageFont.truetype(f"C:/Windows/Fonts/{name}.ttf", int(size))


def write(im, xy, s, name, size, fill, stroke=0, edge=None, anchor="mm", width=None):
    d = ImageDraw.Draw(im)
    f = font(name, size)
    while width and d.textlength(s, f) + 2 * stroke > width:
        size -= 1
        f = font(name, size)
    d.text(xy, s, fill, f, anchor=anchor, stroke_width=stroke, stroke_fill=edge)


def noise(w, h, cells, seed):
    r = np.random.default_rng(seed)
    out = np.zeros((h, w))
    for o in range(4):
        n = max(2, cells << o)
        g = Image.fromarray((r.random((max(2, n * h // w + 1), n)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
        out += np.asarray(g, float) / 255 * .5 ** o
    return (out - out.min()) / (out.max() - out.min())


def mud(im, amount, seed, low=0.0):
    """Dried mud: blotches and splashes; `low` draws it to the bottom edge."""
    w, h = im.size
    r = np.random.default_rng(seed)
    n = noise(w, h, 5, seed) + low * (np.linspace(-1, 1, h)[:, None] ** 3)
    a = np.clip((n - (1 - amount)) * 5, 0, 1) * (.45 + .55 * noise(w, h, 40, seed + 1))
    drops = Image.new("L", (w, h))
    d = ImageDraw.Draw(drops)
    for _ in range(int(260 * amount)):
        x, y, s = r.random() * w, h * (1 - r.random() ** (1.5 + low)), r.random() ** 4 * w * .012 + 1
        d.ellipse([x - s, y - s * 1.3, x + s, y + s * 1.3], fill=int(120 + 120 * r.random()))
    a = np.maximum(a, np.asarray(drops.filter(ImageFilter.GaussianBlur(.7)), float) / 255)[..., None] * .82
    c = np.array([92, 66, 42]) * (.75 + .5 * noise(w, h, 24, seed + 2))[..., None]
    rgb = np.asarray(im.convert("RGB"), float)
    return Image.fromarray((rgb * (1 - a) + c * a).clip(0, 255).astype(np.uint8))


# ---------------------------------------------------------------- the crest
src = Image.open(ROOT / "textures/lemiesz_herb.webp").convert("RGB")
k = src.width / 1100                                   # the outline below was read off at 1100 px
disc = Image.new("L", src.size)
ImageDraw.Draw(disc).ellipse([(550 - 361) * k, (384 - 361) * k, (550 + 361) * k, (384 + 361) * k], fill=255)
badge = src.copy()
badge.putalpha(disc.filter(ImageFilter.GaussianBlur(1)))
badge = badge.crop([int(v * k) for v in (188, 22, 912, 746)])
half = [(550, 82), (512, 104), (478, 126), (396, 154), (311, 176), (315, 238), (324, 300), (330, 352), (314, 392), (300, 430), (304, 470),
        (318, 497), (306, 505), (330, 540), (316, 583), (362, 583), (376, 600), (402, 632), (440, 645), (482, 640), (512, 664), (550, 687)]
shield = Image.new("L", src.size)
ImageDraw.Draw(shield).polygon([(x * k, y * k) for x, y in half + [(1100 - x, y) for x, y in half[::-1]]], fill=255)
crest = src.copy()
crest.putalpha(shield.filter(ImageFilter.GaussianBlur(1)))
crest = crest.crop([int(v * k) for v in (298, 80, 802, 689)])


def put(im, what, centre, height):
    s = what.resize((round(what.width * height / what.height), round(height)), Image.LANCZOS)
    im.paste(s, (round(centre[0] - s.width / 2), round(centre[1] - s.height / 2)), s)


# ---------------------------------------------------------------- the banner, 6.2 x 0.86 m
W, H = 3072, 426
im = Image.new("RGB", (W, H), GREEN)
d = ImageDraw.Draw(im)
for i in range(-3, 40):                                # furrows
    d.polygon([(i * 92, H), (i * 92 + 40, H), (i * 92 + 250, 0), (i * 92 + 210, 0)], fill=(23, 97, 49))
d.rectangle([0, H - 92, W, H], fill=YELLOW)
d.rectangle([0, H - 98, W, H - 92], fill=WHITE)
for x in (250, W - 250):
    put(im, badge, (x, H / 2), 392)
write(im, (W / 2, 158), "LEMIESZ MOŚCISKA", "impact", 262, WHITE, 9, DARK, width=2020)
write(im, (W / 2, H - 55), "ORZEMY KAŻDĄ MURAWĘ  •  KLUB PIŁKARSKI  •  2026", "ariblk", 60, DARK, width=2010)
im = mud(im, .24, 5, .5)
folds = noise(W, H, 9, 8)[..., None] * .22 + .84       # creases of a banner that has lain in a shed
im = Image.fromarray((np.asarray(im, float) * folds).clip(0, 255).astype(np.uint8))
d = ImageDraw.Draw(im)
for x in np.linspace(26, W - 26, 13):                  # eyelets
    for y in (15, H - 13):
        d.ellipse([x - 10, y - 10, x + 10, y + 10], fill=(178, 180, 176))
        d.ellipse([x - 5, y - 5, x + 5, y + 5], fill=(28, 34, 30))
im.save(OUT / "baner.png")

# ---------------------------------------------------------------- the board, 1.86 x 1.09 m
W, H = 1280, 750
im = Image.new("RGB", (W, H), (238, 238, 230))
d = ImageDraw.Draw(im)
d.rectangle([0, 0, W, 148], fill=GREEN)
d.rectangle([0, 148, W, 158], fill=YELLOW)
put(im, badge, (118, 118), 214)
write(im, (W / 2 + 110, 76), "LEMIESZ MOŚCISKA", "impact", 118, WHITE, 3, DARK, width=980)
write(im, (W / 2 + 110, 196), "BILANS KLUBU OD POCZĄTKU ŚWIATA", "ariblk", 34, DARK, width=960)
rows = [("MECZE", "38"), ("WYGRANE", "1"), ("REMISY", "0"), ("PORAŻKI", "37"), ("BRAMKI", "9 : 214")]
for i, (a, b) in enumerate(rows):
    y = 262 + i * 64
    if i == 1:
        d.rectangle([60, y - 31, W - 60, y + 31], fill=YELLOW)
    d.line([60, y + 32, W - 60, y + 32], fill=(150, 156, 148), width=2)
    write(im, (84, y), a, "ariblk", 42, INK, anchor="lm")
    write(im, (W - 84, y), b, "ariblk", 46, (150, 22, 20) if i in (3, 4) else INK, anchor="rm")
write(im, (W / 2, 612), "JEDYNE ZWYCIĘSTWO:  3 : 0, RYWAL NIE DOJECHAŁ", "ariblk", 34, DARK, width=1170)
d.rectangle([0, 652, W, H], fill=GREEN)
write(im, (W / 2, 701), "SZUKAMY TRZECH DO SKŁADU. BUTY WŁASNE.", "ariblk", 44, YELLOW, width=1190)
im = mud(im, .13, 21, .25)
grime = (noise(W, H, 6, 4)[..., None] * .14 + .88)
Image.fromarray((np.asarray(im, float) * grime).clip(0, 255).astype(np.uint8)).save(OUT / "tablica.png")

# ---------------------------------------------------------------- shirts, about 0.41 x 0.72 m a side at 1250 px a metre
C, R = 512, 900
sheet = Image.new("RGB", (C * 8, R * 2))
for i, (number, nick) in enumerate(TEAM):
    red = (168, 19, 53)
    base = [(29,29,32), (220,242,42), WHITE, WHITE, WHITE, WHITE, (69,68,67), WHITE][i]
    ink = WHITE if i in (0,6) else red if i == 5 else (30,32,41)
    for side in (0, 1):
        im = Image.new("RGB", (C, R), base)
        d = ImageDraw.Draw(im)
        if i == 1:                                      # lime fading into graphite
            for y in range(R):
                t = np.clip((y-315)/294, 0, 1)
                d.line((0,y,C,y), fill=tuple(round(a*(1-t)+b*t) for a,b in zip(base,(32,31,37))))
            for x in (20, C-20):
                d.line((x,180,x,R),fill=ink,width=21)
        if i == 5:
            for x in (0,C):
                s = 1 if x==0 else -1
                d.polygon([(x,0),(x+s*166,0),(x,312)],fill=red)
                for k in (0,1,2):
                    d.line((x+s*160,96+17*k,x,158+17*k),fill=WHITE,width=7)
        if side:
            put(im,crest,(256,135),66)
            write(im,(256,234),nick,"ariblk",58,ink,width=330)
            write(im,(256,442),str(number),"impact",300,ink,6,WHITE if i == 1 else base)
        elif i == 0:
            rng0 = np.random.default_rng(42)
            for _ in range(160):
                x, y = rng0.integers([108,230],[390,635])
                length = int(rng0.integers(10,95))
                shade = int(rng0.integers(54,150))
                d.line((x,y,x+length,y-length),fill=(shade,shade,shade+5),width=int(rng0.integers(1,5)))
            write(im,(256,395),"LEMIESZ","georgiaz",68,(187,187,190),width=356)
            write(im,(256,465),"M O Ś C I S K A","arialbd",28,WHITE)
        elif i in (1,4,5):
            put(im,crest,(361,216),86)
            for j in range(3):
                d.line((130+j*17,228,116+j*17,214-j*11),fill=ink,width=11)
            if i == 1:
                write(im,(256,342),"♛","seguisym",118,ink)
                d.rectangle((197,379,315,393),fill=ink)
                d.polygon([(241,380),(271,380),(271,423),(316,411),(316,438),(256,467),(196,438),(196,411),(241,423)],fill=ink)
            elif i == 4:
                write(im,(256,315),"Lemiesz","georgiab",82,ink,width=349)
                write(im,(256,382),"M O Ś C I S K A","arialbd",36,red,width=276)
            else:
                write(im,(256,365),"L","georgiab",165,red)
                for x in (166,350):
                    d.rectangle((x-11,355,x+11,377),fill=red)
        elif i == 7:
            navy = (64,83,115)
            write(im,(256,295),"GOAL","ariblk",104,navy,width=330)
            d.rectangle((96,354,416,476),fill=navy)
            for k in range(4):
                d.line((100,450+k*6,414,367+k*6),fill=(150,175,195),width=3)
            write(im,(256,511),"LEMIESZ  •  07","arialbd",27,navy)
        cloth = noise(C, R, 7, 100 + i * 2 + side)[..., None] * .12 + .92
        weave = 1 + .018 * np.sign(np.sin(np.arange(R) * 2.1))[:, None, None] * np.sign(np.sin(np.arange(C) * 2.1))[None, :, None]
        im = mud(im, .09, 300 + i * 2 + side, .35)
        sheet.paste(Image.fromarray((np.asarray(im, float) * cloth * weave).clip(0, 255).astype(np.uint8)), (i * C, side * R))
sheet.save(OUT / "stroje.png")

# ---------------------------------------------------------------- the net: a blue cord, 12 cm mesh, 2 x 2 cells
n = 256
yy, xx = np.mgrid[0:n, 0:n] / (n / 2)
near = np.minimum(np.abs((xx + yy) % 1 - .5), np.abs((xx - yy) % 1 - .5)) * .707
a = np.clip((.040 - near) / .012 + .5, 0, 1)
c = np.array([28, 118, 176]) * (.75 + .4 * noise(n, n, 8, 3))[..., None]
Image.fromarray(np.dstack([c.clip(0, 255), a * 255]).astype(np.uint8), "RGBA").save(OUT / "siatka.png")

# ---------------------------------------------------------------- for ekipa.gdshader, 25 cm a tile: R fine grain, G patches of mud
n = 512
Image.fromarray(np.dstack([(k * 255).clip(0, 255) for k in (noise(n, n, 60, 9), noise(n, n, 6, 10), np.zeros((n, n)))]).astype(np.uint8)).save(OUT / "ziarno.png")

# ---------------------------------------------------------------- the ball: 12 pentagons, 20 hexagons, seams; wraps a sphere
w, h = 768, 384
lon, lat = np.meshgrid((np.arange(w) + .5) / w * 2 * np.pi, np.pi / 2 - (np.arange(h) + .5) / h * np.pi)
p = np.stack([np.cos(lat) * np.sin(lon), np.sin(lat), np.cos(lat) * np.cos(lon)], -1)
g = (1 + 5 ** .5) / 2
five = np.array([v for a in (-1, 1) for b in (-g, g) for v in ((0, a, b), (a, b, 0), (b, 0, a))]) / np.hypot(1, g)
six = np.array([a + b + c for i, a in enumerate(five) for j, b in enumerate(five) for k, c in enumerate(five)
                if i < j < k and min(a @ b, b @ c, a @ c) > .4])
six /= np.linalg.norm(six, axis=1, keepdims=True)
near5, near6 = np.arccos((p @ five.T).clip(-1, 1)).min(-1), np.sort(np.arccos((p @ six.T).clip(-1, 1)), -1)
black = near5 * 1.0 < near6[..., 0] - .055                # a pentagon is the smaller panel
seam = np.minimum(np.abs(near5 - near6[..., 0] + .055), np.where(black, 9, near6[..., 1] - near6[..., 0])) < .018
c = np.where(black[..., None], (26, 27, 28), (226, 224, 214)) * (.86 + .14 * noise(w, h, 30, 12))[..., None]
c[seam] = c[seam] * .45
im = mud(Image.fromarray(c.clip(0, 255).astype(np.uint8)), .30, 401)
im.save(OUT / "pilka.png")
