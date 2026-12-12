"""Build "Luna", Ewonka's dog: a small scruffy terrier mix, ginger with a cream chest, muzzle and paws
(from the user's photo). Run: Blender -b --factory-startup -P build_luna.py

Rigid rig like the people: parts on pivot empties LunaModel > Body > Head > ear_l/ear_r, Body > Tail.
She faces -Y (Godot +Z). Geometry is written in model space; each part is moved into its pivot's
frame when the meshes are made. The coat colour is baked into vertex colours (COLOR_0, linear) from
the model-space position, and short wiry strands stand out of the coat. Exports
godot/characters/luna/luna.glb.
"""
import bpy, math, os, random
from math import sin, cos, pi
from mathutils import Vector

try:
    ROOT = os.path.dirname(os.path.abspath(__file__))
except NameError:
    ROOT = os.getcwd()
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
rnd = random.Random(11)


def node(name, loc, parent=None):
    ob = bpy.data.objects.new(name, None)
    scene.collection.objects.link(ob)
    ob.parent = parent
    ob.location = loc
    return ob


# pivots, all with model-space rest positions (no rotation, so model -> local is a subtraction)
PIV = {}
base = node("LunaModel", (0, 0, 0)); PIV["LunaModel"] = (base, Vector((0, 0, 0)))
body = node("Body", (0, 0, 0), base); PIV["Body"] = (body, Vector((0, 0, 0)))
HEAD_AT = Vector((0, -.225, .37))
head = node("Head", HEAD_AT, body); PIV["Head"] = (head, HEAD_AT)
TAIL_AT = Vector((0, .235, .30))
tail = node("Tail", TAIL_AT, body); PIV["Tail"] = (tail, TAIL_AT)
for s, side in ((1, "l"), (-1, "r")):
    at = HEAD_AT + Vector((.036 * s, -.03, .07))
    PIV["ear_" + side] = (node("ear_" + side, at - HEAD_AT, head), at)    # location is parent-relative

groups = {}          # pivot name -> (verts, faces, material per face, colour per vertex)
mats = {}


def mat(name, c, rough=.8):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*c, 1)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*c, 1)
    bsdf.inputs["Roughness"].default_value = rough
    if name == "Coat":
        vc = m.node_tree.nodes.new("ShaderNodeVertexColor")
        vc.layer_name = "Col"
        m.node_tree.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
    mats[name] = m


mat("Coat", (.5, .3, .15))
mat("Nose", (.012, .01, .01), .25)
mat("Eye", (.03, .015, .008), .08)
mat("Mouth", (.05, .02, .02), .5)


def lin(c):
    return tuple(x ** 2.2 for x in c)


GINGER = lin((.62, .37, .17))
GINGER_DARK = lin((.46, .25, .10))
CREAM = lin((.88, .80, .66))
WHITE = lin((.93, .89, .80))


def smooth(a, b, x):
    t = min(1, max(0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def coat(p, jitter=0.0):
    """Coat colour at model-space point p, as in the photo: ginger back, head and ears,
    cream throat, chest, belly, inner legs and paws, a cream blaze and beard on the muzzle."""
    x, y, z = p
    c = mix(GINGER, GINGER_DARK, smooth(.30, .36, z) * .5)                 # darker along the back
    chest = smooth(-.08, -.16, y) * smooth(.32, .24, z)                     # throat and chest
    belly = smooth(.2, .15, z)
    paws = smooth(.08, .04, z)
    frontleg = smooth(-.10, -.14, y) * smooth(.22, .14, z) * smooth(.03, -.01, x * x - .002)
    muzzle = smooth(-.31, -.34, y) * smooth(.43, .38, z)
    blaze = smooth(-.27, -.31, y) * smooth(.02, .008, abs(x)) * smooth(.47, .40, z)
    cheeks = smooth(-.29, -.32, y) * smooth(.41, .37, z)
    w = max(chest, belly, paws, frontleg * .8, muzzle, blaze, cheeks * .7)
    c = mix(c, CREAM, w)
    c = mix(c, WHITE, smooth(.25, .4, chest) * .5)
    if PIV["ear_l"][1].z - .01 < z and abs(x) > .02 and y > -.3:          # ear tips go darker
        c = mix(c, GINGER_DARK, smooth(.44, .48, z) * .6)
    k = 1 + jitter
    return tuple(min(1, v * k) for v in c)


def add(group, material, verts, faces, colours=None, jitter=0.0):
    vs, fs, ms, cs = groups.setdefault(group, ([], [], [], []))
    o = len(vs)
    vs += verts
    fs += [tuple(i + o for i in f) for f in faces]
    ms += [material] * len(faces)
    cs += colours or [coat(v, jitter) for v in verts]


def frame(t, up=Vector((0, 0, 1))):
    t = t.normalized()
    if abs(t.dot(up)) > .95:
        up = Vector((0, 1, 0))
    a = t.cross(up).normalized()
    b = a.cross(t).normalized()
    return a, b


def tube(group, material, path, rx, rz=None, n=14, cap=True, fur=0.0, flow=Vector((0, .6, -.4)), fur_len=(.012, .03),
         up=Vector((0, 0, 1)), jitter=0.0, colour=None):
    """Elliptic tube along path (model space). rx/rz: radius per path point (rz defaults to rx).
    fur: probability per ring vertex of a wiry strand standing out of it."""
    rz = rz or rx
    verts, faces = [], []
    m = len(path)
    for i, p in enumerate(path):
        tg = (path[min(i + 1, m - 1)] - path[max(i - 1, 0)])
        a, b = frame(tg, up)
        for k in range(n):
            ang = 2 * pi * k / n
            verts.append(p + a * (rx[i] * cos(ang)) + b * (rz[i] * sin(ang)))
    for i in range(m - 1):
        for k in range(n):
            k2 = (k + 1) % n
            faces.append((i * n + k, i * n + k2, (i + 1) * n + k2, (i + 1) * n + k))
    if cap:
        for end, i in ((0, 0), (1, m - 1)):
            c = len(verts)
            verts.append(path[i])
            for k in range(n):
                k2 = (k + 1) % n
                f = (c, i * n + k2, i * n + k) if end == 0 else (c, i * n + k, i * n + k2)
                faces.append(f)
    add(group, material, verts, faces, [colour] * len(verts) if colour else None, jitter)
    if fur:
        centre = [path[i // n] for i in range(m * n)]
        for i in range(m * n):
            for _ in range(3):
                if rnd.random() < fur:
                    j = min(i + rnd.choice((0, n)), m * n - 1)            # root somewhere on the face below
                    v = verts[i].lerp(verts[j], rnd.random())
                    nrm = (v - centre[i]).normalized()
                    strand(group, v - nrm * .003, (nrm * .45 + flow).normalized(), rnd.uniform(*fur_len))


def strand(group, root, direction, length, r=.0017):
    """Wiry hair: a thin 3-sided cone with a small kink, coloured like the coat at its root."""
    d = (direction + Vector((rnd.uniform(-.25, .25), rnd.uniform(-.25, .25), rnd.uniform(-.25, .25)))).normalized()
    kink = d + Vector((0, 0, -.35))
    pts = [root, root + d * length * .55, root + d * length * .55 + kink.normalized() * length * .45]
    radii = [r, r * .7, r * .2]
    verts, faces = [], []
    for i, p in enumerate(pts):
        a, b = frame(pts[min(i + 1, 2)] - pts[max(i - 1, 0)])
        for k in range(3):
            ang = 2 * pi * k / 3
            verts.append(p + a * radii[i] * cos(ang) + b * radii[i] * sin(ang))
    for i in range(2):
        for k in range(3):
            k2 = (k + 1) % 3
            faces.append((i * 3 + k, i * 3 + k2, (i + 1) * 3 + k2, (i + 1) * 3 + k))
    col = coat(root, rnd.uniform(-.12, .12))
    add(group, "Coat", verts, faces, [col] * len(verts))


def ellipsoid(group, material, c, r, n=16, fur=0.0, flow=Vector((0, .5, -.3)), fur_len=(.01, .025), colour=None):
    path = [Vector((c.x, c.y + r.y * cos(pi * (i + .5) / 9), c.z)) for i in range(9)]
    rx = [r.x * sin(pi * (i + .5) / 9) for i in range(9)]
    rz = [r.z * sin(pi * (i + .5) / 9) for i in range(9)]
    tube(group, material, path, rx, rz, n, True, fur, flow, fur_len, Vector((0, 0, 1)), colour=colour)


V = Vector
# ---------------------------------------------------------------- body (along +Y, front at -Y)
BODY = [(-.215, .245, .040, .055), (-.200, .240, .068, .088), (-.165, .232, .085, .104), (-.12, .232, .088, .104),
        (-.06, .238, .084, .094), (.0, .245, .078, .082), (.06, .25, .076, .078), (.12, .252, .08, .08),
        (.18, .256, .078, .076), (.215, .262, .06, .06), (.24, .268, .03, .032)]
tube("Body", "Coat", [V((0, y, z)) for y, z, _, _ in BODY], [rx for *_, rx, _ in BODY], [rz for *_, rz in BODY],
     18, True, .75, V((0, .8, -.6)), (.025, .05))
# neck up to the head
tube("Body", "Coat", [V((0, -.14, .26)), V((0, -.17, .29)), V((0, -.195, .325)), V((0, -.215, .36)), V((0, -.23, .385))],
     [.065, .06, .055, .05, .035], [.07, .065, .058, .05, .035], 14, True, .7, V((0, .3, -.6)), (.02, .045))
# legs: front straight, rear with a hock; paws a little forward
for s in (1, -1):
    x = .052 * s
    tube("Body", "Coat", [V((x, -.15, .2)), V((x, -.152, .12)), V((x, -.15, .055)), V((x, -.152, .025))],
         [.026, .019, .017, .018], None, 12, False, .8, V((0, .25, -.9)), (.012, .026))
    tube("Body", "Coat", [V((x, -.152, .025)), V((x, -.17, .012)), V((x, -.183, .012))], [.02, .021, .016],
         [.018, .013, .009], 12, True)
    x = .058 * s
    tube("Body", "Coat", [V((x, .15, .25)), V((x * 1.05, .175, .17)), V((x, .205, .1)), V((x, .195, .05)),
                          V((x, .19, .025))], [.045, .032, .018, .016, .017], [.05, .034, .018, .016, .017],
         12, False, .8, V((0, .6, -.7)), (.014, .03))
    tube("Body", "Coat", [V((x, .19, .025)), V((x, .17, .012)), V((x, .157, .012))], [.019, .02, .015],
         [.017, .012, .009], 12, True)

# ---------------------------------------------------------------- head
H = HEAD_AT
ellipsoid("Head", "Coat", H + V((0, -.04, .03)), V((.056, .062, .052)), 16, .75, V((0, .8, .1)), (.015, .035))
# muzzle with a cream beard
tube("Head", "Coat", [H + V((0, -.075, .012)), H + V((0, -.105, .004)), H + V((0, -.128, .0))], [.033, .029, .023],
     [.031, .027, .021], 14, True, .7, V((0, -.2, -.9)), (.012, .028))
ellipsoid("Head", "Nose", H + V((0, -.132, .006)), V((.016, .011, .012)), 10)
tube("Head", "Mouth", [H + V((-.02, -.105, -.016)), H + V((0, -.124, -.018)), H + V((.02, -.105, -.016))],
     [.003, .003, .003], None, 6, True)
for s in (1, -1):
    ellipsoid("Head", "Eye", H + V((.033 * s, -.093, .036)), V((.013, .011, .012)), 10)
    for k in range(9):                                 # brows: wiry strands over the eyes
        strand("Head", H + V(((.018 + .004 * k) * s, -.093 + .002 * k, .05)),
               V((.4 * s, -.6, .5)), rnd.uniform(.016, .026), .0024)
for k in range(46):                                    # beard and moustache
    a = rnd.uniform(-1.3, 1.3)
    root = H + V((.026 * sin(a), -.1 - .025 * rnd.random(), -.002 - .018 * cos(a) * .6))
    strand("Head", root, V((.35 * sin(a), -.5, -.8)), rnd.uniform(.018, .035), .0026)
for k in range(40):                                    # untidy top of the head
    a = rnd.uniform(0, 2 * pi)
    strand("Head", H + V((.045 * cos(a) * .8, -.035 + .03 * sin(a), .07)), V((.3 * cos(a), -.2, .9)),
           rnd.uniform(.018, .036))

# ---------------------------------------------------------------- ears: up, tips folded forward
for s, side in ((1, "l"), (-1, "r")):
    e = PIV["ear_" + side][1]
    path = [e, e + V((.007 * s, .0, .022)), e + V((.01 * s, -.007, .036)), e + V((.01 * s, -.024, .038))]
    tube("ear_" + side, "Coat", path, [.023, .019, .013, .005], [.007, .006, .005, .003], 10, True, .9,
         V((.6 * s, 0, .2)), (.012, .026), up=V((0, 1, 0)))

# ---------------------------------------------------------------- tail: up and a little curved, plumed
T = TAIL_AT
tube("Tail", "Coat", [T, T + V((0, .035, .045)), T + V((0, .05, .1)), T + V((0, .04, .15)), T + V((0, .025, .18))],
     [.02, .017, .014, .01, .004], None, 10, True, 1.0, V((0, .5, -.2)), (.02, .045))

# ---------------------------------------------------------------- meshes
for name, (vs, fs, ms, cs) in groups.items():
    piv, at = PIV[name]
    me = bpy.data.meshes.new(name + "Geometry")
    me.from_pydata([tuple(v - at) for v in vs], [], fs)
    names = list(dict.fromkeys(ms))
    for mn in names:
        me.materials.append(mats[mn])
    for poly, mn in zip(me.polygons, ms):
        poly.material_index = names.index(mn)
        poly.use_smooth = True
    col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for i, c in enumerate(cs):
        col.data[i].color = (*c, 1)
    me.color_attributes.active_color = col
    ob = bpy.data.objects.new(me.name, me)
    scene.collection.objects.link(ob)
    ob.parent = piv
    print("mesh", me.name, len(me.vertices), "verts", len(me.polygons), "faces")
out = os.path.join(ROOT, "godot", "characters", "luna", "luna.glb")
os.makedirs(os.path.dirname(out), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_yup=True, export_vertex_color='ACTIVE')
print("Exported", out)
