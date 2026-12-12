## Builds Godot materials from scene/materials.json (written by export_godot.py from the
## Blender node trees) and puts them on the imported meshes by material name.
class_name StreetMaterials
extends RefCounted

const SH_PBR := preload("res://shaders/pbr_tiled.gdshader")
const SH_NOISY := preload("res://shaders/noisy.gdshader")
const SH_BRICK := preload("res://shaders/brick.gdshader")
const SH_METAL := preload("res://shaders/metal_wave.gdshader")
const SH_WIRE := preload("res://shaders/wire_mesh.gdshader")

var by_name := {}
var kinds := {}


func _v3(a) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _lin(a) -> Color:
	# Blender colours are linear; StandardMaterial3D albedo is sRGB.
	return Color(a[0], a[1], a[2]).linear_to_srgb()


func _shader(sh: Shader, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


func build(defs: Dictionary) -> void:
	for name in defs:
		var d: Dictionary = defs[name]
		var m: Material
		match d["kind"]:
			"pbr":
				m = _shader(SH_PBR, {
					"albedo_tex": load("res://textures/" + d["diff"]),
					"normal_tex": load("res://textures/" + d["normal"]),
					"rough_tex": load("res://textures/" + d["rough"]),
					"uv_scale": d["uv_scale"], "tint": _v3(d["tint"]), "tint_low": _v3(d["tint_low"]),
					"normal_strength": d["normal_strength"], "rough_mul": d["rough_mul"]})
			"noisy":
				var transition: Array = d.get("transition", [0.25, 0.75])
				m = _shader(SH_NOISY, {"c1": _v3(d["c1"]), "c2": _v3(d["c2"]), "scale": d["scale"],
					"transition": Vector2(transition[0], transition[-1]),
					"roughness": d["roughness"], "metallic": d["metallic"]})
			"brick_world", "grid_uv":
				var mode := 2 if d["kind"] == "grid_uv" else (1 if d.get("horizontal", false) else 0)
				m = _shader(SH_BRICK, {"mode": mode, "c1": _v3(d["c1"]), "c2": _v3(d["c2"]),
					"mortar_color": _v3(d["mortar"]), "cell": Vector2(d["cell"][0], d["cell"][1]),
					"offset": d["offset"], "mortar": d["mortar_size"], "dirt": d.get("dirt", 0.0),
					"roughness": d["roughness"], "specular": d["specular"]})
			"metal_wave":
				m = _shader(SH_METAL, {"color": _v3(d["color"]), "pitch": d["pitch"],
					"ramp": Vector2(d["ramp"][0], d["ramp"][1]), "bump": d["bump"],
					"roughness": d["roughness"], "metallic": d["metallic"]})
			"wire_mesh":
				m = _shader(SH_WIRE, {"color": _v3(d["color"]), "cell": Vector2(d["cell"][0], d["cell"][1]),
					"wire": d["mortar_size"], "rotation": d["rotation"],
					"metallic": d["metallic"], "roughness": d["roughness"]})
			"foliage", "vertex_color":
				var f := StandardMaterial3D.new()
				f.vertex_color_use_as_albedo = true
				f.albedo_color = Color.WHITE
				f.cull_mode = BaseMaterial3D.CULL_DISABLED
				f.roughness = d["roughness"]
				f.backlight_enabled = d["kind"] == "foliage"
				f.backlight = Color(0.35, 0.35, 0.35)
				m = f
			_:
				var s := StandardMaterial3D.new()
				s.albedo_color = _lin(d["color"])
				s.roughness = d["roughness"]
				s.metallic = d["metallic"]
				s.metallic_specular = d["specular"]
				m = s
		m.resource_name = name
		by_name[name] = m
		kinds[name] = d["kind"]


## Replaces the imported placeholder materials. Returns the MeshInstance3D nodes it touched.
func apply(root: Node) -> Array:
	var out := []
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			var src := mesh.surface_get_material(s)
			if src and by_name.has(src.resource_name):
				mi.set_surface_override_material(s, by_name[src.resource_name])
			elif src:
				push_warning("No material definition for '%s' on %s" % [src.resource_name, mi.name])
		out.append(mi)
	return out


func surface_kinds(mi: MeshInstance3D) -> Array:
	var ks := []
	for s in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(s)
		ks.append(kinds.get(src.resource_name, "") if src else "")
	return ks
