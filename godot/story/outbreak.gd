## The cycle of a normal game:
##   Friday  - get off the bus and run the errands of story/errands.gd in daylight, from the shop to
##             the gallery. Jacek's "just one" and the guest book start the comic.
##   wake    - Wednesday, the first fog, without a clock: story/first_fog.gd, from the phone under the bench to
##             Krzychu's curse, which brings the siren and the first night.
##             --no-intro starts at the wake-up. Explicit viewpoints and --siren keep the day start.
##   day     - after 1 to 4 minutes a distant air-raid siren wails; 3 s after it starts, day turns
##             into the Silent Hill fog over 20 s (Atmosphere.blend_to_fog);
##   fog     - after 1 to 3 more minutes the siren again; 3 s later the light dies (the screen goes
##             black with the torch stuttering) and it is night;
##   night   - survival: spiders roam and hunt, from the second night on centipedes too, and from the third
##             storks (characters/spider/spiders.gd, NIGHTS). A clock top right counts down 4:00 to dawn. Four attacks fill the madness bar (ui/sanity.gd): GAME OVER, and
##             Enter restarts the same night from 4:00;
##   dawn    - the screen fades, day comes back, the madness bar is cleared, and the cycle starts again
##             with the next night.
## In the story the days after Wednesday have no timer: story/days.gd gives each its task, Krzychu's next curse (curse())
## brings the siren, the fog lasts CURSE_FOG, and after the fourth night there is no other. Each of these dawns is saved
## (story/save.gd), and so is the wake-up on Wednesday; a game loaded from the title screen begins there (_ready(), _resume()).
## Times count only while the game runs (not paused). N and T still switch the look by hand; the
## cycle then carries on from that look with its timer started afresh.
## Off in --shots, --dark and --night runs and with --no-story. For tests:
##   --siren=S       first siren after S seconds
##   --fog-time=S    fog lasts S seconds before the second siren
##   --night-time=S  night lasts S seconds
extends Node

const SIREN := preload("res://audio/siren.wav")
const Save := preload("res://story/save.gd")
const DAY_WAIT := Vector2(60.0, 240.0)   # seconds of day before the siren
const FOG_WAIT := Vector2(60.0, 180.0)   # seconds of fog before the second siren
const NIGHT_TIME := 240.0                # seconds to survive
const CURSE_FOG := 120.0                 # seconds of fog after a curse of the later days
const AFTER_SIREN := 3.0                 # seconds from the siren's start to the change
const UPRIGHT := 11.0                    # seconds after which he stands and sees again (hangover.gd)
const BLEND := 20.0                      # seconds day takes to turn into fog
const DARKEN := 3.5                      # seconds the light takes to die at nightfall
const LYING := 2.5                       # seconds on the ground before getting up
const WAKES := Vector3(-88.95, 1.77, 22.85)  # his eyes, in front of the bench
const NIGHT_NOTES := [                   # the last one for all the later nights as well
	"Przetrwaj do świtu.\nNie stój w miejscu.",
	"Druga noc. Coś pełza po drogach.\nPatrz pod nogi.",
	"Trzecia noc. Coś siedzi na dachach.\nPatrz w górę.",
	"Dzisiaj wyszło wszystko naraz.\nDo świtu, kurwa. Byle do świtu.",   # in the story: days.json, "noc"
]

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
var saved_note: Label
enum Chapter { FREE, BUS, FRIDAY, PARTY, FOG, DAY }
var chapter := Chapter.FREE
var first_fog: Node
var days: Node                           # from Wednesday's curse on (story/days.gd)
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
	if not Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--night-level=")):
		main.get_node("Spiders").night = 1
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
	var saved := Save.take()
	var partied := false
	if not main.explicit_start and first_wait < 0:
		_make_objective()
		if not saved.is_empty():
			_give_back(saved)
			if saved["day"] != Save.WEDNESDAY:
				_resume(saved)
				return
		elif "--no-intro" not in OS.get_cmdline_user_args():
			await _friday()
			partied = true
		_begin_fog()
	else:
		_start("day", first_wait)
	_wake_up()
	if partied and Save.may_write():
		_say_saved(Save.write(_snapshot()), UPRIGHT)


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
	var errands := preload("res://story/errands.gd").new()
	add_child(errands)
	var arrival := preload("res://story/arrival.gd").new()
	arrival.name = "Arrival"
	add_child(arrival)
	await arrival.finished

	chapter = Chapter.FRIDAY
	objective.show()
	errands.start()
	await errands.finished

	chapter = Chapter.PARTY
	objective.hide()
	note.modulate.a = 0.0
	errands.queue_free()
	var intro := preload("res://story/melina.gd").new()
	get_tree().paused = true
	add_child(intro)
	await intro.finished
	intro.queue_free()
	get_tree().paused = false
	# A player who flew around on Friday still wakes up on the shelter floor.
	main.player.flying = false
	main.player.get_node("CollisionShape3D").disabled = false


func _begin_fog() -> void:
	chapter = Chapter.FOG
	main.get_node("Ewonka").out_left = INF
	for resident in ["Walker", "Halinka", "Marysia", "Mlody"]:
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
	first_fog = preload("res://story/first_fog.gd").new()
	add_child(first_fog)


## Krzychu has said it aloud (first_fog.gd): the siren and the first night.
func _first_evening() -> void:
	chapter = Chapter.FREE
	objective.hide()
	main.get_node("Hud/Controls").show()
	days = preload("res://story/days.gd").new()
	add_child(days)
	if atmo.mode == "night":              # switched on in the Esc menu
		_start("night")
		return
	_start("fog")
	siren.play()
	change_left = AFTER_SIREN


## Another curse (days.gd): the siren, then day turns into fog and fog into night as in the free cycle.
func curse() -> void:
	chapter = Chapter.FREE
	if atmo.mode == "night":              # switched on in the Esc menu
		_start("night")
		return
	left = 0.0
	siren.play()
	change_left = AFTER_SIREN


## An ordinary day in the village, for whoever goes for a walk.
func daylight() -> bool:
	return chapter in [Chapter.FREE, Chapter.DAY] and phase == "day" and not busy


## Does the story want this villager where he is?
func needs(who: StringName) -> bool:
	return days != null and days.needs(who)


func _physics_process(_delta: float) -> void:
	if not is_node_ready() or not atmo or returning or busy or main.player.stunned > 0:
		return
	# The DLC extends beyond the original perimeter, so its legacy fog-loop trigger must stay off.
	if main.dlc_mode:
		return
	var pos: Vector3 = main.player.global_position
	var p := Vector2(pos.x, pos.z)
	var edge := preload("res://atmosphere/perimeter.gd").nearest_edge(p)
	var distance := p.distance_to(edge)
	var bus_waits: bool = days != null and days.bus != null
	if bus_waits or chapter in [Chapter.BUS, Chapter.FRIDAY, Chapter.PARTY]:
		if distance > 14.0:
			warned_at_edge = false
		elif distance < 8.0 and not warned_at_edge:
			warned_at_edge = true
			if bus_waits:
				_show_note(days.day["na piechote"], 2.5, "nd_piechota")
			else:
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
		var east := edge.x > -88.95
		var side := 1.0 if east else -1.0
		main.player.place(Vector3(-88.95 - side * 12.0, 1.75, 12.0), Vector3(side, 0, 0.6))
		main.player.feet.reset()
		crossings += 1)
	tw.tween_interval(0.25)
	tw.tween_property(veil, "color:a", 0.0, 1.1)
	tw.tween_callback(func():
		veil.queue_free()
		returning = false
		var awaited: bool = chapter == Chapter.FOG and first_fog.back_again()
		if crossings == 1 and not busy and not awaited:
			_show_note("Zaraz… Znowu ten przystanek?", 2.5, "note_loop"))


## The debug night switch in the Esc menu (ui/controls_menu.gd) works in every chapter except on the
## bus, and not while the story itself is changing the light.
func can_switch_night() -> bool:
	return chapter != Chapter.BUS and not busy and not returning


func _unhandled_input(event: InputEvent) -> void:
	# Don't let the weather shortcuts skip the investigation.
	if chapter != Chapter.FREE and event is InputEventKey and event.keycode in [KEY_N, KEY_T]:
		get_viewport().set_input_as_handled()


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
	saved_note = Label.new()
	saved_note.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	saved_note.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	saved_note.grow_vertical = Control.GROW_DIRECTION_BEGIN
	saved_note.offset_right = -24.0
	saved_note.offset_bottom = -18.0
	saved_note.add_theme_font_size_override("font_size", 18)
	saved_note.add_theme_color_override("font_color", Color(0.8, 0.76, 0.72))
	saved_note.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	saved_note.modulate.a = 0.0
	layer.add_child(saved_note)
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
		player.place(WAKES, Vector3(0.55, -0.07, -1))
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
			if chapter == Chapter.DAY:
				left = INF                   # until Krzychu loses his temper
			elif days:
				left = AFTER_SIREN           # night switched off by hand, but he has said it: here it comes again
			else:
				left = wait if wait >= 0.0 else randf_range(DAY_WAIT.x, DAY_WAIT.y)
		"fog":
			left = wait if wait >= 0.0 else _fog_wait()
		"night":
			left = night_time
			if days and chapter == Chapter.FREE:
				days.night()
				left = days.night_length(night_time)
	clock.visible = p == "night" and chapter == Chapter.FREE and not main.dlc_mode
	_tick_clock()
	print("Story: %s, %.0f s" % [p, left])


func _fog_wait() -> float:
	if fog_time >= 0.0:
		return fog_time
	return CURSE_FOG if days else randf_range(FOG_WAIT.x, FOG_WAIT.y)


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
		if days and chapter == Chapter.FREE:
			days.restart_night()
			left = days.night_length(night_time)
		_tick_clock()


func _tick_clock() -> void:
	if not is_finite(left):
		return
	var s := maxi(0, ceili(left))
	clock.text = "%s  %d:%02d" % ["DO 23:59" if days and days.last_night() else "DO ŚWITU", s / 60, s % 60]


func _show_note(text: String, hold: float, voice_stem := "") -> void:
	note.text = text
	if voice_stem != "" and note_voice:
		var path := "res://characters/player/voice/%s_%d.mp3" % [voice_stem, randi_range(1, 2)]
		if not ResourceLoader.exists(path):
			path = "res://characters/player/voice/%s_1.mp3" % voice_stem
		if not ResourceLoader.exists(path):
			path = "res://characters/player/voice/%s.mp3" % voice_stem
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
		if days == null or days.time_runs():
			left -= delta
		_tick_clock()
		if left <= 0.0:
			if days and days.last_night():
				days.midnight()
			else:
				_dawn()
		return
	if change_left > 0.0:
		change_left -= delta
		if change_left <= 0.0:
			if phase == "day":
				_start("fog", BLEND + _fog_wait())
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
		if days and days.last_night():
			_show_note(days.day["noc"], 3.5)
		else:
			_show_note(NIGHT_NOTES[clampi(main.get_node("Spiders").night, 1, NIGHT_NOTES.size()) - 1], 3.5))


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
		main.get_node("Spiders").night += 1
		var sanity := main.get_node_or_null("Sanity")
		if sanity and sanity.has_method("clear"):
			sanity.clear()
		if days:
			_morning()
			if Save.may_write():
				_say_saved(Save.write(_snapshot()))
		else:
			_start("day"))
	_brighten(tw)


## The next day of the story, while the screen is black.
func _morning() -> void:
	chapter = Chapter.DAY
	_start("day")
	days.dawn()


## Goes on with `tw`, out of the black.
func _brighten(tw: Tween) -> void:
	tw.tween_interval(1.0)
	tw.tween_property(fade, "color:a", 0.0, 3.0)
	tw.tween_callback(func():
		busy = false
		_show_note(days.day["swit"] if days else "Świt. Noc minęła.", 3.0))


# ---------------------------------------------------------------- the saved game (story/save.gd)
func _snapshot() -> Dictionary:
	var player = main.player
	var at: Vector3 = player.global_position
	if player.flying:                         # perhaps inside a wall; he comes to by the bench
		at = WAKES - Vector3.UP * player.EYE
	return {
		"day": days.number if days else Save.WEDNESDAY,
		"at": [at.x, at.y, at.z],
		"turn": player.rotation.y,
		"inventory": player.inventory,
		"knows": days != null and days.knows,
		"score": main.get_node("Spiders").score,
		"crossings": crossings,
		"said": main.get_node("Thoughts").said.keys(),
	}


func _say_saved(done: bool, after := 1.0) -> void:
	saved_note.text = "Gra zapisana" if done else "Nie udało się zapisać gry"
	var tw := create_tween()
	tw.tween_interval(after)
	tw.tween_property(saved_note, "modulate:a", 1.0, 0.8)
	tw.tween_interval(3.0 if done else 8.0)
	tw.tween_property(saved_note, "modulate:a", 0.0, 1.2)


## What he had and knew when `game` was saved.
func _give_back(game: Dictionary) -> void:
	crossings = int(game["crossings"])
	main.get_node("Spiders").score = int(game["score"])
	for what: String in game["said"]:
		main.get_node("Thoughts").said[what] = true
	var player = main.player
	player.inventory.assign(game["inventory"])
	player.bag.owned = true
	player.bag.seen.assign(player.inventory)  # nothing new: no list of it on the screen
	var alive: String = preload("res://story/first_fog.gd").ALIVE
	if player.inventory.has(alive):
		var phone := preload("res://story/phone.gd").new()
		phone.dead = true                     # the recording has been heard
		add_child(phone)
		phone.hide()
		player.bag.actions[alive] = phone.listen


## The dawn saved in `game`, in a village that has only just been built. What the days before have left behind is put in
## its place in days.gd.
func _resume(game: Dictionary) -> void:
	busy = true
	fade.color.a = 1.0
	for i in 2:                               # the ground must exist
		await get_tree().physics_frame
	main.get_node("Ewonka").out_left = INF
	var turn: float = game["turn"]
	main.player.place(Vector3(game["at"][0], game["at"][1] + main.player.EYE, game["at"][2]), Vector3(-sin(turn), 0, -cos(turn)))
	days = preload("res://story/days.gd").new()
	add_child(days)
	days.knows = game["knows"]
	days.number = int(game["day"]) - 1
	_morning()
	_brighten(create_tween())
