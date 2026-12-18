## The cycle of a normal game:
##   intro   - five days at Jacek's, then wake up inside the bus shelter (--no-intro skips the slides);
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
	_make_hud()
	var args := OS.get_cmdline_user_args()
	if not main.explicit_start and "--no-intro" not in args and first_wait < 0:
		var intro := preload("res://story/melina.gd").new()
		get_tree().paused = true
		add_child(intro)
		await intro.finished
		intro.queue_free()
		get_tree().paused = false
	atmo.mode_changed.connect(_on_mode)
	_wake_up()
	_start("day", first_wait)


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


func _show_note(text: String, hold: float) -> void:
	note.text = text
	var tw := create_tween()
	tw.tween_property(note, "modulate:a", 1.0, 1.2)
	tw.tween_interval(hold)
	tw.tween_property(note, "modulate:a", 0.0, 1.5)


func _process(delta: float) -> void:
	if busy:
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
