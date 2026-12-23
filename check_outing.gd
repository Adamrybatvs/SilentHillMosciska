# Checks Marian's walk to Jacek (characters/marian/outing.gd) with the rake and Granda: he comes out through
# the wicket, neither of them goes through anything solid, she keeps near him and barks, the talk is played
# to the end, they come home and the gate is shut; the player in the way, night, the story, the player locked in.
# Takes pictures into out/godot/outing_*.png.
# Run: Godot_console --path godot --script ../check_outing.gd -- --shots= --part=out|talk|home|rules|perf
# (about a minute each). Without pictures much faster, all parts side by side:
#      Godot_console --headless --fixed-fps 60 --path godot --script ../check_outing.gd -- --shots= --part=out|home|rules
#      (talk without --fixed-fps: the sound keeps real time)
extends SceneTree

var game: Node
var cam: Camera3D
var out := ""
var m: Node                                      # marian.gd
var o: Node                                      # outing.gd
var j: Node                                      # Jacek
var g: Node                                      # Granda
var failed: Array[String] = []
var touched := {}
var probing := false
var worst := {"dog": 0.0, "shoe": 0.0, "paw": 0.0}
var when := {}
var barks := {}
var said := {}
var jaw := 0.0
var follow := Callable()


func _initialize():
	run.call_deferred()


func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/outing_" + name + ".png")


func look(from: Vector3, at: Vector3, fov := 50.0) -> void:
	cam.global_position = from
	cam.look_at(at)
	cam.fov = fov


func wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame
		_probe()


func until(cond: Callable, limit: float) -> bool:
	var t := 0.0
	while not cond.call() and t < limit:
		await physics_frame
		_probe()
		t += 1.0 / 60.0
	return cond.call()


func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed.append(what)


## Runs every step: anything solid in him or in her, how far she strays, feet and paws where they should be.
func _probe() -> void:
	if follow.is_valid():
		follow.call()
	if m.speaking and m.speaking.playing:
		said[m.speaking.stream.resource_path.get_file().get_basename()] = true
	if g.voice.playing:
		barks[g.bark_name] = true
		jaw = maxf(jaw, g.jaw)
	if not probing or o.state == "off":
		return
	var body := CapsuleShape3D.new()
	body.radius = 0.24
	body.height = 1.3
	_solid(body, Transform3D(Basis(), o.man.global_position + Vector3(0, 1.05, 0)), "Marian")
	var ball := SphereShape3D.new()
	ball.radius = 0.12
	for z: float in [-0.25, 0.22]:
		_solid(ball, Transform3D(Basis(), g.global_transform * Vector3(0, 0.42, z)), "Granda")
	if o.state in ["to_gate", "walk", "hello", "chat", "bye", "back"]:
		_worst("dog", o.man.global_position.distance_to(g.global_position))
	for side: String in ["l", "r"]:
		var f = o.foot[side]
		if f.swing >= 1.0:                       # the sole of a planted shoe against its place on the ground
			var sole: Vector3 = o.parts["foot_" + side].global_position - f.place
			_worst("shoe", Vector2(sole.x, sole.z).length())
	for k: String in g.paws:
		if g.paws[k].swing >= 1.0 and g.sit == 0.0:
			var bone := ("Paw" if k[0] == "F" else "Foot") + k[1]
			var at: Vector3 = g.sk.global_transform * g.sk.get_bone_global_pose(g.bone[bone]) * (Vector3(0, -0.092, 0.031) if k[0] == "F" else Vector3(0, -0.142, 0.036))
			_worst("paw", at.distance_to(g.paws[k].place), k)


func _worst(what: String, d: float, which := "") -> void:
	if d > worst[what]:
		worst[what] = d
		when[what] = "%s %.1f s %s, man %s dog %s speed %.2f" % [o.state, o.state_time, which, o.man.global_position.snappedf(0.01),
				g.global_position.snappedf(0.01), g.speed]


func _solid(shape: Shape3D, at: Transform3D, who: String) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = at
	q.exclude = [o.body.get_rid(), g.body.get_rid()]
	for hit in game.get_world_3d().direct_space_state.intersect_shape(q, 8):
		touched[who + " in " + str(game.get_path_to(hit["collider"]))] = at.origin.snappedf(0.1)


func place(x: float, yaw: float) -> void:
	o.man.global_position = Vector3(x, 0.06, 6.55)
	o.man.rotation.y = yaw
	for f in o.foot.values():
		f.put(o.man.global_transform)
	g.place(Vector3(x, 0.06, 7.3), yaw + PI)
	o.trail.assign([Vector3(x, 0.06, 6.55) + o.man.global_basis.z * 1.5, o.man.global_position])
	o.gate.held = true
	o.gate.set_open(1.0)


func run():
	out = ProjectSettings.globalize_path("res://../out/godot")
	DirAccess.make_dir_recursive_absolute(out)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 10:
		await physics_frame
	m = game.get_node("Marian")
	j = game.get_node("Walker")
	o = m.outing
	g = o.granda
	cam = Camera3D.new()
	game.add_child(cam)
	cam.current = true
	m.frozen = false
	m.idle_left = 1e6
	j._set_state("stand")
	j.stand_left = 500.0
	j.sing_left = 500.0
	var part := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.trim_prefix("--part=")
	if not part in ["out", "talk", "home", "rules", "perf"]:
		print("--part=out|talk|home|rules|perf")
		quit(1)
		return
	await call("_" + part)
	print("RESULT %s: " % part, "OK" if failed.is_empty() else "FAILED %s" % [failed])
	quit(0 if failed.is_empty() else 1)


func _summary() -> void:
	check("went through nothing solid: %s" % touched, touched.is_empty())
	check("Granda within 3.2 m (%.2f: %s)" % [worst["dog"], when.get("dog")], worst["dog"] < 3.2)
	check("shoes stay where they were put (%.3f m: %s)" % [worst["shoe"], when.get("shoe")], worst["shoe"] < 0.06)
	check("paws stay where they were put (%.3f m: %s)" % [worst["paw"], when.get("paw")], worst["paw"] < 0.10)


# from behind the house to Jacek's fence
func _out() -> void:
	look(Vector3(10.2, 1.7, 6.8), Vector3(8.0, 1.0, 2.9), 50)
	check("nothing shows before he starts", not o.man.visible and not g.visible and o.gate.open == 0.0)
	probing = true
	m.walk_next = true
	m.idle_left = 0.0
	check("he sets out by himself when his turn comes", await until(func(): return m.state == "out", 5))
	check("Jacek stays at home for him", j.is_hosting())
	check("rake in his hand", o.rake.visible and o.man.find_child("fist_r", true, false).is_visible_in_tree()
			and not o.man.find_child("open_r", true, false).visible)
	check("he opens the wicket", await until(func(): return o.state == "open" and o.gate.open > 0.5, 25))
	await shot("1_opens")
	await until(func(): return o.state == "walk" and o.man.global_position.z > 2.95, 8)
	await shot("2_through")
	await until(func(): return g.global_position.z > 3.2, 6)
	await shot("3_granda_through")
	follow = func(): look(o.man.global_position + Vector3(-2.3, 1.45, 2.6), o.man.global_position + Vector3(-0.1, 0.8, 0.2), 50)
	await until(func(): return o.man.global_position.x < 3.0, 25)
	await shot("4_pavement")
	follow = func(): look(o.man.global_position + Vector3(-3.0, 1.5, 0.7), o.man.global_position + Vector3(0, 0.8, 0.3), 45)
	await until(func(): return o.man.global_position.x < -4.0, 25)
	await shot("5_front")
	follow = Callable()
	look(Vector3(-13.6, 1.7, 8.6), Vector3(-11.3, 0.9, 6.2), 50)
	check("he comes to Jacek", await until(func(): return o.state == "hello", 25)
			and o.man.global_position.distance_to(j.global_position) < 2.2)
	check("Granda barked: %s, jaw %.2f" % [barks.keys(), jaw], not barks.is_empty() and jaw > 0.15)
	print("said on the way: ", said.keys())
	_summary()


# the talk
func _talk() -> void:
	m.go_out()
	place(-8.5, PI / 2)
	o._set_state("walk")
	g.queue.clear()
	o.path.assign([Vector3(-11.05, 0, 6.55)])
	probing = true
	look(Vector3(-13.7, 1.7, 7.9), Vector3(-11.3, 0.95, 6.1), 55)
	check("hello", await until(func(): return o.state == "hello", 8))
	await wait(3.0)
	await shot("6_hello")
	check("both greet", await until(func(): return o.state == "chat", 15) and said.has("j_hej"))
	var before := said.duplicate()
	check("Granda sits down", await until(func(): return g.sit == 1.0, 6))
	await wait(1.0)
	await shot("7_talk")
	look(Vector3(-12.6, 1.6, 6.9), Vector3(-11.2, 1.25, 6.6), 50)
	await wait(1.5)
	await shot("8_marian")
	look(Vector3(-12.7, 0.75, 6.3), Vector3(-11.6, 0.55, 7.1), 45)
	await wait(0.6)
	await shot("9_granda")
	look(Vector3(-9.9, 1.6, 7.9), Vector3(-11.8, 1.1, 5.9), 50)
	check("Jacek faces him", j.global_basis.z.dot((j.global_position - o.man.global_position).normalized()) > 0.9)
	check("talk ends", await until(func(): return o.state == "bye", 40))
	check("five lines of one scene", said.keys().filter(func(k): return k.substr(0, 2) in ["d_", "e_", "f_"]).size() == 5
			and said.size() - before.size() == 5)
	check("he goes home", await until(func(): return o.state == "back", 25) and said.has("j_pa"))
	check("Jacek is free again", await until(func(): return not j.is_hosting(), 14))
	_summary()


# home through the gate
func _home() -> void:
	m.go_out()
	place(2.0, -PI / 2)
	o._set_state("back")
	probing = true
	look(Vector3(10.6, 1.7, 7.6), Vector3(7.6, 0.9, 5.2), 60)
	await until(func(): return o.state == "dog_in", 20)
	await wait(1.0)
	await shot("10_dog_first")
	check("Granda goes in first", await until(func(): return g.global_position.z < 2.0, 9))
	check("he shuts the wicket", await until(func(): return o.state == "close", 15))
	check("the wicket is shut", await until(func(): return o.gate.open == 0.0, 8))
	var ray := PhysicsRayQueryParameters3D.create(Vector3(8.0, 1.2, 4.0), Vector3(8.0, 1.2, 2.0), 1)
	await wait(0.2)
	check("and solid", not game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty())
	check("nobody can see them any more: gone", await until(func(): return o.state == "off", 40)
			and m.state == "idle" and not o.man.visible and not g.visible and not g.pant.playing)
	check("his voice is back at the window", m.speaker == m.voice and not j.is_hosting())
	_summary()


# who and what may stop him
func _rules() -> void:
	var fog = game.get_node("Atmosphere")
	var player = game.get_node("Player")
	look(Vector3(5.6, 1.7, -13.0), Vector3(5.6, 1.0, -7.3), 60)
	await wait(0.1)
	check("does not start before the player's eyes", not o.can_start(cam))
	look(Vector3(3, 1.7, 9.5), Vector3(8, 1, 2.8), 50)
	check("may start seen from the street", o.can_start(cam))

	# the player in his way, in fog
	fog.set_mode("fog")
	m.go_out()
	place(1.0, PI / 2)
	o._set_state("walk")
	g.queue.clear()
	o.path.assign([Vector3(-11.05, 0, 6.55)])
	look(Vector3(-1.4, 1.65, 6.6), Vector3(1.0, 1.0, 6.7), 60)
	check("stops before the player", await until(func(): return o.speed < 0.02 and o.state_time > 2.0, 8)
			and o.man.global_position.x > -0.9)
	await wait(0.6)
	check("and greets: %s" % [said.keys()], await until(func(): return said.has("w_player"), 6))
	await shot("11_fog")
	look(Vector3(-2.5, 1.7, 8.6), Vector3(0, 1.0, 6.6), 55)
	var x: float = o.man.global_position.x
	await wait(2.0)
	check("goes on when the way is free", o.man.global_position.x < x - 0.6)

	# night
	fog.set_mode("night")
	check("night: turns back", await until(func(): return o.state == "back", 2))
	await wait(2.0)
	await shot("12_night")

	# the story hides Jacek
	j.hide()
	await wait(0.1)
	check("vanishes with Jacek", m.state == "idle" and not o.man.visible and not g.visible and o.gate.open == 0.0
			and not o.gate.held and o.body.get_child(0).disabled)
	j.show()
	m.walk_next = true
	m.idle_left = 0.0
	await wait(3.0)
	check("no walk at night", m.state == "idle")

	# the window and the walk take turns; no rake at the window
	fog.set_mode("day")
	m.appear(false)
	check("after the window it is the walk's turn", m.walk_next)
	await wait(0.3)
	check("no rake and no second hand at the window", not m.model.find_child("Rake", true, false).visible
			and not m.model.find_child("fist_r", true, false).visible and m.model.find_child("open_r", true, false).visible)
	m._vanish()
	m.idle_left = 1e6

	# the wicket lets the player out of the yard
	look(Vector3(8.0, 1.7, 1.9), Vector3(8.0, 1.0, 4.0), 60)
	check("opens from inside", await until(func(): return o.gate.open == 1.0, 3))
	await shot("13_from_inside")
	look(Vector3(8.0, 1.7, 5.0), Vector3(8.0, 1.0, 2.0), 60)
	check("and shuts behind the player", await until(func(): return o.gate.open == 0.0, 3))
	await wait(1.0)
	check("stays shut from the street", o.gate.open == 0.0 and player != null)


## Frame times at 1440p without vsync, going along with them and beside them while they talk.
func _perf() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.size = Vector2i(2560, 1440)
	place(4.0, PI / 2)
	look(Vector3(1.2, 1.6, 8.4), Vector3(4.0, 0.8, 6.8), 60)
	await wait(5.0)
	await _frames("street without them", 5.0)
	m.go_out()
	place(4.0, PI / 2)
	o._set_state("walk")
	g.queue.clear()
	o.path.assign([Vector3(-6.0, 0, 6.55), Vector3(-11.05, 0, 6.55)])
	follow = func(): look(o.man.global_position + Vector3(-2.8, 1.6, 1.85), o.man.global_position + Vector3(0, 0.8, 0.25), 60)
	await _frames("walking with them", 14.0)
	follow = func(): look(g.global_position + Vector3(-0.9, 0.75, 0.7), g.global_position + Vector3(0, 0.4, 0), 60)
	await _frames("Granda close up", 6.0)
	follow = Callable()
	await until(func(): return o.state == "chat", 20)
	look(Vector3(-13.4, 1.7, 7.7), Vector3(-11.4, 0.95, 6.3), 60)
	await _frames("talk", 8.0)


func _frames(what: String, seconds: float) -> void:
	var ms: Array[float] = []
	var start := Time.get_ticks_usec()
	var last := start
	while last - start < seconds * 1e6:
		await process_frame
		_probe()
		var now := Time.get_ticks_usec()
		ms.append((now - last) / 1000.0)
		last = now
	ms.sort()
	print("%s: %d frames, median %.1f ms, 99%% %.1f ms, max %.1f ms, over 16.7 ms: %d" % [what, ms.size(),
			ms[ms.size() / 2], ms[int(ms.size() * 0.99)], ms[-1], ms.filter(func(t): return t > 16.7).size()])
