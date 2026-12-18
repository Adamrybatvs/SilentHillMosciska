"""Wnętrze sklepu GS nr 22 (Mościska), modelowane w układzie świata Godota.

    "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup --python build_shop_interior.py [-- --render <dir>]

Writes godot/shop/sklep_wnetrze.glb. Every coordinate below is a Godot world coordinate (x, y up, z);
a Blender vertex is (x, -z, y), so the glb needs no transform in Godot. The shell of the shop (sklep.py,
"Sklep" in street.glb) is x -155.86..-146.26, z 6.05..16.65, roof 3.12 (back) to 3.58 (front). The door
opening is z 7.25..8.79 up to y 2.54, the shop window z 9.65..12.31 y 1.03..2.63, the small window
z 14.03..15.53 y 2.21..2.60. godot/shop/shop_interior.gd cuts the old front wall, door leaf and the opaque
glass out of the street at run time, puts this model in and gives its materials the textures of
godot/shop/tex (shop_textures.py, shop_labels.py).

Every face carries UVs: in metres (planar on its dominant axis) for the tiled surface textures, or into
the label atlas for printed things (shop_labels.json). Normals are written as custom split normals, so
turned bottles, jars and cans are smooth and boxes stay crisp. Goods come from shop_goods.py and stand
in facings of identical items with handwritten price tags on the shelf edges.

Layout after typical village GS shops (photos found 2026-12-17: a long serving counter across the room,
dial scale and till on it, green shelves of goods behind it, a chilled deli case with white tiles and
hanging sausages, bread, a chest freezer, crates of vegetables, fluorescent tubes, oil-paint dado).
No real brand names on anything.
"""
import bpy, math, random, os, sys, json
from math import sin, cos, pi
from mathutils import Vector

ROOT = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ROOT)
import shop_goods as SG

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
random.seed(22)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
LABEL_UV = json.load(open(os.path.join(ROOT, "shop_labels.json"), encoding="utf-8"))

# ---------------------------------------------------------------- dimensions (Godot world)
XO = -146.256            # outer face of the front wall
XF = -146.56             # inner face of the front wall
XB = -155.56             # inner face of the back wall
ZR, ZL = 6.35, 16.35     # inner faces of the side walls (right / left when you walk in)
FL, CE = 0.12, 2.95      # floor and ceiling
DADO = 1.5               # top of the oil-paint dado (lamperia)
DOOR = (7.25, 8.79, 2.54)
WIN = (9.65, 12.31, 1.03, 2.63)
WIN2 = (14.03, 15.53, 2.21, 2.60)
CX0, CX1 = -153.7, -153.0   # counter: staff side, customer side
HINGE = Vector((-146.25, 0.0, 7.27))
EX, EY, EZ = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))

# ---------------------------------------------------------------- materials
MATS = {}


def lin(c):
    return tuple((x / 12.92) if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c)


def mat(name, col, rough=.6, metal=0.0, emit=None, alpha=1.0):
    if name in MATS:
        return name
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = 6.0
    if alpha < 1:
        b.inputs["Alpha"].default_value = alpha
    MATS[name] = m
    return name


def mats(name, srgb, rough=.5, metal=0.0):
    """Material from an sRGB colour (product colours in shop_goods.py are sRGB)."""
    return mat(name, lin(srgb), rough, metal)


# Names matter: shop_interior.gd gives each of these its texture set (see TEXTURED there).
for args in [("ShopFront", (.80, .78, .70), .86), ("Reveal", (.82, .80, .74), .9),
             ("WallLow", (.36, .52, .42), .32), ("WallUp", (.86, .85, .79), .9), ("DadoLine", (.10, .22, .15), .4),
             ("Skirting", (.05, .12, .08), .4), ("Ceiling", (.88, .88, .85), .92), ("Floor", (.55, .47, .36), .55),
             ("Metal", (.62, .63, .64), .35, 1.0), ("Veneer", (.36, .21, .11), .55), ("VeneerDark", (.20, .11, .06), .6),
             ("Laminate", (.62, .58, .50), .4), ("Enamel", (.86, .86, .84), .3), ("Steel", (.7, .71, .72), .3, 1.0),
             ("Glass", (.75, .85, .85), .05, 0.0, None, .18), ("Curtain", (.92, .92, .9), .9, 0.0, None, .6),
             ("ShelfGreen", (.07, .30, .14), .45), ("ShelfGrey", (.55, .57, .58), .5, .6), ("PriceStrip", (.9, .9, .86), .6),
             ("Tile", (.90, .91, .89), .15), ("Sausage", (.38, .12, .07), .4),
             ("SausageDark", (.22, .07, .04), .45), ("Ham", (.78, .42, .40), .45), ("Cheese", (.88, .68, .18), .5),
             ("Fat", (.85, .78, .70), .5), ("Paper", (.86, .84, .78), .85), ("Ink", (.03, .03, .03), .7),
             ("Red", (.62, .05, .04), .5), ("Tube", (.95, .97, 1.0), .3, 0.0, (.95, .98, 1.0)),
             ("LampHousing", (.85, .85, .83), .5), ("Diffuser", (.9, .9, .88), .4), ("Dial", (.95, .95, .92), .3),
             ("Display", (.1, .6, .25), .3, 0.0, (.1, .8, .3)), ("Plastic", (.18, .18, .19), .5),
             ("FridgeBody", (.75, .10, .08), .35), ("FridgeLight", (.95, .95, .9), .4, 0.0, (1, 1, .95)),
             ("Bread", (.52, .30, .12), .7), ("BreadDark", (.28, .15, .07), .75), ("Crate", (.52, .40, .24), .8),
             ("CrateYellow", (.85, .62, .05), .5), ("CrateRed", (.55, .04, .03), .5), ("Potato", (.48, .36, .20), .85),
             ("Onion", (.70, .45, .15), .6), ("Apple", (.62, .08, .05), .45), ("Mat", (.08, .08, .08), .95),
             ("DoorBrown", (.24, .13, .07), .55), ("Pot", (.55, .25, .12), .8), ("Leaf", (.12, .35, .10), .6),
             ("Gold", (.75, .58, .20), .3, 1.0), ("Cardboard", (.58, .45, .30), .9), ("Labels", (1, 1, 1), .45),
             ("Cable", (.85, .85, .82), .5)]:
    mat(*args)


# ---------------------------------------------------------------- mesh parts in Godot coordinates
def newell(pts):
    n = Vector()
    for i, a in enumerate(pts):
        b = pts[(i + 1) % len(pts)]
        n += Vector(((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y)))
    return n.normalized() if n.length > 1e-12 else Vector((0, 1, 0))


class Part:
    def __init__(self, name, origin=(0, 0, 0)):
        self.name, self.origin = name, Vector(origin)
        self.v, self.f, self.m, self.uv, self.n = [], [], [], [], []

    def poly(self, pts, mt, uv=None, nrm=None):
        i = len(self.v)
        self.v += [Vector(p) for p in pts]
        self.f.append(tuple(range(i, i + len(pts))))
        self.m.append(mt)
        self.uv.append(uv)
        self.n.append(nrm)

    def quad(self, pts, mt, n, uv=None, nrm=None):
        pts = [Vector(p) for p in pts]
        if newell(pts).dot(Vector(n)) < 0:
            pts = pts[::-1]
            uv = uv[::-1] if uv else None
            nrm = nrm[::-1] if nrm else None
        self.poly(pts, mt, uv, nrm)

    def box(self, x0, x1, y0, y1, z0, z1, mt, skip="", b=0.0):
        """mt: material name, or dict by face key (X +x, x -x, Y top, y bottom, Z +z, z -z, '*' default).
        b > 0 chamfers every edge by b (crisp highlights on furniture)."""
        g = (lambda k: mt.get(k, mt.get("*"))) if isinstance(mt, dict) else (lambda k: mt)
        b = min(b, (x1 - x0) / 3, (y1 - y0) / 3, (z1 - z0) / 3)
        lo, hi = (x0, y0, z0), (x1, y1, z1)
        keys = ("xX", "yY", "zZ")
        axes = (EX, EY, EZ)

        def pt(s, a):
            """Corner s (signs), chamfer point lying on the face perpendicular to axis a."""
            return Vector([(hi[i] if s[i] > 0 else lo[i]) - (0 if i == a else s[i] * b) for i in range(3)])

        sq = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
        for a in range(3):
            o = [i for i in range(3) if i != a]
            for sa in (-1, 1):
                k = keys[a][sa > 0]
                if k in skip or not g(k):
                    continue
                corners = []
                for s1, s2 in sq:
                    s = [0, 0, 0]
                    s[a], s[o[0]], s[o[1]] = sa, s1, s2
                    corners.append(pt(s, a))
                self.quad(corners, g(k), axes[a] * sa)
        if b <= 0:
            return
        for a in range(3):                                      # chamfer strips along the edges
            for c in range(a + 1, 3):
                t = 3 - a - c
                for sa in (-1, 1):
                    for sc in (-1, 1):
                        k = keys[a][sa > 0]
                        if not g(k):
                            continue
                        q = []
                        for st, ax in ((-1, a), (1, a), (1, c), (-1, c)):
                            s = [0, 0, 0]
                            s[a], s[c], s[t] = sa, sc, st
                            q.append(pt(s, ax))
                        self.quad(q, g(k), axes[a] * sa + axes[c] * sc)
        for sx in (-1, 1):                                      # corner triangles
            for sy in (-1, 1):
                for sz in (-1, 1):
                    s = (sx, sy, sz)
                    k = keys[1][sy > 0]
                    if g(k):
                        self.quad([pt(s, 0), pt(s, 1), pt(s, 2)], g(k), Vector(s))

    def cyl(self, c, axis, r, h, mt, n=10, caps="ab", r1=None, cap_mat=None, ry=None):
        """Smooth cylinder from c along axis ('x', 'y' or 'z') for length h; r1 = radius at the far end."""
        c = Vector(c)
        r1 = r if r1 is None else r1
        ry = 1.0 if ry is None else ry
        ax = {"x": EX, "y": EY, "z": EZ}[axis]
        u = EY if axis != "y" else EX
        w = ax.cross(u)
        dirs = [(u * cos(2 * pi * k / n) * ry + w * sin(2 * pi * k / n)) for k in range(n)]
        a = [c + d * r for d in dirs]
        bb = [c + ax * h + d * r1 for d in dirs]
        slope = (r - r1) / h if h else 0
        nr = [(d.normalized() + ax * slope).normalized() for d in dirs]
        for k in range(n):
            k1 = (k + 1) % n
            self.quad([a[k], a[k1], bb[k1], bb[k]], mt, dirs[k] + dirs[k1], nrm=[nr[k], nr[k1], nr[k1], nr[k]])
        if "a" in caps:
            self.quad(a[::-1], cap_mat or mt, -ax)
        if "b" in caps and r1 > 0:
            self.quad(bb, cap_mat or mt, ax)

    def ball(self, c, r, mt, n=6, squash=(1, 1, 1)):
        c = Vector(c)
        rings, norms = [], []
        for i in range(n // 2 + 1):
            th = pi * i / (n // 2)
            ring, nr = [], []
            for k in range(n):
                d = Vector((sin(th) * cos(2 * pi * k / n), cos(th), sin(th) * sin(2 * pi * k / n)))
                ring.append(c + Vector((d.x * r * squash[0], d.y * r * squash[1], d.z * r * squash[2])))
                nr.append(Vector((d.x / squash[0], d.y / squash[1], d.z / squash[2])).normalized())
            rings.append(ring)
            norms.append(nr)
        for i in range(len(rings) - 1):
            for k in range(n):
                k1 = (k + 1) % n
                p = [rings[i][k], rings[i][k1], rings[i + 1][k1], rings[i + 1][k]]
                self.quad(p, mt, sum(p, Vector()) / 4 - c, nrm=[norms[i][k], norms[i][k1], norms[i + 1][k1], norms[i + 1][k]])

    def tube(self, pts, r, mt, n=6):
        pts = [Vector(p) for p in pts]
        rings, norms = [], []
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            u = d.cross(EX if abs(d.x) < .9 else EY).normalized()
            w = d.cross(u)
            dirs = [(u * cos(2 * pi * k / n) + w * sin(2 * pi * k / n)) for k in range(n)]
            rings.append([p + q * r for q in dirs])
            norms.append(dirs)
        for i in range(len(rings) - 1):
            for k in range(n):
                k1 = (k + 1) % n
                q = [rings[i][k], rings[i][k1], rings[i + 1][k1], rings[i + 1][k]]
                self.quad(q, mt, norms[i][k] + norms[i][k1], nrm=[norms[i][k], norms[i][k1], norms[i + 1][k1], norms[i + 1][k]])

    def text(self, s, p, right, up, size, mt, lift=.003):
        """Flat text centred on p, reading along `right`, its face towards right x up."""
        cu = bpy.data.curves.new("t", "FONT")
        cu.body = s
        cu.size = size
        cu.align_x, cu.align_y = "CENTER", "CENTER"
        ob = bpy.data.objects.new("t", cu)
        scene.collection.objects.link(ob)
        bpy.context.view_layer.update()
        me = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        p, right, up = Vector(p), Vector(right), Vector(up)
        nrm = right.cross(up).normalized()
        for poly in me.polygons:
            self.quad([p + right * me.vertices[i].co.x + up * me.vertices[i].co.y + nrm * lift for i in poly.vertices], mt, nrm)
        ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh_clear()
        bpy.data.objects.remove(ob)

    def decal(self, key, c, right, up, w, h, lift=.002, mt="Labels"):
        """A flat printed sheet from the label atlas, centred on c, facing right x up."""
        c, right, up = Vector(c), Vector(right).normalized(), Vector(up).normalized()
        nrm = right.cross(up)
        u0, v0, u1, v1 = LABEL_UV[key]
        q = [c + nrm * lift + right * (sx * w / 2) + up * (sy * h / 2) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        self.poly(q, mt, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)])


PARTS = []


def part(name, origin=(0, 0, 0)):
    p = Part(name, origin)
    PARTS.append(p)
    return p


# ---------------------------------------------------------------- goods: packages with printed labels
class Frame:
    """Where a package stands: F = front-left-bottom corner as its viewer sees it, R = viewer's right,
    U = up the label, N = out of the label towards the viewer. Local (r, u, n), n <= 0 goes in."""

    def __init__(self, F, R, U, N):
        self.F, self.R, self.U, self.N = Vector(F), Vector(R).normalized(), Vector(U).normalized(), Vector(N).normalized()

    def at(self, r, u, n):
        return self.F + self.R * r + self.U * u + self.N * n

    def turned(self, dr, du, dn, yaw):
        """Moved by (dr, du, dn) and turned by yaw (radians) about U."""
        R = self.R * cos(yaw) + self.N * sin(yaw)
        N = self.N * cos(yaw) - self.R * sin(yaw)
        return Frame(self.at(dr, du, dn), R, self.U, N)


def footprint(g):
    """(width along R, height along U, depth along -N) of a package."""
    s = g["size"]
    if g["kind"] in ("box", "bag", "packet"):
        return s[0], s[1], s[2]
    return 2 * s[0], s[1], 2 * s[0]


def uvr(key, fu0, fv0, fu1, fv1):
    """Sub-rectangle of a label in the atlas, fractions of its width and height."""
    u0, v0, u1, v1 = LABEL_UV[key]
    return (u0 + (u1 - u0) * fu0, v0 + (v1 - v0) * fv0, u0 + (u1 - u0) * fu1, v0 + (v1 - v0) * fv1)


def rect_uv(r):
    return [(r[0], r[1]), (r[2], r[1]), (r[2], r[3]), (r[0], r[3])]


def package_box(p, g, fr):
    w, h, d = footprint(g)
    k = g["key"]
    A = lambda r, u, n: fr.at(r, u, n)
    top = h
    if g["kind"] == "bag":
        top = h * .9
    p.poly([A(0, 0, 0), A(w, 0, 0), A(w, top, 0), A(0, top, 0)], "Labels", rect_uv(uvr(k, 0, 0, 1, top / h)))
    p.poly([A(w, 0, -d), A(0, 0, -d), A(0, top, -d), A(w, top, -d)], "Labels", rect_uv(uvr(k, 0, 0, 1, top / h)))
    p.poly([A(w, 0, 0), A(w, 0, -d), A(w, top, -d), A(w, top, 0)], "Labels", rect_uv(uvr(k, .9, 0, 1, top / h)))
    p.poly([A(0, 0, -d), A(0, 0, 0), A(0, top, 0), A(0, top, -d)], "Labels", rect_uv(uvr(k, 0, 0, .1, top / h)))
    if g["kind"] == "bag":                                    # folded paper top: a low ridge
        p.poly([A(0, top, 0), A(w, top, 0), A(w, h, -d / 2), A(0, h, -d / 2)], "Labels", rect_uv(uvr(k, 0, .88, 1, 1)))
        p.poly([A(w, top, -d), A(0, top, -d), A(0, h, -d / 2), A(w, h, -d / 2)], "Labels", rect_uv(uvr(k, 0, .88, 1, 1)))
        p.poly([A(w, top, 0), A(w, top, -d), A(w, h, -d / 2)], "Labels", [(LABEL_UV[k][2] - .001, LABEL_UV[k][3] - .001)] * 3)
        p.poly([A(0, top, -d), A(0, top, 0), A(0, h, -d / 2)], "Labels", [(LABEL_UV[k][0] + .001, LABEL_UV[k][3] - .001)] * 3)
    else:
        p.poly([A(0, h, 0), A(w, h, 0), A(w, h, -d), A(0, h, -d)], "Labels", rect_uv(uvr(k, 0, .85, 1, 1)))
    if "cap" in g:                                            # bottle-shaped cartons (dish soap, shampoo) get a cap
        c = fr.at(w / 2, h, -d / 2)
        p.cyl(c, "y", min(w, d) * .22, .035, mats("Cap_" + k, g["cap"], .35), 10)


SHAPES = {  # (radius fraction, height fraction) profile of the glass, cap starts at `cap`
    "beer": ([(1, 0), (1, .62), (.92, .68), (.55, .76), (.38, .84), (.36, .94), (.42, .95), (.42, 1)], .94),
    "vodka": ([(1, 0), (1, .6), (.9, .66), (.45, .74), (.3, .8), (.3, .9), (.34, .9), (.34, 1)], .9),
    "wine": ([(.89, 0), (.99, .015), (1, .035), (1, .575), (.96, .625), (.83, .665), (.49, .72), (.36, .76), (.34, .89), (.39, .895), (.39, .91), (.35, .915), (.39, .92), (.39, .99), (.35, 1)], .895),
    "tall": ([(1, 0), (1, .62), (.8, .7), (.4, .78), (.34, .88), (.38, .88), (.38, 1)], .88),
    "oil": ([(1, 0), (1, .65), (.8, .75), (.45, .82), (.42, .9), (.48, .9), (.48, 1)], .9),
    "pet": ([(.95, 0), (1, .04), (1, .66), (.6, .8), (.32, .88), (.3, .92), (.36, .92), (.36, 1)], .92),
    "jar": ([(.90, 0), (.99, .028), (1, .07), (1, .79), (.97, .83), (.86, .875), (.86, .9), (.96, .9), (.96, .93), (.93, .95), (.93, .98), (.88, 1)], .9),
    "can": ([(1, 0), (1, .025), (.966, .03), (.966, .97), (1, .975), (1, .995), (.965, 1), (.925, 1)], 2.0),
}
SEG = 14


def package_round(p, g, fr):
    """Turned bottle, jar or can; its axis stands r behind the front of the label."""
    r, h = g["size"]
    k = g["key"]
    kind = g["kind"]
    shape = "can" if kind == "can" else "jar" if kind == "jar" else g.get("shape", "beer")
    prof, cap = SHAPES[shape]
    band = g.get("band", (.03, .97))
    hs = sorted(set([y for _, y in prof] + [band[0], band[1]]))

    def rad(y):
        for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
            if y0 <= y <= y1 and y1 > y0:
                return r0 + (r1 - r0) * (y - y0) / (y1 - y0)
        return prof[-1][0]

    ring = []
    for y in hs:                                              # a step in the profile (r jumps at one y) gives two rings
        rs = [rr for rr, yy in prof if abs(yy - y) < 1e-9] or [rad(y)]
        for rr in (rs if len(rs) > 1 else [rs[0]]):
            ring.append((rr * r, y * h))
    if kind == "can":
        body, capm = "Steel", "Steel"
    elif kind == "jar":
        body, capm = mats("Jar_" + k, g["body"], .08), mats("Lid_" + k, g["lid"], .3, .6)
    else:
        body, capm = mats("BottleGlass_" + k, g["glass"], .05), mats("Cap_" + k, g["cap"], .35, .4)
    C = fr.at(r, 0, -r)
    U, R, N = fr.U, fr.R, fr.N
    u0, v0, u1, v1 = LABEL_UV[k]
    # smooth normals: per ring, average of the two profile segments
    segn = []
    for (ra, ya), (rb, yb) in zip(ring, ring[1:]):
        t = Vector((rb - ra, yb - ya))
        segn.append(Vector((t.y, -t.x)).normalized() if t.length > 1e-9 else Vector((0, 1)))
    for j, ((ra, ya), (rb, yb)) in enumerate(zip(ring, ring[1:])):
        if yb - ya < 1e-9:                                   # flat step (shoulder of a cap): a ring of quads facing up/down
            mt = capm if (ya / h) >= cap - 1e-6 else body
            nrm_flat = U if rb < ra else -U
            for s in range(SEG):
                t0, t1 = -pi + 2 * pi * s / SEG, -pi + 2 * pi * (s + 1) / SEG
                d0, d1 = N * cos(t0) + R * sin(t0), N * cos(t1) + R * sin(t1)
                p.quad([C + U * ya + d0 * ra, C + U * ya + d1 * ra, C + U * yb + d1 * rb, C + U * yb + d0 * rb], mt, nrm_flat)
            continue
        mid = (ya + yb) / 2 / h
        if band[0] - 1e-6 <= mid <= band[1] + 1e-6:
            mt = "Labels"
        elif mid >= cap:
            mt = capm
        else:
            mt = body
        na = segn[j] if j == 0 or ring[j][1] - ring[j - 1][1] < 1e-9 else (segn[j - 1] + segn[j]).normalized()
        nb = segn[j] if j + 1 >= len(segn) or ring[j + 2][1] - ring[j + 1][1] < 1e-9 else (segn[j] + segn[j + 1]).normalized()
        if mt == "Labels" or (j > 0 and mt != body):
            na = segn[j]
        for s in range(SEG):
            t0, t1 = -pi + 2 * pi * s / SEG, -pi + 2 * pi * (s + 1) / SEG
            d0, d1 = N * cos(t0) + R * sin(t0), N * cos(t1) + R * sin(t1)
            pts = [C + U * ya + d0 * ra, C + U * ya + d1 * ra, C + U * yb + d1 * rb, C + U * yb + d0 * rb]
            nrm = [(d0 * na.x + U * na.y).normalized(), (d1 * na.x + U * na.y).normalized(),
                   (d1 * nb.x + U * nb.y).normalized(), (d0 * nb.x + U * nb.y).normalized()]
            uv = None
            if mt == "Labels":
                ua, ub = .5 + t0 / (2 * pi), .5 + t1 / (2 * pi)
                fa = (ya / h - band[0]) / (band[1] - band[0])
                fb = (yb / h - band[0]) / (band[1] - band[0])
                uv = [(u0 + (u1 - u0) * ua, v0 + (v1 - v0) * fa), (u0 + (u1 - u0) * ub, v0 + (v1 - v0) * fa),
                      (u0 + (u1 - u0) * ub, v0 + (v1 - v0) * fb), (u0 + (u1 - u0) * ua, v0 + (v1 - v0) * fb)]
            p.quad(pts, mt, d0 + d1, uv, nrm)
    rt, yt = ring[-1]
    if rt > 0:                                                # top: lid, cap or can end
        top = [C + U * yt + (N * cos(-pi + 2 * pi * s / SEG) + R * sin(-pi + 2 * pi * s / SEG)) * rt for s in range(SEG)]
        p.quad(top, capm if kind != "can" else "Steel", U)


def package(p, g, fr):
    if g["kind"] in ("box", "bag", "packet"):
        package_box(p, g, fr)
    else:
        package_round(p, g, fr)


def shelf_run(p, fr, length, depth, avail, keys, rng, tags=None, rows=1, stack_ok=True, gap=(.008, .06), empty=.08):
    """Fills `length` along fr.R with facings of products from `keys` (each group 2-7 identical items),
    no taller than `avail`, `depth` deep. `tags`: (Part, Frame of the shelf edge strip) for price tags."""
    pos = 0.0
    last = None
    while pos < length - .04:
        cands = [k for k in keys if footprint(SG.BY_KEY[k])[1] < avail and k != last] or [k for k in keys if footprint(SG.BY_KEY[k])[1] < avail]
        if not cands:
            return
        k = rng.choice(cands)
        last = k
        g = SG.BY_KEY[k]
        w, h, d = footprint(g)
        if pos + w > length:
            pos += .02
            continue
        stack = 1
        if stack_ok and g["kind"] in ("can", "box", "packet") and h < avail / 2.2:
            stack = min(3, int(avail / (h + .002)))
        n_rows = max(1, min(rows, int(depth / (d + .01))))
        count = rng.randint(2, 7)
        if tags:
            tp, tf = tags
            tp.decal("tag:" + rng.choice(SG.PRICES), tf.at(pos + SG.TAG_SIZE[0] / 2 + .004, 0, .0015),
                     tf.R, tf.U, SG.TAG_SIZE[0], SG.TAG_SIZE[1], lift=0)
        for i in range(count):
            if pos + w > length:
                break
            if rng.random() < empty and i > 0:                # one sold out, a gap in the facing
                pos += w + .004
                continue
            for row in range(n_rows):
                for s in range(stack):
                    if row > 0 and rng.random() < .3:
                        continue
                    yaw = rng.gauss(0, .035) if g["kind"] in ("box", "bag", "packet") else rng.uniform(-.25, .25)
                    f = fr.turned(pos + rng.uniform(-.002, .002), s * (h + .001), -rng.uniform(0, .015) - row * (d + .012), yaw)
                    package(p, g, f)
            pos += w + rng.uniform(.002, .007)
        pos += rng.uniform(*gap)


# ---------------------------------------------------------------- room: front wall with openings, walls, floor
walls = part("GS_Sciany")
zb = [6.05, DOOR[0], DOOR[1], WIN[0], WIN[1], WIN2[0], WIN2[1], 16.65]
yb = [0.0, WIN[2], DADO, WIN2[2], DOOR[2], WIN2[3], WIN[3], CE, 3.58]


def hole(z, y):
    return ((DOOR[0] < z < DOOR[1] and y < DOOR[2]) or (WIN[0] < z < WIN[1] and WIN[2] < y < WIN[3])
            or (WIN2[0] < z < WIN2[1] and WIN2[2] < y < WIN2[3]))


for i in range(len(zb) - 1):
    for j in range(len(yb) - 1):
        zc, yc = (zb[i] + zb[i + 1]) / 2, (yb[j] + yb[j + 1]) / 2
        if hole(zc, yc):
            continue
        inner = "WallLow" if yc < DADO else "WallUp"
        sides = {}
        for key, (dz, dy) in {"Z": (.01, 0), "z": (-.01, 0), "Y": (0, .01), "y": (0, -.01)}.items():
            zz = zb[i + 1] if dz > 0 else zb[i] if dz < 0 else zc
            yy = yb[j + 1] if dy > 0 else yb[j] if dy < 0 else yc
            if hole(zz + dz, yy + dy):
                sides[key] = "Reveal"
        walls.box(XF, XO, yb[j], yb[j + 1], zb[i], zb[i + 1], {"X": "ShopFront", "x": inner, **sides, "*": None})
for (y0, y1, m) in [(FL, DADO, "WallLow"), (DADO, CE, "WallUp")]:
    walls.quad([(XB, y0, ZR), (XB, y1, ZR), (XB, y1, ZL), (XB, y0, ZL)], m, (1, 0, 0))
    walls.quad([(XB, y0, ZR), (XF, y0, ZR), (XF, y1, ZR), (XB, y1, ZR)], m, (0, 0, 1))
    walls.quad([(XB, y0, ZL), (XF, y0, ZL), (XF, y1, ZL), (XB, y1, ZL)], m, (0, 0, -1))
walls.quad([(XB, CE, ZR), (XO, CE, ZR), (XO, CE, ZL), (XB, CE, ZL)], "Ceiling", (0, -1, 0))
# dado line and a dark skirting round the room (broken by the door and the shop window)
for z0, z1 in [(ZR, DOOR[0]), (DOOR[1], WIN[0]), (WIN[1], ZL)]:
    walls.box(XF - .006, XF, DADO - .012, DADO + .012, z0, z1, "DadoLine", "X")
for z0, z1 in [(ZR, DOOR[0]), (DOOR[1], ZL)]:
    walls.box(XF - .012, XF, FL, FL + .1, z0, z1, "Skirting", "X", .003)
walls.box(XB, XB + .006, DADO - .012, DADO + .012, ZR, ZL, "DadoLine", "x")
walls.box(XB, XF, DADO - .012, DADO + .012, ZR, ZR + .006, "DadoLine", "z")
walls.box(XB, XF, DADO - .012, DADO + .012, ZL - .006, ZL, "DadoLine", "Z")
walls.box(XB, XB + .012, FL, FL + .1, ZR, ZL, "Skirting", "x", .003)
walls.box(XB, XF, FL, FL + .1, ZR, ZR + .012, "Skirting", "z", .003)
walls.box(XB, XF, FL, FL + .1, ZL - .012, ZL, "Skirting", "Z", .003)
# window sills, threshold, net curtain on a rail
walls.box(XF - .22, XO - .07, WIN[2] - .035, WIN[2], WIN[0] - .05, WIN[1] + .05, "Enamel", b=.006)
walls.box(XF - .12, XO - .07, WIN2[2] - .03, WIN2[2], WIN2[0] - .04, WIN2[1] + .04, "Enamel", b=.005)
walls.box(XF, XO, FL - .01, FL + .004, DOOR[0], DOOR[1], "Steel")
for k in range(24):                                             # gathered net curtain: a zig-zag
    z0 = WIN[0] + (WIN[1] - WIN[0]) * k / 24
    z1 = WIN[0] + (WIN[1] - WIN[0]) * (k + 1) / 24
    xa, xb = XF - .045 - (k % 2) * .025, XF - .045 - ((k + 1) % 2) * .025
    walls.quad([(xa, 2.15, z0), (xa, WIN[3], z0), (xb, WIN[3], z1), (xb, 2.15, z1)], "Curtain", (-1, 0, 0))
walls.cyl((XF - .06, WIN[3] + .01, WIN[0] - .1), "z", .008, WIN[1] - WIN[0] + .2, "Steel", 8)
# electric cable in a conduit along the ceiling, switch and socket by the door
walls.box(XF - .03, XF, CE - .04, CE - .015, ZR, DOOR[0] - .05, "Cable", b=.004)
walls.box(XB + .3, XF - .03, CE - .04, CE - .015, ZR, ZR + .03, "Cable", b=.004)
walls.box(XF - .03, XF, 1.45, CE - .04, DOOR[0] - .2, DOOR[0] - .17, "Cable", b=.004)
walls.box(XF - .03, XF, 1.32, 1.45, DOOR[0] - .25, DOOR[0] - .12, "Enamel", b=.008)
walls.box(XF - .036, XF - .03, 1.36, 1.41, DOOR[0] - .2, DOOR[0] - .17, "Plastic", b=.002)
walls.box(XB + 1.2, XB + 1.3, .3, .38, ZR, ZR + .025, "Enamel", b=.006)

glass = part("GS_Szyby")
for z0, z1, y0, y1 in [WIN, WIN2]:
    glass.box(-146.228, -146.222, y0, y1, z0, z1, "Glass")

floor = part("GS_Podloga")
floor.quad([(XB, FL, ZR), (XO, FL, ZR), (XO, FL, ZL), (XB, FL, ZL)], "Floor", (0, 1, 0))
floor.box(-147.45, XF - .02, FL, FL + .012, DOOR[0] + .1, DOOR[1] - .1, "Mat", b=.004)            # doormat

# ---------------------------------------------------------------- the counter (lada) in three parts
lada = part("GS_Lada")
goods = part("GS_Towary")
deco = part("GS_Napisy")
rng = random.Random(22)


def counter_front(z0, z1, top, posts):
    """Veneer front panel towards the customers, framed, with a dark plinth."""
    lada.box(CX1 - .005, CX1 + .012, FL, FL + .14, z0, z1, "VeneerDark", b=.004)
    for z in [z0] + posts + [z1]:
        lada.box(CX1, CX1 + .016, FL + .14, top - .02, z - .018, z + .018, "VeneerDark", b=.004)
    lada.box(CX1, CX1 + .016, top - .05, top - .02, z0, z1, "VeneerDark", b=.004)


# A: sweets counter with a glass case, z 6.35..9.3
lada.box(CX0, CX1, FL, .88, ZR, 9.3, {"Y": "Laminate", "*": "Veneer"}, b=.006)
counter_front(ZR, 9.3, .88, [7.3, 8.3])
lada.box(CX0 + .04, CX1 - .02, .88, 1.2, ZR + .1, 9.2, "Glass")
for x in [CX0 + .04, CX1 - .02]:
    for y in [.88, 1.2]:
        lada.box(x - .01, x + .01, y - .01, y + .01, ZR + .1, 9.2, "Steel", b=.003)
for z in [ZR + .1, 9.2]:
    for x in [CX0 + .04, CX1 - .02]:
        lada.box(x - .01, x + .01, .88, 1.2, z - .01, z + .01, "Steel", b=.003)
# sweets lying in the case, labels up towards the customers
sweets = ["czekolada", "czekolada2", "krowki", "landrynki", "wafelki"]
zc = 9.15
while zc > ZR + .3:
    k = rng.choice(sweets)
    g = SG.BY_KEY[k]
    w, h, d = footprint(g)
    for row in range(int(.58 / (h + .01))):
        x = CX1 - .05 - row * (h + .01)
        fr = Frame((x, .885 + d, zc), (0, 0, -1), (-1, 0, 0), (0, 1, 0))
        package(goods, g, fr.turned(rng.uniform(-.003, .003), 0, 0, rng.gauss(0, .03)))
    zc -= w + .015
# B: main counter with the scale and the till, z 9.3..12.2
lada.box(CX0, CX1, FL, .92, 9.3, 12.2, {"*": "Veneer"}, b=.006)
lada.box(CX0 - .02, CX1 + .05, .92, .96, 9.28, 12.22, "Laminate", b=.008)
lada.box(CX1 + .035, CX1 + .055, .918, .962, 9.28, 12.22, "Steel", b=.003)
counter_front(9.3, 12.2, .92, [10.25, 11.2])
# dial scale, dial towards the customer
sx, sz = -153.38, 10.25
lada.box(sx - .17, sx + .17, .96, 1.04, sz - .2, sz + .2, "Dial", b=.015)
lada.cyl((sx, 1.04, sz), "y", .03, .16, "Dial", 12)
lada.cyl((sx, 1.06, sz + .02), "y", .17, .015, "Steel", 24)                     # pan
lada.cyl((sx, 1.075, sz + .02), "y", .17, .012, "Steel", 24, "", r1=.19)
lada.box(sx - .05, sx + .05, 1.04, 1.18, sz - .12, sz - .06, "Dial", b=.01)
lada.cyl((sx - .06, 1.36, sz - .09), "x", .16, .12, "Dial", 28)
for side in (1, -1):
    face_x = sx - .06 + (.121 if side > 0 else -.001)
    lada.quad([(face_x, 1.36 + .13 * sin(2 * pi * k / 28), sz - .09 + .13 * cos(2 * pi * k / 28)) for k in range(28)],
              "Paper", (side, 0, 0))
    for k in range(40):
        a = 2 * pi * k / 40
        L = .02 if k % 5 == 0 else .01
        lada.box(face_x + side * .001 - .001, face_x + side * .001 + .001, 1.36 + .118 * sin(a) - .002, 1.36 + .118 * sin(a) + .002,
                 sz - .09 + .118 * cos(a) - L / 2, sz - .09 + .118 * cos(a) + L / 2, "Ink")
    lada.box(face_x + side * .002 - .001, face_x + side * .002 + .001, 1.36, 1.465, sz - .093, sz - .087, "Red")
    lada.cyl((face_x, 1.36, sz - .09), "x", .135, side * .012, "Steel", 28, "")      # chrome bezel
for k, wt in enumerate([.03, .022, .016]):                                     # brass weights
    lada.cyl((sx + .1, .96, sz + .15 - k * .06), "y", wt, wt * 1.6, "Gold", 10)
# till
tx, tz = -153.45, 11.5
lada.box(tx - .2, tx + .2, .96, 1.08, tz - .22, tz + .22, "Plastic", b=.01)
lada.quad([(tx - .2, 1.08, tz - .2), (tx + .05, 1.16, tz - .2), (tx + .05, 1.16, tz + .2), (tx - .2, 1.08, tz + .2)], "Plastic", (-1, 1, 0))
lada.box(tx + .05, tx + .2, 1.08, 1.16, tz - .2, tz + .2, "Plastic", b=.008)
for i in range(5):
    for k in range(4):
        x = tx - .17 + i * .045
        z = tz - .12 + k * .07
        lada.box(x, x + .03, 1.09 + (x - tx + .2) * .3, 1.1 + (x - tx + .2) * .3, z, z + .05, "Enamel", b=.003)
lada.box(tx + .12, tx + .16, 1.16, 1.36, tz - .03, tz + .03, "Plastic", b=.005)
lada.box(tx + .1, tx + .2, 1.36, 1.43, tz - .1, tz + .1, "Plastic", b=.008)
lada.box(tx + .2, tx + .202, 1.37, 1.42, tz - .08, tz + .08, "Display")
lada.cyl((tx - .1, 1.16, tz + .17), "z", .035, .06, "Paper", 12)                    # paper roll
lada.box(CX1 - .2, CX1 + .03, .96, .975, 10.75, 10.98, "Plastic", b=.003)          # change tray
lada.box(CX1 - .16, CX1 - .06, .975, .98, 10.8, 10.93, "Gold")                     # coins in it
# candy stand on the counter
for i in range(3):
    y = .96 + i * .1
    lada.box(CX1 - .26 + i * .05, CX1 - .02, y, y + .012, 9.42, 9.85, "ShelfGrey", b=.002)
    shelf_run(goods, Frame((CX1 - .03, y + .012, 9.835), (0, 0, -1), (0, 1, 0), (1, 0, 0)), .41, .2 - i * .05, .085,
              ["wafelki", "zapalki", "czekolada", "drozdze"], rng, stack_ok=False, gap=(.005, .01), empty=0)
for z in (9.42, 9.85):
    lada.box(CX1 - .27, CX1 - .02, .96, 1.26, z - .006, z + .006, "ShelfGrey", b=.002)
# C: chilled deli case, z 12.2..15.3
lada.box(CX0, CX1, FL, .82, 12.2, 15.3, {"*": "Enamel"}, b=.008)
lada.box(CX1 - .005, CX1 + .006, .16, .3, 12.3, 15.2, "Plastic")              # front grille
for k in range(40):
    z = 12.33 + k * .072
    lada.box(CX1 + .006, CX1 + .009, .18, .28, z, z + .03, "Steel")
lada.box(CX0, CX1 - .02, .82, .86, 12.25, 15.25, "Steel", b=.004)
prof = [(CX1, .86), (CX1 - .015, 1.0), (CX1 - .06, 1.14), (CX1 - .16, 1.25), (CX1 - .32, 1.30)]
for a, b in zip(prof, prof[1:]):
    lada.quad([(a[0], a[1], 12.25), (b[0], b[1], 12.25), (b[0], b[1], 15.25), (a[0], a[1], 15.25)], "Glass", (1, 1, 0))
for z, s in [(12.25, -1), (15.25, 1)]:
    lada.quad([(CX0 + .02, .86, z)] + [(x, y, z) for x, y in prof] + [(CX0 + .02, 1.30, z)], "Glass", (0, 0, s))
lada.box(CX0, CX1 - .32, 1.30, 1.34, 12.22, 15.28, "Enamel", b=.006)
for z in (12.24, 15.26):
    lada.box(CX1 - .02, CX1 + .005, .82, .9, z - .02, z + .02, "Steel", b=.004)
# deli goods on trays
for i, z in enumerate([12.4, 13.15, 13.9, 14.6]):
    lada.box(CX0 + .1, CX1 - .12, .86, .875, z, z + .6, "Steel", b=.003)
for k in range(5):                                                               # sausages lying along x
    goods.cyl((CX0 + .14, .91, 12.48 + k * .1), "x", .035, .42, rng.choice(["Sausage", "SausageDark"]), 10)
for k in range(3):                                                               # cheese blocks
    goods.box(CX0 + .15 + k * .14, CX0 + .26 + k * .14, .875, .95, 13.2, 13.7, "Cheese", b=.006)
goods.cyl((CX0 + .3, .875, 13.98 + .25), "y", .13, .12, "Cheese", 20)        # cheese wheel
for k in range(3):                                                               # hams
    goods.ball((CX0 + .2 + k * .14, .93, 14.75), .07, "Ham", 10, (1, .8, 1.6))
goods.box(CX0 + .14, CX0 + .5, .875, .9, 14.95, 15.15, "Fat", b=.005)          # slab of salo
# flap gap for the staff and its half door
lada.box(CX0, CX1, .92, .96, 15.3, ZL, "Laminate", b=.006)
lada.box(-153.4, -153.36, .25, .9, 15.32, ZL - .02, "Veneer", b=.004)

# ---------------------------------------------------------------- shelves behind the counter
reg = part("GS_Regaly")
SHELF_Y = [.18, .6, 1.02, 1.44, 1.86, 2.28]
RX0, RX1 = XB, XB + .46
POSTS = [ZR + i * (12.2 - ZR) / 6 for i in range(7)]
reg.box(RX0, RX0 + .01, FL, 2.42, ZR, 12.2, "ShelfGreen")
for z in POSTS:
    reg.box(RX0, RX1, FL, 2.42, z - .012, z + .012, "ShelfGreen", b=.003)
for y in SHELF_Y:
    reg.box(RX0, RX1, y - .025, y, ZR, 12.2, "ShelfGreen", b=.003)
    reg.box(RX1, RX1 + .004, y - .05, y - .005, ZR, 12.2, "PriceStrip")
reg.box(RX0, RX1 + .02, 2.42, 2.46, ZR - .01, 12.21, "ShelfGreen", b=.004)

LEVELS = [["maka", "cukier", "kasza", "sol", "ryz", "makaron"],
          ["herbata", "kawa", "kakao", "platki", "herbatniki", "budyn", "kisiel", "drozdze"],
          ["ogorki", "dzem", "miod", "koncentrat", "groszek", "turystyczna", "paprykarz", "sledzie", "pasztet"],
          ["ocet", "olej", "syrop", "oranzada", "woda"],
          ["piwo", "wodka", "wino", "patyk", "alpaga", "soltys", "mgla", "row"],
          ["herbatniki", "drozdze", "kakao", "zapalki"]]
for li, y in enumerate(SHELF_Y):
    avail = (SHELF_Y[li + 1] - .03 if li + 1 < len(SHELF_Y) else 2.41) - y
    for bi in range(6):
        za, zb_ = POSTS[bi + 1] - .015, POSTS[bi] + .015          # products run towards -z (the viewer's right)
        strip = Frame((RX1 + .004, y - .045, za), (0, 0, -1), (0, 1, 0), (1, 0, 0))
        tags = (deco, strip) if li < 5 else None
        if li == 2 and bi in (3, 4):                              # mayonnaise at eye level, Marianna's errand
            shelf_run(goods, Frame((RX1 - .03, y, za), (0, 0, -1), (0, 1, 0), (1, 0, 0)), za - zb_, .42, avail,
                      ["majonez"] if bi == 3 else ["majonez", "ogorki", "dzem"], rng, tags, rows=2, empty=.03)
            continue
        shelf_run(goods, Frame((RX1 - .03, y, za), (0, 0, -1), (0, 1, 0), (1, 0, 0)), za - zb_, .42, avail,
                  LEVELS[li], rng, tags, rows=2 if y < 1.1 else 1)

# spare cartons on top of the shelving (clear of the sign and the clock)
zc = 12.1
while zc > 9.55:
    w, d = rng.uniform(.3, .5), rng.uniform(.3, .42)
    h = rng.uniform(.2, .34)
    x0 = XB + .03
    reg.box(x0, x0 + d, 2.46, 2.46 + h, zc - w, zc, {"*": "Cardboard"}, b=.006)
    reg.box(x0 + d, x0 + d + .002, 2.46 + h * .45, 2.46 + h * .55, zc - w, zc, "Paper")      # tape
    if rng.random() < .5 and h < .3:
        w2 = w * rng.uniform(.6, .9)
        reg.box(x0 + .02, x0 + d - .04, 2.46 + h, 2.46 + h + rng.uniform(.12, .2), zc - w2 - .02, zc - .02, "Cardboard", b=.006)
    zc -= w + rng.uniform(.03, .12)
# white tiles, hook rail and hanging sausages behind the deli case
TZ0 = 12.2
reg.box(XB, XB + .006, FL, 2.0, TZ0, ZL, "Tile")
reg.box(XB, XB + .012, 1.995, 2.02, TZ0, ZL, "Tile", b=.004)
reg.cyl((XB + .14, 1.86, TZ0 + .15), "z", .012, ZL - TZ0 - .3, "Steel", 10)
for z in [TZ0 + .3, 14.3, ZL - .3]:
    reg.box(XB, XB + .15, 1.84, 1.87, z - .01, z + .01, "Steel", b=.003)
for k in range(19):
    z = TZ0 + .3 + k * .2
    goods.tube([(XB + .14, 1.86, z), (XB + .14, 1.80, z), (XB + .16, 1.76, z)], .004, "Steel", 6)
    if k % 3 == 2:                                       # bundle of thin sausages
        for j in range(5):
            goods.cyl((XB + .14 + (j - 2) * .012, 1.76, z + (j % 2) * .01), "y", .009, -.4, "SausageDark", 8)
    else:                                                # horseshoe ring sausage
        r = .09
        pts = [(XB + .16, 1.76 - r + r * cos(a), z + r * sin(a)) for a in [i * pi / 10 for i in range(-9, 10)]]
        goods.tube(pts, .02, rng.choice(["Sausage", "SausageDark"]), 10)

# staff area: sugar sacks, a crate, stool
for i, (x, z, y) in enumerate([(-155.05, 16.05, FL), (-154.55, 16.05, FL), (-154.8, 16.1, FL + .2)]):
    package(reg, SG.BY_KEY["cukier_worek"], Frame((x + .22, y, z), (0, 0, -1), (0, 1, 0), (1, 0, 0)))
reg.cyl((-154.3, FL, 11.3), "y", .17, .55, "Plastic", 16)
reg.cyl((-154.3, FL + .55, 11.3), "y", .19, .04, "CrateRed", 16)
reg.box(-154.9, -154.45, FL, .33, 13.2, 13.65, "CrateYellow", b=.01)

# ---------------------------------------------------------------- customer side
shop = part("GS_Wyposazenie")
# grey self-service shelf on the right wall: household goods
HX0, HX1 = -152.6, -148.3
HPOSTS = [HX0 + i * (HX1 - HX0) / 4 for i in range(5)]
for x in HPOSTS:
    shop.box(x - .015, x + .015, FL, 1.9, ZR, ZR + .42, "ShelfGrey", b=.003)
shop.box(HX0, HX1, FL, 1.9, ZR, ZR + .01, "ShelfGrey")
HY = [.2, .6, 1.0, 1.4, 1.84]
for y in HY:
    shop.box(HX0, HX1, y - .02, y, ZR, ZR + .42, "ShelfGrey", b=.003)
    shop.box(HX0, HX1, y - .045, y - .005, ZR + .42, ZR + .424, "PriceStrip")
HOUSE = [["proszek", "proszek2", "papier"], ["proszek2", "plyn", "szampon", "papier"],
         ["plyn", "szampon", "mydlo", "pasta"], ["mydlo", "pasta", "swiece", "zapalki"], ["papier", "swiece"]]
for li, y in enumerate(HY):
    avail = (HY[li + 1] - .03 if li + 1 < len(HY) else 2.25) - y
    for bi in range(4):
        xa, xb = HPOSTS[bi] + .02, HPOSTS[bi + 1] - .02
        strip = Frame((xa, y - .04, ZR + .424), (1, 0, 0), (0, 1, 0), (0, 0, 1))
        shelf_run(goods, Frame((xa, y, ZR + .39), (1, 0, 0), (0, 1, 0), (0, 0, 1)), xb - xa, .36, avail,
                  HOUSE[li], rng, (deco, strip) if li < 4 else None, rows=2 if y < 1.1 else 1)

# drinks fridge right of the door, glass door towards the room
FX0, FX1, FZ0, FZ1 = -148.15, -147.25, ZR, 7.0
shop.box(FX0, FX1, FL, 2.05, FZ0, FZ1, {"Z": None, "*": "FridgeBody"}, b=.01)
shop.box(FX0, FX1, FL, .25, FZ1 - .02, FZ1, "FridgeBody", b=.006)
shop.box(FX0, FX1, 1.82, 2.05, FZ1 - .02, FZ1 + .01, "FridgeBody", b=.006)
shop.box(FX0 + .06, FX1 - .06, 1.86, 2.0, FZ1 + .01, FZ1 + .012, "FridgeLight")
deco.text("ZIMNE NAPOJE", ((FX0 + FX1) / 2, 1.93, FZ1 + .013), (1, 0, 0), (0, 1, 0), .085, "Red", .001)
shop.box(FX0, FX0 + .04, .25, 1.82, FZ1 - .02, FZ1 + .01, "FridgeBody", b=.004)
shop.box(FX1 - .04, FX1, .25, 1.82, FZ1 - .02, FZ1 + .01, "FridgeBody", b=.004)
shop.box(FX1 - .07, FX1 - .05, .9, 1.3, FZ1 + .01, FZ1 + .04, "Steel", b=.006)       # handle
glass.box(FX0 + .04, FX1 - .04, .25, 1.82, FZ1 - .008, FZ1 - .002, "Glass")
shop.box(FX0 + .02, FX1 - .02, .25, 1.82, FZ0 + .02, FZ1 - .05, {"Z": None, "*": "FridgeLight"})
for y in [.3, .68, 1.06, 1.44]:
    shop.box(FX0 + .03, FX1 - .03, y - .015, y, FZ0 + .05, FZ1 - .05, "Steel")
    shelf_run(goods, Frame((FX0 + .06, y, FZ1 - .07), (1, 0, 0), (0, 1, 0), (0, 0, 1)), FX1 - FX0 - .12, .5, .37,
              ["oranzada", "piwo", "woda"], rng, rows=2, stack_ok=False, gap=(.004, .01), empty=.05)

# chest freezer with ice cream by the left wall
IX0, IX1, IZ0, IZ1 = -150.3, -148.9, 15.62, 16.3
shop.box(IX0, IX1, FL, .86, IZ0, IZ1, {"Y": None, "*": "Enamel"}, b=.012)
for a in [(IX0, IX1, IZ0, IZ0 + .05), (IX0, IX1, IZ1 - .05, IZ1), (IX0, IX0 + .05, IZ0, IZ1), (IX1 - .05, IX1, IZ0, IZ1)]:
    shop.box(a[0], a[1], .86, .9, a[2], a[3], "Enamel", b=.008)
shop.box(IX0 + .05, IX1 - .05, .55, .56, IZ0 + .05, IZ1 - .05, "FridgeLight")
for i in range(7):
    for k in range(2):
        g = SG.BY_KEY[rng.choice(["lody", "lody2"])]
        x = IX1 - .07 - i * .165
        z = IZ0 + .08 + k * .26
        for s in range(rng.randint(1, 3)):
            fr = Frame((x, .56 + (s + 1) * .07, z), (-1, 0, 0), (0, 0, 1), (0, 1, 0))
            package(goods, g, fr.turned(0, 0, 0, rng.gauss(0, .05)))
glass.box(IX0 + .05, IX1 - .05, .885, .89, IZ0 + .05, IZ1 - .05, "Glass")
deco.text("LODY", ((IX0 + IX1) / 2, .5, IZ0 - .001), (-1, 0, 0), (0, 1, 0), .16, "Red", .001)

# wooden bread rack on the left wall, sloping shelves
BX0, BX1, BZ0, BZ1 = -152.85, -151.0, 15.82, ZL
for x in [BX0, BX1]:
    shop.box(x - .02, x + .02, FL, 1.75, BZ0, BZ1, "Crate", b=.005)
for i, y in enumerate([.35, .75, 1.15, 1.55]):
    for j in range(6):
        z = BZ0 + .02 + j * .085
        shop.box(BX0, BX1, y - .02 + j * .02, y + j * .02, z, z + .06, "Crate", b=.004)
    for k in range(8):
        x = BX0 + .12 + k * .22
        if rng.random() < .8:
            if (i + k) % 3:
                goods.ball((x, y + .07, BZ0 + .22), .12, rng.choice(["Bread", "BreadDark"]), 12, (.8, .45, 1.6))
            else:
                goods.ball((x - .04, y + .06, BZ0 + .2), .09, "Bread", 10, (1, .5, 1))
# poster above the bread, printed calendar further on
deco.decal("plakat", ((BX0 + BX1) / 2, 2.3, ZL), (-1, 0, 0), (0, 1, 0), .42, .6)
deco.decal("kalendarz", (-150.6, 1.85, ZL), (-1, 0, 0), (0, 1, 0), .42, .6)
deco.cyl((-150.6, 2.18, ZL - .004), "z", .003, -.01, "Steel", 6)
# price list and a notice on the right wall by the door
deco.decal("cennik", (-146.95, 1.55, ZR), (1, 0, 0), (0, 1, 0), .3, .42)
deco.decal("zakaz", (-146.95, 2.05, ZR), (1, 0, 0), (0, 1, 0), .3, .2)

# Window table, checked oilcloth and two tubular steel chairs.
tx, tz = -147.13, 10.96
shop.box(tx-.36,tx+.36,.828,.868,tz-.48,tz+.48,"VeneerDark",b=.01)
mat("CheckPink", (.73,.31,.26), .34)
for i in range(12):
    for j in range(16):
        x,z = tx-.36+i*.06,tz-.48+j*.06
        cloth = ("Paper","CheckPink","Red")[i%2+j%2]
        goods.quad([(x,.869,z),(x,.869,z+.06),(x+.06,.869,z+.06),(x+.06,.869,z)],cloth,EY)
for side in (-1,1):
    for end in (-1,1):
        x,z = tx+side*.295,tz+end*.41
        shop.cyl((x,FL,z),"y",.021,.708,"Steel")
        shop.cyl((x,FL,z),"y",.024,.035,"Plastic")
    x,z = tx-(.14 if side==1 else 0),tz+side*(.8 if side==1 else .68)
    shop.box(x-.194,x+.194,.54,.572,z-.19,z+.19,"Veneer",b=.012)
    back = z+side*.22
    shop.box(x-.203,x+.203,.85,1.015,back-.015,back+.015,"Veneer",b=.009)
    for dx in (-.155,.155):
        a = x+dx
        shop.tube([(a,FL,z-side*.18),(a,.49,z-side*.15),(a,.524,z-side*.12),
                   (a,.524,z+side*.13),(a,.50,z+side*.16),(a,FL,z+side*.19)],.015,"Steel",10)
        shop.tube([(a,.48,z+side*.16),(a,.59,z+side*.2),(a,.98,back+side*.03)],.014,"Steel",10)
        for h in (.88,.975):
            goods.ball((a,h,back-side*.016),.007,"Metal",8)
        for dz in (-.18,.19):
            shop.cyl((a,FL,z+side*dz),"y",.018,.027,"Plastic")

def wine_at(key,x,y,z,angle):
    fr = Frame((x,y,z),EZ,EY,-EX).turned(0,0,0,angle)
    package(goods,SG.BY_KEY[key],fr.turned(-.037,0,.037,0))

wine_at("patyk",tx+.095,.87,tz-.06,.24)
for x,z in [(tx-.08,tz-.29),(tx+.01,tz+.29)]:
    goods.cyl((x,.87,z),"y",.032,.094,"Glass",16,r1=.038)
    goods.cyl((x,.872,z),"y",.031,.028,"SausageDark",16,r1=.033)
    # Wire holder with a curved handle and a rolled rim.
    for h in (.873,.914,.963):
        r = .034 + (h-.87)*.06
        goods.tube([(x+r*cos(i*pi/12),h,z+r*sin(i*pi/12)) for i in range(25)],.0016,"Steel")
    for i in range(10):
        dx,dz = cos(i*pi/5),sin(i*pi/5)
        goods.tube([(x+dx*.034,.873,z+dz*.034),(x+dx*.037,.914,z+dz*.037)],.0014,"Steel")
    goods.tube([(x-.036,.915,z),(x-.058,.929,z),(x-.067,.919,z),
                (x-.065,.893,z),(x-.034,.878,z)],.003,"Steel",8)
# Saucer with a few coins and a till slip
goods.cyl((tx-.17,.87,tz+.07),"y",.065,.012,"Enamel",24,r1=.078)
for dx,dz in [(-.02,.01),(.008,.015),(.02,-.018)]:
    goods.cyl((tx-.17+dx,.882,tz+.07+dz),"y",.011,.002,"Gold",12)
goods.box(tx+.18,tx+.31,.87,.871,tz+.14,tz+.212,"Paper")
for j in range(9):
    x = tx+.195+j*.012
    goods.box(x,x+.002,.871,.8715,tz+.15,tz+.197-.006*(j%3),"Plastic")

# Wine stand. Independent seed so stocking it doesn't change the counter.
stock = random.Random(1994)
for z in (12.50,13.85):
    shop.box(-146.96,-146.60,FL,1.82,z-.016,z+.016,"Veneer",b=.004)
shop.box(-146.63,-146.60,FL,1.82,12.51,13.84,"VeneerDark")
shop.box(-146.96,-146.61,1.82,2.035,12.48,13.87,"Veneer",b=.005)
deco.box(-146.965,-146.96,1.845,2.01,12.53,13.82,"Paper")
deco.text("WINA OWOCOWE",(-146.966,1.93,13.175),EZ,EY,.118,"Red")
for level,y in enumerate((.21,.61,1.01,1.41)):
    shop.box(-146.96,-146.62,y-.045,y,12.51,13.84,"Veneer",b=.004)
    for group in range(5):
        key = SG.WINES[(group+level*2)%5][0]
        z = 12.654+group*.26
        deco.decal("tag:"+SG.BY_KEY[key]["price"],(-146.96,y-.023,z),EZ,EY,.064,.041)
        for row in range(2):
            for col in (-1,0,1):
                if row==0 and stock.random()<.14:
                    continue
                wine_at(key,-146.902+row*.085+stock.uniform(-.005,.005),y,z+col*.084,stock.uniform(-.28,.28))

# Vegetable crates under the high window
for i, (z0, kind) in enumerate([(13.98, "Potato"), (14.75, "Onion"), (15.52, "Apple")]):
    x0, x1, z1 = -147.3, -146.68, z0 + .7
    shop.box(x0, x1, FL, .17, z0, z1, "Crate", b=.005)
    for x in (x0, x1 - .02):
        shop.box(x, x + .02, .17, .45, z0, z1, "Crate", b=.004)
    for z in (z0, z1 - .02):
        shop.box(x0, x1, .17, .45, z, z + .02, "Crate", b=.004)
    for k in range(34):
        goods.ball((rng.uniform(x0 + .07, x1 - .07), rng.uniform(.2, .42), rng.uniform(z0 + .07, z1 - .07)),
                   .04 if kind != "Potato" else .045, kind, 8, (1, .85 if kind == "Onion" else 1, 1.2 if kind == "Potato" else 1))
    deco.text({"Potato": "ZIEMNIAKI", "Onion": "CEBULA", "Apple": "JABŁKA"}[kind], (x0 - .001, .32, z0 + .35),
              (0, 0, -1), (0, 1, 0), .055, "Ink")

# packs of water by the left wall, labels towards the room
for i in range(3):
    for j in range(2):
        x = -147.72 - j * .43
        package(shop, SG.BY_KEY["zgrzewka"], Frame((x, FL + i * .325, 15.78), (-1, 0, 0), (0, 1, 0), (0, 0, -1)))
# red crate of empty beer bottles by the counter end
ex, ez = -152.75, 15.55
shop.box(ex - .2, ex + .2, FL, FL + .02, ez - .15, ez + .15, "CrateRed", b=.004)
for a in [(ex - .2, ex - .185, ez - .15, ez + .15), (ex + .185, ex + .2, ez - .15, ez + .15),
          (ex - .2, ex + .2, ez - .15, ez - .135), (ex - .2, ex + .2, ez + .135, ez + .15)]:
    shop.box(a[0], a[1], FL, FL + .26, a[2], a[3], "CrateRed", b=.003)
for i in range(5):
    for k in range(4):
        if rng.random() < .85:
            g = dict(SG.BY_KEY["piwo"])
            package(goods, g, Frame((ex - .2 + .015 + i * .074, FL + .02, ez + .14 - k * .072), (1, 0, 0), (0, 1, 0), (0, 0, 1)))

# pots of geraniums on the sill
for z in (10.1, 11.9):
    shop.cyl((-146.75, WIN[2], z), "y", .07, .13, "Pot", 14, r1=.085)
    for k in range(9):
        goods.ball((-146.75 + rng.uniform(-.07, .07), WIN[2] + .2 + rng.uniform(0, .08), z + rng.uniform(-.08, .08)),
                   .05, "Leaf", 8)
    for k in range(5):
        goods.ball((-146.75 + rng.uniform(-.06, .06), WIN[2] + .3 + rng.uniform(0, .05), z + rng.uniform(-.07, .07)),
                   .025, "Red", 8)

# ---------------------------------------------------------------- notices, clock, back-room door
deco.box(XB, XB + .006, 2.12, 2.6, 12.45, 15.95, "Paper")
for i, line in enumerate(["NIE SPRZEDAJEMY ALKOHOLU", "OSOBOM NIETRZEŹWYM", "I NIELETNIM"]):
    deco.text(line, (XB + .007, 2.48 - i * .13, 14.2), (0, 0, -1), (0, 1, 0), .1, "Red")
deco.box(XF - .005, XF, 1.35, 1.95, DOOR[1] + .2, WIN[0] - .15, "Paper")
for i, line in enumerate(["GODZINY OTWARCIA", "PN–PT 6–18", "SOB 6–14", "NIEDZ. NIECZYNNE"]):
    deco.text(line, (XF - .006, 1.85 - i * .13, (DOOR[1] + WIN[0]) / 2 + .025), (0, 0, 1), (0, 1, 0), .05 if i == 0 else .065, "Ink")
deco.box(XB, XB + .02, 2.5, 2.92, 6.7, 9.0, "ShelfGreen", b=.006)
deco.text("GS SKLEP NR 22", (XB + .021, 2.71, 7.85), (0, 0, -1), (0, 1, 0), .2, "Enamel")
# clock above the shelves
deco.cyl((XB, 2.71, 10.2), "x", .17, .04, "Plastic", 28)
deco.quad([(XB + .041, 2.71 + .15 * sin(2 * pi * k / 28), 10.2 - .15 * cos(2 * pi * k / 28)) for k in range(28)], "Dial", (1, 0, 0))
deco.box(XB + .042, XB + .045, 2.71, 2.81, 10.19, 10.21, "Ink")
deco.box(XB + .045, XB + .048, 2.70, 2.72, 10.2, 10.27, "Ink")
for k in range(12):
    a = 2 * pi * k / 12
    deco.box(XB + .042, XB + .044, 2.71 + .13 * sin(a) - .008, 2.71 + .13 * sin(a) + .008,
             10.2 + .13 * cos(a) - .004, 10.2 + .13 * cos(a) + .004, "Ink")
# back-room door behind the counter
dz = ZL
deco.box(-155.1, -154.1, FL, 2.18, dz - .03, dz, "Veneer", b=.006)
deco.box(-155.02, -154.18, FL, 2.12, dz - .04, dz - .03, "DoorBrown")
deco.cyl((-154.27, 1.02, dz - .04), "z", .012, -.05, "Steel", 10)
deco.box(-154.32, -154.2, 1.01, 1.03, dz - .1, dz - .085, "Steel", b=.004)
deco.box(-154.85, -154.43, 1.55, 1.7, dz - .042, dz - .04, "Paper")
deco.text("ZAPLECZE", (-154.64, 1.625, dz - .043), (-1, 0, 0), (0, 1, 0), .07, "Ink", .001)

# ---------------------------------------------------------------- fluorescent fittings
lamps = part("GS_Lampy")
LAMPS = [(x, z) for x in (-148.4, -151.0, -154.3) for z in (8.9, 13.4)]
for x, z in LAMPS:
    lamps.box(x - .66, x + .66, CE - .06, CE, z - .13, z + .13, "LampHousing", b=.01)
    for s in (-1, 1):
        lamps.box(x + s * .62 - .02, x + s * .62 + .02, CE - .1, CE - .06, z - .1, z + .1, "LampHousing", b=.006)
    for dzt in (-.05, .05):
        lamps.cyl((x - .6, CE - .085, z + dzt), "x", .013, 1.2, "Tube", 10)
        for s in (-1, 1):
            lamps.cyl((x + s * .6 - (.012 if s > 0 else 0), CE - .085, z + dzt), "x", .015, .012, "Steel", 10)

# ---------------------------------------------------------------- the entrance door (hinged, origin on the hinge)
door = part("GS_Drzwi", HINGE)
hx, hz = HINGE.x, HINGE.z
L = DOOR[1] - .02 - hz                       # leaf width along z
dx0, dx1 = hx - .045, hx + .045
door.box(dx0, dx1, .11, 1.18, hz, hz + L, "DoorBrown", b=.006)
door.box(dx0, dx1, 1.18, 1.28, hz, hz + L, "DoorBrown", b=.006)
door.box(dx0, dx1, 1.28, 2.44, hz, hz + .14, "DoorBrown", b=.006)
door.box(dx0, dx1, 1.28, 2.44, hz + L - .14, hz + L, "DoorBrown", b=.006)
door.box(dx0, dx1, 2.44, 2.53, hz, hz + L, "DoorBrown", b=.006)
door.box(hx - .008, hx + .008, 1.28, 2.44, hz + .14, hz + L - .14, "Glass")
door.box(hx + .009, hx + .012, 1.52, 1.84, hz + .7, hz + 1.12, "Paper")
door.box(dx1 + .01, dx1 + .03, .26, 1.04, hz + .1, hz + L - .1, "Steel", b=.004)
for side in (1, -1):
    x = dx1 if side > 0 else dx0
    door.box(min(x, x + side * .06), max(x, x + side * .06), .94, 1.34, hz + L - .11, hz + L - .05, "Steel", b=.008)


# ---------------------------------------------------------------- build Blender objects, export
def g2b(v):
    return Vector((v.x, -v.z, v.y))


def planar_uv(pts):
    """UVs in metres on the face's dominant axis (u along the wall, v up where there is an up)."""
    n = newell(pts)
    ax = max(range(3), key=lambda i: abs(n[i]))
    if ax == 0:
        return [(p.z * (1 if n.x < 0 else -1), p.y) for p in pts]
    if ax == 2:
        return [(p.x * (1 if n.z > 0 else -1), p.y) for p in pts]
    return [(p.x, p.z) for p in pts]


total = 0
for p in PARTS:
    names = sorted(set(p.m))
    me = bpy.data.meshes.new(p.name)
    me.from_pydata([g2b(v - p.origin) for v in p.v], [], p.f)
    for n in names:
        me.materials.append(MATS[n])
    uvl = me.uv_layers.new(name="UVMap")
    loop_n = []
    for poly, m, uv, nr, f in zip(me.polygons, p.m, p.uv, p.n, p.f):
        poly.material_index = names.index(m)
        poly.use_smooth = True
        pts = [p.v[i] for i in f]
        uv = uv or planar_uv(pts)
        fn = newell(pts)
        for li, k in zip(poly.loop_indices, range(len(f))):
            uvl.data[li].uv = uv[k]
        loop_n.append([g2b(x) for x in nr] if nr else [g2b(fn)] * len(f))
    flat = [None] * len(me.loops)
    for poly, ns in zip(me.polygons, loop_n):
        for li, nn in zip(poly.loop_indices, ns):
            flat[li] = nn
    me.normals_split_custom_set(flat)
    ob = bpy.data.objects.new(p.name, me)
    ob.location = g2b(p.origin)
    scene.collection.objects.link(ob)
    total += len(me.vertices)
    print("part", p.name, len(me.vertices), "verts")
print("total verts", total)
out = os.path.join(ROOT, "godot", "shop", "sklep_wnetrze.glb")
os.makedirs(os.path.dirname(out), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_tangents=True)
print("Exported", out)

# ---------------------------------------------------------------- optional check renders
if "--render" in ARGS:
    rdir = ARGS[ARGS.index("--render") + 1]
    os.makedirs(rdir, exist_ok=True)
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = 1280, 800
    world = bpy.data.worlds.new("W")
    scene.world = world
    world.color = (.05, .05, .05)
    for x, z in LAMPS:
        l = bpy.data.objects.new("L", bpy.data.lights.new("L", "AREA"))
        l.data.energy = 120
        l.data.size, l.data.shape = 1.3, "RECTANGLE"
        l.data.size_y = .2
        l.location = g2b(Vector((x, CE - .1, z)))
        scene.collection.objects.link(l)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.lens = 20
    for name, eye, at in [("entrance", (-147.0, 1.65, 7.6), (-155.0, 1.2, 12.0)),
                          ("counter", (-150.2, 1.6, 9.0), (-155.0, 1.3, 11.5))]:
        cam.location = g2b(Vector(eye))
        d = g2b(Vector(at)) - g2b(Vector(eye))
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(rdir, "shop_" + name + ".png")
        bpy.ops.render.render(write_still=True)
