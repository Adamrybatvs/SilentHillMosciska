# Godot_console --path godot --script ../check_grzes.gd -- --shots= --no-story
extends SceneTree


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var game := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	var monument := game.get_node("PomnikGrzesia") as StaticBody3D
	var player := game.get_node("Player") as CharacterBody3D
	root.canvas_cull_mask = 0
	for i in 8:
		await physics_frame
	var space := monument.get_world_3d().direct_space_state
	var wicks := monument.find_children("Wick*", "Node3D", true, false)
	var ok := wicks.size() == 8
	# All parts above the wreaths, including the bottle and crown, must be marble.
	for part in monument.find_children("*", "MeshInstance3D", true, false):
		if part.name not in [&"Grzegorz", &"Portrait"]:
			continue
		for i in part.mesh.get_surface_count():
			var source: StandardMaterial3D = part.mesh.surface_get_material(i)
			var verts: PackedVector3Array = part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for point in verts:
				if point.y > 1.8 or source.resource_name == "MarblePlaque":
					ok = ok and source.metallic == 0.0 and part.get_active_material(i) is ShaderMaterial
					break
	for wick in wicks:
		ok = ok and wick.get_child_count() == 1
	var crown := PhysicsRayQueryParameters3D.create(monument.to_global(Vector3(0, 3.95, 1)),
		monument.to_global(Vector3(0, 3.95, -1)), 1)
	ok = ok and space.intersect_ray(crown).get("collider") == monument
	for x in [-1.35, 0, 1.35]:
		var ray := PhysicsRayQueryParameters3D.create(monument.to_global(Vector3(x, 1, 2)),
			monument.to_global(Vector3(x, 1, -1)), 1)
		ok = ok and space.intersect_ray(ray).get("collider") == monument
	var gap := PhysicsRayQueryParameters3D.create(Vector3(-84.5, 1, 17), Vector3(-84.5, 1, 23), 1)
	ok = ok and space.intersect_ray(gap).is_empty()
	print("Pomnik Grzesia: marble, ", wicks.size(), " candles, collision and passage ", "OK" if ok else "FAILED")
	if "--shots=" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		var out := ProjectSettings.globalize_path("res://../out/godot")
		DirAccess.make_dir_recursive_absolute(out)
		player.flying = true
		player.set_process_unhandled_input(false)
		player.set_physics_process(false)
		for shot in [["stop", Vector3(-87.9, 1.7, 19.85), 2.0, 50.0],
				["day", monument.to_global(Vector3(0, 1.7, 6.05)), 1.94, 49.0],
				["bust", monument.to_global(Vector3(-0.5, 3.17, 2.87)), 3.17, 43.0],
				["face", monument.to_global(Vector3(0.25, 3.49, 2.05)), 3.56, 38.0],
				["side", monument.to_global(Vector3(1.86, 3.4, 1.35)), 3.53, 38.0],
				["night", monument.to_global(Vector3(0.5, 1.7, 6.05)), 1.94, 49.0]]:
			if shot[0] == "night":
				game.get_node("Atmosphere").set_mode("night")
				game.get_node("Atmosphere").set_flashlight(false)
			player.place(shot[1], monument.to_global(Vector3(0, shot[2], 0)) - shot[1])
			player.cam.fov = shot[3]
			for i in 10:
				await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out + "/grzes_" + shot[0] + ".png")
	quit(0 if ok else 1)
