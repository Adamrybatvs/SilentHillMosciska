"""Build Granda, Marian's dog: a tricolour shepherd mongrel with a long wavy coat, after three photographs.
Run:
    blender -b --factory-startup -P build_granda.py

Writes godot/characters/granda/granda.glb   skinned body, head, ears, coat of hair cards, eyes, nose, tongue
       godot/characters/granda/fur.png      four tufts of hair (grey = shade of a hair, alpha)
       godot/characters/granda/fuzz.png     the same for the short hair of face and legs: single fine hairs
       godot/characters/granda/strands.png  tile of short combed hair on the skin (normal in RG, shade in B)
       godot/characters/granda/eye.png      amber iris
granda.gd poses the bones and picks the materials by name; fur.gdshader draws the coat.

The body is one signed distance field (smooth union of tapered capsules, ellipsoids and a lofted trunk)
turned into a mesh. The same field guides the hairs: each card starts on the skin and is walked over the
surface along `flow()`, held at its own height above the skin, so that the coat lies like a combed coat.
Metres, Z up, she looks along -Y (+Z in Godot). Colours are linear.
"""
import bpy, math, os
import numpy as np
import openvdb

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "godot", "characters", "granda")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(2017)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

BLACK = np.array([.0175, .0160, .0160])
WHITE = np.array([.66, .63, .575])
TAN = np.array([.47, .225, .095])
GREY = np.array([.20, .19, .18])
HEAD = np.array([0, -.412, .628])                 # head joint; head space is (x, forward, up) from here
EYE = np.array([.0350, .1120, .0325])             # in head space
EYE_R = .0128


def v3(*a):
    return np.array(a, dtype=float)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t)[..., None]
    return a * (1 - t) + b * t


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def to_head(p):
    return np.stack([p[..., 0], HEAD[1] - p[..., 1], p[..., 2] - HEAD[2]], -1)


# ==================================================================== the skeleton
BONES = {   # name: (parent, joint, end, reach of the muscle round it)
    "Hips": (None, (0, .27, .465), (0, .40, .46), .10),
    "Spine": ("Hips", (0, .17, .465), (0, .02, .455), .115),
    "Chest": ("Spine", (0, .02, .455), (0, -.23, .44), .125),
    "Neck": ("Chest", (0, -.225, .475), (0, -.385, .60), .085),
    "Head": ("Neck", tuple(HEAD), (0, -.635, .628), .07),
    "Jaw": ("Head", (0, HEAD[1] - .058, HEAD[2] - .018), (0, HEAD[1] - .2, HEAD[2] - .03), .001),
    "Tail1": ("Hips", (0, .385, .485), (0, .455, .425), .035),
    "Tail2": ("Tail1", (0, .455, .425), (0, .505, .335), .028),
    "Tail3": ("Tail2", (0, .505, .335), (0, .555, .255), .024),
    "Tail4": ("Tail3", (0, .555, .255), (0, .625, .205), .02),
}
for s, k in ((1, "L"), (-1, "R")):
    BONES.update({
        "Ear" + k: ("Head", (s * .048, HEAD[1] - .030, HEAD[2] + .076), (s * .1, HEAD[1] - .04, HEAD[2] + .03), .001),
        "Fore" + k: ("Chest", (s * .083, -.205, .385), (s * .090, -.180, .275), .05),
        "Arm" + k: ("Fore" + k, (s * .090, -.180, .275), (s * .088, -.205, .095), .032),
        "Paw" + k: ("Arm" + k, (s * .088, -.205, .095), (s * .088, -.245, .02), .03),
        "Thigh" + k: ("Hips", (s * .078, .285, .425), (s * .094, .205, .275), .065),
        "Shank" + k: ("Thigh" + k, (s * .094, .205, .275), (s * .088, .372, .15), .036),
        "Foot" + k: ("Shank" + k, (s * .088, .372, .15), (s * .088, .335, .02), .03),
    })
NAMES = list(BONES)
SKIN_BONES = [n for n in NAMES if n not in ("Jaw", "EarL", "EarR")]


def weights(p):
    """(points, bones), rows sum to 1, four bones at most."""
    w = np.zeros((len(p), len(NAMES)))
    for n in SKIN_BONES:
        _, a, b, r = BONES[n]
        a, b = v3(*a), v3(*b)
        t = np.clip(((p - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
        d = np.linalg.norm(p - a - t[:, None] * (b - a), axis=1) / r
        w[:, NAMES.index(n)] = 1 / (d * d + .03) ** 3
        if n[-1] in "LR":
            w[:, NAMES.index(n)] *= step(.0, .05, p[:, 0] * (1 if n[-1] == "L" else -1))
    head = step(-.035, .035, to_head(p)[:, 1]) * step(-.10, -.03, to_head(p)[:, 2])
    i = NAMES.index("Head")
    rest = w.copy(); rest[:, i] = 0
    rest /= rest.sum(1, keepdims=True)
    w = rest * (1 - head[:, None]); w[:, i] = head
    low = np.sort(w, axis=1)[:, -5][:, None]
    w = np.where(w <= low, 0, w)
    w[w < .02] = 0
    return w / w.sum(1, keepdims=True)


# ==================================================================== the distance field
class Field:
    def __init__(self, lo, hi, h):
        self.lo, self.h = np.array(lo, float), h
        self.n = np.ceil((np.array(hi) - self.lo) / h).astype(int) + 1
        self.d = np.full(self.n, .06, np.float32)

    def region(self, lo, hi, pad=.05):
        a = np.clip(np.floor((np.array(lo) - pad - self.lo) / self.h).astype(int), 0, self.n)
        b = np.clip(np.ceil((np.array(hi) + pad - self.lo) / self.h).astype(int) + 1, 0, self.n)
        s = tuple(slice(i, j) for i, j in zip(a, b))
        axes = [np.arange(i, j) * self.h + o for i, j, o in zip(a, b, self.lo)]
        return s, np.meshgrid(*axes, indexing="ij", sparse=True)

    def join(self, s, d, k):
        old = self.d[s]
        h = np.clip(k - np.abs(old - d), 0, None) / k
        self.d[s] = np.minimum(old, d) - h * h * k / 4

    def carve(self, s, d, k=.004):                       # d < 0 is taken away
        old = self.d[s]; d = -d
        h = np.clip(k - np.abs(old - d), 0, None) / k
        self.d[s] = np.maximum(old, d) + h * h * k / 4

    def cone(self, a, b, ra, rb, k=.03, sx=1.0):
        a, b = np.array(a, float), np.array(b, float); r = max(ra, rb)
        s, (x, y, z) = self.region(np.minimum(a, b) - r, np.maximum(a, b) + r)
        q = b - a
        t = np.clip(((x - a[0]) * q[0] + (y - a[1]) * q[1] + (z - a[2]) * q[2]) / (q @ q), 0, 1)
        d = np.sqrt(((x - a[0] - t * q[0]) / sx) ** 2 + (y - a[1] - t * q[1]) ** 2 + (z - a[2] - t * q[2]) ** 2)
        self.join(s, d - (ra + (rb - ra) * t), k)

    def ball(self, c, r, k=.03, carve=False, tilt=0.0):
        """Ellipsoid; tilt turns it about X."""
        c, r = np.array(c, float), np.array(r, float) * np.ones(3)
        s, (x, y, z) = self.region(c - r.max(), c + r.max())
        ct, st = math.cos(tilt), math.sin(tilt)
        u, y0, z0 = x - c[0], y - c[1], z - c[2]
        v, w = y0 * ct + z0 * st, z0 * ct - y0 * st
        k0 = np.sqrt((u / r[0]) ** 2 + (v / r[1]) ** 2 + (w / r[2]) ** 2)
        k1 = np.sqrt((u / r[0] ** 2) ** 2 + (v / r[1] ** 2) ** 2 + (w / r[2] ** 2) ** 2)
        d = k0 * (k0 - 1) / np.maximum(k1, 1e-6)
        (self.carve if carve else self.join)(s, d, k)

    def loft(self, rows, k=.03, square=2.0):
        """Superelliptic sections (y, z centre, half width, half height above, below) along Y."""
        rows = np.array(sorted(rows), float)
        lo = [-rows[:, 2].max(), rows[0, 0], (rows[:, 1] - rows[:, 4]).min()]
        hi = [rows[:, 2].max(), rows[-1, 0], (rows[:, 1] + rows[:, 3]).max()]
        s, (x, y, z) = self.region(lo, hi)
        yy = np.linspace(rows[0, 0], rows[-1, 0], 200)
        soft = np.hanning(25); soft /= soft.sum()
        c = [np.interp(y, yy, np.convolve(np.pad(np.interp(yy, rows[:, 0], rows[:, j]), 12, mode="reflect", reflect_type="odd"), soft, "valid"))
             for j in (1, 2, 3, 4)]
        dz = z - c[0]
        hh = np.where(dz > 0, c[2], c[3])
        q = (np.abs(x / c[1]) ** square + np.abs(dz / hh) ** square) ** (1 / square)
        d = (q - 1) * np.minimum(c[1], hh)
        end = np.maximum(rows[0, 0] - y, y - rows[-1, 0])
        d = np.where(end > 0, np.sqrt(np.clip(d, 0, None) ** 2 + end ** 2), np.maximum(d, end))
        self.join(s, d, k)

    def at(self, p):
        q = (p - self.lo) / self.h
        q = np.clip(q, 0, self.n - 1.001)
        i = q.astype(int); f = q - i
        out = np.zeros(len(p))
        for a in (0, 1):
            for b in (0, 1):
                for c in (0, 1):
                    w = (f[:, 0] if a else 1 - f[:, 0]) * (f[:, 1] if b else 1 - f[:, 1]) * (f[:, 2] if c else 1 - f[:, 2])
                    out += w * self.d[i[:, 0] + a, i[:, 1] + b, i[:, 2] + c]
        return out

    def normal(self, p, e=.006):
        g = np.stack([self.at(p + e * a) - self.at(p - e * a) for a in np.eye(3)], -1)
        return unit(g)

    def mesh(self, adaptivity=0.0):
        g = openvdb.FloatGrid(.06)
        g.copyFromArray(self.d)
        v, t, q = g.convertToPolygons(0.0, adaptivity)
        faces = [tuple(int(i) for i in f) for f in q] + [tuple(int(i) for i in f) for f in t]
        v = np.array(v, float) * self.h + self.lo
        t = triangles(v, faces)
        a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
        if np.einsum("ij,ij->i", a, np.cross(b, c)).sum() < 0:      # inside out
            faces = [f[::-1] for f in faces]
        return v, faces


def trunk(F):
    # y, z centre, half width, up, down
    F.loft([(-.315, .405, .035, .05, .05), (-.29, .41, .062, .085, .085), (-.24, .41, .088, .118, .118),
            (-.15, .405, .106, .132, .138), (-.03, .415, .110, .120, .135), (.09, .43, .102, .103, .112),
            (.19, .445, .092, .088, .090), (.28, .45, .086, .084, .082), (.36, .455, .056, .060, .060), (.395, .46, .03, .04, .04)], .02)
    F.cone((0, -.20, .445), (0, -.390, .603), .098, .066, .05)
    F.cone((0, -.255, .39), (0, -.390, .575), .062, .052, .05)
    prev = None
    for n, r in (("Tail1", .027), ("Tail2", .021), ("Tail3", .017), ("Tail4", .013)):
        F.cone(BONES[n][1], BONES[n][2], prev or r + .006, r, .02)
        prev = r
    for s in (1, -1):
        F.ball((s * .078, -.20, .395), (.040, .072, .105), .04, tilt=.25)
        F.cone((s * .083, -.205, .37), (s * .090, -.178, .285), .050, .040, .03)
        F.cone((s * .090, -.178, .282), (s * .088, -.204, .10), .037, .0245, .02, sx=.95)
        F.ball((s * .088, -.204, .098), (.0255, .027, .027), .015)
        F.cone((s * .088, -.206, .095), (s * .088, -.225, .035), .0235, .025, .015)
        F.ball((s * .074, .275, .395), (.052, .092, .118), .04, tilt=-.35)
        F.cone((s * .080, .265, .38), (s * .094, .212, .28), .066, .040, .03)
        F.cone((s * .094, .212, .275), (s * .088, .368, .152), .040, .0225, .025, sx=.92)
        F.ball((s * .088, .378, .152), (.0205, .025, .027), .015)
        F.cone((s * .088, .372, .15), (s * .088, .35, .04), .0225, .0225, .015)
        for y0 in (-.238, .334):
            F.ball((s * .088, y0, .025), (.031, .037, .024), .012)
            for j, dx in enumerate((-.0195, -.0068, .0068, .0195)):
                front = .012 if j in (1, 2) else 0
                F.cone((s * .088 + dx * .85, y0 - .012, .022), (s * .088 + dx * 1.08, y0 - .035 - front, .0135), .0132, .0122, .005)


def head_space(F, fn):
    """Call fn(add_ball, add_loft) in head space (x, forward, up)."""
    def ball(c, r, k=.012, carve=False, tilt=0.0):
        F.ball((c[0], HEAD[1] - c[1], HEAD[2] + c[2]), r, k, carve, -tilt)

    def loft(rows, k=.012, square=2.0):
        F.loft([(HEAD[1] - f, HEAD[2] + z, w, u, d) for f, z, w, u, d in rows], k, square)
    fn(ball, loft)


def skull(ball, loft):
    ball((0, .035, .036), (.060, .078, .056), .02)                     # braincase
    ball((0, .088, .043), (.047, .050, .041), .02)                     # forehead
    loft([(.085, .010, .050, .036, .044), (.115, .009, .043, .031, .045), (.145, .006, .0365, .0290, .039),
          (.175, .003, .0330, .0285, .036), (.203, .001, .0300, .0275, .033), (.220, .000, .0235, .0225, .027)], .014, 2.35)
    for s in (1, -1):
        ball((s * .036, .062, .000), (.028, .050, .038), .02)          # cheek
        ball((s * .031, .098, .057), (.018, .018, .010), .016)         # brow
        ball((s * .025, .122, .012), (.016, .022, .014), .014)         # under the eye
        ball((s * .0185, .192, -.014), (.0145, .028, .0175), .010)       # flews
        ball((s * EYE[0], EYE[1], EYE[2]), .0166, .007)                # lids over the ball
    # the palate: everything under it belongs to the lower jaw


def cut_palate(F):
    s, (x, y, z) = F.region((-.09, HEAD[1] - .25, HEAD[2] - .1), (.09, HEAD[1] - .05, HEAD[2]), 0)
    f = HEAD[1] - y
    roof = HEAD[2] - .0165 - .0170 * step(.62, .90, np.maximum(np.abs(x) / np.interp(f, [.05, .12, .2, .225], [.05, .042, .031, .026]), .9 * step(.196, .216, f)))
    F.carve(s, np.maximum(z - roof, .062 - f), .003)


def open_eyes(F):
    """Almond openings in the lids: wedges that look forwards and outwards."""
    for s in (1, -1):
        c = np.array([s * EYE[0], HEAD[1] - EYE[1], HEAD[2] + EYE[2]])
        sl, (x, y, z) = F.region(c - .02, c + .02, 0)
        u, v, w = eye_space(x - c[0], y - c[1], z - c[2], s)
        F.carve(sl, np.maximum(almond(u, w), .0040 - v), .0012)


def almond(u, w):
    """Outline of the lids: two arcs that meet in corners; the upper lid covers the top of the iris."""
    w = w + .0019
    return np.sqrt(u ** 2 + (np.where(w > 0, w * 1.04, -w * 1.16) + .0050) ** 2) - .0124


GAZE, SLANT = .30, .04


def eye_space(x, y, z, s):
    """Offsets from the middle of an eye -> across, out of the face, up."""
    f = -y; x = x * s
    v = f * math.cos(GAZE) + x * math.sin(GAZE)
    u = x * math.cos(GAZE) - f * math.sin(GAZE)
    v, w = v * math.cos(.12) + z * math.sin(.12), z * math.cos(.12) - v * math.sin(.12)
    return u * math.cos(SLANT) + w * math.sin(SLANT), v, w * math.cos(SLANT) - u * math.sin(SLANT)


def jaw(ball, loft):
    loft([(.035, -.020, .038, .012, .022), (.07, -.0255, .035, .008, .026), (.12, -.0295, .0290, .006, .0225),
          (.165, -.032, .0240, .006, .0185), (.190, -.0310, .0200, .0055, .0150), (.2035, -.0300, .0135, .004, .0105)], .01, 2.2)


print("fields")
whole = Field((-.2, -.68, -.012), (.2, .70, .82), .004)           # guides the hairs
trunk(whole); head_space(whole, skull); head_space(whole, jaw)
body = Field((-.2, -.42, -.012), (.2, .70, .73), .0055)
trunk(body)
top = Field((-.085, -.667, .556), (.085, -.327, .756), .0016)
head_space(top, skull); cut_palate(top); open_eyes(top)
low = Field((-.06, -.637, .556), (.06, -.347, .636), .0018)
head_space(low, jaw)


# ==================================================================== her colours, from the photographs
def noise(p, scale, seed):
    r = np.random.default_rng(seed)
    out = np.zeros(len(p))
    for _ in range(5):
        k = r.normal(0, 1, 3) * scale
        out += np.sin(p @ k + r.uniform(0, 6.28))
    return out / 3.2


def coat(p, fuzz=0.0):
    """Coat colour at points on the skin. White blaze, muzzle, chest, legs; tan cheeks, brows, elbows."""
    p = p + rng.normal(0, 1, p.shape) * fuzz
    x, f, z = to_head(p).T
    s = np.abs(x)
    y, h = p[:, 1], p[:, 2]
    n1, n2 = noise(p, 38, 1), noise(p, 95, 2)
    # ---- trunk: a black saddle, white from the throat to the forelegs
    edge = -.268 + .30 * np.clip(.50 - h, -.2, .3) + .45 * np.clip(s - .04, 0, .1) * step(.55, .4, h) + .010 * n1
    white = step(.016, -.016, y - edge)
    white = np.maximum(white, step(.31, .27, h + .012 * n1) * step(.02, -.06, y))             # forelegs
    nape = step(.045, .02, np.abs(y + .325)) * step(.03, .012, s) * step(.585, .62, h)
    white = np.maximum(white, .85 * nape)
    groin = step(.335, .30, h + .010 * n1) * step(.10, .15, y) * step(.082, .06, s) * step(.30, .25, y)
    white = np.maximum(white, groin)
    hock = .205 + .16 * np.clip(.33 - y, -.1, .1) + .010 * n1
    tail = step(.40, .43, y) * step(.05, .03, s)
    white = np.maximum(white, step(.014, -.014, h - hock) * step(.15, .19, y) * (1 - tail))
    white = np.maximum(white, .8 * step(.61, .64, y) * tail)                                   # tip of the tail
    c = mix(np.broadcast_to(BLACK, p.shape), WHITE, white)
    elbow = step(.035, .018, np.linalg.norm(np.stack([(s - .10) * .7, y + .155, (h - .30) * .75], -1), axis=1) + .004 * n1)
    c = mix(c, TAN, elbow * .95)
    stripe = step(.030, .012, np.abs(h - hock - .035 - .35 * np.clip(.30 - y, 0, .12)) + .004 * n1) * step(.15, .19, y) * step(.04, .07, s) * (1 - tail)
    c = mix(c, TAN, stripe * .95)
    vent = step(.045, .025, np.linalg.norm(np.stack([s, y - .385, h - .43], -1), axis=1))
    c = mix(c, TAN, vent * .8)
    # ---- head
    hd = np.broadcast_to(BLACK, p.shape)
    half = np.interp(f, [-.02, .02, .06, .09, .115, .135, .16, .18], [.010, .017, .022, .0245, .0215, .029, .043, .08])
    side = z < .03
    half = np.where(side, np.maximum(half, np.interp(f, [.06, .10, .13, .16], [.0, .0, .034, .08])), half)
    blaze = step(.0035, -.0035, s - half + .0022 * n2 + .0012 * n1)
    brow = step(.0165, .0115, np.hypot((s - .0355) * .95, (z - .055) * .9 + (f - .104) * .25) + .0014 * n2) * step(.066, .058, z + .002 * n2)
    cheek = step(.004, -.004, np.hypot((f - .098) * .80, (z + .000) * .92) - .040 + .0025 * n2) * step(.022, .032, s) * step(.064, .054, z)
    tan = np.maximum(brow, cheek)
    hd = mix(hd, TAN * (1.0 + .10 * n1[:, None]), tan)
    throat = step(-.026, -.038, z + .004 * n1 + .10 * np.clip(.05 - f, 0, .1))
    hd = mix(hd, WHITE, np.maximum(blaze, throat))
    # grey ticking in the blaze above the eyes and a few freckles on the muzzle
    tick = step(.55, 1.15, noise(p, 420, 7) + .4 * n2) * step(.075, .10, z + f * .45) * step(.034, .015, s) * (f < .12)
    hd = mix(hd, GREY, np.maximum(tick, .8 * step(.012, .003, np.abs(x + .004 + .004 * n1)) * step(.05, .068, z) * step(.35, -.3, noise(p, 260, 9))) * blaze * .70)
    freckle = step(1.05, 1.3, noise(p, 520, 11)) * step(.14, .16, f) * step(.012, -.005, np.abs(z - .008) - .02)
    hd = mix(hd, GREY, freckle * .65)
    q = np.stack([s, f, z], -1) - EYE
    u, v, w = eye_space(q[:, 0], -q[:, 1], q[:, 2], 1)
    hd = mix(hd, BLACK * .6, step(.0042, .0024, almond(u, w) + .0004 * n2) * (v > 0) * (np.linalg.norm(q, axis=1) < .024))
    isear = step(-.03, .012, f) * step(-.075, -.045, z)
    return mix(c, hd, isear)


# ==================================================================== how the coat lies
def style(p, n, w):
    """Direction, length, height over the skin (share of the length), how much it clings, wave."""
    g = lambda *names: sum(w[:, NAMES.index(q)] for q in names)
    x, y, h = p.T
    sx = np.sign(x) * step(0, .02, np.abs(x))
    N = len(p)
    flow, length, lift, cling, wave = np.zeros((N, 3)), np.zeros(N), np.zeros(N), np.zeros(N), np.zeros(N)

    def put(weight, d, le, li, cl, wv):
        nonlocal flow
        flow += weight[:, None] * np.stack([np.broadcast_to(q, N) for q in d], -1)
        length[:] += weight * le; lift[:] += weight * li; cling[:] += weight * cl; wave[:] += weight * wv
    side = np.clip(1 - n[:, 2], 0, 1)
    belly = step(-.2, -.75, n[:, 2])
    front = step(-.19, -.27, y)
    t = g("Hips", "Spine", "Chest")
    put(t * (1 - front), (sx * .30, 1.0, -.15 - .75 * side), .070 + .022 * belly + .012 * side, .20, 1 - .75 * belly, 1.0)
    put(t * front, (sx * .18, .28, -1.0), .095, .34, .75, .8)
    nk = g("Neck")
    under = step(.35, -.25, n[:, 2] + .5 * n[:, 1])
    put(nk, (sx * (.30 + .1 * under), .85 - .55 * under, -.45 - .65 * under), .078 + .034 * under, .30 + .08 * under, .72, .7)
    fu = g("ForeL", "ForeR")
    back = step(.1, .7, n[:, 1])
    put(fu, (sx * .1, .45 + .3 * back, -1.0), .045 + .03 * back, .24, .8 - .5 * back, .6)
    fl = g("ArmL", "ArmR")
    put(fl, (0, .10 + .75 * back, -1.0), .017 + .050 * back * step(.08, .16, h), .11 + .15 * back, .95 - .75 * back, .3)
    tu = g("ThighL", "ThighR")
    put(tu, (sx * .1, .55 + .25 * back, -1.0), .056 + .050 * back, .24, .82 - .5 * back, .9)
    tl = g("ShankL", "ShankR")
    put(tl, (0, .35 + .5 * back, -1.0), .022 + .040 * back * step(.13, .2, h), .13 + .12 * back, .9 - .6 * back, .4)
    put(g("PawL", "PawR", "FootL", "FootR"), (0, .15 - .9 * step(.05, .02, h), -.9), .0125, .09, 1.0, 0)
    for q in ("Tail1", "Tail2", "Tail3", "Tail4"):
        a, b = v3(*BONES[q][1]), v3(*BONES[q][2])
        d = unit(b - a)
        out = p - a - ((p - a) @ d)[:, None] * d
        out = unit(out)
        m = d + out * .45 + v3(0, 0, -.38)
        put(g(q), tuple(m.T), .118 if q != "Tail4" else .10, .3, .0, .6)
    # the head: back from the nose, up over the forehead, longer behind the cheeks
    q = to_head(p); f = q[:, 1]
    hd = g("Head")
    down = np.clip(-n[:, 2], 0, 1)
    le = np.interp(f, [-.03, .02, .05, .09, .13, .17, .23], [.055, .040, .026, .0155, .0115, .009, .007])
    le = le * (1 + .45 * step(.03, -.02, q[:, 2]) * step(.10, .05, f))
    put(hd, (sx * .34, 1.0, -.28 * np.abs(n[:, 0]) - .5 * down * step(.12, .05, f)), le, .075 + .20 * step(.06, .0, f), .97, .15)
    e = np.linalg.norm(np.abs(q) * [1, 1, 1] - EYE, axis=1)
    e = np.where(q[:, 2] > 0, e, 9)
    length[:] = np.where(e < .05, np.minimum(length, np.maximum(.0035, (e - .0155) * .9)), length)
    return unit(flow), length, lift, np.clip(cling, 0, 1), wave


parts = []        # name, material, verts, faces, colours, uvs, normals (or None), weights


def add(name, material, v, f, c=None, uv=None, n=None, w=None):
    v = np.asarray(v, float)
    parts.append((name, material, v, f, np.ones((len(v), 3)) if c is None else np.asarray(c),
                  np.zeros((len(v), 2)) if uv is None else np.asarray(uv), n, w))


def only(bone, count):
    w = np.zeros((count, len(NAMES))); w[:, NAMES.index(bone)] = 1
    return w


def triangles(v, faces):
    t = []
    for f in faces:
        t.append(f[:3])
        if len(f) == 4:
            t.append((f[0], f[2], f[3]))
    return np.array(t)


def scatter(v, faces, density, count):
    """Random points on a mesh, spread by density(points)."""
    t = triangles(v, faces)
    a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1) / 2
    p = area * density((a + b + c) / 3)
    i = rng.choice(len(t), count, p=p / p.sum())
    r = rng.random((count, 2)); r = np.where(r.sum(1, keepdims=True) > 1, 1 - r, r)
    return a[i] + (b[i] - a[i]) * r[:, :1] + (c[i] - a[i]) * r[:, 1:]


def cards(name, path, side, normal, width, colour, w, long=True):
    """Strips of hair along path (N, steps, 3). Each is bent across, so that light rolls over a lock."""
    N, S = path.shape[:2]
    cols = 3 if long else 2
    u = np.linspace(-1, 1, cols)
    t = np.linspace(0, 1, S)
    shape = np.interp(t, [0, .3, .7, 1], [.8, 1.0, .95, .62])
    v = path[:, :, None] + side[:, :, None] * (u[None, None, :, None] * (width[:, None, None, None] / 2 * shape[None, :, None, None]))
    v = v - normal[:, :, None] * (np.abs(u)[None, None, :, None] * width[:, None, None, None] * (.16 if long else .06))
    nn = unit(normal[:, :, None] + side[:, :, None] * u[None, None, :, None] * (.55 if long else .25))
    nn = np.broadcast_to(nn, v.shape)
    column = rng.integers(0, 4, N); flip = rng.random(N) < .5
    uu = (u[None] * np.where(flip, -1, 1)[:, None] * .47 + .5 + column[:, None]) / 4
    uv = np.stack(np.broadcast_arrays(uu[:, None, :], t[None, :, None] * .985 + .004), -1)
    c = np.broadcast_to(colour[:, None, None, :], v.shape)
    base = np.arange(N)[:, None, None] * S * cols + np.arange(S - 1)[None, :, None] * cols + np.arange(cols - 1)[None, None]
    f = np.stack([base, base + 1, base + cols + 1, base + cols], -1).reshape(-1, 4)
    add(name, "Coat" if long else "Short", v.reshape(-1, 3), f, c.reshape(-1, 3), uv.reshape(-1, 2), nn.reshape(-1, 3), np.repeat(w, S * cols, 0))


def grow(name, root, w, per_width, steps, long=True, scale=1.0):
    N = len(root)
    n = whole.normal(root)
    flow, length, lift, cling, wave = style(root, n, w)
    length = length * scale * rng.uniform(.78, 1.18, N)
    seg = length / (steps - 1)
    phase = 2.4 * noise(root, 26, 21) + rng.normal(0, .55, N)
    jit = rng.normal(0, .13, (N, 3))
    p = root - n * .0015
    path, sides, norms = [p], [], []
    for i in range(1, steps):
        t = i / (steps - 1)
        fl, _, _, _, _ = style(p, n, w) if i > 1 and long else (flow, 0, 0, 0, 0)
        fl = unit(fl + jit)
        on = unit(fl - n * (fl * n).sum(1, keepdims=True))
        d = unit(on * cling[:, None] + fl * (1 - cling)[:, None] + v3(0, 0, -.18 * t))
        across = unit(np.cross(d, n))
        swing = np.cos(phase + 2 * math.pi * 1.15 * t) * wave * .36 * (length > .03)
        d = unit(d + across * swing[:, None])
        q = p + d * seg[:, None]
        want = length * lift * (1 - (1 - t) ** 2) + .001
        gap = want - whole.at(q)
        push = np.where(gap > 0, gap, gap * cling)
        m = whole.normal(q)
        q = q + m * np.clip(push, -.02, .02)[:, None]
        sides.append(across); norms.append(n)
        n = unit(m * (.35 + .65 * cling[:, None]) + n * (.65 * (1 - cling[:, None])))
        p = q; path.append(p)
    sides.append(sides[-1]); norms.append(n)
    path, sides, norms = (np.stack(q, 1) for q in (path, sides, norms))
    twist = rng.normal(0, .22, (N, 1, 1))
    sides = unit(sides * np.cos(twist) + norms * np.sin(twist))
    col = coat(root, .0022 if long else .0009)
    dark = np.exp(rng.normal(0, .16 if long else .045, (N, 1)))
    col = np.clip(col * dark, 0, .74)
    cards(name, path, sides, norms, np.maximum(length * per_width, .0042) * rng.uniform(.8, 1.2, N), col, w, long)


# ==================================================================== skin and coat
print("meshes")
bv, bf = body.mesh(.2)
w = weights(bv)
inside = to_head(bv)[:, 1] > .045
bf = [f for f in bf if not all(inside[i] for i in f)]


def wound(v):
    """UV of the short hair on the skin: round the muzzle or the limb, and along the lay of the hair (6 cm a tile)."""
    h = to_head(v); q = weights(v)
    u, t = np.arctan2(h[:, 0], h[:, 2] + .004) / (2 * math.pi) * TURNS, h[:, 1] / .06
    best = q.argmax(1)
    for i, n in enumerate(NAMES):
        m = best == i
        if n == "Head" or not m.any():
            continue
        a, b = v3(*BONES[n][1]), v3(*BONES[n][2]); d = unit(b - a)
        o = v[m] - a; along = o @ d; o = o - along[:, None] * d
        side = 1 if n[-1] == "L" else -1
        u[m] = np.arctan2(o[:, 1] * side, o[:, 0] * side) / (2 * math.pi) * TURNS
        t[m] = v[m, 2] / .06 if n[-1] in "LR" else -v[m, 1] / .06
    return np.stack([u, t], -1)


TURNS = 4
def shade(v):
    q = weights(v)
    legs = sum(q[:, NAMES.index(b + k)] for b in ("Arm", "Paw", "Shank", "Foot") for k in "LR")
    return coat(v) * (.55 + .45 * legs)[:, None]
add("Body", "Skin", bv, bf, shade(bv), wound(bv), n=body.normal(bv, .007), w=w)

tv, tf = top.mesh(.25)
hs = to_head(tv)
c = coat(tv, .0006)
# inside the lips: the vault of the palate, pink in the middle and dark towards the gums
across = np.abs(hs[:, 0]) / np.interp(hs[:, 1], [.05, .12, .2, .225], [.05, .042, .031, .026])
inside = step(-.0138, -.0152, hs[:, 2]) * (hs[:, 1] > .060) * (hs[:, 1] < .214) * step(.93, .84, across)
inward = np.maximum(step(-.10, -.40, top.normal(tv, .002)[:, 2]), step(.05, .35, -np.sign(hs[:, 0]) * top.normal(tv, .002)[:, 0]))
c = mix(c, mix(np.broadcast_to(v3(.200, .085, .078), c.shape), v3(.030, .014, .013), step(.35, .66, across)), inside * inward)
lip = step(-.0245, -.0275, hs[:, 2]) * (hs[:, 1] > .062) * np.maximum(step(-.15, -.45, top.normal(tv, .003)[:, 2]), step(-.0290, -.0315, hs[:, 2]))
c = mix(c, v3(.012, .010, .010), lip)
hw = weights(tv)
hw = np.where((hs[:, 1] > .03)[:, None], only("Head", len(tv)), hw)
add("Face", "Skin", tv, tf, c, wound(tv), n=top.normal(tv, .0026), w=hw)

lv, lf = low.mesh(.3)
ls = to_head(lv); ln = low.normal(lv, .003)
c = coat(lv, .0006)
c = mix(c, v3(.13, .028, .028), step(.55, .8, ln[:, 2]) * step(.74, .60, np.abs(ls[:, 0]) / np.interp(ls[:, 1], [.035, .07, .12, .165, .19, .2035], [.038, .034, .0275, .0225, .0185, .012])))
c = mix(c, v3(.012, .010, .010), step(-.05, .35, ln[:, 2]) * np.maximum(step(.85, .6, ln[:, 2]), step(.60, .74, np.abs(ls[:, 0]) / np.interp(ls[:, 1], [.035, .07, .12, .165, .19, .2035], [.038, .034, .0275, .0225, .0185, .012]))))
add("JawSkin", "Skin", lv, lf, c, wound(lv), n=ln, w=only("Jaw", len(lv)))

print("coat")
wide = .36


def spread(p):
    n = whole.normal(p); q = weights(p)
    _, le, _, _, _ = style(p, n, q)
    h = to_head(p)
    head = (h[:, 1] > .035) & (h[:, 2] > -.06)
    return np.where(head | (le < .024), 0, 1 / np.maximum(le, .03) ** 1.55)


root = scatter(bv, bf, spread, 7000)
grow("CoatLong", root, weights(root), wide, 5)
# the crown and cheeks run into the ruff
root = scatter(tv, tf, lambda p: ((to_head(p)[:, 1] < .055) & (to_head(p)[:, 1] > -.045)).astype(float), 900)
grow("CoatNape", root, weights(root), .42, 5)


def short(p):
    n = whole.normal(p); q = weights(p)
    _, le, _, _, _ = style(p, n, q)
    return np.where((le < .032) & (to_head(p)[:, 1] < .0), 1 / np.maximum(le, .010), 0)


root = scatter(bv, bf, short, 5200)
grow("CoatLegs", root, weights(root), .42, 3, long=False)


def facial(p):
    h = to_head(p)
    e = np.linalg.norm(np.stack([np.abs(h[:, 0]), h[:, 1], h[:, 2]], -1) - EYE, axis=1)
    n = top.normal(p, .003)
    ok = (h[:, 1] > .030) & (h[:, 1] < .222) & (e > .0172) & ~((h[:, 2] < -.0290) & (h[:, 1] > .066)) & ~((n[:, 2] < -.5) & (h[:, 1] > .066))
    return ok / np.interp(h[:, 1], [.03, .1, .22], [.022, .011, .007]) ** 1.3


root = scatter(tv, tf, facial, 8500)
grow("CoatFace", root, only("Head", len(root)), .40, 3, long=False)
root = scatter(lv, lf, lambda p: ((low.normal(p, .003)[:, 2] < .25) & (to_head(p)[:, 1] > .03)).astype(float), 1100)
grow("CoatJaw", root, only("Jaw", len(root)), .42, 3, long=False)


# ==================================================================== ears
def ears():
    for s, bone in ((1, "EarL"), (-1, "EarR")):
        mid = np.array([(.040, .022, .068), (.053, .026, .0815), (.068, .033, .0810), (.0785, .039, .066), (.0825, .043, .046), (.0825, .045, .026), (.081, .046, .014)])
        wid = np.array([.048, .052, .053, .050, .043, .030, .006])
        tt = np.linspace(0, 1, 25)
        k = np.linspace(0, 1, len(mid))
        m = np.stack([np.interp(tt, k, mid[:, j]) for j in range(3)], -1)
        soft = np.array([.25, .5, .25])
        for _ in range(4):
            m[1:-1] = m[:-2] * .25 + m[1:-1] * .5 + m[2:] * .25
        wd = np.interp(tt, k, wid)
        along = unit(np.gradient(m, axis=0))
        fwd = unit(np.array([-.28, 1.0, .05]) - along * (along @ np.array([-.28, 1.0, .05]))[:, None])
        outer = unit(np.cross(fwd, along)); outer *= np.sign(outer[12, 0])
        us = np.linspace(-1, 1, 13)
        cup = (us ** 2)[None, :, None] * .011
        mv = m[:, None] + fwd[:, None] * (us[None, :, None] * wd[:, None, None] / 2) - outer[:, None] * cup
        sheets = []
        for off in (.0018, -.0018):
            sheets.append(mv + outer[:, None] * off * (1 - np.abs(us)[None, :, None] ** 6))
        v = np.concatenate([q.reshape(-1, 3) for q in sheets])
        n = np.concatenate([np.repeat(outer[:, None], 13, 1).reshape(-1, 3), -np.repeat(outer[:, None], 13, 1).reshape(-1, 3)])
        f = []
        for q, o in ((0, 0), (1, 25 * 13)):
            for i in range(24):
                for j in range(12):
                    a = o + i * 13 + j
                    f.append((a, a + 1, a + 14, a + 13) if q == (0 if s > 0 else 1) else (a + 13, a + 14, a + 1, a))
        c = np.concatenate([np.tile(BLACK * .7, (25 * 13, 1)), np.tile(v3(.20, .085, .05), (25 * 13, 1))])
        place = lambda q: np.stack([q[..., 0] * s, HEAD[1] - q[..., 1], HEAD[2] + q[..., 2]], -1)
        turn = lambda q: np.stack([q[..., 0] * s, -q[..., 1], q[..., 2]], -1)
        add("Ear", "Skin", place(v), f, c, n=turn(n), w=only(bone, len(v)))
        # long hair over the outside, tan wisps in front
        N = 760
        a = rng.beta(1.1, 1.0, N) * .92; b = rng.uniform(-1, 1, N)
        inner = rng.random(N) < .13
        b = np.where(inner, rng.uniform(.35, 1.0, N), b)
        at = lambda q, col: np.stack([np.interp(q, tt, col[:, j]) for j in range(3)], -1)
        length = np.where(inner, .030, .040 + .020 * a) * rng.uniform(.75, 1.2, N)
        S = 5; path, norms, sides = [], [], []
        ph = rng.uniform(0, 6.28, N); splay = rng.normal(0, .005, N); puff = np.abs(rng.normal(0, .005, N))
        for i in range(S):
            q = a + i / (S - 1) * length / .098
            over = np.clip(q - 1, 0, None)
            o = at(np.clip(q, 0, 1), outer) * np.where(inner, -1, 1)[:, None]
            base = at(np.clip(q, 0, 1), m) + at(np.clip(q, 0, 1), fwd) * (b * np.interp(np.clip(q, 0, 1), tt, np.maximum(wd, .022)) / 2)[:, None]
            base = base + v3(0, 0, -.098) * over[:, None] - at(np.clip(q, 0, 1), outer) * (.011 * b ** 2)[:, None]
            h = .002 + .008 * (i / (S - 1)) + np.where(inner, 0, .003) * rng.random(N)
            path.append(base + o * h[:, None] + at(np.clip(q, 0, 1), fwd) * (.0065 * np.sin(ph + 4.5 * i / S) * i / S)[:, None])
            path[-1] = path[-1] + at(np.clip(q, 0, 1), fwd) * ((b * .013 + splay) * (i / (S - 1)) ** 2)[:, None] + o * (puff * i / (S - 1))[:, None]
            norms.append(unit(o + at(np.clip(q, 0, 1), fwd) * (b * .45)[:, None])); sides.append(at(np.clip(q, 0, 1), fwd))
        path, norms, sides = (np.stack(q, 1) for q in (path, norms, sides))
        col = np.where((inner | ((b > .86) & (rng.random(N) < .4)))[:, None], TAN * .9, BLACK) * np.exp(rng.normal(0, .15, (N, 1)))
        cards("CoatEar", place(path), turn(sides), turn(norms), np.full(N, .015), col, only(bone, N))


ears()


# ==================================================================== eyes, nose, teeth, tongue, claws
def sphere(c, r, nu=28, nv=18, pole=(0, -1, 0)):
    pole = unit(np.array(pole, float))
    a = unit(np.cross(pole, [0, 0, 1])); b = np.cross(a, pole)
    v, f, uv = [], [], []
    for i in range(nv + 1):
        th = math.pi * i / nv
        for j in range(nu + 1):
            ph = 2 * math.pi * j / nu
            d = pole * math.cos(th) + (a * math.cos(ph) + b * math.sin(ph)) * math.sin(th)
            v.append(np.array(c) + d * r)
            q = th / math.pi * 1.30
            uv.append((.5 + .5 * q * math.cos(ph), .5 + .5 * q * math.sin(ph)))
            if i and j:
                k = len(v) - 1
                f.append((k - nu - 2, k - nu - 1, k, k - 1))
    v = np.array(v)
    return v, f, uv, unit(v - np.array(c))


for s in (1, -1):
    c = v3(s * EYE[0], HEAD[1] - EYE[1], HEAD[2] + EYE[2]) + v3(-s * math.sin(GAZE), math.cos(GAZE), 0) * .0012
    look = v3(s * math.sin(GAZE * .75), -math.cos(GAZE * .75), .02)
    v, f, uv, n = sphere(c, EYE_R, pole=look)
    d = (v - c) @ unit(look) / EYE_R
    v = v + unit(look) * (np.clip(d - .80, 0, None) * .0045)[:, None]      # cornea
    add("Eye", "Eye", v, f, uv=uv, n=n, w=only("Head", len(v)))

nose = Field((-.032, -.672, .604), (.032, -.617, .662), .0011)
H = lambda x, f, z: (x, HEAD[1] - f, HEAD[2] + z)
nose.ball(H(0, .222, 0.0110), (.0215, .0125, .0165), .006)
nose.ball(H(0, .228, 0.0130), (.0150, .0100, .0125), .008)
nose.cone(H(0, .228, 0.0000), H(0, .2235, -0.0080), .0036, .0022, .006)
for s in (1, -1):
    nose.ball(H(s * .0125, .2255, 0.0080), (.0095, .0105, .0100), .006)
    nose.ball(H(s * .0088, .2365, 0.0080), (.0042, .0085, .0040), .003, carve=True)
    nose.ball(H(s * .0165, .2325, 0.0040), (.0070, .0070, .0016), .0025, carve=True, tilt=.0)
nose.ball(H(0, .2385, 0.0025), (.0007, .004, .013), .002, carve=True)
v, f = nose.mesh(.15)
q = to_head(v)
hole = np.maximum(step(.008, .005, np.hypot(np.abs(q[:, 0]) - .0088, q[:, 2] - .0080)) * step(.2352, .2335, q[:, 1]), 0)
add("Nose", "Nose", v, f, mix(np.broadcast_to(v3(.022, .019, .020), v.shape), v3(.003, .002, .002), hole), uv=q[:, [0, 2]] * 60, n=nose.normal(v, .0014), w=only("Head", len(v)))

tongue_rows = []
for i in range(17):
    t = i / 16
    fy = .070 + .128 * t
    tongue_rows.append((fy, -.0255 + .0035 * math.sin(t * math.pi) - .003 * t, .0175 * (1 - .15 * t) * math.sqrt(max(0, 1 - max(0, (t - .72) / .285) ** 2)) + .0005))
v, f, n = [], [], []
for i, (fy, z, hwid) in enumerate(tongue_rows):
    for j in range(13):
        a = 2 * math.pi * j / 12
        groove = .0016 * math.exp(-(math.cos(a) * 3.5) ** 2) if math.sin(a) > 0 else 0
        v.append(H(hwid * math.cos(a), fy, z + .0036 * math.sin(a) - groove)); n.append((math.cos(a) * .5, 0, math.sin(a)))
        if i and j:
            k = len(v) - 1; f.append((k - 14, k - 13, k, k - 1))
add("Tongue", "Tongue", np.array(v), f, n=unit(np.array(n)), w=only("Jaw", len(v)))


def spike(a, b, r, bone, material, seg=8):
    a, b = np.array(a, float), np.array(b, float)
    d = unit(b - a); e = unit(np.cross(d, [0.3, .9, .2])); g = np.cross(d, e)
    v, f, n = [], [], []
    for i, (t, q) in enumerate(((0, 1), (.35, .86), (.7, .5), (1, .04))):
        for j in range(seg + 1):
            an = 2 * math.pi * j / seg
            o = e * math.cos(an) + g * math.sin(an)
            v.append(a + (b - a) * t + o * r * q); n.append(o)
            if i and j:
                k = len(v) - 1; f.append((k - seg - 2, k - seg - 1, k, k - 1))
    add("Bits", material, np.array(v), f, n=np.array(n), w=only(bone, len(v)))


for s in (1, -1):
    spike(H(s * .0150, .198, -.016), H(s * .0156, .199, -.0275), .0027, "Head", "Tooth")
    spike(H(s * .0125, .189, -.028), H(s * .0132, .1910, -.0180), .0024, "Jaw", "Tooth")
    for j in range(3):
        x = .0035 + .0045 * j
        spike(H(s * x, .2045 - .0018 * j, -.017), H(s * x, .2050 - .0018 * j, -.0230), .0019, "Head", "Tooth", 6)
        spike(H(s * x * .8, .1965 - .0015 * j, -.0275), H(s * x * .8, .1980 - .0015 * j, -.0225), .0016, "Jaw", "Tooth", 6)
    for j in range(8):
        fy = .186 - j * .0100
        wide_ = np.interp(fy, [.11, .19], [.0275, .0180])
        spike(H(s * wide_, fy, -.018), H(s * wide_, fy, -.0238 - .0012 * (j == 5)), .0050, "Head", "Tooth", 6)
        spike(H(s * (wide_ - .0045), fy - .005, -.0290), H(s * (wide_ - .0045), fy - .005, -.0238), .0046, "Jaw", "Tooth", 6)
    for y0, bone in ((-.238, "Paw"), (.334, "Foot")):
        for j, dx in enumerate((-.0195, -.0068, .0068, .0195)):
            fr = .012 if j in (1, 2) else 0
            spike((s * .088 + dx, y0 - .041 - fr, .0125), (s * .088 + dx * 1.04, y0 - .0535 - fr, .0045), .0032, bone + ("L" if s > 0 else "R"), "Claw", 6)
    # whiskers' roots are too small to see; two brow wisps of tan hang over the lids instead


# ==================================================================== pictures
def save(name, rgba):
    h, wd = rgba.shape[:2]
    im = bpy.data.images.new(name, wd, h, alpha=True)
    im.colorspace_settings.name = "Non-Color"
    im.pixels.foreach_set(np.clip(rgba, 0, 1).astype(np.float32).ravel())
    im.filepath_raw = os.path.join(OUT, name); im.file_format = "PNG"; im.save()


def fur_picture():
    """Four tufts side by side; rows run from the roots to the tips."""
    W, HH = 256, 512
    out = np.zeros((HH, W * 4, 4), np.float32)
    vv, uu = np.mgrid[0:HH, 0:W].astype(np.float32)
    vv = (vv + .5) / HH; uu = (uu + .5) / W
    for k in range(4):
        r = np.random.default_rng(300 + k)
        alpha, tone = np.zeros((HH, W), np.float32), np.full((HH, W), .55, np.float32)
        locks = r.uniform(.2, .8, 5)
        for i in range(105):
            c0 = r.uniform(.07, .93)
            lock = locks[np.argmin(np.abs(locks - c0))]
            end = c0 + (lock - c0) * r.uniform(.3, .85) + r.normal(0, .03)      # hairs meet in locks
            reach = r.uniform(.62, 1.0) * (1 - .30 * abs(c0 - .5) * 2)
            x = c0 + (end - c0) * vv ** 1.5 + r.uniform(.004, .016) * np.sin(vv * r.uniform(5, 11) + r.uniform(0, 6.28)) * vv
            half = r.uniform(.0062, .0135) * np.clip(1 - (vv / reach) ** 2.2, 0, 1)
            a = np.clip((half - np.abs(uu - x)) * W / 1.6 + .5, 0, 1) * (half > 0) * (vv < reach)
            shade_ = r.uniform(.52, 1.0) * (1 - .22 * np.clip(np.abs(uu - x) / np.maximum(half, 1e-4), 0, 1))
            tone = np.where(a > .4, shade_, tone); alpha = np.maximum(alpha, a)
        root_fill = np.clip(1.15 - vv / .34, 0, 1) * np.clip((.46 - np.abs(uu - .5)) * 12, 0, 1)
        alpha = np.maximum(alpha, root_fill)
        alpha *= np.clip((.485 - np.abs(uu - .5)) * 40, 0, 1)
        out[:, k * W:(k + 1) * W] = np.stack([tone, tone, tone, alpha], -1)
    save("fur.png", out)


def fuzz_picture():
    """Four sparse tufts of single fine hairs: they lie on skin that already looks like fur."""
    W, HH = 128, 256
    out = np.zeros((HH, W * 4, 4), np.float32)
    vv, uu = np.mgrid[0:HH, 0:W].astype(np.float32)
    vv = (vv + .5) / HH; uu = (uu + .5) / W
    for k in range(4):
        r = np.random.default_rng(500 + k)
        alpha, tone = np.zeros((HH, W), np.float32), np.full((HH, W), .7, np.float32)
        for i in range(17):
            c0 = r.uniform(.06, .94); lean = r.normal(0, .10); reach = r.uniform(.55, 1.0); first = r.uniform(0, .3)
            x = c0 + lean * vv ** 1.4
            half = .017 * np.clip(1 - (vv / reach) ** 2, 0, 1)
            a = np.clip((half - np.abs(uu - x)) * W / 1.4 + .5, 0, 1) * (vv < reach) * (vv > first)
            tone = np.where(a > .3, r.uniform(.5, 1.0), tone); alpha = np.maximum(alpha, a)
        out[:, k * W:(k + 1) * W] = np.stack([tone, tone, tone, alpha], -1)
    save("fuzz.png", out)


def strand_picture():
    """Tile of short combed hair: normal in RG, shade in B."""
    W, HH = 512, 512
    r = np.random.default_rng(77)
    height = np.zeros((HH, W), np.float32); tone = np.full((HH, W), .6, np.float32)
    n = 5200
    order = np.argsort(r.random(n))
    for i in order:
        x0, y0 = r.integers(0, W), r.integers(0, HH)
        L = int(r.uniform(50, 120)); half = r.uniform(1.0, 2.1); lean = r.normal(0, .10); bend = r.normal(0, .0012)
        t = np.arange(L)
        xs = x0 + lean * t + bend * t * t
        fade = np.sin(np.pi * np.clip(t / L, 0, 1) ** .6)
        for dx in range(-3, 4):
            col = np.round(xs).astype(int) + dx
            d = np.abs(col - xs) / half
            hgt = np.clip(1 - d * d, 0, 1) * fade
            yy, xx = (y0 + t) % HH, col % W
            up = i / n * .55 + .45 * hgt
            m = (hgt > .12) & (up > height[yy, xx] * .985)
            height[yy[m], xx[m]] = up[m]
            tone[yy[m], xx[m]] = (.55 + .45 * ((i * 7919) % 101) / 101) * (.72 + .28 * hgt[m])
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 1.6
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 1.6
    nz = 1 / np.sqrt(gx ** 2 + gy ** 2 + 1)
    save("strands.png", np.stack([.5 - .5 * gx * nz, .5 - .5 * gy * nz, tone, np.ones_like(tone)], -1))


def eye_picture():
    n = 256
    y, x = (np.mgrid[0:n, 0:n].astype(np.float32) + .5) / n * 2 - 1
    r, a = np.hypot(x, y), np.arctan2(y, x)
    fibre = .5 + .5 * np.sin(a * 46 + 2 * np.sin(a * 7)) * np.sin(a * 23 + 1.3 + 6 * r)
    t = np.clip((r - .15) / .32, 0, 1)[..., None]
    iris = (np.array([.58, .33, .15]) * (1 - t) + np.array([.31, .145, .06]) * t) * (.80 + .34 * fibre[..., None])
    ring = np.clip((r - .40) / .08, 0, 1)[..., None]
    c = iris * (1 - ring) + np.array([.07, .045, .04]) * ring
    white = np.clip((r - .60) / .10, 0, 1)[..., None]
    c = c * (1 - white) + np.array([.20, .13, .11]) * white
    pupil = np.clip((.165 - r) / .02, 0, 1)[..., None]
    c = c * (1 - pupil) + .012 * pupil
    save("eye.png", np.concatenate([c, np.ones((n, n, 1))], -1))


fur_picture(); fuzz_picture(); strand_picture(); eye_picture()

# ==================================================================== objects
print("objects")
arm = bpy.data.objects.new("GrandaRig", bpy.data.armatures.new("GrandaRig"))
scene.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="EDIT")
for n, (parent, a, b, _) in BONES.items():
    e = arm.data.edit_bones.new(n)
    e.head = a; e.tail = (a[0], a[1], a[2] + .05)              # all bones stand upright: rests without rotation
    e.parent = arm.data.edit_bones[parent] if parent else None
bpy.ops.object.mode_set(mode="OBJECT")
mats = {}
for n, c, r in (("Coat", (1, 1, 1), .7), ("Short", (1, 1, 1), .7), ("Skin", (1, 1, 1), .9), ("Eye", (.3, .15, .05), .05), ("Nose", (.02, .02, .02), .4),
                ("Tongue", (.55, .14, .15), .3), ("Tooth", (.50, .45, .36), .35), ("Claw", (.03, .025, .022), .5)):
    m = bpy.data.materials.new(n); b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = r; b.inputs["Base Color"].default_value = (*c, 1)
    if n in ("Coat", "Short", "Skin", "Nose"):
        vc = m.node_tree.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"
        m.node_tree.links.new(vc.outputs["Color"], b.inputs["Base Color"])
    mats[n] = m

for obj, chosen in (("GrandaCoat", lambda p: p[1] in ("Coat", "Short")), ("GrandaBody", lambda p: p[1] not in ("Coat", "Short"))):
    use = [p for p in parts if chosen(p)]
    V = np.concatenate([p[2] for p in use]); C = np.concatenate([p[4] for p in use]); U = np.concatenate([p[5] for p in use])
    Nn = np.concatenate([p[6] for p in use]); Wt = np.concatenate([p[7] for p in use])
    faces, slot, off = [], [], 0
    names = list(dict.fromkeys(p[1] for p in use))
    for p in use:
        faces += [tuple(int(i) + off for i in f) for f in p[3]]
        slot += [names.index(p[1])] * len(p[3]); off += len(p[2])
    me = bpy.data.meshes.new(obj)
    me.from_pydata(V.tolist(), [], faces)
    for n in names:
        me.materials.append(mats[n])
    me.polygons.foreach_set("material_index", slot)
    me.polygons.foreach_set("use_smooth", [True] * len(faces))
    col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    col.data.foreach_set("color", np.concatenate([C, np.ones((len(C), 1))], 1).astype(np.float32).ravel())
    uv = me.uv_layers.new(name="UV")
    idx = np.zeros(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", idx)
    U = U[idx]
    if "Skin" in names:                                   # close the seam where the turn ends
        start = np.zeros(len(me.polygons), np.int32); me.polygons.foreach_get("loop_start", start)
        total = np.zeros(len(me.polygons), np.int32); me.polygons.foreach_get("loop_total", total)
        for a, k, m in zip(start, total, slot):
            if names[m] == "Skin":
                q = U[a:a + k, 0]
                if q.max() - q.min() > TURNS / 2:
                    U[a:a + k, 0] = np.where(q < q.max() - TURNS / 2, q + TURNS, q)
    uv.data.foreach_set("uv", U.astype(np.float32).ravel())
    me.update()
    me.normals_split_custom_set_from_vertices(unit(Nn).tolist())
    ob = bpy.data.objects.new(obj, me); scene.collection.objects.link(ob)
    ob.parent = arm
    for j, n in enumerate(NAMES):
        vg = ob.vertex_groups.new(name=n)
        col_ = np.round(Wt[:, j], 3)
        for val in np.unique(col_[col_ > 0]):
            vg.add(np.nonzero(col_ == val)[0].tolist(), float(val), "REPLACE")
    ob.modifiers.new("Rig", "ARMATURE").object = arm
    print(obj, len(V), "verts", sum(len(f) - 2 for f in faces), "triangles")
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "granda.glb"), export_format="GLB", export_yup=True, export_animations=False,
                          export_all_influences=False, export_vertex_color="ACTIVE", export_normals=True)
print("Exported granda.glb")
