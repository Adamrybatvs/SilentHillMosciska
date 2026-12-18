@tool
## Builds Godot materials from scene/materials.json (written by export_godot.py from the
## Blender node trees) and puts them on the imported meshes by material name.
class_name StreetMaterials
extends RefCounted

const SH_PBR := preload("res://shaders/pbr_tiled.gdshader")
const SH_NOISY := preload("res://shaders/noisy.gdshader")
const SH_BRICK := preload("res://shaders/brick.gdshader")
const SH_METAL := preload("res://shaders/metal_wave.gdshader")
const SH_WIRE := preload("res://shaders/wire_mesh.gdshader")

const SH_PAINT := preload("res://shaders/paint.gdshader")
const SH_VERTEX := preload("res://shaders/vertex_surface.gdshader")
const MASKS := preload("res://textures/surface_masks.png")

var by_name := {}
var kinds := {}


func _v3(a) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func set_weather(mode: String) -> void:
	set_dampness({"day": 0.0, "fog": 0.87, "night": 0.68}[mode])


## Wet look of every street material, 0 dry .. 1 soaked (fog_town.gd blends it during the change).
func set_dampness(wet: float) -> void:
	for material: ShaderMaterial in by_name.values():
		material.set_shader_parameter("dampness", wet)


func _shader(sh: Shader, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("surface_masks", MASKS)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


func build(defs: Dictionary) -> void:
	for name in defs:
		var d: Dictionary = defs[name]
		var m: ShaderMaterial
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
				m = _shader(SH_VERTEX, {"leaves": d["kind"] == "foliage", "roughness": d["roughness"]})
			_:
				m = _shader(SH_PAINT, {"color": _v3(d["color"]), "roughness": d["roughness"],
					"metallic": d["metallic"], "specular": d["specular"],
					"relief": clampf(d["roughness"] * 0.65, 0.06, 0.52)})
		if d["kind"] == "noisy":
			var wood := ["Bark", "Kora", "Wood", "Stained boards", "Stara sosna", "Deski", "Modrzew"]
			if wood.any(func(prefix): return name.begins_with(prefix)):
				m.set_shader_parameter("fibres", 0.92)
			m.set_shader_parameter("relief", clampf(d["roughness"] * 1.25, 0.18, 1.1))
		if d["kind"] == "pbr":
			m.set_shader_parameter("aggregate", d["diff"].begins_with("asphalt_"))
			m.set_shader_parameter("paving", d["diff"].begins_with("asphalt_") or "pavers" in d["diff"] or "concrete_floor" in d["diff"])
			if name == "GroundGrass":
				m.set_shader_parameter("absorbent", true)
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


## Use identical textures and shadow flags for the editor and the game.
func create_street() -> Node3D:
	build(JSON.parse_string(FileAccess.get_file_as_string("res://scene/materials.json")))
	var street: Node3D = load("res://scene/street.glb").instantiate()
	var touched := apply(street)
	for mi in touched:
		var ks: Array = surface_kinds(mi)
		if "foliage" in ks:
			# grass blades: no shadows (cheap); bushes and trees keep them
			if mi.name.begins_with("Grass") or mi.name in ["Edge tufts", "Clipped garden", "Track margin", "Field margin"]:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		if "wire_mesh" in ks:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not Engine.is_editor_hint() and mi.name not in ["Loose aggregate and gravel heap", "Rutted verge", "Loose stones east", "Loose stones field", "Road seam", "RoadPatches"]:
			if is_dense_panel(mi):
				add_box_collision(mi)
			else:
				mi.create_trimesh_collision()
	return street


## A thin flat thing made of many small triangles: wrought-iron fence panels and gates, banners,
## sign boards. As a trimesh collider such a panel costs the player's move_and_slide tens to
## hundreds of ms per physics step while the player leans on it (the twin-duplex gate in front of
## Młody: 39 536 triangles, up to 274 ms per step), so it gets one box of its own size instead.
const PANEL_THICKNESS := 0.12          # m, thinnest side of the mesh's box
const PANEL_TRIANGLES := 2000


func is_dense_panel(mi: MeshInstance3D) -> bool:
	var size := mi.get_aabb().size
	if minf(size.x, size.z) >= PANEL_THICKNESS or size.y < 0.3:
		return false                       # only standing panels; flat patches on the ground stay trimesh
	var tris := 0
	for s in mi.mesh.get_surface_count():
		var n: int = mi.mesh.surface_get_array_index_len(s)
		tris += (n if n > 0 else mi.mesh.surface_get_array_len(s)) / 3
	return tris > PANEL_TRIANGLES


## Same node layout as create_trimesh_collision(): a StaticBody3D "<name>_col" under the mesh.
func add_box_collision(mi: MeshInstance3D) -> void:
	var aabb := mi.get_aabb()
	var box := BoxShape3D.new()
	box.size = aabb.size.max(Vector3.ONE * 0.05)        # banners are 4 mm thin: keep the box solid
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position = aabb.get_center()
	var body := StaticBody3D.new()
	body.name = String(mi.name) + "_col"
	body.add_child(shape)
	mi.add_child(body)
