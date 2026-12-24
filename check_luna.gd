# Pictures of Luna and the GPU time she costs.
# Run (windowed): Godot_console --path godot --script ../check_luna.gd -- --shots= --out=<folder> [--where=studio,game,anim,cost] [--views=a,b]
#   studio  her alone in soft light: like the photograph, profile, back, close-ups
#   game    the real game by day: in the hall behind the front door and on the street in front of the house
#   anim    the real hall, door open: eight moments of her own movements (wag, tilt, look), on one sheet
#   cost    GPU time at 2560x1440 with her shown and hidden, near, at the distance of the steps and from the street with the door shut
extends SceneTree

const LUNA := "res://characters/luna/luna.gd"
# camera, point looked at, vertical field of view; she stands in the middle and looks along +Z
const VIEWS := {
	"photo": [Vector3(0.0, 0.86, 1.32), Vector3(0.0, 0.400, 0.14), 21.0],
	"front": [Vector3(0.0, 0.55, 1.75), Vector3(0.0, 0.27, 0.0), 24.0],
	"three": [Vector3(1.05, 0.62, 1.25), Vector3(0.0, 0.27, 0.0), 24.0],
	"side": [Vector3(1.75, 0.40, 0.0), Vector3(0.0, 0.28, 0.0), 26.0],
	"back": [Vector3(-0.75, 0.70, -1.45), Vector3(0.0, 0.27, 0.0), 25.0],
	"top": [Vector3(0.35, 1.75, 0.60), Vector3(0.0, 0.25, 0.0), 26.0],
	"face": [Vector3(0.10, 0.50, 0.85), Vector3(0.0, 0.44, 0.25), 18.0],
	"turned": [Vector3(0.0, 0.70, 1.30), Vector3(0.0, 0.36, 0.10), 26.0],          # head as far as it goes, both ways
	"turned2": [Vector3(1.0, 0.75, -0.80), Vector3(0.0, 0.36, 0.10), 26.0],
	"skin": [Vector3(1.05, 0.62, 1.25), Vector3(0.0, 0.27, 0.0), 24.0],            # without the coat, to find holes
	"skinback": [Vector3(-0.75, 0.70, -1.45), Vector3(0.0, 0.27, 0.0), 25.0],
	"ears": [Vector3(0.12, 0.52, 1.05), Vector3(0.0, 0.46, 0.22), 20.0],             # thrown up in a jump
	"earsback": [Vector3(-0.55, 0.75, -0.65), Vector3(0.0, 0.47, 0.20), 18.0],
	"earsside": [Vector3(0.95, 0.50, 0.30), Vector3(0.0, 0.46, 0.20), 20.0],
	"faceside": [Vector3(0.80, 0.50, 0.42), Vector3(0.0, 0.44, 0.27), 18.0],
}

var out := ""


func _initialize() -> void:
	run.call_deferred()


func arg(name: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.trim_prefix("--" + name + "=")
	return fallback


func frames(n: int) -> void:
	for i in n:
		await process_frame


func save(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))


func camera(parent: Node) -> Camera3D:
	var cam := Camera3D.new()
	cam.near = 0.02
	cam.far = 900.0
	parent.add_child(cam)
	cam.current = true
	return cam


func run() -> void:
	out = arg("out", ProjectSettings.globalize_path("res://../out/luna"))
	DirAccess.make_dir_recursive_absolute(out)
	seed(7)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	root.size = Vector2i(1100, 1100)
	root.msaa_3d = Viewport.MSAA_2X                     # what the game uses at "Zrównoważona"
	var where := arg("where", "studio,game,anim,cost").split(",")
	if "studio" in where:
		await studio()
	if "game" in where or "anim" in where or "cost" in where:
		await game(where)
	quit()


# ------------------------------------------------------------------ her alone
func studio() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.30, 0.29, 0.27)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.80, 0.86, 1.0)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 2.0
	we.environment = e
	world.add_child(we)
	for l in [[Vector3(1.6, 2.2, 1.9), 1.15, Color(0.98, 0.98, 1.0), true], [Vector3(-2.2, 1.1, 1.0), 0.45, Color(1.0, 0.80, 0.55), false],
			[Vector3(-0.6, 1.6, -2.0), 0.5, Color(0.9, 0.95, 1.0), false]]:
		var d := DirectionalLight3D.new()
		world.add_child(d)
		d.look_at_from_position(l[0], Vector3.ZERO)
		d.light_energy = l[1]
		d.light_color = l[2]
		d.shadow_enabled = l[3]
		d.directional_shadow_max_distance = 5.0
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(8, 8)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.22, 0.20, 0.18)
	ground.material_override = gm
	world.add_child(ground)
	var luna: Node3D = load(LUNA).new()
	world.add_child(luna)
	var cam := camera(world)
	await frames(3)
	luna.set_process(false)
	var todo := arg("views", ",".join(VIEWS.keys())).split(",")
	for v in todo:
		if not VIEWS.has(v):
			continue
		# in the photograph her head is turned a little to her right, leans, and she looks up
		luna.head.rotation = Vector3(-0.15, -0.20, 0.12) if v == "photo" else Vector3.ZERO
		if v.begins_with("turned") or v.begins_with("skin"):
			luna.head.rotation = Vector3(-0.5, 0.7, 0.35) if v in ["turned", "skinback"] else Vector3(0.3, -0.7, -0.35)
			luna.tail.rotation.z = 0.55
		for i in 2:
			luna.ears[i].rotation = Vector3(0, 0, (float(arg("ear", "0.8")) if v.begins_with("ears") else 0.05) * (1.0 if i == 0 else -1.0))
		var coat: Node = luna.find_child("LunaCoat", true, false)
		if coat:
			coat.visible = not v.begins_with("skin")
		if luna.has_method("pose"):
			luna.pose()
		cam.look_at_from_position(VIEWS[v][0], VIEWS[v][1])
		cam.fov = VIEWS[v][2]
		await frames(6)
		await save("studio_" + v)
	world.queue_free()
	await frames(2)


# ------------------------------------------------------------------ in the game
func game(where: PackedStringArray) -> void:
	var g: Node = load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 20:
		await physics_frame
	for layer in root.find_children("*", "CanvasLayer", true, false):
		if layer.name != "FilmLook":
			layer.visible = false
	g.get_node("Atmosphere").set_mode(arg("mode", "day"))
	var door: Node3D = g.get_node("FrontDoor")
	door.swing(1.0, 0.1)
	for who in ["Ewonka"]:
		if g.has_node(who):
			g.get_node(who).visible = false            # she stands on the landing, in the way
	var luna: Node3D = door.luna
	var cam := camera(g)
	root.size = Vector2i(1600, 900)
	await frames(60)
	var at: Vector3 = luna.global_position
	var from := door.global_transform * Vector3(0.05, 1.75, 1.05)     # a grown-up on the steps
	var near := door.global_transform * Vector3(-0.05, 1.30, 0.35)
	if "game" in where:
		cam.look_at_from_position(from, at + Vector3(0, 0.32, 0))
		cam.fov = 42.0
		await frames(90)
		await save("game_hall_steps")
		cam.look_at_from_position(near, at + Vector3(0, 0.36, 0.1))
		cam.fov = 36.0
		await frames(90)
		await save("game_hall_near")
		var keep := luna.global_transform
		luna.excited = false
		luna.global_position = Vector3(0.3, 0.0, 9.0)
		var q := PhysicsRayQueryParameters3D.create(Vector3(0.3, 2.0, 9.0), Vector3(0.3, -2.0, 9.0), 1)
		var hit: Dictionary = luna.get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			luna.global_position.y = hit.position.y
		luna.rotation.y = 0.0
		var p := luna.global_position
		for v in [["front", Vector3(0.35, 0.62, 1.55), 30.0], ["side", Vector3(1.6, 0.55, 0.35), 32.0], ["back", Vector3(-1.0, 0.75, -1.4), 32.0],
				["far", Vector3(1.2, 1.7, 4.5), 40.0]]:
			cam.look_at_from_position(p + v[1], p + Vector3(0, 0.27, 0))
			cam.fov = v[2]
			await frames(90)
			await save("game_day_" + v[0])
		luna.global_transform = keep
	if "anim" in where:
		var sheet := Image.create(400 * 4, 450 * 2, false, Image.FORMAT_RGB8)
		var side := Vector3(0, 0, 0)
		for i in 8:
			luna.excited = i >= 4
			var x := [-0.45, 0.0, 0.45, 0.1][i % 4] as float
			cam.look_at_from_position(door.global_transform * Vector3(x, 1.35, 0.40), at + Vector3(0, 0.33, 0.05))
			cam.fov = 40.0
			luna.next_tilt = 0.0 if i % 2 else 5.0
			await frames(1)
			var stop := Time.get_ticks_msec() + 900
			while Time.get_ticks_msec() < stop:
				await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(800, 450, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(im, Rect2i(200, 0, 400, 450), Vector2i(400 * (i % 4), 450 * (i / 4)))
			print("ANIM %d excited=%s head=%s tail=%s ear=%s" % [i, luna.excited, luna.head.rotation, luna.tail.rotation, luna.ears[0].rotation])
		sheet.save_png(out.path_join("game_anim.png"))
		luna.excited = true
	if "cost" in where:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		root.size = Vector2i(2560, 1440)
		DisplayServer.window_set_position(Vector2i.ZERO)
		root.msaa_3d = Viewport.MSAA_2X
		var rid := root.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(rid, true)
		for spot in [["near", near, 60.0], ["steps", from, 70.0], ["street, door shut", door.global_transform * Vector3(1.0, 1.0, 14.0), 70.0]]:
			if spot[0].ends_with("shut"):
				door.swing(0.0, 0.1)
			cam.look_at_from_position(spot[1], at + Vector3(0, 0.36, 0.1))
			cam.fov = spot[2]
			var sum := {true: 0.0, false: 0.0}
			var prims := {true: 0, false: 0}
			for round in 3:
				for shown in [true, false]:
					luna.visible = shown
					await frames(25)
					for i in 60:
						await process_frame
						sum[shown] += RenderingServer.viewport_get_measured_render_time_gpu(rid) / 180.0
					prims[shown] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			luna.visible = true
			print("COST %s 2560x1440 msaa2x: with %.2f ms, without %.2f ms, Luna %.2f ms, triangles %d" % [spot[0], sum[true], sum[false], sum[true] - sum[false], prims[true] - prims[false]])
