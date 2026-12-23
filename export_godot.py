"""Export the house scene for Godot 4.

    blender --background out/mosciska.blend --python export_godot.py -- <godot_project_dir>

Writes into <godot_project_dir>:
    scene/street.glb       geometry only (modifiers applied, cutters removed, Y-up)
    scene/materials.json   every material's parameters, rebuilt as Godot shaders by materials.gd
    scene/scene.json       sun direction and the render cameras (Godot coordinates)
    textures/*.jpg         the Poly Haven maps the materials use
The .blend file itself is not modified (the script never saves it).
"""
import bpy, json, math, os, shutil, sys

out = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
os.makedirs(os.path.join(out, "scene"), exist_ok=True)
os.makedirs(os.path.join(out, "textures"), exist_ok=True)
blend_dir = os.path.dirname(bpy.data.filepath)


def g(v):
    """Blender (Z-up) vector -> Godot (Y-up): (x, y, z) -> (x, z, -y)."""
    return [round(v[0], 5), round(v[2], 5), round(-v[1], 5)]


def col(sock):
    return [round(c, 5) for c in sock.default_value[:3]]


def inp(node, name, default=None):
    return node.inputs[name].default_value if name in node.inputs else default


# ------------------------------------------------------------ 1. material parameters
def describe(m):
    nt = m.node_tree
    N = nt.nodes
    by = lambda t: [n for n in N if n.bl_idname == t]
    b = next((n for n in N if n.bl_idname == "ShaderNodeBsdfPrincipled"), None)
    d = {"roughness": round(inp(b, "Roughness", 0.5), 4), "metallic": round(inp(b, "Metallic", 0.0), 4),
         "specular": round(inp(b, "Specular IOR Level", 0.5), 4), "color": col(b.inputs["Base Color"])}
    imgs = by("ShaderNodeTexImage")
    if m.name.startswith("Foliage"):
        d["kind"] = "foliage"
        return d
    if by("ShaderNodeVertexColor"):
        d["kind"] = "vertex_color"
        return d
    if imgs:
        d["kind"] = "pbr"
        for t in imgs:
            src = bpy.path.abspath(t.image.filepath, library=t.image.library)
            src = os.path.normpath(src if os.path.isabs(src) else os.path.join(blend_dir, src))
            fn = os.path.basename(src)
            key = "diff" if "_diff" in fn else "rough" if "_rough" in fn else "normal"
            d[key] = fn
            dst = os.path.join(out, "textures", fn)
            if not os.path.exists(dst):
                shutil.copy2(src, dst)
        d["uv_scale"] = round(by("ShaderNodeMapping")[0].inputs["Scale"].default_value[0], 6)
        e = by("ShaderNodeValToRGB")[0].color_ramp.elements
        d["tint_low"], d["tint"] = [round(c, 5) for c in e[0].color[:3]], [round(c, 5) for c in e[1].color[:3]]
        d["normal_strength"] = round(by("ShaderNodeNormalMap")[0].inputs["Strength"].default_value, 4)
        rm = [n for n in by("ShaderNodeMath") if n.operation == "MULTIPLY"]
        d["rough_mul"] = round(rm[0].inputs[1].default_value, 4) if rm else 1.0
        return d
    waves = by("ShaderNodeTexWave")
    if waves:
        d["kind"] = "metal_wave"
        d["pitch"] = round(0.314 / waves[0].inputs["Scale"].default_value, 5)
        e = by("ShaderNodeValToRGB")[0].color_ramp.elements
        d["ramp"] = [round(e[0].position, 4), round(e[1].position, 4)]
        bp = by("ShaderNodeBump")[0]
        d["bump"] = round(bp.inputs["Strength"].default_value * bp.inputs["Distance"].default_value, 5)
        return d
    bricks = by("ShaderNodeTexBrick")
    if bricks:
        br = bricks[0]
        d.update({"cell": [round(br.inputs["Brick Width"].default_value, 5), round(br.inputs["Row Height"].default_value, 5)],
                  "mortar_size": round(br.inputs["Mortar Size"].default_value, 5), "offset": round(br.offset, 3),
                  "c1": col(br.inputs["Color1"]), "c2": col(br.inputs["Color2"]), "mortar": col(br.inputs["Mortar"])})
        if by("ShaderNodeBsdfTransparent"):
            d["kind"] = "wire_mesh"
            d["rotation"] = round(math.degrees(by("ShaderNodeMapping")[0].inputs["Rotation"].default_value[2]), 3)
        elif by("ShaderNodeUVMap"):
            d["kind"] = "grid_uv"
        else:
            d["kind"] = "brick_world"
            comb = by("ShaderNodeCombineXYZ")[0]
            d["horizontal"] = comb.inputs[0].links[0].from_node.bl_idname != "ShaderNodeMath"
            e = by("ShaderNodeValToRGB")[0].color_ramp.elements
            d["dirt"] = round(1.0 - e[0].color[0], 4)
        return d
    mixes = [n for n in by("ShaderNodeMix") if n.data_type == "RGBA" and n.blend_type == "MIX"]
    noises = by("ShaderNodeTexNoise")
    if mixes and noises:
        d["kind"] = "noisy"
        mx = mixes[0]
        d["c1"], d["c2"] = [round(c, 5) for c in mx.inputs[6].default_value[:3]], [round(c, 5) for c in mx.inputs[7].default_value[:3]]
        fac_src = mx.inputs[0].links[0].from_node
        if fac_src.type == "VALTORGB":
            d["transition"] = [round(e.position, 5) for e in fac_src.color_ramp.elements]
            fac_src = fac_src.inputs[0].links[0].from_node
        d["scale"] = round(fac_src.inputs["Scale"].default_value, 4)
        return d
    d["kind"] = "simple"
    return d


mats = {}
for m in bpy.data.materials:
    if m.use_nodes and m.users:
        mats[m.name] = describe(m)

# ------------------------------------------------------------ 2. sun and cameras
scene = bpy.context.scene
info = {"sun": None, "cameras": []}
for ob in scene.objects:
    if ob.type == "LIGHT" and ob.data.type == "SUN":
        dvec = ob.matrix_world.to_3x3() @ __import__("mathutils").Vector((0, 0, -1))
        info["sun"] = {"direction": g(dvec), "energy": ob.data.energy, "angle_deg": math.degrees(ob.data.angle)}
RES = {"CamFront": (1600, 840), "CamCorner": (1140, 880), "CamRight": (1115, 720), "CamGable": (842, 598),
       "CamLane": (1600, 937), "Cam17": (1400, 987), "CamNeighbour": (1600, 848), "CamNeighbourLeft": (1315, 1040),
       "CamRow17": (1500, 900), "CamRow17Front": (1900, 520), "CamStreetFrom17": (1400, 766), "CamStreetEast": (1600, 862)}
# Append new cameras without changing the existing keyboard shortcuts.
for camera in scene.objects:
    if camera.type == "CAMERA":
        RES.setdefault(camera.name, (1800, 1200) if camera.name == "CamMosciska" else (1530, 900))
for name, (w, h) in RES.items():
    ob = scene.objects.get(name)
    if not ob:
        continue
    R = ob.matrix_world.to_3x3()
    sensor = ob.data.sensor_width
    hfov = 2 * math.degrees(math.atan(sensor / 2 / ob.data.lens)) if w >= h else \
        2 * math.degrees(math.atan((sensor / 2) * w / h / ob.data.lens))
    info["cameras"].append({"name": name, "position": g(ob.matrix_world.translation),
                            "forward": g(R @ __import__("mathutils").Vector((0, 0, -1))),
                            "up": g(R @ __import__("mathutils").Vector((0, 1, 0))),
                            "hfov": round(hfov, 4), "size": [w, h]})

# ------------------------------------------------------------ 3. bake modifiers, drop helpers
dg = bpy.context.evaluated_depsgraph_get()
cutter_colls = [c for c in bpy.data.collections if c.name.startswith("Cutters")]
cutters = {o for c in cutter_colls for o in c.all_objects}
baked = {}
for ob in list(scene.objects):
    if ob in cutters or ob.type not in {"MESH", "CURVE", "FONT"}:
        continue
    if ob.type == "MESH" and not ob.modifiers:
        continue
    baked[ob.name] = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
for name, me in baked.items():
    ob = scene.objects[name]
    if ob.type == "MESH":
        ob.modifiers.clear()
        ob.data = me
    else:                                      # curve -> new mesh object in the same collections
        new = bpy.data.objects.new(name + "_mesh", me)
        new.matrix_world = ob.matrix_world
        for c in ob.users_collection:
            c.objects.link(new)
        bpy.data.objects.remove(ob)
for ob in list(scene.objects):
    if ob in cutters or (ob.hide_render and "~far" not in ob.name) or ob.type not in {"MESH"}:
        bpy.data.objects.remove(ob)

# Bake the foliage shader's gamma correction into linear vertex colours.
import numpy as np
for me in bpy.data.meshes:
    attr = me.color_attributes.get("Col")
    if not attr or not me.users:
        continue
    for mat in me.materials:
        if not mat or mats.get(mat.name, {}).get("kind") != "foliage":
            continue
        gamma = next((n for n in mat.node_tree.nodes if n.type == "GAMMA"), None)
        if gamma:
            colors = np.empty((len(attr.data), 4), dtype=np.float32)
            attr.data.foreach_get("color", colors.ravel())
            colors[:, :3] **= gamma.inputs["Gamma"].default_value
            attr.data.foreach_set("color", colors.ravel())
        break

# ------------------------------------------------------------ 4. plain glTF materials (Godot replaces them by name)
for m in bpy.data.materials:
    if not m.use_nodes:
        continue
    nt = m.node_tree
    nt.nodes.clear()
    o = nt.nodes.new("ShaderNodeOutputMaterial")
    b = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(b.outputs[0], o.inputs["Surface"])
    d = mats.get(m.name, {})
    c = d.get("c1") or d.get("color") or [0.5, 0.5, 0.5]
    b.inputs["Base Color"].default_value = (*c, 1)
    if d.get("kind") in {"foliage", "vertex_color"}:    # keeps COLOR_0 in the export
        vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"
        nt.links.new(vc.outputs["Color"], b.inputs["Base Color"])

# LODs only for heavy solid meshes: the cards of plants cannot be simplified, small meshes do not need it.
# Godot reads the list from the import file, by mesh name (its own names have _ for a dot).
heavy = sorted({ob.data.name for ob in scene.objects if ob.type == "MESH" and len(ob.data.materials) and ob.data.materials[0]
                and ob.data.materials[0].name.split(".")[0] not in ("Foliage", "FoliageCards")
                and sum(len(p.vertices) - 2 for p in ob.data.polygons) > 5000})
importer = os.path.join(out, "scene", "street.glb.import")
if os.path.exists(importer):
    import re
    text = open(importer, encoding="utf-8").read()
    listed = ",\n".join('"street_%s": {\n"generate/lods": 1\n}' % n.replace('"', '\\"').replace(".", "_") for n in heavy)
    text = re.sub(r"_subresources=\{.*?\n(?=gltf/)", lambda _: "_subresources={\n\"meshes\": {\n" + listed + "\n}\n}\n", text, flags=re.S)
    open(importer, "w", encoding="utf-8", newline="\n").write(text)
print("LODs for", len(heavy), "meshes")

glb = os.path.join(out, "scene", "street.glb")
bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", export_apply=False, export_yup=True,
                          export_cameras=False, export_lights=False, export_image_format="NONE",
                          export_vertex_color="NAME", export_vertex_color_name="Col", export_all_vertex_colors=False, export_tangents=False, export_extras=False,
                          use_visible=False)
json.dump(mats, open(os.path.join(out, "scene", "materials.json"), "w", encoding="utf-8"), indent=1)
json.dump(info, open(os.path.join(out, "scene", "scene.json"), "w", encoding="utf-8"), indent=1)
print("EXPORT OK", glb, round(os.path.getsize(glb) / 1e6, 1), "MB,", len(mats), "materials,",
      len(info["cameras"]), "cameras, sun", info["sun"])
