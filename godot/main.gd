## Loads the exported street, rebuilds its materials, sets up sky/sun and the walker.
## Run with   -- --shots=<folder>   to save one PNG per Blender render camera and quit.
extends Node3D

var mats := StreetMaterials.new()
var info: Dictionary
var player: CharacterBody3D
var explicit_start := false
var sun: DirectionalLight3D
var weather_sun_basis: Basis
var env: Environment
var walker: Node3D
var gear: Node                         # bottles, the shop's trade and what helps at night (story/gear.gd)
var dlc_mode := false
# pedestrian loop in Blender ground coordinates: east along our pavement, across the road,
# back west along the far verge (under the willow), across again at the lane mouth
const WALK_LOOP := [Vector2(-8.0, -7.0), Vector2(40.0, -7.0), Vector2(42.0, -10.0), Vector2(44.0, -15.3),
	Vector2(40.0, -15.8), Vector2(10.0, -15.8), Vector2(4.0, -15.85),
	Vector2(-3.0, -15.85), Vector2(-13.0, -15.85), Vector2(-15.0, -15.0), Vector2(-14.0, -10.0), Vector2(-10.6, -7.6)]


func _ready() -> void:
	info = JSON.parse_string(FileAccess.get_file_as_string("res://scene/scene.json"))
	dlc_mode = get_parent() != null and get_parent().name == "DlcMosciska"
	var street := mats.create_street()
	add_child(street)
	if dlc_mode:
		var forest: Node3D = (load("res://dlc_mosciska/forest.gd") as Script).new()
		forest.name = "LasDrzewaZycia"
		add_child(forest)
		forest.build(street)
	var gallery := preload("res://gallery/gallery.gd").new()
	gallery.name = "Gallery"
	add_child(gallery)
	gallery.build(street)
	env = get_node("Oświetlenie").env
	# Keep volumetric fog available for the local forest volumes in the clear weather mode.
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0015
	sun = get_node("Oświetlenie").sun
	var direction := _v3(info["sun"]["direction"]).normalized()
	weather_sun_basis = Basis.looking_at(direction, Vector3.UP if absf(direction.y) < 0.99 else Vector3.FORWARD)
	player = preload("res://player.gd").new()
	player.name = "Player"
	player.fall_respawn_position = Vector3(322.0, 0.5, -8.0) if dlc_mode else Vector3(0.0, 0.5, 7.0)
	player.recover_to_last_safe_position = dlc_mode
	add_child(player)
	var starts := {"--route": "CamTrasa01", "--curve": "CamSklep26", "--bend": "CamSklep13", "--shop": "CamSklep01", "--stop": "CamPrzystanek1", "--drive": "CamZjazd1", "--gate": "CamBrama1", "--playground": "CamWiata10", "--barn": "CamWiata1", "--stone": "CamKamienny1", "--nr12": "CamNr12_1", "--east": "CamWschod1", "--west": "CamZachod1"}
	for c in info["cameras"]:
		player.view_names[c["name"]] = player.viewpoints.size()
		player.viewpoints.append({"gate_fov": c["hfov"] if str(c["name"]).begins_with("CamBrama") or str(c["name"]).begins_with("CamZjazd") or str(c["name"]).begins_with("CamPrzystanek") or str(c["name"]).begins_with("CamSklep") or str(c["name"]).begins_with("CamTrasa") else 0.0, "position": _v3(c["position"]), "forward": _v3(c["forward"])})
	player.place(Vector3(322.0, 1.7, -8.0) if dlc_mode else Vector3(0.0, 1.7, 9.0), Vector3(1, 0, 0) if dlc_mode else Vector3(0, 0, -1))
	if dlc_mode:
		explicit_start = true
	for arg in starts:
		if arg in OS.get_cmdline_user_args():
			player.jump_to_view(starts[arg])
			explicit_start = true
			break
	player.collision_layer = 2                             # keeps the walker's ground ray off the player
	for i in 3:                                            # how many of them come out: characters/spider/spiders.gd
		var stork := preload("res://characters/stork.gd").new()
		stork.name = "Stork" + ("" if i == 0 else str(i + 1))
		stork.which = i
		add_child(stork)
		var centipede := preload("res://characters/centipede.gd").new()
		centipede.name = "Centipede" + ("" if i == 0 else str(i + 1))
		centipede.which = i
		add_child(centipede)
	var boss := preload("res://characters/pyramid_head.gd").new()
	boss.name = "PyramidHead"
	add_child(boss)
	walker = preload("res://npc.gd").new()
	walker.name = "Walker"
	add_child(walker)
	if gallery.gate:
		gallery.start_visits()
	var wind := AudioStreamPlayer.new()
	wind.bus = &"SFX"
	wind.name = "Wind"
	wind.stream = preload("res://audio/wind.wav")
	wind.volume_db = -20.0
	add_child(wind)
	wind.play()
	_make_hud()
	_load_voices()
	gear = preload("res://story/gear.gd").new()
	add_child(gear)
	add_child(preload("res://characters/lemiesz/lemiesz.gd").new())
	add_child(preload("res://characters/awokado/patrol.gd").new())
	add_child(preload("res://story/thoughts.gd").new())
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


## Characters load() a recording the moment they speak, which stopped the game for about 15 ms. Loaded
## here in the background and kept, the same load() finds it in memory (756 files, 30 MB).
var voices: Array[Resource] = []


func _load_voices() -> void:
	var waiting: Array[String] = []
	var folders: Array[String] = ["res://characters", "res://gallery", "res://story"]
	while not folders.is_empty():
		var dir: String = folders.pop_back()
		for d in DirAccess.get_directories_at(dir):
			folders.append(dir.path_join(d))
		for f in ResourceLoader.list_directory(dir):
			if f.get_extension() == "mp3":
				waiting.append(dir.path_join(f))
	while not waiting.is_empty():
		var some := waiting.slice(0, 4)
		waiting = waiting.slice(4)
		for path in some:
			ResourceLoader.load_threaded_request(path)
		for path in some:
			while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				await get_tree().process_frame
			voices.append(ResourceLoader.load_threaded_get(path))


func _v3(a) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _make_hud() -> void:
	var lbl := Label.new()
	lbl.name = "Controls"
	lbl.text = "WASD - ruch   Shift - bieg   Spacja - skok   E - akcja   Tab - reklamówka   F - latanie   N - mgła   T - noc   Q - latarka   F11 - pełny ekran   Esc - menu"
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
