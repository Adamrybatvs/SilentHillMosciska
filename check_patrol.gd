# Pan Awokado walking the village (characters/awokado/patrol.gd): away by day and in the investigation,
# strolls in the fog and talks on E, clubs one spider at a time at night and shouts.
# Godot --headless --path godot --fixed-fps 60 --script ../check_patrol.gd -- --shots= --no-story
# --part=night4 plays a 4-minute night with the player walking about and counts his kills.
# Without --headless the main test also saves out/awokado/*.png.
extends SceneTree

var game: Node
var player: Node
var patrol: Node
var spiders: Node
var sanity: Node
var atmo: Node
var ok := true
var windowed := DisplayServer.get_name() != "headless"
var road := Vector3(-30.0, 1.7, 11.0)


func _initialize():
	run.call_deferred()


func expect(what: String, cond: bool) -> void:
	print(("ok    " if cond else "FAIL  ") + what)
	ok = ok and cond


func wait(seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		await physics_frame


## Waits until `cond` is true, at most `seconds`; returns the seconds it took, or -1.
func until(cond: Callable, seconds: float) -> float:
	for i in ceili(seconds * 60.0):
		if cond.call():
			return i / 60.0
		await physics_frame
	return -1.0


func press(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame
		await process_frame


func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func him() -> Vector3:
	return patrol.man.global_position


func nav(p: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(spiders.nav_map, p)


func clear_spiders() -> void:
	for s in spiders.spiders + spiders.hunters:
		s.set_active(false)
	spiders.chaser = null
	spiders.attacker = null
	spiders.rest = 0.0
	spiders.grace = 0.0


func hunter(i: int, at: Vector3) -> Node3D:
	var h: Node3D = spiders.hunters[i]
	h.place_hunter(nav(at))
	h.pause_left = 600.0                     # stands where it is put
	return h


## Him on the road `ahead` metres in front of the player (who looks east), both on the ground.
func meet(ahead: float) -> void:
	player.place(road, Vector3.RIGHT)
	await wait(0.2)
	patrol.place(nav(player.global_position + Vector3(ahead, 0, 0)))
	patrol.pause_left = 60.0
	patrol.man.rotation.y = PI / 2
	for f in patrol.foot.values():
		f.put(patrol.man.global_transform)


func look_at_point(at: Vector3) -> void:
	var to: Vector3 = at - player.cam.global_position
	player.rotation.y = atan2(-to.x, -to.z)
	player.cam.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())


## Saves what a camera beside him sees: from the front and from the side.
func shots(title: String, freeze := false) -> void:
	if not windowed:
		return
	DirAccess.make_dir_recursive_absolute("../out/awokado")
	if freeze:
		paused = true
	var fwd: Vector3 = -patrol.man.global_basis.z
	var right: Vector3 = patrol.man.global_basis.x
	var cam := Camera3D.new()
	cam.process_mode = Node.PROCESS_MODE_ALWAYS
	game.add_child(cam)
	cam.fov = 45.0
	for view: Array in [["front", fwd * 3.6 + right * 0.5], ["side", right * 3.8 + fwd * 0.7]]:
		cam.global_position = him() + view[1] + Vector3(0, 1.45, 0)
		cam.look_at(him() + Vector3(0, 1.05, 0) + fwd * 0.4)
		cam.current = true
		for i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("../out/awokado/%s_%s.png" % [title, view[0]])
	player.cam.current = true
	cam.queue_free()
	paused = false


func run():
	if windowed:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH, true)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await wait(0.5)
	player = game.get_node("Player")
	patrol = game.get_node("AwokadoPatrol")
	spiders = game.get_node("Spiders")
	sanity = game.get_node("Sanity")
	atmo = game.get_node("Atmosphere")
	var up := await until(func(): return patrol.ready_to_walk and spiders.nav_ok, 20.0)
	expect("ready", up >= 0.0)
	if "--part=night4" in OS.get_cmdline_user_args():
		await four_minutes()
	else:
		await by_day_and_fog()
		await by_night()
		await rules()
	print("RESULT: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)


func by_day_and_fog() -> void:
	player.place(road, Vector3.RIGHT)
	await wait(0.5)
	expect("by day he is not there", not patrol.out and not patrol.man.visible and patrol.shape.disabled and not patrol.talk.enabled)

	atmo.set_mode("fog")
	var took := await until(func(): return patrol.out, 8.0)
	var away := flat(him(), player.global_position)
	expect("in the fog he appears after %.1f s, %.0f m away" % [took, away], took >= 0.0 and away >= 17.5 and away <= 40.5)
	expect("out of the player's sight", patrol._unseen(him()))

	var walked := 0.0
	var farthest := 0.0
	var off_ground := 0.0
	var gaps := 0                                          # frames with no ground under him at all
	var gap_at := Vector3.ZERO
	var walls := 0
	var slid := 0.0
	var short := 0.0
	var finite := true
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var chest := SphereShape3D.new()
	chest.radius = 0.15
	var was := him()
	var planted := {}
	for i in 60 * 40:
		await physics_frame
		if not patrol.out:
			was = Vector3.INF
			continue
		var at := him()
		finite = finite and at.is_finite() and patrol.stick.global_transform.is_finite() \
				and patrol.parts["elbow_l"].global_transform.is_finite() and patrol.parts["knee_l"].global_transform.is_finite()
		if was != Vector3.INF:
			walked += flat(at, was)
		was = at
		farthest = maxf(farthest, flat(at, player.global_position))
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + Vector3.DOWN * 1.5, 1))
		if down.is_empty():
			gaps += 1
			gap_at = at
		else:
			off_ground = maxf(off_ground, absf(down.position.y - at.y))
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = chest
		q.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 1.15)
		q.collision_mask = 1
		walls += int(not space.intersect_shape(q, 1).is_empty())
		# a planted shoe stays where it is, and the leg gets there
		for side: String in ["l", "r"]:
			var f = patrol.foot[side]
			var ankle: Vector3 = patrol.parts["foot_" + side].global_position
			if f.swing >= 1.0:
				short = maxf(short, flat(ankle, f.place))
				if planted.has(side) and flat(planted[side][0], f.place) < 0.001:
					slid = maxf(slid, flat(ankle, planted[side][1]))
				else:
					planted[side] = [f.place, ankle]
			else:
				planted.erase(side)
		if i == 60 * 12 or i == 60 * 20:
			if patrol.speed > 0.8 and windowed:
				await shots("fog_walk")
	expect("40 s in the fog: walked %.0f m, at most %.0f m from the player" % [walked, farthest], walked > 12.0 and farthest < 45.0)
	expect("on the ground (off by at most %.2f m, %d frames over a seam, last at %s), in no wall (%d frames)" % [off_ground, gaps, gap_at, walls],
			off_ground < 0.2 and gaps < 6 and walls < 12)
	expect("feet: ankle off its place by %.3f m at most, a planted one slid %.3f m" % [short, slid], short < 0.06 and slid < 0.08)
	expect("no NaNs", finite)

	# the talk
	await meet(2.0)
	await wait(0.3)
	look_at_point(patrol.talk.global_position)
	await wait(0.4)
	expect("prompt: '%s'" % player.use_hint.text, player.focus == patrol.talk and player.use_hint.text == "[E]  Pogadaj z Panem Awokado")
	await press(KEY_E)
	await wait(1.0)
	var box: Node = patrol.dialogue
	expect("E opens the talk, the player stands", is_instance_valid(box) and box.node_id == "wejscie" \
			and not player.is_physics_processing() and patrol.act == "talk")
	var to: Vector3 = player.global_position - him()
	expect("he turns to the player", (-patrol.man.global_basis.z).dot(to.normalized()) > 0.95)
	await shots("fog_talk")
	atmo.set_mode("night")
	await wait(0.3)
	expect("nightfall closes the talk and gives control back", not is_instance_valid(box) and player.is_physics_processing() \
			and player.is_processing_unhandled_input())


func by_night() -> void:
	expect("at night he stays", patrol.out and patrol.man.visible and patrol.lamp.light_energy > 0.3)
	expect("he lets the night settle first (%.0f s)" % patrol.rest, patrol.rest > 5.0)
	clear_spiders()
	await meet(5.0)
	look_at_point(patrol.talk.global_position)
	await wait(0.2)
	look_at_point(patrol.talk.global_position)

	# at night E gets only a word
	await meet(2.0)
	await wait(0.2)
	look_at_point(patrol.talk.global_position)
	await wait(0.4)
	await press(KEY_E)
	await wait(0.2)
	expect("at night E: says %s, no window" % patrol.line_key, patrol.line_key == "seria" and not is_instance_valid(patrol.dialogue) \
			and player.is_physics_processing())

	await meet(9.0)
	await wait(1.0)
	await shots("night_stand", true)
	player.place(road, Vector3.RIGHT)
	look_at_point(patrol.talk.global_position)

	# a hunter near him, after the player
	clear_spiders()
	var h := hunter(0, him() + Vector3(6.0, 0, 0))
	spiders.chaser = h
	patrol.rest = 0.0
	sanity.madness = 0.0
	patrol.stoisz_left = 600.0                 # nothing more urgent than his boast
	patrol.line_key = ""
	var before: int = spiders.score
	var kills: int = patrol.kills
	var hands := [9.0, 9.0]
	var tip := 9.0
	var taken := {}
	var took := -1.0
	for i in 60 * 9:
		await physics_frame
		if patrol.act == "swing":
			if windowed and patrol.swing_t >= 0.28 and not taken.has("up"):
				taken["up"] = true
				await shots("windup", true)
			if patrol.struck and not taken.has("blow"):
				taken["blow"] = true
				var axis: Vector3 = patrol.stick.global_basis.y.normalized()
				var from: Vector3 = patrol.stick.global_position
				for k in 2:
					var rel: Vector3 = patrol._grip_point(["r", "l"][k]) - from
					hands[k] = (rel - axis * rel.dot(axis)).length()
				tip = (from + axis * 1.05).distance_to(h.global_position + Vector3.UP * 0.2)
				await shots("blow", true)
		if h.state == "crushed":
			took = i / 60.0
			break
	expect("he clubs the hunter after %.1f s" % took, took >= 0.0 and patrol.kills == kills + 1)
	expect("both hands on the stick at the blow (%.3f and %.3f m off)" % hands, hands[0] < 0.01 and hands[1] < 0.03)
	expect("the end of the stick %.2f m from the spider" % tip, tip < 0.6)
	expect("score unchanged, chaser released", spiders.score == before and spiders.chaser == null and spiders.attacker == null)
	var boast := await until(func(): return patrol.line_key.begins_with("trafiony_"), 6.0)
	expect("then: '%s'" % patrol.line_key, boast >= 0.0)

	# one blow, then he rests
	var others := [hunter(1, him() + Vector3(4.0, 0, 0)), hunter(2, him() + Vector3(-4.0, 0, 0))]
	await wait(10.0)
	expect("resting: no second kill in 10 s (%d left of 2)" % others.filter(func(s): return s.state != "crushed").size(), patrol.kills == kills + 1)
	var next := await until(func(): return patrol.kills == kills + 2, 12.0)
	expect("after the rest the next one, %.1f s later" % next, next >= 0.0)


func rules() -> void:
	# shouts
	clear_spiders()
	await meet(9.0)
	patrol.rest = 600.0
	sanity.madness = 0.0
	await until(func(): return patrol.line_left <= 0.0, 6.0)
	patrol.plecy_left = 0.0
	var h := hunter(0, player.global_position + Vector3(-12.0, 0, 0))     # the player looks east
	h.state = "chase"
	h.last_seen = h.global_position
	h.lost_t = -600.0
	spiders.chaser = h
	await wait(0.1)
	expect("a hunter behind: '%s'" % patrol.sub_label.text, patrol.line_key.begins_with("plecy_") and patrol.sub_box.visible)
	clear_spiders()
	player.place(road, Vector3.RIGHT)
	await until(func(): return patrol.line_left <= 0.0, 6.0)
	patrol.stoisz_left = 0.0
	patrol.line_key = ""
	spiders.still_t = 0.0
	var took := await until(func(): return patrol.line_key == "stoisz", 7.0)
	expect("standing still: 'stoisz' after %.1f s" % took, took >= 4.0 and took < 5.5)
	await until(func(): return patrol.line_left <= 0.0, 6.0)
	clear_spiders()
	h = hunter(0, player.global_position + Vector3(20.0, 0, 0))
	patrol.line_key = ""
	spiders.release_attack(h, true)
	took = await until(func(): return patrol.line_key == "wstawaj", 4.0)
	expect("after a bite: 'wstawaj' after %.1f s" % took, took >= 1.0 and took < 1.6)
	sanity.madness = 0.0
	clear_spiders()

	# the last minute
	var script := GDScript.new()
	script.source_code = "extends Node\nvar chapter := 0\nvar phase := \"night\"\nvar left := 59.0\nfunc restart_night() -> void:\n\tpass\n"
	script.reload()
	var story: Node = script.new()
	story.name = "Outbreak"
	game.add_child(story)
	took = await until(func(): return patrol.line_key == "doliczony", 8.0)
	expect("under a minute left: 'doliczony'", took >= 0.0 and patrol.doliczony_said)

	# game over
	await meet(9.0)
	var old := him()
	sanity.hurt(100.0)
	await create_timer(0.2, true).timeout
	sanity.restart()
	expect("after GAME OVER he is taken off, 'doliczony' free again", not patrol.out and not patrol.doliczony_said)
	took = await until(func(): return patrol.out, 8.0)
	expect("and placed anew, %.0f m from the old place" % flat(old, him()), took >= 0.0 and flat(him(), player.global_position) >= 17.5)

	# day, and the investigation
	atmo.set_mode("day")
	await wait(0.3)
	expect("gone by day", not patrol.out and not patrol.man.visible and patrol.shape.disabled)
	story.chapter = 4
	story.phase = "fog"
	atmo.set_mode("fog")
	await wait(3.0)
	expect("not in the investigation (chapter 4)", not patrol.out)
	story.chapter = 0
	took = await until(func(): return patrol.out, 8.0)
	expect("there once it is over", took >= 0.0)
	story.queue_free()


## A whole night: the player walks from place to place (never bitten to death), the pack hunts as it likes.
func four_minutes() -> void:
	player.place(road, Vector3.RIGHT)
	await wait(0.3)
	atmo.set_mode("night")
	var down := InputEventKey.new()
	down.keycode = KEY_W
	down.physical_keycode = KEY_W
	down.pressed = true
	Input.parse_input_event(down)
	var way := PackedVector3Array()
	var at_i := 0
	var bites := 0
	var last_rest := 0.0
	var walked := 0.0
	var was: Vector3 = player.global_position
	var stuck := 0.0
	var here := 0
	var seen_near := 0
	var said := {}
	var last_key := ""
	for i in 60 * 240:
		await physics_frame
		var at: Vector3 = player.global_position
		var moved := flat(at, was)
		walked += moved
		was = at
		stuck = stuck + 1.0 / 60.0 if moved < 0.005 and player.stunned <= 0.0 else 0.0
		while at_i < way.size() and flat(way[at_i], at) < 0.6:
			at_i += 1
		if at_i >= way.size() or stuck > 1.0:
			stuck = 0.0
			way = spiders.nav_path(at, nav(at + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(20.0, 40.0)))
			at_i = 1
		if at_i < way.size():
			var to := way[at_i] - at
			player.rotation.y = atan2(-to.x, -to.z)
		if spiders.rest > last_rest + 1.0:
			bites += 1
		last_rest = spiders.rest
		sanity.madness = 0.0
		if patrol.out:
			here += 1
			seen_near += int(flat(him(), at) < 25.0)
		if patrol.line_key != last_key or patrol.line_left > 0.0 and not said.has(patrol.line_key):
			last_key = patrol.line_key
			said[last_key] = said.get(last_key, 0) + 1
	print("NIGHT 240 s: kills %d, bites %d, player walked %.0f m, player score %d" % [patrol.kills, bites, walked, spiders.score])
	print("NIGHT he was out %.0f %% of the time, within 25 m %.0f %%, lines %s" % [here / 144.0, seen_near / 144.0, said])
	expect("he fights, but the night stays dangerous (%d kills)" % patrol.kills, patrol.kills >= 1 and patrol.kills <= 14)
