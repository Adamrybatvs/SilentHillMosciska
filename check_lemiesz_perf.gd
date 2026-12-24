# What the team on the pitch costs: frame times at 2560x1440 from three places, in turn with it and without it.
# Godot_console --path godot --script ../check_lemiesz_perf.gd -- --no-story
extends SceneTree

const STANDS := {"3 m": [Vector3(249.4, 1.65, -17.6), Vector3(252.6, 1.1, -16.9)], "9 m": [Vector3(243.5, 1.65, -15.5), Vector3(252.6, 1.0, -16.9)],
	"entrance": [Vector3(227.0, 1.65, 1.5), Vector3(252.6, 1.0, -16.9)]}


func _initialize():
	run.call_deferred()


func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.size = Vector2i(2560, 1440)
	var game: Node = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 120:
		await process_frame
	var player: Node = game.player
	player.set_physics_process(false)
	player.set_process(false)
	var crew: Node3D = game.get_node("Lemiesz").crew
	for place: String in STANDS:
		player.global_position = STANDS[place][0] - Vector3.UP * 1.65
		player.cam.global_position = STANDS[place][0]
		player.cam.look_at(STANDS[place][1])
		var times := {true: [], false: []}
		for turn in 4:                                    # there, gone, there, gone
			crew.visible = turn % 2 == 0
			for i in 40:
				await process_frame
			for i in 150:
				var from := Time.get_ticks_usec()
				await process_frame
				times[crew.visible].append((Time.get_ticks_usec() - from) / 1000.0)
		for k: bool in times:
			times[k].sort()
		var tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		print("%-9s with them: median %.1f ms, worst of 100 %.1f; without: %.1f ms, %.1f; primitives without %d" % [place, times[true][150], times[true][297], times[false][150], times[false][297], tris])
	print("rendered at ", root.get_texture().get_size())
	quit()
