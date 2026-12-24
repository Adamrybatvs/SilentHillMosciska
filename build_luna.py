"""Build Luna, Ewonka's dog: a small rough-haired terrier mongrel, after the user's photograph.
Run:
    blender -b --factory-startup -P build_luna.py [-- --render=<folder> [--views=photo,side,...]]

Writes godot/characters/luna/luna.glb   skinned body, head and ears, coat of hair cards, eyes, nose
       godot/characters/luna/fur.png    eight tufts of hair (grey = shade of a hair, alpha): five full locks, three thin wisps
       godot/characters/luna/eye.png    dark brown iris
luna.gd poses the bones (LunaModel > Body > Neck > Head > ear_l / ear_r, Body > Rump > Tail, and three to a leg: Fore Arm Paw,
Thigh Shank Foot with L or R) and picks the materials by name;
fur.gdshader draws the coat. The skin under it uses Granda's skin.gdshader and strands.png.

The way of building is that of build_granda.py: the body is one signed distance field turned into a mesh, and the
same field guides the hairs. Each card starts on the skin and is walked over the surface along style(), so the coat
lies on the body; it never stands out of it like spines. Neighbouring cards are drawn together into locks.
Metres, Z up, she looks along -Y (+Z in Godot). Colours are linear, taken from the photograph.
"""
import bpy, math, os, sys
import numpy as np
import openvdb

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "godot", "characters", "luna")
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(2012)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

WHITE = np.array([.80, .785, .75])
CREAM = np.array([.73, .640, .520])
SAND = np.array([.61, .430, .275])
RUST = np.array([.43, .222, .102])
BROWN = np.array([.25, .125, .056])
DARK = np.array([.012, .010, .010])

HEAD = np.array([0, -.222, .432])                 # head joint; head space is (x, forward, up) from here
TAIL = np.array([0, .216, .338])
EAR = np.array([.040, .014, .066])                # in head space, left ear
EYE = np.array([.0335, .0735, .0270])             # in head space
EYE_R = .0136
GAZE = .17                                        # how far the eyes look outwards

NECK = np.array([0, -.140, .322])
BONES = {"LunaModel": (None, (0, 0, 0)), "Body": ("LunaModel", (0, 0, .30)), "Rump": ("Body", (0, .060, .305)), "Neck": ("Body", tuple(NECK)),
         "Head": ("Neck", tuple(HEAD)), "Tail": ("Rump", tuple(TAIL))}
for s_, k_ in ((1, "ear_l"), (-1, "ear_r")):
    BONES[k_] = ("Head", (s_ * EAR[0], HEAD[1] - EAR[1], HEAD[2] + EAR[2]))
LEGS = {"Fore": ("Body", (.052, -.140, .272)), "Arm": ("Fore", (.058, -.118, .188)), "Paw": ("Arm", (.056, -.138, .066)),      # shoulder, elbow, wrist
        "Thigh": ("Rump", (.050, .158, .272)), "Shank": ("Thigh", (.060, .124, .189)), "Foot": ("Shank", (.057, .217, .107))}    # hip, knee, hock
for s_, k_ in ((1, "L"), (-1, "R")):
    for n_, (p_, a_) in LEGS.items():
        BONES[n_ + k_] = (p_ + k_ if p_ in LEGS else p_, (s_ * a_[0], a_[1], a_[2]))
NAMES = list(BONES)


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


def H(x, f, u):
    return (x, HEAD[1] - f, HEAD[2] + u)


def drop(f):
    """The muzzle slopes down from the eyes to the nose."""
    return -.0125 * step(.055, .150, f)


# ==================================================================== the distance field (as in build_granda.py)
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


def triangles(v, faces):
    t = []
    for f in faces:
        t.append(f[:3])
        if len(f) == 4:
            t.append((f[0], f[2], f[3]))
    return np.array(t)


# ==================================================================== her shape
TAIL_LINE = np.array([TAIL + v3(0, -.030, -.028), TAIL, TAIL + v3(0, .044, .036), TAIL + v3(0, .080, .080), TAIL + v3(0, .098, .128), TAIL + v3(0, .098, .172)])


def trunk(F):
    # y, z centre, half width, up, down: a slender chest, tucked belly
    F.loft([(-.205, .285, .026, .036, .042), (-.190, .284, .046, .058, .064), (-.155, .282, .060, .074, .080), (-.10, .283, .066, .080, .086),
            (-.03, .290, .066, .074, .084), (.05, .300, .060, .064, .070), (.12, .307, .054, .058, .058), (.18, .311, .052, .054, .054),
            (.215, .310, .040, .043, .046), (.235, .308, .020, .026, .030)], .02)
    F.cone((0, -.135, .318), HEAD, .060, .043, .04)
    F.cone((0, -.172, .275), HEAD + v3(0, .002, -.018), .044, .036, .04)
    for a, b, ra, rb in zip(TAIL_LINE[:-1], TAIL_LINE[1:], (.020, .015, .0125, .0105, .0085), (.015, .0125, .0105, .0085, .005)):
        F.cone(a, b, ra, rb, .012)
    for s in (1, -1):
        F.ball((s * .049, -.135, .275), (.028, .050, .072), .03, tilt=.25)
        F.cone((s * .054, -.140, .255), (s * .058, -.118, .188), .033, .025, .02)
        F.cone((s * .058, -.118, .187), (s * .056, -.138, .068), .0225, .0145, .015)
        F.ball((s * .056, -.138, .066), (.0155, .0165, .0165), .01)
        F.cone((s * .056, -.139, .065), (s * .056, -.149, .026), .0142, .0150, .01)
        F.ball((s * .048, .160, .278), (.034, .060, .078), .03, tilt=-.35)
        F.cone((s * .052, .155, .262), (s * .060, .124, .190), .044, .027, .02)
        F.cone((s * .060, .124, .187), (s * .057, .214, .108), .0265, .0145, .018)
        F.ball((s * .057, .219, .106), (.0130, .0165, .0175), .01)
        F.cone((s * .057, .216, .104), (s * .057, .203, .028), .0145, .0145, .01)
        for y0 in (-.163, .189):
            F.ball((s * .0565, y0, .0170), (.0200, .0240, .0160), .008)
            for j, dx in enumerate((-.0125, -.0043, .0043, .0125)):
                front = .008 if j in (1, 2) else 0
                F.cone((s * .0565 + dx * .85, y0 - .008, .0145), (s * .0565 + dx * 1.08, y0 - .023 - front, .0092), .0087, .0080, .0035)


def skull(F):
    def ball(c, r, k=.012, carve=False, tilt=0.0):
        F.ball(H(*c), r, k, carve, -tilt)

    def loft(rows, k=.012, square=2.0):
        F.loft([(HEAD[1] - f, HEAD[2] + z + drop(f), w, u, d) for f, z, w, u, d in rows], k, square)
    ball((0, .020, .029), (.0490, .058, .0450), .015)                   # braincase, rather flat on top
    ball((0, .058, .034), (.0420, .036, .0340), .015)                   # forehead
    loft([(.055, .000, .038, .030, .036), (.082, -.001, .0325, .0230, .034), (.108, -.002, .0275, .0195, .030),
          (.133, -.003, .0245, .0185, .0265), (.149, -.003, .0215, .0175, .0235), (.160, -.003, .0150, .0130, .0165)], .012, 2.3)
    loft([(.030, -.021, .031, .010, .018), (.070, -.0265, .028, .010, .016), (.110, -.0290, .0232, .008, .0130),
          (.137, -.0295, .0195, .007, .0110), (.152, -.0285, .0135, .005, .0080)], .006, 2.2)      # lower jaw
    for s in (1, -1):
        ball((s * .030, .044, .000), (.024, .042, .033), .015)          # cheek
        ball((s * .030, .070, .0460), (.016, .013, .007), .012)         # brow
        ball((s * .023, .096, .000), (.013, .018, .012), .012)          # under the eye
        ball((s * .0150, .138, -.013 + drop(.138)), (.0125, .021, .0135), .008)      # lips
        ball((s * EYE[0], EYE[1], EYE[2]), .0168, .006)                 # lids over the ball


def eye_axes(s):
    """across (outwards), out of the face, up"""
    v = unit(v3(s * math.sin(GAZE), -math.cos(GAZE), .10))
    u = unit(np.cross(v, v3(0, 0, 1))); u = u * (1 if u[0] * s > 0 else -1)
    w = np.cross(u, v); w = w * (1 if w[2] > 0 else -1)
    return u, v, w


def eye_centre(s):
    return v3(*H(s * EYE[0], EYE[1], EYE[2]))


def opening(u, w):
    """Outline of the lids: big and round, a little pointed at the corners."""
    return np.sqrt((u * .97) ** 2 + (np.where(w > 0, w * 1.10, -w) + .0007) ** 2) - .0102


def open_eyes(F):
    for s in (1, -1):
        c = eye_centre(s)
        sl, (x, y, z) = F.region(c - .02, c + .02, 0)
        a = [(x - c[0]) * e[0] + (y - c[1]) * e[1] + (z - c[2]) * e[2] for e in eye_axes(s)]
        F.carve(sl, np.maximum(opening(a[0], a[2]), .0035 - a[1]), .0012)


def mouth_line(x, f):
    """Height of the closed lips; they curl up a little at the sides of the chin."""
    return -.0235 + drop(f) + .10 * np.clip(.115 - f, 0, .06) + .10 * np.abs(x) * step(.13, .15, f)


def lips(F):
    """A shallow groove where the closed lips meet."""
    s, (x, y, z) = F.region(H(-.04, .16, -.05), H(.04, .06, .0), 0)
    f = HEAD[1] - y
    F.carve(s, np.maximum(np.abs(z - HEAD[2] - mouth_line(x, f)) - .0011, .070 - f), .0025)


print("fields")
whole = Field((-.16, -.42, -.012), (.16, .33, .58), .0035)           # guides the hairs
trunk(whole); skull(whole)
body = Field((-.16, -.32, -.012), (.16, .33, .58), .0042)
trunk(body)
top = Field((-.075, -.400, .345), (.075, -.150, .530), .0015)
F_neck = top
top.cone((0, -.135, .318), HEAD, .060, .043, .04)
top.cone((0, -.172, .275), HEAD + v3(0, .002, -.018), .044, .036, .04)
skull(top); lips(top); open_eyes(top)

N = lambda x, f, u: H(x, f, u + drop(.16))
nose = Field((-.030, -.408, .390), (.030, -.355, .460), .0010)
nose.ball(N(0, .1565, .0085), (.0168, .0125, .0140), .006)
nose.ball(N(0, .1625, .0105), (.0128, .0096, .0110), .008)
nose.cone(N(0, .1625, -.0010), N(0, .1595, -.0048), .0056, .0042, .007)
for s in (1, -1):
    nose.ball(N(s * .0100, .1610, .0062), (.0086, .0098, .0092), .006)
    nose.ball(N(s * .0079, .1712, .0058), (.0041, .0085, .0036), .003, carve=True)
    nose.ball(N(s * .0142, .1680, .0020), (.0066, .0070, .0015), .0025, carve=True)
nose.ball(N(0, .1735, .0000), (.0007, .0042, .0125), .002, carve=True)


# ==================================================================== bones and regions
def rig(p):
    """(points, bones), rows sum to 1, four bones at most. Legs share the skin with the trunk by the distance to their bones."""
    at = lambda n: np.array(BONES[n][1], float)

    def near(a, b, r):
        a, b = np.array(a, float), np.array(b, float)
        t = np.clip(((p - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
        return 1 / ((np.linalg.norm(p - a - t[:, None] * (b - a), axis=1) / r) ** 2 + .03) ** 3
    w = np.zeros((len(p), len(NAMES)))
    put = lambda n, q: w.__setitem__((slice(None), NAMES.index(n)), q)
    trunk = near((0, .20, .312), (0, -.150, .290), .066)
    rear = step(.005, .115, p[:, 1])
    put("Body", trunk * (1 - rear)); put("Rump", trunk * rear)
    for s, k in ((1, "L"), (-1, "R")):
        own = step(-.010, .010, s * p[:, 0])
        for n, end, r in (("Fore", at("Arm" + k), .030), ("Arm", at("Paw" + k), .019), ("Paw", (s * .056, -.168, .010), .0165),
                          ("Thigh", at("Shank" + k), .042), ("Shank", at("Foot" + k), .021), ("Foot", (s * .057, .195, .012), .0160)):
            put(n + k, near(at(n + k), end, r) * own)
    d = unit(HEAD - NECK)
    up = (p - NECK) @ d
    above = step(-.030, .055, up) * step(-.02, -.10, p[:, 1])
    head = step(-.048, .012, (p - HEAD) @ d) * step(-.02, -.10, p[:, 1])
    tail = step(-.006, .028, (p - TAIL) @ unit(TAIL_LINE[2] - TAIL)) * step(.200, .222, p[:, 1]) * step(.040, .020, np.abs(p[:, 0]))
    w = w / w.sum(1, keepdims=True) * ((1 - above) * (1 - tail))[:, None]
    put("Neck", above * (1 - head)); put("Head", above * head); put("Tail", tail)
    w = np.where(w < np.sort(w, 1)[:, [-4]], 0, w)
    w = np.where(w < .03, 0, w)
    return w / w.sum(1, keepdims=True)


PARTS = {   # name: segments, reach
    "Trunk": ([((0, .20, .310), (0, -.03, .292)), ((0, -.03, .292), (0, -.150, .283))], .066),
    "Neck": ([((0, -.145, .325), tuple(HEAD + v3(0, .008, -.01)))], .050),
    "Upper": ([((s * .052, -.137, .255), (s * .058, -.118, .195)) for s in (1, -1)], .031),
    "Fore": ([((s * .058, -.120, .180), (s * .056, -.138, .068)) for s in (1, -1)], .019),
    "Paw": ([((s * .056, -.147, .035), (s * .056, -.175, .013)) for s in (1, -1)], .017),
    "Thigh": ([((s * .050, .165, .285), (s * .060, .126, .195)) for s in (1, -1)], .044),
    "Shank": ([((s * .060, .126, .183), (s * .057, .214, .108)) for s in (1, -1)], .021),
    "Meta": ([((s * .057, .217, .100), (s * .057, .204, .034)) for s in (1, -1)], .0145),
    "Toes": ([((s * .057, .198, .026), (s * .057, .172, .013)) for s in (1, -1)], .017),
    "Tail": (list(zip(map(tuple, TAIL_LINE[1:-1]), map(tuple, TAIL_LINE[2:]))), .0125),
}


def regions(p):
    w = {}
    for n, (segs, r) in PARTS.items():
        near = np.full(len(p), 9.0)
        for a, b in segs:
            a, b = v3(*a), v3(*b)
            t = np.clip(((p - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
            near = np.minimum(near, np.linalg.norm(p - a - t[:, None] * (b - a), axis=1))
        w[n] = 1 / ((near / r) ** 2 + .03) ** 3
    h = to_head(p)
    head = step(-.030, .006, h[:, 1] + .20 * h[:, 2]) * step(-.075, -.048, h[:, 2] + .15 * h[:, 1])
    total = sum(w.values())
    w = {n: q / total * (1 - head) for n, q in w.items()}
    w["Head"] = head
    return w


# ==================================================================== her colours, from the photograph
def noise(p, scale, seed):
    r = np.random.default_rng(seed)
    out = np.zeros(len(p))
    for _ in range(5):
        k = r.normal(0, 1, 3) * scale
        out += np.sin(p @ k + r.uniform(0, 6.28))
    return out / 3.2


def coat(p, fuzz=0.0, hair=False):
    """Coat colour at points on the skin. hair: without the black skin of lips and eyelids."""
    p = p + rng.normal(0, 1, p.shape) * fuzz
    x, f, u = to_head(p).T
    s = np.abs(x)
    y, h = p[:, 1], p[:, 2]
    n1, n2 = noise(p, 38, 1), noise(p, 95, 2)
    # ---- body: sand on the back and shoulders, red-brown lower down and behind, white bib, pale legs
    c = np.broadcast_to(SAND, p.shape)
    low = step(.33, .24, h + .012 * n1) * step(-.09, .0, y)
    back = step(-.05, .12, y + .02 * n1)
    c = mix(c, RUST, np.clip(.42 * back + .22 * step(.3, 1.2, n1) + .45 * low, 0, 1))
    c = mix(c, BROWN, np.clip(.60 * low * step(-.02, .08, y) + .22 * step(.335, .37, h) * back, 0, 1))
    axis = np.interp(h, [.20, .318, .432], [-.150, -.142, -.226])                                   # the throat side of the neck
    front = step(.008, -.030, y - axis + .010 * n1)
    half = np.interp(h, [.18, .24, .30, .36, .42], [.060, .052, .040, .034, .034]) + .004 * n1
    bib = front * step(.008, -.008, s - half)
    bib = np.maximum(bib, step(.235, .200, h + .008 * n1) * step(-.02, -.08, y))                    # chest between the legs
    leg = step(.21, .13, h + .014 * n1)
    c = mix(c, CREAM, .55 * leg)
    bib = np.maximum(bib, leg * np.clip(.12 + .28 * n1 + .42 * step(-.115, -.145, y) + .35 * step(.055, .03, h), 0, .85))      # legs
    bib = np.maximum(bib, .55 * step(.255, .225, h) * step(.05, .035, s))                           # belly
    c = mix(c, WHITE, bib)
    c = mix(c, CREAM, .55 * front * (1 - bib) * step(.045, .075, s))                                # shoulders are paler
    # ---- head
    hd = mix(np.broadcast_to(SAND, p.shape), CREAM, np.clip(.02 + .16 * n1 + .16 * n2, 0, 1))
    e = np.stack([s, f, u], -1) - EYE
    r = np.linalg.norm(e * [1, .8, 1], axis=1)
    orbit = step(.036, .016, r) * step(-.012, .006, e[:, 0] + .55 * np.abs(e[:, 2]))                # round the eye, not towards the nose
    side = step(.016, .004, np.abs(s - .046 + .010 * n2) - .008) * step(-.035, -.010, u) * step(.022, .0, u) * step(.03, .05, f) * step(.10, .085, f)
    hd = mix(hd, RUST, np.clip(.90 * orbit + .60 * side, 0, .9))
    hd = mix(hd, RUST, .50 * step(.030, .0, f + .012 * n1) * step(.02, .05, u))                       # back of the crown
    hd = mix(hd, SAND, .7 * step(.012, .003, np.abs(s - .007 + .002 * n2)) * step(.045, .058, u) * step(.05, .065, f))   # streaks over the nose
    hd = mix(hd * .93, RUST, .16 * step(.03, .045, u) * step(.6, -.6, n2))
    blaze = step(.004, -.010, s - np.interp(f, [.03, .06, .085, .10, .12], [.003, .006, .012, .022, .045]) + .003 * n1) * step(.02, .06, f)
    muzzle = step(.092, .122, f + .15 * np.clip(-u, 0, .05) + .006 * n1)
    beard = step(-.012, -.030, u - .6 * drop(f) + .004 * n1) * step(.03, .06, f)
    hd = mix(hd, CREAM, np.clip(.45 * blaze * step(.055, .085, f) + .30 * step(.005, -.02, u) + muzzle * (.50 + .30 * step(.022, .008, s)), 0, 1))
    hd = mix(hd, WHITE, np.clip(np.maximum(muzzle * (.06 + .55 * step(.018, .004, s) * step(-.012, .0, u)), .55 * beard), 0, 1))
    q = np.abs(u - mouth_line(x, f))
    hd = mix(hd, DARK, step(.0060, .0026, q * np.where(s < .014, 1, 2.0)) * step(.070, .085, f) * (.30 * step(.022, .012, s) if hair else 1))            # lips
    for sg in (() if hair else (1, -1)):
        a = p - eye_centre(sg); ax = eye_axes(sg)
        o = opening(a @ ax[0], a @ ax[2])
        hd = mix(hd, DARK, step(.0040, .0024, o + .0003 * n2 + .0006 * step(-.004, .004, a @ ax[2])) * (a @ ax[1] > -.002) * (np.linalg.norm(a, axis=1) < .026))
    ishead = step(-.022, .010, f + .20 * u) * step(-.070, -.050, u + .15 * f)
    return mix(c, hd, ishead)


# ==================================================================== how the coat lies
def style(p, n):
    """Direction, length, height over the skin (share of the length), how much it clings, wave."""
    g = regions(p)
    x, y, h = p.T
    sx = np.sign(x) * step(0, .015, np.abs(x))
    N = len(p)
    flow, length, lift, cling, wave = np.zeros((N, 3)), np.zeros(N), np.zeros(N), np.zeros(N), np.zeros(N)

    def put(weight, d, le, li, cl, wv):
        nonlocal flow
        weight = np.broadcast_to(weight, N)
        flow = flow + weight[:, None] * unit(np.stack([np.broadcast_to(q, N) for q in d], -1))
        length[:] += weight * le; lift[:] += weight * li; cling[:] += weight * cl; wave[:] += weight * wv
    side = np.clip(1 - n[:, 2], 0, 1)
    belly = step(-.2, -.75, n[:, 2])
    front = step(-.130, -.185, y)
    back = step(.0, .7, n[:, 1])
    t = g["Trunk"]
    put(t * (1 - front), (sx * .35, 1.0, -.12 - .85 * side), .060 + .010 * side, .20, .82 - .55 * belly, 1.5)
    put(t * front, (sx * .22, .22, -1.0), .062, .24, .70, 1.2)
    nk = g["Neck"]
    fr = step(.10, -.55, n[:, 1]) * step(.9, .5, np.abs(n[:, 0]))
    sd = step(.40, .80, np.abs(n[:, 0]))
    put(nk * fr, (sx * .16, .02, -1.0), .050, .20, .80, .8)
    put(nk * (1 - fr) * sd, (sx * .80, .45, -.62), .070, .46, .32, 1.2)                              # the ruff
    put(nk * (1 - fr) * (1 - sd), (sx * .40, 1.0, -.45), .056, .24, .72, 1.1)
    put(g["Upper"], (sx * .12, .45 + .2 * back, -1.0), .048 + .012 * back, .21, .76 - .3 * back, 1.1)
    put(g["Fore"], (sx * .10, .12 + .75 * back, -1.0), .030 + .020 * back, .28 + .1 * back, .65 - .30 * back, .9)
    put(g["Paw"], (sx * .1, -.55 * step(.05, .02, h), -.8), .015, .16, .9, .3)
    put(g["Thigh"], (sx * .12, .55 + .25 * back, -1.0), .056 + .014 * back, .21, .76 - .35 * back, 1.3)
    put(g["Shank"], (0, .45 + .4 * back, -1.0), .034 + .022 * back, .29, .65 - .30 * back, .9)
    put(g["Meta"], (0, .20 + .5 * back, -1.0), .026 + .010 * back, .25, .70 - .3 * back, .7)
    put(g["Toes"], (sx * .1, -.55 * step(.05, .02, h), -.8), .015, .16, .9, .3)
    # tail: a plume that falls from it
    near, along, out = np.full(N, 9.0), np.zeros((N, 3)), np.zeros((N, 3))
    for a, b in zip(TAIL_LINE[1:-1], TAIL_LINE[2:]):
        d = unit(b - a); k = np.clip((p - a) @ d, 0, np.linalg.norm(b - a))
        o = p - a - k[:, None] * d; l = np.linalg.norm(o, axis=1)
        m = l < near
        near = np.where(m, l, near); out[m] = unit(o)[m]
    along = unit(np.stack([0 * h, np.interp(h, TAIL_LINE[1:, 2], np.gradient(TAIL_LINE[1:, 1], TAIL_LINE[1:, 2])), 0 * h + 1], -1))
    m = along * .80 + out * .25 + v3(0, .42, -.42)
    put(g["Tail"], tuple(m.T), .052 + .040 * step(.35, .42, h) * step(.53, .46, h), .26, .10, .5)
    # ---- head
    q = to_head(p); f, u = q[:, 1], q[:, 2]
    s = np.abs(x)
    hd = g["Head"]
    muz = step(.082, .108, f)
    under = step(-.018, -.030, u - drop(f)) * step(.035, .06, f)
    up = step(.25, .80, n[:, 2])
    brow = step(.020, .040, u) * step(.025, .045, f) * (1 - muz)
    crown = step(.045, .025, f) * step(.020, .045, u)
    rest = np.clip(1 - brow - crown, 0, 1) * (1 - muz) * (1 - under)
    m = hd * muz * (1 - under)
    tip = np.interp(f, [.09, .125, .148, .160], [1.0, .80, .45, .16])
    put(m * up, (sx * (.10 + 11 * s), 1.0, .62), .040 * tip + .003, .15, .85, .9)                    # bridge of the nose: back and apart
    put(m * (1 - up), (sx * .55, .62, -.62), .056 * tip + .001, .21, .72, 1.0)                        # moustache: back and down
    put(hd * under, (sx * .22, .10 - .25 * step(.09, .13, f), -1.0), .054 * np.interp(f, [.03, .13, .15], [1, .95, .70]), .34, .36, 1.2)      # beard
    put(hd * (1 - under) * brow, (sx * (.08 + 9 * s), .62, .85), .050, .24, .70, 1.6)                # forehead: up and apart
    put(hd * (1 - under) * crown, (sx * .45, 1.0, .05), .044, .30, .62, 1.4)
    put(hd * rest, (sx * .62, .80, -.40 - .5 * step(.03, -.02, u)), .062, .36, .50, 1.5)              # cheeks run into the ruff
    e = np.linalg.norm(np.stack([s, f, u], -1) - EYE, axis=1)
    length[:] = np.where(hd > .3, np.minimum(length, np.maximum(.0085, (e - .0128) * 2.0)), length)
    over = u - mouth_line(x, f)                                       # short over the lips, so that they show in the front
    length[:] = np.where((hd > .3) & (f > .125) & (s < .0135) & (over > -.001) & (over < .013), np.minimum(length, .0036 + .70 * np.clip(over - .002, 0, 1)), length)
    lift[:] = np.where(hd > .3, lift * (.35 + .65 * step(.016, .040, e)), lift)                       # flat round the eyes
    away = np.stack([sx * (s - EYE[0]), -(f - EYE[1]) * .4, u - EYE[2]], -1)                         # hair grows away from the eye
    flow = mix(unit(flow), unit(away) + unit(flow) * .25, np.where(hd > .3, step(.030, .018, e) * .92 * step(-.014, -.004, s - EYE[0]), 0))
    middle = np.where(hd > .3, step(.024, .012, s) * step(.055, .068, f) * step(.112, .098, f), 0)    # between the eyes: straight up
    flow = mix(unit(flow), np.stack([sx * (.02 + 5 * s), 0 * s - .55, 0 * s + 1.0], -1), middle * .9)
    return unit(flow), length, lift, np.clip(cling, 0, 1), wave


parts = []        # object, material, verts, faces, colours (with alpha), uvs, normals, weights


def add(name, material, v, f, c=None, uv=None, n=None, w=None):
    v = np.asarray(v, float)
    c = np.ones((len(v), 4)) if c is None else np.asarray(c, float)
    if c.shape[1] == 3:
        c = np.concatenate([c, np.ones((len(c), 1))], 1)
    parts.append((name, material, v, f, c, np.zeros((len(v), 2)) if uv is None else np.asarray(uv), n, w))


def only(bone, count):
    w = np.zeros((count, len(NAMES))); w[:, NAMES.index(bone)] = 1
    return w


def flap(bone, q):
    """The foot of an ear stays on the head, the flap swings; q = 0..1 from the foot to the tip."""
    w = np.zeros((len(q), len(NAMES))); k = step(.02, .52, q)
    w[:, NAMES.index(bone)] = k; w[:, NAMES.index("Head")] = 1 - k
    return w


def scatter(v, faces, density, count):
    """Random points on a mesh, spread by density(points)."""
    t = triangles(v, faces)
    a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1) / 2
    p = area * density((a + b + c) / 3)
    i = rng.choice(len(t), count, p=p / p.sum())
    r = rng.random((count, 2)); r = np.where(r.sum(1, keepdims=True) > 1, 1 - r, r)
    return a[i] + (b[i] - a[i]) * r[:, :1] + (c[i] - a[i]) * r[:, 1:]


COLUMNS, LOCKS = 8, 5


def cards(name, path, side, normal, width, colour, w, shade, wisp):
    """Strips of hair along path (N, steps, 3). wisp: this card is a few thin hairs instead of a full lock.
    shade: how dark the hair is at its root (goes into the alpha of the vertex colour). w: bones, for a card or for each step."""
    N, S = path.shape[:2]
    # the front of the card looks the way the coat does: Cycles turns the normal round on the back of a face
    front = (np.cross(side, np.gradient(path, axis=1)) * normal).sum((1, 2))
    side = side * np.where(front < 0, -1, 1)[:, None, None]
    u = np.array([-1.0, 1.0])
    t = np.linspace(0, 1, S)
    shape = np.interp(t, [0, .3, .7, 1], [.8, 1.0, .95, .70])
    v = path[:, :, None] + side[:, :, None] * (u[None, None, :, None] * (width[:, None, None, None] / 2 * shape[None, :, None, None]))
    nn = np.broadcast_to(unit(normal[:, :, None] + side[:, :, None] * u[None, None, :, None] * .40), v.shape)
    column = np.where(wisp, rng.integers(LOCKS, COLUMNS, N), rng.integers(0, LOCKS, N)); flip = rng.random(N) < .5
    uu = (u[None] * np.where(flip, -1, 1)[:, None] * .47 + .5 + column[:, None]) / COLUMNS
    uv = np.stack(np.broadcast_arrays(uu[:, None, :], t[None, :, None] * .985 + .004), -1)
    c = np.concatenate([colour, np.broadcast_to(shade, N)[:, None]], 1)
    c = np.broadcast_to(c[:, None, None, :], v.shape[:3] + (4,))
    base = np.arange(N)[:, None] * S * 2 + np.arange(S - 1)[None, :] * 2
    f = np.stack([base, base + 1, base + 3, base + 2], -1).reshape(-1, 4)
    add(name, "Coat", v.reshape(-1, 3), f, c.reshape(-1, 4), uv.reshape(-1, 2), nn.reshape(-1, 3), np.repeat(w, S * 2 if len(w) == N else 2, 0))


def clear_eyes(path):
    """Comb the hairs round the eyes."""
    P = path.reshape(-1, 3)
    for s in (1, -1):
        ax = eye_axes(s); d = P - eye_centre(s)
        u, v, w = (d @ a for a in ax)
        r = np.maximum(np.hypot(u, w), 1e-4)
        keep = .0120 + .42 * np.clip(v - .004, 0, .06)                      # a cone that opens forwards
        want = np.where((v > .0) & (v < .07) & (r < keep), keep / r - 1, 0)
        P = P + ax[0] * (u * want)[:, None] + ax[2] * (w * want)[:, None]
    return P.reshape(path.shape)


def neat(path):
    """False for the few cards that still cross an eye or have a sharp bend."""
    go = unit(np.diff(path, axis=1))
    ok = (go[:, 1:] * go[:, :-1]).sum(-1).min(1) > .60
    for t in (0, .33, .67):
        P = path[:, :-1] * (1 - t) + path[:, 1:] * t
        for s in (1, -1):
            ax = eye_axes(s); d = P - eye_centre(s); v = d @ ax[1]
            ok &= ~((v > 0) & (v < .07) & (np.hypot(d @ ax[0], d @ ax[2]) < .0108 + .15 * np.clip(v, 0, 1))).any(1)
    return ok


def grow(name, root, per_width, steps, scale=1.0, shade=.55, clump=.45, wisps=.28, group=6, least=.0045, bone=None, jitter=.20, loose=1.0):
    N = len(root)
    w = only(bone, N) if bone else rig(root)
    n = whole.normal(root)
    flow, length, lift, cling, wave = style(root, n)
    wisp = rng.random(N) < wisps
    length = length * scale * rng.uniform(.75, 1.20, N) * np.where(wisp, 1.18, 1)
    lift = lift * rng.uniform(.6, 1.3, N) * np.where(wisp, 1.25, 1) * loose
    seg = length / (steps - 1)
    phase = 2.4 * noise(root, 30, 21) + rng.normal(0, .5, N)
    hr = to_head(root)
    crowded = step(.022, .008, np.abs(hr[:, 0])) * step(.060, .075, hr[:, 1]) * step(.115, .098, hr[:, 1])
    jit = rng.normal(0, 1, (N, 3)) * (jitter - .04 * crowded)[:, None]
    p = root - n * .0012
    path, sides, norms = [p], [], []
    for i in range(1, steps):
        t = i / (steps - 1)
        fl = style(p, n)[0] if i > 1 else flow
        fl = unit(fl + jit)
        on = unit(fl - n * (fl * n).sum(1, keepdims=True))
        d = unit(on * cling[:, None] + fl * (1 - cling)[:, None] + v3(0, 0, -.30 * t))
        across = unit(np.cross(d, n))
        swing = np.cos(phase + 2 * math.pi * 1.1 * t) * wave * .34 * step(.012, .030, length)
        d = unit(d + across * swing[:, None])
        q = p + d * seg[:, None]
        want = length * lift * (1 - (1 - t) ** 2) * (1 - .35 * t ** 3) + .0012          # rises, then lies down again
        gap = want - whole.at(q)
        push = np.where(gap > 0, gap, gap * np.maximum(cling, .25))
        m = whole.normal(q)
        q = q + m * np.clip(push, -.02, .02)[:, None]
        sides.append(across); norms.append(n)
        n = unit(m * (.35 + .65 * cling[:, None]) + n * (.65 * (1 - cling[:, None])))
        p = q; path.append(p)
    sides.append(sides[-1]); norms.append(n)
    path, sides, norms = (np.stack(q, 1) for q in (path, sides, norms))
    # locks: every card leans towards the nearest leader, more so at the tip
    lead = rng.choice(N, max(1, N // group), replace=False)
    near = np.zeros(N, int)
    for a in range(0, N, 1500):
        near[a:a + 1500] = lead[((root[a:a + 1500, None] - root[None, lead]) ** 2).sum(-1).argmin(1)]
    away = np.linalg.norm(root - root[near], axis=1)
    pull = clump * step(1.2, .35, away / np.maximum(length, 1e-4)) * np.where(wisp, .25, 1)
    t = np.linspace(0, 1, steps) ** 1.4
    aim = path[near] + (root - root[near])[:, None] * .25
    path = path + (aim - path) * (pull[:, None] * t[None])[..., None]
    path = clear_eyes(path)
    for _ in range(2):                                                # no kinks where the skin folds
        path[:, 1:-1] = path[:, 1:-1] * .4 + (path[:, :-2] + path[:, 2:]) * .3
    P = path[:, 1:].reshape(-1, 3)                                    # never under the skin
    P = P + whole.normal(P) * np.clip(.0012 - whole.at(P), 0, .02)[:, None]
    path = np.concatenate([path[:, :1], P.reshape(N, steps - 1, 3)], 1)
    path[..., 2] = np.maximum(path[..., 2], .003)
    twist = rng.normal(0, .25, (N, 1, 1))
    sides = np.cross(unit(np.gradient(path, axis=1)), norms)          # square to the combed hair, or the card shows its edge
    flat = np.linalg.norm(sides, axis=2).min(1) > .30
    sides = unit(sides)
    flat &= (sides[:, 1:] * sides[:, :-1]).sum(-1).min(1) > .55
    sides = unit(sides * np.cos(twist) + norms * np.sin(twist))
    col = coat(root, .0020, True)
    pick = rng.normal(0, 1, N)
    col = mix(col, CREAM, np.clip(.22 * pick, 0, .55) * (col[:, 0] > .1))
    col = mix(col, RUST, np.clip(-.13 * pick - .04, 0, .4) * (col[:, 0] > .1))
    col = np.clip(col * np.exp(rng.normal(0, .08, (N, 1))), 0, .86)
    ok = neat(path) & flat
    print(name, N, "cards,", N - ok.sum(), "twisted ones left out")
    cards(name, path[ok], sides[ok], norms[ok], (np.maximum(length * per_width, least) * rng.uniform(.8, 1.2, N))[ok], col[ok], w[ok], shade, wisp[ok])


# ==================================================================== skin
print("meshes")


def wound(v):
    """UV of the short hair on the skin (strands.png, 6 cm a tile)."""
    h = to_head(v)
    u = np.arctan2(h[:, 0], h[:, 2] + .004) / (2 * math.pi) * TURNS
    t = h[:, 1] / .06
    legs = v[:, 2] < .22
    return np.stack([np.where(legs, np.arctan2(v[:, 1] - np.where(v[:, 1] < 0, -.135, .18), np.abs(v[:, 0]) - .057) / (2 * math.pi) * TURNS, u), np.where(legs, v[:, 2] / .06, t)], -1)


TURNS = 4
bv, bf = body.mesh(.25)
hb = to_head(bv)
gone = (hb[:, 1] > -.030) & (hb[:, 2] > -.045)                        # the finer head mesh takes over here
bf = [f for f in bf if not all(gone[i] for i in f)]
add("Body", "Skin", bv, bf, coat(bv) * .62, wound(bv), n=body.normal(bv, .007), w=rig(bv))
tv, tf = top.mesh(.08)
edge = (tv[:, 1] < -.152) & (tv[:, 1] > -.398) & (tv[:, 2] > .347) & (np.abs(tv[:, 0]) < .073)      # not the walls of the box
tf = [f for f in tf if all(edge[i] for i in f)]
add("Face", "Skin", tv, tf, coat(tv, .0005) * np.where(coat(tv)[:, :1] > .1, .72, 1), wound(tv), n=top.normal(tv, .0026), w=rig(tv))

print("coat")


def spread(power=1.5, lo=.012):
    def density(p):
        n = whole.normal(p)
        le = style(p, n)[1]
        return 1 / np.maximum(le, lo) ** power
    return density


def outside_eyes(p):
    ok = np.ones(len(p), bool)
    for s in (1, -1):
        d = p - eye_centre(s); ax = eye_axes(s)
        ok &= ~((np.hypot(d @ ax[0], d @ ax[2]) < .0119) & (d @ ax[1] > -.004))
    return ok


def is_head(p):
    h = to_head(p)
    return (h[:, 1] > -.030) & (h[:, 2] > -.045)


long_ = spread()
root = scatter(bv, bf, lambda p: long_(p) * ~is_head(p) * (p[:, 2] > .012) * (regions(p)["Tail"] < .5), 10300)
grow("CoatBody", root, .25, 5)
root = scatter(bv, bf, lambda p: (regions(p)["Tail"] >= .5) * (.4 + step(.33, .42, p[:, 2])), 1500)
grow("CoatTail", root, .15, 5, clump=.25, wisps=.40, jitter=.26, shade=.32)


def near_eye(p):
    return sum(step(.026, .018, np.linalg.norm(p - eye_centre(s), axis=1)) for s in (1, -1))


def far_from_eyes(p):
    """Not where a long hair would hang over an eye."""
    h = to_head(p)
    return np.min([np.linalg.norm(p - eye_centre(s), axis=1) for s in (1, -1)], 0) > np.where(h[:, 1] > .05, .042, .030)


def facial(p):
    h = to_head(p)
    mouth = h[:, 2] - mouth_line(h[:, 0], h[:, 1])
    ok = is_head(p) & outside_eyes(p) & (h[:, 1] < .1635) & (nose.at(p) > .0010) & ~((mouth < np.where(np.abs(h[:, 0]) < .011, .0026, .0015)) & (mouth > np.where(np.abs(h[:, 0]) < .011, -.0006, -.0012)) & (h[:, 1] > .105))
    stop_ = step(.030, .010, np.abs(h[:, 0])) * step(.055, .070, h[:, 1]) * step(.125, .105, h[:, 1])
    return long_(p) * ok * (1 + .5 * (h[:, 1] > .05) + 1.6 * stop_ + 1.5 * np.minimum(near_eye(p), 1))


root = scatter(tv, tf, facial, 8600)
grow("CoatHead", root, .20, 5, shade=.50, least=.0032, group=8, clump=.50)
root = scatter(tv, tf, lambda p: facial(p) * (to_head(p)[:, 1] < .140) * far_from_eyes(p), 420)
grow("ScruffHead", root, .17, 5, scale=1.18, shade=.40, wisps=1.0, clump=0, jitter=.26, loose=1.05)
root = scatter(bv, bf, lambda p: long_(p) * ~is_head(p) * (p[:, 2] > .05) * (1 + 1.5 * regions(p)["Neck"]), 800)
grow("ScruffBody", root, .15, 5, scale=1.12, shade=.40, wisps=1.0, clump=0, jitter=.26, loose=1.1)


# ==================================================================== ears: set high, out to the side, the tips fall
def ears():
    mid = np.array([(.036, .010, .048), (.049, .013, .0725), (.066, .018, .0895), (.085, .022, .0955), (.102, .026, .0900), (.1155, .030, .0765), (.124, .033, .060), (.129, .035, .043), (.131, .036, .030)])
    wid = np.array([.056, .066, .068, .064, .058, .050, .038, .023, .007])
    lean = np.array([(-.10, .58, .74), (-.15, .62, .72), (-.12, .68, .66), (-.10, .80, .50), (-.25, .88, .34), (-.45, .86, .18), (-.60, .80, .05), (-.68, .73, .0), (-.70, .70, .0)])   # from the rear to the front edge
    M, K = 29, 13
    tt, k = np.linspace(0, 1, M), np.linspace(0, 1, len(mid))
    pick = lambda a: np.stack([np.interp(tt, k, a[:, j]) for j in range(3)], -1)
    m, ln = pick(mid), pick(lean)
    for _ in range(3):
        m[1:-1] = m[:-2] * .25 + m[1:-1] * .5 + m[2:] * .25
        ln[1:-1] = ln[:-2] * .25 + ln[1:-1] * .5 + ln[2:] * .25
    wd = np.interp(tt, k, wid)
    total = np.linalg.norm(np.diff(m, axis=0), axis=1).sum()
    along = unit(np.gradient(m, axis=0))
    fwd = unit(ln - along * (along * ln).sum(1, keepdims=True))
    outer = np.cross(fwd, along); outer = unit(outer * np.sign(outer[10, 2]))           # the side that shows on top
    at = lambda q, col: np.stack([np.interp(q, tt, col[:, j]) for j in range(3)], -1)
    for s, bone in ((1, "ear_l"), (-1, "ear_r")):
        place = lambda q: np.stack([q[..., 0] * s, HEAD[1] - q[..., 1], HEAD[2] + q[..., 2]], -1)
        turn = lambda q: np.stack([q[..., 0] * s, -q[..., 1], q[..., 2]], -1)
        us = np.linspace(-1, 1, K)
        cup = (us ** 2)[None, :, None] * np.interp(tt, [0, .5, 1], [.013, .008, .003])[:, None, None]
        mv = m[:, None] + fwd[:, None] * (us[None, :, None] * wd[:, None, None] / 2) - outer[:, None] * cup
        v = np.concatenate([(mv + outer[:, None] * off * (1 - np.abs(us)[None, :, None] ** 6)).reshape(-1, 3) for off in (.0014, -.0014)])
        big = np.repeat(outer[:, None], K, 1).reshape(-1, 3)
        f = []
        for q, o in ((0, 0), (1, M * K)):
            for i in range(M - 1):
                for j in range(K - 1):
                    a = o + i * K + j
                    f.append((a, a + 1, a + K + 1, a + K))
        v = place(v); nn = turn(np.concatenate([big, -big]))
        tri = v[[q[0] for q in f]], v[[q[1] for q in f]], v[[q[2] for q in f]]
        good = np.einsum("ij,ij->i", np.cross(tri[1] - tri[0], tri[2] - tri[0]), nn[[q[0] for q in f]]) > 0
        f = [q if g else q[::-1] for q, g in zip(f, good)]
        c = np.concatenate([np.tile(SAND * .55, (M * K, 1)), np.tile(v3(.17, .095, .062), (M * K, 1))])
        add("Ear", "Skin", v, f, c, n=nn, w=flap(bone, np.tile(np.repeat(tt, K), 2)))
        for kind, N in (("top", 760), ("fringe", 300), ("inside", 460)):
            a = {"top": rng.beta(1.0, .9, N) * .93, "fringe": .30 + .68 * rng.beta(1.3, 1.0, N), "inside": rng.beta(1.0, 1.2, N) * .92}[kind]
            b = rng.uniform(-1, 1, N) if kind != "fringe" else np.sign(rng.normal(0, 1, N)) * rng.uniform(.80, 1.0, N)
            b = np.where((a > .85) & (kind == "fringe"), rng.uniform(-1, 1, N), b)
            face = -1.0 if kind == "inside" else 1.0
            length = {"top": .030 + .014 * a, "fringe": .036 + .026 * a, "inside": np.full(N, .028)}[kind] * rng.uniform(.7, 1.25, N)
            S = 5; path, norms, sides, along_ = [], [], [], []
            ph = rng.uniform(0, 6.28, N); splay = rng.normal(0, .0055, N); puff = np.abs(rng.normal(0, .004, N))
            for i in range(S):
                t = i / (S - 1)
                q = a + t * length / total * (1.0 if kind != "fringe" else .72)
                over = np.clip(q - 1, 0, None) * total
                qc = np.clip(q, 0, 1)
                o, fw = at(qc, outer) * face, at(qc, fwd)
                half = np.interp(qc, tt, np.maximum(wd, .020)) / 2
                base = at(qc, m) + fw * (b * half)[:, None] - at(qc, outer) * (np.interp(qc, [0, .5, 1], [.013, .008, .003]) * b ** 2)[:, None]
                base = base + v3(.08, .03, -1.0) * over[:, None]
                lift = .0016 + (.0075 if kind == "top" else .005) * math.sin(t * 2.2) * rng.uniform(.6, 1.3, N)
                pt = base + o * (lift + puff * t)[:, None]
                pt = pt + fw * (.0055 * np.sin(ph + 4.2 * t) * t + (b * .010 + splay) * t ** 2)[:, None]
                if kind == "fringe":
                    pt = pt + fw * (np.sign(b) * length * np.where(b > 0, .16, .40) * t)[:, None]
                pt = pt + v3(0, 0, -1) * (length * t ** 1.5 * (.55 if kind != "top" else .20) * step(.15, .45, qc))[:, None]
                path.append(pt); norms.append(unit(o + fw * (b * .35)[:, None])); sides.append(fw); along_.append(qc)
            path, norms, sides = (np.stack(q, 1) for q in (path, norms, sides))
            if kind == "fringe":
                go = unit(np.gradient(path, axis=1)); sides = unit(np.cross(go, norms))
            r = rng.random(N)
            col = mix(np.broadcast_to(SAND, (N, 3)), CREAM, np.clip(-.06 + .55 * a + rng.normal(0, .28, N), 0, 1))
            col = mix(col, RUST, .60 * step(.45, .0, a) * (r < .7))
            col = mix(col, BROWN * 1.1, .60 * (r > .70))
            if kind == "inside":
                col = mix(np.broadcast_to(BROWN, (N, 3)), SAND, r * .8)
            wisp = rng.random(N) < {"top": .30, "fringe": .65, "inside": .5}[kind]
            col = np.clip(col * np.exp(rng.normal(0, .12, (N, 1))), 0, .86)
            cards("CoatEar", place(path), turn(sides), turn(norms), np.full(N, .0095), col, flap(bone, np.stack(along_, 1).ravel()), .55, wisp)
        # the pale tuft that stands at the inner foot of the ear
        N = 85
        root = np.stack([rng.normal(.032, .005, N), rng.normal(.022, .009, N), np.full(N, .068)], -1)
        for _ in range(4):
            on = place(root); on = on - whole.normal(on) * (whole.at(on) + .003)[:, None]
            root = to_head(on) * v3(s, 1, 1)
        aim = unit(np.stack([rng.normal(-.05, .20, N) + (root[:, 0] - .033) * 25, rng.normal(.10, .18, N), np.full(N, 1.0)], -1))
        length = rng.uniform(.022, .044, N)
        t = np.linspace(0, 1, 5)
        sway = rng.normal(0, 1, (N, 3)) * v3(.007, .006, 0)
        path = root[:, None] + aim[:, None] * (length[:, None] * t)[..., None] + sway[:, None] * (t ** 2)[None, :, None] - v3(0, 0, .007) * (t ** 3)[None, :, None]
        a = rng.uniform(0, math.pi, N)
        sides = np.broadcast_to(np.stack([np.cos(a), np.sin(a), 0 * a], -1)[:, None], path.shape)
        norms = np.broadcast_to(unit(v3(.1, .75, .6)), path.shape)
        col = mix(np.broadcast_to(SAND, (N, 3)), CREAM, rng.random(N)) * np.exp(rng.normal(0, .1, (N, 1)))
        cards("CoatEar", place(path), turn(sides), turn(norms), np.full(N, .0095), np.clip(col, 0, .86), only("Head", N), .55, rng.random(N) < .55)


ears()


def whiskers():
    """A few long dark hairs on the lips and over the eyes."""
    path, col = [], []
    for s in (1, -1):
        for i in range(9):
            f, u = rng.uniform(.118, .146), rng.uniform(-.027, -.008)
            a = np.array(H(s * .021, f, u))
            d = unit(v3(s * rng.uniform(.75, 1.1), rng.uniform(.05, .7), rng.uniform(-.55, .10)))
            L = rng.uniform(.038, .062)
            t = np.linspace(0, 1, 6)[:, None]
            path.append(a + d * L * t + v3(0, .010, -.016) * t ** 2)
    path = np.array(path); N = len(path)
    go = unit(np.gradient(path, axis=1)); norms = np.broadcast_to(v3(0, -1, .3) / 1.044, path.shape)
    sides = unit(np.cross(go, norms))
    t = np.linspace(0, 1, 6)
    v = path[:, :, None] + sides[:, :, None] * (np.array([-1, 1])[None, None, :, None] * (.00018 * (1 - .75 * t))[None, :, None, None])
    base = np.arange(N)[:, None] * 12 + np.arange(5)[None] * 2
    f = np.stack([base, base + 1, base + 3, base + 2], -1).reshape(-1, 4)
    uv = np.broadcast_to(np.stack([np.full(12, .5 / COLUMNS), np.linspace(.03, .05, 12)], -1)[None], (N, 12, 2))
    c = np.broadcast_to(np.array([.060, .045, .036, 0]), (N * 12, 4))
    add("Whiskers", "Coat", v.reshape(-1, 3), f, c, uv.reshape(-1, 2), np.repeat(norms.reshape(-1, 3), 2, 0), only("Head", N * 12))


whiskers()


# ==================================================================== eyes, nose, claws
def sphere(c, r, nu=32, nv=20, pole=(0, -1, 0)):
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
    look = unit(v3(s * math.sin(GAZE * .55), -math.cos(GAZE * .55), .13))           # a little upwards, as in the photograph
    c = eye_centre(s) - eye_axes(s)[1] * .0006
    v, f, uv, n = sphere(c, EYE_R, pole=look)
    d = (v - c) @ look / EYE_R
    v = v + look * (np.clip(d - .80, 0, None) * .0040)[:, None]                      # cornea
    t = triangles(v, f[:200])
    out = np.einsum("ij,ij->", np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), n[t[:, 0]])
    add("Eye", "Eye", v, f if out > 0 else [q[::-1] for q in f], uv=uv, n=n, w=only("Head", len(v)))

v, f = nose.mesh(.02)
q = to_head(v)
hole = step(.0078, .0050, np.hypot(np.abs(q[:, 0]) - .0079, q[:, 2] - .0058 - drop(.16))) * step(.1700, .1685, q[:, 1])
c = mix(np.broadcast_to(v3(.030, .030, .033), v.shape) * (1 + .12 * noise(v, 900, 5))[:, None], v3(.003, .002, .002), hole)
pebble = np.stack([noise(v, 2100, 30 + i) for i in range(3)], -1) * .09
add("Nose", "Nose", v, f, c, uv=q[:, [0, 2]] * 60, n=unit(nose.normal(v, .0013) + pebble), w=only("Head", len(v)))


for s in (1, -1):                                                   # the wet black rim of the lids
    ax, c = eye_axes(s), eye_centre(s)
    v, f, n = [], [], []
    for i in range(41):
        t = 2 * math.pi * i / 40
        e = v3(math.cos(t), 0, math.sin(t))
        k = .0100 / math.sqrt((.97 * e[0]) ** 2 + (e[2] * (1.10 if e[2] > 0 else 1.0)) ** 2) - .0002
        mid = ax[0] * (e[0] * k) + ax[2] * (e[2] * k)
        mid = mid + ax[1] * math.sqrt(.0165 ** 2 - k ** 2)
        o = ax[0] * e[0] + ax[2] * e[2]
        for j in range(9):
            q = 2 * math.pi * j / 8
            d = o * math.cos(q) + ax[1] * math.sin(q)
            v.append(c + mid + d * .0011); n.append(d)
            if i and j:
                m = len(v) - 1; f.append((m - 10, m - 9, m, m - 1))
    v, n = np.array(v), np.array(n)
    t = triangles(v, f[:80])
    out = np.einsum("ij,ij->", np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), n[t[:, 0]])
    add("Rim", "Nose", v, f if out > 0 else [q[::-1] for q in f], np.tile(v3(.016, .013, .013), (len(v), 1)), n=n, w=only("Head", len(v)))


def spike(a, b, r, bone, material, seg=6):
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
    for y0 in (-.163, .189):
        for j, dx in enumerate((-.0125, -.0043, .0043, .0125)):
            fr = .008 if j in (1, 2) else 0
            spike((s * .0565 + dx, y0 - .027 - fr, .0085), (s * .0565 + dx * 1.04, y0 - .0355 - fr, .0032), .0022, ("Paw" if y0 < 0 else "Foot") + ("L" if s > 0 else "R"), "Claw")


# ==================================================================== pictures
def save(name, rgba):
    h, wd = rgba.shape[:2]
    im = bpy.data.images.new(name, wd, h, alpha=True)
    im.colorspace_settings.name = "Non-Color"
    im.pixels.foreach_set(np.clip(rgba, 0, 1).astype(np.float32).ravel())
    im.filepath_raw = os.path.join(OUT, name); im.file_format = "PNG"; im.save()


def fur_picture():
    """Tufts side by side; rows run from the roots to the tips. R = shade of a hair, G = the side of the lock it
    is on (the shader rounds the light over a lock with it), A = hair or nothing."""
    W, HH = 256, 1024
    out = np.zeros((HH, W * COLUMNS, 4), np.float32)
    v = (np.arange(HH) + .5) / HH
    rows = np.arange(HH)[:, None]
    for k in range(COLUMNS):
        r = np.random.default_rng(700 + k)
        full = k < LOCKS
        alpha, tone, turn_ = np.zeros((HH, W), np.float32), np.full((HH, W), .30, np.float32), np.full((HH, W), .5, np.float32)
        n = 4 if full else 3
        locks = np.linspace(.17, .83, n) + r.normal(0, .05, n)
        tall = r.uniform(.70, 1.0, n); drift = r.normal(0, .08, n); bend = r.uniform(.012, .034, n); turn = r.uniform(0, 6.28, n)
        light = r.uniform(.78, 1.08, n)
        for i in range(210 if full else 26):
            c0 = r.uniform(.05, .95) if full else r.uniform(.10, .90)
            j = np.argmin(np.abs(locks - c0))
            end = c0 + (locks[j] - c0) * (r.uniform(.40, .97) if full else r.uniform(.1, .6)) + drift[j]      # hairs meet in locks
            reach = np.clip(tall[j] * r.uniform(.62, 1.0), 0, .985)
            wave = bend[j] * np.sin(v * 6.5 + turn[j]) * v
            x = c0 + (end - c0) * v ** 1.2 + wave + r.uniform(.002, .010) * np.sin(v * r.uniform(5, 13) + r.uniform(0, 6.28)) * v
            half = r.uniform(.0045, .0088) * np.clip(1 - (v / reach) ** 2.4, 0, 1)
            shade_, middle = r.uniform(.36, 1.0) * light[j], locks[j] + drift[j] * v ** 1.2 + wave
            cols = np.clip(np.round(x * W).astype(int)[:, None] + np.arange(-4, 5)[None], 0, W - 1)
            off = (cols + .5) / W - x[:, None]
            a = np.clip((half[:, None] - np.abs(off)) * W / 1.5 + .5, 0, 1) * (half[:, None] > 0) * (v[:, None] < reach)
            across = np.clip(off / np.maximum(half[:, None], 1e-4), -1, 1)
            on = a > .4
            tone[rows, cols] = np.where(on, shade_ * (1 - .25 * np.abs(across)), tone[rows, cols])
            turn_[rows, cols] = np.where(on, .5 + .5 * np.clip((x - middle)[:, None] / (.60 / n) * .9 + across * .35, -1, 1), turn_[rows, cols])
            alpha[rows, cols] = np.maximum(alpha[rows, cols], a)
        uu = (np.arange(W) + .5) / W
        if full:
            alpha = np.maximum(alpha, np.clip(1.05 - v / .22, 0, 1)[:, None] * np.clip((.42 - np.abs(uu - .5)) * 10, 0, 1)[None])
        alpha *= np.clip((.485 - np.abs(uu - .5)) * 40, 0, 1)[None]
        out[:, k * W:(k + 1) * W] = np.stack([tone, turn_, tone, alpha], -1)
    save("fur.png", out)


def eye_picture():
    n = 256
    y, x = (np.mgrid[0:n, 0:n].astype(np.float32) + .5) / n * 2 - 1
    r, a = np.hypot(x, y), np.arctan2(y, x)
    fibre = .5 + .5 * np.sin(a * 46 + 2 * np.sin(a * 7)) * np.sin(a * 23 + 1.3 + 6 * r)
    t = np.clip((r - .15) / .13, 0, 1)[..., None]
    iris = (np.array([.115, .072, .050]) * (1 - t) + np.array([.31, .215, .155]) * t) * (.78 + .36 * fibre[..., None])
    iris = iris * (1.05 - .55 * np.clip(y / .30 * .5 + .5, 0, 1))[..., None]                   # the upper lid shades it
    ring = np.clip((r - .275) / .03, 0, 1)[..., None]
    c = iris * (1 - ring) + np.array([.055, .040, .036]) * ring
    white = np.clip((r - .345) / .03, 0, 1)[..., None]
    c = c * (1 - white) + np.array([.42, .35, .32]) * white
    pupil = np.clip((.165 - r) / .02, 0, 1)[..., None]
    c = c * (1 - pupil) + .010 * pupil
    save("eye.png", np.concatenate([c, np.ones((n, n, 1))], -1))


fur_picture(); eye_picture()

# ==================================================================== objects
print("objects")
arm = bpy.data.objects.new("LunaRig", bpy.data.armatures.new("LunaRig"))
scene.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="EDIT")
for n, (parent, a) in BONES.items():
    e = arm.data.edit_bones.new(n)
    e.head = a; e.tail = (a[0], a[1], a[2] + .05)              # all bones stand upright: rests without rotation
    e.parent = arm.data.edit_bones[parent] if parent else None
bpy.ops.object.mode_set(mode="OBJECT")
mats = {}
for n, c, r in (("Coat", (1, 1, 1), .8), ("Skin", (1, 1, 1), .9), ("Eye", (.05, .03, .02), .05), ("Nose", (.03, .03, .03), .4), ("Claw", (.05, .04, .035), .5)):
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = r; b.inputs["Base Color"].default_value = (*c, 1)
    if n in ("Coat", "Skin", "Nose"):
        vc = m.node_tree.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"
        m.node_tree.links.new(vc.outputs["Color"], b.inputs["Base Color"])
    mats[n] = m

for obj, chosen in (("LunaCoat", lambda p: p[1] == "Coat"), ("LunaBody", lambda p: p[1] != "Coat")):
    use = [p for p in parts if chosen(p)]
    V = np.concatenate([p[2] for p in use]); C = np.concatenate([p[4] for p in use]); U = np.concatenate([p[5] for p in use])
    Nn = np.concatenate([p[6] for p in use]); Wt = np.concatenate([p[7] for p in use])
    faces, slot, off = [], [], 0
    names = list(dict.fromkeys(p[1] for p in use))
    for p in use:
        faces += [tuple(int(i) + off for i in f) for f in p[3]]
        slot += [names.index(p[1])] * len(p[3]); off += len(p[2])
    assert np.isfinite(V).all() and np.isfinite(Nn).all()
    me = bpy.data.meshes.new(obj)
    me.from_pydata(V.tolist(), [], faces)
    for n in names:
        me.materials.append(mats[n])
    me.polygons.foreach_set("material_index", slot)
    me.polygons.foreach_set("use_smooth", [True] * len(faces))
    col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    col.data.foreach_set("color", C.astype(np.float32).ravel())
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
        col_ = np.round(Wt[:, j], 2)
        for val in np.unique(col_[col_ > 0]):
            vg.add(np.nonzero(col_ == val)[0].tolist(), float(val), "REPLACE")
    ob.modifiers.new("Rig", "ARMATURE").object = arm
    print(obj, len(V), "verts", sum(len(f) - 2 for f in faces), "triangles")
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "luna.glb"), export_format="GLB", export_yup=True, export_animations=False,
                          export_all_influences=False, export_vertex_color="ACTIVE", export_normals=True)
print("Exported luna.glb")


# ==================================================================== pictures from Blender, to compare with the photograph
def render(folder, views):
    from mathutils import Vector
    os.makedirs(folder, exist_ok=True)
    fur = mats["Coat"].node_tree; b = fur.nodes["Principled BSDF"]
    new = lambda t, kind: t.nodes.new(kind)
    pic = new(fur, "ShaderNodeTexImage"); pic.image = bpy.data.images["fur.png"]
    vc = next(n for n in fur.nodes if n.type == "VERTEX_COLOR")
    uv = new(fur, "ShaderNodeUVMap"); sep = new(fur, "ShaderNodeSeparateXYZ"); fur.links.new(uv.outputs[0], sep.inputs[0])
    ramp = new(fur, "ShaderNodeMapRange"); fur.links.new(sep.outputs[1], ramp.inputs[0])
    ramp.inputs[1].default_value = 0; ramp.inputs[2].default_value = .6; ramp.inputs[3].default_value = .62; ramp.inputs[4].default_value = 1.05
    a = new(fur, "ShaderNodeMath"); a.operation = "MULTIPLY"; fur.links.new(ramp.outputs[0], a.inputs[0])
    tone = new(fur, "ShaderNodeMapRange"); fur.links.new(pic.outputs[0], tone.inputs[0])
    tone.inputs[3].default_value = .62; tone.inputs[4].default_value = 1.12
    fur.links.new(tone.outputs[0], a.inputs[1])
    mul = new(fur, "ShaderNodeVectorMath"); mul.operation = "SCALE"
    fur.links.new(vc.outputs[0], mul.inputs[0]); fur.links.new(a.outputs[0], mul.inputs["Scale"])
    fur.links.new(mul.outputs[0], b.inputs["Base Color"]); fur.links.new(pic.outputs[1], b.inputs["Alpha"])
    b.inputs["Specular IOR Level"].default_value = .2
    ey = mats["Eye"].node_tree; pic = new(ey, "ShaderNodeTexImage"); pic.image = bpy.data.images["eye.png"]
    ey.links.new(pic.outputs[0], ey.nodes["Principled BSDF"].inputs["Base Color"])
    pic.image.colorspace_settings.name = "sRGB"
    ey.nodes["Principled BSDF"].inputs["Coat Weight"].default_value = 1
    scene.render.engine = "CYCLES"; scene.cycles.samples = 48; scene.cycles.use_denoising = True
    scene.cycles.transparent_max_bounces = 40
    prefs = bpy.context.preferences.addons["cycles"].preferences
    try:
        prefs.compute_device_type = "OPTIX"; prefs.get_devices()
        for d in prefs.devices:
            d.use = d.type != "CPU"
        scene.cycles.device = "GPU"
    except Exception as error:
        print("no GPU for Cycles:", error)
    scene.render.resolution_x = scene.render.resolution_y = 1000
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("Room"); scene.world = world; world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (.32, .33, .36, 1); world.node_tree.nodes["Background"].inputs[1].default_value = .8
    for at, size, power, colour in (((1.3, -1.7, 1.5), .9, 34, (1, .97, .93)), ((-1.6, -.9, .9), 1.2, 9, (1, .92, .82)), ((.2, 1.5, 1.3), 1.0, 14, (.9, .95, 1))):
        l = bpy.data.lights.new("Window", "AREA"); l.size = size; l.energy = power; l.color = colour
        o = bpy.data.objects.new("Window", l); scene.collection.objects.link(o); o.location = at
        o.rotation_euler = (Vector((0, -.1, .35)) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    pl = bpy.data.meshes.new("Floor"); pl.from_pydata([(-4, -4, 0), (4, -4, 0), (4, 4, 0), (-4, 4, 0)], [], [(0, 1, 2, 3)])
    fm = bpy.data.materials.new("Floor"); fm.use_nodes = True; fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.12, .10, .085, 1)
    pl.materials.append(fm); scene.collection.objects.link(bpy.data.objects.new("Floor", pl))
    cam = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera")); scene.collection.objects.link(cam); scene.camera = cam
    spots = {"photo": ((0, -1.32, .86), (0, -.14, .400), 21), "front": ((0, -1.75, .55), (0, 0, .28), 24), "side": ((1.75, 0, .40), (0, 0, .29), 26),
             "three": ((1.05, -1.25, .62), (0, 0, .28), 24), "back": ((-.75, 1.45, .70), (0, 0, .28), 25), "face": ((.10, -.85, .50), (0, -.25, .45), 18)}
    for v in views:
        at, look, fov = spots[v]
        head = arm.pose.bones["Head"]; head.rotation_mode = "XYZ"
        head.rotation_euler = (math.radians(9), math.radians(-7), math.radians(-11)) if v == "photo" else (0, 0, 0)
        cam.location = at; cam.data.angle = math.radians(fov)
        cam.rotation_euler = (Vector(look) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(folder, "blender_%s.png" % v)
        bpy.ops.render.render(write_still=True)


opts = dict(a[2:].split("=", 1) for a in ARGS if a.startswith("--") and "=" in a)
if "render" in opts:
    render(opts["render"], opts.get("views", "photo,front,side,three,back,face").split(","))
