# Checks Henas (characters/henas): the model (2.000 m, bones, shape keys, all recordings and their timing), the
# concert (all four instruments fetched, played with the hands on them and put back, nothing jumps), the talk with a
# piece on request, the player walking onto the stage, the siren (he goes home and touches nothing on the way), the
# empty stage in fog and at night, and his return by day.
# Takes pictures into out/godot/henas_*.png.
# Run: Godot_console --path godot --script ../check_henas.gd -- --shots= --part=concert|concert2|talk|siren|hunters|perf
# (each part takes about a minute or less; two may run side by side, perf alone)
extends SceneTree

var game: Node
var cam: Camera3D
var out := ""
var h: Node
var failed: Array[String] = []
var finished := false                    # a script error ends a part early: that is no pass


func _initialize():
	run.call_deferred()


func shot(n: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/henas_" + n + ".png")


## From a point of the stage's own axes to another.
func look(from: Vector3, at: Vector3, fov := 45.0) -> void:
	cam.global_position = h.to_global(from)
	cam.look_at(h.to_global(at))
	cam.fov = fov


func wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame


func until(cond: Callable, limit: float, each := Callable()) -> bool:
	var t := 0.0
	while not cond.call() and t < limit:
		await physics_frame
		if each.is_valid():
			each.call()
		t += 1.0 / 60.0
	return cond.call()


func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed.append(what)


func run():
	out = ProjectSettings.globalize_path("res://../out/godot")
	DirAccess.make_dir_recursive_absolute(out)
	var part := "concert"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.trim_prefix("--part=")
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 10:
		await physics_frame
	h = game.get_node("Henas")
	cam = Camera3D.new()
	cam.far = 400
	game.add_child(cam)
	cam.current = true
	look(Vector3(-1.2, 1.75, -6.2), Vector3(0, 2.15, 0), 50.0)
	h.frozen = false
	h.greet_wait = 1000.0
	h._return()
	await call(part)
	check("the part ran to its end", finished)
	print("PASS " + part if failed.is_empty() else "FAILED %s: %s" % [part, failed])
	quit(0 if failed.is_empty() else 1)


# ---------------------------------------------------------------- the concert
var last := {}
var worst := {}
var off_goal := 0.0
var floating := 0.0
var heard := -1.0                      # where in the piece he was a step ago

## Every frame: how far his hands and the instrument moved, and whether the wrists are where the pose wants them.
func watch() -> void:
	var man = h.man
	var b = man.body
	# the hands follow the recording: when the game stalls, they catch up with it in one step (_music in henas.gd),
	# so a movement counts per step of the music, not per step of the game
	var steps := 1.0
	if man.playing and heard >= 0.0:
		steps = maxf(1.0, (man.track - heard) * 60.0)
	heard = man.track if man.playing else -1.0
	for n: String in ["hand_l", "hand_r", "head", "foot_l", "foot_r"]:
		var p: Vector3 = b.at[n]
		if last.has(n):
			var d: float = p.distance_to(last[n]) / steps
			if d > worst.get(n, [0.0])[0]:
				worst[n] = [d, h.plan[0][0] if h.plan else "", man.what, d * steps, steps]
		last[n] = p
	if man.playing and man.lift >= 1.0:
		var it: Transform3D = man.moves.hold(man.what, b)
		var goals: Dictionary = man.moves.hands(man.what, it, b, man.track, true, man.moves.bow(it))
		for s: String in ["l", "r"]:
			off_goal = maxf(off_goal, b.at["hand_" + s].distance_to(goals[s]["hand"].origin))
	for i in 2:
		var f = man.feet[i]
		if f.swing >= 1.0:
			floating = maxf(floating, absf(f.place.y - h._ground(f.place)))


func concert() -> void:
	var man = h.man
	# the model
	var top := 0.0
	var f: Mesh = man.face.mesh
	for v: Vector3 in f.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		top = maxf(top, v.y)
	check("two metres tall: %.3f m" % top, absf(top - 2.0) < 0.002)
	check("shape keys Speak and Blink", f.get_blend_shape_count() == 2)
	var missing := []
	for k: String in h.lines:
		if not ResourceLoader.exists("res://characters/henas/voice/%s.mp3" % k) or not man.moves.tempo["voice"].has(k):
			missing.append(k)
	var talk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://characters/henas/dialogue.json"))
	for id: String in talk["nodes"]:
		var node: Dictionary = talk["nodes"][id]
		for v: String in node["voice"]:
			if not ResourceLoader.exists("res://characters/henas/" + v) or not man.moves.tempo["voice"].has(v.get_file().get_basename()):
				missing.append(v)
		for c: Dictionary in node.get("choices", []):
			if c.has("next") and not talk["nodes"].has(c["next"]):
				missing.append(c["next"])
	check("every line has its recording, its timing and its next node %s" % [missing], missing.is_empty())
	for w: String in h.ORDER:
		var s: AudioStream = load("res://characters/henas/muzyka/%s.mp3" % w)
		var secs: float = man.moves.tempo["muzyka"][w]["loud"].size() / 30.0
		check("%s: recording %.1f s, timing %.1f s" % [w, s.get_length(), secs], absf(s.get_length() - secs) < 0.15)
	await numbers(h.ORDER.slice(0, 2))


## The other half of the concert, and that it starts again from the first instrument.
func concert2() -> void:
	h.turn_no = 2
	h.plan.clear()
	h._concert()
	await numbers(h.ORDER.slice(2))


func numbers(these: Array) -> void:
	var man = h.man
	var seen := []
	for w: String in these:
		var ok: bool = await until(func() -> bool: return man.playing, 14.0, watch)
		if not ok:
			check("he starts to play the %s" % w, false)
			return
		seen.append(man.what)
		await until(func() -> bool: return man.track > 2.6, 4.0, watch)
		if man.what == "gitara":                            # to the singing
			h.music.seek(11.6)
			await until(func() -> bool: return man.track > 13.4, 4.0)
			check("he sings: mouth %.2f" % man.mouth, man.mouth > 0.12)
			last.clear()
		await shot(w)
		check("%s: it hangs on him, the boards are empty" % w, man.things[w].global_position.distance_to(man.homes[w].origin) > 0.4)
		h.music.seek(h.music.stream.get_length() - 0.6)
		last.clear()
		heard = -1.0
		await until(func() -> bool: return not man.playing, 4.0)
		last.clear()
		await until(func() -> bool: return h.voice.playing, 4.0, watch)
		check("a word after the piece: " + h.voice.stream.resource_path.get_file(), h.voice.playing)
		h.voice.stop()
		await until(func() -> bool: return man.what == "", 9.0, watch)
		check("%s is back in its place" % w, man.what == "" and man.things[w].global_transform.is_equal_approx(man.homes[w]))
		if h.plan and h.plan[-1][0] == "start":
			h.plan = [["go", Vector2.ZERO, 0.0], ["start"]]          # without the long rest
	check("in turn: %s" % [seen], seen == these)
	var after: String = h.ORDER[(h.ORDER.find(these[-1]) + 1) % h.ORDER.size()]
	await until(func() -> bool: return man.what != "", 14.0, watch)
	check("and the next is %s" % after, man.what == after)
	check("hands on the instruments, worst %.1f cm" % (off_goal * 100.0), off_goal < 0.02)
	check("feet on the boards, worst %.1f cm" % (floating * 100.0), floating < 0.01)
	for n: String in worst:
		check("%s never jumps: %.1f cm in a step (%s, %s; %.1f cm in %.1f steps of the music)" % [n, worst[n][0] * 100.0, worst[n][1], worst[n][2], worst[n][3] * 100.0, worst[n][4]], worst[n][0] < (0.055 if n != "head" else 0.03))
	finished = true


# ---------------------------------------------------------------- the talk
func press(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	for i in 3:                              # events are handed out once a drawn frame
		await process_frame


func talk() -> void:
	var man = h.man
	var player: CharacterBody3D = game.find_child("Player", true, false)
	check("the player is there", player != null)
	player.global_position = h.to_global(Vector3(0.0, 0.1, -7.6))
	player.rotation.y = h.global_rotation.y + PI
	player.cam.current = true
	h.greet_wait = 0.0
	await until(func() -> bool: return man.playing, 14.0)
	player.velocity = Vector3.ZERO
	player.global_position = h.to_global(Vector3(0.0, 0.1, -4.0))
	await until(func() -> bool: return h.voice.playing, 6.0)
	check("he greets whoever comes, over the accordion: %s" % (h.voice.stream.resource_path.get_file() if h.voice.stream else "-"), h.voice.playing and man.playing)
	await wait(0.6)
	check("he looks at him: head turned %.0f deg, eyes %.0f" % [rad_to_deg(man.yaw), rad_to_deg(man.glance.x)], absf(man.yaw) < 0.4)
	check("the score of the day steps back: %.0f dB" % game.get_node("Atmosphere/Soundtrack").players["day_music"].volume_db, true)
	await wait(1.5)
	var score: AudioStreamPlayer = game.get_node("Atmosphere/Soundtrack").players["day_music"]
	check("  and further: %.0f dB" % score.volume_db, score.volume_db < -24.0)
	# up the stairs
	player.global_position = h.to_global(Vector3(4.3, 0.1, -0.46))
	player.rotation.y = h.global_rotation.y + PI / 2.0
	player.velocity = Vector3.ZERO
	Input.action_press("ui_up")
	var best := -1.0
	for i in 200:
		await physics_frame
		best = maxf(best, player.global_position.y)
		if h.to_local(player.global_position).x < 1.7:
			break
	Input.action_release("ui_up")
	var at: Vector3 = h.to_local(player.global_position)
	check("the player walks up the stairs onto the trailer: %s" % at.snappedf(0.01), at.y > h.DECK - 0.03 and at.x < 1.75)
	await shot("z_przyczepy")
	player.rotation.y = h.global_rotation.y + PI
	player.global_position = h.to_global(Vector3(0.0, 0.1, -2.1))
	player.velocity = Vector3.ZERO
	await wait(0.4)
	check("[E] is offered", h.can_talk and h.talk_hint.visible)
	h.voice.stop()
	await press("interact")
	check("E opens the talk at 'start'", h.dialogue != null and h.dialogue.node_id == "start")
	if h.dialogue == null:
		return
	var widest := [0.0]
	var heard: bool = await until(func() -> bool: return widest[0] > 0.25, 3.0, func() -> void: widest[0] = maxf(widest[0], man.mouth))
	await until(func() -> bool: return h.music.stream_paused, 1.5)
	check("the music waits, the mouth opens to %.2f" % widest[0], h.music.stream_paused and h.voice.playing and heard)
	await wait(0.6)
	var head: Vector2 = player.cam.unproject_position(man.to_global(Vector3(0.0, 1.85, 0.0))) / Vector2(root.size)
	check("his face is in view above the talk: %.2f of the height" % head.y, head.y > 0.10 and head.y < 0.45)
	await shot("rozmowa")
	h.dialogue.choose(3)                                      # "Zagra pan coś dla mnie?"
	check("node 'zagraj'", h.dialogue.node_id == "zagraj")
	h.dialogue.choose(2)                                      # the violin
	check("node 'gram_skrzypce'", h.dialogue.node_id == "gram_skrzypce")
	h.dialogue.choose(-1)
	await wait(0.2)
	check("the talk is closed", h.dialogue == null)
	await until(func() -> bool: return man.playing, 22.0)
	check("the piece asked for is the next: %s" % man.what, man.playing and man.what == "skrzypce")
	await until(func() -> bool: return man.track > 1.5, 4.0)
	await wait(0.2)
	await press("interact")
	check("the second talk starts from 'again'", h.dialogue != null and h.dialogue.node_id == "again")
	var held: float = man.track
	var since := Time.get_ticks_msec()                        # the music runs by the clock, not by the frames
	await wait(0.8)
	if h.dialogue:
		h.dialogue.close()
	await wait(1.0)
	var passed := (Time.get_ticks_msec() - since) / 1000.0
	check("after it the piece goes on from %.1f s: %.1f s, %.1f s later" % [held, man.track, passed], man.playing and not h.music.stream_paused and man.track > held and man.track < held + passed + 0.1)
	check("after the violin comes %s" % h.ORDER[h.turn_no % 4], h.ORDER[h.turn_no % 4] == "trabka")
	finished = true


# ---------------------------------------------------------------- the siren
var touched := {}

func probe() -> void:
	if h.state != "leaving" or h.plan.is_empty() or h.plan[0][0] != "home":
		return
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.22
	c.height = 1.4
	q.shape = c
	q.transform = Transform3D(Basis(), h.man.global_position + Vector3(0, 1.15, 0))
	for hit in game.get_world_3d().direct_space_state.intersect_shape(q, 8):
		if not h.man.is_ancestor_of(hit["collider"]):
			touched[str(game.get_path_to(hit["collider"]))] = h.man.global_position.snappedf(0.1)


func siren() -> void:
	var man = h.man
	var air = game.get_node("Atmosphere")
	await until(func() -> bool: return man.playing, 14.0)
	await wait(1.0)
	look(Vector3(5.6, 1.75, -5.0), Vector3(1.6, 1.5, 0.0), 55.0)
	air.blend_to_fog(20.0)
	await wait(0.1)
	check("the siren stops the music", not man.playing and not h.music.playing and h.state == "leaving")
	await until(func() -> bool: return h.voice.playing, 4.0)
	check("he says: %s" % h.voice.stream.resource_path.get_file(), h.voice.stream.resource_path.get_file() == "siren.mp3")
	await until(func() -> bool: return not h.plan.is_empty() and h.plan[0][0] == "home", 16.0)
	check("the accordion is put down", man.what == "")
	var low := [9.0, 0.0]
	await until(func() -> bool: return h.to_local(man.global_position).x > 2.75, 9.0, func() -> void:
		probe()
		for i in 2:
			low[1] = maxf(low[1], man.body.at["foot_" + "lr"[i]].distance_to(man.goals_feet[i].origin)))
	await shot("schodki")
	check("on the stairs his feet reach the treads: at most %.1f cm off" % (low[1] * 100.0), low[1] < 0.03)
	await until(func() -> bool: return h.to_local(man.global_position).z > 0.4, 9.0, probe)
	await shot("syrena")
	var went: bool = await until(func() -> bool: return h.state == "gone", 34.0, probe)
	check("he is gone, at %s" % man.global_position.snappedf(0.1), went and not man.visible and h.body.collision_layer == 0)
	check("on the way he touches nothing %s" % [touched], touched.is_empty())
	await until(func() -> bool: return air.mode == "fog", 22.0)
	await wait(0.5)
	check("fog: nobody on the stage", air.mode == "fog" and not man.visible and not h.can_talk)
	look(Vector3(-1.8, 1.75, -6.0), Vector3(0.1, 2.0, 0), 58.0)
	await wait(0.5)
	await shot("mgla")
	air.set_mode("night")
	await wait(0.5)
	await shot("noc")
	check("night: nobody", not man.visible)
	air.set_mode("day")
	await wait(0.5)
	check("day: he is back", man.visible and h.state == "concert" and h.body.collision_layer == 1)
	await until(func() -> bool: return man.what != "", 6.0)
	air.set_mode("night")
	await wait(0.2)
	check("night from one moment to the next: gone, the instruments in place", not man.visible and man.things["akordeon"].global_transform.is_equal_approx(man.homes["akordeon"]))
	finished = true


# ---------------------------------------------------------------- what he costs
## The trailer is no safe place at night: from the road the spiders' map leads to within a leap of every spot on it.
func hunters() -> void:
	var spiders: Node = null
	for n: Node in game.find_children("*", "Node3D", true, false):
		if n.has_method("nav_path"):
			spiders = n
	check("the monsters' map is ready", spiders != null and await until(func() -> bool: return spiders.nav_ok, 20.0))
	if not failed.is_empty():
		return
	var S: GDScript = load("res://characters/spider/spider.gd")
	var worst_flat := 0.0
	var worst_high := 0.0
	for x: float in [-1.9, -1.0, 0.0, 1.0, 1.9]:
		for z: float in [-0.95, 0.0, 0.95]:
			var to: Vector3 = h.to_global(Vector3(x, h.DECK, z))
			var path: PackedVector3Array = spiders.nav_path(spiders.road, to)
			var end := path[path.size() - 1] if path.size() > 0 else Vector3(INF, INF, INF)
			var flat := Vector2(end.x - to.x, end.z - to.z).length()
			if flat > S.STRIKE_DIST:
				print("      far: from (%.1f, %.1f) to %s" % [x, z, h.to_local(end).snappedf(0.01)])
			worst_flat = maxf(worst_flat, flat)
			worst_high = maxf(worst_high, absf(end.y - to.y))
	check("a spider comes to %.2f m of any place on the trailer, %.2f m below it" % [worst_flat, worst_high], worst_flat < S.STRIKE_DIST and worst_high < 1.3)
	var home: PackedVector3Array = spiders.nav_path(spiders.road, Vector3(-73.8, 0.0, 24.5))
	check("they still get behind the trailer: %.2f m from the ditch" % home[-1].distance_to(Vector3(-73.8, home[-1].y, 24.5)), home[-1].distance_to(Vector3(-73.8, home[-1].y, 24.5)) < 1.5)
	finished = true


func perf() -> void:
	var man = h.man
	root.size = Vector2i(2560, 1440)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	await until(func() -> bool: return man.playing, 14.0)
	for view: Array in [["at the stage", Vector3(-0.8, 1.75, -3.6), Vector3(0, 2.2, 0)], ["from the road", Vector3(-1.0, 1.75, -9.0), Vector3(0, 2.0, 0)]]:
		look(view[1], view[2], 70.0)
		var got := {}
		for with: bool in [true, false, true, false]:
			h.visible = with
			h.set_physics_process(with)
			for i in 25:
				await process_frame
			var gpu := []
			var cpu := []
			for i in 90:
				var t := Time.get_ticks_usec()
				await process_frame
				cpu.append((Time.get_ticks_usec() - t) / 1000.0)
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
			gpu.sort()
			cpu.sort()
			got[with] = [minf(got.get(with, [99.0, 99.0])[0], gpu[45]), minf(got.get(with, [99.0, 99.0])[1], cpu[45])]
		h.visible = true
		h.set_physics_process(true)
		print("%s, 2560x1440: GPU %.2f ms with him and the stage, %.2f ms without; frame %.2f / %.2f ms" % [view[0], got[true][0], got[false][0], got[true][1], got[false][1]])
		check("%s: he and the stage cost %.2f ms" % [view[0], got[true][0] - got[false][0]], got[true][0] - got[false][0] < 2.5)
	var n := 400
	var t0 := Time.get_ticks_usec()
	for i in n:
		man.apply(1.0 / 60.0)
	var us := (Time.get_ticks_usec() - t0) / float(n)
	check("one pose takes %.0f us" % us, us < 900.0)
	finished = true
