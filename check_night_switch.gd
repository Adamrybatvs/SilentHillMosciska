# The debug night switch in the Esc menu (ui/controls_menu.gd): opened with Esc and pressed with the mouse.
# The parts can run side by side:
# Godot --headless --fixed-fps 60 --path godot --script ../check_night_switch.gd -- --part=story
# Godot --headless --fixed-fps 60 --path godot --script ../check_night_switch.gd -- --no-story --part=free
# A picture of the menu (windowed, not --headless): -- --shots= --part=picture --out=<file.png>
extends SceneTree

var game: Node
var atmo: Node
var menu: CanvasLayer
var button: CheckButton
var ok := true


func _initialize():
	run.call_deferred()


func expect(what: String, cond: bool) -> void:
	print(("ok    " if cond else "FAIL  ") + what)
	ok = ok and cond


func wait(seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		await process_frame


func key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		root.push_input(e)
	await wait(0.1)


func click(c: Control) -> void:
	var at := c.get_global_transform_with_canvas() * (c.size / 2.0)
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move, true)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		e.pressed = down
		root.push_input(e, true)
	await wait(0.1)


## Esc, a click on the switch, Esc.
func press() -> void:
	await key(KEY_ESCAPE)
	if not menu.is_open():
		print("      the menu did not open")
	await click(button)
	await key(KEY_ESCAPE)


func run() -> void:
	var part := "free"
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.trim_prefix("--part=")
		elif a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1280, 720)            # else the menu lies outside the tiny window
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	if not game.is_node_ready():
		await game.ready
	await wait(1.0)
	atmo = game.get_node("Atmosphere")
	button = game.find_child("DebugNight", true, false)
	expect("the menu has the switch", button != null)
	if button == null:
		quit(1)
		return
	menu = game.get_node("ControlsMenu")
	match part:
		"free":
			await free_play()
		"story":
			await story()
		"picture":
			await key(KEY_ESCAPE)
			await click(button)
			await wait(1.0)
			root.get_texture().get_image().save_png(out)
	print("night switch: ", "all ok" if ok else "FAILED")
	quit(0 if ok else 1)


func free_play() -> void:
	expect("starts by day", atmo.mode == "day")
	await key(KEY_ESCAPE)
	expect("Esc opens the menu, the switch is off", menu.is_open() and paused and not button.button_pressed)
	await click(button)
	expect("a click makes it night at once", atmo.mode == "night" and button.button_pressed and menu.is_open())
	await click(button)
	expect("another click brings the day back", atmo.mode == "day" and not button.button_pressed)
	await click(button)
	await key(KEY_ESCAPE)
	expect("back in the game it is still night", not paused and atmo.mode == "night")
	await wait(1.0)
	var active := 0
	for s in game.get_node("Spiders").get_children():
		if s is Node3D and s.visible:
			active += 1
	expect("the spiders are out (%d)" % active, active > 0)
	expect("the torch is on", atmo.torch_on)
	await key(KEY_T)
	expect("T still ends the night", atmo.mode == "day" and not atmo.torch_on)
	await key(KEY_N)
	await press()
	expect("from fog to night", atmo.mode == "night")
	await press()
	expect("and back to fog", atmo.mode == "fog")


func story() -> void:
	var s := game.get_node("Outbreak")
	var C = s.Chapter
	expect("on the bus the switch is locked", s.chapter == C.BUS and not s.can_switch_night())
	await key(KEY_SPACE)                       # skips the ride
	await wait(3.0)
	expect("Friday has begun", s.chapter == C.FRIDAY)
	await key(KEY_T)
	expect("T stays blocked in the story", atmo.mode == "day")
	await press()
	expect("the switch makes it night on Friday", atmo.mode == "night" and s.phase == "night")
	expect("without a clock to dawn", not s.clock.visible)
	await wait(3.0)
	expect("the chapter goes on", s.chapter == C.FRIDAY and atmo.mode == "night")
	await press()
	expect("and off: day again", atmo.mode == "day" and s.phase == "day" and s.chapter == C.FRIDAY)

	s._begin_search()
	await wait(0.2)
	expect("Iwona's chapter starts in fog", atmo.mode == "fog" and s.chapter == C.IWONA)
	await press()
	expect("night in Iwona's chapter", atmo.mode == "night" and not s.clock.visible)
	await press()
	expect("fog again, the neighbours stay hidden", atmo.mode == "fog" and not game.get_node("Krzychu").visible)

	s.chapter = C.LEAVE
	await press()
	s._finish_escape()
	expect("the last chapter ends at night: the clock runs", s.phase == "night" and s.clock.visible)
	var left: float = s.left
	await wait(1.0)
	expect("down to dawn", s.left < left)
	await press()
	expect("off in free play: fog, no clock", atmo.mode == "fog" and s.phase == "fog" and not s.clock.visible)
	s._nightfall()
	await wait(0.5)
	await key(KEY_ESCAPE)
	expect("locked while the story brings the night", button.disabled)
	await click(button)
	expect("a click then does nothing", atmo.mode == "fog")
	await key(KEY_ESCAPE)
	await wait(8.0)
	await key(KEY_ESCAPE)
	expect("after nightfall it shows night and works", atmo.mode == "night" and button.button_pressed and not button.disabled)
	await key(KEY_ESCAPE)
