# Godot --headless --path godot --fixed-fps 30 --script ../check_opening.gd -- --fog-time=1 --night-time=10
# --no-intro checks the wake-up shortcut (Wednesday alone); with --loaded as well, Wednesday from a saved game.
# It saves to a file of its own (story/save.gd), which is removed at the end.
# --capture saves out/mgla_*.png and others, windowed. --skip-bus and --skip-comic test the individual skips.
extends SceneTree

const Save := preload("res://story/save.gd")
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
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE            # in a window the real mouse must not turn him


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
	expect(marysia.dialogue.text_label.text.contains("fajki"), "Marysia tells what she bought")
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
		var arrival = story.get_node("Arrival")
		expect(arrival.eyes(1.6) == 0.0 and arrival.eyes(2.45) > 0.3 and arrival.eyes(3.2) == 0.0 and arrival.eyes(4.0) == 1.0, "he sleeps until the driver calls")
		while arrival.elapsed < 4.3:
			await process_frame
		expect(arrival.line.text.begins_with("Mościska?!") and arrival.voice.playing and arrival.voice.stream.resource_path.contains("arrival_1_"), "and only then hears where he is")
		for shot in [[4.6, "passenger"], [5.9, "window"], [8.35, "door"], [11.4, "coach"], [14.2, "message"]]:
			while story.get_node("Arrival").elapsed < shot[0]:
				await process_frame
			await screenshot(shot[1])
		await story.get_node("Arrival").finished
	await create_timer(0.5).timeout
	expect(not story.atmo.hangover_active, "wide awake")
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


## Wednesday (story/first_fog.gd): from waking up to the siren.
func fog_test(game, story) -> void:
	var fog = story.first_fog
	var S = fog.Stage
	var player = game.player
	var krzychu = game.get_node("Krzychu")
	var gear = game.gear
	expect(story.chapter == story.Chapter.FOG and story.atmo.mode == "fog" and story.siren.playing, "wake to siren in fog")
	for npc in story.sheltered:
		expect(not npc.visible and not npc.can_process(), str(npc.name) + " sheltered")
	await create_timer(1.0).timeout
	var saved := Save.read()
	if "--no-intro" in OS.get_cmdline_user_args():
		expect(saved.is_empty(), "nothing saved without the party")
	else:
		expect(saved.get("day") == Save.WEDNESDAY and saved["inventory"] == player.inventory and not player.inventory.is_empty(), "saved after the comic: %s" % saved)
		expect(Vector2(saved["at"][0], saved["at"][2]).distance_to(Vector2(-88.95, 22.85)) < 0.1, "by the bench")
		expect(story.saved_note.modulate.a == 0.0, "not a word about it while his eyes are shut")
	expect(krzychu.visible and game.get_node("Stasiu").visible and krzychu.global_position.distance_to(Vector3(-107.0, 0, 4.6)) < 0.5, "the brothers are in their drive")
	var near: int = gear.bottles.keys().filter(func(p): return p.x < -85.0).size()
	expect(near >= 6, "%d bottles between the shop and the bus stop" % near)
	await create_timer(12.0).timeout
	expect((story.saved_note.modulate.a > 0.95) == ("--no-intro" not in OS.get_cmdline_user_args()), "then the corner says so: \"%s\"" % story.saved_note.text)
	await screenshot("zapis_sroda")
	await create_timer(2.0).timeout
	expect(not fog.phone.enabled and not story.objective.visible, "silence until he asks for his phone")
	await create_timer(3.0).timeout
	expect(fog.phone.enabled and story.objective.visible and story.objective.text.contains("ławką"), "then it buzzes")
	expect(story.get_node("Hangover").THOUGHTS.size() == 4, "nothing written on his hand")
	await press(KEY_N)
	await press(KEY_T)
	expect(story.atmo.mode == "fog", "weather shortcuts cannot skip the search")
	var eye := Vector3(-88.95, 1.77, 22.85)                # where he woke up
	player.place(eye, fog.phone.global_position - eye)
	await create_timer(0.4).timeout
	expect(player.focus == fog.phone, "phone within reach of where he wakes up")
	await screenshot("mgla_1_lawka")
	await press(KEY_E)
	expect(paused and fog.phone.panel.visible and fog.phone.audio.playing and player.inventory.has(fog.DEAD), "it plays on pickup")
	while fog.phone.t < 11.8:
		await process_frame
	expect(not fog.phone.audio.playing and fog.phone.tape.playing and fog.phone.tape.stream.resource_path.ends_with("klatwa.wav")
			and fog.phone.caption.text.contains("pająk"), "the curse, after the glass")
	await screenshot("mgla_2_dyktafon")
	await press(KEY_E)
	await process_frame
	expect(paused and not fog.phone.tape.playing and fog.phone.caption.text.contains("Bateria: 0%"), "skipped to the end, where the battery dies")
	await press(KEY_E)
	expect(not paused and fog.stage == S.LEAVE, "put away: out of the village")
	expect(said(fog, "sr_chiny.mp3"), "and says what he thinks of it")
	expect(not player.bag.actions.has(fog.DEAD), "a dead phone does not play")
	eye = krzychu.global_position + Vector3(1.1, 1.65, 1.5)
	var face: Vector3 = krzychu.global_position + Vector3.UP * 1.6
	expect(await talk(game, krzychu, eye, face, []) and krzychu.dialogue.node_id == "idziesz", "Krzychu sends him on his way")
	await press(KEY_E)
	await press(KEY_E)
	expect(fog.stage == S.LEAVE and krzychu.dialogue == null, "and nothing more")

	player.place(Vector3(286, 1.65, 0), Vector3.RIGHT)   # within 9 m of perimeter.gd's east side
	await create_timer(2.5).timeout
	expect(story.crossings == 1 and player.position.distance_to(Vector3(-100.5, 0, 12)) < 2, "road loops to bus stop")
	expect(fog.stage == S.KRZYCHU and story.note.text.contains("nie da się wyjechać"), "he understands")
	fog.caption.left = 0.0                                  # the last thought: he has not walked here
	await process_frame
	await process_frame
	expect(not fog.caption.label.visible, "one text at a time")
	var waited := 0.0
	while not fog.caption.label.visible and waited < 15.0:
		await process_frame
		waited += 1.0 / 30.0
	expect(fog.caption.label.text.contains("Krzychu, kurwa") and story.note.modulate.a < 0.02, "and whom to ask")
	var stasiu = game.get_node("Stasiu")
	stasiu.sub_label.text = "„Próba. Tego Stasiu nie mówi.”"
	stasiu.sub_box.modulate.a = 1.0
	stasiu.sub_box.show()
	await process_frame
	await process_frame
	expect(stasiu.sub_box.visible and not stasiu.sub_box.get_global_rect().intersects(fog.caption.label.get_global_rect()), "his thought stands above Stasiu's words")
	await screenshot("mgla_3_petla")
	stasiu.sub_box.hide()
	expect(await talk(game, krzychu, eye, face, [KEY_ESCAPE]) and fog.stage == S.KRZYCHU, "left early: ask again")
	expect(await talk(game, krzychu, eye, face, [KEY_1, KEY_1, KEY_1]) and krzychu.dialogue.node_id == "zdechl", "he denies everything")
	await screenshot("mgla_4_krzychu")
	await press(KEY_1)
	expect(fog.stage == S.CHARGE and not story.objective.text.contains("zł"), "to the shop")

	eye = gear.NOTE_AT + Vector3(0.75, 0.72, 0.15)
	player.place(eye, gear.NOTE_AT - eye)
	await create_timer(0.8).timeout
	expect(player.focus == gear.note, "Halinka's note")
	await press(KEY_E)
	await press(KEY_1)
	var box = get_nodes_in_group("modal")[0]
	expect(box.node_id == "prad_drogo" and fog.plugged == null, "no money, no socket")
	await press(KEY_ESCAPE)
	await create_timer(0.8).timeout
	expect(story.objective.text.contains("Prąd: 1 zł"), "now he knows the price")
	for bottle in gear.bottles.values().slice(0, 5):
		bottle.interact(player)
	await press(KEY_E)
	await press(KEY_2)
	await press(KEY_1)
	box = get_nodes_in_group("modal")[0]
	expect(box.node_id == "prad" and fog.plugged and player.inventory.count(gear.COIN) == 4 and not player.inventory.has(fog.DEAD), "one of five zlotys for the socket")
	await press(KEY_1)
	expect(box.node_id == "prad_znicz", "why a candle")
	await press(KEY_ESCAPE)
	player.place(eye, fog.plugged.global_position - eye)
	await create_timer(1.0).timeout
	expect(player.focus == fog.plugged, "the phone on the counter")
	await screenshot("mgla_5_lada")
	await press(KEY_E)
	expect(fog.stage == S.CHARGE and fog.caption.label.text.contains("procent") and said(fog, "sr_ladowanie.mp3"), "not yet")
	# He has spent the rest on something else and there is not a bottle left.
	for i in 3:
		player.inventory.erase(gear.COIN)
	for bottle in gear.bottles.values():
		bottle.queue_free()
	gear.bottles.clear()
	await create_timer(1.0).timeout
	expect(gear.bottles.size() >= 8, "new bottles for who has none left (%d)" % gear.bottles.size())
	while fog.charge < 1.0:
		await process_frame
	player.place(eye, fog.plugged.global_position - eye)      # in a window the real mouse may have turned him
	await create_timer(0.8).timeout
	# Whoever offers a talk (Awokado on his round, say) has the E key first.
	var offers: Array = game.get_children().filter(func(n): return n != player and n.get("can_talk") == true).map(func(n): return n.name)
	expect(player.focus == fog.plugged, "still at the phone (focus %s, talk offered by %s, windows %s, at %s)" % [player.focus, offers, get_nodes_in_group("modal"), player.position])
	await press(KEY_E)
	expect(fog.stage == S.CHARGE and fog.caption.label.text.contains("znicza") and said(fog, "sr_bez_znicza.mp3"), "charged, but no candle")
	for i in 3:
		player.inventory.append(gear.COIN)
	player.place(eye, gear.NOTE_AT - eye)
	await create_timer(0.4).timeout
	await press(KEY_E)
	await press(KEY_2)
	await press(KEY_2)
	await press(KEY_ESCAPE)
	expect(player.inventory.has(fog.CANDLE) and not player.inventory.has(gear.COIN), "four zlotys for the candle")
	player.place(eye, fog.plugged.global_position - eye)
	await create_timer(0.8).timeout
	expect(story.objective.text.contains("Zabierz go z lady"), "the objective says so")
	await press(KEY_E)
	expect(fog.stage == S.TAPE and player.inventory.has(fog.ALIVE) and said(fog, "sr_naladowany.mp3"), "phone taken")
	player.bag.actions[fog.ALIVE].call()
	expect(paused and fog.phone.audio.playing, "it plays from the bag")
	await press(KEY_E)
	expect(not paused and fog.stage == S.TAPE, "and goes back into it")

	eye = krzychu.global_position + Vector3(1.1, 1.65, 1.5)
	expect(await talk(game, krzychu, eye, face, [KEY_1]) and krzychu.dialogue.mouth == fog.phone.tape and fog.phone.tape.playing
			and fog.phone.tape.stream.resource_path.ends_with("klatwa_koniec.wav"), "the phone speaks for itself")
	await press(KEY_1)
	expect(krzychu.dialogue.node_id == "podobny" and not fog.phone.tape.playing and krzychu.dialogue.mouth == krzychu.voice, "he hears himself")
	expect(story.chapter == story.Chapter.FOG, "quiet so far")
	await press(KEY_1)
	while story.chapter == story.Chapter.FOG:
		await process_frame
	expect(krzychu.dialogue.spoken <= 0.0, "he gets as far as „Przecież to nic nie…”")
	expect(krzychu.dialogue and story.siren.playing and story.siren.get_playback_position() < 1.0 and story.phase == "fog", "the curse said aloud brings the siren")
	await create_timer(1.6).timeout
	expect(krzychu.dialogue == null and fog.caption.label.text.contains("o kurwa") and fog.caption.mouth == krzychu.voice, "…o kurwa")
	await screenshot("mgla_6_syrena")


## Is this what the hero's caption is saying aloud?
func said(fog: Node, take: String) -> bool:
	return fog.caption.mouth == fog.caption.voice and fog.caption.voice.stream.resource_path.ends_with(take)


func run() -> void:
	Save.file = "user://check_opening_%d.json" % OS.get_process_id()
	if "--loaded" in OS.get_cmdline_user_args():
		Save.waiting = {"day": -1, "at": [-88.95, 0.12, 22.85], "turn": 0.0, "knows": false, "score": 0, "crossings": 0,
				"inventory": ["Dwa kapsle", "Łyżka z rowu", "Drobne na bilet"], "said": ["pomnik"]}
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	var story = game.get_node("Outbreak")
	if "--no-intro" not in OS.get_cmdline_user_args():
		await friday(game, story)
	else:
		await create_timer(0.1).timeout
	await fog_test(game, story)
	var pack = game.get_node("Spiders")
	await create_timer(6.5).timeout
	expect(story.phase == "night" and story.clock.visible and pack.night == 1, "first night")
	expect(get_nodes_in_group("centipedes").all(func(c): return not c.visible), "with spiders only")
	await create_timer(2.5).timeout
	expect(story.note.text == story.NIGHT_NOTES[0] and not story.has_node("FirstFog"), "the first fog is over")
	var listen: Callable = game.player.bag.actions["Mój telefon"]
	expect(listen.is_valid(), "the recording is still in the bag")
	if listen.is_valid():
		listen.call()
		expect(paused, "and plays")
		await press(KEY_E)
		expect(not paused, "until he puts it away")
	game.player.place(Vector3(-188.4, 1.65, -79), Vector3.FORWARD)
	await create_timer(2.5).timeout
	expect(story.crossings == 2 and game.player.position.distance_to(Vector3(-76.5, 0, 12)) < 2, "west exit still loops")
	await create_timer(16.0).timeout
	expect(story.phase == "day" and game.walker.can_process() and game.walker.visible, "villagers return at dawn")
	expect(pack.night == 2, "the next night is the second")
	expect(story.chapter == story.Chapter.DAY and story.days.number == 0 and story.left == INF, "Thursday, without a timer")
	expect(story.note.text.begins_with("Czwartek") and story.objective.visible and story.objective.text.contains("Stasiu"), "Stasiu is waiting (from here on: check_days.gd)")
	expect(Save.read().get("day") == 0, "and Thursday is saved")
	DirAccess.remove_absolute(Save.file)
	game.queue_free()
	await create_timer(0.5).timeout
	print("opening: ", "all ok" if ok else "FAILED")
	quit(0 if ok else 1)
