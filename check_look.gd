# Takes the same set of pictures in day, fog and night and measures the GPU time of each view.
# Run: Godot_console --path godot --script ../check_look.gd -- --shots= --out=<folder> [--modes=day,fog,night] [--views=a,b]
extends SceneTree

const VIEWS := {
	"front": [Vector3(0.3, 1.75, 14.0), Vector3(0.3, 2.6, 0.0), 62.0],
	"street_w": [Vector3(5.5, 1.75, 9.6), Vector3(-40.0, 2.0, 11.0), 62.0],
	"street_e": [Vector3(35.0, 1.75, 11.2), Vector3(75.0, 2.2, 9.0), 62.0],
	"terrace": [Vector3(-29.5, 1.75, 13.2), Vector3(-45.0, 2.8, 0.0), 65.0],
	"stop": [Vector3(-70.2, 1.75, 12.5), Vector3(-95.5, 2.2, 8.0), 65.0],
	"shop": [Vector3(-155.4, 1.75, 12.6), Vector3(-169.7, 1.9, 12.5), 65.0],
	"verge": [Vector3(8.0, 0.9, 12.6), Vector3(3.0, 0.25, 16.5), 60.0],
	"willow": [Vector3(20.0, 1.75, 11.0), Vector3(2.0, 3.0, 19.0), 65.0],
	"asphalt": [Vector3(0.0, 1.5, 10.5), Vector3(-6.0, 0.0, 10.8), 60.0],
	"stone": [Vector3(116.5, 1.75, 11.0), Vector3(128.5, 2.4, 0.0), 65.0],
	"barn": [Vector3(183.1, 1.75, 10.5), Vector3(201.5, 2.5, 18.0), 65.0],
	"wall": [Vector3(3.6, 1.6, 6.6), Vector3(2.2, 1.6, 3.4), 50.0],
}


func _initialize() -> void:
	run.call_deferred()


func arg(name: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.trim_prefix("--" + name + "=")
	return fallback


func run() -> void:
	var out := arg("out", ProjectSettings.globalize_path("res://../out/realizm"))
	DirAccess.make_dir_recursive_absolute(out)
	seed(7)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.size = Vector2i(1600, 900)
	var game: Node = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 20:
		await physics_frame
	var cam := Camera3D.new()
	cam.near = 0.05
	cam.far = 900.0
	game.add_child(cam)
	cam.current = true
	for layer in root.find_children("*", "CanvasLayer", true, false):
		if layer.name != "FilmLook":
			layer.visible = false
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var views := arg("views", ",".join(VIEWS.keys())).split(",")
	for mode in arg("modes", "day,fog,night").split(","):
		game.get_node("Atmosphere").set_mode(mode)
		for v in views:
			cam.look_at_from_position(VIEWS[v][0], VIEWS[v][1])
			cam.fov = VIEWS[v][2]
			for i in 40:
				await process_frame
			var gpu := 0.0
			var cpu := 0.0
			for i in 30:
				await process_frame
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
				cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out.path_join("%s_%s.png" % [mode, v]))
			print("LOOK %s %s gpu=%.1f ms cpu=%.1f ms draws=%d prims=%d vram=%d MB" % [mode, v, gpu / 30.0, cpu / 30.0,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
	quit()
