# Godot --headless --path godot --fixed-fps 30 --script ../check_opening.gd -- --fog-time=1 --night-time=10
# --no-intro checks the wake-up shortcut. --skip-bus and --skip-comic test the individual skips.
extends SceneTree

var ok := true


func _initialize() -> void:
	run.call_deferred()


func expect(condition: bool, description: String) -> void:
	print("OK " if condition else "FAIL ", description)
	ok = ok and condition


func screenshot(label: String) -> void:
	if "--capture" in OS.get_cmdline_user_args() or "--capture-friday" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://../out/" + label + ".png")


func press(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame


func friday(game, story) -> void:
	var args := OS.get_cmdline_user_args()
	var jacek = game.walker
	expect(story.chapter == story.Chapter.BUS and story.atmo.mode == "day", "board the bus in daylight")
	if "--skip-bus" in args:
		await press(KEY_SPACE)
	else:
		for shot in [[2.3, "passenger"], [5.9, "window"], [8.35, "door"], [11.4, "coach"], [14.2, "message"]]:
			while story.get_node("Arrival").elapsed < shot[0]:
				await process_frame
			await screenshot(shot[1])
		await story.get_node("Arrival").finished
	await create_timer(0.5).timeout
	expect(story.chapter == story.Chapter.FRIDAY and not paused and game.player.is_physics_processing(), "free to walk from shelter")
	expect(game.player.cam.current and not story.siren.playing and story.sheltered.is_empty(), "ordinary village")
	await screenshot("friday")
	await press(KEY_T)
	await press(KEY_N)
	game.player.place(Vector3(0.25, 2.2, 5.2), Vector3.FORWARD)
	await create_timer(0.4).timeout
	await press(KEY_E)
	var iwona = game.get_node("Ewonka")
	expect(iwona.dialogue != null and iwona.dialogue.data.nodes.has("directions"), "Friday conversation gives directions")
	await press(KEY_ESCAPE)
	if "--capture-friday" not in args:
		await create_timer(56.0).timeout
		expect(story.objective.text.contains("Jacka") and jacek.state == "stand", "Jacek waits for a late arrival")
	game.player.place(Vector3(286, 1.65, 0), Vector3.RIGHT)
	await create_timer(3.0).timeout
	expect(story.crossings == 0 and game.player.position.x > 240 and story.atmo.mode == "day", "no road loop or night before invitation")
	game.player.place(Vector3(-12.1, 1.65, 7.25), Vector3.FORWARD)
	await create_timer(0.6).timeout
	await press(KEY_E)
	expect(jacek.dialogue != null, "E talks to Jacek by the fence")
	if not jacek.dialogue:
		quit(1)
		return
	await press(KEY_1)
	await press(KEY_1)
	await create_timer(3.5).timeout
	await screenshot("invitation")
	await press(KEY_2)
	await press(KEY_ESCAPE)
	await create_timer(1.0).timeout
	expect(story.chapter == story.Chapter.FRIDAY and not paused, "declining keeps Friday playable")
	await press(KEY_E)
	await press(KEY_2)
	await press(KEY_1)
	await press(KEY_E)
	if jacek.dialogue:
		await press(KEY_E)
	expect(story.chapter == story.Chapter.PARTY and paused and story.has_node("Melina"), "accepting starts the comic")
	if not story.has_node("Melina"):
		quit(1)
		return
	await create_timer(1.1).timeout
	await screenshot("one_drink")
	if "--skip-comic" in args:
		await press(KEY_SPACE)
	else:
		await story.get_node("Melina").finished
	await process_frame
	expect(not paused and not jacek.has_meta("dialogue_override"), "normal dialogue restored after comic")


func run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	var story = game.get_node("Outbreak")
	var iwona = game.get_node("Ewonka")
	if "--no-intro" not in OS.get_cmdline_user_args():
		await friday(game, story)
	expect(story.atmo.mode == "fog" and story.siren.playing, "wake to siren in fog")
	for npc in story.sheltered:
		expect(not npc.visible and not npc.can_process(), str(npc.name) + " sheltered")
	await create_timer(38.0).timeout
	expect(story.objective.visible and story.phase == "fog", "search holds back night")
	expect(iwona.visible and iwona.state == "out", "Iwona stays outside")
	await press(KEY_N)
	await press(KEY_T)
	expect(story.atmo.mode == "fog", "weather shortcuts cannot skip the search")
	game.player.place(Vector3(0.25, 2.2, 5.2), Vector3.FORWARD)
	await process_frame
	await process_frame
	await press(KEY_E)
	expect(iwona.dialogue != null, "E starts the conversation on the steps")
	if iwona.dialogue == null:
		quit(1)
		return
	iwona.dialogue.choose(0)
	await press(KEY_ESCAPE)
	await process_frame
	expect(story.chapter == story.Chapter.IWONA, "leaving early keeps the objective")
	iwona.start_dialogue()
	iwona.dialogue.choose(1)
	for step in 6:
		iwona.dialogue.choose(0)
	iwona.dialogue.choose(0)
	expect(iwona.dialogue.node_id == "jacek", "reached directions to Jacek")
	iwona.dialogue.close()
	expect(story.chapter == story.Chapter.PHONE and not iwona.opening_dialogue, "chapter three starts")
	var eye := Vector3(-12.75, 1.65, 7.3)
	game.player.place(eye, story.phone.global_position - eye)
	await create_timer(0.5).timeout
	expect(game.player.focus == story.phone, "phone is reachable from the road")
	await screenshot("skrzynka")
	await press(KEY_E)
	expect(paused and story.phone.audio.playing and game.player.inventory.size() == 1, "phone plays on pickup")
	await press(KEY_ESCAPE)
	expect(not paused and story.chapter == story.Chapter.LISTEN, "interrupted playback keeps objective")
	await press(KEY_R)
	expect(paused and story.phone.audio.playing, "replay")
	if "--capture" in OS.get_cmdline_user_args():
		await create_timer(0.7).timeout
		await screenshot("dyktafon")
	elif "--full" not in OS.get_cmdline_user_args():
		story.phone.audio.seek(23.8)
	var deadline := Time.get_ticks_msec() + 35000
	var sample_at := Time.get_ticks_msec() + 3000
	while not story.phone.completed and Time.get_ticks_msec() < deadline:
		await process_frame
		if Time.get_ticks_msec() > sample_at:
			print("Recording: ", story.phone.audio.get_playback_position(), " playing ", story.phone.audio.playing)
			sample_at += 5000
	if not story.phone.completed:
		print("FAIL tape stopped at ", story.phone.audio.get_playback_position(), " paused ", story.phone.audio.stream_paused)
		quit(1)
		return
	await press(KEY_E)
	expect(not paused and story.chapter == story.Chapter.LEAVE, "escape objective after tape")
	game.player.place(Vector3(286, 1.65, 0), Vector3.RIGHT)   # within 9 m of perimeter.gd's east side
	await create_timer(2.5).timeout
	expect(story.crossings == 1 and game.player.position.distance_to(Vector3(-100.5, 0, 12)) < 2, "road loops to bus stop")
	expect(story.chapter == story.Chapter.FREE, "first loop ends chapter three")
	await screenshot("powrot")
	game.player.place(Vector3(-188.4, 1.65, -79), Vector3.FORWARD)
	await create_timer(2.5).timeout
	expect(story.crossings == 2 and game.player.position.distance_to(Vector3(-76.5, 0, 12)) < 2, "west exit still loops")
	await create_timer(9.0).timeout
	expect(story.phase == "night", "first night starts")
	await create_timer(17.0).timeout
	expect(story.phase == "day" and game.walker.can_process() and game.walker.visible, "villagers return at dawn")
	game.queue_free()
	await create_timer(0.5).timeout
	quit(0 if ok else 1)
