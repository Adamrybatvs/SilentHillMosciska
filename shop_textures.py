"""Tileable PBR textures for the inside of GS shop no. 22, generated with numpy (no downloads).

    "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup --python shop_textures.py [-- only1 only2]

Writes godot/shop/tex/<name>_alb.png, _rough.png, _nor.png (OpenGL normal map, green up) and a
.import file next to each so Godot imports them VRAM-compressed with mipmaps. The real size of one
texture repeat is in SIZES (metres); build_shop_interior.py gives every face UVs in metres and
shop_interior.gd scales them by 1 / size.

Albedo is either the real colour (floor, walls, wood, laminate) or a neutral multiplier near white
that the material's own colour tints (painted metal, steel).
"""
import bpy, os, sys
import numpy as np

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "godot", "shop", "tex")
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
os.makedirs(OUT, exist_ok=True)

SIZES = {"floor": 1.2, "lamperia": 1.5, "plaster": 1.5, "walltile": 0.6, "veneer": 1.0, "laminate": 0.8,
         "steel": 0.5, "paint": 0.6, "pine": 1.0, "cardboard": 0.6}


# ---------------------------------------------------------------- noise
def vnoise(n, cx, cy, seed):
    """Tileable value noise, n x n, cx cells across and cy cells down."""
    g = np.random.default_rng(seed).random((cy, cx)).astype(np.float32)

    def axis(cells):
        t = np.arange(n, dtype=np.float32) * cells / n
        i0 = np.floor(t).astype(np.int64)
        f = t - i0
        f = f * f * (3 - 2 * f)
        return i0 % cells, (i0 + 1) % cells, f

    x0, x1, fx = axis(cx)
    y0, y1, fy = axis(cy)
    a = g[:, x0] * (1 - fx) + g[:, x1] * fx
    return a[y0, :] * (1 - fy)[:, None] + a[y1, :] * fy[:, None]


def fbm(n, cells, octaves, seed, gain=.5, stretch=(1, 1)):
    s = np.zeros((n, n), np.float32)
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        c = cells * 2 ** o
        s += vnoise(n, max(1, int(c * stretch[0])), max(1, int(c * stretch[1])), seed + 31 * o) * amp
        tot += amp
        amp *= gain
    return s / tot


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def lines(n, count, seed, length=(.02, .15), width=1, curve=.0):
    """Thin random scratches (tile-wrapped), returns a 0..1 mask."""
    r = np.random.default_rng(seed)
    m = np.zeros((n, n), np.float32)
    for _ in range(count):
        x, y = r.random(2) * n
        a = r.random() * np.pi
        L = r.uniform(*length) * n
        k = max(8, int(L * 1.5))
        t = np.linspace(0, 1, k)
        bend = curve * r.normal() * np.sin(t * np.pi) * L
        px = x + np.cos(a) * L * t - np.sin(a) * bend
        py = y + np.sin(a) * L * t + np.cos(a) * bend
        s = r.uniform(.3, 1.0) * np.sin(t * np.pi) ** .5
        for w in range(width):
            np.maximum.at(m, ((py.astype(np.int64) + w) % n, px.astype(np.int64) % n), s)
    return m


def normal_from(h, strength):
    """Height (top row first) to an OpenGL normal map (green = up the image)."""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * .5
    dy = (np.roll(h, 1, 0) - np.roll(h, -1, 0)) * .5
    nx, ny, nz = -dx * strength, -dy * strength, np.ones_like(h)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.stack([nx / ln, ny / ln, nz / ln], -1) * .5 + .5


def save(name, rgb, normal=False):
    rgb = np.clip(rgb, 0, 1).astype(np.float32)
    if rgb.ndim == 2:
        rgb = np.repeat(rgb[..., None], 3, -1)
    n = rgb.shape[0]
    rgba = np.concatenate([rgb, np.ones((n, rgb.shape[1], 1), np.float32)], -1)
    img = bpy.data.images.new(name, rgb.shape[1], n, alpha=False, float_buffer=False)
    img.colorspace_settings.name = "Non-Color"            # write the numbers as they are
    img.pixels.foreach_set(np.flipud(rgba).ravel())
    path = os.path.join(OUT, name + ".png")
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    with open(path + ".import", "w", newline="\n") as f:
        f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\n'
                'compress/mode=2\ncompress/high_quality=true\ncompress/normal_map=%d\nmipmaps/generate=true\n' % (1 if normal else 2))
    print("wrote", path)


def save_rgba(name, rgb, alpha):
    n = rgb.shape[0]
    rgba = np.concatenate([np.clip(rgb, 0, 1), np.clip(alpha, 0, 1)[..., None]], -1).astype(np.float32)
    img = bpy.data.images.new(name, n, n, alpha=True)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(np.flipud(rgba).ravel())
    path = os.path.join(OUT, name + ".png")
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    with open(path + ".import", "w", newline="\n") as f:
        f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\n'
                'compress/mode=2\ncompress/normal_map=2\nmipmaps/generate=true\nprocess/fix_alpha_border=true\n')
    print("wrote", path)


def write(name, alb, rough, height, strength):
    save(name + "_alb", alb)
    save(name + "_rough", rough)
    save(name + "_nor", normal_from(height, strength), True)


def col(c):
    return np.array(c, np.float32)


# ---------------------------------------------------------------- tiled surfaces (floor, wall tiles)
def tiles(name, n, per, cols, grout_col, gw, seed, rough_tile, chips=.0, scratches=0, speck=.0, dirt=.0, tilt=.0):
    """per x per tiles, colours chosen by cols(ix, iy, rng); gw = grout half width in px."""
    r = np.random.default_rng(seed)
    t = n // per
    y, x = np.mgrid[0:n, 0:n]
    ix, iy = x // t, y // t
    lx, ly = x % t, y % t
    d = np.minimum(np.minimum(lx, t - 1 - lx), np.minimum(ly, t - 1 - ly)).astype(np.float32)
    base = np.zeros((n, n, 3), np.float32)
    h = np.zeros((n, n), np.float32)
    for i in range(per):
        for j in range(per):
            m = (ix == i) & (iy == j)
            c = cols(i, j, r) * (1 + r.normal(0, .025))
            base[m] = c
            # each tile sits a little crooked: a faint plane tilt
            gx, gy = r.normal(0, tilt, 2)
            h[m] += (lx[m] - t / 2) * gx / t + (ly[m] - t / 2) * gy / t
    big = fbm(n, 4, 5, seed + 1)
    fine = fbm(n, 64, 3, seed + 2)
    base *= (1 + (big[..., None] - .5) * .08 + (fine[..., None] - .5) * .06)
    if speck:
        s = vnoise(n, n // 2, n // 2, seed + 3)
        base[s > 1 - speck] *= .72
        base[s < speck] = base[s < speck] * .9 + .1
    edge = smooth(gw, gw + 5, d)
    h += edge * 1.0
    # chipped edges: noise along the tile borders eats into the glaze
    chip = np.zeros((n, n), np.float32)
    if chips:
        cn = fbm(n, 48, 3, seed + 4)
        chip = ((cn > 1 - chips) & (d < gw + 14)).astype(np.float32)
        chip = np.maximum(chip, ((vnoise(n, 160, 160, seed + 5) > .985) & (d > gw + 20)).astype(np.float32) * .0)
        h -= chip * .7
    sc = lines(n, scratches, seed + 6) if scratches else np.zeros((n, n), np.float32)
    grout = 1 - edge
    dirt_m = np.clip(grout + (1 - smooth(gw, gw + 40, d)) * dirt * fbm(n, 16, 4, seed + 7), 0, 1)
    alb = base * (1 - grout[..., None]) + col(grout_col) * (.85 + .3 * fine[..., None]) * grout[..., None]
    alb *= (1 - dirt_m[..., None] * .25 * (1 - grout[..., None]))
    alb = alb * (1 - chip[..., None] * .35) + col((.6, .55, .5)) * chip[..., None] * .35
    alb = alb + sc[..., None] * .05
    smudge = fbm(n, 6, 5, seed + 8)
    rough = rough_tile + .14 * smudge + .25 * sc + grout * (.88 - rough_tile) + chip * .3
    h -= sc * .08
    h += (fine - .5) * .04
    write(name, alb, rough, h, 6.0)


def floor():
    light, dark = col((.74, .67, .56)), col((.43, .29, .22))
    tiles("floor", 2048, 4, lambda i, j, r: (light if (i + j) % 2 else dark) * (1 + r.normal(0, .022, 3)),
          (.19, .17, .15), 3, 11, .26, chips=.022, scratches=520, speck=.04, dirt=1.0, tilt=.42)


def walltile():
    tiles("walltile", 2048, 4, lambda i, j, r: col((.90, .91, .89)) * (1 + r.normal(0, .016)),
          (.58, .58, .56), 3, 12, .10, chips=.01, scratches=60, dirt=.55, tilt=.65)


# ---------------------------------------------------------------- painted plaster
def lamperia():
    n = 2048
    paint = col((.36, .54, .44))
    lowf = fbm(n, 3, 5, 40)
    roller = fbm(n, 8, 4, 41, stretch=(3.5, .28))                  # subtle brushed oil paint
    stipple = vnoise(n, 360, 360, 42)
    alb = np.ones((n, n, 3), np.float32) * paint
    alb *= (1 + (lowf[..., None] - .5) * .12 + (roller[..., None] - .5) * .055)
    # Concentrated irregular peeling patches instead of uniform confetti dots.
    zone = smooth(.56, .74, fbm(n, 3, 4, 45))
    chips_n = fbm(n, 18, 4, 43) * zone
    chip = smooth(.52, .55, chips_n)
    scuff = lines(n, 180, 46, (.02, .12), width=2)
    alb = alb * (1 - chip[..., None]) + col((.79, .76, .70)) * (.9 + .18 * lowf[..., None]) * chip[..., None]
    grime = fbm(n, 8, 5, 44)
    alb *= 1 - smooth(.56, .84, grime)[..., None] * .16
    alb *= 1 - scuff[..., None] * .12
    h = (lowf - .5) * 2.5 + (roller - .5) * .55 + (stipple - .5) * .18 - chip * .75 - scuff * .18
    rough = .20 + .07 * roller + .22 * smooth(.56, .84, grime) + chip * .58 + scuff * .32
    write("lamperia", alb, rough, h, 3.8)


def plaster():
    n = 2048
    lowf = fbm(n, 3, 6, 50)
    trowel = fbm(n, 12, 4, 51)
    stain = smooth(.62, .9, fbm(n, 2, 5, 52))
    alb = np.ones((n, n, 3), np.float32) * col((.86, .85, .81))
    alb *= (1 + (lowf[..., None] - .5) * .06 + (trowel[..., None] - .5) * .04)
    alb *= 1 - stain[..., None] * col((.04, .07, .16))                # old water/smoke stains, yellowish
    h = (lowf - .5) * 2.0 + (trowel - .5) * 1.2 + (vnoise(n, 600, 600, 53) - .5) * .5
    rough = .82 + .1 * trowel
    write("plaster", alb, rough, h, 3.0)


# ---------------------------------------------------------------- wood, laminate, metals, cardboard
def wood(name, n, early, late, rings, pores, varnish, seed, planks=0):
    """Grain runs along the image's x (texture u)."""
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    warp = fbm(n, 2, 5, seed, stretch=(1, 3)) * 1.1 + fbm(n, 1, 3, seed + 1, stretch=(1, 4)) * .9
    ring = (y / n * rings + warp) % 1.0
    ring = smooth(0, .75, ring) * (1 - smooth(.75, 1.0, ring))
    streak = fbm(n, 16, 4, seed + 2, stretch=(.06, 8))
    pore = vnoise(n, n // 16, n // 2, seed + 3)
    t = np.clip(ring * .55 + (streak - .5) * 1.1 + .1, 0, 1)
    alb = col(early) * (1 - t[..., None]) + col(late) * t[..., None]
    alb *= 1 - (pore[..., None] > 1 - pores) * .25
    h = t * .6 + (streak - .5) * .5 - (pore > 1 - pores) * .5
    if planks:
        py = (y % (n // planks))
        gap = 1 - smooth(1, 4, np.minimum(py, n // planks - 1 - py))
        alb *= 1 - gap[..., None] * .6
        h -= gap * 1.5
    wear = fbm(n, 5, 5, seed + 4)
    rough = varnish + .15 * smooth(.55, .8, wear) + (pore > 1 - pores) * .15
    alb *= 1 + (wear[..., None] - .5) * .1
    write(name, alb, rough, h, 2.5)


def laminate():
    n = 1024
    sp = vnoise(n, n // 2, n // 2, 60)
    alb = np.ones((n, n, 3), np.float32) * col((.80, .77, .70))
    alb[sp > .93] = col((.55, .52, .47))
    alb[sp < .05] = col((.92, .90, .85))
    alb *= 1 + (fbm(n, 4, 4, 61)[..., None] - .5) * .06
    sc = lines(n, 120, 62, (.01, .08)) * .6
    alb += sc[..., None] * .03
    wear = fbm(n, 3, 5, 63)
    rough = .30 + .2 * smooth(.5, .8, wear) + .3 * sc
    h = (vnoise(n, 300, 300, 64) - .5) * .05 - sc * .1
    write("laminate", alb, rough, h, 2.0)


def steel():
    n = 1024
    brush = fbm(n, 8, 5, 70, stretch=(.05, 8))
    alb = np.ones((n, n, 3), np.float32) * (.92 + .08 * brush[..., None])
    sc = lines(n, 300, 71, (.02, .2))
    smudge = fbm(n, 4, 5, 72)
    rough = .22 + .18 * brush + .25 * sc + .2 * smooth(.55, .85, smudge)
    h = (brush - .5) * .6 - sc * .3
    write("steel", alb, rough, h, 2.0)


def paint():
    """Neutral enamel / powder paint on metal: orange peel, chips to dark metal, scratches."""
    n = 1024
    peel = fbm(n, 60, 2, 80)
    chip = smooth(.875, .885, fbm(n, 40, 4, 81))
    sc = lines(n, 90, 82, (.01, .06))
    alb = np.ones((n, n, 3), np.float32) * (.96 + .04 * peel[..., None])
    alb = alb * (1 - chip[..., None] * .45)
    alb = alb * (1 - sc[..., None] * .12)
    grime = fbm(n, 4, 5, 83)
    alb *= 1 - smooth(.6, .9, grime)[..., None] * .08
    rough = .32 + .15 * smooth(.55, .85, grime) + .3 * chip + .2 * sc
    h = (peel - .5) * .08 - chip * .3 - sc * .15
    write("paint", alb, rough, h, 2.0)


def cardboard():
    n = 1024
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    flute = np.sin(x / n * 2 * np.pi * 110) * .5 + .5                 # corrugation under the liner
    fib = fbm(n, 64, 3, 90, stretch=(3, .4))
    alb = np.ones((n, n, 3), np.float32) * col((.62, .48, .32))
    alb *= 1 + (fib[..., None] - .5) * .15 + (fbm(n, 3, 5, 91)[..., None] - .5) * .12
    rough = .85 + .1 * fib
    h = flute * .25 + (fib - .5) * .4
    write("cardboard", alb, rough, h, 2.0)


def decals():
    """Grime for Decal nodes: alpha fades to 0 at the borders so the decal box never shows."""
    n = 1024
    y, x = (np.mgrid[0:n, 0:n].astype(np.float32) + .5) / n * 2 - 1
    edge = 1 - smooth(.55, 1.0, np.maximum(np.abs(x), np.abs(y)) ** 1.5 + (x * x + y * y) * .25)
    blot = fbm(n, 3, 6, 120)
    grime = smooth(.35, .75, blot) * edge
    grime *= .55 + .45 * fbm(n, 24, 3, 121)
    save_rgba("decal_grime", np.ones((n, n, 3), np.float32) * col((.16, .13, .10)), grime * .85)
    # worn walking path: long soft streak, dull and dirty
    path = (1 - smooth(.2, .95, np.abs(y))) * (1 - smooth(.7, 1.0, np.abs(x)))
    path *= .5 + .5 * fbm(n, 6, 5, 122, stretch=(.4, 2))
    save_rgba("decal_path", np.ones((n, n, 3), np.float32) * col((.30, .27, .23)), path * .55)
    # water stain on the ceiling: pale yellow-brown blot with a darker tide mark
    r = np.sqrt(x * x + y * y) + (fbm(n, 4, 5, 123) - .5) * .7
    inner = 1 - smooth(.2, .62, r)
    ring = np.exp(-((r - .58) / .06) ** 2) * (.5 + .5 * fbm(n, 16, 3, 124))
    a = np.clip(inner * .22 + ring * .3, 0, 1) * edge
    rgb = np.ones((n, n, 3), np.float32) * col((.62, .50, .28))
    rgb = rgb * (1 - ring[..., None] * .2)
    save_rgba("decal_stain", rgb, a)


def deli_cheese():
    """Waxy pale-yellow Polish Gouda / Edam cheese with soft eyes and rind variation."""
    n = 512
    blot = fbm(n, 4, 4, 200)
    fine = fbm(n, 20, 3, 201)
    eyes = smooth(.76, .81, fbm(n, 10, 3, 202))
    alb = np.ones((n, n, 3), np.float32) * col((.89, .73, .34))
    alb *= (0.94 + 0.14 * (blot[..., None] - .5) + 0.06 * (fine[..., None] - .5))
    alb *= 1.0 - eyes[..., None] * col((.12, .16, .20))
    rough = .34 + .12 * blot + .22 * eyes + .06 * fine
    h = (blot - .5) * .4 + (fine - .5) * .18 - eyes * .95
    write("cheese", alb, rough, h, 5.5)


def deli_sausage():
    """Smoked Polish kiełbasa: wrinkled casing, speckled fat & dark peppercorn flecks."""
    n = 512
    wrinkle = fbm(n, 14, 4, 210, stretch=(.35, 2.8))
    speck = smooth(.72, .86, fbm(n, 24, 3, 211))
    smoke = fbm(n, 5, 4, 212)
    alb = np.ones((n, n, 3), np.float32) * col((.46, .16, .10))
    alb *= (0.78 + 0.42 * smoke[..., None])
    alb = alb * (1.0 - speck[..., None] * .55) + col((.82, .62, .50)) * speck[..., None] * .55
    rough = .26 + .24 * wrinkle + .12 * (1.0 - smoke)
    h = (wrinkle - .5) * .9 + (speck - .5) * .25
    write("sausage", alb, rough, h, 7.0)


def deli_ham():
    """Cured pink ham (szynka) with pale marbled fat veins and glossy moisture."""
    n = 512
    fiber = fbm(n, 12, 4, 220, stretch=(2.6, .4))
    vein = smooth(.64, .74, fbm(n, 6, 4, 221))
    alb = np.ones((n, n, 3), np.float32) * col((.78, .42, .41))
    alb *= (0.88 + 0.24 * fiber[..., None])
    alb = alb * (1.0 - vein[..., None] * .75) + col((.92, .84, .80)) * vein[..., None] * .75
    rough = .24 + .18 * fiber - .06 * vein
    h = (fiber - .5) * .55 + vein * .18
    write("ham", alb, rough, h, 4.5)


def bakery_bread():
    """Crusty flour-dusted Polish loaf with fine porous crust and gentle browning."""
    n = 512
    brown = fbm(n, 5, 5, 230)
    pore = vnoise(n, 160, 160, 231)
    blister = fbm(n, 24, 3, 232)
    flour = smooth(.64, .88, fbm(n, 6, 4, 233)) * (.45 + .55 * pore)
    alb = col((.55, .33, .14)) * (0.86 + 0.30 * (brown[..., None] - .5) + 0.16 * (blister[..., None] - .5) + 0.08 * (pore[..., None] - .5))
    alb = alb * (1.0 - flour[..., None] * .38) + col((.88, .82, .68)) * flour[..., None] * .38
    rough = .80 + .14 * flour - .08 * brown + .08 * pore
    h = (brown - .5) * .45 + (blister - .5) * .55 + (pore - .5) * .35
    write("bread", alb, rough, h, 7.5)


def produce_skin():
    """Neutral organic mottled bump/roughness for potatoes, onions, apples, terracotta."""
    n = 512
    blot = fbm(n, 6, 4, 240)
    pit = fbm(n, 28, 3, 241)
    alb = np.ones((n, n, 3), np.float32) * (.86 + .20 * (blot[..., None] - .5) + .10 * (pit[..., None] - .5))
    rough = .62 + .22 * blot + .10 * (pit - .5)
    h = (blot - .5) * .6 + (pit - .5) * .4
    write("produce", alb, rough, h, 5.5)


JOBS = {"decals": decals, "floor": floor, "walltile": walltile, "lamperia": lamperia, "plaster": plaster,
        "veneer": lambda: wood("veneer", 2048, (.52, .33, .18), (.38, .22, .11), 23, .08, .34, 100),
        "pine": lambda: wood("pine", 1024, (.74, .58, .38), (.58, .40, .22), 15, .03, .72, 110, planks=0),
        "laminate": laminate, "steel": steel, "paint": paint, "cardboard": cardboard,
        "cheese": deli_cheese, "sausage": deli_sausage, "ham": deli_ham, "bread": bakery_bread, "produce": produce_skin}
for k, f in JOBS.items():
    if not ARGS or k in ARGS:
        f()
