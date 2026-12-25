"""Build the night centipede: a person's length of plated flesh that walks on fingers. The tools (distance fields, hair,
export) are build_spider.py's. Run each part on its own (they can run side by side):
    blender -b --factory-startup -P build_centipede.py -- --part=body|head|limbs

Writes godot/characters/centipede/body.glb   Plate (an ordinary segment), Nest (its back rotted open: eyes and maggots in holes),
                                             Maw (its back split lengthways into a mouth), Tail
       godot/characters/centipede/limbs.glb  Femur, Tibia (a finger with a long nail), Claw (poison claw), Feeler (one link)
       godot/characters/centipede/head.glb   Head: a blind face, feelers grow out of the sockets; Fingers: someone's, out of its mouth
centipede_model.gd puts them together, centipede.gd moves them.

Metres, Godot's axes, -Z ahead, +Y up; a segment's origin is its middle, segments follow each other every PITCH. Limbs run along +X
with the knee up (+Y), Claw and Feeler along -Z. Vertex data as in build_spider.py. Maggots: UV2 = (own time, share of the wriggling).
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_spider as B
from build_spider import *

OUT = os.path.join(ROOT, "godot", "characters", "centipede")
os.makedirs(OUT, exist_ok=True)
PART = next((a.split("=")[1] for a in ARGS if a.startswith("--part=")), "body")
B.rng = rng = np.random.default_rng({"body": 11, "head": 23, "limbs": 37}.get(PART, 11))

PITCH = .125
MAW = (.078, .004, 0.0), .42                                  # hinge and roll of the two halves of a Maw: the same in centipede_model.gd
JAW3 = v3(.058, -.018, .012), math.radians(34), v3(0, -.014, -.008)     # the head's jaw, likewise
WAX = np.array([.215, .168, .098])
RAW = np.array([.165, .030, .022])
PUS = np.array([.30, .24, .075])
CREAM = np.array([.50, .43, .27])
HORN = np.array([.020, .010, .007])


def flat(p, d):
    return np.broadcast_to(v3(*d), p.shape)


def lines(p, scale, seed, width=.10):
    """Thin branching lines: veins, cracks."""
    q = p + .006 * np.stack([noise(p, 12, seed + 1), noise(p, 12, seed + 2), noise(p, 12, seed + 3)], -1)
    return bell(noise(q, scale, seed, 2) / width)


def cut(F, f):
    """Keeps only where f(x, y, z) < 0, with a sharp edge."""
    x, y, z = (np.arange(n) * F.h + o for n, o in zip(F.n, F.lo))
    F.d = np.maximum(F.d, f(x[:, None, None], y[None, :, None], z[None, None, :]).astype(np.float32))


def worm(name, p, n, L, r):
    """A maggot with its tail in the flesh at p, standing along n."""
    side = unit(np.cross(n, rng.normal(0, 1, 3)))
    t = np.linspace(0, 1, 13)[:, None]
    path = p - n * L * .25 + n * L * t + side * L * .35 * t ** 2
    rad = r * np.interp(t[:, 0], [0, .15, .55, .85, 1], [.55, .95, 1, .72, .25])
    v, f, m, (u, a) = tube(path, rad, 9, 1.0, None, lambda u, a: 1 + .10 * np.cos(u * 6.28 * 9) + 0 * a)
    c = mix(np.broadcast_to(CREAM * rng.uniform(.65, 1.1), v.shape), RUST * .6, step(.90, .97, u))
    c = mix(c, PUS, .5 * (np.cos(u * 6.28 * 9) < -.4))
    add(name, "Worm", v, f, m, c, (.8, 0), (rng.uniform(0, 1), step(.15, 1, u)))


def tooth(name, root, d, out, L, w, sharp, tint, share=0.0):
    ts = np.array([-.25, 0, .25, .55, .82, 1.0])
    q = root + d * (ts * L)[:, None] + out * (.0014 * np.sin(np.clip(ts, 0, 1) * 2.4))[:, None]
    prof = np.array([.62, .80, .98, .95 - .42 * sharp, .80 - .55 * sharp, .42 - .40 * sharp])
    v, t, n, (u, a) = tube(q, prof * w / 2, 9, .72, unit(np.cross(d, out)), lambda u, a: 1 + .05 * np.sin(a * 5 + u * 4))
    c = mix(mix(np.broadcast_to(RUST * .6, v.shape), BONE * tint, step(.05, .45, u)), PALE * tint, step(.6, 1, u) * .35)
    c = mix(c, BLACK * 4, step(.35, 1.0, noise(v, 120, 17)) * .75)
    add(name, "Skin", v, t, n, np.clip(c, .002, 1), (.75, .15), (np.broadcast_to(share, len(v)), 0))


def spit(name, a, b, share_a=0.0, share_b=0.0, sag=.004):
    t = np.linspace(0, 1, 9)
    pts = a + (b - a) * t[:, None] - v3(0, sag, 0) * np.sin(t * math.pi)[:, None]
    r = .0004 + .0012 * np.abs(t * 2 - 1) ** 6 + .0006 * bell((t - rng.uniform(.3, .7)) / .06)
    v, f, n, (u, _) = tube(pts, r, 5)
    add(name, "Skin", v, f, n, PALE * .5, (1, .3), (share_a + (share_b - share_a) * u, 0))


# ==================================================================== segments
def trunk(F, tail=False):
    """The soft body under the plate: bulging flanks with the sockets of the legs, a belly in rolls with a row of baby fingers."""
    F.ball((0, 0, 0), (.094, .056, .070), .02)
    F.cone((0, -.004, -.082), (0, -.004, .030 if tail else .082), .050, .050, .025)
    for s in (1, -1):
        F.ball((s * .074, -.012, .004), (.034, .032, .048), .012)
        F.ball((s * .083, .012, -.028), (.018, .015, .020), .008)                              # fat pushed out under the rim of the plate
        F.ball((s * .085, .010, .026), (.020, .016, .017), .008)
        F.cone((s * .070, -.020, -.004), (s * .116, -.022, -.004), .023, .0165, .010)               # socket of the leg
        F.ball((s * .117, -.022, -.004), (.0045, .0205, .0205), .005)                            # a cuff of skin round it
        F.ball((s * .1035, .004, .040), .0095, .006); F.ball((s * .1110, .005, .041), (.007, .0050, .0040), .003, True)     # breathing hole
    for i, z in enumerate((-.052, -.018, .018, .052)):                                        # rolls of the belly
        F.ball((0, -.040, z), (.056, .022, .0175), .009)
    F.ball((0, -.070, 0), (.0050, .017, .040), .008, True)                                       # a slit down the middle
    for s in (1, -1):
        for z, L in ((-.034, .026), (.004, .030), (.038, .024)):
            a = v3(s * .032, -.050, z)
            b = a + v3(s * .006, -L * .55, -.003); c = b + v3(-s * .008, -L * .42, -.006)
            F.chain([a, b, c], [.0062, .0052, .0036], .004)
            F.ball(b, .0056, .002)


def flesh_colour(v, n, cav, raw=None):
    c = mix(np.broadcast_to(WAX * .80, v.shape), LIVID * 1.4, .35 + .40 * noise(v, 13, 5, 2))
    c = mix(c, PALE, .45 * step(.1, 1.0, noise(v, 9, 7)))
    c = mix(c, LIVID * .55, .70 * lines(v, 15, 21))
    boil = np.clip(noise(v, 26, 15) - .85, 0, 1) * 3
    c = mix(c, RAW * 1.1, np.clip(boil * 2.2, 0, .8)); c = mix(c, PUS * 1.1, step(.55, 1.0, boil))
    tips = step(-.066, -.082, v[:, 1])
    c = mix(c, LIVID * .35, tips * .85)
    if raw is not None:
        c = mix(c, RAW, raw)
    return c * (.22 + .78 * cav ** 1.3)[:, None] * (1 + .18 * noise(v, 60, 4, 2))[:, None]


def flesh_shape(v, n):
    d = .0011 * noise(v, 34, 9, 3) + .0030 * np.clip(noise(v, 26, 15) - .85, 0, 1) * 3
    d -= .0012 * bell(np.sin(v[:, 2] * 330 + 2.2 * noise(v, 15, 6)) * 1.5) * step(.055, .085, np.abs(v[:, 0]))         # creases of the flanks
    return d + .0009 * lines(v, 15, 21)


def segment(name, kind):
    F = Field((-.150, -.105, -.115), (.150, .100, .125), .0021)
    trunk(F, kind == "tail")
    G = Field((-.150, -.040, -.095), (.150, .110, .115), .0019)                                 # the plate is its own piece, for a hard rim
    lids, holes, teeth, eyes = [], [], [], []
    top = lambda x, z: .060 * np.sqrt(np.clip(1 - (x / .112) ** 2, .02, 1)) + .008

    if kind == "nest":                                      # a swelling full of holes
        F.ball((0, .046, .006), (.058, .030, .056), .012)
        pts = []
        for _ in range(900):
            x, z = rng.uniform(-.054, .054), rng.uniform(-.048, .058)
            e = math.hypot(x / .056, (z - .005) / .054)
            r = rng.uniform(.0040, .0088) * (1.1 - .35 * e)
            if e < 1 and all(math.hypot(x - q[0], z - q[1]) > (r + q[2]) * 1.22 for q in pts):
                pts.append((x, z, r))
        for x, z, r in pts:
            p = v3(x, .10, z)
            for _ in range(60):
                p[1] -= max(F.at(p[None])[0], 0) * .9
            n = F.normal(p[None])[0]
            holes.append((p, n, r))
        for p, n, r in holes:
            F.ball(p - n * r * .25, r * 1.36, .004)
        for p, n, r in holes:
            F.cone(p + n * r * 1.6, p - n * r * 1.4, r * .96, r * .86, .0016, True)
        for i, (p, n, r) in enumerate(holes):
            if r > .0050 and i % 6 != 5:
                eyes.append((p - n * r * .42, r * .92, 1 if i % 3 else 2))
            else:
                for k in range(1 + int(r > .005)):
                    worm(name, p - n * r * .7 + rng.normal(0, r * .25, 3), unit(n + rng.normal(0, .35, 3)), rng.uniform(.012, .021), rng.uniform(.0021, .0030))
    if kind == "maw":                                       # two lips along the back, a throat between them
        F.ball((0, .040, .004), (.056, .034, .076), .012)
        F.ball((0, .070, .004), (.0300, .050, .064), .006, True)
        F.ball((0, .028, .004), (.0200, .024, .050), .008, True)
        for s in (1, -1):
            pts = [v3(s * (.0325 * math.sqrt(max(0, 1 - (z / .070) ** 2)) + .002), .066 - .010 * (z / .066) ** 2, z + .004) for z in np.linspace(-.064, .064, 13)]
            F.chain(pts, [.0058] * 13, .006)
        zs = np.linspace(-.050, .050, 13)
        for s in (1, -1):
            for row, (y, dx, k) in enumerate(((.060, 0, 1.0), (.043, -.002, .72))):
                for z in zs + (.002 if s > 0 else -.002) + row * .003:
                    if rng.random() < .10:
                        continue
                    wide = .0290 * math.sqrt(max(.06, 1 - (z / .066) ** 2)) + dx
                    d = unit(v3(-s, .42 + rng.normal(0, .12), rng.normal(0, .16)))
                    teeth.append((v3(s * wide, y, z + .004), d, v3(0, 1, 0), rng.uniform(.0150, .0215) * k, rng.uniform(.0066, .0082) * k, rng.uniform(.0, .55) if row == 0 else 1.0))

    raw = {"nest": lambda v: step(1.35, .95, np.hypot(v[:, 0] / .060, (v[:, 2] - .005) / .058)) * step(.030, .045, v[:, 1]),
           "maw": lambda v: step(.045, .034, np.abs(v[:, 0])) * step(.012, .035, v[:, 1])}.get(kind, lambda v: 0 * v[:, 0])
    under = lambda v: step(.016, .032, v[:, 1] - top(v[:, 0], v[:, 2]) + .045) * step(.05, .09, np.abs(v[:, 0]))
    hinge = np.array(MAW[0])
    share = lambda v: (step(.004, .030, v[:, 1]) * step(.085, .045, np.abs(v[:, 0]))) if kind == "maw" else 0 * v[:, 0]

    def ring(v):
        return np.min([np.linalg.norm(v - p, axis=1) / r for p, n, r in holes], 0) if holes else np.full(len(v), 9.0)

    def colour(v, n, cav):
        k = raw(v)
        c = flesh_colour(v, n, cav, .35 * under(v))
        inner = mix(np.broadcast_to(RAW * .95, v.shape), LIVID * .7, .5 + .5 * noise(v, 22, 31, 2))
        if kind == "nest":
            q = ring(v)
            inner = mix(np.broadcast_to(WAX * .85, v.shape), RAW, .45 + .4 * noise(v, 18, 31, 2))
            inner = mix(inner, PUS * 1.1, .7 * bell((q - 1.45) / .16)); inner = mix(inner, RAW * .55, step(1.25, 1.02, q)); inner = mix(inner, BLACK, step(1.02, .85, q))
        if kind == "maw":
            deep = step(.060, .024, v[:, 1]) * step(.036, .024, np.abs(v[:, 0]))
            inner = mix(inner, BLOOD * .5, deep)
            inner = mix(inner, LIVID * 1.0, bell((np.abs(v[:, 0]) - .030) / .006) * .6)
        return mix(c, inner * (.25 + .75 * cav)[:, None], k)
    wet = lambda v, n, c: np.clip(.35 + .6 * raw(v) + .3 * under(v) + .4 * step(.9, .5, c), 0, 1)
    if kind == "tail":                                      # it ends in a puckered hole
        F.cone((0, -.004, .02), (0, -.010, .080), .050, .030, .02)
        F.ball((0, -.010, .100), (.010, .010, .026), .008, True)
    heave = lambda v, n, c: np.clip(.35 * step(.05, .09, np.abs(v[:, 0])) + .8 * raw(v) + .5 * step(-.03, -.05, v[:, 1]), 0, 1) * (1 - .8 * (kind == "maw") * raw(v))
    pucker = (lambda v: .0026 * np.sin(np.arctan2(v[:, 1] + .010, v[:, 0]) * 13) * step(.055, .085, v[:, 2])) if kind == "tail" else (lambda v: 0)
    v, t, n = skin_object(name, F, colour, wet, 0, 0, lambda v, n: flesh_shape(v, n) + pucker(v), push=heave, jaw=lambda v, n, c: share(v), fine=.003)
    for c, r, k in eyes:
        eye(name, c, r, k)
    for q in teeth:
        tooth(name, *q, rng.uniform(.55, 1.05), 1.0)
    if kind == "maw":
        for _ in range(9):
            z, z2 = rng.uniform(-.042, .046, 2) * (1, .3) + (0, 0); z2 += z * .7
            spit(name, v3(.029, .060, z), v3(-.029, .060, z2), 1, 1, .006)
        for _ in range(5):                                  # maggots down there too
            worm(name, v3(rng.uniform(-.008, .008), .022, rng.uniform(-.03, .035)), unit(v3(rng.normal(0, .4), 1, rng.normal(0, .4))), .020, .0028)
    if kind == "tail":
        for _ in range(7):
            a = rng.uniform(0, 6.28)
            worm(name, v3(math.cos(a) * .008, -.010 + math.sin(a) * .008, .080), unit(v3(math.cos(a) * .6, math.sin(a) * .6 - .3, 1)), .022, .0028)
    for _ in range({"plate": 7, "nest": 5, "maw": 3, "tail": 3}[kind]):                       # strays along the flanks
        i = rng.integers(len(v))
        for _ in range(200):
            i = rng.integers(len(v))
            if .070 < abs(v[i][0]) < .100 and -.02 < v[i][1] < .02 and abs(v[i][2]) < .05:
                break
        worm(name, v[i], unit(n[i] + rng.normal(0, .5, 3)), rng.uniform(.011, .017), .0022)
    density = lambda p: step(.05, .08, np.abs(p[:, 0])) * step(-.045, -.01, p[:, 1]) + .10
    stubble(name, v, t, 150, lambda p: density(p) * (1 - raw(p)), lambda p, n: np.stack([np.sign(p[:, 0]) * .6, -.5 + 0 * p[:, 0], .5 + 0 * p[:, 0]], -1), .022, .55,
            lambda p: SHELL * rng.uniform(.4, 1.3, (len(p), 1)))

    # ---- the plate
    rim = bristles_of(name)
    G.ball((0, -.004, .010), (.118, .074, .130), .004)
    G.ball((0, -.012, .012), (.1135, .0745, .16), .003, True)
    jag = np.random.default_rng(len(name) * 7)
    f1, f2 = jag.uniform(60, 90), jag.uniform(150, 210)
    rear = lambda x: .070 + .005 * np.cos(x * 28) + .0035 * np.sin(x * f1 + 1) + .0016 * np.sin(x * f2) - .010 * np.exp(-((x - jag_x) / .010) ** 2)
    jag_x = jag.uniform(-.06, .06)
    if kind == "tail":
        rear = lambda x: .050 - .10 * np.abs(x) + .003 * np.sin(x * 160)
    cut(G, lambda x, y, z: z - rear(x))
    cut(G, lambda x, y, z: -.062 - .15 * np.abs(x) - z)
    cut(G, lambda x, y, z: .010 + .0025 * np.sin(z * 130 + np.sign(x)) - y)                    # the lower rim, wavy
    if kind == "nest":                                      # eaten away round the holes
        cut(G, lambda x, y, z: 1 * (.052 * (1 + .10 * np.sin(np.arctan2(z - .005, x) * 5 + 1) + .07 * np.sin(np.arctan2(z - .005, x) * 11)) - np.hypot(x, z - .005)))
    if kind == "maw":
        cut(G, lambda x, y, z: .041 * np.sqrt(np.clip(1 - ((z - .004) / .090) ** 2, .0, 1)) + .0020 * np.sin(z * 210 + 2 * np.sign(x)) - np.abs(x))
    for s in (1, -1):
        G.cone((s * .108, .014, .040), (s * .128, .010, .074), .0060, .0008, .006)               # a thorn at each rear corner
        if kind in ("plate", "tail"):
            G.cone((s * .030, .066, -.05), (s * .040, .062, .066), .0030, .0036, .010)            # two keels
    if kind == "plate":                                     # a row of vertebrae breaks through
        for z in (-.034, .010, .054):
            G.ball((0, .070, z), (.0085, .0075, .0120), .010); G.cone((0, .073, z), (0, .087, z + .016), .0046, .0012, .006)

    def horn(v, n, cav):
        edge = np.maximum(step(.046, .070, v[:, 2]), step(.030, .012, v[:, 1]))
        c = mix(np.broadcast_to(HORN, v.shape), RUST * 1.0, .30 + .30 * noise(v, 11, 3, 2))
        c = mix(c, v3(.115, .030, .010), edge * .75)                                          # thin horn at the rims lets the red through
        c = mix(c, BONE * .55, bell(v[:, 0] / .007) * step(.071, .080, v[:, 1]) * (kind == "plate"))
        c = mix(c, BLACK, .8 * lines(v, 13, 41, .06))
        c = mix(c, PUS * .30, .40 * step(.9, 1.5, noise(v, 34, 45, 2)))                            # crusts
        return c * (.45 + .55 * cav)[:, None] * (1 + .25 * noise(v, 70, 8))[:, None]

    def ridges(v, n):
        up = step(.0, .5, n[:, 1])
        d = -.0016 * lines(v, 13, 41, .06) + .0010 * noise(v, 40, 42, 2)
        d += .0008 * np.sin(v[:, 2] * 520 + 5 * noise(v, 12, 43) + 400 * v[:, 0] ** 2) * up * step(-.02, .03, v[:, 2])     # growth lines
        return d - .0018 * np.clip(noise(v, 75, 44) - .8, 0, 1)
    whole = G.d.copy()
    for half in ((1, -1) if kind == "maw" else (0,)):        # two pieces: one mesh keeps only the biggest
        G.d = whole.copy()
        if half:
            cut(G, lambda x, y, z: .002 - half * x + 0 * y + 0 * z)
        pv, pt, pn = skin_object(name, G, horn, lambda v, n, c: .62 + .25 * noise(v, 20, 47), 1.0, 0, ridges, jaw=lambda v, n, c: (kind == "maw") * np.ones(len(v)), fine=.002)
        rim(pv, pt, 55 if half else 110)


def bristles_of(name):
    # stiff bristles along the rear rim
    return lambda pv, pt, m: stubble(name, pv, pt, m, lambda p: step(.045, .066, p[:, 2]) + .5 * step(.030, .014, p[:, 1]), lambda p, n: np.stack([np.sign(p[:, 0]) * .3, 0 * p[:, 0] - .1, 1 + 0 * p[:, 0]], -1),
            .020, .35, lambda p: RUST * rng.uniform(.4, 1.6, (len(p), 1)))


# ==================================================================== limbs
def digit(name, L, pts, rad, joints, tip):
    """A finger along +X. joints: where the knuckles are; tip: ends in a nail."""
    pts = np.array(pts, float)
    F = Field((-.03, -.045, -.035), (L + .03, .045, .035), .0016)
    F.chain(pts, rad, .006)
    for x, y, r in joints:
        F.ball((x, y + .001, 0), (r * 1.15, r * 1.02, r), .005)
        F.ball((x, y + r * .75, 0), (r * .75, r * .45, r * .55), .004)                            # bone under thin skin
    for s in (1, -1):
        F.chain([(.01, rad[0] * .7, s * .004), (L * .5, pts[len(pts) // 2][1] + rad[1] * .75, s * .003), (L * .92, pts[-1][1] + rad[-1] * .5, s * .002)], [.0022, .0018, .0012], .005)     # tendons
    near = lambda v: np.max([bell((v[:, 0] - x) / (r * .95)) for x, y, r in joints], 0)

    def colour(v, n, cav):
        x = v[:, 0] / L
        c = mix(np.broadcast_to(WAX * .95, v.shape), LIVID * 1.1, .30 + .45 * noise(v, 24, 5, 2))
        c = mix(c, v3(.040, .030, .016), .75 * step(.1, 1.1, noise(v, 17, 31, 3)))                   # dirt
        c = mix(c, RAW * .9, .85 * near(v) * step(-.2, .6, n[:, 1]))
        c = mix(c, LIVID * .5, .65 * lines(v, 26, 8))
        if tip:
            c = mix(c, BLACK * 2.5 + LIVID * .12, step(.22, .80, x + .08 * noise(v, 22, 9)) * .96)                  # dead from the tip up
        else:
            c = mix(c, LIVID * .6, step(.18, .0, x) * .6)
        return c * (.30 + .70 * cav)[:, None] * (1 + .15 * noise(v, 90, 4))[:, None]

    def shape(v, n):
        w = near(v) * step(-.3, .4, n[:, 1])
        d = -.0021 * w * bell(np.sin((v[:, 0] + .0012 * noise(v, 60, 3)) * 1050) * 1.3)                      # wrinkles over the knuckles
        d -= .0006 * step(.3, -.4, n[:, 1]) * bell(np.sin((v[:, 0]) * 420) * 2)
        return d + .0004 * noise(v, 110, 7, 2) + .0006 * lines(v, 26, 8)
    v, t, n = skin_object(name, F, colour, lambda v, n, c: .30 + .3 * near(v), .05, 0, shape, fine=.002)
    stubble(name, v, t, 85, lambda p: step(-.4, .3, p[:, 1] / .01) + .15, lambda p, n: flat(p, (1, .1, 0)), .019, .55, lambda p: SHELL * rng.uniform(.4, 1.3, (len(p), 1)))
    if tip:                                                 # a long cracked nail to walk on
        d = unit(pts[-1] - pts[-2]); u = np.linspace(0, 1, 12)[:, None]; up = v3(-d[1], d[0], 0)
        path = pts[-1] - d * .010 + up * .0028 + d * .044 * u - up * (.013 * u ** 2)
        nv, nt, nn, (w, a) = tube(path, np.interp(u[:, 0], [0, .1, .6, .9, 1], [.0050, .0058, .0046, .0022, .0004]), 12, .55, (0, 0, 1), lambda u, a: 1 + .06 * np.sin(a * 6 + u * 5))
        c = mix(np.broadcast_to(BONE * .42, nv.shape), BLACK * 2, step(.25, 1.0, w + .35 * noise(nv, 70, 3)) * .85)
        c = mix(c, BLOOD * 1.5, step(.22, .05, w) * .8)
        add(name, "Skin", nv, nt, nn, np.clip(c, .002, 1), (.7, .8))


def limbs():
    digit("Femur", .150, [(0, 0, 0), (.045, .007, 0), (.105, .006, 0), (.150, 0, 0)], [.0165, .0128, .0112, .0125], [(.150, 0, .0142), (.004, 0, .0165)], False)
    digit("Tibia", .172, [(0, 0, 0), (.035, .006, 0), (.088, .006, 0), (.130, .003, 0), (.172, -.006, 0)], [.0125, .0104, .0108, .0086, .0066], [(.088, .006, .0116)], True)
    # ---- poison claw: runs along -Z and closes towards +X (the left one is mirrored in the game)
    F = Field((-.05, -.05, -.21), (.075, .05, .045), .0019)
    a = [(0, 0, .02), (-.014, 0, -.030), (-.014, -.002, -.072)]
    F.chain(a, [.026, .0275, .0200], .012)
    F.ball((-.012, .004, -.072), (.0195, .018, .012), .006)
    hook = [v3(-.014 + .062 * u ** 2.0, -.004 - .010 * u, -.074 - .112 * math.sin(u * 1.45)) for u in np.linspace(0, 1, 11)]
    F.chain(hook, list(.0150 * (1 - np.linspace(0, 1, 11)) ** .75 + .0011), .004)
    for i in range(4):
        F.cone((.004 + .003 * i, -.002, -.050 - .015 * i), (.019 + .002 * i, -.004, -.056 - .014 * i), .0048, .0010, .004)       # knobs along the inner edge

    def colour(v, n, cav):
        d = -v[:, 2]
        c = mix(flesh_colour(v + 3, n, cav), HORN * 1.2, step(.012, .045, d + .010 * noise(v, 26, 3)))
        c = mix(c, v3(.120, .022, .008), .55 * bell((d - .085) / .030) + .25 * noise(v, 20, 4))
        return mix(c, BLACK * 1.5, step(.11, .16, d)) * (.45 + .55 * cav)[:, None]
    v, t, n = skin_object("Claw", F, colour, .85, lambda v, n, c: step(.012, .045, -v[:, 2]), 0, lambda v, n: .0008 * noise(v, 45, 2, 2) - .0010 * lines(v, 16, 6, .06), fine=.002)
    stubble("Claw", v, t, 110, lambda p: step(-.085, -.05, p[:, 2]), lambda p, n: flat(p, (0, -.2, -1)), .018, .55, lambda p: RUST * rng.uniform(.4, 1.4, (len(p), 1)))
    tipp = hook[-1]
    spit("Claw", tipp, tipp + v3(.002, -.034, 0), 0, 0, 0)
    # ---- one link of a feeler: four beads, along -Z, 0.062 long
    ts = np.linspace(0, 1, 41)
    path = np.stack([0 * ts, 0 * ts, .004 - .070 * ts], -1)
    v, t, n, (u, a) = tube(path, np.interp(ts, [0, 1], [.0074, .0066]), 14, 1.0, (1, 0, 0), lambda u, a: .72 + .28 * np.abs(np.sin(u * math.pi * 4)) ** .55 + .03 * np.sin(a * 3 + u * 9))
    bead = np.abs(np.sin(u * math.pi * 4))
    c = mix(np.broadcast_to(RAW * .75, v.shape), WAX * .55, step(.4, 1, bead) * .7) * (1 + .3 * noise(v, 120, 4, 2))[:, None]
    c = mix(c, LIVID * .4, .6 * lines(v, 40, 8))
    add("Feeler", "Skin", v, t, n, np.clip(c, .002, 1), (.8, .15), (0, .1), .45 + .55 * bead)
    stubble("Feeler", v, t, 90, None, lambda p, n: flat(p, (0, 0, -1)), .010, .65, lambda p: SHELL * rng.uniform(.6, 1.6, (len(p), 1)))


# ==================================================================== head
def head():
    hinge, pitch, shift = JAW3

    def J(p):
        """A point of the lower jaw, moved from the shut to the open mouth."""
        q = np.array(p, float); q[1:] -= hinge[1:]
        q = turn("x", -pitch) @ q
        q[1:] += hinge[1:]
        return q + shift

    def shut(p):
        q = p - shift; q[:, 1:] -= hinge[1:]
        q = q @ turn("x", pitch).T; q[:, 1:] += hinge[1:]
        return q

    def share(p):
        a = np.degrees(np.arctan2(-(p[..., 1] - hinge[1]), -(p[..., 2] - hinge[2])))
        a = np.where(a < -90, a + 360, a)
        return step(15, 46, a) * step(165, 118, a)

    F = Field((-.125, -.245, -.185), (.125, .165, .160), .0018)
    F.ball((0, .055, .022), (.071, .076, .104), .02)                                        # a long bald skull
    F.ball((0, .064, -.036), (.055, .046, .050), .025)
    F.ball((0, .000, -.034), (.050, .056, .050), .025)
    F.ball((0, -.028, .050), (.056, .052, .066), .03)
    F.cone((0, -.004, .06), (0, -.010, .107), .052, .044, .03)                                 # the neck runs back into the body, and is round at its end: it shows when the head turns
    for s in (1, -1):
        F.ball((s * .091, .034, -.046), (.024, .038, .036), .014, True)
        F.cone((s * .010, .047, -.088), (s * .053, .050, -.066), .0105, .0085, .012)                # brow
        F.chain([(s * .036, -.008, -.080), (s * .060, -.006, -.058), (s * .072, .004, -.010)], [.0120, .0105, .0060], .010)
        F.ball((s * .063, -.042, -.040), (.014, .028, .032), .012, True)                          # hollow cheeks
    F.ball((0, -.026, -.064), (.036, .021, .036), .016)
    E = [v3(s * .0345, .0225, -.0760) for s in (1, -1)]
    for c in E:                                                                       # torn sockets, a bulge of meat round the root of the feeler
        s = np.sign(c[0])
        F.ball(c + v3(0, .001, -.012), (.0235, .0195, .026), .008, True)
        F.ball(c + v3(0, 0, .010), (.0170, .0150, .0130), .006)
        for a in np.arange(9) / 9 * 6.28 + .3:                                               # flaps of what was the lid
            d = v3(math.cos(a), math.sin(a) * .85, 0)
            F.cone(c + d * .021 + v3(0, 0, -.004), c + d * .0135 + v3(0, 0, -.004 - rng.uniform(.002, .009)), .0036, .0016, .004)
    F.cone((0, .034, -.088), (0, .025, -.096), .0062, .0050, .008)                            # the nose has rotted off to the bone
    for s in (1, -1):
        F.cone((s * .0042, .014, -.112), (s * .0085, -.008, -.100), .0048, .0072, .004, True)
        e, R = v3(s * .0715, .002, .018), turn("y", s * .45) @ turn("x", -.2)                          # ears, melted on
        F.ball(e, (.0060, .024, .0150), .008, R=R); F.ball(e + v3(s * .0060, .002, -.003), (.0045, .0150, .0085), .004, True, R)
    gum = lambda a, r=.034, d=.040, y=-.043: v3(math.sin(a) * r, y, -.061 - d * math.cos(a))
    low = lambda a, r=.032, d=.040, y=-.074: v3(math.sin(a) * r, y, -.055 - d * math.cos(a))
    arc = np.linspace(-1.5, 1.5, 15)
    F.cone((0, .012, -.092), (0, -.010, -.099), .0015, .0014, .002)
    F.ball((0, -.066, -.050), (.042, .033, .037), .010, True)
    F.chain([(0, -.062, -.045), (0, -.058, .0), (0, -.045, .045)], [.028, .024, .016], .012, True)
    F.chain([gum(a, .042, .046, -.0320) for a in arc], [.0052] * 15, .006)
    F.chain([gum(a) + v3(0, .004, .003) for a in arc], [.0064] * 15, .006)
    for s in (1, -1):
        F.chain([J((s * .060, -.016, .010)), J((s * .056, -.062, .002)), J((s * .036, -.090, -.050)), J((s * .013, -.104, -.084))], [.0105, .0110, .0100, .0110], .012)
        for x, z, x2, z2, r in ((.066, -.012, .057, -.004, .0080), (.063, -.028, .054, -.016, .0060), (.060, -.042, .050, -.030, .0040)):
            F.cone((s * x, -.012, z), J((s * x2, -.070, z2)), r, r, .010)
        for k in range(7):                                                            # the cheek torn into strings
            z = -.050 - .0055 * k
            a, b = v3(s * (.056 - .0022 * k), -.022, z), J((s * (.046 - .0026 * k), -.078, z + .010))
            m = (a + b) / 2 + v3(s * rng.uniform(-.004, .004), 0, rng.uniform(0, .006)); r = rng.uniform(.0010, .0022)
            F.chain([a, a * .7 + m * .3, m, b * .7 + m * .3, b], [r * 2.6, r * 1.2, r * .75, r * 1.2, r * 2.6], .005)
    F.chain([J(low(a) + v3(0, -.004, .002)) for a in arc], [.0070] * 15, .007)
    F.chain([J(low(a, .037, .046, -.083)) for a in arc], [.0058] * 15, .008)
    F.ball(J((0, -.108, -.084)), (.017, .012, .011), .010)
    F.ball(J((0, -.094, -.046)), (.034, .008, .036), .010)
    base = F.d.copy()

    def inside(p):
        q = shut(p); s = np.abs(p[:, 0])
        roof = step(1.0, .86, np.hypot(s / .034, (p[:, 2] + .061) / .042)) * step(-.034, -.041, p[:, 1])
        floor = step(1.0, .84, np.hypot(q[:, 0] / .032, (q[:, 2] + .055) / .042)) * step(-.092, -.085, q[:, 1]) * step(.35, .75, share(p))
        throat = step(.052, .038, np.linalg.norm((p - (0, -.060, -.018)) * (1, 1, .62), axis=1)) * step(-.030, -.040, p[:, 1])
        return np.maximum(np.maximum(roof, floor), throat) * step(.054, .046, s)
    gums = lambda p: np.min([np.linalg.norm(p - q, axis=1) for a in arc for q in (gum(a) + v3(0, .003, .002), J(low(a) + v3(0, -.003, .002)))], 0)
    socket = lambda p: np.min([np.linalg.norm((p - c) * (1, 1.15, .8), axis=1) for c in E], 0)
    crease = lambda p: np.maximum(lines(p * (1, 2.2, 1), 17, 31, .12), .8 * lines(p * (1.8, 1, 1.8), 24, 33, .12))

    scalp = lambda p: step(.060, .100, p[:, 1]) * step(-.075, -.02, p[:, 2]) * step(.12, .07, p[:, 2]) * step(-.35, .3, noise(p, 16, 81))

    def shape(p, n):
        x, y, z = p.T; ins = inside(p)
        d = .0013 * lines(p, 12, 71, .10) + .0004 * noise(p, 55, 11, 3) + .0004 * noise(p, 160, 13)
        d -= .0013 * step(-.04, -.085, z) * step(.052, .064, y) * step(.115, .090, y) * bell(np.sin((y + 1.5 * x * x + .0042 * noise(p, 13, 4)) * 400) * 1.6) * np.clip(.6 + .7 * noise(p, 16, 61), 0, 1.3)
        d -= .0014 * bell(np.sin(np.arctan2(y - .0225, np.abs(x) - .0345) * 11) * 1.4) * step(.018, .024, socket(p)) * step(.046, .030, socket(p))          # skin drawn towards the sockets
        d -= .0015 * step(-.05, -.09, z) * bell(np.sin(x * 330 + 2.5 * noise(p, 18, 6)) * 1.3) * step(.013, .005, np.abs(y + .030)) * step(.046, .036, np.abs(x))
        d -= .0010 * share(p) * bell(np.sin((y * .7 + z * .5 + .0018 * noise(p, 25, 9)) * 620) * 1.4) * (1 - ins)
        return d - .0012 * crease(p) * (1 - ins) + .0040 * np.clip(noise(p, 30, 15) - 1.0, 0, 1)

    def colour(p, n, cav):
        x, y, z = p.T; ins, so, g, w = inside(p), socket(p), gums(p), share(p)
        c = mix(np.broadcast_to(PALE * 1.0, p.shape), WAX * .8, .5 + .4 * noise(p, 9, 2, 3))
        c = mix(c, LIVID * 1.3, .28 + .35 * noise(p, 15, 3, 2))
        c = mix(c, LIVID * .7, .75 * lines(p, 12, 71, .10))
        c = mix(c, LIVID * .55, .85 * step(.040, .024, so)); c = mix(c, RAW * .9, step(.0255, .0205, so)); c = mix(c, BLOOD * .8, step(.0185, .0140, so) * .7)
        run = bell((np.abs(x) - .034 - .004 * np.sin(y * 130 + 2 * np.sign(x))) / .0052) * step(.014, .0, y) * step(-.085, -.02, y) * step(.0, -.04, z)
        c = mix(c, BLOOD * .55, run * .9)
        c = mix(c, BLOOD * .9, step(.034, .008, g + .008 * noise(p, 28, 3, 2)) * .65)
        c = mix(c, LIVID * .55, step(.0155, .0110, g) * .8); c = mix(c, RAW * 1.1, step(.0098, .0068, g) * .9)
        c = mix(c, BLOOD * .8, ins); c = mix(c, BLACK * .6, ins * step(-.060, -.030, z))
        c = mix(c, BLACK, .95 * step(.0125, .0060, np.linalg.norm((np.abs(p) - (.0062, 0, 0)) * (1, 0, 0) + (p - (0, .002, 0)) * (0, .55, 0), axis=1)) * step(-.080, -.088, z))
        c = mix(c, RAW * .9, .8 * step(.15, .5, w) * step(.95, .6, w) * step(-.030, -.042, z))
        c = mix(c, LIVID * .55, crease(p) * .40 * (1 - ins)); c = mix(c, PUS * .5, .45 * step(.5, 1.2, noise(p, 14, 44, 2)))
        c = mix(c, LIVID * .7, .6 * step(.05, .12, z)); c = mix(c, LIVID * .45, .75 * scalp(p))
        return c * (.14 + .86 * cav ** 1.5)[:, None] * (1 + .12 * noise(p, 90, 4))[:, None]
    wet = lambda p, n, c: np.clip(.28 + .8 * step(.018, .009, gums(p)) + inside(p) + .8 * step(.028, .020, socket(p)), 0, 1)
    v, t, n = skin_object("Head", F, colour, wet, 0, 0, shape, push=lambda p, n, c: .8 * step(.030, .018, socket(p)), jaw=lambda p, n, c: share(p), fine=.0022)
    F.d = base
    for i, a in enumerate(np.linspace(-1.44, 1.44, 14)):                                         # long loose teeth, the gums have gone back
        o = unit(v3(math.sin(a), 0, -math.cos(a) * .9)); m = abs(a) / 1.5
        for upper in (True, False):
            if rng.random() < .12:
                continue
            L = rng.uniform(.014, .021) * (1 - .25 * m); wd = .0076 - .0010 * m; sharp = 1.0 if .28 < m < .42 else rng.uniform(0, .4)
            d = unit(v3(rng.normal(0, .16), -1 if upper else 1, rng.normal(0, .12)) + o * rng.uniform(0, .25)); tint = rng.uniform(.5, 1.05)
            r = (gum if upper else low)(a) + o * .0012
            if upper:
                tooth("Head", r, d, o, L, wd, sharp, tint, share(r[None])[0])
            else:
                p0 = J(r); tooth("Head", p0, unit(J(r + d * .01) - p0), unit(J(r + o * .01) - p0), L * .92, wd * .92, sharp, tint, 1.0)
    for _ in range(12):
        a = rng.uniform(-1.3, 1.3); p = gum(a) - (0, .012, .002)
        spit("Head", p, J(low(a + rng.normal(0, .12)) + v3(0, .010, 0)), share(p[None])[0], 1.0, .001)
    for c in E:
        for _ in range(4):                                                             # maggots in the sockets
            a = rng.uniform(0, 6.28)
            worm("Head", c + v3(math.cos(a) * .015, math.sin(a) * .013, -.002), unit(v3(math.cos(a) * .5, math.sin(a) * .5, -1)), rng.uniform(.012, .018), .0024)

    # ---- sparse long wet hair
    G = Field(F.lo, F.lo + (F.n - 1) * F.h, F.h * 2); G.d = F.d[::2, ::2, ::2].copy(); G.n = np.array(G.d.shape)
    stubble("Head", v, t, 160, lambda p: (.05 + scalp(p)) * step(.030, .036, socket(p)) * step(.05, .0, share(p)) * step(.012, .018, gums(p)), lambda p, n: flat(p, (0, -.3, 1)), .016, .5,
            lambda p: SHELL * rng.uniform(.4, 1.3, (len(p), 1)))
    for obj, k, wide in (("HeadHair", 1.0, 1.0), ("HeadHairFar", .35, 2.0)):
        m, S = int(420 * k), 13
        p, nn = scatter(v, t, m, scalp)
        L = rng.uniform(.12, .30, m); seg = L / (S - 1)
        d = unit(np.stack([p[:, 0] * 12 + rng.normal(0, .3, m), .1 + 0 * L, .1 + rng.normal(0, .3, m)], -1))
        path, hang, free, sway = [p - nn * .001], [np.zeros(m)], np.zeros(m), rng.normal(0, .16, (m, 3)) * (1, 0, 1)
        for i in range(1, S):
            nn = G.normal(p, .006); near = step(.030, .004, G.at(p))[:, None]
            d = unit(d * .55 + v3(0, -1, 0) * (.62 - .20 * near) + sway * .35)
            d = unit(d - nn * np.minimum((d * nn).sum(1, keepdims=True), 0) * near)
            q = p + d * seg[:, None]
            q = q + G.normal(q, .006) * np.clip(.0025 + .004 * rng.random(m) - G.at(q), 0, .02)[:, None]
            free = free + np.linalg.norm(q - p, axis=1) * step(.004, .020, G.at(q)) * step(.03, -.03, q[:, 1])
            p = q; path.append(p); hang.append(free)
        path = np.stack(path, 1)
        ribbons(obj, path, unit(path[:, 3] - v3(0, .04, .01)), .0070 * wide * rng.uniform(.5, 1.6, m), SHELL * .8 * rng.uniform(.4, 1.8, (m, 1)), pick([4, 5, 7, 7, 3], m), .15, np.stack(hang, 1))

    # ---- fingers that hold on to the lips from inside
    H = Field((-.075, -.185, -.165), (.075, .005, .01), .0016)
    nails, along = [], []
    for s in (1, -1):
        for k in range(3):                                                             # over the lower lip and down the chin
            a = s * ((.10, .52, .98) if s > 0 else (.30, .74, 1.12))[k]
            lip = J(low(a, .037, .050, -.066)); dn = unit(J(low(a * 1.12, .040, .050, -.105)) - lip); o = unit(v3(math.sin(a), 0, -math.cos(a)))
            L = ((1.0, 1.12, .86) if s > 0 else (.80, 1.05, .72))[k]
            root = v3(s * (.004 + .007 * k), -.072, -.020)
            pts = [root, lip * .55 + root * .45 + v3(0, .012, 0), lip + v3(0, .0085, 0) + o * .003, lip + dn * .023 * L + o * (.0125 + .003 * (k % 2)), lip + dn * .049 * L + o * .0060]
            nails.append((pts[-1], unit(pts[-1] - pts[-2]), o, 1.0)); along.append((pts, 1))
        for k in range(2):                                                             # and round the corners of the mouth
            y = -.052 + .013 * k
            pts = [v3(s * .012, -.056, -.022), v3(s * .036, y - .004, -.056), v3(s * .056, y, -.068), v3(s * .072, y + .006, -.050), v3(s * .074, y + .012, -.030)]
            nails.append((pts[-1], unit(pts[-1] - pts[-2]), v3(s, 0, 0), 0.0)); along.append((pts, 0))
    for pts, j in along:
        H.chain(pts, [.0072, .0066, .0060, .0053, .0042], .0012)
        H.ball(pts[2], .0072, .002); H.ball(pts[3], .0066, .002)
    ends = np.array([q[0] for q in nails]); knuckles = np.array([p for pts, _ in along for p in pts[2:4]])
    dist = lambda v, P: np.min(np.linalg.norm(v[:, None] - P[None], axis=2), 1)

    def own(v, n, c):
        """The lower ones go with the jaw, the more the nearer they are to the lip."""
        best, val = np.full(len(v), 9.0), np.zeros(len(v))
        for pts, j in along:
            for a, b, u0 in zip(pts[:-1], pts[1:], range(4)):
                q = b - a; u = np.clip(((v - a) @ q) / (q @ q), 0, 1); d = np.linalg.norm(v - a - u[:, None] * q, axis=1)
                w = j * np.clip((u0 + u) / 1.8, 0, 1); val = np.where(d < best, w, val); best = np.minimum(best, d)
        return val

    def tint(v, n, cav):
        c = mix(np.broadcast_to(WAX * 1.05, v.shape), LIVID * 1.3, .25 + .35 * noise(v, 30, 5, 2))
        c = mix(c, RAW * .8, .5 * step(.010, .005, dist(v, knuckles))); c = mix(c, LIVID * .4, .85 * step(.018, .004, dist(v, ends)))
        c = mix(c, BLOOD * .7, step(-.075, -.045, v[:, 2]) * .85 + .30 * step(.3, 1, noise(v, 26, 12)))
        return c * (.30 + .70 * cav)[:, None]
    hv, ht, hn = skin_object("Fingers", H, tint, .75, .05, 0, lambda v, n: -.0009 * bell(np.sin(dist(v, knuckles) * 1500) * 1.4) * step(.012, .006, dist(v, knuckles)) + .0003 * noise(v, 130, 3, 2), jaw=own, fine=.002)
    for p, d, o, j in nails:
        q = np.array([p - d * .006 + o * .0032, p + d * .003 + o * .0034, p + d * .011 + o * .0012])
        sv, st, sn, _ = tube(q, [.0034, .0038, .0018], 10, .40, unit(np.cross(d, o)))
        add("Fingers", "Skin", sv, st, sn, BONE * .50, (.8, .6), (j, 0))


if __name__ == "__main__":
    if PART == "body":
        for name, kind in (("Plate", "plate"), ("Nest", "nest"), ("Maw", "maw"), ("Tail", "tail")):
            segment(name, kind)
    elif PART == "limbs":
        limbs()
    else:
        head()
    export(os.path.join(OUT, PART + ".glb"))
