"""Build "Brutus", Młody's dog: a realistic black shaggy mutt ("kudłaty burek"),
Labrador-sized (~58 cm at withers) with silky long shaggy hair cards (alpha-cutout multi-strand
tufts), blended body-space normals (eliminates spiky shard shading!), real curved canine anatomy,
sculpted eyelids, textured dark-amber eyes, mushroom-shaped pebbled nose, articulated jaw/tongue,
graceful saber tail plume, and worn leather collar with brass tag.

Run:
    "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P build_brutus.py [-- --render]

Writes into godot/characters/brutus/:
    brutus.glb     articulated dog mesh
    fur_tuft.png   alpha-feathered multi-hair tuft texture (linear sheen + fine strand alpha)
    eye_tex.png    realistic canine dark-amber iris + pupil + moist rim texture
    nose_nor.png   pebbled wet leather normal map for the nose
"""
import os
import random
import sys
from math import cos, pi, sin

import bpy
import numpy as np
from mathutils import Vector

try:
    ROOT = os.path.dirname(os.path.abspath(__file__))
except NameError:
    ROOT = os.getcwd()

OUT_DIR = os.path.join(ROOT, "godot", "characters", "brutus")
os.makedirs(OUT_DIR, exist_ok=True)
RENDER = "--render" in sys.argv
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
rnd = random.Random(4207)
V = Vector


def _save_png(path, rgba, colorspace="Non-Color", normal_map=False):
    h, w = rgba.shape[:2]
    im = bpy.data.images.new(os.path.basename(path), w, h, alpha=True, float_buffer=False)
    im.colorspace_settings.name = colorspace
    im.pixels.foreach_set(np.flipud(np.clip(rgba, 0.0, 1.0)).ravel())
    im.filepath_raw = path
    im.file_format = "PNG"
    im.save()
    bpy.data.images.remove(im)
    imp_path = path + ".import"
    uid_line = ""
    if os.path.exists(imp_path):
        for line in open(imp_path, encoding="utf-8", errors="ignore"):
            if line.startswith("uid="):
                uid_line = line.strip() + "\n"
                break
    with open(imp_path, "w", encoding="utf-8", newline="\n") as f:
        f.write(
            '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n'
            + uid_line
            + "\n[params]\n\n"
            + "compress/mode=2\ncompress/high_quality=true\n"
            + f"compress/normal_map={1 if normal_map else 2}\n"
            + "mipmaps/generate=true\n"
            + "mipmaps/preserve_alpha_test_coverage=true\n"
            + "mipmaps/alpha_test_threshold=0.35\n"
            + "process/fix_alpha_border=true\n"
        )
    return bpy.data.images.load(path, check_existing=True)


def generate_textures():
    """Generate crisp alpha-feathered fur tuft card, realistic canine eye, and pebbled nose normal."""
    r = np.random.default_rng(9102)

    # 1. Multi-strand alpha-cutout fur tuft (256x512, root at v=0 -> bottom, wispy tips at v=1 -> top)
    w, h = 256, 512
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = (xx + 0.5) / w
    v = 1.0 - (yy + 0.5) / h
    alpha = np.zeros((h, w), dtype=np.float32)
    sheen = np.zeros((h, w), dtype=np.float32)

    # 22 fine overlapping wavy dog hairs per tuft card (full base, feathered wispy ends)
    for _ in range(22):
        cx = r.uniform(0.10, 0.90)
        edge_dist = abs(cx - 0.5) * 2.0
        max_len = r.uniform(0.58, 1.0) * (1.0 - 0.34 * edge_dist ** 1.6)
        wave_amp = r.uniform(0.015, 0.055)
        wave_freq = r.uniform(1.0, 2.6)
        phase = r.uniform(0.0, 6.28)
        curve = cx + wave_amp * np.sin(v * wave_freq * pi + phase) + (cx - 0.5) * (0.28 * v ** 1.3)
        base_w = r.uniform(0.030, 0.068)
        taper = np.clip(1.0 - (v / max_len) ** 1.35, 0.0, 1.0)
        dist = np.abs(u - curve)
        hw = base_w * taper
        strand_a = np.clip((hw - dist) / np.maximum(hw * 0.30, 0.004), 0.0, 1.0) * (v <= max_len)
        strand_s = r.uniform(0.76, 1.18) * (0.45 + 0.55 * v)
        take = strand_a > alpha
        alpha = np.maximum(alpha, strand_a)
        sheen = np.where(take, strand_s, sheen)

    # Dense overlapping center at base, softly feathered at left/right corners (zero square card edges!)
    root_fill = np.clip(1.0 - v / 0.28, 0.0, 1.0) * np.clip(1.0 - (np.abs(u - 0.5) / 0.42) ** 2.2, 0.0, 1.0)
    alpha = np.clip(np.maximum(alpha, root_fill), 0.0, 1.0)
    sheen = np.where(sheen < 0.1, 0.62 + 0.28 * v, sheen)
    lum = np.clip(sheen * (0.62 + 0.38 * np.clip(v / 0.70, 0.0, 1.0)), 0.36, 1.0)
    fur_rgba = np.stack([lum, lum, lum, alpha], axis=-1).astype(np.float32)
    fur_img = _save_png(os.path.join(OUT_DIR, "fur_tuft.png"), fur_rgba, colorspace="Non-Color")

    # 2. Realistic canine eye (256x256): dark chestnut-amber radial iris, crisp pupil, dark sclera rim
    ew = 256
    ey, ex = np.mgrid[0:ew, 0:ew].astype(np.float32)
    dx = (ex + 0.5) / ew * 2.0 - 1.0
    dy = (ey + 0.5) / ew * 2.0 - 1.0
    rad = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)
    fib = 0.5 + 0.5 * np.sin(ang * 42.0 + r.normal(0, 0.12)) * 0.5 + 0.25 * np.sin(ang * 19.0 + 1.4)
    iris_t = np.clip((rad - 0.24) / 0.36, 0.0, 1.0)
    c_inner = np.array([0.36, 0.16, 0.055], np.float32)
    c_mid = np.array([0.19, 0.082, 0.025], np.float32)
    c_edge = np.array([0.022, 0.012, 0.008], np.float32)
    iris = c_inner * (1.0 - iris_t[..., None]) + c_mid * iris_t[..., None]
    iris *= 0.80 + 0.38 * fib[..., None]
    limbus = np.clip((rad - 0.52) / 0.10, 0.0, 1.0)
    iris = iris * (1.0 - limbus[..., None]) + c_edge * limbus[..., None]
    pupil = np.clip((0.255 - rad) / 0.035, 0.0, 1.0)
    eye_rgb = iris * (1.0 - pupil[..., None]) + np.array([0.006, 0.005, 0.005], np.float32) * pupil[..., None]
    sclera = np.clip((rad - 0.63) / 0.06, 0.0, 1.0)
    eye_rgb = eye_rgb * (1.0 - sclera[..., None]) + np.array([0.06, 0.04, 0.035], np.float32) * sclera[..., None]
    eye_rgba = np.concatenate([eye_rgb, np.ones((ew, ew, 1), np.float32)], axis=-1)
    eye_img = _save_png(os.path.join(OUT_DIR, "eye_tex.png"), eye_rgba, colorspace="sRGB")

    # 3. Pebbled wet canine nose leather normal map (256x256)
    nw = 256
    hmap = np.zeros((nw, nw), dtype=np.float32)
    ny, nx = np.mgrid[0:nw, 0:nw].astype(np.float32) / nw
    for _ in range(950):
        px, py = r.random(), r.random()
        pr = r.uniform(0.012, 0.024)
        ddx = np.minimum(np.abs(nx - px), 1.0 - np.abs(nx - px))
        ddy = np.minimum(np.abs(ny - py), 1.0 - np.abs(ny - py))
        hmap = np.maximum(hmap, np.clip(1.0 - (ddx * ddx + ddy * ddy) / (pr * pr), 0.0, 1.0) ** 0.65)
    gx = (np.roll(hmap, -1, 1) - np.roll(hmap, 1, 1)) * 4.5
    gy = (np.roll(hmap, 1, 0) - np.roll(hmap, -1, 0)) * 4.5
    ln = np.sqrt(gx * gx + gy * gy + 1.0)
    nor = np.stack([-gx / ln, -gy / ln, 1.0 / ln], axis=-1) * 0.5 + 0.5
    nor_rgba = np.concatenate([nor, np.ones((nw, nw, 1), np.float32)], axis=-1).astype(np.float32)
    nose_img = _save_png(os.path.join(OUT_DIR, "nose_nor.png"), nor_rgba, colorspace="Non-Color", normal_map=True)

    return fur_img, eye_img, nose_img


FUR_IMG, EYE_IMG, NOSE_NOR_IMG = generate_textures()


def node(name, loc, parent=None, parent_world=V((0, 0, 0))):
    ob = bpy.data.objects.new(name, None)
    scene.collection.objects.link(ob)
    ob.parent = parent
    ob.location = loc - parent_world
    return ob


PIV = {}


def make_piv(name, world_pos, parent_name=None):
    parent_ob, parent_pos = PIV[parent_name] if parent_name else (None, V((0, 0, 0)))
    ob = node(name, V(world_pos), parent_ob, parent_pos)
    PIV[name] = (ob, V(world_pos))
    return V(world_pos)


make_piv("BrutusModel", (0, 0, 0))
BODY_P = make_piv("Body", (0, 0, 0.39), "BrutusModel")
NECK_P = make_piv("Neck", (0, -0.28, 0.50), "Body")
HEAD_P = make_piv("Head", (0, -0.43, 0.635), "Neck")
JAW_P = make_piv("Jaw", (0, -0.468, 0.592), "Head")
EAR_L_P = make_piv("ear_l", (0.068, -0.418, 0.688), "Head")
EAR_R_P = make_piv("ear_r", (-0.068, -0.418, 0.688), "Head")
TAIL_P = make_piv("Tail", (0, 0.425, 0.495), "Body")
TAIL_TIP_P = make_piv("TailTip", (0, 0.63, 0.565), "Tail")

LEG_FL_P = make_piv("leg_fl", (0.114, -0.240, 0.405), "Body")
SHIN_FL_P = make_piv("shin_fl", (0.114, -0.245, 0.210), "leg_fl")
LEG_FR_P = make_piv("leg_fr", (-0.114, -0.240, 0.405), "Body")
SHIN_FR_P = make_piv("shin_fr", (-0.114, -0.245, 0.210), "leg_fr")

LEG_BL_P = make_piv("leg_bl", (0.118, 0.290, 0.425), "Body")
SHIN_BL_P = make_piv("shin_bl", (0.118, 0.365, 0.205), "leg_bl")
LEG_BR_P = make_piv("leg_br", (-0.118, 0.290, 0.425), "Body")
SHIN_BR_P = make_piv("shin_br", (-0.118, 0.365, 0.205), "leg_br")

mats = {}


def make_mat(name, color, rough=0.8, metal=0.0, use_vc=False, fur_alpha=False, img=None):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, 1.0)
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if use_vc:
        vc = nt.nodes.new("ShaderNodeVertexColor")
        vc.layer_name = "Col"
        nt.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
    if fur_alpha:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = FUR_IMG
        tex.extension = "CLIP"
        nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
        if use_vc:
            vc = nt.nodes.new("ShaderNodeVertexColor")
            vc.layer_name = "Col"
            mul = nt.nodes.new("ShaderNodeMix")
            mul.data_type = "RGBA"
            mul.blend_type = "MULTIPLY"
            mul.inputs[0].default_value = 0.85
            nt.links.new(vc.outputs["Color"], mul.inputs[6])
            nt.links.new(tex.outputs["Color"], mul.inputs[7])
            nt.links.new(mul.outputs[2], bsdf.inputs["Base Color"])
        m.use_backface_culling = False
        bsdf.inputs["Specular IOR Level"].default_value = 0.22
        bsdf.inputs["Coat Weight"].default_value = 0.0
    if img is not None:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = img
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if name == "Nose":
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = NOSE_NOR_IMG
        tex.image.colorspace_settings.name = "Non-Color"
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = 0.35
        nt.links.new(tex.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    mats[name] = m


make_mat("Coat", (0.04, 0.04, 0.046), rough=0.76, use_vc=True, fur_alpha=True)
make_mat("Undercoat", (0.014, 0.014, 0.017), rough=0.92, use_vc=True)
make_mat("Nose", (0.012, 0.011, 0.012), rough=0.34)
make_mat("Eye", (0.12, 0.06, 0.03), rough=0.04, img=EYE_IMG)
make_mat("Eyelid", (0.010, 0.010, 0.012), rough=0.88)
make_mat("Mouth", (0.015, 0.008, 0.009), rough=0.88)
make_mat("Tongue", (0.56, 0.13, 0.16), rough=0.22)
make_mat("Tooth", (0.86, 0.82, 0.72), rough=0.28)
make_mat("Collar", (0.095, 0.036, 0.018), rough=0.62)
make_mat("Brass", (0.64, 0.44, 0.15), rough=0.34, metal=0.85)
make_mat("PawPad", (0.018, 0.016, 0.016), rough=0.68)


def lin(rgb):
    return tuple(max(0.0, x) ** 2.2 for x in rgb)


def smooth(a, b, x):
    if a == b:
        return 0.0
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


def mix3(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


SOOT = lin((0.036, 0.035, 0.040))
CHARCOAL = lin((0.068, 0.066, 0.074))
SUN_TIP = lin((0.145, 0.125, 0.110))
SILKY = lin((0.165, 0.165, 0.185))
SILVER = lin((0.42, 0.40, 0.37))
CREAM_STAR = lin((0.54, 0.50, 0.44))


def coat_color(p, tip_t=0.0, jitter=0.0, is_core=False):
    x, y, z = p
    if is_core:
        base = mix3(SOOT, CHARCOAL, smooth(0.18, 0.56, z) * 0.55)
        star = smooth(0.075, 0.015, abs(x)) * smooth(-0.24, -0.34, y) * smooth(0.45, 0.34, z) * smooth(0.24, 0.32, z)
        base = mix3(base, SILVER, star * 0.32)
        return tuple(min(1.0, max(0.002, v * (1.0 + jitter * 0.2))) for v in base)

    root_ao = smooth(0.0, 0.58, tip_t)
    c = mix3(SOOT, CHARCOAL, root_ao)
    sun_exposure = smooth(0.26, 0.65, z) * 0.65 + smooth(0.08, 0.40, abs(x)) * 0.22
    tip_col = mix3(SILKY, SUN_TIP, 0.52)
    c = mix3(c, tip_col, smooth(0.28, 1.0, tip_t) * (0.42 + 0.58 * sun_exposure))

    chest_star = smooth(0.064, 0.010, abs(x)) * smooth(-0.24, -0.35, y) * smooth(0.46, 0.34, z) * smooth(0.23, 0.31, z)
    c = mix3(c, CREAM_STAR, chest_star * (0.38 + 0.36 * tip_t))
    chin_frost = smooth(0.036, 0.008, abs(x)) * smooth(-0.50, -0.59, y) * smooth(0.60, 0.54, z)
    c = mix3(c, SILVER, chin_frost * (0.26 + 0.24 * tip_t))

    k = max(0.62, 1.0 + jitter)
    return tuple(min(1.0, max(0.002, v * k)) for v in c)


groups = {}


def add_mesh(group, material, verts, faces, colours=None, uvs=None, normals=None):
    vs, fs, ms, cs, us, ns = groups.setdefault(group, ([], [], [], [], [], []))
    o = len(vs)
    vs += verts
    fs += [tuple(i + o for i in f) for f in faces]
    ms += [material] * len(faces)
    cs += colours if colours is not None else [(1.0, 1.0, 1.0)] * len(verts)
    us += uvs if uvs is not None else [(0.5, 0.0)] * len(verts)
    ns += normals if normals is not None else [None] * len(verts)


def frame(tangent, up=V((0, 0, 1))):
    t = tangent.normalized()
    if abs(t.dot(up)) > 0.94:
        up = V((1, 0, 0)) if abs(t.x) < 0.8 else V((0, 1, 0))
    a = t.cross(up).normalized()
    b = a.cross(t).normalized()
    return a, b


def fur_card(group, root, out_dir, surf_nrm, length, width, curl=0.22, gravity=0.55):
    d = out_dir.normalized()
    jitter_v = rnd.uniform(-0.18, 0.24)
    swirl = V((rnd.uniform(-0.22, 0.22), rnd.uniform(-0.20, 0.20), rnd.uniform(-0.14, 0.14)))
    d = (d + swirl * 0.45).normalized()

    pts = [root]
    cur = root.copy()
    seg_d = d.copy()
    wave_axis = V((rnd.uniform(-1, 1), rnd.uniform(-1, 1), 0.1)).normalized()
    steps = 3
    for s in range(1, steps + 1):
        t = s / steps
        seg_d = (seg_d + V((0, 0, -gravity * 0.38)) + wave_axis * (curl * sin(t * pi))).normalized()
        cur = cur + seg_d * (length / steps)
        pts.append(cur.copy())

    side = d.cross(surf_nrm)
    if side.length < 0.08:
        side = d.cross(V((0, 0, 1)))
    if side.length < 0.08:
        side = d.cross(V((1, 0, 0)))
    side.normalize()
    twist = rnd.uniform(-0.42, 0.42)
    face_n = d.cross(side).normalized()
    side = (side * cos(twist) + face_n * sin(twist)).normalized()

    verts, colours, uvs, normals, faces = [], [], [], [], []
    base_n = (surf_nrm * 0.78 + out_dir.normalized() * 0.22).normalized()

    for i, p in enumerate(pts):
        t = i / steps
        w_cur = width * (0.85 + 0.30 * sin(t * pi * 0.75))
        hw = w_cur * 0.5
        col = coat_color(p, tip_t=t, jitter=jitter_v, is_core=False)
        n_ring = (base_n + V((0, 0, 0.15 * t))).normalized()
        camber = surf_nrm * (width * 0.09)
        verts.extend([p - side * hw, p + camber, p + side * hw])
        colours.extend([col, col, col])
        uvs.extend([(0.0, t), (0.5, t), (1.0, t)])
        normals.extend([n_ring, n_ring, n_ring])

    for i in range(steps):
        b = i * 3
        n = (i + 1) * 3
        faces.append((b, b + 1, n + 1, n))
        faces.append((b + 1, b + 2, n + 2, n + 1))

    add_mesh(group, "Coat", verts, faces, colours, uvs, normals)


def tube(group, material, path, rx, rz=None, n=18, cap=True, up=V((0, 0, 1)),
         fur_density=0.0, fur_flow=V((0, 0.85, -0.45)), fur_len=(0.075, 0.13),
         fur_w=(0.048, 0.076), fur_grav=0.55, fur_skip_fn=None, is_coat=False,
         fur_out_bias=0.22, fur_curl=0.22, side_boost=1.22):
    rz = rz or rx
    verts, faces, uvs, normals = [], [], [], []
    m = len(path)
    rings = []
    for i, p in enumerate(path):
        tg = path[min(i + 1, m - 1)] - path[max(i - 1, 0)]
        a, b = frame(tg, up)
        ring = []
        for k in range(n):
            ang = 2.0 * pi * k / n
            v = p + a * (rx[i] * cos(ang)) + b * (rz[i] * sin(ang))
            nrm = (v - p).normalized()
            verts.append(v)
            uvs.append((k / n, 0.0))
            normals.append(nrm)
            ring.append((v, nrm))
        rings.append(ring)

    for i in range(m - 1):
        for k in range(n):
            k2 = (k + 1) % n
            faces.append((i * n + k, i * n + k2, (i + 1) * n + k2, (i + 1) * n + k))
    if cap:
        for end, i in ((0, 0), (1, m - 1)):
            c = len(verts)
            tg = (path[0] - path[1]).normalized() if end == 0 else (path[-1] - path[-2]).normalized()
            verts.append(path[i])
            uvs.append((0.5, 0.0))
            normals.append(tg)
            for k in range(n):
                k2 = (k + 1) % n
                faces.append((c, i * n + k2, i * n + k) if end == 0 else (c, i * n + k, i * n + k2))

    colours = [coat_color(v, tip_t=0.0, jitter=rnd.uniform(-0.06, 0.06), is_core=True) for v in verts] if is_coat else None
    add_mesh(group, material, verts, faces, colours, uvs, normals)

    if fur_density > 0.0:
        for i in range(m - 1):
            for k in range(n):
                k2 = (k + 1) % n
                count = int(fur_density) + (1 if rnd.random() < (fur_density - int(fur_density)) else 0)
                v00, n00 = rings[i][k]
                v01, n01 = rings[i][k2]
                v10, n10 = rings[i + 1][k]
                v11, n11 = rings[i + 1][k2]
                for _ in range(count):
                    u, w = rnd.random(), rnd.random()
                    pos = v00.lerp(v01, u).lerp(v10.lerp(v11, u), w)
                    nrm = n00.lerp(n01, u).lerp(n10.lerp(n11, u), w).normalized()
                    if fur_skip_fn and fur_skip_fn(pos, nrm):
                        continue
                    boost = side_boost if nrm.z < 0.25 else 0.94
                    flen = rnd.uniform(*fur_len) * boost
                    fw = rnd.uniform(*fur_w)
                    flow = fur_flow.normalized() if isinstance(fur_flow, Vector) else fur_flow(pos, nrm).normalized()
                    direction = (nrm * fur_out_bias + flow * (1.0 - fur_out_bias * 0.5)).normalized()
                    fur_card(group, pos - nrm * 0.008, direction, nrm, flen, fw, curl=fur_curl, gravity=fur_grav)


def ellipsoid(group, material, c, r, n=18, stacks=10, is_coat=False, uv_front=False, **fur_kw):
    path = [V((c.x, c.y + r.y * cos(pi * (i + 0.5) / stacks), c.z)) for i in range(stacks)]
    rx = [r.x * sin(pi * (i + 0.5) / stacks) for i in range(stacks)]
    rz = [r.z * sin(pi * (i + 0.5) / stacks) for i in range(stacks)]
    if not uv_front:
        tube(group, material, path, rx, rz, n, True, V((0, 0, 1)), is_coat=is_coat, **fur_kw)
        return
    verts, faces, uvs, normals = [], [], [], []
    for i in range(stacks):
        p = path[i]
        for k in range(n):
            ang = 2.0 * pi * k / n
            v = p + V((rx[i] * cos(ang), 0.0, rz[i] * sin(ang)))
            nrm = V(((v.x - c.x) / r.x, (v.y - c.y) / r.y, (v.z - c.z) / r.z)).normalized()
            verts.append(v)
            normals.append(nrm)
            uu = 0.5 + (v.x - c.x) / (2.0 * r.x)
            vv = 0.5 + (v.z - c.z) / (2.0 * r.z)
            uvs.append((uu, vv))
    for i in range(stacks - 1):
        for k in range(n):
            k2 = (k + 1) % n
            faces.append((i * n + k, i * n + k2, (i + 1) * n + k2, (i + 1) * n + k))
    for end, i in ((0, 0), (1, stacks - 1)):
        ci = len(verts)
        verts.append(path[i])
        normals.append(V((0, 1 if end == 0 else -1, 0)))
        uvs.append((0.5, 0.5))
        for k in range(n):
            k2 = (k + 1) % n
            faces.append((ci, i * n + k2, i * n + k) if end == 0 else (ci, i * n + k, i * n + k2))
    add_mesh(group, material, verts, faces, None, uvs, normals)


def disc_mesh(group, material, center, normal, radius, thickness, n=16):
    a, b = frame(normal)
    nrm = normal.normalized()
    verts, faces = [], []
    for s in (-0.5, 0.5):
        for k in range(n):
            ang = 2 * pi * k / n
            verts.append(center + nrm * (s * thickness) + (a * cos(ang) + b * sin(ang)) * radius)
    for k in range(n):
        k2 = (k + 1) % n
        faces.append((k, k2, n + k2, n + k))
    c0, c1 = len(verts), len(verts) + 1
    verts.extend([center - nrm * thickness * 0.5, center + nrm * thickness * 0.5])
    for k in range(n):
        k2 = (k + 1) % n
        faces.append((c0, k2, k))
        faces.append((c1, n + k, n + k2))
    add_mesh(group, material, verts, faces)


# ------------------------------------------------------------ 1. TORSO (arched athletic Labrador anatomy)
BODY_PATH = [
    (-0.365, 0.435, 0.082, 0.102),
    (-0.315, 0.415, 0.135, 0.162),
    (-0.225, 0.408, 0.156, 0.186),
    (-0.105, 0.404, 0.148, 0.168),
    (0.035, 0.422, 0.130, 0.138),
    (0.165, 0.438, 0.130, 0.134),
    (0.285, 0.432, 0.146, 0.145),
    (0.385, 0.415, 0.120, 0.118),
    (0.450, 0.405, 0.068, 0.072),
]
tube("Body", "Undercoat",
     [V((0, y, z)) for y, z, _, _ in BODY_PATH],
     [rx for *_, rx, _ in BODY_PATH],
     [rz for *_, rz in BODY_PATH],
     n=24, cap=True, is_coat=True,
     fur_density=3.2,
     fur_flow=lambda pos, nrm: V((0.10 * (1 if pos.x >= 0 else -1), 0.90, -0.35 if nrm.z < 0.35 else -0.14)),
     fur_len=(0.085, 0.142),
     fur_w=(0.056, 0.090),
     fur_grav=0.52,
     fur_out_bias=0.18,
     fur_curl=0.22,
     side_boost=1.22)

for _ in range(135):
    t = rnd.random()
    y = -0.29 + t * 0.57
    ang = rnd.uniform(-1.05, 1.05)
    z_top = 0.250 + 0.068 * smooth(-0.08, 0.26, y)
    x = 0.112 * sin(ang)
    z = z_top + 0.042 * (1.0 - cos(ang))
    nrm = V((sin(ang) * 0.65, 0.0, -0.75)).normalized()
    fur_card("Body", V((x, y, z)), V((0.18 * sin(ang), 0.72, -0.68)), nrm,
             rnd.uniform(0.095, 0.148), rnd.uniform(0.052, 0.082), curl=0.24, gravity=0.68)

for _ in range(150):
    ang = rnd.uniform(-1.35, 1.35)
    z = rnd.uniform(0.28, 0.52)
    r = 0.138 * (1.0 - 0.16 * abs(z - 0.40) / 0.12)
    root = V((r * sin(ang), -0.335 - 0.055 * cos(ang), z))
    nrm = V((sin(ang) * 0.75, -0.62, -0.20)).normalized()
    fur_card("Body", root, V((0.30 * sin(ang), 0.25, -0.92)), nrm,
             rnd.uniform(0.105, 0.160), rnd.uniform(0.054, 0.086), curl=0.26, gravity=0.72)

# ------------------------------------------------------------ 2. NECK, MANE & WORN COLLAR
NECK_PATH = [
    V((0, -0.245, 0.450)),
    V((0, -0.305, 0.505)),
    V((0, -0.365, 0.565)),
    V((0, -0.415, 0.620)),
]
tube("Neck", "Undercoat", NECK_PATH,
     [0.126, 0.112, 0.099, 0.088],
     [0.134, 0.118, 0.104, 0.092],
     n=20, cap=True, is_coat=True,
     fur_density=3.5,
     fur_flow=V((0, 0.68, -0.72)),
     fur_len=(0.088, 0.145),
     fur_w=(0.052, 0.082),
     fur_grav=0.60,
     fur_out_bias=0.22,
     fur_curl=0.26)

COLLAR_P = V((0, -0.345, 0.542))
tube("Neck", "Collar",
     [COLLAR_P + V((0, 0.015, -0.015)), COLLAR_P + V((0, -0.015, 0.015))],
     [0.115, 0.113], [0.122, 0.120], n=24, cap=False, up=V((0, 0, 1)))
disc_mesh("Neck", "Brass", V((0, -0.468, 0.448)), V((0, -1, 0.15)), 0.015, 0.004, n=16)

# ------------------------------------------------------------ 3. HEAD, MUZZLE, EYES & NOSE
H = HEAD_P
ellipsoid("Head", "Undercoat", H + V((0, -0.022, 0.020)), V((0.088, 0.104, 0.078)),
          n=22, stacks=12, is_coat=True,
          fur_density=2.8,
          fur_flow=lambda pos, nrm: V((0.28 * (1 if pos.x >= 0 else -1), 0.78, -0.22 if nrm.z < 0.45 else 0.08)),
          fur_len=(0.048, 0.092),
          fur_w=(0.040, 0.064),
          fur_grav=0.35,
          fur_out_bias=0.20,
          fur_skip_fn=lambda p, n: p.y < H.y - 0.075 and p.z > H.z - 0.012 and abs(p.x) > 0.020 and abs(p.x) < 0.072 and p.z < H.z + 0.056)

tube("Head", "Undercoat",
     [H + V((0, -0.082, 0.008)), H + V((0, -0.142, -0.004)), H + V((0, -0.192, -0.012))],
     [0.058, 0.048, 0.036],
     [0.048, 0.040, 0.031],
     n=18, cap=True, is_coat=True,
     fur_density=2.6,
     fur_flow=V((0, 0.65, -0.45)),
     fur_len=(0.026, 0.050),
     fur_w=(0.024, 0.038),
     fur_grav=0.30,
     fur_out_bias=0.14,
     fur_skip_fn=lambda p, n: p.y < H.y - 0.175)

ellipsoid("Head", "Nose", H + V((0, -0.200, -0.005)), V((0.027, 0.017, 0.019)), n=18, stacks=9, uv_front=True)
for s in (-1, 1):
    ellipsoid("Head", "Mouth", H + V((0.011 * s, -0.211, -0.004)), V((0.006, 0.003, 0.0045)), n=10, stacks=5)
    ellipsoid("Head", "Undercoat", H + V((0.025 * s, -0.155, -0.024)), V((0.024, 0.042, 0.018)),
              n=12, stacks=7, is_coat=True,
              fur_density=1.8, fur_flow=V((0.25 * s, 0.2, -0.9)), fur_len=(0.032, 0.056), fur_w=(0.024, 0.038))

for s in (-1, 1):
    eye_c = H + V((0.052 * s, -0.094, 0.034))
    ellipsoid("Head", "Eye", eye_c, V((0.016, 0.015, 0.016)), n=20, stacks=10, uv_front=True)
    tube("Head", "Eyelid",
         [eye_c + V((-0.015 * s, -0.004, 0.002)), eye_c + V((-0.005 * s, -0.010, 0.013)),
          eye_c + V((0.007 * s, -0.009, 0.013)), eye_c + V((0.015 * s, -0.002, 0.003))],
         [0.0032, 0.0038, 0.0038, 0.0030], None, n=8, cap=True)
    tube("Head", "Eyelid",
         [eye_c + V((-0.014 * s, -0.004, -0.003)), eye_c + V((0.0 * s, -0.010, -0.013)),
          eye_c + V((0.014 * s, -0.003, -0.004))],
         [0.0028, 0.0032, 0.0028], None, n=8, cap=True)
    for k in range(12):
        t = k / 11.0
        root = H + V(((0.028 + 0.044 * t) * s, -0.088 + 0.016 * t, 0.056 + 0.004 * sin(t * pi)))
        nrm = V((0.35 * s, -0.35, 0.86)).normalized()
        fur_card("Head", root, V((0.55 * s, 0.15, -0.15)), nrm,
                 rnd.uniform(0.044, 0.068), rnd.uniform(0.028, 0.044), curl=0.18, gravity=0.55)

for s in (-1, 1):
    for _ in range(44):
        root = H + V((0.072 * s, -0.058 + 0.065 * rnd.random(), -0.020 + 0.062 * rnd.random()))
        nrm = V((0.92 * s, 0.15, -0.15)).normalized()
        fur_card("Head", root, V((0.55 * s, 0.55, -0.62)), nrm,
                 rnd.uniform(0.072, 0.122), rnd.uniform(0.044, 0.072), curl=0.28, gravity=0.52)

for _ in range(52):
    a = rnd.uniform(0, 2 * pi)
    rr = rnd.uniform(0.012, 0.068)
    root = H + V((rr * cos(a), -0.028 + rr * 0.8 * sin(a), 0.084 + 0.010 * (1.0 - rr / 0.07)))
    nrm = V((0.28 * cos(a), 0.15, 0.94)).normalized()
    fur_card("Head", root, V((0.35 * cos(a), 0.78, 0.12)), nrm,
             rnd.uniform(0.052, 0.088), rnd.uniform(0.036, 0.058), curl=0.28, gravity=0.48)

for x_t in (-0.019, 0.019):
    ellipsoid("Head", "Tooth", H + V((x_t, -0.172, -0.028)), V((0.004, 0.004, 0.009)), n=8, stacks=5)

J = JAW_P
tube("Jaw", "Undercoat",
     [J + V((0, 0.012, -0.004)), J + V((0, -0.062, -0.008)), J + V((0, -0.125, -0.008))],
     [0.044, 0.038, 0.027],
     [0.020, 0.017, 0.012],
     n=14, cap=True, is_coat=True,
     fur_density=1.8,
     fur_flow=V((0, 0.10, -0.96)),
     fur_len=(0.042, 0.078),
     fur_w=(0.030, 0.048),
     fur_grav=0.72,
     fur_out_bias=0.16)
ellipsoid("Jaw", "Mouth", J + V((0, -0.055, 0.006)), V((0.032, 0.052, 0.008)), n=12, stacks=6)
tube("Jaw", "Tongue",
     [J + V((0, -0.022, 0.012)), J + V((0, -0.078, 0.011)), J + V((0, -0.122, 0.004)), J + V((0, -0.140, -0.010))],
     [0.020, 0.022, 0.018, 0.011],
     [0.006, 0.006, 0.005, 0.003],
     n=12, cap=True)
for _ in range(38):
    ang = rnd.uniform(-1.1, 1.1)
    root = J + V((0.028 * sin(ang), rnd.uniform(-0.122, -0.032), -0.020))
    nrm = V((0.4 * sin(ang), -0.25, -0.88)).normalized()
    fur_card("Jaw", root, V((0.28 * sin(ang), 0.1, -0.95)), nrm,
             rnd.uniform(0.052, 0.092), rnd.uniform(0.028, 0.046), curl=0.28, gravity=0.78)

# ------------------------------------------------------------ 4. SOFT ROUNDED FEATHERED EARS
for s, side, ep in ((1, "l", EAR_L_P), (-1, "r", EAR_R_P)):
    ear_path = [
        ep + V((-0.010 * s, 0.008, -0.004)),
        ep + V((0.018 * s, -0.006, 0.008)),
        ep + V((0.038 * s, -0.028, -0.036)),
        ep + V((0.040 * s, -0.042, -0.092)),
        ep + V((0.028 * s, -0.038, -0.128)),
    ]
    tube("ear_" + side, "Undercoat", ear_path,
         [0.032, 0.044, 0.045, 0.032, 0.012],
         [0.014, 0.012, 0.011, 0.009, 0.005],
         n=14, cap=True, up=V((0, 1, 0)), is_coat=True,
         fur_density=3.2,
         fur_flow=V((0.22 * s, 0.25, -0.94)),
         fur_len=(0.062, 0.115),
         fur_w=(0.040, 0.064),
         fur_grav=0.75,
         fur_out_bias=0.18,
         fur_curl=0.28)

# ------------------------------------------------------------ 5. FRONT & HIND ARTICULATED LEGS
for s, suf in ((1, "l"), (-1, "r")):
    fp0 = LEG_FL_P if s > 0 else LEG_FR_P
    fp1 = SHIN_FL_P if s > 0 else SHIN_FR_P
    tube("leg_f" + suf, "Undercoat",
         [fp0 + V((0, 0.01, 0.05)), fp0 + V((0, 0.012, -0.06)), fp1 + V((0, 0.0, 0.0))],
         [0.064, 0.050, 0.040], [0.078, 0.056, 0.042],
         n=16, cap=True, is_coat=True,
         fur_density=2.8,
         fur_flow=V((0.06 * s, 0.72, -0.68)),
         fur_len=(0.062, 0.112),
         fur_w=(0.042, 0.066),
         fur_grav=0.60,
         fur_out_bias=0.20)
    tube("shin_f" + suf, "Undercoat",
         [fp1 + V((0, 0, 0.015)), V((fp1.x, fp1.y - 0.006, 0.10)), V((fp1.x, fp1.y - 0.014, 0.032))],
         [0.040, 0.033, 0.032], [0.042, 0.034, 0.033],
         n=14, cap=True, is_coat=True,
         fur_density=3.2,
         fur_flow=V((0.04 * s, 0.35, -0.92)),
         fur_len=(0.045, 0.086),
         fur_w=(0.036, 0.056),
         fur_grav=0.68,
         fur_out_bias=0.22,
         fur_skip_fn=lambda p, n: p.z < 0.046)
    for _ in range(22):
        z = rnd.uniform(0.065, 0.21)
        fur_card("shin_f" + suf, V((fp1.x + rnd.uniform(-0.02, 0.02), fp1.y + 0.026, z)),
                 V((0.08 * s, 0.85, -0.50)), V((0.0, 1.0, -0.2)).normalized(),
                 rnd.uniform(0.072, 0.118), rnd.uniform(0.036, 0.058), curl=0.26, gravity=0.58)
    ellipsoid("shin_f" + suf, "Undercoat", V((fp1.x, fp1.y - 0.036, 0.026)), V((0.040, 0.052, 0.026)),
              n=14, stacks=7, is_coat=True,
              fur_density=1.1, fur_flow=V((0, -0.35, -0.8)), fur_len=(0.022, 0.040), fur_w=(0.024, 0.036),
              fur_skip_fn=lambda p, n: p.z < 0.018)
    ellipsoid("shin_f" + suf, "PawPad", V((fp1.x, fp1.y - 0.032, 0.008)), V((0.034, 0.042, 0.009)), n=12, stacks=5)

    bp0 = LEG_BL_P if s > 0 else LEG_BR_P
    bp1 = SHIN_BL_P if s > 0 else SHIN_BR_P
    tube("leg_b" + suf, "Undercoat",
         [bp0 + V((0, -0.02, 0.05)), bp0 + V((0.006 * s, 0.02, -0.08)), bp1 + V((0, -0.01, 0.01))],
         [0.076, 0.066, 0.044], [0.102, 0.080, 0.048],
         n=16, cap=True, is_coat=True,
         fur_density=3.2,
         fur_flow=V((0.10 * s, 0.80, -0.58)),
         fur_len=(0.078, 0.135),
         fur_w=(0.046, 0.076),
         fur_grav=0.58,
         fur_out_bias=0.20)
    tube("shin_b" + suf, "Undercoat",
         [bp1 + V((0, 0, 0.018)), V((bp1.x, bp1.y - 0.020, 0.10)), V((bp1.x, bp1.y - 0.036, 0.032))],
         [0.042, 0.032, 0.031], [0.045, 0.033, 0.032],
         n=14, cap=True, is_coat=True,
         fur_density=2.2,
         fur_flow=V((0.05 * s, 0.68, -0.72)),
         fur_len=(0.048, 0.090),
         fur_w=(0.034, 0.052),
         fur_grav=0.62,
         fur_out_bias=0.18,
         fur_skip_fn=lambda p, n: p.z < 0.052)
    ellipsoid("shin_b" + suf, "Undercoat", V((bp1.x, bp1.y - 0.062, 0.026)), V((0.038, 0.050, 0.026)),
              n=14, stacks=7, is_coat=True,
              fur_density=1.1, fur_flow=V((0, -0.35, -0.8)), fur_len=(0.022, 0.040), fur_w=(0.024, 0.036),
              fur_skip_fn=lambda p, n: p.z < 0.018)
    ellipsoid("shin_b" + suf, "PawPad", V((bp1.x, bp1.y - 0.058, 0.008)), V((0.032, 0.040, 0.009)), n=12, stacks=5)

# ------------------------------------------------------------ 6. GRACEFUL CURVED SABER TAIL PLUME
T0 = TAIL_P
T1 = TAIL_TIP_P
tube("Tail", "Undercoat",
     [T0 + V((0, -0.02, -0.02)), T0 + V((0, 0.065, -0.005)), T0 + V((0, 0.145, 0.028)), T1],
     [0.044, 0.036, 0.031, 0.027], None, n=14, cap=True, is_coat=True,
     fur_density=4.2,
     fur_flow=V((0, 0.62, -0.78)),
     fur_len=(0.105, 0.175),
     fur_w=(0.052, 0.088),
     fur_grav=0.72,
     fur_out_bias=0.28,
     fur_curl=0.28)

tube("TailTip", "Undercoat",
     [T1, T1 + V((0, 0.095, 0.052)), T1 + V((0, 0.170, 0.118)), T1 + V((0, 0.215, 0.185))],
     [0.027, 0.022, 0.015, 0.007], None, n=14, cap=True, is_coat=True,
     fur_density=4.4,
     fur_flow=V((0, 0.56, -0.82)),
     fur_len=(0.095, 0.170),
     fur_w=(0.048, 0.082),
     fur_grav=0.70,
     fur_out_bias=0.28,
     fur_curl=0.30)

# ------------------------------------------------------------ build meshes with custom blended normals
total_v, total_f = 0, 0
for name, (vs, fs, ms, cs, us, ns) in groups.items():
    piv, at = PIV[name]
    me = bpy.data.meshes.new(name + "Geometry")
    me.from_pydata([tuple(v - at) for v in vs], [], fs)
    names = list(dict.fromkeys(ms))
    for mn in names:
        me.materials.append(mats[mn])
    for poly, mn in zip(me.polygons, ms):
        poly.material_index = names.index(mn)
        poly.use_smooth = True

    col_attr = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for i, c in enumerate(cs):
        col_attr.data[i].color = (*c, 1.0)
    me.color_attributes.active_color = col_attr

    uv_layer = me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index
            uv_layer.data[li].uv = us[vi]

    loop_normals = []
    for poly in me.polygons:
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index
            cn = ns[vi]
            if cn is not None:
                loop_normals.append(tuple(cn.normalized()))
            else:
                loop_normals.append(tuple(me.vertices[vi].normal))
    me.normals_split_custom_set(loop_normals)

    ob = bpy.data.objects.new(me.name, me)
    scene.collection.objects.link(ob)
    ob.parent = piv
    total_v += len(me.vertices)
    total_f += len(me.polygons)
    print(f"mesh {me.name:18s} {len(me.vertices):6d} verts {len(me.polygons):6d} faces")

print(f"TOTAL Brutus: {total_v} verts, {total_f} faces")

out_glb = os.path.join(OUT_DIR, "brutus.glb")
bpy.ops.export_scene.gltf(
    filepath=out_glb,
    export_format="GLB",
    export_yup=True,
    export_vertex_color="ACTIVE",
    export_texcoords=True,
    export_normals=True,
)
print("Exported", out_glb)

if RENDER:
    prev_dir = os.path.join(ROOT, "out", "brutus")
    os.makedirs(prev_dir, exist_ok=True)
    world = bpy.data.worlds.new("Studio")
    scene.world = world
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.58, 0.64, 0.72, 1.0)
    bg.inputs["Strength"].default_value = 0.90

    bpy.ops.mesh.primitive_plane_add(size=8.0, location=(0, 0, 0))
    ground = bpy.context.active_object
    gm = bpy.data.materials.new("Ground")
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.36, 0.42, 0.28, 1.0)
    gm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.92
    ground.data.materials.append(gm)

    for lname, loc, energy, col, size in (
        ("Key", (2.4, -2.5, 2.8), 190, (1.0, 0.95, 0.86), 1.6),
        ("Rim", (-2.2, 2.4, 2.0), 250, (0.85, 0.92, 1.0), 1.4),
        ("Fill", (-2.0, -1.8, 1.3), 75, (0.72, 0.82, 1.0), 2.0),
    ):
        ld = bpy.data.lights.new(lname, "AREA")
        ld.energy = energy
        ld.color = col
        ld.size = size
        lo = bpy.data.objects.new(lname, ld)
        scene.collection.objects.link(lo)
        lo.location = loc
        lo.rotation_euler = (V((0, -0.05, 0.42)) - lo.location).to_track_quat("-Z", "Y").to_euler()

    cam_d = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_d)
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 960
    scene.render.resolution_y = 640
    scene.render.image_settings.file_format = "PNG"

    shots = [
        ("side", (2.15, 0.05, 0.56), (0.0, 0.05, 0.42), 52),
        ("three_quarter", (1.35, -1.65, 0.72), (0.0, -0.08, 0.43), 50),
        ("head", (0.44, -1.16, 0.72), (0.0, -0.49, 0.62), 68),
        ("rear", (-1.45, 1.60, 0.75), (0.0, 0.15, 0.45), 50),
    ]
    for sname, pos, look, lens in shots:
        cam.location = pos
        cam_d.lens = lens
        cam.rotation_euler = (V(look) - V(pos)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(prev_dir, f"brutus_{sname}.png")
        bpy.ops.render.render(write_still=True)
        print("rendered", scene.render.filepath)
