"""Cars and vans in place of the box-built ones. Used by realism.py.

Each old vehicle is found by its tyre and tail-lamp materials; the new one takes its place, heading,
name and paint. The bodies follow no particular make. Sizes in metres, front towards +x, z = 0 on the ground.

How a body is made: two shells stand on each other, the lower body and the cabin. A shell is a stack of
plan outlines (front, rounded corner, side, rounded corner, rear), one for each height, so the front of the
car is a real upright face with a bumper. A shell is unrolled to a flat sheet (S along the outline, z up);
windows, lamps, gaps and wheel arches are drawn there as polygons, the sheet is triangulated along their
edges and rolled back. Bonnet, boot lid and roof are lids laid over the upper rim.
"""
import math
import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.geometry import delaunay_2d_cdt

SLOTS = ("paint", "glass", "tyre", "alloy", "black", "red", "lamp", "plate", "amber", "lens", "inside", "white")
PAINT, GLASS, TYRE, ALLOY, BLACK, RED, LAMP, PLATE, AMBER, LENS, INSIDE, WHITE = range(len(SLOTS))
HOLE = -1


# ------------------------------------------------------------------ curves
class Curve:
    """Monotone cubic through (x, y) keys: smooth, no overshoot, constant outside."""
    def __init__(self, *keys):
        k = np.array(sorted(keys), float)
        self.x, self.y = k[:, 0], k[:, 1]
        self.h, d = np.diff(self.x), np.diff(self.y) / np.diff(self.x)
        m = np.zeros_like(self.y)
        for i in range(1, len(m) - 1):
            if d[i - 1] * d[i] > 0:
                a, b = 2 * self.h[i] + self.h[i - 1], self.h[i] + 2 * self.h[i - 1]
                m[i] = (a + b) / (a / d[i - 1] + b / d[i])
        m[0], m[-1] = d[0], d[-1]
        self.m = m

    def __call__(self, x):
        x = np.clip(np.asarray(x, float), self.x[0], self.x[-1])
        i = np.clip(np.searchsorted(self.x, x) - 1, 0, len(self.h) - 1)
        h, t = self.h[i], (x - self.x[i]) / self.h[i]
        return ((1 + 2 * t) * (1 - t) ** 2 * self.y[i] + t * (1 - t) ** 2 * h * self.m[i]
                + t * t * (3 - 2 * t) * self.y[i + 1] + t * t * (t - 1) * h * self.m[i + 1])


def dense(poly, step=0.035, closed=True):
    p = np.asarray(poly, float)
    out = []
    for a, b in zip(p, np.roll(p, -1, 0) if closed else p[1:]):
        n = max(1, int(math.ceil(np.linalg.norm(b - a) / step)))
        out += [a + (b - a) * k / n for k in range(n)]
    return np.array(out if closed else out + [p[-1]])


def soft(poly, r):
    """Polygon with rounded corners; r is one radius or one for each corner."""
    p = np.asarray(poly, float)
    n = len(p)
    rs = [r] * n if np.isscalar(r) else r
    out = []
    for i in range(n):
        a, b, c = p[i - 1], p[i], p[(i + 1) % n]
        la, lc = np.linalg.norm(a - b), np.linalg.norm(c - b)
        q = min(rs[i], la * 0.45, lc * 0.45)
        if q < 1e-4:
            out.append(b)
            continue
        s, e = b + (a - b) / la * q, b + (c - b) / lc * q
        out += [(1 - t) ** 2 * s + 2 * t * (1 - t) * b + t * t * e for t in (0, 0.2, 0.4, 0.6, 0.8, 1)]
    return np.array(out)


def grow(poly, d):
    """Moves the edges of a polygon outwards by d."""
    p = np.asarray(poly, float)
    area = 0.5 * np.sum(p[:, 0] * np.roll(p[:, 1], -1) - np.roll(p[:, 0], -1) * p[:, 1])
    e = np.roll(p, -1, 0) - p
    e /= np.maximum(np.linalg.norm(e, axis=1, keepdims=True), 1e-9)
    n = np.stack([e[:, 1], -e[:, 0]], 1) * np.sign(area)
    m = n + np.roll(n, 1, 0)
    m /= np.maximum((m * m).sum(1, keepdims=True), 0.6) / 2
    return p + m * d


def band(path, width):
    """Closed polygon of the given width along an open line."""
    p = np.asarray(path, float)
    t = np.gradient(p, axis=0)
    t /= np.linalg.norm(t, axis=1, keepdims=True)
    n = np.stack([-t[:, 1], t[:, 0]], 1) * width / 2
    return np.concatenate([p + n, (p - n)[::-1]])


def bend(points, step=0.045):
    """Smooth open line through a few points."""
    p = np.asarray(points, float)
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    t = np.linspace(0, d[-1], max(3, int(d[-1] / step)))
    return np.stack([Curve(*zip(d, p[:, k]))(t) for k in (0, 1)], 1)


def inside(poly, q):
    p, r = np.asarray(poly), np.roll(poly, -1, 0)
    hit = np.zeros(len(q), bool)
    for a, b in zip(p, r):
        if a[1] == b[1]:
            continue
        cross = (a[1] > q[:, 1]) != (b[1] > q[:, 1])
        hit ^= cross & (q[:, 0] < (b[0] - a[0]) * (q[:, 1] - a[1]) / (b[1] - a[1]) + a[0])
    return hit


def near(polys, q, limit):
    """True for points closer than limit to an edge."""
    out = np.zeros(len(q), bool)
    for p in polys:
        a, b = np.asarray(p), np.roll(p, -1, 0)
        ab = b - a
        t = np.clip(((q[:, None] - a) * ab).sum(2) / np.maximum((ab * ab).sum(1), 1e-12), 0, 1)
        out |= (np.linalg.norm(q[:, None] - (a + ab * t[..., None]), axis=2) < limit).any(1)
    return out


# ------------------------------------------------------------------ mesh store
class Store:
    """Triangles with their own corner normals."""
    def __init__(self):
        self.p, self.n, self.m = [], [], []

    def add(self, p, n, mat):
        p, n = np.asarray(p, float).reshape(-1, 3, 3), np.asarray(n, float).reshape(-1, 3, 3)
        area = np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1)
        ok = area > 1e-9
        self.p.append(p[ok]); self.n.append(n[ok])
        self.m.append(np.broadcast_to(np.asarray(mat, int), len(p))[ok])

    def add_bmesh(self, bm, angle=38):
        me = bpy.data.meshes.new("part")
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        bm.to_mesh(me); bm.free()
        me.set_sharp_from_angle(angle=math.radians(angle))
        co = np.zeros(len(me.vertices) * 3); me.vertices.foreach_get("co", co)
        ix = np.zeros(len(me.loops), int); me.loops.foreach_get("vertex_index", ix)
        nr = np.array([c.vector for c in me.corner_normals])
        mi = np.zeros(len(me.polygons), int); me.polygons.foreach_get("material_index", mi)
        self.add(co.reshape(-1, 3)[ix], nr, mi)
        bpy.data.meshes.remove(me)

    def arrays(self):
        return np.concatenate(self.p), np.concatenate(self.n), np.concatenate(self.m)

    def mirror(self):
        """Adds the other half of the car."""
        p, n, m = self.arrays()
        f = np.array([1, -1, 1])
        self.add((p * f)[:, ::-1], (n * f)[:, ::-1], m)


def make_mesh(name, p, n, m):
    flat = p.reshape(-1, 3)
    key, first, inv = np.unique(np.round(flat, 5), axis=0, return_index=True, return_inverse=True)
    tri = inv.reshape(-1, 3)
    good = (tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 0] != tri[:, 2])
    _, once = np.unique(np.sort(tri, 1), axis=0, return_index=True)     # the same face twice confuses Blender
    keep = np.zeros(len(tri), bool); keep[once] = True
    keep &= good
    tri, n, m = tri[keep], n[keep], m[keep]
    me = bpy.data.meshes.new(name)
    me.from_pydata(flat[first].tolist(), [], tri.tolist())
    me.polygons.foreach_set("material_index", m.astype(np.int32))
    me.polygons.foreach_set("use_smooth", np.ones(len(tri), bool))
    n = n / np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-9)
    me.normals_split_custom_set(n.astype(np.float32).reshape(-1, 3))
    me.update()
    return me


def sheet(store, domain, regions, point, grid, base=PAINT, back=None, stretch=1.0):
    """Triangulates a flat sheet along the outlines of its regions and maps it to the car.

    regions: (polygon, material or HOLE, depth); a later one covers an earlier one. Regions of different
    depth are joined by a wall. back: (material, distance) adds an inner skin behind the painted parts.
    stretch: heights are multiplied by this while triangulating, for grids with rows closer than columns.
    """
    polys = [np.asarray(domain)] + [np.asarray(r[0]) for r in regions]
    grid = grid[inside(domain, grid)]
    grid = grid[~near(polys, grid, 0.007)]
    verts, edges = [], []
    for p in polys:
        o = len(verts)
        verts += [Vector(v) for v in p]
        edges += [(o + i, o + (i + 1) % len(p)) for i in range(len(p))]
    verts += [Vector(v) for v in grid]
    v2, _, tris, *_ = delaunay_2d_cdt([Vector((v[0], v[1] * stretch)) for v in verts], edges, [], 0, 1e-5)
    uv = np.array([(v[0], v[1] / stretch) for v in v2])
    tris = np.array([t for t in tris if len(t) == 3])
    mid = uv[tris].mean(1)
    keep = inside(domain, mid)
    tris, mid = tris[keep], mid[keep]
    a, b, c = (uv[tris[:, k]] for k in range(3))
    flip = np.cross(b - a, c - a) < 0
    tris[flip] = tris[flip][:, ::-1]
    mat, depth = np.full(len(tris), base), np.zeros(len(tris))
    for poly, m, d in regions:
        hit = inside(poly, mid)
        mat[hit], depth[hit] = m, d
    corners = uv[tris]                                            # normals a little inside each triangle
    q = (corners + (mid[:, None] - corners) * 0.02).reshape(-1, 2)
    e = 4e-4
    du = point(q + [e, 0]) - point(q - [e, 0])
    dv = point(q + [0, e]) - point(q - [0, e])
    nr = np.cross(du, dv)
    nr /= np.maximum(np.linalg.norm(nr, axis=1, keepdims=True), 1e-12)
    nr = nr.reshape(-1, 3, 3)
    p = point(uv)[tris]
    solid = mat != HOLE
    store.add((p + nr * depth[:, None, None])[solid], nr[solid], mat[solid])
    if back:
        skin = np.isin(mat, (PAINT, BLACK))
        store.add((p - nr * back[1])[skin][:, ::-1], -nr[skin][:, ::-1], back[0])
    # walls between neighbours of different depth
    side = {}
    for t, tri in enumerate(tris):
        for k in range(3):
            side[(tri[k], tri[(k + 1) % 3])] = (t, k)
    wp, wn, wm = [], [], []
    for (i, j), (t, k) in side.items():
        o = side.get((j, i))
        if o is None or depth[t] <= depth[o[0]]:
            continue
        u = o[0]
        A, B = p[t][k], p[t][(k + 1) % 3]
        na, nb = nr[t][k], nr[t][(k + 1) % 3]
        a0, b0, a1, b1 = A + na * depth[t], B + nb * depth[t], A + na * depth[u], B + nb * depth[u]
        w = np.cross(a1 - a0, b0 - a0)
        w /= max(np.linalg.norm(w), 1e-12)
        wp += [(a0, a1, b0), (b0, a1, b1)]
        wn += [(w, w, w)] * 2
        wm += [PAINT if mat[u] == HOLE else (mat[t] if depth[t] > 0 else BLACK)] * 2
    if wp:
        store.add(wp, wn, np.array(wm))
    return uv


# ------------------------------------------------------------------ shells
class Shell:
    """Stack of plan outlines. S runs from the middle of the front over the side to the middle of the rear."""
    def __init__(self, xf, xr, w, top, crown, roll, plan, bow, corner, zref, flare=None):
        self.xf, self.xr, self.w, self.t, self.crown, self.roll, self.plan = xf, xr, w, top, crown, roll, plan
        self.bow, self.corner, self.flare = bow, corner, flare
        (cxf, cyf), (cxr, cyr) = corner
        wr = float(w(zref))
        length = float(xf(zref) - xr(zref))
        self.L = [wr - cyf, math.hypot(cxf, cyf) * 1.1, length - bow[0] - bow[1] - cxf - cxr, math.hypot(cxr, cyr) * 1.1, wr - cyr]
        self.c = np.concatenate([[0], np.cumsum(self.L)])
        s = self.table = np.unique(np.concatenate([np.linspace(a, b, 90) for a, b in zip(self.c, self.c[1:])]))
        z = np.full(len(s), zref)
        for _ in range(12):                                       # the rim lies where outline and lid meet
            x, y = self.outline(s, z, self.roll(self.rim_x if _ else np.zeros(len(s))))
            self.rim_x = x
            z = self.lid(x, y)
        self.rim_z, self.rim_r = z, self.roll(x)

    def half(self, x):
        """Half width of the lid at x."""
        return (self.w(self.t(x)) - self.roll(x)) * self.plan(x)

    def lid(self, x, y):
        return self.t(x) + self.crown(x) * (1 - np.minimum(np.abs(y) / self.half(x), 1) ** 2)

    def ends(self, z, e=0.0):
        """x where the straight side starts and ends."""
        return (self.xf(z) - e - self.bow[0] - self.corner[0][0], self.xr(z) + e + self.bow[1] + self.corner[1][0])

    def outline(self, s, z, e):
        (cxf, cyf), (cxr, cyr) = self.corner
        xf, xr = self.xf(z) - e, self.xr(z) + e
        def Y(x):
            y = (self.w(z) - e) * self.plan(x)
            return y + self.flare(x, z) if self.flare else y
        xs, xe = self.ends(z, e)
        x, y, m = np.zeros(len(s)), np.zeros(len(s)), np.ones(len(s), bool)
        k = 0.5523
        for end in (0, 1):
            cx, cy = self.corner[end]
            bow, tip, sx, sg = self.bow[end], (xf, xr)[end], (xs, xe)[end], (1, -1)[end]
            u = s if end == 0 else self.c[-1] - s
            L1, L2 = (self.L[0], self.L[1]) if end == 0 else (self.L[4], self.L[3])
            ys = Y(sx)
            yf = ys - cy
            q = u / L1
            a = u <= L1
            x, y = np.where(a, tip - sg * bow * q * q, x), np.where(a, q * yf, y)
            t = np.clip((u - L1) / L2, 0, 1)
            slope = (Y(sx + 1e-3) - Y(sx - 1e-3)) / 2e-3
            p0, p3 = (tip - sg * bow, yf), (sx, ys)
            p1 = (p0[0] - sg * 2 * bow / yf * k * cy, yf + k * cy)
            p2 = (sx + sg * k * cx, ys + slope * sg * k * cx)
            b = (u > L1) & (u <= L1 + L2)
            m &= ~(a | b)
            f = [(1 - t) ** 3, 3 * t * (1 - t) ** 2, 3 * t * t * (1 - t), t ** 3]
            x = np.where(b, sum(w * p[0] for w, p in zip(f, (p0, p1, p2, p3))), x)
            y = np.where(b, sum(w * p[1] for w, p in zip(f, (p0, p1, p2, p3))), y)
        mx = xs + (xe - xs) * (s - self.c[2]) / self.L[2]
        return np.where(m, mx, x), np.where(m, Y(mx), y)

    def top(self, s):
        return np.interp(s, self.table, self.rim_z)

    def point(self, q):
        s, z = np.abs(q[:, 0]), q[:, 1]
        s = np.where(s > self.c[-1], 2 * self.c[-1] - s, s)
        sign = np.where((q[:, 0] < 0) | (q[:, 0] > self.c[-1]), -1, 1)
        r = np.interp(s, self.table, self.rim_r)
        d = np.maximum(self.top(s) - z, 0)
        e = np.where(d < r, r - np.sqrt(np.maximum(r * r - (r - d) ** 2, 0)), 0)
        x, y = self.outline(s, z, e)
        return np.stack([x, y * sign, z], 1)

    # places on the sheet
    def side(self, x, z):
        xs, xe = self.ends(np.asarray(z, float))
        return self.c[2] + (xs - np.asarray(x, float)) / (xs - xe) * self.L[2]

    def on_side(self, pts):
        p = np.asarray(pts, float)
        return np.stack([self.side(p[:, 0], p[:, 1]), p[:, 1]], 1)

    def front(self, y):
        return np.asarray(y, float)

    def rear(self, y):
        return self.c[-1] - np.asarray(y, float)

    def grid(self, z0, zs, step=0.075):
        cols = np.concatenate([np.linspace(a, b, max(2, int(l / st)), endpoint=False) for a, b, l, st in
                               zip(self.c, self.c[1:], self.L, (step * 0.8, 0.030, step, 0.030, step))])
        out = []
        for s in cols:
            t = float(self.top(s))
            z = [v for v in zs if z0 < v < t - 0.075] + [t - f for f in (0.002, 0.006, 0.013, 0.024, 0.04, 0.06)]
            out += [(s, v) for v in z]
        return np.array(out)

    def sheet_outline(self, z0):
        """z0: height of the lower edge, a number or a function of S."""
        s = self.table[::3]
        s = np.append(s, self.c[-1]) if s[-1] != self.c[-1] else s
        low = np.full(len(s), z0) if np.isscalar(z0) else z0(s)
        def end(k):
            t = float(self.top(s[k]))
            z = [v for v in self.rows if low[k] + 0.01 < v < t - 0.075] + [t - f for f in (0.06, 0.04, 0.024, 0.013, 0.006)]
            return np.array([(s[k], v) for v in z if v > low[k] + 0.01]).reshape(-1, 2)
        return np.concatenate([np.stack([s, low], 1), end(-1), np.stack([s, self.top(s)], 1)[::-1], end(0)[::-1]])

    def add_lid(self, store, regions=(), back=None, step=0.065):
        s = self.table[::3]
        s = np.append(s, self.c[-1]) if s[-1] != self.c[-1] else s
        rim = self.point(np.stack([s, self.top(s)], 1))[:, :2]
        ends = np.array([[rim[-1, 0], 0.0], [rim[0, 0], 0.0]])
        rim = np.concatenate([rim[1:-1], dense(ends, 0.05, False)])
        xs, ys = np.arange(rim[:, 0].min(), rim[:, 0].max(), step), np.arange(0.03, 1.0, step)
        grid = np.array([(x, y) for x in xs for y in ys])
        sheet(store, rim, regions, lambda q: np.stack([q[:, 0], q[:, 1], self.lid(q[:, 0], q[:, 1])], 1), grid, back=back)


# ------------------------------------------------------------------ the four bodies
def flares(wheels, r, z0, amount=0.014, wide=0.17):
    def f(x, z):
        out = 0
        for wx in wheels:
            d = np.hypot(np.asarray(x) - wx, np.asarray(z) - z0)
            out = out + amount * np.cos(np.clip(np.abs(d - r) / wide, 0, 1) * math.pi / 2) ** 2
        return out
    return f


def shift(keys, d):
    return [(a, b + d) for a, b in keys]


CAR_FRONT = [(0.16, 1.97), (0.20, 2.02), (0.27, 2.06), (0.35, 2.082), (0.50, 2.086), (0.545, 2.078), (0.565, 2.050),
             (0.585, 2.036), (0.66, 2.018), (0.73, 1.992), (0.80, 1.955), (0.95, 1.86)]
CAR_REAR = [(0.18, -1.95), (0.24, -2.01), (0.33, -2.045), (0.50, -2.052), (0.555, -2.045), (0.575, -2.015),
            (0.592, -1.992), (0.75, -1.990), (0.90, -1.975), (1.05, -1.945)]
CAR_SIDE = [(0.16, 0.785), (0.20, 0.810), (0.25, 0.830), (0.33, 0.843), (0.50, 0.853), (0.64, 0.857), (0.725, 0.856),
            (0.745, 0.850), (0.84, 0.845), (0.95, 0.832), (1.05, 0.815)]
SCREEN = [(0.86, 1.16), (0.95, 1.03), (1.15, 0.73), (1.36, 0.37), (1.52, 0.02)]

BODIES = {
    "hatch": dict(
        wheels=(1.255, -1.255), r=0.300, arch=0.350, xf=CAR_FRONT, xr=CAR_REAR, w=CAR_SIDE,
        top=[(-1.96, 0.985), (-1.2, 0.968), (0.0, 0.940), (0.95, 0.928), (1.4, 0.880), (1.75, 0.812), (1.98, 0.745)],
        gxf=SCREEN, gxr=[(0.86, -1.955), (1.0, -1.915), (1.2, -1.80), (1.37, -1.66), (1.52, -1.50)],
        gw=[(0.86, 0.80), (0.95, 0.778), (1.15, 0.722), (1.36, 0.632), (1.52, 0.56)],
        roof=[(-1.75, 1.360), (-1.4, 1.392), (-0.6, 1.422), (-0.1, 1.420), (0.25, 1.385), (0.5, 1.33)],
        windows=[("front", -0.30), (-0.39, -1.17)], doors=(0.80, -0.345, -1.215), tail="upright", back_glass=(1.03, 0.60)),
    "estate": dict(
        wheels=(1.345, -1.345), r=0.312, arch=0.362, xf=shift(CAR_FRONT, 0.115), xr=shift(CAR_REAR, -0.33), w=shift(CAR_SIDE, 0.010),
        top=[(-2.28, 0.985), (-1.2, 0.968), (0.0, 0.945), (1.05, 0.932), (1.5, 0.885), (1.87, 0.815), (2.09, 0.748)],
        gxf=shift(SCREEN, 0.10), gxr=[(0.86, -2.29), (1.0, -2.265), (1.2, -2.19), (1.38, -2.09), (1.52, -1.98)],
        gw=[(0.86, 0.81), (0.95, 0.788), (1.15, 0.735), (1.38, 0.645), (1.52, 0.58)],
        roof=[(-2.15, 1.385), (-1.6, 1.420), (-0.8, 1.440), (-0.1, 1.435), (0.35, 1.395), (0.6, 1.34)],
        windows=[("front", -0.24), (-0.33, -1.13), (-1.23, -1.98)], doors=(0.89, -0.285, -1.20), tail="upright", back_glass=(1.02, 0.62)),
    "sedan": dict(
        wheels=(1.330, -1.330), r=0.308, arch=0.358, xf=shift(CAR_FRONT, 0.10), xr=shift(CAR_REAR, -0.33), w=shift(CAR_SIDE, 0.007),
        top=[(-2.28, 0.945), (-2.0, 0.975), (-1.5, 0.985), (-0.5, 0.965), (0.4, 0.945), (1.05, 0.930), (1.5, 0.882), (1.87, 0.812), (2.08, 0.746)],
        gxf=shift(SCREEN, 0.09), gxr=[(0.86, -1.86), (1.0, -1.66), (1.15, -1.42), (1.33, -1.08), (1.50, -0.70)],
        gw=[(0.86, 0.80), (0.95, 0.780), (1.15, 0.722), (1.35, 0.632), (1.52, 0.56)],
        roof=[(-1.2, 1.330), (-0.9, 1.372), (-0.5, 1.402), (-0.05, 1.405), (0.33, 1.372), (0.6, 1.32)],
        windows=[("front", -0.26), (-0.35, "rear")], doors=(0.87, -0.305, -1.16), tail="flat", back_glass=(1.02, 0.56)),
    "van": dict(
        wheels=(1.460, -1.460), r=0.328, arch=0.385,
        xf=[(0.20, 2.23), (0.26, 2.29), (0.36, 2.335), (0.56, 2.345), (0.60, 2.335), (0.625, 2.305), (0.645, 2.292), (0.80, 2.265), (0.92, 2.225), (1.15, 2.12)],
        xr=[(0.22, -2.33), (0.28, -2.39), (0.38, -2.425), (0.54, -2.43), (0.58, -2.42), (0.605, -2.375), (0.63, -2.36), (1.25, -2.345)],
        w=[(0.20, 0.835), (0.26, 0.875), (0.36, 0.905), (0.56, 0.918), (0.80, 0.920), (0.98, 0.915), (1.0, 0.908), (1.12, 0.903), (1.25, 0.895)],
        top=[(-2.35, 1.145), (0.0, 1.14), (1.30, 1.13), (1.70, 1.075), (2.0, 0.985), (2.22, 0.900)],
        gxf=[(1.0, 1.98), (1.10, 1.87), (1.50, 1.47), (1.80, 1.16), (2.0, 0.93)],
        gxr=[(1.0, -2.335), (1.5, -2.325), (1.85, -2.29), (2.0, -2.26)],
        gw=[(1.0, 0.882), (1.12, 0.866), (1.5, 0.832), (1.82, 0.785), (2.0, 0.75)],
        roof=[(-2.35, 1.850), (-2.0, 1.895), (0.0, 1.915), (0.7, 1.890), (1.05, 1.845), (1.3, 1.78)],
        windows=[("front", 0.40), (0.24, -0.96), (-1.08, -2.05)], doors=(1.50, 0.32, -1.02), tail="van", back_glass=(1.20, 0.70)),
}
STYLES = {                                                        # body, wheel, black bumpers
    "hatch": ("hatch", "cover", True), "estate": ("estate", "alloy", False), "estate_old": ("estate", "cover", True),
    "sedan": ("sedan", "alloy", False), "bus": ("van", "cover", True), "panel": ("van", "steel", True),
}


def body(style):
    kind, _, dark = STYLES[style]
    b = BODIES[kind]
    van = kind == "van"
    C = lambda name: Curve(*b[name])
    x_front, x_rear = b["xf"][3][1], b["xr"][3][1]
    plan = Curve((x_rear, 0.965), (x_rear + 0.5, 0.988), (-0.2, 1.0), (0.6, 0.998), (x_front - 0.5, 0.975), (x_front, 0.935))
    wz = b["r"] + 0.012
    low = Shell(C("xf"), C("xr"), C("w"), C("top"),
                Curve((x_rear, 0.012), (-1.0, 0.03), (0.9, 0.03), (1.3, 0.042), (x_front - 0.1, 0.030)),
                Curve((x_rear, 0.022), (0.7, 0.024), (1.2, 0.055), (x_front, 0.050)), plan,
                (0.125, 0.060), ((0.30, 0.27), (0.20, 0.20)), 0.70, flares(b["wheels"], b["arch"] + 0.012, wz))
    zc = 1.45 if van else 1.15
    cab = Shell(C("gxf"), C("gxr"), C("gw"), C("roof"), Curve((-2, 0.045), (1, 0.045)), Curve((-2, 0.050), (1, 0.045)),
                Curve((-2.4, 0.955), (-0.6, 1.0), (0.5, 0.995), (1.4, 0.965)), (0.125, 0.055), ((0.105, 0.085), (0.12, 0.10)), zc)
    st = Store()
    regions = []
    put = lambda poly, m, d=0.0: regions.append((poly, m, d))
    gap = lambda path, w=0.0055: put(band(path, w), BLACK)
    bz = 0.605 if van else 0.572                                  # upper edge of the bumpers
    end_f, end_r = low.c[2] + 0.015, low.c[3] - 0.015             # bumpers reach a little round the corners
    total = low.c[-1]

    # ---- front
    bumper = BLACK if dark else PAINT
    z0 = b["w"][0][0]
    s_af = low.side(b["wheels"][0] + b["arch"] * 0.9, 0.45)       # edge of the front wheel arch
    s_ar = low.side(b["wheels"][1] - b["arch"] * 0.9, 0.45)
    if dark:
        put(np.array([(0, z0), (0, bz), (s_af, bz), (s_af, z0)]), BLACK)
        put(np.array([(total, z0), (total, bz), (s_ar, bz), (s_ar, z0)]), BLACK)
    else:
        put(band(dense([(0, 0.455), (end_f + 0.10, 0.455)], closed=False), 0.034), BLACK, 0.006)
        put(band(dense([(total, 0.470), (end_r - 0.10, 0.470)], closed=False), 0.034), BLACK, 0.006)
    gap(dense([(0, bz), (s_af + 0.05, bz)], closed=False), 0.007)
    gap(dense([(total, bz), (s_ar - 0.05, bz)], closed=False), 0.007)
    if van:
        lamp = [(0.50, 0.665), (0.50, 0.815), (low.c[1] + 0.10, 0.845), (low.c[2] - 0.04, 0.850), (low.c[2] - 0.05, 0.700), (low.c[1], 0.660)]
        grille = [(-0.45, 0.672), (0.455, 0.672), (0.455, 0.815), (-0.45, 0.815)]
        intake = [(-0.6, 0.27), (0.56, 0.27), (0.52, 0.365), (-0.6, 0.365)]
    else:
        lamp = [(0.375, 0.602), (0.365, 0.700), (low.c[1], 0.722), (low.c[2] - 0.02, 0.738), (low.c[2] - 0.035, 0.660), (low.c[1] + 0.05, 0.600)]
        grille = [(-0.3, 0.605), (0.325, 0.605), (0.320, 0.695), (-0.3, 0.700)]
        intake = [(-0.5, 0.235), (0.50, 0.235), (0.44, 0.345), (-0.5, 0.345)]
    lamp = dense(soft(lamp, [0.02, 0.02, 0.05, 0.03, 0.05, 0.03]), 0.03)
    clip = lambda p: np.stack([np.maximum(np.asarray(p)[:, 0], 0), np.asarray(p)[:, 1]], 1)
    put(clip(dense(soft(intake, 0.03), 0.04)), BLACK, -0.035)
    put(clip(dense(soft(grille, 0.018), 0.03)), BLACK, -0.030)
    put(grow(lamp, 0.006), BLACK, -0.004)
    put(lamp, LAMP, -0.045)
    if not dark or not van:                                       # fog lamps in the bumper
        fog = soft([(0.55, 0.275), (0.55, 0.345), (0.69, 0.350), (0.67, 0.275)], 0.02)
        put(fog, BLACK, -0.02)
    # ---- rear
    r = lambda pts: np.stack([total - np.asarray(pts, float)[:, 0], np.asarray(pts, float)[:, 1]], 1)
    wr = low.L[4] + low.L[3]                                      # distance from the middle to the side
    if b["tail"] == "upright":
        tail = [(low.L[4] - 0.02, 0.655), (low.L[4] - 0.035, 0.925), (wr + 0.03, 0.935), (wr + 0.06, 0.660)]
        amber = [(low.L[4] - 0.1, 0.800), (low.L[4] - 0.1, 0.862), (wr + 0.12, 0.862), (wr + 0.12, 0.800)]
        white = [(low.L[4] - 0.1, 0.735), (low.L[4] - 0.1, 0.790), (low.L[4] + 0.13, 0.790), (low.L[4] + 0.13, 0.735)]
    elif b["tail"] == "flat":
        tail = [(0.40, 0.690), (0.40, 0.850), (low.L[4], 0.868), (wr + 0.08, 0.868), (wr + 0.05, 0.700), (low.L[4], 0.685)]
        amber = [(low.L[4] + 0.06, 0.60), (low.L[4] + 0.06, 0.90), (wr + 0.12, 0.90), (wr + 0.12, 0.60)]
        white = [(0.42, 0.772), (0.42, 0.90), (0.54, 0.90), (0.54, 0.772)]
    else:
        tail = [(low.L[4] + 0.03, 0.700), (low.L[4] + 0.03, 1.060), (wr + 0.015, 1.060), (wr + 0.02, 0.700)]
        amber = [(low.L[4], 0.930), (low.L[4], 1.10), (wr + 0.12, 1.10), (wr + 0.12, 0.930)]
        white = [(low.L[4], 0.68), (low.L[4], 0.760), (wr + 0.12, 0.760), (wr + 0.12, 0.68)]
    tail = dense(soft(tail, 0.022), 0.03)
    # keep the coloured fields inside the lamp
    def field(rect):
        lo, hi = np.min(rect, 0), np.max(rect, 0)
        q = np.clip(dense(grow(tail, -0.006), 0.012), lo, hi)
        keep = [q[0]]
        for v in q[1:]:
            if np.linalg.norm(v - keep[-1]) > 1e-3:
                keep.append(v)
        return np.array(keep if np.linalg.norm(keep[0] - keep[-1]) > 1e-3 else keep[:-1])
    put(r(grow(tail, 0.005)), BLACK, -0.003)
    put(r(tail), RED, 0.006)
    put(r(field(amber)), AMBER, 0.006)
    put(r(field(white)), WHITE, 0.006)
    pz = 0.70 if van else 0.665                                   # recess for the number plate in the tailgate
    recess = soft([(-0.31, pz - 0.015), (0.31, pz - 0.015), (0.29, pz + 0.150), (-0.31, pz + 0.150)], 0.02)
    recess[:, 0] = np.maximum(recess[:, 0], 0)
    put(r(recess), PAINT, -0.018)
    lid_y = low.L[4] - (0.05 if b["tail"] == "upright" else 0.0)
    if b["tail"] == "flat":
        gap(r(bend([(0.0, bz + 0.022), (0.60, bz + 0.022), (0.655, bz + 0.05), (0.665, 0.80), (0.665, 0.975)])))
    else:
        gap(r(bend([(lid_y, bz), (lid_y + 0.012, 0.80), (lid_y, float(low.top(total - lid_y)))])))
        if van:
            for za, zb in ((bz, pz - 0.016), (0.878, 1.17)):         # the door joint stops at the number plate
                gap(r(dense([(0.0035, za), (0.0035, zb)], closed=False)))

    # ---- side: doors, trim, sills, arches
    f_x, m_x, r_x = b["doors"]
    top_z = lambda x: float(low.t(x)) + 0.05
    aw, ar = b["wheels"][1], b["arch"]
    gap(low.on_side(bend([(f_x, top_z(f_x)), (f_x + 0.02, 0.72), (f_x - 0.01, 0.40), (f_x - 0.10, 0.262)])))
    gap(low.on_side(bend([(m_x, top_z(m_x)), (m_x, 0.60), (m_x + 0.01, 0.262)])))
    sill = [(f_x - 0.10, 0.262), (m_x if style == "panel" else aw + ar + 0.13, 0.262)]
    gap(low.on_side(dense(sill, closed=False)))
    if van:
        gap(low.on_side(bend([(r_x, top_z(r_x)), (r_x, 0.62), (r_x + 0.03, 0.262)])))
        put(low.on_side(band(dense([(m_x - 0.03, 1.03), (-2.10, 1.03)], closed=False), 0.022)), BLACK, -0.008)      # rail of the sliding door
    else:
        a = np.linspace(math.radians(76), math.radians(8), 14)
        gap(low.on_side(np.concatenate([bend([(r_x, top_z(r_x)), (aw + (ar + 0.055) * math.cos(a[0]) - 0.01, wz + (ar + 0.055) * math.sin(a[0]) + 0.06)])[:-1],
                                        [(aw + (ar + 0.055) * math.cos(t), wz + (ar + 0.055) * math.sin(t)) for t in a], [(aw + ar + 0.13, 0.262)]])))
        flap = [(aw - 0.10 + 0.075 * math.cos(t), 0.835 + 0.075 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 28)]
        gap(low.on_side(flap), 0.005)                             # fuel flap
    zt = 0.60 if van else 0.515
    for a0, a1 in ((f_x - 0.03, m_x + 0.02), (m_x - 0.02, aw + ar + 0.045)):
        strip = soft([(a0, zt - 0.026), (a0, zt + 0.026), (a1, zt + 0.026), (a1, zt - 0.026)], 0.008)
        put(low.on_side(dense(strip, 0.05)), BLACK, 0.010)
    if dark:
        put(low.on_side(dense([(b["wheels"][0], z0), (b["wheels"][0], 0.245), (aw, 0.245), (aw, z0)], 0.05)), BLACK)
    blink = soft([(f_x + 0.09, 0.665), (f_x + 0.09, 0.690), (f_x + 0.16, 0.690), (f_x + 0.16, 0.665)], 0.006)
    put(low.on_side(blink), AMBER, 0.006)
    for x in b["wheels"]:
        t = np.linspace(0, 2 * math.pi, 56, endpoint=False)
        put(low.on_side(np.stack([x + ar * np.cos(t), wz + ar * np.sin(t)], 1)), HOLE, -0.028)
    rows = [0.18, 0.205, 0.24, 0.28, 0.33, 0.39, 0.46, 0.52, 0.545, 0.562, 0.575, 0.59, 0.61, 0.65, 0.69, 0.722,
            0.735, 0.75, 0.80, 0.86, 0.92, 0.98, 0.99, 1.0, 1.05]
    low.rows = rows
    dom = low.sheet_outline(z0)
    sheet(st, dom, regions, low.point, low.grid(z0, rows), stretch=3.0)

    # ---- bonnet, rim under the windows, boot lid
    base_z = lambda q: low.lid(q[:, 0], q[:, 1])
    s = cab.table[::4]
    ring = cab.point(np.stack([s, np.full(len(s), low.t(0.0))], 1))
    for _ in range(4):
        ring = cab.point(np.stack([s, base_z(ring)], 1))
    foot = np.interp(cab.table, s, ring[:, 2])                    # height at which the cabin stands on the lid
    hole = ring[:, :2] * [1, 1] + 0
    hole[:, 1] = np.maximum(hole[:, 1] - 0.012, 0)
    x_scr = ring[0, 0]
    hole[:, 0] = np.where(hole[:, 0] > 0, hole[:, 0] - 0.012, hole[:, 0] + 0.012)
    lid = []
    ys = lambda x: float(low.half(x))
    edge = cab.outline(s, np.interp(s, cab.table, foot), np.zeros(len(s)))
    front = np.array([(x, y) for x, y in zip(*edge) if x > x_scr - 0.30])
    scuttle = np.concatenate([front, (front + [0.075, 0.0])[::-1]])       # plastic cover below the windscreen
    lid.append((scuttle, BLACK, -0.006))
    xa = front[-1, 0] + 0.08
    nose = low.point(np.stack([(q := np.linspace(low.c[1] - 0.02, 0, 9)), low.top(q)], 1))[:, :2] - [0.028, 0]
    xb = nose[0, 0] - 0.13
    path = [(x, ys(x) - 0.045 - 0.05 * max(0.0, (x - xa) / (xb - xa)) ** 2) for x in np.linspace(xa, xb, 9)] + [tuple(v) for v in nose]
    hood = soft(path + [(xa, 0.0)], [0] * 8 + [0.10, 0.10] + [0] * 9)
    hood = hood[:np.argmin(np.abs(hood[:, 1]) + (hood[:, 0] < xb) * 9) + 1]
    lid.append((band(hood, 0.007), BLACK, -0.004))
    if b["tail"] == "flat":
        lid.append((band(bend([(edge[0][-1] - 0.05, 0.0), (edge[0][-1] - 0.04, 0.55), (edge[0][-1] - 0.12, 0.665), (low.point(np.array([[total, 0.9]]))[0, 0] - 0.0, 0.665)]), 0.006), BLACK, -0.004))
    lid = [(np.stack([np.asarray(p)[:, 0], np.maximum(np.asarray(p)[:, 1], 0)], 1), m, d) for p, m, d in lid]
    lid.append((np.concatenate([hole, [[hole[-1, 0], 0], [hole[0, 0], 0]]]), HOLE, -0.03))
    low.add_lid(st, lid)

    # ---- cabin
    regions = []
    foot_at = lambda q: np.interp(q, cab.table, foot)
    rail = 0.085 if van else 0.062
    def window(xa, xb):
        """Side window between two x; the ends may lean with the pillars."""
        lo = lambda x: float(low.t(x)) + (0.055 if van else 0.030)
        hi = lambda x: float(cab.t(x)) - rail
        def edge_x(e, z, sign):
            if e == "front":
                return float(cab.ends(z)[0]) - 0.030
            if e == "rear":
                return float(cab.ends(z)[1]) + 0.050
            return e + (0.0 if van else sign * 0.0) - 0.05 * (z - 1.0) * (0 if van else 1)
        pts = []
        za = np.linspace(0, 1, 8)
        def column(e, sign):
            out = []
            for f in za:
                z = 1.15
                for _ in range(6):
                    x = edge_x(e, z, sign)
                    z = lo(x) + (hi(x) - lo(x)) * f
                out.append((x, z))
            return out
        A, B = column(xa, 1), column(xb, -1)
        top = [(x, hi(x)) for x in np.linspace(A[-1][0], B[-1][0], 10)[1:-1]]
        bot = [(x, lo(x)) for x in np.linspace(B[0][0], A[0][0], 10)[1:-1]]
        return np.array(A + top + B[::-1] + bot)
    panes = [cab.on_side(window(*w)) for w in (b["windows"][:1] if style == "panel" else b["windows"])]
    panes = [soft(p, 0.028) for p in panes]
    if not van or style == "bus":                                 # dark pillars between the windows
        lo_x, hi_x = b["windows"][-1][1], b["windows"][0][0]
        whole = window(b["windows"][0][0], b["windows"][-1][1])
        regions.append((grow(soft(cab.on_side(whole), 0.03), 0.014), BLACK, 0.0))
    for p in panes:
        regions.append((grow(p, 0.014), BLACK, 0.0))
    for p in panes:
        regions.append((p, GLASS, -0.007))
    top_f = float(cab.top(0.0))
    gz = float(foot_at(0.0))
    scr = [(0.0, gz + 0.012), (cab.c[1] + 0.025, gz + 0.010), (cab.c[1] + 0.012, top_f - 0.052), (0.0, top_f - 0.045)]
    scr = dense(scr, 0.05)
    regions.append((dense([(0.0, gz - 0.05), (cab.c[1] + 0.042, gz - 0.05), (cab.c[1] + 0.028, top_f - 0.034), (0.0, top_f - 0.028)], 0.05), BLACK, 0.0))
    regions.append((scr, GLASS, -0.004))
    zg, yg = b["back_glass"]
    ct = cab.c[-1]
    zt = float(cab.top(ct)) - (0.13 if van else 0.075)
    if style != "panel":
        back = lambda g: dense(np.maximum(soft([(ct + 0.2, zg - g), (ct - yg - g, zg - g), (ct - yg * 0.93 - g, zt + g), (ct + 0.2, zt + g)], 0.05), -9), 0.05)
        for g, m, d in ((0.016, BLACK, 0.0), (0.0, GLASS, -0.005)):
            p = back(g)
            p[:, 0] = np.minimum(p[:, 0], ct)
            regions.append((p, m, d))
        if van:
            regions.append((dense([(ct, zg - 0.3), (ct - 0.035, zg - 0.3), (ct - 0.035, zt + 0.1), (ct, zt + 0.1)], 0.05), PAINT, 0.0))
    if van:
        regions.append((dense([(ct, 1.0), (ct - 0.003, 1.0), (ct - 0.003, zt + 0.055), (ct, zt + 0.055)], 0.05), BLACK, 0.0))
        regions.append((band(cab.on_side(bend([(m_x, 1.0), (m_x, float(cab.t(m_x)) - 0.055)])), 0.006), BLACK, 0.0) if style == "panel" else
                       (band(dense([(ct, zt + 0.052), (ct - 0.62, zt + 0.052)], closed=False), 0.006), BLACK, 0.0))
    zs = cab.rows = np.arange(0.9, 2.0, 0.07)
    dom = cab.sheet_outline(lambda q: foot_at(q) - 0.02)
    sheet(st, dom, regions, cab.point, cab.grid(0.5, zs), back=(INSIDE, 0.022), stretch=1.8)
    cab.add_lid(st, back=(INSIDE, 0.022), step=0.09)

    # ---- lamp glass: a clear skin over the reflectors
    glass = lamp
    sub = Store()
    sheet(sub, glass, [], low.point, low.grid(z0, rows, 0.05), base=LENS, stretch=2.0)
    st.add(*sub.arrays())
    lamps(st, low, van)

    # ---- tub inside the car, wheel wells, floor
    s = cab.table[::6]
    ring = cab.point(np.stack([s, foot_at(s)], 1)) * [1, 1, 1]
    ring[:, 1] = np.maximum(ring[:, 1] - 0.05, 0)
    ring[:, 0] *= 0.985
    up, down = ring.copy(), ring.copy()
    up[:, 2] += 0.01
    down[:, 2] = 0.42
    for i in range(len(ring) - 1):
        q = (up[i], down[i], down[i + 1], up[i + 1])              # seen from inside
        nrm = np.cross(q[3] - q[0], q[1] - q[0]); nrm /= max(np.linalg.norm(nrm), 1e-9)
        if nrm @ (np.array([0, 0, up[i][2]]) - q[0]) < 0:
            q, nrm = q[::-1], -nrm
        st.add([(q[0], q[1], q[2]), (q[0], q[2], q[3])], [[nrm] * 3] * 2, INSIDE)
    Y = float(low.w(0.4))
    x0, x1 = low.ends(0.4)
    def flat(xa, xb, ya, yb, z, mat):
        p = [np.array(v) for v in ((xa, ya, z), (xb, ya, z), (xb, yb, z), (xa, yb, z))]
        if (np.cross(p[1] - p[0], p[2] - p[0]))[2] < 0:
            p = p[::-1]
        st.add([(p[0], p[1], p[2]), (p[0], p[2], p[3])], [[(0, 0, 1)] * 3] * 2, mat)
        st.add([(p[2], p[1], p[0]), (p[3], p[2], p[0])], [[(0, 0, -1)] * 3] * 2, BLACK)
    flat(ring[:, 0].min(), ring[:, 0].max(), 0, Y - 0.08, 0.42, INSIDE)
    for xa, xb in ((x_front - 0.32, b["wheels"][0] + ar - 0.01), (b["wheels"][0] - ar + 0.01, aw + ar - 0.01), (aw - ar + 0.01, x_rear + 0.08)):
        flat(xa, xb, 0, Y - 0.04 if abs(xa) < 1.5 and abs(xb) < 1.5 else 0.50, 0.225, BLACK)
    for x in b["wheels"]:
        yo = float(low.w(0.6) * plan(x)) - 0.018
        t = np.linspace(-0.45, math.pi + 0.45, 34)
        R = ar + 0.004
        for a0, a1 in zip(t, t[1:]):
            q = [np.array((x + R * math.cos(a), y, wz + R * math.sin(a))) for a, y in ((a0, yo), (a1, yo), (a1, yo - 0.34), (a0, yo - 0.34))]
            n = [np.array((-math.cos(a), 0, -math.sin(a))) for a in (a0, a1, a1, a0)]
            for i, j, k in ((0, 1, 2), (0, 2, 3)):
                if np.cross(q[j] - q[i], q[k] - q[i]) @ n[i] < 0:
                    j, k = k, j
                st.add([(q[i], q[j], q[k])], [(n[i], n[j], n[k])], BLACK)
            c = np.array((x, yo - 0.34, wz))
            tri = (c, q[3], q[2])
            if np.cross(tri[1] - tri[0], tri[2] - tri[0])[1] < 0:
                tri = tri[::-1]
            st.add([tri], [[(0, 1, 0)] * 3], BLACK)
    return st, low, cab, b, plan


# ------------------------------------------------------------------ parts
def lathe(bm, profile, frame, mi, seg=32):
    """Turns (radius, height) pairs around the local z axis of the frame."""
    rings = [[bm.verts.new(frame @ Vector((r * math.cos(a), r * math.sin(a), h)))
              for a in (2 * math.pi * k / seg for k in range(seg))] for r, h in profile]
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            f = bm.faces.new([a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]])
            f.material_index, f.smooth = mi, True


def slab(bm, c, size, mi, turn=None, bevel=0.0, segments=2):
    part = bmesh.new()
    bmesh.ops.create_cube(part, size=1, matrix=Matrix.Diagonal((*size, 1)))
    if bevel:
        bmesh.ops.bevel(part, geom=part.edges[:], offset=bevel, segments=segments, profile=0.6, affect="EDGES", clamp_overlap=True)
    part.transform(Matrix.Translation(c) @ (turn or Matrix.Identity(4)))
    m = {v: bm.verts.new(v.co) for v in part.verts}
    for f in part.faces:
        g = bm.faces.new([m[v] for v in f.verts])
        g.material_index, g.smooth = mi, bool(bevel)
    part.free()


def upright(p, n):
    """Frame at p with z along the outward normal n and y up."""
    z = Vector(n).normalized()
    x = Vector((0, 0, 1)).cross(z).normalized()
    y = z.cross(x)
    return Matrix.Translation(p) @ Matrix((x, y, z)).transposed().to_4x4()


def surface(shell, s, z):
    q = np.array([[s, z]])
    e = 1e-3
    n = np.cross((shell.point(q + [e, 0]) - shell.point(q - [e, 0]))[0], (shell.point(q + [0, e]) - shell.point(q - [0, e]))[0])
    return Vector(shell.point(q)[0]), Vector(n / np.linalg.norm(n))


def lamps(st, low, van):
    """Reflector bowls with bulbs behind the lamp glass."""
    bm = bmesh.new()
    z = 0.752 if van else 0.660
    spots = [(0.595, 0.066, LAMP), (0.735 if van else 0.70, 0.050, LAMP), (low.c[1] + (0.20 if van else 0.24), 0.034, AMBER)]
    if not van:
        spots = [(0.455, 0.040, LAMP), (0.575, 0.043, LAMP), (low.c[1] + 0.235, 0.034, AMBER)]
    for s, r, m in spots:
        p, n = surface(low, s, z + (0.012 if m == AMBER else 0))
        n = (n + Vector((1.6, 0, -n.z))).normalized()
        f = upright(p - n * 0.052, n)
        lathe(bm, [(r * 1.02, 0.040), (r, 0.042), (r * 0.93, 0.026), (r * 0.70, 0.010), (r * 0.35, 0.002), (r * 0.16, 0.0)], f, m, 28)
        lathe(bm, [(r * 0.22, 0.0), (r * 0.22, 0.018), (r * 0.12, 0.026), (0.0005, 0.027)], f, m, 16)
    st.add_bmesh(bm)


def wheel(bm, x, y, r, side, style):
    """y: outer face of the tyre."""
    f = Matrix.Translation((x, side * y, r)) @ Matrix.Rotation(-side * math.pi / 2, 4, "X")       # local z points outwards
    rim = r * 0.635
    lathe(bm, [(rim, -0.185), (r * 0.80, -0.196), (r * 0.94, -0.190), (r * 0.985, -0.172), (r, -0.150), (r, -0.046), (r * 0.985, -0.022),
               (r * 0.94, -0.006), (r * 0.86, 0.0), (r * 0.76, -0.001), (r * 0.69, -0.008), (rim + 0.004, -0.014)], f, TYRE, 36)
    for g in (-0.065, -0.098, -0.131):                    # tread grooves
        lathe(bm, [(r + 0.0010, g - 0.004), (r + 0.0010, g + 0.004)], f, BLACK, 36)
    lathe(bm, [(rim + 0.006, -0.014), (rim + 0.004, -0.005), (rim - 0.006, -0.004), (rim - 0.014, -0.012), (rim - 0.020, -0.05), (rim - 0.024, -0.12)], f, ALLOY, 36)
    lathe(bm, [(rim - 0.02, -0.105), (0.001, -0.105)], f, BLACK, 32)
    spin = lambda a: f @ Matrix.Rotation(a, 4, "Z")
    if style == "alloy":
        lathe(bm, [(0.128, -0.088), (0.128, -0.080), (0.06, -0.080)], f, ALLOY)                    # brake disc
        slab(bm, spin(2.6) @ Vector((0.105, 0, -0.072)), (0.06, 0.13, 0.05), BLACK, spin(2.6).to_3x3().to_4x4(), 0.01)
        for k in range(7):
            m = spin(2 * math.pi * k / 7 + 0.2)
            ro, ri = rim - 0.012, 0.030
            rows = [(ri, 0.024, -0.016), (0.075, 0.0165, -0.012), (0.13, 0.0150, -0.012), (ro - 0.02, 0.0185, -0.014), (ro, 0.026, -0.018)]
            ring = [[bm.verts.new(m @ Vector((q, d, h))) for d, h in ((-w, z - 0.030), (-w, z - 0.005), (-w * 0.6, z), (w * 0.6, z), (w, z - 0.005), (w, z - 0.030))]
                    for q, w, z in rows]
            for a, b in zip(ring, ring[1:]):
                for i in range(5):
                    g = bm.faces.new([a[i], b[i], b[i + 1], a[i + 1]])
                    g.material_index, g.smooth = ALLOY, True
        lathe(bm, [(0.062, -0.040), (0.058, -0.012), (0.036, -0.008), (0.032, -0.004), (0.0005, -0.002)], f, ALLOY)
        for k in range(5):
            lathe(bm, [(0.0075, -0.0095), (0.0075, -0.0085), (0.0004, -0.0085)], spin(2 * math.pi * k / 5) @ Matrix.Translation((0.047, 0, 0)), BLACK, 10)
    elif style == "cover":                                        # plastic wheel cover with slots
        dish = [(rim - 0.002, -0.006), (rim - 0.012, 0.000), (rim * 0.80, 0.004), (rim * 0.62, 0.002), (rim * 0.40, -0.004), (rim * 0.30, -0.002), (0.0005, 0.001)]
        lathe(bm, dish, f, ALLOY, 36)
        h = Curve(*[(a, b) for a, b in dish])
        for k in range(9):
            m = spin(2 * math.pi * k / 9)
            cols = []
            for q in np.linspace(rim * 0.60, rim * 0.90, 5):
                w = 0.010 + 0.016 * (q / rim - 0.55)
                cols.append([bm.verts.new(m @ Vector((q, d * w * 1.5, float(h(q)) + 0.0014))) for d in (-1, 1)])
            for a, b in zip(cols, cols[1:]):
                bm.faces.new([a[0], b[0], b[1], a[1]]).material_index = BLACK
        lathe(bm, [(0.030, 0.0008), (0.030, 0.004), (0.026, 0.005), (0.0005, 0.005)], f, BLACK, 24)
    else:                                                         # bare steel wheel
        lathe(bm, [(rim - 0.018, -0.040), (rim * 0.86, -0.052), (rim * 0.66, -0.030), (rim * 0.48, -0.026), (rim * 0.40, -0.040), (0.05, -0.040)], f, ALLOY, 36)
        for k in range(10):
            lathe(bm, [(0.015, 0), (0.0004, 0)], spin(2 * math.pi * k / 10) @ Matrix.Translation((rim * 0.76, 0, -0.0395)) @ Matrix.Rotation(0.28, 4, "Y"), BLACK, 12)
        lathe(bm, [(0.050, -0.040), (0.046, -0.010), (0.030, -0.004), (0.0005, -0.004)], f, BLACK)
        for k in range(5):
            lathe(bm, [(0.010, -0.040), (0.010, -0.024), (0.0005, -0.022)], spin(2 * math.pi * k / 5) @ Matrix.Translation((0.072, 0, 0)), BLACK, 6)


def seats(bm, x, y, z, width, high):
    slab(bm, (x, y, z), (0.50, width, 0.16), INSIDE, Matrix.Rotation(-0.10, 4, "Y"), 0.045)
    turn = Matrix.Rotation(-0.30, 4, "Y")
    slab(bm, Vector((x - 0.27, y, z + 0.06)) + turn.to_3x3() @ Vector((0, 0, high / 2)), (0.13, width * 0.96, high), INSIDE, turn, 0.045)


def parts(style, low, cab, b, plan):
    """Everything bolted on; returns a bmesh of the whole car (both sides)."""
    kind, rims, dark = STYLES[style]
    van = kind == "van"
    bm = bmesh.new()
    total = low.c[-1]
    for x in b["wheels"]:
        for side in (1, -1):
            wheel(bm, x, float(low.w(0.5) * plan(x)) - 0.024, b["r"], side, rims)
    # door handles
    f_x, m_x, r_x = b["doors"]
    hz = 0.955 if van else 0.800
    for x in ((m_x + 0.13,) if style == "panel" else (m_x + 0.13, (m_x - 0.14) if van else r_x + 0.15)):
        p, n = surface(low, float(low.side(x, hz)), hz)
        for side in (1, -1):
            q = Vector((p.x, side * p.y, p.z))
            tilt = Matrix.Rotation(-side * math.asin(max(-1, min(1, n.z))), 4, "X")
            slab(bm, q + Vector((0, side * 0.001, 0)), (0.175, 0.006, 0.058), BLACK, tilt, 0.002, 1)
            slab(bm, q + Vector((0, side * 0.021, 0.004)), (0.165, 0.016, 0.026), BLACK if dark else PAINT, tilt, 0.007)
    # mirrors on the window corner
    mz = float(low.t(f_x)) + (0.17 if van else 0.085)
    mx = float(cab.ends(mz)[0]) - 0.06
    my = float((cab.w(mz)) * cab.plan(mx))
    size = (0.10, 0.17, 0.25) if van else (0.105, 0.205, 0.125)
    for side in (1, -1):
        turn = Matrix.Rotation(side * 0.16, 4, "Z")
        c = Vector((mx + 0.015, side * (my + 0.055 + size[1] / 2), mz + 0.01))
        slab(bm, c, size, BLACK if dark else PAINT, turn, 0.036, 4)
        slab(bm, c + turn.to_3x3() @ Vector((-size[0] / 2 - 0.0005, 0, 0)), (0.004, size[1] - 0.05, size[2] - 0.035), LAMP, turn, 0.0015, 1)
        slab(bm, (mx + 0.02, side * (my + 0.03), mz - 0.035), (0.055, 0.11, 0.035), BLACK, None, 0.012)
        slab(bm, (mx + 0.01, side * (my - 0.002), mz - 0.015), (0.10, 0.016, 0.085), BLACK, None, 0.006, 1)
    # grille bars, badge, plates
    gz = (0.690, 0.722, 0.754, 0.786) if van else (0.622, 0.644, 0.666, 0.686)
    wide = 0.44 if van else 0.312
    for i, z in enumerate(gz + (0.275, 0.310)):
        pts = [surface(low, s, z)[0] for s in np.linspace(0, wide if z > 0.5 else 0.45, 5)]
        line = [Vector((p.x, -p.y, p.z)) for p in pts[:0:-1]] + pts
        for p, q in zip(line, line[1:]):
            d = q - p
            slab(bm, (p + q) / 2 + Vector((-0.010 if z > 0.5 else -0.022, 0, 0)), (0.016, d.length + 0.002, 0.006 if z > 0.5 else 0.010), BLACK if i % 3 or z < 0.5 else ALLOY, Matrix.Rotation(math.atan2(-d.x, d.y), 4, "Z"))
    p, n = surface(low, 0.0, 0.74 if van else 0.655)
    lathe(bm, [(0.043, -0.012), (0.043, 0.002), (0.039, 0.006), (0.036, 0.003), (0.0005, 0.004)], upright(p, n), ALLOY)
    if not van:                                                   # the joint of the van's rear doors runs there
        p, n = surface(low, total, 0.880 if b["tail"] == "upright" else 0.865)
        lathe(bm, [(0.036, -0.004), (0.036, 0.003), (0.032, 0.006), (0.0005, 0.005)], upright(p, n), ALLOY)
    spots = []
    p, n = surface(low, 0.0, 0.47 if van else 0.435)
    slab(bm, p + Vector((0.004, 0, 0)), (0.022, 0.540, 0.128), BLACK, None, 0.004, 1)
    slab(bm, p + Vector((0.016, 0, 0)), (0.004, 0.520, 0.112), PLATE, None, 0.001, 1)
    spots.append((p + Vector((0.0186, 0, 0)), 1))
    z = 0.775 if van else 0.738
    p, n = surface(low, total, z)
    slab(bm, p + Vector((0.013, 0, 0)), (0.010, 0.535, 0.125), BLACK, None, 0.003, 1)
    slab(bm, p + Vector((0.006, 0, 0)), (0.004, 0.520, 0.112), PLATE, None, 0.001, 1)
    spots.append((p + Vector((0.0034, 0, 0)), -1))
    slab(bm, p + Vector((-0.004, 0, 0.088)), (0.030, 0.36, 0.022), BLACK if dark else ALLOY, None, 0.006)
    # wipers
    for k, (y0, y1) in enumerate(((-0.62, -0.06), (-0.08, 0.50))):
        zs = float(low.lid(np.array([1.0]), np.array([0.0]))[0]) + 0.035
        a = surface(cab, abs(y0), zs + 0.004)
        c = surface(cab, abs(y1), zs + 0.052)
        A, B = Vector((a[0].x, math.copysign(a[0].y, y0), a[0].z)) + a[1] * 0.012, Vector((c[0].x, math.copysign(c[0].y, y1), c[0].z)) + c[1] * 0.012
        d = B - A
        slab(bm, (A + B) / 2, (d.length, 0.011, 0.016), BLACK, d.to_track_quat("X", "Z").to_matrix().to_4x4())
        root = A + Vector((0.09, 0.10, -0.035))
        d = (A * 0.45 + B * 0.55) - root
        slab(bm, root + d / 2 + Vector((0.006, 0, 0.008)), (d.length, 0.016, 0.010), BLACK, d.to_track_quat("X", "Z").to_matrix().to_4x4())
    if b["tail"] == "upright":
        a, n = surface(cab, cab.c[-1], b["back_glass"][0] + 0.02)
        slab(bm, a + n * 0.014 + Vector((0, 0.17, 0.02)), (0.012, 0.36, 0.014), BLACK, Matrix.Rotation(0.06, 4, "X"))
        lathe(bm, [(0.022, -0.01), (0.022, 0.012), (0.0005, 0.016)], upright(a, n), BLACK, 16)
    # roof: aerial, rails
    x = -0.05 if kind != "van" else 0.7
    p = Vector((x, 0.0, float(cab.lid(np.array([x]), np.array([0.0]))[0])))
    slab(bm, p, (0.06, 0.035, 0.02), BLACK, None, 0.008)
    d = Vector((-0.55, 0, 0.83)).normalized()
    slab(bm, p + d * 0.20, (0.0045, 0.0045, 0.40), BLACK, d.to_track_quat("Z", "Y").to_matrix().to_4x4())
    if kind == "estate":
        for side in (1, -1):
            xs = np.linspace(-1.95, 0.12, 14)
            line = [Vector((v, side * float(cab.half(v) - 0.015) * 1.0, float(cab.t(v)) + 0.048)) for v in xs]
            for p, q in zip(line, line[1:]):
                d = q - p
                slab(bm, (p + q) / 2, (d.length + 0.003, 0.022, 0.018), BLACK, d.to_track_quat("X", "Z").to_matrix().to_4x4(), 0.006, 1)
            for i in (0, 4, 9, 13):
                slab(bm, line[i] - Vector((0, 0, 0.026)), (0.07, 0.026, 0.045), BLACK, None, 0.008, 1)
    # exhaust, mud flaps
    x_rear = b["xr"][3][1]
    lathe(bm, [(0.017, -0.10), (0.021, -0.10), (0.021, 0.02), (0.018, 0.02), (0.018, -0.08), (0.0005, -0.08)],
          upright((x_rear + 0.03, 0.45, 0.225), (-1, 0, -0.05)), ALLOY, 18)
    for x in b["wheels"]:
        for side in (1, -1):
            slab(bm, (x - b["arch"] + 0.01, side * (float(low.w(0.4) * plan(x)) - 0.12), 0.235), (0.012, 0.19, 0.17), BLACK, None, 0.004, 1)
    # inside
    dx = float(low.t(0)) - 0.05
    sx, sz = (0.62, 0.86) if van else (-0.02 if kind == "hatch" else 0.05, 0.50)
    front = b["gxf"][1][1]
    slab(bm, (front - 0.30, 0, dx - 0.06), (0.52, 1.36, 0.20), INSIDE, Matrix.Rotation(0.08, 4, "Y"), 0.05)
    slab(bm, (front - 0.47, 0.36, dx + 0.035), (0.18, 0.34, 0.09), INSIDE, None, 0.035)
    wheel_c = Matrix.Translation((sx + 0.44, 0.36, dx - 0.02)) @ Matrix.Rotation(-1.15 if not van else -0.8, 4, "Y")
    seg = [wheel_c @ Vector((0.185 * math.cos(t), 0.185 * math.sin(t), 0)) for t in np.linspace(0, 2 * math.pi, 17)]
    for p, q in zip(seg, seg[1:]):
        d = q - p
        slab(bm, (p + q) / 2, (d.length + 0.006, 0.024, 0.024), BLACK, d.to_track_quat("X", "Z").to_matrix().to_4x4())
    slab(bm, wheel_c.translation, (0.05, 0.34, 0.03), BLACK, wheel_c.to_3x3().to_4x4(), 0.01, 1)
    slab(bm, wheel_c @ Vector((0, 0, 0)), (0.12, 0.12, 0.05), BLACK, wheel_c.to_3x3().to_4x4(), 0.02)
    for y in (0.36, -0.36):
        seats(bm, sx, y, sz, 0.50, 0.58)
        turn = Matrix.Rotation(-0.24, 4, "Y")
        slab(bm, (sx - 0.47, y, sz + 0.71), (0.09, 0.26, 0.17), INSIDE, turn, 0.04)
        slab(bm, (sx - 0.45, y, sz + 0.62), (0.02, 0.14, 0.10), BLACK, turn)
    rows = [(-0.75, sz), (-1.55, sz)] if style == "bus" else [] if van else [(sx - 0.80, sz - (0.05 if kind == "sedan" else 0))]
    for x, z in rows:
        seats(bm, x, 0, z, 1.22, 0.50 if kind == "sedan" else 0.56)
        for y in (0.40, -0.40):
            slab(bm, (x - 0.44, y, z + (0.60 if kind == "sedan" else 0.68)), (0.08, 0.25, 0.12), INSIDE, Matrix.Rotation(-0.24, 4, "Y"), 0.04)
    if style == "panel":
        slab(bm, (0.12, 0, 0.80), (0.03, 1.66, 0.75), INSIDE)
        slab(bm, (0.12, 0, 1.50), (0.03, 1.44, 0.70), INSIDE)
    p, n = surface(cab, 0.0, float(cab.top(0.0)) - 0.12)
    slab(bm, p - n * 0.07, (0.03, 0.22, 0.06), BLACK, None, 0.01)
    if kind in ("hatch", "estate"):                               # cover over the luggage
        slab(bm, (sx - 1.42 - (0.18 if kind == "estate" else 0), 0, 0.935), (0.62 if kind == "hatch" else 0.95, 1.24, 0.02), INSIDE)
    if kind == "sedan":
        slab(bm, (sx - 1.42, 0, 0.955), (0.42, 1.30, 0.03), INSIDE)
    return bm, spots


def lettering(st, spots, text):
    """Blue strip and characters of a number plate."""
    cu = bpy.data.curves.new("plate", "FONT")
    cu.body, cu.size, cu.align_x, cu.align_y, cu.resolution_u = text, 0.105, "CENTER", "CENTER", 2
    ob = bpy.data.objects.new("plate", cu)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    for p, sg in spots:
        x = Vector((0, sg, 0)); z = Vector((sg, 0, 0)); y = z.cross(x)
        f = Matrix.Translation(p + x * 0.022) @ Matrix((x, y, z)).transposed().to_4x4()
        wide = max(v.co.x for v in me.vertices) - min(v.co.x for v in me.vertices)
        f = f @ Matrix.Diagonal((min(1.0, 0.43 / wide), 0.95, 1, 1))
        bm = bmesh.new(); bm.from_mesh(me); bm.transform(f)
        for q in bm.faces:
            q.material_index = BLACK
            q.normal_update()
        st.add_bmesh(bm)
        bm = bmesh.new()
        c = p - x * 0.238
        vs = [bm.verts.new(c + x * a + y * b) for a, b in ((-0.020, -0.052), (0.020, -0.052), (0.020, 0.052), (-0.020, 0.052))]
        bm.faces.new(vs).material_index = len(SLOTS)              # the blue strip
        bm.normal_update()
        st.add_bmesh(bm)
    bpy.data.objects.remove(ob); bpy.data.curves.remove(cu); bpy.data.meshes.remove(me)


_made = {}


def build(style):
    """Triangles of a car of this style, without lettering: (points, normals, slots), plate places."""
    if style not in _made:
        st, low, cab, b, plan = body(style)
        st.mirror()
        bm, spots = parts(style, low, cab, b, plan)
        st.add_bmesh(bm)
        _made[style] = (st.arrays(), spots)
    return _made[style]


def vehicle(name, style, text, place):
    (p, n, m), spots = build(style)
    st = Store()
    st.add(p, n, m)
    lettering(st, spots, text)
    p, n, m = st.arrays()
    r = np.array(place.to_3x3())
    return make_mesh(name, p @ r.T + np.array(place.translation), n @ r.T, m)


# ------------------------------------------------------------------ the scene
STYLE_OF = {
    "Auto klienta": "hatch", "Auto na bocznej drodze": "sedan", "Auto przy garażu": "estate", "Auto za domem": "hatch",
    "Auto za przystankiem": "sedan", "Białe kombi": "estate_old", "Biały samochód dostawczy": "panel",
    "Furgon przy murze": "panel", "Granatowy bus": "bus", "Kombi na podwórzu": "estate", "Kombi na trawie": "estate_old",
    "Kombi przy fladze": "estate_old", "Kombi przy rabacie": "estate", "Samochód przy zatoce": "hatch",
    "Srebrne auto na podwórzu": "hatch", "Srebrne auto przy przyczepie": "estate", "Srebrny sedan przy płocie": "sedan",
}


def slot_materials():
    from realism_materials import plain
    return {
        "glass": plain("Szyba auta", (0.02, 0.026, 0.024), 0.03, 0.0, 0.8), "alloy": plain("Alloy", (0.50, 0.51, 0.53), 0.34, 0.85),
        "black": plain("Car trim", (0.022, 0.022, 0.023), 0.62), "red": plain("Tail lamp", (0.36, 0.008, 0.010), 0.12, 0.0, 0.7),
        "lamp": plain("Head lamp", (0.80, 0.81, 0.83), 0.14, 0.9, 0.8), "plate": plain("Number plate", (0.78, 0.78, 0.75), 0.40),
        "amber": plain("Reflector", (0.62, 0.17, 0.010), 0.16, 0.0, 0.7), "lens": plain("Klosz lampy", (0.75, 0.78, 0.80), 0.03, 0.0, 0.8),
        "inside": plain("Car interior", (0.055, 0.053, 0.052), 0.85), "white": plain("Reversing lamp", (0.62, 0.60, 0.58), 0.12, 0.0, 0.7),
        "blue": plain("Plate strip", (0.010, 0.045, 0.32), 0.40),
    }


def centroid(ob, index):
    me = ob.data
    pts = [me.vertices[v].co for p in me.polygons if p.material_index == index for v in p.vertices]
    return sum(pts, Vector()) / len(pts), min(p.z for p in pts)


def settle(x, y, ground, heading, style, skip):
    """Place of a car with all four wheels on whatever lies under them: lawn, kerb, edge of the road."""
    b, van = BODIES[STYLES[style][0]], STYLES[style][0] == "van"
    turn = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(heading, 4, "Z")
    dg, half = bpy.context.evaluated_depsgraph_get(), 0.82 if van else 0.74
    h = np.full((2, 2), float(ground))
    for i, wx in enumerate(b["wheels"]):
        for j, wy in enumerate((half, -half)):
            at = turn @ Vector((wx, wy, 0))
            at.z = ground + 0.12
            for _ in range(80):
                hit, spot, _n, _i, ob, _m = bpy.context.scene.ray_cast(dg, at, Vector((0, 0, -1)))
                if not hit or spot.z < ground - 0.30:
                    break
                if ob.name not in skip and not ob.name.startswith("Grass"):
                    h[i, j] = spot.z
                    break
                at = spot - Vector((0, 0, 0.001))
    base = b["wheels"][0] - b["wheels"][1]
    pitch, roll = (h[0].mean() - h[1].mean()) / base, (h[:, 0].mean() - h[:, 1].mean()) / (2 * half)
    mid = sum(b["wheels"]) / 2
    plane = np.array([[(wx - mid) * pitch + wy * roll for wy in (half, -half)] for wx in b["wheels"]])
    z = float((h - plane).max()) - 0.008                          # the tyres are pressed a little into the ground
    ex = Vector((1, 0, pitch)).normalized()
    ez = ex.cross(Vector((0, 1, roll))).normalized()
    tilt = Matrix((ex, ez.cross(ex), ez)).transposed().to_4x4()
    return Matrix.Translation((0, 0, z - mid * pitch)) @ turn @ tilt, float((plane + z - h).max())


def replace_vehicles():
    from realism_materials import plain
    mats = slot_materials()
    caravan = bpy.data.objects.get("Przyczepa kempingowa")
    if caravan:                                                   # it was built with a brick material
        caravan.data.materials[0] = plain("Lakier Kremowy", (0.60, 0.565, 0.47), 0.30, 0.0)
    count, new = 0, []
    for ob in sorted(bpy.data.objects, key=lambda o: o.name):
        if ob.type != "MESH":
            continue
        names = [m.name.split(".")[0] if m else "" for m in ob.data.materials]
        if len(ob.data.polygons) == 925 and "FlagRed" in names and "Tyre" in names:
            style, tail = "estate", names.index("FlagRed")
        elif len(ob.data.polygons) == 326 and "Bordowa emalia" in names and "Tyre" in names:
            style, tail = "panel", names.index("Bordowa emalia")
        else:
            continue
        mid, ground = centroid(ob, names.index("Tyre"))
        back, _ = centroid(ob, tail)
        heading = math.atan2(mid.y - back.y, mid.x - back.x)
        paint, tyre = ob.data.materials[0], ob.data.materials[names.index("Tyre")]
        if paint.name.split(".")[0] in ("FrameGrey", "PVCWhite", "RenderWhite", "Granat"):
            # house paints made the bodies matt: give them car paint of the same colour
            src = next(n for n in paint.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value
            colour = tuple(src[:3]) if paint.name.startswith(("FrameGrey", "Granat")) else (0.74, 0.74, 0.72)
            paint = plain("Lakier " + paint.name.split(".")[0], colour, 0.22, 0.15)
        new.append((ob, STYLE_OF.get(ob.name, style), paint, tyre, (mid.x, mid.y, ground, heading)))
    skip = {n[0].name for n in new}
    places = [settle(*n[4], n[1], skip) for n in new]             # before the first of them changes
    for count, ((ob, style, paint, tyre, _at), (place, gap)) in enumerate(zip(new, places), 1):
        if gap > 0.02:
            print(f"  {ob.name}: a wheel hangs {gap * 100:.1f} cm over the ground")
        # "Ś" never stands on a real Polish plate, so no real car carries these numbers
        me = vehicle(ob.name, style, f"MŚC {1948 + count * 37}", Matrix.Identity(4))
        mats["paint"], mats["tyre"] = paint, tyre
        for s in SLOTS + ("blue",):
            me.materials.append(mats[s])
        ob.modifiers.clear()
        ob.data = me
        me.name = f"Vehicle{count:02d}"                           # street.glb.import asks for LODs by this name
        ob.matrix_world = place
    print("Vehicles:", count)
