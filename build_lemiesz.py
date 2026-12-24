"""Build the team of Lemiesz Mościska posing for a photograph: six stand arm in arm, two lie in front of them.
Run:
    blender -b --factory-startup -P build_lemiesz.py [-- 0,3]      (only these players, for a quick look)
Writes godot/characters/lemiesz/ekipa.glb: for every player P<i>_body, P<i>_head (origin in the neck) and
P<i>_lids (closed eyelids). lemiesz.gd places them; ekipa.gdshader reads
COLOR.rgb the colour (sRGB, because Godot keeps 8 bits), COLOR.a the mud, UV2.x the roughness, UV2.y how open the place
is; UV points into the shirts' print stroje.png (make_lemiesz.py), or, with UV.x -1, UV.y is the distance in decimetres into the white piping.

The supplied team portrait provides face colours; the eyes and eyelids remain independent.
Each body part is a signed distance field turned into a mesh, as in build_granda.py. A player is modelled upright,
1.80 m tall, round the pelvis; his transform lays him down and scales him, and arms and legs reach their places by
two-bone IK. Metres, Z up, they face -Y (+Z in Godot). Colours are linear."""
import bpy, math, os, sys
import numpy as np
import openvdb
from mathutils import Matrix

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "godot", "characters", "lemiesz")
bpy.ops.wm.read_factory_settings(use_empty=True)
BARE = 2


def v3(*a): return np.array(a, float)
def unit(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
def step(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def lin(*rgb): return np.array([(c / 255) ** 2.2 for c in rgb])


WHITE = lin(238,236,226)


def noise(p, scale, seed, stretch=(1, 1, 1)):
    r = np.random.default_rng(seed)
    out = 0
    for _ in range(6):
        k = r.normal(0, 1, 3) * scale * np.array(stretch)
        out = out + np.sin(p[0] * k[0] + p[1] * k[1] + p[2] * k[2] + r.uniform(0, 6.28))
    return out / 3.4


class Field:
    def __init__(self, lo, hi, h):
        self.lo, self.h = np.array(lo, float), h
        self.n = np.ceil((np.array(hi) - self.lo) / h).astype(int) + 1
        self.d = np.full(self.n, .06, np.float32)

    def region(self, lo, hi, pad=.045):
        a = np.clip(np.floor((np.array(lo) - pad - self.lo) / self.h).astype(int), 0, self.n)
        b = np.clip(np.ceil((np.array(hi) + pad - self.lo) / self.h).astype(int) + 1, 0, self.n)
        s = tuple(slice(i, j) for i, j in zip(a, b))
        return s, np.meshgrid(*[np.arange(i, j) * self.h + o for i, j, o in zip(a, b, self.lo)], indexing="ij", sparse=True)

    def all(self):
        return self.region(self.lo, self.lo + self.n * self.h, 0)[1]

    def put(self, s, d, k, carve=False):
        old = self.d[s]
        if carve:
            d = -d
            h = np.clip(k - np.abs(old - d), 0, None) / k
            self.d[s] = np.maximum(old, d) + h * h * k / 4
        else:
            h = np.clip(k - np.abs(old - d), 0, None) / k
            self.d[s] = np.minimum(old, d) - h * h * k / 4

    def cone(self, a, b, ra, rb, k=.03, cut=None, carve=False):
        """Tapered capsule; with `cut` it ends flat that far (metres) before b."""
        a, b = np.array(a, float), np.array(b, float); r = max(ra, rb)
        s, (x, y, z) = self.region(np.minimum(a, b) - r, np.maximum(a, b) + r)
        q = b - a; L = math.sqrt(q @ q)
        along = ((x - a[0]) * q[0] + (y - a[1]) * q[1] + (z - a[2]) * q[2]) / L
        t = np.clip(along / L, 0, 1)
        d = np.sqrt((x - a[0] - t * q[0]) ** 2 + (y - a[1] - t * q[1]) ** 2 + (z - a[2] - t * q[2]) ** 2) - (ra + (rb - ra) * t)
        if cut is not None:
            d = np.maximum(d, along - (L - cut))
        self.put(s, d, k, carve)

    def ball(self, c, r, k=.03, carve=False, axes=None):
        """Ellipsoid; the rows of `axes` are its own directions."""
        c, r = np.array(c, float), np.array(r, float) * np.ones(3)
        s, (x, y, z) = self.region(c - r.max(), c + r.max())
        q = [x - c[0], y - c[1], z - c[2]]
        if axes is not None:
            q = [q[0] * a[0] + q[1] * a[1] + q[2] * a[2] for a in np.array(axes, float)]
        k0 = np.sqrt(sum((u / e) ** 2 for u, e in zip(q, r)))
        k1 = np.sqrt(sum((u / e ** 2) ** 2 for u, e in zip(q, r)))
        self.put(s, k0 * (k0 - 1) / np.maximum(k1, 1e-6), k, carve)

    def shape(self, lo, hi, fn, k=.004, carve=False):
        s, (x, y, z) = self.region(lo, hi, .01)
        self.put(s, np.broadcast_to(fn(x, y, z), self.d[s].shape), k, carve)

    def loft(self, rows, k=.03, square=2.3):
        """Sections along Z: height, half width, depth in front, depth behind."""
        rows = np.array(sorted(map(tuple, rows)), float)
        s, (x, y, z) = self.region([-rows[:, 1].max(), -rows[:, 2].max(), rows[0, 0]], [rows[:, 1].max(), rows[:, 3].max(), rows[-1, 0]])
        w, f, b = [smooth_rows(rows, z, j) for j in (1, 2, 3)]
        dep = np.where(y < 0, f, b)
        q = (np.abs(x / w) ** square + np.abs(y / dep) ** square) ** (1 / square)
        d = (q - 1) * np.minimum(w, dep)
        end = np.maximum(rows[0, 0] - z, z - rows[-1, 0])
        self.put(s, np.maximum(d, end), k)

    def at(self, p):
        q = np.clip((p - self.lo) / self.h, 0, self.n - 1.001)
        i = q.astype(int); f = q - i
        out = np.zeros(len(p))
        for a in (0, 1):
            for b in (0, 1):
                for c in (0, 1):
                    out += (f[:, 0] if a else 1 - f[:, 0]) * (f[:, 1] if b else 1 - f[:, 1]) * (f[:, 2] if c else 1 - f[:, 2]) \
                        * self.d[i[:, 0] + a, i[:, 1] + b, i[:, 2] + c]
        return out

    def normal(self, p):
        e = self.h
        return unit(np.stack([self.at(p + e * a) - self.at(p - e * a) for a in np.eye(3)], -1))

    def shade(self, p, reach=.03):
        """How open the surface is: the field's own ambient occlusion."""
        n = self.normal(p)
        a = np.clip(self.at(p + n * reach) / reach, 0, 1) * .5 + np.clip(self.at(p + n * reach * .4) / (reach * .4), 0, 1) * .5
        return .50 + .50 * a

    def mesh(self, keep=1.0):
        g = openvdb.FloatGrid(.06)
        g.copyFromArray(self.d)
        v, t, q = g.convertToPolygons(0.0, 0.0)
        v = np.array(v, float) * self.h + self.lo
        f = [tuple(map(int, a)) for a in q] + [tuple(map(int, a)) for a in t]
        a, b, c = (v[[k[i] for k in f]] for i in range(3))
        if np.einsum("ij,ij->i", a - v.mean(0), np.cross(b - a, c - a)).sum() < 0:
            f = [k[::-1] for k in f]
        if keep < 1:
            me = bpy.data.meshes.new("t"); me.from_pydata(v.tolist(), [], f)
            ob = bpy.data.objects.new("t", me); bpy.context.collection.objects.link(ob)
            m = ob.modifiers.new("d", "DECIMATE"); m.ratio = keep
            e = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
            v = np.array([x.co for x in e.vertices]); f = [tuple(x.vertices) for x in e.polygons]
            bpy.data.objects.remove(ob); bpy.data.meshes.remove(me)
        return v, f


def smooth_rows(rows, z, j):
    zz = np.linspace(rows[0, 0], rows[-1, 0], 200)
    soft = np.hanning(21); soft /= soft.sum()
    c = np.convolve(np.pad(np.interp(zz, rows[:, 0], rows[:, j]), 10, mode="edge"), soft, "valid")
    return np.interp(z, zz, c)


# ==================================================================== a player's mesh in the making
class Part:
    def __init__(self):
        self.v, self.f, self.c, self.uv, self.r, self.a, self.d, self.count = [], [], [], [], [], [], [], 0

    def add(self, v, f, colour, rough=.8, uv=None, shade=1.0, mud=0.0, stripe=None):
        """colour, rough, shade, mud per vertex or one for all; uv(vertices of a face): its place in the print or None;
        stripe: metres into the white piping, for the faces without print."""
        v = np.asarray(v, float); n = len(v)
        self.v.append(v); self.c.append(np.broadcast_to(np.asarray(colour, float), (n, 3)).copy())
        for to, x in ((self.r, rough), (self.a, shade), (self.d, mud)):
            to.append(np.broadcast_to(np.asarray(x, float), (n,)).copy())
        into = np.full(n, -1.0) if stripe is None else np.clip(stripe * 10, -1, 1)
        for k in f:
            k = list(k)
            self.f.append(tuple(i + self.count for i in k))
            self.uv.append((uv(v[k]) if uv else None) or [(-1.0, 1 - into[i]) for i in k])
        self.count += n

    def build(self, name, parent=None, at=(0, 0, 0), move=None):
        v = np.vstack(self.v)
        if move is not None:
            v = v @ move[:3, :3].T + move[:3, 3]
        me = bpy.data.meshes.new(name)
        me.from_pydata((v - np.array(at)).tolist(), [], self.f)
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        rgb = np.vstack(self.c).clip(0, 1) ** (1 / 2.2)
        col.data.foreach_set("color", np.hstack([rgb, np.concatenate(self.d)[:, None].clip(0, 1)]).ravel())
        me.color_attributes.active_color = col
        a, b = me.uv_layers.new(name="UVMap"), me.uv_layers.new(name="Rough")
        a.data.foreach_set("uv", np.array([p for f in self.uv for p in f]).ravel())
        r, o = np.concatenate(self.r), np.concatenate(self.a)
        k = [i for f in self.f for i in f]
        b.data.foreach_set("uv", np.stack([r[k], 1 - o[k]], 1).ravel())        # the export turns V over
        me.materials.append(MATERIAL)
        me.validate(clean_customdata=False)
        ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
        ob.location = at
        if parent:
            ob.parent = parent; ob.location = (0, 0, 0)
        return ob


def without(v, f, hidden):
    """The mesh less the faces nobody sees: those with every corner hidden."""
    f = [k for k in f if not all(hidden[i] for i in k)]
    used = np.zeros(len(v), bool); used[[i for k in f for i in k]] = True
    to = np.cumsum(used) - 1
    return v[used], [tuple(int(to[i]) for i in k) for k in f]


MATERIAL = bpy.data.materials.new("Ekipa")


def bend(a, c, la, lb, hint):
    """The middle joint between a and c, on the side of `hint`; c is pulled in if it is out of reach."""
    q = c - a; d = np.linalg.norm(q); reach = (la + lb) * .997
    if d > reach:
        c = a + q * reach / d; q = c - a; d = reach
    e = q / d; t = (la * la - lb * lb + d * d) / (2 * d)
    side = unit(hint - e * (hint @ e))
    return a + e * t + side * math.sqrt(max(la * la - t * t, 0)), c


def tube(path, r, n=8, closed=False):
    path = np.array(path, float); m = len(path); v, f = [], []
    for i in range(m):
        d = unit(path[(i + 1) % m] - path[i - 1]) if closed or 0 < i < m - 1 else unit(path[min(i + 1, m - 1)] - path[max(i - 1, 0)])
        a = unit(np.cross(d, v3(.31, .17, .93))); b = np.cross(d, a)
        v += [path[i] + r * (math.cos(t) * a + math.sin(t) * b) for t in np.linspace(0, 2 * math.pi, n, endpoint=False)]
    for i in range(m if closed else m - 1):
        for k in range(n):
            p, q = i * n, ((i + 1) % m) * n
            f.append((p + k, p + (k + 1) % n, q + (k + 1) % n, q + k))
    return np.array(v), f


# ==================================================================== who they are
# Order in textures/lemiesz_team.png: back row left to right, then the two in front.
# Dimensions describe the models, not measured heights.
TEAM = [
    dict(h=1.81, w=1.02, belly=.012, skin=lin(234,185,158), hair="sweep", hc=lin(92,54,34), jaw=.97, wide=1.00, nose=.96, brow=.88, smile=.8, eyes=lin(80,63,45)),
    dict(h=1.72, w=.90, belly=.0, skin=lin(221,167,128), hair="crop", hc=lin(50,34,26), jaw=.92, wide=.95, nose=.94, brow=1.1, smile=-.28, eyes=lin(65,46,36)),
    dict(h=1.84, w=.97, belly=.0, skin=lin(230,169,134), hair="awokado", hc=lin(42,30,26), jaw=.90, wide=.96, nose=1.06, brow=.76, smile=.03, eyes=lin(65,40,31)),
    dict(h=1.77, w=.92, belly=.002, skin=lin(232,182,154), hair="curtains", hc=lin(96,65,46), jaw=.91, wide=.94, nose=.96, brow=.8, smile=.1, eyes=lin(90,76,57)),
    dict(h=1.91, w=.89, belly=.0, skin=lin(227,177,150), hair="fringe", hc=lin(62,41,31), jaw=.9, wide=.93, nose=1.04, brow=.9, smile=.16, eyes=lin(75,58,44)),
    dict(h=1.84, w=1.09, belly=.068, skin=lin(222,166,135), hair="crew", hc=lin(57,41,30), jaw=1.1, wide=1.09, nose=1.04, brow=1., smile=.42, fat=.8, eyes=lin(80,62,47)),
    dict(h=1.8, w=1.03, belly=.018, skin=lin(237,188,163), hair="buzz", hc=lin(155,113,80), jaw=1.04, wide=1.01, nose=1., brow=.8, smile=.43, eyes=lin(89,112,126), lies=-1),
    dict(h=1.78, w=.99, belly=.009, skin=lin(229,171,143), hair="taper", hc=lin(104,67,48), jaw=.97, wide=1., nose=.96, brow=.96, smile=.05, eyes=lin(83,68,52), lies=1),
]
# Eye centre, eye separation, roll and eye-to-chin length (pixels).
PORTRAITS = [(326,392,16,5,21), (418,401,15,2,24), (535,382,16,1,25),
             (633,386,15,0,24), (719,365,15,-5,25), (804,378,17,0,25),
             (512,656,18,15,28), (630,650,17,-21,28)]
photo = bpy.data.images.load(os.path.join(ROOT, "textures", "lemiesz_team.png"))
pixels = np.array(photo.pixels[:], dtype=np.float32).reshape(1112, 1100, 4)


def portrait(i, v, colour):
    """Project the small face onto the mesh, keeping modelled eyes and lip detail."""
    x, y, z = v.T
    cx, cy, span, roll, height = PORTRAITS[i]
    a = math.radians(roll)
    u = x * span / (.0636)
    r = (.011-z) * height / .122
    px = cx + u*math.cos(a) - r*math.sin(a)
    py = cy + u*math.sin(a) + r*math.cos(a)
    ix, iy = np.floor(px).astype(int), np.floor(py).astype(int)
    du, dv = (px-ix)[:, None], (py-iy)[:, None]
    projected = sum(pixels[-1-iy-j, ix+k, :3]*wx*wy for j, wy in enumerate([1-dv, dv])
                    for k, wx in enumerate([1-du, du]))
    # The reference was shot in hard sun. Retain the game's own illumination and blink.
    weight = step(.071,.047,abs(x))*step(-.032,-.065,y)*step(-.114,-.080,z)*step(.071,.029,z)
    eye = step(.019,.009,abs(abs(x)-.032))*step(.012,.004,abs(z-.011))
    mouth = step(.035,.021,abs(x))*step(.015,.006,abs(z+.060))
    strength = (.84*weight*(1-.38*eye)*(1-.24*mouth))[:, None]
    # Blender exposes the PNG samples in sRGB. Part.add expects linear colours.
    return colour*(1-strength) + projected**2.2*strength


ROW = [-1.19, -.696, -.235, .204, .646, 1.155]
OVER = [1, 1, 0, 0, 1]   # 1: the player on the left reaches over the other's shoulder
PELVIS = .93


def transform(i):
    P = TEAM[i]; s = P["h"] / 1.80
    side = P.get("lies", 0)
    if not side:
        yaw = -.09 * ROW[i] / 1.5
        c, n = math.cos(yaw), math.sin(yaw)
        R = np.array([[c, -n, 0], [n, c, 0], [0, 0, 1]])
        tilt = [.044, .014, .002, -.012, -.018, -.039][i]
        ct, st = math.cos(tilt), math.sin(tilt)
        R = R @ np.array([[ct,0,st],[0,1,0],[-st,0,ct]])
        at = v3(ROW[i], [.02, 0, .03, 0, .02, 0][i], 0)
        T = np.eye(4); T[:3, :3] = R * s; T[:3, 3] = at
        return T
    up, back = math.radians(31), math.radians(26)
    ez = v3(-side * math.cos(up), 0, math.sin(up)); ey = v3(0, 1, 0); ex = np.cross(ey, ez)
    sky = ex * side                                    # the side of him that is on top
    ey = ey * math.cos(back) - sky * math.sin(back); ex = np.cross(ey, ez)
    T = np.eye(4); T[:3, :3] = np.stack([ex, ey, ez], 1) * s
    T[:3, 3] = v3(side * .777, -.71, .185 * s + P["belly"] * .25) - T[:3, :3] @ v3(0, 0, PELVIS)
    return T


def reach(T, p): return np.linalg.inv(T[:3, :3]) @ (np.array(p, float) - T[:3, 3])
def turn(T, d): return unit(np.linalg.inv(T[:3, :3]) @ np.array(d, float))
def world(T, p): return T[:3, :3] @ np.array(p, float) + T[:3, 3]


# ==================================================================== the body
def shirt_rows(P):
    b, w = P["belly"], P["w"]
    return [(.835, .232 * w ** .5 + b * .25, .150 + b * .55, .156), (.90, .224 * w ** .5 + b * .34, .146 + b * .85, .150), (.97, .204 * w ** .5 + b * .42, .134 + b * 1.05, .134),
            (1.06, .186 * w + b * .40, .122 + b * 1.12, .120), (1.15, .182 * w + b * .30, .122 + b * .85, .118), (1.25, .196 * w + b * .12, .128 + b * .35, .124),
            (1.35, .202 * w, .124, .126), (1.41, .186 * w, .104, .116), (1.455, .130 * w, .082, .098), (1.49, .082, .068, .082), (1.53, .070, .062, .074)]


def hand(F, wrist, d, palm, thumb_side, curl, thumb=.5, fat=1.0):
    """Fingers along d, the palm looks along `palm`; curl = bend of the three joints."""
    d = unit(d); n = unit(palm - d * (palm @ d)); t = np.cross(d, n) * thumb_side
    F.ball(wrist + d * .045 - n * .002, (.036 * fat, .043, .0155 * fat), .012, axes=[t, d, n])
    F.cone(wrist - d * .02, wrist + d * .02, .024, .025, .015)
    for j, (off, long) in enumerate([(.027, .93), (.009, 1.0), (-.009, .95), (-.026, .78)]):
        p = wrist + d * (.080 - .004 * abs(j - 1)) + t * off
        a, spread = 0.0, (off * 2.2)
        for bend_by, length, r in zip(curl, (.041, .026, .021), (.0098, .0090, .0082)):
            a += bend_by * (1 + .10 * (j - 1.5))
            q = p + (d * math.cos(a) + n * math.sin(a) + t * spread * math.cos(a)) * length * long
            F.cone(p, q, r * fat, r * fat * .93, .005); p = q
    base = wrist + d * .022 + t * .026 + n * .006
    tip = base + (d * .55 + t * .75 * thumb + n * (1 - thumb) * .8) * .042
    F.cone(wrist + d * .012 + t * .012 + n * .004, base, .017 * fat, .0145 * fat, .012)
    F.cone(base, tip, .0135 * fat, .0112 * fat, .008)
    F.cone(tip, tip + unit(d * (.9 - thumb * .5) + t * thumb * .8 + n * (1 - thumb) * .3) * .030, .0112 * fat, .0088 * fat, .006)


def body(i, T):
    P = TEAM[i]; s = P["h"] / 1.80; part = Part(); w = P["w"]
    base = [lin(29,29,32), lin(220,242,42), P["skin"], WHITE, WHITE, lin(202,23,48), lin(69,68,67), WHITE][i]
    trim = lin(152,19,49) if i == 5 else base
    skin = P["skin"]; rows = np.array(sorted(shirt_rows(P)))
    side = P.get("lies", 0)
    # ---- where hands and feet go (in the group's space)
    arms, legs = {}, {}
    if not side:
        for k, sg in ((-1, -1), (1, 1)):               # his right hand is at -x
            j = i + k
            if 0 <= j < 6:
                Q, S = TEAM[j], TEAM[j]["h"] / 1.80
                pair = min(i, j); mine = (OVER[pair] == 1) == (pair == i)
                if mine:                                # over the neighbour's back, the hand hangs over his far shoulder
                    arms[sg] = dict(to=v3(ROW[j] + sg * .085 * Q["w"], .090, 1.556 * S), hint=v3(0, 1, -.25), d=v3(sg * .50, -.70, -.42), palm=v3(-sg * .25, .1, -1), curl=(.35, .40, .30), thumb=.35)
                else:                                   # low across his back
                    arms[sg] = dict(to=v3(ROW[j] - sg * .02, .174 * S, 1.275 * S), hint=v3(sg * .3, .25, -1), d=v3(sg, .06, .05), palm=v3(0, -1, 0), curl=(.12, .15, .1), thumb=.6)
            elif sg < 0:                                # loose fist in front of the hip
                arms[sg] = dict(to=v3(ROW[i] - .165, -.238, 1.044 * s), hint=v3(-.5, .4, -1), d=v3(.42, -.85, .23), palm=v3(.3, 0, 1), curl=(.94, 1.18, .8), thumb=.55)
            else:
                arms[sg] = dict(to=v3(ROW[i] + .265, -.08, .93 * s), hint=v3(.55, .4, .1), d=v3(-.15, -.14, -1), palm=v3(-1, .1, 0), curl=(.23, .27, .23), thumb=.38)
        for sg in (-1, 1):
            spread = [.13, .10, .11, .16, .11, .15][i]
            fwd = [-.03, .05, -.06, 0, .04, -.02][i] * sg
            legs[sg] = dict(to=v3(ROW[i] + sg * spread, .02 + fwd, .092 * s), hint=v3(sg * .08, -1, 0), fwd=v3(sg * .27, -1, 0), up=v3(0, 0, 1))
    else:
        low = -side; top = side                         # which of his sides lies on the ground
        sh = world(T, (low * .185 * w, .01, 1.445))
        arms[low] = dict(to=v3(sh[0] - side * .02, sh[1] - .30, .040), hint=v3(-side * .55, .2, -1), d=v3(-side * .55, -.85, 0), palm=v3(0, 0, -1), curl=(.10, .12, .1), thumb=.8)
        hip = world(T, (0, 0, PELVIS))
        if side < 0:
            arms[top] = dict(to=v3(hip[0]+.345,hip[1]-.23,.244), hint=v3(-.8,-1,-.28), d=v3(.54,.18,-.8), palm=v3(-.5,.9,0), curl=(.44,.50,.29), thumb=.55)
            legs[low] = dict(to=v3(hip[0]-.065,hip[1]-.713,.081), hint=v3(0,-1,.2), fwd=v3(-.1,-.48,.88), up=v3(.12,.88,.48))
            legs[top] = dict(to=v3(hip[0]-.39,hip[1]-.18,.094), hint=v3(0,-.7,1), fwd=v3(-.74,-.62,0), up=v3(0,0,1))
        else:
            legs[low] = dict(to=v3(hip[0] + .54, hip[1] - .18, .060), hint=v3(0, -1, .2), fwd=v3(.35, -.93, .10), up=v3(-.93, -.35, 0))
            legs[top] = dict(to=v3(hip[0] + .738, hip[1] - .32, .078), hint=v3(.25, -.2, 1), fwd=v3(.45,-.35,.86), up=v3(-.84,.20,.49))
            arms[top] = dict(to=v3(hip[0] - .23, hip[1] - .244, .239), hint=v3(.8, -1, .2), d=v3(-.45, .05, -.89), palm=v3(-.3, 0, -1), curl=(.45, .50, .35), thumb=.5)
    shoulder, hips = {}, {}
    for sg in (-1, 1):
        A = arms[sg]
        shoulder[sg] = v3(sg * .184 * w, .012, 1.420)
        A["to"], A["hint"], A["d"], A["palm"] = reach(T, A["to"]), turn(T, A["hint"]), turn(T, A["d"]), turn(T, A["palm"])
        lift = unit(A["to"] - shoulder[sg])[2]
        shoulder[sg] = shoulder[sg] + v3(0, 0, .030 * max(lift + .3, 0))
        A["elbow"], A["to"] = bend(shoulder[sg], A["to"], .290, .262, A["hint"])
        L = legs[sg]; hips[sg] = v3(sg * .092, .005, PELVIS - .02)
        L["to"], L["hint"], L["fwd"], L["up"] = reach(T, L["to"]), turn(T, L["hint"]), turn(T, L["fwd"]), turn(T, L["up"])
        length = .425 if side else np.linalg.norm(L["to"]-hips[sg])*.502
        L["knee"], L["to"] = bend(hips[sg], L["to"], length, length, L["hint"])
    pts = np.array([p for sg in (-1, 1) for p in (arms[sg]["elbow"], arms[sg]["to"], shoulder[sg])])
    legp = np.array([p for sg in (-1, 1) for p in (hips[sg], legs[sg]["knee"], legs[sg]["to"])])

    # ---- torso
    F = Field((-.42, -.30, .79), (.42, .24, 1.62), .008)
    if i == BARE:
        F.loft([( .94,.144,.103,.106), (1.07,.139,.10,.10), (1.16,.145,.104,.104),
                (1.30,.174,.112,.114), (1.39,.182,.098,.117), (1.45,.125,.076,.087),
                (1.50,.065,.060,.068)], .025, square=2.1)
        for sg in (-1, 1):
            a = shoulder[sg]
            F.cone((0,.01,1.455), a, .058,.06,.055)
            F.cone(a, a+(arms[sg]["elbow"]-a)*.47, .061,.05,.034)
            F.ball((sg*.076,-.073,1.335), (.085,.044,.063),.025)
        F.ball((0,-.103,1.106), (.008,.007,.010),.002, carve=True)
        v, f = F.mesh(.28)
        x,y,z = v.T
        shade = np.exp(-((abs(x)-.098)/.010)**2 - ((z-1.312)/.009)**2)*(y<0)
        part.add(v, f, tone(v.T, skin, i)*(1-.52*shade[:,None]), .65, None, F.shade(v,.045))
    else:
        F.loft(rows,.02)
        for sg in (-1,1):
            a, b = shoulder[sg], arms[sg]["elbow"]
            F.cone((sg*.062,.014,1.442), a, .056,.064*(w*.5+.5),.05)
            end = a + (b-a)*(.92 if i == 0 else .76)
            F.cone(a,end,.070*(w*.4+.6),.080*(w*.4+.6),.035,cut=.045)
            F.cone(end-unit(b-a)*.070,end+unit(b-a)*.02,.058*(w*.4+.6),.063*(w*.4+.6),.006,carve=True)
        x, y, z = F.all()
        p = x,y,z
        pull = step(1.,.84,z)*.7 + step(1.12,1.30,z)*.5 + .25
        F.d += (.0045*noise(p,26,40+i,(1,1,.55)) + .003*noise(p,60,60+i,(1.2,1,.35)))*pull
        hem = [.844,.88,0,.893,.91,.862,.855,.863][i]
        F.d = np.maximum(F.d, hem+.010*noise(p,14,80+i)-z).astype(np.float32)
        ring = []
        for a in np.linspace(0, 2*math.pi, 32, endpoint=False):
            r = np.linspace(.03,.12,91)[:,None]
            q = v3(0,.01,0)+r*v3(math.cos(a),math.sin(a),0)
            q[:,2] = 1.497+.30*(q[:,1]-.01)
            ring.append(q[max(np.argmax(F.at(q)>-.002)-1,0)])
        F.d = np.maximum(F.d,z-(1.497+.30*(y-.01))).astype(np.float32)
        v, f = F.mesh(.36)
        def print_uv(q):
            m = q.mean(0)
            hw = smooth_rows(rows, m[2], 1)
            if abs(m[0]) > hw*.96 and m[2] > 1.18:
                return None
            behind = m[1] > .004
            x = np.clip(q[:,0]/(hw*1.06),-.95,.95)*(-1 if behind else 1)
            r = np.clip((1.56-q[:,2])/.72,.002,.998)
            return list(zip((i+.5+x*.495)/8,1-(behind+r)/2))
        part.add(v, f, base, .86, print_uv, F.shade(v,.04))
        part.add(*tube(ring,.006,8,True), trim, .85)
    shirt = F

    # ---- shorts
    lo, hi = np.minimum(legp.min(0), (-.24, -.24, .70)) - .15, np.maximum(legp.max(0), (.24, .2, 1.0)) + .15
    F = Field(lo, hi, .0095)
    b = P["belly"]
    F.loft([(.80, .150, .108, .118), (.86, .176 + b * .2, .122 + b * .4, .136), (.93, .184 + b * .3, .124 + b * .7, .132), (1.0, .172 + b * .35, .114 + b * .9, .116), (1.03, .165 + b * .3, .10 + b * .9, .10)], .03)
    legends = {}
    for sg in (-1, 1):
        a, k = hips[sg] + v3(sg * .012, 0, -.01), legs[sg]["knee"]
        F.cone(a, a + (k - a) * .92, .104 + b * .10, .112 + b * .06, .04, cut=.10)
        legends[sg] = (a, unit(k - a), np.linalg.norm(k - a) * .92 - .10)
        end = a + legends[sg][1] * legends[sg][2]
        F.cone(end - legends[sg][1] * .01, end + legends[sg][1] * .10, .092 + b * .08, .098 + b * .05, .006, carve=True)
    x, y, z = F.all()
    F.d += (.004 * noise((x, y, z), 24, 90 + i, (1, 1, .5))).astype(np.float32)
    shorts = F
    v, f = F.mesh(.34); v, f = without(v, f, shirt.at(v) < -.006)
    stripe = np.full(len(v), -.1)
    for sg in (-1, 1):
        a, e, L = legends[sg]; q = v - a; u = q @ e
        near = np.linalg.norm(q-u[:,None]*e,axis=1) < .16 + b
        stripe = np.maximum(stripe,np.where(near & (v[:,0]*sg>-.02),u-(L-.013),-.1))
    fabric = lin(162,164,169) if i == 4 else lin(31,30,35)
    if i == BARE:
        stripe = np.maximum(stripe,v[:,2]-.996)
    part.add(v,f,fabric,.85,None,F.shade(v,.04),.035,stripe if i in (2,3,4) else None)

    # ---- bare legs, socks, boots
    F = Field(lo, hi, .0085); S = Field(lo, hi, .0085)
    thick = 1 + b * 1.2 + (w - 1) * .8
    for sg in (-1, 1):
        L = legs[sg]; h, k, a = hips[sg], L["knee"], L["to"]
        e = unit(a - k); back = unit(-(L["hint"] - e * (L["hint"] @ e)))
        if i == 7:  # full-length dark training pants on the right
            F.cone(h,k,.095,.073,.04)
            F.cone(k,a,.072,.046,.026)
        F.cone(h, k, .080 * thick, .053 * thick, .03)
        F.ball(k - back * .008, .054 * thick ** .5, .03)
        F.cone(k, a, .050 * thick, .034, .03)
        calf = k + e * .125 + back * .020
        F.cone(calf - e * .05, calf + e * .07, .044 * thick, .036 * thick, .03)
        top = k + e * [.245,.23,.27,.25,.28,.227,.232,.26][i]
        S.cone(top, a, .0555 * thick if (top - k) @ e < .15 else .046, .043, .02)
        if (top - k) @ e < .15:
            S.cone(calf - e * .01, calf + e * .07, .053 * thick, .045 * thick, .03)
        S.cone(top - e * .004, top + e * .016, .061 * thick if (top - k) @ e < .15 else .058, .060 * thick if (top - k) @ e < .15 else .060, .012)
        S.cone(a, a + L["fwd"] * .05 - L["up"] * .03, .044, .040, .02)
        L["top"], L["e"] = top, e
    v, f = F.mesh(.32); v, f = without(v, f, (shorts.at(v) < -.006) | (S.at(v) < -.004))
    dirt = step(.45, .85, noise(v.T, 11, 220 + i) * .5 + .45 + .16 * P.get("dirty", 0)) * .8
    for sg in (-1, 1):                                  # they have been on their knees
        near = np.linalg.norm(v - legs[sg]["knee"], axis=1)
        dirt = np.maximum(dirt, step(.11, .05, near) * step(.15, .6, noise(v.T, 30, 230 + i) * .5 + .6))
    leg_colour = lin(25,26,31) if i == 7 else tone(v.T,skin,i)
    part.add(v,f,leg_colour,.72,None,F.shade(v,.04),dirt*.22)
    v, f = S.mesh(.32)
    sock = WHITE if i in (0,4) else lin(25,24,29)
    part.add(v,f,sock,.92,None,S.shade(v,.03))
    for sg in (-1, 1):
        L = legs[sg]; a, fw, up = L["to"], unit(L["fwd"] - L["up"] * (L["fwd"] @ L["up"])), L["up"]
        lat = np.cross(up, fw)
        F = Field(a - .24, a + .24, .0065)
        F.cone(a - fw * .030 - up * .040, a + fw * .115 - up * .046, .040, .041, .03)
        F.cone(a + fw * .115 - up * .046, a + fw * .178 - up * .054, .040, .027, .03)
        F.cone(a - fw * .015 + up * .012, a + fw * .010 - up * .03, .049, .045, .03)
        F.cone(a + fw * .02 - up * .01, a + fw * .11 - up * .035, .036, .030, .03)
        x, y, z = F.all()
        q = [x - a[0], y - a[1], z - a[2]]
        h = q[0] * up[0] + q[1] * up[1] + q[2] * up[2]
        F.d = np.maximum(F.d, np.maximum(-.076 - h, h - .038)).astype(np.float32)
        for along, across in ((-.045, .022), (-.045, -.022), (.085, .030), (.085, -.026), (.135, .024), (.135, -.018)):
            c0 = a + fw * along + lat * across - up * .072
            F.cone(c0, c0 - up * .014, .0072, .0062, .004)
        v, f = F.mesh(.38)
        q = v - a; h = q @ up; u = q @ fw; l = q @ lat
        shoe = [WHITE, lin(30,27,26), WHITE, WHITE, lin(27,26,24), lin(237,40,58), lin(27,29,44), lin(25,24,24)][i]
        mark = lin(56,58,65) if i in (0,2,3) else WHITE
        c = np.tile(shoe, (len(v), 1))
        c[(np.abs(l) > .024) & (np.abs(((u - h * .6) / .022) % 1 - .5) < .20) & (u > .015) & (u < .095) & (h > -.062) & (h < -.015)] = mark
        c[h < -.066] = lin(40, 40, 42)
        c[(np.abs(l) < .012) & (u > .03) & (u < .105) & (np.abs((u / .013) % 1 - .5) < .22) & (h > -.045)] = WHITE * .8
        dirt = .4*step(.30, .75, noise(v.T, 18, 250 + i + sg) * .5 + .5 + step(-.03, -.075, h) * .4)
        part.add(v, f, c, .45, None, F.shade(v, .025), dirt)

    # ---- arms and hands
    F = Field(pts.min(0) - .16, pts.max(0) + .16, .0085)
    for sg in (-1, 1):
        a, k, h = shoulder[sg], arms[sg]["elbow"], arms[sg]["to"]
        F.cone(a, k, .052 * w, .042 * w, .02)
        F.cone(k, h, .043 * w, .027, .02)
        F.cone(k + (h - k) * .12, k + (h - k) * .45, .044 * w, .037 * w, .03)
    v, f = F.mesh(.32); v, f = without(v, f, shirt.at(v) < -.006)
    dirt = step(.52, .90, noise(v.T, 12, 260 + i) * .5 + .5) * .8
    part.add(v, f, tone(v.T, skin, i), .62, None, F.shade(v, .035), dirt)
    for sg in (-1, 1):
        A = arms[sg]
        F = Field(A["to"] - .19, A["to"] + .19, .0046)
        hand(F,A["to"],A["d"],A["palm"],-sg,A["curl"],A["thumb"])
        v,f = F.mesh(.36)
        c = tone(v.T,skin,i)*v3(1.03,.95,.93)
        part.add(v,f,c,.6,None,F.shade(v,.018))
    part.build("P%d_body" % i,move=T)
    return part.count


def tone(p, skin, seed):
    """Skin is never one colour."""
    n = noise(p, 22, 300 + seed)[:, None]; m = noise(p, 70, 310 + seed)[:, None]
    return skin * v3(.80, .74, .70) * (1 + .06 * n * v3(.6, 1, 1.1) + .035 * m)


# ==================================================================== the head: origin between the ears
EYE = v3(.0318, -.0690, .0110)
BALL_R = .0121


def awokado_uv(part, eyes):
    """Local coordinates before head rotation. The dedicated shader uses alpha as coverage."""
    x, y, z = np.vstack(part.v).T
    # The source is tilted. Follow the centre from chin to the hairline, and
    # project perpendicular to it using the line joining the pupils.
    anchors = np.array([(-.115,70,275), (-.093,77,268), (-.055,96,248),
                        (-.033,105,234), (-.020,110,220), (.011,123.5,180),
                        (.036,135,156), (.078,154,115), (.135,174,55)])
    # The far cheek is foreshortened. Keep the jacket outside the projection.
    far = step(0,.044,x)*step(.014,-.052,z)
    u = np.interp(z, anchors[:,0], anchors[:,1]) + x*(862-170*far)
    v = np.interp(z, anchors[:,0], anchors[:,2]) + x*(427-135*far)
    width = np.interp(z, [-.115,-.08,-.04,.011,.09], [.027,.044,.058,.068,.071])
    mask = step(width+.006,width-.020,np.abs(x))*step(-.007,-.055,y)
    jaw = np.interp(u, [45,74,95,118,144,165,184,207], [276,285,276,263,242,224,191,147])
    mask *= step(1,15,jaw-v)*step(-.113,-.074,z)*step(.127,.094,z)
    v = np.minimum(v, jaw-4)
    uv = np.column_stack((u/247, 1-v/318))
    part.uv = [uv[list(face)] for face in part.f]
    mask[eyes] = .72
    part.d = [mask]
    # Shorten the chin below the lips without moving the neck pivot.
    skin = part.v[0]
    skin[:,2] += .012 * step(-.063,-.112,skin[:,2]) * step(-.015,-.076,skin[:,1])


def head(i, T):
    P = TEAM[i]; s = P["h"] / 1.80; g = P.get
    jaw, wide, fat, nl, smile = P["jaw"], P["wide"], g("fat", 0), P["nose"], P["smile"]
    skin, hc = P["skin"], P["hc"]
    side = g("lies", 0)
    pivot = world(T, (0, .012, 1.515))                  # he turns his head here
    roll = -side * .28 + [.089, -.021, .055, -.04, -.055, -.06, 0, 0][i]
    cr, sr = math.cos(roll), math.sin(roll)
    R = np.array([[cr, 0, sr], [0, 1, 0], [-sr, 0, cr]])
    centre = v3(0, -.016, .135 if side else .141)                         # of the head, from the pivot, before the roll

    def neck_end(p):                                    # a point of the trunk in head space
        return R.T @ (world(T, p) - pivot) / (s * 1.05) - centre
    F = Field((-.112, -.150, -.215), (.112, .150, .165), .0027)
    F.ball((0, .014, .046), (.0755 * (.5 + wide / 2), .096, .082), .01)
    F.ball((0, -.028, .014), (.0655 * wide, .061, .076), .03)
    F.ball((0, -.030, -.040), (.058 * jaw, .056, .064), .03)
    for sg in (-1, 1):
        F.cone((sg * .055 * jaw, .006, -.026), (sg * .049 * jaw, -.004, -.064), .0165, .0165, .03)
        F.cone((sg * .049 * jaw, -.004, -.064), (sg * .013, -.073, -.098), .0160, .0150, .03)
        F.ball((sg * .044 * wide, -.055, -.014), (.022, .021, .021), .036)
        F.ball((sg * (.036 + .008 * fat), -.056 + .008 * fat, -.046), (.024 + .010 * fat, .024 + .006 * fat, .029 + .006 * fat), .042)
        F.cone((sg * .040, -.077, .0335), (sg * .011, -.0885, .0290), .0085 * P["brow"] ** .6, .0080 * P["brow"] ** .6, .018)
    F.ball((0, -.080, -.097), (.021 * jaw, .0155, .0150), .02)
    if fat:
        F.ball((0, -.040, -.110), (.050, .045, .026), .04)
    F.ball((0, -.076, -.059), (.031, .0175, .028), .024)
    neck = [neck_end((0, .022, 1.47)), v3(0, .010, -.060)]
    F.cone(neck[0], neck[1], .061 * P["w"], .0575 * (jaw * .5 + .5) + .006 * fat, .03)
    skull = F.d.copy()                                  # hair grows from here
    # nose
    dx, tip = g("broken", 0), -.1075 - .008 * (nl - 1)
    F.cone((0, -.0870, .0240), (dx, -.1000 - .006 * (nl - 1), .0020), .0072 * nl, .0084 * nl, .014)
    F.cone((dx, -.1000 - .006 * (nl - 1), .0020), (0, tip, -.0205), .0084 * nl, .0108 * nl, .010)
    for sg in (-1, 1):
        F.ball((sg * .0128 * nl, -.0990, -.0255), (.0078, .0105, .0074), .007)
        if i != BARE:  # the portrait includes both nostrils
            F.ball((sg * .0062 * nl, tip + .005, -.0335), (.0040, .0062, .0052), .003, carve=True)
        # eyes: a socket, the lids as a thicker ball round the eye, an almond cut in them
        F.ball((sg * EYE[0], -.0960, EYE[2]), (.0195, .0215, .0125), .013, carve=True)
        F.ball((sg * EYE[0], EYE[1], EYE[2]), BALL_R + .0026, .006)
        tall = [.0034, .004, .0043, .0038, .0037, .0033, .0032, .0034][i]

        def almond(x, y, z, sg=sg):
            u = (x - sg * EYE[0]) * sg; w = z - EYE[2] - .06 * u + .0008
            lid = np.where(w > 0, tall, tall * .85) * (1 - np.clip(np.abs(u) / .0146, 0, 1.2) ** 2.2)
            return np.maximum(np.abs(w) - lid, y - (EYE[1] + .004))
        F.shape((sg * EYE[0] - .017, -.10, EYE[2] - .012), (sg * EYE[0] + .017, EYE[1] + .006, EYE[2] + .012), almond, .0016, True)
        # ears
        big = .0755 * (.5 + wide / 2) + .0035
        out = v3(sg * .92, -.39, 0); back = v3(sg * .39, .92, 0); up = v3(0, .14, .99)
        F.ball((sg * big, .018, .002), (.0066, .0185, .0310), .006, axes=[out, back, up])
        F.ball((sg * (big + .0075), .0135, .0060), (.0062, .0105, .0190), .004, carve=True, axes=[out, back, up])
        F.ball((sg * (big - .001), .0070, -.0215), (.0060, .0085, .0095), .006)
    # mouth: lips bent round the teeth, corners up or down
    def lips(z0, width, high, deep, y0):
        def fn(x, y, z):
            q = (x / width)
            zz = z - z0 - .0048 * smile * q * q; yy = y - y0 - 8.5 * x * x
            r = np.sqrt(q * q + (yy / deep) ** 2 + (zz / high) ** 2)
            return (r - 1) * high
        return fn
    grin = g("grin", False)
    part_z = -.055
    gap = .0032 if grin else .0011
    wm = .0255 + .003 * max(smile, 0)
    F.shape((-.035, -.115, -.085), (.035, -.07, -.035), lips(part_z + .0045 + gap * .5, wm, .0050, .0085, -.0915), .004)
    F.shape((-.035, -.115, -.090), (.035, -.07, -.040), lips(part_z - .0052 - gap * .8, wm * .86, .0062, .0095, -.0905), .004)

    def slot(x, y, z):
        q = x / (wm + .001)
        zz = z - part_z - .0048 * smile * q * q
        return np.maximum(np.abs(zz) - (gap + .0004) * np.clip(1 - np.abs(q) ** 2.5, 0, 1), np.abs(x) - wm)
    F.shape((-.034, -.120, -.075), (.034, -.0780 if grin else -.0900, -.045), slot, .0014, True)
    F.d = F.d.astype(np.float32)
    H = Field(F.lo, F.lo + (F.n - 1) * F.h, F.h)        # hair and brows
    X, Y, Z = H.all()
    H.d = hair(P, skull, F.d, X, Y, Z, i)
    H.d = H.d + (.0011 * noise((X, Y, Z), 700, 21, (1, .5, .5))).astype(np.float32)
    H.d = np.maximum(H.d, F.h * .4 - (Z - F.lo[2] - F.h * 2)).astype(np.float32)
    v, f = F.mesh(.34); v, f = without(v, f, H.at(v) < -.005)
    part = Part()
    x, y, z = v.T
    c = tone(v.T, skin, i)
    red = np.zeros(len(v))
    for at, r, a in [((0, -.112, -.022), .020, .55), ((.045, -.068, -.022), .030, .38), ((-.045, -.068, -.022), .030, .38), ((.080, .016, .004), .032, .45), ((-.080, .016, .004), .032, .45), ((0, -.085, -.10), .02, .18)]:
        red = np.maximum(red, a * step(r, r * .2, np.linalg.norm(v - np.array(at), axis=1)))
    c = c * (1 - red[:, None] * v3(.02, .30, .34) * (1.2 + .8 * g("age", 0)))
    lip = np.zeros(len(v))
    for zz0, ww, hh in ((part_z + .0045 + gap * .5, wm * .96, .0044), (part_z - .0052 - gap * .8, wm * .84, .0056)):
        q = x / ww
        lip = np.maximum(lip, step(1.25, .85, np.sqrt(q * q + ((z - zz0 - .0048 * smile * q * q) / hh) ** 2)) * (y < -.078))
    c = c * (1 - lip[:, None]) + c * v3(.86, .56, .55) * lip[:, None]
    q = x / wm
    slit = (np.abs(z - part_z - .0048 * smile * q * q) < gap + .0016) & (np.abs(x) < wm) & (y < -.07) & (y > (-.094 if grin else -.098) + 8.5 * x * x)
    c[slit] = c[slit] * v3(.30, .16, .15)
    under = np.zeros(len(v))
    for sg in (-1, 1):
        under = np.maximum(under, step(.017, .006, np.sqrt((x - sg * .030) ** 2 + ((z + .0055) * 1.5) ** 2)) * (y < -.05))
    c = c * (1 - under[:, None] * v3(.16, .26, .16) * (1.6 if i == 1 else .8))
    dirt = step(.52 - .14 * g("dirty", 0), .85, noise(v.T, 38, 330 + i) * .5 + .5) * step(.02, -.03, y) * .5
    part.add(v, f, c if i == BARE else portrait(i,v,c), .73, None, F.shade(v,.012), dirt*.15)

    # ---- eyes, teeth
    eyes_start = part.count
    for sg in (-1, 1):
        e, ff, cc = eyeball(P["eyes"], tired=i == 1)
        part.add(e + v3(sg * EYE[0], EYE[1], EYE[2]), ff, cc*(.32 if i == BARE else .72), .24)
    eyes = slice(eyes_start, part.count)
    if grin:
        tv, tf, tc = teeth(smile, part_z, wm, g("gap", False))
        part.add(tv, tf, tc, .25)

    v, f = H.mesh(.40); v, f = without(v, f, F.at(v) < -.0015)
    if len(v):
        strand = noise(v.T, 330, 23, (1.6, .35, .5))[:, None]; tuft = noise(v.T, 90, 24)[:, None]
        c = hc * (1 + .30 * strand + .22 * tuft)
        part.add(v, f, c, .62, None, H.shade(v, .012))
        if i in (0,3,4):
            locks(part,H,i)
    s *= 1.05                                           # a little big, as in life with hair on
    if i == BARE:
        awokado_uv(part, eyes)
    shape = [1.035, 1, .985] if i == BARE else [1.095, 1, .935]
    A = np.eye(4); A[:3, :3] = R @ np.diag(shape) * s; A[:3, 3] = pivot + R @ centre * s
    ob = part.build("P%d_head" % i, at=pivot, move=A)
    lids = Part()
    for sg in (-1, 1):
        n1, n2 = 15, 12
        vv = []
        for a in np.linspace(-1.15, 1.15, n1):
            for b in np.linspace(-.62, .62, n2):
                r = BALL_R + .0015
                vv.append((r * math.sin(a) * math.cos(b), -r * math.cos(a) * math.cos(b), r * math.sin(b)))
        ff = [(a * n2 + b, a * n2 + n2 + b, a * n2 + n2 + b + 1, a * n2 + b + 1) for a in range(n1 - 1) for b in range(n2 - 1)]
        vv = np.array(vv)
        cc = np.where(np.abs(vv[:, 2:] + .0035) < .0009, skin * v3(.35, .28, .28), skin * v3(.90, .80, .78))
        lids.add(vv + v3(sg * EYE[0], EYE[1], EYE[2]), ff, cc, .55)
    A2 = A.copy(); A2[:3, 3] -= pivot
    lids.build("P%d_lids" % i, parent=ob, move=A2)
    return part.count


def locks(part, field, i):
    """Short tapered locks on the three longer fringes, following the hair surface."""
    rng = np.random.default_rng(430+i)
    n = 92
    ends = rng.uniform(-.060, .060, n)
    sweep = {0: .019, 3: .020*np.sign(ends), 4: -.011}[i]
    roots = ends - sweep + rng.normal(0,.004,n)
    low = rng.uniform(.026,.046,n) + (.025*np.exp(-(ends/.017)**2) if i == 3 else 0)
    pts, faces, colors = [], [], []
    f = np.linspace(0,1,7)
    for k in range(n):
        xx = roots[k]*(1-f)+ends[k]*f
        zz = .112*(1-f)+low[k]*f
        yy = np.linspace(-.131,-.016,56)
        probe = np.stack(np.broadcast_arrays(xx[:,None],yy,zz[:,None]),axis=-1)
        inside = field.at(probe.reshape(-1,3)).reshape(len(f),-1)<0
        surface = yy[inside.argmax(axis=1)]
        if not inside[:4].any(axis=1).all():
            continue
        curve = np.polyval(np.polyfit(f[:5],surface[:5],2),f)
        curve[5:] = np.clip(curve[5:],surface[4]-.006,surface[4]+.004)
        curve -= .003*np.sin(np.pi*f)
        colour = TEAM[i]["hc"]*rng.uniform(.66,1.42)
        radius = rng.uniform(.001,.0035)*(1-f**2+.03)
        for j in range(len(f)):
            p = len(pts)
            pts.extend([(xx[j]-radius[j],curve[j],zz[j]),(xx[j]+radius[j],curve[j],zz[j])])
            colors.extend([colour,colour*.82])
            if j:
                faces.append((p-2,p,p+1,p-1))
    part.add(pts,faces,colors,.65)


def hairline(y):
    return np.interp(y, [-.100, -.078, -.060, -.040, -.022, -.012, .000, .024, .040, .060, .110],
                     [.086, .082, .066, .046, .030, -.014, .006, .036, .004, -.040, -.062])


def hair(P, skull, face, X, Y, Z, i):
    """Distance field of the haircut and eyebrows."""
    style = P["hair"]
    p = (X, Y, Z)
    line = Z - hairline(Y) + .004 * noise(p, 160, 31)
    inside = step(-.004, .010, line)
    top = step(.045, .105, Z)
    comb = noise(p, 300, 32, (1.9, .22, .45))           # strands run from the brow to the nape
    t = np.full(skull.shape, -.02, np.float32)
    if style in ("sweep","curtains","crop","fringe","taper","crew"):
        height, fringe = {"sweep":(.016,.047), "curtains":(.012,.042), "crop":(.010,.041),
                          "fringe":(.012,.044), "taper":(.011,.026), "crew":(.004,.006)}[style]
        front = step(-.044,-.075,Y)
        strand = noise(p,120,33+i,(1.15,.42,.38))
        part = np.exp(-((X+.005)/.014)**2) if style=="curtains" else 0
        line += front*(fringe + .008*strand - .022*part)
        inside = step(-.004,.008,line)
        t = .004 + height*(top + .78*front*(1-top)) + (.002*comb + .003*strand)*(top+front*.45)
        if style in ("taper","crew","crop"):
            t *= .35+.65*step(.03,.075,Z)
        if style=="curtains":
            t -= .010*part*front
    elif style == "awokado":
        # A close cut over the temples. The portrait already includes his brows.
        close = (.0025 + .005*top + .0007*comb) * (.22 + .78*step(-.078,-.035,Y))
        edge = Z - hairline(Y) + .018*step(-.04,-.08,Y) + .001*comb
        return (skull - close + .015*step(.022,-.006,edge)).astype(np.float32)
    elif style == "buzz":
        t = np.full(skull.shape, .0026)
    t = t * inside * (.38 + .62 * step(.0, .042, line)) - .012 * (1 - inside)
    d = skull - t
    ax = np.abs(X)
    bz = .034 - ((ax - .037) / .024) ** 2 * .0060 * (1.3 - .4 * P["brow"])
    bush = .0046 * P["brow"] ** .6 * step(.062, .030, ax)
    brow = step(1.35, .65, np.sqrt(((Z - bz) / bush.clip(.0005)) ** 2 + (np.clip(np.abs(ax - .032) - .013, 0, 1) / .008) ** 2)) * step(-.035, -.055, Y)
    b = brow * (.0025 * P["brow"] ** .5 + .0007 * noise(p,340,38)) - (1 - brow) * .006
    return np.minimum(d, face - b).astype(np.float32)


def eyeball(iris, tired=False):
    rings = [.004, .10, .205, .225, .33, .455, .485, .56, .75, 1.0, 1.3, 1.7]       # angle from the middle of the pupil
    n = 24; v, c = [], []
    white = lin(226, 206, 200) if tired else lin(232, 226, 220)
    for a in rings:
        for t in np.linspace(0, 2 * math.pi, n, endpoint=False):
            v.append((BALL_R * math.sin(a) * math.cos(t), -BALL_R * math.cos(a), BALL_R * math.sin(a) * math.sin(t)))
            if a < .21: k = v3(.004, .004, .004)
            elif a < .46: k = iris * (1.15 + .35 * math.sin(t * 9) * (a > .3)) * (1.25 if a > .3 else .8)
            elif a < .49: k = iris * .25
            else: k = white * (1 - .25 * max(0, a - .7)) * (v3(1, .86, .84) if a > .9 else 1)
            c.append(k)
    f = [(a * n + k, a * n + n + k, a * n + n + (k + 1) % n, a * n + (k + 1) % n) for a in range(len(rings) - 1) for k in range(n)]
    return np.array(v), f, np.array(c)


def teeth(smile, z0, wm, gap):
    v, f, c = [], [], []
    cols = 41
    for row, z in enumerate((.0075, .0045, -.0018, -.0026, -.0032, -.0085)):
        for k in range(cols):
            x = (k / (cols - 1) * 2 - 1) * wm * .97; q = x / wm
            v.append((x, -.0890 + 9.5 * x * x + (.0016 if row == 3 else 0), z0 + z + .0048 * smile * q * q))
            tooth = abs(((x / .0074) + .5) % 1 - .5)            # near .5: between two teeth
            col = lin(222, 208, 176) * (1 - .55 * step(.40, .5, tooth)) * (1 - .45 * abs(q) ** 3)
            if row == 3: col = col * .15
            if gap and .0037 < x < .0111 and row < 3: col = v3(.012, .006, .006)
            c.append(col)
    for r in range(5):
        for k in range(cols - 1):
            f.append((r * cols + k, r * cols + cols + k, r * cols + cols + k + 1, r * cols + k + 1))
    return np.array(v), f, np.array(c)


only = [int(k) for k in sys.argv[sys.argv.index("--") + 1].split(",")] if "--" in sys.argv else range(8)
for i in only:
    T = transform(i)
    print("player", i, "body", body(i, T), "head", head(i, T), "vertices", flush=True)
name = "ekipa.glb" if len(only) == 8 else "proba_%s.glb" % "_".join(map(str, only))
where = OUT if len(only) == 8 else os.path.join(ROOT, "out", "lemiesz")
bpy.ops.export_scene.gltf(filepath=os.path.join(where, name), export_format="GLB", export_yup=True, export_animations=False,
                          export_vertex_color="ACTIVE", export_normals=True)
print("Exported", name)
