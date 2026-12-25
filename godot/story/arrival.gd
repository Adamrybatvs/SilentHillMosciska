## Friday, before the party. The same roadside shelter is used on Wednesday.
## He sleeps through the ride and does not know the place: the driver's call wakes him (the driver is in autobus.wav, 1.6 to
## 3.75 s), and only on the verge does he find out that these are the wrong Mościska.
extends Node3D

signal finished

const STOP := Vector3(-91.85, -0.035, 13.04)
const VERGE := Vector3(-87.9, 1.7, 19.85)
const ROAD := Vector3(1, -0.046, -0.58)
const LINES := [
	[1.45, 3.75, "Kierowca: Mościska! Wysiada ktoś?"],
	[3.75, 7.5, "Mościska?! O kurwa, tak szybko? Muszę wysiadać!"],
	[9.85, 12.35, "Czekaj… Co mi przysłali?"],
	[12.45, 18.2, "Mościska pod Warszawą…\nJa pierdolę. To nie te Mościska."]
]

var elapsed := 0.0
var warmup_frames := 3
var bus := preload("res://story/bus.gd").new()
var camera := Camera3D.new()
var layer := CanvasLayer.new()
var shade := ColorRect.new()
var line := Label.new()
var message := Label.new()
var sound := AudioStreamPlayer.new()
var voice := AudioStreamPlayer.new()
var played_cues := {}
var player: CharacterBody3D
@onready var atmo: Node = get_parent().atmo


func _ready() -> void:
	add_to_group("modal")
	player = get_parent().main.player
	player.place(VERGE, ROAD)
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	add_child(bus)
	camera.near = 0.045
	add_child(camera)
	camera.make_current()
	layer.layer = 15
	add_child(layer)
	shade.color = Color.BLACK
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(shade)
	var stamp := Label.new()
	stamp.text = "PIĄTEK    /    18:30"
	_label(stamp, 0.045, 0.06, 0.48, 0.13, 19, HORIZONTAL_ALIGNMENT_LEFT)
	var skip := Label.new()
	skip.text = "SPACJA   Pomiń przejazd"
	_label(skip, 0.51, 0.06, 0.955, 0.13, 16, HORIZONTAL_ALIGNMENT_RIGHT)
	_label(line, 0.04, 0.74, 0.96, 0.96, 28, HORIZONTAL_ALIGNMENT_CENTER)
	message.text = "WIADOMOŚĆ   •   18:29\nDaj znać, jak dojedziesz.\nMościska pod Warszawą. Czekam na przystanku."
	var style := StyleBoxFlat.new()
	style.bg_color = Color("172027f2")
	style.set_corner_radius_all(10)
	style.set_content_margin_all(15)
	message.add_theme_stylebox_override("normal", style)
	_label(message, 0.23, 0.29, 0.77, 0.58, 21, HORIZONTAL_ALIGNMENT_CENTER)
	message.hide()
	sound.bus = &"SFX"
	sound.stream = preload("res://story/autobus.wav")
	add_child(sound)
	voice.bus = &"SFX"
	add_child(voice)
	bus.position = STOP - Vector3.RIGHT * 22.58
	bus.animate(-22.58, 0)
	camera.position = bus.position + Vector3(0.58, 2.07, 0.67)
	camera.look_at(camera.position + Vector3(1, -0.07, 0.27))


func _label(label: Label, left: float, top: float, right: float, bottom: float, size: int, alignment: HorizontalAlignment) -> void:
	layer.add_child(label)
	label.anchor_left = left
	label.anchor_top = top
	label.anchor_right = right
	label.anchor_bottom = bottom
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", maxi(14, roundi(size * minf(1.0, get_viewport().get_visible_rect().size.x / 1240.0))))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.84))
	label.add_theme_constant_override("outline_size", 5)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_F11:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ESCAPE]:
		_finish()


## How far his eyes are open: a flicker at "Mościska!", then wide at "Wysiada ktoś?".
static func eyes(t: float) -> float:
	return 0.32 * smoothstep(1.95, 2.3, t) * (1.0 - smoothstep(2.6, 2.95, t)) + smoothstep(3.55, 4.0, t)


func _process(delta: float) -> void:
	# Let the street and navigation finish their first frame before the sound starts.
	if warmup_frames > 0:
		warmup_frames -= 1
		if warmup_frames == 0:
			sound.play()
		return
	elapsed += delta
	var t := elapsed
	if t >= 18.4:
		_finish()
		return
	var braking := maxf(0, 5.2 - t)
	var leaving := maxf(0, t - 9.35)
	var distance := -0.835 * braking * braking + 0.97 * leaving * leaving
	bus.position = STOP + Vector3.RIGHT * distance
	bus.animate(distance, smoothstep(5.52, 6.17, t) - smoothstep(8.43, 9.08, t))
	# Asleep, his head against the right window. He starts up, glances through it, then a short cut as we step off.
	atmo.set_hangover(Vector3(0.5 * (1.0 - smoothstep(4.2, 5.6, t)), t, eyes(t)))
	if t < 7.6:
		var asleep := 1.0 - smoothstep(3.55, 4.25, t)
		var turn := smoothstep(4.7, 6.5, t)
		camera.fov = 72.0
		camera.position = bus.position + Vector3(0.58, 2.07 + 0.005 * sin(16.0 * t) + 0.23 * smoothstep(6.2, 7.45, t) - 0.13 * asleep, 0.67 + 0.2 * asleep)
		var heading := lerpf(lerpf(0.27, 0.72, asleep), 1.19, turn)
		camera.look_at(camera.position + Vector3(cos(heading), -0.07 - 0.08 * turn - 0.2 * asleep, sin(heading)))
		camera.rotate_object_local(Vector3.BACK, -0.3 * asleep)
	else:
		camera.fov = 70.0
		camera.position = VERGE
		var follow := smoothstep(8.7, 13.9, t)
		camera.look_at(camera.position + Vector3(0, -0.016, -1).slerp(ROAD.normalized(), follow))
	shade.color.a = 1.0 - smoothstep(1.4, 1.8, t) + smoothstep(7.05, 7.52, t) - smoothstep(7.7, 8.15, t)
	message.visible = t > 11.6
	message.modulate.a = smoothstep(11.6, 12.1, t) * (1.0 - smoothstep(16.3, 16.9, t))
	line.hide()
	for i in LINES.size():
		var cue: Array = LINES[i]
		if t >= cue[0] and t < cue[1]:
			line.text = cue[2]
			line.show()
			if i > 0 and not played_cues.has(i):
				played_cues[i] = true
				var path := "res://characters/player/voice/arrival_%d_%d.mp3" % [i, randi_range(1, 2)]
				if ResourceLoader.exists(path):
					var stream := load(path) as AudioStream
					if stream:
						voice.stream = stream
						voice.play()
			break


func _finish() -> void:
	if is_queued_for_deletion():
		return
	sound.stop()
	voice.stop()
	atmo.set_hangover(Vector3.ZERO)
	if elapsed >= 18.4:
		# Let the coach keep driving down the straight while the player explores.
		bus.reparent(get_parent())
		var departure := bus.create_tween()
		departure.tween_method(_drive_away.bind(bus), bus.position.x - STOP.x, 285.0, 15.4)
		departure.tween_callback(bus.queue_free)
	player.cam.make_current()
	player.set_physics_process(true)
	player.set_process_unhandled_input(true)
	remove_from_group("modal")
	queue_free()
	finished.emit()


static func _drive_away(distance: float, coach: Node3D) -> void:
	coach.position.x = STOP.x + distance
	coach.animate(distance, 0)

