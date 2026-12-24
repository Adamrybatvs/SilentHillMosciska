# Pictures and measurements of the night centipede.
# Run (windowed): Godot_console --path godot --script ../check_centipede.gd -- --no-story --out=<folder> --where=studio|game|cost|attack|death [--views=a,b] [--light=soft,torch]
# Behaviour (headless is enough): ... --headless --fixed-fps 60 ... --where=round|meet|fight|flee
extends SceneTree

const VIEWS := {                       # camera, point looked at (z: 0 = front segment, + towards the tail), fov, rear 0/1
	"whole": [Vector3(1.9, 1.15, -0.7), Vector3(0.0, 0.10, 0.75), 46.0, 0.0],
	"side": [Vector3(2.6, 0.55, 0.85), Vector3(0.0, 0.12, 0.85), 50.0, 0.0],
	"top": [Vector3(0.0, 3.0, 0.90), Vector3(0.0, 0.0, 0.85), 46.0, 0.0],
	"front": [Vector3(0.10, 0.38, -1.35), Vector3(0.0, 0.20, 0.0), 34.0, 0.0],
	"face": [Vector3(0.24, 0.32, -0.80), Vector3(0.0, 0.22, -0.18), 30.0, 0.0],
	"back": [Vector3(0.42, 0.62, 0.05), Vector3(0.0, 0.10, 0.42), 40.0, 0.0],
	"nest": [Vector3(0.10, 0.48, 0.12), Vector3(0.0, 0.14, 0.25), 36.0, 0.0],
	"maw": [Vector3(0.22, 0.50, 0.36), Vector3(0.0, 0.12, 0.50), 34.0, 0.0],
	"legs": [Vector3(0.80, 0.24, 0.30), Vector3(0.18, 0.08, 0.55), 32.0, 0.0],
	"tail": [Vector3(0.75, 0.60, 2.70), Vector3(0.0, 0.05, 1.90), 36.0, 0.0],
	"rear": [Vector3(0.55, 0.95, -1.35), Vector3(0.0, 0.45, 0.35), 50.0, 1.0],
	"rearside": [Vector3(2.0, 0.60, 0.35), Vector3(0.0, 0.42, 0.55), 46.0, 1.0],
	"rearface": [Vector3(0.05, 0.95, -0.42), Vector3(0.0, 0.72, 0.36), 38.0, 1.0],
	"rearopen": [Vector3(0.30, 0.78, -0.20), Vector3(0.0, 0.74, 0.34), 40.0, 1.0],
}
var out := ""
var ok := true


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


func expect(what: String, cond: bool) -> void:
	print(("ok    " if cond else "FAIL  ") + what)
	ok = ok and cond


func run() -> void:
	out = arg("out", ProjectSettings.globalize_path("res://../out/centipede"))
	DirAccess.make_dir_recursive_absolute(out)
	seed(7)
	root.msaa_3d = Viewport.MSAA_2X
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	match arg("where", "studio"):
		"studio": await studio()
		"game": await game()
		"cost": await cost()
		"round": await round_()
		"meet": await meet()
		"fight": await fight()
		"flee": await flee()
		"attack": await attack()
		"death": await death()
	print("centipede: ", "all ok" if ok else "FAILED")
	quit(0 if ok else 1)


func studio() -> void:
	root.size = Vector2i(1200, 900)
	var world := Node3D.new()
	root.add_child(world)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.80, 0.86, 1.0)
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
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(12, 12)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.20, 0.19, 0.18)
	ground.material_override = gm
	world.add_child(ground)
	var beast: Node3D = load("res://characters/centipede.gd").new()
	world.add_child(beast)
	beast.set_round(PackedVector3Array([Vector3(0, 0, 6), Vector3(0, 0, -6), Vector3(12, 0, -6), Vector3(12, 0, 6)]))
	beast.build()
	beast.show()
	for i in beast.loop.size():                              # the front segment stands at the origin
		if Vector2(beast.loop[i].x, beast.loop[i].z).length() < 0.03:
			beast.s = i * beast.GRID
	var cam := Camera3D.new()
	cam.near = 0.05
	world.add_child(cam)
	cam.current = true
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
		e.ambient_light_energy = 0.55 if soft else 0.02
		for l in suns:
			l.visible = soft
		torch.visible = not soft
		for v in arg("views", ",".join(VIEWS.keys())).split(","):
			var view: Array = VIEWS[v]
			cam.look_at_from_position(view[0], view[1], Vector3.FORWARD if v == "top" else Vector3.UP)
			cam.fov = view[2]
			beast.state = "rear" if view[3] > 0.5 else "walk"
			beast.target = view[0] if view[3] > 0.5 else Vector3(0, 1, -4)
			beast.clock = 2.35
			beast.pose(0.0)
			await frames(5)
			await save("%s_%s" % [light, v])


## The real game at night, by default with the player far away.
func start(where := Vector3(-60, 1.65, 10)) -> Node:
	var g: Node = load("res://main.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	while not g.get_node("Spiders").nav_ok:
		await physics_frame
	g.player.place(where, Vector3(1, 0, 0))
	g.get_node("Atmosphere").set_mode("night")
	for i in 5:
		await physics_frame
	for spider in g.get_node("Spiders").spiders + g.get_node("Spiders").hunters:
		spider.set_active(false)                             # they would eat the tester
		spider.set_process(false)
	g.get_node("Spiders").set_process(false)
	return g


func game() -> void:
	var g := await start()
	root.size = Vector2i(1600, 900)
	var c: Node3D = g.get_node("Centipede")
	g.get_node("Atmosphere").set_flashlight(true)
	for shot in [["walk7", 7.0, 0.5], ["walk4", 4.4, 1.2], ["side", 0.0, 2.2]]:
		c.reset()
		c.s = 24.0 if shot[0] != "side" else 3.0
		c.calm = 99.0
		for i in 50:
			await physics_frame
		var p: Vector3 = c.at(c.s + shot[1]) + c.ahead(c.s).cross(Vector3.UP) * shot[2] if shot[1] > 0.0 else c.at(c.s - 0.8) + c.ahead(c.s).cross(Vector3.UP) * 2.4
		var eye := p + Vector3.UP * 1.65
		g.player.place(eye, (c.at(c.s - 0.4) + Vector3.UP * 0.2 - eye).normalized())
		await frames(25)
		await save("game_" + shot[0])
	c.calm = 0.0
	var eye2: Vector3 = c.at(c.s + 2.3) + Vector3.UP * 1.65
	g.player.place(eye2, (c.at(c.s) + Vector3.UP * 0.55 - eye2).normalized())
	for i in 110:
		await physics_frame
	await save("game_rear")


func cost() -> void:
	var g := await start()
	root.size = Vector2i(2560, 1440)
	var c: Node3D = g.get_node("Centipede")
	g.get_node("Atmosphere").set_flashlight(true)
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var gone := {}
	for up in [false, true]:
		c.reset()
		c.s = 24.0
		c.calm = 0.0 if up else 999.0
		var eye: Vector3 = c.at(c.s + 0.9) + c.ahead(c.s).cross(Vector3.UP) * 2.0 + Vector3.UP * 1.65
		g.player.place(eye, (c.at(c.s - 0.5) + Vector3.UP * 0.25 - eye).normalized())
		await frames(60)
		var gpu := {true: 0.0, false: 0.0}
		var whole := {true: [], false: []}
		var tris := {true: 0, false: 0}
		var cpu := 0.0
		for round in 4:
			for shown in [true, false]:
				c.visible = shown
				c.set_physics_process(shown)
				await frames(20)
				for i in 60:
					var from := Time.get_ticks_usec()
					await process_frame
					whole[shown].append((Time.get_ticks_usec() - from) / 1000.0)
					gpu[shown] += RenderingServer.viewport_get_measured_render_time_gpu(rid) / 240.0
				tris[shown] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var from := Time.get_ticks_usec()
		for i in 100:
			c.pose(0.0001)
		cpu = (Time.get_ticks_usec() - from) / 100000.0
		for k in whole:
			whole[k].sort()
		print("COST %s from 2 m, 2560x1440: GPU %.2f ms with, %.2f without; frame median %.1f / %.1f, 95th %.1f / %.1f; triangles %d; script %.2f ms a tick" % ["rearing" if up else "walking",
			gpu[true], gpu[false], whole[true][120], whole[false][120], whole[true][228], whole[false][228], tris[true] - tris[false], cpu])

	# whole attacks: every frame from the charge to the way home
	for part in ["charge", "wrap", "hold", "drop"]:
		gone[part] = []
	for n in 4:
		c.reset()
		c.s = 24.0
		g.get_node("Sanity").clear()
		g.get_node("Spiders").grace = 0.0
		g.player.place(c.at(c.s + 3.8) + Vector3.UP * 1.65, -c.ahead(c.s))
		var from := Time.get_ticks_usec()
		var end := from + 9000000
		while Time.get_ticks_usec() < end and not (c.sated > 0.0 and c.state == "walk"):
			await process_frame
			var now := Time.get_ticks_usec()
			if gone.has(c.state):
				gone[c.state].append((now - from) / 1000.0)
			from = now
	for part: String in gone:
		var all: Array = gone[part]
		all.sort()
		print("COST attack, %s: %d frames, median %.1f ms, 95th %.1f, longest %.1f" % [part, all.size(), all[all.size() / 2], all[int(all.size() * 0.95)], all[-1]] if not all.is_empty() else "COST attack, %s: none" % part)


## One whole lap (hurried, so that it takes seconds): never leaves its round, never jumps, stays on open ground, keeps its feet still.
func round_() -> void:
	var g := await start()
	var c: Node3D = g.get_node("Centipede")
	expect("out at night (%s)" % c.at(c.s).snapped(Vector3.ONE * 0.1), c.visible)
	expect("its round is closed: %.0f m, %.0f s a lap" % [c.length, c.length / c.WALK], c.length > 40.0 and c.length < 130.0)
	var far := 0.0
	for p in c.loop:
		far = maxf(far, p.distance_to(g.player.global_position))
	expect("starts on the far side of it", c.at(c.s).distance_to(g.player.global_position) > far - 2.0)
	var lo: Vector3 = c.loop[0]
	var hi: Vector3 = c.loop[0]
	var step := 0.0
	var blocked := 0
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	for i in c.loop.size():
		var a: Vector3 = c.loop[i]
		var b: Vector3 = c.loop[(i + 1) % c.loop.size()]
		lo = lo.min(a)
		hi = hi.max(a)
		step = maxf(step, a.distance_to(b))
		if i % 4 == 0:
			var r: Vector3 = c.ahead(i * c.GRID).cross(Vector3.UP)
			for h in [0.18, 0.35]:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a + r * -0.38 + Vector3.UP * h, a + r * 0.38 + Vector3.UP * h, 1))
				if not hit.is_empty():
					blocked += 1
					print("      blocked at ", a.snapped(Vector3.ONE * 0.1), " by ", hit.collider.get_parent().name)
	print("      from %s to %s" % [lo.snapped(Vector3.ONE * 0.1), hi.snapped(Vector3.ONE * 0.1)])
	expect("no gaps and no ledges in it (largest step %.2f m)" % step, step < 0.2)
	expect("room for its body all the way", blocked == 0)
	var top := 0.0
	var slip := 0.0
	var worst := 0.0
	var before: Vector3 = c.segments[0].global_position
	var foot := Vector3.INF
	for i in 1500:                                            # 25 s of its own time
		await physics_frame
		var now: Vector3 = c.segments[0].global_position
		top = maxf(top, now.distance_to(before) * 60.0)
		before = now
		var t: Transform3D = c.tibias[20].global_transform
		var nail: Vector3 = t * Vector3(0.206, 0, 0)               # the bone carries the size
		var share: float = fposmod(c.phase / c.sizes[10] + 10 * 0.17, 1.0)      # of its step, as in _leg
		if share < c.STANCE and foot != Vector3.INF:
			slip = maxf(slip, Vector2(nail.x - foot.x, nail.z - foot.z).length() * 60.0)
		foot = nail if share < c.STANCE else Vector3.INF
		worst = maxf(worst, c.segments[0].global_position.distance_to(c.segments[-1].global_position))
	expect("never faster than a slow walk (%.2f m/s)" % top, top < 1.0)
	expect("a foot on the ground stands still (%.3f m/s)" % slip, slip < 0.12)
	expect("about three metres with its arms (%.2f m between the end segments)" % worst, worst > 2.2 and worst < 2.8)
	g.get_node("Atmosphere").set_mode("day")
	expect("gone by day", not c.visible and not c.is_physics_processing())
	g.get_node("Atmosphere").set_mode("night")
	expect("back the next night", c.visible)


func wait(seconds: float, c: Node3D, until := "") -> float:
	var t := 0.0
	while t < seconds and (until == "" or c.state != until):
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	return t


func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Stands in front of it and does nothing: warning, charge, wrap, bite, and it goes home.
func meet() -> void:
	var g := await start()
	var c: Node3D = g.get_node("Centipede")
	var sanity: Node = g.get_node("Sanity")
	var pack: Node = g.get_node("Spiders")
	c.s = 24.0
	g.player.place(c.at(c.s + 3.8) + Vector3.UP * 1.7, -c.ahead(c.s))
	await wait(1.0, c)
	expect("someone 3.8 m ahead: it stands up first (%s, %.2f)" % [c.state, c.rear], c.state == "rear" and c.rear > 0.8)
	expect("its face rises to %.2f m" % (c.head.global_position.y - c.at(c.s).y), c.head.global_position.y - c.at(c.s).y > 0.9 and c.head.global_position.y - c.at(c.s).y < 1.6)
	expect("and looks at them", (-c.head.global_basis.z.normalized()).dot((g.player.cam.global_position - c.head.global_position).normalized()) > 0.95)
	var t := await wait(2.0, c, "charge")
	expect("the warning ends in an attack", c.state == "charge" and pack.attacker == c)
	var top := 0.0
	var jump := 0.0
	var gap := 0.0
	var before: Vector3 = c.segments[4].global_position
	var seen := {}
	t = 0.0
	var seized := 0.0
	while c.state != "walk" and t < 8.0:
		await physics_frame
		t += 1.0 / 60.0
		if not seen.has(c.state):
			seen[c.state] = t
		var now: Vector3 = c.segments[4].global_position
		if c.state in ["charge", "wrap", "hold"]:
			top = maxf(top, c.speed)
			jump = maxf(jump, now.distance_to(before))
			for j in 16:
				gap = maxf(gap, c.segments[j].global_position.distance_to(c.segments[j + 1].global_position) / (c.behind[j + 1] - c.behind[j]))
		before = now
		if c.state == "hold" and seized == 0.0:
			seized = t
			expect("held: they cannot move", g.player.stunned > 0.0)
			await wait(0.6, c)
			t += 0.6
			var face: Vector3 = c.head.global_position - g.player.cam.global_position
			expect("the face is right in front of theirs (%.2f m, %.2f)" % [face.length(), face.normalized().dot(-g.player.cam.global_basis.z)], face.length() > 0.35 and face.length() < 0.95 and face.normalized().dot(-g.player.cam.global_basis.z) > 0.9)
			var turns := 0.0
			for j in 16:
				var a: Vector3 = c.segments[j].global_position - g.player.global_position
				var b: Vector3 = c.segments[j + 1].global_position - g.player.global_position
				turns += Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z)) / TAU
			expect("its body is wound round them (%.2f of a turn)" % absf(turns), absf(turns) > 0.5)
			before = c.segments[4].global_position
	print("      ", seen)
	expect("every part of the attack came", seen.has_all(["charge", "wrap", "hold", "drop"]))
	expect("it is quick (%.1f m/s)" % top, top > 4.0)
	expect("nothing jumps (%.2f m in a frame)" % jump, jump < 0.16)
	expect("the plates stay together (%.2f of their distance)" % gap, gap < 1.25)
	expect("the bite costs %d %% of madness" % sanity.madness, sanity.madness == sanity.ATTACK_COST)
	expect("and throws them down (%.1f s)" % g.player.stunned, g.player.stunned > 1.0)
	expect("the view is free again", g.player.cam.h_offset == 0.0 and g.player.cam.v_offset == 0.0)
	expect("nobody is attacking any more", pack.attacker == null)
	await wait(5.0, c)
	expect("it leaves them alone after that (%s, %.1f m away)" % [c.state, flat(c.at(c.s), g.player.global_position)], c.state in ["walk", "feel"] and sanity.madness == sanity.ATTACK_COST)
	g.player.place(Vector3(-60, 1.65, 10), Vector3(1, 0, 0))
	var off := 0.0
	t = 0.0
	before = c.segments[0].global_position
	jump = 0.0
	while c.on_route and t < 60.0:
		await physics_frame
		t += 1.0 / 60.0
		jump = maxf(jump, c.segments[0].global_position.distance_to(before))
		before = c.segments[0].global_position
	for i in 5:
		await physics_frame
		jump = maxf(jump, c.segments[0].global_position.distance_to(before))
		before = c.segments[0].global_position
	expect("back on its round after %.0f s, without a jump (%.3f m)" % [t, jump], not c.on_route and jump < 0.06)
	sanity.restart()
	expect("after GAME OVER it starts afresh", c.visible and c.state == "walk" and c.hits == 0 and c.rear < 0.01)


## Someone who runs away, someone in the light of a candle, and dawn in the middle of an attack.
func flee() -> void:
	var g := await start()
	var c: Node3D = g.get_node("Centipede")
	var pack: Node = g.get_node("Spiders")
	var sanity: Node = g.get_node("Sanity")
	c.s = 24.0
	g.player.place(c.at(c.s + 3.8) + Vector3.UP * 1.7, -c.ahead(c.s))
	await wait(1.0, c)
	g.player.place(c.at(c.s + 9.0) + Vector3.UP * 1.7, -c.ahead(c.s))
	await wait(2.5, c)
	expect("who steps back during the warning is left alone (%s)" % c.state, c.state == "walk" and pack.attacker == null)
	c.reset()
	c.s = c._nearest(Vector3(-7, 0, 10)) * c.GRID              # by the road, where there is room to run
	var from: Vector3 = c._open(c.at(c.s) + Vector3(-3.8, 0, 0))
	g.player.place(from + Vector3.UP * 1.7, Vector3(-1, 0, 0))
	await wait(3.0, c, "charge")
	var way: PackedVector3Array = pack.nav_path(from, Vector3(-45, 0, 10))
	var far := 0.0
	var t := 0.0
	var k := 1
	while c.state == "charge" and t < 9.0:                     # away from it at the player's running speed
		await physics_frame
		t += 1.0 / 60.0
		var next := Vector3(way[k].x, g.player.global_position.y, way[k].z)
		g.player.global_position = g.player.global_position.move_toward(next, 4.5 / 60.0)
		if g.player.global_position.distance_to(next) < 0.05 and k < way.size() - 1:
			k += 1
		far = maxf(far, c.loop[c._nearest(c.at(c.s))].distance_to(c.at(c.s)))
	expect("it gives up on someone who runs (%.1f s, %.1f m off its round, %s)" % [t, far, c.state], c.state == "walk" and sanity.madness == 0.0 and pack.attacker == null and far < 12.5)
	c.reset()
	c.s = 24.0
	var spot: Vector3 = c.at(c.s + 3.4)
	var candle: Node3D = load("res://story/candle.gd").new()
	g.add_child(candle)
	candle.global_position = spot
	g.player.place(spot + Vector3.UP * 1.7, -c.ahead(c.s))
	await wait(5.0, c)
	expect("no attack in the light of a candle (%s)" % c.state, c.state != "charge" and sanity.madness == 0.0)
	candle.free()
	c.reset()
	c.s = 24.0
	g.player.place(c.at(c.s + 3.4) + Vector3.UP * 1.7, -c.ahead(c.s))
	await wait(6.0, c, "hold")
	expect("(held again)", c.state == "hold")
	g.get_node("Atmosphere").set_mode("day")
	await wait(0.5, c)
	expect("dawn frees them", not c.visible and pack.attacker == null and g.player.stunned <= 0.0 and g.player.cam.h_offset == 0.0 and sanity.madness == 0.0)


## The plank against it, swung as fast as it goes.
func fight() -> void:
	var g := await start()
	var c: Node3D = g.get_node("Centipede")
	var sanity: Node = g.get_node("Sanity")
	var plank: Node3D = g.player.plank
	c.s = 24.0
	g.player.place(c.at(c.s + 3.8) + Vector3.UP * 1.7, (c.at(c.s) - c.at(c.s + 3.8)).normalized())
	expect("too far to hit from 3.8 m", not c.strike(g.player.cam))
	await wait(4.0, c, "charge")
	var states := {}
	var t := 0.0
	var bites := 0
	var was := ""
	while c.state != "dead" and t < 60.0:
		await physics_frame
		t += 1.0 / 60.0
		states[c.state] = true
		if c.state == "hold" and was != "hold":
			bites += 1
		was = c.state
		if g.player.stunned <= 0.0:
			var to: Vector3 = c.head.global_position - g.player.cam.global_position
			g.player.rotation.y = atan2(-to.x, -to.z)
			g.player.cam.rotation.x = asin(clampf(to.normalized().y, -1, 1)) * 0.6
			if to.length() < 2.6:
				plank.elapsed = maxf(plank.elapsed, 0.0)
				if plank.elapsed >= plank.DURATION:
					plank.elapsed = 0.0
					plank.connected = false
	expect("it can be killed: %d blows, %.0f s, %d bites" % [c.hits, t, bites], c.state == "dead" and c.hits == c.HITS)
	expect("a blow stops it", states.has("stagger"))
	expect("it loses legs (%d)" % c.torn.size(), c.torn.size() >= 8 and c.debris.size() == c.torn.size())
	expect("the count of killed spiders stays", g.get_node("Spiders").score == 0)
	var madness: float = sanity.madness
	await wait(6.0, c)
	expect("the plank passes through the dead", not c.strike(g.player.cam))
	expect("the label says so", plank.score_label.text.begins_with("STONOGA ZABITA"))
	var a: Vector3 = c.segments[0].global_position
	var b: Vector3 = c.segments[-1].global_position
	expect("rolled up (%.2f m from end to end)" % a.distance_to(b), a.distance_to(b) < 1.3)
	var low := INF
	for bit in c.debris:
		low = minf(low, bit.node.global_position.y)
	expect("the torn legs lie on the ground (%.2f)" % low, low > -0.6)
	await wait(12.0, c)
	expect("it stays dead and harmless", c.state == "dead" and c.visible and sanity.madness == madness)
	g.get_node("Atmosphere").set_mode("day")
	g.get_node("Atmosphere").set_mode("night")
	await wait(0.2, c)
	expect("whole again the next night", c.state == "walk" and c.hits == 0 and c.torn.is_empty() and c.tibias.all(func(l): return l.visible))


## Pictures of an attack, through the player's eyes and from the side.
func attack() -> void:
	var g := await start()
	root.size = Vector2i(1200, 675)
	var c: Node3D = g.get_node("Centipede")
	var side := arg("from", "eyes") == "side"
	c.s = 24.0
	g.get_node("Atmosphere").set_flashlight(true)
	var eye: Vector3 = c.at(c.s + 3.8) + Vector3.UP * 1.65
	g.player.place(eye, (c.at(c.s) + Vector3.UP * 0.4 - eye).normalized())
	var cam := Camera3D.new()
	g.add_child(cam)
	if side:
		var lamp := OmniLight3D.new()
		lamp.omni_range = 9.0
		lamp.light_energy = 3.0
		g.add_child(lamp)
		var right: Vector3 = c.ahead(c.s).cross(Vector3.UP)
		cam.look_at_from_position(eye + right * 2.3 - c.ahead(c.s) * 1.4 + Vector3.UP * 0.1, eye + Vector3.DOWN * 0.75)
		cam.fov = 60.0
		cam.current = true
		lamp.global_position = cam.global_position + Vector3.UP * 0.8
	var n := 0
	var last := ""
	var since := 0.0
	var t := 0.0
	Engine.max_fps = 60
	await wait(3.0, c, "charge")
	while t < 6.5 and n < 26:
		await physics_frame
		t += 1.0 / 60.0
		since += 1.0 / 60.0
		var every: float = {"charge": 0.25, "wrap": 0.16, "hold": 0.13, "drop": 0.2}.get(c.state, 0.8)
		if c.state != last or since >= every:
			last = c.state
			since = 0.0
			await save("%s_%02d_%s" % ["side" if side else "eyes", n, c.state])
			n += 1


## Pictures of its death.
func death() -> void:
	var g := await start()
	root.size = Vector2i(1200, 675)
	var c: Node3D = g.get_node("Centipede")
	c.s = 24.0
	g.get_node("Atmosphere").set_flashlight(true)
	var eye: Vector3 = c.at(c.s + 1.0) + c.ahead(c.s).cross(Vector3.UP) * 1.9 + Vector3.UP * 1.65
	var lamp := OmniLight3D.new()
	lamp.omni_range = 9.0
	lamp.light_energy = float(arg("lamp", "0.7"))
	g.add_child(lamp)
	lamp.global_position = eye + Vector3.UP
	g.player.place(eye, (c.at(c.s - 1.0) - eye).normalized())
	await frames(20)
	for i in 5:
		c.steady = 0.0
		c._wound([2, 6, 11, 4, 8][i], eye)
		await wait(0.12, c)
		await save("death_0%d" % i)
		if i < 4:
			await wait(0.5, c)
	for i in 7:
		await wait([0.2, 0.3, 0.4, 0.6, 1.0, 2.0, 4.0][i], c)
		await save("death_1%d" % i)
