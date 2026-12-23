## Lit windows at night: about one window in five has a warm light on behind the glass, one has a
## television flickering blue. The glass surfaces (materials named in GLASS) of the window meshes in
## street.glb get an emissive override; window meshes no bigger than LIGHT_MAX_SIZE also get a dim
## warm OmniLight at their centre, which spills light onto the ground in front. Cars are skipped.
## Which windows are lit is fixed (a hash of the mesh name), so the street looks the same every night.
## Panes with a room behind them (window_room.gdshader) are not overridden: their lamp is switched on.
## fog_town.gd creates this node and calls set_on() when night starts or ends.
extends Node3D

const GLASS := ["Glass", "Odbicie nieba", "Szyba połaci", "Firanka"]
const CAR := "Tyre"                # a mesh with this material is a vehicle
const LIT_PERCENT := 22
const ROW := "W17"                 # windows of the terrace: W17g0, W17g1... have almost equal hashes,
const ROW_SEED := 22               # so they are mixed again; the seed picks which five are lit
const LIGHT_MAX_SIZE := 6.0
const WARM_PALETTE := [
	Color(1.0, 0.56, 0.24),    # warm tungsten bulb
	Color(1.0, 0.72, 0.42),    # soft amber lamp
	Color(0.98, 0.84, 0.62),   # warm cream room light
	Color(0.86, 0.94, 0.96),   # cool kitchen fluorescent
]
const TV := Color(0.55, 0.7, 1.0)

const ROOM_GAIN := 2.4             # lamp in the room against the flat emission of the plain panes

var windows: Array = []          # {mi, rooms, surfaces: [idx], before: [Material], mat, light, tv}
var on := false
var warm_mats: Array[StandardMaterial3D] = []
var curtain_mats: Array[StandardMaterial3D] = []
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
	for c in WARM_PALETTE:
		warm_mats.append(_emissive(c, 0.78))
		curtain_mats.append(_emissive(c.lightened(0.08), 0.62))
	tv_mat = _emissive(TV, 0.85)
	var main := get_parent()
	var tv_done := false
	for mi in main.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var surfaces: Array = []
		var curtains: Array = []
		var rooms := false
		var car := false
		for i in mi.mesh.get_surface_count():
			var m: Material = mi.mesh.surface_get_material(i)
			car = car or (m != null and m.resource_name == CAR)
			var shown: Material = mi.get_surface_override_material(i)
			if shown and shown.resource_name == "WindowRoom":
				rooms = true
				continue
			if m and m.resource_name in GLASS:
				surfaces.append(i)
				curtains.append(m.resource_name == "Firanka")
		var title := String(mi.name)
		var h := absi(hash(title))
		if title.begins_with(ROW):
			h = absi(hash(hash(title) + ROW_SEED))
		if car or (surfaces.is_empty() and not rooms) or h % 100 >= LIT_PERCENT:
			continue
		var box: AABB = mi.global_transform * mi.get_aabb()
		var tv := not tv_done and box.size.length() < 4.0 and box.position.y < 3.0
		tv_done = tv_done or tv
		var pal_idx := (h / 100) % WARM_PALETTE.size()
		var w_col: Color = WARM_PALETTE[pal_idx]
		var w_gain := 0.95 + float((h / 400) % 50) * 0.014
		var light: OmniLight3D = null
		if box.size.x < LIGHT_MAX_SIZE and box.size.y < LIGHT_MAX_SIZE and box.size.z < LIGHT_MAX_SIZE:
			light = OmniLight3D.new()
			light.position = box.get_center()
			light.light_color = TV if tv else w_col
			light.light_energy = 0.0
			light.omni_range = 6.8
			light.omni_attenuation = 1.35
			light.light_volumetric_fog_energy = 0.65
			light.visible = false
			add_child(light)
		var before: Array = []
		for i in surfaces:
			before.append(mi.get_surface_override_material(i))
		windows.append({"mi": mi, "rooms": rooms, "surfaces": surfaces, "curtains": curtains, "before": before,
				"light": light, "tv": tv, "pal": pal_idx, "gain": w_gain})


func set_on(v: bool) -> void:
	on = v
	for w in windows:
		if w["rooms"]:
			_lamp(w, (TV if w["tv"] else WARM_PALETTE[w["pal"]]) if v else Color.BLACK, float(w["gain"]))
		for k in w["surfaces"].size():
			var i: int = w["surfaces"][k]
			var m: Material = w["before"][k]
			if v:
				var p: int = w["pal"]
				m = tv_mat if w["tv"] else (curtain_mats[p] if w["curtains"][k] else warm_mats[p])
			w["mi"].set_surface_override_material(i, m)
		if w["light"]:
			w["light"].visible = v
			w["light"].light_energy = (1.45 * float(w["gain"])) if v else 0.0


func _lamp(w: Dictionary, c: Color, energy: float) -> void:
	var l := c.srgb_to_linear() * energy * ROOM_GAIN
	w["mi"].set_instance_shader_parameter("lamp", Vector4(l.r, l.g, l.b, 1.0))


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
		if w["tv"] and w["rooms"]:
			_lamp(w, c, level)
		if w["tv"] and w["light"]:
			w["light"].light_color = c
			w["light"].light_energy = 1.1 * level
