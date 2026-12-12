"""Build the NPC "Ewonka", who stands in the door niche and smokes.
Run: Blender -b --factory-startup -P build_ewonka.py

Same construction as build_jacek.py: lofted parts on pivot empties (Head, Torso, shoulder_r/l,
elbow_r/l, hip_r/l, knee_r/l), face from a projected portrait. She faces -Y (Godot +Z), like Krzychu.
The face texture godot/characters/ewonka/portrait.png is cropped 1:1 from the user's frontal photo
(x 140-380, y 230-560). The planar UV map is a least-squares fit of the landmarks in LANDMARKS
(photo pixels) to the relief in face(); the glasses are placed with the same fit.
The cigarette and the arm poses are added in Godot (ewonka.gd).
"""
import bpy, math, os, random
import numpy as np
from math import sin, cos, pi, exp, asin
from mathutils import Vector

try:
    ROOT = os.path.dirname(os.path.abspath(__file__))
except NameError:
    ROOT = os.getcwd()
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
rnd = random.Random(7)
SCALE = .92                                     # she is about 1.62 m tall

# photo pixel -> head-local (x, z) of the relief in face()
LANDMARKS = [((212, 372), (-.031, .119)), ((304, 374), (.031, .119)), ((260, 428), (0, .084)),
             ((268, 474), (0, .047)), ((238, 474), (-.027, .048)), ((298, 472), (.027, .048)),
             ((262, 535), (0, .006))]
CROP = (140, 230, 240, 330)                     # x0, y0, width, height of portrait.png in the photo
A = np.array([[x, z, 1] for _, (x, z) in LANDMARKS])
FU = np.linalg.lstsq(A, np.array([p[0] for p, _ in LANDMARKS], float), rcond=None)[0]
FV = np.linalg.lstsq(A, np.array([p[1] for p, _ in LANDMARKS], float), rcond=None)[0]
for (px, py), (x, z) in LANDMARKS:
    print("fit %.3f %.3f -> %.1f %.1f (photo %d %d)" % (x, z, FU @ [x, z, 1], FV @ [x, z, 1], px, py))
INV = np.linalg.inv(np.array([FU, FV, [0, 0, 1]]))


def photo_to_head(px, py):
    x, z, _ = INV @ [px, py, 1]
    return x, z


def node(name, loc, parent=None):
    ob = bpy.data.objects.new(name, None)
    scene.collection.objects.link(ob)
    ob.parent = parent
    ob.location = loc
    return ob


base = node("EwonkaModel", (0, 0, 0))
base.scale = (SCALE,) * 3
body = node("Torso", (0, 0, .94), base)
head = node("Head", (0, -.021, .605), body)
mats = {}


def mat(name, c, rough=.82, metal=0.0):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*c, 1)
    shader = m.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*c, 1)
    shader.inputs["Roughness"].default_value = rough
    shader.inputs["Metallic"].default_value = metal
    mats[name] = m


for n, c in dict(Skin=(.50, .30, .20), Face=(.50, .30, .20), Sweater=(.15, .17, .205), Rib=(.12, .14, .17),
                 Trousers=(.018, .018, .022), Slipper=(.035, .025, .022), Sole=(.10, .09, .08),
                 Hair=(.42, .38, .32), HairGrey=(.26, .24, .22), HairRoot=(.12, .10, .085),
                 Frame=(.012, .010, .010)).items():
    mat(n, c, .35 if n == "Frame" else .82)
mat("Pearl", (.80, .78, .74), .25)
mat("Ring", (.75, .55, .30), .3, 1.0)

groups = {}


def surface(parent, material, verts, faces, uv=None):
    vs, fs, ms, uvs = groups.setdefault(parent, ([], [], [], []))
    n = len(vs)
    vs.extend(verts)
    fs.extend([tuple(i + n for i in f) for f in faces])
    ms.extend([material] * len(faces))
    uvs.extend(uv if uv else [(v[0], v[2]) for v in verts])


def loft(parent, material, profile, n=24, warp=None):
    vs = []; fs = []; uv = []
    for j, (z, x, y, w, d) in enumerate(profile):
        for i in range(n + 1):
            t = (2 * i / n - 1) * pi
            v = Vector((x + w * sin(t), y - d * cos(t), z))
            if warp:
                v = warp(v, t, j)
            vs.append(v)
            uv.append((t * .19, v.z * 2.6))
            a = j * (n + 1) + i
            if i and j:
                fs.append((a - n - 2, a - n - 1, a, a - 1))
    fs.extend([tuple(range(n - 1, -1, -1)), tuple(range(len(vs) - n - 1, len(vs) - 1))])
    surface(parent, material, vs, fs, uv)


def oval(p, m, c, r, n=16):
    loft(p, m, [(c[2] + r[2] * sin(a), c[0], c[1], r[0] * cos(a), r[1] * cos(a))
                for a in [(i / 10 - .5) * 3.10 for i in range(11)]], n)


def cord(p, m, pts, radii, n=8):
    pts = [Vector(q) for q in pts]; vs = []; fs = []
    u = Vector((0, 1, 0))
    for j, v in enumerate(pts):
        tangent = (pts[min(j + 1, len(pts) - 1)] - pts[max(j - 1, 0)]).normalized()
        if abs(tangent.dot(u)) > .97:
            u = Vector((1, 0, 0))
        b = tangent.cross(u).normalized()
        u = b.cross(tangent)
        for k in range(n):
            a = 2 * pi * k / n
            vs.append(v + radii[j] * (u * cos(a) + b * sin(a)))
            if j:
                i = (j - 1) * n + k; l = (j - 1) * n + (k + 1) % n
                fs.append((i, l, l + n, i + n))
    fs.extend([tuple(reversed(range(n))), tuple(range(len(vs) - n, len(vs)))])
    surface(p, m, vs, fs)


def smooth_path(pts, per=3):
    pts = [Vector(p) for p in pts]; out = []
    for i in range(len(pts) - 1):                   # Catmull-Rom
        p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
        for k in range(per):
            t = k / per
            out.append(.5 * (2 * p1 + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                             + (-p0 + 3 * p1 - 3 * p2 + p3) * t * t * t))
    out.append(pts[-1])
    return out


# ---------------------------------------------------------------- sweater body, neck, pearls
def knit(v, t, j):
    v.y += .0015 * sin(t * 9 + j * .5)
    return v


TORSO = [(-.20, 0, .218, .165), (-.15, 0, .222, .168), (-.08, 0, .222, .166), (0, 0, .214, .158),
         (.07, -.004, .205, .152), (.13, -.008, .2, .152), (.2, -.03, .2, .178), (.26, -.036, .2, .186),
         (.31, -.026, .196, .17), (.37, -.004, .198, .138), (.435, .004, .208, .122), (.49, 0, .214, .104),
         (.53, 0, .186, .094), (.562, 0, .105, .08), (.578, 0, .072, .07)]
loft(body, "Sweater", [(z, 0, y, w, d) for z, y, w, d in TORSO], 64, knit)
loft(body, "Rib", [(-.215, 0, 0, .226, .172), (-.17, 0, 0, .225, .171)], 64)          # hem band
loft(body, "Skin", [(.52, 0, -.004, .07, .066), (.56, 0, -.01, .060, .057), (.618, 0, -.012, .049, .052),
                    (.69, 0, -.011, .055, .06)], 32)
loft(body, "Rib", [(.535, 0, -.006, .078, .076), (.552, 0, -.007, .074, .072), (.566, 0, -.008, .07, .068)], 40)
# pearls sewn round the neckline, three loose rows hanging lower at the front
for row in range(3):
    n = 34 - 4 * row
    for k in range(n):
        t = (k / (n - 1) * 2 - 1) * 2.35
        drop = (.022 + .02 * row) * cos(t / 2.35 * pi / 2) ** 2
        z = .545 - drop
        w, d = .082 + .006 * row, .079 + .006 * row
        oval(body, "Pearl", (w * sin(t), -.006 - (d + .004) * cos(t), z), (.0042, .0042, .0042), 8)

# ---------------------------------------------------------------- head and face
profile = [(-.008, .028, -.048, .028), (.006, .040, -.043, .045), (.028, .055, -.026, .065), (.06, .067, -.012, .082),
           (.095, .074, -.006, .092), (.132, .076, 0, .096), (.168, .075, .004, .098), (.191, .066, .009, .086),
           (.211, .045, .01, .06), (.219, .015, .01, .027)]


def dims(z):
    z = min(max(z, profile[0][0]), profile[-1][0])
    for (a, *lo), (b, *hi) in zip(profile, profile[1:]):
        if z <= b + .00001:
            return [l + (h - l) * (z - a) / (b - a) for l, h in zip(lo, hi)]


def face(v, t, j):
    x, y, z = v

    def bump(xc, zc, w, h):
        return exp(-((abs(x) - xc) / w) ** 2 - ((z - zc) / h) ** 2)

    if cos(t) > 0:
        v.y += cos(t) * (.008 * bump(.031, .119, .019, .012) - .009 * bump(.03, .136, .021, .011)
                         - .024 * bump(0, .086, .013, .015) - .012 * bump(0, .104, .01, .03)
                         - .008 * bump(.04, .091, .025, .018) - .007 * bump(0, .047, .022, .008)
                         + .003 * bump(.03, .03, .02, .02))                        # soft jowls
    return v


def skull(z):
    w, y, d = dims(z)
    return (z, 0, y, w * 1.06, d)


loft(head, "Face", [skull(-.008 + i * .227 / 56) for i in range(57)], 72, face)


def head_pt(x, z, off):
    w, yc, d = dims(z)
    W = w * 1.06
    t = asin(max(-.99, min(.99, x / W)))
    v = face(Vector((W * sin(t), yc - d * cos(t), z)), t, 0)
    n = Vector((sin(t) / W, -cos(t) / d, 0)).normalized()
    return v + n * off


def side_pt(z, t, off):
    w, yc, d = dims(z)
    return Vector(((w * 1.06 + off) * sin(t), yc - (d + off) * cos(t), z))


for s in [-1, 1]:
    oval(head, "Skin", (s * .079, 0, .093), (.014, .02, .029))
    oval(head, "Ring", (s * .084, -.004, .066), (.004, .004, .004), 8)            # small earrings

# glasses: the frames are in the photo; only the temples are modelled, from the frame's outer
# corners (photo pixels) back over the ears
for cx, sgn in ((196, -1), (327, 1)):
    x, z = photo_to_head(cx + sgn * 44, 368)
    p0 = head_pt(x, z, .006)
    cord(head, "Frame", [p0, side_pt(z + .004, sgn * 1.05, .010), side_pt(z, sgn * 1.45, .006),
                         side_pt(z - .02, sgn * 1.75, .004)], [.0019] * 4, 6)
# hair: short, silver-grey, full on top, fringe swept from a parting on her right to her left
oval(head, "HairRoot", (0, .04, .13), (.088, .084, .098))
oval(head, "HairGrey", (.006, .012, .19), (.090, .100, .052))
for s in [-1, 1]:
    oval(head, "HairGrey", (s * .062, .036, .122), (.036, .066, .074))


def hair_colour():
    return rnd.choices(["Hair", "HairGrey", "HairRoot"], [5, 4, 1])[0]


def strand(pts, r):
    path = smooth_path(pts)
    n = len(path)
    cord(head, hair_colour(), path, [r * (1.0 - .7 * (i / (n - 1)) ** 2) for i in range(n)], 6)


for layer in range(2):                                  # sides and back, short, tucked at the nape
    for s in [-1, 1]:
        for k in range(36):
            f = k / 35
            t = s * (1.15 + 1.95 * f) + rnd.uniform(-.04, .04)
            z_end = .095 - .045 * f + rnd.uniform(-.01, .01)
            o = .012 + .007 * layer + rnd.uniform(0, .005)
            start = Vector((s * rnd.uniform(0, .02), -.04 + .1 * f, .228))
            pts = [start] + [side_pt(z, t + rnd.uniform(-.05, .05), o + .006 * (z > .15)) for z in (.205, .17, .135)]
            pts.append(side_pt(z_end, t + s * rnd.uniform(-.04, .08), o + .002))
            strand(pts, .0095 - .002 * layer)
for layer in range(3):                                  # the fringe, lifted and swept across
    for k in range(30):
        f = k / 29
        x_end = -.06 + .14 * f + rnd.uniform(-.006, .006)
        z_end = .19 - .04 * f + rnd.uniform(-.016, .012) + .01 * sin(k * 2.3)
        o = .010 + .006 * layer
        pts = [Vector((-.045 + rnd.uniform(-.008, .008), -.01, .229)), head_pt(-.045 + .07 * f, .218, o + .012),
               head_pt(x_end * .6 - .01, .205, o + .01), head_pt(x_end * .9, .19 - .02 * f, o + .006),
               head_pt(x_end, z_end, o + .002)]
        strand(pts, .0078 - .0013 * layer)

# ---------------------------------------------------------------- arms
for s in [-1, 1]:
    side = "r" if s < 0 else "l"
    arm = node("shoulder_" + side, (s * .200, 0, .455), body)
    elbow = node("elbow_" + side, (s * .052, .008, -.30), arm)
    loft(arm, "Sweater", [(z, s * x, y, w, d) for z, x, y, w, d in [
        (-.35, .052, .008, .052, .053), (-.306, .054, .008, .063, .066), (-.24, .046, .006, .062, .065),
        (-.205, .044, .008, .066, .07), (-.08, .026, 0, .068, .076), (0, .005, 0, .068, .08),
        (.048, -.008, 0, .052, .06), (.067, -.018, 0, .024, .033)]], 24, knit)
    loft(elbow, "Sweater", [(z, 0, 0, w * .92, w * 1.04) for z, w in [
        (-.25, .045), (-.205, .050), (-.14, .052), (-.085, .058), (-.042, .057), (-.015, .061), (.025, .055)]], 24, knit)
    loft(elbow, "Rib", [(-.29, 0, 0, .036, .040), (-.265, 0, 0, .040, .044), (-.24, 0, 0, .043, .047)], 24)
    oval(elbow, "Skin", (0, -.002, -.335), (.026, .040, .058))
    for k in range(4):                                  # fingers, the right hand's first two apart
        y = (k - 1.5) * .017 + (s < 0) * (.004 if k == 1 else (-.004 if k == 0 else 0))
        cord(elbow, "Skin", [(0, y, -.36), (-s * .004, y, -.40), (-s * .014, y - .004, -.428 + .008 * abs(k - 1.5))],
             [.0105, .009, .0065])
    cord(elbow, "Skin", [(0, -.023, -.322), (-s * .016, -.045, -.346), (-s * .027, -.047, -.372)], [.016, .013, .009])
    if s > 0:
        oval(elbow, "Ring", (-s * .001, .009, -.392), (.0112, .0112, .003), 12)

# ---------------------------------------------------------------- trousers and slippers (hip and knee joints, for walking)
LEG = [(-.849, .064, .003, .068, .072), (-.76, .057, .006, .068, .074), (-.54, .046, .01, .072, .08),
       (-.45, .035, -.005, .070, .08), (-.39, .03, -.013, .076, .085), (-.29, .02, 0, .086, .095),
       (-.17, .012, 0, .095, .11), (-.09, 0, 0, .098, .108), (.0, 0, 0, .096, .104)]
KNEE = -.43
for s in [-1, 1]:
    side = "r" if s < 0 else "l"
    hip = node("hip_" + side, (.09 * s, 0, .91), base)
    knee = node("knee_" + side, (0, 0, KNEE), hip)
    loft(hip, "Trousers", [(z, s * x, y, w, d) for z, x, y, w, d in LEG if z >= -.49], 24)
    loft(knee, "Trousers", [(z - KNEE, s * x, y, w, d) for z, x, y, w, d in LEG if z <= -.38], 24)
    x = s * .066
    k = -KNEE
    loft(knee, "Sole", [(-.91 + k, x, -.05, .056, .125), (-.895 + k, x, -.05, .058, .127)])
    loft(knee, "Slipper", [(-.896 + k, x, -.05, .058, .127), (-.875 + k, x, -.052, .058, .124), (-.855 + k, x, -.04, .055, .11),
                           (-.84 + k, x, -.01, .052, .08), (-.825 + k, x, .005, .05, .06)])

# ---------------------------------------------------------------- meshes
for parent, (vs, fs, ms, uvs) in groups.items():
    me = bpy.data.meshes.new(parent.name + "Geometry")
    me.from_pydata(vs, [], fs)
    names = list(dict.fromkeys(ms))
    for name in names:
        me.materials.append(mats[name])
    uv = me.uv_layers.new()
    for poly, m in zip(me.polygons, ms):
        poly.material_index = names.index(m)
        poly.use_smooth = True
        for li in poly.loop_indices:
            i = me.loops[li].vertex_index
            x, y, z = vs[i]
            if m == "Face":
                uv.data[li].uv = ((FU @ [x, z, 1] - CROP[0]) / CROP[2], 1 - (FV @ [x, z, 1] - CROP[1]) / CROP[3])
            else:
                uv.data[li].uv = uvs[i]
    ob = bpy.data.objects.new(me.name, me)
    scene.collection.objects.link(ob)
    ob.parent = parent
    print("mesh", me.name, len(me.vertices), "verts")
for m in mats.values():
    m.use_backface_culling = False
out = os.path.join(ROOT, "godot", "characters", "ewonka", "ewonka.glb")
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_yup=True)
print("Exported", out)
