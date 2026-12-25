## Background music and ambience for each look of fog_town.gd (the "Atmosphere" node creates this
## node as its child):
##   day   - calm folk score, hens and a rooster, dogs barking far off;
##   fog   - dark ambient score, whispers, distant voices calling;
##   night - horror score, a hoarse whispering crowd, wind that moans like a man, and single calls from far away in the
##           dark (night_calls.gd); fog_town.gd adds its own drone.
## A change of look cross-fades the layers, only night cuts the others off at once (the day must not be heard in it); blend_to_fog() (the siren in story/outbreak.gd) fades the
## day out quickly and brings the fog in over the whole blend. Files and prompts: audio/music/music.json
## and night.json (ElevenLabs). Everything plays on the "SFX" bus, so the effects slider in the Esc menu sets it too.
extends Node

const DIR := "res://audio/music/"
const LAYERS := {                        # file name (no .mp3) -> volume in dB, per look
	"day": {"day_music": -18.0, "day_farmyard": -14.0, "day_dogs": -19.0},
	"fog": {"fog_music": -12.0, "fog_whispers": -21.0, "fog_distant_voices": -18.0},
	"night": {"night_music": -10.0, "night_whispers": 4.0, "night_moan": -4.0},
}
const FADE := 4.0                        # seconds for a cross-fade on N / T
const BLEND_OUT := 6.0                   # seconds for the day to fade when blend_to_fog starts
const NIGHT_CUT := 0.4                   # seconds until nothing of the day or the fog is left when night falls
const NIGHT_IN := 1.5                    # seconds for the night to come in, from NIGHT_FROM below its volume
const NIGHT_FROM := -18.0
const SILENT := -60.0

var players := {}                        # file name -> AudioStreamPlayer
var tweens := {}                         # file name -> Tween fading it
var calls := preload("res://atmosphere/night_calls.gd").new()


func _ready() -> void:
	var atmo := get_parent()
	for look in LAYERS:
		for n in LAYERS[look]:
			var s := load(DIR + n + ".mp3") as AudioStreamMP3
			s.loop = true
			var p := AudioStreamPlayer.new()
			p.name = n
			p.bus = &"SFX"
			p.stream = s
			p.volume_db = SILENT
			add_child(p)
			players[n] = p
	calls.name = "NightCalls"
	add_child(calls)
	atmo.mode_changed.connect(func(m: String) -> void:
		if m == "night":
			go(m, NIGHT_IN, NIGHT_CUT)
		else:
			go(m, FADE, FADE))
	atmo.blend_started.connect(func(seconds: float) -> void: go("fog", seconds, BLEND_OUT))
	go(atmo.mode, 2.0, 2.0)


## Fades in the layers of `look` over fade_in seconds and fades out (then stops) all others over
## fade_out. A layer already playing only changes volume, so it does not restart.
func go(look: String, fade_in: float, fade_out: float) -> void:
	var want: Dictionary = LAYERS.get(look, {})
	calls.set_on(look == "night")
	for n in players:
		var p: AudioStreamPlayer = players[n]
		if tweens.has(n):
			(tweens[n] as Tween).kill()
			tweens.erase(n)
		if not want.has(n) and not p.playing:
			continue                     # silent and stays silent
		var t := create_tween()
		tweens[n] = t
		if want.has(n):
			if not p.playing:
				p.volume_db = want[n] + NIGHT_FROM if look == "night" else SILENT
				# ambience loops start somewhere inside, so day and fog never open the same way
				p.play(0.0 if n.ends_with("_music") else randf() * p.stream.get_length())
			t.tween_property(p, "volume_db", want[n], fade_in).set_trans(Tween.TRANS_SINE)
		elif p.playing:
			t.tween_property(p, "volume_db", SILENT, fade_out).set_trans(Tween.TRANS_SINE)
			t.tween_callback(p.stop)
