# Checks atmosphere/soundtrack.gd: the day layers play at start, N cross-fades to the fog layers,
# T silences all of them, and blend_to_fog() fades the day out and the fog in.
# Run: Godot_console --headless --path godot --script ../check_soundtrack.gd
extends SceneTree

var fails := 0


func _initialize():
	run.call_deferred()


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func expect(score: Node, label: String, on: Array) -> void:
	var parts := []
	for p in score.get_children():
		var should: bool = p.name in on
		var ok: bool = p.playing == should and (not should or p.volume_db > -30.0)
		if not ok:
			fails += 1
		parts.append("%s %s %.1f dB%s" % [p.name, "on" if p.playing else "off", p.volume_db, "" if ok else " <-- WRONG"])
	print(label, ": ", ", ".join(parts))


func run():
	var game: Node = load("res://main.tscn").instantiate()
	root.add_child(game)
	await wait(3.0)
	var atmo = game.get_node("Atmosphere")
	var score = atmo.get_node_or_null("Soundtrack")
	if score == null:
		print("FAIL: no Atmosphere/Soundtrack node")
		quit(1)
		return
	for p in score.get_children():
		print(p.name, ": loop=", p.stream.loop, " length=%.1f s" % p.stream.get_length())
	var day := ["day_music", "day_farmyard", "day_dogs"]
	var fog := ["fog_music", "fog_whispers", "fog_distant_voices"]
	expect(score, "start (day)", day)
	atmo.set_mode("fog")
	await wait(4.6)
	expect(score, "after N (fog)", fog)
	atmo.set_mode("night")
	await wait(4.6)
	expect(score, "after T (night)", [])
	atmo.set_mode("day")
	await wait(4.6)
	expect(score, "back to day", day)
	atmo.blend_to_fog(8.0)
	await wait(2.0)
	print("blend 2 s: day_music %.1f dB, fog_music %.1f dB (day falling, fog rising)" % [
		score.get_node("day_music").volume_db, score.get_node("fog_music").volume_db])
	await wait(7.5)
	expect(score, "blend done (fog)", fog)
	print("RESULT: ", "OK" if fails == 0 else "%d wrong" % fails)
	quit(0 if fails == 0 else 1)
