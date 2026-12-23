"""Photorealism pass over the finished village. Runs at the end of build_house.py, or on a saved file:

    blender -b out/mosciska.blend --python-exit-code 1 -P realism.py -- [--save]

1. Leaves: single-colour leaf polygons become cards with a leafy twig from foliage_atlas_*.png, big ones
   with a whole bough. Normals follow the crown and open like a fan across the card, the shade is baked
   by depth and by the lumps of the crown. Leaves buried in the crown are dropped; in exchange every
   plant gets a sparse copy "<name>~far" for the distance (switched in materials.gd). Cores sink below.
2. Grass: thinner blades in tufts, darker at the root; big lawns are cut into tiles for culling.
3. Road: ragged asphalt patches with a bitumen seam, joints between kerb stones.
4. Vehicles: lofted bodies with arches, glass, lamps and panel gaps (vehicles.py).
Running it twice changes nothing: the scene remembers that the pass was applied.
"""
from pathlib import Path
import math
import sys
import bmesh
import bpy
import numpy as np
from mathutils import noise, Vector

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))
from realism_materials import plain
from vehicles import replace_vehicles

TEX = ROOT / "godot" / "textures"
COLS, ROWS = 4, 4
BROAD, IVY, LILAC, WILLOW, THUJA, FLORET, BIRCH = (0, 1), (2, 8), (3, 9), (4, 10), (5, 11), (6,), (7,)
BOUGH, WILLOW_BOUGH = (12, 13, 14), (15,)
BIG = 0.45                                  # m, cards over this size show boughs: a twig's leaves would be plates
FAR_SHARE, FAR_GROW = 0.24, 1.85            # the distant copy: share of the cards and how much larger they are
FAR_MIN = 1200                              # cards; smaller plants are cheap enough as they are
# how far the lumps of a crown stand out (m), and how much of that may go inwards
LUMPS = {"broad": (0.55, 0.4), "shrub": (0.12, 0.4), "birch": (0.45, 0.4), "willow": (0.30, 0.3),
         "lilac": (0.16, 0.4), "floret": (0.16, 0.4), "thuja": (0.16, 0.4), "ivy": (0.10, 0.0)}
# leaf kind: (atlas cells, card size / old leaf size, share of the old leaves kept, hangs down)
KINDS = {
    "broad": (BROAD, 2.6, 1.0, False), "shrub": (BROAD + BIRCH, 2.7, 0.8, False),
    "ivy": (IVY, 1.9, 0.55, False), "lilac": (LILAC, 2.1, 0.5, False),
    "willow": (WILLOW, 2.0, 0.6, True), "birch": (BIRCH, 1.75, 0.85, True),
    "thuja": (THUJA, 2.1, 0.5, False), "floret": (FLORET, 2.0, 0.6, False),
}


# ------------------------------------------------------------------ helpers
def load_image(name, data=False):
    image = bpy.data.images.load(str(TEX / name), check_existing=True)
    if data:
        image.colorspace_settings.name = "Non-Color"
    return image


def card_material():
    """Leaf cards. The vertex colour carries the species and the shade, the atlas the leaf itself."""
    m = bpy.data.materials.new("FoliageCards")
    m.use_nodes = True
    N, L = m.node_tree.nodes, m.node_tree.links
    b = next(n for n in N if n.type == "BSDF_PRINCIPLED")
    out = next(n for n in N if n.type == "OUTPUT_MATERIAL")
    b.inputs["Roughness"].default_value = 0.62
    b.inputs["Specular IOR Level"].default_value = 0.14
    vc = N.new("ShaderNodeVertexColor"); vc.layer_name = "Col"
    gamma = N.new("ShaderNodeGamma"); gamma.inputs["Gamma"].default_value = 0.69
    L.new(vc.outputs["Color"], gamma.inputs["Color"])
    # The tint is stored around 0.5, so the sRGB image is read as plain numbers.
    col = N.new("ShaderNodeTexImage"); col.image = load_image("foliage_atlas_col.png", True)
    dat = N.new("ShaderNodeTexImage"); dat.image = load_image("foliage_atlas_dat.png", True)
    mul = N.new("ShaderNodeVectorMath"); mul.operation = "MULTIPLY"
    two = N.new("ShaderNodeVectorMath"); two.operation = "SCALE"; two.inputs["Scale"].default_value = 3.1   # 2.0 = neutral; EEVEE shades the cards darker than Godot does
    L.new(gamma.outputs[0], mul.inputs[0]); L.new(col.outputs["Color"], two.inputs[0])
    L.new(two.outputs[0], mul.inputs[1]); L.new(mul.outputs[0], b.inputs["Base Color"])
    sep = N.new("ShaderNodeSeparateColor"); L.new(dat.outputs["Color"], sep.inputs[0])
    com = N.new("ShaderNodeCombineColor"); com.inputs[2].default_value = 0.93
    L.new(sep.outputs[0], com.inputs[0]); L.new(sep.outputs[1], com.inputs[1])
    nm = N.new("ShaderNodeNormalMap"); nm.uv_map = "UVMap"; nm.inputs["Strength"].default_value = 0.8
    L.new(com.outputs[0], nm.inputs["Color"]); L.new(nm.outputs[0], b.inputs["Normal"])
    tr = N.new("ShaderNodeBsdfTranslucent"); L.new(mul.outputs[0], tr.inputs["Color"])
    thin = N.new("ShaderNodeMath"); thin.operation = "MULTIPLY"; thin.inputs[1].default_value = 0.6
    L.new(sep.outputs[2], thin.inputs[0])
    leaf = N.new("ShaderNodeMixShader")
    L.new(thin.outputs[0], leaf.inputs[0]); L.new(b.outputs[0], leaf.inputs[1]); L.new(tr.outputs[0], leaf.inputs[2])
    clear = N.new("ShaderNodeBsdfTransparent")
    cut = N.new("ShaderNodeMath"); cut.operation = "GREATER_THAN"; cut.inputs[1].default_value = 0.42
    L.new(col.outputs["Alpha"], cut.inputs[0])
    mix = N.new("ShaderNodeMixShader")
    L.new(cut.outputs[0], mix.inputs[0]); L.new(clear.outputs[0], mix.inputs[1]); L.new(leaf.outputs[0], mix.inputs[2])
    L.new(mix.outputs[0], out.inputs["Surface"])
    m.surface_render_method = "DITHERED"
    m.use_transparent_shadow = True
    return m


def unit(v, fallback=(0.0, 0.0, 1.0)):
    n = np.linalg.norm(v, axis=1, keepdims=True)
    return np.where(n > 1e-6, v / np.maximum(n, 1e-6), np.array(fallback))


def read_faces(me):
    """Per face: corner count, centre, normal, size, linear colour, first loop."""
    nf, nl, nv = len(me.polygons), len(me.loops), len(me.vertices)
    co = np.empty(nv * 3, np.float32); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
    vi = np.empty(nl, np.int32); me.loops.foreach_get("vertex_index", vi)
    start = np.empty(nf, np.int32); me.polygons.foreach_get("loop_start", start)
    total = np.empty(nf, np.int32); me.polygons.foreach_get("loop_total", total)
    nrm = np.empty(nf * 3, np.float32); me.polygons.foreach_get("normal", nrm)
    col = np.ones((nl, 4), np.float32)
    layer = me.color_attributes.get("Col")
    if layer:
        layer.data.foreach_get("color", col.ravel())
    pts = co[vi]
    centre = np.add.reduceat(pts, start) / total[:, None]
    face = np.repeat(np.arange(nf), total)
    size = np.maximum.reduceat(np.linalg.norm(pts - centre[face], axis=1), start) * 2
    return total, centre, nrm.reshape(-1, 3), size, col[start, :3], start, pts, col


def lumps(p, size, seed):
    """Smooth noise -1..1 with lumps of the given size (m)."""
    q = p / size + 100.0 + seed * 7.3
    i = np.floor(q).astype(np.int64)
    f = q - i
    f = f * f * (3 - 2 * f)
    total = np.zeros(len(p))
    for c in range(8):
        k = np.array([c & 1, c >> 1 & 1, c >> 2 & 1])
        h = np.sin((i + k) @ np.array([127.1, 311.7, 74.7])) * 43758.5453
        total += (h - np.floor(h)) * np.prod(np.where(k, f, 1 - f), axis=1)
    return np.clip((total - 0.5) * 2.6, -1, 1)


def smooth_outward(p, n, cell, colour):
    """Average leaf normal of each neighbourhood, pulled away from the middle of the plant."""
    keys = np.floor(p / cell).astype(np.int64)
    keys -= keys.min(0)
    dims = keys.max(0) + 1
    flat = (keys[:, 0] * dims[1] + keys[:, 1]) * dims[2] + keys[:, 2]
    _, inv = np.unique(flat, return_inverse=True)
    count = np.bincount(inv).astype(float)
    avg = np.stack([np.bincount(inv, n[:, k]) / count for k in range(3)], 1)[inv]
    mid = np.stack([np.bincount(inv, p[:, k]) / count for k in range(3)], 1)[inv]
    out = unit(avg + 0.45 * unit(p - np.median(p, axis=0)) + (0, 0, 0.12))
    depth = np.einsum("ij,ij->i", p - mid, out) / (cell * 0.4)       # -1 deep inside .. 1 at the surface
    tone = np.stack([np.bincount(inv, colour[:, k]) / count for k in range(3)], 1)[inv]
    return out, np.clip(depth, -1, 1), tone


def mesh_from(name, co, loops_per_face, col, uv, normals, mat):
    nf = len(co) // loops_per_face
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(co)); me.vertices.foreach_set("co", co.astype(np.float32).ravel())
    me.loops.add(len(co)); me.loops.foreach_set("vertex_index", np.arange(len(co), dtype=np.int32))
    me.polygons.add(nf)
    me.polygons.foreach_set("loop_start", np.arange(nf, dtype=np.int32) * loops_per_face)
    me.update(calc_edges=True)
    layer = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    rgba = np.ones((len(co), 4), np.float32); rgba[:, :3] = np.clip(col, 0, 1)
    layer.data.foreach_set("color", rgba.ravel())
    if uv is not None:
        me.uv_layers.new(name="UVMap").data.foreach_set("uv", uv.astype(np.float32).ravel())
    me.polygons.foreach_set("use_smooth", np.ones(nf, bool))
    me.normals_split_custom_set(normals.astype(np.float32).reshape(-1, 3))
    me.materials.append(mat)
    return me


# ------------------------------------------------------------------ 1. leaves
def make_cards(rnd, centre, normal, size, colour, kind, cell):
    cells, grow, keep, hangs = KINDS[kind]
    pick = rnd.random(len(centre)) < keep
    pick[0] = True
    centre, normal, size, colour = centre[pick], normal[pick], size[pick], colour[pick]
    out, depth, tone = smooth_outward(centre, normal, cell, colour)
    if len(centre) > FAR_MIN and kind != "floret":           # nobody sees the leaves buried in the crown
        pick = depth > np.quantile(depth, 0.20)
        centre, normal, size, colour = centre[pick], normal[pick], size[pick], colour[pick]
        out, depth, tone = out[pick], depth[pick], tone[pick]
    n = len(centre)
    amp, inward = LUMPS[kind]
    extent = np.ptp(centre, 0)
    amp = min(amp, 0.09 * float(extent.max()), 0.12 * float(extent.min()))
    lump = lumps(centre, max(4.5 * amp, 0.35), 1) * 0.7 + lumps(centre, max(2.0 * amp, 0.15), 2) * 0.3
    clump = lumps(centre, float(np.median(size)) * grow * 1.6, 3)      # light and dark between neighbouring twigs
    push = np.where(lump > 0, lump, lump * inward) if inward else (lump + 1) / 2
    centre = centre + out * (push * amp + clump * 0.18 * size * grow)[:, None]
    colour = tone + (colour - tone) * 0.4                    # neighbours share a tone, so cards do not stand out
    facing = np.sign(np.einsum("ij,ij->i", normal, out)); facing[facing == 0] = 1
    nrm = unit(normal * facing[:, None] + 0.25 * out + rnd.normal(0, 0.22, (n, 3)))
    if kind == "thuja":                                      # its flat sprays stand on edge, not like scales
        turn = rnd.uniform(-1.25, 1.25, n)
        c, s = np.cos(turn), np.sin(turn)
        nrm = unit(np.stack([nrm[:, 0] * c - nrm[:, 1] * s, nrm[:, 0] * s + nrm[:, 1] * c, nrm[:, 2] * 0.4], 1))
    # the twig grows up and outward (or hangs), rolled at random around the card's normal
    grow_dir = np.tile((0.0, 0.0, -1.0 if hangs else 1.0), (n, 1)) + out * (0.15 if hangs else 0.55 if kind == "thuja" else 0.9)
    v = unit(grow_dir - nrm * np.einsum("ij,ij->i", grow_dir, nrm)[:, None], (1, 0, 0))
    u = np.cross(v, nrm)
    roll = rnd.normal(0, 0.28 if hangs or kind == "thuja" else 0.6, n)[:, None]
    u, v = u * np.cos(roll) + v * np.sin(roll), v * np.cos(roll) - u * np.sin(roll)
    half = (size * grow * rnd.uniform(0.85, 1.15, n) / 2)[:, None]
    flip = np.where(rnd.random(n) < 0.5, -1.0, 1.0)[:, None]
    base = centre - v * half * 0.25
    corner = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    slim = 0.72 if kind == "thuja" else 1.0
    co = np.stack([base + u * half * a * slim + v * half * b * (2 - slim) for a, b in corner], 1).reshape(-1, 3)
    if kind not in ("floret", "thuja", "ivy"):
        big = np.median(half) * 2 > BIG
        cells = (WILLOW_BOUGH if kind == "willow" else BOUGH) if big else cells
    which = np.array(cells)[rnd.integers(0, len(cells), n)]
    cx, cy = which % COLS, ROWS - 1 - which // COLS
    inset = 0.004
    uv = np.stack([np.stack([(cx + np.clip(0.5 + 0.5 * a * flip[:, 0], inset, 1 - inset)) / COLS,
                             (cy + np.clip(0.5 + 0.5 * b, inset, 1 - inset)) / ROWS], 1) for a, b in corner], 1).reshape(-1, 2)
    # light that reaches a leaf: less inside the crown and on its underside, a little more on top
    light = np.clip(0.90 + 0.20 * depth + 0.24 * lump + 0.26 * clump, 0.36, 1.35) * np.clip(0.88 + 0.22 * out[:, 2], 0.66, 1.08)
    grey = colour.mean(1, keepdims=True)
    colour = grey + (colour - grey) * 0.74  # real leaves are less saturated than the flat polygons were
    colour = colour * ((1.22, 1.08, 0.80) if kind != "floret" else (1.0, 1.0, 1.0))
    colour = colour * light[:, None] * rnd.uniform(0.93, 1.07, (n, 1))
    # the card is no flat sheet: its normals open like a fan and its foot lies in the shade of its tips
    corner_n = np.stack([out * 0.8 + nrm * 0.42 + u * 0.38 * a + v * 0.38 * b for a, b in corner], 1).reshape(-1, 3)
    foot = np.tile([0.62 if b < 0 else 1.24 for a, b in corner], n)[:, None]
    return co, np.repeat(colour, 4, 0) * foot, uv, unit(corner_n)


def thin_out(rnd, part, kind):
    """The same leaves for the distance: fewer cards, each larger, with a bough on it."""
    co, col, uv, nor = (x.reshape(-1, 4, x.shape[1]) for x in part)
    n = len(co)
    pick = np.sort(rnd.choice(n, max(1, int(n * FAR_SHARE)), replace=False))
    co, col, uv, nor = co[pick], col[pick], uv[pick].copy(), nor[pick]
    mid = co.mean(1, keepdims=True)
    size = np.linalg.norm(co[:, 1] - co[:, 0], axis=1)
    if kind not in ("floret", "thuja", "ivy") and np.median(size) * FAR_GROW > BIG:
        cells = WILLOW_BOUGH if kind == "willow" else BOUGH
        which = np.array(cells)[rnd.integers(0, len(cells), len(co))]
        uv = uv * (COLS, ROWS) % 1.0
        uv = (uv + np.stack([which % COLS, ROWS - 1 - which // COLS], 1)[:, None]) / (COLS, ROWS)
    return tuple(x.reshape(-1, x.shape[2]) for x in (mid + (co - mid) * FAR_GROW, col, uv, nor))


def leaf_kind(ob, corners, size):
    low = ob.name.lower()
    core = bpy.data.objects.get(ob.name.replace("_leaves", "") + "_core")
    if core and core.data.materials and core.data.materials[0].name.startswith("ThujaCore"):
        return "thuja"
    if corners == 4 or "wierzb" in low or "willow" in low:
        return "willow"
    if "brzoz" in low:
        return "birch"
    if any(k in low for k in ("ivy", "bluszcz", "pnącz", "wino")):
        return "ivy"
    if "lilac" in low or "bez " in low:
        return "lilac"
    return "broad" if size > 0.15 else "shrub"


def leaves(cards):
    made = dropped = sparse = 0
    for i, ob in enumerate(sorted((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: o.name)):
        me = ob.data
        if not me.materials or not me.materials[0] or not me.materials[0].name.startswith("Foliage"):
            continue
        total, centre, nrm, size, col, start, pts, cols = read_faces(me)
        if np.mean((total == 3) | (total == 5)) > 0.02:
            continue                                        # grass, handled below
        rnd = np.random.default_rng(1000 + i)
        parts, far = [], []
        # blossoms: anything that is not green, and tiny pale florets
        small = (col[:, 0] > col[:, 1] * 1.05) | ((size < 0.075) & (col.mean(1) > 0.4))
        for corners in np.unique(total):
            sel = (total == corners) & ~small
            if sel.any():
                kind = leaf_kind(ob, corners, float(np.median(size[sel])))
                cell = 0.9 if kind in ("broad", "birch", "willow") else 0.45
                parts.append(make_cards(rnd, centre[sel], nrm[sel], size[sel], col[sel], kind, cell))
                far.append(thin_out(rnd, parts[-1], kind))
        if small.any():
            parts.append(make_cards(rnd, centre[small], nrm[small], size[small], col[small], "floret", 0.3))
            far.append(thin_out(rnd, parts[-1], "floret"))
        co, c, uv, n = (np.concatenate(x) for x in zip(*parts))
        ob.data = mesh_from(ob.name, co, 4, c, uv, n, cards)
        bpy.data.meshes.remove(me)
        made += len(co) // 4
        if len(co) // 4 > FAR_MIN and np.ptp(co, 0).max() < 40.0:
            co, c, uv, n = (np.concatenate(x) for x in zip(*far))
            copy = bpy.data.objects.new(ob.name + "~far", mesh_from(ob.name + "~far", co, 4, c, uv, n, cards))
            copy.matrix_world = ob.matrix_world
            copy.hide_render = True                         # Blender draws the full plant; export_godot.py keeps the copy
            ob.users_collection[0].objects.link(copy)
            sparse += len(co) // 4
        dropped += len(total)
    print("Leaves:", dropped, "polygons ->", made, "cards +", sparse, "distant")


def cores():
    """Crown cores sink under the leaves and lose their facets."""
    count = 0
    for ob in bpy.data.objects:
        if ob.type != "MESH" or not ob.data.materials or not ob.data.materials[0]:
            continue
        if not ob.data.materials[0].name.startswith(("LilacCore", "ThujaCore")) or ob.name == "FarTrees":
            continue
        me = ob.data
        co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
        no = np.empty(len(me.vertices) * 3, np.float32); me.vertex_normals.foreach_get("vector", no); no = no.reshape(-1, 3)
        extent = np.ptp(co, 0).min()
        co -= no * min(0.55, extent * 0.10)
        me.vertices.foreach_set("co", co.ravel())
        me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
        me.update()
        count += 1
    for m in bpy.data.materials:                            # only gaps between leaves show them now
        if m.name.startswith(("LilacCore", "ThujaCore")):
            for n in m.node_tree.nodes:
                if n.bl_idname == "ShaderNodeMix" and n.data_type == "RGBA" and n.blend_type == "MIX":
                    for s in (6, 7):
                        c = n.inputs[s].default_value
                        n.inputs[s].default_value = (c[0] * 0.55, c[1] * 0.45, c[2] * 0.5, 1)
    print("Cores:", count)


def far_trees(cards):
    """The bare distant blobs get leaves of their own."""
    ob = bpy.data.objects.get("FarTrees")
    if not ob:
        return
    rnd = np.random.default_rng(77)
    me = ob.data
    me.calc_loop_triangles()
    tri = np.empty(len(me.loop_triangles) * 3, np.int32); me.loop_triangles.foreach_get("vertices", tri)
    co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", co)
    t = co.reshape(-1, 3)[tri.reshape(-1, 3)]
    cr = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    area = np.linalg.norm(cr, axis=1)
    n = 70000
    k = rnd.choice(len(t), n, p=area / area.sum())
    a, b = rnd.random((2, n, 1)); flip = (a + b) > 1; a, b = np.where(flip, 1 - a, a), np.where(flip, 1 - b, b)
    p = t[k, 0] + (t[k, 1] - t[k, 0]) * a + (t[k, 2] - t[k, 0]) * b
    nrm = unit(cr[k]) + rnd.normal(0, 0.4, (n, 3))
    p = p + unit(cr[k]) * rnd.uniform(-0.1, 0.45, (n, 1))
    keep = p[:, 2] > 0.2
    shade = rnd.uniform(0.5, 1.0, (n, 1))
    col = np.array([[0.10, 0.20, 0.035]]) * shade
    parts = make_cards(rnd, p[keep], unit(nrm)[keep], np.full(keep.sum(), 0.62), col[keep], "broad", 1.6)
    leafy = bpy.data.objects.new("FarTrees_leaves", mesh_from("FarTrees_leaves", parts[0], 4, parts[1], parts[2], parts[3], cards))
    ob.users_collection[0].objects.link(leafy)
    me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
    print("Far trees:", int(keep.sum()), "cards")


# The shop interior in Godot has its own VoxelGI (shop_interior.gd, ROOM). Godot lights every mesh
# whose bounding box touches that box with it, which leaves the shaded side of a big outdoor crown
# black. So no plant mesh may reach into the box: (x0, x1), (y0, y1), top, in Blender axes.
SHOP_X, SHOP_Y, SHOP_TOP = (-179.16, -169.46), (-19.60, -9.10), 3.30


def shop_side(lo, hi):
    """Which side of the shop's light box a face lies on; 0 = reaches into it."""
    side = np.zeros(len(lo), np.int64)
    for k, clear in enumerate((lo[:, 2] > SHOP_TOP, hi[:, 0] < SHOP_X[0], lo[:, 0] > SHOP_X[1],
                               hi[:, 1] < SHOP_Y[0], lo[:, 1] > SHOP_Y[1]), 1):
        side[(side == 0) & clear] = k
    return side


def keep_out_of_shop():
    """Cut plants whose box touches the shop's, and the kilometre of distant trees into tiles."""
    cut = inside = 0
    for ob in [o for o in bpy.data.objects if o.type == "MESH"]:
        me = ob.data
        if not me.materials or not me.materials[0] or not me.materials[0].name.startswith(("FoliageCards", "LilacCore", "ThujaCore")):
            continue
        far = ob.name.startswith("FarTrees")
        co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", co)
        m = np.array(ob.matrix_world)
        co = co.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]
        lo, hi = co.min(0), co.max(0)
        touches = lo[0] < SHOP_X[1] and hi[0] > SHOP_X[0] and lo[1] < SHOP_Y[1] and hi[1] > SHOP_Y[0] and lo[2] < SHOP_TOP
        if not touches and not far:
            continue
        vi = np.empty(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", vi)
        start = np.empty(len(me.polygons), np.int32); me.polygons.foreach_get("loop_start", start)
        flo, fhi = np.minimum.reduceat(co[vi], start), np.maximum.reduceat(co[vi], start)
        key = shop_side(flo, fhi)
        inside += int((key == 0).sum())
        if far:
            q = np.floor((flo + fhi)[:, :2] / 2 / 60.0).astype(np.int64) + 512
            key += (q[:, 0] * 4096 + q[:, 1]) * 8
        keys = np.unique(key)
        if me.materials[0].name.startswith("FoliageCards") and len(keys) > 1:
            keys = keys[keys != 0]                          # a few leaves would hang inside the shop
        meshes = []
        for k in keys:
            part = me.copy()
            bm = bmesh.new(); bm.from_mesh(part); bm.faces.ensure_lookup_table()
            bmesh.ops.delete(bm, geom=[bm.faces[i] for i in np.flatnonzero(key != k)], context="FACES")
            bm.to_mesh(part); bm.free()
            meshes.append(part)
        name = ob.name
        ob.data = meshes[0]
        if not far:                                         # by side, so a plant and its ~far copy match
            ob.name = f"{name} | {keys[0]}"
        for j, part in enumerate(meshes[1:], 1):
            new = ob.copy(); new.data = part; new.name = f"{name} | {j if far else keys[j]}"
            ob.users_collection[0].objects.link(new)
        bpy.data.meshes.remove(me)
        cut += 1
        print("  cut", name, len(keys))
    print("Shop light box:", cut, "plant meshes cut,", inside, "faces in it")


# ------------------------------------------------------------------ 2. grass
TILE = 24.0


def grass():
    before = after = 0
    for i, ob in enumerate(sorted((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: o.name)):
        me = ob.data
        if not me.materials or not me.materials[0] or me.materials[0].name.split(".")[0] != "Foliage":
            continue
        total, centre, nrm, size, col, start, pts, cols = read_faces(me)
        rnd = np.random.default_rng(3000 + i)
        blade, plume = total == 3, total == 5
        out = []                                            # (corners, colours, normals) of triangles
        if blade.any():
            s = start[blade]
            a, b, tip = pts[s], pts[s + 1], pts[s + 2]
            root, half = (a + b) / 2, (b - a) / 2
            c = col[blade]
            n = len(root)
            h = tip - root
            for copy in range(3 if n < 200000 else 2):
                turn = rnd.uniform(0, 2 * np.pi, n)
                width = np.linalg.norm(half, axis=1) * 0.62
                off = np.zeros((n, 3))
                if copy:
                    r = rnd.uniform(0.008, 0.045, n)
                    off[:, 0], off[:, 1] = np.cos(turn * 3) * r, np.sin(turn * 3) * r
                side = np.stack([np.cos(turn), np.sin(turn), np.zeros(n)], 1) * width[:, None]
                stretch = rnd.uniform(0.7, 1.25, (n, 1))
                lean = h * stretch + rnd.normal(0, 0.22, (n, 3)) * np.abs(h[:, 2:3]) * (1, 1, 0)
                tri = np.stack([root + off - side, root + off + side, root + off + lean], 1)
                tone = c * rnd.uniform(0.8, 1.2, (n, 1))
                g = tone.mean(1, keepdims=True)
                tone = g + (tone - g) * 0.80
                patch = np.array([noise.noise(Vector((x * 0.22, y * 0.22, 4.2))) for x, y, _ in root]) if copy == 0 else patch
                dry = np.clip(patch * 1.6, 0, 1)[:, None]
                tone = tone * (1 - 0.35 * dry) + np.array([[0.20, 0.19, 0.075]]) * 0.35 * dry
                shades = np.stack([tone * 0.42, tone * 0.42, tone * 1.22], 1)
                face_n = unit(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]))
                normal = unit(np.array([[0, 0, 1.0]]) + face_n * 0.35)
                out.append((tri, shades, np.repeat(normal[:, None], 3, 1)))
        if plume.any():                                     # ornamental grass: planks become fine stems
            s = start[plume]
            five = np.stack([pts[s + k] for k in range(5)], 1)
            fc = np.stack([cols[s + k, :3] for k in range(5)], 1)
            axis_low, axis_mid, top = five[:, :2].mean(1), five[:, [2, 4]].mean(1), five[:, 3]
            for copy in range(2):
                jitter = rnd.normal(0, 0.05, (len(s), 3)) * (1, 1, 0.3) * (copy > 0)
                bow = rnd.normal(0, 0.13, (len(s), 3)) * (1, 1, 0) * (copy > 0)
                turn = rnd.uniform(0, np.pi, len(s))
                side = np.stack([np.cos(turn), np.sin(turn), np.zeros(len(s))], 1) * 0.0035
                p0, p1, p2 = axis_low + jitter, axis_mid + jitter + bow * 0.3, top + jitter + bow
                nn = np.repeat(unit(np.stack([-np.sin(turn), np.cos(turn), np.full(len(s), 0.4)], 1))[:, None], 3, 1)
                low, mid, high = fc[:, 0], fc[:, 2] * 0.85, fc[:, 3] * 0.9
                out.append((np.stack([p0 - side, p0 + side, p1 + side], 1), np.stack([low * .6, low * .6, mid], 1), nn))
                out.append((np.stack([p0 - side, p1 + side, p1 - side], 1), np.stack([low * .6, mid, mid], 1), nn))
                out.append((np.stack([p1 - side, p1 + side, p2], 1), np.stack([mid, mid, high], 1), nn))
        rest = np.flatnonzero(~blade & ~plume)              # dandelions, feathery tips: triangle fans, smaller
        shrink = 0.24 if plume.any() else 0.8
        for f in rest:
            loop = centre[f] + (pts[start[f]:start[f] + total[f]] - centre[f]) * shrink
            fan = np.stack([np.repeat(loop[:1], total[f] - 2, 0), loop[1:-1], loop[2:]], 1)
            tone = col[f].mean() * 0.35 + col[f] * 0.5 if plume.any() else col[f]
            out.append((fan, np.tile(tone, (len(fan), 3, 1)), np.tile(nrm[f] * np.sign(nrm[f][2] or 1), (len(fan), 3, 1))))
        tri, shades, normals = (np.concatenate(x) for x in zip(*out))
        before += len(total); after += len(tri)
        span = np.ptp(tri[:, 0], 0)
        tile = np.zeros(len(tri), np.int64)
        if span[0] > TILE * 1.5 or span[1] > TILE * 1.5:
            q = np.floor(tri[:, 0, :2] / TILE).astype(np.int64)
            tile = q[:, 0] * 4096 + q[:, 1]
        mat, name, group = me.materials[0], ob.name, ob.users_collection[0]
        for j, key in enumerate(np.unique(tile)):
            sel = tile == key
            new = mesh_from(name, tri[sel].reshape(-1, 3), 3, shades[sel].reshape(-1, 3), None, normals[sel].reshape(-1, 3), mat)
            if j == 0:
                ob.data = new
            else:
                part = bpy.data.objects.new(f"{name} | {j}", new)
                part.matrix_world = ob.matrix_world
                group.objects.link(part)
            some = np.flatnonzero(sel)
            if len(some) > 6000:                            # a sparse copy for the distance, with wider blades
                some = np.sort(rnd.choice(some, len(some) // 3, replace=False))
                wide = tri[some].copy()
                root = (wide[:, :1] + wide[:, 1:2]) / 2
                wide[:, :2] = root + (wide[:, :2] - root) * 2.2
                far = (name if j == 0 else f"{name} | {j}") + "~far"
                copy = bpy.data.objects.new(far, mesh_from(far, wide.reshape(-1, 3), 3, shades[some].reshape(-1, 3), None, normals[some].reshape(-1, 3), mat))
                copy.matrix_world = ob.matrix_world
                copy.hide_render = True
                group.objects.link(copy)
        bpy.data.meshes.remove(me)
    print("Grass:", before, "faces ->", after, "triangles")


# ------------------------------------------------------------------ 3. road
def ragged(points, step, amount, seed):
    """Closed outline with points every `step` metres, pushed in and out by noise."""
    pts = []
    for a, b in zip(points, points[1:] + points[:1]):
        n = max(1, round((b - a).length / step))
        d = (b - a).normalized()
        for k in range(n):
            p = a.lerp(b, k / n)
            w = noise.noise(Vector((p.x * 1.7, p.y * 1.7, seed))) + 0.5 * noise.noise(Vector((p.x * 7, p.y * 7, seed)))
            pts.append(p + Vector((-d.y, d.x)) * w * amount)
    return pts


def road_patches():
    """Every rectangular asphalt patch gets a ragged outline and a poured bitumen seam."""
    count = 0
    for i, ob in enumerate(sorted((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: o.name)):
        me = ob.data
        slots = [k for k, m in enumerate(me.materials) if m and m.name.startswith("AsphaltPatch")]
        if not slots or ob.name == "Road seam":
            continue
        bm = bmesh.new(); bm.from_mesh(me)
        uv = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
        seam = bmesh.new()
        flat = [f for f in bm.faces if f.material_index in slots and f.normal.z > 0.9 and len(f.verts) == 4]
        if not flat:
            bm.free(); seam.free()
            continue
        ob.modifiers.clear()                                # the bevel was there for the square edges
        tops = [[v.co.copy() for v in f.verts] for f in flat]
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index in slots], context="FACES")
        for k, top in enumerate(tops):
            patch(bm, seam, uv, slots[0], top, i * 1.7 + k * 3.1)
        bm.to_mesh(me); bm.free()
        for f in seam.faces:
            f.smooth = True
        lines = bpy.data.meshes.new(ob.name + " | bitumen"); seam.to_mesh(lines); seam.free()
        lines.materials.append(plain("Bitumen", (0.016, 0.015, 0.014), 0.78))
        new = bpy.data.objects.new(ob.name + " | bitumen", lines)
        new.matrix_world = ob.matrix_world
        ob.users_collection[0].objects.link(new)
        count += len(tops)
    print("Road patches:", count)


def patch(bm, seam, uv, mi, top, seed):
    z = max(v.z for v in top)
    outline = [Vector(v[:2]) for v in top]
    if sum(a.cross(b) for a, b in zip(outline, outline[1:] + outline[:1])) < 0:
        outline.reverse()
    rim = ragged(outline, 0.09, 0.034, seed)
    n = len(rim)
    # inward direction at every point; towards the middle would stretch the ends of long strips
    inward = []
    for k in range(n):
        d = (rim[(k + 1) % n] - rim[k - 1]).normalized()
        inward.append(Vector((-d.y, d.x)))
    def ring(mesh, dist, height):
        return [mesh.verts.new((*(p + q * (dist(p) if callable(dist) else dist)), z + height)) for p, q in zip(rim, inward)]
    wide = lambda s, sign: lambda p: sign * (0.009 + 0.010 * (0.5 + 0.5 * noise.noise(Vector((p.x * 3, p.y * 3, s)))))
    outer, inner = ring(bm, 0.0, 0.0), ring(bm, 0.07, 0.005)
    faces = [bm.faces.new([outer[k], outer[(k + 1) % n], inner[(k + 1) % n], inner[k]]) for k in range(n)]
    faces.append(bm.faces.new(inner))
    for f in faces:
        f.material_index, f.smooth = mi, True
        for lp in f.loops:
            lp[uv].uv = lp.vert.co.x + 0.31, lp.vert.co.y + 0.47
    a, b = ring(seam, wide(9, -1), 0.0015), ring(seam, wide(5, 1), 0.0065)
    for k in range(n):
        seam.faces.new([a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]])


def kerb_joints():
    """A mortar joint every metre; the kerb is one long strip, so the joints are thin collars on it."""
    ob = bpy.data.objects.get("Curb")
    if not ob:
        return
    bm = bmesh.new(); bm.from_mesh(ob.data)
    # The strip is a chain of cross-sections: take its edges that run along the road.
    sections = {}
    for v in bm.verts:
        sections.setdefault(round(v.co.x, 2), []).append(v.co.copy())
    xs = sorted(x for x, vs in sections.items() if len(vs) >= 4)
    bm.free()
    joints = bmesh.new()
    if len(xs) < 2:
        return
    done, x = 0, xs[0] + 1.0
    import bisect
    while x < xs[-1]:
        i = bisect.bisect_left(xs, x)
        a, b = xs[i - 1], xs[i]
        if b - a < 6 and len(sections[a]) == len(sections[b]) == 4:
            t = (x - a) / (b - a)
            key = lambda c: (round(c.z, 2) > -0.02, c.y)
            sa, sb = sorted(sections[a], key=key), sorted(sections[b], key=key)
            p = [u.lerp(w, t) for u, w in zip(sa, sb)]       # low y0, low y1, high y0, high y1
            e = 0.0016
            for lo, hi, dy in ((p[0], p[2], -e), (p[1], p[3], e)):
                joints.faces.new([joints.verts.new((lo.x + s, q.y + dy, q.z + (e if q is hi else 0)))
                                  for s, q in ((-0.005, lo), (0.005, lo), (0.005, hi), (-0.005, hi))])
            joints.faces.new([joints.verts.new((q.x + s, q.y + d, q.z + e))
                              for s, q, d in ((-0.005, p[2], -e), (0.005, p[2], -e), (0.005, p[3], e), (-0.005, p[3], e))])
            done += 1
        x += 1.0
    me = bpy.data.meshes.new("Curb joints"); joints.to_mesh(me); joints.free()
    me.materials.append(plain("Kerb joint", (0.045, 0.042, 0.037), 0.95))
    ob.users_collection[0].objects.link(bpy.data.objects.new("Curb joints", me))
    print("Kerb joints:", done)


# ------------------------------------------------------------------ all of it
def apply_realism():
    scene = bpy.context.scene
    if scene.get("realism"):
        print("Realism pass already applied")
        return
    cards = card_material()
    leaves(cards)
    far_trees(cards)
    cores()
    keep_out_of_shop()
    grass()
    road_patches()
    kerb_joints()
    replace_vehicles()
    scene["realism"] = 1


if __name__ == "__main__":
    apply_realism()
    if "--save" in sys.argv:
        for image in bpy.data.images:
            if image.source == "FILE" and image.filepath:
                image.filepath = bpy.path.relpath(bpy.path.abspath(image.filepath), start=str(ROOT / "out"))
        bpy.ops.wm.save_mainfile(relative_remap=False)
        print("Saved", bpy.data.filepath)
