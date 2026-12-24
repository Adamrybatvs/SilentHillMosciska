"""Build Pingo, Marianna's dog: a slender tricolour collie mongrel with a sleek coat, after two photographs.
Run:
    blender -b --factory-startup -P build_pingo.py

Writes godot/characters/pingo/pingo.glb   skinned body, head, ears, coat of hair cards, collar; his yellow ball apart
       godot/characters/pingo/eye.png     amber iris
pingo.gd poses the bones and picks the materials by name. The shaders and the pictures of hair are Granda's.

The method is the one of build_granda.py: one signed distance field turned into a mesh, and the same field
guides the hairs, which are walked over the skin along `flow()`. What differs is the dog: long legs, a short coat
that lies flat, a head of his own (in head units, K of a metre), ears folded half way and a tail curled over the back.
Metres, Z up, he looks along -Y (+Z in Godot), his left side is +X. Colours are linear.
"""
import bpy, math, os
import numpy as np
import openvdb

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "godot", "characters", "pingo")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(2026)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

BLACK = np.array([.0100, .0106, .0120])
WHITE = np.array([.53, .495, .44])
TAN = np.array([.36, .185, .088])
CREAM = np.array([.48, .355, .235])
GREY = np.array([.17, .16, .155])
HEAD = np.array([0, -.361, .618])                 # head joint; head space is (x, forward, up) from here,
K = 1.08                                          # in units of K metres
SIZE = .852                                       # the photograph gives the proportions; the finished dog is this much smaller
EYE = np.array([.0350, .1100, .0340])             # in head space
EYE_R = .0128 * K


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
    return np.stack([p[..., 0], HEAD[1] - p[..., 1], p[..., 2] - HEAD[2]], -1) / K


def H(x, f, z):
    return (x * K, HEAD[1] - f * K, HEAD[2] + z * K)


# ==================================================================== the skeleton
TAIL = [(0, .310, .500), (0, .352, .533), (0, .382, .577), (0, .372, .624), (0, .327, .646), (0, .280, .624), (0, .256, .576)]
RING = np.array([0, .318, .586])                  # what the tail curls round
BONES = {   # name: (parent, joint, end, reach of the muscle round it)
    "Hips": (None, (0, .225, .478), (0, .32, .475), .095),
    "Spine": ("Hips", (0, .135, .478), (0, .01, .468), .105),
    "Chest": ("Spine", (0, .01, .468), (0, -.23, .450), .115),
    "Neck": ("Chest", (0, -.196, .490), (0, -.340, .596), .085),
    "Head": ("Neck", tuple(HEAD), H(0, .223, 0), .064),
    "Jaw": ("Head", H(0, .058, -.018), H(0, .2, -.03), .001),
}
for i in range(6):
    BONES["Tail%d" % (i + 1)] = ("Tail%d" % i if i else "Hips", TAIL[i], TAIL[i + 1], .030 - .002 * i)
for s, k in ((1, "L"), (-1, "R")):
    BONES.update({
        "Ear" + k: ("Head", H(s * .046, .006, .074), H(s * .095, .025, .040), .001),
        "Fore" + k: ("Chest", (s * .076, -.215, .400), (s * .083, -.162, .287), .046),
        "Arm" + k: ("Fore" + k, (s * .083, -.162, .287), (s * .079, -.184, .098), .029),
        "Paw" + k: ("Arm" + k, (s * .079, -.184, .098), (s * .079, -.221, .02), .027),
        "Thigh" + k: ("Hips", (s * .070, .255, .440), (s * .086, .212, .274), .060),
        "Shank" + k: ("Thigh" + k, (s * .086, .212, .274), (s * .080, .306, .150), .034),
        "Foot" + k: ("Shank" + k, (s * .080, .306, .150), (s * .080, .290, .02), .027),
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


ROWS = [(-.324, .394, .034, .05, .07), (-.300, .396, .060, .080, .104), (-.250, .401, .083, .110, .136), (-.17, .405, .099, .134, .150),
        (-.10, .408, .104, .135, .150), (-.03, .418, .103, .117, .150), (.07, .432, .096, .103, .142), (.15, .444, .089, .093, .134),
        (.225, .455, .082, .079, .108), (.29, .461, .062, .058, .074), (.330, .465, .036, .038, .050)]      # y, z centre, half width, up, down


def belly(y):
    return np.interp(y, [r[0] for r in ROWS], [r[1] - r[4] for r in ROWS])


def trunk(F):
    F.loft(ROWS, .02)
    F.cone((0, -.165, .452), (0, -.330, .592), .104, .080, .05)
    F.cone((0, -.268, .390), (0, -.352, .556), .066, .060, .05)
    r = (.0225, .0195, .0175, .0160, .0145, .0125, .0085)
    for i in range(6):
        F.cone(TAIL[i], TAIL[i + 1], r[i], r[i + 1], .012 if i else .03)
    for s in (1, -1):
        F.ball((s * .072, -.200, .405), (.040, .072, .105), .04, tilt=.25)
        F.cone((s * .078, -.196, .385), (s * .083, -.164, .296), .049, .039, .03)
        F.cone((s * .083, -.163, .292), (s * .079, -.183, .105), .0365, .0230, .02, sx=.92)
        F.ball((s * .079, -.183, .100), (.0225, .0240, .024), .012)
        F.cone((s * .079, -.185, .098), (s * .079, -.202, .035), .0212, .0222, .012)
        F.ball((s * .066, .256, .405), (.054, .086, .112), .04, tilt=-.12)
        F.cone((s * .074, .250, .375), (s * .086, .216, .278), .068, .046, .03)
        F.cone((s * .086, .216, .274), (s * .080, .302, .154), .0440, .0205, .03, sx=.86)
        F.ball((s * .080, .311, .151), (.0165, .0205, .023), .012)
        F.cone((s * .080, .306, .148), (s * .080, .296, .04), .0185, .0195, .012)
        for y0 in PAW_Y:
            F.ball((s * .0795, y0, .0225), (.0265, .0325, .0215), .012)
            for j, dx in enumerate(TOES):
                front = .011 if j in (1, 2) else 0
                F.cone((s * .0795 + dx * .85, y0 - .010, .020), (s * .0795 + dx * 1.08, y0 - .031 - front, .0122), .0118, .0110, .0035)


PAW_Y = (-.213, .285)
TOES = (-.0172, -.0060, .0060, .0172)


def head_space(F, fn):
    """Call fn(add_ball, add_loft) in head space (x, forward, up)."""
    def ball(c, r, k=.012, carve=False, tilt=0.0):
        F.ball(H(*c), np.array(r) * K, k * K, carve, -tilt)

    def loft(rows, k=.012, square=2.0):
        F.loft([(HEAD[1] - f * K, HEAD[2] + z * K, w * K, u * K, d * K) for f, z, w, u, d in rows], k * K, square)
    fn(ball, loft)


def skull(ball, loft):
    ball((0, .032, .031), (.063, .074, .048), .02)                     # braincase
    ball((0, .078, .043), (.050, .050, .035), .02)                     # flat, broad forehead
    loft([(.082, .010, .050, .036, .044), (.112, .009, .0425, .0315, .045), (.140, .005, .0365, .0290, .040),
          (.166, .002, .0335, .0280, .037), (.192, .000, .0310, .0275, .034), (.209, -.001, .0245, .0225, .028)], .014, 2.35)
    for s in (1, -1):
        ball((s * .033, .016, .046), (.030, .050, .031), .016)         # the crown is almost flat from ear to ear
        ball((s * .041, .056, -.004), (.030, .050, .040), .02)         # cheek
        ball((s * .029, .094, .0555), (.020, .020, .0110), .016)       # brow
        ball((s * .025, .119, .012), (.016, .022, .014), .014)         # under the eye
        ball((s * .0185, .184, -.012), (.0140, .028, .0170), .010)     # flews
        ball((s * EYE[0], EYE[1], EYE[2]), .0166, .007)                # lids over the ball
    # the palate: everything under it belongs to the lower jaw


def cut_palate(F):
    s, (x, y, z) = F.region(H(-.09, .25, -.1), H(.09, .05, 0), 0)
    f = (HEAD[1] - y) / K; x = x / K; z = (z - HEAD[2]) / K
    roof = -.0165 - .0170 * step(.62, .90, np.maximum(np.abs(x) / np.interp(f, WF, WU), .9 * step(.186, .206, f)))
    F.carve(s, np.maximum(z - roof, .062 - f) * K, .003)


WF, WU = [.05, .118, .19, .214], [.05, .042, .032, .0265]           # half width of the upper jaw along it
JF, JU = [.035, .07, .115, .156, .180, .1935], [.038, .034, .0275, .0228, .0190, .0125]


def open_eyes(F):
    """Openings in the lids: wedges that look forwards and outwards."""
    for s in (1, -1):
        c = np.array(H(s * EYE[0], EYE[1], EYE[2]))
        sl, (x, y, z) = F.region(c - .02, c + .02, 0)
        u, v, w = eye_space((x - c[0]) / K, (y - c[1]) / K, (z - c[2]) / K, s)
        F.carve(sl, np.maximum(almond(u, w), .0040 - v) * K, .0012)


def almond(u, w):
    """Outline of the lids: wide awake, almost round, with a drawn out inner corner."""
    w = w + .0008
    return np.sqrt((u * np.where(u < 0, .80, 1.04)) ** 2 + (np.abs(w) + .0040) ** 2) - .0113


GAZE, SLANT = .30, .10


def eye_space(x, y, z, s):
    """Offsets from the middle of an eye -> across, out of the face, up."""
    f = -y; x = x * s
    v = f * math.cos(GAZE) + x * math.sin(GAZE)
    u = x * math.cos(GAZE) - f * math.sin(GAZE)
    v, w = v * math.cos(.12) + z * math.sin(.12), z * math.cos(.12) - v * math.sin(.12)
    return u * math.cos(SLANT) + w * math.sin(SLANT), v, w * math.cos(SLANT) - u * math.sin(SLANT)


def jaw(ball, loft):
    loft([(.035, -.020, .038, .012, .022), (.07, -.0255, .035, .008, .026), (.115, -.0295, .0290, .006, .0225),
          (.156, -.032, .0243, .006, .0185), (.180, -.0310, .0205, .0055, .0150), (.1935, -.0300, .0138, .004, .0105)], .01, 2.2)


print("fields")
whole = Field((-.2, -.66, -.012), (.2, .46, .76), .004)           # guides the hairs
trunk(whole); head_space(whole, skull); head_space(whole, jaw)
body = Field((-.2, -.44, -.012), (.2, .46, .71), .0045)
trunk(body)
top = Field(H(-.092, .245, -.078), H(.092, -.085, .14), .0015)
head_space(top, skull); cut_palate(top); open_eyes(top)
low = Field(H(-.065, .222, -.078), H(.065, -.065, .008), .0017)
head_space(low, jaw)


# ==================================================================== his colours, from the photographs
def noise(p, scale, seed):
    r = np.random.default_rng(seed)
    out = np.zeros(len(p))
    for _ in range(5):
        k = r.normal(0, 1, 3) * scale
        out += np.sin(p @ k + r.uniform(0, 6.28))
    return out / 3.2


def coat(p, fuzz=0.0):
    """Coat colour at points on the skin. The two sides of his face differ, as in the photographs."""
    p = p + rng.normal(0, 1, p.shape) * fuzz
    x, f, z = to_head(p).T
    s = np.abs(x)
    y, h = p[:, 1], p[:, 2]
    left = step(-.01, .01, x)
    n1, n2, n3 = noise(p, 38, 1), noise(p, 95, 2), noise(p, 230, 3)
    N = len(p)
    # ---- trunk: black; a white shirt front from the throat to between the forelegs
    side = np.abs(p[:, 0])
    edge = -.247 + .22 * np.clip(.42 - h, -.03, .2) - .25 * np.clip(side - .075, 0, .1) + .009 * n1 + .005 * n2 - .02 * (left - .5)
    white = step(.010, -.010, y - edge) * step(.50, .46, h)
    # up the neck it narrows to the throat; on his right it runs up behind the cheek in streaks
    q = p - v3(0, -.200, .462)
    front = q @ v3(0, -.606, -.795)
    bib = front - side * np.where(x > 0, .62, .05) + .012 * n1 + .008 * n2 - .02 * (1 - left) * step(.2, .8, n2)
    white = np.maximum(white, step(-.007, .007, bib) * step(.42, .46, h) * step(-.17, -.20, y))
    under = step(.020, .004, h - belly(y) + .006 * n2) * step(.060, .035, side) * step(-.24, -.19, y) * step(.20, .17, y)
    white = np.maximum(white, under)
    groin = step(.040, .018, np.hypot((y - .150) * .8, (h - .318) * 1.1) + .006 * n1) * step(.080, .060, side)
    white = np.maximum(white, groin)
    # a narrow cream stripe down the back of each thigh
    mid = np.interp(h, [.33, .40, .47], [.340, .345, .322]); wide = np.interp(h, [.33, .36, .43, .48], [.0, .006, .009, .005])
    cream = .55 * step(.007, -.005, np.abs(y - mid) - wide + .005 * n2 + .002 * n3) * step(.022, .038, side) * step(.325, .345, h) * step(.49, .47, h)
    c = mix(mix(np.broadcast_to(BLACK, p.shape), CREAM * 1.1, cream), WHITE, white)
    # forelegs: black to the elbow, a tan cuff, then white with a few dark hairs
    fore = step(.0, -.06, y) * step(.30, .285, h)
    inner = step(.080, .066, side)
    cuff = .262 + .012 * n1 + .030 * inner - .25 * np.clip(y + .170, -.03, .03)
    tan_ = step(.008, -.008, h - cuff) * fore
    c = mix(c, TAN * (1 + .16 * n3[:, None]), tan_)
    paw = step(.012, -.012, h - (.208 + .012 * n1 - .20 * np.clip(y + .170, -.03, .03))) * fore
    c = mix(c, WHITE, paw)
    c = mix(c, GREY, fore * paw * step(1.0, 1.35, noise(p, 420, 21)) * step(.05, .10, h) * .7)
    # hind legs: tan shins and hocks, darker behind, cream on the inside, white toes
    hind = step(.08, .12, y) * step(.315, .30, h)
    ins = step(.086, .070, side)
    shin = .225 + .8 * np.clip(.245 - y, -.08, .04) + .010 * n1 + .060 * ins
    tan_ = step(.012, -.012, h - shin) * hind
    axis = np.interp(h, [.04, .15, .28], [.296, .306, .214])
    rear = step(-.004, .010, y - axis + .002 * n3) * (1 - ins) * step(.045, .07, h) * step(.29, .25, h)
    shade_ = mix(mix(np.broadcast_to(TAN * .88, p.shape), CREAM * .8, ins * .65), BLACK * 2.2, rear * .85)
    c = mix(c, shade_ * (1 + .14 * n3[:, None]), tan_)
    c = mix(c, WHITE, step(.014, -.014, h - (.050 + .060 * ins + .010 * n1)) * hind)
    # the tail: black, cream hairs underneath (outwards in the curl) and at the tip
    tail = step(.318, .336, y) * step(.508, .522, h)
    tail = np.maximum(tail, step(.545, .562, h) * step(.21, .235, y))
    out = unit(np.stack([p[:, 0], y - RING[1], h - RING[2]], -1))
    rad = np.hypot(y - RING[1], h - RING[2])
    ang = np.arctan2(h - RING[2], y - RING[1])
    fringe = step(.066, .074, rad) * step(.012, .006, side) * step(-1.2, -.6, ang) * step(1.3, .7, ang)
    c = mix(c, np.broadcast_to(BLACK, p.shape), tail)
    c = mix(c, CREAM * .8, tail * np.maximum(fringe * .6 * step(.6, 1.4, n3), .8 * step(.585, .573, h) * step(.280, .268, y)))
    # ---- neck: more white on his right, black comes forward on his left
    throat = step(.004, -.004, z + .050 + .35 * np.clip(.03 - f, 0, .10) * (left - .25) + .006 * n1 + .004 * n2) * step(-.05, -.01, f)
    c = mix(c, WHITE, throat * (1 - tail) * step(-.14, -.20, y))
    isear = step(-.03, .012, f) * step(-.085, -.055, z)
    out = c.copy(); m = isear > 0
    if m.any():
        out[m] = mix(c[m], face(p[m], n1[m], n2[m], n3[m]), isear[m])
    return out


# The markings of his face are outlines on the portrait, in its pixels. The camera of the portrait was fitted to his
# eyes, nose and lips, so a point of the head finds its own place in the photograph.
CAMERA = (-.0349, .1234, .4061), (-.1192, -.4560, -.0158), 929.0, (289.5, 638.5)      # right, up, forward of the head joint at K = .92; yaw, pitch, roll
BLAZE = [(270, 330), (264, 338), (268, 350), (274, 365), (279, 380), (284, 400), (289, 420), (292, 440), (295, 460), (298, 480), (301, 500), (305, 518),
         (311, 534), (312, 548), (298, 570), (283, 586), (264, 600), (248, 614), (233, 632), (222, 648), (206, 652), (192, 644), (186, 630), (168, 640),
         (168, 700), (200, 790), (330, 830), (440, 780), (432, 640), (400, 612), (384, 598), (379, 580), (372, 562), (362, 548), (350, 534), (340, 518),
         (331, 498), (325, 480), (319, 460), (314, 440), (309, 420), (303, 400), (296, 385), (289, 366), (283, 350), (277, 336)]
BROWS = [[(213, 424), (226, 417), (245, 417), (258, 427), (268, 444), (277, 460), (278, 478), (269, 491), (255, 497), (245, 490), (239, 475), (233, 460),
          (229, 446), (216, 436), (205, 434)],
         [(319, 440), (323, 425), (334, 415), (350, 412), (363, 418), (374, 429), (362, 436), (354, 450), (352, 465), (347, 480), (338, 491), (328, 482), (320, 466)]]
LASH = [[(160, 459), (175, 446), (200, 438), (213, 445), (205, 455), (185, 455), (168, 467)], [(366, 422), (385, 434), (405, 452), (398, 459), (380, 448), (362, 438)]]
CHEEKS = [[(125, 497), (138, 503), (149, 520), (165, 534), (185, 547), (205, 551), (219, 560), (215, 580), (206, 600), (199, 620), (191, 629), (182, 626),
           (165, 628), (146, 618), (126, 602), (113, 575), (104, 548), (107, 525), (117, 508)],
          [(415, 488), (426, 498), (440, 520), (438, 552), (424, 572), (406, 588), (396, 606), (388, 622), (381, 606), (384, 585), (388, 565), (392, 545), (400, 525), (408, 506)]]
SMUDGE = [(114, 572), (135, 564), (154, 570), (171, 588), (180, 604), (183, 620), (165, 630), (142, 620), (122, 602)]
SOOT = [(262, 672), (278, 648), (300, 638), (318, 616), (330, 604), (342, 618), (352, 638), (374, 648), (392, 668)]       # dark hairs behind the nose


def portrait(p):
    """Pixels of the portrait and how squarely the camera saw the spot (0..1)."""
    c, (a, b, r), focus, mid = CAMERA
    ca, sa, cb, sb, cr, sr = math.cos(a), math.sin(a), math.cos(b), math.sin(b), math.cos(r), math.sin(r)
    turn = np.array([[ca, 0, sa], [0, 1, 0], [-sa, 0, ca]]) @ np.array([[1, 0, 0], [0, cb, -sb], [0, sb, cb]]) @ np.array([[cr, -sr, 0], [sr, cr, 0], [0, 0, 1]])
    h = to_head(p)[:, [0, 2, 1]] * .92 - np.array(c)
    v = h @ turn
    n = whole.normal(p, .008)
    see = -(unit(h) * np.stack([n[:, 0], n[:, 2], -n[:, 1]], -1)).sum(1)
    return np.stack([mid[0] + focus * v[:, 0] / -v[:, 2], mid[1] - focus * v[:, 1] / -v[:, 2]], -1), step(.05, .28, see)


def within(poly, q):
    """Distance in pixels to an outline, positive inside."""
    a = np.array(poly, float); b = np.roll(a, -1, 0)
    best, odd = np.full(len(q), 1e9), np.zeros(len(q), bool)
    for u, v in zip(a, b):
        e = v - u; w = q - u
        t = np.clip((w @ e) / (e @ e), 0, 1)
        best = np.minimum(best, np.hypot(*(w - t[:, None] * e).T))
        up = (u[1] <= q[:, 1]) != (v[1] <= q[:, 1])
        if e[1]:
            odd ^= up & (q[:, 0] < u[0] + (q[:, 1] - u[1]) / e[1] * e[0])
    return np.where(odd, best, -best)


def face(p, n1, n2, n3):
    x, f, z = to_head(p).T
    s = np.abs(x); left = step(-.01, .01, x)
    q, see = portrait(p)
    fine = rng.normal(0, 1, len(p))                                                # hair by hair
    rag = .9 * n2 + .9 * n3 + .8 * fine
    blend = lambda photo, rule: photo * see + rule * (1 - see)
    # white. Between his right eye and the nose it dissolves into the black in grey ticks
    grey = step(560, 590, q[:, 1]) * step(318, 296, q[:, 0])
    white = step(-1, 1, (within(BLAZE, q) + rag + grey * (6 * fine + 3)) / (2.2 + 4.5 * grey))
    white = white * step(-.004, .004, f)
    back_ = np.where(x > 0, np.interp(z, [-.030, -.015, .0, .015, .03], [.102, .108, .122, .142, .160]),
                     np.interp(z, [-.030, -.020, -.010, .0, .015], [.104, .114, .140, .165, .188]))
    white = blend(white, step(-.003, .003, f - back_ + .0035 * n2 + .002 * n3))
    # tan: a comma over each eye, brindled cheeks, a hint over the lids
    brow = np.maximum(*(step(-1.5, 3.5, within(o, q) - 1.5 + 1.2 * rag) for o in BROWS))
    lash = np.maximum(*(step(-1, 3, within(o, q) + 1.5 * rag) for o in LASH)) * np.clip(.02 + .22 * fine, 0, .5)
    cheek = np.maximum(*(step(-2.5, 4.5, within(o, q) - 1 + 1.8 * rag) for o in CHEEKS))
    own = np.hypot((f - .078) * .95, (z - .004) + (f - .078) * .35)                    # the side of the left cheek, from the other photograph
    own = np.where(x > 0, step(.004, -.004, own - .0195 + .0030 * n2), step(.004, -.004, np.hypot((f - .080) * .8, z + .006) - .034 + .003 * n2) * step(.03, .04, s))
    cheek = blend(cheek, own * step(.03, .04, s)) * step(.012, .034, f) * np.where(x > 0, step(.122, .108, f), 1)
    smudge = step(-6, 6, within(SMUDGE, q) + 3 * rag) * see * (1 - left)
    streak = noise(p * [1, .35, 1], 900, 31)
    brindle = np.clip(.60 + .24 * n3 + .22 * fine + .34 * streak, .06, 1) * (1 - .82 * smudge)
    c = np.broadcast_to(BLACK, p.shape)
    c = mix(c, TAN * (.95 + .16 * n1[:, None]), np.clip(np.maximum(lash, cheek * brindle), 0, 1))
    c = mix(c, TAN * 1.30 * (1 + .10 * n3[:, None]), brow * see * np.clip(.88 + .16 * n3 + .16 * fine, .35, 1) * step(.02, .05, z))
    c = mix(c, WHITE, white)
    under_ = step(-.024, -.034, z + .003 * n1 + .10 * np.clip(.07 - f, 0, .1) + .012 * step(.10, .07, f))
    c = mix(c, WHITE, under_)
    c = mix(c, GREY * .55, white * see * step(-6, 14, within(SOOT, q) + 5 * fine) * np.clip(.30 + .30 * fine, 0, .85))
    freckle = step(1.05, 1.3, noise(p, 520, 11)) * step(.13, .15, f) * step(.012, -.005, np.abs(z - .006) - .02)
    c = mix(c, GREY, freckle * .45)
    e = np.stack([s, f, z], -1) - EYE
    u, v, w = eye_space(e[:, 0], -e[:, 1], e[:, 2], 1)
    c = mix(c, BLACK * .6, step(.0060, .0034, almond(u, w) + .0005 * n2) * (v > 0) * (np.linalg.norm(e, axis=1) < .028))
    return c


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
    under = step(-.2, -.75, n[:, 2])
    front = step(-.17, -.24, y)
    t = g("Hips", "Spine", "Chest")
    rump = step(.27, .32, y) * step(.50, .47, h)
    put(t * (1 - front) * (1 - rump), (sx * .22, 1.0, -.10 - .55 * side), .034 + .012 * under, .10, 1 - .45 * under, .45)
    put(t * (1 - front) * rump, (sx * .15, .45, -1.0), .050, .24, .75, .5)
    put(t * front, (sx * .20, .28, -1.0), .052, .20, .86, .5)
    nk = g("Neck")
    low_ = step(.35, -.25, n[:, 2] + .5 * n[:, 1])
    put(nk, (sx * (.30 + .1 * low_), .85 - .55 * low_, -.45 - .65 * low_), .040 + .018 * low_, .17, .90, .4)
    fu = g("ForeL", "ForeR")
    back = step(.1, .7, n[:, 1])
    put(fu, (sx * .1, .45 + .3 * back, -1.0), .024 + .014 * back, .13, .95 - .25 * back, .3)
    fl = g("ArmL", "ArmR")
    put(fl, (0, .10 + .75 * back, -1.0), .0125 + .020 * back * step(.12, .20, h), .10 + .10 * back, .97 - .45 * back, .2)
    tu = g("ThighL", "ThighR")
    put(tu, (sx * .1, .55 + .25 * back, -1.0), .030 + .026 * back, .11 + .12 * back, .95 - .30 * back, .4)
    tl = g("ShankL", "ShankR")
    put(tl, (0, .35 + .5 * back, -1.0), .0140 + .014 * back * step(.16, .24, h), .10 + .08 * back, .97 - .4 * back, .2)
    put(g("PawL", "PawR", "FootL", "FootR"), (0, .15 - .9 * step(.05, .02, h), -.9), .0100, .09, 1.0, 0)
    outer = unit(p - RING - v3(1, 0, 0) * (p - RING)[:, :1])
    for i in range(6):
        q = "Tail%d" % (i + 1)
        a, b = v3(*BONES[q][1]), v3(*BONES[q][2])
        d = unit(b - a)
        out = p - a - ((p - a) @ d)[:, None] * d
        out = unit(out)
        away = step(-.3, .6, (out * outer).sum(1)) if i else np.full(N, .3)          # hairs on the outside of the curl are the long ones
        m = d * (.75 - .20 * away)[:, None] + out * (.35 + .75 * away)[:, None]
        put(g(q), tuple(m.T), (.042 + (.042 if i < 5 else .028) * away) * (.75 if i == 0 else 1), .35, .0, .5)
    # the head: back from the nose, up over the forehead, longer behind the cheeks
    q = to_head(p); f = q[:, 1]
    hd = g("Head")
    down = np.clip(-n[:, 2], 0, 1)
    le = np.interp(f, [-.03, .02, .05, .09, .13, .17, .23], [.034, .024, .018, .0120, .0095, .0078, .0060])
    le = le * (1 + .55 * step(.03, -.02, q[:, 2]) * step(.08, .04, f))
    put(hd, (sx * .34, 1.0, -.28 * np.abs(n[:, 0]) - .5 * down * step(.12, .05, f)), le, .075 + .10 * step(.06, .0, f), .97, .1)
    e = np.linalg.norm(np.abs(q) * [1, 1, 1] - EYE, axis=1)
    e = np.where(q[:, 2] > 0, e, 9)
    length[:] = np.where(e < .05, np.minimum(length, np.maximum(.0034, (e - .0150) * 1.25)), length)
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


def cards(name, path, side, normal, width, colour, w, kind="Coat", cols=3, edges=None, tips=None):
    """Strips of hair along path (N, steps, 3). Each is bent across, so that light rolls over a lock."""
    N, S = path.shape[:2]
    long = kind == "Coat"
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
    c = np.broadcast_to(colour[:, None, None, :], v.shape) if edges is None else np.broadcast_to(edges(u)[:, None], v.shape)
    if tips is not None:                                  # colour of the tips and how far they take it
        c = mix(c, tips[0][:, None, None, :], tips[1][:, None, None] * step(.30, .95, t)[None, :, None])
    base = np.arange(N)[:, None, None] * S * cols + np.arange(S - 1)[None, :, None] * cols + np.arange(cols - 1)[None, None]
    f = np.stack([base, base + 1, base + cols + 1, base + cols], -1).reshape(-1, 4)
    add(name, kind, v.reshape(-1, 3), f, c.reshape(-1, 3), uv.reshape(-1, 2), nn.reshape(-1, 3), np.repeat(w, S * cols, 0))


def grow(name, root, w, per_width, steps, kind="Short", cols=2, tips=None):
    long = kind == "Coat"
    N = len(root)
    n = whole.normal(root)
    flow, length, lift, cling, wave = style(root, n, w)
    length = length * rng.uniform(.78, 1.18, N)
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
    if long:                                              # locks a few centimetres across catch the light one after another
        norms = unit(norms + .20 * np.stack([noise(root * [1, .6, 1], 55, q) for q in (41, 42, 43)], -1)[:, None])
    twist = rng.normal(0, .22, (N, 1, 1))
    sides = unit(sides * np.cos(twist) + norms * np.sin(twist))
    dark = np.exp(rng.normal(0, .07 if long else .04, (N, 1)))
    width = np.maximum(length * per_width, .0036) * rng.uniform(.8, 1.2, N)

    # What one sees of a hair is its outer half, so it takes the colour of the spot that it covers, not of its root.
    seen = root + (path[:, -1] - root) * (.55 if name in ("CoatFace", "CoatNape", "CoatLegs") else .25)

    def edges(u):
        return np.stack([np.clip(coat(seen + sides[:, 0] * (q * width / 2)[:, None], .0014 if long else .0004) * dark, 0, .70) for q in u], 1)
    cards(name, path, sides, norms, width, None, w, kind, cols, edges, tips(seen) if tips else None)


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
    """The skin under the hairs lies in their shade, less so where they are short; the toes part in dark lines."""
    q = weights(v)
    legs = sum(q[:, NAMES.index(b + k)] for b in ("Arm", "Paw", "Shank", "Foot") for k in "LR")
    c = coat(v)
    c = c * (.70 + .30 * np.maximum(legs, step(.10, .03, c[:, 1])))[:, None]
    a = np.abs(np.abs(v[:, 0]) - .0795)
    for y0 in PAW_Y:
        gap = np.minimum(np.abs(a), np.abs(a - .0122)) + .0010 * noise(v, 200, 5)
        slit = step(.0030, .0008, gap) * step(.040, .030, v[:, 2]) * step(y0 - .012, y0 - .024, v[:, 1]) * step(y0 - .08, y0 - .07, v[:, 1])
        c = mix(c, v3(.045, .034, .030), slit * .85)
    return c


add("Body", "Skin", bv, bf, shade(bv), wound(bv), n=body.normal(bv, .006), w=w)

tv, tf = top.mesh(.25)
hs = to_head(tv)
c = coat(tv, .0006)
# inside the lips: the vault of the palate, pink in the middle and dark towards the gums
tn = top.normal(tv, .002)
across = np.abs(hs[:, 0]) / np.interp(hs[:, 1], WF, WU)
inside = step(-.0138, -.0152, hs[:, 2]) * (hs[:, 1] > .060) * (hs[:, 1] < .204) * step(.93, .84, across)
inward = np.maximum(step(-.10, -.40, tn[:, 2]), step(.05, .35, -np.sign(hs[:, 0]) * tn[:, 0]))
c = mix(c, mix(np.broadcast_to(v3(.200, .085, .078), c.shape), v3(.030, .014, .013), step(.35, .66, across)), inside * inward)
lip = step(-.0245, -.0275, hs[:, 2]) * (hs[:, 1] > .062) * np.maximum(step(-.15, -.45, top.normal(tv, .003)[:, 2]), step(-.0290, -.0315, hs[:, 2]))
c = mix(c, v3(.012, .010, .010), lip)
hw = weights(tv)
hw = np.where((hs[:, 1] > .03)[:, None], only("Head", len(tv)), hw)
add("Face", "Skin", tv, tf, c, wound(tv), n=top.normal(tv, .0024), w=hw)

lv, lf = low.mesh(.3)
ls = to_head(lv); ln = low.normal(lv, .003)
c = coat(lv, .0006)
rim = np.abs(ls[:, 0]) / np.interp(ls[:, 1], JF, JU)
c = mix(c, v3(.13, .028, .028), step(.55, .8, ln[:, 2]) * step(.74, .60, rim))
c = mix(c, v3(.012, .010, .010), step(-.05, .35, ln[:, 2]) * np.maximum(step(.85, .6, ln[:, 2]), step(.60, .74, rim)))
add("JawSkin", "Skin", lv, lf, c, wound(lv), n=ln, w=only("Jaw", len(lv)))

print("coat")


def lengths(p):
    return style(p, whole.normal(p), weights(p))[1]


def is_tail(p):
    q = weights(p)
    return sum(q[:, NAMES.index("Tail%d" % (i + 1))] for i in range(6)) > .5


def is_ruff(p):                                             # throat, shirt front and breeches: longer and looser
    return (lengths(p) > .044) & ~is_tail(p)


def sleek(p):
    le = lengths(p); h = to_head(p)
    head = (h[:, 1] > .035) & (h[:, 2] > -.06)
    return np.where(head | (le < .018) | is_tail(p), 0, 1 / np.maximum(le, .02) ** 1.4)


root = scatter(bv, bf, sleek, 18500)
grow("CoatSleek", root, weights(root), .33, 4, kind="Coat", cols=2)
root = scatter(bv, bf, lambda p: is_ruff(p).astype(float), 1700)
grow("CoatRuff", root, weights(root), .30, 5, kind="Coat", cols=3)


def pale(p):
    """The long hairs on the outside of the curl are black at the root and fawn at the tip."""
    r = p - RING
    a = np.arctan2(r[:, 2], r[:, 1])
    out = step(.062, .076, np.hypot(r[:, 1], r[:, 2])) * step(-1.2, -.5, a) * step(1.35, .5, a)
    return np.broadcast_to(CREAM * [.72, .80, .92], p.shape), np.clip(out * (.46 + .30 * noise(p, 60, 31) + .14 * rng.normal(0, 1, len(p))), 0, .9)


root = scatter(bv, bf, lambda p: is_tail(p).astype(float), 8200)
grow("CoatTail", root, weights(root), .085, 5, kind="Coat", cols=2, tips=pale)
# the crown and cheeks run into the neck
root = scatter(tv, tf, lambda p: ((to_head(p)[:, 1] < .055) & (to_head(p)[:, 1] > -.045)).astype(float), 1500)
grow("CoatNape", root, weights(root), .42, 4, kind="Coat", cols=2)


def short(p):
    le = lengths(p)
    return np.where((le < .021) & (to_head(p)[:, 1] < .0) & ~is_tail(p), 1 / np.maximum(le, .010), 0)


root = scatter(bv, bf, short, 5200)
grow("CoatLegs", root, weights(root), .42, 3)


def facial(p):
    h = to_head(p)
    e = np.linalg.norm(np.stack([np.abs(h[:, 0]), h[:, 1], h[:, 2]], -1) - EYE, axis=1)
    n = top.normal(p, .003)
    ok = (h[:, 1] > .030) & (h[:, 1] < .211) & (e > .0170) & ~((h[:, 2] < -.0290) & (h[:, 1] > .066)) & ~((n[:, 2] < -.5) & (h[:, 1] > .066))
    return ok / np.interp(h[:, 1], [.03, .1, .22], [.022, .011, .007]) ** .9


root = scatter(tv, tf, facial, 17000)
grow("CoatFace", root, only("Head", len(root)), .28, 3)
root = scatter(lv, lf, lambda p: ((low.normal(p, .003)[:, 2] < .25) & (to_head(p)[:, 1] > .03)).astype(float), 1100)
grow("CoatJaw", root, only("Jaw", len(root)), .42, 3)


# ==================================================================== ears: they rise, fold over and hang outwards
EAR = np.array([(.036, -.004, .060), (.0450, .002, .0790), (.0590, .008, .0850), (.0755, .015, .0770), (.0910, .021, .0610), (.1035, .026, .0405),
                (.1120, .029, .0215), (.1165, .030, .0075)])
EAR_W = np.array([.050, .057, .057, .054, .049, .040, .026, .006])
FRONT = np.array([-.50, .80, -.15])                        # the front edge leans in, so that the flap shows from the front


def ears():
    rows, half = 27, 6
    for s, bone in ((1, "EarL"), (-1, "EarR")):
        tt = np.linspace(0, 1, rows)
        k = np.linspace(0, 1, len(EAR))
        lop = np.array([0, .1, .4, .6, .8, 1.0, 1.0, 1.0])[:, None] * (v3(0, 0, 0) if s < 0 else v3(.0115, -.002, .010))      # the left one is carried higher
        m = np.stack([np.interp(tt, k, (EAR + lop)[:, j]) for j in range(3)], -1)
        for _ in range(4):
            m[1:-1] = m[:-2] * .25 + m[1:-1] * .5 + m[2:] * .25
        wd = np.interp(tt, k, EAR_W)
        wd[1:-1] = wd[:-2] * .25 + wd[1:-1] * .5 + wd[2:] * .25
        along = unit(np.gradient(m, axis=0))
        fwd = unit(FRONT - along * (along @ FRONT)[:, None])
        outer = unit(np.cross(fwd, along)); outer *= np.sign(outer[rows // 2, 0])
        us = np.linspace(-1, 1, 2 * half + 1)
        cup = (us ** 2)[None, :, None] * np.interp(tt, [0, .3, 1], [.016, .010, .006])[:, None, None]
        mv = m[:, None] + fwd[:, None] * (us[None, :, None] * wd[:, None, None] / 2) - outer[:, None] * cup
        sheets = [mv + outer[:, None] * off * (1 - np.abs(us)[None, :, None] ** 6) for off in (.0017, -.0017)]
        cols = 2 * half + 1
        v = np.concatenate([q.reshape(-1, 3) for q in sheets])
        n = np.concatenate([np.repeat(outer[:, None], cols, 1).reshape(-1, 3), -np.repeat(outer[:, None], cols, 1).reshape(-1, 3)])
        f = []
        for q, o in ((0, 0), (1, rows * cols)):
            for i in range(rows - 1):
                for j in range(cols - 1):
                    a = o + i * cols + j
                    f.append((a, a + 1, a + cols + 1, a + cols) if q == (0 if s > 0 else 1) else (a + cols, a + cols + 1, a + 1, a))
        inner = np.broadcast_to(v3(.110, .055, .038), (rows, cols, 3)) * np.interp(np.abs(us), [0, .7, 1], [1, .75, .35])[None, :, None]
        c = np.concatenate([np.tile(BLACK * .85, (rows * cols, 1)), inner.reshape(-1, 3)])
        place = lambda q: np.stack([q[..., 0] * s * K, HEAD[1] - q[..., 1] * K, HEAD[2] + q[..., 2] * K], -1)
        turn = lambda q: np.stack([q[..., 0] * s, -q[..., 1], q[..., 2]], -1)
        uv = np.stack([np.tile(us[None] * .5, (rows, 1)), np.tile(-tt[:, None] * 2.0, (1, cols))], -1).reshape(-1, 2)
        add("Ear", "Skin", place(v), f, c, uv=np.concatenate([uv, uv]), n=turn(n), w=only(bone, len(v)))
        # short velvet outside; brown wisps along the front edge and in the opening
        N = 900
        wisp = rng.random(N) < .26
        a = np.where(wisp, rng.uniform(.02, .55, N), rng.beta(1.0, 1.0, N) * .97); b = np.where(wisp, rng.uniform(.55, 1.0, N), rng.uniform(-1, 1, N))
        at = lambda q, col: np.stack([np.interp(q, tt, col[:, j]) for j in range(3)], -1)
        length = np.where(wisp, .021, .015 + .008 * (1 - a)) * rng.uniform(.75, 1.2, N)
        S = 4; path, norms, sides = [], [], []
        for i in range(S):
            q = a + i / (S - 1) * length / .133
            over = np.clip(q - 1, 0, None); q = np.clip(q, 0, 1)
            o = at(q, outer) * np.where(wisp, -1, 1)[:, None]
            base = at(q, m) + at(q, fwd) * (b * np.interp(q, tt, np.maximum(wd, .012)) / 2)[:, None] - at(q, outer) * (np.interp(q, tt, [0] * 0 + list(np.interp(tt, [0, .3, 1], [.016, .010, .006]))) * b ** 2)[:, None]
            base = base + v3(0, 0, -.133) * over[:, None]
            path.append(base + o * (.0018 + (.0022 + .004 * wisp) * i / (S - 1))[:, None])
            norms.append(unit(o + at(q, fwd) * (b * .45)[:, None])); sides.append(at(q, fwd))
        path, norms, sides = (np.stack(q, 1) for q in (path, norms, sides))
        col = np.where(wisp[:, None], TAN * .62, BLACK) * np.exp(rng.normal(0, .15, (N, 1)) * np.where(wisp, 2, 1)[:, None])
        cards("CoatEar", place(path), turn(sides), turn(norms), np.where(wisp, .006, .0085), col, only(bone, N), "Coat", 2)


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
    c = v3(*H(s * EYE[0], EYE[1], EYE[2])) + v3(-s * math.sin(GAZE), math.cos(GAZE), 0) * .0010
    look = v3(s * math.sin(GAZE * .55), -math.cos(GAZE * .55), .02)
    v, f, uv, n = sphere(c, EYE_R, pole=look)
    d = (v - c) @ unit(look) / EYE_R
    v = v + unit(look) * (np.clip(d - .78, 0, None) * .0050)[:, None]      # cornea
    add("Eye", "Eye", v, f, uv=uv, n=n, w=only("Head", len(v)))

nose = Field(H(-.034, .252, -.024), H(.034, .190, .036), .0010)
blob = lambda c, r, k, **o: nose.ball(H(*c), np.array(r) * K, k * K, **o)
blob((0, .2065, .0020), (.0160, .0140, .0120), .006)
blob((0, .2145, .0035), (.0115, .0105, .0085), .008)
blob((0, .2125, -.0050), (.0095, .0090, .0062), .005)
for s in (1, -1):
    blob((s * .0100, .2125, -.0005), (.0070, .0112, .0082), .005)
    blob((s * .0084, .2250, -.0010), (.0036, .0080, .0030), .0025, carve=True)
    blob((s * .0145, .2185, -.0040), (.0055, .0075, .0013), .0020, carve=True)
blob((0, .2255, -.0055), (.0006, .004, .010), .0018, carve=True)
v, f = nose.mesh(.15)
q = to_head(v)
hole = step(.0062, .0040, np.hypot(np.abs(q[:, 0]) - .0082, q[:, 2] + .0010)) * step(.2230, .2205, q[:, 1])
add("Nose", "Nose", v, f, mix(np.broadcast_to(v3(.030, .025, .024), v.shape), v3(.003, .002, .002), hole), uv=q[:, [0, 2]] * 100, n=nose.normal(v, .0013), w=only("Head", len(v)))

tongue_rows = []
for i in range(17):
    t = i / 16
    fy = .070 + .119 * t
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
    spike(H(s * .0152, .188, -.016), H(s * .0158, .189, -.0275), .0025, "Head", "Tooth")
    spike(H(s * .0127, .179, -.028), H(s * .0134, .1810, -.0180), .0022, "Jaw", "Tooth")
    for j in range(3):
        x = .0035 + .0045 * j
        spike(H(s * x, .1945 - .0018 * j, -.017), H(s * x, .1950 - .0018 * j, -.0230), .0017, "Head", "Tooth", 6)
        spike(H(s * x * .8, .1865 - .0015 * j, -.0275), H(s * x * .8, .1880 - .0015 * j, -.0225), .0015, "Jaw", "Tooth", 6)
    for j in range(8):
        fy = .176 - j * .0095
        wide_ = np.interp(fy, [.104, .18], [.0275, .0184])
        spike(H(s * wide_, fy, -.018), H(s * wide_, fy, -.0238 - .0012 * (j == 5)), .0045, "Head", "Tooth", 6)
        spike(H(s * (wide_ - .0045), fy - .005, -.0290), H(s * (wide_ - .0045), fy - .005, -.0238), .0042, "Jaw", "Tooth", 6)
    for y0, bone in zip(PAW_Y, ("Paw", "Foot")):
        for j, dx in enumerate(TOES):
            fr = .011 if j in (1, 2) else 0
            spike((s * .0795 + dx * 1.04, y0 - .037 - fr, .0125), (s * .0795 + dx * 1.08, y0 - .0495 - fr, .0040), .0030, bone + ("L" if s > 0 else "R"), "Claw", 6)


def whiskers():
    """Pale, bent hairs from the lips and a few over the eyes."""
    v, f, n, k = [], [], [], 0
    for s in (1, -1):
        for j in range(13):
            root = v3(s * rng.uniform(.026, .031), .150 + .042 * rng.random(), rng.uniform(-.016, .002))
            way = unit(v3(s * 1.0, rng.uniform(-.35, .30), rng.uniform(-.45, .30))); long_ = rng.uniform(.030, .055)
            for i in range(6):
                t = i / 5
                at = root + way * long_ * t + v3(-s * .006, -.004, -.013) * t * t
                wide_ = .00036 * (1 - .8 * t)
                for d in (v3(0, 0, 1), v3(0, 0, -1)):
                    v.append(H(*(at + d * wide_))); n.append((s, -.3, .2))
                if i:
                    f.append((k - 2, k - 1, k + 1, k))
                k += 2
    add("Whiskers", "Whisker", np.array(v), f, c=np.tile(v3(.62, .60, .56), (len(v), 1)), n=unit(np.array(n)), w=only("Head", len(v)))


whiskers()


# ==================================================================== collar with a ring and a tag
def collar():
    a, b = v3(*BONES["Neck"][1]), v3(*BONES["Neck"][2])
    ax = unit(unit(b - a) + v3(0, -.05, .25)); c0 = a + (b - a) * .42
    e1 = v3(1, 0, 0); e2 = unit(np.cross(ax, e1))
    seg = 72; ang = np.arange(seg + 1) / seg * 2 * math.pi
    way = e1 * np.cos(ang)[:, None] + e2 * np.sin(ang)[:, None]
    r = np.full(seg + 1, .03)
    for _ in range(60):
        r += np.clip(.0095 - whole.at(c0 + way * r[:, None]), -.004, .004)
    v, f, n = [], [], []
    prof = [(-.0040, 0), (-.0036, .0014), (0, .0019), (.0036, .0014), (.0040, 0)]
    for j in range(seg + 1):
        for z, o in prof:
            v.append(c0 + way[j] * (r[j] + o) + ax * z); n.append(way[j] + ax * z * 40)
    m = len(prof)
    for j in range(seg):
        for i in range(m - 1):
            q = j * m + i
            f.append((q, q + 1, q + m + 1, q + m))
    v = np.array(v)
    t = triangles(v, f); g = np.cross(v[t[0][1]] - v[t[0][0]], v[t[0][2]] - v[t[0][0]])
    if g @ np.array(n[0]) < 0:
        f = [q[::-1] for q in f]
    add("Collar", "Collar", v, f, c=np.tile(v3(.030, .022, .018), (len(v), 1)), n=unit(np.array(n)), w=only("Neck", len(v)))
    j = int(np.argmin((c0 + way * r[:, None])[:, 1] * .6 + (c0 + way * r[:, None])[:, 2]))     # the lowest point in front
    hook = c0 + way[j] * (r[j] + .003)

    def torus(c, R, q, axis, material):
        axis = unit(axis); u = unit(np.cross(axis, v3(.2, .3, 1))); w_ = np.cross(axis, u)
        v, f, n = [], [], []
        for i in range(25):
            p = 2 * math.pi * i / 24; o = u * math.cos(p) + w_ * math.sin(p)
            for l in range(9):
                p2 = 2 * math.pi * l / 8; d = o * math.cos(p2) + axis * math.sin(p2)
                v.append(c + o * R + d * q); n.append(d)
                if i and l:
                    k = len(v) - 1; f.append((k - 10, k - 9, k, k - 1))
        add("Ring", material, np.array(v), f, n=np.array(n), w=only("Neck", len(v)))
    drop = v3(0, -.10, -1.0); drop = unit(drop)
    face = v3(0, -1, .1)
    torus(hook + drop * .006, .0085, .0011, v3(1, .0, 0), "Metal")
    torus(hook + drop * .020 + v3(0, -.002, 0), .0070, .0009, face, "Metal")
    # a round tag
    c = hook + drop * .037 + v3(0, -.003, 0); u = unit(np.cross(face, drop)); v, f, n = [], [], []
    fn = unit(face)
    for q, off in ((1, .0009), (-1, -.0009)):
        o = len(v); v.append(c + fn * off); n.append(fn * q)
        for i in range(24):
            p = 2 * math.pi * i / 24
            v.append(c + (u * math.cos(p) + drop * math.sin(p)) * .0115 + fn * off); n.append(fn * q)
        for i in range(24):
            tri = (o, o + 1 + i, o + 1 + (i + 1) % 24)
            f.append(tri if q * (np.cross(v[tri[1]] - v[o], v[tri[2]] - v[o]) @ fn) > 0 else tri[::-1])
    add("Tag", "Metal", np.array(v), f, n=np.array(n), w=only("Neck", len(v)))


collar()


# ==================================================================== pictures
def save(name, rgba):
    h, wd = rgba.shape[:2]
    im = bpy.data.images.new(name, wd, h, alpha=True)
    im.colorspace_settings.name = "Non-Color"
    im.pixels.foreach_set(np.clip(rgba, 0, 1).astype(np.float32).ravel())
    im.filepath_raw = os.path.join(OUT, name); im.file_format = "PNG"; im.save()


def eye_picture():
    n = 256
    y, x = (np.mgrid[0:n, 0:n].astype(np.float32) + .5) / n * 2 - 1
    r, a = np.hypot(x, y), np.arctan2(y, x)
    fibre = .5 + .5 * np.sin(a * 46 + 2 * np.sin(a * 7)) * np.sin(a * 23 + 1.3 + 6 * r)
    t = np.clip((r - .13) / .20, 0, 1)[..., None]
    iris = (np.array([.29, .185, .110]) * (1 - t) + np.array([.45, .295, .165]) * t) * (.84 + .28 * fibre[..., None])
    ring = np.clip((r - .300) / .045, 0, 1)[..., None]
    c = iris * (1 - ring) + np.array([.085, .050, .035]) * ring
    c = c * (1 - .55 * np.clip((y + .02) / .30, 0, 1))[..., None]                              # the upper lid keeps the light off
    white = np.clip((r - .36) / .05, 0, 1)[..., None]
    c = c * (1 - white) + np.array([.42, .29, .26]) * white
    pupil = np.clip((.185 - r) / .02, 0, 1)[..., None]
    c = c * (1 - pupil) + .012 * pupil
    # the sky in the cornea and a glint: the scene's own reflections are too coarse for a ball of 2 cm
    sky = np.clip((.30 - np.hypot(x * .9, y - .10)) / .22, 0, 1)[..., None] * np.clip((y + .03) / .12, 0, 1)[..., None]
    c = c + np.array([.050, .066, .084]) * sky
    glint = np.clip((.044 - np.hypot(x + .070, (y - .100) * .85)) / .016, 0, 1)[..., None]
    c = c * (1 - glint) + np.array([.92, .95, 1.0]) * glint
    save("eye.png", np.concatenate([c, np.ones((n, n, 1))], -1))


eye_picture()


def nose_picture():
    """Normals of the pebbled leather of the nose, a tile."""
    n = 256
    pt = rng.random((230, 2)); y, x = (np.mgrid[0:n, 0:n] + .5) / n
    d = np.stack([np.hypot((x - a + .5) % 1 - .5, (y - b + .5) % 1 - .5) for a, b in pt]); d.partition(1, axis=0)
    h = step(.0, .020, d[1] - d[0])
    for _ in range(3):
        h = (h + np.roll(h, 1, 0) + np.roll(h, 1, 1) + np.roll(h, -1, 0) + np.roll(h, -1, 1)) / 5
    g = np.stack([np.roll(h, 1, 1) - np.roll(h, -1, 1), np.roll(h, 1, 0) - np.roll(h, -1, 0), np.full((n, n), .55)], -1)
    save("nose.png", np.concatenate([unit(g) * .5 + .5, np.ones((n, n, 1))], -1))


nose_picture()


def ball():
    """His yellow rubber ball, moulded with little paw prints; an object of its own, 7.4 cm across."""
    bm = bpy.data.meshes.new("PingoBall")
    import bmesh
    b = bmesh.new(); bmesh.ops.create_icosphere(b, subdivisions=5, radius=1.0)
    d = np.array([v.co[:] for v in b.verts])
    gold = math.pi * (3 - math.sqrt(5)); dent = np.zeros(len(d))
    for i in range(26):
        z = 1 - (i + .5) / 13; r = math.sqrt(1 - z * z); c = v3(r * math.cos(gold * i), r * math.sin(gold * i), z)
        u = unit(np.cross(c, v3(.3, .2, 1))); w_ = np.cross(c, u)
        for px, py, rr in ((0, -.035, .060), (-.080, .045, .030), (-.028, .085, .032), (.028, .085, .032), (.080, .045, .030)):
            q = unit(c + u * px + w_ * py)
            dent = np.maximum(dent, step(rr * 1.25, rr * .75, np.linalg.norm(d - q, axis=1)))
    seam = step(.022, .010, np.abs(d[:, 2]))
    for v, o, k in zip(b.verts, d, dent - .5 * seam):
        v.co = o * (.0460 + .0013 * k) * SIZE
    b.to_mesh(bm); b.free()
    bm.polygons.foreach_set("use_smooth", [True] * len(bm.polygons))
    m = bpy.data.materials.new("Ball"); p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (.80, .56, .010, 1); p.inputs["Roughness"].default_value = .42
    bm.materials.append(m)
    ob = bpy.data.objects.new("PingoBall", bm); scene.collection.objects.link(ob)
    ob.location = np.array(H(0, .186, -.062)) * SIZE


# ==================================================================== objects
print("objects")
arm = bpy.data.objects.new("PingoRig", bpy.data.armatures.new("PingoRig"))
scene.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="EDIT")
for n, (parent, a, b, _) in BONES.items():
    e = arm.data.edit_bones.new(n)
    a = v3(*a) * SIZE
    e.head = a; e.tail = (a[0], a[1], a[2] + .05)              # all bones stand upright: rests without rotation
    e.parent = arm.data.edit_bones[parent] if parent else None
bpy.ops.object.mode_set(mode="OBJECT")
mats = {}
for n, c, r in (("Coat", (1, 1, 1), .7), ("Short", (1, 1, 1), .7), ("Skin", (1, 1, 1), .9), ("Eye", (.3, .15, .05), .05), ("Nose", (.02, .02, .02), .4),
                ("Tongue", (.55, .14, .15), .3), ("Tooth", (.50, .45, .36), .35), ("Claw", (.035, .028, .024), .5),
                ("Whisker", (.62, .60, .56), .5), ("Collar", (.03, .022, .018), .6), ("Metal", (.55, .54, .52), .3)):
    m = bpy.data.materials.new(n); b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = r; b.inputs["Base Color"].default_value = (*c, 1)
    if n in ("Coat", "Short", "Skin", "Nose"):
        vc = m.node_tree.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"
        m.node_tree.links.new(vc.outputs["Color"], b.inputs["Base Color"])
    mats[n] = m

for obj, chosen in (("PingoCoat", lambda p: p[1] in ("Coat", "Short")), ("PingoBody", lambda p: p[1] not in ("Coat", "Short"))):
    use = [p for p in parts if chosen(p)]
    V = np.concatenate([p[2] for p in use]) * SIZE; C = np.concatenate([p[4] for p in use]); U = np.concatenate([p[5] for p in use])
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
ball()
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "pingo.glb"), export_format="GLB", export_yup=True, export_animations=False,
                          export_all_influences=False, export_vertex_color="ACTIVE", export_normals=True)
print("Exported pingo.glb")
