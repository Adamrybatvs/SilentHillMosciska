## The cycle of a normal game:
##   Friday  - get off the bus, explore in daylight, accept Jacek's invitation to start the comic.
##   wake    - find Iwona in fog, listen to the phone and try to leave before night.
##             --no-intro starts at the wake-up. Explicit viewpoints and --siren keep the day start.
##   day     - after 1 to 4 minutes a distant air-raid siren wails; 3 s after it starts, day turns
##             into the Silent Hill fog over 20 s (Atmosphere.blend_to_fog);
##   fog     - after 1 to 3 more minutes the siren again; 3 s later the light dies (the screen goes
##             black with the torch stuttering) and it is night;
##   night   - survival: spiders roam and hunt (characters/spider/spiders.gd). A clock top right counts
##             down 4:00 to dawn. Four attacks fill the madness bar (ui/sanity.gd): GAME OVER, and
##             Enter restarts the night from 4:00;
##   dawn    - the screen fades, day comes back, the madness bar is cleared, and the cycle starts again.
## Times count only while the game runs (not paused). N and T still switch the look by hand; the
## cycle then carries on from that look with its timer started afresh.
## Off in --shots, --dark and --night runs and with --no-story. For tests:
##   --siren=S       first siren after S seconds
##   --fog-time=S    fog lasts S seconds before the second siren
##   --night-time=S  night lasts S seconds
extends Node

const SIREN := preload("res://audio/siren.wav")
const DAY_WAIT := Vector2(60.0, 240.0)   # seconds of day before the siren
const FOG_WAIT := Vector2(60.0, 180.0)   # seconds of fog before the second siren
const NIGHT_TIME := 240.0                # seconds to survive
const AFTER_SIREN := 3.0                 # seconds from the siren's start to the change
const BLEND := 20.0                      # seconds day takes to turn into fog
const DARKEN := 3.5                      # seconds the light takes to die at nightfall
const LYING := 2.5                       # seconds on the ground before getting up

var main: Node
var atmo: Node
var siren: AudioStreamPlayer
var note_voice: AudioStreamPlayer
var phase := "day"                       # day, fog, night
var left := 0.0                          # day, fog: seconds to the siren; night: to dawn
var change_left := -1.0                  # seconds from the siren to the change
var busy := false                        # nightfall or dawn under way
var driving := false                     # the cycle itself is switching the look
var first_wait := -1.0
var fog_time := -1.0
var night_time := NIGHT_TIME
var fade: ColorRect
var clock: Label
var note: Label
enum Chapter { FREE, BUS, FRIDAY, PARTY, IWONA, PHONE, LISTEN, LEAVE }
var chapter := Chapter.FREE
var phone: Interactable
var returning := false
var crossings := 0
var objective: Label
var sheltered: Array[Node3D] = []
var warned_at_edge := false


static func wanted() -> bool:
	var args := Array(OS.get_cmdline_user_args())
	return not args.any(func(a): return a.begins_with("--shots") or a in ["--dark", "--night", "--no-story"])


func _ready() -> void:
	main = get_parent()
	await main.ready
	atmo = main.get_node("Atmosphere")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--siren="):
			first_wait = float(a.trim_prefix("--siren="))
		elif a.begins_with("--fog-time="):
			fog_time = float(a.trim_prefix("--fog-time="))
		elif a.begins_with("--night-time="):
			night_time = float(a.trim_prefix("--night-time="))
	siren = AudioStreamPlayer.new()
	siren.name = "Siren"
	siren.stream = SIREN
	siren.bus = &"SFX"
	siren.volume_db = -7.0                # loudest second about -20 dBFS: far away, but it carries
	add_child(siren)
	note_voice = AudioStreamPlayer.new()
	note_voice.name = "NoteVoice"
	note_voice.bus = &"SFX"
	note_voice.volume_db = -1.0
	add_child(note_voice)
	_make_hud()
	atmo.mode_changed.connect(_on_mode)
	if not main.explicit_start and first_wait < 0:
		_make_objective()
		if "--no-intro" not in OS.get_cmdline_user_args():
			await _friday()
		_begin_search()
	else:
		_start("day", first_wait)
	_wake_up()


func _make_objective() -> void:
	objective = Label.new()
	objective.position = Vector2(12, 8)
	objective.add_theme_color_override("font_shadow_color", Color.BLACK)
	objective.add_theme_constant_override("outline_size", 4)
	objective.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	objective.hide()
	main.get_node("Hud/Controls").hide()
	main.get_node("Hud").add_child(objective)


func _friday() -> void:
	chapter = Chapter.BUS
	var iwona = main.get_node("Ewonka")
	iwona.out_left = INF
	var jacek = main.walker
	jacek.stand_left = INF
	var arrival := preload("res://story/arrival.gd").new()
	arrival.name = "Arrival"
	add_child(arrival)
	await arrival.finished

	chapter = Chapter.FRIDAY
	var greetings: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://story/friday.json"))
	for speaker in greetings:
		main.get_node(speaker).set_meta(&"dialogue_override", greetings[speaker])
	objective.text = "PROLOG   /   Nie te Mościska\nRozejrzyj się i zapytaj o autobus do miasta.   [E] Rozmowa"
	objective.show()
	# Give the player time to explore and learn the way from a neighbour first.
	get_tree().create_timer(55.0, false).timeout.connect(func():
		if chapter == Chapter.FRIDAY:
			objective.text += "\nPoszukaj Jacka przy brązowym płocie obok domu z czerwonej cegły.")
	await jacek.invitation_accepted

	chapter = Chapter.PARTY
	objective.hide()
	note.modulate.a = 0.0
	for speaker in greetings:
		main.get_node(speaker).remove_meta(&"dialogue_override")
	jacek.stand_left = randf_range(16.0, 30.0)
	var intro := preload("res://story/melina.gd").new()
	get_tree().paused = true
	add_child(intro)
	await intro.finished
	intro.queue_free()
	get_tree().paused = false
	# A player who flew around on Friday still wakes up on the shelter floor.
	main.player.flying = false
	main.player.get_node("CollisionShape3D").disabled = false


func _begin_search() -> void:
	chapter = Chapter.IWONA
	var iwona = main.get_node("Ewonka")
	iwona.out_left = INF
	iwona.opening_dialogue = true
	iwona.memories_recovered.connect(_finish_search, CONNECT_ONE_SHOT)
	for resident in ["Walker", "Krzychu", "Stasiu", "Halinka", "Marysia", "Mlody"]:
		var npc: Node3D = main.get_node(resident)
		# Canvas layers and interaction priority are independent of Node3D visibility.
		if npc.get("can_talk") == true:
			npc.set("can_talk", false)
		for ui in npc.find_children("*", "CanvasLayer", true, false):
			ui.hide()
		for source in npc.find_children("*", "AudioStreamPlayer3D", true, false):
			source.stop()
		npc.hide()
		npc.process_mode = Node.PROCESS_MODE_DISABLED
		sheltered.append(npc)
	atmo.set_mode("fog")
	siren.play()
	objective.text = "II   /   Pięć dni\nOdszukaj Iwonę (Ewonkę) i zapytaj o ostatnie pięć dni.\nPrzejdź przez jezdnię i skręć w prawo. Dom z czerwonej cegły.  [E] Rozmowa"
	get_tree().create_timer(31.5, false).timeout.connect(func():
		if chapter == Chapter.IWONA:
			objective.show())


func _finish_search() -> void:
	chapter = Chapter.PHONE
	objective.text = "III   /   Gdzie jest Jacek?\nWróć do Jacka, za brukowaną uliczkę.\nSprawdź skrzynkę przy brązowym płocie."
	objective.show()
	phone = preload("res://story/phone.gd").new()
	phone.position = Vector3(-12.75, 0.35, 5.85)
	add_child(phone)
	phone.used.connect(_picked_up)
	phone.heard.connect(_heard_tape)


func _picked_up(_player: Node) -> void:
	chapter = Chapter.LISTEN
	objective.text = "III   /   Gdzie jest Jacek?\n[R] Odsłuchaj całe nagranie ze swojego telefonu."


func _heard_tape() -> void:
	chapter = Chapter.LEAVE
	objective.text = "III   /   Gdzie jest Jacek?\nOpuść Mościska. Idź główną drogą w głąb mgły.\n[R] Odsłuchaj ponownie"


func _physics_process(_delta: float) -> void:
	if not is_node_ready() or not atmo or returning or busy or main.player.stunned > 0:
		return
	var pos: Vector3 = main.player.global_position
	var p := Vector2(pos.x, pos.z)
	var edge := preload("res://atmosphere/perimeter.gd").nearest_edge(p)
	var distance := p.distance_to(edge)
	if chapter in [Chapter.BUS, Chapter.FRIDAY, Chapter.PARTY]:
		if distance > 14.0:
			warned_at_edge = false
		elif distance < 8.0 and not warned_at_edge:
			warned_at_edge = true
			_show_note("Do Warszawy na piechotę?\nLepiej spytam kogoś o autobus.", 2.5, "note_walk")
		return
	if distance > 9.0:
		return
	# The mist thickens on approach, so the change of scenery happens out of sight.
	returning = true
	var veil := ColorRect.new()
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.color = main.env.fog_light_color
	veil.color.a = 0.0
	fade.add_sibling(veil)
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(veil, "color:a", 1.0, 0.65)
	tw.tween_callback(func():
		var east := edge.x > -83.45
		var side := 1.0 if east else -1.0
		main.player.place(Vector3(-83.45 - side * 12.0, 1.75, 12.0), Vector3(side, 0, 0.6))
		main.player.feet.reset()
		crossings += 1)
	tw.tween_interval(0.25)
	tw.tween_property(veil, "color:a", 0.0, 1.1)
	tw.tween_callback(func():
		veil.queue_free()
		returning = false
		if chapter == Chapter.LEAVE:
			_finish_escape()
		elif crossings == 1 and not busy:
			_show_note("Zaraz… Znowu ten przystanek?", 2.5, "note_loop"))


func _finish_escape() -> void:
	chapter = Chapter.FREE
	objective.queue_free()
	main.get_node("Hud/Controls").show()
	_show_note("Ten sam przystanek. Tak jak na nagraniu.\nZ Mościsk nie da się wyjechać.", 4.0, "note_escape")
	_start("fog")


func _unhandled_input(event: InputEvent) -> void:
	# Don't let the weather shortcuts skip the investigation.
	if chapter != Chapter.FREE and event is InputEventKey:
		if event.keycode in [KEY_N, KEY_T]:
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_R and event.pressed and not event.echo and chapter in [Chapter.LISTEN, Chapter.LEAVE]:
			if not returning and get_tree().get_nodes_in_group("modal").is_empty():
				get_viewport().set_input_as_handled()
				phone._listen(main.player)


func _make_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "StoryFade"
	layer.layer = 8                       # above the film look and the madness bar, below menus
	add_child(layer)
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(fade)
	note = Label.new()
	note.set_anchors_preset(Control.PRESET_CENTER)
	note.grow_horizontal = Control.GROW_DIRECTION_BOTH
	note.grow_vertical = Control.GROW_DIRECTION_BOTH
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 30)
	note.add_theme_color_override("font_color", Color(0.8, 0.76, 0.72))
	note.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	note.modulate.a = 0.0
	layer.add_child(note)
	var hud := CanvasLayer.new()
	hud.name = "NightClock"
	hud.layer = 6                         # under GAME OVER (7)
	add_child(hud)
	clock = Label.new()
	clock.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	clock.offset_left = -260.0
	clock.offset_right = -22.0
	clock.offset_top = 64.0                 # under the key list
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	clock.add_theme_font_size_override("font_size", 22)
	clock.add_theme_color_override("font_color", Color(0.78, 0.74, 0.7, 0.9))
	clock.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	clock.visible = false
	hud.add_child(clock)


## In front of the bench, looking out through the open side of the shelter.
func _wake_up() -> void:
	var player = main.player
	if not main.explicit_start:
		player.place(Vector3(-83.45, 1.77, 21.45), Vector3(0.55, -0.07, -1))
		if first_wait < 0:
			player.wake_up(6.4, 4.0)
			var hangover := preload("res://story/hangover.gd").new()
			hangover.name = "Hangover"
			add_child(hangover)
			return
	player.wake_up(LYING)
	fade.color.a = 1.0
	var tw := create_tween()
	tw.tween_interval(0.6)
	tw.tween_property(fade, "color:a", 0.55, 0.9)
	tw.tween_property(fade, "color:a", 1.0, 0.25)
	tw.tween_interval(0.35)
	tw.tween_property(fade, "color:a", 0.25, 0.8)
	tw.tween_property(fade, "color:a", 0.9, 0.2)
	tw.tween_property(fade, "color:a", 0.0, 1.4)


## Begins phase `p` with its full time (or `wait` seconds, if given).
func _start(p: String, wait := -1.0) -> void:
	phase = p
	change_left = -1.0
	match p:
		"day":
			for npc in sheltered:
				npc.process_mode = Node.PROCESS_MODE_INHERIT
				npc.show()
				for ui in npc.find_children("*", "CanvasLayer", true, false):
					ui.show()
			sheltered.clear()
			left = wait if wait >= 0.0 else randf_range(DAY_WAIT.x, DAY_WAIT.y)
		"fog":
			left = wait if wait >= 0.0 else (fog_time if fog_time >= 0.0 else randf_range(FOG_WAIT.x, FOG_WAIT.y))
		"night":
			left = night_time
	clock.visible = p == "night"
	_tick_clock()
	print("Story: %s, %.0f s" % [p, left])


## A look switched by hand (N, T): carry on from there.
func _on_mode(m: String) -> void:
	if driving or busy:
		return
	if m != phase:
		_start(m)


## Called by ui/sanity.gd after GAME OVER: the night starts again.
func restart_night() -> void:
	if phase == "night":
		left = night_time
		_tick_clock()


func _tick_clock() -> void:
	var s := maxi(0, ceili(left))
	clock.text = "DO ŚWITU  %d:%02d" % [s / 60, s % 60]


func _show_note(text: String, hold: float, voice_stem := "") -> void:
	note.text = text
	if voice_stem != "" and note_voice:
		var path := "res://characters/player/voice/%s_%d.mp3" % [voice_stem, randi_range(1, 2)]
		if not ResourceLoader.exists(path):
			path = "res://characters/player/voice/%s_1.mp3" % voice_stem
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			if stream:
				note_voice.stop()
				note_voice.stream = stream
				note_voice.play()
				hold = maxf(hold, stream.get_length() - 0.3)
	var tw := create_tween()
	tw.tween_property(note, "modulate:a", 1.0, 1.2)
	tw.tween_interval(hold)
	tw.tween_property(note, "modulate:a", 0.0, 1.5)


func _process(delta: float) -> void:
	if busy or chapter != Chapter.FREE or returning:
		return
	if phase == "night":
		left -= delta
		_tick_clock()
		if left <= 0.0:
			_dawn()
		return
	if change_left > 0.0:
		change_left -= delta
		if change_left <= 0.0:
			if phase == "day":
				_start("fog", BLEND + (fog_time if fog_time >= 0.0 else randf_range(FOG_WAIT.x, FOG_WAIT.y)))
				atmo.blend_to_fog(BLEND)       # ends with mode_changed("fog"), already our phase
			else:
				_nightfall()
		return
	left -= delta
	if left <= 0.0:
		siren.play()
		change_left = AFTER_SIREN
		print("Story: siren")


## The light dies: the screen sinks into black while the torch stutters, then it is night.
func _nightfall() -> void:
	busy = true
	atmo.flicker(DARKEN)
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, DARKEN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		driving = true
		atmo.set_mode("night")
		driving = false
		_start("night"))
	tw.tween_interval(0.8)
	tw.tween_property(fade, "color:a", 0.0, 2.5)
	tw.tween_callback(func():
		busy = false
		_show_note("Przetrwaj do świtu.\nNie stój w miejscu.", 3.5))


## The night is over: the spiders go with the dark and day comes back.
func _dawn() -> void:
	busy = true
	clock.visible = false
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 2.5)
	tw.tween_callback(func():
		driving = true
		atmo.set_mode("day")
		driving = false
		var sanity := main.get_node_or_null("Sanity")
		if sanity and sanity.has_method("clear"):
			sanity.clear()
		_start("day"))
	tw.tween_interval(1.0)
	tw.tween_property(fade, "color:a", 0.0, 3.0)
	tw.tween_callback(func():
		busy = false
		_show_note("Świt. Noc minęła.", 3.0))
