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
const SH_LEAF := preload("res://shaders/leaf_cards.gdshader")
const SH_CAR_GLASS := preload("res://shaders/car_glass.gdshader")
const CAR_DIRT := {"Tyre": 0.75, "Car trim": 0.6, "Alloy": 0.5, "Number plate": 0.35, "Tail lamp": 0.3}
const SH_WINDOW := preload("res://shaders/window_room.gdshader")
const SH_GRASS := preload("res://shaders/grass.gdshader")
const MASKS := preload("res://textures/surface_masks.png")

var by_name := {}
var kinds := {}
var _tex_cache := {}


func _v3(a) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _tex(file: String) -> Texture2D:
	if not _tex_cache.has(file):
		var path := "res://textures/" + file
		_tex_cache[file] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[file]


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


func _apply_noisy_detail(m: ShaderMaterial, name: String, d: Dictionary) -> void:
	var cfg: Dictionary = {}
	if name.begins_with("Karpiowka") or name in ["Brązowa dachówka", "Grafitowa dachówka", "RidgeCap"]:
		cfg = {"prefix": "proc_roof_tile", "scale": 1.15, "nstr": 1.65, "dstr": 0.82, "rmix": 0.68, "ao": 0.48}
	elif name.begins_with("Blachodachówka") or name in ["Czerwona blachodachówka", "Czerwony dach z blachy"]:
		cfg = {"prefix": "proc_metal_tile", "scale": 0.95, "nstr": 1.80, "dstr": 0.62, "rmix": 0.62, "ao": 0.42, "coat": 0.24, "coat_r": 0.22, "spec": 0.58}
	elif name == "Bark":
		cfg = {"prefix": "proc_bark", "scale": 1.35, "nstr": 1.85, "dstr": 0.88, "rmix": 0.78, "ao": 0.52}
	elif name == "Kora brzozowa":
		cfg = {"prefix": "proc_birch", "scale": 1.40, "nstr": 1.35, "dstr": 0.96, "rmix": 0.78, "ao": 0.34}
	elif name.begins_with("Kamień polny") or name.begins_with("Łupek słupka"):
		cfg = {"prefix": "proc_stone", "scale": 1.10, "nstr": 1.90, "dstr": 0.86, "rmix": 0.74, "ao": 0.52}
	elif name in ["Sand", "Wydeptany piach", "Uschnięte chwasty", "Mokry tłuczeń"]:      # fine grain; at gravel scale it reads as cobbles
		cfg = {"prefix": "proc_gravel", "scale": 4.2, "nstr": 0.75, "dstr": 0.55, "rmix": 0.60, "ao": 0.30}
	elif name in ["Żwir polny", "Żwir z piaskiem", "Ubita ziemia", "Dry wheel rut", "Przetarcia", "Jasny tłuczeń"]:
		cfg = {"prefix": "proc_gravel", "scale": 1.45, "nstr": 1.65, "dstr": 0.78, "rmix": 0.72, "ao": 0.46}
	elif name in ["Cegła jasna", "Cegła licowa", "Stary mur ceglany", "Bielona cegła", "Rama ceglana",
			"Kiln 0", "Kiln 1", "Kiln 2", "Kiln 3"] or name.begins_with("Wypał"):
		cfg = {"alb": "red_bricks_04_diff_2k.jpg", "nor": "red_bricks_04_nor_gl_2k.jpg", "rough": "red_bricks_04_rough_2k.jpg",
			"srgb": true, "gain": 3.05, "scale": 0.45, "nstr": 1.45, "dstr": 0.74, "rmix": 0.72, "ao": 0.46}
	elif name in ["Deski wiaty", "WoodDark", "Stojak dachowy", "Modrzew"] or name.begins_with("Stained boards") or name.begins_with("Stara sosna"):
		cfg = {"alb": "weathered_planks_diff_2k.jpg", "nor": "weathered_planks_nor_gl_2k.jpg", "rough": "weathered_planks_rough_2k.jpg",
			"srgb": true, "gain": 3.25, "scale": 0.55, "nstr": 1.40, "dstr": 0.76, "rmix": 0.74, "ao": 0.46}
		m.set_shader_parameter("fibres", 0.92)
	elif name in ["Front sklepu", "Tynk sklepu", "Cokół sklepu", "Tynk kremowy bliźniaka", "Tynk oficyny",
			"Szary tynk", "Szary tynk przy boisku", "Stary tynk", "Stary tynk.001", "Zielony tynk",
			"Limewash", "Wapno ze śladami wilgoci", "Łuszczący tynk muru", "RenderWhite", "Jasna spoina", "Stara fuga"]:
		cfg = {"alb": "plaster_grey_04_diff_2k.jpg", "nor": "plaster_grey_04_nor_gl_2k.jpg", "rough": "plaster_grey_04_rough_2k.jpg",
			"srgb": true, "gain": 1.80, "scale": 0.68, "nstr": 1.15, "dstr": 0.62, "rmix": 0.66, "ao": 0.30}
	elif name.begins_with("Spray "):
		cfg = {"alb": "plaster_grey_04_diff_2k.jpg", "nor": "plaster_grey_04_nor_gl_2k.jpg", "rough": "plaster_grey_04_rough_2k.jpg",
			"srgb": true, "gain": 1.80, "scale": 0.68, "nstr": 0.85, "dstr": 0.28, "rmix": 0.45, "ao": 0.14}
	elif name in ["Rdzawa blacha", "Rdza na blasze", "Oxide panels", "Oksydowana krata", "Okap wiaty", "Obramienie bramy"]:
		cfg = {"prefix": "proc_rust", "scale": 0.95, "nstr": 1.25, "dstr": 0.80, "rmix": 0.82, "ao": 0.28}
		if float(d["metallic"]) < 0.15:
			m.set_shader_parameter("metallic", 0.32)
	elif name in ["Bordowa emalia", "Brunatna emalia", "Kremowa farba", "DoorRed", "FencePaint", "Skrzynka gazowa", "Żółty lakier"]:
		cfg = {"prefix": "proc_rust", "scale": 0.85, "nstr": 0.42, "dstr": 0.22, "rmix": 0.35, "ao": 0.10, "coat": 0.32, "coat_r": 0.22, "spec": 0.56}
	elif name in ["Spring field", "Zboże na wyjeździe", "Słoma"]:
		cfg = {"alb": "sparse_grass_diff_2k.jpg", "nor": "sparse_grass_nor_gl_2k.jpg", "rough": "sparse_grass_rough_2k.jpg",
			"srgb": true, "gain": 3.45, "scale": 0.42, "nstr": 1.15, "dstr": 0.55, "rmix": 0.65, "ao": 0.36}
	elif name == "Firanka":
		cfg = {"prefix": "proc_fabric", "scale": 2.2, "nstr": 0.95, "dstr": 0.65, "rmix": 0.55, "ao": 0.22}
	elif name in ["LilacCore", "ThujaCore"]:
		cfg = {"prefix": "proc_foliage", "scale": 1.35, "nstr": 1.25, "dstr": 0.72, "rmix": 0.65, "ao": 0.40}
	elif name in ["Folia mleczna", "Niebieska folia"]:
		cfg = {"alb": "plaster_grey_04_diff_2k.jpg", "nor": "plaster_grey_04_nor_gl_2k.jpg", "rough": "plaster_grey_04_rough_2k.jpg",
			"srgb": true, "gain": 1.80, "scale": 1.35, "nstr": 0.30, "dstr": 0.14, "rmix": 0.25, "ao": 0.05, "coat": 0.48, "coat_r": 0.16, "spec": 0.60}

	if cfg.is_empty():
		return
	var alb_file: String = cfg["alb"] if cfg.has("alb") else cfg["prefix"] + "_alb.png"
	var nor_file: String = cfg["nor"] if cfg.has("nor") else cfg["prefix"] + "_nor.png"
	var rgh_file: String = cfg["rough"] if cfg.has("rough") else cfg["prefix"] + "_rough.png"
	var alb := _tex(alb_file)
	var nor := _tex(nor_file)
	var rgh := _tex(rgh_file)
	if alb == null or nor == null or rgh == null:
		return
	m.set_shader_parameter("has_tex", true)
	m.set_shader_parameter("detail_alb", alb)
	m.set_shader_parameter("detail_nor", nor)
	m.set_shader_parameter("detail_rough", rgh)
	m.set_shader_parameter("detail_is_srgb", cfg.get("srgb", false))
	m.set_shader_parameter("detail_gain", cfg.get("gain", 1.95))
	m.set_shader_parameter("tex_scale", cfg["scale"])
	m.set_shader_parameter("normal_strength", cfg["nstr"])
	m.set_shader_parameter("detail_strength", cfg["dstr"])
	m.set_shader_parameter("rough_mix", cfg["rmix"])
	m.set_shader_parameter("ao_strength", cfg["ao"])
	if cfg.has("coat"):
		m.set_shader_parameter("clearcoat_val", cfg["coat"])
		m.set_shader_parameter("clearcoat_rough", cfg["coat_r"])
	if cfg.has("spec"):
		m.set_shader_parameter("specular_val", cfg["spec"])


func _configure_simple(m: ShaderMaterial, name: String, d: Dictionary) -> void:
	if name in ["CarRed", "Karmin", "Srebrny lakier"] or name.begins_with("Lakier "):
		m.set_shader_parameter("roughness", minf(d["roughness"], 0.22))
		m.set_shader_parameter("specular", 0.65)
		m.set_shader_parameter("wear_amount", 0.04)
		m.set_shader_parameter("clearcoat_val", 0.92)
		m.set_shader_parameter("clearcoat_rough", 0.05)
		m.set_shader_parameter("relief", 0.04)
		m.set_shader_parameter("road_dirt", 0.5)
	elif name in ["Head lamp", "Tail lamp", "Reversing lamp", "Reflector", "Glass", "Odbicie nieba", "Szyba połaci", "Szkło dachowe", "Ogniwa"]:
		m.set_shader_parameter("specular", 0.85)
		m.set_shader_parameter("wear_amount", 0.0)
		m.set_shader_parameter("clearcoat_val", 0.95)
		m.set_shader_parameter("clearcoat_rough", 0.03)
		m.set_shader_parameter("relief", 0.0)
	elif name.begins_with("Kwiaty") or name == "Róż kwiatów" or name == "Shadow":
		m.set_shader_parameter("wear_amount", 0.0)
		m.set_shader_parameter("relief", 0.0)
	elif name in ["PVCWhite", "PaintWhite", "Pomarańczowy plastik", "Skrzynka żółta",
			"Szyld pomarańczowy", "FlagRed", "Granat", "Rura gazowa", "Postal blue"]:
		m.set_shader_parameter("wear_amount", 0.08)
		m.set_shader_parameter("clearcoat_val", 0.24)
		m.set_shader_parameter("clearcoat_rough", 0.18)
		m.set_shader_parameter("relief", 0.12)
	elif name in ["GalvMetal", "BlackMetal", "Malowane przęsła", "Mosiężna plakietka", "RailPaint", "Wire"]:
		m.set_shader_parameter("wear_amount", 0.20)
		m.set_shader_parameter("clearcoat_val", 0.08)
		m.set_shader_parameter("clearcoat_rough", 0.24)
		m.set_shader_parameter("relief", 0.18)
	else:
		m.set_shader_parameter("wear_amount", 0.26)
		m.set_shader_parameter("relief", clampf(d["roughness"] * 0.45, 0.05, 0.36))
	if CAR_DIRT.has(name):
		m.set_shader_parameter("road_dirt", CAR_DIRT[name])


func build(defs: Dictionary) -> void:
	for name in defs:
		var d: Dictionary = defs[name]
		var m: ShaderMaterial
		match d["kind"]:
			"pbr":
				var diff: String = d["diff"]
				m = _shader(SH_PBR, {
					"albedo_tex": load("res://textures/" + diff),
					"normal_tex": load("res://textures/" + d["normal"]),
					"rough_tex": load("res://textures/" + d["rough"]),
					"uv_scale": d["uv_scale"], "tint": _v3(d["tint"]), "tint_low": _v3(d["tint_low"]),
					"normal_strength": d["normal_strength"], "rough_mul": d["rough_mul"],
					"aggregate": diff.begins_with("asphalt_"),
					"paving": diff.begins_with("asphalt_") or "pavers" in diff or "concrete_floor" in diff,
					"absorbent": name == "GroundGrass",
					"anti_tile": diff.begins_with("plaster_") or diff.begins_with("rough_concrete") or diff.begins_with("concrete_floor")})
			"noisy":
				var transition: Array = d.get("transition", [0.25, 0.75])
				m = _shader(SH_NOISY, {"c1": _v3(d["c1"]), "c2": _v3(d["c2"]), "scale": d["scale"],
					"transition": Vector2(transition[0], transition[-1]),
					"roughness": d["roughness"], "metallic": d["metallic"],
					"relief": clampf(d["roughness"] * 0.95, 0.16, 0.85)})
				_apply_noisy_detail(m, name, d)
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
				if name.begins_with("FoliageCards"):
					m = _shader(SH_LEAF, {"atlas_col": load("res://textures/foliage_atlas_col.png"),
						"atlas_dat": load("res://textures/foliage_atlas_dat.png"), "roughness": d["roughness"]})
				elif d["kind"] == "foliage":
					m = _shader(SH_GRASS, {})
				else:
					m = _shader(SH_VERTEX, {"leaves": false, "roughness": d["roughness"]})
			_ when name == "Szyba auta":
				m = _shader(SH_CAR_GLASS, {})
			_ when name == "Klosz lampy":
				m = _shader(SH_CAR_GLASS, {"tint": Vector3(0.55, 0.58, 0.60), "body": 0.10})
			_:
				m = _shader(SH_PAINT, {"color": _v3(d["color"]), "roughness": d["roughness"],
					"metallic": d["metallic"], "specular": d["specular"]})
				_configure_simple(m, name, d)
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


const CORE_MATERIALS := ["LilacCore", "ThujaCore"]


func _has_material(mi: MeshInstance3D, name: String) -> bool:
	for s in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(s)
		if m and m.resource_name == name:
			return true
	return false


## realism.py stores every big plant twice: "<name>" with all its leaves and "<name>~far" with a quarter
## of the cards, each larger. The switch lies farther away for bigger plants.
const FAR_COPY := "~far"
const FAR_NEAREST := 22.0
const FAR_FARTHEST := 45.0
const FAR_GRASS := 27.0             # m to the middle of a 24 m tile of lawn


func _switch_plants(street: Node3D) -> void:
	for copy: MeshInstance3D in street.find_children("*" + FAR_COPY + "*", "MeshInstance3D", true, false):
		var full := copy.get_parent().get_node_or_null(String(copy.name).replace(FAR_COPY, "")) as MeshInstance3D
		if full == null:
			copy.visible = false                    # a few leaves on a side of the shop where the full plant has none
			continue
		var grass := GRASS_NAMES.any(func(n): return full.name.begins_with(n))
		var at := FAR_GRASS if grass else clampf(full.get_aabb().get_longest_axis_size() * 4.0, FAR_NEAREST, FAR_FARTHEST)
		full.visibility_range_end = at
		full.visibility_range_end_margin = 1.0
		copy.visibility_range_begin = at - 0.5      # the two boxes have slightly different centres
		copy.visibility_range_begin_margin = 1.0
		if grass:
			continue
		# Up close too the sparse copy casts the shadow: a quarter of the cards in each of the four cascades.
		var shade := copy.duplicate() as MeshInstance3D
		shade.name = String(copy.name) + "_shadow"
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shade.visibility_range_begin = 0.0
		shade.visibility_range_begin_margin = 0.0
		shade.visibility_range_end = at
		shade.visibility_range_end_margin = 1.0
		copy.get_parent().add_child(shade)
		full.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


const GRASS_NAMES := ["Grass", "Edge tufts", "Clipped garden", "Track margin", "Field margin",
	"Zachodni ogródek", "Zachodnie trawniki", "Łąka", "Pod siatką", "Kępy", "Obrzeża trawnika", "Trawa"]


## Use identical textures and shadow flags for the editor and the game.
func create_street() -> Node3D:
	build(JSON.parse_string(FileAccess.get_file_as_string("res://scene/materials.json")))
	var street: Node3D = load("res://scene/street.glb").instantiate()
	var touched := apply(street)
	var room := _shader(SH_WINDOW, {})
	room.resource_name = "WindowRoom"
	by_name["WindowRoom"] = room                    # set_dampness() reaches it through this list
	for mi in touched:
		WindowPanes.furnish(mi, street, room)
	for mi in touched:
		var ks: Array = surface_kinds(mi)
		if "foliage" in ks or CORE_MATERIALS.any(func(n): return _has_material(mi, n)):
			# Crowns take bounced light but do not enter its voxels: a crown full of leaves counts as a
			# solid block there and everything under the trees turns black.
			mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		if "foliage" in ks:
			# grass blades: no shadows (cheap); bushes and trees keep them
			# realism.py cuts large lawns into "<name> | <n>" tiles
			if GRASS_NAMES.any(func(n): return mi.name.begins_with(n)):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if mi.get_aabb().size.length() < 45.0:
					mi.visibility_range_end = 95.0     # blades are thinner than a pixel there
			continue
		if "wire_mesh" in ks:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not Engine.is_editor_hint() and mi.name not in ["Loose aggregate and gravel heap", "Rutted verge", "Loose stones east", "Loose stones field", "DriveStones", "Odpryski emalii", "Road seam", "RoadPatches", "Curb joints"] and not String(mi.name).ends_with("bitumen"):
			if _has_material(mi, "Szyba auta"):
				_finish_car(mi)
			elif mi.name == "Gate" or is_dense_panel(mi):   # the shut gate: 8700 triangles of ribs and hinges
				add_box_collision(mi)
			else:
				mi.create_trimesh_collision()
	_switch_plants(street)
	return street


## A car: two convex blocks to bump into (the mesh itself has 50 000 triangles, far too many for the
## player's move_and_slide) and the darkness under the floor, which in the shade of the trees neither the
## sun's shadow nor the ambient occlusion shows. Without it the cars seem to float.
func _finish_car(mi: MeshInstance3D) -> void:
	var body := StaticBody3D.new()
	body.name = mi.name + "_col"
	mi.add_child(body)
	for hull in _car_hulls(mi.mesh):
		var shape := CollisionShape3D.new()
		var convex := ConvexPolygonShape3D.new()
		convex.points = hull                                # before use: an empty one is an error
		shape.shape = convex
		body.add_child(shape)
	if _car_shadow == null:
		_car_shadow = _make_car_shadow()
	var box := mi.get_aabb()
	var shade := Decal.new()
	shade.texture_albedo = _car_shadow
	shade.size = Vector3(box.size.x + 0.5, 0.36, box.size.z + 0.35)
	shade.position = Vector3(box.get_center().x, 0.0, box.get_center().z)
	shade.upper_fade = 0.6
	shade.lower_fade = 0.6
	shade.normal_fade = 0.5
	shade.distance_fade_enabled = true
	shade.distance_fade_begin = 60.0
	shade.distance_fade_length = 20.0
	mi.add_child(shade)


var _car_shadow: ImageTexture
var _car_hull_cache := {}


## Body and cabin as the outermost points in 80 directions; cars of one model share them.
func _car_hulls(mesh: Mesh) -> Array:
	var key := mesh.get_aabb().size.snappedf(0.02)
	if not _car_hull_cache.has(key):
		var points := mesh.get_faces()
		var hulls := []
		for part in [[-1.0, 1.02], [0.95, mesh.get_aabb().end.y - 0.36 if key.y < 2.0 else 2.1]]:   # not the aerial
			var some := PackedVector3Array()
			for k in range(0, points.size(), 71):
				var p := points[k]
				if p.y >= part[0] and p.y <= part[1] and absf(p.z) < 0.95:
					some.append(p)
			var hull := PackedVector3Array()
			for up in [-0.9, -0.35, 0.0, 0.35, 0.9]:
				for i in 16:
					var dir := Vector3(cos(i * TAU / 16.0), up, sin(i * TAU / 16.0))
					var best := some[0]
					for p in some:
						if p.dot(dir) > best.dot(dir):
							best = p
					best = best.snappedf(0.01)
					if not hull.has(best):              # the hull builder refuses repeated points
						hull.append(best)
			hulls.append(hull)
		_car_hull_cache[key] = hulls
	return _car_hull_cache[key]


func _make_car_shadow() -> ImageTexture:
	var img := Image.create(128, 64, true, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 128:
			var edge := Vector2(minf(x, 127 - x) / 128.0 * 5.0, minf(y, 63 - y) / 64.0 * 2.2)   # metres
			var a := smoothstep(0.0, 0.55, edge.x) * smoothstep(0.0, 0.50, edge.y)
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.88 * a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## A thin flat thing made of many small triangles: wrought-iron fence panels and gates, banners,
## sign boards. As a trimesh collider such a panel costs the player's move_and_slide tens to
## hundreds of ms per physics step while the player leans on it (the twin-duplex gate in front of
## Młody: 39 536 triangles, up to 274 ms per step), so it gets one box of its own size instead.
const PANEL_THICKNESS := 0.12          # m, thinnest side of the mesh's box
const PANEL_TRIANGLES := 2000


func is_dense_panel(mi: MeshInstance3D) -> bool:
	return mi.get_aabb().size.y >= 0.3 and panel_box(mi).size != Vector3.ZERO


## Box round a standing panel, in a frame turned about Y by "yaw"; an empty box when the mesh is not one.
## Fences built square to the road and turned with their house are thin only in that turned frame.
func panel_box(mi: MeshInstance3D) -> Dictionary:
	var none := {"size": Vector3.ZERO, "center": Vector3.ZERO, "yaw": 0.0}
	var aabb := mi.get_aabb()
	var thin := minf(aabb.size.x, aabb.size.z)
	if thin >= PANEL_THICKNESS and thin > 0.25 * maxf(aabb.size.x, aabb.size.z):
		return none
	var tris := 0
	for s in mi.mesh.get_surface_count():
		var n: int = mi.mesh.surface_get_array_index_len(s)
		tris += (n if n > 0 else mi.mesh.surface_get_array_len(s)) / 3
	if tris <= PANEL_TRIANGLES:
		return none
	if thin < PANEL_THICKNESS:
		return {"size": aabb.size, "center": aabb.get_center(), "yaw": 0.0}
	var points := PackedVector2Array()
	for s in mi.mesh.get_surface_count():
		var v: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for i in range(0, v.size(), maxi(1, v.size() / 3000)):
			points.append(Vector2(v[i].x, v[i].z))
	var mean := Vector2.ZERO
	for p in points:
		mean += p / points.size()
	var xx := 0.0
	var zz := 0.0
	var xz := 0.0
	for p in points:
		var d := p - mean
		xx += d.x * d.x
		zz += d.y * d.y
		xz += d.x * d.y
	var along := Vector2.from_angle(0.5 * atan2(2.0 * xz, xx - zz))
	var low := Vector2(INF, INF)
	var high := -low
	for p in points:
		var q := Vector2((p - mean).dot(along), (p - mean).dot(along.orthogonal()))
		low = low.min(q)
		high = high.max(q)
	if high.y - low.y >= PANEL_THICKNESS:
		return none
	var middle := mean + along * (low.x + high.x) / 2.0 + along.orthogonal() * (low.y + high.y) / 2.0
	return {"size": Vector3(high.x - low.x, aabb.size.y, high.y - low.y),
		"center": Vector3(middle.x, aabb.get_center().y, middle.y), "yaw": -along.angle()}


## Same node layout as create_trimesh_collision(): a StaticBody3D "<name>_col" under the mesh.
func add_box_collision(mi: MeshInstance3D) -> void:
	var panel := panel_box(mi)
	if panel.size == Vector3.ZERO:                      # named in create_street(), thicker than a panel
		panel = {"size": mi.get_aabb().size, "center": mi.get_aabb().get_center(), "yaw": 0.0}
	var box := BoxShape3D.new()
	box.size = panel.size.max(Vector3.ONE * 0.05)       # banners are 4 mm thin: keep the box solid
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position = panel.center
	shape.rotation.y = panel.yaw
	var body := StaticBody3D.new()
	body.name = String(mi.name) + "_col"
	body.add_child(shape)
	mi.add_child(body)


## Rebuilds `mi` without the triangles `drop` returns true for (name of the surface's material and the
## triangle's three world corners), keeps its materials and rebuilds its trimesh collision.
static func cut_mesh(mi: MeshInstance3D, drop: Callable, collision := true) -> void:
	var old: ArrayMesh = mi.mesh
	var xf := mi.global_transform
	var mesh := ArrayMesh.new()
	var active := []
	for s in old.get_surface_count():
		var src := old.surface_get_material(s)
		var n := src.resource_name if src else ""
		var arrays := old.surface_get_arrays(s)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			for i in v.size():
				idx.append(i)
		var keep := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			if not drop.call(n, xf * v[idx[t]], xf * v[idx[t + 1]], xf * v[idx[t + 2]]):
				keep.append(idx[t])
				keep.append(idx[t + 1])
				keep.append(idx[t + 2])
		if keep.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = keep
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, src)
		active.append(mi.get_active_material(s))
	mi.mesh = mesh
	for i in active.size():
		mi.set_surface_override_material(i, active[i])
	for child in mi.get_children():
		if child is StaticBody3D:
			mi.remove_child(child)
			child.free()
	if collision:
		mi.create_trimesh_collision()
