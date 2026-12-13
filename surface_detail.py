"""Shared Blender detail layer. Keeps original material nodes readable by export_godot.py."""
from pathlib import Path
import bpy

ROOT = Path(__file__).resolve().parent
LABEL = "Mościska | Surface detail"


def make_layer(image):
    tree = bpy.data.node_groups.new(LABEL, "ShaderNodeTree")
    for direction in ("INPUT", "OUTPUT"):
        for name, kind in (("Color", "Color"), ("Roughness", "Float"), ("Normal", "Vector")):
            tree.interface.new_socket(name=name, in_out=direction, socket_type="NodeSocket" + kind)
    for name in ("Strength", "Fibres"):
        tree.interface.new_socket(name=name, in_out="INPUT", socket_type="NodeSocketFloat")

    link = tree.links.new

    def node(kind, x, y):
        n = tree.nodes.new(kind)
        n.location = x, y
        return n

    src = node("NodeGroupInput", -420, 470).outputs
    dst = node("NodeGroupOutput", 970, 370).inputs
    position = node("ShaderNodeNewGeometry", -1370, 0).outputs["Position"]

    def sample(scale, y):
        mapping = node("ShaderNodeVectorMath", -1150, y)
        mapping.operation = "SCALE"
        link(position, mapping.inputs[0])
        mapping.inputs["Scale"].default_value = scale
        tex = node("ShaderNodeTexImage", -920, y)
        tex.image = image
        tex.projection = "BOX"
        tex.projection_blend = 0.22
        link(mapping.outputs[0], tex.inputs["Vector"])
        channels = node("ShaderNodeSeparateColor", -610, y)
        link(tex.outputs[0], channels.inputs[0])
        return channels.outputs

    def math(op, x, y, *values):
        n = node("ShaderNodeMath", x, y)
        n.operation = op
        for socket, v in zip(n.inputs, values):
            if isinstance(v, (int, float)):
                socket.default_value = v
            else:
                link(v, socket)
        return n.outputs[0]

    fine = sample(0.66, 0)
    broad = sample(0.065, -420)
    grain = node("ShaderNodeMix", -390, 40)
    link(src["Fibres"], grain.inputs[0])
    link(fine[0], grain.inputs[2])
    link(fine[2], grain.inputs[3])
    variation = math("MULTIPLY_ADD", -160, -250, broad[1], 0.65, -0.5)
    wear = math("MULTIPLY_ADD", 30, -120, grain.outputs[0], 0.37, variation)
    gain = math("MULTIPLY_ADD", 240, 260, wear, src["Strength"], 1.0)
    color = node("ShaderNodeVectorMath", 650, 540)
    color.operation = "SCALE"
    link(src["Color"], color.inputs[0])
    link(gain, color.inputs["Scale"])
    link(color.outputs[0], dst["Color"])
    delta = math("MULTIPLY", 250, -90, wear, src["Strength"])
    rough = math("MULTIPLY_ADD", 650, 290, delta, -0.26, src["Roughness"])
    rough.node.use_clamp = True
    link(rough, dst["Roughness"])
    bump = node("ShaderNodeBump", 650, -30)
    link(src["Strength"], bump.inputs["Strength"])
    bump.inputs["Distance"].default_value = 0.0016
    link(grain.outputs[0], bump.inputs["Height"])
    link(src["Normal"], bump.inputs["Normal"])
    link(bump.outputs["Normal"], dst["Normal"])
    return tree


def apply_detail():
    group = None
    count = 0
    for m in bpy.data.materials:
        if not m.users or not m.node_tree:
            continue
        tree = m.node_tree
        if tree.nodes.get(LABEL):
            continue
        bsdf = next((n for n in tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
        if not bsdf:
            continue
        if group is None:
            image = bpy.data.images.load(str(ROOT / 'godot/textures/surface_masks.png'), check_existing=True)
            image.colorspace_settings.name = 'Non-Color'
            group = make_layer(image)
        layer = tree.nodes.new('ShaderNodeGroup')
        layer.node_tree = group
        layer.name = LABEL
        layer.location = bsdf.location.x - 280, bsdf.location.y - 460
        strength = min(1.0, bsdf.inputs["Roughness"].default_value * 1.15)
        if m.name.startswith(("Foliage", "Baner")):
            strength = 0.23
        elif not bsdf.inputs["Base Color"].is_linked:
            strength *= 0.5
        layer.inputs["Strength"].default_value = strength
        wood = ("Bark", "Kora", "Wood", "Stained boards", "Stara sosna", "Deski", "Modrzew", "ShedBoards")
        layer.inputs["Fibres"].default_value = 0.92 if m.name.startswith(wood) else 0
        for name, target in (("Color", "Base Color"), ("Normal", "Normal"), ("Roughness", "Roughness")):
            socket = bsdf.inputs[target]
            if socket.is_linked:
                tree.links.new(socket.links[0].from_socket, layer.inputs[name])
            elif name == "Normal":
                geo = tree.nodes.new("ShaderNodeNewGeometry")
                geo.location = layer.location.x - 220, layer.location.y - 210
                tree.links.new(geo.outputs["Normal"], layer.inputs[name])
            else:
                layer.inputs[name].default_value = socket.default_value
            tree.links.new(layer.outputs[name], socket)
        count += 1
    print("Surface detail applied to", count, "materials")


if __name__ == "__main__":
    apply_detail()
