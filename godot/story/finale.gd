## Sunday, the way out (story/days.gd): the player pays, the doors shut, and Krzychu waves him off. What he says still comes
## true: on the way out of the village the board over the windscreen turns from WARSZAWA to PEKIN. Then the end card; Enter
## starts the game again. Space skips the ride.
extends Node3D

const STOP := preload("res://story/arrival.gd").STOP
const SHUT := 3.7                                     # seconds: the doors begin to close
const DRIVE := 4.6                                    # the coach moves off
const AHEAD := 9.0                                    # from here on we see it from the road in front
const TURNS := 11.0                                   # the board begins to turn
const BEHIND := 15.4                                  # and now from behind
const TITLE := 20.0
const TOP := 11.0                                     # m/s
const PULL := 1.94                                    # m/s², as in arrival.gd
const FLAPS := "AĄBCĆDEFGHIJKLŁMNOPRSŚTUWYZ "
const FROM := "WARSZAWA"
const TO := "PEKIN   "

var bus: Node3D
var words := {}
var elapsed := 0.0
var main: Node
var player: Node
var camera := Camera3D.new()
var layer := CanvasLayer.new()
var shade := ColorRect.new()
var line := Label.new()
var card := VBoxContainer.new()
var engine := AudioStreamPlayer.new()
var again := AudioStreamPlayer.new()                  # the same recording once more, for the longer way
var click := AudioStreamPlayer.new()
var talk := AudioStreamPlayer.new()                   # the driver and the hero
var played := {}
var board := ""


func _ready() -> void:
	add_to_group("modal")
	main = get_parent().main
	player = main.player
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	main.get_node("Hud").hide()
	camera.near = 0.045
	camera.far = 900.0
	add_child(camera)
	camera.make_current()
	layer.layer = 15
	add_child(layer)
	shade.color = Color.BLACK
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(shade)
	_text(line, 28, Color(0.98, 0.96, 0.9))
	line.anchor_left = 0.04
	line.anchor_right = 0.96
	line.anchor_top = 0.76
	line.anchor_bottom = 0.94
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	layer.add_child(line)
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.add_theme_constant_override("separation", 20)
	for row: Array in [[words["koniec"], 72, Color("ffe0a1")], [words["linia"], 25, Color("d8d2c4")],
			[words["pajaki"] % main.get_node("Spiders").score, 19, Color("a59f92")], [words["enter"], 17, Color("8b867b")]]:
		var label := Label.new()
		_text(label, row[1], row[2])
		label.text = row[0]
		label.modulate.a = 0.0
		card.add_child(label)
	layer.add_child(card)
	for source: AudioStreamPlayer in [engine, again, click, talk]:
		source.bus = &"SFX"
		add_child(source)
	engine.stream = preload("res://story/autobus.wav")
	again.stream = engine.stream
	again.volume_db = -5.0
	click.stream = preload("res://ui/bag/brzek.wav")
	click.volume_db = -12.0
	_frame()


func _text(label: Label, size: int, color: Color) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.84))
	label.add_theme_constant_override("outline_size", 5)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_F11:
		return
	get_viewport().set_input_as_handled()
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if elapsed < TITLE and event.keycode in [KEY_SPACE, KEY_ESCAPE]:
		elapsed = TITLE
		engine.stop()
		again.stop()
		talk.stop()
	elif elapsed > TITLE + 2.5 and event.keycode in [KEY_ENTER, KEY_KP_ENTER] and get_tree().current_scene:
		get_tree().reload_current_scene()


func _process(delta: float) -> void:
	elapsed += delta
	_frame()


## Metres driven `t` seconds after moving off: it pulls away as on Friday, then keeps its speed.
static func _driven(t: float) -> float:
	var reached := TOP / PULL
	return PULL / 2.0 * t * t if t < reached else PULL / 2.0 * reached * reached + TOP * (t - reached)


## True the first time it is asked after second `at`.
func _once(what: String, at: float) -> bool:
	if elapsed < at or elapsed > TITLE or played.has(what):
		return false
	played[what] = true
	return true


func _frame() -> void:
	var t := elapsed
	var distance := _driven(maxf(0.0, t - DRIVE))
	bus.position = STOP + Vector3.RIGHT * distance
	bus.animate(distance, 1.0 - smoothstep(SHUT, SHUT + 0.65, t))
	var sway := 0.005 * sin(16.0 * t) * smoothstep(DRIVE, DRIVE + 1.0, t)
	if t < AHEAD:                                     # from a seat, over the people on the pavement
		camera.fov = 72.0
		camera.position = bus.position + Vector3(0.58, 2.07 + sway, 0.67)
		var heading := lerpf(1.42, 2.25, smoothstep(DRIVE + 0.5, AHEAD - 0.6, t))
		camera.look_at(camera.position + Vector3(cos(heading), -0.09, sin(heading)))
	elif t < BEHIND:                                  # going before it, the board in the middle
		camera.fov = lerpf(46.0, 30.0, smoothstep(AHEAD, TURNS, t))
		camera.position = bus.position + Vector3(13.5, 2.0 + sway, -1.5)
		camera.look_at(bus.position + Vector3(4.7, lerpf(1.9, 2.45, smoothstep(AHEAD, TURNS, t)), 0))
	else:                                             # it leaves us standing in the road
		camera.fov = 55.0
		camera.position = STOP + Vector3(_driven(BEHIND - DRIVE) - 11.0, 1.75, 1.3)
		camera.look_at(bus.position + Vector3(-4.7, 1.6, 0))
	_turn_board(t)
	if _once("doors", SHUT - 0.45):
		engine.play(8.0)
	if _once("further", AHEAD - 0.3):
		again.play(9.4)
	if _once("away", BEHIND):
		engine.play(10.3)
	var krzychu: Node = main.get_node("Krzychu")
	if _once("china", DRIVE + 0.5):
		krzychu.wave_time = 0.0
		krzychu.voice.stream = krzychu.LINES[0]
		krzychu.voice.play()
	if _once("wave", DRIVE + 2.6):
		krzychu.wave_time = 0.0
	var said := ""
	for cue: Array in [[0.7, 2.1, "bilet", "res://story/nd_bilet.mp3"], [2.2, 4.1, "drobne", "res://characters/player/voice/nd_drobne.mp3"],
			[DRIVE + 0.5, DRIVE + 3.4, "krzychu", ""], [TURNS + 1.6, BEHIND, "kierowca", "res://story/nd_kierowca.mp3"]]:
		if t >= cue[0] and t < cue[1]:
			said = words[cue[2]]
			if cue[3] != "" and _once(cue[2], cue[0]):
				talk.stream = load(cue[3])
				talk.play()
	line.text = said
	shade.color.a = 1.0 - smoothstep(0.1, 0.9, t) + smoothstep(TITLE - 2.4, TITLE - 0.3, t)
	for i in card.get_child_count():
		card.get_child(i).modulate.a = smoothstep(TITLE + 0.2 + 0.7 * i, TITLE + 1.0 + 0.7 * i, t)


## Letter after letter clatters through the alphabet to its place.
func _turn_board(t: float) -> void:
	var out := ""
	for i in FROM.length():
		var share := (t - TURNS - 0.09 * i) / 1.1
		if share <= 0.0:
			out += FROM[i]
		elif share >= 1.0:
			out += TO[i]
		else:
			out += FLAPS[posmod(int(share * 14.0) * 5 + i * 7, FLAPS.length())]
	if out == board:
		return
	board = out
	bus.show_town(out.strip_edges(false, true))
	if t > TURNS and t < TURNS + 2.0:
		click.pitch_scale = randf_range(1.7, 2.3)
		click.play()
