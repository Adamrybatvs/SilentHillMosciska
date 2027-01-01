# The nights of characters/spider/spiders.gd (NIGHTS): who comes out in each, the rounds of the three centipedes, the
# distance between the storks, the same night again after GAME OVER, the picker in the Esc menu, and what it costs.
# Behaviour: Godot_console --headless --fixed-fps 60 --path godot --script ../check_nights.gd -- --no-story --where=who|rounds|storks|again|boss
# Cost (windowed, 2560x1440): Godot_console --path godot --script ../check_nights.gd -- --no-story --where=cost [--night-level=N]
extends SceneTree

var ok := true
var game: Node3D
var pack: Node


func _initialize() -> void:
	run.call_deferred()


func expect(what: String, cond: bool) -> void:
	print(("ok    " if cond else "FAIL  ") + what)
	ok = ok and cond


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func run() -> void:
	seed(11)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	pack = game.get_node("Spiders")
	while not pack.nav_ok:
		await process_frame
	var where := "who"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--where="):
			where = a.trim_prefix("--where=")
	await call(where)
	print("nights (%s): " % where, "all ok" if ok else "FAILED")
	quit(0 if ok else 1)


func out(kind: String) -> int:
	return get_nodes_in_group(kind).filter(func(b): return b.is_physics_processing()).size()


func awake(list: Array) -> int:
	return list.filter(func(s): return s.state != "off").size()


func night(n: int) -> void:
	game.get_node("Atmosphere").set_mode("day")
	pack.night = n
	game.get_node("Atmosphere").set_mode("night")
	await frames(30)


func who() -> void:
	expect("without the story it is the hardest night", pack.night == pack.NIGHTS.size())
	expect("nobody is out by day", awake(pack.spiders + pack.hunters) + out("centipedes") + out("storks") == 0)
	expect("the boss is off by day", out("night_boss") == 0)
	var before := {"grace": INF, "rest": INF}
	for n in [1, 2, 3, 4, 5, 1]:
		await night(n)
		var want: Dictionary = pack.level()
		var b := game.get_node("PyramidHead")
		var active: bool = n == 1 or b.TEST_ALL_NIGHTS
		expect("night %d: boss" % n, out("night_boss") == int(active) and b.visible == active)
		var got := [awake(pack.spiders), awake(pack.hunters), out("centipedes"), out("storks")]
		expect("night %d: lurkers, hunters, centipedes, storks %s" % [n, got],
			got == [want["lurkers"], want["hunters"], want["centipedes"], want["storks"]])
		if n > 1 and n < 5:
			expect("night %d leaves less peace: %.1f s and %.1f s" % [n, want["grace"], want["rest"]], want["grace"] < before["grace"] and want["rest"] < before["rest"])
		before = want
	pack.release_attack(null, true)
	expect("an attack of the first night buys its pause", pack.grace == pack.NIGHTS[0]["grace"] and pack.rest == pack.NIGHTS[0]["rest"])
	var plank = game.player.plank
	await night(4)
	expect("nothing killed yet", plank._killed("centipedes", "A", "B") == "")
	get_nodes_in_group("centipedes")[1].hits = 5
	get_nodes_in_group("centipedes")[1]._die()
	expect("one killed", plank._killed("centipedes", "A", "B") == "A\n")
	get_nodes_in_group("centipedes")[2]._die()
	expect("two killed", plank._killed("centipedes", "A", "B") == "B   2\n")


func boss() -> void:
	var pl: CharacterBody3D = game.player
	var b: Node3D = game.get_node("PyramidHead")
	var sanity := game.get_node("Sanity")
	await night(1)
	expect("double-sized model", b.model.scale.is_equal_approx(Vector3.ONE * 2.0))
	for s in pack.spiders + pack.hunters:
		s.set_active(false)
	pl.place(Vector3(0,1.7,9), Vector3.RIGHT)
	b.global_position = Vector3(19,0.1,9)
	b.repath = 0.0
	await frames(60)
	var first := 19.0 - b.global_position.x
	b.hp = b.HEALTH / 2
	await frames(60)
	var second := 19.0 - first - b.global_position.x
	expect("outruns a sprint (%.2f m/s) and accelerates at half health (%.2f m/s)" % [first, second],
		first > pl.RUN and second > first)
	b.hp = b.HEALTH
	b.global_position = Vector3(3.4,0.1,9)
	b.rotation.y = PI / 2
	await frames(5)
	expect("reserves the attack during windup", b.upon_player() and pack.attacker == b and not pack.claim_attack(pl))
	for i in ceili(b.WINDUP * 60):
		pl.global_position.z += pl.RUN / 60.0
		await physics_frame
	expect("dodging avoids the blade", b.state == "recover" and pack.attacker == null and sanity.madness == 0)
	pl.place(Vector3(0,1.7,9), Vector3.RIGHT)
	pl.plank.swing()
	await frames(30)
	expect("one swing during recovery does double damage once", b.hp == b.HEALTH - 2)
	await frames(ceili((b.RECOVERY + b.WINDUP) * 60))
	expect("hit knocks down and fills half the bar", pl.stunned > 0 and sanity.madness == 50.0 and pack.grace > 0)
	await frames(160)
	while b.hp > 1:
		if not pl.plank._strike():
			expect("plank reaches boss", false)
			return
	for i in 300:
		if pack.attacker == b:
			break
		await physics_frame
	expect("attacking again", pack.attacker == b)
	expect("lethal blow releases attack", pl.plank._strike() and b.state == "dead" and pack.attacker == null)
	await frames(120)
	expect("no respawn until restart", not b.is_physics_processing() and b.hp == 0)
	sanity.hurt(100.0)
	await process_frame
	sanity.restart()
	await frames(30)
	expect("restart restores the boss", b.visible and b.hp == b.HEALTH and b.state == "walk")
	for s in pack.spiders + pack.hunters:
		s.set_active(false)
	pl.place(Vector3(0,1.7,9), Vector3.RIGHT)
	b.global_position = Vector3(3.4,0.1,9)
	b.rotation.y = PI / 2
	for i in 480:
		if sanity.over:
			break
		await physics_frame
	expect("two hits end the night", sanity.over and paused)
	sanity.restart()
	game.get_node("Atmosphere").set_mode("fog")
	expect("no boss in fog", not b.visible and not b.is_physics_processing())


func rounds() -> void:
	game.player.place(Vector3(60.0, 1.7, 9.0), Vector3.FORWARD)
	await night(2)
	for c in get_nodes_in_group("centipedes"):
		expect("%s walks a round of %.0f m" % [c.name, c.length], c.length > 80.0 and c.length < 130.0 and c.visible)
		var worst := 0.0
		var step := 0.0
		for i in c.loop.size():
			var p: Vector3 = c.loop[i]
			var q := NavigationServer3D.map_get_closest_point(pack.nav_map, p)
			worst = maxf(worst, Vector2(p.x - q.x, p.z - q.z).length())
			step = maxf(step, absf(p.y - c.loop[i - 1].y))
		expect("  all of it on open ground (%.2f m off at worst, %.2f m the highest step)" % [worst, step], worst < 0.35 and step < 0.35)
		var near := INF
		for other in get_nodes_in_group("centipedes"):
			if other != c:
				for i in range(0, c.loop.size(), 40):
					near = minf(near, other.loop[other._nearest(c.loop[i])].distance_to(c.loop[i]))
		expect("  %.0f m from the others' rounds" % near, near > 20.0)
	await frames(600)                                      # longer than it ever stops to feel about
	for c in get_nodes_in_group("centipedes"):
		expect("%s has gone %.1f m" % [c.name, c.travelled], c.travelled > 1.0)


## Walks the village and looks how many storks there are at a time, and how far apart.
func storks() -> void:
	await night(3)
	for s in pack.spiders + pack.hunters:
		s.set_active(false)
	for c in get_nodes_in_group("centipedes"):
		c.set_physics_process(false)
		c.hide()
	pack.set_process(false)
	pack.grace = INF                                       # nobody takes the player during the walk
	var least := INF
	var seen := [0, 0, 0, 0]
	for at: Vector2 in [Vector2(-107, 2), Vector2(-89, 17), Vector2(-60, 9), Vector2(-20, 9), Vector2(0, 9), Vector2(30, 10), Vector2(66, 9), Vector2(-150, 10), Vector2(-165, 25)]:
		game.player.place(Vector3(at.x, 1.8, at.y), Vector3(1, 0, 0))
		await frames(60 * 6)
		var up := get_nodes_in_group("storks").filter(func(b): return b.visible)
		seen[up.size()] += 1
		for a in up:
			for b in up:
				if a != b:
					least = minf(least, a.global_position.distance_to(b.global_position))
		print("  at %s: %d" % [at, up.size()])
	expect("places with 0, 1, 2, 3 storks: %s" % [seen], seen[2] + seen[3] >= 3)
	expect("never two within reach of one spot (%.1f m)" % least, least >= load("res://characters/stork.gd").APART - 0.01)


func again() -> void:
	await night(2)
	var sanity = game.get_node("Sanity")
	get_nodes_in_group("centipedes")[1]._die()
	sanity.hurt(100.0)
	await process_frame
	expect("GAME OVER", sanity.over and paused)
	sanity.restart()
	await frames(40)
	expect("the same night again", pack.night == 2 and awake(pack.hunters) == 12 and out("centipedes") == 3 and out("storks") == 0)
	expect("the dead centipede is alive", get_nodes_in_group("centipedes")[1].state != "dead")
	var menu = game.get_node_or_null("ControlsMenu")
	for c in game.get_children():
		if c.get("level_pick") != null:
			menu = c
	menu.open()
	expect("the menu shows night 2", menu.level_pick.selected == 1 and not menu.level_pick.disabled)
	menu.level_pick.item_selected.emit(2)
	menu.close()
	await frames(40)
	expect("picking 3 there brings the storks", pack.night == 3 and awake(pack.hunters) == 16 and out("storks") == 3)


func cost() -> void:
	root.size = Vector2i(2560, 1440)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for n in [1, 4]:
		var atmo := game.get_node("Atmosphere")
		atmo.set_mode("day")
		await create_timer(1.0).timeout
		pack.night = n
		var t := Time.get_ticks_usec()
		atmo.set_mode("night")
		await process_frame
		var worst := 0.0
		var last := Time.get_ticks_usec()
		for i in 90:
			await process_frame
			worst = maxf(worst, (Time.get_ticks_usec() - last) / 1000.0)
			last = Time.get_ticks_usec()
		print("night %d: switched in %.0f ms, slowest of the next 90 frames %.0f ms" % [n, (last - t) / 1000.0, worst])
		pack.grace = INF
		for at: Vector2 in [Vector2(-107, 2), Vector2(0, 9)]:
			game.player.place(Vector3(at.x, 1.8, at.y), Vector3(1, 0, 0.1))
			await create_timer(5.0).timeout
			var cpu := []
			var gpu := []
			var frame := []
			last = Time.get_ticks_usec()
			for i in 300:
				await process_frame
				frame.append((Time.get_ticks_usec() - last) / 1000.0)
				last = Time.get_ticks_usec()
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
				cpu.append((Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0)
			for l in [cpu, gpu, frame]:
				l.sort()
			print("night %d at %s: frame %.1f ms (95%% %.1f), GPU %.1f, scripts %.1f; storks out %d" % [n, at, frame[150], frame[285], gpu[150], cpu[150],
				get_nodes_in_group("storks").filter(func(b): return b.visible).size()])
