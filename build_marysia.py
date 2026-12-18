"""Build the walking NPC Marianna (node and files "Marysia"). Run:
    blender -b --factory-startup -P build_marysia.py [-- --render <dir>]

Same construction as build_jacek.py: lofted body parts on pivot empties (hip_l/r, knee_l/r,
shoulder_l/r, elbow_l/r, Head) that godot/characters/marysia/marysia.gd swings while she walks.
Built facing -Y and turned round at the end, so that in Godot she faces -Z.

Reference: the user's photos 010622_0028/0029 (NEF). Black hoodie with grey drawstrings and metal
aglets, long dark spiral curls parted near the middle, falling past the shoulders, light-brown skin.
Legs and shoes are not in the photos: blue jeans and white sneakers are a guess.
The face is modelled, not taken from the photo (the user asked for a standard face on 2026-12-17):
relief in face(), eyeballs with brown irises, lids and lashes, brows, nostrils and lips in add_face().
"Majonez" is a jar in her right hand, hidden by marysia.gd until she has been to the shop.
"""
import bpy, math, os, random, sys
from math import sin, cos, pi, exp, asin
from mathutils import Vector

try:
    ROOT = os.path.dirname(os.path.abspath(__file__))
except NameError:
    ROOT = os.getcwd()
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
rnd = random.Random(41)
SCALE = .93                                        # about 1.63 m with the hair


def node(name, loc, parent=None):
    ob = bpy.data.objects.new(name, None)
    scene.collection.objects.link(ob)
    ob.parent = parent
    ob.location = loc
    return ob


base = node("MarysiaModel", (0, 0, 0))
body = node("Torso", (0, 0, .93), base)
head = node("Head", (0, -.018, .598), body)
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


SKIN = (.37, .205, .115)                            # warm light brown
for n, c, r in [("Skin", SKIN, .7), ("Lid", (.32, .17, .1), .7), ("Lip", (.27, .1, .08), .45), ("Brow", (.012, .009, .007), .9), ("Sclera", (.78, .74, .68), .25), ("Iris", (.045, .02, .01), .15), ("Pupil", (.003, .003, .003), .1), ("Nostril", (.05, .022, .018), .9), ("Hoodie", (.011, .012, .015), .92),
                ("Rib", (.008, .009, .011), .95), ("Cord", (.16, .16, .155), .8), ("Inside", (.004, .004, .005), 1),
                ("Jeans", (.035, .055, .11), .9), ("JeansSeam", (.09, .065, .03), .85),
                ("Sneaker", (.62, .62, .6), .6), ("Sole", (.52, .52, .5), .75), ("Laces", (.7, .7, .68), .8),
                ("Hair", (.008, .0065, .0055), .74), ("HairHi", (.017, .013, .011), .68), ("HairBase", (.004, .0035, .003), 1.0), ("Nails", (.32, .2, .19), .4),
                ("Mayo", (.80, .74, .52), .3), ("JarLid", (.02, .07, .32), .35), ("Label", (.75, .1, .06), .5)]:
    mat(n, c, r)
mat("Aglet", (.55, .55, .55), .3, 1.0)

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


# ---------------------------------------------------------------- hoodie body, neck, hood
def knit(v, t, j):
    v.y += .0015 * sin(t * 7 + j * .7)
    v.z += .003 * cos(t * 3 + j * .5)
    return v


TORSO = [(-.155, .003, .192, .142), (-.13, .003, .193, .143), (-.06, 0, .187, .139), (.03, 0, .178, .133),
         (.12, -.004, .176, .135), (.21, -.008, .180, .142), (.28, -.008, .182, .139), (.35, -.002, .186, .128),
         (.42, .004, .195, .118), (.468, .006, .196, .104), (.502, .006, .168, .094), (.532, .005, .102, .079),
         (.548, .005, .072, .066)]
loft(body, "Hoodie", [(z, 0, y, w, d) for z, y, w, d in TORSO], 64, knit)
loft(body, "Rib", [(-.168, 0, .003, .188, .139), (-.118, 0, .003, .196, .146)], 64)                    # hem band
loft(body, "Skin", [(.50, 0, -.004, .058, .055), (.55, 0, -.008, .052, .05), (.61, 0, -.012, .045, .047),
                    (.675, 0, -.012, .05, .052)], 32)
# rolled hood edge round the neck, open in front where the drawstrings come out
loft(body, "Hoodie", [(.52, 0, .006, .098, .086), (.545, 0, .006, .094, .083), (.568, 0, .008, .084, .074),
                      (.582, 0, .012, .072, .064)], 40, knit)
loft(body, "Inside", [(.57, 0, .01, .074, .065), (.583, 0, .012, .071, .062)], 40)
# the hood itself, down, lying on the upper back
loft(body, "Hoodie", [(.36, 0, .108, .06, .02), (.39, 0, .118, .105, .035), (.44, 0, .122, .13, .045),
                      (.50, 0, .112, .135, .05), (.55, 0, .09, .12, .045), (.575, 0, .07, .09, .03)], 32, knit)
# kangaroo pocket: a patch on the front of the belly, wider at the bottom, open slanted sides
pv = []; pf = []
ROWS = 6; COLS = 12
for j in range(ROWS + 1):
    z = -.075 + .175 * j / ROWS
    w, y, d = .185, 0, .138
    half = .72 - .2 * j / ROWS
    for i in range(COLS + 1):
        t = (2 * i / COLS - 1) * half
        pv.append(Vector((w * sin(t), y - (d + .007) * cos(t), z)))
        if i and j:
            a = j * (COLS + 1) + i
            pf.append((a - COLS - 2, a - COLS - 1, a, a - 1))
surface(body, "Hoodie", pv, pf)
cord(body, "Rib", [pv[(ROWS) * (COLS + 1) + i] + Vector((0, -.002, 0)) for i in range(COLS + 1)], [.004] * (COLS + 1), 5)
for s in (-1, 1):                                     # stitched pocket openings
    cord(body, "Rib", [pv[j * (COLS + 1) + (0 if s < 0 else COLS)] + Vector((0, -.002, 0)) for j in range(ROWS + 1)],
         [.003] * (ROWS + 1), 4)
# Tonal double stitching on the pouch and an embroidered sunflower on the chest.
mat("Stitch", (.037, .039, .043))
mat("Ochre", (.68, .34, .055))
for col in (1, COLS - 1):
    edge = [pv[j * (COLS + 1) + col] + Vector((0, -.001, 0)) for j in range(ROWS + 1)]
    cord(body, "Stitch", edge, [.0013] * len(edge), 5)
for i in range(12):
    a = i * pi / 6
    petal = [(.094 + r * cos(a), -.135 + .47 * r * cos(a), .305 + r * sin(a))
             for r in (.005, .014, .022)]
    cord(body, "Ochre", petal, [.002, .0037, .0007], 6)
oval(body, "JeansSeam", (.094, -.137, .305), (.009, .004, .009))
# drawstrings with metal aglets, out of two grommets beside the throat
for s, sway in ((-1, .004), (1, -.006)):
    x = s * .034
    pts = [(x, -.072, .545), (x * 1.05, -.1, .5), (x * 1.08 + sway, -.118, .44), (x * 1.1 + sway, -.132, .38),
           (x * 1.1 + sway * 1.5, -.143, .32), (x * 1.12 + sway * 2, -.147, .275)]
    cord(body, "Cord", pts, [.0042] * len(pts), 6)
    cord(body, "Aglet", [(x * 1.12 + sway * 2, -.147, .278), (x * 1.13 + sway * 2, -.148, .245)], [.005, .0045], 8)
    cord(body, "Aglet", [(x, -.064, .548), (x, -.078, .542)], [.009, .009], 10)

# ---------------------------------------------------------------- head and face
SW, SD, SZ = .94, .95, .96
JACEK = [(-.008, .029, -.05, .029), (.006, .041, -.044, .047), (.028, .057, -.026, .067), (.06, .069, -.012, .084),
         (.095, .076, -.006, .094), (.132, .078, 0, .098), (.168, .077, .004, .1), (.191, .067, .009, .088),
         (.211, .046, .01, .061), (.219, .015, .01, .027)]
profile = [(z * SZ, w * SW, y * SD, d * SD) for z, w, y, d in JACEK]
TOP = profile[-1][0]
EYE_Z, NOSE_Z, MOUTH_Z, CHIN_Z = .121, .083, .049, -.004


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
        v.y += cos(t) * (.0075 * bump(.03, EYE_Z, .015, .009)                     # eye sockets
                         - .004 * bump(.03, EYE_Z + .021, .021, .007)              # brow ridge
                         - .008 * bump(0, NOSE_Z + .025, .0065, .024)              # bridge
                         - .015 * bump(0, NOSE_Z + .003, .008, .01)                # tip
                         - .005 * bump(.011, NOSE_Z - .001, .005, .006)            # nostril wings
                         - .006 * bump(.041, .088, .02, .019)                      # cheekbones
                         - .005 * bump(0, MOUTH_Z, .019, .011)                     # mouth
                         + .0018 * bump(0, MOUTH_Z - .015, .016, .004)             # groove under the lip
                         - .006 * bump(0, .012, .015, .012))                       # chin
    return v


def jaw(z):
    """Narrower lower face than Jacek's, for a woman's softer jaw and chin."""
    return .86 + .14 * min(1.0, max(0.0, z / .11))


def skull(z):
    w, y, d = dims(z)
    return (z, 0, y, w * 1.065 * jaw(z), d)


loft(head, "Skin", [skull(profile[0][0] + i * (TOP - profile[0][0]) / 56) for i in range(57)], 72, face)
for s in [-1, 1]:
    oval(head, "Skin", (s * .077, .002, .088), (.013, .019, .027))                 # ears, mostly under hair


def head_pt(x, z, off):
    w, yc, d = dims(z)
    W = w * 1.065 * jaw(z)
    t = asin(max(-.99, min(.99, x / W)))
    v = face(Vector((W * sin(t), yc - d * cos(t), z)), t, 0)
    n = Vector((sin(t) / W, -cos(t) / d, 0)).normalized()
    return v + n * off


def shell(p, m, c, r, lat0, lat1, lon0, lon1, nlat=6, nlon=12):
    """Patch of an ellipsoid round c: latitude up from the equator, longitude 0 = straight forward (-Y)."""
    vs = []; fs = []
    for i in range(nlat + 1):
        la = lat0 + (lat1 - lat0) * i / nlat
        for k in range(nlon + 1):
            lo = lon0 + (lon1 - lon0) * k / nlon
            vs.append(Vector((c.x + r[0] * cos(la) * sin(lo), c.y - r[1] * cos(la) * cos(lo), c.z + r[2] * sin(la))))
            if i and k:
                a = i * (nlon + 1) + k
                fs.append((a - 1, a, a - nlon - 1, a - nlon - 2))      # outward normals
    surface(p, m, vs, fs)


def add_face():
    for s in (-1, 1):
        x = s * .031
        e = head_pt(x, EYE_Z, 0)
        c = Vector((x, e.y + .0062, EYE_Z))                 # eyeball centre, front just out of the socket
        R = .0118
        oval(head, "Sclera", c, (R, R, R), 16)
        f = Vector((s * .06, -1, .02)).normalized()         # looking ahead, very slightly outward
        ic = c + f * (R - .0009)
        oval(head, "Iris", ic, (.0052, .0014, .0052), 14)
        oval(head, "Pupil", ic + f * .0009, (.0023, .0008, .0023), 10)
        oval(head, "Sclera", ic + Vector((-.0016, -.00165, .0019)), (.0008, .00045, .0008), 8)
        # lids: the upper one covers the top third of the eyeball, the lower one a sliver
        shell(head, "Lid", c, (R + .0012, R + .0012, R + .0012), .48, 1.45, -1.5, 1.5)
        shell(head, "Lid", c, (R + .001, R + .001, R + .001), -1.45, -.62, -1.4, 1.4)
        lash = [c + Vector((R * 1.1 * sin(lo) * cos(.48), -R * 1.1 * cos(lo) * cos(.48), R * 1.1 * sin(.48) + .0003))
                for lo in [(-1.35 + 2.7 * k / 10) for k in range(11)]]
        lash[0 if s < 0 else -1] += Vector((s * .0025, .0006, .0015))     # little outer flick
        cord(head, "Brow", lash, [.0012 + .0008 * sin(pi * k / 10) for k in range(11)], 6)
        # brows: thick at the inner end, arching and thinning outward
        brow = []; rad = []
        for k in range(9):
            u = k / 8
            bx = s * (.011 + .043 * u)
            bz = EYE_Z + .019 + .007 * sin(pi * min(1, u * 1.25)) - .003 * u
            brow.append(head_pt(bx, bz, .0012))
            rad.append(.0026 - .0017 * u)
        cord(head, "Brow", brow, rad, 6)
        # nostrils
        n = head_pt(s * .0062, NOSE_Z - .006, -.0012)
        oval(head, "Nostril", n, (.0034, .0024, .0017), 10)
    # lips: full, closed, corners turned up a little
    upper = []; lower = []; ru = []; rl = []
    for k in range(13):
        u = (k / 12) * 2 - 1
        x = .0235 * u
        lift = .0035 * u * u
        upper.append(head_pt(x, MOUTH_Z + .0036 + lift - .0009 * (1 - abs(u)) ** 8, .0016))
        lower.append(head_pt(x, MOUTH_Z - .0042 + lift * .8, .0018))
        ru.append(.0013 + .0028 * (1 - u * u))
        rl.append(.0013 + .0036 * (1 - u * u))
    cord(head, "Lip", upper, ru, 8)
    cord(head, "Lip", lower, rl, 8)


add_face()

# ---------------------------------------------------------------- hair: volume + spiral curls
HAIR_BLOBS = [((0, .03, .13), (.086, .092, .1)),              # crown, kept behind the hairline
              ((0, .085, -.01), (.158, .108, .22)),            # mass behind the head, down past the shoulders
              ((-.112, .016, .015), (.06, .083, .175)),       # curtains beside the face
              ((.112, .016, .015), (.06, .083, .175)),
              ((-.106, .045, .12), (.048, .078, .08)),         # volume over the temples
              ((.106, .045, .12), (.048, .078, .08))]
for c, r in HAIR_BLOBS:
    oval(head, "HairBase", c, r, 20)


def hairline(x):
    """Height of the hairline on the forehead (photo: high in the middle, down to the temples)."""
    return .188 - 9.0 * x * x


def cap_warp(v, t, j):
    """Hair-coloured shell over the skull; in front of the hairline it sinks inside the head."""
    if cos(t) > 0 and v.z < hairline(v.x):
        k = min(1.0, (hairline(v.x) - v.z) / .006)
        w, yc, d = dims(v.z)
        v.x *= 1 - .18 * k
        v.y = yc + (v.y - yc) * (1 - .18 * k)
    return v


loft(head, "HairBase", [(z, 0, y, w * 1.065 + .006, d + .006) for z, _, y, w, d in
                    [skull(.04 + i * (TOP - .04) / 30) for i in range(31)]] + [(TOP + .004, 0, .01, .004, .004)], 64, cap_warp)


def blob_surface(i):
    """Random point and outward normal on hair blob i."""
    (cx, cy, cz), (rx, ry, rz) = HAIR_BLOBS[i]
    a = rnd.uniform(0, 2 * pi); b = asin(rnd.uniform(-1, 1))
    n = Vector((cos(b) * sin(a), -cos(b) * cos(a), sin(b)))
    p = Vector((cx + rx * n.x, cy + ry * n.y, cz + rz * n.z))
    nn = Vector((n.x / rx, n.y / ry, n.z / rz)).normalized()
    return p, nn


def inside_hair(p, skip):
    for k, ((cx, cy, cz), (rx, ry, rz)) in enumerate(HAIR_BLOBS):
        if k != skip and ((p.x - cx) / rx) ** 2 + ((p.y - cy) / ry) ** 2 + ((p.z - cz) / rz) ** 2 < .92:
            return True
    return False


def on_face(p):
    return p.y < .01 and abs(p.x) < .088 and -.06 < p.z < hairline(p.x) + .012


def helix(axis, r, pitch, tube, sides=4):
    """Spiral ringlet round a polyline axis."""
    axis = [Vector(q) for q in axis]
    dense = []
    for a, b in zip(axis, axis[1:]):
        steps = max(2, int((b - a).length / (pitch / 9)))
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
    cord(head, rnd.choice(["Hair", "Hair", "HairHi"]), pts,
         [tube * (1 - .5 * (k / (n - 1)) ** 3) for k in range(n)], sides, caps=False)


# short ringlets lying on the surface of the volume
placed = 0
while placed < 340:
    i = rnd.choices(range(len(HAIR_BLOBS)), [1.5, 6, 4.5, 4.5, 1.5, 1.5])[0]
    p, n = blob_surface(i)
    if inside_hair(p, i) or on_face(p) or n.z < -.6:
        continue
    down = Vector((0, 0, -1))
    flow = (down - n * down.dot(n)).normalized()      # downhill along the surface
    if flow.length < .1:
        flow = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), 0)).normalized()
    L = rnd.uniform(.045, .085)
    q = p + n * .006
    helix([q, q + flow * L * .5 + n * .006, q + flow * L + n * .002], rnd.uniform(.007, .011), rnd.uniform(.014, .02), .0032)
    placed += 1

# curls along the hairline, from the parting out to the temples, and over the crown
for k in range(56):
    side = -1 if k % 2 else 1
    x0 = side * rnd.uniform(.005, .075)
    z0 = hairline(x0) + rnd.uniform(.0, .01)
    x1 = x0 + side * rnd.uniform(.025, .045)
    z1 = max(.1, hairline(x1) + rnd.uniform(-.004, .012))
    a = head_pt(x0, z0, .009)
    b = head_pt(x1, z1, .011)
    helix([a, a.lerp(b, .5) + (a - Vector((0, .02, .1))).normalized() * .004, b], rnd.uniform(.006, .009),
          rnd.uniform(.012, .016), .0029)
for k in range(260):
    t = rnd.uniform(-pi, pi)
    z0 = rnd.uniform(.15, TOP - .004)
    w, yc, d = dims(z0)
    p0 = Vector((w * 1.065 * sin(t), yc - d * cos(t), z0))
    if cos(t) > 0 and z0 < hairline(p0.x) + .015:
        continue
    n = Vector((sin(t) / (w * 1.065), -cos(t) / d, .6 if z0 > .2 else .25)).normalized()
    p0 += n * .012
    ang = rnd.uniform(0, 2 * pi)
    tang = Vector((cos(ang), sin(ang), 0))
    tang = (tang - n * tang.dot(n)).normalized()
    L = rnd.uniform(.035, .06)
    helix([p0, p0 + tang * L * .5 + n * .006, p0 + tang * L], rnd.uniform(.007, .01), rnd.uniform(.013, .018), .0031)

# long ringlets hanging from the lower edge: shoulders, back and round the face
for k in range(190):
    side = rnd.choice([-1, 1])
    if k < 30:                                         # face frame: from the parting down past the cheeks
        x0 = side * rnd.uniform(.02, .08)
        start = head_pt(x0, .192 - .35 * abs(x0), .012) + Vector((0, .006, 0))
        mid = Vector((side * rnd.uniform(.088, .1), rnd.uniform(-.06, -.03), rnd.uniform(.08, .12)))
        end = Vector((side * rnd.uniform(.095, .125), rnd.uniform(-.06, -.01), rnd.uniform(-.12, -.04)))
        axis = [start, start.lerp(mid, .5) + Vector((side * .012, 0, .004)), mid, end]
    else:                                              # round the back and sides, ends past the shoulders
        a = rnd.uniform(-.78, .78) * pi if k < 150 else side * rnd.uniform(.25, .5) * pi
        R = rnd.uniform(.13, .175)
        x, y = R * sin(a) * 1.0, .07 - R * .75 * cos(a)
        if y < -.03 and abs(x) < .1:
            x = side * .105
        start = Vector((x * .8, y * .8 + .01, rnd.uniform(.0, .08)))
        end = Vector((x * 1.12, y + .02 * cos(a), rnd.uniform(-.27, -.17)))
        axis = [start, start.lerp(end, .5) + Vector((x * .12, 0, 0)), end]
    helix(axis, rnd.uniform(.008, .012), rnd.uniform(.016, .021), .0034)

# ---------------------------------------------------------------- arms in hoodie sleeves
for s in [-1, 1]:
    side = "r" if s < 0 else "l"
    arm = node("shoulder_" + side, (s * .185, 0, .446), body)
    elbow = node("elbow_" + side, (s * .045, .008, -.29), arm)
    loft(arm, "Hoodie", [(z, s * x, y, w * .86, d * .86) for z, x, y, w, d in [
        (-.33, .045, .008, .056, .058), (-.29, .046, .008, .066, .069), (-.25, .044, .005, .066, .067),
        (-.2, .04, .006, .064, .067), (-.08, .024, 0, .068, .075), (0, .005, 0, .068, .08),
        (.045, -.008, 0, .053, .06), (.064, -.018, 0, .024, .033)]], 24, knit)
    loft(elbow, "Hoodie", [(z, 0, 0, w * .86, w * .98) for z, w in [
        (-.235, .05), (-.2, .054), (-.16, .057), (-.12, .056), (-.07, .06), (-.03, .058), (.02, .056)]], 24, knit)
    loft(elbow, "Rib", [(-.285, 0, 0, .033, .036), (-.26, 0, 0, .036, .039), (-.23, 0, 0, .04, .043)], 24)
    for i in range(32):
        a = i * pi / 16
        cord(elbow, "Hoodie", [(w * sin(a), -(w + .003) * cos(a), z)
              for z, w in [(-.284, .033), (-.26, .036), (-.232, .04)]], [.0014] * 3, 5)
    if side == "l":
        # Leather strap, steel bezel, dark dial and two hands.
        loft(elbow, "JeansSeam", [(z, 0, -.002, .026, .039) for z in (-.312, -.293)])
        cord(elbow, "Aglet", [(.021, -.003, -.302), (.028, -.003, -.302)], [.019, .018], 24)
        cord(elbow, "Inside", [(.028, -.003, -.302), (.029, -.003, -.302)], [.016, .016], 24)
        cord(elbow, "Laces", [(.030, -.011, -.307), (.030, -.003, -.302), (.030, .006, -.311)], [.001] * 3)
    oval(elbow, "Skin", (0, -.002, -.318), (.024, .038, .055))
    for k in range(4):
        y = (k - 1.5) * .0165
        tip = (-s * .014, y - .004, -.408 + .008 * abs(k - 1.5))
        cord(elbow, "Skin", [(0, y, -.34), (-s * .003, y, -.38), tip], [.0098, .0085, .006])
        cord(elbow, "Nails", [tip, (tip[0] - s * .002, tip[1], tip[2] - .004)], [.0052, .004], 6)
    cord(elbow, "Skin", [(0, -.022, -.305), (-s * .015, -.042, -.328), (-s * .026, -.045, -.352)], [.015, .012, .0085])

# the mayonnaise jar, in the right hand
hand = node("Majonez", (-.017, -.004, -.385), [o for o in scene.objects if o.name == "elbow_r"][0])
loft(hand, "Mayo", [(-.055, 0, 0, .029, .029), (-.05, 0, 0, .034, .034), (.03, 0, 0, .034, .034),
                    (.045, 0, 0, .027, .027), (.05, 0, 0, .026, .026)], 20)
loft(hand, "Label", [(-.035, 0, 0, .0345, .0345), (.012, 0, 0, .0345, .0345)], 20, caps=False)
loft(hand, "JarLid", [(.048, 0, 0, .029, .029), (.07, 0, 0, .029, .029), (.072, 0, 0, .026, .026)], 20)

for z in (-.032, .008):
    loft(hand, "Mayo", [(h, 0, 0, .0348, .0348) for h in (z, z + .002)], 20, caps=False)
for i in range(32):
    a = i * pi / 16
    cord(hand, "JarLid", [(.029 * sin(a), .029 * cos(a), z) for z in (.051, .067)], [.0008] * 2, 4)
# ---------------------------------------------------------------- jeans and sneakers (hip and knee joints)
LEG = [(-.849, .056, .003, .052, .058), (-.80, .055, .003, .054, .06), (-.74, .052, .006, .056, .062),
       (-.64, .046, .012, .058, .064), (-.54, .042, .01, .062, .07), (-.482, .036, -.008, .064, .07),
       (-.452, .034, -.004, .062, .071), (-.417, .031, -.008, .066, .076), (-.39, .03, -.011, .067, .077),
       (-.29, .022, 0, .075, .083), (-.17, .014, 0, .082, .095), (-.09, .004, 0, .086, .098), (.04, 0, 0, .088, .1)]
KNEE = -.43


def creases(v, t, j):
    a = .0018 * sin(5 * t + 22 * v.z)
    v.x += a * sin(t); v.y -= a * cos(t)
    return v


for s in [-1, 1]:
    side = "r" if s < 0 else "l"
    hip = node("hip_" + side, (.082 * s, 0, .90), base)
    knee = node("knee_" + side, (0, 0, KNEE), hip)
    loft(hip, "Jeans", [(z, s * x, y, w * 1.015, d * 1.015) for z, x, y, w, d in LEG if z >= -.55], 24, creases)
    loft(knee, "Jeans", [(z - KNEE, s * x, y, w, d) for z, x, y, w, d in LEG if z <= -.38], 24, creases)
    cord(hip, "JeansSeam", [(s * (x + w + .001), y, z) for z, x, y, w, d in LEG if z >= -.47], [.0012] * 9, 5)
    cord(knee, "JeansSeam", [(s * (x + w + .001), y, z - KNEE) for z, x, y, w, d in LEG if z <= -.4], [.0012] * 8, 5)
    x = s * .058
    k = -KNEE
    loft(knee, "Sole", [(-.905 + k, x, -.05, .05, .128), (-.872 + k, x, -.05, .053, .132)])
    loft(knee, "Sneaker", [(-.874 + k, x, -.05, .052, .13), (-.85 + k, x, -.053, .051, .126),
                           (-.828 + k, x, -.044, .048, .117), (-.812 + k, x, -.006, .046, .08), (-.77 + k, x, 0, .044, .056)])
    for j in range(4):
        y = -.122 + j * .013; z = -.82 + j * .006 + k
        for sign in (-1, 1):
            cord(knee, "Laces", [(x - sign * .022, y, z), (x, y + .006, z + .008),
                                 (x + sign * .022, y + .013, z + .006)], [.0022] * 3)

# ---------------------------------------------------------------- meshes, turned round to face Godot -Z
for ob in list(scene.objects):
    if ob.type == "EMPTY" and ob is not base:
        ob.location = (-ob.location.x, -ob.location.y, ob.location.z)
base.scale = (SCALE, SCALE, SCALE)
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
out = os.path.join(ROOT, "godot", "characters", "marysia", "marysia.glb")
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
                                         "full_quarter": (4.2, 140, .85, 50)}.items():
        a = math.radians(ang)
        cam.location = (dist * sin(a), dist * cos(a), zc)    # she faces +Y after the turn
        cam.rotation_euler = (math.radians(90), 0, math.radians(180) - a)
        cam.data.lens = lens
        scene.render.filepath = os.path.join(rdir, "marysia_" + name + ".png")
        bpy.ops.render.render(write_still=True)
