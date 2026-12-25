## Things heard at night from somewhere far off in the dark: a scream cut short, a howl, a child crying, the church bell...
## One at a time, out of a point 45 m from the player, more often from behind; the point stays where it is while the sound
## lasts, so turning the head finds the direction. The bus "NightFar" takes the highs off and adds a long echo.
## Child of soundtrack.gd, which calls set_on(). Files and prompts: audio/music/night.json (ElevenLabs).
extends Node3D

const DIR := "res://audio/night_far/"
const BUS := &"NightFar"
## name -> gain in dB that brings the loudest tenth of a second of the file to about -24 dB (measured)
const CALLS := {
	"scream": -1.0, "beast": -1.0, "child": 19.0, "cackle": 0.0, "gate": -2.0, "bell": 5.0,
	"pig": 8.0, "dog": 0.0, "cellar": 11.0, "drag": 9.0, "lullaby": -2.0,
}
const ANSWERS := {"beast": "dog", "dog": "beast", "scream": "cackle", "child": "lullaby", "gate": "drag"}  # may follow
const ANSWERED := 0.35                       # how often one of them is answered
const FIRST := Vector2(7.0, 14.0)            # seconds before the first one
const PAUSE := Vector2(13.0, 34.0)           # silence between two
const KEEP := 5                              # one of the last KEEP is not drawn again
const LOUD := Vector2(-1.0, 4.0)             # dB on top; the score itself is about -38 dB between 500 and 1500 Hz
const FAR := 45.0
const BEHIND := 0.65                         # how often it comes from behind the player's back

var on := false
var streams := {}
var voice := AudioStreamPlayer3D.new()
var wait := 0.0
var next := ""                               # an answer that is due
var recent: Array[String] = []


func _ready() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_send(i, &"SFX")
		var low := AudioEffectLowPassFilter.new()
		low.cutoff_hz = 2600.0
		AudioServer.add_bus_effect(i, low)
		var echo := AudioEffectReverb.new()
		echo.room_size = 0.9
		echo.damping = 0.55
		echo.predelay_msec = 120.0
		echo.wet = 0.3
		echo.dry = 0.8
		AudioServer.add_bus_effect(i, echo)
	for n: String in CALLS:
		streams[n] = load(DIR + n + ".mp3")
	voice.bus = BUS
	voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	voice.attenuation_filter_db = 0.0        # the bus does it
	voice.panning_strength = 1.4
	voice.max_db = 24.0
	add_child(voice)
	set_process(false)


func set_on(want: bool) -> void:
	if want == on:
		return
	on = want
	set_process(on)
	if on:
		wait = randf_range(FIRST.x, FIRST.y)
	else:
		next = ""
		voice.stop()


func _process(dt: float) -> void:
	if voice.playing:
		return
	wait -= dt
	if wait <= 0.0 and get_viewport().get_camera_3d() and get_tree().get_nodes_in_group("modal").is_empty() and not _attacked():
		call_out(next if next != "" else _draw())


## A monster is on the player: its own noise is enough.
func _attacked() -> bool:
	var spiders := get_node_or_null("../../../Spiders")   # main / Atmosphere / Soundtrack / this
	return spiders != null and spiders.attacker != null


func _draw() -> String:
	return CALLS.keys().filter(func(n: String) -> bool: return n not in recent).pick_random()


func call_out(n: String) -> void:
	var cam := get_viewport().get_camera_3d()
	var back := cam.global_basis.z
	var turn := randf_range(-1.1, 1.1) + (0.0 if randf() < BEHIND else PI)
	var dir := Vector3(back.x, 0, back.z).normalized().rotated(Vector3.UP, turn)
	voice.global_position = cam.global_position + dir * FAR
	voice.stream = streams[n]
	voice.volume_db = CALLS[n] + randf_range(LOUD.x, LOUD.y)
	voice.pitch_scale = randf_range(0.86, 1.0)
	voice.play()
	recent.append(n)
	if recent.size() > KEEP:
		recent.pop_front()
	next = ""
	wait = randf_range(PAUSE.x, PAUSE.y)
	if ANSWERS.has(n) and ANSWERS[n] not in recent and randf() < ANSWERED:
		next = ANSWERS[n]
		wait = randf_range(0.6, 2.5)
