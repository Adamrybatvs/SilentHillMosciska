# Checks Marysia's route and takes pictures of her.
# Run: Godot_console --path godot --script ../check_marysia.gd -- --shots=
extends SceneTree

var game: Node
var cam: Camera3D
var out := ""


func _initialize():
	run.call_deferred()


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/marysia_" + name + ".png")


func look(from: Vector3, at: Vector3, fov := 50.0) -> void:
	cam.global_position = from
	cam.look_at(at)
	cam.fov = fov


func run():
	out = ProjectSettings.globalize_path("res://../out/godot")
	DirAccess.make_dir_recursive_absolute(out)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 5:
		await physics_frame
	var m = game.get_node("Marysia")
	cam = Camera3D.new()
	game.add_child(cam)
	cam.current = true
	var space = game.get_world_3d().direct_space_state

	# 1. route: obstacles between waypoints (rays at knee and chest height) and ground steps
	var route: Array[Vector3] = [m.INSIDE, m.DOORWAY, m.LANDING]
	for p in m.OUT_PATH:
		route.append(p)
	route.append(m.SHOP_DOOR)
	var problems := 0
	var prev_y := 0.69
	for i in route.size() - 1:
		var a: Vector3 = route[i]
		var b: Vector3 = route[i + 1]
		var n := int(ceil(Vector2(b.x - a.x, b.z - a.z).length() / 0.25))
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, prev_y + 1.1, p.z), Vector3(p.x, prev_y - 1.9, p.z), 1)
			var hit = space.intersect_ray(q)
			var y: float = hit.position.y if hit else prev_y
			if absf(y - prev_y) > 0.26:
				print("STEP %.2f m at (%.2f, %.2f) segment %d" % [y - prev_y, p.x, p.z, i])
				problems += 1
			prev_y = y
			if k < n:
				var c := a.lerp(b, float(k + 1) / n)
				for h in [0.45, 1.2]:
					var r := PhysicsRayQueryParameters3D.create(Vector3(p.x, y + h, p.z), Vector3(c.x, y + h, c.z), 1)
					var w = space.intersect_ray(r)
					if w and w.collider.name not in ["Door_col", "Collision"]:   # Ewonka's door, other NPCs
						print("BLOCKED segment %d at (%.2f, %.2f, %.2f) by %s" % [i, w.position.x, w.position.y, w.position.z, w.collider.name])
						problems += 1
	print("route problems: ", problems)

	# 2. portraits: front, face, three-quarter back
	m.frozen = true
	m.global_position = Vector3(-20.0, 0.0, 7.45)
	m.global_position.y = m._ground_y(m.global_position)
	m.rotation.y = -PI / 2                      # facing +X
	for i in 3:
		await physics_frame
	var base: Vector3 = m.global_position
	look(base + Vector3(3.2, 1.0, 0.4), base + Vector3(0, 0.85, 0), 45.0)
	await shot("front")
	look(base + Vector3(0.75, 1.5, 0.1), base + Vector3(0, 1.5, 0), 35.0)
	await shot("face")
	look(base + Vector3(-2.2, 1.4, -1.8), base + Vector3(0, 1.0, 0), 45.0)
	await shot("back")

	# 3. walking: let her go west for a few seconds and watch from the side
	look(base + Vector3(0, 1.4, 5), base + Vector3(0, 1, 0))
	m.rotation.y = m.SHOP_YAW
	m.frozen = false
	m.path.assign([Vector3(-40, 0, 7.6), m.SHOP_DOOR])
	m._set_state("to_shop")
	await create_timer(2.5).timeout
	var wp: Vector3 = m.global_position
	look(wp + Vector3(-0.5, 1.3, 3.5), wp + Vector3(-0.5, 0.9, 0), 45.0)
	await shot("walk")
	print("walked to x=%.2f (from -20), state=%s, voice=%s" % [wp.x, m.state, m.voice.playing])

	var brisk: bool = absf(wp.x + 24.0) < 0.2 and m.state == "to_shop"

	# 4. Reach the counter without a jar.
	m.global_position = m.SHOP_DOOR + Vector3(4.0, 0, 0)
	m.global_position.y = m._ground_y(m.global_position)
	m.path.assign([m.SHOP_DOOR])
	m._set_state("to_shop")
	for i in 1200:
		await physics_frame
		if m.state == "in_shop":
			break
	var arrived: bool = m.state == "in_shop" and m.visible and not m.jar.visible
	print("at shop: state=%s visible=%s jar=%s" % [m.state, m.visible, m.jar.visible])
	var sp: Vector3 = m.global_position
	look(sp + Vector3(3.0, 1.4, 1.5), sp + Vector3(-1.0, 1.0, 0), 50.0)
	await shot("shop")

	# 5. the front door: from home through the door to the gate
	look(Vector3(9.0, 3.0, 14.0), Vector3(0, 1, 0))
	Engine.time_scale = 3.0
	m.global_position = Vector3(-0.2, 0.0, 4.9)
	m.path.clear()
	m._set_state("open_in")
	var seen := {}
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 14000:
		await physics_frame
		if not seen.has(m.state):
			seen[m.state] = true
			print("  door test: ", m.state, " at ", m.global_position.snapped(Vector3.ONE * 0.01), " door=%.2f" % game.get_node("FrontDoor").angle)
		if m.state == "home":
			m.wait = 0.0
			m.dog_walk.walk_next = false      # to the shop; the walk with Pingo is check_pingo.gd's
		if m.state == "leave" and not seen.has("shot_door"):
			seen["shot_door"] = true
			look(Vector3(2.6, 2.2, 9.0), Vector3(-0.2, 1.1, 3.7), 50.0)
			await shot("door")
		if m.state == "to_shop" and m.global_position.z > 6.0:
			break
	Engine.time_scale = 1.0
	print("door test end: state=%s pos=%s" % [m.state, m.global_position.snapped(Vector3.ONE * 0.01)])
	var ok: bool = brisk and arrived and problems == 0 and seen.has("enter") and seen.has("home") and seen.has("leave") and m.state == "to_shop"
	print("Marysia check passed: ", ok)
	game.queue_free()
	await create_timer(.3).timeout
	quit(0 if ok else 1)
