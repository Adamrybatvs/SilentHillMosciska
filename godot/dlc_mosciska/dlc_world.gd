extends "res://main.gd"

## Świat DLC bez automatycznych spotkań i cyklu syreny.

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
	add_child(preload("res://story/thoughts.gd").new())
	if dlc_mode:
		var director := (load("res://dlc_mosciska/story_director.gd") as Script).new() as Node3D
		director.name = "StoryDirector"
		add_child(director)
		director.call_deferred("setup", player, get_node_or_null("LasDrzewaZycia"))
	var shots := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
	if shots != "":
		await _take_shots(shots)
		get_tree().quit()



