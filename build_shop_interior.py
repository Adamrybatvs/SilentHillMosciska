"""Wnętrze sklepu GS nr 22 (Mościska), modelowane w układzie świata Godota.

    "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup --python build_shop_interior.py [-- --render <dir>]

Writes godot/shop/sklep_wnetrze.glb. Every coordinate below is a Godot world coordinate (x, y up, z);
a Blender vertex is (x, -z, y), so the glb needs no transform in Godot. The shell of the shop (sklep.py,
"Sklep" in street.glb) is x -155.86..-146.26, z 6.05..16.65, roof 3.12 (back) to 3.58 (front). The door
opening is z 7.25..8.79 up to y 2.54, the shop window z 9.65..12.31 y 1.03..2.63, the small window
z 14.03..15.53 y 2.21..2.60. godot/shop/shop_interior.gd cuts the old front wall, door leaf and the opaque
glass out of the street at run time and puts this model in.

Layout after typical village GS shops (photos found 2026-12-17: a long serving counter across the room,
dial scale and till on it, green shelves of goods behind it, a chilled deli case with white tiles and
hanging sausages, bread, a chest freezer, crates of vegetables, fluorescent tubes, oil-paint dado).
No real brand names on anything.
"""
import bpy, math, random, os, sys
from math import sin, cos, pi
from mathutils import Vector

ROOT = os.path.dirname(os.path.abspath(__file__))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
random.seed(22)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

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

# ---------------------------------------------------------------- materials
MATS = {}


def mat(name, col, rough=.6, metal=0.0, emit=None, alpha=1.0):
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


for args in [("ShopFront", (.80, .78, .70), .86), ("Reveal", (.82, .80, .74), .9),
             ("WallLow", (.36, .52, .42), .32), ("WallUp", (.86, .85, .79), .9), ("DadoLine", (.10, .22, .15), .4),
             ("Ceiling", (.88, .88, .85), .92), ("FloorA", (.55, .47, .36), .55), ("FloorB", (.30, .22, .16), .55),
             ("Metal", (.62, .63, .64), .35, 1.0), ("Veneer", (.36, .21, .11), .55), ("VeneerDark", (.20, .11, .06), .6),
             ("Laminate", (.62, .58, .50), .4), ("Enamel", (.86, .86, .84), .3), ("Steel", (.7, .71, .72), .3, 1.0),
             ("Glass", (.75, .85, .85), .05, 0.0, None, .18), ("Curtain", (.92, .92, .9), .9, 0.0, None, .6),
             ("ShelfGreen", (.07, .30, .14), .45), ("ShelfGrey", (.55, .57, .58), .5, .6), ("PriceStrip", (.9, .9, .86), .6),
             ("Tile", (.90, .91, .89), .15), ("Grout", (.55, .56, .55), .9), ("Sausage", (.38, .12, .07), .4),
             ("SausageDark", (.22, .07, .04), .45), ("Ham", (.78, .42, .40), .45), ("Cheese", (.88, .68, .18), .5),
             ("Fat", (.85, .78, .70), .5), ("Paper", (.86, .84, .78), .85), ("Ink", (.03, .03, .03), .7),
             ("Red", (.62, .05, .04), .5), ("Tube", (.95, .97, 1.0), .3, 0.0, (.95, .98, 1.0)),
             ("LampHousing", (.85, .85, .83), .5), ("Dial", (.95, .95, .92), .3), ("Display", (.1, .6, .25), .3, 0.0, (.1, .8, .3)),
             ("Plastic", (.18, .18, .19), .5), ("FridgeBody", (.75, .10, .08), .35), ("FridgeLight", (.95, .95, .9), .4, 0.0, (1, 1, .95)),
             ("Bread", (.52, .30, .12), .7), ("BreadDark", (.28, .15, .07), .75), ("Crate", (.52, .40, .24), .8),
             ("CrateYellow", (.85, .62, .05), .5), ("Potato", (.48, .36, .20), .85), ("Onion", (.70, .45, .15), .6),
             ("Apple", (.62, .08, .05), .45), ("Mat", (.08, .08, .08), .95), ("DoorBrown", (.24, .13, .07), .55),
             ("Pot", (.55, .25, .12), .8), ("Leaf", (.12, .35, .10), .6), ("Mayo", (.93, .91, .82), .3),
             ("LidBlue", (.10, .22, .62), .35, .3), ("Gold", (.75, .58, .20), .3, 1.0),
             ("BottleClear", (.72, .80, .80), .06, .2), ("BottleBrown", (.25, .10, .03), .1), ("BottleGreen", (.06, .25, .08), .1),
             ("Oil", (.85, .66, .10), .15), ("Pickle", (.30, .38, .10), .3), ("Jam", (.45, .04, .08), .3), ("Honey", (.70, .40, .05), .2),
             ("Cardboard", (.58, .45, .30), .9), ("Water", (.55, .70, .85), .1)]:
    mat(*args)
LABELS = []
for i, c in enumerate([(.62, .08, .06), (.08, .18, .5), (.85, .65, .08), (.1, .4, .15), (.85, .85, .8), (.85, .35, .05),
                       (.5, .15, .4), (.05, .05, .05), (.35, .2, .1), (.2, .5, .7), (.9, .85, .3), (.55, .0, .1)]):
    mat("Label%d" % i, c, .45)
    LABELS.append("Label%d" % i)


# ---------------------------------------------------------------- mesh parts in Godot coordinates
class Part:
    def __init__(self, name, origin=(0, 0, 0)):
        self.name, self.origin = name, Vector(origin)
        self.v, self.f, self.m, self.s = [], [], [], []

    def poly(self, pts, mt, smooth=False):
        i = len(self.v)
        self.v += [Vector(p) for p in pts]
        self.f.append(tuple(range(i, i + len(pts))))
        self.m.append(mt)
        self.s.append(smooth)

    def quad(self, pts, mt, n, smooth=False):
        pts = [Vector(p) for p in pts]
        if (pts[1] - pts[0]).cross(pts[2] - pts[0]).dot(Vector(n)) < 0:
            pts = pts[::-1]
        self.poly(pts, mt, smooth)

    def box(self, x0, x1, y0, y1, z0, z1, mt, skip=""):
        """mt: material name, or dict by face key (X +x, x -x, Y top, y bottom, Z +z, z -z, '*' default)."""
        g = (lambda k: mt.get(k, mt.get("*"))) if isinstance(mt, dict) else (lambda k: mt)
        F = {"X": ([(x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)], (1, 0, 0)),
             "x": ([(x0, y0, z0), (x0, y1, z0), (x0, y1, z1), (x0, y0, z1)], (-1, 0, 0)),
             "Y": ([(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)], (0, 1, 0)),
             "y": ([(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)], (0, -1, 0)),
             "Z": ([(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], (0, 0, 1)),
             "z": ([(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)], (0, 0, -1))}
        for k, (pts, n) in F.items():
            if k not in skip and g(k):
                self.quad(pts, g(k), n)

    def cyl(self, c, axis, r, h, mt, n=10, caps="ab", r1=None, cap_mat=None, ry=None):
        """Cylinder from c along axis ('x', 'y' or 'z') for length h; r1 = radius at the far end."""
        c = Vector(c)
        r1 = r if r1 is None else r1
        ry = 1.0 if ry is None else ry
        ax = {"x": Vector((1, 0, 0)), "y": Vector((0, 1, 0)), "z": Vector((0, 0, 1))}[axis]
        u = Vector((0, 1, 0)) if axis != "y" else Vector((1, 0, 0))
        w = ax.cross(u)
        ring = lambda rad, t: [c + ax * t + (u * cos(2 * pi * k / n) * ry + w * sin(2 * pi * k / n)) * rad for k in range(n)]
        a, b = ring(r, 0), ring(r1, h)
        for k in range(n):
            self.quad([a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]], mt,
                      ((a[k] + a[(k + 1) % n]) / 2 - c - ax * ((a[k] - c).dot(ax))), True)
        if "a" in caps:
            self.quad(a[::-1], cap_mat or mt, -ax)
        if "b" in caps and r1 > 0:
            self.quad(b, cap_mat or mt, ax)

    def ball(self, c, r, mt, n=6, squash=(1, 1, 1)):
        c = Vector(c)
        rings = []
        for i in range(n // 2 + 1):
            th = pi * i / (n // 2)
            rings.append([c + Vector((sin(th) * cos(2 * pi * k / n) * r * squash[0], cos(th) * r * squash[1],
                                      sin(th) * sin(2 * pi * k / n) * r * squash[2])) for k in range(n)])
        for i in range(len(rings) - 1):
            for k in range(n):
                p = [rings[i][k], rings[i][(k + 1) % n], rings[i + 1][(k + 1) % n], rings[i + 1][k]]
                ctr = sum(p, Vector()) / 4
                self.quad(p, mt, ctr - c, True)

    def tube(self, pts, r, mt, n=6):
        pts = [Vector(p) for p in pts]
        rings = []
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            u = d.cross(Vector((1, 0, 0)) if abs(d.x) < .9 else Vector((0, 1, 0))).normalized()
            w = d.cross(u)
            rings.append([p + (u * cos(2 * pi * k / n) + w * sin(2 * pi * k / n)) * r for k in range(n)])
        for i in range(len(rings) - 1):
            for k in range(n):
                q = [rings[i][k], rings[i][(k + 1) % n], rings[i + 1][(k + 1) % n], rings[i + 1][k]]
                self.quad(q, mt, sum(q, Vector()) / 4 - (pts[i] + pts[i + 1]) / 2, True)

    def text(self, s, p, right, up, size, mt, lift=.003):
        """Flat text centred on p, reading along `right`, facing right x up."""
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
            self.poly([p + right * me.vertices[i].co.x + up * me.vertices[i].co.y + nrm * lift for i in poly.vertices], mt)
        ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh_clear()
        bpy.data.objects.remove(ob)


PARTS = []


def part(name, origin=(0, 0, 0)):
    p = Part(name, origin)
    PARTS.append(p)
    return p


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
# dado line round the room (broken by the door and the shop window)
for z0, z1 in [(ZR, DOOR[0]), (DOOR[1], WIN[0]), (WIN[1], ZL)]:
    walls.box(XF - .006, XF, DADO - .012, DADO + .012, z0, z1, "DadoLine", "X")
walls.box(XB, XB + .006, DADO - .012, DADO + .012, ZR, ZL, "DadoLine", "x")
walls.box(XB, XF, DADO - .012, DADO + .012, ZR, ZR + .006, "DadoLine", "z")
walls.box(XB, XF, DADO - .012, DADO + .012, ZL - .006, ZL, "DadoLine", "Z")
# window sills, threshold, net curtain
walls.box(XF - .22, XO - .07, WIN[2] - .035, WIN[2], WIN[0] - .05, WIN[1] + .05, "Enamel")
walls.box(XF - .12, XO - .07, WIN2[2] - .03, WIN2[2], WIN2[0] - .04, WIN2[1] + .04, "Enamel")
walls.box(XF, XO, FL - .01, FL + .004, DOOR[0], DOOR[1], "Metal")
walls.quad([(XF - .05, 2.2, WIN[0]), (XF - .05, WIN[3], WIN[0]), (XF - .05, WIN[3], WIN[1]), (XF - .05, 2.2, WIN[1])], "Curtain", (-1, 0, 0))
walls.box(XF - .07, XF - .04, WIN[3] - .01, WIN[3] + .02, WIN[0] - .1, WIN[1] + .1, "Metal")

glass = part("GS_Szyby")
for z0, z1, y0, y1 in [WIN, WIN2]:
    glass.box(-146.228, -146.222, y0, y1, z0, z1, "Glass")

floor = part("GS_Podloga")
NX, NZ = 30, 33
for i in range(NX):
    for k in range(NZ):
        x0, x1 = XB + (XF - XB) * i / NX, XB + (XF - XB) * (i + 1) / NX
        z0, z1 = ZR + (ZL - ZR) * k / NZ, ZR + (ZL - ZR) * (k + 1) / NZ
        floor.quad([(x0, FL, z0), (x1, FL, z0), (x1, FL, z1), (x0, FL, z1)], "FloorA" if (i + k) % 2 else "FloorB", (0, 1, 0))
floor.quad([(XF, FL, DOOR[0]), (XO, FL, DOOR[0]), (XO, FL, DOOR[1]), (XF, FL, DOOR[1])], "FloorB", (0, 1, 0))
floor.box(-147.45, XF - .02, FL, FL + .012, DOOR[0] + .1, DOOR[1] - .1, "Mat")            # doormat

# ---------------------------------------------------------------- the counter (lada) in three parts
lada = part("GS_Lada")
goods = part("GS_Towary")
# A: sweets counter with a glass case, z 6.35..9.3
lada.box(CX0, CX1, FL, .88, ZR, 9.3, {"Y": "Laminate", "*": "Veneer"})
lada.box(CX1 - .005, CX1 + .01, FL, .2, ZR, 9.3, "VeneerDark")
for z in [7.3, 8.3]:
    lada.box(CX1, CX1 + .008, .2, .86, z - .01, z + .01, "VeneerDark")
lada.box(CX0 + .04, CX1 - .02, .88, 1.2, ZR + .1, 9.2, "Glass")
for x in [CX0 + .04, CX1 - .02]:
    for y in [.88, 1.2]:
        lada.box(x - .01, x + .01, y - .01, y + .01, ZR + .1, 9.2, "Metal")
for z in [ZR + .1, 9.2]:
    for x in [CX0 + .04, CX1 - .02]:
        lada.box(x - .01, x + .01, .88, 1.2, z - .01, z + .01, "Metal")
for i in range(26):
    for row in range(3):
        z = ZR + .2 + i * .1
        x = CX0 + .12 + row * .17
        goods.box(x - .06, x + .06, .885, .885 + random.choice([.025, .04, .05]), z, z + .075, random.choice(LABELS))
# B: main counter with the scale and the till, z 9.3..12.2
lada.box(CX0, CX1, FL, .92, 9.3, 12.2, {"*": "Veneer"})
lada.box(CX0 - .02, CX1 + .05, .92, .96, 9.28, 12.22, "Laminate")
lada.box(CX1 - .005, CX1 + .01, FL, .2, 9.3, 12.2, "VeneerDark")
for z in [10.25, 11.2]:
    lada.box(CX1, CX1 + .008, .2, .9, z - .01, z + .01, "VeneerDark")
# dial scale, dial towards the customer
sx, sz = -153.38, 10.25
lada.box(sx - .17, sx + .17, .96, 1.04, sz - .2, sz + .2, "Dial")
lada.cyl((sx, 1.04, sz), "y", .03, .16, "Dial")
lada.cyl((sx, 1.06, sz + .02), "y", .17, .015, "Steel", 16)                     # pan
lada.box(sx - .05, sx + .05, 1.04, 1.18, sz - .12, sz - .06, "Dial")
lada.cyl((sx - .06, 1.36, sz - .09), "x", .16, .12, "Dial", 20)
for side in (1, -1):
    face_x = sx - .06 + (.121 if side > 0 else -.001)
    lada.quad([(face_x, 1.36 + .13 * sin(2 * pi * k / 20), sz - .09 + .13 * cos(2 * pi * k / 20)) for k in range(20)],
              "Paper", (side, 0, 0))
    for k in range(12):
        a = 2 * pi * k / 12
        lada.box(face_x + side * .001 - .001, face_x + side * .001 + .001, 1.36 + .115 * sin(a) - .006, 1.36 + .115 * sin(a) + .006,
                 sz - .09 + .115 * cos(a) - .006, sz - .09 + .115 * cos(a) + .006, "Ink")
    lada.box(face_x + side * .002 - .001, face_x + side * .002 + .001, 1.36, 1.465, sz - .093, sz - .087, "Red")
# till
tx, tz = -153.45, 11.5
lada.box(tx - .2, tx + .2, .96, 1.08, tz - .22, tz + .22, "Plastic")
lada.quad([(tx - .2, 1.08, tz - .2), (tx + .05, 1.16, tz - .2), (tx + .05, 1.16, tz + .2), (tx - .2, 1.08, tz + .2)], "Plastic", (-1, 1, 0))
lada.box(tx + .05, tx + .2, 1.08, 1.16, tz - .2, tz + .2, "Plastic")
for i in range(5):
    for k in range(4):
        x = tx - .17 + i * .045
        z = tz - .12 + k * .07
        lada.box(x, x + .03, 1.09 + (x - tx + .2) * .3, 1.1 + (x - tx + .2) * .3, z, z + .05, "Enamel")
lada.box(tx + .12, tx + .16, 1.16, 1.36, tz - .03, tz + .03, "Plastic")
lada.box(tx + .1, tx + .2, 1.36, 1.43, tz - .1, tz + .1, "Plastic")
lada.box(tx + .2, tx + .202, 1.37, 1.42, tz - .08, tz + .08, "Display")
lada.cyl((tx - .1, 1.16, tz + .17), "z", .035, .06, "Paper")                    # paper roll
lada.box(CX1 - .2, CX1 + .03, .96, .975, 10.75, 10.98, "Plastic")              # change tray
# candy stand on the counter
for i in range(3):
    y = .96 + i * .1
    lada.box(CX1 - .26 + i * .05, CX1 - .02, y, y + .012, 9.42, 9.85, "ShelfGrey")
    for k in range(6):
        goods.box(CX1 - .22 + i * .05, CX1 - .06, y + .012, y + .07, 9.45 + k * .066, 9.5 + k * .066, random.choice(LABELS))
# C: chilled deli case, z 12.2..15.3
lada.box(CX0, CX1, FL, .82, 12.2, 15.3, {"*": "Enamel"})
lada.box(CX1 - .005, CX1 + .006, .16, .3, 12.3, 15.2, "Plastic")              # front grille
for k in range(40):
    z = 12.33 + k * .072
    lada.box(CX1 + .006, CX1 + .009, .18, .28, z, z + .03, "Steel")
lada.box(CX0, CX1 - .02, .82, .86, 12.25, 15.25, "Steel")
prof = [(CX1, .86), (CX1 - .015, 1.0), (CX1 - .06, 1.14), (CX1 - .16, 1.25), (CX1 - .32, 1.30)]
for a, b in zip(prof, prof[1:]):
    lada.quad([(a[0], a[1], 12.25), (b[0], b[1], 12.25), (b[0], b[1], 15.25), (a[0], a[1], 15.25)], "Glass", (1, 1, 0))
for z, s in [(12.25, -1), (15.25, 1)]:
    lada.quad([(CX0 + .02, .86, z)] + [(x, y, z) for x, y in prof] + [(CX0 + .02, 1.30, z)], "Glass", (0, 0, s))
lada.box(CX0, CX1 - .32, 1.30, 1.34, 12.22, 15.28, "Enamel")
for z in (12.24, 15.26):
    lada.box(CX1 - .02, CX1 + .005, .82, .9, z - .02, z + .02, "Steel")
# deli goods on trays
for i, z in enumerate([12.4, 13.15, 13.9, 14.6]):
    lada.box(CX0 + .1, CX1 - .12, .86, .875, z, z + .6, "Steel")
for k in range(5):                                                               # sausages lying along x
    goods.cyl((CX0 + .14, .9, 12.48 + k * .1), "x", .035, .42, random.choice(["Sausage", "SausageDark"]), 8)
for k in range(3):                                                               # cheese blocks
    goods.box(CX0 + .15 + k * .14, CX0 + .26 + k * .14, .875, .95, 13.2, 13.7, "Cheese")
goods.cyl((CX0 + .3, .875, 13.98 + .25), "y", .13, .12, "Cheese", 14)        # cheese wheel
for k in range(3):                                                               # hams
    goods.ball((CX0 + .2 + k * .14, .93, 14.75), .07, "Ham", 8, (1, .8, 1.6))
goods.box(CX0 + .14, CX0 + .5, .875, .9, 14.95, 15.15, "Fat")                  # slab of salo
# flap gap for the staff and its half door
lada.box(CX0, CX1, .92, .96, 15.3, ZL, "Laminate")
lada.box(-153.4, -153.36, .25, .9, 15.32, ZL - .02, "Veneer")

# ---------------------------------------------------------------- shelves behind the counter
reg = part("GS_Regaly")
SHELF_Y = [.18, .6, 1.02, 1.44, 1.86, 2.28]
RX0, RX1 = XB, XB + .46
reg.box(RX0, RX0 + .01, FL, 2.42, ZR, 12.2, "ShelfGreen")
for i in range(7):
    z = ZR + i * (12.2 - ZR) / 6
    reg.box(RX0, RX1, FL, 2.42, z - .012, z + .012, "ShelfGreen")
for y in SHELF_Y:
    reg.box(RX0, RX1, y - .025, y, ZR, 12.2, "ShelfGreen")
    reg.box(RX1, RX1 + .004, y - .05, y - .005, ZR, 12.2, "PriceStrip")
reg.box(RX0, RX1 + .02, 2.42, 2.46, ZR - .01, 12.21, "ShelfGreen")


def product(p, x, y, z, kind):
    """A product standing on y, its front face at x (facing +x). Returns its width along z."""
    lab = random.choice(LABELS)
    if kind == "bottle":
        body = random.choice(["BottleClear", "BottleClear", "BottleBrown", "BottleGreen", "Oil"])
        r, h = .036, random.uniform(.22, .28)
        p.cyl((x - r, y, z + r), "y", r, h * .62, body, 8, "b")
        p.cyl((x - r, y + h * .62, z + r), "y", r, h * .18, body, 8, "", r1=.014)
        p.cyl((x - r, y + h * .8, z + r), "y", .014, h * .2, body, 8, "")
        p.cyl((x - r, y + h - .02, z + r), "y", .0155, .022, random.choice(["Red", "Gold", "Steel"]), 8)
        p.cyl((x - r, y + h * .2, z + r), "y", r + .002, h * .25, lab, 8, "")
        return 2 * r + .012
    if kind == "jar":
        body = random.choice(["Pickle", "Jam", "Honey", "Pickle"])
        r, h = .042, .12
        p.cyl((x - r, y, z + r), "y", r, h, body, 8, "b")
        p.cyl((x - r, y + h, z + r), "y", r * .9, .018, random.choice(["Gold", "Red", "Enamel"]), 8)
        p.cyl((x - r, y + .025, z + r), "y", r + .002, .06, lab, 8, "")
        return 2 * r + .01
    if kind == "can":
        r, h = .037, random.choice([.05, .11])
        p.cyl((x - r, y, z + r), "y", r, h, "Steel", 8)
        p.cyl((x - r, y + .006, z + r), "y", r + .001, h - .012, lab, 8, "")
        return 2 * r + .008
    if kind == "packet":
        w, h = .1, random.uniform(.16, .22)
        p.box(x - .07, x, y, y + h, z, z + w, {"X": lab, "*": "Paper"})
        return w + .008
    w, h, d = random.uniform(.06, .16), random.uniform(.1, .3), random.uniform(.06, .2)
    p.box(x - d, x, y, y + h, z, z + w, {"X": lab, "*": random.choice(["Cardboard", lab])})
    return w + .006


def fill(p, x, y, z0, z1, kinds, top):
    z = z0
    while True:
        kind = random.choice(kinds)
        trial = Part("trial")
        w = product(trial, x, y, z, kind)
        if z + w > z1:
            break
        if max(v.y for v in trial.v) > top:
            z += w
            continue
        p.v_off = len(p.v)
        for f, m, s in zip(trial.f, trial.m, trial.s):
            p.poly([trial.v[i] for i in f], m, s)
        z += w


for li, y in enumerate(SHELF_Y[:-1]):
    top = SHELF_Y[li + 1] - .05
    kinds = [["packet", "box"], ["packet", "box", "can"], ["jar", "can", "box"], ["bottle", "jar"],
             ["bottle", "bottle", "box"]][li]
    if li == 2:                                     # mayonnaise at eye level, Marysia's errand
        for k in range(9):
            z = 9.25 + k * .095
            goods.cyl((RX1 - .1, y, z + .045), "y", .045, .11, "Mayo", 10)
            goods.cyl((RX1 - .1, y + .11, z + .045), "y", .04, .02, "LidBlue", 10)
            goods.cyl((RX1 - .1, y + .03, z + .045), "y", .047, .05, "Label2", 10, "")
        goods.text("MAJONEZ", (RX1 + .005, y - .028, 9.67), (0, 0, 1), (0, 1, 0), .03, "Ink")
        fill(goods, RX1 - .03, y, ZR + .05, 9.2, kinds, top)
        fill(goods, RX1 - .03, y, 10.15, 12.15, kinds, top)
    else:
        fill(goods, RX1 - .03, y, ZR + .05, 12.15, kinds, top)
top_y = SHELF_Y[-1]
fill(goods, RX1 - .03, top_y, ZR + .05, 12.15, ["box", "packet"], 2.75)

# white tiles, hook rail and hanging sausages behind the deli case
TZ0 = 12.2
reg.box(XB, XB + .004, FL, 2.0, TZ0, ZL, "Tile")
for k in range(int((ZL - TZ0) / .15) + 1):
    z = TZ0 + k * .15
    reg.box(XB + .004, XB + .006, FL, 2.0, z - .002, z + .002, "Grout")
for k in range(13):
    y = FL + k * .15
    reg.box(XB + .004, XB + .006, y - .002, y + .002, TZ0, ZL, "Grout")
reg.box(XB, XB + .004, 2.0, 2.02, TZ0, ZL, "Grout")
reg.cyl((XB + .14, 1.86, TZ0 + .15), "z", .012, ZL - TZ0 - .3, "Steel", 6)
for z in [TZ0 + .3, 14.3, ZL - .3]:
    reg.box(XB, XB + .15, 1.84, 1.87, z - .01, z + .01, "Steel")
for k in range(19):
    z = TZ0 + .3 + k * .2
    goods.tube([(XB + .14, 1.86, z), (XB + .14, 1.80, z), (XB + .16, 1.76, z)], .004, "Steel", 4)
    if k % 3 == 2:                                       # bundle of thin sausages
        for j in range(5):
            goods.cyl((XB + .14 + (j - 2) * .012, 1.76, z + (j % 2) * .01), "y", .009, -.4, "SausageDark", 5)
    else:                                                # horseshoe ring sausage
        r = .09
        pts = [(XB + .16, 1.76 - r + r * cos(a), z + r * sin(a)) for a in [i * pi / 8 for i in range(-7, 8)]]
        goods.tube(pts, .02, random.choice(["Sausage", "SausageDark"]), 6)

# staff area: sacks, crates, stool
for i, (x, z, y) in enumerate([(-155.05, 15.75, FL), (-154.55, 15.75, FL), (-154.8, 15.8, FL + .2)]):
    reg.box(x - .22, x + .22, y, y + .2, z - .3, z + .3, "Paper")
    goods.text("CUKIER", (x + .222, y + .1, z), (0, 0, -1), (0, 1, 0), .07, "Ink")
reg.cyl((-154.3, FL, 11.3), "y", .17, .6, "Plastic", 12)
reg.box(-154.9, -154.45, FL, .33, 13.2, 13.65, "CrateYellow")

# ---------------------------------------------------------------- customer side
shop = part("GS_Wyposazenie")
# grey self-service shelf on the right wall: household goods
HX0, HX1 = -152.6, -148.3
for i in range(5):
    x = HX0 + i * (HX1 - HX0) / 4
    shop.box(x - .015, x + .015, FL, 1.9, ZR, ZR + .42, "ShelfGrey")
shop.box(HX0, HX1, FL, 1.9, ZR, ZR + .01, "ShelfGrey")
for y in [.2, .6, 1.0, 1.4, 1.84]:
    shop.box(HX0, HX1, y - .02, y, ZR, ZR + .42, "ShelfGrey")
    shop.box(HX0, HX1, y - .045, y - .005, ZR + .42, ZR + .424, "PriceStrip")


def fill_z(p, y, x0, x1, top):
    """Fill a shelf against the right wall, products facing +z."""
    x = x0
    while x < x1 - .16:
        kind = random.choice(["roll", "det", "det", "box"])
        lab = random.choice(LABELS)
        if kind == "roll":
            w, h = .2, .24
            p.box(x, x + w, y, y + h, ZR + .05, ZR + .38, "Paper")
            p.box(x - .001, x + w + .001, y + .07, y + .14, ZR + .049, ZR + .381, lab)
        elif kind == "det":
            w, h = .1, random.uniform(.2, .3)
            p.box(x, x + w, y, y + h, ZR + .2, ZR + .36, lab)
            p.cyl((x + .05, y + h, ZR + .3), "y", .018, .04, random.choice(["Enamel", "Red", "LidBlue"]), 6)
        else:
            w, h = random.uniform(.12, .25), random.uniform(.06, .2)
            p.box(x, x + w, y, y + h, ZR + .1, ZR + .38, {"Z": lab, "*": "Cardboard"})
        if y + h > top:
            pass
        x += w + .015


for y, top in [(.2, .55), (.6, .95), (1.0, 1.35), (1.4, 1.79), (1.84, 2.2)]:
    fill_z(goods, y, HX0 + .03, HX1, top)

# drinks fridge right of the door, glass door towards the room
FX0, FX1, FZ0, FZ1 = -148.15, -147.25, ZR, 7.0
shop.box(FX0, FX1, FL, 2.05, FZ0, FZ1, {"Z": None, "*": "FridgeBody"})
shop.box(FX0, FX1, FL, .25, FZ1 - .02, FZ1, "FridgeBody")
shop.box(FX0, FX1, 1.82, 2.05, FZ1 - .02, FZ1 + .01, "FridgeBody")
shop.box(FX0 + .06, FX1 - .06, 1.86, 2.0, FZ1 + .01, FZ1 + .012, "FridgeLight")
goods.text("ZIMNE NAPOJE", ((FX0 + FX1) / 2, 1.93, FZ1 + .013), (1, 0, 0), (0, 1, 0), .085, "Red", .001)
shop.box(FX0, FX0 + .04, .25, 1.82, FZ1 - .02, FZ1 + .01, "FridgeBody")
shop.box(FX1 - .04, FX1, .25, 1.82, FZ1 - .02, FZ1 + .01, "FridgeBody")
shop.box(FX1 - .07, FX1 - .05, .9, 1.3, FZ1 + .01, FZ1 + .04, "Plastic")       # handle
glass.box(FX0 + .04, FX1 - .04, .25, 1.82, FZ1 - .008, FZ1 - .002, "Glass")
shop.box(FX0 + .02, FX1 - .02, .25, 1.82, FZ0 + .02, FZ1 - .05, {"Z": None, "*": "FridgeLight"})
for y in [.3, .68, 1.06, 1.44]:
    shop.box(FX0 + .03, FX1 - .03, y - .015, y, FZ0 + .05, FZ1 - .05, "Steel")
    x = FX0 + .07
    while x < FX1 - .09:
        body = random.choice(["Water", "BottleGreen", "BottleBrown", "Label0", "Label5", "Label3"])
        goods.cyl((x + .035, y, FZ1 - .16), "y", .034, .22, body, 8, "b")
        goods.cyl((x + .035, y + .22, FZ1 - .16), "y", .034, .07, body, 8, "", r1=.013)
        goods.cyl((x + .035, y + .29, FZ1 - .16), "y", .014, .02, "Red", 6)
        goods.cyl((x + .035, y + .07, FZ1 - .16), "y", .036, .06, random.choice(LABELS), 8, "")
        x += .08

# chest freezer with ice cream by the left wall
IX0, IX1, IZ0, IZ1 = -150.3, -148.9, 15.62, 16.3
shop.box(IX0, IX1, FL, .86, IZ0, IZ1, {"Y": None, "*": "Enamel"})
shop.box(IX0, IX1, .86, .9, IZ0, IZ0 + .05, "Enamel")
shop.box(IX0, IX1, .86, .9, IZ1 - .05, IZ1, "Enamel")
shop.box(IX0, IX0 + .05, .86, .9, IZ0, IZ1, "Enamel")
shop.box(IX1 - .05, IX1, .86, .9, IZ0, IZ1, "Enamel")
shop.box(IX0 + .05, IX1 - .05, .55, .56, IZ0 + .05, IZ1 - .05, "FridgeLight")
for i in range(9):
    for k in range(4):
        goods.box(IX0 + .08 + i * .135, IX0 + .2 + i * .135, .56, .56 + random.choice([.05, .07, .09]),
                  IZ0 + .08 + k * .13, IZ0 + .19 + k * .13, random.choice(LABELS))
glass.box(IX0 + .05, IX1 - .05, .885, .89, IZ0 + .05, IZ1 - .05, "Glass")
goods.text("LODY", ((IX0 + IX1) / 2, .5, IZ0 - .001), (-1, 0, 0), (0, 1, 0), .16, "LidBlue", .001)

# wooden bread rack on the left wall, sloping shelves
BX0, BX1, BZ0, BZ1 = -152.85, -151.0, 15.82, ZL
for x in [BX0, BX1]:
    shop.box(x - .02, x + .02, FL, 1.75, BZ0, BZ1, "Crate")
for i, y in enumerate([.35, .75, 1.15, 1.55]):
    for j in range(6):
        z = BZ0 + .02 + j * .085
        shop.box(BX0, BX1, y - .02 + j * .02, y + j * .02, z, z + .06, "Crate")
    for k in range(8):
        x = BX0 + .12 + k * .22
        if random.random() < .8:
            if (i + k) % 3:
                goods.ball((x, y + .07, BZ0 + .22), .12, random.choice(["Bread", "BreadDark"]), 8, (.8, .45, 1.6))
            else:
                goods.ball((x - .04, y + .06, BZ0 + .2), .09, "Bread", 8, (1, .5, 1))
goods.text("PIECZYWO", ((BX0 + BX1) / 2, 1.95, ZL - .003), (-1, 0, 0), (0, 1, 0), .14, "VeneerDark")

# crates of vegetables under the shop window
for i, (z0, kind) in enumerate([(9.85, "Potato"), (10.62, "Onion"), (11.39, "Apple")]):
    x0, x1, z1 = -147.3, -146.68, z0 + .7
    shop.box(x0, x1, FL, .17, z0, z1, "Crate")
    for x in (x0, x1 - .02):
        shop.box(x, x + .02, .17, .45, z0, z1, "Crate")
    for z in (z0, z1 - .02):
        shop.box(x0, x1, .17, .45, z, z + .02, "Crate")
    for k in range(26):
        goods.ball((random.uniform(x0 + .07, x1 - .07), random.uniform(.2, .42), random.uniform(z0 + .07, z1 - .07)),
                   .04 if kind != "Potato" else .045, kind, 6, (1, .85 if kind == "Onion" else 1, 1.2 if kind == "Potato" else 1))
    goods.text({"Potato": "ZIEMNIAKI", "Onion": "CEBULA", "Apple": "JABŁKA"}[kind], (x0 - .001, .32, z0 + .35),
               (0, 0, -1), (0, 1, 0), .055, "Ink")

# water packs stacked by the left wall
for i in range(3):
    for j in range(2):
        x, y = -148.55 + j * .43, FL + i * .33
        shop.box(x, x + .4, y, y + .32, 15.78, 16.32, "Water")
        shop.box(x - .002, x + .402, y + .1, y + .2, 15.778, 16.322, "Label1")

# pots of geraniums on the sill
for z in (10.1, 11.9):
    shop.cyl((-146.75, WIN[2], z), "y", .07, .13, "Pot", 10, r1=.085)
    for k in range(7):
        goods.ball((-146.75 + random.uniform(-.07, .07), WIN[2] + .2 + random.uniform(0, .08), z + random.uniform(-.08, .08)),
                   .05, "Leaf", 6)
    for k in range(4):
        goods.ball((-146.75 + random.uniform(-.06, .06), WIN[2] + .3 + random.uniform(0, .05), z + random.uniform(-.07, .07)),
                   .025, "Red", 6)

# ---------------------------------------------------------------- notices, clock, calendar, back-room door
signs = part("GS_Napisy")
signs.box(XB, XB + .006, 2.12, 2.6, 12.45, 15.95, "Paper")
for i, line in enumerate(["NIE SPRZEDAJEMY ALKOHOLU", "OSOBOM NIETRZEŹWYM", "I NIELETNIM"]):
    signs.text(line, (XB + .007, 2.48 - i * .13, 14.2), (0, 0, -1), (0, 1, 0), .1, "Red")
signs.box(XF - .005, XF, 1.35, 1.95, DOOR[1] + .2, WIN[0] - .15, "Paper")
for i, line in enumerate(["GODZINY OTWARCIA", "PN–PT 6–18", "SOB 6–14", "NIEDZ. NIECZYNNE"]):
    signs.text(line, (XF - .006, 1.85 - i * .13, (DOOR[1] + WIN[0]) / 2 + .025), (0, 0, 1), (0, 1, 0), .05 if i == 0 else .065, "Ink")
signs.box(XB, XB + .02, 2.5, 2.92, 6.7, 9.0, "ShelfGreen")
signs.text("GS SKLEP NR 22", (XB + .021, 2.71, 7.85), (0, 0, -1), (0, 1, 0), .2, "Enamel")
# clock above the shelves
signs.cyl((XB, 2.71, 10.2), "x", .17, .04, "Plastic", 20)
signs.quad([(XB + .041, 2.71 + .15 * sin(2 * pi * k / 20), 10.2 - .15 * cos(2 * pi * k / 20)) for k in range(20)], "Dial", (1, 0, 0))
signs.box(XB + .042, XB + .045, 2.71, 2.81, 10.19, 10.21, "Ink")
signs.box(XB + .045, XB + .048, 2.70, 2.72, 10.2, 10.27, "Ink")
for k in range(12):
    a = 2 * pi * k / 12
    signs.box(XB + .042, XB + .044, 2.71 + .13 * sin(a) - .008, 2.71 + .13 * sin(a) + .008,
              10.2 + .13 * cos(a) - .004, 10.2 + .13 * cos(a) + .004, "Ink")
# calendar on the left wall, December
signs.box(-150.9, -150.3, 1.45, 2.25, ZL - .004, ZL, "Paper")
signs.box(-150.86, -150.34, 1.82, 2.2, ZL - .005, ZL - .004, "Label9")
signs.text("GRUDZIEŃ", (-150.6, 1.74, ZL - .006), (-1, 0, 0), (0, 1, 0), .06, "Red")
for r in range(5):
    for c in range(7):
        signs.box(-150.86 + c * .075, -150.82 + c * .075, 1.52 + r * .04, 1.545 + r * .04, ZL - .006, ZL - .005, "Ink")
# back-room door behind the counter
dz = ZL
signs.box(-155.1, -154.1, FL, 2.18, dz - .03, dz, "Veneer")
signs.box(-155.02, -154.18, FL, 2.12, dz - .04, dz - .03, "DoorBrown")
signs.box(-154.3, -154.24, 1.0, 1.04, dz - .08, dz - .04, "Steel")
signs.box(-154.85, -154.43, 1.55, 1.7, dz - .042, dz - .04, "Paper")
signs.text("ZAPLECZE", (-154.64, 1.625, dz - .043), (-1, 0, 0), (0, 1, 0), .07, "Ink", .001)

# ---------------------------------------------------------------- fluorescent fittings
lamps = part("GS_Lampy")
LAMPS = [(x, z) for x in (-148.4, -151.0, -154.3) for z in (8.9, 13.4)]
for x, z in LAMPS:
    lamps.box(x - .66, x + .66, CE - .07, CE, z - .13, z + .13, "LampHousing")
    for dzt in (-.05, .05):
        lamps.cyl((x - .62, CE - .085, z + dzt), "x", .013, 1.24, "Tube", 8)

# ---------------------------------------------------------------- the entrance door (hinged, origin on the hinge)
door = part("GS_Drzwi", HINGE)
hx, hz = HINGE.x, HINGE.z
L = DOOR[1] - .02 - hz                       # leaf width along z
dx0, dx1 = hx - .045, hx + .045
door.box(dx0, dx1, .11, 1.18, hz, hz + L, "DoorBrown")
door.box(dx0, dx1, 1.18, 1.28, hz, hz + L, "DoorBrown")
door.box(dx0, dx1, 1.28, 2.44, hz, hz + .14, "DoorBrown")
door.box(dx0, dx1, 1.28, 2.44, hz + L - .14, hz + L, "DoorBrown")
door.box(dx0, dx1, 2.44, 2.53, hz, hz + L, "DoorBrown")
door.box(hx - .008, hx + .008, 1.28, 2.44, hz + .14, hz + L - .14, "Glass")
door.box(hx + .009, hx + .012, 1.52, 1.84, hz + .7, hz + 1.12, "Paper")
door.box(dx1 + .01, dx1 + .03, .26, 1.04, hz + .1, hz + L - .1, "VeneerDark")
for side in (1, -1):
    x = dx1 if side > 0 else dx0
    door.box(min(x, x + side * .06), max(x, x + side * .06), .94, 1.34, hz + L - .11, hz + L - .05, "Steel")

# ---------------------------------------------------------------- build Blender objects, export
def g2b(v):
    return Vector((v.x, -v.z, v.y))


total = 0
for p in PARTS:
    names = sorted(set(p.m))
    me = bpy.data.meshes.new(p.name)
    me.from_pydata([g2b(v - p.origin) for v in p.v], [], p.f)
    for n in names:
        me.materials.append(MATS[n])
    for poly, m, s in zip(me.polygons, p.m, p.s):
        poly.material_index = names.index(m)
        poly.use_smooth = s
    me.validate()
    ob = bpy.data.objects.new(p.name, me)
    ob.location = g2b(p.origin)
    scene.collection.objects.link(ob)
    total += len(me.vertices)
    print("part", p.name, len(me.vertices), "verts")
print("total verts", total)
out = os.path.join(ROOT, "godot", "shop", "sklep_wnetrze.glb")
os.makedirs(os.path.dirname(out), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True)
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
                          ("counter", (-150.2, 1.6, 9.0), (-155.0, 1.3, 11.5)),
                          ("deli", (-151.0, 1.6, 12.3), (-155.0, 1.2, 14.6)),
                          ("room", (-154.8, 1.8, 15.6), (-146.6, 1.0, 9.0))]:
        cam.location = g2b(Vector(eye))
        d = g2b(Vector(at)) - g2b(Vector(eye))
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(rdir, "shop_" + name + ".png")
        bpy.ops.render.render(write_still=True)
