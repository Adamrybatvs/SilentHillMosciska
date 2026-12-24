# The hero's remarks about the village (story/thoughts.gd): each comes once, at its place, with its recording, and
# never over somebody else's words. The parts can run side by side:
# Godot --headless --fixed-fps 60 --path godot --script ../check_thoughts.gd -- --shots= --no-story --part=places|people|night
extends SceneTree

const RINGS := [2.0, 3.2, 4.5, 6.0, 8.0, 10.5, 13.0]
var game: Node
var player: Node
var cam: Camera3D
var he: Node
var ok := true


func _initialize():
	run.call_deferred()


func expect(what: String, cond: bool) -> void:
	print(("ok    " if cond else "FAIL  ") + what)
	ok = ok and cond


func wait(seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		await physics_frame
		await process_frame


func stand(at: Vector3, look: Vector3) -> void:
	player.global_position = Vector3(at.x, at.y - 1.65, at.z)
	cam.global_position = at
	cam.look_at(look)


## Free ground the size of a man, not in a wall or a bush.
func clear(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = SphereShape3D.new()
	q.shape.radius = 0.3
	q.transform.origin = at - Vector3.UP * 0.6
	return game.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func hush() -> void:
	he.caption.voice.stop()
	he.caption.left = 0.0
	he.saying = false
	he.rest = 0.0


## Waits for the remark; true when it came with its own recording.
func said(what: String, seconds := 3.0) -> bool:
	for i in ceili(seconds * 10.0):
		await wait(0.1)
		if what in he.said:
			await wait(0.1)
			var file: String = he.caption.voice.stream.resource_path.get_file() if he.caption.voice.stream else ""
			var right: bool = he.caption.voice.playing and file == "wies_%s.mp3" % what and he.caption.left > 0.5
			if not right:
				print("      recording: ", file, " playing ", he.caption.voice.playing, " left ", he.caption.left)
			return right
	return false


func run() -> void:
	var part := "places"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.trim_prefix("--part=")
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await wait(1.0)
	player = game.player
	cam = player.cam
	he = game.get_node("Thoughts")
	player.set_physics_process(false)
	player.set_process(false)
	for what: String in he.texts:
		if not ResourceLoader.exists("res://characters/player/voice/wies_%s.mp3" % what):
			expect("recording of " + what, false)
	expect("twenty texts", he.texts.size() == 20)
	await call(part)
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)


func places() -> void:
	# whoever may talk or walk in between stays silent here; the people have their own part
	for n in he.speakers:
		n.process_mode = Node.PROCESS_MODE_DISABLED
		n.voice.stop()
	game.get_node("Marian").process_mode = Node.PROCESS_MODE_DISABLED
	he.rest = 0.0
	for what: String in he.PLACES:
		var p: Array = he.PLACES[what]
		var spots: Array[Vector3] = []
		for r: float in RINGS:
			for k in 24:
				var at: Vector3 = Vector3(p[0].x, 1.65, p[0].z) + Vector3(r, 0, 0).rotated(Vector3.UP, TAU * k / 24.0)
				if not clear(at):
					continue
				stand(at, p[0])
				if (p.size() < 4 or (at - p[0]).dot(p[3]) > 0.0) and he._sees(p[0], p[1], p[2]):
					spots.append(at)
		print("      ", what, " can be seen from ", spots.size(), " spots")
		if spots.is_empty():
			expect(what + ": seen from somewhere", false)
			continue
		var from := spots[spots.size() / 2]
		hush()
		stand(from, from * 2.0 - p[0])                    # his back to it
		await wait(1.5)
		var early: bool = what in he.said
		stand(from, p[0])
		expect(what, await said(what) and not early)
	hush()
	for i in 4:
		var h: Vector2 = he.HYDRANTS[i]
		for k in 24:
			var at: Vector3 = Vector3(h.x, 1.65, h.y) + Vector3(3.0, 0, 0).rotated(Vector3.UP, TAU * k / 24.0)
			stand(at, Vector3(h.x, 0.8, h.y))
			if clear(at) and he._sees(Vector3(h.x, 0.8, h.y), 8.0, 0.8):
				break
		await wait(0.6)
		if i < 2:
			expect("hydrant %d passes in silence" % (i + 1), "hydrant" not in he.said)
		else:
			expect("the third hydrant", await said("hydrant"))
			break
	hush()
	var gallery: Node3D = game.get_node("Gallery")
	for f: String in he.FACES:
		var at: Vector3 = he.FACES[f]
		var got := false
		for k in 24:
			var from: Vector3 = gallery.to_global(at + Vector3(2.4, 0, 0).rotated(Vector3.UP, TAU * k / 24.0))
			stand(from, gallery.to_global(at))
			if clear(from) and he._sees(gallery.to_global(at), 4.2, 0.88):
				got = true
				break
		expect("the gallery's %s can be looked at" % f, got)
		if f != he.FACES.keys()[-1]:
			await wait(1.8)
			expect("nothing yet after " + f, "ryj" not in he.said)
	expect("the same mug in three works", await said("ryj"))
	# once only, and not straight after another
	hush()
	var shown: int = he.said.size()
	he.said.erase("rura")
	he.rest = 5.0
	stand(Vector3(-30.0, 1.65, 6.0), he.PLACES["rura"][0])
	await wait(2.0)
	expect("he rests between two remarks", "rura" not in he.said and shown == he.said.size() + 1)


func people() -> void:
	for n in he.speakers:
		n.voice.stop()
	var krzychu: Node = game.get_node("Krzychu")
	var stasiu: Node = game.get_node("Stasiu")
	var marian: Node = game.get_node("Marian")
	var mlody: Node = game.get_node("Mlody")
	var marysia: Node = game.get_node("Marysia")
	for n: Node in he.speakers + [marian, mlody, marysia, game.walker]:
		n.set_process(false)
		n.set_physics_process(false)
	marian.outing.set_process(false)
	marian.outing.set_physics_process(false)
	hush()
	stand(krzychu.global_position + Vector3(3, 1.65, 0), krzychu.global_position + Vector3.UP * 1.5)
	krzychu.voice.stream = krzychu.LINES[0]
	krzychu.voice.play()
	await wait(0.5)
	expect("not while Krzychu is speaking", "chiny" not in he.said)
	krzychu.voice.stop()
	expect("after Krzychu's China", await said("chiny"))
	# a conversation begins in the middle of a remark
	var window := Node.new()
	window.add_to_group("modal")
	game.add_child(window)
	await wait(0.2)
	expect("a window silences him", not he.caption.voice.playing)
	hush()
	stand(stasiu.global_position + Vector3(2.5, 1.65, 0), stasiu.global_position + Vector3.UP * 1.5)
	stasiu.voice.stream = load("res://characters/stasiu/voice/greet_1.mp3")
	stasiu.voice.play()
	await wait(0.4)
	stasiu.voice.stop()
	await wait(0.6)
	expect("nor does he start with a window open", "czyj" not in he.said)
	window.free()
	stasiu.voice.play()
	await wait(0.4)
	stasiu.voice.stop()
	expect("after Stasiu's 'whose are you'", await said("czyj"))
	hush()
	var jacek: Node3D = game.walker
	look_at_man(jacek, 1.5, 7.0)
	jacek.singing.play(3.0)
	expect("Jacek singing", await said("spiew"))
	jacek.singing.stop()
	hush()
	marian.outing.state = "walk"
	look_at_man(marian.outing.man, 1.2, 6.0)
	expect("Marian with his rake", await said("grabie"))
	hush()
	mlody.state = "curl"
	mlody.state_time = 2.0
	look_at_man(mlody.actor, 1.3, 5.0)
	expect("the shovel", await said("szpadel"))
	hush()
	marysia.show()
	var spot := Vector3(60.0, 0.0, 14.0)
	stand(spot + Vector3(0, 1.65, 3.5), spot + Vector3.UP * 1.3)
	for i in 4:
		marysia.jar.visible = i == 3
		marysia.global_position = spot + Vector3(40, 0, 0)
		await wait(0.5)
		marysia.global_position = spot
		if i < 3:
			await wait(0.8)
			expect("Marianna's pass %d" % (i + 1), "majonez" not in he.said)
	expect("her third pass with the jar", await said("majonez"))


## From the first side with a clear view of him.
func look_at_man(who: Node3D, up: float, far: float) -> void:
	for k in 24:
		var at := who.global_position + Vector3(far, 0, 0).rotated(Vector3.UP, TAU * k / 24.0)
		at.y = who.global_position.y + 1.65
		stand(at, who.global_position + Vector3.UP * up)
		if clear(at) and he._sees(who.global_position + Vector3.UP * up, far + 1.0, 0.88):
			return
	print("      no clear view of ", who.name)


func night() -> void:
	for n in he.speakers:
		n.voice.stop()
	game.get_node("Atmosphere").set_mode("night")
	await wait(1.0)
	var spiders: Node = game.get_node("Spiders")
	hush()
	stand(Vector3(251.2, 40.0, -10.0), Vector3(251.2, 80.0, -10.5))
	await wait(1.0)
	expect("nothing without a spider", "pajak" not in he.said)
	for s in spiders.spiders:
		s.set_physics_process(false)
	var s: Node3D = spiders.spiders[0]
	s.show()
	look_at_man(s, 0.3, 5.0)
	expect("the first spider", await said("pajak"))
	hush()
	var stork: Node = game.get_node("Stork")
	spiders.process_mode = Node.PROCESS_MODE_DISABLED   # a bite would stun him, and the stunned say nothing
	for each in spiders.spiders:
		each.process_mode = Node.PROCESS_MODE_DISABLED
	player.stunned = 0.0
	var came := false                                    # it picks a roof by itself; he walks along the houses until it does
	for x: float in [26.0, 34.0, 42.0, -40.0, -30.0]:
		stand(Vector3(x, 1.65, 17.0 if x > 0.0 else 3.0), Vector3(x, 5.0, 24.0 if x > 0.0 else -6.0))
		for i in 40:
			await wait(0.1)
			came = stork.visible
			if came:
				break
		if came:
			break
	expect("the bird has come", came)
	expect("not a word before it leans out", "bocian" not in he.said)
	for i in 80:
		var eye := cam.global_position
		var flat: Vector3 = stork.global_position - eye
		flat.y = 0.0
		if flat.length() > 4.5:
			eye += flat.normalized() * 0.15
		stand(eye, stork.head.global_position)
		await wait(0.1)
		if "bocian" in he.said:
			break
	expect("the bird on the roof", await said("bocian"))
	hush()
	stand(Vector3(247.0, 1.65, -16.9), he.PLACES["murawa"][0])
	await wait(1.5)
	expect("no jokes about the pitch at night", "murawa" not in he.said)
