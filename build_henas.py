"""Build Henas, the two metre tall village bard of the band Czar PRL. Run:
    blender -b --factory-startup -P build_henas.py [-- --render <dir>]

Writes godot/characters/henas/henas.glb - one skinned man: Body, Face (shape keys Speak and Blink) and Hair on the
                                          skeleton Rig. Every bone rests with an identity basis in Godot, so a bone
                                          pose is simply the turn of that part from the way it is modelled here.
The instruments and the stage come from build_henas_scena.py; godot/characters/henas/henas.gd moves him.

The face is modelled after the general look on the photograph he was drawn from (long face, high creased forehead,
tousled grey hair standing out at the sides, narrow eyes with bags, broad nose, heavy drooping moustache, stubble,
white cable-knit cardigan). No photograph is used as a texture: skin, knit and hair are generated here.
World coordinates in metres, feet at z 0, built facing -Y with his left at +x, turned round when written, so that in
Godot he faces -Z.
"""
import bpy, hashlib, inspect, math, os, random, sys
import numpy as np
from math import sin, cos, pi

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "godot", "characters", "henas")
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
rnd = random.Random(1957)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# ---------------------------------------------------------------- skeleton (his left side; the right is mirrored)
HEAD_AT = np.array([0, -.022, 1.752])
SHOULDER = np.array([.184, .012, 1.578])
ELBOW = np.array([.212, .018, 1.236])
WRIST = np.array([.226, .004, .952])
HIP, KNEE, FOOT = np.array([.086, .004, 1.02]), np.array([.090, -.004, .555]), np.array([.092, .016, .098])
FINGERS = [(-.0330, -.108, .0098, .082), (-.0110, -.112, .0102, .091), (.0110, -.109, .0097, .085), (.0310, -.101, .0086, .067)]
#           y in the hand, z of the knuckle, radius, length
THUMB = (np.array([-.006, -.030, -.030]), np.array([-.022, -.058, -.072]), np.array([-.030, -.072, -.110]))

BONES = {"hips": (None, (0, 0, 1.04)), "torso": ("hips", (0, .004, 1.12)), "head": ("torso", tuple(HEAD_AT))}
EYE_X, EYE_Z, NOSE_Z, MOUTH_Z = .0320, .1240, .0780, .0470
EYE_R = .0122
EYE_Y = -.0668
for _s, _n in ((1, "l"), (-1, "r")):
    _m = np.array([_s, 1, 1])
    BONES["eye_" + _n] = ("head", tuple(HEAD_AT + np.array([_s * EYE_X, EYE_Y, EYE_Z])))
    BONES["shoulder_" + _n] = ("torso", tuple(SHOULDER * _m))
    BONES["elbow_" + _n] = ("shoulder_" + _n, tuple(ELBOW * _m))
    BONES["hand_" + _n] = ("elbow_" + _n, tuple(WRIST * _m))
    for _k, (_y, _z, _r, _l) in enumerate(FINGERS):
        BONES["f%da_%s" % (_k + 1, _n)] = ("hand_" + _n, tuple((WRIST + [0, _y, _z]) * _m))
        BONES["f%db_%s" % (_k + 1, _n)] = ("f%da_%s" % (_k + 1, _n), tuple((WRIST + [-.002, _y, _z - .47 * _l]) * _m))
        BONES["f%dc_%s" % (_k + 1, _n)] = ("f%db_%s" % (_k + 1, _n), tuple((WRIST + [-.004, _y, _z - .75 * _l]) * _m))
    BONES["ta_" + _n] = ("hand_" + _n, tuple((WRIST + THUMB[0]) * _m))
    BONES["tb_" + _n] = ("ta_" + _n, tuple((WRIST + THUMB[1]) * _m))
    BONES["hip_" + _n] = ("hips", tuple(HIP * _m))
    BONES["knee_" + _n] = ("hip_" + _n, tuple(KNEE * _m))
    BONES["foot_" + _n] = ("knee_" + _n, tuple(FOOT * _m))


# ---------------------------------------------------------------- numbers
def fade(a):
    a = np.clip(a, 0., 1.)
    return a * a * (3 - 2 * a)


def noise(n, cells, seed, stretch=(1, 1)):
    """Tileable noise, unit deviation; `cells` is the number of features per tile."""
    rng = np.random.default_rng(seed)
    f = np.fft.fftfreq(n) * n
    k = (f[None, :] * stretch[0]) ** 2 + (f[:, None] * stretch[1]) ** 2
    a = np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * np.exp(-k / cells ** 2)).real
    return a / a.std()


# ---------------------------------------------------------------- materials and generated pictures
mats = {}
CACHE = ARGS[ARGS.index("--cache") + 1] if "--cache" in ARGS else None
kept = []


def cached(make):
    """The pictures `make` returns; with --cache <dir> they are only drawn again when their code changes."""
    if not CACHE:
        return make()
    src = inspect.getsource(make) + repr([HEAD, CREASES, PAIRED, NECK, CABLE, FINGERS]) + inspect.getsource(polyline) + inspect.getsource(hairline) + inspect.getsource(lids)
    path = os.path.join(CACHE, make.__name__ + "_" + hashlib.md5(src.encode()).hexdigest()[:12] + ".npz")
    if os.path.exists(path):
        with np.load(path) as f:
            out = [picture(str(n), f["a%d" % k], bool(lin)) for k, (n, lin) in enumerate(zip(f["names"], f["linear"]))]
        return out if len(out) > 1 else out[0]
    kept.clear()
    out = make()
    os.makedirs(CACHE, exist_ok=True)
    np.savez(path, names=[k[0] for k in kept], linear=[k[2] for k in kept], **{"a%d" % i: k[1] for i, k in enumerate(kept)})
    return out


def picture(name, rgb, linear=False):
    """Rows bottom to top, 0..255 sRGB, or 0..1 data when linear."""
    kept.append((name, np.asarray(rgb, dtype=np.float32), linear))
    h, w = rgb.shape[:2]
    im = bpy.data.images.new(name, w, h, alpha=False)
    if linear:
        im.colorspace_settings.name = "Non-Color"
    px = np.ones((h, w, 4), dtype=np.float32)
    px[:, :, :3] = np.clip(rgb if linear else rgb / 255, 0, 1)
    im.pixels.foreach_set(px.ravel())
    im.pack()
    return im


def normals(name, height, du, dv, wrap=(True, True)):
    """A normal map from a height field in metres; du, dv: metres per pixel (numbers or arrays)."""
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2 * du)
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / (2 * dv)
    if not wrap[0]:
        gx[:, 0] = gx[:, -1] = 0
    if not wrap[1]:
        gy[0] = gy[-1] = 0
    k = 1 / np.sqrt(1 + gx * gx + gy * gy)
    return picture(name, np.stack([-gx * k * .5 + .5, -gy * k * .5 + .5, k * .5 + .5], 2), True)


def material(name, colour=(1, 1, 1), rough=.8, metal=0.0, image=None, bump=None, strength=1.0, two_sided=False):
    m = bpy.data.materials.new(name)
    tree = m.node_tree
    shader = tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*colour, 1)
    shader.inputs["Roughness"].default_value = rough
    shader.inputs["Metallic"].default_value = metal
    if image:
        tex = tree.nodes.new("ShaderNodeTexImage")
        tex.image = image
        tree.links.new(tex.outputs["Color"], shader.inputs["Base Color"])
    if bump:
        tex = tree.nodes.new("ShaderNodeTexImage")
        tex.image = bump
        n = tree.nodes.new("ShaderNodeNormalMap")
        n.inputs["Strength"].default_value = strength
        tree.links.new(tex.outputs["Color"], n.inputs["Color"])
        tree.links.new(n.outputs["Normal"], shader.inputs["Normal"])
    m.use_backface_culling = not two_sided
    mats[name] = m


CABLE = (.225, .150)                               # metres per repeat of the cable pattern


def cable_knit():
    """Aran knit: a fat plait, two thin ropes and purl ground, down to the single stitches."""
    n = 1024
    v, u = np.mgrid[0:n, 0:n] / n
    x, y = u * CABLE[0], v * CABLE[1]
    # purl ground: rows of small horizontal bumps
    rows, cols = 26, 38
    h = .0007 * np.abs(np.sin(pi * v * rows)) * (.55 + .45 * np.sin(2 * pi * (u * cols + .5 * (np.floor(v * rows) % 2))))
    edge = np.zeros((n, n))

    def strand(centre, sweep, phase, turns, radius, rise, count):
        nonlocal h, edge
        for k in range(count):
            a = 2 * pi * (v * turns + k / count) + phase
            c = centre + sweep * np.sin(a)
            slope = sweep * np.cos(a) * 2 * pi * turns / CABLE[1]
            d = (x - c) / (radius * np.sqrt(1 + slope * slope))
            top = np.sqrt(np.clip(1 - d * d, 0, None))
            over = (.62 + .38 * np.cos(a * (2 if count == 3 else 1) + (pi / 2 if count == 3 else 0)))
            # V stitches along the strand
            stitch = np.abs(np.sin(pi * (v * 34 * (1 + .12 * np.abs(slope)) + np.abs(d) * .55)))
            hs = np.where(top > 0, rise * over * top + .0005 * stitch * top - .0004 * np.exp(-(d / .12) ** 2), -1)
            edge = np.where(hs > h, np.clip(1.15 - top, 0, 1), edge)
            h = np.maximum(h, hs)
    strand(.060, .0150, 0, 2, .0098, .0052, 3)
    strand(.146, .0052, .6, 4, .0066, .0036, 2)
    strand(.194, .0052, -.6, 4, .0066, .0036, 2)
    for c in (.026, .094, .120, .170, .218):       # knit ribs between the panels
        d = (x - c) / .0042
        top = np.sqrt(np.clip(1 - d * d, 0, None))
        h = np.maximum(h, np.where(top > 0, .0018 * top + .0005 * np.abs(np.sin(pi * (v * 34 + np.abs(d) * .6))), 0))
    h += .00010 * noise(n, 260, 3)
    low = h
    for _ in range(3):
        low = sum(np.roll(np.roll(low, a, 0), b, 1) for a in (-9, 0, 9) for b in (-9, 0, 9)) / 9
    ao = np.clip(1 + (h - low) / .0042, .50, 1.12)
    tone = ao * (1 + .020 * noise(n, 9, 4) + .030 * noise(n, 300, 5)) - .10 * edge
    rgb = np.clip(tone, 0, 1.1)[..., None] * np.array([221, 214, 199.])
    return picture("HenasKnit", rgb), normals("HenasKnitN", h, CABLE[0] / n, CABLE[1] / n)


def rib_knit():
    n = 256
    v, u = np.mgrid[0:n, 0:n] / n                  # one tile: 4 ribs in 28 mm, 8 stitches high
    r = np.abs(np.sin(pi * u * 4))
    h = .0026 * r ** .7 + .0005 * np.abs(np.sin(pi * (v * 8 + 1.2 * np.abs(((u * 4) % 1) - .5)))) * r
    tone = .74 + .29 * r + .02 * noise(n, 60, 6)
    return picture("HenasRib", tone[..., None] * np.array([218, 211, 196.])), normals("HenasRibN", h, .028 / n, .028 / n)


def herringbone():
    n = 512                                        # 6 cm of dark brown wool
    v, u = np.mgrid[0:n, 0:n] / n
    side = np.abs(((u * 6) % 1) - .5) * 2
    twill = np.sin(2 * pi * (v * 48 + side * 5))
    tone = 1 + .22 * twill + .018 * noise(n, 6, 7) + .055 * noise(n, 180, 8)
    return picture("HenasTrousers", tone[..., None] * np.array([66, 52, 43.])), normals("HenasTrousersN", .00008 * twill, .06 / n, .06 / n)


def shirting():
    n = 256                                        # 4 cm
    v, u = np.mgrid[0:n, 0:n] / n
    weave = .5 + .5 * np.sin(2 * pi * u * 64) * np.sin(2 * pi * v * 64)
    stripe = fade((np.cos(2 * pi * u * 5) - .72) / .2)
    c = np.array([176, 194, 212.]) * (1 - .34 * stripe[..., None] * np.array([1, .72, .40]))
    return picture("HenasShirt", c * (.95 + .07 * weave[..., None]))


def strands():
    """Four hues of hair side by side; u runs across the strands, v from root to tip."""
    n = 512
    v, u = np.mgrid[0:n, 0:n] / n
    hue = np.array([[176, 170, 162], [141, 132, 122], [116, 98, 82], [80, 63, 50.]])
    c = hue[np.minimum((u * 4).astype(int), 3)]
    a = np.random.default_rng(12).normal(0, 1, n)
    fine = .6 * a + .4 * np.roll(a, 1)
    wave = noise(n, 90, 13, (1, 14))
    tone = 1 + .17 * fine[None, :] + .13 * wave
    tone = tone * (.66 + .40 * fade(v / .45))
    h = .00006 * (fine[None, :] + wave)
    return picture("HenasHair", c * np.clip(tone, .3, 1.5)[..., None]), normals("HenasHairN", h, .00022, .002)


def eye_picture():
    n = 256
    v, u = np.mgrid[0:n, 0:n] / n
    x, y = (u - .5) * 2, (v - .5) * 2              # radius 1 = the ball
    r, a = np.hypot(x, y), np.arctan2(y, x)
    rng = np.random.default_rng(3)
    c = np.array([214, 200, 188.]) * (1 - .22 * fade((r - .45) / .5))[..., None]
    veins = np.zeros((n, n))
    for _ in range(26):
        a0, w = rng.uniform(-pi, pi), rng.uniform(.012, .03)
        d = np.angle(np.exp(1j * (a - a0 - .10 * np.sin(r * 14 + a0 * 5))))
        veins += np.exp(-(d / w) ** 2) * fade((r - .56) / .3)
    c = c + np.clip(veins, 0, 1)[..., None] * np.array([-14, -66, -66.])
    iris = .47
    ray = sum(np.sin(a * k + p) / 3 for k, p in ((23, 0), (41, 1.3), (67, 2.1)))
    ic = np.array([92, 104, 106.]) * (1 + .34 * ray - .25 * fade((r - .33) / .14) + .2 * np.exp(-((r - .27) / .05) ** 2))[..., None]
    k = fade((iris + .02 - r) / .05)[..., None]
    c = c * (1 - k) + ic * k
    k = fade((.185 - r) / .03)[..., None]
    return picture("HenasEye", c * (1 - k) + 9 * k)


# ---------------------------------------------------------------- a mesh that is collected piece by piece
class Mesh:
    def __init__(self):
        self.p, self.faces, self.uv, self.mat, self.w, self.n = [], [], [], [], [], 0
        self.nrm = []

    def add(self, p, faces, uv, mat, w, nrm=None):
        """p (n,3); faces: index tuples; uv: one pair per face corner; w: {bone: number or array}."""
        p = np.asarray(p, dtype=float)
        self.p.append(p)
        self.faces += [tuple(int(i) + self.n for i in f) for f in faces]
        self.uv += [tuple(map(tuple, c)) for c in uv]
        self.mat += [mat] * len(faces)
        self.w.append({b: np.broadcast_to(np.asarray(a, dtype=float), (len(p),)) for b, a in w.items()})
        self.nrm.append(nrm if nrm is not None else np.zeros((len(p), 3)))
        self.n += len(p)

    def mark(self):
        return len(self.p), len(self.faces)

    def mirror(self, mark):
        """Repeat everything since `mark` on his right side."""
        chunk, first = mark
        offset = self.n - sum(len(q) for q in self.p[chunk:])
        shift = self.n - offset
        flip = np.array([-1, 1, 1])
        for k in range(chunk, len(self.p)):
            self.p.append(self.p[k] * flip)
            self.nrm.append(self.nrm[k] * flip)
            self.w.append({b[:-2] + {"_l": "_r", "_r": "_l"}.get(b[-2:], b[-2:]): a for b, a in self.w[k].items()})
            self.n += len(self.p[k])
        for k in range(first, len(self.faces)):
            self.faces.append(tuple(i + shift for i in reversed(self.faces[k])))
            self.uv.append(tuple(reversed(self.uv[k])))
            self.mat.append(self.mat[k])

    def grid(self, p, mat, w, uv, closed=False, caps=(False, False), flip=False):
        """p (rows, columns, 3). Rows going up and columns going from his right to his left face forward.
        uv (rows, columns, 2), one more column when closed."""
        p = np.asarray(p, dtype=float)
        rows, cols = p.shape[:2]
        flat = p.reshape(-1, 3)
        faces, corner = [], []
        for j in range(1, rows):
            for i in range(1, cols + (1 if closed else 0)):
                a, b = i - 1, i % cols
                f = [(j - 1) * cols + a, (j - 1) * cols + b, j * cols + b, j * cols + a]
                c = [uv[j - 1, i - 1], uv[j - 1, i], uv[j, i], uv[j, i - 1]]
                faces.append(f[::-1] if flip else f)
                corner.append(c[::-1] if flip else c)
        for j, use in ((0, caps[0]), (rows - 1, caps[1])):
            if use:
                f = [j * cols + i for i in range(cols)]
                c = [uv[j, i] for i in range(cols)]
                back = (j == 0) != flip
                faces.append(f[::-1] if back else f)
                corner.append(c[::-1] if back else c)
        self.add(flat, faces, corner, mat, w(flat) if callable(w) else w)

    def tube(self, pts, radii, mat, w, n=10, flat=1.0, side=None, caps=(True, True), tile=(1, .1)):
        """A round cord; `flat` squeezes it along `side`."""
        pts = np.asarray(pts, dtype=float)
        tan = np.gradient(pts, axis=0)
        tan /= np.linalg.norm(tan, axis=1)[:, None]
        ref = np.array([0, 1, 0.]) if side is None else np.asarray(side, dtype=float)
        p = np.zeros((len(pts), n, 3))
        for j, (c, d) in enumerate(zip(pts, tan)):
            r = ref - d * ref.dot(d)
            if np.linalg.norm(r) < .1:
                r = np.array([1, 0, 0.]) - d * d[0]
            r /= np.linalg.norm(r)
            b = np.cross(d, r)
            a = 2 * pi * np.arange(n) / n
            p[j] = c + radii[j] * (np.outer(np.cos(a), r) * flat + np.outer(np.sin(a), b))
        along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
        uv = np.stack(np.broadcast_arrays(np.linspace(0, tile[0], n + 1)[None, :], (along / tile[1])[:, None]), 2)
        self.grid(p, mat, w, uv, True, caps)

    def ball(self, c, r, mat, w, n=14, m=9):
        t = np.linspace(-pi, pi, n, endpoint=False)
        a = np.linspace(-pi / 2 + .05, pi / 2 - .05, m)
        p = np.stack([c[0] + r[0] * np.outer(np.cos(a), np.sin(t)), c[1] - r[1] * np.outer(np.cos(a), np.cos(t)),
                      c[2] + r[2] * np.outer(np.sin(a), np.ones(n))], 2)
        uv = np.stack(np.broadcast_arrays(np.linspace(0, 1, n + 1)[None, :], np.linspace(0, 1, m)[:, None]), 2)
        self.grid(p, mat, w, uv, True, (True, True))


def loft(mesh, mat, rows, w, n=40, uv_repeat=1, uv_height=.1, power=1.0, warp=None, caps=(False, False), flip=False):
    """Rows of z, x, y, half width, half depth; warp(t, z) gives metres outwards."""
    rows = np.asarray(rows, dtype=float)
    t = np.linspace(-pi, pi, n, endpoint=False)
    s, c = np.sin(t), np.cos(t)
    s, c = np.sign(s) * np.abs(s) ** power, np.sign(c) * np.abs(c) ** power
    z = rows[:, 0]
    push = warp(t[None, :], z[:, None]) if warp else np.zeros((len(rows), n))
    p = np.stack([rows[:, 1:2] + (rows[:, 3:4] + push) * s, rows[:, 2:3] - (rows[:, 4:5] + push) * c,
                  np.repeat(z[:, None], n, 1)], 2)
    uv = np.stack(np.broadcast_arrays(np.linspace(0, uv_repeat, n + 1)[None, :], (z / uv_height)[:, None]), 2)
    mesh.grid(p, mat, w, uv, True, caps, flip)


def refine(rows, step):
    """More rows, evenly spaced and rounded at the corners of the given ones."""
    rows = np.asarray(rows, dtype=float)
    z = rows[:, 0]
    fine = np.linspace(z[0], z[-1], max(3, int(round((z[-1] - z[0]) / step)) + 1))
    out = [fine]
    for k in range(1, rows.shape[1]):
        c = np.interp(fine, z, rows[:, k])
        for _ in range(3):
            c[1:-1] = .25 * c[:-2] + .5 * c[1:-1] + .25 * c[2:]
        out.append(c)
    return np.stack(out, 1)


def drape(seed, amp, waves=((3, 14), (5, 23), (2, 31), (7, 41))):
    """Soft irregular folds of cloth."""
    r = random.Random(seed)
    q = [(k, f * r.uniform(.8, 1.2) * r.choice((-1, 1)), r.uniform(0, 6.28), r.uniform(.5, 1)) for k, f in waves]

    def depth(t, z):
        return amp * sum(a * np.sin(k * t + f * z + p) for k, f, p, a in q) / 2
    return depth


# ---------------------------------------------------------------- the head: z, half width, centre y, half depth
HEAD = [(-.140, .0560, .038, .0600), (-.100, .0520, .034, .0565), (-.066, .0490, .027, .0550), (-.044, .0478, .020, .0560),
        (-.031, .0480, .014, .0590), (-.023, .0488, .008, .0640), (-.015, .0502, -.002, .0720), (-.006, .0520, -.011, .0785), (.012, .0550, -.014, .0800),
        (.034, .0598, -.012, .0820), (.058, .0645, -.008, .0850), (.082, .0690, -.004, .0890), (.104, .0715, .000, .0920),
        (.126, .0712, .002, .0940), (.150, .0738, .003, .0980), (.174, .0752, .004, .0995), (.196, .0722, .005, .0960),
        (.214, .0630, .007, .0850), (.229, .0490, .009, .0670), (.240, .0310, .009, .0420), (.246, .0130, .009, .0180),
        (.248, .0020, .009, .0030)]
ZB, TOP = HEAD[0][0], HEAD[-1][0]


def smooth_profile():
    z = np.linspace(ZB, TOP, 500)
    h = np.array(HEAD)
    kernel = np.hanning(21)
    kernel /= kernel.sum()
    cols = []
    for k in (1, 2, 3):
        c = np.interp(z, h[:, 0], h[:, k])
        soft = np.convolve(np.pad(c, 10, mode="reflect", reflect_type="odd"), kernel, "valid")
        f = np.clip((TOP - z) / .010, 0, 1)
        cols.append(soft * f + c * (1 - f))
    return z, cols


PZ, PC = smooth_profile()


def dims(z):
    return [np.interp(z, PZ, c) for c in PC]


def hairline(a):
    """Height above which there is hair, by the angle from the front."""
    return np.interp(a, [0, .35, .72, .98, 1.14, 1.30, 1.50, 1.75, 2.1, 2.5, pi],
                     [.197, .202, .207, .190, .154, .098, .110, .098, .050, .012, -.004])


def face_point(t, z):
    """The bare head in metres from the head bone; arrays in, arrays out."""
    w, yc, d = dims(z)
    x, y = w * np.sin(t), yc - d * np.cos(t)
    front = np.clip(np.cos(t), 0, 1)
    ax = np.abs(x)

    def g(xc, zc, a, h):
        return np.exp(-((ax - xc) / a) ** 2 - ((z - zc) / h) ** 2)
    y = y - .015 * np.sin(t) ** 2 * front * fade((.225 - z) / .05) * fade((z + .005) / .03)
    wing = .0235 + .36 * (.084 - z)                                   # the fold from the nose to the mouth corner
    span = fade((z - .026) / .014) * fade((.090 - z) / .010)
    y = y + front * (
        .0078 * g(.0305, EYE_Z + .004, .0165, .0130)
        - .0062 * g(.025, EYE_Z + .0205 - .13 * (ax - .025), .023, .0070)       # brow ridge
        - .0026 * g(0, EYE_Z + .018, .012, .011)
        + .0022 * g(0, EYE_Z + .004, .008, .006)
        - .0165 * g(0, .105, .0090, .0250)                                      # nose
        - .0232 * g(0, NOSE_Z + .000, .0150, .0148)
        - .0034 * g(0, NOSE_Z - .003, .0105, .0090)
        - .0128 * g(.0165, NOSE_Z - .0010, .0078, .0084)
        + .0030 * g(.0262, NOSE_Z + .003, .0030, .0085)
        + .0045 * g(.0080, NOSE_Z - .0125, .0042, .0026)                        # nostrils
        - .0088 * g(.0460, .1010, .0170, .0130)                                 # cheekbones
        + .0066 * g(.0500, .0580, .0150, .0230)                                 # hollow cheeks
        + .0034 * np.exp(-((ax - wing) / .0030) ** 2) * span
        - .0036 * np.exp(-((ax - wing - .0080) / .0075) ** 2) * span
        - .0062 * g(.0090, .0590, .0260, .0110)
        - .0050 * g(0, .0400, .0165, .0046)                                     # lower lip
        + .0034 * g(0, .0305, .0180, .0046)
        - .0112 * g(0, .0080, .0200, .0150)                                     # chin
        - .0030 * g(.0400, .0080, .0110, .0130)                                 # jowls
        - .0030 * g(.0315, EYE_Z - .0140, .0135, .0052)                         # bags
        + .0021 * g(.0310, EYE_Z - .0220, .0160, .0034)
        - .0032 * g(0, -.052, .0085, .0100))                                    # Adam's apple
    # the lids lie on the eyeball
    r = EYE_R + .0013
    q = r * r - (ax - EYE_X) ** 2 - (z - EYE_Z) ** 2
    ball = np.where(q > 0, EYE_Y - np.sqrt(np.clip(q, 0, None)), 1)
    k = .0016
    h = np.clip(.5 + .5 * (y - ball) / k, 0, 1)
    near = (np.cos(t) > 0) & (q > 0)
    y = np.where(near, y * (1 - h) + ball * h - k * h * (1 - h), y)
    return x, y


def scalp_point(t, z, extra=0.0):
    x, y = face_point(t, z)
    w, yc, d = dims(z)
    f = fade((z - hairline(np.abs(t)) + .004) / .012) * fade((TOP - z) / .006)
    k = 1 + (.0030 + extra) * f / .075
    return x * k, yc + (y - yc) * k


Q_IN, Q_OUT = .38, .62                             # the front of the head gets more of the grid and of the picture


def t_of(q):
    return pi * (Q_IN * q + Q_OUT * q ** 3)


def lids(x):
    """Lower and upper edge of the eye opening, metres from EYE_Z, and the height of the corner line."""
    s = (np.abs(x) - EYE_X) / .0140
    f = np.clip(1 - s * s, 0, None)
    corner = -.0009 * np.clip(s, -1.6, 1.6)
    up = corner + .0029 * f ** .75 * (1 - .22 * s)
    low = corner - .0029 * f ** .85 * (1 + .12 * s)
    return low, up, corner


def build_face(mesh):
    n = 212
    under = np.concatenate([np.linspace(ZB, -.036, 16)[:-1], np.linspace(-.036, MOUTH_Z, 50)])
    mid = np.linspace(MOUTH_Z, EYE_Z - .0004, 48)
    top = np.concatenate([np.linspace(EYE_Z + .0004, .160, 26)[:-1], np.linspace(.160, TOP, 40)])
    q = np.linspace(-1, 1, n + 1)
    t = t_of(q)
    zs, kind = [], []                              # kind: 0 skin, 1 lower rim, 2 upper rim
    for block, k in ((under, 0), (mid, 0)):
        zs += list(block)
        kind += [k] * len(block)
    zs += [EYE_Z - .0004, EYE_Z + .0004]
    kind += [1, 2]
    zs += list(top)
    kind += [0] * len(top)
    zs, kind = np.array(zs), np.array(kind)
    seam = len(under)                              # first row of the upper lip
    le, ue = seam + len(mid) - 1, seam + len(mid) + 2
    T, Z = np.meshgrid(t, zs)
    X = dims(Z)[0] * np.sin(T)
    front = np.cos(T) > .2
    low, up, corner = lids(X)
    away = np.clip(np.abs(np.abs(X) - EYE_X) / .0140 - 1, 0, None)
    lift = np.where(Z < EYE_Z, low + .0004, up - .0004) * np.exp(-np.abs(Z - EYE_Z) / .0095) * np.exp(-(away / .5) ** 2) * front
    Z2 = Z + lift
    apart = np.where(front, fade(away / .12), 1.0)  # beside the eyes the four rows of the lids must not lie on one line
    for row, dz in ((le, -.0009), (le + 1, -.0003), (ue - 1, .0003), (ue, .0009)):
        Z2[row] += dz * apart[row]
    x, y = scalp_point(T, Z2)
    x0, y0 = x.copy(), y.copy()
    for row, k in ((le + 1, 1), (ue - 1, 2)):      # the thickness of the lids
        y[row] += .0024 * (np.exp(-(away[row] / .15) ** 2) * front[row])
    # lips: closed, turned down at the corners
    a = np.abs(X)
    lip = np.clip(1 - (a / .0250) ** 2, 0, None) ** 1.45 * front
    Z2 -= .0022 * (1 - lip) * np.exp(-((Z - MOUTH_Z) / .008) ** 2 - (X / .034) ** 4) * front
    Z2[seam] += .00016 * lip[seam]
    Z2[seam - 1] -= .00016 * lip[seam - 1]
    p = np.stack([x, y, Z2], 2)
    uv = np.stack([(np.broadcast_to(q, T.shape) + 1) / 2, (Z2 - ZB) / (TOP - ZB)], 2)
    # speech and blinking
    speak = np.zeros_like(p)
    chin = .0085 * np.exp(-(X / .040) ** 2 - ((Z - .020) / .027) ** 2)
    lower = -chin - (.0120 * lip - chin * lip) * np.exp(-((Z - MOUTH_Z) / .016) ** 2)
    upper = .0016 * lip * np.exp(-((Z - MOUTH_Z) / .010) ** 2)
    rows = np.arange(len(zs))[:, None]
    dz = np.where(rows < seam, lower, upper) * front
    speak[..., 2], speak[..., 1] = dz, -.24 * dz
    blink = np.zeros_like(p)
    shut = np.where(rows >= ue - 1, 1, 0) * (low - up + .0002) * (np.abs(X) > .010) * np.exp(-np.abs(Z - EYE_Z) / .0085) * np.exp(-(away / .3) ** 2) * front
    zb = Z2 + shut
    _, yb = face_point(T, zb)
    blink[..., 2] = shut
    blink[..., 1] = np.where(np.abs(shut) > 1e-5, yb - y0, 0)
    # faces: leave out the mouth and the two eye openings
    flat = p.reshape(-1, 3)
    faces, corner_uv, names, gap = [], [], [], []
    m = n + 1
    open_eye = (up - low > .0012) & front & (np.abs(X) > .010)
    for j in range(1, len(zs)):
        for i in range(1, m):
            f = ((j - 1) * m + i - 1, (j - 1) * m + i, j * m + i, j * m + i - 1)
            c = (uv[j - 1, i - 1], uv[j - 1, i], uv[j, i], uv[j, i - 1])
            if j == seam:
                if abs(t[i]) < .36:
                    gap.append((f, c))
                continue
            if j == ue - 1 and open_eye[le, i] and open_eye[le, i - 1]:
                continue
            faces.append(f)
            corner_uv.append(c)
    # the back seam: join the first column to the last
    weld = {j * m + n: j * m for j in range(len(zs))}
    faces = [tuple(weld.get(v, v) for v in f) for f in faces]
    lift_w = fade((flat[:, 2] + .105) / .085)
    w = {"head": lift_w, "torso": 1 - lift_w}
    mesh.add(flat + HEAD_AT, faces, corner_uv, "Skin", w)
    mesh.add(np.zeros((0, 3)), [], [], "Skin", {})
    base = mesh.n - len(flat)
    for f, c in gap:
        mesh.faces.append(tuple(base + v for v in f))
        mesh.uv.append(c)
        mesh.mat.append("Inside")
    return speak.reshape(-1, 3), blink.reshape(-1, 3)


# x, z in millimetres on the face; width in millimetres; depth 0..1
CREASES = [([(-44, 160), (-24, 163), (0, 160), (24, 163), (44, 160)], 1.1, .8), ([(-46, 170), (-20, 173), (4, 170), (26, 173), (47, 169)], 1.2, 1.0),
           ([(-44, 180), (-22, 182), (0, 180), (20, 182.5), (45, 179)], 1.1, .85), ([(-30, 189), (-8, 191), (14, 189), (32, 190)], 1.0, .5),
           ([(-6, 130), (-5.5, 138), (-7.5, 147)], 1.1, .9), ([(5, 131), (6, 139), (7, 146)], 1.1, .8), ([(-8, 121), (0, 119.5), (8, 121)], .8, .5)]
PAIRED = [([(48, 126), (55, 131), (63, 137)], .8, .7), ([(49, 123), (57, 124.5), (66, 126)], .8, .8), ([(48, 120), (56, 117), (64, 113)], .8, .7),
          ([(15, 114), (22, 107), (32, 103.5), (42, 106), (48, 111)], 1.1, 1.0), ([(17, 108), (26, 100), (36, 97), (45, 99)], 1.2, .6),
          ([(16, 129), (24, 133), (33, 134.5), (42, 132), (48, 127)], .8, .9),
          ([(23, 88), (26.5, 77), (31, 65), (36, 53), (39, 42), (39, 34)], 1.5, 1.1),
          ([(43, 92), (48, 76), (50, 60), (47, 44)], 1.8, .30), ([(52, 88), (57, 70), (56, 52), (51, 38)], 1.8, .18),
          ([(27, 41), (30.5, 30), (30, 18)], 1.2, .7), ([(9, 25), (0, 27.5)], 1.1, .5)]
NECK = [([(-46, -38), (-20, -47), (0, -50), (20, -47), (46, -38)], 1.4, .8), ([(-50, -62), (-22, -71), (0, -73), (24, -70), (50, -60)], 1.5, .9),
        ([(-13, -20), (-10, -48), (-13, -86)], 2.2, .5), ([(13, -20), (10, -46), (14, -84)], 2.2, .5)]


def polyline(X, Z, pts, width):
    """Closeness 0..1 of every pixel to a smooth line."""
    pts = np.array(pts, dtype=float)
    s = np.linspace(0, 1, len(pts))
    f = np.linspace(0, 1, 9 * len(pts))
    if len(pts) > 2:                               # Catmull-like rounding
        px, pz = np.interp(f, s, pts[:, 0]), np.interp(f, s, pts[:, 1])
        for _ in range(8):
            px[1:-1] = .25 * px[:-2] + .5 * px[1:-1] + .25 * px[2:]
            pz[1:-1] = .25 * pz[:-2] + .5 * pz[1:-1] + .25 * pz[2:]
    else:
        px, pz = np.interp(f, s, pts[:, 0]), np.interp(f, s, pts[:, 1])
    out = np.zeros_like(X)
    m = 5 * width
    box = (X > px.min() - m) & (X < px.max() + m) & (Z > pz.min() - m) & (Z < pz.max() + m)
    x, z = X[box], Z[box]
    best = np.zeros(len(x))
    for k in range(len(px) - 1):
        ax, az, bx, bz = px[k], pz[k], px[k + 1] - px[k], pz[k + 1] - pz[k]
        h = np.clip(((x - ax) * bx + (z - az) * bz) / (bx * bx + bz * bz), 0, 1)
        d2 = (x - ax - h * bx) ** 2 + (z - az - h * bz) ** 2
        g = (k + h) / (len(px) - 1)
        best = np.maximum(best, np.exp(-d2 / (width * width)) * np.minimum(1, 5 * np.minimum(g, 1 - g) + .1))
    out[box] = best
    return out


def skin_pictures():
    n = 2048
    v, q = np.mgrid[0:n, 0:n].astype(np.float32)
    v, q = v / (n - 1), q / (n - 1) * 2 - 1
    t, z = t_of(q), ZB + v * (TOP - ZB)
    w = np.interp(z, PZ, PC[0])
    x = w * np.sin(t)
    front = np.clip(np.cos(t), 0, 1)
    xm, zm, ax = np.where(np.cos(t) > 0, x * 1000, 999), z * 1000, np.abs(x)

    def g(xc, zc, a, h):
        return np.exp(-((ax - xc) / a) ** 2 - ((z - zc) / h) ** 2) * (front > 0)
    blotch, mid, fine = noise(n, 14, 21), noise(n, 60, 22), noise(n, 420, 23)
    pores = noise(n, 260, 24)
    c = np.ones((n, n, 3), np.float32) * np.array([190, 150, 129], np.float32)
    red = (.85 * g(0, NOSE_Z, .017, .017) + .55 * g(.016, NOSE_Z, .010, .010) + .55 * g(.044, .092, .020, .020) + .35 * g(0, .105, .010, .020)
           + .30 * g(0, .014, .022, .014) + .25 * g(0, .165, .040, .020) + .32 * np.exp(-((z + .085) / .035) ** 2) * front)
    red = np.clip(.52 * red * (1 + .30 * blotch + .15 * mid), 0, .8)
    c += red[..., None] * np.array([12, -31, -33])
    c += (.028 * blotch + .020 * mid + .022 * fine)[..., None] * np.array([150, 140, 130])
    veins = np.clip(1 - np.abs(noise(n, 95, 25)) * 9, 0, 1) * np.clip(red - .35, 0, 1)
    c += veins[..., None] * np.array([2, -34, -30])
    socket = .8 * g(.030, EYE_Z - .010, .017, .012) + .8 * g(.018, EYE_Z + .002, .009, .011) + .45 * g(.034, EYE_Z + .008, .016, .009)
    c += np.clip(socket, 0, 1)[..., None] * np.array([-40, -46, -34])
    c += (.5 * g(.050, .058, .016, .024))[..., None] * np.array([-22, -22, -18])
    spots = np.clip(noise(n, 34, 26) - 2.05, 0, 1) * fade((z - .12) / .04)
    c += spots[..., None] * np.array([-46, -44, -38])
    # creases
    h = np.zeros((n, n), np.float32)
    for pts, width, depth in CREASES + PAIRED + NECK:
        for side in ((1, -1) if (pts, width, depth) in PAIRED else (1,)):
            wob = .45 * np.sin(xm * .33 + zm * .11 + pts[0][0]) + .5 * np.sin(xm * .11 + pts[0][1])
            near = polyline(xm * side, zm + wob, pts, width)
            wide = polyline(xm * side, zm + wob, pts, width * 3.2)
            h += depth * (-.00050 * near + .00022 * wide)
            c -= (depth * near)[..., None] * np.array([25, 27, 25]) + (depth * wide)[..., None] * np.array([8, 10, 9])
    # shade where light does not reach: nostrils, lip line, under the jaw
    dark = 1.0 * g(.0085, NOSE_Z - .0128, .0038, .0022) + .55 * g(0, MOUTH_Z, .024, .0016)
    c = c * (1 - .80 * np.clip(dark, 0, 1))[..., None]
    under = fade((-.010 - z) / .022) * fade((z + .075) / .05) * front
    c *= (1 - .20 * under)[..., None]
    lips = np.exp(-(ax / .021) ** 4) * np.exp(-((z - .0410) / .0042) ** 2) * (front > 0)
    c = c * (1 - .7 * lips[..., None]) + .7 * lips[..., None] * np.array([164, 104, 94])
    lid = np.exp(-((ax - EYE_X) / .0155) ** 4)
    lo, up, _ = lids(x)
    rim = lid * (np.exp(-((z - EYE_Z - up) / .0011) ** 2) + .55 * np.exp(-((z - EYE_Z - lo) / .0010) ** 2)) * (front > 0)
    c -= np.clip(rim, 0, 1)[..., None] * np.array([92, 88, 78])
    # stubble: a grey-blue cast and single short hairs, half of them white
    a = np.abs(t)
    beard = fade((.066 - z - .34 * np.clip(.036 - ax, 0, 1)) / .020 + .15) * fade((z + .062) / .030) * fade((1.66 - a) / .55)
    beard = np.maximum(beard, g(.010, .058, .030, .010))
    beard = np.maximum(beard, fade((a - 1.02) / .10) * fade((1.40 - a) / .10) * fade((.120 - z) / .03) * fade((z + .02) / .03) * (np.cos(t) > 0))
    beard *= np.clip(.86 + .16 * mid, 0, 1.2)
    c = c * (1 - .30 * beard[..., None]) + .30 * beard[..., None] * np.array([128, 122, 120])
    rng = np.random.default_rng(31)
    hair_layer, light_layer = np.zeros((n, n), np.float32), np.zeros((n, n), np.float32)
    count = 52000
    cx, cy = rng.integers(8, n - 8, count), rng.integers(8, n - 8, count)
    keep = rng.random(count) < beard[cy, cx]
    cx, cy = cx[keep], cy[keep]
    white = rng.random(len(cx)) < .52
    lean = rng.uniform(-1.0, 1.0, len(cx))
    for step in range(7):
        ix, iy = (cx + lean * step * .6).astype(int), cy - step
        fw = 1 - step / 9
        np.maximum.at(light_layer, (iy[white], ix[white]), fw)
        np.maximum.at(hair_layer, (iy[~white], ix[~white]), fw)
    c = c * (1 - .72 * hair_layer[..., None]) + .72 * hair_layer[..., None] * np.array([58, 48, 42])
    c = c * (1 - .62 * light_layer[..., None]) + .62 * light_layer[..., None] * np.array([206, 200, 194])
    # scalp under the hair
    s = fade((z - hairline(a) + .002) / .012)[..., None]
    c = c * (1 - s) + s * (np.array([104, 92, 82]) * (1 + .14 * noise(n, 120, 27, (1, 6)))[..., None])
    h += .000028 * pores * (1 - .5 * s[..., 0]) + .000018 * fine + .00007 * (hair_layer + light_layer)
    du = w * pi * (Q_IN + 3 * Q_OUT * q * q) * 2 / n
    return picture("HenasSkin", c), normals("HenasSkinN", h, np.maximum(du, 1e-5), (TOP - ZB) / n, (True, False))


def hand_pictures():
    """v 0...5 wrist to knuckles, .5..1 knuckle to finger tip; u 0 and 1 on the palm, .5 on the back of the hand."""
    n = 512
    v, u = np.mgrid[0:n, 0:n] / n
    back = np.exp(-((u - .5) / .24) ** 4)
    c = np.ones((n, n, 3)) * np.array([190, 146, 124.])
    c += (1 - back)[..., None] * np.array([10, -4, -6.])
    c += (5 * noise(n, 12, 41) + 3.5 * noise(n, 90, 42))[..., None]
    h = .00005 * noise(n, 120, 43)
    finger = v > .5
    k_of = lambda at: at * 17
    f = (v - .5) * 2
    for at, amp in ((.0, .8), (.47, 1.0), (.75, .75)):
        band = np.exp(-((f - at) / .055) ** 2) * finger
        c += (amp * band)[..., None] * np.array([1, -8, -7.])
        for o in (-.035, -.012, .012, .035):
            line = np.exp(-((f - at - o - .004 * np.sin(u * 13 + k_of(at))) / .0050) ** 2) * finger * amp
            c -= line[..., None] * np.array([20, 17, 15.])
            h -= .00013 * line
    palm = ~finger
    for k, (a, b) in enumerate(((.38, .30), (.47, .45), (.54, .57), (.62, .70))):      # tendons and veins on the back
        cx = a + (b - a) * v * 2
        ten = np.exp(-((u - cx) / .016) ** 2) * palm * fade((v - .08) / .1)
        h += .0007 * ten
        c += ten[..., None] * np.array([10, 8, 6.])
        vx = cx + .045 + .018 * np.sin(v * 26 + k * 2)
        vein = np.exp(-((u - vx) / .010) ** 2) * palm * back
        h += .0006 * vein
        c += vein[..., None] * np.array([-22, -14, -4.])
    spots = np.clip(noise(n, 26, 44) - 1.9, 0, 1) * back * palm
    c += spots[..., None] * np.array([-44, -44, -38.])
    return picture("HenasHand", c), normals("HenasHandN", h, .19 / n, .19 / n)


def ear(mesh):
    """His left ear, a little large."""
    p, uv = [], []
    for j in range(29):
        h = j / 14 - 1
        for i in range(40):
            a = i * pi / 20
            r = (1 - .997 * h * h) ** .48
            w = r * cos(a)
            relief = .0100 * r * sin(a)
            if relief > 0:
                relief -= .0036 * math.exp(-((w + .25) / .44) ** 2 - (h / .55) ** 2)
                relief += .0032 * math.exp(-((w - .18) / .21) ** 2 - ((h - .16) / .44) ** 2)
                relief += .0046 * math.exp(-((w * w + h * h - .73) / .18) ** 2) * float(fade((h + .62) / .28))
            p.append((.0700 + .006 * h + .007 * w + .94 * relief, .004 + .006 * h + .0165 * w - .58 * relief, .098 + .038 * h))
    p = np.array(p).reshape(29, 40, 3)
    # skin beside the nose is the reddest plain patch of the picture
    uv = np.zeros((29, 41, 2))
    uv[..., 0] = .632 + .010 * np.linspace(-1, 1, 41)[None, :]
    uv[..., 1] = (.092 - ZB) / (TOP - ZB) + .012 * np.linspace(-1, 1, 29)[:, None]
    mesh.grid(p + HEAD_AT, "Skin", {"head": 1}, uv, True, flip=True)


def eye(mesh):
    """The front of the ball, looking along -Y."""
    m, n = 16, 28
    a = np.linspace(1.45, .02, m)
    f = np.linspace(-pi, pi, n, endpoint=False)
    bulge = EYE_R + .0007 * np.clip(1 - (a / .52) ** 2, 0, 1) ** .7
    p = np.stack([bulge[:, None] * np.sin(a)[:, None] * np.sin(f), np.repeat((-bulge * np.cos(a))[:, None], n, 1),
                  -bulge[:, None] * np.sin(a)[:, None] * np.cos(f)], 2)
    uv = np.zeros((m, n + 1, 2))
    ring = np.linspace(-pi, pi, n + 1)
    uv[..., 0] = .5 + .5 * np.sin(a)[:, None] * np.sin(ring)
    uv[..., 1] = .5 - .5 * np.sin(a)[:, None] * np.cos(ring)
    mesh.grid(p + HEAD_AT + [EYE_X, EYE_Y, EYE_Z], "Eye", {"eye_l": 1}, uv, True, (False, True))


# ---------------------------------------------------------------- hair made of tapered locks
def outside(p, gap):
    """Keep a point of a lock clear of the head."""
    x, y, z = p
    zz = min(max(z, ZB), .205)
    if z > .150:                                   # the dome as an ellipsoid
        c, r = np.array([0, .0055, .150]), np.array([.0765, .1000, .0980]) + gap
        q = (p - c) / r
        k = math.sqrt(q.dot(q))
        return c + (p - c) / k if k < 1 else p
    w, yc, d = [float(a) for a in dims(zz)]
    if zz < .02:
        w, d = w + .002, d + .002
    k = math.hypot(x / (w + gap), (y - yc) / (d + gap))
    return np.array([x / k, yc + (y - yc) / k, z]) if 1e-6 < k < 1 else p


def outward(p):
    q = np.array([p[0] / .0765 ** 2, (p[1] - .005) / .100 ** 2, max(-.25, (p[2] - .125)) / .118 ** 2])
    return q / np.linalg.norm(q)


def lock(mesh, root, direction, length, width, gap, lift=.3, pull=.5, flare=0.0, curl=0.0, hue=1, steps=6, belly=.30, clear=True, hang=0.0):
    p = np.array(root, dtype=float)
    n0 = outward(p)
    d = np.array(direction, dtype=float)
    d = d - n0 * d.dot(n0) * .8 + n0 * lift
    d /= np.linalg.norm(d)
    if clear and d.dot(n0) > .55:                  # never straight up like a quill
        side = np.cross(n0, [0, 1, .2])
        d = d - n0 * d.dot(n0)
        d = d / np.linalg.norm(d) if np.linalg.norm(d) > .15 else side / np.linalg.norm(side) * math.copysign(1, p[0] - .012)
        d = d * .87 + n0 * .5
    if hang:
        d[2] = min(d[2], -hang)
        d /= np.linalg.norm(d)
    seg = length / steps
    phase = rnd.uniform(0, 6.28)
    pts = [p]
    for k in range(steps):
        f = (k + 1) / steps
        n = outward(p)
        side = np.cross(d, n)
        d = d + np.array([0, 0, -pull * seg * 14]) + n * flare * f * seg * 26 + side * curl * sin(phase + f * 5) * seg * 20
        d /= np.linalg.norm(d)
        p = p + d * seg
        if clear:
            p = outside(p, gap * min(1, .35 + f))
        pts.append(p)
    pts = np.array(pts)
    if clear and root[2] > .16 and pts[:, 2].max() - root[2] > .020:
        return                                     # a quill on the crown
    tan = np.gradient(pts, axis=0)
    v, nr = [], []
    for k, (c, q) in enumerate(zip(pts, tan)):
        f = k / steps
        q = q / max(1e-9, np.linalg.norm(q))
        n = outward(c)
        b = np.cross(q, n)
        b /= max(1e-6, np.linalg.norm(b))
        up = np.cross(b, q)
        half = width * .5 * (.55 + .9 * f if f < .5 else 1.0) * max(.06, 1 - max(0., (f - .35) / .65) ** 1.6)
        for e in (-1, 0, 1):
            v.append(c + b * half * e + up * half * (belly * (1 - abs(e)) - .25 * abs(e)))
            m = up + b * e * .75 + n * .5
            nr.append(m / np.linalg.norm(m))
    u0 = (hue + rnd.uniform(.03, .80)) / 4
    du = min(.045, width * 9)
    faces, uv = [], []
    for k in range(steps):
        for e in range(2):
            a = 3 * k + e
            faces.append((a, a + 1, a + 4, a + 3))
            uv.append(((u0 + e * du / 2, k / steps), (u0 + (e + 1) * du / 2, k / steps),
                       (u0 + (e + 1) * du / 2, (k + 1) / steps), (u0 + e * du / 2, (k + 1) / steps)))
    mesh.add(np.array(v) + HEAD_AT, faces, uv, "Hair", {"head": 1}, np.array(nr))


def hue_of(share):
    """Mostly greys with some of the old brown left."""
    r = rnd.random()
    return 0 if r < share[0] else 1 if r < share[1] else 2 if r < share[2] else 3


def build_hair(mesh):
    # roots spread evenly over the scalp
    zs = np.linspace(-.004, TOP - .001, 160)
    w, _, d = dims(zs)
    area = (w + d) * np.hypot(np.gradient(zs), np.gradient(w))
    share = np.cumsum(area) / area.sum()

    def scalp(low=-1.0, high=9.0, ragged=.004):
        while True:
            t = rnd.uniform(-pi, pi)
            z = float(np.interp(rnd.random(), share, zs))
            if low < z < high and z > hairline(abs(t)) + ragged * (.5 + sin(t * 23) * .5) + .001:
                x, y = scalp_point(np.array(t), np.array(z))
                return t, z, np.array([float(x), float(y), z])

    def flow(t, z, x):
        """Parted a little to his left; from there the hair falls to both sides and back."""
        a, s = abs(t), math.copysign(1, x)
        top = float(fade((z - .178) / .040))
        rear = float(fade((a - 1.75) / .8))
        side = 1 if x > .012 else -1
        d = np.array([side * .80, .42 + .35 * rear, .10]) * top
        return d + np.array([.10 * s, .50 * (1 - rear), -.86]) * (1 - top), top, rear
    grey = (.30, .74, .95)
    for k in range(2300):                          # the thick coat, lying on the head
        t, z, p = scalp()
        d, top, rear = flow(t, z, p[0])
        d = d + np.array([rnd.gauss(0, .20), rnd.gauss(0, .20), rnd.gauss(0, .12)])
        length = rnd.uniform(.050, .080) + .020 * top
        lock(mesh, p, d, length, rnd.uniform(.0024, .0056), rnd.uniform(.0015, .0085) + .003 * top, rnd.uniform(.02, .16) + .08 * top, .30,
             rnd.uniform(-.25, .05), rnd.uniform(-1.1, 1.1), hue_of(grey), 6)
    for k in range(420):                           # loose upper layer, untidy, still following the coat
        t, z, p = scalp(.13)
        d, top, rear = flow(t, z, p[0])
        d = d + np.array([rnd.gauss(0, .40), rnd.gauss(0, .40), 0])
        lock(mesh, p, d, rnd.uniform(.055, .095), rnd.uniform(.0011, .0028), rnd.uniform(.008, .016), rnd.uniform(.15, .40), .45,
             rnd.uniform(-.15, .20), rnd.uniform(-1.6, 1.6), hue_of((.46, .84, .97)), 8)
    for k in range(210):                           # the front falls to both sides over the high forehead
        t = rnd.uniform(-.85, .85)
        z = float(hairline(abs(t))) + rnd.uniform(-.002, .016)
        x, y = scalp_point(np.array(t), np.array(z))
        side = 1 if float(x) > .012 else -1
        d = np.array([side * .9, rnd.uniform(-.35, .25), rnd.uniform(-.20, .05)])
        lock(mesh, (float(x), float(y), z), d, rnd.uniform(.045, .080), rnd.uniform(.0016, .0040), rnd.uniform(.003, .010), rnd.uniform(.20, .55), .50,
             rnd.uniform(-.1, .12), rnd.uniform(-1.1, 1.1), hue_of((.26, .70, .94)), 8)
    for s in (-1, 1):                              # wings: swept back over the ears, the ends turn out
        for clump in range(17):
            t0, z0 = s * rnd.uniform(1.10, 2.10), rnd.uniform(.105, .180)
            z0 = max(z0, float(hairline(abs(t0))) + .012)
            d0 = np.array([s * .30, .55 + rnd.uniform(-.25, .25), -.55 + rnd.uniform(-.25, .25)])
            long, turn, wave = rnd.uniform(.060, .088), rnd.uniform(.35, .95), rnd.uniform(-.8, .8)
            for k in range(15):
                t, z = t0 + rnd.gauss(0, .055), z0 + rnd.gauss(0, .0045)
                x, y = scalp_point(np.array(t), np.array(z))
                lock(mesh, (float(x), float(y), z), d0 + np.array([rnd.gauss(0, .06) for _ in range(3)]), long * rnd.uniform(.8, 1.1), rnd.uniform(.0014, .0036),
                     rnd.uniform(.007, .013), rnd.uniform(.10, .30), .20, turn * rnd.uniform(.8, 1.2), wave + rnd.uniform(-.2, .2), hue_of((.36, .78, .96)), 8)
    for k in range(260):                           # long at the nape, over the collar
        t = rnd.choice((-1, 1)) * rnd.uniform(1.95, pi)
        z = float(hairline(abs(t))) + rnd.uniform(.003, .045)
        x, y = scalp_point(np.array(t), np.array(z))
        d = np.array([rnd.uniform(-.25, .25), .15, -.95])
        lock(mesh, (float(x), float(y), z), d, rnd.uniform(.035, .060), rnd.uniform(.0025, .0060), rnd.uniform(.003, .009), .15, .4,
             rnd.uniform(.0, .45), rnd.uniform(-.6, .6), hue_of(grey), 7)

    def on_face(x, z):
        w = float(dims(z)[0])
        t = math.asin(max(-.99, min(.99, x / w)))
        return np.array([x, float(face_point(np.array(t), np.array(z))[1]), z])
    for s in (-1, 1):
        for k in range(230):                       # brows: bushy, long hairs at the outer end
            f = rnd.random()
            x = .0100 + .0370 * f
            z = EYE_Z + .0165 + .0075 * sin(f * 2.3) - .0045 * f * f + rnd.gauss(0, .0021)
            d = np.array([s * (.55 + .4 * f), -.35, .75 - 1.15 * f + rnd.uniform(-.3, .3)])
            lock(mesh, on_face(s * x, z), d, rnd.uniform(.009, .0165), rnd.uniform(.0007, .0013), 0, rnd.uniform(.35, .8), .7, 0, rnd.uniform(-1, 1),
                 hue_of((.08, .42, .80)), 3, .3, False)
        for k in range(620):                       # moustache: hangs over the lip and past the corners of the mouth
            f = rnd.random() ** .85
            x = .0012 + .0335 * f
            z = .0655 - .0115 * f ** 1.6 - rnd.uniform(0, .0125) * (1 - .35 * f)
            d = np.array([s * (.16 + .62 * f), -.42, -.86])
            long = rnd.uniform(.012, .018) + .012 * f
            depth = (.0655 - z) / .0125
            lock(mesh, on_face(s * x, z), d, long, rnd.uniform(.0010, .0021), 0, rnd.uniform(.55, 1.15) - .35 * depth, 1.5, 0, rnd.uniform(-.8, .8),
                 hue_of((.05, .26, .72)), 5, .3, False, .55)


# ---------------------------------------------------------------- clothes
def torso_w(p):
    z, ax = p[:, 2], np.abs(p[:, 0])
    up = fade((z - 1.00) / .17)
    arm = .55 * fade((ax - .135) / .07) * fade((z - 1.42) / .10) * fade((1.70 - z) / .06)
    left = p[:, 0] > 0
    leg = .88 * fade((1.045 - z) / .13) * (1 - up)       # the hem goes with the thighs, or they would come through it
    side = fade(.5 + p[:, 0] / .22)
    return {"hips": 1 - up - leg, "torso": up * (1 - arm), "shoulder_l": up * arm * left, "shoulder_r": up * arm * ~left,
            "hip_l": leg * side, "hip_r": leg * (1 - side)}


TORSO = refine([(.895, 0, .004, .182, .136), (.945, 0, .003, .184, .136), (1.00, 0, .002, .180, .134), (1.08, 0, -.001, .166, .120),
                (1.17, 0, -.004, .160, .111), (1.27, 0, -.005, .167, .116), (1.37, 0, -.004, .176, .120), (1.45, 0, .000, .180, .118),
                (1.52, 0, .007, .182, .110), (1.57, 0, .012, .178, .100), (1.600, 0, .016, .162, .089), (1.625, 0, .019, .134, .078),
                (1.645, 0, .021, .104, .069), (1.662, 0, .022, .070, .056), (1.680, 0, .024, .044, .040)], .013)
FOLD = drape(5, .0042)
V_BOTTOM = 1.335


def on_torso(x, z, off=0.0):
    """A point on the front of the cardigan, `off` metres out."""
    _, xc, yc, w, d = [float(np.interp(z, TORSO[:, 0], TORSO[:, k])) for k in range(5)]
    s = max(-.985, min(.985, math.copysign(abs(x / w) ** (1 / .92), x)))
    t = math.asin(s)
    k = float(FOLD(t, z)) + off
    return np.array([(w + k) * math.copysign(abs(sin(t)) ** .92, x), yc - (d + k) * cos(t) ** .92, z])


def build_torso(m):
    loft(m, "Knit", TORSO, torso_w, 72, 4, CABLE[1], .92, FOLD)
    hem = [(.872, 0, .004, .180, .135), (.880, 0, .004, .1855, .1400), (.905, 0, .004, .1865, .1405), (.930, 0, .003, .1870, .1395), (.942, 0, .003, .1835, .1355)]
    loft(m, "Rib", hem, torso_w, 72, 38, .028, .92, lambda t, z: FOLD(t, z) * .8)
    # the button band: a thick ribbed strip down the front
    zs = np.linspace(.874, V_BOTTOM + .03, 36)
    prof = [(-.026, -.002), (-.0245, .0065), (-.012, .0085), (0, .0088), (.012, .0085), (.0245, .0065), (.026, -.002)]
    p = np.array([[on_torso(x + .004, z, o + .002) for x, o in prof] for z in zs])
    uv = np.stack(np.broadcast_arrays(np.linspace(0, 1.9, len(prof))[None, :], ((zs - .87) / .028)[:, None]), 2)
    m.grid(p, "Rib", torso_w, uv)
    for k in range(5):
        c = on_torso(.004, .915 + .098 * k, .0125)
        w = {a: float(b[0]) for a, b in torso_w(c[None, :]).items()}
        m.ball(c, (.0125, .0048, .0125), "Button", w, 14, 7)
        m.ball(c - [0, .0030, 0], (.0085, .0030, .0085), "ButtonDark", w, 12, 5)
    # the shirt in the open neck, with its placket
    rows = []
    for z in np.linspace(V_BOTTOM - .01, 1.665, 26):
        half = .012 + .072 * fade((z - V_BOTTOM) / .30)
        rows.append([on_torso(half * f, z, .0045 + .004 * (1 - f * f)) for f in np.linspace(-1, 1, 15)])
    rows = np.array(rows)
    m.grid(rows, "Shirt", torso_w, np.stack([rows[..., 0] / .04, rows[..., 2] / .04], 2))
    zs = np.linspace(V_BOTTOM - .005, 1.655, 20)
    p = np.array([[on_torso(x, z, .0088 + o) for x, o in ((-.016, 0), (-.0145, .0028), (.0145, .0028), (.016, 0))] for z in zs])
    m.grid(p, "Shirt", torso_w, np.stack([p[..., 0] / .04 + .1, p[..., 2] / .04], 2))
    for z in (1.40, 1.485, 1.565):
        m.ball(on_torso(0, z, .0128), (.0052, .0022, .0052), "Pearl", {"torso": 1}, 10, 5)
    # shirt collar: a band round the neck and two points
    ring = np.linspace(.30, 2 * pi - .30, 40)
    p = np.array([[((.0640 + g) * sin(a), .021 - (.0660 + g) * cos(a), z - .016 * max(0, cos(a)) + .008 * max(0, -cos(a))) for a in ring]
                  for z, g in ((1.655, .004), (1.690, .001), (1.700, .0035), (1.694, .0075), (1.660, .0135))])
    m.grid(p, "Shirt", {"torso": 1}, np.stack([np.broadcast_to(ring * 1.7, p.shape[:2]), p[..., 2] / .04], 2), flip=False)
    mark = m.mark()
    a, b, c, d = np.array([.016, -.048, 1.682]), on_torso(.044, 1.578, .016), on_torso(.080, 1.628, .014), np.array([.058, -.008, 1.695])
    mid = (a + b + c + d) / 4 + [0, -.006, .002]
    q = np.array([a, b, c, d, mid])
    m.add(q, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], [[(q[k][0] / .04, q[k][2] / .04) for k in f] for f in [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)]],
          "Shirt", {"torso": 1})
    m.mirror(mark)
    shawl(m)


def shawl(m):
    """The thick shawl collar: from the last button up both sides of the opening and round the back of the neck."""
    line = []                                      # centre, direction away from the neck, up from the cloth
    for f in np.linspace(0, 1, 26):                # his left side
        z = V_BOTTOM - .012 + .300 * f
        x = .010 + .088 * float(fade(f * .92))
        line.append((on_torso(x, z, .010 + .006 * f), f * .62))
    c0 = line[-1][0]
    for f in np.linspace(.08, 1, 17):              # over the shoulder and behind the neck
        a = pi * (.46 + .54 * f)
        c1 = np.array([.092 * sin(a), .024 - .083 * cos(a) + .006, 1.634 + .046 * float(fade(f * 1.6))])
        k = float(fade(f / .30))
        line.append((c0 * (1 - k) + c1 * k if k < 1 else c1, .62 + .38 * f))
    left = np.array([c for c, _ in line])
    along = np.array([f for _, f in line])
    path = np.concatenate([left, (left * [-1, 1, 1])[::-1][1:]])
    s = np.concatenate([along, (2 - along)[::-1][1:]])
    for _ in range(4):
        path[1:-1] = .25 * path[:-2] + .5 * path[1:-1] + .25 * path[2:]
    tan = np.gradient(path, axis=0)
    tan /= np.linalg.norm(tan, axis=1)[:, None]
    n = 18
    ang = 2 * pi * np.arange(n) / n
    p = np.zeros((len(path), n, 3))
    for j, (c, d) in enumerate(zip(path, tan)):
        f = s[j] if s[j] <= 1 else 2 - s[j]
        axis = np.array([0, .022, c[2]])
        normal = c - axis
        normal = normal - d * normal.dot(d)
        normal /= np.linalg.norm(normal)
        behind = float(fade((f - .62) / .22))
        normal = normal * (1 - .30 * behind) + np.array([0, 0, .62]) * behind + np.array([0, 0, .10]) * (1 - behind)
        normal -= d * normal.dot(d)
        normal /= np.linalg.norm(normal)
        out = np.cross(d, normal)                  # away from the neck on both sides
        half = (.008 + .034 * float(fade(f / .22))) * (1 + .10 * behind)
        thick = .0070 + .0065 * float(fade(f / .3)) + .003 * behind
        ca, sa = np.cos(ang), np.sin(ang)
        roll = .010 * float(fade(f / .3))
        p[j] = c + np.outer(np.sign(ca) * np.abs(ca) ** .8 * half, out) + np.outer(sa * thick + roll * (1 - ca ** 2) * (sa > 0) - .010 * np.clip(ca, 0, 1) ** 2, normal)
    dist = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    uv = np.stack(np.broadcast_arrays((dist / .028)[:, None], np.linspace(0, 7, n + 1)[None, :]), 2)[..., ::-1]
    m.grid(p, "Rib", torso_w, uv, True, (True, True), flip=True)


def sleeve_w(p):
    z, x = p[:, 2], p[:, 0]
    e = fade((ELBOW[2] + .060 - z) / .120)
    t = .45 * fade((.182 - x) / .05) * fade((z - 1.44) / .07)
    h = .55 * fade((WRIST[2] + .035 - z) / .05)
    return {"torso": t, "shoulder_l": (1 - e) * (1 - t), "elbow_l": e * (1 - h), "hand_l": e * h}


def build_arm(m):
    def centre(z):
        a = np.interp(z, [WRIST[2], ELBOW[2], SHOULDER[2]], [WRIST[0], ELBOW[0], SHOULDER[0]])
        b = np.interp(z, [WRIST[2], ELBOW[2], SHOULDER[2]], [WRIST[1], ELBOW[1], SHOULDER[1]])
        return a, b
    raw = [(.978, .0455, .0475), (1.00, .0500, .0520), (1.06, .0505, .0535), (1.14, .0530, .0570), (1.20, .0555, .0600), (1.24, .0560, .0605),
           (1.30, .0560, .0610), (1.38, .0580, .0640), (1.46, .0605, .0680), (1.53, .0610, .0715), (1.565, .0580, .0700), (1.590, .0500, .0640),
           (1.608, .0390, .0530), (1.620, .0250, .0360), (1.625, .0060, .0090)]
    rows = refine([(z, centre(z)[0] - .030 * float(fade((z - 1.56) / .065)), centre(z)[1], w, d) for z, w, d in raw], .012)
    f = drape(9, .0050, ((1, 60), (2, 85), (3, 48), (2, 120)))
    bunch = lambda t, z: f(t, z) * (.55 + 1.2 * np.exp(-((z - ELBOW[2]) / .06) ** 2) + .9 * np.exp(-((z - 1.02) / .04) ** 2)) * fade((1.62 - z) / .05)
    loft(m, "Knit", rows, sleeve_w, 34, 2, CABLE[1], 1.0, bunch, (False, True))
    cuff = [(.930, .0365, .0400), (.934, .0400, .0430), (.955, .0412, .0440), (.980, .0418, .0448), (.990, .0390, .0420)]
    loft(m, "Rib", [(z, *centre(z), w, d) for z, w, d in cuff], sleeve_w, 34, 11, .028)
    loft(m, "Shirt", [(.9235, *centre(.9235), .0330, .0365), (.9245, *centre(.9245), .0350, .0385), (.95, *centre(.95), .0355, .0390)], sleeve_w, 28, 5, .04, flip=False)


def build_hand(m):
    W = WRIST
    def rel(rows):
        return [(W[2] + z, W[0] + x, W[1] + y, w, d) for z, x, y, w, d in rows]

    def palm_w(p):
        h = fade((W[2] + .012 - p[:, 2]) / .045)
        return {"elbow_l": 1 - h, "hand_l": h}
    # wrist and palm: bony, broad at the knuckles
    rows = refine(rel([(-.121, -.002, .002, .0070, .0250), (-.117, -.002, .001, .0110, .0385), (-.108, -.001, .000, .0135, .0425), (-.090, .000, -.001, .0145, .0430),
                       (-.065, .000, -.003, .0160, .0405), (-.040, .000, -.002, .0175, .0350), (-.018, .000, .000, .0185, .0300),
                       (.005, .000, .000, .0190, .0268), (.050, .000, .000, .0215, .0285)]), .006)
    n = 32
    t = np.linspace(-pi, pi, n, endpoint=False)
    s, c = np.sin(t), np.cos(t)
    knuckle = sum(np.exp(-((-c - y / .043) / .16) ** 2) for y, *_ in FINGERS)
    push = .0032 * np.exp(-((rows[:, 0:1] - W[2] + .104) / .011) ** 2) * knuckle * (s > 0)
    p = np.stack([rows[:, 1:2] + (rows[:, 3:4] + push) * np.sign(s) * np.abs(s) ** .8, rows[:, 2:3] - rows[:, 4:5] * np.sign(c) * np.abs(c) ** .9,
                  np.repeat(rows[:, 0:1], n, 1)], 2)
    u = np.linspace(-pi, pi, n + 1)
    uv = np.zeros((len(rows), n + 1, 2))
    uv[..., 0] = np.where(np.sin(u) >= 0, .5 - .25 * np.cos(u), np.where(u < -pi / 2, .75 + .25 * (1 + np.cos(u)), .25 * np.cos(u)))
    uv[:, 0, 0] = uv[:, -1, 0] = .75
    uv[..., 1] = (.5 * np.clip((W[2] + .02 - rows[:, 0]) / .14, 0, .98))[:, None]
    m.grid(p, "Hand", palm_w, uv, True, (True, False))
    m.ball(W + [-.010, -.024, -.050], (.0150, .0170, .0330), "HandPlain", {"hand_l": 1}, 14, 9)           # ball of the thumb

    def finger(pts, radii, joints, bones, nail_at):
        """A finger round a line of points; joints: distances along it where the bones meet."""
        pts, radii = np.array(pts), np.array(radii)
        s0 = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
        s1 = np.linspace(0, s0[-1], 26)
        q = np.stack([np.interp(s1, s0, pts[:, k]) for k in range(3)], 1)
        r = np.interp(s1, s0, radii)
        for j in joints[1:]:
            r = r + .0010 * np.exp(-((s1 - j) / .006) ** 2)
        tan = np.gradient(q, axis=0)
        tan /= np.linalg.norm(tan, axis=1)[:, None]
        k = 14
        a = np.linspace(-pi, pi, k, endpoint=False)
        g = np.zeros((26, k, 3))
        for j in range(26):
            back = nail_at - tan[j] * nail_at.dot(tan[j])
            back /= np.linalg.norm(back)
            side = np.cross(tan[j], back)
            tip = min(1, (s1[-1] - s1[j]) / r[j])
            rr = r[j] * math.sqrt(max(.02, 1 - (1 - tip) ** 2))
            g[j] = q[j] + rr * (np.outer(np.cos(a), back) * .92 + np.outer(np.sin(a), side))
        uv = np.stack(np.broadcast_arrays(np.linspace(0, 1, k + 1)[None, :], (.5 + .49 * s1 / s1[-1])[:, None]), 2)
        ws = {}
        step = [fade((s1 - j + .006) / .012) for j in joints[1:]] + [np.zeros(26)]
        rest = np.ones(26)
        for b, nxt in zip(bones, step):
            ws[b] = np.repeat(rest * (1 - nxt), k)
            rest = rest * nxt
        root = np.repeat(fade((s1 - joints[0] + .010) / .014), k)
        ws = {b: x * root for b, x in ws.items()}
        ws["hand_l"] = 1 - root
        m.grid(g, "Hand", ws, uv, True, (False, True))
        c = q[-1] - tan[-1] * .0088                 # the nail
        back = nail_at - tan[-1] * nail_at.dot(tan[-1])
        back /= np.linalg.norm(back)
        side = np.cross(tan[-1], back)
        plate = np.array([[c + tan[-1] * (.0062 * e) + side * (r[-1] * .74 * h * (1 - .12 * max(0, e))) + back * (r[-1] * (.93 - .42 * h * h) - .0011 * max(0, e) ** 2)
                           for h in np.linspace(-1, 1, 7)] for e in np.linspace(-1, 1, 5)])
        m.grid(plate, "Nail", {bones[-1]: 1}, np.zeros((5, 7, 2)))
    for k, (y, z, r, length) in enumerate(FINGERS):
        a = W + [0, y * .92, z + .020]
        b = W + [0, y, z]
        d = lambda f: W + np.array([-.004 * f * 1.35, y + (y * .02) * f, z - length * f])
        finger([a, b, d(.47), d(.75), d(1.0)], [r * .95, r * 1.02, r * .95, r * .88, r * .80], [.020, .020 + .47 * length, .020 + .75 * length],
               ["f%d%s_l" % (k + 1, c) for c in "abc"], np.array([1, 0, 0.]))
    a, b, c = THUMB
    d0, d1 = np.linalg.norm(b - a), np.linalg.norm(c - b)
    finger([W + a + [0, .010, .012], W + a, W + b, W + c], [.0125, .0135, .0118, .0096], [.0157, .0157 + d0], ["ta_l", "tb_l"], np.array([.55, -.80, 0]))


def build_legs(m):
    def legs_w(p):
        z, x = p[:, 2], p[:, 0]
        h = fade((1.045 - z) / .13)
        k = fade((KNEE[2] + .065 - z) / .130)
        side = np.clip(.5 + x / .05, 0, 1)
        return {"hips": 1 - h, "hip_l": h * (1 - k) * side, "hip_r": h * (1 - k) * (1 - side), "knee_l": k}

    def warp(v):
        f, g = drape(21, .0040, ((2, 34), (3, 52), (1, 70), (4, 25))), drape(22, .0075, ((2, 95), (1, 130), (3, 70), (2, 150)))
        return lambda t, z: f(t, z) * .8 * fade((.99 - z) / .10) + g(t, z) * (np.exp(-((z - KNEE[2]) / .07) ** 2) + .8 * np.exp(-((z - .22) / .04) ** 2) * fade((z - .155) / .03)) + .0050 * np.exp(-((np.abs(np.abs(t)) / .10)) ** 2) * (z < .95)
    loft(m, "Trousers", refine([(.905, 0, .006, .050, .060), (.925, 0, .005, .110, .100), (.95, 0, .003, .146, .106), (.99, 0, .001, .152, .108), (1.06, 0, 0, .146, .102), (1.12, 0, 0, .136, .094)], .012),
         lambda p: {"hips": 1}, 48, 12, .06, .95)
    mark = m.mark()
    leg = [(.150, .092, .016, .0690, .0860), (.165, .092, .015, .0700, .0870), (.22, .092, .013, .0690, .0830), (.32, .091, .012, .0680, .0790), (.44, .090, .006, .0690, .0780),
           (.52, .090, -.002, .0690, .0760), (.555, .090, -.005, .0685, .0755), (.60, .090, -.004, .0700, .0780), (.72, .089, .000, .0760, .0880), (.85, .088, .003, .0830, .0960),
           (.91, .087, -.004, .0800, .0850), (1.00, .084, -.006, .0700, .0780), (1.03, .084, .004, .0600, .0880), (1.045, .082, .004, .0300, .0500)]
    loft(m, "Trousers", refine(leg, .011), legs_w, 40, 8, .06, 1.0, warp(0), (False, True))
    loft(m, "TrouserLining", [(.1502, .092, .016, .0680, .0850), (.160, .092, .016, .0610, .0760), (.20, .092, .014, .0500, .0600)], {"knee_l": 1}, 28, flip=True)

    def foot_w(p):
        k = fade((.155 - p[:, 2]) / .07)
        return {"knee_l": 1 - k, "foot_l": k}
    loft(m, "Sock", refine([(.055, .092, .010, .0400, .0560), (.09, .092, .015, .0385, .0500), (.13, .092, .020, .0385, .0450), (.19, .092, .022, .0430, .0480), (.24, .092, .022, .048, .053)], .010),
         foot_w, 28, 9, .028, 1.0, drape(3, .0018, ((1, 160), (2, 210), (1, 90), (3, 60))))
    # polished black shoes, a stage pair
    F = FOOT
    def last(rows, name, n=44, caps=(False, False)):
        rows = np.array([(F[2] + z, F[0], F[1] + y, w, d) for z, y, w, d in rows])
        t = np.linspace(-pi, pi, n, endpoint=False)
        s, c = np.sin(t), np.cos(t)
        x = rows[:, 3:4] * s * (1 + .09 * c - .15 * np.clip(-c, 0, 1))
        p = np.stack([rows[:, 1:2] + x + .008 * c * np.clip(c, 0, 1), rows[:, 2:3] - rows[:, 4:5] * c, np.repeat(rows[:, 0:1], n, 1)], 2)
        uv = np.zeros((len(rows), n + 1, 2))
        m.grid(p, name, {"foot_l": 1}, uv, True, caps)
    last([(-.0980, -.062, .0490, .1510), (-.0965, -.062, .0510, .1540), (-.0800, -.062, .0515, .1545), (-.0785, -.062, .0500, .1530)], "Sole", caps=(True, True))
    last([(-.0980, .037, .0390, .0340), (-.0965, .037, .0405, .0355), (-.0780, .037, .0410, .0360)], "Sole", 30, (True, False))
    last([(-.0785, -.061, .0475, .1470), (-.0700, -.060, .0500, .1500), (-.0600, -.058, .0505, .1480), (-.0480, -.052, .0490, .1390), (-.0360, -.040, .0465, .1220),
          (-.0240, -.024, .0440, .1010), (-.0120, -.008, .0425, .0800), (.0020, .004, .0415, .0650), (.0120, .008, .0410, .0590), (.0125, .008, .0380, .0555)], "Leather")
    for k in range(4):
        y, z = F[1] - .118 + .0215 * k, F[2] - .0270 + .0128 * k
        m.tube([(F[0] - .020, y + .005, z - .005), (F[0] - .009, y, z + .0030), (F[0] + .009, y, z + .0030), (F[0] + .020, y + .005, z - .005)], [.0020] * 4, "Lace", {"foot_l": 1}, 6)
    m.mirror(mark)


def build_pin(m):
    """The band's pin on the left lapel and a harmonica in the pocket."""
    c = on_torso(.098, 1.492, .0245)
    d = c - np.array([0, .01, c[2]])
    d /= np.linalg.norm(d)
    side = np.cross([0, 0, 1.], d)
    a = np.linspace(-pi, pi, 24, endpoint=False)
    full = np.linspace(-pi, pi, 25)
    rows = np.array([[c + d * h + r * (np.cos(b) * side * -1 + np.sin(b) * np.array([0, 0, 1])) for b in a] for r, h in ((.0165, -.004), (.0170, .001), (.0155, .0028), (.0001, .0034))])
    uv = np.array([[(.5 + r * np.cos(b) * -1, .5 + r * np.sin(b)) for b in full] for r in (.5, .5, .46, 0)])
    uv[..., 0] = 1 - uv[..., 0]
    m.grid(rows, "Pin", {"torso": 1}, uv, True, flip=True)


# ---------------------------------------------------------------- writing
def turned(p):
    return np.asarray(p, dtype=float) * [-1, -1, 1]


def write(name, mesh, rig, keys=None, custom=False):
    p = turned(np.concatenate(mesh.p))
    me = bpy.data.meshes.new(name)
    me.from_pydata(p.tolist(), [], mesh.faces)
    names = list(dict.fromkeys(mesh.mat))
    for k in names:
        me.materials.append(mats[k])
    index = {k: i for i, k in enumerate(names)}
    me.polygons.foreach_set("material_index", [index[k] for k in mesh.mat])
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    uv = me.uv_layers.new(name="UV")
    uv.data.foreach_set("uv", np.array([c for f in mesh.uv for c in f], dtype=np.float32).ravel())
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    groups = {}
    at = 0
    for q, w in zip(mesh.p, mesh.w):
        for bone, a in w.items():
            assert bone in BONES, bone
            g = groups.setdefault(bone, ob.vertex_groups.new(name=bone) if bone not in groups else None)
            for i in np.nonzero(a > .004)[0]:
                g.add([int(at + i)], float(a[i]), "REPLACE")
        at += len(q)
    if custom:
        nr = turned(np.concatenate(mesh.nrm))
        me.normals_split_custom_set_from_vertices(nr.tolist())
    if keys:
        ob.shape_key_add(name="Basis")
        for k, d in keys.items():
            key = ob.shape_key_add(name=k)
            key.value = 0
            key.data.foreach_set("co", (p + turned(d)).astype(np.float32).ravel())
    ob.parent = rig
    mod = ob.modifiers.new("Rig", "ARMATURE")
    mod.object = rig
    print("%-6s %6d verts %6d faces" % (name, len(p), len(mesh.faces)))
    return ob


def build_rig():
    data = bpy.data.armatures.new("Rig")
    rig = bpy.data.objects.new("Rig", data)
    scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (parent, at) in BONES.items():       # every bone points up: that is the identity in Godot
        b = data.edit_bones.new(name)
        b.head = turned(at)
        b.tail = b.head + type(b.head)((0, 0, .04))
        b.roll = 0
        if parent:
            b.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def pin_picture():
    """Red enamel, a cream note and the rim; the lettering is too small to read anyway."""
    n = 128
    v, u = np.mgrid[0:n, 0:n] / n
    r = np.hypot(u - .5, v - .5) * 2
    c = np.where((r < .84)[..., None], np.array([168, 26, 30.]), np.array([206, 176, 104.]))
    note = (np.hypot((u - .43) / 1.25, v - .32) < .085) | ((np.abs(u - .525) < .018) & (v > .32) & (v < .76)) | ((np.abs(v - .74 + .5 * (u - .53)) < .035) & (u > .52) & (u < .70))
    return picture("HenasPin", np.where(note[..., None], np.array([238, 226, 196.]), c))


def make_materials():
    k, kn = cached(cable_knit)
    material("Knit", rough=.95, image=k, bump=kn, strength=.85)
    k, kn = cached(rib_knit)
    material("Rib", rough=.95, image=k, bump=kn, strength=.8)
    k, kn = cached(herringbone)
    material("Trousers", rough=.92, image=k, bump=kn, strength=.7)
    material("Shirt", rough=.8, image=cached(shirting), two_sided=True)
    k, kn = cached(skin_pictures)
    material("Skin", rough=.60, image=k, bump=kn, strength=.9)
    k, kn = cached(hand_pictures)
    material("Hand", rough=.60, image=k, bump=kn, strength=.8)
    k, kn = cached(strands)
    material("Hair", rough=.62, image=k, bump=kn, strength=.6, two_sided=True)
    material("Eye", rough=.10, image=cached(eye_picture))
    material("Pin", rough=.25, metal=.2, image=cached(pin_picture))
    for name, c, r in [("Inside", (.030, .007, .006), .7), ("HandPlain", (.50, .285, .200), .6), ("Nail", (.50, .305, .235), .32), ("Button", (.085, .040, .018), .45),
                       ("ButtonDark", (.040, .018, .009), .5), ("Pearl", (.62, .62, .60), .25), ("TrouserLining", (.012, .010, .009), .95),
                       ("Sock", (.62, .61, .58), .95), ("Sole", (.012, .010, .009), .6), ("Leather", (.012, .011, .011), .16), ("Lace", (.010, .010, .010), .7)]:
        material(name, c, r, two_sided=name in ("Inside",))


def build():
    make_materials()
    body, face, hair = Mesh(), Mesh(), Mesh()
    speak, blink = build_face(face)
    mark = body.mark()
    ear(body)
    eye(body)
    build_arm(body)
    build_hand(body)
    body.mirror(mark)
    build_torso(body)
    build_legs(body)
    build_pin(body)
    build_hair(hair)
    rig = build_rig()
    write("Body", body, rig)
    write("Face", face, rig, {"Speak": speak, "Blink": blink})
    write("Hair", hair, rig, custom=True)
    top = max(float(np.concatenate(m.p)[:, 2].max()) for m in (face, hair))
    print("crown %.3f m, with hair %.3f m, sole %.3f m" % (HEAD_AT[2] + TOP, top, float(np.concatenate(body.p)[:, 2].min())))
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "henas.glb"), export_format="GLB", export_yup=True, export_animations=False,
                              export_all_influences=False, export_influence_nb=4)


def renders(folder):
    os.makedirs(folder, exist_ok=True)
    scene.render.engine = "BLENDER_EEVEE"
    world = bpy.data.worlds.new("W")
    scene.world = world
    world.node_tree.nodes.get("Background").inputs["Color"].default_value = (.46, .50, .55, 1)
    scene.view_settings.view_transform = "Khronos PBR Neutral"
    for azimuth, elevation, energy in [(-35, 38, 2.3), (55, 12, .6), (165, 45, 1.3)]:
        sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
        sun.data.angle = math.radians(20)
        sun.data.energy = energy
        sun.rotation_euler = (math.radians(elevation - 90), 0, math.radians(azimuth))
        scene.collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    keys = bpy.data.objects["Face"].data.shape_keys.key_blocks
    only = ARGS[ARGS.index("--only") + 1].split(",") if "--only" in ARGS else None

    def shot(name, ang, zc, lens, dist, size=(700, 800), aim=(0, 0), tilt=0):
        if only and name not in only:
            return
        a = math.radians(ang)
        cam.location = (aim[0] + dist * sin(a), aim[1] + dist * cos(a), zc + dist * math.tan(math.radians(tilt)))
        cam.rotation_euler = (math.radians(90 - tilt), 0, math.radians(180) - a)
        cam.data.lens = lens
        scene.render.resolution_x, scene.render.resolution_y = size
        scene.render.filepath = os.path.join(folder, name + ".png")
        bpy.ops.render.render(write_still=True)
    shot("face", 0, 1.868, 105, 1.25)
    shot("quarter", 38, 1.868, 105, 1.25)
    shot("side", 90, 1.868, 105, 1.25)
    shot("rear", 150, 1.868, 105, 1.25)
    keys["Speak"].value = 1
    keys["Blink"].value = 1
    shot("speak", 14, 1.868, 105, 1.25)
    keys["Speak"].value = keys["Blink"].value = 0
    shot("bust", 18, 1.60, 70, 1.9)
    shot("front", 0, 1.02, 60, 4.6, (600, 1000))
    shot("body_quarter", 40, 1.02, 60, 4.6, (600, 1000))
    shot("back", 180, 1.02, 60, 4.6, (600, 1000))
    shot("hand", -115, .88, 110, 1.1, (700, 700), (-.22, 0))
    shot("palm", 62, .88, 110, 1.1, (700, 700), (.22, 0))
    shot("feet", 35, .12, 80, 1.5, (700, 500), (0, .05), 12)


build()
if "--render" in ARGS:
    renders(ARGS[ARGS.index("--render") + 1])
