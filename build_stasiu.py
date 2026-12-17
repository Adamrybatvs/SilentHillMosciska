"""Build the walking NPC Stasiu, Krzychu's brother. Run:
    blender -b --factory-startup -P build_stasiu.py [-- --render <dir>]

Same construction as build_marysia.py: lofted body parts on pivot empties (hip_l/r, knee_l/r,
shoulder_l/r, elbow_l/r, Head) that godot/characters/stasiu/stasiu.gd swings while he walks.
Built facing -Y and turned round at the end, so that in Godot he faces -Z.

An original, stylised village man in his late sixties: a bald crown with a short grey fringe round
the back and over the ears, a bushy grey moustache, heavy grey brows, a lined face, big ears, a
reddish nose. He wears a brown knitted cardigan with buttons over a light shirt, grey trousers with
a crease and black leather shoes; the neck of a cheap wine bottle sticks out of the right pocket.
The face is modelled (no photo texture) and is not meant as a portrait of anyone.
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
rnd = random.Random(67)
SCALE = .99                                        # about 1.73 m


def node(name, loc, parent=None):
    ob = bpy.data.objects.new(name, None)
    scene.collection.objects.link(ob)
    ob.parent = parent
    ob.location = loc
    return ob


base = node("StasiuModel", (0, 0, 0))
body = node("Torso", (0, 0, .93), base)
head = node("Head", (0, -.016, .6), body)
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


SKIN = (.50, .30, .22)                              # weathered, a little ruddy
for n, c, r in [("Skin", SKIN, .62), ("Nose", (.55, .25, .19), .55), ("Lid", (.44, .25, .19), .65),
                ("Lip", (.36, .15, .12), .45), ("Brow", (.42, .41, .39), .9), ("Sclera", (.72, .68, .62), .25),
                ("Iris", (.12, .17, .2), .15), ("Pupil", (.003, .003, .003), .1), ("Nostril", (.09, .04, .03), .9),
                ("Hair", (.40, .39, .37), .8), ("HairHi", (.55, .54, .52), .75), ("Tache", (.46, .45, .42), .85),
                ("TacheDark", (.25, .23, .2), .9), ("Wrinkle", (.36, .2, .15), .8),
                ("Cardigan", (.13, .085, .05), .95), ("CardRib", (.10, .065, .038), .97), ("Button", (.06, .04, .025), .35),
                ("Shirt", (.58, .6, .58), .8), ("ShirtSeam", (.45, .47, .45), .8),
                ("Trousers", (.07, .07, .068), .88), ("Seam", (.045, .045, .043), .88), ("Belt", (.03, .02, .015), .5),
                ("Leather", (.015, .012, .01), .35), ("Sole", (.03, .025, .02), .8), ("Laces", (.02, .02, .02), .7),
                ("Nails", (.48, .33, .27), .4), ("Bottle", (.06, .16, .05), .08), ("Cap", (.55, .52, .45), .3)]:
    mat(n, c, r)
mat("Buckle", (.6, .55, .45), .3, 1.0)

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


def lerp_profile(rows, z):
    z = min(max(z, rows[0][0]), rows[-1][0])
    for (a, *lo), (b, *hi) in zip(rows, rows[1:]):
        if z <= b + 1e-6:
            f = (z - a) / (b - a) if b > a else 0
            return [l + (h - l) * f for l, h in zip(lo, hi)]


# ---------------------------------------------------------------- cardigan, shirt, neck
def knit(v, t, j):
    v.y += .0016 * sin(t * 9 + j * .8)
    v.z += .003 * cos(t * 3 + j * .5)
    return v


# (z, y, w, d): a man's chest, a soft paunch at z 0..0.15, round shoulders
TORSO = [(-.2, 0, .198, .15), (-.17, 0, .199, .152), (-.1, -.008, .198, .158), (-.02, -.016, .196, .163),
         (.07, -.018, .192, .162), (.15, -.012, .188, .152), (.23, -.004, .188, .142), (.31, 0, .196, .138),
         (.38, .004, .206, .132), (.44, .008, .214, .122), (.48, .01, .212, .108), (.515, .008, .178, .097),
         (.545, .006, .11, .082), (.56, .006, .078, .07)]
loft(body, "Cardigan", [(z, 0, y, w, d) for z, y, w, d in TORSO], 64, knit)
loft(body, "CardRib", [(-.215, 0, 0, .2, .152), (-.16, 0, 0, .205, .157)], 64)        # hem band


def torso_pt(x, z, off):
    y, w, d = lerp_profile(TORSO, z)
    t = asin(max(-.99, min(.99, x / w)))
    n = Vector((sin(t) / w, -cos(t) / d, 0)).normalized()
    return Vector((w * sin(t), y - d * cos(t), z)) + n * off


# the V of the cardigan: shirt showing between z 0.33 and the neck
rows, cols = 8, 10
sv = []; sf = []
for j in range(rows + 1):
    z = .33 + (.545 - .33) * j / rows
    half = .004 + .072 * (j / rows) ** 1.2
    for i in range(cols + 1):
        sv.append(torso_pt(-half + 2 * half * i / cols, z, .0065))   # clear of the knit relief
        if i and j:
            a = j * (cols + 1) + i
            sf.append((a - cols - 2, a - cols - 1, a, a - 1))
surface(body, "Shirt", sv, sf)
for s in (-1, 1):                                    # ribbed front edges of the V, then the button band
    edge = [torso_pt(s * (.008 + .072 * (j / 8) ** 1.2), .33 + .215 * j / 8, .007) for j in range(9)]
    cord(body, "CardRib", edge, [.006] * 9, 6)
band = [torso_pt(.0, z, .004) for z in [-.2 + k * .053 for k in range(11)]]
for s in (-1, 1):
    cord(body, "CardRib", [p + Vector((s * .012, 0, 0)) for p in band], [.005] * len(band), 6)
for k in range(5):                                   # five buttons, the top one undone
    z = -.12 + k * .095
    p = torso_pt(.0, z, .007)
    oval(body, "Button", p, (.0085, .004, .0085), 12)
# patch pockets low on the front; the right one sags with a bottle in it
for s in (-1, 1):
    pv = []; pf = []
    for j in range(5):
        z = -.18 + .16 * j / 4
        for i in range(7):
            x = s * (.06 + .1 * i / 6)
            pv.append(torso_pt(x, z, .006 + (.006 if s < 0 and 1 <= i <= 5 and j < 4 else 0)))
            if i and j:
                a = j * 7 + i
                pf.append((a - 8, a - 7, a, a - 1) if s > 0 else (a - 1, a, a - 7, a - 8))
    surface(body, "Cardigan", pv, pf)
    cord(body, "CardRib", [pv[4 * 7 + i] + Vector((0, -.002, 0)) for i in range(7)], [.004] * 7, 5)
# the bottle neck in the right pocket (his right is -X here before the turn)
bp = torso_pt(-.13, -.03, .02)
cord(body, "Bottle", [bp + Vector((0, 0, -.06)), bp + Vector((.004, -.002, .03)), bp + Vector((.008, -.004, .065)),
                      bp + Vector((.01, -.005, .11))], [.026, .026, .014, .012], 14)
cord(body, "Cap", [bp + Vector((.01, -.005, .105)), bp + Vector((.0105, -.0052, .125))], [.0135, .0135], 14)
# neck and shirt collar
loft(body, "Skin", [(.52, 0, -.004, .066, .062), (.56, 0, -.01, .061, .058), (.61, 0, -.013, .052, .053),
                    (.68, 0, -.012, .056, .06)], 32)
loft(body, "Shirt", [(.535, 0, -.006, .074, .07), (.575, 0, -.009, .066, .062), (.59, 0, -.01, .063, .06)], 40)
for s in (-1, 1):                                    # collar points lying on the V
    a = torso_pt(s * .012, .585, .006)
    b = torso_pt(s * .05, .52, .008)
    c = torso_pt(s * .06, .575, .006)
    surface(body, "Shirt", [a, b, c, a + Vector((0, -.003, 0))], [(0, 1, 2) if s > 0 else (2, 1, 0)])
    cord(body, "ShirtSeam", [a, b, c], [.002] * 3, 4)

# ---------------------------------------------------------------- head and face
SW, SD, SZ = 1.0, 1.0, 1.0
JACEK = [(-.008, .029, -.05, .029), (.006, .041, -.044, .047), (.028, .057, -.026, .067), (.06, .069, -.012, .084),
         (.095, .076, -.006, .094), (.132, .078, 0, .098), (.168, .077, .004, .1), (.191, .067, .009, .088),
         (.211, .046, .01, .061), (.219, .015, .01, .027)]
profile = [(z * SZ, w * SW, y * SD, d * SD) for z, w, y, d in JACEK]
TOP = profile[-1][0]
EYE_Z, NOSE_Z, MOUTH_Z, CHIN_Z = .121, .081, .046, -.004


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
        fold = exp(-((abs(x) - (.022 + .35 * (NOSE_Z - z))) / .004) ** 2) if MOUTH_Z - .02 < z < NOSE_Z else 0
        v.y += cos(t) * (.0085 * bump(.03, EYE_Z, .015, .009)                     # deep-set eyes
                         - .0055 * bump(.03, EYE_Z + .02, .022, .007)              # heavy brow ridge
                         - .009 * bump(0, NOSE_Z + .025, .0075, .024)              # bridge
                         - .019 * bump(0, NOSE_Z + .002, .011, .011)               # big, round tip
                         - .007 * bump(.013, NOSE_Z - .002, .006, .006)            # nostril wings
                         - .005 * bump(.043, .09, .02, .016)                       # cheekbones
                         + .003 * bump(.028, EYE_Z - .017, .012, .004)             # hollow under the bags
                         - .002 * bump(.028, EYE_Z - .011, .013, .004)             # bags under the eyes
                         + .0022 * fold                                            # nose-to-mouth folds
                         - .0035 * bump(0, MOUTH_Z, .02, .01)                      # mouth
                         + .0015 * bump(0, MOUTH_Z - .015, .016, .004)
                         - .0085 * bump(0, .01, .018, .013)                        # chin
                         - .0012 * max(0.0, sin((z - .15) * 520)) * bump(0, .175, .05, .025))  # forehead lines
    return v


def jaw(z):
    """A man's jaw, a touch heavy and jowly low down."""
    return .97 + .03 * min(1.0, max(0.0, z / .11)) + .025 * exp(-((z - .015) / .02) ** 2)


def skull(z):
    w, y, d = dims(z)
    return (z, 0, y, w * 1.06 * jaw(z), d)


loft(head, "Skin", [skull(profile[0][0] + i * (TOP - profile[0][0]) / 56) for i in range(57)], 72, face)


def head_pt(x, z, off):
    w, yc, d = dims(z)
    W = w * 1.06 * jaw(z)
    t = asin(max(-.99, min(.99, x / W)))
    v = face(Vector((W * sin(t), yc - d * cos(t), z)), t, 0)
    n = Vector((sin(t) / W, -cos(t) / d, 0)).normalized()
    return v + n * off


# big ears with a rim
for s in [-1, 1]:
    c = Vector((s * .08, .014, .09))
    oval(head, "Skin", c, (.009, .018, .03), 14)
    rim = [c + Vector((s * .006, .018 * sin(a), .03 * cos(a))) for a in [(-.3 + 3.6 * k / 12) for k in range(13)]]
    cord(head, "Skin", rim, [.004 + .002 * sin(pi * k / 12) for k in range(13)], 6)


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
        c = Vector((x, e.y + .0068, EYE_Z))
        R = .0115
        oval(head, "Sclera", c, (R, R, R), 16)
        f = Vector((s * .05, -1, .03)).normalized()
        ic = c + f * (R - .0009)
        oval(head, "Iris", ic, (.0048, .0014, .0048), 14)
        oval(head, "Pupil", ic + f * .0009, (.0021, .0008, .0021), 10)
        # heavy upper lids (an older man's hooded eyes), a lower lid with a bag under it
        shell(head, "Lid", c, (R + .0013, R + .0013, R + .0013), .22, 1.45, -1.55, 1.55)
        shell(head, "Lid", c, (R + .0011, R + .0011, R + .0011), -1.45, -.5, -1.45, 1.45)
        cord(head, "Wrinkle", [c + Vector((R * 1.15 * sin(lo), -R * 1.15 * cos(lo), R * 1.15 * sin(.22) + .0006))
                               for lo in [(-1.4 + 2.8 * k / 10) for k in range(11)]], [.0009] * 11, 5)
        # crow's feet
        for k in range(3):
            a = head_pt(s * .046, EYE_Z + .004 - k * .006, .0004)
            b = head_pt(s * .058, EYE_Z + .009 - k * .009, .0002)
            cord(head, "Wrinkle", [a, b], [.0007, .0004], 4)
        # bushy grey brows: many short strands along an arch
        for k in range(46):
            u = rnd.random()
            bx = s * (.01 + .048 * u)
            bz = EYE_Z + .018 + .006 * sin(pi * min(1, u * 1.2)) - .002 * u + rnd.uniform(-.003, .003)
            p0 = head_pt(bx, bz, .0012)
            p1 = head_pt(bx + s * rnd.uniform(.004, .009), bz + rnd.uniform(-.001, .004), .0035)
            cord(head, rnd.choice(["Brow", "Brow", "HairHi"]), [p0, p1], [.0011, .0006], 4)
        n = head_pt(s * .0075, NOSE_Z - .008, -.0012)
        oval(head, "Nostril", n, (.0038, .0026, .0018), 10)
    # thin lips, a little smile at the corners, mostly under the moustache
    upper = []; lower = []; ru = []; rl = []
    for k in range(13):
        u = (k / 12) * 2 - 1
        x = .024 * u
        lift = .002 * u * u
        upper.append(head_pt(x, MOUTH_Z + .003 + lift, .0012))
        lower.append(head_pt(x, MOUTH_Z - .0035 + lift * .8, .0015))
        ru.append(.001 + .0018 * (1 - u * u))
        rl.append(.0011 + .0028 * (1 - u * u))
    cord(head, "Lip", upper, ru, 8)
    cord(head, "Lip", lower, rl, 8)
    # forehead creases
    for k in range(3):
        z = .158 + k * .013
        cord(head, "Wrinkle", [head_pt(x, z + .002 * cos(x * 40), .0002) for x in [-.045 + .009 * i for i in range(11)]],
             [.0007] * 11, 4)


add_face()

# bushy grey moustache: a padded base over the upper lip and strands combed down and out
mb = [head_pt(.03 * ((k / 10) * 2 - 1), MOUTH_Z + .011 - .006 * ((k / 10) * 2 - 1) ** 2, .0045) for k in range(11)]
cord(head, "TacheDark", mb, [.004 + .0035 * sin(pi * k / 10) for k in range(11)], 8)
for k in range(150):
    u = rnd.uniform(-1, 1)
    x0 = .027 * u
    z0 = MOUTH_Z + .016 - .004 * u * u + rnd.uniform(-.003, .002)
    a = head_pt(x0, z0, .006)
    b = head_pt(x0 * 1.08 + u * .004, z0 - rnd.uniform(.011, .017) - .004 * abs(u), .0065)
    m = head_pt(x0 * 1.04, (z0 * 2 + b.z) / 3, .0085)
    cord(head, rnd.choice(["Tache", "Tache", "HairHi", "TacheDark"]), [a, m, b], [.0014, .0012, .0005], 4)

# ---------------------------------------------------------------- hair: bald crown, a short grey fringe
def fringe_band(t):
    """(bottom, top) of the fringe at angle t round the head (t = 0 is the face): a band above and
    behind the ears that widens into the back of the head down to the nape."""
    back = max(0.0, -cos(t))
    rag = .005 * sin(9 * t) + .003 * sin(23 * t + 1)                 # ragged upper edge, thinning hair
    return .1 - .07 * back ** .7 + .002 * sin(13 * t), .131 + .032 * back + rag


FR, ROWS = 36, 9
T0 = 1.3                                             # from the temple on one side round the back to the other
fv = []; ff = []
for j in range(ROWS + 1):
    for i in range(FR + 1):
        t = T0 + (2 * pi - 2 * T0) * i / FR
        lo, hi = fringe_band(t)
        z = lo + (hi - lo) * j / ROWS
        w, yc, d = dims(z)
        W = w * 1.06 * jaw(z)
        thick = .0035 * min(1.0, 4 * min(j, ROWS - j) / ROWS + .25)    # thins out at the edges
        fv.append(Vector(((W + thick) * sin(t), yc - (d + thick) * cos(t), z)))
        if i and j:
            a = j * (FR + 1) + i
            ff.append((a - FR - 2, a - FR - 1, a, a - 1))
surface(head, "Hair", fv, ff)
# short strands lying on the fringe, combed back and down
placed = 0
while placed < 700:
    t = T0 + (2 * pi - 2 * T0) * rnd.random()
    lo, hi = fringe_band(t)
    z = rnd.uniform(lo + .002, hi - .001)
    w, yc, d = dims(z)
    W = w * 1.06 * jaw(z)
    n = Vector((sin(t) / W, -cos(t) / d, 0)).normalized()
    p = Vector((W * sin(t), yc - d * cos(t), z)) + n * .0035
    back = Vector((-cos(t), -sin(t), 0)) * (1 if sin(t) > 0 else -1)      # along the surface towards the back
    flow = (back * .7 + Vector((0, 0, -.7))).normalized()
    flow = (flow - n * flow.dot(n)).normalized()
    L = rnd.uniform(.006, .012)
    cord(head, rnd.choice(["Hair", "HairHi", "Hair"]), [p, p + flow * L * .5 + n * .0009, p + flow * L],
         [.0011, .0009, .0004], 4)
    placed += 1
# a few stray grey hairs on the crown
for k in range(6):
    t = rnd.uniform(-pi, pi)
    z = rnd.uniform(.18, .215)
    w, yc, d = dims(z)
    p = Vector((w * 1.06 * sin(t), yc - d * cos(t), z))
    n = (p - Vector((0, yc, .1))).normalized()
    cord(head, "HairHi", [p, p + n * .004 + Vector((rnd.uniform(-.003, .003), .002, 0))], [.0004, .0002], 3)

# ---------------------------------------------------------------- arms in cardigan sleeves
for s in [-1, 1]:
    side = "r" if s < 0 else "l"
    arm = node("shoulder_" + side, (s * .2, 0, .442), body)
    elbow = node("elbow_" + side, (s * .045, .008, -.29), arm)
    loft(arm, "Cardigan", [(z, s * x, y, w * .92, d * .92) for z, x, y, w, d in [
        (-.33, .045, .008, .058, .06), (-.29, .046, .008, .068, .071), (-.25, .044, .005, .068, .07),
        (-.2, .04, .006, .066, .07), (-.08, .024, 0, .07, .078), (0, .005, 0, .07, .082),
        (.045, -.008, 0, .056, .064), (.064, -.018, 0, .026, .034)]], 24, knit)
    loft(elbow, "Cardigan", [(z, 0, 0, w * .9, w) for z, w in [
        (-.23, .05), (-.2, .055), (-.16, .058), (-.12, .058), (-.07, .062), (-.03, .06), (.02, .058)]], 24, knit)
    loft(elbow, "CardRib", [(-.278, 0, 0, .036, .039), (-.255, 0, 0, .039, .042), (-.225, 0, 0, .043, .046)], 24)
    oval(elbow, "Skin", (0, -.002, -.315), (.027, .042, .06))
    for k in range(4):
        y = (k - 1.5) * .019
        tip = (-s * .016, y - .005, -.415 + .009 * abs(k - 1.5))
        cord(elbow, "Skin", [(0, y, -.34), (-s * .003, y, -.383), tip], [.0115, .0098, .0072])
        cord(elbow, "Nails", [tip, (tip[0] - s * .002, tip[1], tip[2] - .004)], [.006, .0045], 6)
    cord(elbow, "Skin", [(0, -.025, -.3), (-s * .017, -.048, -.326), (-s * .029, -.051, -.353)], [.017, .014, .0095])

# ---------------------------------------------------------------- trousers, belt and shoes (hip and knee joints)
LEG = [(-.849, .062, .003, .072, .078), (-.812, .06, .003, .075, .08), (-.76, .056, .006, .076, .082),
       (-.64, .049, .012, .074, .082), (-.54, .046, .01, .076, .086), (-.482, .037, -.01, .075, .08),
       (-.452, .035, -.005, .072, .083), (-.417, .031, -.009, .077, .09), (-.39, .03, -.013, .077, .087),
       (-.29, .02, 0, .084, .093), (-.17, .012, 0, .088, .108), (-.09, 0, 0, .09, .108), (.04, 0, 0, .09, .11)]
KNEE = -.43


def creases(v, t, j):
    a = .0022 * sin(5 * t + 22 * v.z)
    v.x += a * sin(t); v.y -= a * cos(t)
    if cos(t) > .96:                                 # pressed crease down the front
        v.y -= .0025
    return v


loft(base, "Trousers", [(.72, 0, -.006, .182, .14), (.79, 0, -.01, .18, .14), (.88, 0, -.008, .17, .13)], 48)
loft(base, "Belt", [(.725, 0, -.006, .185, .143), (.755, 0, -.007, .185, .143)], 48)
for s in [-1, 1]:
    side = "r" if s < 0 else "l"
    hip = node("hip_" + side, (.088 * s, 0, .88), base)
    knee = node("knee_" + side, (0, 0, KNEE), hip)
    loft(hip, "Trousers", [(z, s * x, y, w * 1.015, d * 1.015) for z, x, y, w, d in LEG if z >= -.49], 24, creases)
    loft(knee, "Trousers", [(z - KNEE, s * x, y, w, d) for z, x, y, w, d in LEG if z <= -.38], 24, creases)
    cord(hip, "Seam", [(s * (x + w + .001), y, z) for z, x, y, w, d in LEG if z >= -.47], [.0012] * 9, 5)
    x = s * .064
    k = -KNEE
    loft(knee, "Sole", [(-.912 + k, x, -.055, .064, .145), (-.885 + k, x, -.055, .067, .148)])
    loft(knee, "Leather", [(-.886 + k, x, -.055, .066, .147), (-.858 + k, x, -.058, .065, .142),
                           (-.836 + k, x, -.049, .062, .133), (-.818 + k, x, -.008, .059, .092), (-.765 + k, x, 0, .056, .068)])
    for j in range(4):
        y = -.137 + j * .014; z = -.826 + j * .006 + k
        cord(knee, "Laces", [(x - .027, y, z), (x, y, z + .006), (x + .027, y, z)], [.0022] * 3)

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
out = os.path.join(ROOT, "godot", "characters", "stasiu", "stasiu.glb")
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
    hz = (.93 + .6 + .1) * SCALE
    for name, (dist, ang, zc, lens) in {"front_face": (.9, 0, hz, 85), "quarter_face": (.9, 35, hz, 85),
                                         "side_face": (.9, 90, hz, 85), "back_face": (.9, 180, hz, 85),
                                         "full_front": (4.2, 0, .87, 50), "full_quarter": (4.2, 140, .87, 50)}.items():
        a = math.radians(ang)
        cam.location = (dist * sin(a), dist * cos(a), zc)
        cam.rotation_euler = (math.radians(90), 0, math.radians(180) - a)
        cam.data.lens = lens
        scene.render.filepath = os.path.join(rdir, "stasiu_" + name + ".png")
        bpy.ops.render.render(write_still=True)
