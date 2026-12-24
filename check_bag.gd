# The player's bag (ui/bag/bag.gd): Tab opens and closes it, the game stands still meanwhile, it shows
# what is in player.inventory, uses things, announces changes and stays shut during a conversation.
# Godot --headless --path godot --script ../check_bag.gd -- --shots= --no-story
# Without --headless it also times the first opening and saves out/godot/bag_*.png.
extends SceneTree

const Things = preload("res://story/items.gd")
var game: Node
var player: Node
var bag: CanvasLayer
var ok := true
var windowed := DisplayServer.get_name() != "headless"


func _initialize():
	run.call_deferred()


func wait(frames: int) -> void:
	for i in frames:
		await process_frame


func press(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await wait(2)


func expect(what: String, cond: bool) -> void:
	print(("ok    " if cond else "FAIL  ") + what)
	ok = ok and cond


func shot(title: String) -> void:
	if not windowed:
		return
	await wait(45)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("../out/godot/bag_%s.png" % title)


func time_opening(what: String) -> void:
	if not windowed:
		return
	for state in ["closed", "opening"]:
		var slowest := 0.0
		var sum := 0.0
		var from := Time.get_ticks_usec()
		if state == "opening":
			bag.open()
		for i in 30:
			await process_frame
			var now := Time.get_ticks_usec()
			slowest = maxf(slowest, (now - from) / 1000.0)
			sum += (now - from) / 1000.0
			from = now
		print("%s, %s: slowest frame %.1f ms, mean %.1f ms" % [what, state, slowest, sum / 30.0])
	bag.close()


func run():
	if windowed:                       # keep the real mouse and keyboard out of it
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH, true)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await wait(60)
	player = game.get_node("Player")
	bag = player.bag

	# every thing has its words, and a model that lies on the cloth
	for thing in Things.texts:
		var about: Dictionary = Things.texts[thing]
		var model := Things.model(about["model"])
		var size: Vector3 = bag._bounds(model).size
		expect("%s: words, model %s" % [thing, size.snappedf(0.001)], about["text"] != "" \
				and maxf(size.x, size.z) > 0.05 and maxf(size.x, size.z) < 0.24)
		model.free()

	var start: Vector3 = player.global_position
	await time_opening("empty cloth")
	await press(KEY_TAB)
	expect("Tab opens the bag and stops the game", bag.visible and paused)
	expect("no bag yet: '%s'" % bag.text_label.text, bag.text_label.text == bag.NOTHING_YET and not bag.sheet.visible)
	await shot("kieszenie")
	await press(KEY_TAB)
	expect("Tab closes it", not bag.visible and not paused and get_nodes_in_group("modal").is_empty())

	for thing in Things.texts:
		player.inventory.append(thing)
	player.inventory.append("Dwa kapsle")
	await wait(3)
	expect("changes announced", bag.toast_ui.visible and bag.toast.text.contains("+  Łyżka z rowu") and bag.toast.text.contains("[Tab]"))
	await shot("nowe")
	await time_opening("with things")
	await press(KEY_TAB)
	expect("same thing twice lies there once", bag.names.size() == Things.texts.size() and bag.holders.size() == mini(8, bag.names.size()))
	await shot("rzeczy")
	for i in bag.names.size():
		expect("chosen: " + bag.name_label.text, bag.selected == i and bag.name_label.text.begins_with(bag.names[i]) \
				and bag.text_label.text == Things.texts[bag.names[i]]["text"])
		if windowed and i > 0:
			await shot("rzecz_%d" % i)
		await press(KEY_RIGHT)
	expect("round to the first", bag.selected == 0)
	await press(KEY_DOWN)
	expect("a row down", bag.selected == 4)
	await press(KEY_UP)
	await press(KEY_E)
	expect("E: '%s'" % bag.text_label.text, bag.text_label.text == Things.texts[bag.names[0]]["use"])
	await press(KEY_W)
	expect("no walking or turning meanwhile", player.global_position.distance_to(start) < 0.3)

	var called := []
	bag.actions["Mój telefon"] = func(): called.append(paused)
	bag.choose(bag.names.find("Mój telefon"))
	await press(KEY_E)
	expect("a thing with an action closes the bag first", called == [false] and not bag.visible)

	# more than fits on the cloth, and names nobody has described
	for i in 5:
		player.inventory.append("grzyb %d" % i)
	await press(KEY_TAB)
	await press(KEY_LEFT)
	var last: int = (bag.names.size() - 1) / 8 * 8
	expect("the last cloth, %d things" % bag.holders.size(), bag.first == last and bag.holders.size() == bag.names.size() - last)
	await shot("nieznane")
	await press(KEY_ESCAPE)
	expect("Esc closes the bag, not opens the menu", not bag.visible and not paused and not game.get_node("ControlsMenu").is_open())

	player.inventory.clear()
	await wait(3)
	expect("losses announced", bag.toast.text.contains("–  Łyżka z rowu"))
	bag.toast_left = 0.01
	await wait(5)
	expect("the note goes away", not bag.toast_ui.visible)
	await press(KEY_TAB)
	expect("empty: '%s'" % bag.text_label.text, bag.text_label.text == bag.EMPTY and bag.sheet.visible)
	await press(KEY_TAB)

	var box := DialogueBox.new()
	root.add_child(box)
	box.open({"start": "a", "nodes": {"a": {"text": "Czego?", "end": true}}}, "", null, player)
	await press(KEY_TAB)
	expect("shut during a conversation", not bag.visible)
	box.close()
	await wait(2)
	player.knock_down(1.0)
	await press(KEY_TAB)
	expect("shut while he lies on the ground", not bag.visible)

	print("RESULT: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
