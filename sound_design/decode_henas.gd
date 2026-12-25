# Decodes the recordings of Henas (his lines and the pieces of Czar PRL) to raw mono float files, one per mp3, for
# envelope_henas.py. Run after fetch_henas.py and an import:
#   Godot_console --headless --path godot --script ../sound_design/decode_henas.gd -- --out=<empty dir>
#   python sound_design/envelope_henas.py <that dir>
extends SceneTree

const DIR := "res://characters/henas/"


func _initialize() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	var rate := int(AudioServer.get_mix_rate())
	for folder: String in ["voice", "muzyka"]:
		for file in DirAccess.get_files_at(DIR + folder):
			if not file.ends_with(".mp3"):
				continue
			var stream: AudioStream = load(DIR + folder + "/" + file)
			var play := stream.instantiate_playback()
			play.start(0.0)
			var mono := PackedFloat32Array()
			for f: Vector2 in play.mix_audio(1.0, int(stream.get_length() * rate)):
				mono.append((f.x + f.y) * 0.5)
			var w := FileAccess.open(out.path_join("%s_%s_%d.raw" % [folder, file.get_basename(), rate]), FileAccess.WRITE)
			w.store_buffer(mono.to_byte_array())
			w.close()
			print(folder, "/", file, "  ", snappedf(stream.get_length(), 0.01), " s")
	quit()
