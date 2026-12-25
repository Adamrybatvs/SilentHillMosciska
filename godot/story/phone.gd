## His own phone, buzzing and flashing under the bench of the bus shelter once ring() has been called (first_fog.gd), and the
## recording on it: Tuesday, 23:59, Krzychu's curse. Picked up it plays at once, and then the battery dies; charged, it can be
## played again from the bag (listen()). Of telefon.wav only the beginning belongs here, up to the broken bottle; then comes the
## curse itself, klatwa.wav (sound_design/tasma.py, which prints the times for CUES).
extends Interactable

signal heard                                          # the first time: played or skipped to the end, and put away
const RECORDING := preload("res://story/telefon.wav")
const CURSE := preload("res://story/klatwa.wav")
const CUT := 5.3                                      # seconds of the first file that are played; the second follows
const CUES := [
	[0.0, "♪ Cicho szumi stara wierzba…"],
	[0.55, "Ej! Odstaw tę flaszkę! Co ty odpierdalasz?!"],
	[3.64, "[Krzyk. Trzask tłuczonego szkła.]"],
	[CUT + 0.3, "Ostatnia była! OSTATNIA, kurwa!"],
	[CUT + 3.6, "Żebyście, kurwa, świata nie widzieli!"],
	[CUT + 6.1, "Żeby wam pająk w nocy w mordę zajrzał!"],
	[CUT + 8.7, "I nikt stąd nie wyjedzie, nawet do Chin!"],
	[CUT + 11.9, "Dopóki ten, co rozlał…"],
]
const LENGTH := CUT + 13.9

var screen := StandardMaterial3D.new()
var light := OmniLight3D.new()
var buzz := AudioStreamPlayer3D.new()
var audio := AudioStreamPlayer.new()
var tape := AudioStreamPlayer.new()                   # the curse; first_fog.gd plays its end to Krzychu on it, too
var panel := CanvasLayer.new()
var caption := Label.new()
var timer := 0.0
var t := 0.0                                          # of the recording
var dead := false                                     # the first playing used up the battery


func _ready() -> void:
	super()
	name = "Telefon"
	kind = "pickup"
	prompt = "Podnieś telefon"
	reach = 2.8
	enabled = false
	used.connect(func(_player: Node) -> void:
		buzz.stop()
		light.hide()
		listen())
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("17181b")
	_box(self, Vector3.ZERO, Vector3(0.096, 0.018, 0.19), dark)
	screen.emission_enabled = true
	screen.emission = Color("8bddff")
	screen.emission_energy_multiplier = 0.0
	_box(self, Vector3.UP * 0.01, Vector3(0.086, 0.003, 0.16), screen)
	_box(self, Vector3(0, 0.012, -0.02), Vector3(0.062, 0.002, 0.009), dark)
	light.position = Vector3(0, 0.12, 0)
	light.light_color = Color("8bddff")
	light.light_energy = 0.0
	light.omni_range = 1.6
	light.shadow_enabled = false
	add_child(light)
	buzz.stream = preload("res://audio/lamp_buzz.wav")
	buzz.bus = &"SFX"
	buzz.max_distance = 9.0
	buzz.unit_size = 3.0
	add_child(buzz)
	audio.bus = &"SFX"
	audio.stream = RECORDING
	add_child(audio)
	tape.bus = &"SFX"
	add_child(tape)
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


func ring() -> void:
	enabled = true


func listen() -> void:
	add_to_group("modal")
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	panel.show()
	_rewind()


func _rewind() -> void:
	t = 0.0
	tape.stop()
	audio.volume_db = 0.0
	audio.play()


func _put_away() -> void:
	panel.hide()
	remove_from_group("modal")
	get_tree().paused = false
	process_mode = Node.PROCESS_MODE_INHERIT
	if not dead:
		dead = true
		heard.emit()


func _input(event: InputEvent) -> void:
	if not panel.visible:
		return
	if event is InputEventKey and event.keycode == KEY_F11:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R and dead:
			_rewind()
		elif event.keycode in [KEY_ESCAPE, KEY_E, KEY_ENTER]:
			audio.stop()
			tape.stop()
			if dead or t >= LENGTH:
				_put_away()
			else:
				t = LENGTH                            # skipped, but he sees how it ends


func _process(delta: float) -> void:
	if enabled:
		timer = fmod(timer + delta, 3.6)
		var pulse := timer < 0.38 or (timer > 0.58 and timer < 0.95)
		screen.emission_energy_multiplier = 9.0 if pulse else 1.5
		light.light_energy = 1.6 if pulse else 0.15
		if pulse and not buzz.playing:
			buzz.play()
		elif not pulse and buzz.playing:
			buzz.stop()
	if not panel.visible:
		return
	t = minf(t + delta, LENGTH)
	if audio.playing and t > CUT - 0.3:
		audio.volume_db = lerpf(0.0, -50.0, (t - CUT + 0.3) / 0.3)
		if t >= CUT:
			audio.stop()
			tape.stream = CURSE
			tape.play()
	var line := "[Nagranie się urywa.]" if dead else "[Nagranie się urywa. Bateria: 0%.]"
	var keys := "[R] Od początku     [E] Schowaj telefon" if dead else "[E] Schowaj telefon"
	if t < LENGTH:
		for cue in CUES:
			if t >= cue[0]:
				line = cue[1]
		if not dead:
			keys = "[E] Przewiń"
	caption.add_theme_font_size_override("font_size", clampi(int(get_viewport().get_visible_rect().size.x / 47), 15, 28))
	caption.text = "DYKTAFON     /     WTOREK   23:59\n\n00:%02d   ───   00:%02d\n\n%s\n\n%s" % [int(t), int(LENGTH), line, keys]
