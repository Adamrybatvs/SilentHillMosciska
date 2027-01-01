## Expansive walkable woodland with tall trees, a road extension and local mist.
extends Node3D

const FogBoundary = preload("res://dlc_mosciska/fog_boundary.gd")
const Ritual = preload("res://dlc_mosciska/ritual_scene.gd")
const LifeTerrain = preload("res://dlc_mosciska/life_terrain.gd")
const SPECIES := 4
const FOREST_MIN := Vector2(250.0, -335.0)
const FOREST_MAX := Vector2(525.0, -43.0)
const CLEARING := Vector2(1110.0, -108.0)
const CLEARING_RADIUS := 28.0
const FLOOR_Y := 0.000
const ROAD_Y := 0.008
const LODGE_POS := Vector2(465.0, 10.5)
const LODGE_CLEAR_MIN := Vector2(446.0, -6.5)
const LODGE_CLEAR_MAX := Vector2(484.0, 24.0)
const MAP_BOUND_MAX_X := 1980.0
const MAP_BOUND_MIN_Z := -430.0
const MAP_BOUND_MAX_Z := 170.0
var trail: PackedVector2Array
var paved_routes: Array[PackedVector2Array] = []
var main_road_points: PackedVector2Array = PackedVector2Array()
var street_source: Node3D




func _init() -> void:
	main_road_points = PackedVector2Array([
		Vector2(250.0, 8.58), Vector2(260.0, 7.06), Vector2(270.0, 5.20), Vector2(280.0, 3.02),
		Vector2(290.0, 0.69), Vector2(300.0, -1.75), Vector2(310.0, -4.09), Vector2(320.0, -6.42), Vector2(330.0, -8.75)
	])
	# Tangent-continuous exit from street.glb Road endpoint (330.0, -8.75) with exact slope dz/dx = -0.2350.
	main_road_points.append_array(_bezier_points(Vector2(330.0, -8.75), Vector2(360.0, -15.80), Vector2(390.0, -8.5), Vector2(420.0, -9.0), 12))
	main_road_points.append_array(PackedVector2Array([
		Vector2(490.0, -11.0), Vector2(560.0, -13.0), Vector2(605.0, -15.0)
	]))
	# Sharp bend deep in the forest (plunges north into dense misty woods, then curves back east).
	main_road_points.append_array(_bezier_points(Vector2(605.0, -15.0), Vector2(675.0, -15.0), Vector2(668.0, -118.0), Vector2(760.0, -124.0), 16))
	main_road_points.append_array(PackedVector2Array([
		Vector2(820.0, -126.0), Vector2(870.0, -120.0)
	]))
	main_road_points.append_array(_bezier_points(Vector2(870.0, -120.0), Vector2(950.0, -108.0), Vector2(945.0, -20.0), Vector2(1060.0, -24.0), 16))
	main_road_points.append_array(PackedVector2Array([
		Vector2(1200.0, -29.0), Vector2(1400.0, -35.0), Vector2(1600.0, -40.0), Vector2(1800.0, -44.0), Vector2(1910.0, -46.0)
	]))
	# Straight grey gravel dirt road heading dead-straight north from the flat asphalt edge (x=347, y=+0.008).
	var road_z_347: float = _main_road_z(347.0)
	var north_edge_z: float = road_z_347 - 3.02
	trail = PackedVector2Array([
		Vector2(347.0, north_edge_z),
		Vector2(347.0, -100.0),
		Vector2(347.0, -250.0),
		Vector2(347.0, -420.0),
	])


func build(street: Node3D) -> void:
	street_source = street
	_move_school_and_clear_marked_trees(street)
	var grass_material := _find_material(street, "GroundGrass")
	var asphalt_material := _find_material(street, "Asphalt.001")
	_add_floor(grass_material)
	_add_hillocks(grass_material)
	_add_road(asphalt_material)
	_add_road_ditch(grass_material)
	_add_path(0)
	_add_life_track()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7492026
	var leaf_texture: Texture2D = _make_leaf_texture()
	var tree_models := _make_tree_models(leaf_texture)
	var placements: Array[Dictionary] = []
	var row := 0
	var z := FOREST_MIN.y
	while z <= FOREST_MAX.y:
		var x := FOREST_MIN.x + (4.2 if row % 2 == 1 else 0.0)
		while x <= FOREST_MAX.x:
			var point := Vector2(x + rng.randf_range(-1.8, 1.8), z + rng.randf_range(-1.6, 1.6))
			var in_deep_woods := point.y < -118.0
			var is_edge_row := point.x > 508.0 or point.y < -319.0
			if in_deep_woods and not is_edge_row and _trail_distance(point) > 6.7 and point.distance_to(CLEARING) > 18.0:
				var model_index := rng.randi_range(0, SPECIES - 1)
				placements.append({
					"point": point,
					"model": model_index,
					"scale": rng.randf_range(0.98, 1.44),
					"turn": rng.randf_range(-PI, PI),
					"life": false
				})
			x += 8.4
		z += 8.0
		row += 1
	for edge_z in range(-130, -320, -9):
		placements.append({"point": Vector2(514.0, float(edge_z)), "model": rng.randi_range(0, SPECIES - 1), "scale": rng.randf_range(1.02, 1.38), "turn": rng.randf_range(-PI, PI), "life": false})
	for edge_x in range(260, 516, 9):
		placements.append({"point": Vector2(float(edge_x), -326.0), "model": rng.randi_range(0, SPECIES - 1), "scale": rng.randf_range(1.02, 1.38), "turn": rng.randf_range(-PI, PI), "life": false})
	_add_roadside_forest(placements, rng)
	for i in range(placements.size() - 1, -1, -1):
		var point: Vector2 = placements[i].point
		if Ritual.reserved(point) or LifeTerrain.track_distance(point) < 4.8 or LifeTerrain.height_at(point) > 0.15:
			placements.remove_at(i)
	_add_trees(tree_models, placements)
	_add_trunk_collisions(placements)
	_add_tree_of_life()
	_add_foresters_lodge()
	_add_bend_markers()
	_add_bushes(rng, leaf_texture, placements)
	_add_grass_tufts(rng)
	_add_fog()
	_add_fog_boundary()
	_add_world_map(placements)
	call_deferred("_start_intro_cutscene")
	print("Las przy boisku: %d wysokich sosen, wierzbowe Drzewo Życia z laserem, mapa świata [M]" % placements.size())


func _move_school_and_clear_marked_trees(street: Node3D) -> void:
	for node in street.find_children("*", "MeshInstance3D", true, false):
		var node_name := String(node.name)
		if node_name.begins_with("Szkoła"):
			node.position.x -= 28.0
		elif node_name.begins_with("Kasztany przy boisku") or node_name.begins_with("Świerki za boiskiem"):
			node.visible = false


func _make_tree_models(foliage_texture: Texture2D) -> Array[Dictionary]:
	# Load the user's optimized Blender pine tree ("Pine Tree by TheMav.blend" -> res://dlc_mosciska/pine_tree.glb).
	# Load raw GLB buffer directly with GLTFDocument so Godot never uses a stale .godot/imported cache or throws UID warnings.
	var pine_trunk: Mesh = null
	var pine_leaves: Mesh = null
	var glb_path := "res://dlc_mosciska/pine_tree.glb"
	var pine_root: Node = null
	if FileAccess.file_exists(glb_path):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var bytes := FileAccess.get_file_as_bytes(glb_path)
		if doc.append_from_buffer(bytes, "", state) == OK:
			pine_root = doc.generate_scene(state)
	if pine_root == null:
		var scene_res := load(glb_path) as PackedScene
		if scene_res != null:
			pine_root = scene_res.instantiate()
	if pine_root != null:
		for node in pine_root.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			var nm := String(mi.name).to_lower()
			if mi.mesh == null:
				continue
			if nm.contains("leaves") or nm.contains("leaf") or nm.contains("needle"):
				pine_leaves = mi.mesh.duplicate() as Mesh
			elif nm.contains("tree") or nm.contains("trunk"):
				pine_trunk = mi.mesh.duplicate() as Mesh
		pine_root.free()

	if pine_trunk != null and pine_leaves != null:
		var tints := [
			Color(0.24, 0.36, 0.22),
			Color(0.19, 0.31, 0.21),
			Color(0.28, 0.38, 0.24),
			Color(0.16, 0.27, 0.20),
		]
		var models: Array[Dictionary] = []
		for kind in SPECIES:
			var t_mesh := pine_trunk.duplicate() as Mesh
			var l_mesh := pine_leaves.duplicate() as Mesh
			var n_mat := StandardMaterial3D.new()
			n_mat.albedo_color = tints[kind]
			n_mat.roughness = 0.88
			n_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			if l_mesh.get_surface_count() > 0:
				l_mesh.surface_set_material(0, n_mat)
			models.append({"trunk": t_mesh, "crown": l_mesh, "height": 17.0})
		print("Załadowano model sosny z Pine Tree by TheMav.blend (pine_tree.glb)")
		return models

	# Fallback procedural models if pine_tree.glb is missing.
	push_warning("Nie znaleziono res://dlc_mosciska/pine_tree.glb — używam drzew zastępczych")
	var bark := StandardMaterial3D.new()
	bark.albedo_texture = load("res://textures/proc_bark_alb.png")
	bark.normal_texture = load("res://textures/proc_bark_nor.png")
	bark.roughness_texture = load("res://textures/proc_bark_rough.png")
	bark.albedo_color = Color(0.48, 0.42, 0.34)
	bark.roughness = 0.93
	var fb_tints := [Color(0.32, 0.42, 0.30), Color(0.28, 0.39, 0.31), Color(0.36, 0.43, 0.32), Color(0.24, 0.35, 0.30)]
	var crowns: Array[StandardMaterial3D] = []
	var leaf_materials: Array[StandardMaterial3D] = []
	for tint in fb_tints:
		var crown := StandardMaterial3D.new()
		crown.albedo_texture = load("res://textures/proc_foliage_alb.png")
		crown.normal_texture = load("res://textures/proc_foliage_nor.png")
		crown.roughness_texture = load("res://textures/proc_foliage_rough.png")
		crown.albedo_color = tint
		crown.roughness = 0.96
		crown.normal_scale = 1.25
		crowns.append(crown)

		var leaf := StandardMaterial3D.new()
		leaf.albedo_texture = foliage_texture
		leaf.normal_texture = load("res://textures/proc_foliage_nor.png")
		leaf.albedo_color = tint.lerp(Color(0.66, 0.78, 0.48), 0.18)
		leaf.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		leaf.alpha_scissor_threshold = 0.33
		leaf.normal_scale = 1.35
		leaf.roughness = 0.88
		leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
		leaf_materials.append(leaf)

	var fb_models: Array[Dictionary] = []
	for kind in SPECIES:
		fb_models.append(_make_tree_model(kind, bark, crowns[kind], leaf_materials[kind]))
	return fb_models


func _make_leaf_texture() -> Texture2D:
	var width := 128
	var height := 256
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	for y in height:
		var v := (float(y) + 0.5) / float(height)
		var width_at := sin(PI * v) * 0.46
		for x in width:
			var u := (float(x) + 0.5) / float(width)
			var side := absf(u - 0.5)
			var edge := width_at - side
			if edge <= 0.0:
				image.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
				continue
			var variation := 0.5 + 0.5 * sin(u * 43.0 + v * 31.0) * cos(v * 57.0 - u * 19.0)
			var color := Color(0.08 + variation * 0.13, 0.24 + variation * 0.24, 0.055 + variation * 0.075)
			var vein := side < 0.012
			for branch in range(1, 6):
				var branch_v := float(branch) / 6.0
				var along := absf(v - branch_v)
				if along < 0.19 and absf(side - along * 0.46) < 0.010:
					vein = true
			if vein:
				color = Color(0.56, 0.70, 0.37)
			elif edge < 0.035:
				color = color.darkened(0.22)
			color.a = clampf(edge * 85.0, 0.0, 1.0)
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)


func _make_tree_model(kind: int, bark: StandardMaterial3D, crown_material: StandardMaterial3D, leaf_material: StandardMaterial3D) -> Dictionary:
	var heights := [21.0, 24.0, 27.0, 23.0]
	var height: float = heights[kind]
	var trunk_tool := SurfaceTool.new()
	trunk_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stem := CylinderMesh.new()
	stem.top_radius = 0.19
	stem.bottom_radius = 0.43
	stem.height = height * 0.78
	stem.radial_segments = 9
	trunk_tool.append_from(stem, 0, Transform3D(Basis.IDENTITY, Vector3(0, height * 0.39, 0)))
	var branch_count := 6 + kind
	for branch_index in branch_count:
		var angle := TAU * float(branch_index) / float(branch_count) + float(kind) * 0.31
		var start := Vector3(0, height * (0.54 + 0.025 * float(branch_index % 3)), 0)
		var reach := 2.4 + float((branch_index * 3 + kind) % 4) * 0.42
		var end := Vector3(cos(angle) * reach, height * (0.72 + 0.035 * float(branch_index % 3)), sin(angle) * reach)
		var direction := end - start
		var branch := CylinderMesh.new()
		branch.top_radius = 0.045
		branch.bottom_radius = 0.16
		branch.height = direction.length()
		branch.radial_segments = 6
		var orientation := Basis(Quaternion(Vector3.UP, direction.normalized()))
		trunk_tool.append_from(branch, 0, Transform3D(orientation, (start + end) * 0.5))
	var trunk_mesh := trunk_tool.commit() as ArrayMesh
	trunk_mesh.surface_set_material(0, bark)

	var crown_tool := SurfaceTool.new()
	crown_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf_tool := SurfaceTool.new()
	leaf_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf_shape := _make_leaf_mesh()
	if kind == 2:
		var fir_crown := CylinderMesh.new()
		fir_crown.top_radius = 0.06
		fir_crown.bottom_radius = 3.2
		fir_crown.height = height * 0.75
		fir_crown.radial_segments = 10
		crown_tool.append_from(fir_crown, 0, Transform3D(Basis.IDENTITY, Vector3(0, height * 0.62, 0)))
	var lobe_count := 7 + kind
	for lobe in lobe_count:
		var angle := TAU * float(lobe) / float(lobe_count) + float(kind) * 0.27
		var reach := 1.0 + float((lobe * 5 + kind) % 4) * 0.48
		var crown_y := height * (0.72 + 0.035 * float((lobe + kind) % 4))
		if lobe == lobe_count - 1:
			reach = 0.0
			crown_y = height * 0.98
		var radius := 2.05 + float((lobe * 7 + kind) % 4) * 0.34
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		sphere.radial_segments = 9
		sphere.rings = 6
		var shape := Basis.from_scale(Vector3(radius, radius * 1.22, radius * 0.88))
		var center := Vector3(cos(angle) * reach, crown_y, sin(angle) * reach)
		crown_tool.append_from(sphere, 0, Transform3D(shape, center))
		for leaf_index in 16:
			var phi := TAU * float(leaf_index) / 16.0 + angle * 0.61 + float(kind) * 0.17
			var up := clampf(-0.66 + float((leaf_index * 7 + lobe * 3 + kind) % 13) * 0.11, -0.66, 0.66)
			var radial := sqrt(maxf(0.0, 1.0 - up * up))
			var normal := Vector3(cos(phi) * radial, up, sin(phi) * radial).normalized()
			var tangent := Vector3.UP - normal * normal.y
			if tangent.length_squared() < 0.12:
				tangent = Vector3.FORWARD - normal * normal.z
			tangent = tangent.normalized()
			var right := tangent.cross(normal).normalized()
			var leaf_basis := Basis(right, tangent, normal)
			var twist := float((leaf_index * 31 + lobe * 17 + kind * 11) % 13) * 0.22
			leaf_basis = Basis(normal, twist) * leaf_basis
			var leaf_scale := 0.95 + float((leaf_index * 5 + lobe * 3 + kind) % 7) * 0.075
			var leaf_transform := Transform3D(leaf_basis * Basis.from_scale(Vector3.ONE * leaf_scale), center + normal * (1.08 / sqrt(normal.x * normal.x / (radius * radius) + normal.y * normal.y / (radius * radius * 1.22 * 1.22) + normal.z * normal.z / (radius * radius * 0.88 * 0.88))))
			leaf_tool.append_from(leaf_shape, 0, leaf_transform)

	var crown_mesh := crown_tool.commit() as ArrayMesh
	crown_mesh.surface_set_material(0, crown_material)
	var leaf_surface := leaf_tool.commit() as ArrayMesh
	crown_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, leaf_surface.surface_get_arrays(0))
	crown_mesh.surface_set_material(1, leaf_material)
	return {"trunk": trunk_mesh, "crown": crown_mesh, "height": height}


func _make_leaf_mesh() -> ArrayMesh:
	var leaf_tool := SurfaceTool.new()
	leaf_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := Vector3(0.0, 0.0, 0.0)
	var left := Vector3(-0.23, 0.50, 0.0)
	var tip := Vector3(0.0, 1.0, 0.0)
	var right := Vector3(0.23, 0.50, 0.0)
	var ridge_top := Vector3(0.0, 0.51, 0.16)
	var ridge_bottom := Vector3(0.0, 0.51, -0.10)
	var triangles := [
		[base, Vector2(0.5, 0.0), left, Vector2(0.0, 0.5), ridge_top, Vector2(0.5, 0.51)],
		[left, Vector2(0.0, 0.5), tip, Vector2(0.5, 1.0), ridge_top, Vector2(0.5, 0.51)],
		[tip, Vector2(0.5, 1.0), right, Vector2(1.0, 0.5), ridge_top, Vector2(0.5, 0.51)],
		[right, Vector2(1.0, 0.5), base, Vector2(0.5, 0.0), ridge_top, Vector2(0.5, 0.51)],
		[left, Vector2(0.0, 0.5), base, Vector2(0.5, 0.0), ridge_bottom, Vector2(0.5, 0.51)],
		[tip, Vector2(0.5, 1.0), left, Vector2(0.0, 0.5), ridge_bottom, Vector2(0.5, 0.51)],
		[right, Vector2(1.0, 0.5), tip, Vector2(0.5, 1.0), ridge_bottom, Vector2(0.5, 0.51)],
		[base, Vector2(0.5, 0.0), right, Vector2(1.0, 0.5), ridge_bottom, Vector2(0.5, 0.51)]
	]
	for triangle in triangles:
		for index in range(0, triangle.size(), 2):
			leaf_tool.set_uv(triangle[index + 1])
			leaf_tool.add_vertex(triangle[index])
	leaf_tool.generate_normals()
	return leaf_tool.commit() as ArrayMesh

func _add_trees(models: Array[Dictionary], placements: Array[Dictionary]) -> void:
	# Split trees into 320m spatial chunks so Godot frustum-culls offscreen forest and distance-culls trees hidden in fog!
	var chunk_size := 320.0
	var chunks := {}
	for item in placements:
		if item.life:
			continue
		var pt: Vector2 = item.point
		var key := Vector3i(item.model, int(floor(pt.x / chunk_size)), int(floor(pt.y / chunk_size)))
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append(item)

	for key in chunks:
		var k: Vector3i = key
		var model_index: int = k.x
		var matching: Array = chunks[k]
		var model: Dictionary = models[model_index]
		for part_name in ["trunk", "crown"]:
			var multimesh := MultiMesh.new()
			multimesh.transform_format = MultiMesh.TRANSFORM_3D
			multimesh.mesh = model[part_name]
			multimesh.instance_count = matching.size()
			for i in matching.size():
				var item: Dictionary = matching[i]
				var basis := Basis(Vector3.UP, item.turn) * Basis.from_scale(Vector3.ONE * item.scale)
				var pt: Vector2 = item.point
				var h: float = _hill_height(pt)
				multimesh.set_instance_transform(i, Transform3D(basis, Vector3(pt.x, (FLOOR_Y + h - 0.25) if h > 0.05 else FLOOR_Y, pt.y)))
			var instance := MultiMeshInstance3D.new()
			instance.name = "Las_%d_%s_%d_%d" % [model_index, part_name, k.y, k.z]
			instance.multimesh = multimesh
			# Distance-cull chunks completely buried in the heavy forest fog & skip crown shadows on far outer rows.
			instance.visibility_range_end = 360.0
			instance.visibility_range_end_margin = 35.0
			var is_outer := k.y >= 4 or k.z <= -2 or k.z >= 1
			if part_name == "crown" and is_outer:
				instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			add_child(instance)


func _find_material(root: Node, wanted: String) -> Material:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		for surface in mesh_instance.mesh.get_surface_count():
			var material := mesh_instance.get_active_material(surface)
			if material and material.resource_name == wanted:
				return material
	return null


func _add_floor(source_material: Material) -> void:
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_texture = load("res://textures/sparse_grass_diff_2k.jpg")
	floor_material.normal_texture = load("res://textures/sparse_grass_nor_gl_2k.jpg")
	floor_material.roughness_texture = load("res://textures/sparse_grass_rough_2k.jpg")
	floor_material.albedo_color = Color(0.88, 0.92, 0.78)
	floor_material.roughness = 0.94
	var actual_grass := source_material.duplicate() if source_material else floor_material
	# Split grass floor cleanly around the x=330..344 asphalt ramp (y=-0.040 -> +0.008)
	# so the grass matches street.glb Lawn (y=0.000) with ZERO shadow line and NEVER covers the ramp!
	var slabs: Array = [
		{"name": "Leśne podłoże | północ", "center": Vector2(1165.0, -232.5), "size": Vector2(1670.0, 435.0), "y": FLOOR_Y},
		{"name": "Leśne podłoże | południe", "center": Vector2(1165.0, 97.25), "size": Vector2(1670.0, 205.5), "y": FLOOR_Y},
		{"name": "Leśne podłoże | wschód", "center": Vector2(1172.0, -10.25), "size": Vector2(1656.0, 9.5), "y": FLOOR_Y},
		{"name": "Leśne podłoże | podbudowa rampy", "center": Vector2(337.0, -10.25), "size": Vector2(14.5, 10.0), "y": -0.044},
	]
	for region in slabs:
		var entry: Dictionary = region
		var center: Vector2 = entry["center"]
		var size: Vector2 = entry["size"]
		var ry: float = float(entry["y"])
		var floor_mesh := _make_ground_mesh(size)
		var ground := MeshInstance3D.new()
		ground.name = String(entry["name"])
		ground.mesh = floor_mesh
		ground.position = Vector3(center.x, ry, center.y)
		ground.material_override = actual_grass
		ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ground)
		var body := StaticBody3D.new()
		body.name = String(entry["name"]) + " | kolizja"
		body.set_meta("footstep_kind", "grass")
		var collision := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(size.x, 0.5, size.y)
		collision.shape = box
		collision.position = Vector3(center.x, ry - 0.25, center.y)
		body.add_child(collision)
		add_child(body)


func _add_roadside_forest(placements: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	# Forest on both sides of the main road extension (lighter density for open feel & good FPS).
	# Left side (-Z) starts past the gravel trail (x >= 335); right side (+Z) starts past the orchard (x >= 310).
	var bands := [
		{"min_d": 7.8, "max_d": 28.0, "step_x": 9.2, "step_d": 8.4, "jitter": 1.9},
		{"min_d": 28.0, "max_d": 74.0, "step_x": 11.8, "step_d": 11.0, "jitter": 2.5},
		{"min_d": 74.0, "max_d": 128.0, "step_x": 15.5, "step_d": 14.5, "jitter": 3.2},
	]
	for band in bands:
		var band_min_d: float = band["min_d"]
		var band_max_d: float = band["max_d"]
		var step_x_base: float = band["step_x"]
		var step_d: float = band["step_d"]
		var jitter: float = band["jitter"]
		for side in [-1.0, 1.0]:
			var side_f: float = side
			var start_x: float = 335.0 if side_f < 0.0 else 310.0
			var row_idx := 0
			var d: float = band_min_d
			while d < band_max_d:
				var x: float = start_x + (step_x_base * 0.5 if row_idx % 2 == 1 else 0.0)
				while x <= 1940.0:
					var step_x: float = step_x_base if x < 1000.0 else step_x_base * 1.4
					var px: float = x + rng.randf_range(-jitter, jitter)
					var road_z: float = _main_road_z(px)
					var pz: float = road_z + side_f * (d + rng.randf_range(-jitter * 0.7, jitter * 0.7))
					var point := Vector2(px, pz)
					# Respect the road, trail, Tree of Life clearing, and existing deep woods.
					var in_existing_deep_woods: bool = px <= 525.0 and pz < -118.0
					if (
						not in_existing_deep_woods
						and not _in_lodge_clearing(point, 2.0)
						and point.distance_to(Vector2(688.8, -65.2)) > 7.5
						and _main_road_distance(point) >= 8.0
						and _trail_distance(point) > 6.7
						and point.distance_to(CLEARING) > CLEARING_RADIUS
					):
						placements.append({
							"point": point,
							"model": rng.randi_range(0, SPECIES - 1),
							"scale": rng.randf_range(0.88, 1.34),
							"turn": rng.randf_range(-PI, PI),
							"life": false
						})
					x += step_x
				d += step_d
				row_idx += 1

	# Fill the outer empty meadow out to the ground slab boundaries (Z: -450 .. +200).
	for side in [-1.0, 1.0]:
		var side_f: float = side
		var start_x: float = 335.0 if side_f < 0.0 else 310.0
		var z_step: float = 17.0 if side_f > 0.0 else 20.0
		var x_step: float = 17.0 if side_f > 0.0 else 20.0
		var outer_row := 0
		var z_val: float = (-160.0 if side_f < 0.0 else 105.0)
		while (z_val >= -438.0 if side_f < 0.0 else z_val <= 194.0):
			var x_val: float = start_x + (x_step * 0.5 if outer_row % 2 == 1 else 0.0)
			while x_val <= 1965.0:
				var px: float = x_val + rng.randf_range(-5.5, 5.5)
				var pz: float = z_val + rng.randf_range(-5.5, 5.5)
				var road_z: float = _main_road_z(px)
				var dist_from_road: float = absf(pz - road_z)
				var point := Vector2(px, pz)
				var in_existing_deep_woods: bool = px <= 525.0 and pz < -118.0 and pz > -340.0
				var clear_z_bounds: bool = pz >= -442.0 and pz <= 195.0
				if (
					clear_z_bounds
					and dist_from_road >= 118.0
					and not in_existing_deep_woods
					and not _in_lodge_clearing(point, 2.0)
					and _trail_distance(point) > 6.7
					and point.distance_to(CLEARING) > CLEARING_RADIUS
				):
					placements.append({
						"point": point,
						"model": rng.randi_range(0, SPECIES - 1),
						"scale": rng.randf_range(0.92, 1.38),
						"turn": rng.randf_range(-PI, PI),
						"life": false
					})
				x_val += x_step
			z_val += (-z_step if side_f < 0.0 else z_step)
			outer_row += 1


func _in_lodge_clearing(point: Vector2, pad: float = 0.0) -> bool:
	return (
		point.x >= LODGE_CLEAR_MIN.x - pad
		and point.x <= LODGE_CLEAR_MAX.x + pad
		and point.y >= LODGE_CLEAR_MIN.y - pad
		and point.y <= LODGE_CLEAR_MAX.y + pad
	)


func _make_pbr_mat(albedo_path: String, normal_path: String, rough_path: String, tint: Color, roughness_val: float, uv_scale: Vector3) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(albedo_path)
	if normal_path != "":
		mat.normal_enabled = true
		mat.normal_texture = load(normal_path)
	if rough_path != "":
		mat.roughness_texture = load(rough_path)
	mat.albedo_color = tint
	mat.roughness = roughness_val
	mat.uv1_scale = uv_scale
	return mat


func _add_lodge_box(parent: Node3D, collider: StaticBody3D, label: String, size: Vector3, pos: Vector3, mat: Material, with_collision: bool = true) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = label
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.position = pos
	mesh_inst.material_override = mat
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mesh_inst)
	if with_collision and collider != null:
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		shape_node.shape = shape
		shape_node.position = pos
		collider.add_child(shape_node)
	return mesh_inst


func _make_gable_wall_mesh(width: float, height: float, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = width * 0.5
	var hd: float = depth * 0.5
	# Front & back gable triangles (+Z and -Z)
	var f0 := Vector3(-hw, 0.0, hd)
	var f1 := Vector3(hw, 0.0, hd)
	var f2 := Vector3(0.0, height, hd)
	var b0 := Vector3(hw, 0.0, -hd)
	var b1 := Vector3(-hw, 0.0, -hd)
	var b2 := Vector3(0.0, height, -hd)
	var uv_scale: float = 0.35
	for tri in [
		[f0, f2, f1, Vector2(-hw, 0.0), Vector2(0.0, height), Vector2(hw, 0.0)],
		[b0, b2, b1, Vector2(-hw, 0.0), Vector2(0.0, height), Vector2(hw, 0.0)],
		[f0, b1, b2, Vector2(0.0, 0.0), Vector2(depth, 0.0), Vector2(depth, height)],
		[f0, b2, f2, Vector2(0.0, 0.0), Vector2(depth, height), Vector2(0.0, height)],
		[f1, f2, b2, Vector2(0.0, 0.0), Vector2(0.0, height), Vector2(depth, height)],
		[f1, b2, b0, Vector2(0.0, 0.0), Vector2(depth, height), Vector2(depth, 0.0)],
	]:
		var pts: Array = tri
		st.set_uv((pts[3] as Vector2) * uv_scale)
		st.add_vertex(pts[0] as Vector3)
		st.set_uv((pts[4] as Vector2) * uv_scale)
		st.add_vertex(pts[1] as Vector3)
		st.set_uv((pts[5] as Vector2) * uv_scale)
		st.add_vertex(pts[2] as Vector3)
	st.generate_normals()
	return st.commit() as ArrayMesh


func _add_foresters_lodge() -> void:
	var lodge := Node3D.new()
	lodge.name = "Leśniczówka"
	lodge.position = Vector3(LODGE_POS.x, FLOOR_Y, LODGE_POS.y)
	add_child(lodge)

	var collider := StaticBody3D.new()
	collider.name = "Leśniczówka | kolizja"
	lodge.add_child(collider)

	# Materials using existing project PBR textures.
	var mat_wood := _make_pbr_mat(
		"res://textures/weathered_planks_diff_2k.jpg",
		"res://textures/weathered_planks_nor_gl_2k.jpg",
		"res://textures/weathered_planks_rough_2k.jpg",
		Color(0.56, 0.42, 0.30),
		0.88,
		Vector3(2.4, 1.4, 1.0)
	)
	var mat_trim := _make_pbr_mat(
		"res://textures/weathered_planks_diff_2k.jpg",
		"res://textures/weathered_planks_nor_gl_2k.jpg",
		"res://textures/weathered_planks_rough_2k.jpg",
		Color(0.28, 0.21, 0.15),
		0.90,
		Vector3(1.5, 1.5, 1.0)
	)
	var mat_stone := _make_pbr_mat(
		"res://textures/proc_stone_alb.png",
		"res://textures/proc_stone_nor.png",
		"res://textures/proc_stone_rough.png",
		Color(0.68, 0.66, 0.62),
		0.92,
		Vector3(3.0, 1.0, 1.0)
	)
	var mat_roof := _make_pbr_mat(
		"res://textures/proc_roof_tile_alb.png",
		"res://textures/proc_roof_tile_nor.png",
		"res://textures/proc_roof_tile_rough.png",
		Color(0.50, 0.26, 0.20),
		0.82,
		Vector3(3.5, 2.2, 1.0)
	)
	var mat_brick := _make_pbr_mat(
		"res://textures/medieval_red_brick_diff_2k.jpg",
		"res://textures/medieval_red_brick_nor_gl_2k.jpg",
		"res://textures/medieval_red_brick_rough_2k.jpg",
		Color(0.75, 0.62, 0.56),
		0.88,
		Vector3(1.6, 2.4, 1.0)
	)
	var mat_gravel := _make_pbr_mat(
		"res://textures/proc_gravel_alb.png",
		"res://textures/proc_gravel_nor.png",
		"res://textures/proc_gravel_rough.png",
		Color(0.54, 0.47, 0.39),
		0.96,
		Vector3(0.32, 0.32, 1.0)
	)
	var mat_bark := _make_pbr_mat(
		"res://textures/proc_bark_alb.png",
		"res://textures/proc_bark_nor.png",
		"res://textures/proc_bark_rough.png",
		Color(0.55, 0.44, 0.34),
		0.94,
		Vector3(1.0, 1.0, 1.0)
	)
	var mat_window := StandardMaterial3D.new()
	mat_window.albedo_color = Color(0.14, 0.17, 0.20)
	mat_window.roughness = 0.22
	mat_window.metallic = 0.35
	mat_window.emission_enabled = true
	mat_window.emission = Color(0.95, 0.68, 0.30)
	mat_window.emission_energy_multiplier = 0.55

	var mat_metal := StandardMaterial3D.new()
	mat_metal.albedo_color = Color(0.16, 0.17, 0.18)
	mat_metal.metallic = 0.78
	mat_metal.roughness = 0.45

	var mat_lamp := StandardMaterial3D.new()
	mat_lamp.albedo_color = Color(1.0, 0.88, 0.62)
	mat_lamp.emission_enabled = true
	mat_lamp.emission = Color(1.0, 0.76, 0.36)
	mat_lamp.emission_energy_multiplier = 2.4

	var mat_sign := StandardMaterial3D.new()
	mat_sign.albedo_color = Color(0.14, 0.26, 0.16)
	mat_sign.roughness = 0.72

	# 1. Gravel yard & driveway connecting straight north (-Z) to the main road edge.
	var yard := MeshInstance3D.new()
	yard.name = "Podjazd żwirowy"
	var yard_quad := PlaneMesh.new()
	yard_quad.size = Vector2(20.0, 17.5)
	yard.mesh = yard_quad
	yard.position = Vector3(0.0, 0.025, 0.5)
	yard.material_override = mat_gravel
	yard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lodge.add_child(yard)

	var drive := MeshInstance3D.new()
	drive.name = "Wjazd do leśniczówki"
	var drive_quad := PlaneMesh.new()
	drive_quad.size = Vector2(6.8, 13.0)
	drive.mesh = drive_quad
	drive.position = Vector3(0.0, 0.026, -12.0)
	drive.material_override = mat_gravel
	drive.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lodge.add_child(drive)

	# 2. Stone foundation plinth & main cabin walls (11.0 x 7.4 m).
	_add_lodge_box(lodge, collider, "Fundament", Vector3(11.6, 0.62, 8.0), Vector3(0.0, 0.31, 0.0), mat_stone)
	_add_lodge_box(lodge, collider, "Ściany chaty", Vector3(11.0, 3.15, 7.4), Vector3(0.0, 0.62 + 1.575, 0.0), mat_wood)

	# Corner vertical trim posts.
	for cx in [-5.48, 5.48]:
		for cz in [-3.68, 3.68]:
			_add_lodge_box(lodge, null, "Belka narożna", Vector3(0.24, 3.22, 0.24), Vector3(float(cx), 2.22, float(cz)), mat_trim, false)

	# 3. Gable end walls (ridge along X axis, width 11.0, Z depth 7.4).
	var gable_mesh := _make_gable_wall_mesh(7.4, 2.75, 11.0)
	var gable_node := MeshInstance3D.new()
	gable_node.name = "Szczyty dachu"
	gable_node.mesh = gable_mesh
	gable_node.position = Vector3(0.0, 3.77, 0.0)
	gable_node.rotation.y = PI * 0.5
	gable_node.material_override = mat_wood
	gable_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	lodge.add_child(gable_node)

	# 4. Double-pitched roof slabs + ridge cap.
	var roof_len_x: float = 12.6
	var half_span_z: float = 3.7
	var ridge_h: float = 2.75
	var slope_angle: float = atan2(ridge_h, half_span_z)
	var slope_len: float = sqrt(half_span_z * half_span_z + ridge_h * ridge_h) + 0.95
	for side_z in [-1.0, 1.0]:
		var sz: float = side_z
		var roof_slab := MeshInstance3D.new()
		roof_slab.name = "Połać dachu"
		var rbox := BoxMesh.new()
		rbox.size = Vector3(roof_len_x, 0.24, slope_len)
		roof_slab.mesh = rbox
		var mid_z: float = sz * (half_span_z * 0.5 + 0.24)
		var mid_y: float = 3.77 + ridge_h * 0.5 - 0.10
		roof_slab.position = Vector3(0.0, mid_y, mid_z)
		roof_slab.rotation.x = sz * slope_angle
		roof_slab.material_override = mat_roof
		roof_slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		lodge.add_child(roof_slab)
	_add_lodge_box(lodge, null, "Kalenica", Vector3(roof_len_x + 0.1, 0.22, 0.34), Vector3(0.0, 3.77 + ridge_h + 0.04, 0.0), mat_trim, false)

	# 5. Brick chimney with stone cap.
	_add_lodge_box(lodge, null, "Komin", Vector3(0.86, 2.55, 0.86), Vector3(-2.8, 5.75, 1.35), mat_brick, false)
	_add_lodge_box(lodge, null, "Czapa komina", Vector3(1.06, 0.18, 1.06), Vector3(-2.8, 7.08, 1.35), mat_stone, false)

	# 6. Front covered porch ("ganek") facing the road (-Z).
	_add_lodge_box(lodge, collider, "Podest ganku", Vector3(4.8, 0.56, 2.3), Vector3(0.0, 0.28, -4.85), mat_stone)
	_add_lodge_box(lodge, collider, "Stopień dolny", Vector3(2.4, 0.26, 0.58), Vector3(0.0, 0.13, -6.28), mat_stone)
	_add_lodge_box(lodge, collider, "Stopień górny", Vector3(2.4, 0.42, 0.46), Vector3(0.0, 0.21, -5.98), mat_stone)
	for px in [-2.18, -1.25, 1.25, 2.18]:
		_add_lodge_box(lodge, collider, "Słup ganku", Vector3(0.18, 2.75, 0.18), Vector3(float(px), 0.56 + 1.375, -5.80), mat_trim)
	# Porch railing (left & right).
	for side_x in [-1.0, 1.0]:
		var sx: float = side_x
		_add_lodge_box(lodge, collider, "Balustrada ganku", Vector3(0.95, 0.10, 0.12), Vector3(sx * 1.72, 1.48, -5.80), mat_trim)
		_add_lodge_box(lodge, null, "Poręcz boczna", Vector3(0.12, 0.10, 2.15), Vector3(sx * 2.18, 1.48, -4.75), mat_trim, false)
	# Porch sloped roof.
	var porch_roof := _add_lodge_box(lodge, null, "Daszek ganku", Vector3(5.3, 0.16, 2.95), Vector3(0.0, 3.45, -5.05), mat_roof, false)
	porch_roof.rotation.x = -0.22

	# 7. Front door (facing road) & handle.
	_add_lodge_box(lodge, null, "Ościeżnica drzwi", Vector3(1.38, 2.26, 0.14), Vector3(0.0, 0.62 + 1.13, -3.72), mat_trim, false)
	_add_lodge_box(lodge, null, "Drzwi wejściowe", Vector3(1.12, 2.10, 0.10), Vector3(0.0, 0.62 + 1.05, -3.76), mat_bark, false)
	_add_lodge_box(lodge, null, "Klamka", Vector3(0.16, 0.05, 0.09), Vector3(0.38, 1.62, -3.84), mat_metal, false)

	# 8. Signboard "LEŚNICZÓWKA" mounted on the porch header facing the road.
	_add_lodge_box(lodge, null, "Tablica leśniczówki", Vector3(2.95, 0.46, 0.08), Vector3(0.0, 3.05, -5.94), mat_sign, false)
	var sign_label := Label3D.new()
	sign_label.name = "Napis leśniczówki"
	sign_label.text = "LEŚNICZÓWKA"
	sign_label.font_size = 56
	sign_label.pixel_size = 0.0056
	sign_label.modulate = Color(0.95, 0.90, 0.72)
	sign_label.outline_size = 6
	sign_label.outline_modulate = Color(0.06, 0.10, 0.06)
	sign_label.position = Vector3(0.0, 3.05, -6.00)
	sign_label.rotation.y = PI
	lodge.add_child(sign_label)

	# 9. Porch lantern + gentle warm light.
	_add_lodge_box(lodge, null, "Uchwyt lampy", Vector3(0.08, 0.08, 0.34), Vector3(0.96, 2.52, -3.90), mat_metal, false)
	var bulb := MeshInstance3D.new()
	bulb.name = "Lampa na ganku"
	var bsphere := SphereMesh.new()
	bsphere.radius = 0.11
	bsphere.height = 0.22
	bulb.mesh = bsphere
	bulb.position = Vector3(0.96, 2.40, -4.04)
	bulb.material_override = mat_lamp
	lodge.add_child(bulb)
	var porch_light := OmniLight3D.new()
	porch_light.name = "Światło ganku"
	porch_light.light_color = Color(1.0, 0.78, 0.44)
	porch_light.light_energy = 1.65
	porch_light.omni_range = 13.0
	porch_light.shadow_enabled = false
	porch_light.position = Vector3(0.96, 2.38, -4.20)
	lodge.add_child(porch_light)

	# 10. Windows with frames & sills (front, back, sides, and attic gables).
	for wx in [-3.4, 3.4]:
		_add_window(lodge, Vector3(float(wx), 2.28, -3.72), 0.0, Vector2(1.42, 1.32), mat_trim, mat_window)
		_add_window(lodge, Vector3(float(wx), 2.28, 3.72), PI, Vector2(1.42, 1.32), mat_trim, mat_window)
	_add_window(lodge, Vector3(0.0, 2.28, 3.72), PI, Vector2(1.42, 1.32), mat_trim, mat_window)
	for side_x in [-1.0, 1.0]:
		var sx: float = side_x
		_add_window(lodge, Vector3(sx * 5.52, 2.28, -1.2), sx * -PI * 0.5, Vector2(1.32, 1.24), mat_trim, mat_window)
		_add_window(lodge, Vector3(sx * 5.52, 2.28, 1.6), sx * -PI * 0.5, Vector2(1.32, 1.24), mat_trim, mat_window)
		_add_window(lodge, Vector3(sx * 5.52, 4.78, 0.0), sx * -PI * 0.5, Vector2(0.96, 1.02), mat_trim, mat_window)

	# 11. Wooden porch bench.
	_add_lodge_box(lodge, collider, "Ławka na ganku", Vector3(1.55, 0.09, 0.44), Vector3(-1.45, 0.56 + 0.46, -4.18), mat_bark)
	for bx in [-2.05, -0.85]:
		_add_lodge_box(lodge, null, "Noga ławki", Vector3(0.10, 0.46, 0.36), Vector3(float(bx), 0.56 + 0.23, -4.18), mat_trim, false)

	# 12. Firewood shed ("drewutnia") & stacked logs on the right (+X) side wall.
	var shed_x: float = 6.75
	_add_lodge_box(lodge, null, "Dach drewutni", Vector3(2.5, 0.12, 4.0), Vector3(shed_x, 2.38, 0.1), mat_roof, false).rotation.z = -0.20
	for sz in [-1.65, 1.85]:
		_add_lodge_box(lodge, collider, "Słupek drewutni", Vector3(0.14, 2.15, 0.14), Vector3(shed_x + 1.05, 1.08, float(sz)), mat_trim)
	_add_lodge_box(lodge, collider, "Stos drewna", Vector3(1.45, 1.38, 3.25), Vector3(shed_x - 0.15, 0.72, 0.1), mat_bark)
	var log_mesh := CylinderMesh.new()
	log_mesh.top_radius = 0.11
	log_mesh.bottom_radius = 0.12
	log_mesh.height = 1.55
	log_mesh.radial_segments = 7
	var log_mm := MultiMesh.new()
	log_mm.transform_format = MultiMesh.TRANSFORM_3D
	log_mm.mesh = log_mesh
	log_mm.instance_count = 36
	var li := 0
	for row_y in 4:
		for col_z in 9:
			var ly: float = 0.20 + float(row_y) * 0.22
			var lz: float = -1.35 + float(col_z) * 0.34 + (0.12 if row_y % 2 == 1 else 0.0)
			log_mm.set_instance_transform(li, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(shed_x - 0.12, ly, lz)))
			li += 1
	var logs := MultiMeshInstance3D.new()
	logs.name = "Polana drewna"
	logs.multimesh = log_mm
	logs.material_override = mat_bark
	logs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	lodge.add_child(logs)

	# Chopping block ("pieniek").
	var block_mesh := CylinderMesh.new()
	block_mesh.top_radius = 0.32
	block_mesh.bottom_radius = 0.35
	block_mesh.height = 0.58
	block_mesh.radial_segments = 9
	var block := MeshInstance3D.new()
	block.name = "Pieniek do rąbania"
	block.mesh = block_mesh
	block.position = Vector3(7.4, 0.29, -2.9)
	block.material_override = mat_bark
	block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	lodge.add_child(block)

	# 13. Low wooden split-rail front boundary flanking the driveway entrance.
	for side_x in [-1.0, 1.0]:
		var sx: float = side_x
		var start_x: float = sx * 4.2
		var end_x: float = sx * 9.8
		var mid_x: float = (start_x + end_x) * 0.5
		var rail_len: float = absf(end_x - start_x)
		_add_lodge_box(lodge, collider, "Barierka górna", Vector3(rail_len, 0.11, 0.10), Vector3(mid_x, 0.96, -8.2), mat_trim)
		_add_lodge_box(lodge, null, "Barierka dolna", Vector3(rail_len, 0.10, 0.10), Vector3(mid_x, 0.52, -8.2), mat_trim, false)
		for p in [start_x, mid_x, end_x]:
			_add_lodge_box(lodge, collider, "Słupek wjazdu", Vector3(0.18, 1.22, 0.18), Vector3(float(p), 0.61, -8.2), mat_trim)


func _add_window(parent: Node3D, pos: Vector3, yaw: float, size: Vector2, frame_mat: Material, glass_mat: Material) -> void:
	var win := Node3D.new()
	win.position = pos
	win.rotation.y = yaw
	parent.add_child(win)
	_add_lodge_box(win, null, "Rama okna", Vector3(size.x + 0.18, size.y + 0.18, 0.10), Vector3(0.0, 0.0, 0.0), frame_mat, false)
	_add_lodge_box(win, null, "Szyba okna", Vector3(size.x, size.y, 0.06), Vector3(0.0, 0.0, -0.04), glass_mat, false)
	_add_lodge_box(win, null, "Szpros pionowy", Vector3(0.07, size.y, 0.08), Vector3(0.0, 0.0, -0.05), frame_mat, false)
	_add_lodge_box(win, null, "Szpros poziomy", Vector3(size.x, 0.07, 0.08), Vector3(0.0, 0.0, -0.05), frame_mat, false)
	_add_lodge_box(win, null, "Parapet", Vector3(size.x + 0.28, 0.09, 0.22), Vector3(0.0, -size.y * 0.5 - 0.10, -0.07), frame_mat, false)


func _hill_height(point: Vector2) -> float:
	# Primary large ridge tucked inside the sharp bend loop + smaller western knoll framing the approach.
	var total := 0.0
	var hills: Array = [
		{"center": Vector2(796.0, -76.0), "rx": 56.0, "rz": 32.0, "height": 11.5, "phase": 0.4},
		{"center": Vector2(624.0, -78.0), "rx": 24.0, "rz": 22.0, "height": 5.2, "phase": 1.9},
	]
	for hdata in hills:
		var entry: Dictionary = hdata
		var c: Vector2 = entry["center"]
		var rx: float = float(entry["rx"])
		var rz: float = float(entry["rz"])
		var peak: float = float(entry["height"])
		var phase: float = float(entry["phase"])
		var dx: float = (point.x - c.x) / rx
		var dz: float = (point.y - c.y) / rz
		var r2: float = dx * dx + dz * dz
		if r2 < 1.0:
			var falloff: float = pow(1.0 - r2, 1.85)
			var ripple: float = 0.88 + 0.12 * sin(point.x * 0.09 + phase) * cos(point.y * 0.11 - phase * 0.6)
			total += peak * falloff * ripple
	total += LifeTerrain.height_at(point)
	if total <= 0.001:
		return 0.0
	# Keep road corridor smoothly clear so the hillocks never bulge onto the asphalt.
	var road_d: float = _main_road_distance(point)
	if road_d < 11.5:
		var road_fade: float = clampf((road_d - 4.8) / 6.7, 0.0, 1.0)
		total *= road_fade * road_fade * (3.0 - 2.0 * road_fade)
	return total


func _add_hillocks(source_material: Material) -> void:
	var fallback := StandardMaterial3D.new()
	fallback.albedo_texture = load("res://textures/sparse_grass_diff_2k.jpg")
	fallback.normal_texture = load("res://textures/sparse_grass_nor_gl_2k.jpg")
	fallback.roughness_texture = load("res://textures/sparse_grass_rough_2k.jpg")
	fallback.albedo_color = Color(0.76, 0.80, 0.68)
	fallback.roughness = 0.95
	var mat := source_material.duplicate() if source_material else fallback

	var patches: Array = [
		{"name": "Pagórek przy zakręcie | główny", "min": Vector2(734.0, -114.0), "max": Vector2(858.0, -38.0), "step": 4.0},
		{"name": "Wzgórze Drzewa Życia", "min": Vector2(1055.0, -156.0), "max": Vector2(1165.0, -60.0), "step": 1.25},
		{"name": "Pagórek przy zakręcie | zachodni", "min": Vector2(594.0, -106.0), "max": Vector2(654.0, -50.0), "step": 3.5},
	]
	for pinfo in patches:
		var entry: Dictionary = pinfo
		var pmin: Vector2 = entry["min"]
		var pmax: Vector2 = entry["max"]
		var step: float = float(entry["step"])
		var nx: int = int(ceil((pmax.x - pmin.x) / step))
		var nz: int = int(ceil((pmax.y - pmin.y) / step))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for iz in range(nz):
			for ix in range(nx):
				var x0: float = pmin.x + float(ix) * step
				var x1: float = minf(x0 + step, pmax.x)
				var z0: float = pmin.y + float(iz) * step
				var z1: float = minf(z0 + step, pmax.y)
				var p00 := Vector2(x0, z0)
				var p10 := Vector2(x1, z0)
				var p01 := Vector2(x0, z1)
				var p11 := Vector2(x1, z1)
				var h00: float = _hill_height(p00)
				var h10: float = _hill_height(p10)
				var h01: float = _hill_height(p01)
				var h11: float = _hill_height(p11)
				if h00 < 0.01 and h10 < 0.01 and h01 < 0.01 and h11 < 0.01:
					continue
				var y00: float = FLOOR_Y + h00 - (0.08 if h00 < 0.02 else 0.0)
				var y10: float = FLOOR_Y + h10 - (0.08 if h10 < 0.02 else 0.0)
				var y01: float = FLOOR_Y + h01 - (0.08 if h01 < 0.02 else 0.0)
				var y11: float = FLOOR_Y + h11 - (0.08 if h11 < 0.02 else 0.0)
				var v00 := Vector3(x0, y00, z0)
				var v10 := Vector3(x1, y10, z0)
				var v01 := Vector3(x0, y01, z1)
				var v11 := Vector3(x1, y11, z1)
				for corner in [
					[v00, p00], [v10, p10], [v11, p11],
					[v00, p00], [v11, p11], [v01, p01],
				]:
					var cpair: Array = corner
					var cp: Vector2 = cpair[1]
					st.set_uv(cp)
					st.add_vertex(cpair[0] as Vector3)
		st.generate_normals()
		var mesh := st.commit() as ArrayMesh
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.name = String(entry["name"])
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mi)

		var body := StaticBody3D.new()
		body.name = String(entry["name"]) + " | kolizja"
		body.set_meta("footstep_kind", "grass")
		var shape := CollisionShape3D.new()
		shape.shape = mesh.create_trimesh_shape()
		body.add_child(shape)
		add_child(body)
	print("Pagórki przy zakręcie: %d" % patches.size())


func _make_offset_profile_strip(points: PackedVector2Array, side: float, profile: Array) -> ArrayMesh:
	# Builds a sculpted ribbon along a polyline using [lateral_offset, y_height] pairs.
	var mesh := ArrayMesh.new()
	var rings: int = points.size()
	var cols: int = profile.size()
	if rings < 2 or cols < 2:
		return mesh
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var dist := 0.0
	for i in range(rings):
		var dir_before := (points[i] - points[maxi(i - 1, 0)]).normalized()
		var dir_after := (points[mini(i + 1, rings - 1)] - points[i]).normalized()
		var n_before := Vector2(-dir_before.y, dir_before.x)
		var n_after := Vector2(-dir_after.y, dir_after.x)
		var perp: Vector2
		if i == 0:
			perp = n_after
		elif i == rings - 1:
			perp = n_before
		else:
			var miter := (n_before + n_after).normalized()
			var denom: float = maxf(absf(miter.dot(n_after)), 0.35)
			perp = miter * minf(1.0 / denom, 2.0)
		for j in range(cols):
			var prof_entry: Array = profile[j]
			var off: float = float(prof_entry[0]) * side
			var y: float = float(prof_entry[1])
			var p2: Vector2 = points[i] + perp * off
			vertices.append(Vector3(p2.x, y, p2.y))
			uvs.append(Vector2(float(j) / float(cols - 1), dist * 0.25))
		if i < rings - 1:
			dist += points[i].distance_to(points[i + 1])
	for i in range(rings - 1):
		var row0: int = i * cols
		var row1: int = (i + 1) * cols
		for j in range(cols - 1):
			var a: int = row0 + j
			var b: int = row0 + j + 1
			var c: int = row1 + j
			var d: int = row1 + j + 1
			if side > 0.0:
				indices.append_array(PackedInt32Array([a, b, c, b, d, c]))
			else:
				indices.append_array(PackedInt32Array([a, c, b, b, c, d]))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for idx in indices:
		st.set_uv(uvs[idx])
		st.add_vertex(vertices[idx])
	st.generate_normals()
	return st.commit() as ArrayMesh


func _add_road_ditch(grass_source: Material) -> void:
	# Roadside drainage ditch flanking both sides of the forest road (skips trail & lodge driveway).
	var fallback_grass := StandardMaterial3D.new()
	fallback_grass.albedo_texture = load("res://textures/sparse_grass_diff_2k.jpg")
	fallback_grass.albedo_color = Color(0.56, 0.62, 0.46)
	fallback_grass.roughness = 0.96
	var berm_mat := grass_source.duplicate() if grass_source else fallback_grass

	var mud_mat := StandardMaterial3D.new()
	mud_mat.albedo_texture = load("res://textures/proc_gravel_alb.png")
	mud_mat.normal_enabled = true
	mud_mat.normal_texture = load("res://textures/proc_gravel_nor.png")
	mud_mat.roughness_texture = load("res://textures/proc_gravel_rough.png")
	mud_mat.albedo_color = Color(0.18, 0.14, 0.10)
	mud_mat.roughness = 0.42
	mud_mat.uv1_scale = Vector3(1.2, 1.2, 1.0)

	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.08, 0.11, 0.10, 0.78)
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mat.roughness = 0.08
	water_mat.metallic = 0.22
	water_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var outer_berm_profile: Array = [
		[5.20, FLOOR_Y + 0.02],
		[6.15, FLOOR_Y + 0.36],
		[7.40, FLOOR_Y - 0.02],
	]
	var inner_berm_profile: Array = [
		[3.35, FLOOR_Y + 0.02],
		[3.88, FLOOR_Y + 0.14],
		[4.35, FLOOR_Y + 0.02],
	]
	var mud_profile: Array = [
		[4.12, FLOOR_Y + 0.032],
		[4.75, FLOOR_Y + 0.015],
		[5.35, FLOOR_Y + 0.032],
	]
	var water_profile: Array = [
		[4.42, FLOOR_Y + 0.028],
		[5.08, FLOOR_Y + 0.028],
	]

	var segments_built := 0
	for side in [-1.0, 1.0]:
		var side_f: float = side
		var side_pts := PackedVector2Array()
		for i in range(main_road_points.size()):
			var p: Vector2 = main_road_points[i]
			if side_f > 0.0 and i > 0:
				var prev_x: float = main_road_points[i - 1].x
				if prev_x < 454.0 and p.x > 454.0:
					side_pts.append(Vector2(454.0, _main_road_z(454.0)))
					side_pts.append(Vector2(465.0, _main_road_z(465.0)))
				if prev_x < 476.0 and p.x > 476.0:
					side_pts.append(Vector2(476.0, _main_road_z(476.0)))
			side_pts.append(p)
		var run := PackedVector2Array()
		for i in range(side_pts.size()):
			var p: Vector2 = side_pts[i]
			var in_range: bool = p.x >= 342.0 and p.x <= 1882.0
			# Keep the Leśniczówka driveway open on the south side (+Z) and trail on the north (-Z).
			var blocked_drive: bool = side_f > 0.0 and p.x > 454.0 and p.x < 476.0
			var blocked_trail: bool = side_f < 0.0 and p.x <= 352.0
			if in_range and not blocked_drive and not blocked_trail:
				run.append(p)
			else:
				if run.size() >= 2:
					segments_built += 1
					_build_ditch_run(run, side_f, segments_built, outer_berm_profile, inner_berm_profile, mud_profile, water_profile, berm_mat, mud_mat, water_mat)
				run = PackedVector2Array()
		if run.size() >= 2:
			segments_built += 1
			_build_ditch_run(run, side_f, segments_built, outer_berm_profile, inner_berm_profile, mud_profile, water_profile, berm_mat, mud_mat, water_mat)
	print("Rów wzdłuż drogi: %d odcinków" % segments_built)


func _build_ditch_run(
	run: PackedVector2Array,
	side_f: float,
	run_id: int,
	outer_berm_profile: Array,
	inner_berm_profile: Array,
	mud_profile: Array,
	water_profile: Array,
	berm_mat: Material,
	mud_mat: Material,
	water_mat: Material
) -> void:
	for part in [
		["Wał zewnętrzny rowu | %d" % run_id, outer_berm_profile, berm_mat, true],
		["Wał wewnętrzny rowu | %d" % run_id, inner_berm_profile, berm_mat, false],
		["Dno rowu | błoto %d" % run_id, mud_profile, mud_mat, false],
	]:
		var entry: Array = part
		var mi := MeshInstance3D.new()
		mi.name = String(entry[0])
		mi.mesh = _make_offset_profile_strip(run, side_f, entry[1] as Array)
		mi.material_override = entry[2] as Material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(entry[3]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

	# Standing dark rainwater strip in lower ditch stretches near the bend.
	var wet_run := PackedVector2Array()
	for p in run:
		if p.x >= 560.0 and p.x <= 1080.0:
			wet_run.append(p)
	if wet_run.size() >= 2:
		var water := MeshInstance3D.new()
		water.name = "Woda w rowie | %d" % run_id
		water.mesh = _make_offset_profile_strip(wet_run, side_f, water_profile)
		water.material_override = water_mat
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(water)


func _add_road(source_material: Material) -> void:
	# Build the asphalt extension strictly from x >= 330.000 where street.glb's Road ends.
	# Zero overlap with the original road, exact matching width (6.04 m), angle, and Y height (-0.040).
	var ext_points := PackedVector2Array()
	for p in main_road_points:
		if p.x >= 329.99:
			ext_points.append(p)
	paved_routes.append(ext_points)
	var road := MeshInstance3D.new()
	road.name = "Przedłużenie drogi do lasu"
	# Exact vertex match at x=330.000 (y=-0.040), smoothly ramping over 14m to y=ROAD_Y (+0.008) above FLOOR_Y (0.000).
	road.mesh = _make_strip(ext_points, 6.04, Vector2(330.0, -5.6501), Vector2(330.0, -11.8499), true)
	road.position.y = 0.0
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	road.material_override = source_material if source_material else _fallback_asphalt()
	add_child(road)
	_add_footstep_surface(road.mesh, road.position, "asphalt")


func _add_footstep_surface(surface_mesh: Mesh, at: Vector3, kind: String) -> void:
	var body := StaticBody3D.new()
	body.name = "Footstep surface | " + kind
	body.collision_layer = 4
	body.collision_mask = 0
	body.set_meta("footstep_kind", kind)
	var collision := CollisionShape3D.new()
	collision.shape = surface_mesh.create_trimesh_shape()
	body.add_child(collision)
	body.position = at
	add_child(body)

func _fallback_asphalt() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = load("res://textures/asphalt_02_diff_2k.jpg")
	material.normal_texture = load("res://textures/asphalt_02_nor_gl_2k.jpg")
	material.roughness_texture = load("res://textures/asphalt_02_rough_2k.jpg")
	material.albedo_color = Color(0.9, 0.9, 0.88)
	material.roughness = 0.93
	material.uv1_scale = Vector3(1.0, 0.16, 1.0)
	return material


func _make_ground_mesh(size: Vector2) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
		Vector3(-size.x * 0.5, 0, -size.y * 0.5), Vector3(size.x * 0.5, 0, -size.y * 0.5),
		Vector3(size.x * 0.5, 0, size.y * 0.5), Vector3(-size.x * 0.5, 0, size.y * 0.5)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(0, size.y)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _add_fence() -> void:
	var net := ShaderMaterial.new()
	net.shader = preload("res://shaders/wire_mesh.gdshader")
	net.set_shader_parameter("color", Vector3(0.22, 0.24, 0.22))
	net.set_shader_parameter("cell", Vector2(0.16, 0.16))
	net.set_shader_parameter("wire", 0.009)
	net.set_shader_parameter("rotation", 45.0)
	net.set_shader_parameter("metallic", 0.66)
	net.set_shader_parameter("roughness", 0.68)
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.055
	post_mesh.bottom_radius = 0.075
	post_mesh.height = 2.15
	post_mesh.radial_segments = 8
	var post_material := StandardMaterial3D.new()
	post_material.albedo_color = Color(0.24, 0.27, 0.24)
	post_material.metallic = 0.72
	post_material.roughness = 0.72
	post_mesh.material = post_material
	for section in [Vector2(205.0, 315.0), Vector2(335.0, 560.0), Vector2(580.0, 800.0), Vector2(820.0, 2000.0)]:
		var ends: Vector2 = section
		var length: float = ends.y - ends.x
		var middle: float = (ends.x + ends.y) * 0.5
		var panel_mesh := QuadMesh.new()
		panel_mesh.size = Vector2(length, 2.05)
		var panel := MeshInstance3D.new()
		panel.name = "Płot z siatki"
		panel.mesh = panel_mesh
		panel.material_override = net
		panel.position = Vector3(middle, 1.08, -52.0)
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(panel)
		var count := int(ceil(length / 3.0)) + 1
		var posts := MultiMesh.new()
		posts.transform_format = MultiMesh.TRANSFORM_3D
		posts.mesh = post_mesh
		posts.instance_count = count
		for i in count:
			var x := lerpf(ends.x, ends.y, float(i) / float(count - 1))
			posts.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(x, 1.075, -52.0)))
		var post_instances := MultiMeshInstance3D.new()
		post_instances.name = "Słupki płotu"
		post_instances.multimesh = posts
		post_instances.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(post_instances)
		var blocker := StaticBody3D.new()
		blocker.name = "Płot | kolizja"
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(length, 2.05, 0.12)
		shape.shape = box
		shape.position = Vector3(middle, 1.02, -52.0)
		blocker.add_child(shape)
		add_child(blocker)



func _add_life_track() -> void:
	var points := LifeTerrain.track_points(_main_road_z(1007.0) - 3.0)
	var soil := StandardMaterial3D.new()
	soil.albedo_texture = load("res://textures/proc_gravel_alb.png")
	soil.normal_enabled = true
	soil.normal_texture = load("res://textures/proc_gravel_nor.png")
	soil.roughness_texture = load("res://textures/proc_gravel_rough.png")
	soil.albedo_color = Color(0.61, 0.48, 0.34)
	soil.roughness = 0.96
	soil.uv1_scale = Vector3(0.38, 0.38, 1.0)
	var rut := soil.duplicate() as StandardMaterial3D
	rut.albedo_color = Color(0.49, 0.39, 0.28)
	for band in [0, -1, 1]:
		var mi := MeshInstance3D.new()
		mi.name = "Polna droga do Drzewa Życia" if band == 0 else "Koleina do Drzewa Życia"
		mi.mesh = _life_track_ribbon(points, float(band))
		mi.material_override = soil if band == 0 else rut
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		if band == 0:
			_add_footstep_surface(mi.mesh, Vector3.ZERO, "dirt")

func _life_track_ribbon(points: PackedVector2Array, band: float) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var distance := 0.0
	for i in points.size():
		var p := points[i]
		var tangent := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side := Vector2(-tangent.y, tangent.x)
		var center := p + side * band * (0.78 + 0.035 * sin(distance * 0.27))
		var half_width := (1.64 + 0.12 * sin(distance * 0.43) + 0.07 * cos(distance * 0.91)) if band == 0.0 else (0.20 + 0.035 * sin(distance * 0.57))
		for edge in [1.0, -1.0]:
			var q: Vector2 = center + side * half_width * float(edge)
			# Cut the mouth flush with the asphalt edge.
			if i == 0:
				q.y = _main_road_z(q.x) - 3.0
			var h := _hill_height(q)
			var ramp := smoothstep(0.0, 3.0, distance)
			var y := h + lerpf(ROAD_Y, 0.075, ramp) + (0.012 * ramp if band != 0.0 else 0.0)
			vertices.append(Vector3(q.x, y, q.y))
			var dx := (_hill_height(q + Vector2(0.15, 0)) - _hill_height(q - Vector2(0.15, 0))) / 0.30
			var dz := (_hill_height(q + Vector2(0, 0.15)) - _hill_height(q - Vector2(0, 0.15))) / 0.30
			normals.append(Vector3(-dx, 1.0, -dz).normalized())
			uvs.append(Vector2(q.dot(side), distance))
		if i < points.size() - 1:
			distance += p.distance_to(points[i + 1])
	for i in range(points.size() - 1):
		var b := i * 2
		indices.append_array(PackedInt32Array([b, b + 1, b + 2, b + 1, b + 3, b + 2]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _add_path(start_index: int) -> void:
	var points := PackedVector2Array()
	for i in range(start_index, trail.size()):
		points.append(trail[i])
	var path := MeshInstance3D.new()
	path.name = "Leśna ścieżka"
	# Exact flush attachment to the north asphalt edge at x=344.6..349.4 (y=ROAD_Y=+0.008), heading straight north.
	var sr := Vector2(349.4, _main_road_z(349.4) - 3.00)
	var sl := Vector2(344.6, _main_road_z(344.6) - 3.00)
	path.mesh = _make_strip(points, 4.8, sr, sl)
	path.position.y = ROAD_Y - 0.012
	path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var path_material := StandardMaterial3D.new()
	path_material.albedo_texture = load("res://textures/proc_gravel_alb.png")
	path_material.normal_texture = load("res://textures/proc_gravel_nor.png")
	path_material.roughness_texture = load("res://textures/proc_gravel_rough.png")
	# Neutral grey gravel forest road.
	path_material.albedo_color = Color(0.56, 0.56, 0.55)
	path_material.roughness = 0.94
	path_material.uv1_scale = Vector3(0.32, 0.32, 1.0)
	path.material_override = path_material
	add_child(path)
	_add_footstep_surface(path.mesh, path.position, "dirt")


func _make_strip(points: PackedVector2Array, width: float, start_right: Vector2 = Vector2.INF, start_left: Vector2 = Vector2.INF, ramp_from_road: bool = false) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if points.size() < 2:
		return mesh
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var half_width := width * 0.5
	var distance := 0.0
	for i in points.size():
		var direction_before := (points[i] - points[maxi(i - 1, 0)]).normalized()
		var direction_after := (points[mini(i + 1, points.size() - 1)] - points[i]).normalized()
		var side_before := Vector2(-direction_before.y, direction_before.x)
		var side_after := Vector2(-direction_after.y, direction_after.x)
		var offset: Vector2
		if i == 0:
			offset = side_after * half_width
		elif i == points.size() - 1:
			offset = side_before * half_width
		else:
			var miter := (side_before + side_after).normalized()
			var denominator := maxf(absf(miter.dot(side_after)), 0.25)
			offset = miter * minf(half_width / denominator, half_width * 2.5)
		var y_val: float = 0.012
		if ramp_from_road:
			var ramp_t: float = clampf((points[i].x - 330.0) / 14.0, 0.0, 1.0)
			y_val = lerpf(-0.040, ROAD_Y, ramp_t * ramp_t * (3.0 - 2.0 * ramp_t))
		if i == 0 and start_right != Vector2.INF and start_left != Vector2.INF:
			vertices.append(Vector3(start_right.x, y_val, start_right.y))
			vertices.append(Vector3(start_left.x, y_val, start_left.y))
		else:
			vertices.append(Vector3(points[i].x + offset.x, y_val, points[i].y + offset.y))
			vertices.append(Vector3(points[i].x - offset.x, y_val, points[i].y - offset.y))
		normals.append(Vector3.UP)
		normals.append(Vector3.UP)
		uvs.append(Vector2(0.0, distance))
		uvs.append(Vector2(1.0, distance))
		if i < points.size() - 1:
			distance += points[i].distance_to(points[i + 1])
	for i in range(points.size() - 1):
		var base := i * 2
		indices.append_array(PackedInt32Array([base, base + 1, base + 2, base + 1, base + 3, base + 2]))
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _bezier_points(a: Vector2, b: Vector2, c: Vector2, d: Vector2, steps: int) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in range(1, steps + 1):
		var t := float(i) / float(steps)
		var u := 1.0 - t
		result.append(a * (u * u * u) + b * (3.0 * u * u * t) + c * (3.0 * u * t * t) + d * (t * t * t))
	return result

func _main_road_z(x: float) -> float:
	if main_road_points.is_empty():
		return -9.0
	if x <= main_road_points[0].x:
		return main_road_points[0].y
	for i in range(main_road_points.size() - 1):
		var a := main_road_points[i]
		var b := main_road_points[i + 1]
		if x <= b.x:
			var t := (x - a.x) / maxf(b.x - a.x, 0.0001)
			return lerpf(a.y, b.y, t)
	return main_road_points[main_road_points.size() - 1].y


func _main_road_distance(point: Vector2) -> float:
	var closest := INF
	for i in range(main_road_points.size() - 1):
		closest = minf(closest, Geometry2D.get_closest_point_to_segment(point, main_road_points[i], main_road_points[i + 1]).distance_to(point))
	return closest


func _trail_distance(point: Vector2) -> float:
	var closest := INF
	for i in range(trail.size() - 1):
		closest = minf(closest, Geometry2D.get_closest_point_to_segment(point, trail[i], trail[i + 1]).distance_to(point))
	return closest


func _add_trunk_collisions(placements: Array[Dictionary]) -> void:
	var trunks := StaticBody3D.new()
	trunks.name = "Pnie | kolizja"
	for item in placements:
		var shape_node := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		var scale: float = item.scale
		capsule.radius = 0.42 * scale
		capsule.height = 15.0 * scale
		shape_node.shape = capsule
		var pt: Vector2 = item.point
		var h: float = _hill_height(pt)
		shape_node.position = Vector3(pt.x, 7.5 * scale + ((FLOOR_Y + h - 0.25) if h > 0.05 else 0.0), pt.y)
		trunks.add_child(shape_node)
	add_child(trunks)


func _append_bush_branch(stems: SurfaceTool, stem_mesh: CylinderMesh, a: Vector3, b: Vector3, radius: float) -> void:
	var axis := b - a
	var length := axis.length()
	if length < 0.03:
		return
	var basis := Basis(Quaternion(Vector3.UP, axis / length)) * Basis.from_scale(Vector3(radius, length, radius))
	stems.append_from(stem_mesh, 0, Transform3D(basis, (a + b) * 0.5))


func _append_bush_sprig(
	leaves: SurfaceTool,
	rng: RandomNumberGenerator,
	base: Vector3,
	growth_dir: Vector3,
	crown_center: Vector3,
	length: float,
	width: float,
	tile: Vector2i,
	color_base: Color,
	color_tip: Color
) -> void:
	var dir := growth_dir.normalized()
	var ref_up := Vector3.UP if absf(dir.y) < 0.92 else Vector3.RIGHT
	var right := dir.cross(ref_up).normalized()
	var up := right.cross(dir).normalized()
	var roll := rng.randf_range(-0.65, 0.65)
	var c_r := cos(roll)
	var s_r := sin(roll)
	var r_rot := right * c_r + up * s_r
	var u_rot := -right * s_r + up * c_r

	var mid := base + dir * (length * 0.52) + u_rot * (length * 0.08)
	var tip := base + dir * length - u_rot * (length * 0.09)
	var hw_base := width * 0.42
	var hw_mid := width * 0.52
	var hw_tip := width * 0.46
	var cup := width * 0.09

	var b_l := base - r_rot * hw_base + u_rot * cup
	var b_r := base + r_rot * hw_base + u_rot * cup
	var m_l := mid - r_rot * hw_mid
	var m_r := mid + r_rot * hw_mid
	var t_l := tip - r_rot * hw_tip + u_rot * cup
	var t_r := tip + r_rot * hw_tip + u_rot * cup

	var pad := 0.005
	var u0 := float(tile.x) * 0.25 + pad
	var u1 := float(tile.x + 1) * 0.25 - pad
	var v0 := float(tile.y) * 0.25 + pad
	var v1 := float(tile.y + 1) * 0.25 - pad
	var vm := (v0 + v1) * 0.5

	var n_base := ((base - crown_center).normalized() + Vector3.UP * 0.35).normalized()
	var n_mid := ((mid - crown_center).normalized() + Vector3.UP * 0.45).normalized()
	var n_tip := ((tip - crown_center).normalized() + Vector3.UP * 0.55).normalized()
	var color_mid := color_base.lerp(color_tip, 0.55)

	var verts := [
		b_l, m_l, m_r,  b_l, m_r, b_r,
		m_l, t_l, t_r,  m_l, t_r, m_r,
	]
	var uvs := [
		Vector2(u0, v1), Vector2(u0, vm), Vector2(u1, vm),  Vector2(u0, v1), Vector2(u1, vm), Vector2(u1, v1),
		Vector2(u0, vm), Vector2(u0, v0), Vector2(u1, v0),  Vector2(u0, vm), Vector2(u1, v0), Vector2(u1, vm),
	]
	var norms := [
		n_base, n_mid, n_mid,  n_base, n_mid, n_base,
		n_mid, n_tip, n_tip,   n_mid, n_tip, n_mid,
	]
	var cols := [
		color_base, color_mid, color_mid,  color_base, color_mid, color_base,
		color_mid, color_tip, color_tip,   color_mid, color_tip, color_mid,
	]
	for idx in 12:
		leaves.set_normal(norms[idx])
		leaves.set_uv(uvs[idx])
		leaves.set_color(cols[idx])
		leaves.add_vertex(verts[idx])


func _make_bush_mesh(variant: int, bark_material: Material, leaf_material: Material) -> ArrayMesh:
	var brng := RandomNumberGenerator.new()
	brng.seed = 419021 + variant * 7919

	var stem_tool := SurfaceTool.new()
	stem_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf_tool := SurfaceTool.new()
	leaf_tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stem_mesh := CylinderMesh.new()
	stem_mesh.bottom_radius = 1.0
	stem_mesh.top_radius = 0.62
	stem_mesh.height = 1.0
	stem_mesh.radial_segments = 5
	stem_mesh.rings = 0

	var tile_sets := [
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(3, 0), Vector2i(1, 2)], # Hazel / broadleaf
		[Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 2)], # Dense woodland dogwood
		[Vector2i(2, 0), Vector2i(0, 2), Vector2i(1, 1), Vector2i(3, 1)], # Wild bramble / ivy-like
		[Vector2i(0, 1), Vector2i(2, 2), Vector2i(3, 3), Vector2i(1, 1)], # Fern / narrow woodland shoots
	]
	var base_tints := [
		Color(0.20, 0.31, 0.14),
		Color(0.17, 0.27, 0.13),
		Color(0.15, 0.24, 0.14),
		Color(0.22, 0.33, 0.15),
	]
	var tip_tints := [
		Color(0.32, 0.42, 0.19),
		Color(0.28, 0.38, 0.17),
		Color(0.25, 0.34, 0.18),
		Color(0.35, 0.44, 0.20),
	]
	var dry_tint := Color(0.28, 0.25, 0.13)

	var species := variant % tile_sets.size()
	var tiles: Array = tile_sets[species]
	var sp_base: Color = base_tints[species]
	var sp_tip: Color = tip_tints[species]

	var height: float = [1.55, 1.42, 1.32, 1.15][species]
	var spread: float = [1.18, 1.12, 1.08, 0.96][species]
	var crown_center := Vector3(0.0, height * 0.42, 0.0)
	var stem_count := 6 if species < 2 else 5

	for s in stem_count:
		var az := TAU * (float(s) + brng.randf_range(-0.34, 0.34)) / float(stem_count) + float(variant) * 0.55
		var radial_dir := Vector3(cos(az), 0.0, sin(az))
		var p0 := radial_dir * brng.randf_range(0.05, spread * 0.26) - Vector3.UP * 0.05
		var stem_h := height * brng.randf_range(0.72, 1.08)
		var stem_r := spread * brng.randf_range(0.58, 1.05)
		var bend_side := Vector3(-radial_dir.z, 0.0, radial_dir.x) * brng.randf_range(-0.18, 0.18) * spread
		var p1 := p0 + radial_dir * (stem_r * 0.48) + bend_side + Vector3.UP * (stem_h * brng.randf_range(0.46, 0.62))
		var p2 := p0 + radial_dir * stem_r + bend_side * 1.45 + Vector3.UP * stem_h

		var r_base := clampf(0.014 + height * 0.008, 0.015, 0.028) * brng.randf_range(0.85, 1.18)
		_append_bush_branch(stem_tool, stem_mesh, p0, p1, r_base)
		_append_bush_branch(stem_tool, stem_mesh, p1, p2, r_base * 0.62)

		var twigs_seg := [[p1, p2]]
		var fork_origin := p1.lerp(p2, brng.randf_range(0.08, 0.52))
		var fork_az := az + brng.randf_range(-1.05, 1.05)
		var fork_dir := Vector3(cos(fork_az), brng.randf_range(0.20, 0.72), sin(fork_az)).normalized()
		var fork_tip := fork_origin + fork_dir * (stem_h * brng.randf_range(0.30, 0.48))
		_append_bush_branch(stem_tool, stem_mesh, fork_origin, fork_tip, r_base * 0.42)
		twigs_seg.append([fork_origin, fork_tip])

		for seg_idx in twigs_seg.size():
			var seg: Array = twigs_seg[seg_idx]
			var seg_a: Vector3 = seg[0]
			var seg_b: Vector3 = seg[1]
			var seg_dir := (seg_b - seg_a).normalized()
			var sprig_count := 4 if seg_idx == 0 else 2
			for j in sprig_count:
				var t := brng.randf_range(0.18, 1.0)
				var attach := seg_a.lerp(seg_b, t)
				attach += Vector3(brng.randf_range(-0.08, 0.08), brng.randf_range(-0.06, 0.06), brng.randf_range(-0.08, 0.08))
				var out := (attach - crown_center).normalized()
				var growth := (seg_dir * 0.55 + out * 0.45 + Vector3(brng.randf_range(-0.42, 0.42), brng.randf_range(-0.15, 0.40), brng.randf_range(-0.42, 0.42))).normalized()
				var card_len := brng.randf_range(0.42, 0.72)
				var card_w := card_len * brng.randf_range(0.75, 1.05)

				var rel_h := clampf(attach.y / maxf(height, 0.25), 0.0, 1.0)
				var rel_r := clampf(Vector2(attach.x, attach.z).length() / maxf(spread, 0.3), 0.0, 1.0)
				var shade := clampf(0.38 + 0.36 * rel_h + 0.30 * rel_r, 0.34, 1.05)
				var dry := brng.randf() < 0.14
				var c0 := (dry_tint if dry else sp_base) * (shade * 0.74)
				var c1 := (dry_tint.lightened(0.14) if dry else sp_tip) * shade
				var tile: Vector2i = tiles[brng.randi_range(0, tiles.size() - 1)]
				_append_bush_sprig(leaf_tool, brng, attach, growth, crown_center, card_len, card_w, tile, c0, c1)

	for b in 6:
		var a := brng.randf_range(0.0, TAU)
		var r := brng.randf_range(0.08, spread * 0.60)
		var attach := Vector3(cos(a) * r, brng.randf_range(0.04, 0.34), sin(a) * r)
		var growth := Vector3(cos(a) * brng.randf_range(0.55, 1.0), brng.randf_range(0.35, 0.90), sin(a) * brng.randf_range(0.55, 1.0)).normalized()
		var card_len := brng.randf_range(0.38, 0.60)
		var card_w := card_len * brng.randf_range(0.78, 1.05)
		var shade := brng.randf_range(0.44, 0.70)
		var tile: Vector2i = tiles[brng.randi_range(0, tiles.size() - 1)]
		_append_bush_sprig(leaf_tool, brng, attach, growth, crown_center, card_len, card_w, tile, sp_base * (shade * 0.75), sp_tip * shade)

	var bush_mesh := stem_tool.commit() as ArrayMesh
	bush_mesh.surface_set_material(0, bark_material)
	leaf_tool.generate_tangents()
	var leaf_surface := leaf_tool.commit() as ArrayMesh
	bush_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, leaf_surface.surface_get_arrays(0))
	bush_mesh.surface_set_material(1, leaf_material)
	return bush_mesh


func _add_bushes(rng: RandomNumberGenerator, _leaf_texture: Texture2D, trees: Array[Dictionary]) -> void:
	var bark := StandardMaterial3D.new()
	bark.albedo_texture = load("res://textures/proc_bark_alb.png")
	bark.normal_enabled = true
	bark.normal_texture = load("res://textures/proc_bark_nor.png")
	bark.roughness_texture = load("res://textures/proc_bark_rough.png")
	bark.albedo_color = Color("4b3f30")
	bark.roughness = 0.95
	bark.uv1_scale = Vector3(1.0, 2.5, 1.0)

	var leaf := ShaderMaterial.new()
	leaf.shader = load("res://shaders/leaf_cards.gdshader")
	leaf.set_shader_parameter("atlas_col", load("res://textures/foliage_atlas_col.png"))
	leaf.set_shader_parameter("atlas_dat", load("res://textures/foliage_atlas_dat.png"))
	leaf.set_shader_parameter("roughness", 0.68)
	leaf.set_shader_parameter("wind", 0.85)
	leaf.set_shader_parameter("dampness", 0.28)

	var bush_meshes: Array[ArrayMesh] = []
	for variant in 4:
		bush_meshes.append(_make_bush_mesh(variant, bark, leaf))

	var buckets: Array[Array] = [[], [], [], []]
	# Roadside and woodland bushes on both sides of the main road.
	for side in [-1.0, 1.0]:
		var side_f: float = side
		var start_x: float = 330.0 if side_f < 0.0 else 308.0
		var x: float = start_x
		while x <= 1860.0:
			var step_x: float = 10.5 if x < 900.0 else 16.5
			var road_z: float = _main_road_z(x)
			# Denser undergrowth edge along the road, sparser deeper in the woods.
			var slots: int = 3 if x < 1000.0 else 2
			for s in slots:
				if rng.randf() < 0.22:
					continue
				var dist: float = rng.randf_range(5.6, 26.0) if s == 0 else rng.randf_range(16.0, 95.0)
				var px: float = x + rng.randf_range(-4.5, 4.5)
				var pz: float = road_z + side_f * dist
				var point := Vector2(px, pz)
				if _main_road_distance(point) < 5.4 or _trail_distance(point) < 5.2 or point.distance_to(CLEARING) < 16.0 or _in_lodge_clearing(point, 0.5):
					continue
				var bucket_idx: int = rng.randi_range(0, bush_meshes.size() - 1)
				var scale_v: float = rng.randf_range(0.75, 1.48)
				var scale_y: float = scale_v * rng.randf_range(0.78, 1.15)
				var turn: float = rng.randf_range(-PI, PI)
				var xform := Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(scale_v, scale_y, scale_v)), Vector3(px, FLOOR_Y - 0.02 + _hill_height(point), pz))
				buckets[bucket_idx].append(xform)
			x += step_x

	# Understory bushes inside the existing deep woods.
	var dz: float = -322.0
	while dz <= -122.0:
		var dx: float = 258.0
		while dx <= 516.0:
			if rng.randf() < 0.48:
				var px: float = dx + rng.randf_range(-5.5, 5.5)
				var pz: float = dz + rng.randf_range(-5.5, 5.5)
				var point := Vector2(px, pz)
				if _trail_distance(point) > 5.4 and point.distance_to(CLEARING) > 16.0:
					var bucket_idx: int = rng.randi_range(0, bush_meshes.size() - 1)
					var scale_v: float = rng.randf_range(0.82, 1.58)
					var scale_y: float = scale_v * rng.randf_range(0.80, 1.18)
					var turn: float = rng.randf_range(-PI, PI)
					var xform := Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(scale_v, scale_y, scale_v)), Vector3(px, FLOOR_Y - 0.02, pz))
					buckets[bucket_idx].append(xform)
			dx += 14.0
		dz += 14.0

	# Also scatter bushes in the newly filled outer forest area so it matches the main woods.
	for oz in [132.0, 162.0, 186.0, -195.0, -265.0, -345.0]:
		var oz_f: float = oz
		var ox: float = 335.0
		while ox <= 1920.0:
			if rng.randf() < 0.45:
				var px: float = ox + rng.randf_range(-10.0, 10.0)
				var pz: float = oz_f + rng.randf_range(-10.0, 10.0)
				var point := Vector2(px, pz)
				if not _in_lodge_clearing(point, 0.5) and _main_road_distance(point) > 8.0 and _trail_distance(point) > 6.0 and point.distance_to(CLEARING) > 16.0:
					var bucket_idx: int = rng.randi_range(0, bush_meshes.size() - 1)
					var scale_v: float = rng.randf_range(0.85, 1.55)
					var scale_y: float = scale_v * rng.randf_range(0.78, 1.15)
					var turn: float = rng.randf_range(-PI, PI)
					buckets[bucket_idx].append(Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(scale_v, scale_y, scale_v)), Vector3(px, FLOOR_Y - 0.02, pz)))
			ox += 28.0

	var total_bushes := 0
	for variant in bush_meshes.size():
		var list: Array = buckets[variant]
		for i in range(list.size() - 1, -1, -1):
			var pos: Vector3 = (list[i] as Transform3D).origin
			if Ritual.reserved(Vector2(pos.x, pos.z)) or LifeTerrain.track_distance(Vector2(pos.x, pos.z)) < 3.5 or LifeTerrain.height_at(Vector2(pos.x, pos.z)) > 0.15:
				list.remove_at(i)
		if list.is_empty():
			continue
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = bush_meshes[variant]
		multimesh.instance_count = list.size()
		for i in list.size():
			var xform: Transform3D = list[i]
			multimesh.set_instance_transform(i, xform)
		var instance := MultiMeshInstance3D.new()
		instance.name = "Krzaki_lesne_%d" % variant
		instance.multimesh = multimesh
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.visibility_range_end = 220.0
		instance.visibility_range_end_margin = 30.0
		add_child(instance)
		total_bushes += list.size()
	print("Krzaki w lesie: %d" % total_bushes)
	_add_woodland_understory(trees, bush_meshes)



func _add_woodland_understory(trees: Array[Dictionary], bush_meshes: Array[ArrayMesh]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 88412026
	var patches := FastNoiseLite.new()
	patches.seed = 7319
	patches.frequency = 0.022
	# Group nearby plants into patches and split the instances into spatial chunks.
	var chunks: Dictionary = {}
	var count := 0
	for tree in trees:
		var anchor: Vector2 = tree.point
		var growth := patches.get_noise_2d(anchor.x, anchor.y)
		if rng.randf() > clampf(0.39 + growth * 0.32, 0.10, 0.72):
			continue
		var amount := rng.randi_range(1, 3)
		var heading := rng.randf_range(-PI, PI)
		for j in amount:
			var angle := heading + rng.randf_range(-0.9, 0.9)
			var radius := rng.randf_range(2.0, 5.8)
			var point := anchor + Vector2(cos(angle), sin(angle)) * radius
			if _main_road_distance(point) < 5.8 or _trail_distance(point) < 5.0:
				continue
			if Ritual.reserved(point) or _in_lodge_clearing(point, 1.0):
				continue
			if point.distance_to(CLEARING) < 16.0 or LifeTerrain.track_distance(point) < 3.4:
				continue
			var on_paving := false
			for route in paved_routes:
				for segment in range(route.size() - 1):
					if Geometry2D.get_closest_point_to_segment(point, route[segment], route[segment + 1]).distance_to(point) < 4.5:
						on_paving = true
						break
				if on_paving:
					break
			if on_paving:
				continue
			var variant := rng.randi_range(0, bush_meshes.size() - 1)
			var width := rng.randf_range(0.30, 0.72)
			var height := width * rng.randf_range(0.75, 1.25)
			var basis := Basis(Vector3.UP, rng.randf_range(-PI, PI)) * Basis.from_scale(Vector3(width, height, width * rng.randf_range(0.80, 1.15)))
			var transform := Transform3D(basis, Vector3(point.x, _hill_height(point) - 0.035, point.y))
			var key := Vector3i(floori(point.x / 64.0), floori(point.y / 64.0), variant)
			if not chunks.has(key):
				chunks[key] = []
			chunks[key].append(transform)
			count += 1
	for key in chunks:
		var chunk_key: Vector3i = key
		var transforms: Array = chunks[key]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = bush_meshes[chunk_key.z]
		batch.instance_count = transforms.size()
		for i in transforms.size():
			batch.set_instance_transform(i, transforms[i] as Transform3D)
		var shrubs := MultiMeshInstance3D.new()
		shrubs.name = "Podszyt_%d_%d_%d" % [chunk_key.x, chunk_key.y, chunk_key.z]
		shrubs.multimesh = batch
		shrubs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shrubs.visibility_range_end = 120.0
		shrubs.visibility_range_end_margin = 18.0
		add_child(shrubs)
	print("Małe krzewy podszytu: %d" % count)


func _make_grass_tuft_mesh() -> ArrayMesh:
	var tuft_tool := SurfaceTool.new()
	tuft_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blade_count := 8
	var segments := 3
	for blade in blade_count:
		var angle := TAU * float(blade) / float(blade_count) + float(blade % 3) * 0.31
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-direction.z, 0.0, direction.x)
		var height := 0.56 + float((blade * 5) % 7) * 0.062
		var lean := 0.20 + float((blade * 3) % 5) * 0.060
		var blade_width := 0.066 + float(blade % 3) * 0.014
		for segment in segments:
			var t0 := float(segment) / float(segments)
			var t1 := float(segment + 1) / float(segments)
			var center0 := direction * (lean * t0 * t0) + Vector3.UP * (height * t0)
			var center1 := direction * (lean * t1 * t1) + Vector3.UP * (height * t1)
			var width0 := blade_width * (1.0 - 0.72 * t0)
			var width1 := blade_width * (1.0 - 0.72 * t1)
			var left0 := center0 - side * width0
			var right0 := center0 + side * width0
			var left1 := center1 - side * width1
			var right1 := center1 + side * width1
			var tint := Color(0.06, 0.13, 0.035).lerp(Color(0.24, 0.39, 0.085), (t0 + t1) * 0.5)
			for vertex in [left0, right0, left1, right0, right1, left1]:
				tuft_tool.set_color(tint)
				tuft_tool.add_vertex(vertex)
	tuft_tool.generate_normals()
	return tuft_tool.commit() as ArrayMesh


func _add_grass_tufts(rng: RandomNumberGenerator) -> void:
	var tuft_mesh := _make_grass_tuft_mesh()
	var grass_material := StandardMaterial3D.new()
	grass_material.vertex_color_use_as_albedo = true
	grass_material.roughness = 0.98
	grass_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	tuft_mesh.surface_set_material(0, grass_material)

	var placements: Array[Vector3] = []
	# Sparse base field coverage across the whole expansion.
	for z in range(-448, 197, 14):
		for x in range(256, 1960, 14):
			var point := Vector2(float(x) + rng.randf_range(-6.2, 6.2), float(z) + rng.randf_range(-6.2, 6.2))
			if not _clear_for_grass(point):
				continue
			placements.append(Vector3(point.x, FLOOR_Y + 0.005, point.y))

	# Richer grass tufts flanking both sides of the main road and inside the roadside forest.
	for side in [-1.0, 1.0]:
		var side_f: float = side
		var start_x: float = 326.0 if side_f < 0.0 else 306.0
		var x: float = start_x
		while x <= 1850.0:
			var step_x: float = 5.5 if x < 900.0 else 10.5
			var road_z: float = _main_road_z(x)
			var count: int = 5 if x < 900.0 else 3
			for i in count:
				var dist: float = rng.randf_range(4.3, 28.0) if i < 2 else rng.randf_range(16.0, 96.0)
				var px: float = x + rng.randf_range(-2.8, 2.8)
				var pz: float = road_z + side_f * dist
				var point := Vector2(px, pz)
				if not _clear_for_grass(point):
					continue
				placements.append(Vector3(px, FLOOR_Y + 0.005, pz))
			x += step_x

	# Grass tufts scattered on the floor of the existing deep woods.
	for gz in range(-324, -118, 9):
		for gx in range(256, 524, 9):
			var point := Vector2(float(gx) + rng.randf_range(-4.0, 4.0), float(gz) + rng.randf_range(-4.0, 4.0))
			if not _clear_for_grass(point):
				continue
			placements.append(Vector3(point.x, FLOOR_Y + 0.005, point.y))

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = tuft_mesh
	multimesh.instance_count = placements.size()
	multimesh.custom_aabb = AABB(Vector3(245.0, 0.0, -455.0), Vector3(1760.0, 1.8, 660.0))
	for index in placements.size():
		var scale: float = rng.randf_range(0.82, 1.62)
		var rotation: float = rng.randf_range(-PI, PI)
		var basis := Basis(Vector3.UP, rotation) * Basis.from_scale(Vector3(scale, scale * rng.randf_range(0.88, 1.25), scale))
		var base_pos: Vector3 = placements[index]
		var hy: float = _hill_height(Vector2(base_pos.x, base_pos.z))
		multimesh.set_instance_transform(index, Transform3D(basis, Vector3(base_pos.x, base_pos.y + hy, base_pos.z)))
	var tufts := MultiMeshInstance3D.new()
	tufts.name = "Kępy trawy | leśna polana"
	tufts.multimesh = multimesh
	tufts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tufts.visibility_range_end = 180.0
	tufts.visibility_range_end_margin = 25.0
	add_child(tufts)
	_add_life_hill_grass(rng, tuft_mesh)
	print("Kępy trawy: %d" % placements.size())



func _add_life_hill_grass(rng: RandomNumberGenerator, tuft_mesh: ArrayMesh) -> void:
	var transforms: Array[Transform3D] = []
	for i in 2000:
		var angle := rng.randf_range(0.0, TAU)
		var radius := sqrt(rng.randf()) * 1.07
		var point := LifeTerrain.CENTER + Vector2(cos(angle) * 53.0, sin(angle) * 46.0) * radius
		if point.distance_to(CLEARING) < 14.0 or LifeTerrain.track_distance(point) < 2.15:
			continue
		var h := _hill_height(point)
		var scale_v := rng.randf_range(0.36, 0.82)
		var basis := Basis(Vector3.UP, rng.randf_range(-PI, PI)) * Basis.from_scale(Vector3.ONE * scale_v)
		transforms.append(Transform3D(basis, Vector3(point.x, h - 0.015, point.y)))
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = tuft_mesh
	batch.instance_count = transforms.size()
	for i in transforms.size():
		batch.set_instance_transform(i, transforms[i])
	var grass := MultiMeshInstance3D.new()
	grass.name = "Trawa na wzgórzu Drzewa Życia"
	grass.multimesh = batch
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grass.visibility_range_end = 160.0
	grass.visibility_range_end_margin = 20.0
	add_child(grass)


func _clear_for_grass(point: Vector2) -> bool:
	if _trail_distance(point) < 5.0:
		return false
	if point.distance_to(CLEARING) < 16.0 or LifeTerrain.track_distance(point) < 2.2:
		return false
	if _in_lodge_clearing(point, -2.5):
		return false
	for route in paved_routes:
		for segment in range(route.size() - 1):
			if Geometry2D.get_closest_point_to_segment(point, route[segment], route[segment + 1]).distance_to(point) < 4.5:
				return false
	return true

func _add_tree_of_life() -> void:
	var script := load("res://dlc_mosciska/tree_of_life.gd") as Script
	if script == null:
		push_error("Nie udało się załadować res://dlc_mosciska/tree_of_life.gd")
		return
	var tol := script.new() as Node3D
	tol.name = "DrzewoZycia"
	tol.position = Vector3(CLEARING.x, _hill_height(CLEARING), CLEARING.y)
	add_child(tol)
	print("Drzewo Życia (wierzba bez liści + czerwony laser) przy (%.1f, %.1f)" % [CLEARING.x, CLEARING.y])


func _add_world_map(placements: Array[Dictionary]) -> void:
	var map_script := load("res://dlc_mosciska/world_map.gd") as Script
	if map_script == null:
		push_error("Nie udało się załadować res://dlc_mosciska/world_map.gd")
		return
	var map_ui := map_script.new() as CanvasLayer
	map_ui.call("setup", main_road_points, trail, LODGE_POS, Vector2(674.2, -67.3), CLEARING, MAP_BOUND_MAX_X, MAP_BOUND_MIN_Z, MAP_BOUND_MAX_Z)
	map_ui.call("set_tree_positions", placements)
	map_ui.call("set_barrier", PackedVector2Array(FogBoundary.EDGE))
	add_child(map_ui)
	print("Mapa świata dodana (klawisz M)")


func _start_intro_cutscene() -> void:
	if Array(OS.get_cmdline_user_args()).any(func(arg): return str(arg).begins_with("--shots=")):
		return
	while get_parent() != null and bool(get_parent().get_meta("dlc_loading", false)):
		await get_tree().process_frame
	var cutscene_script := load("res://dlc_mosciska/intro_cutscene.gd") as Script
	if cutscene_script == null:
		push_error("Nie udało się załadować res://dlc_mosciska/intro_cutscene.gd")
		return
	var cutscene := cutscene_script.new() as Node3D
	cutscene.name = "CutscenkaWypadku"
	cutscene.call("setup", main_road_points, street_source)
	add_child(cutscene)
	print("Cutscenka początkowa uruchomiona")


func _add_bend_markers() -> void:
	# Subtle weathered roadside guide posts marking the outer edge of the sharp forest bend.
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.24, 0.22, 0.20)
	post_mat.roughness = 0.90
	var strip_mat := StandardMaterial3D.new()
	strip_mat.albedo_color = Color(0.76, 0.62, 0.22)
	strip_mat.roughness = 0.65
	strip_mat.emission_enabled = true
	strip_mat.emission = Color(0.38, 0.28, 0.08)
	strip_mat.emission_energy_multiplier = 0.35
	var markers: Array[Vector2] = [
		Vector2(656.0, -24.0),
		Vector2(674.0, -42.0),
		Vector2(679.0, -68.0),
		Vector2(688.0, -96.0),
		Vector2(710.0, -118.0),
		Vector2(920.0, -116.0),
		Vector2(945.0, -94.0),
		Vector2(954.0, -62.0),
	]
	for idx in markers.size():
		var m: Vector2 = markers[idx]
		var post := MeshInstance3D.new()
		post.name = "Słupek zakrętu %d" % idx
		var pmesh := BoxMesh.new()
		pmesh.size = Vector3(0.14, 1.15, 0.14)
		post.mesh = pmesh
		post.position = Vector3(m.x, FLOOR_Y + 0.575, m.y)
		post.material_override = post_mat
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(post)
		var band := MeshInstance3D.new()
		band.name = "Odblask słupka %d" % idx
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(0.16, 0.18, 0.16)
		band.mesh = bmesh
		band.position = Vector3(m.x, FLOOR_Y + 0.94, m.y)
		band.material_override = strip_mat
		add_child(band)


func _add_fog() -> void:
	# Heavier eerie volumetric mist blanket across the entire woodland expansion.
	var ambient_mist := FogMaterial.new()
	ambient_mist.albedo = Color(0.50, 0.56, 0.59)
	ambient_mist.density = 0.0175
	ambient_mist.height_falloff = 0.06
	ambient_mist.edge_fade = 0.42
	var canopy_fog := FogVolume.new()
	canopy_fog.name = "Mgła | las atmosfera"
	canopy_fog.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	canopy_fog.size = Vector3(1690.0, 30.0, 640.0)
	canopy_fog.material = ambient_mist
	canopy_fog.position = Vector3(1140.0, 14.0, -125.0)
	add_child(canopy_fog)

	# Dense creeping mist banks along the road from Mościska, lodge, sharp bend & Tree of Life.
	var pockets: Array = [
		[Vector3(280.0, 2.6, -88.0), Vector3(34.0, 6.5, 48.0), 0.068],
		[Vector3(348.0, 2.8, -96.0), Vector3(48.0, 7.5, 56.0), 0.072],
		[Vector3(560.0, 3.2, -200.0), Vector3(72.0, 8.5, 64.0), 0.074],
		# Along the road from Mościska & around the forester's lodge.
		[Vector3(395.0, 3.0, -12.0), Vector3(84.0, 9.0, 68.0), 0.044],
		[Vector3(465.0, 2.8, 2.0), Vector3(72.0, 8.5, 60.0), 0.036],
		[Vector3(535.0, 3.2, -14.0), Vector3(88.0, 9.5, 72.0), 0.052],
		[Vector3(600.0, 3.4, -16.0), Vector3(78.0, 10.0, 68.0), 0.062],
		# Very thick creepy mist pooling around the sharp forest bend.
		[Vector3(655.0, 3.6, -34.0), Vector3(76.0, 11.0, 78.0), 0.072],
		[Vector3(685.0, 3.8, -88.0), Vector3(88.0, 11.5, 84.0), 0.080],
		[Vector3(765.0, 4.0, -124.0), Vector3(104.0, 12.0, 82.0), 0.082],
		[Vector3(875.0, 3.8, -112.0), Vector3(96.0, 11.5, 84.0), 0.076],
		[Vector3(945.0, 3.6, -52.0), Vector3(86.0, 11.0, 84.0), 0.068],
		# Deeper road stretches vanishing into haze.
		[Vector3(1140.0, 3.6, -28.0), Vector3(124.0, 11.5, 96.0), 0.058],
		[Vector3(1380.0, 3.6, -34.0), Vector3(136.0, 11.5, 104.0), 0.060],
		[Vector3(1630.0, 3.8, -40.0), Vector3(144.0, 12.0, 112.0), 0.066],
	]
	for data in pockets:
		var entry: Array = data
		var pocket := FogMaterial.new()
		pocket.albedo = Color(0.36, 0.42, 0.45)
		pocket.density = float(entry[2])
		pocket.height_falloff = 0.11
		pocket.edge_fade = 0.5
		_add_fog_volume("Mgła | kłęby", entry[0] as Vector3, entry[1] as Vector3, pocket)


func _add_fog_boundary() -> void:
	var barrier := FogBoundary.new()
	barrier.name = "BarieraMgly"
	add_child(barrier)

func _add_fog_volume(label: String, at: Vector3, volume_size: Vector3, material: FogMaterial) -> void:
	var fog := FogVolume.new()
	fog.name = label
	fog.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
	fog.size = volume_size
	fog.material = material
	fog.position = at
	add_child(fog)


func _shade(tint: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


func _mesh_with_active_materials(source: MeshInstance3D) -> ArrayMesh:
	var result := source.mesh.duplicate() as ArrayMesh
	for surface in result.get_surface_count():
		var active := source.get_active_material(surface)
		if active:
			result.surface_set_material(surface, active)
	return result
