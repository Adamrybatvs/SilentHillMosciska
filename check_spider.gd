# Pictures of the night spiders and the GPU time they cost.
# Run (windowed): Godot_console --path godot --script ../check_spider.gd -- --no-story --out=<folder> [--where=studio,game,cost] [--views=a,b] [--heads=0,1,2] [--light=soft,torch] [--packs=1,4,10]
#   studio  one alone, in soft light and by the player's torch in the dark: whole, close-ups, mouth shut and open, on the face
#   game    the real night: one on the road in the torch beam, one on a wall, the leap at the face
#   cost    frame and GPU time at 2560x1440 with a pack of them near the camera, shown and hidden
extends SceneTree

const SPIDER := "res://characters/spider/spider.gd"
# camera, point looked at, vertical field of view, mouth (0 shut, 1 wide open); it stands in the middle and looks along -Z
const VIEWS := {
	"three": [Vector3(1.25, 0.95, -1.75), Vector3(0.0, 0.20, 0.05), 38.0, 0.2],
	"front": [Vector3(0.0, 0.50, -2.1), Vector3(0.0, 0.25, 0.0), 36.0, 0.5],
	"side": [Vector3(2.2, 0.50, 0.05), Vector3(0.0, 0.22, 0.05), 40.0, 0.2],
	"back": [Vector3(-0.8, 1.35, 1.75), Vector3(0.0, 0.22, 0.15), 38.0, 0.2],
	"top": [Vector3(0.0, 2.6, 0.12), Vector3(0.0, 0.0, 0.10), 40.0, 0.2],
	"body": [Vector3(0.75, 0.75, 0.75), Vector3(0.0, 0.25, 0.25), 38.0, 0.2],
	"leg": [Vector3(0.75, 0.55, -0.75), Vector3(0.42, 0.33, -0.25), 30.0, 0.2],
	"shut": [Vector3(0.12, 0.30, -0.95), Vector3(0.0, 0.20, -0.32), 24.0, 0.0],
	"half": [Vector3(-0.30, 0.30, -0.90), Vector3(0.0, 0.19, -0.32), 25.0, 0.45],
	"open": [Vector3(0.0, 0.22, -0.95), Vector3(0.0, 0.18, -0.32), 25.0, 1.0],
	"openside": [Vector3(0.62, 0.28, -0.62), Vector3(0.0, 0.18, -0.32), 27.0, 1.0],
	"latch": [Vector3(0.0, 0.22, -0.665), Vector3(0.0, 0.22, 0.0), 70.0, 1.0],
	"latchshut": [Vector3(0.0, 0.22, -0.665), Vector3(0.0, 0.22, 0.0), 70.0, 0.22],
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
	cam.near = 0.05
	cam.far = 900.0
	parent.add_child(cam)
	cam.current = true
	return cam


func run() -> void:
	out = arg("out", ProjectSettings.globalize_path("res://../out/spider"))
	DirAccess.make_dir_recursive_absolute(out)
	seed(7)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	root.msaa_3d = Viewport.MSAA_2X
	var where := arg("where", "studio,game,cost").split(",")
	if "studio" in where:
		await studio()
	if "game" in where or "cost" in where:
		await game(where)
	quit()


func studio() -> void:
	root.size = Vector2i(1200, 900)
	var world := Node3D.new()
	root.add_child(world)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 2.0
	we.environment = e
	world.add_child(we)
	var suns: Array[DirectionalLight3D] = []
	for l in [[Vector3(1.6, 2.2, -1.9), 1.15, Color(0.98, 0.98, 1.0), true], [Vector3(-2.2, 1.1, -1.0), 0.45, Color(1.0, 0.80, 0.55), false],
			[Vector3(-0.6, 1.6, 2.0), 0.6, Color(0.9, 0.95, 1.0), false]]:
		var d := DirectionalLight3D.new()
		world.add_child(d)
		d.look_at_from_position(l[0], Vector3.ZERO)
		d.light_energy = l[1]
		d.light_color = l[2]
		d.shadow_enabled = l[3]
		d.directional_shadow_max_distance = 6.0
		suns.append(d)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(12, 12)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.20, 0.19, 0.18)
	ground.material_override = gm
	world.add_child(ground)
	var spider: Node3D = load(SPIDER).new()
	if "variant" in spider:
		spider.variant = 0
	world.add_child(spider)
	spider.visible = true
	var cam := camera(world)
	var torch := SpotLight3D.new()                         # the player's, from atmosphere/fog_town.gd
	torch.position = Vector3(0.18, -0.2, 0.05)
	torch.light_color = Color(1.0, 0.92, 0.78)
	torch.light_energy = 4.5
	torch.spot_range = 28.0
	torch.spot_angle = 26.0
	torch.spot_attenuation = 1.05
	torch.shadow_enabled = true
	cam.add_child(torch)
	await frames(3)
	for light in arg("light", "soft,torch").split(","):
		var soft := light == "soft"
		e.background_color = Color(0.30, 0.29, 0.27) if soft else Color(0.004, 0.005, 0.007)
		e.ambient_light_color = Color(0.80, 0.86, 1.0)
		e.ambient_light_energy = 0.55 if soft else 0.02
		for s in suns:
			s.visible = soft
		torch.visible = not soft
		for h in arg("heads", "0,1,2").split(","):
			if spider.has_method("dress"):
				spider.dress(int(h))
			for v in arg("views", ",".join(VIEWS.keys())).split(","):
				var view: Array = VIEWS[v]
				cam.look_at_from_position(view[0], view[1])
				cam.fov = view[2]
				spider._jaw(view[3])
				var close: bool = v.begins_with("latch")
				spider.parts["glow"].light_energy = 0.225 if close and not soft else 0.0
				spider.parts["head"].rotation = Vector3(0, 0, 0.5 if v in ["three", "front", "side"] else -0.18 if close else 0.0)
				if spider.has_method("palps"):
					spider.palps(view[3])
				await frames(5)
				await save("%s_%s_%s" % [light, h, v])
	world.queue_free()
	await frames(2)


func game(where: PackedStringArray) -> void:
	var g: Node = load("res://main.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	root.size = Vector2i(1600, 900)
	var sp: Node = g.get_node("Spiders")
	while not sp.nav_ok:
		await physics_frame
	var pl: Node = g.player
	pl.place(Vector3(0, 1.65, 11), Vector3(-1, -0.16, 0))
	g.get_node("Atmosphere").set_mode("night")
	await frames(10)
	var pack: Array = sp.spiders + sp.hunters
	for s in pack:
		s.set_active(false)
		s.set_process(false)
	sp.set_process(false)
	g.get_node("Atmosphere").set_flashlight(true)
	if "game" in where:
		for shot in [["road3", 3.0, 0], ["road6", 6.0, 1], ["road10", 10.0, 2]]:
			var s: Node3D = pack[shot[2]]
			s.place_hunter(Vector3(-shot[1], 0.0, 11.3))
			s.global_basis = s._basis(Vector3.UP, Vector3(1, 0, 0.15).normalized())
			if s.has_method("dress"):
				s.dress(shot[2])
			s.t = 3.0
			for i in 40:
				s._pose_lurk(0.03, 5.0)
				await process_frame
			await save("game_" + shot[0])
			s.visible = false
		for i in 3:                                         # the attack itself, frame by frame
			var s: Node3D = pack[10 + i]
			if s.has_method("dress"):
				s.dress(i)
			s.place_hunter(Vector3(-2.2, 0.0, 11.0))
			s.global_basis = s._basis(Vector3.UP, Vector3.RIGHT)
			sp.attacker = s
			s._windup()
			var saved := {}
			while s.state != "gone":
				s._process(1.0 / 60.0)
				sp._process(1.0 / 60.0)
				await process_frame
				var key := ""
				if s.state == "windup" and s.timer < 0.08:
					key = "windup"
				elif s.state == "leap" and s.timer < 0.12:
					key = "leap"
				elif s.state == "latch":
					for at in [1.35, 0.9, 0.5]:
						if s.timer < at and s.timer > at - 0.1:
							key = "latch%d" % int(at * 100)
				if key != "" and not saved.has(key):
					saved[key] = true
					await save("game_attack%d_%s" % [i, key])
			g.get_node("Sanity").madness = 0.0
			await create_timer(2.5).timeout
			pl.place(Vector3(0, 1.65, 11), Vector3(-1, -0.16, 0))
			await frames(20)
	if "cost" in where:
		root.size = Vector2i(2560, 1440)
		g.get_node("Atmosphere").set_flashlight(true)
		var rid := root.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(rid, true)
		for n in Array(arg("packs", "1,4,10").split(",")).map(func(k): return int(k)):
			for i in n:
				var s: Node3D = pack[i]
				s.place_hunter(Vector3(-2.2 - 1.3 * i, 0.0, 11.0 + 1.1 * ((i % 3) - 1)))
				s.global_basis = s._basis(Vector3.UP, Vector3.RIGHT)
			var gpu := {true: 0.0, false: 0.0}
			var whole := {true: [], false: []}
			var prims := {true: 0, false: 0}
			for round in 4:
				for shown in [true, false]:
					for i in n:
						pack[i].visible = shown
					await frames(20)
					for i in 60:
						if shown:
							for j in n:
								pack[j]._pose_lurk(0.016, 5.0)
						var from := Time.get_ticks_usec()
						await process_frame
						whole[shown].append((Time.get_ticks_usec() - from) / 1000.0)
						gpu[shown] += RenderingServer.viewport_get_measured_render_time_gpu(rid) / 240.0
					prims[shown] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			for k in whole:
				whole[k].sort()
			print("COST %d spiders from 2.2 m, 2560x1440: GPU %.2f ms with, %.2f without; frame median %.1f / %.1f, 95th %.1f / %.1f; triangles %d" % [n,
				gpu[true], gpu[false], whole[true][120], whole[false][120], whole[true][228], whole[false][228], prims[true] - prims[false]])
			for i in n:
				pack[i].visible = false
