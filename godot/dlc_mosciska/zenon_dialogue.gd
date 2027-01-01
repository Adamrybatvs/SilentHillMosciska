extends Node

signal encounter_finished

## Positive numbers select Zenon's recordings, negative numbers select the hero's.
const LINES := [
	["Zenon K.", "Kurwa... co to za kurs?! Mościska – Pekin?! Tu nawet PKS nie dojeżdża do końca wsi! Wypiłem jedną kawę, zjechałem na pobocze, a tu mi nagle kolos wyjeżdża...", 1],
	["Bohater", "Ja tylko siedziałem z tyłu... kierowca nie zdążył wyhamować. Żyjesz w ogóle?", -1],
	["Zenon K.", "Dobra, nieważne... nie patrz w górę. Jak coś szeleszczy w świerkach, to nie jest sarna. W tym lesie... coś się ukorzeniło.", 2],
	["Bohater", "Nie obchodzi mnie, co się ukorzeniło. Gdzie jest droga do ludzi?", -2],
	["Zenon K.", "W dupie, chłopie. Przy samym lesie. I nie stój tak na środku asfaltu, bo zaraz cię coś ściągnie z tego światła.", 3],
	["Bohater", "Dobra, schodzę z tego światła... byle dalej od tego wraku.", -3],
	["Zenon K.", "Draśnięcie. Bardziej mnie martwi ten szum w radiu niż rozcięta skroń... nie patrz w górę.", 4],
	["Bohater", "Twoja skroń, twój problem. Chodźmy na pobocze, zanim coś jeszcze wyjedzie.", -4],
	["Zenon K.", "Cholera... znowu biały szum. Nie świeć tak po koronach drzew, słyszysz?", 5],
	["Bohater", "Gaszę, gaszę... słyszysz ten trzask nad nami?", -5],
	["Zenon K.", "Jak dziecięcy śmiech... tylko nie z tej ziemi. Spierdalaj do lasu, jak coś spadnie — nie oglądaj się!", 6],
	["Zenon K.", "Tu Zenon... odbiór.", 10],
	["Zenon K.", "Służbę to ja miałem do ćwiartki i kawy. Jak radio zaczyna gadać własnym szumem, to leśniczy jest tu tylko przynętą.", 9],
	["Bohater", "Halo?! Ktoś tam w ogóle słyszy?", -10],
	["Zenon K.", "Kurwa... przestań chichotać w tym radiu! Uciekaj, nie patrz w górę!", 12],
]

var player: CharacterBody3D
var actor: Node3D
var enabled := false
var talking := false
var done := false
var index := 0
var remaining := 0.0
var guide_left := 0.0
var splice_pending := false
var saved_physics := true
var saved_unhandled := true
var saved_input := true
var voice: AudioStreamPlayer3D
var hero_voice: AudioStreamPlayer
var prompt: Label
var panel: PanelContainer
var speaker: Label
var line_text: Label
var footer: Label

func setup(who: CharacterBody3D, zenon: Node3D) -> void:
	player = who
	actor = zenon

func _ready() -> void:
	voice = AudioStreamPlayer3D.new()
	voice.bus = &"SFX"
	voice.max_distance = 28.0
	voice.unit_size = 4.0
	voice.volume_db = 0.0
	add_child(voice)
	hero_voice = AudioStreamPlayer.new()
	hero_voice.bus = &"SFX"
	add_child(hero_voice)
	var layer := CanvasLayer.new()
	layer.layer = 15
	add_child(layer)
	prompt = Label.new()
	prompt.text = "[E]  Porozmawiaj z Zenonem K."
	prompt.add_theme_font_size_override("font_size", 22)
	prompt.add_theme_color_override("font_shadow_color", Color.BLACK)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt.offset_top = -115
	layer.add_child(prompt)
	prompt.hide()
	panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.03, 0.03, 0.90)
	style.border_color = Color(0.43, 0.18, 0.16, 0.9)
	style.border_width_top = 2
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", style)
	panel.anchor_left = 0.20
	panel.anchor_right = 0.80
	panel.anchor_top = 0.73
	panel.anchor_bottom = 0.97
	layer.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	speaker = Label.new()
	speaker.add_theme_font_size_override("font_size", 22)
	speaker.add_theme_color_override("font_color", Color("e08a79"))
	column.add_child(speaker)
	line_text = Label.new()
	line_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line_text.add_theme_font_size_override("font_size", 22)
	column.add_child(line_text)
	footer = Label.new()
	footer.text = "Spacja / E  ·  dalej     Esc  ·  zakończ rozmowę"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	footer.add_theme_font_size_override("font_size", 15)
	footer.modulate = Color(0.75, 0.72, 0.68)
	column.add_child(footer)
	panel.hide()

func enable() -> void:
	enabled = true
	guide_left = 8.0

func _near() -> bool:
	return is_instance_valid(player) and is_instance_valid(actor) and player.global_position.distance_to(actor.global_position) < 4.5

func _process(delta: float) -> void:
	if not enabled or done or get_tree().paused:
		return
	guide_left = maxf(0.0, guide_left - delta)
	prompt.text = "[E]  Porozmawiaj z Zenonem K." if _near() else "Podejdź do Zenona K. przy rozbitym samochodzie."
	prompt.visible = not talking and (_near() or guide_left > 0.0)
	if is_instance_valid(actor):
		voice.global_position = actor.global_position + Vector3.UP * 1.6
	if not talking:
		return
	remaining -= delta
	if splice_pending and voice.playing and voice.get_playback_position() >= 7.0:
		splice_pending = false
		_play_voice_file("zenek8.mp3", 1.7)
	if remaining <= 0.0 and not voice.playing and not hero_voice.playing:
		_next()

func _input(event: InputEvent) -> void:
	if not enabled or done or get_tree().paused:
		return
	if talking:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_ESCAPE:
				_finish()
				get_viewport().set_input_as_handled()
			elif event.keycode == KEY_SPACE or event.is_action_pressed("interact"):
				_next()
				get_viewport().set_input_as_handled()
		return
	if _near() and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_start()

func _start() -> void:
	talking = true
	index = 0
	saved_physics = player.is_physics_processing()
	saved_unhandled = player.is_processing_unhandled_input()
	saved_input = player.is_processing_input()
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	player.set_process_input(false)
	add_to_group("modal")
	prompt.hide()
	panel.show()
	_show_line()

func _play_voice_file(filename: String, from := 0.0) -> void:
	voice.stream = AudioStreamMP3.load_from_file("res://dlc_mosciska/zenon_voice/" + filename)
	if voice.stream != null:
		voice.play(from)

func _play_zenon(number: int) -> void:
	if number <= 7:
		_play_voice_file("zenek%d.mp3" % number)
	elif number == 10:
		_play_voice_file("zenek9.mp3")
	elif number == 12:
		_play_voice_file("zenek10.mp3")
	else:
		_play_voice_file("%d.zenon.mp3" % number)

func _show_line() -> void:
	voice.stop()
	hero_voice.stop()
	splice_pending = false
	var line: Array = LINES[index]
	speaker.text = line[0]
	line_text.text = line[1]
	speaker.add_theme_color_override("font_color", Color("e08a79") if line[0] == "Zenon K." else Color("b9cad3"))
	remaining = clampf(float(line_text.text.length()) / 17.0 + 1.0, 3.5, 15.0)
	var number: int = line[2]
	if number > 0:
		_play_zenon(number)
		if number == 2:
			splice_pending = true
	elif number < 0:
		var hero_number := -number
		hero_voice.stream = AudioStreamMP3.load_from_file("res://dlc_mosciska/hero_voice/%d.bohater.mp3" % hero_number)
		if hero_voice.stream != null:
			hero_voice.play()

func _next() -> void:
	voice.stop()
	hero_voice.stop()
	index += 1
	if index >= LINES.size():
		_finish()
	else:
		_show_line()

func _finish() -> void:
	if done:
		return
	voice.stop()
	hero_voice.stop()
	talking = false
	done = true
	panel.hide()
	prompt.hide()
	remove_from_group("modal")
	if is_instance_valid(player):
		player.set_physics_process(saved_physics)
		player.set_process_unhandled_input(saved_unhandled)
		player.set_process_input(saved_input)
	encounter_finished.emit()
