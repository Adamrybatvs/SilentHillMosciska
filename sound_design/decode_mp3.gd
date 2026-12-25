# Decodes every mp3 of a directory to raw mono 32-bit float files (<name>_<rate>.raw), for the Python scripts here that look
# at levels or filter a take. No import needed:
#   Godot_console --headless --path godot --script ../sound_design/decode_mp3.gd -- --from=<dir> --out=<empty dir>
extends SceneTree


func _initialize() -> void:
	var dirs := {}
	for a in OS.get_cmdline_user_args():
		dirs[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var rate := int(AudioServer.get_mix_rate())
	var count := 0
	for file in DirAccess.get_files_at(dirs["--from"]):
		if not file.ends_with(".mp3"):
			continue
		var stream := AudioStreamMP3.load_from_file(dirs["--from"].path_join(file))
		var play := stream.instantiate_playback()
		play.start(0.0)
		var mono := PackedFloat32Array()
		for f: Vector2 in play.mix_audio(1.0, int(stream.get_length() * rate)):
			mono.append((f.x + f.y) * 0.5)
		var w := FileAccess.open(dirs["--out"].path_join("%s_%d.raw" % [file.get_basename(), rate]), FileAccess.WRITE)
		w.store_buffer(mono.to_byte_array())
		w.close()
		count += 1
	print(count, " files at ", rate, " Hz")
	quit()
