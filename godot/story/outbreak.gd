## Opening of a normal game: the player wakes up lying on the ground by the shop on an ordinary
## day. After 1 to 4 minutes of play (time while the game is not paused) a distant air-raid siren
## wails over the village; 3 s after it starts, day turns into the Silent Hill fog over 20 s
## (Atmosphere.blend_to_fog).
## Off in --shots, --dark and --night runs and with --no-story. --siren=<seconds> sets the wait
## (for testing), e.g.  -- --siren=5
extends Node

const SIREN := preload("res://audio/siren.wav")
const WAIT := Vector2(60.0, 240.0)       # seconds until the siren
const FOG_AFTER := 3.0                   # seconds from the siren's start to the change
const BLEND := 20.0                      # seconds the change takes
const LYING := 2.5                       # seconds on the ground before getting up

var main: Node
var atmo: Node
var siren: AudioStreamPlayer
var left := 0.0
var fog_left := -1.0
var fade: ColorRect


static func wanted() -> bool:
	var args := Array(OS.get_cmdline_user_args())
	return not args.any(func(a): return a.begins_with("--shots") or a in ["--dark", "--night", "--no-story"])


func _ready() -> void:
	main = get_parent()
	await main.ready
	atmo = main.get_node("Atmosphere")
	left = randf_range(WAIT.x, WAIT.y)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--siren="):
			left = float(a.trim_prefix("--siren="))
	siren = AudioStreamPlayer.new()
	siren.name = "Siren"
	siren.stream = SIREN
	siren.bus = &"SFX"
	siren.volume_db = -7.0                # loudest second about -20 dBFS: far away, but it carries
	add_child(siren)
	_wake_up()


## Shop, on the ground, eyes opening: black, two slow blinks, then the street.
func _wake_up() -> void:
	var starts := ["--bend", "--shop", "--stop", "--drive", "--gate", "--playground", "--barn", "--stone",
		"--nr12", "--east", "--west"]
	var player = main.player
	if not Array(OS.get_cmdline_user_args()).any(func(a): return a in starts):
		player.jump_to_view("CamSklep01")
	player.wake_up(LYING)
	var layer := CanvasLayer.new()
	layer.layer = 8                       # above the film look, below menus and dialogue
	add_child(layer)
	fade = ColorRect.new()
	fade.color = Color.BLACK
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(fade)
	var tw := create_tween()
	tw.tween_interval(0.6)
	tw.tween_property(fade, "color:a", 0.55, 0.9)
	tw.tween_property(fade, "color:a", 1.0, 0.25)
	tw.tween_interval(0.35)
	tw.tween_property(fade, "color:a", 0.25, 0.8)
	tw.tween_property(fade, "color:a", 0.9, 0.2)
	tw.tween_property(fade, "color:a", 0.0, 1.4)
	tw.tween_callback(layer.queue_free)


func _process(delta: float) -> void:
	if left > 0.0:
		left -= delta
		if left <= 0.0:
			siren.play()
			fog_left = FOG_AFTER
	elif fog_left > 0.0:
		fog_left -= delta
		if fog_left <= 0.0 and atmo.mode == "day":   # N or T before it: leave the player's choice
			atmo.blend_to_fog(BLEND)
