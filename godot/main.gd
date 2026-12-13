## Loads the exported street, rebuilds its materials, sets up sky/sun and the walker.
## Run with   -- --shots=<folder>   to save one PNG per Blender render camera and quit.
extends Node3D

const SCENE := "res://scene/street.glb"

var mats := StreetMaterials.new()
var info: Dictionary
var player: CharacterBody3D
var sun: DirectionalLight3D
var env: Environment
var walker: Node3D
# pedestrian loop in Blender ground coordinates: east along our pavement, across the road,
# back west along the far verge (under the willow), across again at the lane mouth
const WALK_LOOP := [Vector2(-8.0, -7.0), Vector2(40.0, -7.0), Vector2(42.0, -10.0), Vector2(44.0, -15.5),
	Vector2(40.0, -17.25), Vector2(10.0, -17.25), Vector2(4.0, -15.85),
	Vector2(-3.0, -15.85), Vector2(-14.0, -17.6), Vector2(-16.0, -15.5), Vector2(-14.0, -10.0), Vector2(-10.6, -7.6)]


func _ready() -> void:
	info = JSON.parse_string(FileAccess.get_file_as_string("res://scene/scene.json"))
	mats.build(JSON.parse_string(FileAccess.get_file_as_string("res://scene/materials.json")))
	var street: Node3D = load(SCENE).instantiate()
	add_child(street)
	var touched := mats.apply(street)
	for mi in touched:
		var ks: Array = mats.surface_kinds(mi)
		if "foliage" in ks:
			# grass blades: no shadows (cheap); bushes and trees keep them
			if mi.name.begins_with("Grass") or mi.name in ["Edge tufts", "Clipped garden", "Track margin", "Field margin"]:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		if "wire_mesh" in ks:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.name not in ["Loose aggregate and gravel heap", "Rutted verge", "Loose stones east", "Loose stones field", "Road seam", "RoadPatches"]:
			mi.create_trimesh_collision()
	_make_environment()
	_make_sun()
	player = preload("res://player.gd").new()
	player.name = "Player"
	player.krzychu = $Krzychu
	add_child(player)
	var starts := {"--bend": "CamSklep13", "--shop": "CamSklep01", "--stop": "CamPrzystanek1", "--drive": "CamZjazd1", "--gate": "CamBrama1", "--playground": "CamWiata10", "--barn": "CamWiata1", "--stone": "CamKamienny1", "--nr12": "CamNr12_1", "--east": "CamWschod1", "--west": "CamZachod1"}
	for c in info["cameras"]:
		player.view_names[c["name"]] = player.viewpoints.size()
		player.viewpoints.append({"gate_fov": c["hfov"] if str(c["name"]).begins_with("CamBrama") or str(c["name"]).begins_with("CamZjazd") or str(c["name"]).begins_with("CamPrzystanek") or str(c["name"]).begins_with("CamSklep") else 0.0, "position": _v3(c["position"]), "forward": _v3(c["forward"])})
	player.place(Vector3(0.0, 1.7, 9.0), Vector3(0, 0, -1))
	for arg in starts:
		if arg in OS.get_cmdline_user_args():
			player.jump_to_view(starts[arg])
			break
	player.collision_layer = 2                             # keeps the walker's ground ray off the player
	walker = preload("res://npc.gd").new()
	walker.name = "Walker"
	add_child(walker)
	var wind := AudioStreamPlayer.new()
	wind.bus = &"SFX"
	wind.name = "Wind"
	wind.stream = preload("res://audio/wind.wav")
	wind.volume_db = -20.0
	add_child(wind)
	wind.play()
	_make_hud()
	if preload("res://story/outbreak.gd").wanted():
		var story: Node = preload("res://story/outbreak.gd").new()
		story.name = "Outbreak"
		add_child(story)
	var shots := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
	if shots != "":
		await _take_shots(shots)
		get_tree().quit()


func _v3(a) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _make_environment() -> void:
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = preload("res://shaders/cloudy_sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_REALTIME          # clouds drift, so the ambient follows them
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.ssil_enabled = true
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 80.0
	env.fog_depth_end = 600.0
	env.fog_light_color = Color(0.76, 0.80, 0.86)
	env.fog_density = 0.6
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _make_sun() -> void:
	sun = DirectionalLight3D.new()
	var d: Vector3 = _v3(info["sun"]["direction"]).normalized()
	var up := Vector3.UP if absf(d.y) < 0.99 else Vector3.FORWARD
	sun.basis = Basis.looking_at(d, up)
	sun.light_energy = 1.6
	sun.light_color = Color(1.0, 0.97, 0.92)
	sun.light_angular_distance = info["sun"]["angle_deg"]
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 90.0
	sun.shadow_blur = 1.0
	add_child(sun)


func _make_hud() -> void:
	var lbl := Label.new()
	lbl.text = "WASD - ruch   Shift - bieg   Spacja - skok   F - latanie   K - Krzychu   N - mgła   T - noc   Q - latarka   F11 - pełny ekran   Esc - menu\nM - Mościska   E - wschód   G - 12   H - kamienny   J - zakręt   L - wiata   B - brama   Z - zjazd   P - przystanek   R - sklep   Y - łuk   1-0 / Tab - ujęcia"
	lbl.position = Vector2(12, 8)
	lbl.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	var layer := CanvasLayer.new()
	layer.name = "Hud"
	layer.add_child(lbl)
	add_child(layer)


func _take_shots(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	$Hud.visible = false
	for c in info["cameras"]:
		var vp := SubViewport.new()
		vp.size = Vector2i(c["size"][0], c["size"][1])
		vp.msaa_3d = Viewport.MSAA_4X
		vp.positional_shadow_atlas_size = 2048
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var cam := Camera3D.new()
		cam.keep_aspect = Camera3D.KEEP_WIDTH
		cam.fov = c["hfov"]
		cam.near = 0.05
		cam.far = 900.0
		vp.add_child(cam)
		add_child(vp)
		var pos := _v3(c["position"])
		cam.look_at_from_position(pos, pos + _v3(c["forward"]), _v3(c["up"]))
		cam.current = true
		for i in 30:
			await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		var path: String = folder.path_join("godot_" + c["name"] + ".png")
		img.save_png(path)
		print("SHOT ", path)
		vp.queue_free()
		await get_tree().process_frame
	# extra views for checking: the walker from the front, and the clouds
	var wf: Vector3 = -walker.global_basis.z
	var wpos: Vector3 = walker.global_position
	var extra := [
		{"name": "Krzychu", "pos": $Krzychu.global_position + Vector3(0, 1.48, 2.45), "look": $Krzychu.global_position + Vector3(0, .94, 0), "fov": 44.0},
		{"name": "KrzychuPortrait", "pos": $Krzychu.global_position + Vector3(.13, 1.58, 1.15), "look": $Krzychu.global_position + Vector3(0, 1.45, 0), "fov": 39.0},
		{"name": "Walker", "pos": wpos + wf * 4.0 + Vector3(0, 1.5, 0), "look": wpos + Vector3(0, 1.0, 0), "fov": 40.0},
		{"name": "Sky", "pos": Vector3(0, 1.7, 9.0), "look": Vector3(-30, 25, 40), "fov": 75.0}]
	for e in extra:
		var vp2 := SubViewport.new()
		vp2.size = Vector2i(1280, 720)
		vp2.msaa_3d = Viewport.MSAA_4X
		vp2.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var cam2 := Camera3D.new()
		cam2.fov = e["fov"]
		vp2.add_child(cam2)
		add_child(vp2)
		cam2.look_at_from_position(e["pos"], e["look"], Vector3.UP)
		cam2.current = true
		for i in 20:
			await RenderingServer.frame_post_draw
		var p2: String = folder.path_join("godot_" + e["name"] + ".png")
		vp2.get_texture().get_image().save_png(p2)
		print("SHOT ", p2)
		vp2.queue_free()
		await get_tree().process_frame


