# Checks Marian: model joints, all voice lines, the window he opens, the whole visit (call, Jacek's answer
# and walk, talk, goodbye, shut window, Jacek back at his fence), Jacek keeping clear of walls and bushes,
# the "nobody there" variant, no visits at night and an abort when the story hides Jacek.
# His walk with the rake and Granda has its own check: check_outing.gd.
# Takes pictures into out/godot/marian_*.png.
# Run: Godot_console --path godot --script ../check_marian.gd -- --shots= [--part=visit|rest|perf]
# (both parts take about a minute each and may run side by side)
extends SceneTree

var game: Node
var cam: Camera3D
var out := ""
var m: Node
var j: Node
var failed: Array[String] = []
var touched := {}


func _initialize():
	run.call_deferred()


func shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/marian_" + name + ".png")


func look(from: Vector3, at: Vector3, fov := 50.0) -> void:
	cam.global_position = from
	cam.look_at(at)
	cam.fov = fov


func wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame


func until(cond: Callable, limit: float) -> bool:
	var t := 0.0
	while not cond.call() and t < limit:
		await physics_frame
		_probe()
		t += 1.0 / 60.0
	return cond.call()


## Anything solid in Jacek's way (a capsule at his place, from the knees up)?
func _probe() -> void:
	if not j.state in ["to_window", "window", "from_window"]:
		return
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.24
	c.height = 1.3
	q.shape = c
	q.transform = Transform3D(Basis(), j.global_position + Vector3(0, 1.05, 0))
	for hit in game.get_world_3d().direct_space_state.intersect_shape(q, 8):
		if not j.is_ancestor_of(hit["collider"]):
			touched[str(game.get_path_to(hit["collider"]))] = j.global_position.snappedf(0.1)


func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed.append(what)


func run():
	out = ProjectSettings.globalize_path("res://../out/godot")
	DirAccess.make_dir_recursive_absolute(out)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 10:
		await physics_frame
	m = game.get_node("Marian")
	j = game.get_node("Walker")
	cam = Camera3D.new()
	game.add_child(cam)
	cam.current = true
	m.frozen = false                             # --shots= keeps him at home
	var side := Vector3(-7.0, 1.9, 1.525)

	check("window and kitchen built", m.built)
	check("7 model parts", m.parts.size() == 7 and not m.parts.values().has(null))
	var face := m.parts["Mouth"] as MeshInstance3D
	check("speech shape is present and closed at rest", face != null and face.find_blend_shape_by_name("Speak") == 0
			and is_zero_approx(face.get_blend_shape_value(0)))
	var bad := []
	for key in m.lines:
		var s = load("res://characters/marian/voice/" + key + ".mp3")
		if s == null or s.get_length() < 0.8:
			bad.append(key)
	check("%d voice lines, broken %s" % [m.lines.size(), bad], bad.is_empty() and m.lines.size() == 51)
	var used: Array = m.CALLS + m.ANSWERS + m.ENDS + ["call_fog", "nobody", "player", "j_nara"]
	for k in m.SCENES:
		used += m.SCENES[k]
	used += m.outing.HELLOS + m.outing.ENDS + m.outing.MUTTERS + ["w_cicho", "w_player", "j_hej", "j_pa"]
	for k in m.outing.SCENES:
		used += m.outing.SCENES[k]
	check("every line used", used.size() == 51 and used.all(func(k): return m.lines.has(k)))

	var part := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.trim_prefix("--part=")
	if part == "perf":                           # on its own, with nothing else running
		await perf(side)
		quit()
		return
	if part != "rest":
		await visit(side)
	if part != "visit":
		await rest(side)
	print("RESULT: ", "OK" if failed.is_empty() else "FAILED %s" % [failed])
	quit(0 if failed.is_empty() else 1)


func visit(side: Vector3) -> void:
	# shut window by day, from the lane and close
	look(Vector3(-11.5, 1.7, 2.8), side, 45)
	await wait(1.0)
	await shot("0_shut")

	# the whole visit
	j._set_state("stand")
	j.stand_left = 500.0
	j.sing_left = 500.0
	m.idle_left = 0.0
	look(Vector3(-12.6, 1.7, 4), side, 40)
	check("he comes to the window by himself", await until(func(): return m.state == "enter", 5))
	await until(func(): return m.state == "open" and m.state_time > 0.8, 5)
	await shot("1_opens")
	await until(func(): return m.state == "call" and m.voice.playing and m.voice.get_playback_position() > 1.2, 8)
	check("jaw moves while calling", await until(func(): return m.parts["Mouth"].get_blend_shape_value(0) > 0.1, 0.5))
	await shot("2_calls")
	look(Vector3(-9.6, 1.6, 0.9), Vector3(-7.2, 2.05, 1.55), 40)
	await wait(0.4)
	await shot("3_calls_close")
	look(Vector3(-14.5, 1.7, -0.1), Vector3(-9.0, 1.3, 4.9), 60)
	check("Jacek sets off", await until(func(): return j.state == "to_window", 25))
	await wait(3.0)
	await shot("4_jacek_walks")
	check("Jacek under the window", await until(func(): return j.state == "window", 25))
	await until(func(): return m.state == "chat" and m.speaking and m.speaking.playing, 12)
	await wait(1.0)
	look(Vector3(-10.8, 1.7, -1), Vector3(-7.8, 1.6, 1.6), 50)
	await wait(0.3)
	await shot("5_chat")
	look(Vector3(-8.9, 1.75, 2.2), Vector3(-7.2, 2.1, 1.5), 45)
	await wait(1.0)
	await shot("6_face")
	look(Vector3(-5.0, 2.2, 0.2), Vector3(-7.0, 1.9, 1.6), 70)
	await wait(0.2)
	await shot("7_inside")
	look(Vector3(-13.0, 1.7, -1.1), side, 45)
	check("talk ends", await until(func(): return m.state == "bye", 60))
	check("shuts the window", await until(func(): return m.state == "close", 25))
	check("gone", await until(func(): return m.state == "idle", 10) and not m.model.visible \
			and absf(m.hinge.rotation.y) < 0.01)
	check("Jacek back at the fence", await until(func(): return j.state == "stand", 25) \
			and j.global_position.distance_to(j.HOME_POS) < 0.4)
	check("Jacek touched nothing: %s" % touched, touched.is_empty())


func rest(side: Vector3) -> void:
	j._set_state("stand")
	j.stand_left = 500.0
	j.sing_left = 500.0
	look(Vector3(-12.6, 1.7, 4), side, 40)
	# nobody there
	m.appear(true)
	check("nobody: shuts by himself", await until(func(): return m.state == "idle", 40) and j.state == "stand")

	# the story hides Jacek in the middle of a visit
	m.appear(false)
	await until(func(): return j.state == "to_window", 30)
	look(Vector3(-9.4, 1.7, 0.8), side, 60)
	check("greets the player at the window", await until(func(): return m.voice.playing \
			and m.voice.stream.resource_path.ends_with("player.mp3"), 10))
	await wait(1.2)
	await shot("a_player")
	j.hide()
	await wait(0.2)
	check("aborts when Jacek is hidden", m.state == "idle" and not m.model.visible and not j.is_visiting())
	j.show()
	j.global_position = j.HOME_POS
	j._set_state("stand")

	# fog and night
	var fog = game.get_node("Atmosphere")
	fog.set_mode("fog")
	await wait(1.0)
	m.appear(false)
	look(Vector3(-12.6, 1.7, 4), side, 40)
	check("fog call", await until(func(): return m.state == "call" and m.voice.playing, 10) and m.last_call == "call_fog")
	await wait(1.5)
	await shot("8_fog")
	fog.set_mode("night")
	await until(func(): return m.state == "idle", 10)
	await wait(1.5)
	await shot("9_night")
	m.idle_left = 0.0
	await wait(4.0)
	check("no visit at night", m.state == "idle")
	print("lamp at night: ", m.lamp.visible)


## Frame times at 1440p without vsync: the shut window, then a whole visit.
func perf(side: Vector3) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.size = Vector2i(2560, 1440)
	j._set_state("stand")
	j.stand_left = 500.0
	j.sing_left = 500.0
	m.idle_left = 500.0
	look(Vector3(-11.8, 1.7, -0.2), side, 60)
	await wait(6.0)
	await _frames("shut window", func(): return false, 6.0)
	m.appear(false)
	await _frames("visit", func(): return m.state == "idle", 60.0)


func _frames(what: String, stop: Callable, limit: float) -> void:
	var ms: Array[float] = []
	var worst := ""
	var top := 0.0
	var start := Time.get_ticks_usec()
	var last := start
	while not stop.call() and last - start < limit * 1e6:
		await process_frame
		var now := Time.get_ticks_usec()
		ms.append((now - last) / 1000.0)
		if ms[-1] > top:
			top = ms[-1]
			worst = "%s %.1f s" % [m.state, m.state_time]
		last = now
	ms.sort()
	print("%s: %d frames, median %.1f ms, 99%% %.1f ms, max %.1f ms (%s), over 16.7 ms: %d" % [what, ms.size(),
			ms[ms.size() / 2], ms[int(ms.size() * 0.99)], top, worst, ms.filter(func(t): return t > 16.7).size()])
