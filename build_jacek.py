"""Build the walking NPC "Jacek Helikopter". Run: Blender -b --factory-startup -P build_jacek.py

Same construction as build_krzychu.py (lofted body parts on pivot empties, face from a projected
portrait). The pivots hip_l/hip_r, knee_l/knee_r, shoulder_l/shoulder_r and elbow_l/elbow_r are
the joints godot/npc.gd swings while he walks. The model is built facing -Y like Krzychu and
turned round at the end, so that in Godot he faces -Z (the walker's forward direction).
The face texture godot/characters/jacek/portrait.png is cropped from frame 193 of the source
video (x 40-200, y 240-420, scaled 2x); the planar UV map is a least-squares fit of the eyes,
nose, mouth, mouth corners and chin in that frame to the relief in face().
"""
import bpy, math, os, random
from math import sin, cos, pi, exp, asin
from mathutils import Vector

try:
    ROOT = os.path.dirname(os.path.abspath(__file__))
except NameError:
    ROOT = os.getcwd()
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
rnd = random.Random(23)


def node(name, loc, parent=None):
    ob = bpy.data.objects.new(name, None)
    scene.collection.objects.link(ob)
    ob.parent = parent
    ob.location = loc
    return ob


base = node("JacekModel", (0, 0, 0))
body = node("Torso", (0, 0, .94), base)
head = node("Head", (0, -.021, .605), body)
mats = {}


def mat(name, c, rough=.82):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*c, 1)
    m.roughness = rough
    shader = m.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*c, 1)
    shader.inputs["Roughness"].default_value = rough
    mats[name] = m


for n, c in dict(Skin=(.30, .115, .08), Face=(.30, .115, .08), Sweater=(.016, .015, .015), Rib=(.012, .011, .011),
                 Green=(.03, .11, .055), Trousers=(.10, .062, .034), Seam=(.05, .035, .02), Leather=(.07, .032, .012),
                 Sole=(.03, .02, .012), Laces=(.035, .022, .014), Hair=(.022, .014, .009),
                 HairBrown=(.05, .031, .018)).items():
    mat(n, c)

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
            uv.append((t * (.072 if parent not in (body, head) else .19), v.z))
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


# ---------------------------------------------------------------- sweater body, neck, collars
def knit(v, t, j):
    v.y += .002 * sin(t * 9 + j * .5)
    v.z += .004 * cos(t * 4 + j * .4)
    return v


TORSO = [(-.115, 0, .205, .152), (-.097, 0, .204, .152), (-.05, 0, .2, .148), (.022, 0, .196, .142),
         (.069, -.006, .184, .132), (.092, -.005, .178, .13), (.127, -.008, .18, .132), (.21, -.006, .18, .134),
         (.285, 0, .188, .134), (.36, 0, .203, .136), (.435, .004, .216, .125), (.492, 0, .228, .106),
         (.53, 0, .196, .097), (.567, 0, .108, .083), (.582, 0, .07, .07)]
loft(body, "Sweater", [(z, 0, y, w, d) for z, y, w, d in TORSO], 64, knit)
loft(body, "Rib", [(-.118, 0, 0, .210, .157), (-.07, 0, 0, .207, .154)], 64)                 # hem band
loft(body, "Skin", [(.525, 0, -.004, .074, .07), (.565, 0, -.01, .064, .06), (.618, 0, -.012, .052, .054),
                    (.69, 0, -.011, .058, .062)], 32)
loft(body, "Green", [(.548, 0, -.008, .070, .068), (.588, 0, -.010, .064, .062)], 40)          # shirt collar
loft(body, "Rib", [(.535, 0, -.006, .082, .080), (.556, 0, -.007, .078, .076), (.574, 0, -.008, .073, .071)], 40)

# ---------------------------------------------------------------- head and face
profile = [(-.008, .029, -.05, .029), (.006, .041, -.044, .047), (.028, .057, -.026, .067), (.06, .069, -.012, .084),
           (.095, .076, -.006, .094), (.132, .078, 0, .098), (.168, .077, .004, .1), (.191, .067, .009, .088),
           (.211, .046, .01, .061), (.219, .015, .01, .027)]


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
        v.y += cos(t) * (.009 * bump(.031, .119, .019, .012) - .01 * bump(.03, .136, .021, .011)
                         - .025 * bump(0, .086, .013, .015) - .013 * bump(0, .104, .01, .03)
                         - .009 * bump(.04, .091, .025, .018) - .006 * bump(0, .047, .03, .012)
                         - .006 * bump(.045, .060, .02, .02))                      # smiling cheeks
    return v


def skull(z):
    w, y, d = dims(z)
    return (z, 0, y, w * 1.065, d)


loft(head, "Face", [skull(-.008 + i * .227 / 56) for i in range(57)], 72, face)


def head_pt(x, z, off):
    """Point on the head (with the face relief) in front of (x, z), pushed out by off."""
    w, yc, d = dims(z)
    W = w * 1.065
    t = asin(max(-.99, min(.99, x / W)))
    v = face(Vector((W * sin(t), yc - d * cos(t), z)), t, 0)
    n = Vector((sin(t) / W, -cos(t) / d, 0)).normalized()
    return v + n * off


def side_pt(z, t, off):
    w, yc, d = dims(z)
    return Vector(((w * 1.065 + off) * sin(t), yc - (d + off) * cos(t), z))


for s in [-1, 1]:
    oval(head, "Skin", (s * .081, 0, .091), (.015, .021, .03))
# the moustache comes from the photo; modelled as a relief it looked like a rubber add-on
# hair: dark brown, thick and untidy, falling over the forehead to the brows and over the ears
oval(head, "Hair", (0, .05, .124), (.090, .081, .104))
oval(head, "Hair", (0, .006, .184), (.086, .104, .054))
for s in [-1, 1]:
    oval(head, "Hair", (s * .064, .040, .112), (.040, .070, .086))


def hair_colour():
    return rnd.choices(["Hair", "HairBrown"], [5, 5])[0]


def strand(pts, r):
    pts = [Vector(p) for p in pts]
    smooth = []
    for i in range(len(pts) - 1):                    # Catmull-Rom, three points per span
        p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
        for k in range(3):
            t = k / 3
            smooth.append(.5 * (2 * p1 + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                                + (-p0 + 3 * p1 - 3 * p2 + p3) * t * t * t))
    smooth.append(pts[-1])
    n = len(smooth)
    cord(head, hair_colour(), smooth, [r * (1.0 - .75 * (i / (n - 1)) ** 2) for i in range(n)], 6)


for layer in range(2):
    for s in [-1, 1]:
        for k in range(40):
            f = k / 39
            t = s * (1.0 + 2.0 * f) + rnd.uniform(-.04, .04)
            z_end = .088 - .058 * f + rnd.uniform(-.014, .014)
            o = .010 + .006 * layer + rnd.uniform(0, .005)
            start = Vector((s * rnd.uniform(.0, .02), -.05 + .11 * f, .224))
            pts = [start] + [side_pt(z, t + rnd.uniform(-.05, .05), o + .004 * (z < .12)) for z in (.205, .172, .14, .11)]
            pts.append(side_pt(z_end, t + s * rnd.uniform(-.04, .12), o + .009))
            strand(pts, .0085 - .002 * layer)
for k in range(30):                                    # back of the head down to the nape
    t = pi + rnd.uniform(-.6, .6)
    pts = [Vector((rnd.uniform(-.02, .02), .05, .226))] + \
          [side_pt(z, t + rnd.uniform(-.04, .04), .013) for z in (.2, .16, .11, .07)] + \
          [side_pt(.025 + rnd.uniform(-.012, .012), t, .02)]
    strand(pts, .0085)
for layer in range(2):                                 # fringe, swept to his right, untidy ends
    for k in range(34):
        f = k / 33
        x_end = -.072 + .14 * f + rnd.uniform(-.005, .005)
        z_end = .146 + .022 * f + rnd.uniform(-.012, .012) + .004 * layer
        o = .006 + .004 * layer
        pts = [Vector((.03 - .035 * f, .0, .229)), head_pt(x_end * .35 + .012, .208, o + .007),
               head_pt(x_end * .7 + .006, .188, o + .006), head_pt(x_end * .92, .170, o + .004),
               head_pt(x_end - .006, z_end, o + .001)]
        strand(pts, .0072 - .0015 * layer)
# ---------------------------------------------------------------- arms
for s in [-1, 1]:
    side = "r" if s < 0 else "l"
    arm = node("shoulder_" + side, (s * .205, 0, .461), body)
    elbow = node("elbow_" + side, (s * .054, .008, -.304), arm)
    loft(arm, "Sweater", [(z, s * x, y, w * .93, d * .93) for z, x, y, w, d in [
        (-.35, .052, .008, .053, .054), (-.306, .054, .008, .066, .069), (-.271, .052, .005, .066, .067),
        (-.24, .046, .006, .063, .066), (-.205, .044, .008, .067, .071), (-.08, .026, 0, .07, .078),
        (0, .005, 0, .07, .083), (.048, -.008, 0, .054, .062), (.067, -.018, 0, .024, .033)]], 24, knit)
    loft(elbow, "Sweater", [(z, 0, 0, w * .92, w * 1.05) for z, w in [
        (-.24, .046), (-.205, .052), (-.18, .056), (-.14, .054), (-.085, .062), (-.042, .059), (-.015, .064),
        (.025, .056)]], 24, knit)
    loft(elbow, "Rib", [(-.296, 0, 0, .040, .043), (-.27, 0, 0, .043, .047), (-.235, 0, 0, .045, .050)], 24)
    oval(elbow, "Skin", (0, -.002, -.34), (.029, .044, .065))
    for k in range(4):
        y = (k - 1.5) * .019
        cord(elbow, "Skin", [(0, y, -.365), (-s * .003, y, -.409), (-s * .017, y - .005, -.438 + .009 * abs(k - 1))],
             [.012, .010, .007])
    cord(elbow, "Skin", [(0, -.025, -.327), (-s * .018, -.049, -.353), (-s * .03, -.051, -.38)], [.018, .015, .01])

# ---------------------------------------------------------------- trousers and shoes (hip and knee joints)
LEG = [(-.849, .064, .003, .077, .083), (-.812, .061, .003, .080, .085), (-.76, .057, .006, .080, .086),
       (-.64, .049, .012, .076, .085), (-.54, .046, .01, .078, .089), (-.482, .037, -.01, .077, .082),
       (-.452, .035, -.005, .073, .085), (-.417, .031, -.009, .079, .092), (-.39, .03, -.013, .078, .088),
       (-.29, .02, 0, .084, .093), (-.17, .012, 0, .087, .108), (-.09, 0, 0, .086, .102), (.04, 0, 0, .084, .1)]
KNEE = -.43


def creases(v, t, j):
    a = .0025 * sin(5 * t + 22 * v.z)              # by height, so thigh and shin lofts match
    v.x += a * sin(t); v.y -= a * cos(t)
    return v


for s in [-1, 1]:
    side = "r" if s < 0 else "l"
    hip = node("hip_" + side, (.084 * s, 0, .91), base)
    knee = node("knee_" + side, (0, 0, KNEE), hip)
    loft(hip, "Trousers", [(z, s * x, y, w, d) for z, x, y, w, d in LEG if z >= -.49], 24, creases)
    loft(knee, "Trousers", [(z - KNEE, s * x, y, w, d) for z, x, y, w, d in LEG if z <= -.38], 24, creases)
    cord(hip, "Seam", [(s * (x + w + .001), y, z) for z, x, y, w, d in LEG if z >= -.47], [.0012] * 9, 5)
    x = s * .066
    k = -KNEE
    loft(knee, "Sole", [(-.91 + k, x, -.055, .066, .148), (-.881 + k, x, -.055, .069, .15)])
    loft(knee, "Leather", [(-.882 + k, x, -.055, .068, .15), (-.855 + k, x, -.058, .067, .145),
                           (-.833 + k, x, -.049, .064, .136), (-.816 + k, x, -.008, .061, .094), (-.757 + k, x, 0, .055, .066)])
    for j in range(4):
        y = -.14 + j * .014; z = -.824 + j * .006 + k
        cord(knee, "Laces", [(x - .029, y, z), (x, y, z + .006), (x + .029, y, z)], [.0024] * 3)

# ---------------------------------------------------------------- meshes, turned round to face Godot -Z
for ob in list(scene.objects):
    if ob.type == "EMPTY" and ob is not base:
        ob.location = (-ob.location.x, -ob.location.y, ob.location.z)
for parent, (vs, fs, ms, uvs) in groups.items():
    me = bpy.data.meshes.new(parent.name + "Geometry")
    me.from_pydata([(-v[0], -v[1], v[2]) for v in vs], [], fs)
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
                uv.data[li].uv = ((1566.3 * x - 87.4 * z + 170.6) / 320, 1 - (313.2 - 1418.7 * z - 67.5 * x) / 360)
            else:
                uv.data[li].uv = uvs[i]
    ob = bpy.data.objects.new(me.name, me)
    scene.collection.objects.link(ob)
    ob.parent = parent
    print("mesh", me.name, len(me.vertices), "verts")
for m in mats.values():
    m.use_backface_culling = False
out = os.path.join(ROOT, "godot", "characters", "jacek", "jacek.glb")
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_yup=True)
print("Exported", out)
