# Writes the loudness of Granda's sounds (50 values a second, 0..1) into characters/granda/sounds.json, so that
# granda.gd can open her jaw in time. Run after fetch_marian.py and an import:
#   Godot_console --headless --path godot --script ../sound_design/bark_envelope.gd
extends SceneTree

const FILE := "res://characters/granda/sounds.json"


func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	for s: Dictionary in data["sounds"]:
		var stream: AudioStream = load("res://characters/granda/%s.mp3" % s["name"])
		var play := stream.instantiate_playback()
		play.start(0.0)
		var n := int(AudioServer.get_mix_rate() / 50.0)
		var env: Array[float] = []
		var top := 0.0
		for i in int(stream.get_length() * 50.0):
			var sum := 0.0
			for f: Vector2 in play.mix_audio(1.0, n):
				sum += f.length_squared()
			env.append(sqrt(sum / n))
			top = maxf(top, env[-1])
		s["peak"] = snappedf(top, 0.001)
		s["loudness"] = env.map(func(x: float) -> float: return snappedf(x / maxf(top, 0.0001), 0.01))
		print(s["name"], "  peak ", snappedf(top, 0.001), "  ", s["loudness"].map(func(x): return "_.:oO#"[clampi(int(x * 6.0), 0, 5)]).reduce(func(a, b): return a + b))
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, " ", false) + "\n")
	quit()
