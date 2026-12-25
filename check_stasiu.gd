# Checks Stasiu: model joints, every voice take and dialogue file, following Krzychu across the
# yard, a talk with him (scene "a") ending in the trip to Grabówno, vanishing out of sight, the way
# back with "Jest towar!", and fog barks. Takes pictures into out/godot/stasiu_*.png.
# Run: Godot_console --path godot --script ../check_stasiu.gd -- --shots=
extends SceneTree

var game: Node
var cam: Camera3D
var out := ""


func _initialize():
	run.call_deferred()


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/stasiu_" + name + ".png")


func look(from: Vector3, at: Vector3, fov := 50.0) -> void:
	cam.global_position = from
	cam.look_at(at)
	cam.fov = fov


func wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await physics_frame
		t += 1.0 / 60.0 * Engine.time_scale


## Waits (game time) until `cond` holds; false on timeout.
func until(cond: Callable, limit: float) -> bool:
	var t := 0.0
	while not cond.call() and t < limit:
		await physics_frame
		t += 1.0 / 60.0 * Engine.time_scale
	return cond.call()


func away_camera() -> void:
	look(Vector3(0, 80, 320), Vector3(0, 0, 330))           # far off, looking away from the village


func run():
	out = ProjectSettings.globalize_path("res://../out/godot")
	DirAccess.make_dir_recursive_absolute(out)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 5:
		await physics_frame
	var s = game.get_node("Stasiu")
	var k = game.get_node("Krzychu")
	cam = Camera3D.new()
	game.add_child(cam)
	cam.current = true
	var ok := true

	# 1. joints
	var missing := []
	for n in s.parts:
		if s.parts[n] == null:
			missing.append(n)
	print("joints: %d, missing %s" % [s.parts.size(), missing])
	ok = ok and missing.is_empty() and s.parts.size() == 11

	# 2. every take of every line in voice.json, and the dialogue files
	var vj = JSON.parse_string(FileAccess.get_file_as_string("res://characters/stasiu/voice.json"))
	var bad := []
	var total := 0.0
	for l in vj["lines"]:
		for i in [1, 2]:
			var f := "res://characters/stasiu/voice/%s_%d.mp3" % [l["name"], i]
			var st = load(f)
			if st == null or st.get_length() < 0.6:
				bad.append(f)
			else:
				total += st.get_length()
	print("voice lines %d, takes %d, %.0f s of audio, bad %s" % [vj["lines"].size(), vj["lines"].size() * 2, total, bad])
	ok = ok and bad.is_empty() and vj["lines"].size() == 38
	for key in s.SCENES:
		for line in s.SCENES[key]:
			if not vj["lines"].any(func(v): return v["name"] == line[1] and v["text"] == line[2]):
				print("scene line not in voice.json: ", line)
				ok = false
	for f in ["res://characters/stasiu/dialogue.json", "res://characters/stasiu/dialogue_fog.json"]:
		var d = JSON.parse_string(FileAccess.get_file_as_string(f))
		for id in d["nodes"]:
			var node: Dictionary = d["nodes"][id]
			for v in node.get("voice", []):
				if not ResourceLoader.exists("res://characters/stasiu/" + v):
					print("missing dialogue voice ", v)
					ok = false
			for c in node.get("choices", []):
				if not d["nodes"].has(c["next"]):
					print("dangling choice ", f, " ", c)
					ok = false

	# 3. pictures where main.tscn puts him, next to Krzychu
	await wait(0.5)
	var sp: Vector3 = s.global_position
	var front: Vector3 = -s.global_basis.z
	var right: Vector3 = s.global_basis.x
	look(sp + front * 0.95 + right * 0.3 + Vector3(0, 1.62, 0), sp + Vector3(0, 1.58, 0), 35.0)
	await wait(0.3)
	await shot("face")
	look(sp + front * 2.6 + right * 1.2 + Vector3(0, 1.3, 0), sp + Vector3(0, 0.9, 0), 50.0)
	await wait(0.3)
	await shot("full")
	var mid: Vector3 = (sp + k.global_position) * 0.5
	look(mid + Vector3(0.6, 1.6, 4.2), mid + Vector3(0, 1.0, 0), 50.0)
	await wait(0.3)
	await shot("brothers")

	# 4. follows Krzychu across the yard
	Engine.time_scale = 6.0
	away_camera()
	s.frozen = false
	k.stand_left = INF
	k.visit_left = INF                         # no walk to Ewonka's during the check
	await wait(0.5)
	k._go("gates")
	await until(func(): return k.state == "stand", 120.0)
	k.stand_left = INF                         # drawn anew on arrival; Stasiu must find him still there
	var followed := await until(func(): return s.state == "stand" and s.beside == "gates", 240.0)
	var gap: float = Vector2(s.global_position.x - k.global_position.x, s.global_position.z - k.global_position.z).length()
	print("followed Krzychu to the gates: %s, %.2f m from him, Stasiu at %s" % [followed, gap, s.global_position])
	ok = ok and followed and absf(gap - s.BESIDE) < 0.15
	look(k.global_position + Vector3(3.2, 1.7, 2.6), (k.global_position + s.global_position) * 0.5 + Vector3(0, 0.9, 0), 50.0)
	Engine.time_scale = 1.0
	await wait(1.5)
	await shot("gates")

	# 5. scene "a" (time skipped between lines), ending in the trip to Grabówno
	s.voice.stop()
	k.voice.stop()
	s.scene_order = ["a"]
	s.scene_left = 0.0
	var started := await until(func(): return s.state == "scene", 5.0)
	print("scene started: ", started, ", Krzychu faces his brother: ", k.talk_partner == s)
	ok = ok and started and k.talk_partner == s
	var said := []
	var guard := 0
	while s.state == "scene" and guard < 40:
		guard += 1
		s.voice.stop()
		k.voice.stop()
		s.scene_wait = 0.0
		await wait(0.1)
		if s.scene_step > said.size():
			var line: Array = s.SCENES["a"][s.scene_step - 1]
			var player = s.voice if line[0] == "s" else k.voice
			said.append(line[1] if player.playing else line[1] + "(silent)")
			if line[1] == "a_k2":
				look(k.global_position + Vector3(2.6, 1.7, 2.2), (k.global_position + s.global_position) * 0.5 + Vector3(0, 1.0, 0), 45.0)
				await wait(0.6)
				await shot("talk")
	print("scene lines: ", said)
	ok = ok and said == s.SCENES["a"].map(func(l): return l[1])
	print("after the talk: state %s, Krzychu partner %s" % [s.state, k.talk_partner])
	ok = ok and s.state == "trip_out" and k.talk_partner == null

	# 6. off to Grabówno: out of sight past the road bend, then back
	Engine.time_scale = 8.0
	away_camera()
	var gone := await until(func(): return s.state == "away", 400.0)
	print("vanished on the way to Grabówno: %s at x %.1f (visible %s)" % [gone, s.global_position.x, s.visible])
	ok = ok and gone and not s.visible and s.global_position.x > s.HIDE_FROM_X
	s.away_left = 0.0
	var back := await until(func(): return s.state == "trip_back", 10.0)
	var home := await until(func(): return s.state == "stand" and not s.back_home, 500.0)
	print("came back: %s, home %s, next to %s, at %s; Krzychu %s at %s" % [back, home, s.beside, s.global_position, k.state, k.at])
	ok = ok and back and home and s.visible

	# 7. fog: no trips, ominous barks
	var atm = game.get_node("Atmosphere")
	if atm.has_method("set_mode"):
		atm.set_mode("fog")
	else:
		atm.set("mode", "fog")
	Engine.time_scale = 1.0
	s.voice.stop()
	k.voice.stop()
	s.bark_left = 0.5
	var away_k: Vector3 = (s.global_position - k.global_position) * Vector3(1, 0, 1)
	look(s.global_position + away_k.normalized() * 3.2 + Vector3(0, 1.6, 0), (s.global_position + k.global_position) * 0.5 + Vector3(0, 1.2, 0), 50.0)
	var barked := await until(func(): return s.voice.playing and String(s.voice.stream.resource_path).contains("/fog_"), 15.0)
	print("fog bark: %s (%s), subtitle '%s'" % [barked, s.voice.stream.resource_path if s.voice.stream else "", s.sub_label.text])
	ok = ok and barked
	await wait(1.0)
	await shot("fog")
	s.start_dialogue()
	await wait(0.2)
	print("fog dialogue opened: ", s.dialogue != null and s.dialogue.node_id == "start")
	ok = ok and s.dialogue != null
	if s.dialogue:
		s.dialogue.close()

	print("Stasiu check passed: ", ok)
	Engine.time_scale = 1.0
	game.queue_free()
	await create_timer(.3).timeout
	quit(0 if ok else 1)
