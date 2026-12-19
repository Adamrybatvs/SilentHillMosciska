extends Interactable

signal heard
const RECORDING := preload("res://story/telefon.wav")
const CUES := [
	[0.0, "♪ Cicho szumi stara wierzba…"],
	[0.55, "Ej! Odstaw tę flaszkę! Co ty odpierdalasz?!"],
	[3.64, "[Krzyk. Trzask tłuczonego szkła.]"],
	[5.44, "Zamknij się! Obudzisz całą wieś!"],
	[8.54, "[W oddali zaczyna wyć syrena.]"],
	[9.79, "Jacek, chodź do płotu. Popatrz na drogę."],
	[13.23, "[Klakson]"],
	[15.81, "To ten sam autobus."],
	[18.16, "Trzeci raz jedzie. I za każdym razem z tej samej strony."],
	[22.9, "[Ten sam klakson. Nagranie się urywa.]"]
]

var screen := StandardMaterial3D.new()
var buzz := AudioStreamPlayer3D.new()
var audio := AudioStreamPlayer.new()
var panel := CanvasLayer.new()
var caption := Label.new()
var timer := 0.0
var completed := false


func _ready() -> void:
	super()
	name = "Telefon"
	kind = "pickup"
	item_name = "Mój telefon"
	prompt = "To mój telefon! Podnieś i odsłuchaj nagranie"
	reach = 2.8
	used.connect(_listen)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("17181b")
	_box(self, Vector3.ZERO, Vector3(0.096, 0.018, 0.19), dark)
	screen.emission_enabled = true
	screen.emission = Color("8bddff")
	_box(self, Vector3.UP * 0.01, Vector3(0.086, 0.003, 0.16), screen)
	_box(self, Vector3(0, 0.012, -0.02), Vector3(0.062, 0.002, 0.009), dark)
	var crate := Node3D.new()
	crate.name = "Skrzynka"
	get_parent().add_child.call_deferred(crate)
	crate.position = position - Vector3.UP * 0.01
	var plastic := StandardMaterial3D.new()
	plastic.albedo_color = Color("872c1e")
	_box(crate, Vector3(0, -0.02, 0), Vector3(0.54, 0.04, 0.39), plastic)
	for x in [-0.25, 0.25]:
		for z in [-0.175, 0.175]:
			_box(crate, Vector3(x, -0.17, z), Vector3(0.04, 0.34, 0.04), plastic)
	for y in [-0.12, -0.21, -0.30]:
		for side in [-1, 1]:
			_box(crate, Vector3(0, y, side * 0.18), Vector3(0.54, 0.055, 0.026), plastic)
			_box(crate, Vector3(side * 0.255, y, 0), Vector3(0.026, 0.055, 0.39), plastic)
	buzz.stream = preload("res://audio/lamp_buzz.wav")
	buzz.bus = &"SFX"
	buzz.max_distance = 9.0
	buzz.unit_size = 3.0
	add_child(buzz)
	audio.bus = &"SFX"
	audio.stream = RECORDING
	audio.finished.connect(_end_tape)
	add_child(audio)
	panel.layer = 12
	panel.hide()
	add_child(panel)
	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.023, 0.029, 0.84)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(shade)
	caption.set_anchors_preset(Control.PRESET_FULL_RECT)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.add_theme_color_override("font_color", Color("e2f1f5"))
	panel.add_child(caption)


func _box(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> void:
	var part := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	part.mesh = shape
	part.material_override = mat
	part.position = at
	parent.add_child(part)


func _listen(player: Node) -> void:
	buzz.stop()
	add_to_group("modal")
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	panel.show()
	audio.play()


func _end_tape() -> void:
	if not completed:
		completed = true
		heard.emit()


func _input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event is InputEventKey and event.keycode == KEY_F11:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			audio.play()
		elif event.keycode in [KEY_ESCAPE, KEY_E, KEY_ENTER]:
			audio.stop()
			panel.hide()
			remove_from_group("modal")
			get_tree().paused = false
			process_mode = Node.PROCESS_MODE_INHERIT


func _process(delta: float) -> void:
	if enabled:
		timer = fmod(timer + delta, 3.6)
		var pulse := timer < 0.38 or (timer > 0.58 and timer < 0.95)
		screen.emission_energy_multiplier = 9.0 if pulse else 1.5
		if pulse and not buzz.playing:
			buzz.play()
		elif not pulse and buzz.playing:
			buzz.stop()
	if not panel.visible:
		return
	var t := audio.get_playback_position() if audio.playing else RECORDING.get_length()
	var line := "Koniec nagrania."
	if audio.playing:
		for cue in CUES:
			if t >= cue[0]:
				line = cue[1]
	caption.add_theme_font_size_override("font_size", clampi(int(get_viewport().get_visible_rect().size.x / 47), 15, 28))
	caption.text = "DYKTAFON     /     WTOREK   23:59\n\n00:%02d   ───   00:%02d\n\n%s\n\n[R] Od początku     [E] Schowaj telefon" % [int(t), int(RECORDING.get_length()), line]
