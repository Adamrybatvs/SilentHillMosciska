## Lit windows at night: about half of the houses have a warm light on behind the glass, one has a
## television flickering blue. The glass surfaces (materials named in GLASS) of the window meshes in
## street.glb get an emissive override; window meshes no bigger than LIGHT_MAX_SIZE also get a dim
## warm OmniLight at their centre, which spills light onto the ground in front. Cars are skipped.
## Which windows are lit is fixed (a hash of the mesh name), so the street looks the same every night.
## fog_town.gd creates this node and calls set_on() when night starts or ends.
extends Node3D

const GLASS := ["Glass", "Odbicie nieba", "Szyba połaci", "Firanka"]
const SKIP := ["auto", "kombi", "car"]
const LIT_PERCENT := 55
const LIGHT_MAX_SIZE := 6.0
const WARM := Color(1.0, 0.55, 0.22)
const TV := Color(0.55, 0.7, 1.0)

var windows: Array = []          # {mi, surfaces: [idx], before: [Material], mat, light, tv}
var on := false
var warm_mat: StandardMaterial3D
var curtain_mat: StandardMaterial3D
var tv_mat: StandardMaterial3D
var tv_left := 0.0


func _emissive(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c.darkened(0.6)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.roughness = 0.3
	return m


func _ready() -> void:
	warm_mat = _emissive(WARM, 0.75)
	curtain_mat = _emissive(WARM.lightened(0.1), 0.6)
	tv_mat = _emissive(TV, 0.8)
	var main := get_parent()
	var tv_done := false
	for mi in main.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var low: String = String(mi.name).to_lower()
		if SKIP.any(func(k): return k in low):
			continue
		var surfaces: Array = []
		var curtains: Array = []
		for i in mi.mesh.get_surface_count():
			var m: Material = mi.mesh.surface_get_material(i)
			if m and m.resource_name in GLASS:
				surfaces.append(i)
				curtains.append(m.resource_name == "Firanka")
		if surfaces.is_empty() or absi(hash(String(mi.name))) % 100 >= LIT_PERCENT:
			continue
		var box: AABB = mi.global_transform * mi.get_aabb()
		var tv := not tv_done and box.size.length() < 4.0 and box.position.y < 3.0
		tv_done = tv_done or tv
		var light: OmniLight3D = null
		if box.size.x < LIGHT_MAX_SIZE and box.size.y < LIGHT_MAX_SIZE and box.size.z < LIGHT_MAX_SIZE:
			light = OmniLight3D.new()
			light.position = box.get_center()
			light.light_color = TV if tv else WARM
			light.light_energy = 0.0
			light.omni_range = 6.0
			light.omni_attenuation = 1.4
			light.light_volumetric_fog_energy = 0.6
			light.visible = false
			add_child(light)
		var before: Array = []
		for i in surfaces:
			before.append(mi.get_surface_override_material(i))
		windows.append({"mi": mi, "surfaces": surfaces, "curtains": curtains, "before": before,
				"light": light, "tv": tv})


func set_on(v: bool) -> void:
	on = v
	for w in windows:
		for k in w["surfaces"].size():
			var i: int = w["surfaces"][k]
			var m: Material = w["before"][k]
			if v:
				m = tv_mat if w["tv"] else (curtain_mat if w["curtains"][k] else warm_mat)
			w["mi"].set_surface_override_material(i, m)
		if w["light"]:
			w["light"].visible = v
			w["light"].light_energy = 1.3 if v else 0.0


func _process(delta: float) -> void:
	if not on:
		return
	tv_left -= delta
	if tv_left > 0.0:
		return
	tv_left = randf_range(0.06, 0.35)                     # cuts between shots
	var level := randf_range(0.25, 0.9)
	var c := TV.lerp(Color(0.9, 0.95, 1.0), randf())
	tv_mat.emission = c
	tv_mat.emission_energy_multiplier = level
	for w in windows:
		if w["tv"] and w["light"]:
			w["light"].light_color = c
			w["light"].light_energy = 1.1 * level
