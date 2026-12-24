"""Build the night spiders: a hairy body with the pale face of someone pressing out of the abdomen from inside,
and three human heads for it. Run each part on its own (they can run side by side):
    blender -b --factory-startup -P build_spider.py -- --part=body|head0|head1|head2|textures

Writes godot/characters/spider/body.glb      Carapace, Sac, Neck, Femur, Tibia, Fang, Arm, HandL, HandR
       godot/characters/spider/head_<n>.glb  Head (skin, teeth, eyes)
                                             0 the widow: long wet hair, torn cheeks, milky eyes and six more on the forehead
                                             1 the split one: no nose, sockets full of spider eyes, the jaw opens sideways
                                             2 the grinning one: lidless eyes with several pupils, needle teeth up to the cheekbones
       godot/characters/spider/hairs.png     eight tufts (R shade, A hair), skin_detail.png  pores and creases (RG slope, B height)
Every part with hair has two more meshes, <name>Hair (near) and <name>HairFar (thin, for a distance).
spider_model.gd puts the parts together, spider.gd moves them.

Metres, in Godot's axes: Y up, the head looks along -Z. Colours are linear and stored as square roots (8 bits would
band in the dark). Skin: UV = (wetness, chitin), UV2 = (share of the jaw's turn, share of the push from inside), COLOR.a = cavity.
Hair: UV = tuft and root to tip, UV2.x = metres of free hanging length, COLOR.a = how pale the tip is.
Heads are sculpted with the mouth wide open; skin.gdshader closes it with the turn given in JAW (same numbers in spider_model.gd).
"""
import bpy, math, os, sys
import numpy as np
import openvdb

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "godot", "characters", "spider")
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PART = next((a.split("=")[1] for a in ARGS if a.startswith("--part=")), "body")
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = np.random.default_rng({"body": 41, "head0": 5, "head1": 17, "head2": 29}.get(PART, 3))

#            hinge (x, y, z)        pitch   yaw   shift when open
JAW = {0: ((.058, -.018, .012), math.radians(37), 0.0, (0, -.012, -.010)),
       1: ((.058, -.018, .012), math.radians(20), math.radians(30), (0, -.008, -.004)),
       2: ((.058, -.014, .012), math.radians(31), 0.0, (0, -.008, -.006))}

SKIN = np.array([.235, .200, .145])
PALE = np.array([.345, .320, .250])
LIVID = np.array([.092, .056, .052])
BLOOD = np.array([.070, .010, .008])
BLACK = np.array([.006, .004, .005])
SHELL = np.array([.030, .021, .017])
RUST = np.array([.050, .024, .012])
TAN = np.array([.105, .072, .045])
BONE = np.array([.50, .40, .22])


def v3(*a):
    return np.array(a, dtype=float)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def bell(x):
    return np.exp(-np.square(x))


def mix(a, b, t):
    t = np.clip(np.asarray(t, float), 0, 1)[..., None]
    return a * (1 - t) + b * t


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def noise(p, scale, seed, octaves=1):
    """Smooth random waves, about -1..1; scale = waves per metre."""
    out = 0
    for o in range(octaves):
        r = np.random.default_rng(seed * 31 + o)
        s = np.zeros(p.shape[:-1])
        for _ in range(9):
            k = unit(r.normal(0, 1, 3)) * scale * 2 ** o * 6.28 * r.uniform(.6, 1.3)
            s += np.sin(p @ k + r.uniform(0, 6.28))
        out = out + s / 4.2 / 1.7 ** o
    return out


def turn(axis, a):
    c, s = math.cos(a), math.sin(a)
    return {"x": np.array([[1, 0, 0], [0, c, -s], [0, s, c]]), "y": np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]),
            "z": np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])}[axis]


# ==================================================================== distance field (after build_luna.py)
class Field:
    def __init__(self, lo, hi, h):
        self.lo, self.h = np.array(lo, float), h
        self.n = np.ceil((np.array(hi) - self.lo) / h).astype(int) + 1
        self.d = np.full(self.n, .06, np.float32)

    def region(self, lo, hi, pad):
        a = np.clip(np.floor((np.array(lo) - pad - self.lo) / self.h).astype(int), 0, self.n)
        b = np.clip(np.ceil((np.array(hi) + pad - self.lo) / self.h).astype(int) + 1, 0, self.n)
        axes = [(np.arange(i, j) * self.h + o).astype(np.float32) for i, j, o in zip(a, b, self.lo)]
        return tuple(slice(i, j) for i, j in zip(a, b)), np.meshgrid(*axes, indexing="ij", sparse=True)

    def put(self, s, d, k, carve):
        old = self.d[s]
        if carve:
            d = -d
            h = np.clip(k - np.abs(old - d), 0, None) / k
            self.d[s] = np.maximum(old, d) + h * h * k / 4
        else:
            h = np.clip(k - np.abs(old - d), 0, None) / k
            self.d[s] = np.minimum(old, d) - h * h * k / 4

    def cone(self, a, b, ra, rb, k=.01, carve=False):
        a, b = np.array(a, float), np.array(b, float); r = max(ra, rb)
        s, (x, y, z) = self.region(np.minimum(a, b) - r, np.maximum(a, b) + r, k + .012)
        q = b - a
        t = np.clip(((x - a[0]) * q[0] + (y - a[1]) * q[1] + (z - a[2]) * q[2]) / max(q @ q, 1e-9), 0, 1)
        d = np.sqrt((x - a[0] - t * q[0]) ** 2 + (y - a[1] - t * q[1]) ** 2 + (z - a[2] - t * q[2]) ** 2)
        self.put(s, d - (ra + (rb - ra) * t), k, carve)

    def chain(self, pts, radii, k=.01, carve=False):
        for a, b, ra, rb in zip(pts[:-1], pts[1:], radii[:-1], radii[1:]):
            self.cone(a, b, ra, rb, k, carve)

    def ball(self, c, r, k=.01, carve=False, R=None):
        c, r = np.array(c, float), np.array(r, float) * np.ones(3)
        s, (x, y, z) = self.region(c - r.max(), c + r.max(), k + .012)
        R = np.eye(3) if R is None else R                 # columns are the ellipsoid's own axes
        p = [x - c[0], y - c[1], z - c[2]]
        q = [p[0] * R[0, i] + p[1] * R[1, i] + p[2] * R[2, i] for i in range(3)]
        k0 = np.sqrt(sum((q[i] / r[i]) ** 2 for i in range(3)))
        k1 = np.sqrt(sum((q[i] / r[i] ** 2) ** 2 for i in range(3)))
        self.put(s, k0 * (k0 - 1) / np.maximum(k1, 1e-6), k, carve)

    def at(self, p):
        shape = p.shape[:-1]; p = p.reshape(-1, 3)
        q = np.clip((p - self.lo) / self.h, 0, self.n - 1.001)
        i = q.astype(int); f = q - i
        out = np.zeros(len(p))
        for a in (0, 1):
            for b in (0, 1):
                for c in (0, 1):
                    w = (f[:, 0] if a else 1 - f[:, 0]) * (f[:, 1] if b else 1 - f[:, 1]) * (f[:, 2] if c else 1 - f[:, 2])
                    out += w * self.d[i[:, 0] + a, i[:, 1] + b, i[:, 2] + c]
        return out.reshape(shape)

    def normal(self, p, e=.003):
        return unit(np.stack([self.at(p + e * a) - self.at(p - e * a) for a in np.eye(3)], -1))

    def mesh(self, adaptivity=0.0):
        g = openvdb.FloatGrid(.06)
        g.copyFromArray(self.d)
        v, t, q = g.convertToPolygons(0.0, adaptivity)
        q = np.asarray(q, int).reshape(-1, 4); t = np.asarray(t, int).reshape(-1, 3)
        t = np.concatenate([t, q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
        v = np.array(v, float) * self.h + self.lo
        a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
        if np.einsum("ij,ij->i", a, np.cross(b, c)).sum() < 0:
            t = t[:, ::-1]
        return largest(v, t)


def largest(v, t):
    """Only the outer skin: the biggest connected piece (carving leaves loose crumbs and closed bubbles)."""
    lab = np.arange(len(v))
    while True:
        m = lab[t].min(1)
        new = lab.copy()
        for j in range(3):
            np.minimum.at(new, t[:, j], m)
        new = new[new]
        if (new == lab).all():
            break
        lab = new
    ids, count = np.unique(lab[t[:, 0]], return_counts=True)
    t = t[lab[t[:, 0]] == ids[count.argmax()]]
    use, t = np.unique(t, return_inverse=True)
    return v[use], t.reshape(-1, 3)


def smooth_normals(v, t):
    n = np.zeros_like(v)
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    for j in range(3):
        np.add.at(n, t[:, j], f)
    return unit(n)


def cavity(F, p, n):
    """1 in the open, 0 deep in a fold."""
    a = np.clip(F.at(p + n * .006) / .006, 0, 1) * .5 + np.clip(F.at(p + n * .018) / .018, 0, 1) * .5
    return np.clip(a, 0, 1)


# ==================================================================== collecting geometry
objects = {}         # name -> list of (material, v, t, n, colour rgba, uv, uv2)


def add(name, material, v, t, n, c, uv, uv2=None, a=1.0):
    c = np.broadcast_to(np.asarray(c, float), (len(v), 3))
    c = np.concatenate([np.sqrt(np.clip(c, 0, 1)), np.broadcast_to(np.asarray(a, float), len(v))[:, None]], 1)
    col = lambda q: np.stack([np.broadcast_to(np.asarray(i, float), len(v)) for i in q], -1)
    objects.setdefault(name, []).append((material, np.asarray(v, float), np.asarray(t, int), np.asarray(n, float), c,
                                         col(uv), col(uv2 if uv2 is not None else (0, 0))))


def tube(path, radii, sides=8, flat=1.0, axis=None, bump=None):
    """v, t, n, (along 0..1, angle). bump(along, angle) scales the radius."""
    path = np.asarray(path, float); m = len(path)
    tan = unit(np.gradient(path, axis=0))
    ax = unit(np.cross(tan[0], [0, 0, 1.0]) if abs(tan[0][2]) < .9 else np.cross(tan[0], [1.0, 0, 0])) if axis is None else np.array(axis, float)
    rows = []
    ang = np.arange(sides) * 2 * math.pi / sides
    for j in range(m):
        ax = unit(ax - tan[j] * (ax @ tan[j])); b = np.cross(tan[j], ax)
        r = max(radii[j], 1e-5) * (np.ones(sides) if bump is None else bump(j / (m - 1), ang))
        rows.append(path[j] + np.cos(ang)[:, None] * ax * r[:, None] + np.sin(ang)[:, None] * b * r[:, None] * flat)
    v = np.concatenate(rows)
    i = (np.arange(m - 1)[:, None] * sides + np.arange(sides)[None]).ravel()
    k = (np.arange(m - 1)[:, None] * sides + (np.arange(sides)[None] + 1) % sides).ravel()
    t = np.concatenate([np.stack([i, k, k + sides], -1), np.stack([i, k + sides, i + sides], -1)])
    n = smooth_normals(v, t)
    mid = np.repeat(path, sides, 0)
    if ((v - mid) * n).sum() < 0:
        t = t[:, ::-1]; n = -n
    return v, t, n, (np.repeat(np.linspace(0, 1, m), sides), np.tile(ang, m))


def sphere(c, r, nu=22, nv=14):
    a = np.linspace(0, math.pi, nv); b = np.arange(nu) * 2 * math.pi / nu
    n = np.stack([np.sin(a)[:, None] * np.cos(b), np.sin(a)[:, None] * np.sin(b), np.repeat(np.cos(a)[:, None], nu, 1)], -1).reshape(-1, 3)
    i = (np.arange(nv - 1)[:, None] * nu + np.arange(nu)).ravel(); k = (np.arange(nv - 1)[:, None] * nu + (np.arange(nu) + 1) % nu).ravel()
    t = np.concatenate([np.stack([i, i + nu, k + nu], -1), np.stack([i, k + nu, k], -1)])
    n, t = n[:, [0, 2, 1]], t[:, ::-1]                     # poles up and down, under the lids, not in the pupil
    return np.array(c, float) + n * r, t, n


def eye(name, c, r, kind):
    """kind: 0 black spider eye, 1 dead human eye, 2 human eye with several pupils (eye.gdshader draws them)."""
    v, t, n = sphere(c, r, 30 if kind else 16, 20 if kind else 10)
    add(name, "Eye", v, t, n, (kind / 2, 0, 0), (r * 10, 0))


# ==================================================================== hair
COLUMNS = 8          # 0-3 fuzz, 4-5 a few long hairs, 6 one stiff bristle, 7 a wet lock


def scatter(v, t, count, density=None):
    a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
    p = np.linalg.norm(np.cross(b - a, c - a), axis=1)
    if density is not None:
        p = p * np.clip(density((a + b + c) / 3), 0, None)
    i = rng.choice(len(t), count, p=p / p.sum())
    r = rng.random((count, 2)); r = np.where(r.sum(1, keepdims=True) > 1, 1 - r, r)
    n = unit(np.cross(b - a, c - a))[i]
    return a[i] + (b[i] - a[i]) * r[:, :1] + (c[i] - a[i]) * r[:, 1:], n


def ribbons(name, path, normal, width, colour, column, pale=.5, hang=None):
    """Hair cards along path (N, S, 3)."""
    N, S = path.shape[:2]
    go = unit(np.gradient(path, axis=1))
    look = unit(normal + rng.normal(0, .55, (N, 3)))[:, None]
    side = unit(np.cross(go, np.broadcast_to(look, go.shape)))
    t = np.linspace(0, 1, S)
    u = np.array([-1.0, 1.0])
    wide = np.broadcast_to(np.asarray(width, float), N)
    v = path[:, :, None] + side[:, :, None] * (u[None, None, :, None] * wide[:, None, None, None] / 2)
    # hairs stand off the skin: light them partly by the skin they grow on, partly by their own roundness
    own = unit(np.cross(side, go)); own = own * np.sign((own * normal[:, None]).sum(-1, keepdims=True) + 1e-6)
    n = unit(normal[:, None] * .8 + own * .6)[:, :, None] + side[:, :, None] * u[None, None, :, None] * .35
    flip = np.where(rng.random(N) < .5, -1, 1)
    uu = (u[None] * flip[:, None] * .47 + .5 + np.broadcast_to(column, N)[:, None]) / COLUMNS
    uv = np.stack(np.broadcast_arrays(uu[:, None], t[None, :, None] * .985 + .006), -1).reshape(-1, 2)
    base = np.arange(N)[:, None] * S * 2 + np.arange(S - 1)[None] * 2
    f = np.concatenate([np.stack([base, base + 1, base + 3], -1).reshape(-1, 3), np.stack([base, base + 3, base + 2], -1).reshape(-1, 3)])
    c = np.repeat(np.broadcast_to(np.asarray(colour, float), (N, 3)), S * 2, 0)
    h = np.zeros(N * S * 2) if hang is None else np.repeat(hang.ravel(), 2)
    add(name, "Hair", v.reshape(-1, 3), f, unit(n).reshape(-1, 3), c, uv.T, (h, 0), np.repeat(np.broadcast_to(pale, N), S * 2))


def bristle(name, root, n, flow, length, lift, width, colour, column, steps=3, curl=.5, pale=.5, wild=.18):
    """Hairs that rise from the skin at `lift` (0 lies down, 1 stands up) and curl over towards flow."""
    N = len(root)
    length = np.broadcast_to(length, N) * rng.uniform(.7, 1.25, N)
    lie = unit(flow - n * (flow * n).sum(1, keepdims=True) + rng.normal(0, wild, (N, 3)))
    lift = np.clip(np.broadcast_to(lift, N) + rng.normal(0, .08, N), .04, 1)[:, None]
    d = unit(n * lift + lie * (1.02 - lift))
    path = [root - n * .0015]
    for i in range(steps - 1):
        path.append(path[-1] + d * (length / (steps - 1))[:, None])
        d = unit(d + lie * curl / (steps - 1))
    ribbons(name, np.stack(path, 1), n, width * rng.uniform(.8, 1.25, N), colour, column, pale)


def pick(columns, n):
    return rng.choice(columns, n)


def coat(name, v, t, count, density, flow, length, lift, colour, pale=.5, long_share=.12, long_by=2.3, far=.22, width=.36):
    """The usual spider's coat: dense short fuzz, long bristles standing out of it, and a thin version for a distance."""
    for obj, k, wide in ((name + "Hair", 1.0, 1.0), (name + "HairFar", far, 1.9)):
        m = int(count * k)
        p, n = scatter(v, t, m, density)
        L = length(p) if callable(length) else length
        bristle(obj, p, n, flow(p, n), L, lift, np.maximum(np.broadcast_to(L, m) * width, .005) * wide, colour(p), pick([0, 1, 2, 3], m), 3 if k == 1 else 2, .7, pale)
        m = int(count * k * long_share)
        p, n = scatter(v, t, m, density)
        L = np.broadcast_to(length(p) if callable(length) else length, m) * long_by
        bristle(obj, p, n, flow(p, n), L, min(1, lift + .25), L * .16 * wide, colour(p) * .7, pick([4, 5, 6, 6], m), 4 if k == 1 else 2, .55, pale * 1.4, .25)


def stubble(name, v, t, count, density, flow, length, lift, colour, far=.3):
    """Single black hairs, far apart, on skin that is still human."""
    for obj, k in ((name + "Hair", 1.0), (name + "HairFar", far)):
        m = int(count * k)
        p, n = scatter(v, t, m, density)
        L = np.broadcast_to(length(p) if callable(length) else length, m)
        bristle(obj, p, n, flow(p, n), L, lift, np.maximum(L * .11, .0022) * (1 if k == 1 else 1.8), colour(p), np.full(m, 6), 4 if k == 1 else 2, .7, .25, .35)


# ==================================================================== body
def banded(x, seed=1):
    """Leg colours along its length (0..1): dark joints, pale rings, as on a wolf spider."""
    return np.clip(.55 * bell((x - .30) / .10) + .75 * bell((x - .66) / .085) + .25 * bell((x - .47) / .05), 0, 1)


def leg(name, length, path, radius, claws):
    ts = np.linspace(0, 1, 70)
    P = path(ts); R = radius(ts)
    lumps = lambda u, a: 1 + .05 * np.sin(a * 3 + u * 23) + .045 * np.sin(a * 5 - u * 41) + .05 * np.cos(a * 2) ** 8
    v, t, n, (u, a) = tube(P, R, 22, 1.0, (0, 1, 0), lumps)
    v = v + n * (.0009 * noise(v, 60, 5, 2))[:, None]
    n = smooth_normals(v, t)
    c = mix(np.broadcast_to(SHELL * .55, v.shape), TAN * .30, banded(u) * .8)
    c = c * (1 + .35 * noise(v, 40, 3, 2))[:, None]
    under = step(.2, -.8, n[:, 1])
    c = mix(c, LIVID * .45, under * .4)
    add(name, "Skin", v, t, n, np.clip(c, .002, 1), (.35, .9), None, 1.0)
    # stout black spurs in pairs on the underside and the flanks
    for i in range(16 if claws else 9):
        x = rng.uniform(.14, .86); a = rng.choice([-1, 1]) * rng.uniform(.8, 2.6)
        j = int(x * 69); d = v3(0, math.cos(a), math.sin(a))
        b = P[j] + d * R[j] * .85; L = rng.uniform(.016, .030)
        q = np.stack([b, b + d * L * .5 + v3(L * .35, 0, 0), b + d * L * .7 + v3(L * 1.0, 0, 0)])
        sv, st, sn, _ = tube(q, [.0021, .0014, .0001], 6)
        add(name, "Skin", sv, st, sn, BLACK * 1.5, (.8, 1), None, 1.0)
    col = lambda p: mix(np.broadcast_to(SHELL * .9, p.shape), TAN, banded(p[:, 0] / length)) * rng.uniform(.6, 1.35, (len(p), 1))
    thin = lambda p: 1.0 - .75 * bell((p[:, 0] / length - (.145 if claws else .13)) / .035) - (.7 * bell((p[:, 0] / length - .60) / .03) if claws else 0)
    size = lambda p: np.interp(p[:, 0] / length, [0, .15, .6, .9, 1], [.018, .026, .024, .016, .008] if claws else [.018, .027, .027, .025, .022])
    coat(name, v, t, 1000 if claws else 860, thin, lambda p, n: np.broadcast_to(v3(1, 0, 0), p.shape), size, .50, col, .55, .24, 3.0)
    if claws:                                             # two hooks and a pad of hair to stand on
        for s in (-1, 1):
            q = P[-1] + np.array([(-.012, .001, s * .002), (.002, .007, s * .005), (.012, .003, s * .007), (.013, -.007, s * .008)])
            sv, st, sn, _ = tube(q, [.0034, .0030, .0018, .0002], 7)
            add(name, "Skin", sv, st, sn, BLACK, (1, 1), None, 1.0)


def femur():
    path = lambda t: np.stack([t * .42, .020 * np.sin(math.pi * t) + .006 * np.sin(t * 7), 0 * t], -1)
    r = lambda t: np.interp(t, [0, .05, .10, .16, .24, .45, .75, .92, 1], [.030, .034, .026, .024, .031, .0315, .0235, .021, .023])
    leg("Femur", .42, path, r, False)


def tibia():
    def path(t):
        y = np.interp(t, [0, .10, .22, .40, .55, .62, .80, .88, 1], [0, .020, .030, .034, .030, .029, .014, .010, 0])
        k = np.hanning(9); k /= k.sum()
        return np.stack([t * .60, np.convolve(np.pad(y, 4, mode="reflect", reflect_type="odd"), k, "valid"), 0 * t], -1)
    r = lambda t: np.interp(t, [0, .06, .13, .17, .28, .52, .56, .60, .82, .86, .97, 1], [.022, .0265, .021, .0185, .0215, .0150, .0165, .0125, .0088, .0100, .0068, .003])
    leg("Tibia", .60, path, r, True)


def skin_object(name, F, colour, wet=.2, chitin=0.0, adaptivity=0.0, shape=None, push=None, jaw=None, fine=.003):
    v, t = F.mesh(adaptivity)
    n = F.normal(v, fine)
    cav = cavity(F, v, n)
    if shape is not None:
        v = v + n * shape(v, n)[:, None]
        n = smooth_normals(v, t)
    g = lambda q: q(v, n, cav) if callable(q) else q
    add(name, "Skin", v, t, n, np.clip(g(colour), .001, 1), (g(wet), g(chitin)), (g(jaw) if jaw else 0, g(push) if push else 0), cav)
    print(name, len(v), "verts", len(t), "triangles")
    return v, t, n


def carapace():
    F = Field((-.24, -.13, -.25), (.24, .17, .25), .0036)
    F.ball((0, 0, .01), (.142, .070, .180), .02)
    F.ball((0, .025, -.085), (.088, .066, .100), .03)
    F.cone((0, .012, .15), (0, .018, .24), .040, .026, .03)
    for s in (1, -1):
        for i in range(4):
            z = -.09 + .065 * i
            F.ball((s * .100, .004, z), (.054, .040, .034), .014)                     # coxae
            F.cone((s * .035, -.045, z * .8 + .01), (s * .10, -.012, z), .026, .026, .014)
            F.cone((s * .03, .058, .02), (s * .12, .028, z * 1.35), .004, .010, .010, True)       # grooves from the middle
        F.cone((s * .045, .030, -.16), (s * .038, .075, -.06), .016, .010, .02)          # tendons that run up from the neck
    for i in range(7):                                                                  # someone's spine
        z = -.150 + .048 * i
        y = .070 + .018 * bell((z + .07) / .09) - .10 * max(0, z - .08)
        F.ball((0, y, z), (.011, .012, .0145), .014)
        F.cone((0, y + .004, z), (0, y + .021, z + .013), .0055, .0025, .008)
        for s in (1, -1):
            F.cone((0, y - .003, z), (s * .040, y - .016, z + .020), .0055, .0035, .012)       # and the stumps of ribs
    bald = lambda p: step(.050, .020, np.abs(p[:, 0])) * step(.03, .06, p[:, 1])

    def colour(v, n, cav):
        c = mix(np.broadcast_to(SHELL * 1.2, v.shape), SKIN * .55, bald(v) * .85)
        c = mix(c, LIVID, .4 * step(-.1, .9, noise(v, 14, 8, 2)) * bald(v))
        c = mix(c, BONE * .8, bald(v) * step(.075, .10, v[:, 1]) * step(.02, .004, np.abs(v[:, 0])) * .6)
        return c * (.35 + .65 * cav)[:, None] * (1 + .3 * noise(v, 45, 4))[:, None]
    v, t, n = skin_object("Carapace", F, colour, .4, lambda v, n, c: .9 - .8 * bald(v), .02, lambda v, n: .0011 * noise(v, 50, 2, 2), fine=.005)
    flow = lambda p, n: unit(np.stack([p[:, 0] * 3, 0 * p[:, 0] - .2, .6 + 0 * p[:, 0]], -1))
    col = lambda p: mix(np.broadcast_to(SHELL, p.shape), TAN * .9, step(.2, 1.1, noise(p, 9, 6))) * rng.uniform(.6, 1.3, (len(p), 1))
    coat("Carapace", v, t, 2700, lambda p: 1.02 - bald(p), flow, .026, .46, col, .5, .13, 2.8)


def relief(u, w, seed=0):
    """A screaming face and two hands behind a stretched skin; u to the side, w up, unit = half a face. Height 0..1 and hollows."""
    s = np.abs(u)
    oval = step(1.12, .55, np.hypot(u / .80, (w + .02) / 1.08))
    h = .42 * oval
    h += .24 * bell((w - .36 - .10 * s) / .10) * step(.72, .45, s) * (1 - .5 * bell(u / .10))      # brow
    h -= .42 * bell((s - .31) / .17) * bell((w - .15) / .15)                                     # sockets
    h += .44 * bell(u / .10) * step(-.24, -.10, w) * step(.42, .10, w) * (1 - .45 * step(-.05, .35, w))      # nose
    h += .24 * bell((s - .50) / .16) * bell((w + .10) / .14)                                     # cheekbones
    m = np.hypot(u / .27, (w + .60) / .34)
    h += .26 * bell((m - 1.05) / .22)                                                           # lips stretched round the scream
    h -= .62 * step(1.0, .45, m)
    h += .20 * bell(u / .22) * bell((w + 1.06) / .13)                                            # chin
    for sg in (1, -1):                                                                          # hands: palms and spread fingers
        px, pw = sg * 1.26, -.42 + .16 * sg
        h = np.maximum(h, .50 * bell(np.hypot((u - px) / .25, (w - pw) / .27) ** 2 * .9))
        for f in range(5):
            a = (-.80 + .36 * f) * sg + .10 * sg if f else -1.35 * sg
            L = (.50, .66, .74, .68, .52)[f]
            d = np.array([-math.sin(a) * 1.0, math.cos(a)])
            t = np.clip((u - px) * d[0] + (w - pw) * d[1], .10, L)
            off = np.hypot(u - px - t * d[0], w - pw - t * d[1])
            k = .10 + .02 * np.cos(t / L * 9)
            h = np.maximum(h, (.40 + .24 * bell((t - L) / .12) + .08 * bell((t - L * .55) / .08)) * bell(off / k))
    return h


FACE_AT = unit(v3(0, .80, .60))                             # where on the abdomen it presses out (up and back)
FACE_UP = unit(v3(0, .60, -.80))


def sac():
    C, Rr = v3(0, .045, .02), v3(.232, .190, .300)
    F = Field((-.30, -.23, -.40), (.30, .33, .44), .0062)
    F.ball(C, Rr, .02)
    F.ball((0, .000, -.17), (.130, .110, .130), .05)
    F.cone((0, -.02, -.24), (0, -.035, -.36), .050, .026, .05)
    for s in (1, -1):
        F.cone((s * .024, .010, .30), (s * .030, .022, .372), .018, .006, .012)               # spinnerets
        F.cone((s * .020, -.022, .295), (s * .024, -.030, .352), .015, .005, .012)
        F.ball((s * .10, -.09, .02), (.09, .06, .16), .05)

    def spot(p):
        """Coordinates on the face behind the skin, and how much a point belongs to it."""
        q = p - C
        side, up = q[:, 0] / .118, q @ FACE_UP / .118
        return side, up, step(.02, .10, q @ FACE_AT)

    def face(p):
        side, up, on = spot(p)
        return relief(side, up) * on

    def around(p):
        side, up, on = spot(p)
        return on * step(1.95, 1.25, np.hypot(side / 1.06, (up + .1) / .92))

    def shape(v, n):
        q = v - C
        r = np.hypot(q[:, 0], q[:, 1])
        fold = np.sin(v[:, 2] * 105 + 1.6 * noise(v, 5, 7)) * step(.05, .15, r) * (1 - around(v))
        side, up, on = spot(v)
        a = np.arctan2(up + .1, side)
        strain = np.sin(a * 23 + 2.5 * noise(v, 7, 12)) * bell((np.hypot(side, up + .1) - 1.75) / .35) * on      # skin pulled into rays
        return .0045 * fold + .0030 * strain + .036 * face(v) + .0022 * noise(v, 22, 9, 3)

    def colour(v, n, cav):
        ar, fa = around(v), face(v)
        c = mix(np.broadcast_to(SHELL * 1.3, v.shape), RUST * .6, step(-.3, .9, noise(v, 7, 3, 2)))
        thin = mix(np.broadcast_to(LIVID * 1.05, v.shape), SKIN * .95, step(.06, .62, fa))
        thin = mix(thin, PALE * .95, step(.55, .95, fa))
        thin = mix(thin, BLOOD * .55, step(.12, -.15, fa) * ar)
        vein = bell(noise(v, 11, 21, 2) / .085)
        thin = mix(thin, LIVID * .45, vein * .65)
        return mix(c, thin, ar) * (1 + .22 * noise(v, 30, 4, 2))[:, None]
    v, t, n = skin_object("Sac", F, colour, lambda v, n, c: .15 + .6 * around(v), lambda v, n, c: .6 * (1 - around(v)), 0, shape,
                          push=lambda v, n, c: step(.05, .5, face(v)) * around(v), fine=.008)
    flow = lambda p, n: np.stack([p[:, 0] * .4, 0 * p[:, 0] - .30, 1 + 0 * p[:, 0]], -1)
    dark = lambda p: mix(mix(np.broadcast_to(SHELL * .8, p.shape), RUST, step(-.2, .8, noise(p, 6, 14))), TAN, step(.55, 1.0, np.cos(p[:, 2] * 38 + 2 * np.abs(p[:, 0]) * 9)) * .8)
    col = lambda p: dark(p) * rng.uniform(.55, 1.35, (len(p), 1))
    size = lambda p: .036 - .012 * around(p)
    dens = lambda p: np.clip(1.0 - 1.08 * around(p), .012, 1) + .9 * bell((around(p) - .25) / .2)
    coat("Sac", v, t, 6600, dens, flow, size, .40, col, .55, .15, 2.9)


def neck():
    """From the carapace (origin) to the head at z = -0.13."""
    F = Field((-.12, -.12, -.20), (.12, .12, .10), .0036)
    F.chain([(0, -.005, .06), (0, -.002, -.02), (0, .000, -.09), (0, .004, -.17)], [.074, .054, .045, .048], .03)
    for s in (1, -1):
        for a, r in ((.5, .0085), (1.25, .0070), (2.25, .0095)):                               # cords under the skin
            d = v3(s * math.sin(a), math.cos(a), 0)
            F.chain([v3(0, 0, .05) + d * .070, v3(0, 0, -.03) + d * .054, v3(0, 0, -.10) + d * .047, v3(0, 0, -.16) + d * .052], [r, r * .8, r * .7, r], .010)
    for i in range(5):
        z = .03 - .035 * i
        F.ball((0, .056 - .0018 * i + .02 * max(0, z), z), (.0085, .0105, .0105), .010)
    dark = lambda v: step(-.075, .02, v[:, 2] + .012 * noise(v, 16, 3))

    def colour(v, n, cav):
        c = mix(np.broadcast_to(SKIN * .72, v.shape), LIVID, .25 + .4 * noise(v, 20, 5, 2))
        c = mix(c, LIVID * .4, bell(noise(v, 17, 6, 2) / .10) * .7)
        return mix(c, SHELL * 1.3, dark(v)) * (.4 + .6 * cav)[:, None]
    v, t, n = skin_object("Neck", F, colour, .4, lambda v, n, c: .9 * dark(v), 0, lambda v, n: .0012 * np.sin(v[:, 2] * 420 + 2 * noise(v, 18, 9)) + .0005 * noise(v, 90, 2, 2))
    col = lambda p: SHELL * rng.uniform(.5, 1.6, (len(p), 1))
    coat("Neck", v, t, 1000, lambda p: .10 + dark(p), lambda p, n: np.broadcast_to(v3(0, 0, -1), p.shape), .030, .60, col, .6, .2, 1.9)


def fang():
    """One chelicera hanging from its joint: a hairy base, a black hook that folds with it. Symmetrical, so it serves both sides."""
    q = np.array([(0, .012, .004), (0, -.006, 0), (0, -.026, -.006), (0, -.046, -.007), (0, -.060, -.004), (0, -.066, .001)])
    v, t, n, (u, a) = tube(q, [.0065, .0115, .0135, .0130, .0095, .003], 20, .92, (1, 0, 0), lambda u, a: 1 + .05 * np.sin(a * 4 + u * 17))
    c = mix(np.broadcast_to(SHELL * .9, v.shape), BLOOD * .9, step(.55, 1.0, u)) * (1 + .3 * noise(v, 120, 2))[:, None]
    add("Fang", "Skin", v, t, n, np.clip(c, .001, 1), (.9, .9))
    ts = np.linspace(0, 1, 16)
    hook = np.stack([0 * ts, -.054 - .046 * np.sin(ts * 1.75) , -.010 - .014 * np.sin(ts * 3.0) + .020 * ts ** 2], -1)
    fv, ft, fn, (fu, _) = tube(hook, .0062 * (1 - ts) ** .62 + .0002, 14, .8, (1, 0, 0))
    add("Fang", "Skin", fv, ft, fn, mix(np.broadcast_to(BLACK * 1.4, fv.shape), RUST * 1.2, step(.5, 1, fu) * .7), (1, 1))
    for i in range(6):                                    # the row of teeth the hook closes against
        for s in (-1, 1):
            b = v3(s * .0045, -.050 - .0022 * i, .004 - .0002 * i)
            sv, st, sn, _ = tube([b, b + v3(s * .001, -.004, .006)], [.0013, .0001], 5)
            add("Fang", "Skin", sv, st, sn, BONE * .5, (.8, .5))
    ok = lambda p: step(-.060, -.045, p[:, 1])
    col = lambda p: mix(np.broadcast_to(SHELL * .7, p.shape), RUST * 1.3, rng.random(len(p)) * .7)
    coat("Fang", v, t, 200, ok, lambda p, n: np.broadcast_to(v3(0, -1, -.1), p.shape), .012, .45, col, .8, .25, 1.8)


def arms():
    """A starved human arm in place of each palp: Arm from the shoulder (origin) to the elbow at z = -0.17, Hand from the elbow on."""
    F = Field((-.05, -.05, -.21), (.05, .05, .04), .0030)
    F.chain([(0, 0, .02), (0, .002, -.05), (0, .004, -.11), (0, 0, -.17)], [.020, .0155, .0125, .0145], .012)
    F.ball((0, -.004, -.172), (.0150, .0165, .0150), .008)
    F.chain([(.007, .010, .0), (.006, .013, -.08), (.004, .010, -.16)], [.004, .0032, .003], .006)

    def flesh(v, n, cav):
        c = mix(np.broadcast_to(SKIN * .85, v.shape), LIVID, .30 + .45 * noise(v, 22, 5, 2))
        c = mix(c, LIVID * .45, bell(noise(v, 24, 6, 2) / .09) * .6)
        return c * (.35 + .65 * cav)[:, None]
    v, t, n = skin_object("Arm", F, flesh, .25, .1, 0, lambda v, n: .0006 * noise(v, 90, 3, 2))
    col = lambda p: SHELL * rng.uniform(.5, 1.5, (len(p), 1))
    stubble("Arm", v, t, 420, lambda p: .3 + step(-.12, .01, p[:, 2]), lambda p, n: np.broadcast_to(v3(0, 0, -1), p.shape), .028, .45, col)
    for s, name in ((1, "HandL"), (-1, "HandR")):         # s: the side the thumb is not on
        F = Field((-.075, -.095, -.275), (.075, .040, .025), .0019)
        F.chain([(0, 0, .004), (0, .001, -.035), (0, .001, -.085), (0, 0, -.108)], [.0145, .0125, .0088, .0095], .010)
        F.chain([(s * .005, .006, -.02), (s * .006, .005, -.105)], [.0035, .003], .005)
        wrist = v3(0, 0, -.108)
        nails = []
        for k, (x, L) in enumerate(((-.013, .100), (-.0045, .114), (.0045, .108), (.0125, .090))):
            x *= -s
            knuckle = wrist + v3(x * 1.25, .003 - abs(x) * .15, -.045)
            F.cone(wrist + v3(x * .5, 0, -.004), knuckle, .0068, .0062, .006)
            F.cone(wrist + v3(x * .5, .006, -.004), knuckle + v3(0, .005, 0), .0016, .0017, .003)     # tendon
            bend, p, d = .28 + .09 * k, knuckle, unit(v3(x * 5, .22, -1))
            pts = [knuckle]
            for q in (.46, .32, .26):
                d = unit(d @ turn("x", -bend).T); bend += .20
                p = p + d * L * q; pts.append(p)
            F.chain(pts, [.0060, .0050, .0044, .0032], .003)
            for j in (0, 1, 2):
                F.ball(pts[j] + v3(0, .0008, 0), .0064 - .0006 * j, .003)
            nails.append((pts[-1], d))
        th = [wrist + v3(-s * .006, -.002, -.006), wrist + v3(-s * .023, -.008, -.026), wrist + v3(-s * .031, -.018, -.054), wrist + v3(-s * .030, -.032, -.076)]
        F.chain(th, [.0072, .0066, .0056, .0036], .005); F.ball(th[2], .0062, .003)
        nails.append((th[-1], unit(th[-1] - th[-2])))
        tips = np.array([q[0] for q in nails])

        def hand(v, n, cav):
            c = flesh(v, n, cav)
            near = np.min(np.linalg.norm(v[:, None] - tips[None], axis=2), 1)
            return mix(c, BLACK * 2 + LIVID * .15, step(.040, .004, near) * .92)                      # fingers died off black
        v, t, n = skin_object(name, F, hand, .3, .1, 0, lambda v, n: .0004 * noise(v, 130, 3, 2) + .0004 * np.sin(v[:, 2] * 900) * step(-.14, -.15, v[:, 2]), fine=.002)
        for p, d in nails:                                                                  # long split nails
            b = unit(np.cross(d, [1.0, 0, 0])); b = b if b[1] > 0 else -b
            q = np.array([p - d * .008 + b * .0022, p + d * .002 + b * .0022, p + d * .012 + b * .0002, p + d * .021 - b * .0045])
            sv, st, sn, _ = tube(q, [.0026, .0032, .0024, .0002], 8, .45, (1, 0, 0))
            add(name, "Skin", sv, st, sn, BONE * .30, (.7, .8))
        stubble(name, v, t, 240, lambda p: step(-.11, -.03, p[:, 2]) + .12 * (p[:, 1] > 0), lambda p, n: np.broadcast_to(v3(0, 0, -1), p.shape), .020, .42, col)


# ==================================================================== heads
def head(kind):
    hinge, pitch, yaw, shift = JAW[kind]
    hinge, shift = np.array(hinge), np.array(shift, float)

    def J(p, side=None):
        """A point of the lower jaw, moved from the shut to the open mouth."""
        p = np.array(p, float); one = p.ndim == 1; p = np.atleast_2d(p)
        s = np.sign(p[:, 0]) if side is None else np.full(len(p), float(side))
        q = p.copy(); q[:, 1:] -= hinge[1:]
        q = q @ turn("x", -pitch).T                      # -Z goes down
        q[:, 0] -= s * hinge[0]
        c, sn = math.cos(yaw), math.sin(yaw) * s
        x, z = q[:, 0].copy(), q[:, 2].copy()
        q[:, 0], q[:, 2] = x * c - z * sn, z * c + x * sn          # each half swings outwards
        q[:, 0] += s * hinge[0]; q[:, 1:] += hinge[1:]
        q = q + shift
        return q[0] if one else q

    def shut(p):
        """The other way round: where a point of the open jaw lies when the mouth is shut."""
        s = np.sign(p[:, 0]); q = p - shift; q[:, 0] -= s * hinge[0]; q[:, 1:] -= hinge[1:]
        c, sn = math.cos(yaw), math.sin(yaw) * s
        x, z = q[:, 0].copy(), q[:, 2].copy()
        q[:, 0], q[:, 2] = x * c + z * sn, z * c - x * sn
        q = q @ turn("x", pitch).T
        q[:, 0] += s * hinge[0]; q[:, 1:] += hinge[1:]
        return q

    def share(p):
        """How much of the jaw's turn a point takes."""
        a = np.degrees(np.arctan2(-(p[..., 1] - hinge[1]), -(p[..., 2] - hinge[2])))
        a = np.where(a < -90, a + 360, a)
        lo, hi = ((15, 50), (17, 40), (17, 42))[kind]
        return step(lo, hi, a) * step(165, 118, a)

    F = Field((-.125, -.245, -.185), (.125, .175, .140), .0018)
    narrow = (1.0, .96, .90)[kind]; tall = (0, .004, .010)[kind]
    X = lambda x, y, z: (x * narrow, y, z)
    # ---- skull
    F.ball((0, .058 + tall, .014), (.075 * narrow, .083, .096), .02)
    F.ball((0, .066 + tall, -.040), (.058 * narrow, .050, .050), .025)
    F.ball((0, .000, -.034), (.052 * narrow, .058, .052), .025)
    F.ball((0, -.030, .040), (.052, .050, .056), .03)                                  # base, where the neck goes in
    for s in (1, -1):
        F.ball(X(s * .092, .036, -.050), (.022, .036, .034), .014, True)               # temples fall in
        F.cone(X(s * .010, .046, -.090), X(s * .054, .050, -.068), .0095, .0075, .014)       # brow
        F.chain([X(s * .036, -.006, -.082), X(s * .060, -.004, -.060), X(s * .073, .004, -.012)], [.0115, .0100, .0060], .012)
        F.ball(X(s * .064, -.040, -.040), (.012, .026, .030), .014, True)               # hollow cheeks
    F.ball((0, -.026, -.066), (.036, .021, .036), .016)                                 # upper jaw
    # ---- eyes
    E = [X(s * .0335, .0235, -.0775) for s in (1, -1)]
    ER = (.0158, .0158, .0185)[kind]
    extra = []                                                                         # more eyes: centre, radius
    if kind == 1:
        for c in E:
            F.ball(v3(*c) + v3(0, .001, -.018), (.0245, .0215, .024), .010, True)
            for _ in range(60):
                p = v3(*c) + v3(rng.uniform(-.017, .017), rng.uniform(-.014, .015), 0)
                r = rng.uniform(.0038, .0092) if len(extra) % 9 else .0105
                p[2] = c[2] - .004 + .30 * np.hypot(p[0] - c[0], p[1] - c[1]) - r * .4
                if all(np.linalg.norm(p - q) > (r + w) * .86 for q, w in extra):
                    extra.append((p, r))
        lone = [(.012, .062, .0062), (-.013, .064, .0055), (.004, .081, .0042), (.030, .074, .0036), (-.028, .080, .0044)]
    else:
        for c in E:
            c = v3(*c)
            F.ball(c + v3(0, .002, -.022), (.0225, .0165, .020), .012, True)
            F.ball(c, ER + .0030, .005)                                                # lids over the ball
        lone = [(.017, .066, .0068), (-.017, .066, .0068), (.036, .072, .0052), (-.036, .072, .0052), (.010, .086, .0040), (-.010, .086, .0040)] if kind == 0 else \
               [(.026, .070, .0075), (.041, .081, .0050), (.013, .082, .0045), (.033, .094, .0060), (.050, .064, .0036), (-.055, -.012, .0050), (-.046, -.022, .0034)]
    for x, y, r in lone:                                                               # each breaks through the skin with a rim round it
        y += tall
        p = v3(x * narrow, y, -.14)
        for _ in range(40):                                                            # slide to the skin
            p[2] += max(F.at(p[None])[0], 0) * .9 + .00002
        n = F.normal(p[None])[0]
        c = p - n * r * .25
        F.ball(c, r * 1.42, .006)
        F.ball(c + n * r * 1.15, r * 1.02, .0015, True)
        extra.append((c + n * r * .18, r))
    if kind != 1:                                                                      # the slit between the lids
        for i, c in enumerate(E):
            c = v3(*c); s = 1 if c[0] > 0 else -1
            wide, up, low = ((.0142, .0088, .0078), None, (.0172, .0142, .0138))[kind]
            sl, (x, y, z) = F.region(c - .022, c + .022, 0)
            u = (x - c[0]) * s; w = y - c[1] - .10 * u
            d = np.sqrt((u / wide) ** 2 + np.where(w > 0, w / up, w / low) ** 2) - 1
            F.put(sl, np.maximum(d * low, z - c[2] + .001), .0016, True)
            F.cone(c + v3(-s * .017, -.004, -.004), c + v3(-s * .012, -.001, -.012), .0028, .0020, .003, True)      # inner corner
            for q, r, dy in ((.0215, .0024, -.014), (.0215, .0022, -.0195)):                                 # bags
                pts = [c + v3(s * a, dy - .006 * math.cos(a / .016 * 1.3), -.012 + abs(a) * .35) for a in np.linspace(-.014, .017, 6)]
                F.chain(pts, [r * .4, r, r, r, r, r * .4], .005)
    # ---- nose
    if kind == 1:                                                                      # rotted away to the bone
        F.cone((0, .034, -.090), (0, .022, -.100), .0070, .0055, .008)
        for s in (1, -1):
            F.cone((s * .0045, .012, -.112), (s * .0075, -.006, -.100), .0050, .0068, .004, True)
        F.cone((0, .012, -.092), (0, -.008, -.098), .0016, .0014, .002)
        F.cone((0, -.014, -.120), (0, -.060, -.095), .0030, .0080, .006, True)              # the lip is cleft
    else:
        tip = (v3(0, -.007, -.120), None, v3(0, -.014, -.131))[kind]
        F.chain([(0, .036, -.092), (0, .014, -.108 if kind == 0 else -.117), tip], [.0062, .0062, .0072], .010)
        for s in (1, -1):
            F.ball(tip + v3(s * .0088, -.002, .011), (.0058, .0056, .0095), .006)
            F.ball(tip + v3(s * .0052, -.0078, .005), (.0030, .0040, .0055), .003, True)
    for s in (1, -1):                                                                  # ears, dried up
        e, R = X(s * .0745, .004, .012), turn("y", s * .45) @ turn("x", -.2)
        F.ball(e, (.0065, .028, .0165), .006, R=R)
        F.ball(v3(*e) + v3(s * .0065, .002, -.003), (.0050, .0190, .0100), .004, True, R)
        F.ball(v3(*e) + v3(s * .002, -.012, -.009), (.0040, .0070, .0050), .004)
    # ---- mouth. smile: how much its corners run up the cheeks
    smile = (.004, .000, .034)[kind]
    gum = lambda a, r=.032, d=.040, y=-.043: v3(math.sin(a) * r * narrow, y + smile * math.sin(a) ** 2 * (abs(a) > 0), -.063 - d * math.cos(a) * (1.0 if kind < 2 else .98))
    low = lambda a, r=.030, d=.040, y=-.074: v3(math.sin(a) * r * narrow, y + smile * .9 * math.sin(a) ** 2, -.056 - d * math.cos(a))
    span = (1.45, 1.40, 1.62)[kind]
    arc = np.linspace(-span, span, 15)
    F.ball((0, -.064, -.050), (.040 * narrow, .030, .036), .010, True)                        # cavity
    F.chain([(0, -.060, -.045), (0, -.056, -.005), (0, -.045, .035)], [.026, .020, .012], .012, True)
    lipup = [gum(a, .039, .044, -.0325) for a in arc]
    if kind != 1:
        F.chain(lipup, [.0048] * 15, .006)
    F.chain([gum(a) + v3(0, .004, .003) for a in arc], [.0062] * 15, .006)
    jaws = [(0, 1)] if kind != 1 else [(1, 1), (-1, 1)]
    for s in (1, -1):
        F.chain([J(X(s * .060, -.016, .010)), J(X(s * .055, -.062, .002)), J(X(s * .034, -.088, -.050)), J(X(s * (.013 if kind != 1 else .012), -.100, -.082))],
                [.0100, .0105, .0095, .0100], .012)
        a_ = [a for a in arc if a * s >= -.01] if kind == 1 else arc
        F.chain([J(low(a), s if kind == 1 else None) + (0, -.004, .002) for a in a_], [.0068] * len(a_), .007)
        F.chain([J(low(a, .035, .045, -.082), s if kind == 1 else None) for a in a_], [.0055] * len(a_), .008)
        # what is left of the cheek: a sheet at the back, torn into strings towards the front
        for x, z, x2, z2, r in ((.066, -.012, .056, -.004, .0085), (.064, -.028, .053, -.016, .0070), (.061, -.040, .047, -.028, .0050)):
            a, b = v3(*X(s * x, -.012, z)), J(X(s * x2, -.070, z2))
            F.cone(a, b, r, r, .012)
        for k in range((7, 5, 4)[kind]):
            z = -.046 - .0052 * k + rng.uniform(-.001, .001)
            a, b = v3(*X(s * (.056 - .0022 * k), -.020 + smile * .5, z)), J(X(s * (.043 - .0026 * k), -.076, z + .010))
            m = (a + b) / 2 + v3(s * rng.uniform(-.003, .004), 0, rng.uniform(.0, .006))
            r = rng.uniform(.0011, .0024)
            F.chain([a, a * .7 + m * .3, m, b * .7 + m * .3, b], [r * 2.6, r * 1.2, r * .75, r * 1.2, r * 2.6], .005)
    if kind == 0:
        F.ball(J((0, -.103, -.084)), (.016, .011, .010), .010)
    if kind == 2:                                                                      # a long pointed chin
        F.chain([J((0, -.100, -.084)), J((0, -.126, -.098))], [.0145, .0075], .014)
    if kind == 1:                                                                      # a round sucking throat behind the halves
        F.ball((0, -.062, -.030), (.036, .036, .030), .012)
        F.chain([(0, -.066, -.075), (0, -.064, -.035), (0, -.055, .010)], [.027, .0205, .014], .006, True)
    else:
        F.ball(J((0, -.092, -.046)), (.032 * narrow, .008, .036), .010)                      # floor of the mouth
    base = F.d.copy()

    # ---- veins: they branch down from the crown and over the temples
    veins = []
    for i in range((9, 22, 15)[kind]):
        a = rng.uniform(-2.2, 2.2)
        p = v3(math.sin(a) * .07, rng.uniform(.05, .14), -math.cos(a) * .09 + .01)
        d = unit(v3(rng.normal(0, .5), -1, rng.normal(0, .5)))
        for _ in range(rng.integers(18, 44)):
            n = F.normal(p[None])[0]
            p = p - n * F.at(p[None])[0]
            veins.append(p.copy())
            d = unit(d + rng.normal(0, .34, 3)); d = unit(d - n * (d @ n)); p = p + d * .0032
    veins = np.array(veins)

    def vein(p):
        out = np.full(len(p), 1.0)
        for a in range(0, len(p), 4000):
            q = p[a:a + 4000]
            out[a:a + 4000] = np.sqrt(((q[:, None] - veins[None]) ** 2).sum(-1).min(1))
        return out
    memo = {}

    def zones(p):
        if "v" in memo and len(memo["v"][0]) == len(p):
            return memo["v"]
        x, y, z = p.T
        s = np.abs(x) / narrow
        w = share(p)
        front = step(.02, -.05, z)
        eyes = np.min([np.linalg.norm((p - v3(*c)) * (1, 1.15, 1), axis=1) for c in E], 0)
        ring = np.min([np.linalg.norm(p - c, axis=1) / r for c, r in extra], 0)
        curve = smile * np.clip(s / .032, 0, 1.3) ** 2
        roof = step(.98, .86, np.hypot(s / .032, (z + .063) / .040)) * step(-.034, -.040, y - curve) * step(-.080, -.070, y)
        q = shut(p)
        floor = step(.98, .84, np.hypot(q[:, 0] / narrow / .030, (q[:, 2] + .056) / .040)) * step(-.090, -.084, q[:, 1]) * step(.35, .75, w)
        gullet = step(.050, .036, np.linalg.norm((p - (0, -.060, -.018)) * (1, 1, .62), axis=1)) * step(-.034, -.042, y)
        inside = np.maximum(np.maximum(roof, floor), gullet) * step(.052, .044, s)
        gums = np.min([np.linalg.norm(p - (gum(a) + v3(0, .003, .002)), axis=1) for a in arc] +
                      [np.linalg.norm(p - (J(low(a), sd) + v3(0, -.003, .002)), axis=1) for a in arc for sd in ((1,) if a >= 0 else (-1,))], 0)
        memo["v"] = (x, y, z, s, w, front, eyes, ring, inside, gums, vein(p))
        return memo["v"]

    def crease(p):
        """A net of fine folds, as on skin that has dried on the bone."""
        q = p + .004 * np.stack([noise(p, 14, 51), noise(p, 14, 52), noise(p, 14, 53)], -1)
        return np.maximum(bell(noise(q * (1, 2.2, 1), 17, 31, 2) / .13), .8 * bell(noise(q * (1.8, 1, 1.8), 24, 33, 2) / .12))

    def shape(p, n):
        x, y, z, s, w, front, eyes, ring, inside, gums, ve = zones(p)
        d = .0011 * bell(ve / .0019)
        old = (.8, .35, 1.5)[kind]
        brow = step(-.045, -.085, z) * step(.052, .064, y) * step(.115, .090, y) * np.clip(.6 + .7 * noise(p, 16, 61), 0, 1.3)
        d -= old * .0011 * brow * bell(np.sin((y + .15 * s * s * 10 + .0042 * noise(p, 13, 4)) * 400) * 1.6)          # furrows
        d -= old * .0016 * front * bell(np.sin((x * 330 + 2.5 * noise(p, 18, 6))) * 1.3) * step(.012, .004, np.abs(y - (-.030 + smile * (s / .035) ** 2))) * step(.045, .035, s)       # lip creases
        fan = np.arctan2(y - .022, s - .050)
        d -= old * .0010 * step(.012, .020, eyes) * step(.040, .026, eyes) * step(.045, .055, s) * bell(np.sin(fan * 9) * 1.5)                # crow's feet
        fold = np.abs(s - (.020 + .55 * np.clip(.000 - y, 0, .05)))
        d -= .0024 * front * bell(fold / .0030) * step(.012, -.004, y) * step(-.048, -.034, y) * (kind != 1)              # from the nose to the mouth
        d -= .0008 * w * bell(np.sin((y * .7 + z * .5 + .0018 * noise(p, 25, 9)) * 700) * 1.4) * (1 - inside)          # skin of the jaw drawn into strings
        d += .0004 * noise(p, 55, 11, 3) + .0004 * noise(p, 160, 13)
        d -= (.0011, .0008, .0013)[kind] * crease(p) * (1 - inside)
        wart = np.clip(noise(p, 38, 15) - 1.05, 0, 1) * (kind == 2)
        return d + .006 * wart

    def colour(p, n, cav):
        x, y, z, s, w, front, eyes, ring, inside, gums, ve = zones(p)
        n1, n2, n3 = noise(p, 9, 2, 3), noise(p, 28, 3, 2), noise(p, 90, 4)
        tone = (SKIN * 1.06, PALE * .92, SKIN * v3(.92, .90, .74))[kind]
        c = mix(np.broadcast_to(tone, p.shape), LIVID * 1.5, .16 + .30 * n1 + .10 * n2)
        c = mix(c, PALE, .30 * step(.0, .9, -n1) * step(.0, .5, n[:, 1] - .2 * n[:, 2]))
        c = mix(c, LIVID * .8, .68 * bell(ve / .0024))
        c = mix(c, LIVID * .42, .92 * step(.031, .0150, eyes) * front)                                          # rings round the eyes
        c = mix(c, BLOOD * .8, step(.0205, .0165, eyes) * front * (kind != 1) * .8)                               # raw rims
        run = bell((s - .034 - .003 * np.sin(y * 160 + 2 * np.sign(x))) / .0042) * step(.012, .0, y) * step(-.075, -.02, y) * front
        c = mix(c, BLACK * 3, run * (.80, .9, .45)[kind])                                                      # what has run from them
        c = mix(c, LIVID * .4, step(1.9, 1.15, ring) * .95)
        smear = step(.034, .008, gums + .008 * n2)
        c = mix(c, BLOOD * .75, smear * .62)                                                                  # dried round the mouth
        c = mix(c, LIVID * .55, step(.0155, .0110, gums) * .8)
        c = mix(c, BLOOD * 1.7 + .012, step(.0098, .0068, gums) * .9)
        c = mix(c, BLOOD * .75, inside)
        c = mix(c, BLACK * .6, inside * step(-.060, -.030, z))
        torn = step(.15, .5, w) * step(.95, .6, w) * step(-.030, -.042, z)
        c = mix(c, BLOOD * 1.4, torn * .75)
        c = mix(c, LIVID * .5, step(.01, .06, z) * .45)                                                       # darker to the back, where it is no longer human
        c = mix(c, SHELL, step(.035, .09, z + .012 * n2) * .8)
        c = mix(c, LIVID * .55, crease(p) * .34 * (1 - inside))
        c = mix(c, v3(.055, .050, .028), .55 * step(.35, 1.1, noise(p, 13, 44, 2)))                                  # rot
        return c * (.16 + .84 * cav ** 1.5)[:, None] * (1 + .12 * n3)[:, None]

    def wet(p, n, cav):
        x, y, z, s, w, front, eyes, ring, inside, gums, ve = zones(p)
        return np.clip(.18 + .8 * step(.018, .009, gums) + inside + .7 * step(.021, .0165, eyes) + .6 * step(1.7, 1.1, ring) + .2 * w, 0, 1)
    v, t, n = skin_object("Head", F, colour, wet, lambda p, n, c: step(.04, .09, p[:, 2]) * .8, 0, shape, jaw=lambda p, n, c: share(p), fine=.0022)
    F.d = base

    # ---- eyes
    if kind != 1:
        for c in E:
            eye("Head", c, ER, 1 if kind == 0 else 2)
    for c, r in extra:
        eye("Head", c, r, 0)

    # ---- teeth
    def tooth(root, d, out, L, w_, sharp, tint, sh):
        """root in the gum, d the way it grows, out the way its front looks."""
        ts = np.array([-.25, 0, .25, .55, .82, 1.0])
        q = root + d * (ts * L)[:, None] + out * (.0014 * np.sin(np.clip(ts, 0, 1) * 2.4) - .0018 * sharp * np.clip(ts, 0, 1) ** 2)[:, None]
        prof = np.array([.62, .80, .98, .95 - .42 * sharp, .80 - .55 * sharp, .42 - .40 * sharp])
        side = unit(np.cross(d, out))
        tv, tt, tn, (u, a) = tube(q, prof * w_ / 2, 9, .72, side, lambda u, a: 1 + .05 * np.sin(a * 5 + u * 4))
        c = mix(mix(np.broadcast_to(RUST * .5, tv.shape), BONE * tint, step(.05, .45, u)), PALE * tint, step(.6, 1, u) * .35)
        c = mix(c, BLACK * 4, step(.45, 1.1, noise(tv, 120, 17)) * .7)
        add("Head", "Skin", tv, tt, tn, np.clip(c, .002, 1), (.75, .15), (np.broadcast_to(sh, len(tv)), 0))
    count = (13, 13, 25)[kind]
    for i, a in enumerate(np.linspace(-span * .97, span * .97, count)):
        for upper in (True, False):
            if kind != 2 and rng.random() < .10:
                continue
            f = low if not upper else gum
            sd = (1 if a >= 0 else -1) if kind == 1 else None
            r = f(a); o = unit(v3(math.sin(a), 0, -math.cos(a) * .9))
            m = abs(a) / span
            if kind == 0:
                sharp = 1.0 if .28 < m < .42 else rng.uniform(.0, .45); L = rng.uniform(.0125, .0165) * (1.35 if sharp == 1 else 1) * (1 - .25 * m); w_ = .0074 - .0008 * m
            elif kind == 1:
                sharp = rng.uniform(.75, 1); L = rng.uniform(.013, .021); w_ = .0056
            else:
                sharp = 1.0; L = rng.uniform(.017, .026) * (1 - .35 * m); w_ = .0041
            d = unit(v3(rng.normal(0, .10), -1 if upper else 1, rng.normal(0, .08)) + o * rng.uniform(-.05, .18))
            tint = rng.uniform(.55, 1.1)
            if upper:
                tooth(r + o * .0012, d, o, L, w_, sharp, tint, share(r[None])[0])
            else:
                if kind == 1:                             # the halves are lined with teeth that point at each other
                    d = unit(d * .55 + v3(-sd * 1.0, 0, 0))
                p0, p1, p2 = J(r + o * .0012, sd), J(r + o * .0012 + d * .01, sd), J(r + o * .0112, sd)
                tooth(p0, unit(p1 - p0), unit(p2 - p0), L * .92, w_ * .92, sharp, tint, 1.0)
    if kind == 1:                                         # rings of teeth down the throat
        for ring_, (zc, yc, r, m) in enumerate(((-.060, -.066, .0265, 17), (-.044, -.065, .0225, 14), (-.026, -.063, .0180, 11))):
            for a in np.arange(m) * 2 * math.pi / m + ring_ * .2:
                o = v3(math.cos(a), math.sin(a), 0)
                tooth(v3(0, yc, zc) + o * r, unit(-o + v3(0, 0, .55)), v3(0, 0, -1), rng.uniform(.010, .014), .0044, 1.0, rng.uniform(.5, 1), 0.0)

    # ---- threads of spit between the jaws
    for _ in range((9, 8, 14)[kind]):
        a = rng.uniform(-1.2, 1.2); sd = (1 if a >= 0 else -1)
        p, q = gum(a) - (0, .012, .002), J(low(a + rng.normal(0, .1)) + v3(0, .010, 0), sd if kind == 1 else None)
        ts = np.linspace(0, 1, 9)
        pts = p + (q - p) * ts[:, None] + v3(0, 0, .004) * np.sin(ts * math.pi)[:, None]
        r = .00035 + .0011 * np.abs(ts * 2 - 1) ** 6 + .0005 * bell((ts - rng.uniform(.3, .7)) / .06)
        sv, st, sn, (u, _) = tube(pts, r, 5)
        w0 = share(p[None])[0]
        add("Head", "Skin", sv, st, sn, PALE * .5, (1, .3), (w0 + (1 - w0) * u, 0))

    # ---- hair
    G = Field(F.lo, F.lo + (F.n - 1) * F.h, F.h * 2); G.d = F.d[::2, ::2, ::2].copy(); G.n = np.array(G.d.shape)
    clear = lambda p: step(.020, .030, np.min([np.linalg.norm(p - v3(*c), axis=1) for c in E] + [np.linalg.norm(p - c, axis=1) + .020 - r * 1.3 for c, r in extra], 0))
    # black bristles where the head stops being human, some on the cheeks and the chin
    back = lambda p: step(.015, .085, p[:, 2]) * (kind != 0 or 1)
    face = lambda p: (.030 + .10 * step(.03, .07, np.abs(p[:, 0])) * step(.02, -.06, p[:, 1])) * clear(p) * step(.004, .010, np.min([np.linalg.norm(p - gum(a), axis=1) for a in arc], 0) - .008)
    flow = lambda p, n: np.stack([p[:, 0] * 2, -.35 + 0 * p[:, 0], .8 + 0 * p[:, 0]], -1)
    dark = lambda p: SHELL * rng.uniform(.35, 1.3, (len(p), 1))
    coat("Head", v, t, 800, lambda p: np.clip(back(p) - .25, 0, 1), flow, lambda p: .012 + .012 * back(p), .5, dark, .5, .25, 2.6)
    stubble("Head", v, t, (150, 230, 420)[kind], lambda p: face(p) * (share(p) < .1) * step(.05, .0, p[:, 2]), flow, lambda p: .016 + .012 * rng.random(len(p)), .5, dark)

    def locks(count, length, width, tint, pale, dens, column, far, steps=12, cling=.0025):
        for obj, k, wide in (("HeadHair", 1.0, 1.0), ("HeadHairFar", far, 2.0)):
            m = int(count * k)
            p, nn = scatter(v, t, m, dens)
            L = rng.uniform(*length, m)
            seg = L / (steps - 1)
            d = unit(np.stack([p[:, 0] * 9 + rng.normal(0, .25, m), .10 + 0 * L, .20 + rng.normal(0, .25, m)], -1))
            path, hang, free = [p - nn * .001], [np.zeros(m)], np.zeros(m)
            sway = rng.normal(0, .16, (m, 3)) * (1, 0, 1)
            for i in range(1, steps):
                nn = G.normal(p, .006); gap = G.at(p)
                near = step(.030, .004, gap)[:, None]
                d = unit(d * .55 + v3(0, -1, 0) * (.62 - .20 * near) + sway * .35)
                d = unit(d - nn * np.minimum((d * nn).sum(1, keepdims=True), 0) * near)       # it runs over the skull, not through it
                q = p + d * seg[:, None]
                q = q + G.normal(q, .006) * np.clip(cling + .004 * rng.random(m) - G.at(q), 0, .02)[:, None]
                free = free + np.linalg.norm(q - p, axis=1) * step(.004, .020, G.at(q)) * step(.03, -.03, q[:, 1])
                p = q; path.append(p); hang.append(free)
            path = np.stack(path, 1)
            ribbons(obj, path, unit(path[:, 3] - v3(0, .04, .01)), width * wide * rng.uniform(.6, 1.4, m), tint * rng.uniform(.5, 1.5, (m, 1)), pick(column, m), pale, np.stack(hang, 1))
    if kind == 0:
        parting = lambda p: step(.055, .085, p[:, 1] + .35 * p[:, 2] + .25 * np.abs(p[:, 0])) * step(-.110, -.03, p[:, 2] - .5 * np.abs(p[:, 0]))
        locks(430, (.16, .34), .011, SHELL * .55, .15, parting, [7, 7, 7, 4, 5], .25)
        locks(26, (.20, .32), .008, SHELL * .45, .15, lambda p: step(.095, .110, p[:, 1]) * step(-.02, -.05, p[:, 2]) * step(.055, .02, np.abs(p[:, 0])), [7, 4], .4)       # wet strands over the face
    elif kind == 2:
        locks(120, (.10, .26), .010, PALE * .42, .5, lambda p: step(.05, .10, p[:, 1]) * step(-.055, .0, p[:, 2]), [4, 5, 5], .3)
    else:
        locks(34, (.05, .14), .009, SHELL, .5, lambda p: step(.07, .11, p[:, 1]) * step(-.03, .03, p[:, 2]), [4, 5], .4)


# ==================================================================== textures
def save(name, rgba):
    h, w = rgba.shape[:2]
    im = bpy.data.images.new(name, w, h, alpha=True)
    im.colorspace_settings.name = "Non-Color"
    im.pixels.foreach_set(np.clip(rgba[::-1], 0, 1).astype(np.float32).ravel())      # first row on top, where v = 0
    im.filepath_raw = os.path.join(OUT, name); im.file_format = "PNG"; im.save()


def hairs():
    """Rows run from the root (the top of the file) to the tip."""
    W, H = 128, 512
    out = np.zeros((H, W * COLUMNS, 4), np.float32)
    v = (np.arange(H) + .5) / H
    rows = np.arange(H)[:, None]
    for k in range(COLUMNS):
        r = np.random.default_rng(90 + k)
        n, half0, spread = ((11, 1.6, .44), (9, 1.7, .45), (10, 1.8, .44), (12, 1.5, .45), (5, 1.9, .36), (5, 2.4, .30), (1, 6.5, 0), (70, 1.7, .36))[k]
        alpha, tone = np.zeros((H, W), np.float32), np.full((H, W), .55, np.float32)
        for i in range(n):
            c0 = .5 + r.uniform(-1, 1) * spread * (.8 if k < 6 else 1)
            lean = (c0 - .5) * r.uniform(-.1, .5) + r.normal(0, .05) if k < 6 else (.5 - c0) * r.uniform(.3, .95)
            bend = r.normal(0, .05) if k != 6 else .06
            reach = r.uniform(.55, .99) if n > 1 else .99
            x = c0 + lean * v ** 1.3 + bend * np.sin(v * 3.0) + (.012 * np.sin(v * 17 + i) if k == 7 else 0)
            half = half0 / W * np.clip(1 - (v / reach) ** (1.8 if k != 6 else 1.2), 0, 1) ** .7
            if k == 6:                                    # small barbs
                half = half * (1 + .55 * (np.sin(v * 160) > .55))
            cols = np.clip(np.round(x * W).astype(int)[:, None] + np.arange(-8, 9)[None], 0, W - 1)
            off = (cols + .5) / W - x[:, None]
            a = np.clip((half[:, None] - np.abs(off)) * W + .5, 0, 1) * (v[:, None] < reach) * (half[:, None] > 0)
            sh = r.uniform(.25, 1.0)
            tone[rows, cols] = np.where(a > .4, sh * (1 - .35 * np.abs(np.clip(off / np.maximum(half[:, None], 1e-4), -1, 1))), tone[rows, cols])
            alpha[rows, cols] = np.maximum(alpha[rows, cols], a)
        uu = (np.arange(W) + .5) / W
        alpha *= np.clip((.485 - np.abs(uu - .5)) * 40, 0, 1)[None]
        out[:, k * W:(k + 1) * W] = np.stack([tone, tone, tone, alpha], -1)
    save("hairs.png", out)


def skin_detail():
    """A tile of skin: cells with creases between them, pores, fine grain. RG slope, B height."""
    n = 512
    r = np.random.default_rng(12)
    y, x = (np.mgrid[0:n, 0:n] + .5) / n

    def cells(m, seed):
        q = np.random.default_rng(seed); g = (np.stack(np.meshgrid(np.arange(m), np.arange(m), indexing="ij"), -1) + q.random((m, m, 2))) / m
        d1, d2 = np.full((n, n), 9.0), np.full((n, n), 9.0)
        cy, cx = (y * m).astype(int), (x * m).astype(int)
        for a in (-1, 0, 1):
            for b in (-1, 0, 1):
                p = g[(cy + a) % m, (cx + b) % m]
                dy, dx = np.abs(y - p[..., 0]), np.abs(x - p[..., 1])
                d = np.hypot(np.minimum(dy, 1 - dy), np.minimum(dx, 1 - dx)) * m
                d2 = np.where(d < d1, d1, np.minimum(d2, d)); d1 = np.minimum(d1, d)
        return d1, d2 - d1
    a1, e1 = cells(26, 1); a2, e2 = cells(61, 2); a3, _ = cells(17, 3)
    h = .55 * np.clip(e1 / .35, 0, 1) ** .6 + .30 * np.clip(e2 / .4, 0, 1) ** .6 - .75 * np.exp(-(a3 / .16) ** 2)
    f = np.fft.fft2(r.normal(0, 1, (n, n))); k = np.hypot(np.fft.fftfreq(n)[:, None], np.fft.fftfreq(n)[None])
    grain = np.fft.ifft2(f * np.exp(-(k / .10) ** 2)).real; big = np.fft.ifft2(f * np.exp(-(k / .012) ** 2)).real
    h = h + .10 * grain / grain.std() + .04 * big / big.std()
    h = np.fft.ifft2(np.fft.fft2(h) * np.exp(-(k / .22) ** 2)).real
    gx, gy = np.roll(h, -1, 1) - np.roll(h, 1, 1), np.roll(h, -1, 0) - np.roll(h, 1, 0)
    s = 3.2 * max(gx.std(), gy.std())
    hh = np.clip((h - h.mean()) / h.std() / 5 + .5, 0, 1)
    save("skin_detail.png", np.stack([gx / s * .5 + .5, gy / s * .5 + .5, hh, np.ones_like(h)], -1))


# ==================================================================== export
def export(path):
    mats = {m: bpy.data.materials.new(m) for m in dict.fromkeys(q[0] for parts in objects.values() for q in parts)}
    for name, parts in objects.items():
        names = list(dict.fromkeys(p[0] for p in parts))
        off = np.cumsum([0] + [len(p[1]) for p in parts])
        V, N, C, U, U2 = (np.concatenate([p[i] for p in parts]) for i in (1, 3, 4, 5, 6))
        T = np.concatenate([p[2] + o for p, o in zip(parts, off)])
        slot = np.concatenate([np.full(len(p[2]), names.index(p[0])) for p in parts])
        assert all(np.isfinite(q).all() for q in (V, N, C, U, U2)), name
        swap = lambda q: np.stack([q[:, 0], -q[:, 2], q[:, 1]], -1)                       # Godot's axes to Blender's
        me = bpy.data.meshes.new(name)
        me.vertices.add(len(V)); me.vertices.foreach_set("co", swap(V).astype(np.float32).ravel())
        me.loops.add(len(T) * 3); me.loops.foreach_set("vertex_index", T.astype(np.int32).ravel())
        me.polygons.add(len(T)); me.polygons.foreach_set("loop_start", np.arange(len(T), dtype=np.int32) * 3)
        for m in names:
            me.materials.append(mats[m])
        me.polygons.foreach_set("material_index", slot.astype(np.int32))
        me.polygons.foreach_set("use_smooth", np.ones(len(T), bool))
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        col.data.foreach_set("color", C.astype(np.float32).ravel())
        for layer, q in (("UV", U), ("UV2", U2)):
            uv = me.uv_layers.new(name=layer)
            uv.data.foreach_set("uv", np.stack([q[:, 0], 1 - q[:, 1]], -1)[T.ravel()].astype(np.float32).ravel())      # glTF turns V round
        me.update(calc_edges=True)
        me.normals_split_custom_set_from_vertices(swap(unit(N)).tolist())
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        print("  %-14s %6d verts %6d triangles" % (name, len(V), len(T)))
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_animations=False, export_vertex_color="ACTIVE", export_normals=True)
    print("Exported", os.path.basename(path), round(os.path.getsize(path) / 1e6, 1), "MB")


if __name__ == "__main__":                                 # build_centipede.py borrows the tools above
    if PART == "textures":
        hairs(); skin_detail()
    elif PART == "body":
        femur(); tibia(); carapace(); sac(); neck(); fang(); arms()
        export(os.path.join(OUT, "body.glb"))
    else:
        head(int(PART[-1]))
        export(os.path.join(OUT, "head_%s.glb" % PART[-1]))
