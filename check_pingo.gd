# Checks Marysia's walk with Pingo to the pitch (characters/marysia/dog_walk.gd): they leave by the front door, walk
# the street, he digs in the molehills, they come home; neither goes through anything solid, his paws stay where they
# were put; the unseen part of the street is skipped; fog, the siren, the player in the way, a talk, the story's days.
# Takes pictures into out/godot/pingo_*.png when it is not headless.
# Run (all parts side by side, about a minute each):
#      Godot_console --headless --fixed-fps 60 --path godot --script ../check_pingo.gd -- --no-story --part=leave|street|pitch|home|rules|meet
#      and with the story: ... -- --siren=112 --fog-time=6 --night-time=10 --part=story
# Pictures: the same without --headless, with --disable-vsync.
extends SceneTree

var game: Node
var cam: Camera3D
var out := ""
var m: Node                                      # marysia.gd
var w: Node                                      # dog_walk.gd
var p: Node                                      # Pingo
var failed: Array[String] = []
var touched := {}
var probing := false
var worst := {"dog": 0.0, "paw": 0.0, "stair": 0.0, "float": 0.0, "step": 0.0, "hall": 0.0}
var when := {}
var before := Vector3.INF
var jumps := 0
var luna_gap := INF
var follow := Callable()
var acts := {}
var barks := {}
var orders := 0                                  # how often she has sent him
var was_called := false
var fastest := 0.0
var highest := 0.0


func _initialize():
	run.call_deferred()


func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.render_loop_enabled = true           # nothing is drawn between the pictures, that is what takes the time
	for i in 14:                                         # shadows and the light need a few frames
		await physics_frame
		_probe()
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/pingo_" + name + ".png")
	RenderingServer.render_loop_enabled = false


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


func _probe() -> void:
	if follow.is_valid():
		follow.call()
	if p.voice.playing:
		barks[p.bark_name] = true
	if w.act != "":
		acts[w.act] = true
	if w.called > 0.0 and not was_called:
		orders += 1
	was_called = w.called > 0.0
	fastest = maxf(fastest, p.speed)
	if not p.leap.is_empty():
		highest = maxf(highest, p.global_position.y - p.leap["to"].y)
	if not probing or w.state == "off":
		before = Vector3.INF
		return
	var step := 0.0 if before == Vector3.INF else before.distance_to(p.global_position)
	before = p.global_position
	if step > 1.0:
		jumps += 1
	else:
		_worst("step", step)
	var body := CapsuleShape3D.new()
	body.radius = 0.22
	body.height = 1.2
	_solid(body, Transform3D(Basis(), m.global_position + Vector3(0, 0.95, 0)), "Marysia")
	if m.global_position.z < 2.9 and absf(m.global_position.x) < 0.85:
		_worst("hall", absf(m.global_position.y - 0.69))
	var luna: Node3D = m.door.luna
	if luna and w.state != "open_out":
		var gap := Vector2(luna.global_position.x - p.global_position.x, luna.global_position.z - p.global_position.z).length()
		if gap < luna_gap and absf(luna.global_position.y - p.global_position.y) < 0.4:
			luna_gap = gap
			when["luna"] = "%s, he %s she %s" % [w.state, p.global_position.snappedf(0.01), luna.global_position.snappedf(0.01)]
	var ball := SphereShape3D.new()
	ball.radius = 0.10
	for z: float in [-0.20, 0.0, 0.18]:
		_solid(ball, Transform3D(Basis(), p.global_transform * Vector3(0, 0.36, z)), "Pingo")
	if w.state in ["out", "back"] and not w.hurry and m.global_position.x < 219.0:
		_worst("dog", m.global_position.distance_to(p.global_position))
	if p.sit > 0.0 or p.dig > 0.0 or w.state_time < 0.05:
		return
	for k: String in p.paws:
		if p.paws[k].swing >= 1.0:
			var paw := "Paw" if k[0] == "F" else "Foot"
			var at: Vector3 = p.sk.global_transform * p.sk.get_bone_global_pose(p.bone[paw + k[1]]) * _sole(k)
			_worst("stair" if p.hop > 0.0 else "paw", at.distance_to(p.paws[k].place), k)
			var ground: float = p._ground(p.paws[k].place)
			_worst("float", absf(p.paws[k].place.y - ground), k)


# the point of a paw's bone that rests on the ground
func _sole(k: String) -> Vector3:
	return Vector3(0, -0.0835, 0.0247) if k[0] == "F" else Vector3(0, -0.1278, 0.0179)


func _worst(what: String, d: float, which := "") -> void:
	if d > worst[what]:
		worst[what] = d
		when[what] = "%s %s %.1f s %s, she %s he %s speed %.2f" % [w.state, w.act, w.state_time, which, m.global_position.snappedf(0.01),
				p.global_position.snappedf(0.01), p.speed]


func _solid(shape: Shape3D, at: Transform3D, who: String) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = at
	q.exclude = [m.body_col.get_rid(), p.body.get_rid()]
	for hit in game.get_world_3d().direct_space_state.intersect_shape(q, 8):
		var what: String = hit["collider"].name
		if what == "Ewonka":                     # she smokes on the landing, they pass her shoulder to shoulder
			continue
		if what in ["Door_col", "Walls_col", "Steps_col"] and at.origin.z < 5.0 and at.origin.x < 1.0:
			continue                             # the real door is front_door.gd's; the old block still stops the player
		touched[who + " in " + str(game.get_path_to(hit["collider"]))] = at.origin.snappedf(0.1)


# she sets out as she does by herself, or stands with him somewhere on the way
func begin() -> void:
	m._set_state("home")
	m.wait = 0.0
	m.visible = false
	w.walk_next = true
	await until(func(): return m.state == "dog_walk", 8)


func put(x: float, way: Vector3) -> void:
	await begin()
	m.door.tween.kill()
	m.door.swing(0.0, 0.1)
	w._put(x, way)
	w._set_state("out")
	if way == Vector3.RIGHT:
		m.path.assign(w.WAY.slice(w.LAST_ROAD))
	else:
		w._turn_back()


func run():
	seed(5)
	root.size = Vector2i(1280, 800)
	out = ProjectSettings.globalize_path("res://../out/godot")
	DirAccess.make_dir_recursive_absolute(out)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 10:
		await physics_frame
	m = game.get_node("Marysia")
	w = m.dog_walk
	p = w.pingo
	cam = Camera3D.new()
	game.add_child(cam)
	cam.current = true
	game.get_node("Hud").visible = false
	for n in game.find_children("*", "Node", true, false):       # nobody goes to the gallery meanwhile
		if n.get_script() == load("res://gallery/visits.gd"):
			n.cooldown = 1e6
	var part := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.trim_prefix("--part=")
	if not part in ["leave", "street", "pitch", "home", "rules", "story", "meet"]:
		print("--part=leave|street|pitch|home|rules|story|meet")
		quit(1)
		return
	if DisplayServer.get_name() != "headless":
		for i in 5:
			await process_frame
		RenderingServer.render_loop_enabled = false
	await call("_" + part)
	print("RESULT %s: " % part, "OK" if failed.is_empty() else "FAILED %s" % [failed])
	quit(0 if failed.is_empty() else 1)


func _summary() -> void:
	check("went through nothing solid: %s" % touched, touched.is_empty())
	check("Pingo stays near her (%.2f m: %s)" % [worst["dog"], when.get("dog")], worst["dog"] < 5.5)
	check("paws stay where they were put (%.3f m: %s)" % [worst["paw"], when.get("paw")], worst["paw"] < 0.10)
	if worst["stair"] > 0.0:                     # each step is half as high as his legs are long
		check("on the steps (%.3f m: %s)" % [worst["stair"], when.get("stair")], worst["stair"] < 0.30)
	check("paws on the ground (%.3f m: %s)" % [worst["float"], when.get("float")], worst["float"] < 0.03)
	check("she stands on the floor of the hall (%.3f m: %s)" % [worst["hall"], when.get("hall")], worst["hall"] < 0.02)
	print("nearest to Luna: %.2f m (%s)" % [luna_gap, when.get("luna")])
	check("no leaps (%.3f m a step: %s)" % [worst["step"], when.get("step")], worst["step"] < 0.09)


# from the hall to the street, the player looking on
func _leave() -> void:
	check("Pingo is not to be seen before", not p.is_visible_in_tree() and p.body.get_child(0).disabled)
	look(Vector3(3.2, 1.6, 9.4), Vector3(0, 0.8, 3.6), 45)
	await begin()
	check("she goes with the dog", w.state == "open_out" and p.is_visible_in_tree() and m.visible)
	check("the yellow ball in his mouth", p.carries and p.ball.is_visible_in_tree())
	probing = true
	await until(func(): return p.global_position.z > 2.6, 8)
	await shot("1_door")
	await until(func(): return p.global_position.z > 4.4, 8)
	await shot("2_steps")
	check("they come to the street", await until(func(): return w.state == "out" and m.global_position.x > 2.0, 14))
	check("the door shuts behind them", await until(func(): return m.door.angle > -0.05, 4))
	follow = func(): look(m.global_position + Vector3(3.0, 0.95, 1.2), p.global_position + Vector3(-0.2, 0.55, 0.3), 42)
	await until(func(): return m.global_position.x > 10.0, 14)
	await shot("3_street")
	follow = func(): look(p.global_position + Vector3(0.7, 0.5, 2.2), p.global_position + Vector3(0, 0.4, 0.2), 48)
	await wait(1.0)
	await shot("4_ball")
	follow = func(): look(m.global_position + Vector3(-3.6, 1.7, 1.0), m.global_position + Vector3(1.0, 0.7, -0.2), 50)
	await until(func(): return m.global_position.x > 26.0, 14)
	await shot("5_behind")
	check("in front of the player nothing is skipped", jumps == 0)
	_summary()


# the whole street with the player walking along, eight times as fast in the test's own time
func _street() -> void:
	await put(14.0, Vector3.RIGHT)
	probing = true
	follow = func(): look(m.global_position + Vector3(-4.0, 1.7, 1.5), m.global_position + Vector3(1.0, 0.8, 0), 55)
	check("they reach the pitch", await until(func(): return w.state == "pitch", 175))
	check("nothing skipped while the player walks along", jumps == 0)
	_summary()


func _pitch() -> void:
	look(Vector3(229.8, 1.7, 2.4), Vector3(226.4, 0.6, 6.0), 60)
	await put(214.0, Vector3.RIGHT)
	probing = true
	await until(func(): return m.global_position.z < 4.9, 14)
	await shot("6_entrance")
	check("they reach the pitch", await until(func(): return w.state == "pitch", 14))
	w.greeted = true                             # rules checks the greeting; her voice keeps real time and would hold her here
	var whole: Array = w.todo.duplicate()
	check("three molehills to visit: %s" % [whole], whole.size() == 3)
	check("the ball lies on the grass", w.dropped.visible and not p.carries)
	var at: Vector3 = w.hills.hills[whole[0]]["at"]
	follow = func():
		var d: Vector3 = (p.global_position - at) * Vector3(1, 0, 1)
		var hers: Vector3 = (m.global_position - at) * Vector3(1, 0, 1)
		var side := d.normalized().rotated(Vector3.UP, 1.15 if d.cross(hers).y < 0.0 else -1.15)      # not where she stands
		look(at + side * 1.9 + Vector3(0, 0.95, 0), at + Vector3(0, 0.12, 0) + d * 0.5, 50)
	check("he waits for her word", w.act == "order" and w.hills.hills[whole[0]]["dug"] == 0.0)
	var before_her := func(): look(m.global_position + Vector3(2.6, 1.5, -3.4), (m.global_position + p.global_position) / 2.0 + Vector3(0, 0.75, 0), 55)
	var beside := follow
	follow = before_her
	check("she sends him: %s" % m.sub_label.text, await until(func(): return w.called > 0.0, 9) and m.last_mutter_key == "pingo_szukaj" and m.sub_label.text.contains("Szukaj kreta"))
	await until(func(): return w.called < 1.0, 3)
	check("her arm points (%.2f)" % m.parts["shoulder_r"].rotation.x, m.points and m.parts["shoulder_r"].rotation.x > 1.0)
	await shot("7_order")
	check("off he goes", await until(func(): return w.act == "run", 4) and p.mad)
	follow = func():
		var way: Vector3 = _flat(at - p.global_position).normalized()
		look(at + way.rotated(Vector3.UP, 1.9) * 2.6 + Vector3(0, 0.9, 0), at - way * 0.6 + Vector3(0, 0.3, 0), 55)
	check("he throws himself at it", await until(func(): return w.act == "pounce", 5) and fastest > 3.5)
	follow = Callable()
	await until(func(): return p.leap.get("t", 1.0) > 0.02, 1)
	await shot("7b_leap")
	check("he digs at once", await until(func(): return w.act == "dig" and p.dig > 0.9, 1.2))
	print("top speed %.2f m/s, leap %.2f m high" % [fastest, highest])
	follow = beside
	await until(func(): return w.hills.hills[whole[0]]["dug"] > 0.25, 9)
	await shot("8_digs")
	await until(func(): return w.act == "peek" and w.act_time > 0.8, 25)
	await shot("9_peeks")
	await until(func(): return w.act == "dig" and w.hills.hills[whole[0]]["dug"] > 0.85, 25)
	await shot("10_digs")
	var far := _flat(m.global_position - at).length()
	check("she stands by and watches (%.2f m)" % far, far > 1.2 and far < 3.2 and (-m.global_basis.z).dot((p.global_position - m.global_position).normalized()) > 0.8)
	check("a hole where the heap was", await until(func(): return w.hills.hills[whole[0]]["dug"] >= 1.0, 20))
	var used: int = w.hills.hills[whole[0]]["used"]
	check("soil thrown about: %d clods" % used, used > 150)
	check("he listens for the mole", await until(func(): return w.act == "listen" and w.act_time > 1.0, 8))
	await shot("11_listens")
	follow = Callable()
	look(at + Vector3(0.9, 0.9, 1.1), at, 45)
	await until(func(): return w.act == "run", 5)
	await wait(1.5)
	await shot("12_hole")
	follow = func(): look(p.global_position + Vector3(2.6, 1.3, 2.8), p.global_position + Vector3(0, 0.3, 0), 50)
	await until(func(): return w.act == "dig" and w.todo.size() == 2, 25)
	await wait(2.0)
	await shot("13_second")
	check("the mole throws up a new heap", await until(func(): return w.act == "listen" and w.todo.size() == 2 and w.hills.hills[whole[2]]["risen"] > 0.0, 40))
	check("he digs there too", await until(func(): return w.act == "dig" and w.todo.size() == 1, 25))
	check("he comes to her and sits", await until(func(): return w.act == "sit" and p.sit > 0.9, 50))
	follow = func(): look(p.global_position + (p.global_basis.z + p.global_basis.x * 0.8) * 1.5 + Vector3(0, 0.75, 0), p.global_position + Vector3(0, 0.4, 0), 50)
	await wait(1.0)
	await shot("14_sits")
	check("holes dug: %d" % w.done, w.done == 3)
	check("she sent him to each of them: %d" % orders, orders == 3)
	check("he fetches the ball and they go", await until(func(): return w.state == "back", 25) and p.carries and not w.dropped.visible)
	print("acts: ", acts.keys(), " barks: ", barks.keys())
	await until(func(): return m.global_position.x < 219.0, 25)
	check("the holes remain", w.hills.hills[whole[0]]["dug"] == 1.0)
	_summary()


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _home() -> void:
	look(Vector3(4.2, 1.7, 10.4), Vector3(0, 0.7, 4.4), 50)
	await put(12.0, Vector3.LEFT)
	probing = true
	check("they come to the door", await until(func(): return w.state == "open_in", 25))
	check("they go in", await until(func(): return w.state == "enter", 12))
	await until(func(): return p.global_position.z < 4.2, 10)
	await shot("15_home")
	check("both are at home", await until(func(): return m.state == "home", 16))
	check("nobody left outside", not m.visible and not p.is_visible_in_tree() and p.body.get_child(0).disabled)
	check("the door is shut", await until(func(): return m.door.angle > -0.02, 3))
	check("next time the shop", not w.walk_next and not w.due())
	m.wait = 0.0
	check("she goes for the mayonnaise", await until(func(): return m.state == "to_shop", 12) and not p.is_visible_in_tree())
	_summary()


# a day of the story: the walk, the siren, fog and night at home, a new day; not on Friday, not in the last minute and a half
func _story() -> void:
	var story := game.get_node("Outbreak")
	look(Vector3(-60, 1.7, 9.6), Vector3(-80, 1.5, 9.6))
	check("a day in the story, %.0f s left" % story.left, story.phase == "day" and story.left > 100.0)
	await begin()
	check("she goes with the dog", w.state != "off")
	probing = true
	await until(func(): return w.state == "pitch", 40)
	follow = func(): look(m.global_position + Vector3(3.0, 1.7, 4.0), m.global_position + Vector3(0, 0.8, 0), 60)      # the player is there
	check("the siren calls them home", await until(func(): return w.hurry, 115) and w.state == "back")
	check("with the player beside them they walk", await until(func(): return m.global_position.x < 205.0, 40) and jumps <= 1)
	follow = Callable()
	look(Vector3(-60, 1.7, 9.6), Vector3(-80, 1.5, 9.6))
	check("then at home, both", await until(func(): return m.state == "home", 8) and not p.is_visible_in_tree())
	await until(func(): return story.phase == "night", 60)
	check("at night they stay there", m.state == "home" and story.phase == "night")
	await until(func(): return story.phase == "day" and not story.busy, 60)
	m.wait = 0.0                                 # else she stays in for up to 70 s, longer than this short night
	story.left = 200.0
	var went := await until(func(): return m.state != "home", 40)      # Ewonka or Luna may be in the door
	check("in the morning the dog first (%s after %.1f s)" % [m.state, m.state_time], went and m.state == "dog_walk")
	story.left = 95.0
	w.walk_next = true
	check("too late in the day: no walk", not w.due())
	story.left = 200.0
	story.chapter = story.Chapter.FRIDAY
	check("not on Friday", not w.due())
	story.chapter = story.Chapter.FREE
	check("otherwise yes", w.due())
	_summary()


func _rules() -> void:
	var weather := game.get_node("Atmosphere")
	# 1. nobody looks: the street is skipped, both together
	look(Vector3(-60, 1.7, 9.6), Vector3(-80, 1.5, 9.6))
	await begin()
	probing = true
	check("unseen they are soon near the pitch", await until(func(): return w.state == "out" and m.global_position.x > 200.0, 16))
	check("both of them", p.global_position.distance_to(m.global_position) < 2.0 and jumps == 1)
	# 2. the player close by, looking away for a moment: nothing skipped
	jumps = 0
	await put(60.0, Vector3.RIGHT)
	jumps = 0
	before = Vector3.INF
	follow = func(): look(m.global_position + Vector3(-15, 1.7, 1), m.global_position + Vector3(-30, 1.7, 1))
	await wait(6.0)
	check("not beside a player who looks away", jumps == 0)
	# 3. the player in the way
	follow = Callable()
	w.greeted = false
	look(m.global_position + Vector3(4.0, 1.7, 0), m.global_position + Vector3(0, 1.4, 0))
	check("she stops and says hello", await until(func(): return w.halt > 0.0, 6) and m.voice.playing)
	await until(func(): return m.can_talk, 3)
	check("[E] works", m.can_talk)
	m.start_dialogue()
	await wait(3.0)
	check("she talks", m.state == "talk" and m.dialogue != null)
	check("he sits down meanwhile", await until(func(): return p.sit > 0.9, 6))
	await shot("16_talk")
	m.dialogue.close() if m.dialogue.has_method("close") else m._on_dialogue_closed()
	await wait(0.5)
	check("the walk goes on after it", m.state == "dog_walk" and w.state == "out")
	look(m.global_position + Vector3(0, 1.7, 6.0), m.global_position)
	var x: float = m.global_position.x
	await wait(7.0)
	check("and they walk (%.1f m)" % (m.global_position.x - x), m.global_position.x > x + 2.0)
	# 4. fog while he digs, the player beside them
	await put(214.0, Vector3.RIGHT)
	follow = func(): look(m.global_position + Vector3(2.5, 1.7, 3.5), m.global_position + Vector3(0, 0.8, 0), 60)
	await until(func(): return w.act == "dig" and p.dig > 0.9, 45)
	weather.set_mode("fog")
	await wait(0.3)
	check("fog: he stops digging, they turn back", w.state == "back" and w.hurry and not p.want_dig and not w.dropped.visible)
	check("he runs with her", await until(func(): return m.global_position.x < 212.0, 25) and p.global_position.distance_to(m.global_position) < 5.0)
	follow = Callable()
	look(Vector3(120, 1.7, 9.6), Vector3(100, 1.5, 9.6))
	check("unseen they are at home", await until(func(): return m.state == "home", 6) and not p.is_visible_in_tree())
	await wait(3.0)
	check("in the fog they stay there", m.state == "home")
	# 5. morning: first of all the dog
	weather.set_mode("day")
	m.wait = 0.5
	check("a new day begins with the walk", await until(func(): return m.state == "dog_walk", 8))
	# 6. fog in the doorway
	await until(func(): return w.state == "leave", 4)
	weather.set_mode("fog")
	check("fog at the door: back in", await until(func(): return m.state == "home", 25) and not p.is_visible_in_tree())
	weather.set_mode("day")
	w.walk_next = false
	# 7. the shop errand is as it was
	check("then the shop", not w.due())
	_summary()


# Marian and Granda walk to Jacek and back over the same pavement: nobody walks through anybody
func _meet() -> void:
	var marian: Node = game.get_node("Marian")
	var o: Node = marian.outing
	var g: Node3D = o.granda
	var j := game.get_node("Walker")
	marian.frozen = false
	marian.idle_left = 1e6
	look(Vector3(4.0, 6.0, 22.0), Vector3(2, 0, 6), 60)
	for c: Array in [["she comes out, he walks to Jacek", true, 7.0, false], ["she comes out, he walks home", true, -3.5, true],
			["she comes home, he walks to Jacek", false, 9.0, false], ["she comes home, he walks home", false, -6.0, true],
			["the same, he is farther off", false, -8.0, true]]:
		if c[1]:
			await begin()
		else:
			await put(16.0, Vector3.LEFT)
		j._set_state("stand")
		j.stand_left = 500.0
		j.sing_left = 500.0
		marian.go_out()
		var yaw := -PI / 2 if c[3] else PI / 2
		o.man.global_position = Vector3(c[2], 0.06, 6.42)
		o.man.rotation.y = yaw
		for f in o.foot.values():
			f.put(o.man.global_transform)
		g.place(Vector3(c[2], 0.06, 7.0), yaw + PI)
		o.trail.assign([o.man.global_position + o.man.global_basis.z * 1.5, o.man.global_position])
		o.gate.held = true
		o.gate.set_open(1.0)
		o._set_state("back" if c[3] else "walk")
		if not c[3]:
			o.path.assign([Vector3(-11.05, 0, 6.55)])
		g.queue.clear()
		var least := [INF]
		follow = func(): least[0] = minf(least[0], _room(o.man, g))
		var there := await until(func(): return w.state == "enter" or w.state == "out" and m.global_position.x > 13.0, 45)
		follow = Callable()
		check("%s: %.2f m between them" % [c[0], least[0]], there and least[0] > 0.05)
		o.abort()
		w._finish()
		await wait(0.5)


# how much is left between Marysia or Pingo and Marian or Granda; the dogs are long
func _room(man: Node3D, g: Node3D) -> float:
	var her := Vector2(m.global_position.x, m.global_position.z)
	var him := Vector2(man.global_position.x, man.global_position.z)
	var a := _long(p, -0.30, 0.42)
	var b := _long(g, -0.38, 0.50)
	var q := Geometry2D.get_closest_points_between_segments(a[0], a[1], b[0], b[1])
	return minf(minf(her.distance_to(him) - 0.44, q[0].distance_to(q[1]) - 0.28),
			minf(her.distance_to(Geometry2D.get_closest_point_to_segment(her, b[0], b[1])) - 0.38,
			him.distance_to(Geometry2D.get_closest_point_to_segment(him, a[0], a[1])) - 0.34))


func _long(dog: Node3D, back: float, front: float) -> Array[Vector2]:
	var u := dog.to_global(Vector3(0, 0, back))
	var v := dog.to_global(Vector3(0, 0, front))
	return [Vector2(u.x, u.z), Vector2(v.x, v.z)]
