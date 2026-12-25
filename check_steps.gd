# Walks the player (real input, real physics) over the shop's threshold and the kerbs, on foot and
# running, and fails where they stop. Also checks that walls and fences still stop them.
# Run: Godot_console --headless --fixed-fps 60 --path godot --script ../check_steps.gd -- --shots= --part=shop
# Parts: shop, kerbs, sweep, layers (or its halves layers0, layers1), walls (they can run side by side); without --part all of them. --profile lists the
# height changes across the street, to find new places to test.
extends SceneTree

var game: Node
var player: CharacterBody3D
var bad := 0


func _initialize():
	run.call_deferred()


func ground(x: float, z: float, from := 1.5) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from, z), Vector3(x, -3.0, z))
	q.exclude = [player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(q)


## Walks from a towards b (x, z) for as long as it should take plus half; returns the share of the way done.
func walk(a: Vector2, b: Vector2, fast := false) -> Dictionary:
	var h := ground(a.x, a.y)
	player._stand_up_now()
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(a.x, (h.position.y if h else 0.0) + 0.03, a.y)
	var d := (b - a).normalized()
	player.rotation.y = atan2(-d.x, -d.y)
	for i in 30:
		await physics_frame
	if fast:
		key(KEY_SHIFT, true)
	key(KEY_W, true)
	var ticks := int(a.distance_to(b) / (4.5 if fast else 1.6) * 60.0 * 1.15) + 10
	var best := 0.0
	var top := -INF
	var jerk := 0.0
	var eye: float = player.cam.global_position.y
	var air := 0
	var hits := {}
	for i in ticks:
		await physics_frame
		await process_frame
		var at := Vector2(player.global_position.x, player.global_position.z)
		best = maxf(best, (at - a).dot(d))
		top = maxf(top, player.global_position.y)
		jerk = maxf(jerk, absf(player.cam.global_position.y - eye))
		eye = player.cam.global_position.y
		air += 0 if player.is_on_floor() else 1
		for k in player.get_slide_collision_count():
			var c := player.get_slide_collision(k)
			if c.get_normal().y < 0.5:
				hits[c.get_collider().get_parent().name] = [c.get_position().snappedf(0.001), c.get_normal().snappedf(0.01)]
		if best >= a.distance_to(b):
			break
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	await physics_frame
	return {"done": best / a.distance_to(b), "at": player.global_position, "top": top, "jerk": jerk, "air": air, "hits": hits}


func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func expect(name: String, a: Vector2, b: Vector2, through := true, fast := false) -> void:
	var r := await walk(a, b, fast)
	var ok: bool = (r.done >= 1.0) == through
	bad += 0 if ok else 1
	print("%s %-34s %s %3d%%  at %s  eye step %.3f  air %d" % ["ok  " if ok else "FAIL", name, "run " if fast else "walk",
			int(r.done * 100), r.at.snappedf(0.01), r.jerk, r.air])
	if not ok:
		print("     against: ", r.hits)


## Walks up from the road at every tenth metre where a ray finds the kerb.
func sweep(fast: bool) -> void:
	var found := 0
	for x in range(-180, 200, 10):
		var before := ""
		for i in 500:
			var z := -10.0 + i * 0.1
			var h := ground(x, z, 1.0)
			var now: String = h.collider.get_parent().name if h else ""
			if now == "Road" and before == "Curb":          # the pavement is on the smaller z
				found += 1
				await expect("kerb, x %d z %.1f" % [x, z], Vector2(x, z + 1.0), Vector2(x, z - 0.9), true, fast)
			elif now == "Curb" and before == "Road":        # the pavement is on the larger z
				found += 1
				await expect("kerb, x %d z %.1f" % [x, z], Vector2(x, z - 1.0), Vector2(x, z + 0.9), true, fast)
			before = now
	print("kerb places: ", found)
	bad += 0 if found > 5 else 1


## Runs across every thin ground layer (worn earth, pebbles, patches): stopping there with no wall ahead is
## sticking to the layer's small triangles.
func layers(half := -1) -> void:                      # half 0 or 1: every other layer
	var found := 0
	for mi: MeshInstance3D in game.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or str(mi.get_path()).contains("/Spiders/"):      # those sit at random places
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		if b.size.y > 0.03 or b.end.y > 0.4 or b.position.y < -0.2 or mi.mesh.get_faces().size() < 900:
			continue
		found += 1
		if half >= 0 and found % 2 != half:
			continue
		var c := Vector2(b.get_center().x, b.get_center().z)
		for way in [Vector2(minf(b.size.x / 2 + 0.5, 3.0), 0), Vector2(0, minf(b.size.z / 2 + 0.5, 3.0)), Vector2(1.7, 1.7)]:
			for turn in [1.0, -1.0]:
				var r := await walk(c - way * turn, c + way * turn, true)
				if r.done < 1.0:
					var stuck: bool = r.hits.is_empty()
					bad += 1 if stuck else 0
					print("%s %s, %s: %d%% at %s %s" % ["FAIL stuck on" if stuck else "note: blocked on", mi.name, way * turn,
							int(r.done * 100), r.at.snappedf(0.01), r.hits.keys()])
	print("ground layers: ", found)
	bad += 0 if found > 5 else 1


func run():
	if OS.get_cmdline_user_args().has("--no-step"):          # the player as before _step_up, for comparison
		var script: GDScript = load("res://player.gd")
		script.source_code = script.source_code.replace("\t\t_step_up(dir)", "\t\tpass") \
				.replace("\t\t_unstick(dir * speed * dt)", "\t\tpass")
		script.reload()
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 20:
		await physics_frame
	player = game.get_node("Player")
	if OS.get_cmdline_user_args().has("--profile"):
		for x in [-150.0, -100.0, -60.0, -20.0, 0.0, 12.0, 30.0, 60.0]:
			var last := INF
			var line := "x %d:" % x
			for i in 1500:
				var z := -2.0 + i * 0.02
				var h := ground(x, z, 1.0)
				var y: float = h.position.y if h else -9.0
				if absf(y - last) > 0.03:
					line += "  z %.2f y %.3f %s;" % [z, y, h.collider.get_parent().name if h else "-"]
				last = y
			print(line)
		var last := INF
		for i in 400:
			var h := ground(-168.0 - i * 0.01, 11.0, 1.0)
			var y: float = h.position.y if h else -9.0
			if absf(y - last) > 0.01:
				print("shop x %.2f y %.3f %s" % [-168.0 - i * 0.01, y, h.collider.get_parent().name if h else "-"])
			last = y
	var part := "all"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--part="):
			part = arg.trim_prefix("--part=")
	if part in ["all", "layers"]:
		await layers()
	if part in ["layers0", "layers1"]:
		await layers(int(part.right(1)))
	if part in ["all", "sweep"]:
		await sweep(false)
		await sweep(true)
	for fast in [false, true]:
		if part in ["all", "shop"]:
			await expect("shop, in", Vector2(-167.5, 11.0), Vector2(-172.0, 11.0), true, fast)
			await expect("shop, out", Vector2(-172.0, 11.0), Vector2(-167.5, 11.0), true, fast)
			await expect("shop, in by the jamb, slanting", Vector2(-167.5, 11.9), Vector2(-171.5, 10.6), true, fast)
			await expect("shop front beside the door", Vector2(-167.5, 13.5), Vector2(-171.5, 13.5), false, fast)
		if part in ["all", "kerbs"]:
			for x in [0.0, 12.0, 30.0, 60.0]:
				await expect("kerb up, x %d" % x, Vector2(x, 9.6), Vector2(x, 6.8), true, fast)
			await expect("kerb down, x 12", Vector2(12, 6.8), Vector2(12, 9.6), true, fast)
			await expect("kerb up, slanting", Vector2(10, 9.4), Vector2(14, 7.2), true, fast)
			await expect("kerb up, nearly along it", Vector2(10, 8.9), Vector2(16, 7.3), true, fast)
			await expect("worn verge by the garage", Vector2(140, 7.8), Vector2(140, 6.8), true, fast)
			await expect("along the worn verge", Vector2(136, 7.6), Vector2(146, 7.6), true, fast)
			await expect("along the worn verge, back", Vector2(146, 7.4), Vector2(136, 7.4), true, fast)
		if part in ["all", "walls"]:
			await expect("Ewonka's steps up", Vector2(0, 5.4), Vector2(0, 3.8), true, fast)
			await expect("Ewonka's steps down", Vector2(0, 3.8), Vector2(0, 5.4), true, fast)
			await expect("fence with a kerb, x 12", Vector2(12, 6.2), Vector2(12, 4.2), false, fast)
			await expect("fence of 17, x -20", Vector2(-20, 5.0), Vector2(-20, 2.0), false, fast)
			await expect("house wall, x 12", Vector2(12, 4.6), Vector2(12, 1.0), false, fast)
	print("RESULT %s: %s" % [part, "%d failed" % bad if bad else "all passed"])
	quit(1 if bad else 0)
