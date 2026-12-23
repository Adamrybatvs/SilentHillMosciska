"""Build Marian, Ewonka's husband, who leans out of the side window of the brick house, and the small
kitchen behind that window. Run:
    blender -b --factory-startup -P build_marian.py [-- --man-only] [-- --render <dir>]

Writes godot/characters/marian/marian.glb  - the man, on the same pivot empties as Stasiu
                                             (Torso, Head, shoulder_l/r, elbow_l/r) plus Mouth, legs
                                             (hip, knee, foot), Rake and two right hands: open_r, fist_r
       godot/characters/marian/kuchnia.glb - the kitchen, in world coordinates of the street
                                             (Blender vertex = (x, -z, y) of Godot)
godot/characters/marian/marian.gd moves both.

Marian has a two-view portrait texture, short silver hair and a grey moustache.
He wears a navy, red and white flannel shirt
open over a green T-shirt, dark trousers, brown shoes and a gold watch. When he walks out he leans on a
garden rake instead of a cane: node Rake stands on its origin, the end of the handle. Built facing -Y and turned round at the end, so that in Godot he faces -Z.
"""
import bpy, math, os, random, sys
import numpy as np
from math import sin, cos, pi, exp, asin
from mathutils import Vector

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "godot", "characters", "marian")
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
os.makedirs(OUT, exist_ok=True)
rnd = random.Random(1952)
mats = {}
groups = {}


def start():
    global scene
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    mats.clear()
    groups.clear()


def node(name, loc, parent=None):
    ob = bpy.data.objects.new(name, None)
    scene.collection.objects.link(ob)
    ob.parent = parent
    ob.location = loc
    return ob


def mat(name, c, rough=.82, metal=0.0, alpha=1.0, image=None, glow=0.0):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*c, alpha)
    shader = m.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*c, 1)
    shader.inputs["Roughness"].default_value = rough
    shader.inputs["Metallic"].default_value = metal
    if alpha < 1:
        shader.inputs["Alpha"].default_value = alpha
        m.surface_render_method = "BLENDED"
    if glow:
        shader.inputs["Emission Color"].default_value = (*c, 1)
        shader.inputs["Emission Strength"].default_value = glow
    if image is not None:
        tex = m.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image = image
        m.node_tree.links.new(tex.outputs["Color"], shader.inputs["Base Color"])
    m.use_backface_culling = False
    mats[name] = m


def picture(name, rgb):
    """An sRGB image (rows bottom to top, 0..255) packed into the file."""
    h, w = rgb.shape[:2]
    px = np.ones((h, w, 4), dtype=np.float32)
    px[:, :, :3] = np.clip(rgb / 255, 0, 1)
    im = bpy.data.images.new(name, w, h, alpha=False)
    im.pixels.foreach_set(px.ravel())
    im.pack()
    return im


def surface(parent, material, verts, faces, uv=None):
    vs, fs, ms, uvs = groups.setdefault(parent, ([], [], [], []))
    n = len(vs)
    vs.extend(verts)
    fs.extend([tuple(i + n for i in f) for f in faces])
    ms.extend([material] * len(faces))
    uvs.extend(uv if uv else [(v[0], v[2]) for v in verts])


PLAID = .15                                        # metres per repeat of the check


def loft(parent, material, profile, n=24, warp=None, caps=True):
    vs = []; fs = []; uv = []
    for j, (z, x, y, w, d) in enumerate(profile):
        for i in range(n + 1):
            t = (2 * i / n - 1) * pi
            v = Vector((x + w * sin(t), y - d * cos(t), z))
            if warp:
                v = warp(v, t, j)
            vs.append(v)
            if material == "Shirt":                # whole repeats round each part
                count = 9 if parent.name == "Torso" else 3
                uv.append((t * count / (2 * pi) + .5, (z - (.29 if parent.name.startswith("elbow") else 0)) / PLAID))
            elif material == "Skin":
                uv.append((.83 + .15*t/pi, min(.082, max(.006, .01 + .065*(z-.55)/.080))))
            else:
                uv.append((t * .19, v.z))
            a = j * (n + 1) + i
            if i and j:
                fs.append((a - n - 2, a - n - 1, a, a - 1))
    if caps:
        fs.extend([tuple(range(n - 1, -1, -1)), tuple(range(len(vs) - n - 1, len(vs) - 1))])
    surface(parent, material, vs, fs, uv)


def oval(p, m, c, r, n=16, lo=-1.0, hi=1.0):
    """An ellipsoid, or the slice of it between the heights lo and hi (-1..1)."""
    a0, a1 = asin(max(-.9998, lo)), asin(min(.9998, hi))
    loft(p, m, [(c[2] + r[2] * sin(a), c[0], c[1], r[0] * cos(a), r[1] * cos(a))
                for a in [a0 + (a1 - a0) * i / 10 for i in range(11)]], n)


def cord(p, m, pts, radii, n=8, caps=True, closed=False):
    pts = [Vector(q) for q in pts]; vs = []; fs = []
    last = len(pts) - 1
    u = Vector((0, 1, 0))
    for j, v in enumerate(pts):
        ahead = pts[(j + 1) % len(pts)] if closed else pts[min(j + 1, last)]
        behind = pts[j - 1] if closed else pts[max(j - 1, 0)]
        tangent = (ahead - behind).normalized()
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
    if closed:
        fs.extend([(last * n + k, last * n + (k + 1) % n, (k + 1) % n, k) for k in range(n)])
    elif caps:
        fs.extend([tuple(reversed(range(n))), tuple(range(len(vs) - n, len(vs)))])
    surface(p, m, vs, fs)


def box(p, m, a, b, size=1.0):
    """Axis-aligned box with its own corners per face; UV in metres / size."""
    a, b = Vector(a), Vector(b)
    vs = []; fs = []; uv = []
    for axis in range(3):
        i, j = [k for k in range(3) if k != axis]
        for side in (a, b):
            k0 = len(vs)
            for s, t in ((0, 0), (1, 0), (1, 1), (0, 1)):
                v = Vector((0, 0, 0))
                v[axis] = side[axis]
                v[i] = b[i] if s else a[i]
                v[j] = b[j] if t else a[j]
                vs.append(v)
                uv.append((v[i] / size, v[j] / size))
            up = (axis == 1) != (side is b)
            fs.append((k0, k0 + 1, k0 + 2, k0 + 3) if up else (k0 + 3, k0 + 2, k0 + 1, k0))
    surface(p, m, vs, fs, uv)


def lerp_profile(rows, z):
    z = min(max(z, rows[0][0]), rows[-1][0])
    for (a, *lo), (b, *hi) in zip(rows, rows[1:]):
        if z <= b + 1e-6:
            f = (z - a) / (b - a) if b > a else 0
            return [l + (h - l) * f for l, h in zip(lo, hi)]


def write_meshes(turn, smooth=True):
    total = 0
    for parent, (vs, fs, ms, uvs) in groups.items():
        me = bpy.data.meshes.new(parent.name + "Geometry")
        me.from_pydata([(-v[0], -v[1], v[2]) if turn else tuple(v) for v in vs], [], fs)
        names = list(dict.fromkeys(ms))
        for name in names:
            me.materials.append(mats[name])
        uv = me.uv_layers.new()
        for poly, m in zip(me.polygons, ms):
            poly.material_index = names.index(m)
            poly.use_smooth = smooth
            for li in poly.loop_indices:
                uv.data[li].uv = uvs[me.loops[li].vertex_index]
        ob = bpy.data.objects.new(me.name, me)
        scene.collection.objects.link(ob)
        ob.parent = parent
        total += len(me.vertices)
    print("total verts", total)


def export(name):
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name), export_format="GLB", export_yup=True)
    print("Exported", name)


# ==================================================================== the man
SCALE = .99
Z0, TOP = -.022, .246
EYE_Z, NOSE_Z, MOUTH_Z = .122, .079, .050
EYE_X = .032

# z, half width, centre y, half depth. The last rows include the combed crown.
HEAD = [(-.022, .050, -.008, .053), (-.014, .058, -.010, .066),
        (.002, .064, -.013, .073), (.020, .068, -.014, .078),
        (.044, .073, -.011, .082), (.072, .077, -.006, .088),
        (.098, .078, -.002, .094), (.121, .077, .001, .097),
        (.143, .081, .002, .102), (.163, .082, .002, .104),
        (.181, .079, .003, .103), (.200, .073, .005, .100),
        (.215, .065, .006, .091), (.229, .051, .009, .075),
        (.240, .032, .009, .047), (.245, .015, .009, .022),
        (.246, .003, .009, .005)]


def flannel():
    """Navy and black check with red and white lines, brushed like fleece."""
    size = 512
    y, x = np.indices((size, size)) / size
    black, navy, blue = np.array([20, 20, 28]), np.array([33, 42, 78]), np.array([52, 74, 124])
    red, white = np.array([150, 30, 42]), np.array([198, 194, 196])

    def yarn(u):
        c = np.where((u < .42)[..., None], navy, black).astype(float)
        c = np.where(((u > .12) & (u < .24))[..., None], blue, c)
        for a, b, colour in [(.04, .058, white), (.30, .318, white), (.345, .385, red), (.60, .655, red),
                             (.70, .712, white), (.86, .90, red)]:
            c = np.where(((u >= a) & (u < b))[..., None], colour, c)
        return c
    twill = np.where((np.indices((size, size)).sum(0)) % 6 < 3, .62, .38)[..., None]
    rgb = yarn(x) * twill + yarn(y) * (1 - twill)
    g = np.random.default_rng(3)
    fluff = g.normal(0, 1, (size, size))
    fluff = (fluff + np.roll(fluff, 1, 0) + np.roll(fluff, 1, 1) + np.roll(fluff, 2, 0)) / 2
    return picture("MarianFlannel", rgb * (1 + .09 * fluff[..., None]) + 3)


# (x, height) in mm on the head -> (column, row) on the three-quarter portrait.
# Landmarks include both canthi, each ala, the moustache corners and the ears.
LANDMARKS = [
    (-70, 155, 91, 158), (-52, 181, 127, 124), (0, 196, 218, 112),
    (48, 181, 288, 135), (0, 237, 199, 57), (-45, 217, 134, 74),
    (-35, 141, 166, 189), (0, 140, 212, 196), (32, 140, 260, 205),
    (-48, 117, 137, 224), (-32, 122, 164, 217), (-15, 119, 191, 224),
    (16, 119, 235, 231), (32, 122, 258, 227), (48, 116, 281, 238),
    (-31, 103, 163, 246), (32, 104, 257, 255), (0, 121, 215, 222),
    (-19, 80, 183, 282), (0, 79, 220, 290), (0, 68, 217, 307),
    (19, 80, 243, 294), (-36, 44, 149, 336), (36, 44, 255, 346),
    (-18, 50, 179, 329), (0, 50, 205, 331), (18, 50, 231, 334),
    (-55, 33, 109, 342), (0, 11, 198, 388), (0, -18, 188, 417),
    (-73, 110, 89, 226), (-72, 53, 85, 314), (-60, 16, 98, 362),
]


def quarter_projection():
    """Correct a rotated orthographic camera with a thin-plate landmark fit."""
    def camera(x, y, z):
        x1 = .95*x - .312*y
        return (171 + 1450*x1 + 146*(z-EYE_Z), 218 - 1450*(z-EYE_Z) + 146*x1)

    src = []
    for x, z, _, _ in LANDMARKS:
        t = asin(x / (1000*dims(z/1000)[0]))
        src.append(camera(*face_pt(t, z/1000)))
    src = np.array(src) / 100
    def basis(points):
        r2 = ((points[:, None] - src)**2).sum(axis=2)
        return np.column_stack((r2*np.log(r2 + 1e-12), np.ones(len(points)), points))

    P = np.column_stack((np.ones(len(src)), src))
    A = np.vstack((basis(src), np.column_stack((P.T, np.zeros((3, 3))))))
    B = np.vstack((np.array(LANDMARKS)[:, 2:], np.zeros((3, 2))))
    coeff = np.linalg.solve(A, B)

    def project(pts):
        screen = np.column_stack(camera(*pts.T))
        return basis(screen/100) @ coeff
    return project


def hairline(a):
    # Sides and nape beyond the field of view of the cameras.
    return lerp_profile([(0, .195), (.86, .175), (1.14, .143), (1.30, .112),
                         (1.46, .127), (1.7, .116), (1.98, .075), (2.40, .044), (pi, .038)], a)[0]


def skin_base():
    """Procedural skin for the unseen sides and the neck below the photographs."""
    v, u = np.indices((1024, 2048), dtype=np.float32) / np.float32([1023, 2047])[:, None, None]
    rng = np.random.default_rng(39)
    grain = rng.normal(0, .027, u.shape)
    for size, amplitude in [(15, .026), (47, .016), (135, .019)]:
        grain += amplitude*np.sin(size*u*6*pi + 2.7*np.sin(size*v*2*pi))*np.cos(size*v*4*pi+np.sin(size*u*2*pi))
    # The strip to the right of the ear wraps behind the collar. Two shallow folds
    # curve down at the front. Shade the upper neck under the jaw.
    t = (u-.83)*pi/.15
    h = (v-.01)/.065
    front = .5+.5*np.cos(t)
    fold = h - .30 + .18*front + .018*np.sin(5*t)
    shade = .935 - .18*front*np.exp(-((h-.69)/.23)**2)
    for line in (fold, fold-.16):
        shade += .028*np.exp(-((line-.04)/.034)**2) - .069*np.exp(-(line/.026)**2)
    tone = np.where(v < .09, shade, 1.) + grain
    return picture("SkinBase", tone[..., None]*np.float32([178, 139, 120]))


def portrait_skin():
    """Bake the two photo UV sets once. Godot only needs the resulting albedo."""
    front = bpy.data.images.load(os.path.join(ROOT, "textures", "marian_portrait.png"))
    quarter = bpy.data.images.load(os.path.join(ROOT, "textures", "marian_quarter.png"))
    target = bpy.data.images.new("MarianSkin", 2048, 1024, alpha=False)
    mesh = bpy.data.meshes.new("Atlas")
    obj = bpy.data.objects.new("Atlas", mesh)
    scene.collection.objects.link(obj)
    n, m = 224, 144
    verts = [(i/n, j/m, 0) for j in range(m+1) for i in range(n+1)]
    mesh.from_pydata(verts, [], [(k, k+1, k+n+2, k+n+1)
                                for j in range(m) for i in range(n) for k in [j*(n+1)+i]])
    # Reserve the lowest strip of the UV map for the ear.
    xyz, front_px, hair_px, masks = [], [], [], []
    for u, v, _ in verts:
        t = (u-.5)*2*pi
        a = abs(t)
        z = Z0 + (TOP-Z0)*(v-.10)/.90
        x, y, _ = face_pt(t, z)
        # Camera one is almost frontal with the nose slightly right of centre.
        front_px.append((153 - 61*y + 1045*x, 157 + 1050*(EYE_Z-z) - 7*fade((.006-z)/.023)))
        # Use the visible temple on both sides beyond the far cheek.
        xyz.append((-x if t > .77 else x, y, z))
        oblique = 1 - fade((t-.38)/.32) + fade((t-.84)/.36)
        if t > 0:
            # Switch cameras beside the nose where the bridge hides the far ala.
            nose = fade((z-.057)/.014)*fade((.116-z)/.025)*fade((.36-t)/.10)
            oblique *= 1 - nose*fade(t/.18)
            # Do not mirror the mark on his cheek.
            oblique *= 1 - fade((t-.86)/.20)*fade((.087-z)/.025)
        edge = fade((1.57-a)/.33) * fade((.243-z)/.020) * fade((z+.021)/.007)
        if t > .8 and z < .087:
            edge *= 1 - fade((t-1.10)/.32)*fade((.087-z)/.025)
        hair = fade((z - hairline(a) + .004 + .002*sin(t*34))/.010)
        # Anisotropic noise follows the sweep behind the ears and down to the nape.
        flow = z + .057*a + .012*sin(3*a + 12*z) + .002*cos(9*a - 61*z)
        hair_px.append((12*t + 52*z, 1250*flow + .5*sin(33*t + 193*z)))
        masks.append((oblique, edge, hair))
    quarter_px = quarter_projection()(np.array(xyz))
    # Stay inside the silhouette, particularly at the fine hairs against the trees.
    outline = [(42, 190), (49, 142), (60, 115), (82, 86), (103, 70),
               (135, 63), (182, 57), (220, 73), (320, 73), (370, 86), (420, 144)]
    # Project the rounded underside of the jaw into the strip above each collar.
    jaw = [(155, 298), (185, 293), (201, 285), (219, 271), (230, 250)]
    jaw_oblique = [(180, 424), (210, 419), (231, 406), (250, 384), (275, 350)]
    for k, (u, v, _) in enumerate(verts):
        col, row = quarter_px[k]
        fx, fy = front_px[k]
        angle, coverage, silver = masks[k]
        under = fade((.245-v)/.13)
        col -= max(0, col-175)*under*.53
        fx -= max(0, fx-155)*under*.37
        fy = min(fy, lerp_profile(jaw, fx)[0]-7)
        row = min(row, lerp_profile(jaw_oblique, col)[0]-10)
        front_px[k] = (fx, fy)
        quarter_px[k] = (col, row)
        side = fade((col - lerp_profile(outline, row)[0] - 3)/12)
        coverage *= (1-angle + side*angle)*fade((v-.105)/.05)
        masks[k] = (angle, coverage, silver)
        if v < .09 and u > .65:
            masks[k] = (0, 0, 0)
        elif v < .09:
            quarter_px[k] = (60 + (u-.5)*100, 237 - (v-.045)*1480)
            masks[k] = (1, 1, 0)

    loops = np.array([l.vertex_index for l in mesh.loops])
    for name, points, source in [("Skin", np.array(verts)[:, :2], None), ("Front", front_px, front),
                                 ("Quarter", quarter_px, quarter), ("Hair", np.array(hair_px), None)]:
        uv = mesh.uv_layers.new(name=name)
        if source:
            points = np.array(points)/source.size
            points[:, 1] = 1 - points[:, 1]
        uv.data.foreach_set("uv", np.asarray(points[loops], dtype=np.float32).ravel())
    mesh.uv_layers.active_index = 0
    for name, values in zip(("Angle", "Coverage", "Silver"), zip(*masks)):
        attr = mesh.attributes.new(name, "FLOAT", "POINT")
        attr.data.foreach_set("value", np.array(values, dtype=np.float32))

    material = bpy.data.materials.new("Projection")
    mesh.materials.append(material)
    tree = material.node_tree
    new, link = tree.nodes.new, tree.links.new

    def sample(name, image, tint):
        uv = new("ShaderNodeUVMap")
        uv.uv_map = name
        tex = new("ShaderNodeTexImage")
        tex.image = image
        link(uv.outputs[0], tex.inputs[0])
        color = new("ShaderNodeVectorMath")
        color.operation = "MULTIPLY"
        color.inputs[1].default_value = tint
        link(tex.outputs[0], color.inputs[0])
        return color.outputs[0]

    def mix(name, first, second):
        weight = new("ShaderNodeAttribute")
        weight.attribute_name = name
        blend = new("ShaderNodeMixRGB")
        link(weight.outputs["Fac"], blend.inputs[0])
        link(first, blend.inputs[1])
        link(second, blend.inputs[2])
        return blend.outputs[0]

    face = mix("Angle", sample("Front", front, (.90, .82, .76)),
               sample("Quarter", quarter, (.88, .80, .75)))
    skin = sample("Skin", skin_base(), (1, 1, 1))
    hair_uv = new("ShaderNodeUVMap")
    hair_uv.uv_map = "Hair"
    noise = new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 1
    noise.inputs["Detail"].default_value = 3
    link(hair_uv.outputs[0], noise.inputs[0])
    silver = new("ShaderNodeValToRGB")
    silver.color_ramp.elements[0].position = .27
    silver.color_ramp.elements[0].color = (.102, .106, .11, 1)
    silver.color_ramp.elements[1].position = .78
    silver.color_ramp.elements[1].color = (.49, .53, .58, 1)
    link(noise.outputs["Fac"], silver.inputs[0])
    scalp = mix("Silver", skin, silver.outputs[0])
    emit = new("ShaderNodeEmission")
    link(mix("Coverage", scalp, face), emit.inputs[0])
    link(emit.outputs[0], tree.nodes.get("Material Output").inputs[0])
    dest = new("ShaderNodeTexImage")
    dest.image = target
    tree.nodes.active = dest
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 1
    bpy.ops.object.bake(type="EMIT", margin=0, uv_layer="Skin")
    target.pack()
    bpy.data.objects.remove(obj, do_unlink=True)
    return target


def smooth_head():
    """HEAD on a fine grid with the corners between its rows rounded off."""
    zs = np.linspace(Z0, TOP, 240)
    cols = [np.interp(zs, [r[0] for r in HEAD], [r[k] for r in HEAD]) for k in (1, 2, 3)]
    kernel = np.hanning(25); kernel /= kernel.sum()
    for k, c in enumerate(cols):
        soft = np.convolve(np.pad(c, 12, mode="reflect", reflect_type="odd"), kernel, "valid")
        fade = np.clip((TOP - zs) / .012, 0, 1)                 # keep the closed crown
        cols[k] = soft * fade + c * (1 - fade)
    return zs, cols


HEAD_Z, HEAD_COLS = smooth_head()


def dims(z):
    return [float(np.interp(z, HEAD_Z, c)) for c in HEAD_COLS]


def fade(a):
    a = min(1., max(0., a))
    return a*a*(3-2*a)


def face_pt(t, z):
    """Sculpt in metres. The eyes, alae, moustache and chin have real depth in profile."""
    w, yc, d = dims(z)
    x, y = w * sin(t), yc - d * cos(t)

    def bump(xc, zc, a, h):
        return exp(-((abs(x) - xc) / a) ** 2 - ((z - zc) / h) ** 2)
    if cos(t) > 0:
        # Broad face, flatter in front than an ellipse.
        y -= .018 * sin(t)**2 * cos(t) * fade((.225-z)/.050)
        brow = EYE_Z + .017 - .18 * (abs(x) - .025)
        lid = EYE_Z - 20 * (abs(x) - EYE_X)**2
        wing = .023 + .42 * (NOSE_Z - z)
        y += cos(t) * (
            .0045 * bump(EYE_X, EYE_Z, .021, .014)                    # eye socket
            - .0038 * bump(EYE_X, lid, .013, .006)
            - .0037 * bump(.026, brow, .024, .009)
            - .0027 * bump(EYE_X, EYE_Z - .013, .017, .006)
            - .014 * bump(0, .106, .0095, .026)                     # nose bridge
            - .023 * bump(0, NOSE_Z - .001, .014, .0145)
            - .010 * bump(.0145, NOSE_Z + .001, .0075, .008)
            + .0025 * bump(.010, NOSE_Z - .007, .005, .003)
            - .009 * bump(.048, .090, .024, .020)                  # cheeks
            - .006 * bump(.052, .043, .020, .026)
            + .0027 * bump(wing, .059, .004, .022)                 # smile creases
            - .009 * bump(.009, .061, .025, .013)                  # moustache
            - .004 * bump(.030, .055, .008, .015)
            - .004 * bump(0, .044, .019, .005)
            + .002 * bump(0, .036, .020, .004)
            - .009 * bump(0, .020, .030, .018)                    # chin
            + .0013 * bump(0, .003, .036, .007)
            - .003 * bump(0, -.006, .043, .011))
    return Vector((x, y, z))


def head_point(t, z):
    p = face_pt(t, z)
    fringe = fade((z - hairline(abs(t)) + .005)/.014)
    if fringe:
        # Break up the silhouette at the parting and above the temples.
        volume = (.0026 + .0013*sin(6*t + 59*z) + .0007*sin(13*t - 91*z)
                  + .00045*sin(27*t + 130*z))
        p += (p - Vector((0, .003, .127))).normalized() * (volume*fringe*fade((TOP-z)/.008))
    return p


def swept_hair(head):
    """Tapered flyaways follow the surface, including the comb-over above the forehead."""
    rng = random.Random(54)
    for name, color in [("Ash", (.22, .235, .25)), ("Silver", (.41, .465, .52))]:
        mat(name, color, .68)
    for k in range(1650):
        top = k < 460
        if top:
            t = rng.uniform(-1.35, 1.0)
            z = rng.uniform(.199, .243)
            dt = rng.uniform(.18, .49)
            dz = -.005 - .012*t + rng.uniform(-.003, .003)
        else:
            t = rng.choice((-1, 1))*rng.uniform(1, pi)
            z = rng.uniform(hairline(abs(t))+.004, .234)
            dt = math.copysign(rng.uniform(.09, .27), t)
            dz = rng.uniform(-.024, -.009)
        width = rng.uniform(.00010, .00031)
        lift = rng.uniform(.0005, .0027)
        vs = []
        for j in range(5):
            f = j/4
            angle = t + dt*f
            h = z + dz*f + (.0018 if top else .0012)*sin(pi*f)
            if h >= TOP or h < hairline(abs(angle))-.005:
                break
            p = head_point(angle, h)
            normal = (p - Vector((0, .005, .122))).normalized()
            p += normal * (lift*sin(pi*f) - .0004)
            tangent = Vector((dt*.073*cos(angle), dt*.09*sin(angle), dz))
            across = normal.cross(tangent).normalized()*width*(1-.96*f)
            vs.extend((p-across, p+across))
        if len(vs) >= 6:
            fs = [(i, i+2, i+3, i+1) for i in range(0, len(vs)-2, 2)]
            surface(head, rng.choice(("Silver", "Ash")), vs, fs)


def build_face(head):
    """Split the lip line for speech. Jaw motion tapers into the cheeks and neck."""
    n = 152
    lower = np.linspace(Z0, MOUTH_Z, 37)
    upper = np.linspace(MOUTH_Z, TOP, 99)
    seam = len(lower)
    rows = [*lower, *upper]
    vs, fs, uv, motion = [], [], [], []
    gap = []
    for j, z in enumerate(rows):
        for i in range(n+1):
            q = 2*i/n - 1
            t = pi * (.38*q + .62*q**3)
            x, y, h = head_point(t, z)
            a = abs(x)
            dz = 0
            if abs(t) < 1.4:
                # The closed lips have a slight downturn at the corners.
                lip = max(0, 1 - (a/.024)**2)**1.45
                h -= .0016 * (1-lip) * exp(-((z-MOUTH_Z)/.008)**2 - (x/.032)**4)
                if z == MOUTH_Z:
                    h += (.00016 if j >= seam else -.00016)*lip
                if j < seam:
                    chin = .008 * exp(-(x/.038)**2 - ((z-.023)/.025)**2)
                    dz = -chin - (.011*lip-chin)*exp(-((z-MOUTH_Z)/.016)**2)
                else:
                    dz = .0018 * lip * exp(-((z-MOUTH_Z)/.010)**2)
            vs.append((x, y, h))
            motion.append(dz)
            uv.append((t/(2*pi)+.5, .10+.90*(h-Z0)/(TOP-Z0)))
            if i and j:
                a = len(vs)-1
                face = (a-n-2, a-n-1, a, a-1)
                if j == seam:
                    if abs(t) < .41:
                        gap.append(face)
                else:
                    fs.append(face)
    fs.append(tuple(range(n-1, -1, -1)))
    fs.append(tuple(range(len(vs)-n-1, len(vs)-1)))
    surface(head, "Skin", vs, fs, uv)
    _, polygons, materials, _ = groups[head]
    polygons.extend(gap)
    materials.extend(["Inside"] * len(gap))
    return motion


def ears(head):
    """The visible ear from the second picture, mirrored for the opposite side."""
    for side in (-1, 1):
        vs, fs, uv = [], [], []
        for j in range(29):
            h = j/14 - 1
            for i in range(41):
                a = i*pi/20
                r = (1 - .997*h*h)**.48
                w = r*cos(a)
                relief = .009*r*sin(a)
                if relief > 0:
                    relief -= .003*exp(-((w+.25)/.44)**2 - (h/.55)**2)
                    relief += .003*exp(-((w-.18)/.21)**2 - ((h-.16)/.44)**2)
                    relief += .004*exp(-((w*w+h*h-.73)/.18)**2)*fade((h+.62)/.28)
                vs.append((side*(.0775+.004*h+.006*w+.94*relief),
                           .002+.005*h+.015*w-.58*relief, .099+.036*h))
                uv.append((.5-(12*w+1.5*h-2)/100, .045+50*h/1480))
                if i and j:
                    k = len(vs)-1
                    face = (k-42, k-41, k, k-1)
                    fs.append(face[::-1] if side > 0 else face)
        surface(head, "Skin", vs, fs, uv)


def build_man():
    start()
    base = node("MarianModel", (0, 0, 0))
    body = node("Torso", (0, 0, .93), base)
    head = node("Head", (0, -.02, .6), body)

    for n, c, r in [("Hand", (.52, .30, .22), .6), ("Inside", (.031, .008, .008), .85),
                    ("Tee", (.02, .042, .028), .9), ("Seam", (.02, .02, .035), .85),
                    ("Button", (.035, .04, .06), .3), ("Trousers", (.028, .03, .029), .9), ("Strap", (.025, .015, .01), .6),
                    ("Nails", (.52, .37, .30), .4), ("Dial", (.6, .58, .5), .2)]:
        mat(n, c, r)
    mat("Gold", (.62, .44, .16), .28, 1.0)
    mat("Leather", (.050, .030, .019), .5); mat("Sole", (.018, .017, .016), .85); mat("Lace", (.03, .02, .014), .8)
    mat("RakeWood", (.36, .235, .125), .62); mat("RakeSteel", (.13, .115, .10), .5, .75)
    mat("Skin", (1, 1, 1), .78, image=portrait_skin())
    mat("Shirt", (1, 1, 1), .92, image=flannel())

    # ---------------------------------------------------------------- torso
    def cloth(v, t, j):
        v.y += .003 * sin(t * 7 + j * .8)
        v.x += .002 * sin(t * 5 + j * 1.3)
        v.z += .004 * cos(t * 3 + j * .5)
        return v
    torso = [(-.25, 0, .222, .172), (-.2, -.004, .229, .182), (-.12, -.014, .237, .196), (-.03, -.024, .24, .206),
             (.06, -.026, .238, .206), (.14, -.018, .23, .192), (.22, -.008, .223, .171), (.31, 0, .221, .154),
             (.38, .006, .226, .144), (.44, .01, .227, .131), (.48, .012, .214, .116), (.515, .01, .178, .101),
             (.545, .006, .12, .087), (.565, .004, .088, .078)]
    loft(body, "Shirt", [(z, 0, y, w, d) for z, y, w, d in torso], 64, cloth)

    def on_torso(x, z, off):
        y, w, d = lerp_profile(torso, z)
        t = asin(max(-.99, min(.99, x / w)))
        return Vector((w * sin(t), y - d * cos(t), z)) + Vector((sin(t) / w, -cos(t) / d, 0)).normalized() * off

    def patch(pts, material, faces):
        surface(body, material, pts, faces, [(asin(max(-1, min(1, v.x / .23))) * 9 / (2 * pi) + .5, v.z / PLAID) for v in pts])
    # green T-shirt in the open neck
    tee = []; tf = []
    for j in range(7):
        z = .435 + .125 * j / 6
        half = .006 + .056 * j / 6
        for i in range(7):
            tee.append(on_torso(half * (i / 3 - 1), z, .0055))
            if i and j:
                a = j * 7 + i
                tf.append((a - 8, a - 7, a, a - 1))
    surface(body, "Tee", tee, tf)
    # button band below it, with the edge standing off a little
    rows = [-.24 + .67 * k / 16 for k in range(17)]
    band = [on_torso(sx * .017, z, .007) for z in rows for sx in (-1, 1)]
    patch(band, "Shirt", [(2 * k, 2 * k + 1, 2 * k + 3, 2 * k + 2) for k in range(16)])
    for sx in (-1, 1):
        cord(body, "Seam", [on_torso(sx * .017, z, .007) for z in rows], [.0015] * 17, 5)
    for k in range(6):
        oval(body, "Button", on_torso(0, -.2 + k * .115, .009), (.0062, .003, .0062), 12)
    # breast pockets with buttoned flaps
    for s in (-1, 1):
        for z0, z1, off in ((.19, .315, .006), (.285, .325, .010)):
            pv = []; pf = []
            for j in range(5):
                for i in range(6):
                    x = s * (.052 + .105 * i / 5)
                    droop = .012 * (1 - abs(i / 2.5 - 1)) if j == 0 else 0
                    pv.append(on_torso(x, z0 + (z1 - z0) * j / 4 - droop, off))
                    if i and j:
                        a = j * 6 + i
                        pf.append((a - 7, a - 6, a, a - 1))
            patch(pv, "Shirt", pf)
            rim = pv[:6] + [pv[k * 6 + 5] for k in range(1, 5)] + pv[-2:-7:-1] + [pv[k * 6] for k in range(3, 0, -1)]
            cord(body, "Seam", rim, [.0013] * len(rim), 5, closed=True)
        oval(body, "Button", on_torso(s * .1045, .288, .013), (.0058, .003, .0058), 12)
    # neck and collar
    # The neck telescopes inside the lower jaw when he looks up at the window.
    loft(body, "Skin", [(.5, 0, -.002, .075, .07), (.56, 0, -.012, .070, .067),
                        (.573, 0, -.017, .069, .071), (.581, 0, -.019, .068, .072),
                        (.595, 0, -.022, .068, .074), (.61, 0, -.022, .067, .075),
                        (.627, 0, -.023, .064, .073), (.645, 0, -.023, .062, .069)], 48)
    ring = []; cf = []
    M = 24
    for j, (z, grow) in enumerate([(.535, .014), (.572, .012), (.585, .017), (.556, .030)]):
        for i in range(M + 1):
            t = .55 + (2 * pi - 1.1) * i / M                     # open at the throat
            ring.append(Vector(((.072 + grow) * sin(t), -.004 - (.068 + grow) * cos(t), z - .012 * max(0, cos(t)))))
            if i and j:
                a = j * (M + 1) + i
                cf.append((a - M - 2, a - M - 1, a, a - 1))
    surface(body, "Shirt", ring, cf, [(k % (M + 1) / M * 3, v.z / PLAID) for k, v in enumerate(ring)])
    for s in (-1, 1):                                            # collar points, spread wide
        a = Vector((s * .047, -.077, .565)); b = on_torso(s * .078, .452, .012)
        c = on_torso(s * .122, .505, .014); d = Vector((s * .088, -.048, .574))
        patch([a, b, c, d], "Shirt", [(0, 1, 2, 3) if s > 0 else (3, 2, 1, 0)])
        cord(body, "Seam", [a, b, c, d], [.0018] * 4, 5)

    # ---------------------------------------------------------------- head
    motion = build_face(head)
    details = node("Details", (0, 0, 0), head)
    ears(details)
    swept_hair(details)

    # ---------------------------------------------------------------- arms
    for s in (-1, 1):
        side = "r" if s < 0 else "l"
        arm = node("shoulder_" + side, (s * .212, 0, .442), body)
        elbow = node("elbow_" + side, (s * .03, .004, -.285), arm)
        loft(arm, "Shirt", [(z, s * x, y, w, d) for z, x, y, w, d in [
            (-.315, .03, .004, .056, .058), (-.285, .03, .004, .066, .068), (-.24, .028, .003, .067, .07),
            (-.18, .024, .003, .068, .072), (-.08, .014, 0, .074, .08), (0, .002, 0, .075, .085),
            (.045, -.008, 0, .06, .067), (.066, -.018, 0, .028, .036)]], 24, cloth)
        loft(elbow, "Shirt", [(z, 0, 0, w, w * 1.05) for z, w in [
            (-.232, .046), (-.2, .053), (-.16, .057), (-.12, .058), (-.07, .062), (-.03, .062), (.02, .057)]], 24, cloth)
        loft(elbow, "Shirt", [(-.262, 0, 0, .040, .043), (-.228, 0, 0, .042, .045)], 24)
        loft(elbow, "Hand", [(-.30, 0, 0, .028, .035), (-.25, 0, 0, .029, .036)], 18)
        hand = node("open_r", (0, 0, 0), elbow) if s < 0 else elbow
        if s < 0:                                                # the hand that closes round the rake
            fist = node("fist_r", (0, 0, 0), elbow)
            oval(fist, "Hand", (0, -.001, -.322), (.026, .043, .050))
            for k in range(4):
                y = (k - 1.5) * .0195
                curl = [(-s * (-.030 + .0245 * cos(a)), y + .002 * abs(k - 1.5), -.362 + .0245 * sin(a)) for a in
                        [math.radians(d) for d in (28, -12, -50, -85, -120, -155, -190, -218)]]
                cord(fist, "Hand", [(-q[0], q[1], q[2]) for q in curl], [.0122, .0122, .0116, .0108, .0104, .0100, .0094, .0080])
            cord(fist, "Hand", [(0, -.024, -.305), (-s * .020, -.040, -.330), (-s * .042, -.040, -.345), (-s * .058, -.030, -.356)],
                 [.0175, .0150, .0118, .0088])
        oval(hand, "Hand", (0, -.002, -.325), (.027, .043, .058))
        for k in range(4):
            y = (k - 1.5) * .0195
            tip = (-s * .018, y - .004, -.424 + .009 * abs(k - 1.5))
            cord(hand, "Hand", [(0, y, -.35), (-s * .003, y, -.392), tip], [.0122, .0104, .0078])
            cord(hand, "Nails", [tip, (tip[0] - s * .002, tip[1], tip[2] - .004)], [.0064, .005], 6)
        cord(hand, "Hand", [(0, -.026, -.31), (-s * .017, -.05, -.336), (-s * .029, -.054, -.364)], [.0175, .0145, .01])
        if s > 0:                                                # gold watch on the left wrist
            loft(elbow, "Strap", [(-.286, 0, 0, .031, .038), (-.268, 0, 0, .0315, .0385)], 24)
            cord(elbow, "Gold", [(.029, 0, -.277), (.0365, 0, -.277)], [.0165, .0155], 20)
            cord(elbow, "Dial", [(.0366, 0, -.277), (.0372, 0, -.277)], [.0132, .0132], 20)

    # ---------------------------------------------------------------- legs
    def creased(amount, at, reach):
        """Folds of heavy cotton, deepest at the height `at`."""
        def warp(v, t, j):
            k = amount * exp(-((v.z - at) / reach) ** 2) + .0012
            v.x += k * sin(5 * t + 90 * v.z) * sin(t)
            v.y -= k * sin(5 * t + 90 * v.z + .7) * cos(t)
            return v
        return warp
    loft(base, "Trousers", [(.775, 0, -.004, .060, .060), (.80, 0, -.006, .125, .110), (.84, 0, -.010, .178, .145),
                            (.90, 0, -.012, .190, .155), (.96, 0, -.010, .185, .150)], 40)
    for s in (-1, 1):
        side = "r" if s < 0 else "l"
        hip = node("hip_" + side, (s * .094, 0, .885), base)
        knee = node("knee_" + side, (s * .004, 0, -.415), hip)
        foot = node("foot_" + side, (0, .006, -.385), knee)
        loft(hip, "Trousers", [(z, s * x, y, w, d) for z, x, y, w, d in [
            (-.470, .004, .000, .058, .060), (-.440, .004, .000, .068, .070), (-.415, .004, -.002, .072, .075), (-.36, .004, -.003, .075, .079),
            (-.27, .003, -.004, .082, .090), (-.16, .001, -.004, .090, .104), (-.06, -.002, -.004, .096, .116), (.0, -.004, -.004, .094, .118),
            (.04, -.006, -.004, .078, .098), (.065, -.008, -.004, .040, .052)]], 28, creased(.006, -.40, .07))
        loft(knee, "Trousers", [(z, 0, y, w, d) for z, y, w, d in [
            (-.368, .010, .066, .078), (-.352, .008, .069, .081), (-.325, .008, .064, .074), (-.26, .010, .065, .075), (-.18, .012, .068, .078),
            (-.10, .009, .070, .078), (-.03, .002, .070, .073), (.02, .0, .066, .067), (.05, .0, .045, .046)]], 28, creased(.008, -.325, .06))
        # shoes: laced leather with a rubber sole
        last = lambda v, t, j: Vector((v.x * (1 + .10 * cos(t) - .16 * max(0, -cos(t))) + s * .006 * cos(t), v.y, v.z))
        loft(foot, "Sole", [(-.0850, 0, -.052, .046, .138), (-.0830, 0, -.052, .0485, .1405), (-.0640, 0, -.052, .0490, .1410), (-.0620, 0, -.052, .047, .139)], 36, last)
        loft(foot, "Leather", [(-.0620, 0, -.051, .0455, .1345), (-.050, 0, -.050, .0475, .1350), (-.036, 0, -.044, .0465, .1260), (-.022, 0, -.030, .0435, .1050),
                               (-.008, 0, -.012, .0405, .0810), (.010, 0, .002, .0385, .0620), (.034, 0, .008, .0375, .0520), (.058, 0, .008, .036, .049)], 36, last)
        for k in range(4):
            y = -.108 + .020 * k; z = -.0205 + .0125 * k
            cord(foot, "Lace", [(-.021, y + .004, z - .006), (-.010, y - .001, z + .0015), (.010, y + .001, z + .0015), (.021, y - .004, z - .006)], [.0021] * 4, 6)

    # ---------------------------------------------------------------- the rake he leans on
    rake = node("Rake", (0, 0, 0), base)
    R = 1.40                                                      # length of the handle
    cord(rake, "RakeWood", [(.0025 * sin(9 * z), .003 * sin(5 * z + 1), z) for z in [R * k / 14 for k in range(15)]],
         [.0118 + .0022 * sin(pi * k / 14) + (.001 if k in (0, 14) else 0) for k in range(15)], 14)
    y0 = .003 * sin(5 * R + 1)
    cord(rake, "RakeSteel", [(0, y0, R - .075), (0, y0, R - .07), (0, y0, R + .004), (0, y0, R + .03), (0, y0, R + .052)], [.0150, .0155, .0145, .0085, .0075], 14)
    cord(rake, "RakeSteel", [(x, y0 - .002, R + .055) for x in (-.180, -.178, .178, .180)], [.0060, .0078, .0078, .0060], 8)
    for sx in (-1, 1):                                            # stays from the socket to the bar
        cord(rake, "RakeSteel", [(sx * .008, y0, R - .01), (sx * .045, y0, R + .022), (sx * .085, y0, R + .052)], [.0042] * 3, 6)
    for k in range(12):
        x = -.170 + .340 * k / 11
        b = .002 * sin(k * 5.1)
        cord(rake, "RakeSteel", [(x, y0, R + .055), (x, y0 - .018, R + .061), (x + b, y0 - .045, R + .058), (x + 1.5 * b, y0 - .074, R + .044)],
             [.0046, .0044, .0036, .0016], 6)

    for ob in list(scene.objects):
        if ob.type == "EMPTY" and ob is not base:
            ob.location = (-ob.location.x, -ob.location.y, ob.location.z)
    base.scale = (SCALE, SCALE, SCALE)
    write_meshes(True)
    face = next(c for c in head.children if c.type == "MESH")
    face.name = "Mouth"
    face.shape_key_add(name="Basis")
    speak = face.shape_key_add(name="Speak")
    speak.value = 0
    for k, dz in enumerate(motion):
        speak.data[k].co.z += dz
        speak.data[k].co.y += .24 * dz
    export("marian.glb")


# ==================================================================== the kitchen behind the window
# Godot metres. The wall is x -7.0 (outside) to -6.78; the opening z -2.35..-1.4, y 1.5..2.8.
KX0, KX1 = -6.778, -3.9
KZ0, KZ1 = -3.7, -.62
KY0, KY1 = .69, 3.12
WZ0, WZ1, WY0, WY1 = -2.35, -1.4, 1.5, 2.8


def g(x, y, z):
    return Vector((x, -z, y))


def tiles():
    """Beige marbled wall tiles, 5 x 4 on one metre."""
    size = 1024
    rgb = np.zeros((size, size, 3))
    r = np.random.default_rng(5)
    v, u = np.indices((size, size)) / size
    grout = np.zeros((size, size), bool)
    for j in range(4):
        for i in range(5):
            inside = (u * 5 >= i) & (u * 5 < i + 1) & (v * 4 >= j) & (v * 4 < j + 1)
            a, b, c, d = r.uniform(0, 6.28, 4)
            marble = np.sin(u * 23 + 5 * np.sin(v * 17 + a) + b) * np.sin(v * 19 + 4 * np.sin(u * 21 + c) + d)
            tone = np.array([196, 172, 146]) * (1 + r.uniform(-.03, .03))
            rgb[inside] = (tone * (1 + .07 * marble[..., None]))[inside]
    fu, fv = (u * 5) % 1, (v * 4) % 1
    grout |= (fu < .022) | (fv < .018)
    rgb[grout] = [120, 104, 88]
    return picture("KuchniaKafle", rgb)


def border():
    """The strip with a scroll pattern above the tiles, one 25 cm piece."""
    w, h = 512, 192
    v, u = np.indices((h, w)).astype(float)
    x, y = u / h, v / h                                        # square units, x to 2.67
    rgb = np.ones((h, w, 3)) * np.array([208, 176, 146])
    relief = np.zeros((h, w))
    for cx, cy, turn in [(.62, .5, 1), (2.04, .5, -1)]:
        dx, dy = (x - cx) * turn, y - cy
        rad, ang = np.hypot(dx, dy), np.arctan2(dy, dx)
        spiral = np.cos(ang - rad * 22) > .35
        relief = np.maximum(relief, np.where((rad < .29) & spiral, 1.0, 0))
    wave = np.abs(y - .5 - .22 * np.sin((x - 1.33) * 4.2)) < .045
    relief = np.maximum(relief, np.where(wave & (np.abs(x - 1.33) < .5), 1.0, 0))
    edge = (y < .1) | (y > .9)
    rgb[relief > 0] = [168, 118, 92]
    rgb[edge] = [186, 142, 112]
    rgb[(u < 5)] = [120, 104, 88]
    return picture("KuchniaSzlak", rgb)


def quad(p, m, pts, uv):
    surface(p, m, pts, [(0, 1, 2, 3)], uv)


def build_kitchen():
    start()
    room = node("Kuchnia", (0, 0, 0))
    mat("Tiles", (1, 1, 1), .35, image=tiles())
    mat("Border", (1, 1, 1), .4, image=border())
    for n, c, r in [("Paint", (.44, .38, .28), .95), ("Ceiling", (.42, .40, .36), .95), ("Floor", (.13, .075, .045), .6),
                    ("Wood", (.20, .105, .05), .6), ("White", (.50, .49, .46), .45), ("Dark", (.02, .018, .016), .7),
                    ("Worktop", (.16, .13, .11), .4), ("Steel", (.4, .4, .4), .3), ("Red", (.35, .04, .03), .5)]:
        mat(n, c, r)
    mat("Shade", (.62, .48, .28), .7)

    def wall(a, b, y0, y1, m, piece=1.0, high=None):
        """Upright wall from a to b (x, z pairs)."""
        length = math.hypot(b[0] - a[0], b[1] - a[1])
        quad(room, m, [g(a[0], y0, a[1]), g(b[0], y0, b[1]), g(b[0], y1, b[1]), g(a[0], y1, a[1])],
             [(0, y0 / piece if high is None else 0), (length / piece, y0 / piece if high is None else 0),
              (length / piece, y1 / piece if high is None else 1), (0, y1 / piece if high is None else 1)])

    T, B = 2.19, 2.285                                        # tiles up to T, then the strip to B
    for a, b in [((KX1, KZ0), (KX1, KZ1)), ((KX0, KZ0), (KX1, KZ0)), ((KX0, KZ1), (KX1, KZ1))]:
        wall(a, b, KY0, T, "Tiles")
        wall(a, b, T, B, "Border", .25, 1)
        wall(a, b, B, KY1, "Paint")
    # inside of the outer wall round the window
    wall((KX0, KZ0), (KX0, WZ0), KY0, KY1, "Paint")
    wall((KX0, WZ1), (KX0, KZ1), KY0, KY1, "Paint")
    wall((KX0, WZ0), (KX0, WZ1), KY0, WY0, "Paint")
    wall((KX0, WZ0), (KX0, WZ1), WY1, KY1, "Paint")
    for y, m in ((KY0, "Floor"), (KY1, "Ceiling")):
        quad(room, m, [g(KX0, y, KZ0), g(KX1, y, KZ0), g(KX1, y, KZ1), g(KX0, y, KZ1)],
             [(0, 0), (3, 0), (3, 3), (0, 3)])

    def block(m, a, b):
        p, q = g(*a), g(*b)
        box(room, m, [min(p[k], q[k]) for k in range(3)], [max(p[k], q[k]) for k in range(3)])
    # the fridge he looks into, wall cupboards, worktop
    block("White", (-4.55, KY0, -3.68), (-3.92, 2.45, -3.05))
    block("Dark", (-4.556, 1.78, -3.66), (-4.553, 1.79, -3.07))
    block("Steel", (-4.585, 1.35, -3.14), (-4.556, 1.72, -3.12))
    block("Steel", (-4.585, 1.85, -3.14), (-4.556, 2.1, -3.12))
    block("Red", (-4.559, 2.18, -3.5), (-4.553, 2.25, -3.42))
    block("Wood", (-4.5, KY0, -3.0), (-3.92, 1.5, -.64))
    block("Worktop", (-4.54, 1.5, -3.02), (-3.92, 1.54, -.62))
    for k in range(4):
        z = -2.98 + k * .585
        block("Wood", (-4.3, 2.3, z + .01), (-3.92, 2.95, z + .575))
        block("Dark", (-4.303, 2.3, z - .006), (-4.297, 2.95, z + .006))
        block("Steel", (-4.32, 2.4, z + .5), (-4.3, 2.5, z + .515))
    block("Steel", (-4.36, 1.54, -1.75), (-4.14, 1.72, -1.55))        # kettle
    block("Red", (-4.33, 1.54, -1.2), (-4.24, 1.65, -1.11))           # mug
    # inner window sill
    block("White", (KX0, WY0 - .035, WZ0 - .06), (KX0 + .17, WY0 - .002, WZ1 + .06))
    # pendant lamp
    cord(room, "Dark", [g(-5.2, KY1, -1.95), g(-5.2, 2.86, -1.95)], [.005, .005], 6)
    loft(room, "Shade", [(2.68, -5.2, 1.95, .19, .19), (2.8, -5.2, 1.95, .12, .12), (2.87, -5.2, 1.95, .04, .04)], 24, caps=False)
    write_meshes(False, smooth=False)
    export("kuchnia.glb")


def renders(folder):
    os.makedirs(folder, exist_ok=True)
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = 700, 800
    world = bpy.data.worlds.new("W"); scene.world = world
    world.node_tree.nodes.get("Background").inputs["Color"].default_value = (.58, .62, .68, 1)
    scene.view_settings.view_transform = "Khronos PBR Neutral"
    for azimuth, elevation, energy in [(-30, 30, 1.5), (47, 11, .65), (156, 45, 1.15)]:
        sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
        sun.data.angle = math.radians(65)
        sun.data.energy = energy
        sun.rotation_euler = (math.radians(elevation-90), 0, math.radians(azimuth))
        scene.collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scene.collection.objects.link(cam)
    scene.camera = cam
    hz = (.93 + .6 + .1) * SCALE
    for name, (dist, ang, zc, lens) in {"face": (1.7, 0, hz, 159), "portrait": (2.5, 17, hz, 225),
                                        "speech": (1.7, 8, hz, 159),
                                        "quarter": (1.7, 38, hz, 159), "reverse": (1.7, -30, hz, 159), "side": (.9, 90, hz, 80),
                                        "back": (.95, 160, hz, 80), "half": (2.1, 12, 1.32, 60)}.items():
        a = math.radians(ang)
        cam.location = (dist * sin(a), dist * cos(a), zc)
        cam.rotation_euler = (math.radians(90), 0, math.radians(180) - a)
        if name == "portrait":
            cam.rotation_euler.rotate_axis("Z", math.radians(5.5))
            cam.location.x -= .016
        bpy.data.objects["Mouth"].data.shape_keys.key_blocks["Speak"].value = .78 if name == "speech" else 0
        cam.data.lens = lens
        scene.render.filepath = os.path.join(folder, "marian_" + name + ".png")
        bpy.ops.render.render(write_still=True)


if '--man-only' not in ARGS:
    build_kitchen()
build_man()
if "--render" in ARGS:
    renders(ARGS[ARGS.index("--render") + 1])
