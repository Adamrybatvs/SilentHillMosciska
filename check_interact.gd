# Checks the E key ("interact") and that the old camera hotkeys are gone:
# a pickup in front of the player gets the "[E]" hint and goes to player.inventory on E,
# a readable opens a DialogueBox that E closes, E next to Krzychu opens his conversation,
# and Home / 1 / M / G / P / E (nothing in front) no longer move the player. Tab: check_bag.gd.
# Run: Godot_console --path godot --script ../check_interact.gd -- --shots= --no-story
extends SceneTree

var game: Node
var player: CharacterBody3D
var ok := true


func _initialize():
	run.call_deferred()


func wait(frames: int) -> void:
	for i in frames:
		await physics_frame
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


func run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await wait(10)
	player = game.get_node("Player")
	expect("input action 'interact' exists", InputMap.has_action("interact"))

	# open spot by the start; face -Z
	player.place(Vector3(0.0, 1.7, 9.0), Vector3(0, 0, -1))
	await wait(5)
	var start := player.global_position
	for k in [KEY_HOME, KEY_1, KEY_0, KEY_M, KEY_G, KEY_P, KEY_U, KEY_K, KEY_E]:
		await press(k)
	expect("old camera keys do not move the player (moved %.2f m)" % player.global_position.distance_to(start),
		player.global_position.distance_to(start) < 0.3)

	# pickup
	var eye: Vector3 = player.cam.global_position
	var ahead: Vector3 = -player.cam.global_basis.z
	var bottle := Interactable.new()
	bottle.kind = "pickup"
	bottle.item_name = "butelka"
	game.add_child(bottle)
	bottle.global_position = eye + ahead * 1.2
	await wait(3)
	expect("pickup is in focus, hint '%s'" % player.use_hint.text, player.focus == bottle and player.use_hint.visible)
	await press(KEY_E)
	expect("pickup went to inventory %s" % str(player.inventory), "butelka" in player.inventory and not bottle.visible)
	await wait(2)
	expect("hint hidden after pickup", not player.use_hint.visible)

	# out of reach / behind the player: no focus
	var far := Interactable.new()
	far.kind = "pickup"
	game.add_child(far)
	far.global_position = eye - ahead * 1.2
	await wait(3)
	expect("thing behind the player is not in focus", player.focus == null)
	far.queue_free()

	# readable
	var note := Interactable.new()
	note.kind = "read"
	note.title = "Kartka"
	note.text = "Nie wychodź po zmroku."
	game.add_child(note)
	note.global_position = eye + ahead * 1.0
	await wait(3)
	expect("note hint '%s'" % player.use_hint.text, player.focus == note and player.use_hint.text == "[E]  Przeczytaj")
	await press(KEY_E)
	expect("note opened a dialogue box", get_nodes_in_group("modal").size() == 1)
	await wait(90)                     # let the text type out
	await press(KEY_E)
	await wait(2)
	expect("E closed the note", get_nodes_in_group("modal").is_empty())
	note.queue_free()
	await wait(2)

	# Krzychu
	var kz: Node3D = game.get_node("Krzychu")
	var front := Vector3(kz.global_basis.z.x, 0, kz.global_basis.z.z).normalized()   # he faces +Z
	player.place(kz.global_position + front * 1.6 + Vector3.UP * 1.7, -front + Vector3(0, -0.15, 0))
	await wait(6)
	expect("Krzychu offers talk", kz.can_talk)
	expect("player shows no item hint next to Krzychu", not player.use_hint.visible)
	await press(KEY_E)
	expect("E opened Krzychu's conversation", kz.get("dialogue") != null)

	print("RESULT: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
