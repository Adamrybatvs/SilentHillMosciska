# What Pan Awokado costs at night: frame times at 2560x1440 with all the spiders, in turn with him 4 m in front of
# the camera and without him; then a picture of him from there.
# Godot_console --path godot --script ../check_patrol_perf.gd -- --no-story
extends SceneTree


func _initialize():
	run.call_deferred()


func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.size = Vector2i(2560, 1440)
	var game: Node = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 90:
		await process_frame
	var him: Node = game.get_node("AwokadoPatrol")
	var spiders: Node = game.get_node("Spiders")
	while not him.ready_to_walk or not spiders.nav_ok:
		await process_frame
	var player: Node = game.player
	player.place(Vector3(-30.0, 1.75, 11.0), Vector3.RIGHT)
	for m: String in ["fog", "night"]:
		game.get_node("Atmosphere").set_mode(m)
		for i in 60:
			await physics_frame
		var times := {true: [], false: []}
		for turn in 6:
			var here: bool = turn % 2 == 0
			him.set_physics_process(here)
			if here:
				him.place(player.global_position + Vector3(4.0, 0, 0.5))
			else:
				him._vanish()
			for i in 30:
				await process_frame
			for i in 150:
				game.get_node("Sanity").madness = 0.0
				var from := Time.get_ticks_usec()
				await process_frame
				times[here].append((Time.get_ticks_usec() - from) / 1000.0)
		for k: bool in times:
			times[k].sort()
		print("%-5s with him: median %.1f ms, worst of 100 %.1f; without: %.1f ms, %.1f" % [m, times[true][225], times[true][445], times[false][225], times[false][445]])
		him.set_physics_process(true)
		him.place(player.global_position + Vector3(2.2, 0, 0.0))
		him.man.rotation.y = PI / 2
		for i in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("../out/awokado/gra_%s.png" % m)
	print("rendered at ", root.get_texture().get_size())
	quit()
