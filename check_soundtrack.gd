# Checks atmosphere/soundtrack.gd: the day layers play at start, N cross-fades to the fog layers,
# T to the night layers and the far calls, and blend_to_fog() fades the day out and the fog in.
# Run: Godot_console --headless --path godot --script ../check_soundtrack.gd -- --no-story --shots=
extends SceneTree

var fails := 0


func _initialize():
	run.call_deferred()


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func expect(score: Node, label: String, on: Array) -> void:
	var parts := []
	for p in score.get_children().filter(func(c): return c is AudioStreamPlayer):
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
	for p in score.get_children().filter(func(c): return c is AudioStreamPlayer):
		print(p.name, ": loop=", p.stream.loop, " length=%.1f s" % p.stream.get_length())
	var day := ["day_music", "day_farmyard", "day_dogs"]
	var fog := ["fog_music", "fog_whispers", "fog_distant_voices"]
	expect(score, "start (day)", day)
	atmo.set_mode("fog")
	await wait(4.6)
	expect(score, "after N (fog)", fog)
	atmo.set_mode("day")
	await wait(4.6)
	# straight from day, with Jacek in the middle of his song (npc.gd): nothing of the day may be left a moment later
	var jacek = game.get_node("Walker")
	jacek.singing.play()
	atmo.set_mode("night")
	await wait(0.8)
	expect(score, "0.8 s after T from day", ["night_music", "night_whispers", "night_moan"])
	if jacek.singing.playing:
		fails += 1
		print("FAIL: Jacek goes on singing")
	jacek.sing_left = 0.0
	await wait(1.0)
	if jacek.singing.playing:
		fails += 1
		print("FAIL: Jacek starts to sing at night")
	await wait(2.8)
	expect(score, "after T (night)", ["night_music", "night_whispers", "night_moan"])
	# the far calls: each of them once, by hand; then the clock is run forward to see them come by themselves
	var calls = score.get_node("NightCalls")
	var cam: Camera3D = root.get_camera_3d()
	var behind := 0
	for n in calls.CALLS:
		calls.call_out(n)
		await process_frame
		var to: Vector3 = calls.voice.global_position - cam.global_position
		if not calls.voice.playing or absf(to.length() - calls.FAR) > 0.5:
			fails += 1
			print("FAIL: ", n, " playing=", calls.voice.playing, " at ", to.length(), " m")
		calls.voice.stop()
	for i in 200:
		calls.call_out(calls._draw())
		behind += int((calls.voice.global_position - cam.global_position).dot(cam.global_basis.z) > 0)
		calls.voice.stop()
	print("200 calls: %d from behind, the last ones %s" % [behind, calls.recent])
	calls.next = ""
	calls.wait = 0.3
	await wait(0.6)
	print("by itself: ", calls.recent[-1], " playing=", calls.voice.playing)
	if not calls.voice.playing or behind < 100 or behind > 160:
		fails += 1
	atmo.set_mode("day")
	await wait(4.6)
	expect(score, "back to day", day)
	jacek.sing_left = minf(jacek.sing_left, 0.0)
	for i in 80:                                     # not while he talks or the player stands by him
		await wait(0.1)
		if jacek.singing.playing:
			break
	print("Jacek sings by day: ", jacek.singing.playing)
	if not jacek.singing.playing:
		fails += 1
	if calls.on or calls.voice.playing:
		fails += 1
		print("FAIL: the calls go on by day")
	atmo.blend_to_fog(8.0)
	await wait(2.0)
	print("blend 2 s: day_music %.1f dB, fog_music %.1f dB (day falling, fog rising)" % [
		score.get_node("day_music").volume_db, score.get_node("fog_music").volume_db])
	await wait(7.5)
	expect(score, "blend done (fog)", fog)
	print("RESULT: ", "OK" if fails == 0 else "%d wrong" % fails)
	quit(0 if fails == 0 else 1)
