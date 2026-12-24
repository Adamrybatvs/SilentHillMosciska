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


## Walks up to someone, presses E and then the given number keys. True if a conversation opened.
func talk(game, npc: Node, eye: Vector3, at: Vector3, keys: Array) -> bool:
	game.player.place(eye, at - eye)
	await create_timer(0.4).timeout
	await press(KEY_E)
	if npc.dialogue == null:
		return false
	for key in keys:
		await press(key)
	return true


func errands_test(game, story) -> void:
	var errands = story.get_node("Errands")
	var S = errands.Stage
	var player = game.player
	var hall = game.get_node("Gallery")
	var jacek = game.walker
	var iwona = game.get_node("Ewonka")
	var krzychu = game.get_node("Krzychu")
	var mlody = game.get_node("Mlody")
	var marian = game.get_node("Marian")
	var halinka = game.get_node("Halinka")
	expect(errands.stage == S.SHOP and story.objective.text.contains("sklepie"), "first errand: the shop")
	expect(hall.to_local(jacek.global_position).z > 1.0 and not hall.book.enabled, "Jacek is in the gallery")
	expect(await talk(game, iwona, Vector3(0.25, 2.2, 5.2), Vector3(0.25, 2.2, 3.4), [KEY_2, KEY_1]) \
			and errands.stage == S.SHOP and iwona.dialogue == null, "Ewonka only points to the shop")
	player.place(Vector3(286, 1.65, 0), Vector3.RIGHT)
	await create_timer(3.0).timeout
	expect(story.crossings == 0 and player.position.x > 240 and story.atmo.mode == "day", "no road loop or night on Friday")

	var counter := Vector3(-175.0, 1.77, 13.7)
	var clerk: Vector3 = halinka.global_position + Vector3.UP * 1.5
	await talk(game, halinka, counter, clerk, [KEY_1, KEY_1])
	await screenshot("zad_1_sklep")
	await press(KEY_ESCAPE)
	expect(errands.stage == S.SHOP, "leaving the counter early keeps the errand")
	expect(await talk(game, halinka, counter, clerk, [KEY_1, KEY_1]) and errands.stage == S.MLODY, "Halinka gives the shopping")
	expect(player.inventory == [errands.TWAROG, errands.FAJKI], "quark and cigarettes in the bag")

	var texts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://story/friday.json"))
	var silent := []
	for who in texts:
		for node in texts[who]["nodes"].values():
			for file in node["voice"]:
				if not ResourceLoader.exists(texts[who]["folder"].path_join(file)):
					silent.append(String(file).get_file())
	expect(silent.is_empty(), "all of Friday's lines are recorded (missing: %s)" % [silent])

	var marysia = game.get_node("Marysia")
	marysia.start_dialogue()
	expect(marysia.dialogue.text_label.text.contains("fajki"), "Marianna tells what she bought")
	marysia.dialogue.close()
	marysia.frozen = true                         # or she may walk past Krzychu and take the E meant for him

	var lad: Vector3 = mlody.actor.global_position
	expect(await talk(game, mlody, lad + Vector3(0.6, 1.65, 2.3), lad + Vector3.UP * 1.4, [KEY_1, KEY_1]) \
			and errands.stage == S.COUNT, "Młody wants his reps counted")
	for i in 3600:
		if errands.counted == 4:
			break
		lad = mlody.actor.global_position
		if i % 60 == 0:
			var eye: Vector3 = lad + Vector3(0.6, 1.65, 2.5)
			player.place(eye, lad + Vector3.UP * 1.3 - eye)
		if errands._can_count() and mlody.can_talk:
			var before: int = errands.counted
			await press(KEY_E)
			await press(KEY_E)
			expect(errands.counted == before + 1, "one count per rep: " + errands.caption.text)
			if errands.counted == 2:
				await screenshot("zad_2_mlody")
		await process_frame
	await create_timer(2.0).timeout
	expect(errands.caption.text.ends_with("Pięć."), "someone behind the hedge says five")
	for i in 48:                                  # as long as the recordings take
		if mlody.dialogue:
			break
		await create_timer(0.25).timeout
	expect(mlody.dialogue != null and mlody.dialogue.node_id == "dzieciak", "Młody has heard no child")
	await press(KEY_1)
	expect(errands.stage == S.KRZYCHU and not player.inventory.has(errands.TWAROG), "on to Ewonka")

	player.place(Vector3(-107.5, 1.65, 11.0), Vector3.RIGHT)
	await create_timer(1.0).timeout
	expect(krzychu.dialogue != null and krzychu.dialogue.node_id == "kontrola", "Krzychu stops a passer-by")
	await screenshot("zad_3_krzychu")
	for i in 3:
		await press(KEY_1)
	expect(krzychu.dialogue != null and krzychu.dialogue.name_label.text == "Stasiu", "Stasiu puts his word in")
	await press(KEY_1)
	expect(errands.stage == S.KEYS and player.inventory.is_empty(), "cigarettes seized")
	for i in 3:
		var spot = errands.spots[[1, 0, 2][i]]
		var eye: Vector3 = spot.global_position + Vector3(0.3, 1.55, -1.5)
		player.place(eye, spot.global_position - eye)
		await create_timer(0.3).timeout
		expect(player.focus == spot, "spot in the ditch within reach")
		if i == 0:
			await screenshot("zad_4_row")
		await press(KEY_E)
		await create_timer(0.8).timeout
		await screenshot("zad_4_row_%d" % i)
	expect(errands.stage == S.RETURN and player.inventory == errands.KEPT.values() + [errands.KLUCZE], "keys come last")
	var k: Vector3 = krzychu.global_position
	expect(await talk(game, krzychu, k + Vector3(0.3, 1.65, 1.9), k + Vector3.UP * 1.6, [KEY_1, KEY_1]) \
			and errands.stage == S.EWONKA and player.inventory == errands.KEPT.values() + [errands.FAJKI], "cigarettes back")
	expect(krzychu.stand_left == INF and game.get_node("Stasiu").visible, "the brothers stay at their drive")

	player.place(Vector3(-10.3, 1.65, 1.6), Vector3.RIGHT)
	for i in 300:
		if marian.state == "favour":
			break
		await process_frame
	await create_timer(0.5).timeout
	expect(marian.state == "favour" and player.focus == errands.butter, "Marian asks for his butter")
	await screenshot("zad_5_maslo")
	await press(KEY_E)
	for i in 48:
		if errands.caption.text.contains("Zamknij"):
			break
		await create_timer(0.25).timeout
	await create_timer(0.5).timeout
	expect(errands.caption.text.contains("Zamknij tę lodówkę") and marian.state in ["unlean", "close", "leave"], "butter found")

	expect(await talk(game, iwona, Vector3(0.25, 2.2, 5.2), Vector3(0.25, 2.2, 3.4), [KEY_1, KEY_1, KEY_1]), "Ewonka gets her cigarettes")
	await screenshot("zad_6_ewonka")
	await press(KEY_1)
	expect(errands.stage == S.GALLERY and player.inventory == errands.KEPT.values() + [errands.DROBNE], "change for the ticket")
	await create_timer(3.0).timeout
	expect(jacek.singing.playing and jacek.singing.max_distance > 150.0, "his song carries over the village")

	var cues := []
	errands.lady_cue.connect(func(moment): cues.append(moment))
	var eye: Vector3 = hall.to_global(Vector3(-1.2, 1.65, 2.6))
	var face: Vector3 = jacek.global_position + Vector3.UP * 1.65
	player.place(hall.to_global(Vector3(1.65, 1.65, 0.8)), hall.global_basis * Vector3(-0.35, 0, 1))
	await create_timer(1.2).timeout
	await screenshot("zad_7_galeria")
	expect(await talk(game, jacek, eye, face, [KEY_1, KEY_1, KEY_2]) and jacek.dialogue == null, "look round first")
	expect(not errands.serenade and jacek.singing.max_distance < 40.0, "his song is back to normal")
	expect(await talk(game, jacek, eye, face, [KEY_1, KEY_1]) and jacek.dialogue.node_id == "zle:zbroja", "wrong answer")
	await press(KEY_1)
	await talk(game, jacek, eye, face, [])
	expect(jacek.dialogue.node_id == "zbroja", "he repeats the missed question")
	await press(KEY_2)
	await press(KEY_3)
	await press(KEY_1)
	expect(jacek.dialogue.node_id == "dyplom", "three right answers")
	await press(KEY_1)
	await press(KEY_1)
	expect(errands.stage == S.BOOK and hall.book.enabled and hall.entry.visible, "guest book")
	var desk: Vector3 = hall.book.global_position
	eye = desk + hall.global_basis * Vector3(0.1, 0.62, 0.95)
	player.place(eye, desk - eye)
	await create_timer(0.4).timeout
	expect(player.focus == hall.book, "book within reach")
	await screenshot("zad_8_ksiega")
	await press(KEY_E)
	await create_timer(0.3).timeout
	expect(not get_nodes_in_group("modal").is_empty(), "reading the book")
	await press(KEY_1)
	await create_timer(5.5).timeout
	expect(cues == ["enter", "book"], "places for the guard lady: %s" % [cues])
	expect(jacek.position.distance_to(jacek.home) < 0.1 and not jacek.is_in_group("gallery_visitor"), "Jacek is back at his fence")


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
	await errands_test(game, story)
	expect(story.chapter == story.Chapter.PARTY and paused and story.has_node("Melina"), "signing the book starts the comic")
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
	expect(paused and story.phone.audio.playing and game.player.inventory.has("Mój telefon"), "phone plays on pickup")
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
	await press(KEY_TAB)
	var bag: CanvasLayer = game.player.bag
	bag.choose(bag.names.find("Mój telefon"))
	expect(paused and bag.visible, "phone lies in the bag")
	await press(KEY_E)
	expect(paused and not bag.visible and story.phone.audio.playing, "phone plays from the bag")
	await press(KEY_E)
	expect(not paused and story.chapter == story.Chapter.LEAVE, "and goes back into it")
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
