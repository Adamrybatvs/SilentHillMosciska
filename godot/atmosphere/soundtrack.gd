## Background music and ambience for each look of fog_town.gd (the "Atmosphere" node creates this
## node as its child):
##   day   - calm folk score, hens and a rooster, dogs barking far off;
##   fog   - dark ambient score, whispers, distant voices calling;
##   night - none of these (night has fog_town.gd's own drone).
## A change of look cross-fades the layers; blend_to_fog() (the siren in story/outbreak.gd) fades the
## day out quickly and brings the fog in over the whole blend. Files and prompts: audio/music/music.json
## (ElevenLabs). Everything plays on the "SFX" bus, so the effects slider in the Esc menu sets it too.
extends Node

const DIR := "res://audio/music/"
const LAYERS := {                        # file name (no .mp3) -> volume in dB, per look
	"day": {"day_music": -18.0, "day_farmyard": -14.0, "day_dogs": -19.0},
	"fog": {"fog_music": -12.0, "fog_whispers": -21.0, "fog_distant_voices": -18.0},
	"night": {},
}
const FADE := 4.0                        # seconds for a cross-fade on N / T
const BLEND_OUT := 6.0                   # seconds for the day to fade when blend_to_fog starts
const SILENT := -60.0

var players := {}                        # file name -> AudioStreamPlayer
var tweens := {}                         # file name -> Tween fading it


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
	atmo.mode_changed.connect(func(m: String) -> void: go(m, FADE, FADE))
	atmo.blend_started.connect(func(seconds: float) -> void: go("fog", seconds, BLEND_OUT))
	go(atmo.mode, 2.0, 2.0)


## Fades in the layers of `look` over fade_in seconds and fades out (then stops) all others over
## fade_out. A layer already playing only changes volume, so it does not restart.
func go(look: String, fade_in: float, fade_out: float) -> void:
	var want: Dictionary = LAYERS.get(look, {})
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
				p.volume_db = SILENT
				# ambience loops start somewhere inside, so day and fog never open the same way
				p.play(0.0 if n.ends_with("_music") else randf() * p.stream.get_length())
			t.tween_property(p, "volume_db", want[n], fade_in).set_trans(Tween.TRANS_SINE)
		elif p.playing:
			t.tween_property(p, "volume_db", SILENT, fade_out).set_trans(Tween.TRANS_SINE)
			t.tween_callback(p.stop)
