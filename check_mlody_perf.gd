# Checks that the game does not stutter when the player walks up to Młody.
# Młody works out in the twin-duplex yard, just behind its wrought-iron gate; to talk to him the
# player walks up from the street and leans on the gate. The player walks there for real (W held,
# move_and_slide) in three lanes, starting 25 m out, and the script logs every frame: frame time,
# physics step time, distance to Młody's head, errors and warnings logged meanwhile. Each walk runs
# twice: with the street colliders as the game builds them now, and with the old trimesh colliders
# put back on the dense panels (materials.gd is_dense_panel), which is how the game stuttered.
# Also compares standing 30 m away with standing at the gate. Vsync is off so frames are not capped.
# Exit code 0 when, with today's colliders, frames near Młody are no slower than far from him.
# Run: Godot_console --path godot --script ../check_mlody_perf.gd -- --no-story
extends SceneTree

class Counter extends Logger:
	var errors := 0
	var warnings := 0
	var samples := {}
	func _log_error(function, file, line, code, rationale, editor_notify, error_type, script_backtrace):
		if error_type == ERROR_TYPE_WARNING:
			warnings += 1
		else:
			errors += 1
		var key := "%s:%d %s %s" % [file, line, code, rationale]
		samples[key] = samples.get(key, 0) + 1
	func _log_message(message, error):
		if error:
			errors += 1
			samples[message.strip_edges()] = samples.get(message.strip_edges(), 0) + 1

const LANES := [0.3, 1.05, 2.0]        # Młody's local x: yard gate in front of his stops
const START_Z := 25.0                  # Młody's local z where each walk starts (street side)
const WALK_SECONDS := 16.0
const GATE_Z := 4.6                    # Młody's local z of the yard gate

var game: Node
var player: Node
var mlody: Node
var counter := Counter.new()


func _initialize():
	run.call_deferred()


func press(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func head() -> Vector3:
	return mlody.actor.global_position + Vector3(0, 1.4, 0)


func reset_counter() -> void:
	counter.errors = 0
	counter.warnings = 0
	counter.samples.clear()


func print_errors() -> void:
	var keys := counter.samples.keys()
	keys.sort_custom(func(a, b): return counter.samples[a] > counter.samples[b])
	for k in keys.slice(0, 3):
		print("        %5d x %s" % [counter.samples[k], k.substr(0, 200)])


## Frame stats of a list of {dt, phys} rows.
func stats(rows: Array) -> Dictionary:
	if rows.is_empty():
		return {}
	var dts: Array = rows.map(func(r): return r.dt)
	dts.sort()
	return {"n": rows.size(), "avg": dts.reduce(func(a, b): return a + b, 0.0) / dts.size(),
		"p95": dts[int(dts.size() * 0.95)], "max": dts[-1], "phys_max": rows.map(func(r): return r.phys).max(),
		"slow": dts.filter(func(x): return x > 33.3).size()}


func fmt(s: Dictionary) -> String:
	if s.is_empty():
		return "no frames"
	return "%4d frames  avg %6.2f  p95 %6.2f  max %7.2f ms  >33 ms %3d  physics step max %6.2f ms" % [
		s.n, s.avg, s.p95, s.max, s.slow, s.phys_max]


## Walks one lane with W held; returns frame stats on the street (more than 10 m before the gate)
## and at the gate (within 1.5 m of it, where Młody is 2-6 m away depending on his exercise spot).
func walk(lane: float) -> Dictionary:
	var start: Vector3 = mlody.to_global(Vector3(lane, 1.65, START_Z))
	player.flying = false
	player.place(start, head() - start)
	for i in 30:
		await physics_frame
	reset_counter()
	press(KEY_W, true)
	var rows := []
	var last := Time.get_ticks_usec()
	var t0 := last
	while Time.get_ticks_usec() - t0 < WALK_SECONDS * 1e6:
		if not Input.is_physical_key_pressed(KEY_W):   # Godot lets go of held keys when the window loses focus
			press(KEY_W, true)
		await process_frame
		var now := Time.get_ticks_usec()
		rows.append({"dt": (now - last) / 1000.0, "phys": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			"z": mlody.to_local(player.global_position).z})
		last = now
	press(KEY_W, false)
	var end: Vector3 = mlody.to_local(player.global_position)
	var far := stats(rows.filter(func(r): return r.z > GATE_Z + 10.0))
	var near := stats(rows.filter(func(r): return r.z < GATE_Z + 1.5))
	print("    lane x %.2f, stopped at local z %.2f (%.1f m from his head), errors %d warnings %d" % [
		lane, end.z, player.cam.global_position.distance_to(head()), counter.errors, counter.warnings])
	print("      street: ", fmt(far))
	print("      gate:   ", fmt(near))
	print_errors()
	return {"far": far, "near": near, "errors": counter.errors}


## Puts the old trimesh colliders back on the panels that materials.gd now gives a box.
func restore_trimesh() -> int:
	var n := 0
	for body in game.get_node("street").find_children("*_col", "StaticBody3D", true, false):
		var cs := body.get_child(0) as CollisionShape3D
		if cs and cs.shape is BoxShape3D:
			var mi := body.get_parent() as MeshInstance3D
			body.free()
			mi.create_trimesh_collision()
			n += 1
	return n


func stand(label: String, eye: Vector3) -> Dictionary:
	player.flying = true                   # held in place, nothing pushes against the fence
	player.place(eye, head() - eye)
	for i in 40:
		await process_frame
	reset_counter()
	var rows := []
	var last := Time.get_ticks_usec()
	for i in 400:
		await process_frame
		var now := Time.get_ticks_usec()
		rows.append({"dt": (now - last) / 1000.0, "phys": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0})
		last = now
	var s := stats(rows)
	print("    %-22s %4.1f m: %s  errors %d warnings %d" % [label, player.cam.global_position.distance_to(head()), fmt(s), counter.errors, counter.warnings])
	print_errors()
	player.flying = false
	return s


func run():
	OS.add_logger(counter)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 60:
		await process_frame
	player = game.get_node("Player")
	mlody = game.get_node("Mlody")
	game.get_node("Gallery").visits.queue_free()      # or he may leave for the gallery half-way
	var ok := true

	print("\n== standing, colliders as built now ==")
	var far_s := await stand("30 m out on the street", mlody.to_global(Vector3(1.85, 1.65, 31.0)))
	var near_s := await stand("at the yard gate", mlody.to_global(Vector3(1.85, 1.65, 4.9)))
	ok = ok and near_s.p95 < far_s.p95 * 1.5 + 2.0 and near_s.max < 50.0

	print("\n== walking up to Młody, colliders as built now (after the fix) ==")
	var after := []
	for lane in LANES:
		after.append(await walk(lane))
	print("\n== walking up to Młody, old trimesh colliders on %d dense panels (before the fix) ==" % await restore_trimesh())
	var before := []
	for lane in LANES:
		before.append(await walk(lane))

	print("\n== summary: worst lane at the gate, Młody 2-6 m away ==")
	var worst := func(list: Array, key: String) -> float:
		return list.map(func(r): return r.near.get(key, 0.0)).max()
	var far_max := func(list: Array) -> float:
		return list.map(func(r): return r.far.get("max", 0.0)).max()
	print("  before: frame max %7.2f ms, frames >33 ms %3d, physics step max %6.2f ms" % [
		worst.call(before, "max"), before.map(func(r): return r.near.get("slow", 0)).reduce(func(a, b): return a + b, 0), worst.call(before, "phys_max")])
	print("  after:  frame max %7.2f ms, frames >33 ms %3d, physics step max %6.2f ms" % [
		worst.call(after, "max"), after.map(func(r): return r.near.get("slow", 0)).reduce(func(a, b): return a + b, 0), worst.call(after, "phys_max")])
	print("  (street, same walks: before max %.2f ms, after max %.2f ms)" % [far_max.call(before), far_max.call(after)])
	for r in after:
		ok = ok and not r.near.is_empty() and r.near.max < 50.0 and r.near.slow == 0 and r.errors == 0
	print("Młody perf check passed: ", ok)
	OS.remove_logger(counter)
	game.queue_free()
	await create_timer(.3).timeout
	quit(0 if ok else 1)
