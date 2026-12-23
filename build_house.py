"""Build a red-brick village house (from two reference photos) in Blender.

Run:  blender --background --factory-startup --python build_house.py -- <out_dir> [--no-render]

Coordinates: X along the street facade (left = -X), front facade at Y = 0 facing -Y,
house depth extends to +Y, Z up. Units are metres.
"""
import bpy, bmesh, math, random, sys, os, json
from mathutils import Vector, noise

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0]) if argv else os.getcwd()
DO_RENDER = "--no-render" not in argv
# Poly Haven textures (CC0) live in ../textures next to the output folder; see textures/manifest.json
TEX_DIR = os.path.join(os.path.dirname(OUT), "textures")
os.makedirs(OUT, exist_ok=True)
random.seed(7)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# ---------------------------------------------------------------- dimensions
W, D = 14.0, 9.0          # facade width, house depth
H = 4.3                   # wall height at eaves
RZ = 8.4                  # main ridge height
TANP = (RZ - H) / (D / 2) # main roof slope
OV = 0.5                  # eave overhang
GOV = 0.3                 # gable overhang
DW = 2.1                  # dormer half width
DEAVE = 5.8               # dormer eave height (at wall line)
DRZ = 8.3                 # dormer ridge height
DTAN = (DRZ - DEAVE) / DW
WIN_X = 4.2               # front window centres (+/-)
FENCE_Y = -4.3

# ---------------------------------------------------------------- helpers
def coll(name):
    c = bpy.data.collections.new(name)
    scene.collection.children.link(c)
    return c

C_HOUSE, C_CUT, C_SITE, C_PLANTS = coll("House"), coll("Cutters"), coll("Site"), coll("Plants")


def box_uv(bm):
    """Box-project UVs in metres: each face from its dominant axis, oriented so
    walls read upright and nothing is mirrored (keeps tangent-space normal maps right)."""
    bm.normal_update()
    uvl = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            co = lp.vert.co
            if az >= ax and az >= ay:
                u, v = co.x, (co.y if n.z >= 0 else -co.y)
            elif ax >= ay:
                u, v = (co.y if n.x > 0 else -co.y), co.z
            else:
                u, v = (-co.x if n.y > 0 else co.x), co.z
            lp[uvl].uv = (u, v)


def make_obj(name, bm, mats, c=C_HOUSE, recalc=True, uv=True):
    if recalc:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    if uv:
        box_uv(bm)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    c.objects.link(ob)
    for m in (mats if isinstance(mats, (list, tuple)) else [mats]):
        me.materials.append(m)
    return ob


def box(bm, x0, x1, y0, y1, z0, z1, mi=0):
    v = [bm.verts.new(p) for p in [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                                   (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]]
    for f in [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]:
        bm.faces.new([v[i] for i in f]).material_index = mi


def prism(bm, pts, axis, a0, a1, mi=0):
    """Extrude a 2D profile. axis 'x': pts are (y,z); 'y': (x,z); 'z': (x,y)."""
    def P(p, a):
        return {"x": (a, p[0], p[1]), "y": (p[0], a, p[1]), "z": (p[0], p[1], a)}[axis]
    v0 = [bm.verts.new(P(p, a0)) for p in pts]
    v1 = [bm.verts.new(P(p, a1)) for p in pts]
    fs = [bm.faces.new(v0), bm.faces.new(v1[::-1])]
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        fs.append(bm.faces.new([v0[i], v0[j], v1[j], v1[i]]))
    for f in fs:
        f.material_index = mi


def cylinder(bm, p0, p1, r, seg=12, mi=0, r1=None):
    p0, p1 = Vector(p0), Vector(p1)
    r1 = r if r1 is None else r1
    ax = (p1 - p0).normalized()
    t = Vector((0, 0, 1)) if abs(ax.z) < 0.9 else Vector((1, 0, 0))
    u = ax.cross(t).normalized()
    w = ax.cross(u)
    a = [bm.verts.new(p0 + (u * math.cos(2 * math.pi * i / seg) + w * math.sin(2 * math.pi * i / seg)) * r) for i in range(seg)]
    b = [bm.verts.new(p1 + (u * math.cos(2 * math.pi * i / seg) + w * math.sin(2 * math.pi * i / seg)) * r1) for i in range(seg)]
    fs = [bm.faces.new(a[::-1]), bm.faces.new(b)]
    for i in range(seg):
        j = (i + 1) % seg
        fs.append(bm.faces.new([a[i], a[j], b[j], b[i]]))
    for f in fs:
        f.material_index = mi


def look_at(ob, target):
    d = Vector(target) - ob.location
    ob.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


# ---------------------------------------------------------------- materials
def new_mat(name):
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    return m, m.node_tree.nodes, m.node_tree.links, m.node_tree.nodes.get("Principled BSDF")


def setin(node, name, val):
    if name in node.inputs:
        node.inputs[name].default_value = val


def simple(name, col, rough=0.7, metal=0.0, spec=None):
    m, N, L, b = new_mat(name)
    setin(b, "Base Color", (*col, 1))
    setin(b, "Roughness", rough)
    setin(b, "Metallic", metal)
    if spec is not None:
        setin(b, "Specular IOR Level", spec)
    return m


def world_pos(N, L):
    g = N.new("ShaderNodeNewGeometry")
    return g.outputs["Position"]


def noisy(name, c1, c2, scale=3.0, rough=0.8, bump=0.15, bump_scale=40.0, detail=6.0):
    """Two-colour noise material with fine bump."""
    m, N, L, b = new_mat(name)
    pos = world_pos(N, L)
    n1 = N.new("ShaderNodeTexNoise"); n1.inputs["Scale"].default_value = scale
    setin(n1, "Detail", detail)
    L.new(pos, n1.inputs["Vector"])
    mix = N.new("ShaderNodeMix"); mix.data_type = "RGBA"
    L.new(n1.outputs["Fac"], mix.inputs[0])
    mix.inputs[6].default_value = (*c1, 1)
    mix.inputs[7].default_value = (*c2, 1)
    L.new(mix.outputs[2], b.inputs["Base Color"])
    setin(b, "Roughness", rough)
    n2 = N.new("ShaderNodeTexNoise"); n2.inputs["Scale"].default_value = bump_scale
    L.new(pos, n2.inputs["Vector"])
    bp = N.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = bump
    L.new(n2.outputs["Fac"], bp.inputs["Height"])
    L.new(bp.outputs["Normal"], b.inputs["Normal"])
    return m


def brick_mat(name, c1, c2, mortar, bw=0.26, rh=0.077, dirt=0.35, scale_mul=1.0, horizontal=False):
    m, N, L, b = new_mat(name)
    pos = world_pos(N, L)
    sep = N.new("ShaderNodeSeparateXYZ"); L.new(pos, sep.inputs[0])
    add = N.new("ShaderNodeMath"); add.operation = "ADD"
    L.new(sep.outputs[0], add.inputs[0]); L.new(sep.outputs[1], add.inputs[1])
    comb = N.new("ShaderNodeCombineXYZ")
    if horizontal:
        L.new(sep.outputs[0], comb.inputs[0]); L.new(sep.outputs[1], comb.inputs[1])
    else:
        L.new(add.outputs[0], comb.inputs[0]); L.new(sep.outputs[2], comb.inputs[1])
    br = N.new("ShaderNodeTexBrick")
    br.offset = 0.5
    L.new(comb.outputs[0], br.inputs["Vector"])
    br.inputs["Color1"].default_value = (*c1, 1)
    br.inputs["Color2"].default_value = (*c2, 1)
    br.inputs["Mortar"].default_value = (*mortar, 1)
    br.inputs["Scale"].default_value = scale_mul
    br.inputs["Mortar Size"].default_value = 0.011
    br.inputs["Mortar Smooth"].default_value = 0.1
    br.inputs["Bias"].default_value = 0.0
    br.inputs["Brick Width"].default_value = bw
    br.inputs["Row Height"].default_value = rh
    # per-brick tint variation from a coarse noise
    nz = N.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 1.2
    setin(nz, "Detail", 4.0)
    L.new(pos, nz.inputs["Vector"])
    ramp = N.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.35
    ramp.color_ramp.elements[0].color = (1 - dirt, 1 - dirt, 1 - dirt, 1)
    ramp.color_ramp.elements[1].position = 0.7
    ramp.color_ramp.elements[1].color = (1, 1, 1, 1)
    L.new(nz.outputs["Fac"], ramp.inputs[0])
    mul = N.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"
    mul.inputs[0].default_value = 1.0
    L.new(br.outputs["Color"], mul.inputs[6]); L.new(ramp.outputs["Color"], mul.inputs[7])
    L.new(mul.outputs[2], b.inputs["Base Color"])
    setin(b, "Roughness", 0.9)
    bp = N.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = 0.6
    bp.inputs["Distance"].default_value = 0.01
    bp.invert = True
    L.new(br.outputs["Fac"], bp.inputs["Height"])
    L.new(bp.outputs["Normal"], b.inputs["Normal"])
    return m


def roof_mat(name, direction):
    """Corrugated fibre-cement sheet: waves across the slope, weathered grey."""
    m, N, L, b = new_mat(name)
    pos = world_pos(N, L)
    wv = N.new("ShaderNodeTexWave")
    wv.wave_type = "BANDS"; wv.bands_direction = direction; wv.wave_profile = "SIN"
    wv.inputs["Scale"].default_value = 1.8           # ~0.175 m pitch (bands: period 0.314/scale)
    setin(wv, "Distortion", 0.0)
    L.new(pos, wv.inputs["Vector"])
    n1 = N.new("ShaderNodeTexNoise"); n1.inputs["Scale"].default_value = 1.5
    setin(n1, "Detail", 8.0)
    L.new(pos, n1.inputs["Vector"])
    ramp = N.new("ShaderNodeValToRGB")
    e = ramp.color_ramp.elements
    e[0].position, e[0].color = 0.3, (0.085, 0.08, 0.07, 1)
    e[1].position, e[1].color = 0.75, (0.25, 0.235, 0.205, 1)
    L.new(n1.outputs["Fac"], ramp.inputs[0])
    # darken grooves a little
    mul = N.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"
    mul.inputs[0].default_value = 0.35
    L.new(ramp.outputs["Color"], mul.inputs[6])
    L.new(wv.outputs["Color"], mul.inputs[7])
    L.new(mul.outputs[2], b.inputs["Base Color"])
    setin(b, "Roughness", 0.85)
    bp = N.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = 1.0
    bp.inputs["Distance"].default_value = 0.04
    L.new(wv.outputs["Fac"], bp.inputs["Height"])
    L.new(bp.outputs["Normal"], b.inputs["Normal"])
    return m


def metal_roof(name, color=(0.045, 0.05, 0.055), pitch=0.5, rib=0.07):
    """Profiled steel sheet; ribs every `pitch` metres along world X (down the slope of a
    ridge-along-X roof, vertical on walls facing Y). Wave bands period = 0.314 / scale."""
    m, N, L, b = new_mat(name)
    pos = world_pos(N, L)
    wv = N.new("ShaderNodeTexWave")
    wv.wave_type = "BANDS"; wv.bands_direction = "X"; wv.wave_profile = "SAW"
    wv.inputs["Scale"].default_value = 0.314 / pitch
    setin(wv, "Distortion", 0.0)
    L.new(pos, wv.inputs["Vector"])
    ramp = N.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 1.0 - rib * 1.4
    ramp.color_ramp.elements[1].position = 1.0 - rib * 0.4
    L.new(wv.outputs["Fac"], ramp.inputs[0])
    setin(b, "Base Color", (*color, 1))
    setin(b, "Metallic", 0.55)
    setin(b, "Roughness", 0.45)
    bp = N.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = 0.8
    bp.inputs["Distance"].default_value = 0.03
    L.new(ramp.outputs["Color"], bp.inputs["Height"])
    L.new(bp.outputs["Normal"], b.inputs["Normal"])
    return m


def chainlink_mat(name, rot=45.0, cell=(0.055, 0.055), wire=0.005, color=(0.30, 0.33, 0.30), metal=0.6):
    """Wire mesh: a brick grid (rotated 45 deg for chain-link, 0 for welded panels), holes transparent."""
    m, N, L, b = new_mat(name)
    pos = world_pos(N, L)
    sep = N.new("ShaderNodeSeparateXYZ"); L.new(pos, sep.inputs[0])
    add = N.new("ShaderNodeMath"); add.operation = "ADD"
    L.new(sep.outputs[0], add.inputs[0]); L.new(sep.outputs[1], add.inputs[1])
    comb = N.new("ShaderNodeCombineXYZ")
    L.new(add.outputs[0], comb.inputs[0]); L.new(sep.outputs[2], comb.inputs[1])
    mp = N.new("ShaderNodeMapping")
    mp.inputs["Rotation"].default_value = (0, 0, math.radians(rot))
    L.new(comb.outputs[0], mp.inputs["Vector"])
    br = N.new("ShaderNodeTexBrick"); br.offset = 0.0
    br.inputs["Scale"].default_value = 1.0
    br.inputs["Brick Width"].default_value = cell[0]
    br.inputs["Row Height"].default_value = cell[1]
    br.inputs["Mortar Size"].default_value = wire
    L.new(mp.outputs["Vector"], br.inputs["Vector"])
    setin(b, "Base Color", (*color, 1))
    setin(b, "Metallic", metal); setin(b, "Roughness", 0.5)
    tr = N.new("ShaderNodeBsdfTransparent")
    mix = N.new("ShaderNodeMixShader")
    L.new(br.outputs["Fac"], mix.inputs[0])
    L.new(tr.outputs[0], mix.inputs[1]); L.new(b.outputs[0], mix.inputs[2])
    L.new(mix.outputs[0], N.get("Material Output").inputs["Surface"])
    return m

def solar_mat(name):
    """PV module: dark glass with a light cell grid, laid out on the object's UVs (metres)."""
    m, N, L, b = new_mat(name)
    uvn = N.new("ShaderNodeUVMap"); uvn.uv_map = "UVMap"
    br = N.new("ShaderNodeTexBrick"); br.offset = 0.0
    L.new(uvn.outputs["UV"], br.inputs["Vector"])
    br.inputs["Scale"].default_value = 1.0
    br.inputs["Brick Width"].default_value = 0.166
    br.inputs["Row Height"].default_value = 0.166
    br.inputs["Mortar Size"].default_value = 0.005
    br.inputs["Color1"].default_value = (0.010, 0.013, 0.025, 1)
    br.inputs["Color2"].default_value = (0.014, 0.018, 0.034, 1)
    br.inputs["Mortar"].default_value = (0.16, 0.17, 0.19, 1)
    L.new(br.outputs["Color"], b.inputs["Base Color"])
    setin(b, "Roughness", 0.12)
    setin(b, "Specular IOR Level", 0.7)
    return m


def foliage_mat(name, translucent=0.25):
    m, N, L, b = new_mat(name)
    vc = N.new("ShaderNodeVertexColor"); vc.layer_name = "Col"
    gamma=N.new("ShaderNodeGamma")
    gamma.inputs["Gamma"].default_value=.69
    L.new(vc.outputs["Color"],gamma.inputs["Color"])
    L.new(gamma.outputs[0], b.inputs["Base Color"])
    setin(b, "Roughness", 0.55)
    tr = N.new("ShaderNodeBsdfTranslucent")
    L.new(gamma.outputs[0], tr.inputs["Color"])
    mix = N.new("ShaderNodeMixShader"); mix.inputs[0].default_value = translucent
    L.new(b.outputs[0], mix.inputs[1]); L.new(tr.outputs[0], mix.inputs[2])
    out = N.get("Material Output")
    L.new(mix.outputs[0], out.inputs["Surface"])
    return m


M = {}
M["brick"] = brick_mat("Brick", (0.24, 0.06, 0.035), (0.34, 0.10, 0.06), (0.26, 0.23, 0.20))
M["brick_dark"] = brick_mat("BrickDark", (0.22, 0.06, 0.04), (0.30, 0.09, 0.055), (0.30, 0.27, 0.24))
M["plaster"] = noisy("Plaster", (0.26, 0.26, 0.24), (0.36, 0.35, 0.32), scale=2.5, rough=0.95, bump=0.25, bump_scale=60)
M["concrete"] = noisy("Concrete", (0.20, 0.20, 0.19), (0.32, 0.31, 0.29), scale=4, bump=0.3, bump_scale=30)
M["stone"] = noisy("Plinth", (0.18, 0.17, 0.16), (0.33, 0.31, 0.29), scale=6, bump=0.5, bump_scale=12)
M["roof"] = roof_mat("RoofX", "X")
M["roof_y"] = roof_mat("RoofY", "Y")
M["ridge"] = noisy("RidgeCap", (0.15, 0.15, 0.14), (0.30, 0.30, 0.28), scale=3)
M["wood_dark"] = noisy("WoodDark", (0.10, 0.075, 0.06), (0.20, 0.15, 0.11), scale=8, bump=0.2)
M["pvc"] = simple("PVCWhite", (0.80, 0.80, 0.78), rough=0.35)
M["glass"] = simple("Glass", (0.015, 0.02, 0.025), rough=0.04, spec=0.8)
M["door"] = noisy("DoorRed", (0.11, 0.022, 0.016), (0.15, 0.03, 0.022), scale=20, rough=0.45, bump=0.05)
M["metal"] = simple("GalvMetal", (0.45, 0.46, 0.46), rough=0.45, metal=0.8)
M["fence"] = noisy("FencePaint", (0.20, 0.055, 0.035), (0.30, 0.09, 0.06), scale=12, rough=0.6, bump=0.08)
M["grass"] = noisy("Grass", (0.05, 0.13, 0.02), (0.10, 0.22, 0.04), scale=1.3, rough=0.9, bump=0.6, bump_scale=200)
M["pavers"] = brick_mat("Pavers", (0.20, 0.19, 0.18), (0.29, 0.27, 0.25), (0.10, 0.10, 0.09), bw=0.2, rh=0.1, dirt=0.2, horizontal=True)
M["asphalt"] = noisy("Asphalt", (0.09, 0.09, 0.09), (0.16, 0.16, 0.155), scale=5, bump=0.3, bump_scale=80)
M["pole"] = noisy("PoleWood", (0.20, 0.18, 0.15), (0.33, 0.30, 0.26), scale=6)
M["wire"] = simple("Wire", (0.02, 0.02, 0.02), rough=0.5)
M["bark"] = noisy("Bark", (0.07, 0.05, 0.04), (0.16, 0.12, 0.09), scale=10, bump=0.6)
M["foliage"] = foliage_mat("Foliage")
M["thuja_core"] = noisy("ThujaCore", (0.01, 0.035, 0.008), (0.03, 0.07, 0.015), scale=3, rough=0.9, bump=0.8, bump_scale=15)
M["lilac_core"] = noisy("LilacCore", (0.02, 0.05, 0.01), (0.05, 0.10, 0.02), scale=3, rough=0.9, bump=0.8, bump_scale=15)
M["neighbour"] = noisy("NeighbourWall", (0.66, 0.66, 0.63), (0.74, 0.74, 0.71), scale=2, bump=0.3)
M["gate"] = brick_mat("GatePanels", (0.17, 0.06, 0.04), (0.20, 0.07, 0.045), (0.09, 0.03, 0.02), bw=0.16, rh=4.0, dirt=0.15)
M["slabs"] = brick_mat("DriveSlabs", (0.24, 0.23, 0.21), (0.33, 0.32, 0.29), (0.06, 0.11, 0.03), bw=0.75, rh=0.55, dirt=0.3, horizontal=True)
M["metal_roof"] = metal_roof("MetalRoof")
M["frame_grey"] = simple("FrameGrey", (0.05, 0.05, 0.055), 0.4)
M["post_green"] = simple("PostGreen", (0.05, 0.16, 0.06), 0.5)
M["chainlink"] = chainlink_mat("ChainLink")
M["shed"] = brick_mat("ShedBoards", (0.18, 0.15, 0.12), (0.25, 0.21, 0.17), (0.08, 0.07, 0.06), bw=0.15, rh=3.0, dirt=0.3)

# ---------------------------------------------------------------- image textures (Poly Haven, CC0)
def pbr(name, aid, tint=(1.0, 1.0, 1.0), scale_mul=1.0, normal_strength=1.0, dirt=0.25, rough_mul=1.0):
    """Material from a Poly Haven 2K set (diffuse, OpenGL normal, roughness), mapped through the
    box-projected 'UVMap' at the texture's real-world size. A coarse noise breaks up tiling."""
    info = MANIFEST[aid]
    size = info["size_m"][0] * scale_mul
    m, N, L, b = new_mat(name)
    uvn = N.new("ShaderNodeUVMap"); uvn.uv_map = "UVMap"
    mp = N.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1.0 / size, 1.0 / size, 1.0)
    L.new(uvn.outputs["UV"], mp.inputs["Vector"])

    def tex(key, non_color):
        t = N.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(os.path.join(TEX_DIR, info["maps"][key]), check_existing=True)
        if non_color:
            t.image.colorspace_settings.name = "Non-Color"
        L.new(mp.outputs["Vector"], t.inputs["Vector"])
        return t
    d, r, n = tex("diff", False), tex("rough", True), tex("nor_gl", True)
    # tint and large-scale dirt variation
    pos = world_pos(N, L)
    nz = N.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 0.35
    setin(nz, "Detail", 4.0)
    L.new(pos, nz.inputs["Vector"])
    ramp = N.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.3
    ramp.color_ramp.elements[0].color = (*[t * (1 - dirt) for t in tint], 1)
    ramp.color_ramp.elements[1].position = 0.7
    ramp.color_ramp.elements[1].color = (*tint, 1)
    L.new(nz.outputs["Fac"], ramp.inputs[0])
    mul = N.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"
    mul.inputs[0].default_value = 1.0
    L.new(d.outputs["Color"], mul.inputs[6]); L.new(ramp.outputs["Color"], mul.inputs[7])
    L.new(mul.outputs[2], b.inputs["Base Color"])
    if rough_mul != 1.0:
        rm = N.new("ShaderNodeMath"); rm.operation = "MULTIPLY"; rm.inputs[1].default_value = rough_mul
        L.new(r.outputs["Color"], rm.inputs[0]); L.new(rm.outputs[0], b.inputs["Roughness"])
    else:
        L.new(r.outputs["Color"], b.inputs["Roughness"])
    nm = N.new("ShaderNodeNormalMap"); nm.uv_map = "UVMap"
    nm.inputs["Strength"].default_value = normal_strength
    L.new(n.outputs["Color"], nm.inputs["Color"]); L.new(nm.outputs["Normal"], b.inputs["Normal"])
    return m


MANIFEST = None
if os.path.exists(os.path.join(TEX_DIR, "manifest.json")):
    MANIFEST = json.load(open(os.path.join(TEX_DIR, "manifest.json"), encoding="utf-8"))
    M["brick"] = pbr("Brick", "red_bricks_04", dirt=0.3)
    M["brick_dark"] = pbr("BrickDark", "medieval_red_brick", tint=(0.85, 0.8, 0.8))
    M["plaster"] = pbr("Plaster", "plaster_grey_04", tint=(0.85, 0.85, 0.85))
    M["concrete"] = pbr("Concrete", "concrete_floor_02")
    M["stone"] = pbr("Plinth", "rough_concrete", tint=(0.7, 0.7, 0.68))
    M["roof"] = M["roof_y"] = pbr("Roof", "asbestos_sheet_02", tint=(0.6, 0.58, 0.55), dirt=0.45, normal_strength=2.5)
    M["pavers"] = pbr("Pavers", "concrete_pavers_02", tint=(1.22, 1.38, 1.50))
    M["slabs"] = pbr("DriveSlabs", "overgrown_concrete_pavers")
    M["asphalt"] = pbr("Asphalt", "asphalt_02", tint=(2.24, 2.12, 1.90), scale_mul=1.21)
    M["grass"] = pbr("GroundGrass", "sparse_grass", tint=(.95,2.29,.68),scale_mul=1.6)
    M["shed"] = pbr("ShedBoards", "weathered_planks")
    print("Image textures loaded from", TEX_DIR)
else:
    print("No textures folder found, keeping procedural materials:", TEX_DIR)


def render_mat(name, tint, fallback):
    """Painted render: the grey plaster scan tinted, or a two-tone noise without textures."""
    if MANIFEST:
        return pbr(name, "plaster_grey_04", tint=tint, dirt=0.15)
    return noisy(name, *fallback, scale=2, bump=0.3)

M["render_white"] = noisy("RenderWhite", (.65,.64,.59), (.88,.87,.82),scale=3,bump=.18,bump_scale=120)
M["fresh_white"] = noisy("FreshWhite", (.80,.80,.78), (.90,.90,.88), scale=1.2, bump=.08, bump_scale=120)
M["render_light"] = render_mat("RenderLightGrey", (1.3, 1.3, 1.28), ((0.50, 0.50, 0.48), (0.58, 0.58, 0.56)))
M["render_bluegrey"] = render_mat("RenderBlueGrey", (0.36, 0.42, 0.55), ((0.12, 0.14, 0.18), (0.17, 0.19, 0.24)))
M["render_beige"] = render_mat("RenderBeige", (1.1, 0.95, 0.72), ((0.40, 0.35, 0.27), (0.48, 0.42, 0.33)))
M["sand"] = noisy("Sand", (0.225, 0.172, 0.108), (0.42, 0.345, 0.235), scale=8, bump=0.1, bump_scale=60)
if MANIFEST:
    M["cobbles"] = pbr("Cobbles", "concrete_pavers_02", scale_mul=0.45, tint=(0.75, 0.75, 0.72), dirt=0.45)
    M["pavers_red"] = pbr("PaversRed", "concrete_pavers_02", tint=(1.66, 1.30, 1.27))
    M["concrete_fence"] = pbr("ConcreteBlock", "concrete_floor_02", tint=(0.9, 0.9, 0.9))
    M["pole"] = pbr("PoleConcrete", "concrete_floor_02", tint=(1.1, 1.1, 1.1))
else:
    M["cobbles"] = brick_mat("Cobbles", (0.25, 0.24, 0.22), (0.35, 0.33, 0.30), (0.12, 0.11, 0.10), bw=0.16, rh=0.13, horizontal=True)
    M["pavers_red"] = brick_mat("PaversRed", (0.30, 0.10, 0.08), (0.38, 0.14, 0.11), (0.10, 0.08, 0.07), bw=0.2, rh=0.1, horizontal=True)
    M["concrete_fence"] = M["concrete"]
M["metal_anthracite"] = metal_roof("TrapezAnthracite", (0.03, 0.032, 0.035), pitch=0.2, rib=0.25)
M["metal_brown"] = metal_roof("TrapezBrown", (0.14, 0.06, 0.035), pitch=0.2, rib=0.25)
M["solar"] = solar_mat("Solar")
M["gutter_ochre"] = simple("GutterOchre", (0.42, 0.30, 0.10), 0.5)
M["frame_brown"] = simple("FrameBrown", (0.12, 0.05, 0.025), 0.5)
M["black_metal"] = simple("BlackMetal", (0.015, 0.015, 0.015), 0.4, metal=0.5)
M["dark_trim"] = simple("DarkTrim", (0.04, 0.04, 0.045), 0.5)
M["panel_mesh"] = chainlink_mat("WeldedMesh", rot=0.0, cell=(0.2, 0.05), wire=0.004, color=(0.04, 0.16, 0.06), metal=0.2)
M["render_khaki"] = render_mat("RenderKhaki", (0.80, 0.74, 0.58), ((0.30, 0.28, 0.22), (0.36, 0.33, 0.26)))
M["render_khaki_dark"] = render_mat("RenderKhakiDark", (0.66, 0.62, 0.50), ((0.25, 0.23, 0.19), (0.30, 0.28, 0.23)))
M["render_grey"] = render_mat("RenderGrey", (1.0, 1.0, 0.97), ((0.38, 0.38, 0.36), (0.44, 0.44, 0.42)))
M["render_green"] = render_mat("RenderGreen", (0.55, 0.95, 0.35), ((0.20, 0.35, 0.12), (0.25, 0.42, 0.15)))
M["chainlink_green"] = chainlink_mat("ChainLinkGreen", cell=(0.06, 0.06), wire=0.0032, color=(0.03, 0.10, 0.045), metal=0.1)
M["board_fence"] = brick_mat("BoardFence", (0.12, 0.04, 0.025), (0.16, 0.055, 0.035), (0.03, 0.012, 0.008), bw=0.14, rh=3.0, dirt=0.25)
M["metal_light"] = metal_roof("TrapezLight", (0.42, 0.43, 0.44), pitch=0.2, rib=0.25)
M["car_red"] = simple("CarRed", (0.42, 0.012, 0.012), 0.2, metal=0.3)
M["tyre"] = simple("Tyre", (0.015, 0.015, 0.015), 0.85)
M["paint_white"] = simple("PaintWhite", (0.72, 0.72, 0.70), 0.6)
M["flag_red"] = simple("FlagRed", (0.55, 0.02, 0.03), 0.7)
M["pot"] = simple("Terracotta", (0.33, 0.11, 0.05), 0.8)
M["asphalt_patch"] = (pbr("AsphaltPatch", "asphalt_02", tint=(0.86, 0.83, 0.78)) if MANIFEST
                      else noisy("AsphaltPatch", (0.05, 0.05, 0.05), (0.08, 0.08, 0.08), scale=5))

# ---------------------------------------------------------------- cutters (openings)
cut_mat = M["plaster"]


def cutter(name, bm):
    ob = make_obj(name, bm, cut_mat, c=C_CUT)
    ob.hide_render = True
    ob.display_type = "WIRE"
    return ob

# front windows
for i, cx in enumerate((-WIN_X, WIN_X)):
    bm = bmesh.new(); box(bm, cx - 0.875, cx + 0.875, -0.3, 0.25, 1.35, 2.9)
    cutter(f"cut_win{i}", bm)
# door niche: rectangle with segmental arch
arch_r, arch_cz, nw = 1.3, 1.95, 0.97
pts = [(-nw, -0.2), (nw, -0.2)]
a0 = math.acos(nw / arch_r)
for k in range(17):
    a = a0 + (math.pi - 2 * a0) * k / 16
    pts.append((arch_r * math.cos(a), arch_cz + arch_r * math.sin(a)))
bm = bmesh.new(); prism(bm, pts, "y", -0.3, 0.45); cutter("cut_niche", bm)
# dormer windows
for i, cx in enumerate((-0.7, 0.7)):
    bm = bmesh.new(); box(bm, cx - 0.27, cx + 0.27, -0.3, 0.22, 4.9, 5.85); cutter(f"cut_dwin{i}", bm)
# left gable: side window + two blind slots
bm = bmesh.new(); box(bm, -W / 2 - 0.3, -W / 2 + 0.22, 1.4, 2.35, 1.5, 2.8); cutter("cut_sidewin", bm)
for i, cy in enumerate((3.4, 5.6)):
    bm = bmesh.new(); box(bm, -W / 2 - 0.3, -W / 2 + 0.1, cy - 0.1, cy + 0.1, 5.6, 6.5); cutter(f"cut_slot{i}", bm)
bm = bmesh.new(); box(bm, -W / 2 - 0.3, -W / 2 + 0.22, 4.2, 4.8, 5.6, 6.4); cutter("cut_gablewinL", bm)
# right gable: attic window + two small vents near the peak
bm = bmesh.new(); box(bm, W / 2 - 0.22, W / 2 + 0.3, 5.8, 6.6, 4.65, 5.95); cutter("cut_gablewinR", bm)
for i, cy in enumerate((4.15, 4.85)):
    bm = bmesh.new(); box(bm, W / 2 - 0.1, W / 2 + 0.3, cy - 0.07, cy + 0.07, 6.9, 7.04); cutter(f"cut_ventR{i}", bm)


def add_cuts(ob, coll=None):
    md = ob.modifiers.new("Openings", "BOOLEAN")
    md.operation = "DIFFERENCE"
    md.operand_type = "COLLECTION"
    md.collection = coll or C_CUT
    md.solver = "EXACT"
    try:
        md.material_mode = "TRANSFER"
    except Exception:
        pass

# ---------------------------------------------------------------- main body
bm = bmesh.new()
prism(bm, [(0, 0), (D, 0), (D, H), (D / 2, RZ), (0, H)], "x", -W / 2, W / 2)
body = make_obj("Walls", bm, M["brick"])
add_cuts(body)

bm = bmesh.new(); box(bm, -W / 2 - 0.05, W / 2 + 0.05, -0.05, D + 0.05, 0, 0.55)
plinth = make_obj("Plinth", bm, M["stone"]); add_cuts(plinth)

# dormer (cross gable) flush with the front wall
bm = bmesh.new()
prism(bm, [(-DW, H - 0.1), (DW, H - 0.1), (DW, DEAVE), (0, DRZ), (-DW, DEAVE)], "y", 0.0, D / 2)
dormer = make_obj("Dormer", bm, M["brick"]); add_cuts(dormer)

# plaster window surrounds
for i, cx in enumerate((-WIN_X, WIN_X)):
    bm = bmesh.new(); box(bm, cx - 1.65, cx + 1.65, -0.03, 0.01, 1.0, 3.15)
    p = make_obj(f"WindowPanel{i}", bm, M["plaster"]); add_cuts(p)
# plaster frame round the niche (thin), so the brick arch reads
bm = bmesh.new()
outer = [(-nw - 0.12, 0.0), (nw + 0.12, 0.0)]
for k in range(17):
    a = a0 + (math.pi - 2 * a0) * k / 16
    outer.append(((arch_r + 0.12) * math.cos(a), arch_cz + (arch_r + 0.12) * math.sin(a)))
prism(bm, outer, "y", -0.025, 0.01)
p = make_obj("NicheSurround", bm, M["plaster"]); add_cuts(p)
# brick soldier arch over the niche
bm = bmesh.new()
ring = []
for k in range(17):
    a = a0 + (math.pi - 2 * a0) * k / 16
    ring.append(((arch_r + 0.12) * math.cos(a), arch_cz + (arch_r + 0.12) * math.sin(a)))
ring2 = [((arch_r + 0.38) * math.cos(a0 + (math.pi - 2 * a0) * k / 16),
          arch_cz + (arch_r + 0.38) * math.sin(a0 + (math.pi - 2 * a0) * k / 16)) for k in range(16, -1, -1)]
prism(bm, ring + ring2, "y", -0.04, 0.0)
make_obj("NicheArch", bm, M["brick_dark"])

# cornice: dentil course + projecting band under the eaves, front and back, plus gable bands
bm = bmesh.new()
for y0, y1, sgn in ((-0.12, 0.0, -1), (D, D + 0.12, 1)):
    box(bm, -W / 2 - 0.12, W / 2 + 0.12, y0, y1, H - 0.28, H - 0.12)
    x = -W / 2
    while x < W / 2 - 0.1:
        yy0, yy1 = (-0.07, 0.0) if sgn < 0 else (D, D + 0.07)
        box(bm, x, x + 0.13, yy0, yy1, H - 0.5, H - 0.28)
        x += 0.26
for xs in (-1, 1):
    x0, x1 = (-W / 2 - 0.12, -W / 2) if xs < 0 else (W / 2, W / 2 + 0.12)
    box(bm, x0, x1, -0.12, D + 0.12, H - 0.28, H - 0.12)
# dormer band at its eave line
box(bm, -DW - 0.06, DW + 0.06, -0.08, 0.0, DEAVE - 0.18, DEAVE - 0.02)
make_obj("Cornice", bm, M["brick_dark"])

# ---------------------------------------------------------------- roofs
def roof_plane(name, poly_xy, zfun, mat, thick=0.06, c=None):
    bm = bmesh.new()
    vs = [bm.verts.new((x, y, zfun(x, y))) for x, y in poly_xy]
    f = bm.faces.new(vs)
    f.normal_update()
    if f.normal.z < 0:
        f.normal_flip()
    # UVs in metres: u along the ridge, v down the slope (corrugations run down the slope)
    n = f.normal.copy()
    r = n.cross(Vector((0, 0, 1)))
    r = r.normalized() if r.length > 1e-6 else Vector((1, 0, 0))
    s = n.cross(r).normalized()
    uvl = bm.loops.layers.uv.new("UVMap")
    for lp in f.loops:
        lp[uvl].uv = (lp.vert.co.dot(r), lp.vert.co.dot(s))
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); (c or C_HOUSE).objects.link(ob)
    me.materials.append(mat)
    so = ob.modifiers.new("Thickness", "SOLIDIFY"); so.thickness = thick; so.offset = 1.0
    return ob

XL, XR = -W / 2 - GOV, W / 2 + GOV
front_z = lambda x, y: H + TANP * y + 0.02
back_z = lambda x, y: H + TANP * (D - y) + 0.02
roof_plane("RoofFront", [(XL, -OV), (-DW, -OV), (-DW, 0.05), (DW, 0.05), (DW, -OV), (XR, -OV),
                         (XR, D / 2), (XL, D / 2)], front_z, M["roof"])
roof_plane("RoofBack", [(XL, D / 2), (XR, D / 2), (XR, D + OV), (XL, D + OV)], back_z, M["roof"])
DX = DW + 0.4
dz = lambda x, y: DRZ - DTAN * abs(x) + 0.02
roof_plane("DormerRoofL", [(-DX, -0.45), (0, -0.45), (0, D / 2), (-DX, D / 2)], dz, M["roof_y"])
roof_plane("DormerRoofR", [(0, -0.45), (DX, -0.45), (DX, D / 2), (0, D / 2)], dz, M["roof_y"])

bm = bmesh.new()
cylinder(bm, (XL, D / 2, RZ + 0.06), (XR, D / 2, RZ + 0.06), 0.12, 10)
cylinder(bm, (0, -0.47, DRZ + 0.06), (0, D / 2, DRZ + 0.06), 0.11, 10)
make_obj("RidgeCaps", bm, M["ridge"])
# chimney on the ridge, right of the cross gable
bm = bmesh.new(); box(bm, 3.05, 3.6, D / 2 - 0.25, D / 2 + 0.25, RZ - 1.0, RZ + 0.95)
box(bm, 2.97, 3.68, D / 2 - 0.33, D / 2 + 0.33, RZ + 0.95, RZ + 1.07)
make_obj("Chimney", bm, M["brick_dark"])

# bargeboards on the dormer gable and the main gable verges, fascia board at front eaves
bm = bmesh.new()
for s in (-1, 1):
    pts = [(s * (DX + 0.05), DRZ - DTAN * (DX + 0.05) + 0.08), (0, DRZ + 0.1),
           (0, DRZ - 0.18), (s * (DX + 0.05), DRZ - DTAN * (DX + 0.05) - 0.2)]
    if s > 0:
        pts = pts[::-1]
    prism(bm, pts, "y", -0.5, -0.44)
box(bm, -0.06, 0.06, -0.52, -0.44, DRZ - 0.4, DRZ + 0.35)      # finial post
for xg in (XL, XR):
    for side in (0, 1):
        if side == 0:
            p = [(-OV, H - TANP * OV + 0.08), (D / 2, RZ + 0.1), (D / 2, RZ - 0.15), (-OV, H - TANP * OV - 0.15)]
        else:
            p = [(D / 2, RZ + 0.1), (D + OV, H - TANP * OV + 0.08), (D + OV, H - TANP * OV - 0.15), (D / 2, RZ - 0.15)]
        prism(bm, p, "x", xg - 0.03, xg + 0.03)
for x0, x1 in ((XL, -DW), (DW, XR)):
    box(bm, x0, x1, -OV - 0.04, -OV + 0.0, H - TANP * OV - 0.18, H - TANP * OV + 0.06)
make_obj("Bargeboards", bm, M["wood_dark"])

# gutters + downpipe
bm = bmesh.new()
gz = H - TANP * OV - 0.12
for x0, x1 in ((XL + 0.1, -DW - 0.05), (DW + 0.05, XR - 0.1)):
    cylinder(bm, (x0, -OV - 0.09, gz), (x1, -OV - 0.09, gz), 0.07, 10)
cylinder(bm, (-W / 2 + 0.25, -0.12, 0.25), (-W / 2 + 0.25, -0.12, gz - 0.15), 0.05, 10)
cylinder(bm, (-W / 2 + 0.25, -0.12, gz - 0.15), (-W / 2 + 0.25, -OV - 0.09, gz), 0.05, 10)
cylinder(bm, (W / 2 - 0.25, -0.12, 0.25), (W / 2 - 0.25, -0.12, gz - 0.15), 0.05, 10)
cylinder(bm, (W / 2 - 0.25, -0.12, gz - 0.15), (W / 2 - 0.25, -OV - 0.09, gz), 0.05, 10)
make_obj("Gutters", bm, M["metal"])

# ---------------------------------------------------------------- windows & door
def window(name, x0, x1, z0, z1, depth_at, mull_frac=(), facing="front", fw=0.07, frame_mat=None):
    """PVC frame + glass. For facing 'front' x is horizontal, wall plane at y=depth_at;
    for 'left' the horizontal coordinate is y and the plane is x=depth_at."""
    bm = bmesh.new()

    def B(h0, h1, z_0, z_1, d0, d1, mi):
        if facing == "front":
            box(bm, h0, h1, d0, d1, z_0, z_1, mi)
        else:
            box(bm, d0, d1, h0, h1, z_0, z_1, mi)
    d0, d1 = depth_at - 0.035, depth_at + 0.035
    B(x0, x1, z0, z0 + fw, d0, d1, 0)
    B(x0, x1, z1 - fw, z1, d0, d1, 0)
    B(x0, x0 + fw, z0, z1, d0, d1, 0)
    B(x1 - fw, x1, z0, z1, d0, d1, 0)
    for f in mull_frac:
        xm = x0 + (x1 - x0) * f
        B(xm - fw * 0.7, xm + fw * 0.7, z0, z1, d0, d1, 0)
    B(x0 + fw, x1 - fw, z0 + fw, z1 - fw, depth_at, depth_at + 0.01, 1)
    return make_obj(name, bm, [frame_mat or M["pvc"], M["glass"]])

window("WindowL", -WIN_X - 0.875, -WIN_X + 0.875, 1.35, 2.9, 0.15, (0.33,))
window("WindowR", WIN_X - 0.875, WIN_X + 0.875, 1.35, 2.9, 0.15, (0.67,))
for i, cx in enumerate((-0.7, 0.7)):
    window(f"DormerWin{i}", cx - 0.27, cx + 0.27, 4.9, 5.85, 0.12)
window("SideWin", 1.4, 2.35, 1.5, 2.8, -W / 2 + 0.12, (), facing="left")
window("GableWinL", 4.2, 4.8, 5.6, 6.4, -W / 2 + 0.12, (), facing="left", fw=0.06, frame_mat=M["wood_dark"])
window("GableWinR", 5.8, 6.6, 4.65, 5.95, W / 2 - 0.12, (0.5,), facing="left", fw=0.06, frame_mat=M["wood_dark"])
# sills
bm = bmesh.new()
for cx in (-WIN_X, WIN_X):
    box(bm, cx - 0.95, cx + 0.95, -0.1, 0.12, 1.3, 1.36)
make_obj("Sills", bm, M["metal"])
# slot backs (dark)
bm = bmesh.new()
for cy in (3.4, 5.6):
    box(bm, -W / 2 + 0.09, -W / 2 + 0.1, cy - 0.1, cy + 0.1, 5.6, 6.5)
for cy in (4.15, 4.85):
    box(bm, W / 2 - 0.1, W / 2 - 0.09, cy - 0.07, cy + 0.07, 6.9, 7.04)
make_obj("SlotBacks", bm, simple("Shadow", (0.02, 0.015, 0.012), 1.0))

# steps & landing in the niche
bm = bmesh.new()
box(bm, -1.05, 1.05, -1.05, 0.0, 0.0, 0.23)
box(bm, -1.05, 1.05, -0.72, 0.0, 0.0, 0.46)
box(bm, -nw, nw, -0.39, 0.45, 0.0, 0.69)
make_obj("Steps", bm, M["concrete"])
# door
bm = bmesh.new()
box(bm, -0.55, 0.55, 0.38, 0.45, 0.69, 2.80, 0)       # frame
box(bm, -0.475, 0.475, 0.35, 0.40, 0.70, 2.72, 0)     # leaf
box(bm, 0.05, 0.19, 0.345, 0.36, 1.2, 2.35, 1)        # glass strip
box(bm, -0.36, -0.30, 0.31, 0.35, 1.62, 1.66, 2)      # handle
box(bm, -0.40, -0.36, 0.30, 0.35, 1.5, 1.75, 2)
make_obj("Door", bm, [M["door"], M["glass"], M["metal"]])
# handrail on the right of the steps
bm = bmesh.new()
cylinder(bm, (1.0, -1.0, 0.23), (1.0, -1.0, 1.15), 0.02, 8)
cylinder(bm, (1.0, -0.1, 0.69), (1.0, -0.1, 1.6), 0.02, 8)
cylinder(bm, (1.0, -1.0, 1.15), (1.0, -0.1, 1.6), 0.02, 8)
make_obj("Handrail", bm, simple("RailPaint", (0.03, 0.03, 0.03), 0.4))
# small lamp over the door
bm = bmesh.new(); box(bm, -0.06, 0.06, 0.35, 0.45, 3.0, 3.18)
make_obj("Lamp", bm, M["pvc"])

# ---------------------------------------------------------------- site
LANE_X0, LANE_X1 = -12.6, -8.6            # cobbled lane to the back yards, left of the house
ROAD_Y1 = FENCE_Y - 3.95                  # road edge (kerb side)
ROAD_Y0 = ROAD_Y1 - 6.2                   # far road edge
EAST_END = 330.0                          # the road runs on past the pitch
WEST_END = -275.0
bm = bmesh.new(); box(bm, WEST_END, EAST_END, FENCE_Y - 3.8, 160, -0.2, 0.0)
make_obj("Lawn", bm, M["grass"], c=C_SITE)
bm = bmesh.new(); box(bm, WEST_END, EAST_END, -160, ROAD_Y0 - 0.8, -0.2, 0.0)
make_obj("LawnFarSide", bm, M["grass"], c=C_SITE)
# pavement only from the lane eastwards (none in front of no. 17)
bm = bmesh.new(); box(bm, LANE_X1, 89.5, FENCE_Y - 3.8, FENCE_Y - 2.1, -0.2, 0.06)
make_obj("Sidewalk", bm, M["pavers"], c=C_SITE)
bm = bmesh.new()
for x0, x1 in ((8.1, 11.5), (25.4, 31.0), (38.0, 41.7), (67.6, 73.3), (85.8, 89.5)):  # red pavers where driveways cross the pavement
    box(bm, x0, x1, FENCE_Y - 3.8, FENCE_Y - 1.6, -0.2, 0.062)
make_obj("SidewalkRed", bm, M["pavers_red"], c=C_SITE)
bm = bmesh.new(); box(bm, LANE_X1, EAST_END, FENCE_Y - 3.95, FENCE_Y - 3.8, -0.2, 0.12)
make_obj("Curb", bm, M["concrete"], c=C_SITE)
bm = bmesh.new(); box(bm, WEST_END, EAST_END, ROAD_Y0, ROAD_Y1, -0.2, -0.04)
make_obj("Road", bm, M["asphalt"], c=C_SITE)
bm = bmesh.new()
box(bm, WEST_END, LANE_X1, ROAD_Y1, FENCE_Y - 3.2, -0.2, -0.02)   # sandy shoulder where there is no pavement
box(bm, WEST_END, EAST_END, ROAD_Y0 - 0.8, ROAD_Y0, -0.2, -0.023)        # far-side shoulder
make_obj("Shoulder", bm, M["sand"], c=C_SITE)
bm = bmesh.new(); box(bm, LANE_X0, LANE_X1, ROAD_Y1, 32.0, -0.2, 0.02)
make_obj("Lane", bm, M["cobbles"], c=C_SITE)
bm = bmesh.new(); box(bm, -16.8, -4.6, 21.0, 24.9, -0.2, 0.021)          # worn yard in front of the garage
make_obj("LaneYard", bm, M["cobbles"], c=C_SITE)
bm = bmesh.new()
box(bm, -1.0, 1.0, FENCE_Y, -1.05, -0.2, 0.035)
box(bm, -1.1, -1.0, FENCE_Y, -1.05, -0.2, 0.06)
box(bm, 1.0, 1.1, FENCE_Y, -1.05, -0.2, 0.06)
make_obj("Path", bm, M["pavers"], c=C_SITE)

def fence(bm, p0, p1, h=1.25, spacing=0.135, post_every=2.4):
    p0, p1 = Vector((*p0, 0)), Vector((*p1, 0))
    d = p1 - p0
    L_ = d.length
    u = d.normalized()
    v = Vector((-u.y, u.x, 0))
    def Q(a, b, z):  # a along, b across
        return p0 + u * a + v * b + Vector((0, 0, z))
    def blk(a0, a1, b0, b1, z0, z1):
        vs = [bm.verts.new(Q(a, b, z)) for a, b, z in [(a0, b0, z0), (a1, b0, z0), (a1, b1, z0), (a0, b1, z0),
                                                     (a0, b0, z1), (a1, b0, z1), (a1, b1, z1), (a0, b1, z1)]]
        for f in [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]:
            bm.faces.new([vs[i] for i in f])
    # posts
    n_posts = max(1, round(L_ / post_every))
    for k in range(n_posts + 1):
        a = L_ * k / n_posts
        blk(a - 0.05, a + 0.05, 0.03, 0.13, -0.1, h + 0.05)
    # rails
    for z in (0.28, h - 0.3):
        blk(0, L_, 0.02, 0.06, z, z + 0.08)
    # pickets with rounded-ish tops
    a = 0.08
    while a < L_ - 0.05:
        hw = 0.04
        top = h + random.uniform(-0.01, 0.01)
        prof = [(a - hw, 0.08), (a + hw, 0.08), (a + hw, top - 0.03), (a + hw * 0.5, top), (a - hw * 0.5, top), (a - hw, top - 0.03)]
        v0 = [bm.verts.new(Q(pa, 0.0, pz)) for pa, pz in prof]
        v1 = [bm.verts.new(Q(pa, 0.022, pz)) for pa, pz in prof]
        bm.faces.new(v0); bm.faces.new(v1[::-1])
        for i in range(len(prof)):
            j = (i + 1) % len(prof)
            bm.faces.new([v0[i], v0[j], v1[j], v1[i]])
        a += spacing

bm = bmesh.new()
fence(bm, (-7.6, -0.2), (-7.6, FENCE_Y))
fence(bm, (-7.6, FENCE_Y), (-1.5, FENCE_Y))
fence(bm, (1.5, FENCE_Y), (8.0, FENCE_Y))
fence(bm, (8.0, FENCE_Y), (7.5, -0.15))
make_obj("Fence", bm, M["fence"], c=C_SITE)

# utility poles with street lamps + wires
PX, PY = -6.9, FENCE_Y - 0.45
# The eastern poles were measured on the Street View recording; they do not keep one line.
FIELD_POLE, PITCH_POLE = 163.2, 212.3
POLES = [-231.4, -201.4, -183.4, -165.6, -132.7, -86.6, -50.4, PX, 28.7, 74.0, 118.5, FIELD_POLE, PITCH_POLE, 257.8, 304.0]
# West of the brick house the line leaves the road and follows the garden fences of the terraces.
POLE_Y = {-165.6: -6.1, -132.7: 3.0, -86.6: 2.3, -50.4: .3, 118.5: -5.97, FIELD_POLE: PY, PITCH_POLE: -1.2, 257.8: 1.5, 304.0: 1.6}


def pole(name, x, y):
    bm = bmesh.new()
    # Two concrete webs joined by closely spaced ribs.
    for sign in (-1,1):
        cy=y+sign*.102
        box(bm,x-.105,x+.105,cy-.035,cy+.035,-.2,9.2)
    box(bm,x-.105,x+.105,y-.07,y+.07,-.2,1.7)
    for k in range(12):
        z=1.7+k*.61
        box(bm,x-.105,x+.105,y-.07,y+.07,z,z+.104)
    box(bm,x-.105,x+.105,y-.07,y+.07,8.5,9.2)
    box(bm, x - 0.06, x + 0.06, y - 0.9, y + 0.9, 8.6, 8.72)
    for oy in (-0.8, -0.3, 0.3, 0.8):
        cylinder(bm, (x, y + oy, 8.72), (x, y + oy, 8.85), 0.035, 8)
    cylinder(bm, (x, y, 9.17), (x, y, 9.78), .036, 10)
    cylinder(bm, (x, y, 9.78), (x, y-1.42, 10.36), .036, 10)
    box(bm,x-.117,x+.117,y-1.86,y-1.29,10.29,10.42)
    make_obj(name, bm, M["pole"], c=C_SITE)


for i, x in enumerate(POLES):
    if x in (74,FIELD_POLE): continue  # custom street lamps
    pole("Pole" if x == PX else f"Pole{i}", x, POLE_Y.get(x, PY))


def wire(name, pts):
    cu = bpy.data.curves.new(name, "CURVE"); cu.dimensions = "3D"
    sp = cu.splines.new("POLY"); sp.points.add(len(pts) - 1)
    for p, q in zip(sp.points, pts):
        p.co = (*q, 1)
    cu.bevel_depth = 0.008
    ob = bpy.data.objects.new(name, cu); C_SITE.objects.link(ob)
    cu.materials.append(M["wire"])
    return ob

def sag(a, b, s, n=30):
    a, b = Vector(a), Vector(b)
    return [tuple(a.lerp(b, t) - Vector((0, 0, s * 4 * t * (1 - t)))) for t in (i / n for i in range(n + 1))]

spans = list(zip(POLES[:-1], POLES[1:]))
for si, (xa, xb) in enumerate(spans):
    for k, oy in enumerate((-0.8, -0.3, 0.3, 0.8)):
        wire(f"Wire{si}_{k}", sag((xa, POLE_Y.get(xa, PY) + oy, 8.85), (xb, POLE_Y.get(xb, PY) + oy, 8.85), 0.012 * abs(xb - xa)))
wire("ServiceDrop", sag((PX, PY + 0.8, 8.7), (-W / 2 + 0.6, 1.0, 6.2), 0.25))

# ---------------------------------------------------------------- neighbouring buildings
C_CUT_N = bpy.data.collections.new("CuttersNeighbours"); scene.collection.children.link(C_CUT_N)


def ncutter(name, x0, x1, y0, y1, z0, z1):
    bm = bmesh.new(); box(bm, x0, x1, y0, y1, z0, z1)
    ob = make_obj(name, bm, M["plaster"], c=C_CUT_N)
    ob.hide_render = True
    ob.display_type = "WIRE"


def gable_body(name, x0, x1, y0, y1, h, ridge, mat, axis="x"):
    """Walls + gable ends as one closed prism. axis = direction of the ridge."""
    bm = bmesh.new()
    if axis == "x":
        prism(bm, [(y0, 0.0), (y1, 0.0), (y1, h), ((y0 + y1) / 2, ridge), (y0, h)], "x", x0, x1)
    else:
        prism(bm, [(x0, 0.0), (x1, 0.0), (x1, h), ((x0 + x1) / 2, ridge), (x0, h)], "y", y0, y1)
    return make_obj(name, bm, mat, c=C_SITE)


def gable_roof(name, x0, x1, y0, y1, h, ridge, mat, ov=0.4, gov=0.3, axis="x", gov_lo=None, gov_hi=None):
    """Two roof planes; ov = eave overhang, gov = verge overhang (per end with gov_lo/gov_hi). Returns slope."""
    glo = gov if gov_lo is None else gov_lo
    ghi = gov if gov_hi is None else gov_hi
    if axis == "x":
        ym = (y0 + y1) / 2; t = (ridge - h) / (ym - y0)
        roof_plane(name + "F", [(x0 - glo, y0 - ov), (x1 + ghi, y0 - ov), (x1 + ghi, ym), (x0 - glo, ym)],
                   lambda x, y: h + t * (y - y0) + 0.02, mat, c=C_SITE)
        roof_plane(name + "B", [(x0 - glo, ym), (x1 + ghi, ym), (x1 + ghi, y1 + ov), (x0 - glo, y1 + ov)],
                   lambda x, y: h + t * (y1 - y) + 0.02, mat, c=C_SITE)
    else:
        xm = (x0 + x1) / 2; t = (ridge - h) / (xm - x0)
        roof_plane(name + "L", [(x0 - ov, y0 - glo), (xm, y0 - glo), (xm, y1 + ghi), (x0 - ov, y1 + ghi)],
                   lambda x, y: h + t * (x - x0) + 0.02, mat, c=C_SITE)
        roof_plane(name + "R", [(xm, y0 - glo), (x1 + ov, y0 - glo), (x1 + ov, y1 + ghi), (xm, y1 + ghi)],
                   lambda x, y: h + t * (x1 - x) + 0.02, mat, c=C_SITE)
    return t


def on_slope(bm, x0, x1, s0, s1, eave_y, eave_z, t, off0, off1, mi=0):
    """Box lying on a front roof slope z = eave_z + t * s (s = horizontal distance from eave_y),
    from off0 to off1 above it along the slope normal."""
    n = Vector((0, -t, 1)).normalized()
    def P(x, s, off):
        return Vector((x, eave_y + s, eave_z + t * s)) + n * off
    cs = [(x0, s0), (x1, s0), (x1, s1), (x0, s1)]
    v = [bm.verts.new(P(x, s, off0)) for x, s in cs] + [bm.verts.new(P(x, s, off1)) for x, s in cs]
    for f in [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]:
        bm.faces.new([v[i] for i in f]).material_index = mi


def chainlink(name, p0, p1, h=1.3, post_every=2.5, mesh_mat=None, kerb=True):
    p0, p1 = Vector((*p0, 0)), Vector((*p1, 0))
    L_ = (p1 - p0).length
    bm = bmesh.new()
    n = max(1, round(L_ / post_every))
    for k in range(n + 1):
        q = p0.lerp(p1, k / n)
        cylinder(bm, (q.x, q.y, 0.0), (q.x, q.y, h + 0.1), 0.03, 8)
    cylinder(bm, (p0.x, p0.y, h), (p1.x, p1.y, h), 0.02, 8)
    make_obj(name + "_posts", bm, M["post_green"], c=C_SITE)
    bm = bmesh.new()
    vs = [bm.verts.new(v) for v in [(p0.x, p0.y, 0.15), (p1.x, p1.y, 0.15), (p1.x, p1.y, h), (p0.x, p0.y, h)]]
    bm.faces.new(vs)
    make_obj(name + "_mesh", bm, mesh_mat or M["chainlink"], c=C_SITE, recalc=False)
    if kerb:
        bm = bmesh.new()
        u = (p1 - p0).normalized(); v = Vector((-u.y, u.x, 0)) * 0.08
        vs = [bm.verts.new(p) for p in (p0 - v, p1 - v, p1 + v, p0 + v)]
        vs2 = [bm.verts.new(p.co + Vector((0, 0, 0.15))) for p in vs]
        bm.faces.new(vs2)
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new([vs[i], vs[j], vs2[j], vs2[i]])
        make_obj(name + "_kerb", bm, M["concrete"], c=C_SITE)


# The metal gate and threshold are generated by brama.py.
# driveway: concrete-slab track on the left, grass between, sandy track on the right
bm = bmesh.new(); box(bm, 8.15, 9.3, FENCE_Y - 1.6, 0.02, -0.2, 0.03)
make_obj("DriveTrackSlabs", bm, M["slabs"], c=C_SITE)
bm = bmesh.new(); box(bm, 10.1, 11.4, FENCE_Y - 1.6, 0.02, -0.2, 0.02)
make_obj("DriveTrackSand", bm, M["sand"], c=C_SITE)

# ---- white neighbour house (right): render with pilasters and frieze, trapezoid steel roof, PV
NX0, NX1, NY0, NY1, NH, NRZ = 13.3, 25.35, -3.4, 5.6, 3.6, 7.85
NT = (NRZ - NH) / ((NY1 - NY0) / 2)
NL = NX1 - NX0
NYM = (NY0 + NY1) / 2
nb = gable_body("NeighbourHouse", NX0, NX1, NY0, NY1, NH, NRZ, M["fresh_white"])
add_cuts(nb, C_CUT_N)
NWIN = [(14.85, 1.45), (18.3, 1.45), (22.2, 1.45)]        # front windows: centre x, width
for i, (cx, w) in enumerate(NWIN):
    ncutter(f"cut_nwin{i}", cx - w / 2, cx + w / 2, NY0 - 0.3, NY0 + 0.2, 1.15, 2.55)
    window(f"NeighbourWin{i}", cx - w / 2, cx + w / 2, 1.15, 2.55, NY0 + 0.12, (0.5,), frame_mat=M["frame_grey"], fw=0.08)
ncutter("cut_nwinG", NX0 - 0.3, NX0 + 0.2, 0.7, 1.5, 4.7, 5.6)
window("NeighbourWinG", 0.7, 1.5, 4.7, 5.6, NX0 + 0.12, (), facing="left", frame_mat=M["frame_grey"], fw=0.07)
bm = bmesh.new()
for cx, w in NWIN:
    box(bm, cx - w / 2 - 0.05, cx + w / 2 + 0.05, NY0 - 0.08, NY0 + 0.1, 1.08, 1.15)
make_obj("NeighbourSills", bm, M["dark_trim"], c=C_SITE)
bm = bmesh.new()
box(bm, NX0 - 0.06, NX1 + 0.06, NY0 - 0.07, NY0 + 0.01, NH - 0.45, NH)          # frieze under the eaves
for px in (NX0, NX0 + NL / 3, NX0 + 2 * NL / 3, NX1):                           # pilasters
    box(bm, max(NX0 - 0.06, px - 0.25), min(NX1 + 0.06, px + 0.25), NY0 - 0.07, NY0 + 0.01, 0.63, NH - 0.45)
make_obj("NeighbourRelief", bm, M["fresh_white"], c=C_SITE)
bm = bmesh.new(); box(bm, NX0 - 0.04, NX1 + 0.04, NY0 - 0.04, NY1 + 0.04, 0.0, 0.58)
make_obj("NeighbourPlinth", bm, M["fresh_white"], c=C_SITE)
bm = bmesh.new(); box(bm, NX0 - 0.09, NX1 + 0.09, NY0 - 0.1, NY1 + 0.09, 0.58, 0.63)
make_obj("NeighbourPlinthLedge", bm, M["dark_trim"], c=C_SITE)
gable_roof("NeighbourRoof", NX0, NX1, NY0, NY1, NH, NRZ, M["metal_anthracite"], ov=0.45, gov=0.35)
bm = bmesh.new()
cylinder(bm, (NX0 - 0.35, NY0 - 0.55, NH - 0.45 * NT - 0.08), (NX1 + 0.35, NY0 - 0.55, NH - 0.45 * NT - 0.08), 0.07, 10)
cylinder(bm, (NX0 - 0.35, NYM, NRZ + 0.06), (NX1 + 0.35, NYM, NRZ + 0.06), 0.1, 8)
make_obj("NeighbourGutterRidge", bm, M["dark_trim"], c=C_SITE)
cosN = 1 / math.sqrt(1 + NT * NT)          # horizontal run per metre measured on the slope
bm = bmesh.new()


def pv_grid(x0, s_top, cols, rows, pw, ph):
    """PV modules: pw along the ridge, ph down the slope (m); s_top = horizontal run from eave to top edge."""
    for c_ in range(cols):
        for r_ in range(rows):
            xa = x0 + c_ * (pw + 0.02)
            s1 = s_top - r_ * (ph + 0.02) * cosN
            on_slope(bm, xa, xa + pw, s1 - ph * cosN, s1, NY0, NH, NT, 0.10, 0.14)

pv_grid(18.55, 2.95, 2, 2, 1.14, 0.95)    # small block by the chimney
pv_grid(21.42, 3.36, 3, 2, 1.15, 1.93)    # large block up to the gable
make_obj("NeighbourPV", bm, M["solar"], c=C_SITE)
bm = bmesh.new()
for cx in (18.05, 20.99):                  # roof windows
    on_slope(bm, cx - 0.39, cx + 0.39, 1.5, 1.5 + 1.18 * cosN, NY0, NH, NT, 0.08, 0.2, 0)
    on_slope(bm, cx - 0.31, cx + 0.31, 1.56, 1.5 + 1.1 * cosN, NY0, NH, NT, 0.2, 0.21, 1)
make_obj("NeighbourSkylights", bm, [M["dark_trim"], M["glass"]], c=C_SITE)
bm = bmesh.new(); box(bm, 19.65, 20.15, NYM - 0.25, NYM + 0.25, NRZ - 1.0, NRZ + 0.75)
make_obj("NeighbourChimney", bm, M["brick_dark"], c=C_SITE)
bm = bmesh.new()
cylinder(bm, (19.9, NYM, NRZ + 0.75), (19.9, NYM, NRZ + 0.95), 0.08, 10)
cylinder(bm, (19.9, NYM, NRZ + 0.95), (19.9, NYM, NRZ + 1.25), 0.16, 14, r1=0.12)
make_obj("NeighbourTurbine", bm, M["metal"], c=C_SITE)
chainlink("ChainLinkS", (11.5, -5.05), (24.5, -5.5))
chainlink("ChainLinkW", (11.5, -5.05), (NX0, NY0 - 0.05))
chainlink("ChainLinkE", (24.5, -5.5), (NX1, NY0 - 0.05))
# open gravel drive east of the neighbour, grey concrete panel fence behind; the gate and porch are in srodek.py
GY = NY0 + 0.6
bm = bmesh.new(); box(bm, 25.4, 30.4, FENCE_Y - 2.1, 9.0, -0.2, 0.02)
make_obj("EastGravelPath", bm, M["sand"], c=C_SITE)
bm = bmesh.new(); box(bm, 30.5, 30.6, GY, 14.0, 0.0, 1.8)
make_obj("ConcretePanelFence", bm, M["concrete_fence"], c=C_SITE)

# ---- house no. 17: long two-storey terrace (four dwellings) west of the lane.
#      Both ends are 1.5-storey (roof down to the ground floor), the middle has a full upper floor
#      with an asbestos pent skirt between the storeys.
# Measured on the third recording: 37.3 m long; west of the lane it turns away from the road by 7.4 degrees.
# Built square to the street here, turned in zachod_uklad.py.
HX0, HXW, HXM, HX1 = -54.9, -52.0, -23.7, -17.6   # west gable | west catslide | two-storey middle | east catslide
HY0, HY1 = -0.6, 8.4
HYM = (HY0 + HY1) / 2
HG = 3.0                                  # top of the ground floor render
HA, HB, HR = 5.2, 3.2, 8.2                # eaves of the middle part, eaves of the end parts, ridge
HXC = HX1 - 25.3                               # ground-floor colour changes here (khaki west, blue-grey east)
hW = gable_body("House17West", HX0, HXW, HY0, HY1, HB, HR, M["render_khaki"])
hA = gable_body("House17Mid", HXW, HXM, HY0, HY1, HA, HR, M["render_khaki"])
hB = gable_body("House17East", HXM, HX1, HY0, HY1, HB, HR, M["render_beige"])
bm = bmesh.new(); box(bm, HX0 - 0.03, HXC, HY0 - 0.03, HY1 + 0.03, 0.0, HG)
gk = make_obj("House17GroundW", bm, M["render_khaki_dark"], c=C_SITE)
bm = bmesh.new(); box(bm, HXC, HX1 + 0.03, HY0 - 0.03, HY1 + 0.03, 0.0, HG)
gf = make_obj("House17Ground", bm, M["render_bluegrey"], c=C_SITE)
bm = bmesh.new(); box(bm, HX0 - 0.06, HX1 + 0.06, HY0 - 0.06, HY1 + 0.06, 0.0, 0.4)
make_obj("House17Plinth", bm, M["stone"], c=C_SITE)
for ob in (hW, hA, hB, gk, gf):
    add_cuts(ob, C_CUT_N)
tW = gable_roof("House17RoofW", HX0, HXW, HY0, HY1, HB, HR, M["roof"], ov=0.45, gov_lo=0.35, gov_hi=0.0)
tA = gable_roof("House17RoofM", HXW, HXM, HY0, HY1, HA, HR, M["roof"], ov=0.45, gov_lo=0.0, gov_hi=0.0)
tB = gable_roof("House17RoofE", HXM, HX1, HY0, HY1, HB, HR, M["roof"], ov=0.45, gov_lo=0.0, gov_hi=0.35)
roof_plane("House17Pent", [(HXW, HY0 - 0.65), (HXM, HY0 - 0.65), (HXM, HY0), (HXW, HY0)],
           lambda x, y: HG + 0.25 + 0.55 * (y - HY0), M["roof"], c=C_SITE)
bm = bmesh.new()
box(bm, HXW, HXM, HY0 - 0.72, HY0 - 0.66, HG - 0.3, HG - 0.1)          # ochre board under the pent skirt
make_obj("House17PentBoard", bm, M["gutter_ochre"], c=C_SITE)
bm = bmesh.new()
cylinder(bm, (HX0 - 0.35, HYM, HR + 0.06), (HX1 + 0.35, HYM, HR + 0.06), 0.11, 8)
make_obj("House17Ridge", bm, M["ridge"], c=C_SITE)

W17 = []   # (name, facing, h0, h1, z0, z1, mullions, frame)
for i, (u, w, fr) in enumerate([(35.5, 1.6, "pvc"), (31.5, 1.6, "pvc"), (27.0, 1.45, "pvc"), (22.4, 1.4, "pvc"),
                                (18.1, 1.6, "pvc"), (13.6, 1.75, "frame_brown"), (8.8, 2.1, "pvc"), (4.1, 2.1, "pvc")]):
    W17.append((f"W17g{i}", "front", HX1 - u - w / 2, HX1 - u + w / 2, 0.9, 2.25, (0.5,), M[fr]))
for i, (u, w) in enumerate(((31.8, 1.0), (27.1, 1.05), (22.8, 1.15), (18.2, 1.2), (13.6, 1.3), (8.8, 1.55))):
    W17.append((f"W17u{i}", "front", HX1 - u - w / 2, HX1 - u + w / 2, 3.55, 4.9, (0.5,), M["pvc"]))
W17 += [("W17e0", "east", 1.9, 2.8, 4.6, 5.7, (), M["pvc"]),
        ("W17e1", "east", 4.0, 4.9, 4.6, 5.7, (), M["pvc"]),
        ("W17e2", "east", 5.4, 6.3, 1.0, 2.1, (), M["pvc"])]
bm = bmesh.new()
for nm, face, h0, h1, z0, z1, mull, fm in W17:
    if face == "front":
        ncutter("cut_" + nm, h0, h1, HY0 - 0.3, HY0 + 0.18, z0, z1)
        window(nm, h0, h1, z0, z1, HY0 + 0.1, mull, frame_mat=fm)
        box(bm, h0 - 0.05, h1 + 0.05, HY0 - 0.1, HY0 + 0.1, z0 - 0.06, z0)
    elif face == "east":
        ncutter("cut_" + nm, HX1 - 0.18, HX1 + 0.3, h0, h1, z0, z1)
        window(nm, h0, h1, z0, z1, HX1 - 0.1, mull, facing="left", frame_mat=fm)
        box(bm, HX1 - 0.1, HX1 + 0.1, h0 - 0.05, h1 + 0.05, z0 - 0.06, z0)
    else:
        ncutter("cut_" + nm, HX0 - 0.3, HX0 + 0.18, h0, h1, z0, z1)
        window(nm, h0, h1, z0, z1, HX0 + 0.1, mull, facing="left", frame_mat=fm)
        box(bm, HX0 - 0.1, HX0 + 0.1, h0 - 0.05, h1 + 0.05, z0 - 0.06, z0)
make_obj("House17Sills", bm, M["metal"], c=C_SITE)

bm = bmesh.new()                                         # ochre gutters and downpipes
gzA, gzB = HA - 0.45 * tA - 0.1, HB - 0.45 * tB - 0.1
cylinder(bm, (HXW, HY0 - 0.55, gzA), (HXM, HY0 - 0.55, gzA), 0.065, 10)
cylinder(bm, (HX0 - 0.35, HY0 - 0.55, gzB), (HXW, HY0 - 0.55, gzB), 0.065, 10)
cylinder(bm, (HXM, HY0 - 0.55, gzB), (HX1 + 0.35, HY0 - 0.55, gzB), 0.065, 10)
cylinder(bm, (HXW, HY0 - 0.78, HG - 0.12), (HXM, HY0 - 0.78, HG - 0.12), 0.05, 8)   # small gutter on the pent
for dx in (HXW + .1, HX1 - 21.0, HXM - .1):
    cylinder(bm, (dx, HY0 - 0.6, 0.1), (dx, HY0 - 0.6, gzA), 0.045, 8)
cylinder(bm, (HX1 - 0.2, HY0 - 0.1, 0.1), (HX1 - 0.2, HY0 - 0.1, gzB), 0.045, 8)
cylinder(bm, (HX0 + 0.2, HY0 - 0.1, 0.1), (HX0 + 0.2, HY0 - 0.1, gzB), 0.045, 8)
make_obj("House17Gutters", bm, simple("GutterOldOchre", (0.21, 0.145, 0.06), 0.65), c=C_SITE)

bm = bmesh.new()                                         # six chimneys, two on the front slope
for u, dy, h in ((32.1, -.6, .5), (24.6, -.6, .5), (16.1, .5, .25), (5.9, -.6, .62)):
    cx = HX1 - u
    box(bm, cx - 0.36, cx + 0.36, HYM + dy - 0.68, HYM + dy + 0.68, HR - 2.2, HR + h)
    box(bm, cx - 0.42, cx + 0.42, HYM + dy - 0.74, HYM + dy + 0.74, HR + h, HR + h + .07)
box(bm, HX1 - 15.25, HX1 - 14.55, HYM - 1.75, HYM - 1.05, HR - 2.6, HR + 0.6, 1)   # clad in dark sheet
make_obj("House17Chimneys", bm, [M["render_khaki"], M["metal_anthracite"]], c=C_SITE)


def dish(bm, x, y_wall, z, r=0.3, yaw=0.3):
    """Satellite dish on a wall bracket, tilted up towards the south-west sky."""
    c = Vector((x, y_wall - 0.42, z))
    d = Vector((math.sin(yaw), -math.cos(yaw), 0.55)).normalized()
    cylinder(bm, (x, y_wall, z), c, 0.02, 6)                      # bracket arm
    cylinder(bm, c - d * 0.06, c + d * 0.08, 0.04, 16, r1=r)       # dish
    side = d.cross(Vector((0, 0, 1))).normalized()
    rim = c + d * 0.08 - Vector((0, 0, 1)).cross(side) * r * 0.0 - Vector((0, 0, r * 0.9))
    f = c + d * 0.38
    cylinder(bm, rim, f, 0.012, 6)                                 # LNB arm
    cylinder(bm, f - d * 0.04, f + d * 0.06, 0.035, 8)             # LNB

bm = bmesh.new()
for x, z, r in ((HX0 + .3, 2.5, 0.36), (HX1 - 33.4, 2.75, 0.4), (HX1 - 32.9, 4.6, 0.4),
                (HX1 - 14.7, 2.75, 0.38), (HX1 - 12.2, 4.45, 0.4)):
    dish(bm, x, HY0, z, r)
make_obj("House17Dishes", bm, M["pvc"], c=C_SITE)
bm = bmesh.new()                                         # two Yagi TV aerials on wall brackets
for ax in (HX1 - 19.6, HX1 - 16.9):
    y = HY0 - 0.35
    cylinder(bm, (ax, HY0, 4.1), (ax, y, 4.1), 0.015, 6)
    cylinder(bm, (ax, y, 3.95), (ax, y, 5.35), 0.02, 6)
    cylinder(bm, (ax - 0.75, y, 5.2), (ax + 0.75, y, 5.2), 0.012, 6)
    for k in range(11):
        ex = ax - 0.7 + k * 0.14
        hw = 0.28 - k * 0.012
        cylinder(bm, (ex, y - hw, 5.2), (ex, y + hw, 5.2), 0.006, 4)
make_obj("House17Aerials", bm, M["metal"], c=C_SITE)
bm = bmesh.new()                                         # split air-conditioner outdoor unit
box(bm, HX1 - 29.95, HX1 - 29.1, HY0 - 0.32, HY0 - 0.02, 1.7, 2.26)
make_obj("House17AC", bm, M["pvc"], c=C_SITE)
bm = bmesh.new()
cylinder(bm, (HX1 - 29.7, HY0 - 0.33, 1.98), (HX1 - 29.7, HY0 - 0.31, 1.98), 0.19, 18)
make_obj("House17ACGrille", bm, M["dark_trim"], c=C_SITE)
# national flag on a short pole from the wall
bm = bmesh.new()
pa, pb = Vector((HX1 - 27.6, HY0, 2.2)), Vector((HX1 - 27.6, HY0 - 1.05, 3.0))
cylinder(bm, pa, pb, 0.015, 6)
make_obj("FlagPole", bm, M["pvc"], c=C_SITE)
for nm, z_off, mat in (("FlagWhite", 0.0, "paint_white"), ("FlagRed", 0.32, "flag_red")):
    bm = bmesh.new()
    a = pa.lerp(pb, 0.35) - Vector((0, 0, z_off)); b_ = pb - Vector((0, 0, z_off))
    quad = [a, b_ + Vector((0.08, 0, -0.03)), b_ + Vector((0.08, 0, -0.35)), a - Vector((0, 0, 0.32))]
    vs = [bm.verts.new(p) for p in quad]
    vs2 = [bm.verts.new(p + Vector((0.005, 0, 0))) for p in quad]
    bm.faces.new(vs); bm.faces.new(vs2[::-1])
    make_obj(nm, bm, M[mat], c=C_SITE, recalc=False)
# house number on the east end of the facade
cu = bpy.data.curves.new("House17Number", "FONT"); cu.body = "17"; cu.size = 0.32; cu.extrude = 0.01
cu.align_x = "CENTER"
tob = bpy.data.objects.new("House17Number", cu); C_SITE.objects.link(tob)
tob.location = (HX1 - .95, HY0 - 0.04, 2.35); tob.rotation_euler = (math.radians(90), 0, 0)
cu.materials.append(M["dark_trim"])

# green chain-link fence in front of the whole terrace, gravel parking at the west end
chainlink("Fence17", (HX0 + .8, FENCE_Y), (HX1 - .9, FENCE_Y), h=1.1, mesh_mat=M["chainlink_green"], kerb=False)
chainlink("Fence17RetW", (HX0 + .8, FENCE_Y), (HX0 + .8, HY0 - 0.1), h=1.1, mesh_mat=M["chainlink_green"], kerb=False)
bm = bmesh.new()                                         # green frames, thin rusty posts between them
n, w = 15, (HX1 - .9 - HX0 - .8) / 15
for k in range(n + 1):
    x = HX0 + .8 + w * k
    box(bm, x - .03, x + .03, FENCE_Y - .05, FENCE_Y + .01, 0, 1.22)
    if k < n:
        for z in (.12, 1.12):
            box(bm, x, x + w, FENCE_Y - .045, FENCE_Y - .005, z, z + .045)
        box(bm, x + w / 2 - .02, x + w / 2 + .02, FENCE_Y + .01, FENCE_Y + .05, 0, 1.15, 1)
make_obj("Fence17Frames", bm, [simple("PostDarkGreen", (0.012, 0.05, 0.022), 0.6), M["frame_brown"]], c=C_SITE)



def car(name, x0, y0, body_mat):
    """Generic estate car (no particular make), front towards +x."""
    bm = bmesh.new()
    prism(bm, [(0.0, 0.32), (4.65, 0.32), (4.7, 0.62), (4.6, 1.02), (1.05, 1.02), (0.15, 0.9), (0.0, 0.62)], "y", 0.0, 1.76)
    prism(bm, [(1.08, 1.0), (4.55, 1.0), (4.5, 1.42), (1.9, 1.44)], "y", 0.05, 1.71, 1)   # glasshouse
    box(bm, 1.95, 4.48, 0.06, 1.70, 1.42, 1.47)                                         # roof skin
    box(bm, 2.75, 2.85, 0.04, 1.72, 1.0, 1.43)                                          # B pillars
    for v in bm.verts:
        v.co.x = x0 + 4.7 - v.co.x       # front at +x
        v.co.y += y0
    make_obj(name, bm, [body_mat, M["glass"]], c=C_SITE)
    bm = bmesh.new()
    for wx in (0.85, 3.8):
        for wy, d in ((0.0, 1), (1.76, -1)):
            cx, cy = x0 + 4.7 - wx, y0 + wy
            cylinder(bm, (cx, cy - 0.12 * d, 0.32), (cx, cy + 0.12 * d, 0.32), 0.32, 18)
    make_obj(name + "_wheels", bm, M["tyre"], c=C_SITE)
    bm = bmesh.new()
    for lx in (0.02, 4.62):
        box(bm, x0 + lx, x0 + lx + 0.06, y0 + 0.15, y0 + 0.45, 0.72, 0.85)
        box(bm, x0 + lx, x0 + lx + 0.06, y0 + 1.31, y0 + 1.61, 0.72, 0.85)
    make_obj(name + "_lights", bm, M["pvc"], c=C_SITE)

# Both estate cars are placed in zachod.py.
# entrance porch on the lane side, wooden canopy, steps, terrace with picket fence
PY0, PY1 = HY0 + 0.2, HY0 + 3.6
bm = bmesh.new(); box(bm, HX1, HX1 + 1.9, PY0, PY1, 0.0, 2.7)
make_obj("House17Porch", bm, M["render_bluegrey"], c=C_SITE)
roof_plane("House17PorchRoof", [(HX1 - 0.05, PY0 - 1.15), (HX1 + 2.25, PY0 - 1.15), (HX1 + 2.25, PY1 + 0.2),
                                (HX1 - 0.05, PY1 + 0.2)], lambda x, y: 2.95 - 0.12 * (x - HX1), M["metal_brown"], c=C_SITE)
bm = bmesh.new()
for py in (PY0 + 0.6, PY1 - 0.7):                          # hanging flower pots on the porch
    box(bm, HX1 + 1.9, HX1 + 2.12, py - 0.12, py + 0.12, 1.75, 1.95)
make_obj("House17Pots", bm, M["pot"], c=C_SITE)
bm = bmesh.new()
for py in (PY0 + 0.6, PY1 - 0.7):
    box(bm, HX1 + 1.93, HX1 + 2.18, py - 0.15, py + 0.15, 1.95, 2.1)
make_obj("House17PotFlowers", bm, M["flag_red"], c=C_SITE)
bm = bmesh.new()
box(bm, HX1 + .35, HX1 + 1.3, PY0 - 0.04, PY0, 0.15, 2.2)          # door
box(bm, HX1 - .15, HX1 + 2.25, PY0 - 1.0, PY0, 2.36, 2.46)         # canopy
for cx in (HX1 - .1, HX1 + 2.2):
    box(bm, cx - 0.05, cx + 0.05, PY0 - 1.0, PY0 - 0.9, 0.15, 2.36)
make_obj("House17Door", bm, M["frame_brown"], c=C_SITE)
window("House17PorchWin", PY0 + 1.4, PY0 + 2.2, 1.1, 2.0, HX1 + 1.93, (), facing="left")
bm = bmesh.new(); box(bm, HX1 + .15, HX1 + 1.5, PY0 - 1.0, PY0, 0.0, 0.15)
make_obj("House17Step", bm, M["concrete"], c=C_SITE)
bm = bmesh.new(); box(bm, HX1 - .8, HX1 + 3.0, -4.25, PY0, -0.2, 0.04)
make_obj("House17Terrace", bm, M["pavers"], c=C_SITE)
bm = bmesh.new()
fence(bm, (HX1 + 3.0, PY0), (HX1 + 3.0, -4.3), h=1.0)
fence(bm, (HX1 + 3.0, -4.3), (HX1 - .85, -4.3), h=1.0)
make_obj("House17TerraceFence", bm, M["fence"], c=C_SITE)
bm = bmesh.new()                                             # bench and table on the terrace
fx = HX1 + 2.35
box(bm, fx - 1.6, fx, -1.95, -1.55, 0.42, 0.48); box(bm, fx - 1.6, fx, -1.55, -1.5, 0.48, 0.9)
box(bm, fx - 1.5, fx - .1, -3.1, -2.3, 0.72, 0.77)
for lx, ly in ((fx - 1.45, -3.05), (fx - .15, -3.05), (fx - 1.45, -2.35), (fx - .15, -2.35)):
    box(bm, lx - 0.03, lx + 0.03, ly - 0.03, ly + 0.03, 0.0, 0.72)
make_obj("House17Furniture", bm, M["frame_brown"], c=C_SITE)

# ---- back yards: wooden shed, brick barn, garages and sheds at the end of the lane
bm = bmesh.new(); prism(bm, [(11.0, 0.0), (14.6, 0.0), (14.6, 2.1), (11.0, 2.6)], "x", -8.2, -5.0)
make_obj("Shed", bm, M["shed"], c=C_SITE)
roof_plane("ShedRoof", [(-8.45, 10.75), (-4.75, 10.75), (-4.75, 14.85), (-8.45, 14.85)],
           lambda x, y: 2.64 - 0.139 * (y - 11.0), M["metal_brown"], c=C_SITE)
gable_body("BrickBarn", -3.0, 5.0, 15.5, 23.5, 3.2, 6.4, M["brick"], axis="y")
gable_roof("BrickBarnRoof", -3.0, 5.0, 15.5, 23.5, 3.2, 6.4, M["roof"], ov=0.35, gov=0.25, axis="y")
gable_body("Garage", -15.0, -8.8, 25.0, 31.0, 2.5, 3.3, M["metal_brown"])
gable_roof("GarageRoof", -15.0, -8.8, 25.0, 31.0, 2.5, 3.3, M["metal_brown"], ov=0.25, gov=0.15)
bm = bmesh.new()
for gx in (-14.4, -11.6):
    box(bm, gx, gx + 2.4, 24.94, 25.0, 0.05, 2.15)
make_obj("GarageDoors", bm, M["gate"], c=C_SITE)
bm = bmesh.new(); box(bm, -16.6, -13.0, 13.0, 17.4, 0.0, 2.6)
make_obj("BlockShed", bm, M["concrete_fence"], c=C_SITE)
bm = bmesh.new(); box(bm, -16.75, -12.85, 12.85, 17.55, 2.6, 2.72)
make_obj("BlockShedRoof", bm, M["dark_trim"], c=C_SITE)
bm = bmesh.new(); box(bm, -13.02, -12.97, 14.2, 15.1, 0.05, 2.1)
make_obj("BlockShedDoor", bm, M["pvc"], c=C_SITE)
bm = bmesh.new(); box(bm, -16.6, -13.0, 17.6, 20.6, 0.0, 2.4)
make_obj("WhiteOutbuilding", bm, M["render_white"], c=C_SITE)
bm = bmesh.new(); box(bm, -16.75, -12.85, 17.45, 20.75, 2.4, 2.5)
make_obj("WhiteOutbuildingRoof", bm, M["dark_trim"], c=C_SITE)

# ---------------------------------------------------------------- the other side of the street
SY = ROAD_Y0                 # far road edge
FY_S = SY - 8.2              # line of board fences behind the wide grass verge


def board_fence(name, x0, x1, y, h=1.75):
    """Close-boarded fence facing the road (+y); rails and posts on the private side."""
    bm = bmesh.new()
    box(bm, x0, x1, y - 0.02, y + 0.02, 0.04, h)
    n = max(1, round((x1 - x0) / 2.5))
    for k in range(n + 1):
        px = x0 + (x1 - x0) * k / n
        box(bm, px - 0.05, px + 0.05, y - 0.12, y - 0.02, 0.0, h + 0.05, 1)
    for z in (0.3, h - 0.35):
        box(bm, x0, x1, y - 0.08, y - 0.02, z, z + 0.08, 1)
    box(bm, x0, x1, y - 0.03, y + 0.05, h, h + 0.04, 1)                     # capping strip
    make_obj(name, bm, [M["board_fence"], M["wood_dark"]], c=C_SITE)





def flat_windows(name, specs, y_face, sign=1, frame=None):
    """Windows drawn on a wall plane y = y_face (no cut-outs): frame slab, glass, mullion."""
    bm = bmesh.new()
    def B(x0, x1, z0, z1, off, mi):
        a, b = sorted((y_face, y_face + sign * off))
        box(bm, x0, x1, a, b, z0, z1, mi)
    for x0, x1, z0, z1 in specs:
        B(x0, x1, z0, z1, 0.03, 0)
        B(x0 + 0.07, x1 - 0.07, z0 + 0.07, z1 - 0.07, 0.035, 1)
        if x1 - x0 > 1.0:
            xm = (x0 + x1) / 2
            B(xm - 0.035, xm + 0.035, z0, z1, 0.04, 0)
        B(x0 - 0.04, x1 + 0.04, z0 - 0.05, z0, 0.1, 0)           # sill
    make_obj(name, bm, [frame or M["pvc"], M["glass"]], c=C_SITE)


# The opposite frontage is built after the garden helpers below.
# The double house opposite no. 17 is built in zachod.py.
# O3: light steel garage near the paved apron
gable_body("GarageS", -9.0, -4.0, -27.0, -23.2, 2.4, 2.9, M["metal_light"])
gable_roof("GarageSRoof", -9.0, -4.0, -27.0, -23.2, 2.4, 2.9, M["metal_light"], ov=0.2, gov=0.15)
bm = bmesh.new(); box(bm, -8.4, -4.6, -23.2, -23.15, 0.05, 2.1)
make_obj("GarageSDoor", bm, M["dark_trim"], c=C_SITE)

# Road work at both edges. The white Street View navigation cross is not physical.
bm=bmesh.new()
for a,b,y,w in [(-32.3,-26.3,-13.9,1.35),(-.8,17,-14.38,1.85),(39.9,49.5,-14.4,2.75),(49.5,63.1,-14.4,1.6),(63.1,76.2,-14.4,1.35),
                (-52,-21.3,-9.4,1.25)]:
    saw = random.Random(int(a * 10))
    n = max(4, round((b - a) * 5))
    side = [(a + (b - a) * q / n, y + saw.uniform(-.03, .05)) for q in range(n + 1)]
    side += [(b + saw.uniform(-.12, .12), y + w * t) for t in (.3, .6)]
    side += [(b - (b - a) * q / n, y + w + saw.uniform(-.09, .05)) for q in range(n + 1)]
    side += [(a + saw.uniform(-.12, .12), y + w * t) for t in (.6, .3)]
    prism(bm, side, "z", -.16, -.036)
make_obj("RoadPatches",bm,M["asphalt_patch"],c=C_SITE)

# ---------------------------------------------------------------- foliage
IVY_SHAPE = [(0, -0.5), (0.45, -0.25), (0.5, 0.1), (0.2, 0.3), (0, 0.5), (-0.2, 0.3), (-0.5, 0.1), (-0.45, -0.25)]
LEAF_SHAPE = [(0, -0.5), (0.3, -0.2), (0.32, 0.15), (0, 0.5), (-0.32, 0.15), (-0.3, -0.2)]


def leaf(bm, col_layer, c, nrm, size, color, shape=IVY_SHAPE, rnd=random):
    n = Vector(nrm).normalized()
    t = Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((1, 0, 0))
    u = t.cross(n).normalized(); v = n.cross(u)
    a = rnd.uniform(0, 2 * math.pi)
    u, v = u * math.cos(a) + v * math.sin(a), -u * math.sin(a) + v * math.cos(a)
    c = Vector(c)
    vs = [bm.verts.new(c + (u * px + v * py) * size) for px, py in shape]
    f = bm.faces.new(vs)
    for lp in f.loops:
        lp[col_layer] = (*color, 1.0)


def jitter_col(base, var, rnd=random):
    k = rnd.uniform(1 - var, 1 + var)
    return tuple(max(0.0, min(1.0, ch * k * rnd.uniform(0.92, 1.08))) for ch in base)


def foliage_obj(name, bm, c=C_PLANTS):
    return make_obj(name, bm, M["foliage"], c=c, recalc=False, uv=False)

# --- ivy on the facade
IVY_RECTS = [  # x0, x1, z0, z1, density
    (-2.05, 2.05, 4.15, 7.3, 1.0),   # dormer front
    (-2.75, -0.95, 0.0, 4.5, 1.0),   # left of the niche, from the ground
    (-1.3, 1.3, 3.05, 4.5, 1.0),     # over the arch
    (0.95, 2.7, 2.3, 4.6, 0.9),      # right of the niche
    (2.0, 3.7, 3.4, 4.25, 0.8),      # spreading right under the eaves
    (-4.3, -2.6, 3.25, 3.75, 0.45),  # runner over the left window
]


def ivy_ok(x, z):
    for x0, x1, z0, z1, dens in IVY_RECTS:
        fz = 0.35 * noise.noise(Vector((x * 0.9, z * 0.9, 3.1)))
        if x0 - fz < x < x1 + fz and z0 - fz < z < z1 + fz:
            if noise.noise(Vector((x * 1.6, z * 1.6, 7.7))) > -0.35 and random.random() < dens:
                if abs(x) < nw - 0.05 and z < 3.0:
                    return False
                return True
    return False

bm = bmesh.new(); cl = bm.loops.layers.color.new("Col")
placed = 0
while placed < 20000:
    x, z = random.uniform(-4.5, 4.2), random.uniform(0.0, 7.6)
    if not ivy_ok(x, z):
        continue
    out = random.random() ** 2 * 0.3
    if z > H - 0.05 and abs(x) > DW - 0.03:   # keep ivy off the main roof
        continue
    if False:
        y = (z - H) / TANP
        c = (x, y - 0.02, z + 0.08 + out * 0.5)
        nrm = (random.uniform(-0.5, 0.5), -0.4, 1.0)
    elif z > DRZ - DTAN * abs(x) - 0.1:       # above the dormer gable line
        continue
    else:
        c = (x, -0.03 - out, z)
        nrm = (random.uniform(-0.6, 0.6), -1.0, random.uniform(-0.1, 0.9))
    shade = 0.55 + 0.45 * random.random()
    col = jitter_col((0.08 * shade, 0.22 * shade, 0.035 * shade), 0.2)
    if random.random() < 0.15:
        col = jitter_col((0.20, 0.32, 0.06), 0.15)   # fresh light-green tips
    leaf(bm, cl, c, nrm, random.uniform(0.09, 0.15), col)
    placed += 1
foliage_obj("Ivy", bm)


# --- thuja (columnar arborvitae)
def thuja(name, cx, cy, height, R, n_leaves, seed):
    rnd = random.Random(seed)
    def rad(t):
        return R * min(1.0, 0.7 + t * 3.0) * max(0.0, 1 - t ** 2.5) ** 0.6
    # core
    bm = bmesh.new()
    rings, seg = 28, 24
    rows = []
    for i in range(rings + 1):
        t = i / rings
        row = []
        for j in range(seg):
            a = 2 * math.pi * j / seg
            p = Vector((math.cos(a), math.sin(a), 0))
            r = rad(t) * 0.85 * (1 + 0.2 * noise.noise(Vector((p.x * 2 + cx, p.y * 2 + cy, t * 6))))
            row.append(bm.verts.new((cx + p.x * r, cy + p.y * r, 0.15 + t * height)))
        rows.append(row)
    for i in range(rings):
        for j in range(seg):
            k = (j + 1) % seg
            bm.faces.new([rows[i][j], rows[i][k], rows[i + 1][k], rows[i + 1][j]])
    bm.faces.new(rows[0][::-1])
    make_obj(name + "_core", bm, M["thuja_core"], c=C_PLANTS)
    # scale-leaf clusters
    bm = bmesh.new(); cl = bm.loops.layers.color.new("Col")
    for _ in range(n_leaves):
        t = rnd.random() ** 1.15
        a = rnd.uniform(0, 2 * math.pi)
        p = Vector((math.cos(a), math.sin(a), 0))
        r = rad(t) * (0.86 + 0.16 * rnd.random()) * (1 + 0.2 * noise.noise(Vector((p.x * 2 + cx, p.y * 2 + cy, t * 6))))
        c = (cx + p.x * r, cy + p.y * r, 0.15 + t * height)
        nrm = (p.x + rnd.uniform(-0.6, 0.6), p.y + rnd.uniform(-0.6, 0.6), rnd.uniform(-0.2, 0.9))
        shade = 0.5 + 0.5 * rnd.random()
        col = jitter_col((0.09 * shade, 0.21 * shade, 0.045 * shade), 0.2, rnd)
        leaf(bm, cl, c, nrm, rnd.uniform(0.09, 0.15), col, LEAF_SHAPE, rnd)
    foliage_obj(name + "_leaves", bm)

thuja("ThujaA", -7.5, -2.3, 7.2, 1.55, 46000, 11)
thuja("ThujaB", -6.0, -2.7, 6.0, 1.2, 32000, 12)
thuja("ThujaC", 6.8, -1.4, 8.6, 1.1, 42000, 13)     # tall one at the right corner


# --- lilac (multi-stem shrub-tree with purple panicles)
def lilac(name, blobs, base, seed, n_leaves=26000, n_panicles=1700):
    rnd = random.Random(seed)
    cx, cy = base
    bm = bmesh.new()
    for (bx, by, bz), r in blobs:
        bmesh.ops.create_icosphere(bm, subdivisions=3, radius=r * 0.72,
                                   matrix=__import__("mathutils").Matrix.Translation((bx, by, bz)))
    for v in bm.verts:
        v.co += v.co.normalized() * 0.0 + Vector((0, 0, 0.25 * noise.noise(v.co * 0.8)))
    make_obj(name + "_core", bm, M["lilac_core"], c=C_PLANTS)
    bm = bmesh.new()
    for (bx, by, bz), r in blobs:          # one leaning stem into every crown lobe
        a = rnd.uniform(0, 2 * math.pi)
        cylinder(bm, (cx + math.cos(a) * 0.15, cy + math.sin(a) * 0.15, -0.1), (bx, by, bz - r * 0.3), 0.08, 8, r1=0.04)
    make_obj(name + "_stems", bm, M["bark"], c=C_PLANTS)

    def surface_point():
        while True:
            (bx, by, bz), r = rnd.choice(blobs)
            d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized()
            p = Vector((bx, by, bz)) + d * r * rnd.uniform(0.9, 1.02)
            if all((p - Vector(c)).length > rr * 0.9 for c, rr in blobs if (c, rr) != ((bx, by, bz), r)) and p.z > 0.6:
                return p, d

    bm = bmesh.new(); cl = bm.loops.layers.color.new("Col")
    for _ in range(n_leaves):
        p, d = surface_point()
        shade = 0.55 + 0.45 * rnd.random()
        col = jitter_col((0.11 * shade, 0.27 * shade, 0.055 * shade), 0.2, rnd)
        nrm = d + Vector((rnd.uniform(-0.7, 0.7), rnd.uniform(-0.7, 0.7), rnd.uniform(0, 0.8)))
        leaf(bm, cl, p, nrm, rnd.uniform(0.13, 0.2), col, IVY_SHAPE, rnd)
    # flower panicles: cones of tiny florets, mostly upper half
    for _ in range(n_panicles):
        p, d = surface_point()
        if d.z < -0.35:
            continue
        axis = (d + Vector((0, 0, 1.2))).normalized()
        length = rnd.uniform(0.3, 0.5)
        base = jitter_col(rnd.choice([(0.62, 0.40, 0.58), (0.72, 0.50, 0.66), (0.52, 0.32, 0.50)]), 0.1, rnd)
        for _ in range(38):
            t = rnd.random()
            off = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized() * (1 - t) * length * 0.35
            c = p + axis * t * length + off
            leaf(bm, cl, c, off if off.length > 0 else d, rnd.uniform(0.04, 0.065), jitter_col(base, 0.12, rnd), IVY_SHAPE, rnd)
    foliage_obj(name + "_leaves", bm)

# big lilac in front of the right half, crown lifted on leaning stems, reaching roof height
lilac("Lilac", [((4.8, -2.7, 2.67), 1.32), ((5.24, -2.6, 4.14), 1.38), ((6.17, -1.2, 3.85), 1.12),
                ((6.47, -1.6, 4.73), 1.07), ((7.26, -1.1, 5.29), .82), ((5.85, -1.8, 5.98), 1.14),
                ((4.73, -2.5, 5.09), 1.28)], (6.28, -2.0), 21)


# --- ornamental grass (pinkish plumes) in front of the right window
def plume_grass(name, cx, cy, h, n=500, seed=0):
    rnd = random.Random(seed)
    bm = bmesh.new(); cl = bm.loops.layers.color.new("Col")
    for _ in range(n):
        b = Vector((cx + rnd.gauss(0, 0.12), cy + rnd.gauss(0, 0.12), 0.0))
        d = Vector((rnd.gauss(0, 0.25), rnd.gauss(0, 0.25), 1.0)).normalized()
        L_ = h * rnd.uniform(0.6, 1.0)
        tip = b + d * L_
        side = d.cross(Vector((0, 0, 1)))
        side = (side.normalized() if side.length > 1e-4 else Vector((1, 0, 0))) * 0.012
        mid = b + d * L_ * 0.55
        vs = [bm.verts.new(p) for p in (b - side, b + side, mid + side * 2.5, tip, mid - side * 2.5)]
        f = bm.faces.new(vs)
        low = jitter_col((0.16, 0.17, 0.08), 0.2, rnd)
        top = jitter_col((0.66, 0.52, 0.48), 0.12, rnd)
        for lp, w in zip(f.loops, (0, 0, 0.6, 1, 0.6)):
            lp[cl] = (*[lo * (1 - w) + hi * w for lo, hi in zip(low, top)], 1.0)
        for _ in range(9):                      # feathery plume near the tip
            t = rnd.uniform(0.7, 1.0)
            c = b + d * L_ * t + Vector((rnd.gauss(0, 0.04), rnd.gauss(0, 0.04), rnd.gauss(0, 0.04)))
            leaf(bm, cl, c, Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))), rnd.uniform(0.04, 0.07),
                 jitter_col((0.74, 0.58, 0.54), 0.1, rnd), LEAF_SHAPE, rnd)
    foliage_obj(name, bm)

plume_grass("PlumeGrass", 3.8, -1.0, 2.6, seed=31)


def shrub(name, cx, cy, r, base_col, n=2500, seed=0, variegated=False, squash=0.8, flower=None):
    """Rounded garden shrub: a dark core plus leaf cards on its surface."""
    rnd = random.Random(seed)
    ctr = Vector((cx, cy, r * squash * .83))
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3 if r>1 else 2, radius=r * 0.82,
                               matrix=__import__("mathutils").Matrix.Translation(ctr))
    for v in bm.verts:
        v.co += (v.co-ctr)*(.19*noise.noise(v.co*(2.5/r)))
        v.co.z = ctr.z + (v.co.z - ctr.z) * squash
    make_obj(name + "_core", bm, M["lilac_core"], c=C_PLANTS)
    bm = bmesh.new(); cl = bm.loops.layers.color.new("Col")
    for _ in range(n):
        # Cover the lower half as well. At street height it fills the foreground.
        d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(.21, .94))).normalized()
        p = ctr + Vector((d.x * r, d.y * r, d.z * r * squash)) * rnd.uniform(0.82, 1.05)
        if p.z < 0.04:
            continue
        col = jitter_col(base_col, 0.25, rnd)
        if variegated and rnd.random() < 0.45:
            col = jitter_col((0.55, 0.55, 0.36), 0.12, rnd)
        elif flower and rnd.random() < flower[1]:
            col = jitter_col(flower[0], 0.12, rnd)
        leaf(bm, cl, p, d + Vector((rnd.uniform(-0.6, 0.6), rnd.uniform(-0.6, 0.6), rnd.uniform(0, 0.6))),
             rnd.uniform(0.065, 0.102)*min(2.5,max(.85,r*1.35)), col, IVY_SHAPE, rnd)
    foliage_obj(name + "_leaves", bm)

shrub("Shrub17Variegated", HX1 - .9, -2.7, 0.98, (0.12, 0.25, 0.06), n=4500, seed=41, variegated=True)
for i, sx in enumerate((HX1 - 9.2, HX1 - 6.1, HX1 - 4.7, HX1 - 2.6)):
    shrub(f"Shrub17_{i}", sx, -3.75, 0.35, (0.07, 0.20, 0.04), n=700, seed=50 + i)


# ---------------------------------------------------------------- more plants: far side, no. 17 gardens
WILLOW_SHAPE = [(0, -0.5), (0.09, 0.0), (0, 0.5), (-0.09, 0.0)]


def willow(name, base, height, R, seed, n_strands=1500):
    """Weeping willow: leaning trunk, a few limbs, long hanging strands of narrow leaves."""
    rnd = random.Random(seed)
    bx, by = base
    top = Vector((bx + .94, by + .31, height * .32))
    bm = bmesh.new()
    cylinder(bm, (bx, by, -0.1), top, 0.34, 12, r1=0.26)
    crown = top + Vector((0, 0, height * 0.33))
    for k in range(7):
        a = 2 * math.pi * k / 7 + rnd.uniform(-0.3, 0.3)
        end = crown + Vector((math.cos(a) * R * 0.61, math.sin(a) * R * 0.61, rnd.uniform(-0.5, 0.8)))
        cylinder(bm, top, end, 0.16, 8, r1=0.04)
    make_obj(name + "_trunk", bm, M["bark"], c=C_PLANTS)
    bm = bmesh.new(); cl = bm.loops.layers.color.new("Col")
    for _ in range(n_strands):
        d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), abs(rnd.gauss(0, 1)) * 0.7 + 0.15)).normalized()
        p = crown + Vector((d.x * R, d.y * R, d.z * height * 0.35)) * rnd.uniform(0.51, 1.04) + Vector((0,0,1.1*math.sin(5*d.x+2*d.y)))
        length = rnd.uniform(1.8, 4.8) * (1.15 - 0.5 * d.z)
        lowest = max(0.4, p.z - length)
        out = Vector((d.x, d.y, 0)) * 0.12
        shade = 0.6 + 0.4 * rnd.random()
        base_col = (0.38 * shade, 0.52 * shade, 0.10 * shade)
        z = p.z
        while z > lowest:
            q = Vector((p.x + out.x * (p.z - z), p.y + out.y * (p.z - z), z))
            q += Vector((rnd.gauss(0, 0.05), rnd.gauss(0, 0.05), 0))
            nrm = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-0.2, 0.2)))
            leaf(bm, cl, q, nrm, rnd.uniform(0.14, 0.2), jitter_col(base_col, 0.15, rnd), WILLOW_SHAPE, rnd)
            z -= rnd.uniform(0.06, 0.1)
    for _ in range(9000):                               # denser cap of the crown
        d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), abs(rnd.gauss(0, 1)) * 0.8 + 0.2)).normalized()
        p = crown + Vector((d.x * R, d.y * R, d.z * height * 0.35)) * rnd.uniform(0.6, 1.02)
        leaf(bm, cl, p, d, rnd.uniform(0.14, 0.2), jitter_col((0.33, 0.47, 0.09), 0.2, rnd), WILLOW_SHAPE, rnd)
    foliage_obj(name + "_leaves", bm)


willow("Willow", (7.7, -21.7), 10.8, 5.3, 71, n_strands=2300)


def tree(name, bx, by, bz, r, seed, trunk_r=0.25):
    """Generic broadleaf tree: noisy crown shell with leaf cards, and a trunk."""
    rnd = random.Random(seed)
    bm = bmesh.new()
    cylinder(bm, (bx, by, -0.1), (bx, by, bz - r * 0.4), trunk_r, 10, r1=trunk_r * 0.6)
    make_obj(name + "_trunk", bm, M["bark"], c=C_PLANTS)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=4, radius=r,
                               matrix=__import__("mathutils").Matrix.Translation((bx, by, bz)))
    ctr = Vector((bx, by, bz))
    for v in bm.verts:
        v.co += (v.co - ctr).normalized() * 1.38 * noise.noise(v.co * 0.57)
    surf = [(v.co.copy(), v.normal.copy()) for v in bm.verts]
    make_obj(name, bm, M["lilac_core"], c=C_PLANTS)
    bm = bmesh.new(); cl = bm.loops.layers.color.new("Col")
    for _ in range(9500):
        p, nn = rnd.choice(surf)
        p = p + nn * rnd.uniform(-0.1, 0.35) + Vector((rnd.gauss(0, 0.25), rnd.gauss(0, 0.25), rnd.gauss(0, 0.25)))
        shade = 0.45 + 0.55 * rnd.random()
        leaf(bm, cl, p, nn + Vector((rnd.uniform(-0.8, 0.8), rnd.uniform(-0.8, 0.8), rnd.uniform(0, 0.8))),
             rnd.uniform(0.15, 0.27), jitter_col((0.19 * shade, 0.34 * shade, 0.035 * shade), 0.2, rnd), IVY_SHAPE, rnd)
    foliage_obj(name + "_leaves", bm)


for i, (bx, by, bz, r) in enumerate([(38.0, -29.5, 5.5, 4.5), (-5.3, -27.0, 4.7, 3.6), (-46.5, -40.5, 5.7, 3.4),
                                     (-49.0, -47.5, 5.0, 4.1), (62.0, -28.0, 5.0, 4.5), (-76.5, -40.5, 4.5, 3.6),
                                     (-77.0, 22.5, 5.0, 4.5), (-45.0, 20.5, 5.5, 5.0)]):
    tree(f"TreeS{i}", bx, by, bz, r, 200 + i)

# Only vegetation beyond the photographed plots. No generic house silhouettes.
rf = random.Random(500)
bm = bmesh.new()
for k in range(60):
    x = rf.choice([-1, 1]) * rf.uniform(80, 245)
    y = rf.choice([rf.uniform(14, 40), rf.uniform(-60, -38)])
    if -185<x<-90: y+=57 if y>0 else -54
    if x>110:                       # open fields: only the horizon is wooded
        x = 110+(x-110)*1.5
        y = y*.9+88 if y>0 else y*.8-(35 if x<170 else 72)
    r = rf.uniform(3.5, 6.5)
    if -95 < x < -78 and 5 < y < 32:    # open sky over the green terrace in the recording
        continue
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=r,
                               matrix=__import__("mathutils").Matrix.Translation((x, y, r * 0.85)))
for v in bm.verts:
    v.co += Vector((noise.noise(v.co * 0.3), noise.noise(v.co * 0.3 + Vector((5, 0, 0))), noise.noise(v.co * 0.3 + Vector((0, 9, 0))))) * 0.9
make_obj("FarTrees", bm, M["thuja_core"], c=C_PLANTS)

# no. 17 front gardens: small cone thujas, round shrubs, a rose bush
thuja("Thuja17a", HX1 - 22.2, -2.3, 1.45, 0.55, 3500, 61)
thuja("Thuja17c", HX1 - 36.2, -2.2, 1.1, 0.33, 2400, 63)
for i, (u, sy, r, col, fl) in enumerate([
        (34.1, -2.0, 0.75, (0.10, 0.17, 0.05), ((0.45, 0.10, 0.09), 0.3)),     # rose
        (32.2, -2.1, 0.62, (0.10, 0.24, 0.05), None),
        (18.6, -2.0, 0.8, (0.10, 0.24, 0.05), None),
        (6.0, -2.9, 0.55, (0.12, 0.27, 0.06), None),
        (10.4, -3.1, 0.35, (0.07, 0.20, 0.04), None)]):
    shrub(f"Shrub17b_{i}", HX1 - u, sy, r, col, n=int(2200 * r), seed=80 + i, flower=fl)
shrub("Shrub17White", HX1 - 26.4, -2.3, .72, (0.20, 0.26, 0.13), n=2300, seed=97, variegated=True)

# grass blades on the visible lawn areas
def grass(name, x0, x1, y0, y1, density, skip=None, seed=0, flowers=None, hmul=1.0):
    rnd = random.Random(seed)
    bm = bmesh.new(); cl = bm.loops.layers.color.new("Col")
    n = int((x1 - x0) * (y1 - y0) * density)
    for _ in range(n):
        x, y = rnd.uniform(x0, x1), rnd.uniform(y0, y1)
        if skip and skip(x, y):
            continue
        h = rnd.uniform(0.04, 0.12) * (1.0 + 0.5 * noise.noise(Vector((x * 0.7, y * 0.7, 1.3)))) * hmul
        a = rnd.uniform(0, 2 * math.pi)
        w = 0.008 * min(hmul, 2.5)
        dx, dy = math.cos(a) * w, math.sin(a) * w
        lean = Vector((rnd.gauss(0, 0.3), rnd.gauss(0, 0.3), 1.0)).normalized() * h
        vs = [bm.verts.new((x - dx, y - dy, 0.0)), bm.verts.new((x + dx, y + dy, 0.0)),
              bm.verts.new((x + lean.x, y + lean.y, lean.z))]
        f = bm.faces.new(vs)
        shade = 0.5 + 0.5 * rnd.random()
        col = jitter_col((0.13 * shade, 0.30 * shade, 0.05 * shade), 0.25, rnd)
        if rnd.random() < 0.08:
            col = jitter_col((0.16, 0.17, 0.06), 0.2, rnd)   # dry blades
        for lp in f.loops:
            lp[cl] = (*col, 1.0)
        if flowers and flowers(x, y) and rnd.random() < 0.012:      # dandelions
            leaf(bm, cl, (x, y, h * 0.9), (0, 0, 1), rnd.uniform(0.03, 0.045),
                 jitter_col((0.75, 0.55, 0.02), 0.1, rnd), IVY_SHAPE, rnd)
    foliage_obj(name, bm, c=C_SITE)

def _no_grass(x, y):
    return ((abs(x) < 1.15 and y > FENCE_Y - 0.1)                     # our path
        or (LANE_X0 - 0.1 < x < LANE_X1 + 0.1)                         # cobbled lane
        or (x < LANE_X0 and y > FENCE_Y - 0.1)                         # no. 17: own grass, turned with the house
        or (8.1 < x < 9.35) or (10.05 < x < 11.45)                     # driveway tracks
        or (NX0 - 0.1 < x < NX1 + 0.1 and y > NY0 - 0.1)               # neighbour house
        or (25.3 < x < 30.5))                                          # gravel path

grass("Grass17Garden", HX0 + .9, HX1 - .95, FENCE_Y + 0.05, HY0 - .1, 450, seed=11, flowers=lambda x, y: True)
grass("GrassYard", LANE_X1, 29.0, FENCE_Y + 0.05, -0.1, 550, skip=_no_grass, seed=1,
      flowers=lambda x, y: NX0 < x < 25.3)
grass("GrassStrip", -44.0, 38.0, FENCE_Y - 2.08, FENCE_Y + 0.05, 550, skip=_no_grass, seed=2)
grass("GrassVerge17", -44.0, LANE_X0 - 3, FENCE_Y - 3.2, FENCE_Y - 1.58, 550, skip=_no_grass, seed=3, hmul=.42,
      flowers=lambda x, y: True)


def _no_grass_s(x, y):
    return (38.4 < x < 42.7 or 58.4 < x < 67) or (-1 < x < 6.2) or (15 < x < 38 and y > -16.3) or (-30.6 < x < -26.4) or (-53.6 < x < -44.4)

grass("GrassVergeS", -52.0, 70.0, FY_S + 0.05, SY - 0.8, 260, skip=_no_grass_s, seed=7, flowers=lambda x, y: True, hmul=.47)
grass("TallGrassS", -21.0, -1.2, FY_S + 0.2, FY_S + 1.4, 140, seed=8, hmul=6.0)

# background tree masses
for i, (bx, by, bz, r) in enumerate([(-22, 17, 4, 4.5), (-19.5, 41, 5, 5), (-2, 36, 6, 6), (26, 18, 5, 5), (34, 8, 4, 4)]):
    rnd = random.Random(100 + i)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=4, radius=r,
                               matrix=__import__("mathutils").Matrix.Translation((bx, by, bz)))
    ctr = Vector((bx, by, bz))
    for v in bm.verts:
        v.co += (v.co - ctr).normalized() * 1.38 * noise.noise(v.co * 0.57)
    surf = [(v.co.copy(), v.normal.copy()) for v in bm.verts]
    make_obj(f"BgTree{i}", bm, M["lilac_core"], c=C_PLANTS)
    bm = bmesh.new(); cl = bm.loops.layers.color.new("Col")
    for _ in range(9000):
        p, nn = rnd.choice(surf)
        p = p + nn * rnd.uniform(-0.1, 0.35) + Vector((rnd.gauss(0, 0.25), rnd.gauss(0, 0.25), rnd.gauss(0, 0.25)))
        shade = 0.45 + 0.55 * rnd.random()
        leaf(bm, cl, p, nn + Vector((rnd.uniform(-0.8, 0.8), rnd.uniform(-0.8, 0.8), rnd.uniform(0, 0.8))),
             rnd.uniform(0.35, 0.55), jitter_col((0.06 * shade, 0.16 * shade, 0.03 * shade), 0.2, rnd), IVY_SHAPE, rnd)
    foliage_obj(f"BgTree{i}_leaves", bm)

# ---------------------------------------------------------------- world, light, cameras
world = bpy.data.worlds.new("Sky"); scene.world = world
try:
    world.use_nodes = True
except Exception:
    pass
WN, WL = world.node_tree.nodes, world.node_tree.links
bg = WN.get("Background")
sun_dir = Vector((-0.53, -0.51, 1.0)).normalized()   # towards the sun
sky = WN.new("ShaderNodeTexSky")
ok_type = None
for st in ("MULTIPLE_SCATTERING", "SINGLE_SCATTERING", "NISHITA", "HOSEK_WILKIE"):
    try:
        sky.sky_type = st; ok_type = st; break
    except Exception:
        continue
try:
    sky.sun_disc = False
except Exception:
    pass
try:
    sky.sun_elevation = math.asin(sun_dir.z)
    sky.sun_rotation = math.atan2(sun_dir.x, -sun_dir.y)
except Exception:
    pass
WL.new(sky.outputs["Color"], bg.inputs["Color"])
bg.inputs["Strength"].default_value = 0.145 if ok_type in ("MULTIPLE_SCATTERING", "SINGLE_SCATTERING", "NISHITA") else 1.0
print("Sky type:", ok_type)

sun_data = bpy.data.lights.new("Sun", "SUN"); sun_data.color = (1,.87,.68); sun_data.energy = 7.5; sun_data.angle = math.radians(1.0)
sun = bpy.data.objects.new("Sun", sun_data); scene.collection.objects.link(sun)
sun.rotation_euler = (-sun_dir).to_track_quat("-Z", "Y").to_euler()

cam_front = bpy.data.objects.new("CamFront", bpy.data.cameras.new("CamFront"))
cam_front.data.lens = 30
cam_front.location = (0.3, -16.5, 2.4)
look_at(cam_front, (0.3, 0, 4.1))
scene.collection.objects.link(cam_front)

cam_corner = bpy.data.objects.new("CamCorner", bpy.data.cameras.new("CamCorner"))
cam_corner.data.lens = 26
cam_corner.location = (-12.5, -14.5, 1.75)
look_at(cam_corner, (-2.0, 0.5, 4.0))
scene.collection.objects.link(cam_corner)

cam_right = bpy.data.objects.new("CamRight", bpy.data.cameras.new("CamRight"))
cam_right.data.lens = 20
cam_right.location = (10.6, -11.8, 2.0)
look_at(cam_right, (1.2, 1.0, 4.2))
scene.collection.objects.link(cam_right)

cam_gable = bpy.data.objects.new("CamGable", bpy.data.cameras.new("CamGable"))
cam_gable.data.lens = 26
cam_gable.location = (14.0, -9.8, 2.2)
look_at(cam_gable, (5.0, 3.2, 5.0))
scene.collection.objects.link(cam_gable)


def add_cam(name, loc, target, lens):
    cam = bpy.data.objects.new(name, bpy.data.cameras.new(name))
    cam.data.lens = lens
    cam.location = loc
    look_at(cam, target)
    scene.collection.objects.link(cam)
    return cam

cam_lane = add_cam("CamLane", (-10.4, -14.2, 1.9), (-11.0, 8.0, 3.2), 17)            # up the lane (photo 7)
cam_17 = add_cam("Cam17", (-29.5, -13.2, 1.9), (-13.5, -0.5, 3.4), 20)               # no. 17 from the west (photo 8)
cam_neigh = add_cam("CamNeighbour", (18.3, -14.4, 2.0), (18.3, 0.0, 3.6), 18)        # white house head-on (photo 6)
cam_neigh_l = add_cam("CamNeighbourLeft", (9.6, -13.2, 2.0), (17.6, 0.5, 3.3), 20)   # gate + white house (photo 5)
cam_row = add_cam("CamRow17", (-80.0, -11.0, 1.8), (-40.0, 1.0, 3.2), 20)                 # terrace from the west
cam_row_f = add_cam("CamRow17Front", (-40.0, -16.5, 1.7), (-40.0, 0.0, 3.6), 11.5)        # terrace head-on
cam_st_w = add_cam("CamStreetFrom17", (-19.5, -11.2, 1.8), (25.0, -13.0, 3.0), 17)        # street east from no. 17
cam_st_e = add_cam("CamStreetEast", (5.5, -9.6, 1.8), (45.0, -12.5, 2.6), 16)            # street east past the willow

# ---------------------------------------------------------------- render settings
r = scene.render
engine = None
for e in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
    try:
        r.engine = e; engine = e; break
    except Exception:
        continue
print("Engine:", engine)
try:
    scene.eevee.taa_render_samples = 64
    if hasattr(scene.eevee, "use_raytracing"):
        scene.eevee.use_raytracing = True
    if hasattr(scene.eevee, "use_shadows"):
        scene.eevee.use_shadows = True
except Exception as ex:
    print("eevee settings:", ex)
try:
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.view_settings.exposure = -0.14
except Exception:
    pass
r.image_settings.file_format = "PNG"

detail_script = os.path.join(os.path.dirname(os.path.abspath(__file__)), "mosciska.py")
with open(detail_script, encoding="utf8") as source:
    exec(compile(source.read(), detail_script, "exec"), globals())
import runpy
runpy.run_path(os.path.join(os.path.dirname(os.path.abspath(__file__)), "surface_detail.py"))["apply_detail"]()
# Leaf cards, tufted grass, worn road patches and lofted cars go over everything built so far.
runpy.run_path(os.path.join(os.path.dirname(os.path.abspath(__file__)), "realism.py"))["apply_realism"]()
blend_path = os.path.join(OUT, "mosciska.blend")
scene.camera = cam_shop
r.resolution_x, r.resolution_y, r.resolution_percentage = 1700, 1000, 100
for image in bpy.data.images:
    if image.source=="FILE" and image.filepath:
        image.filepath=bpy.path.relpath(image.filepath,start=OUT)
bpy.ops.wm.save_as_mainfile(filepath=blend_path,relative_remap=False)
print("Saved", blend_path)

if DO_RENDER:
    for cam, (rx, ry), fname in ((cam_mosciska, (1800, 1200), "mosciska.png"),
                                 (cam_front, (1600, 840), "render_front.png"),
                                 (cam_corner, (1140, 880), "render_corner.png"),
                                 (cam_right, (1115, 720), "render_right.png"),
                                 (cam_gable, (842, 598), "render_gable.png"),
                                 (cam_lane, (1600, 937), "render_lane.png"),
                                 (cam_17, (1400, 987), "render_no17.png"),
                                 (cam_neigh, (1600, 848), "render_neighbour.png"),
                                 (cam_neigh_l, (1315, 1040), "render_neighbour_left.png"),
                                 (cam_row, (1500, 900), "render_row17.png"),
                                 (cam_row_f, (1900, 520), "render_row17_front.png"),
                                 (cam_st_w, (1400, 766), "render_street_w.png"),
                                 (cam_st_e, (1600, 862), "render_street_e.png")):
        scene.camera = cam
        r.resolution_x, r.resolution_y, r.resolution_percentage = rx, ry, 100
        r.filepath = os.path.join(OUT, fname)
        bpy.ops.render.render(write_still=True)
        print("Rendered", r.filepath)
    scene.camera = cam_mosciska
