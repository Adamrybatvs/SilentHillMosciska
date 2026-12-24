# Luna's walks (characters/luna/luna.gd).
# Run: Godot_console --path godot --script ../check_luna_walk.gd -- --shots= --no-story --part=strip --out=<folder> [--rows=walk,trot,...]
#      Godot_console --headless --fixed-fps 60 --path godot --script ../check_luna_walk.gd -- --shots= --no-story --part=trip|rules
#   strip  her movements one by one from the side, eight moments in a row
#   trip   the real game: out with Ewonka, playing, in with her again; nobody goes through anything
#   rules  fog and night (she is at home), the player in her way, left outside, the first minute of the game
#   pingo  (without --shots=) Marianna and Pingo on the same steps: five times out and in, each time she is somewhere else
#   meet   (windowed, without --shots=) pictures of such a meeting
#   perf   (windowed, without --fixed-fps) what she costs out there at 2560x1440 and whether a trip through the door stutters
#   film   pictures of the way out and of her games in front of the house
extends SceneTree

const ROWS := ["walk", "trot", "run", "hop", "leap", "bow", "sniff", "sit"]
var out := ""
var failed: Array[String] = []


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


func check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok    " if ok else "FAILED", what])
	if not ok:
		failed.append(what)


func run() -> void:
	out = arg("out", "../out/luna")
	seed(int(arg("seed", "7")))
	match arg("part", "strip"):
		"strip":
			await strip()
		"trip":
			await trip()
		"rules":
			await rules()
		"film":
			await film()
		"perf":
			await perf()
		"pingo":
			await with_pingo()
		"meet":
			await meet()
	print("RESULT ", "all right" if failed.is_empty() else "FAILED: " + ", ".join(failed))
	quit(0 if failed.is_empty() else 1)


# ------------------------------------------------------------------ her movements from the side
func strip() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.42, 0.44, 0.46)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.86, 1.0)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	world.add_child(sun)
	sun.look_at_from_position(Vector3(0.8, 2.2, 1.9), Vector3.ZERO)
	sun.shadow_enabled = true
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.30, 0.29, 0.27)
	ground.material_override = gm
	world.add_child(ground)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	cam.fov = 26.0
	var luna: Node3D = load("res://characters/luna/luna.gd").new()
	world.add_child(luna)
	luna.set_process(false)
	root.size = Vector2i(480, 360)
	await frames(3)
	var rows := arg("rows", ",".join(ROWS)).split(",")
	var sheet := Image.create(480 * 8, 360 * rows.size(), false, Image.FORMAT_RGB8)
	var dt := 1.0 / 60.0
	for r in rows.size():
		luna.state = "out"
		luna.plan.clear()
		luna.step_time = 0.0
		luna._place(Vector3(-4.0, 0, 7.0), PI / 2)
		luna.sit = 0.0
		var every := 4
		var before := 70
		match rows[r]:
			"walk":
				luna.plan = [{"do": "go", "to": Vector3(5, 0, 7), "pace": 0.55}]
				every = 5
			"trot":
				luna.plan = [{"do": "go", "to": Vector3(5, 0, 7), "pace": 1.3}]
				every = 3
			"run":
				luna.plan = [{"do": "go", "to": Vector3(5, 0, 7), "pace": 3.0, "leapt": true}]
				every = 3
			"hop":
				luna.plan = [{"do": "hop", "n": 5, "high": 0.22, "rear": 0.35, "face": Vector3(9, 0, 7)}]
				before = 0
			"leap":
				luna.plan = [{"do": "go", "to": Vector3(-1.5, 0, 7), "pace": 2.6, "leapt": true}, {"do": "leap", "to": Vector3(-0.4, 0, 7), "apex": 0.22}, {"do": "go", "to": Vector3(4, 0, 7), "pace": 2.4, "leapt": true}]
				before = 62
			"bow":
				luna.plan = [{"do": "bow", "time": 1.2, "face": Vector3(9, 0, 7)}]
				before = 0
				every = 8
			"sniff":
				luna.plan = [{"do": "sniff", "time": 3.0}]
				before = 20
				every = 14
			"sit":
				luna.plan = [{"do": "sit", "time": 3.0, "face": Vector3(9, 0, 7)}]
				before = 0
				every = 8
		for i in before:
			luna._process(dt)
		for n in 8:
			for i in every:
				luna._process(dt)
			var x: float = luna.global_position.x
			cam.look_at_from_position(Vector3(x, 0.45, 9.1), Vector3(x + 0.03, 0.29, 7.0))
			await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(480, 360, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(im, Rect2i(0, 0, 480, 360), Vector2i(480 * n, 360 * r))
		print("STRIP %s speed %.2f at %s" % [rows[r], luna.speed, luna.global_position])
	sheet.resize(1920, 180 * rows.size(), Image.INTERPOLATE_LANCZOS)
	sheet.save_png(out.path_join("strip.png"))


# ------------------------------------------------------------------ in the real game
var game: Node
var luna: Node3D
var ewonka: Node3D
var door: Node3D
var player: Node3D
var cam: Camera3D
var solid := {}                                  # what she went through -> frames
var seen := {}                                   # what she did -> times
var near_her := 9.0
var near_her_when := ""
var near_player := 9.0
var in_leaf := 0
var under := 0.0
var last_state := ""
var clock := 0.0
var had_plan := ""


func open_game() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 20:
		await physics_frame
	for layer in root.find_children("*", "CanvasLayer", true, false):
		if layer.name != "FilmLook":
			layer.visible = false
	game.get_node("Atmosphere").set_mode("day")
	door = game.get_node("FrontDoor")
	luna = door.luna
	ewonka = game.get_node("Ewonka")
	player = game.get_node("Player")
	player.set_physics_process(false)
	player.set_process(false)
	player.global_position = Vector3(3.0, 0.9, 14.0)
	cam = Camera3D.new()
	game.add_child(cam)
	cam.current = true
	cam.look_at_from_position(Vector3(1.0, 2.4, 13.5), Vector3(0, 0.6, 5.5))
	await frames(5)
	var pictures := Array(OS.get_cmdline_user_args()).any(func(x): return x.begins_with("--shots="))
	check(luna.allowed != pictures and (luna.state == "out") != pictures, "she stays in for pictures and is out in the game (%s)" % luna.state)
	luna.allowed = true


## One frame of watching her.
func watch() -> void:
	await process_frame
	var dt := root.get_process_delta_time()
	clock += dt
	if arg("trace", "") == "called" and luna.state == "called" and fmod(clock, 0.5) < dt:
		print("CALLED %.1f Ewonka %s %.1f, at %s v %.2f dodge %.2f crowd %s passing %d last %s plan %s" % [clock, ewonka.state, ewonka.state_time, luna.global_position.snappedf(0.01), luna.speed, luna.dodge, luna.crowded, luna.passing, luna.last_did, luna.plan.slice(0, 2)])
	if luna.state != last_state:
		print("%7.1f s  Luna: %s   (Ewonka: %s, door %.2f, at %s)" % [clock, luna.state, ewonka.state, door.angle, luna.global_position.snapped(Vector3.ONE * 0.01)])
		last_state = luna.state
	var what: String = "jump" if not luna.jump.is_empty() else ("" if luna.plan.is_empty() else str(luna.plan[0]["do"]))
	if what != had_plan:
		had_plan = what
		seen[what] = seen.get(what, 0) + 1
	var p := luna.global_position
	if ewonka.visible:
		var far := Vector2(p.x - ewonka.position.x, p.z - ewonka.position.z).length()
		if far < near_her:
			near_her = far
			near_her_when = "%.1f s, Ewonka %s %s, Luna %s %s doing %s" % [clock, ewonka.state, ewonka.position.snappedf(0.01), luna.state, p.snappedf(0.01), what]
	near_player = minf(near_player, Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length())
	if p.z > 2.75 and p.z < 3.25 and door.angle > -1.0:
		in_leaf += 1
	if p.z > 3.45:                                # the hall has no collision of its own
		var space := luna.get_world_3d().direct_space_state
		for at in [Vector3(0, 0.30, 0.13), Vector3(0, 0.30, -0.13)]:
			var q := PhysicsShapeQueryParameters3D.new()
			var ball := SphereShape3D.new()
			ball.radius = 0.055
			q.shape = ball
			q.exclude = [ewonka.get_rid()]
			q.transform.origin = luna.global_transform * at
			for hit in space.intersect_shape(q, 2):
				var n := str(hit["collider"].get_path()).get_slice("/", 3) + "/" + str(hit["collider"].name)
				solid[n] = solid.get(n, 0) + 1
				if solid[n] % 120 == 1:
					print("%7.1f s  in %s (%s, at %s) at %s doing %s, speed %.2f" % [clock, hit["collider"].get_path(), hit["collider"].get_class(),
							hit["collider"].global_position.snapped(Vector3.ONE * 0.01), p.snapped(Vector3.ONE * 0.01), what, luna.speed])
	for k in luna.paws:
		if luna.air == 0.0 and luna.paws[k].swing >= 1.0:
			under = maxf(under, absf(luna.paws[k].place.y - luna._ground(luna.paws[k].place)))


func until(ok: Callable, seconds: float) -> bool:
	var stop := clock + seconds
	while clock < stop:
		if ok.call():
			return true
		await watch()
	return false


func trip() -> void:
	await open_game()
	ewonka.out_left = 45.0
	ewonka.mutter_left = INF
	await watch()
	check(luna.state == "out", "the game begins with her outside, next to Ewonka")
	check(await until(func(): return ewonka.state == "turn_in", 70.0), "Ewonka goes in after a while")
	for round in 2:
		check(await until(func(): return luna.state == "home", 14.0), "Luna comes and is in the hall")
		check(ewonka.state == "open_in", "in before Ewonka, who holds the door")
		check(await until(func(): return ewonka.state == "inside", 10.0), "Ewonka follows")
		check(await until(func(): return door.angle > -0.01, 4.0), "the door shuts")
		check(luna.state == "home", "Luna stays in")
		check(await until(func(): return luna.state == "out", 40.0), "Luna shoots out with the opening door")
		check(ewonka.state == "open_out", "before Ewonka")
		check(await until(func(): return ewonka.state == "out" and door.angle > -0.01, 14.0), "Ewonka is out, the door is shut")
		ewonka.out_left = 60.0 if round == 0 else INF
		await until(func(): return ewonka.state == "turn_in", 75.0 if round == 0 else 45.0)
	print("DID ", seen)
	check(solid.is_empty(), "she goes through nothing solid %s" % solid)
	check(in_leaf == 0, "never in the way of the closing leaf (%d frames)" % in_leaf)
	check(near_her > 0.24, "never through Ewonka (%.2f m: %s)" % [near_her, near_her_when])
	check(under < 0.05, "paws on the ground (%.3f m)" % under)
	check(seen.get("jump", 0) > 12, "she jumps (%d times)" % seen.get("jump", 0))


func rules() -> void:
	await open_game()
	ewonka.out_left = INF
	ewonka.mutter_left = INF
	await until(func(): return false, 3.0)
	# the player comes by
	player.global_position = Vector3(0.6, 0.9, 7.2)
	cam.look_at_from_position(Vector3(0.6, 1.7, 7.2), Vector3(0, 0.6, 5.0))
	luna.hello_left = 0.0
	check(await until(func(): return luna.last_did == "hello", 60.0), "she greets the player")
	near_player = 9.0
	await until(func(): return false, 9.0)
	check(near_player > 0.45 and near_player < 1.5, "close, but not into the legs (%.2f m)" % near_player)
	# fog while the player looks on
	cam.look_at_from_position(Vector3(0.6, 1.7, 8.6), Vector3(0, 0.6, 5.0))
	player.global_position = Vector3(0.6, 0.9, 8.6)
	game.get_node("Atmosphere").set_mode("fog")
	check(await until(func(): return luna.state == "alone", 1.0), "fog: she wants in")
	check(await until(func(): return luna.state == "home", 25.0), "and is let in")
	check(await until(func(): return door.angle > -0.01, 4.0), "the door is shut behind her")
	await until(func(): return false, 6.0)
	check(luna.state == "home", "stays in as long as the fog lasts")
	# day again, nobody looks
	cam.look_at_from_position(Vector3(-60, 1.7, 9.0), Vector3(-80, 1.7, 9.0))
	game.get_node("Atmosphere").set_mode("day")
	check(await until(func(): return luna.state == "out", 9.0), "day and nobody looks: she is outside again")
	# night and nobody looks
	game.get_node("Atmosphere").set_mode("night")
	check(await until(func(): return luna.state == "home", 2.0), "night: home at once")
	await until(func(): return false, 6.0)
	check(luna.state == "home", "and stays there")
	game.get_node("Atmosphere").set_mode("day")
	await until(func(): return luna.state == "out", 9.0)
	# the player blocks the steps when Ewonka calls
	cam.look_at_from_position(Vector3(1.0, 2.4, 13.5), Vector3(0, 0.6, 5.5))
	player.global_position = Vector3(-0.35, 0.9, 5.35)
	await until(func(): return luna.global_position.z > 6.3, 60.0)
	ewonka.out_left = 0.0
	ewonka.clock = 0.0
	ewonka.wait = 3.0
	check(await until(func(): return ewonka.state == "inside", 25.0), "the player in the way: Ewonka does not wait for ever")
	print("Luna is ", luna.state, " at ", luna.global_position)
	player.global_position = Vector3(3.0, 0.9, 14.0)
	check(await until(func(): return ewonka.state == "out" and door.angle > -0.01, 50.0), "Ewonka comes out again")
	ewonka.out_left = 5.0
	check(await until(func(): return ewonka.state == "inside" and luna.state == "home", 60.0), "and the next time both are in")
	check(solid.is_empty(), "she goes through nothing solid %s" % solid)


var sheet: Image
var shot := 0


func snap() -> void:
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.resize(640, 360, Image.INTERPOLATE_LANCZOS)
	sheet.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(640 * (shot % 4), 360 * (shot / 4)))
	shot += 1


func film() -> void:
	root.size = Vector2i(1280, 720)
	await open_game()
	sheet = Image.create(640 * 4, 360 * 3, false, Image.FORMAT_RGB8)
	ewonka.mutter_left = INF
	player.global_position = Vector3(9.0, 0.9, 20.0)
	if arg("reel", "door") == "door":              # in with Ewonka and out again
		ewonka.out_left = 0.5
		cam.fov = 40.0
		cam.look_at_from_position(Vector3(0.75, 1.45, 7.7), Vector3(-0.15, 0.75, 3.9))
		await until(func(): return luna.state == "called" and luna.global_position.z < 5.1 and not luna.jump.is_empty() and luna.jump["t"] > 0.1, 30.0)
		await snap()
		await until(func(): return luna.global_position.z < 4.0, 9.0)
		await snap()
		await until(func(): return ewonka.state == "open_in" and door.angle < -1.4, 20.0)
		await snap()
		await until(func(): return ewonka.state == "walk_in", 20.0)
		await snap()
		await until(func(): return ewonka.state == "inside", 20.0)
		ewonka.in_time = 2.0
		await until(func(): return luna.state == "out", 20.0)
		for i in 8:
			await snap()
			await until(func(): return false, 0.15)
	else:                                          # her games, from close by
		ewonka.out_left = INF
		cam.fov = 30.0
		var last := -9.0
		var stop := clock + 70.0
		var got := {}
		while shot < 12 and clock < stop:
			await watch()
			var p := luna.global_position
			cam.look_at_from_position(Vector3(p.x * 0.8 + 0.5, 0.95, maxf(p.z + 2.2, 7.9)), p + Vector3(0, 0.28, 0))
			var kind := ""
			if not luna.jump.is_empty() and luna.jump["t"] > luna.jump["T"] * 0.35:
				kind = "leap" if luna.jump["far"] > 0.5 else "hop"
			elif luna.jump.is_empty() and luna.run > 0.9:
				kind = "run"
			elif luna.jump.is_empty() and luna.trot > 0.9 and luna.run == 0.0:
				kind = "trot"
			elif luna.bow > 0.9:
				kind = "bow"
			elif luna.sit > 0.95:
				kind = "sit"
			elif luna.sniff > 0.9:
				kind = "sniff"
			if kind != "" and got.get(kind, 0) < (3 if kind in ["hop", "leap"] else 2) and clock - last > 0.4:
				last = clock
				got[kind] = got.get(kind, 0) + 1
				print("SHOT %d %s" % [shot, kind])
				await snap()
	sheet.save_png(out.path_join("film_%s.png" % arg("reel", "door")))


func perf() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	root.size = Vector2i(2560, 1440)
	DisplayServer.window_set_position(Vector2i.ZERO)
	await open_game()
	root.msaa_3d = Viewport.MSAA_2X
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	ewonka.mutter_left = INF
	ewonka.out_left = INF
	luna.hello_left = INF
	cam.fov = 70.0
	await frames(90)
	for spot in [["2.2 m from her", 2.2], ["6 m from her", 6.0]] if arg("trip", "") == "" else []:
		var gpu := {true: 0.0, false: 0.0}
		var n := {true: 0, false: 0}
		for round in 5:
			for shown in [true, false]:
				luna.visible = shown
				for i in 85:
					var p := luna.global_position
					cam.look_at_from_position(Vector3(p.x, 1.7, p.z + spot[1]), p + Vector3(0, 0.3, 0))
					await process_frame
					if i >= 25:
						gpu[shown] += RenderingServer.viewport_get_measured_render_time_gpu(rid)
						n[shown] += 1
		luna.visible = true
		var a: float = gpu[true] / n[true]
		var b: float = gpu[false] / n[false]
		print("PERF %s: GPU with %.2f ms, without %.2f ms, Luna %.2f ms" % [spot[0], a, b, a - b])
	# what her script takes
	luna.set_process(false)
	var spent := 0
	var worst := 0
	for i in 400:
		await process_frame
		var t0 := Time.get_ticks_usec()
		luna._process(1.0 / 60.0)
		var took := Time.get_ticks_usec() - t0
		spent += took
		worst = maxi(worst, took)
	luna.set_process(true)
	print("PERF her script: %.3f ms a frame, at most %.3f ms" % [spent / 400000.0, worst / 1000.0])
	# in through the door and out again, every frame timed
	cam.look_at_from_position(Vector3(0.75, 1.6, 7.7), Vector3(-0.15, 0.75, 3.9))
	await frames(60)
	ewonka.out_left = 0.2
	var times: Array[float] = []
	var before := Time.get_ticks_usec()
	var stop := before + 32000000
	var was_in := false
	while Time.get_ticks_usec() < stop and not (was_in and ewonka.state == "out"):
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - before) / 1000.0)
		if times[-1] > 20.0:
			print("SLOW %.1f ms  Ewonka %s %.2f s, Luna %s" % [times[-1], ewonka.state, ewonka.state_time, luna.state])
		before = now
		if ewonka.state == "inside" and not was_in:
			was_in = true
			ewonka.in_time = 2.0
	var sorted := times.duplicate()
	sorted.sort()
	print("PERF trip: %d frames, middle %.1f ms, 99%% under %.1f ms, longest %.1f ms" % [times.size(), sorted[times.size() / 2], sorted[int(times.size() * 0.99)], sorted[-1]])
	check(was_in and luna.state == "out", "the trip was complete")


# ------------------------------------------------------------------ Marianna and Pingo on the same steps
var marysia: Node3D
var walk: Node
var gap := {"Pingo": INF, "Marianna": INF}
var gap_when := {}


func watch_them() -> void:
	await watch()
	if walk.state == "off":
		return
	var here := [luna.global_transform * Vector3(0, 0, 0.16), luna.global_transform * Vector3(0, 0, -0.14)]
	var pingo: Node3D = walk.pingo
	for at: Vector3 in here:
		for q: Array in [["Pingo", pingo.global_transform * Vector3(0, 0, 0.16)], ["Pingo", pingo.global_transform * Vector3(0, 0, -0.16)], ["Marianna", marysia.global_position]]:
			var d := Vector2(at.x - q[1].x, at.z - q[1].z).length()      # seen from above: not over him either
			if arg("trace", "") != "" and d < 0.34 and fmod(clock, 0.1) < 0.017:
				print("TRACE %.2f %s d %.2f luna %s v %.2f dodge %.2f crowd %s jump %s plan %s; %s at %s v %s" % [clock, luna.state, d, luna.global_position.snappedf(0.01), luna.speed, luna.dodge, luna.crowded,
						"" if luna.jump.is_empty() else "%s-%s t %.2f" % [luna.jump["a"].snappedf(0.01), luna.jump["b"].snappedf(0.01), luna.jump["t"]], "" if luna.plan.is_empty() else str(luna.plan[0]), q[0], q[1].snappedf(0.01), luna.folk.get(pingo.body)])
			if d < gap[q[0]]:
				gap[q[0]] = d
				gap_when[q[0]] = "%.1f s %s: Luna %s %s %s, %s %s" % [clock, walk.state, luna.state, "in the air" if not luna.jump.is_empty() else "", luna.global_position.snappedf(0.01), q[0], q[1].snappedf(0.01)]


func until2(ok: Callable, seconds: float) -> bool:
	var stop := clock + seconds
	while clock < stop:
		if ok.call():
			return true
		await watch_them()
	return false


func rest_on_top() -> void:
	luna.plan = luna._way(Vector3(-0.44, 0, 3.55), 2.0)
	luna.plan.append({"do": "sit", "time": 30.0, "face": Vector3(0, 0, 9)})
	luna.last_did = "rest"


func with_pingo() -> void:
	await open_game()
	marysia = game.get_node("Marysia")
	walk = marysia.dog_walk
	ewonka.out_left = INF
	ewonka.mutter_left = INF
	for round in int(arg("rounds", "5")):
		game.get_node("Atmosphere").set_mode("day")
		await until2(func(): return ewonka.state == "out" and door.angle > -0.01, 60.0)
		if round in [0, 3]:
			rest_on_top()
			await until2(func(): return luna.sit > 0.9, 9.0)
		if marysia.state != "home":                # she was on her way to the shop when the game began
			marysia.path.clear()
			marysia.visible = false
			marysia._set_state("home")
		marysia.wait = 0.0
		walk.walk_next = true
		if not await until2(func(): return walk.state == "leave", 9.0):
			check(false, "round %d: they set out (%s, %s)" % [round, marysia.state, walk.state])
			continue
		var t0 := clock
		check(await until2(func(): return marysia.global_position.x > 2.0, 25.0), "round %d: they are out on the pavement after %.1f s" % [round, clock - t0])
		await until2(func(): return marysia.global_position.x > 5.0, 9.0)
		walk._turn_back()
		if round in [1, 3]:
			rest_on_top()
		await until2(func(): return marysia.global_position.x < 2.5, 15.0)
		if round == 2:                             # everybody at once
			ewonka.out_left = 0.0
			ewonka.clock = 0.0
			ewonka.wait = 9.0
		if round == 4:                             # fog: everybody wants in, at another moment each time
			var x := randf_range(0.0, 2.4)
			await until2(func(): return marysia.global_position.x < x or walk.state != "back", 9.0)
			game.get_node("Atmosphere").set_mode("fog")
		t0 = clock
		var home := await until2(func(): return walk.state == "off", 60.0)
		check(home, "round %d: they are in after %.1f s" % [round, clock - t0])
		if round == 4:
			check(await until2(func(): return luna.state == "home" and door.angle > -0.01, 25.0), "round 4: fog, Luna is in too and the door is shut (%s %s, plan %s, last %s, door %.2f, passing %d, busy %s, lane %.2f, Ewonka %s)"
					% [luna.state, luna.global_position.snappedf(0.01), luna.plan.slice(0, 2), luna.last_did, door.angle, luna.passing, luna._doorway_busy(), luna._lane(luna.UP), ewonka.state])
	for n in gap:
		check(gap[n] > (0.20 if n == "Pingo" else 0.30), "never through or over %s: %.2f m (%s)" % [n, gap[n], gap_when.get(n)])
	check(solid.is_empty(), "she goes through nothing solid %s" % solid)
	check(near_her > 0.24, "never through Ewonka (%.2f m: %s)" % [near_her, near_her_when])


func meet() -> void:
	root.size = Vector2i(1280, 720)
	await open_game()
	sheet = Image.create(640 * 4, 360 * 2, false, Image.FORMAT_RGB8)
	marysia = game.get_node("Marysia")
	walk = marysia.dog_walk
	ewonka.out_left = INF
	ewonka.mutter_left = INF
	player.global_position = Vector3(9.0, 0.9, 20.0)
	cam.fov = 48.0
	cam.look_at_from_position(Vector3(1.5, 1.7, 9.2), Vector3(0.1, 0.55, 4.4))
	marysia.path.clear()
	marysia.visible = false
	marysia._set_state("home")
	marysia.wait = INF                             # not before Luna sits
	rest_on_top()
	await until2(func(): return luna.sit > 0.9, 9.0)
	marysia.wait = 0.0
	walk.walk_next = true
	await until2(func(): return walk.state == "open_out", 9.0)
	for i in 8:
		await until2(func(): return false, 0.35 if i in [1, 2, 3] else 1.1)
		print("MEET %d Luna %s, Marianna %s %s" % [i, luna.global_position.snappedf(0.01), walk.state, marysia.global_position.snappedf(0.01)])
		await snap()
	sheet.save_png(out.path_join("meet.png"))
