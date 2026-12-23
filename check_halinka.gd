# Checks Pani Halinka behind the counter: every voice file of her dialogue exists, she barks when the
# player comes in / up to the counter / hangs about, plays the mayonnaise scene with Marianna (she asks
# first, gets the jar after paying, leaves once served), opens the right dialogue start by the
# hour, and takes pictures of her.
# Run: Godot_console --path godot --script ../check_halinka.gd -- --shots=
extends SceneTree

var game: Node
var cam: Camera3D
var out := ""


func _initialize():
	run.call_deferred()


func shot(name: String) -> void:
	for i in 3:
		await process_frame
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/halinka_" + name + ".png")


func look(from: Vector3, at: Vector3, fov := 60.0) -> void:
	cam.global_position = from
	cam.look_at(at)
	cam.fov = fov


func wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame


func run():
	out = ProjectSettings.globalize_path("res://../out/godot")
	DirAccess.make_dir_recursive_absolute(out)
	var ok := true
	# every voice file named in the dialogue and the barks
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://characters/halinka/dialogue.json"))
	var missing := 0
	for id in data["nodes"]:
		for f in data["nodes"][id].get("voice", []):
			if not ResourceLoader.exists("res://characters/halinka/" + f):
				print("missing ", f)
				missing += 1
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 8:
		await physics_frame
	var h = game.get_node("Halinka")
	for key in h.BARKS:
		for n in [1, 2]:
			if not ResourceLoader.exists(h.VOICE_DIR + "%s_%d.mp3" % [key, n]):
				print("missing bark ", key, n)
				missing += 1
	for line in h.SCENE:
		if line[1] == h.PAY_KEY:
			continue
		for n in [1, 2]:
			if not ResourceLoader.exists(h.SCENE_DIR + "%s_%d.mp3" % [line[1], n]):
				print("missing scene line ", line[1], n)
				missing += 1
	print("missing voice files: ", missing)
	ok = ok and missing == 0
	var m = game.get_node("Marysia")
	m.frozen = true
	m.global_position = Vector3(-20, 0, 7.45)
	cam = Camera3D.new()
	game.add_child(cam)
	cam.current = true
	look(Vector3(-143.4, 1.7, 13.0), Vector3(-169.4, 1.5, 13.0))
	await wait(0.5)

	# come in through the door
	look(Vector3(-171.0, 1.65, 11.2), Vector3(-177.4, 1.4, 13.7), 70.0)
	await wait(1.5)
	print("after walking in: last bark '%s'" % h.last_bark)
	await shot("entrance")
	# up to the counter: "Czego?"
	look(Vector3(-175.7, 1.65, 13.4), Vector3(-177.7, 1.45, 13.7), 60.0)
	await wait(0.6)
	print("at the counter: last bark '%s', can talk %s, subtitle '%s'" % [h.last_bark, h.can_talk, h.sub_label.text])
	ok = ok and h.last_bark == "czego" and h.can_talk and h.voice.playing
	await wait(0.8)
	await shot("counter")
	look(Vector3(-176.55, 1.58, 13.75), Vector3(-177.7, 1.5, 13.7), 38.0)
	await wait(0.5)
	await shot("face")
	# E: the dialogue opens at "Czego?" in daytime
	look(Vector3(-175.7, 1.65, 13.4), Vector3(-177.7, 1.45, 13.7), 60.0)
	await wait(0.3)
	h.start_dialogue()
	await wait(0.4)
	print("dialogue: ", h.dialogue.node_id if h.dialogue else "none")
	ok = ok and h.dialogue != null and h.dialogue.node_id == "start"
	h.dialogue.choose(1)
	await wait(0.5)
	print("answer to the slate: ", h.dialogue.node_id, " voice playing ", h.voice.playing)
	ok = ok and h.dialogue.node_id == "piatek" and h.voice.playing
	await shot("dialogue")
	h.dialogue.close()
	await wait(0.2)
	# loitering at the shelves: an idle bark, "Nie macać" allowed there
	look(Vector3(-171.6, 1.65, 17.6), Vector3(-170.2, 1.1, 18.6), 60.0)
	h.voice.stop()
	h.idle_left = 0.05
	await wait(0.4)
	print("idle bark at the shelves: '%s'" % h.last_bark)
	ok = ok and h.last_bark in h.IDLE_BARKS + ["macac"] and h.voice.playing
	# Marianna at the counter: the whole scene, she speaks first and leaves with the jar
	h.voice.stop()
	h.idle_left = 999.0
	var nearby := Vector3(-172.4, 1.6, 15.9)
	var counter := Vector3(-177.0, 1.2, 13.7)
	look(Vector3(187, 2.0, 24), counter)
	m.global_position = Vector3(-175.85, 0.12, 13.75)
	m.rotation.y = PI / 2
	m.visible = true
	m.jar.visible = false
	m.served = false
	m.state = "in_shop"
	m.state_time = 0.0
	m.frozen = false
	await wait(1.4)
	print("Marianna at the counter: first line '%s', her voice playing %s" % [h.last_bark, m.voice.playing])
	ok = ok and h.last_bark == "m_masz" and m.voice.playing and not h.voice.playing
	var subtitles_ok: bool = not h.sub_box.visible
	for eye in [nearby, Vector3(-171.0, 1.65, 11.2), Vector3(-175.85, 1.65, 9.1), nearby]:
		look(eye, counter)
		await process_frame
		await process_frame
		subtitles_ok = subtitles_ok and h.sub_box.visible == (eye == nearby)
	print("Counter subtitles follow the player: ", subtitles_ok)
	ok = ok and subtitles_ok
	var said: Array = [h.last_bark]
	var atm = game.get_node("Atmosphere")
	atm.set_mode("fog")
	m.state_time = 241.0
	var deadline := Time.get_ticks_msec() + 120000
	while h.scene_step < h.SCENE.size() and Time.get_ticks_msec() < deadline:
		await physics_frame
		if m.state != "in_shop" or m.served:
			print("left early at ", h.last_bark)
			quit(1)
			return
		if m.jar.visible and h.paid != 490:
			ok = false
		if h.last_bark == said.back():
			continue
		said.append(h.last_bark)
		print("line ", h.last_bark, " paid ", h.paid, " jar ", m.jar.visible)
		if h.last_bark in ["h_masz", h.PAY_KEY]:
			ok = ok and h.sub_box.visible
			look(Vector3(-143.4, 1.7, 13.0), counter)
			await process_frame
			await process_frame
			ok = ok and not h.sub_box.visible
			look(nearby, counter)
		if h.last_bark == "m_jajko":
			await wait(0.4)
			await shot("marysia")
			ok = ok and m.flap > 0.0
		if h.last_bark == h.PAY_KEY:
			ok = ok and not m.jar.visible and h.paid == 0
			await wait(1.3)
			look(Vector3(-175.99, 1.43, 14.37), Vector3(-176.44, 0.99, 13.9), 48.0)
			await shot("payment")
			look(Vector3(-172.4, 1.6, 15.9), Vector3(-177.0, 1.2, 13.7), 60.0)
		if h.last_bark == "m_obrigada":
			ok = ok and h.coins.size() == 5 and h.paid == 490 and m.jar.visible
			await shot("marysia_jar")
	var keys: Array = h.SCENE.map(func(l): return l[1])
	ok = ok and said == keys and not h.can_talk and h.voice.playing
	h.start_dialogue()
	ok = ok and h.dialogue == null and m.state == "in_shop" and not m.served
	while not m.served and Time.get_ticks_msec() < deadline:
		await physics_frame
	await wait(0.3)
	print("served %s, state '%s', jar %s" % [m.served, m.state, m.jar.visible])
	ok = ok and m.served and m.state == "shop_out" and m.jar.visible
	m.frozen = true
	m.state = "home"
	m.visible = false
	m.global_position = Vector3(-20, 0, 7.45)
	# night: the dialogue starts with the night line
	if atm.has_method("set_mode"):
		atm.set_mode("night")
	else:
		atm.set("mode", "night")
	await wait(0.5)
	look(Vector3(-175.7, 1.65, 13.4), Vector3(-177.7, 1.45, 13.7), 60.0)
	await wait(0.5)
	await shot("night")
	h.start_dialogue()
	await wait(0.2)
	print("night dialogue: ", h.dialogue.node_id if h.dialogue else "none")
	ok = ok and h.dialogue != null and h.dialogue.node_id == "start_night"
	h.dialogue.close()
	print("Halinka check passed: ", ok)
	game.queue_free()
	await create_timer(.3).timeout
	quit(0 if ok else 1)
