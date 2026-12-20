"""Build "Pani Halinka", the shop assistant behind the counter of GS nr 22. Run:
    blender -b --factory-startup -P build_halinka.py [-- --render <dir>]

Same construction as build_marysia.py (lofted parts on pivot empties). The two lower legs pivot
under the apron when she walks to the gallery. The arms are exported already crossed on the chest (the
empties carry the pose as their rest rotation), so Godot only adds small motions on top.

Look: a stocky woman in her fifties, short copper-dyed perm, blue eyeshadow, dark lipstick with the
corners turned down, burgundy sweater under a light-blue nylon shop apron with white piping and a
chest pocket with a biro, reading glasses on a chain, gold earrings, a big gold watch, tan tights and
brown slippers. Built facing -Y and turned round at the end, so that in Godot she faces -Z.
"""
import bpy, math, os, random, sys
from math import sin, cos, pi, exp, asin, atan2
from mathutils import Vector

try:
    ROOT = os.path.dirname(os.path.abspath(__file__))
except NameError:
    ROOT = os.getcwd()
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
rnd = random.Random(22)
SCALE = .95                                        # about 1.62 m with the perm


def node(name, loc, parent=None):
    ob = bpy.data.objects.new(name, None)
    scene.collection.objects.link(ob)
    ob.parent = parent
    ob.location = loc
    return ob


base = node("HalinkaModel", (0, 0, 0))
body = node("Torso", (0, 0, .93), base)
head = node("Head", (0, -.012, .598), body)
mats = {}


def mat(name, c, rough=.82, metal=0.0):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*c, 1)
    m.roughness = rough
    m.metallic = metal
    shader = m.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*c, 1)
    shader.inputs["Roughness"].default_value = rough
    shader.inputs["Metallic"].default_value = metal
    mats[name] = m


SKIN = (.56, .37, .29)
for n, c, r in [("Skin", SKIN, .62), ("Lid", (.13, .2, .42), .45), ("Lip", (.30, .045, .07), .35),
                ("Brow", (.06, .03, .02), .9), ("Sclera", (.78, .75, .7), .25), ("Iris", (.09, .07, .04), .15),
                ("Pupil", (.003, .003, .003), .1), ("Nostril", (.12, .05, .04), .9), ("Rouge", (.6, .3, .26), .6),
                ("Sweater", (.17, .025, .04), .95), ("SweaterRib", (.12, .018, .03), .97),
                ("Apron", (.42, .58, .74), .45), ("Piping", (.85, .87, .88), .5), ("Button", (.9, .9, .88), .3),
                ("Pen", (.05, .12, .5), .4), ("PenCap", (.9, .9, .9), .4),
                ("Tights", (.42, .28, .2), .55), ("Slipper", (.2, .1, .05), .9), ("SlipperFur", (.55, .45, .35), 1.0),
                ("Hair", (.22, .055, .025), .7), ("HairHi", (.33, .095, .04), .62), ("HairBase", (.13, .03, .015), 1.0),
                ("Nails", (.45, .03, .05), .3)]:
    mat(n, c, r)
mat("Gold", (.8, .55, .2), .3, 1.0)
mat("Frame", (.12, .07, .04), .4)
mat("Lens", (.6, .65, .7), .05)

groups = {}


def surface(parent, material, verts, faces, uv=None):
    vs, fs, ms, uvs = groups.setdefault(parent, ([], [], [], []))
    n = len(vs)
    vs.extend(verts)
    fs.extend([tuple(i + n for i in f) for f in faces])
    ms.extend([material] * len(faces))
    uvs.extend(uv if uv else [(v[0], v[2]) for v in verts])


def loft(parent, material, profile, n=24, warp=None, caps=True):
    vs = []; fs = []; uv = []
    for j, (z, x, y, w, d) in enumerate(profile):
        for i in range(n + 1):
            t = (2 * i / n - 1) * pi
            v = Vector((x + w * sin(t), y - d * cos(t), z))
            if warp:
                v = warp(v, t, j)
            vs.append(v)
            uv.append((t * .19, v.z))
            a = j * (n + 1) + i
            if i and j:
                fs.append((a - n - 2, a - n - 1, a, a - 1))
    if caps:
        fs.extend([tuple(range(n - 1, -1, -1)), tuple(range(len(vs) - n - 1, len(vs) - 1))])
    surface(parent, material, vs, fs, uv)


def oval(p, m, c, r, n=16):
    loft(p, m, [(c[2] + r[2] * sin(a), c[0], c[1], r[0] * cos(a), r[1] * cos(a))
                for a in [(i / 10 - .5) * 3.10 for i in range(11)]], n)


def cord(p, m, pts, radii, n=8, caps=True):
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
    if caps:
        fs.extend([tuple(reversed(range(n))), tuple(range(len(vs) - n, len(vs)))])
    surface(p, m, vs, fs)


# ---------------------------------------------------------------- body: sweater, apron, skirt
def knit(v, t, j):
    v.y += .0012 * sin(t * 9 + j * .9)
    return v


# (z, y-centre, half width, half depth); front is -Y. Stocky: full bust, round belly.
TORSO = [(-.16, .01, .218, .168), (-.10, .006, .214, .166), (-.02, -.002, .207, .163), (.06, -.008, .199, .158),
         (.14, -.014, .197, .161), (.21, -.024, .202, .176), (.27, -.026, .204, .18), (.32, -.016, .202, .163),
         (.38, -.004, .204, .138), (.43, .003, .207, .12), (.468, .006, .2, .105), (.502, .006, .17, .094),
         (.532, .005, .1, .078), (.548, .005, .072, .066)]
SKIRT = [(-.16, .01, .222, .172), (-.26, .012, .226, .176), (-.36, .014, .232, .18), (-.45, .016, .238, .186),
         (-.48, .016, .238, .186)]


def prof_at(z):
    rows = SKIRT[::-1] + TORSO[1:]
    z = min(max(z, rows[0][0]), rows[-1][0])
    for (a, *lo), (b, *hi) in zip(rows, rows[1:]):
        if z <= b + 1e-6:
            return [l + (h - l) * (z - a) / (b - a) for l, h in zip(lo, hi)]


def front(x, z, off):
    """Point on the front of the body at height z, x across, `off` out from the surface."""
    y, w, d = prof_at(z)
    t = asin(max(-.99, min(.99, x / (w + off))))
    return Vector(((w + off) * sin(t), y - (d + off) * cos(t), z))


loft(body, "Sweater", [(z, 0, y, w, d) for z, y, w, d in TORSO], 64, knit)
# the wrap apron: from the hem up to the chest, a few mm over the sweater
AP = .007
loft(body, "Apron", [(z, 0, y, w + AP, d + AP) for z, y, w, d in SKIRT[::-1] + TORSO[1:9]], 64, caps=False)
loft(body, "Piping", [(z, 0, y, w + AP + .002, d + AP + .002) for z, y, w, d in
                      [(-.485, .016, .238, .186), (-.47, .016, .238, .186)]], 64)               # hem piping
top = TORSO[8]
loft(body, "Piping", [(top[0] - .006, 0, top[1], top[2] + AP + .002, top[3] + AP + .002),
                      (top[0] + .004, 0, top[1], top[2] + AP + .001, top[3] + AP + .001)], 64, caps=False)
# wide shoulder straps of the apron, over the sweater, front to back
for s in (-1, 1):
    zs = [.37, .41, .44, .47, .49, .505, .515]
    half = []
    for z in zs:
        y, w, d = prof_at(z)
        q = max(0.0, 1 - (.12 / (w + AP)) ** 2) ** .5
        half.append((z, y, (d + AP + .002) * q))
    pts = [Vector((s * .12, y - o, z)) for z, y, o in half] + [Vector((s * .12, y + o, z)) for z, y, o in half[::-1]]
    for dx in (-.014, 0, .014):
        cord(body, "Apron", [p + Vector((s * dx, 0, 0)) for p in pts], [.0085] * len(pts), 6)
# buttons down the front, chest pocket with a biro, two hip pockets
for k in range(6):
    z = .36 - k * .14
    c = front(0, z, AP + .002)
    cord(body, "Button", [c + Vector((0, .002, 0)), c - Vector((0, .004, 0))], [.008, .008], 10)


def patch(m, x0, x1, z0, z1, off, cols=6, rows=4):
    vs = []; fs = []
    for j in range(rows + 1):
        for i in range(cols + 1):
            vs.append(front(x0 + (x1 - x0) * i / cols, z0 + (z1 - z0) * j / rows, off))
            if i and j:
                a = j * (cols + 1) + i
                fs.append((a - cols - 2, a - cols - 1, a, a - 1))
    surface(body, m, vs, fs)
    cord(body, "Piping", [front(x0 + (x1 - x0) * i / cols, z1, off + .001) for i in range(cols + 1)], [.0025] * (cols + 1), 4)


patch("Apron", -.15, -.05, .2, .3, AP + .004)                                   # chest pocket, her left
p = front(-.12, .29, AP + .006)
cord(body, "Pen", [p - Vector((0, 0, .07)), p + Vector((0, 0, .03))], [.004, .004], 8)
cord(body, "PenCap", [p + Vector((0, 0, .01)), p + Vector((0, 0, .045))], [.0045, .0045], 8)
cord(body, "PenCap", [p + Vector((0, -.006, .04)), p + Vector((0, -.006, .0))], [.0015, .0015], 4)
for s in (-1, 1):
    patch("Apron", s * .07 if s > 0 else -.19, .19 if s > 0 else -.07, -.32, -.18, AP + .003)
# neck and the sweater's round collar
loft(body, "Skin", [(.50, 0, -.004, .06, .057), (.55, 0, -.008, .055, .053), (.61, 0, -.012, .048, .05),
                    (.675, 0, -.012, .052, .054)], 32)
loft(body, "SweaterRib", [(.53, 0, .006, .085, .074), (.552, 0, .006, .078, .069), (.566, 0, .007, .07, .063)], 40)
# reading glasses on a chain round the neck
GL = front(0, .27, AP + .012)
for s in (-1, 1):
    chain = [Vector((s * .062, .02, .555)), Vector((s * .074, -.03, .52)), Vector((s * .07, -.11, .44)),
             Vector((s * .058, GL.y + .006, .33)), Vector((s * .046, GL.y - .002, .295))]
    cord(body, "Gold", chain, [.0012] * len(chain), 4)
    c = Vector((s * .026, GL.y - .004, .27))
    ring = [c + Vector((.02 * cos(a), 0, .015 * sin(a))) for a in [2 * pi * k / 16 for k in range(17)]]
    cord(body, "Frame", ring, [.0022] * 17, 5, caps=False)
    oval(body, "Lens", c, (.019, .001, .014), 12)
cord(body, "Frame", [Vector((-.008, GL.y - .004, .278)), Vector((0, GL.y - .006, .282)), Vector((.008, GL.y - .004, .278))],
     [.002] * 3, 5)

# ---------------------------------------------------------------- head and face
SW, SD, SZ = .97, .96, .96
JACEK = [(-.008, .029, -.05, .029), (.006, .041, -.044, .047), (.028, .057, -.026, .067), (.06, .069, -.012, .084),
         (.095, .076, -.006, .094), (.132, .078, 0, .098), (.168, .077, .004, .1), (.191, .067, .009, .088),
         (.211, .046, .01, .061), (.219, .015, .01, .027)]
profile = [(z * SZ, w * SW, y * SD, d * SD) for z, w, y, d in JACEK]
TOP = profile[-1][0]
EYE_Z, NOSE_Z, MOUTH_Z = .121, .083, .049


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
        v.y += cos(t) * (.0068 * bump(.03, EYE_Z, .015, .009)                     # eye sockets
                         - .0045 * bump(.03, EYE_Z + .02, .022, .007)              # brow ridge
                         - .008 * bump(0, NOSE_Z + .025, .007, .024)               # bridge
                         - .016 * bump(0, NOSE_Z + .002, .009, .011)               # broad tip
                         - .006 * bump(.012, NOSE_Z - .002, .006, .006)            # nostril wings
                         - .0035 * bump(.031, EYE_Z - .017, .013, .005)            # bags under the eyes
                         - .006 * bump(.043, .082, .022, .02)                      # cheeks
                         + .0024 * bump(.024, .066, .004, .016)                    # nose-to-mouth folds
                         - .005 * bump(0, MOUTH_Z, .02, .011)                      # mouth
                         + .0016 * bump(0, MOUTH_Z - .015, .016, .004)             # groove under the lip
                         - .007 * bump(0, .01, .017, .013)                         # chin
                         - .004 * bump(.05, .018, .02, .02))                       # jowls
    return v


def jaw(z):
    return 1.02 + .03 * exp(-((z - .02) / .03) ** 2)            # broad, slightly heavy jaw


def skull(z):
    w, y, d = dims(z)
    return (z, 0, y, w * 1.065 * jaw(z), d)


loft(head, "Skin", [skull(profile[0][0] + i * (TOP - profile[0][0]) / 56) for i in range(57)], 72, face)
for s in [-1, 1]:
    oval(head, "Skin", (s * .08, .004, .086), (.013, .019, .028))
    oval(head, "Gold", (s * .083, -.002, .052), (.006, .006, .006), 10)        # earrings


def head_pt(x, z, off):
    w, yc, d = dims(z)
    W = w * 1.065 * jaw(z)
    t = asin(max(-.99, min(.99, x / W)))
    v = face(Vector((W * sin(t), yc - d * cos(t), z)), t, 0)
    n = Vector((sin(t) / W, -cos(t) / d, 0)).normalized()
    return v + n * off


def shell(p, m, c, r, lat0, lat1, lon0, lon1, nlat=6, nlon=12):
    vs = []; fs = []
    for i in range(nlat + 1):
        la = lat0 + (lat1 - lat0) * i / nlat
        for k in range(nlon + 1):
            lo = lon0 + (lon1 - lon0) * k / nlon
            vs.append(Vector((c.x + r[0] * cos(la) * sin(lo), c.y - r[1] * cos(la) * cos(lo), c.z + r[2] * sin(la))))
            if i and k:
                a = i * (nlon + 1) + k
                fs.append((a - 1, a, a - nlon - 1, a - nlon - 2))
    surface(p, m, vs, fs)


def add_face():
    for s in (-1, 1):
        x = s * .031
        e = head_pt(x, EYE_Z, 0)
        c = Vector((x, e.y + .0064, EYE_Z))
        R = .0116
        oval(head, "Sclera", c, (R, R, R), 16)
        f = Vector((s * .04, -1, -.03)).normalized()        # looking ahead, a touch down: unimpressed
        ic = c + f * (R - .0009)
        oval(head, "Iris", ic, (.005, .0014, .005), 14)
        oval(head, "Pupil", ic + f * .0009, (.0022, .0008, .0022), 10)
        # heavy upper lid (half-closed, bored) with blue eyeshadow up to the brow
        shell(head, "Lid", c, (R + .0012, R + .0012, R + .0012), .22, 1.45, -1.5, 1.5)
        shell(head, "Lid", c, (R + .001, R + .001, R + .001), -1.45, -.6, -1.4, 1.4)
        lash = [c + Vector((R * 1.1 * sin(lo) * cos(.22), -R * 1.1 * cos(lo) * cos(.22), R * 1.1 * sin(.22) + .0003))
                for lo in [(-1.35 + 2.7 * k / 10) for k in range(11)]]
        cord(head, "Brow", lash, [.0011 + .0006 * sin(pi * k / 10) for k in range(11)], 6)
        # thin pencilled brows, the inner ends pulled down into a frown
        brow = []; rad = []
        for k in range(9):
            u = k / 8
            bx = s * (.01 + .044 * u)
            bz = EYE_Z + .0135 + .011 * sin(pi * min(1, u * 1.1)) * .8 + .004 * u
            brow.append(head_pt(bx, bz, .0012))
            rad.append(.0016 - .0007 * u)
        cord(head, "Brow", brow, rad, 6)
        n = head_pt(s * .0068, NOSE_Z - .007, -.0012)
        oval(head, "Nostril", n, (.0036, .0025, .0017), 10)
        oval(head, "Rouge", head_pt(s * .046, .078, -.0006), (.012, .004, .01), 10)
    # thin dark lips, the corners turned down
    upper = []; lower = []; ru = []; rl = []
    for k in range(13):
        u = (k / 12) * 2 - 1
        x = .023 * u
        sag = -.0045 * u * u
        upper.append(head_pt(x, MOUTH_Z + .003 + sag - .0007 * (1 - abs(u)) ** 8, .0013))
        lower.append(head_pt(x, MOUTH_Z - .0032 + sag * .7, .0014))
        ru.append(.0011 + .0019 * (1 - u * u))
        rl.append(.0011 + .0026 * (1 - u * u))
    cord(head, "Lip", upper, ru, 8)
    cord(head, "Lip", lower, rl, 8)


add_face()

# ---------------------------------------------------------------- hair: a short tight perm
HAIR_BLOBS = [((0, .02, .16), (.09, .102, .07)),              # crown, with volume on top
              ((0, .058, .1), (.094, .082, .092)),             # back of the head, down to the nape
              ((-.072, .016, .122), (.034, .07, .058)),        # sides, over the ears, earlobes left free
              ((.072, .016, .122), (.034, .07, .058))]
for c, r in HAIR_BLOBS:
    oval(head, "HairBase", c, r, 20)


def hairline(x):
    return .182 - 7.0 * x * x


def on_face(p):
    return p.y < .0 and abs(p.x) < .085 and p.z < hairline(p.x) + .008


def inside_hair(p, skip):
    for k, ((cx, cy, cz), (rx, ry, rz)) in enumerate(HAIR_BLOBS):
        if k != skip and ((p.x - cx) / rx) ** 2 + ((p.y - cy) / ry) ** 2 + ((p.z - cz) / rz) ** 2 < .9:
            return True
    return False


def helix(axis, r, pitch, tube, sides=4):
    axis = [Vector(q) for q in axis]
    dense = []
    for a, b in zip(axis, axis[1:]):
        steps = max(2, int((b - a).length / (pitch / 8)))
        dense += [a.lerp(b, k / steps) for k in range(steps)]
    dense.append(axis[-1])
    pts = []; length = 0.0; phase = rnd.uniform(0, 2 * pi)
    u = Vector((1, 0, 0))
    for j, p in enumerate(dense):
        if j:
            length += (p - dense[j - 1]).length
        t = (dense[min(j + 1, len(dense) - 1)] - dense[max(j - 1, 0)]).normalized()
        if abs(t.dot(u)) > .95:
            u = Vector((0, 1, 0))
        b = t.cross(u).normalized(); u = b.cross(t)
        a = phase + 2 * pi * length / pitch
        pts.append(p + r * (u * cos(a) + b * sin(a)))
    n = len(pts)
    cord(head, rnd.choice(["Hair", "Hair", "HairHi"]), pts, [tube * (1 - .4 * (k / (n - 1)) ** 2) for k in range(n)],
         sides, caps=False)


placed = 0
while placed < 600:
    i = rnd.choices(range(len(HAIR_BLOBS)), [5, 4, 1.6, 1.6])[0]
    (cx, cy, cz), (rx, ry, rz) = HAIR_BLOBS[i]
    a = rnd.uniform(0, 2 * pi); b = asin(rnd.uniform(-1, 1))
    nrm = Vector((cos(b) * sin(a), -cos(b) * cos(a), sin(b)))
    p = Vector((cx + rx * nrm.x, cy + ry * nrm.y, cz + rz * nrm.z))
    n = Vector((nrm.x / rx, nrm.y / ry, nrm.z / rz)).normalized()
    if inside_hair(p, i) or on_face(p) or n.z < -.55 or p.z < .035:
        continue
    tang = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1)))
    tang = (tang - n * tang.dot(n)).normalized()
    L = rnd.uniform(.014, .024)
    q = p + n * .002
    helix([q, q + tang * L * .5 + n * .003, q + tang * L], rnd.uniform(.0045, .006), rnd.uniform(.008, .01), .0028)
    placed += 1
# a fringe of curls along the hairline
for k in range(34):
    x0 = rnd.uniform(-.075, .075)
    a = head_pt(x0, hairline(x0) + rnd.uniform(.0, .008), .008)
    b = a + Vector((rnd.uniform(-.015, .015), rnd.uniform(-.006, .0), rnd.uniform(-.014, -.006)))
    helix([a, a.lerp(b, .5) + Vector((0, -.004, 0)), b], rnd.uniform(.005, .007), rnd.uniform(.009, .011), .0029)

# ---------------------------------------------------------------- arms in sweater sleeves
for s in [-1, 1]:
    side = "r" if s < 0 else "l"
    arm = node("shoulder_" + side, (s * .192, 0, .446), body)
    elbow = node("elbow_" + side, (s * .047, .008, -.29), arm)
    loft(arm, "Sweater", [(z, s * x, y, w * .9, d * .9) for z, x, y, w, d in [
        (-.33, .047, .008, .056, .058), (-.29, .048, .008, .068, .07), (-.25, .046, .005, .069, .07),
        (-.2, .042, .006, .068, .07), (-.08, .026, 0, .072, .078), (0, .006, 0, .07, .082),
        (.045, -.008, 0, .055, .062), (.064, -.018, 0, .026, .034)]], 24, knit)
    loft(elbow, "Sweater", [(z, 0, 0, w * .9, w) for z, w in [
        (-.225, .048), (-.19, .053), (-.15, .057), (-.11, .057), (-.06, .061), (-.02, .06), (.02, .058)]], 24, knit)
    loft(elbow, "SweaterRib", [(-.27, 0, 0, .036, .039), (-.25, 0, 0, .039, .042), (-.222, 0, 0, .043, .046)], 24)
    loft(elbow, "Skin", [(-.3, 0, 0, .027, .032), (-.265, 0, 0, .031, .035)], 16)
    oval(elbow, "Skin", (0, -.002, -.322), (.026, .04, .056))
    for k in range(4):
        y = (k - 1.5) * .0172
        tip = (-s * .014, y - .004, -.41 + .008 * abs(k - 1.5))
        cord(elbow, "Skin", [(0, y, -.344), (-s * .003, y, -.382), tip], [.0105, .009, .0065])
        cord(elbow, "Nails", [tip, (tip[0] - s * .002, tip[1], tip[2] - .0045)], [.0058, .0045], 6)
    cord(elbow, "Skin", [(0, -.024, -.309), (-s * .016, -.044, -.332), (-s * .027, -.047, -.356)], [.016, .013, .009])
    if side == "l":                                     # big gold watch on the left wrist
        cord(elbow, "Gold", [(0, 0, -.275), (0, 0, -.29)], [.034, .034], 16)
        cord(elbow, "Gold", [(.028, 0, -.282), (.036, 0, -.282)], [.014, .014], 14)

# ---------------------------------------------------------------- legs in tights, slippers
for s in [-1, 1]:
    leg = node("knee_r" if s < 0 else "knee_l", (s * .085, 0, .45), base)
    loft(leg, "Tights", [(z - .45, 0, y, w, d) for z, y, w, d in [
        (.47, 0, .082, .09), (.42, .004, .07, .078), (.36, .01, .062, .07), (.3, .016, .066, .074),
        (.22, .018, .058, .064), (.14, .01, .044, .05), (.09, .005, .035, .042), (.06, 0, .036, .046)]], 24)
    loft(leg, "Slipper", [(z - .45, 0, y, w, d) for z, y, w, d in [
        (0, -.04, .048, .118), (.018, -.04, .052, .124), (.04, -.045, .05, .118),
        (.058, -.06, .04, .085), (.064, -.075, .028, .045)]])
    loft(leg, "SlipperFur", [(.04 - .45, 0, -.098, .045, .028), (.068 - .45, 0, -.098, .04, .026)], 16)

# ---------------------------------------------------------------- meshes, turned round to face Godot -Z
for ob in list(scene.objects):
    if ob.type == "EMPTY" and ob is not base:
        ob.location = (-ob.location.x, -ob.location.y, ob.location.z)
base.scale = (SCALE, SCALE, SCALE)
# Arms crossed on the chest (frame after the turn: she faces +Y, her right arm is at +X).
# The right forearm lies on top of the left one.
POSE = {"shoulder_r": (.66, -.1, 0), "elbow_r": (1.12, 0, 1.52),
        "shoulder_l": (.62, .1, 0), "elbow_l": (1.0, 0, -1.52)}
for name, rot in POSE.items():
    bpy.data.objects[name].rotation_euler = rot
total = 0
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
            uv.data[li].uv = uvs[i]
    ob = bpy.data.objects.new(me.name, me)
    scene.collection.objects.link(ob)
    ob.parent = parent
    total += len(me.vertices)
    print("mesh", me.name, len(me.vertices), "verts")
print("total verts", total)
for m in mats.values():
    m.use_backface_culling = False
out = os.path.join(ROOT, "godot", "characters", "halinka", "halinka.glb")
os.makedirs(os.path.dirname(out), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_yup=True)
print("Exported", out)

# ---------------------------------------------------------------- optional check renders
if "--render" in ARGS:
    rdir = ARGS[ARGS.index("--render") + 1]
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = 700, 900
    world = bpy.data.worlds.new("W"); scene.world = world
    world.color = (.35, .35, .38)
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3.0; sun.rotation_euler = (math.radians(50), 0, math.radians(-30))
    scene.collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scene.collection.objects.link(cam)
    scene.camera = cam
    hz = (.93 + .598 + .1) * SCALE
    for name, (dist, ang, zc, lens) in {"front_face": (.9, 0, hz, 85), "quarter_face": (.9, 35, hz, 85),
                                         "side_face": (.9, 90, hz, 85), "full_front": (4.2, 0, .85, 50),
                                         "full_quarter": (4.2, 40, .85, 50), "full_side": (4.2, 90, .85, 50)}.items():
        a = math.radians(ang)
        cam.location = (dist * sin(a), dist * cos(a), zc)
        cam.rotation_euler = (math.radians(90), 0, math.radians(180) - a)
        cam.data.lens = lens
        scene.render.filepath = os.path.join(rdir, "halinka_" + name + ".png")
        bpy.ops.render.render(write_still=True)
