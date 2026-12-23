# Checks Krzychu's yard routine: every path edge is walkable, every spot reaches every other,
# a walk in the yard and the trip to Ewonka's fence finish on the spot, and takes pictures.
# Run: Godot_console --path godot --script ../check_krzychu_yard.gd -- --shots=
extends SceneTree

var game: Node
var cam: Camera3D
var out := ""


func _initialize():
	run.call_deferred()


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/krzychu_" + name + ".png")


func look(from: Vector3, at: Vector3, fov := 50.0) -> void:
	cam.global_position = from
	cam.look_at(at)
	cam.fov = fov


func walk_to(k, target: String, limit: float) -> bool:
	look(Vector3(0, 60, 300), Vector3(0, 0, 0))          # out of his way, or he stops for the camera
	k._go(target)
	var t := 0.0
	while not (k.state == "stand" and k.at == target) and t < limit:
		await physics_frame
		t += 1.0 / 60.0 * Engine.time_scale
	var spot: Vector2 = k.SPOTS[target][0]
	var off := Vector2(k.global_position.x, k.global_position.z).distance_to(spot)
	print("walk to %s: %.0f s game time, %.2f m off the spot, state %s" % [target, t, off, k.state])
	return k.state == "stand" and off < 0.05


func run():
	out = ProjectSettings.globalize_path("res://../out/godot")
	DirAccess.make_dir_recursive_absolute(out)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 5:
		await physics_frame
	var k = game.get_node("Krzychu")
	cam = Camera3D.new()
	game.add_child(cam)
	cam.current = true
	var space = game.get_world_3d().direct_space_state

	# 1. every edge: ground steps and obstacles at knee and chest height
	var problems := 0
	for e in k.EDGES:
		var a2: Vector2 = k._point(e[0])
		var b2: Vector2 = k._point(e[1])
		var n := int(ceil(a2.distance_to(b2) / 0.25))
		var prev_y := 0.0
		for i in n + 1:
			var p2 := a2.lerp(b2, float(i) / n)
			var q := PhysicsRayQueryParameters3D.create(Vector3(p2.x, prev_y + 1.1, p2.y), Vector3(p2.x, prev_y - 1.9, p2.y), 1)
			q.exclude = [k.get_rid(), game.get_node("Stasiu").get_rid()]   # NPCs move; only walls and cars count
			var hit = space.intersect_ray(q)
			var y: float = hit.position.y if hit else prev_y
			if i > 0 and absf(y - prev_y) > 0.26:
				print("STEP %.2f m at (%.2f, %.2f) on %s-%s" % [y - prev_y, p2.x, p2.y, e[0], e[1]])
				problems += 1
			prev_y = y
			if i < n:
				var c2 := a2.lerp(b2, float(i + 1) / n)
				for h in [0.45, 1.2]:
					# the weave takes him up to 0.28 m to the sides, so check three lanes
					var d := (b2 - a2).normalized().orthogonal() * 0.3
					for side in [-1.0, 0.0, 1.0]:
						var o: Vector2 = d * side
						var r := PhysicsRayQueryParameters3D.create(Vector3(p2.x + o.x, y + h, p2.y + o.y), Vector3(c2.x + o.x, y + h, c2.y + o.y), 1)
						r.exclude = [k.get_rid(), game.get_node("Stasiu").get_rid()]
						var w = space.intersect_ray(r)
						if w and w.collider.name not in ["Collision"]:
							print("BLOCKED %s-%s at (%.2f, %.2f, %.2f) by %s" % [e[0], e[1], w.position.x, w.position.y, w.position.z, w.collider.name])
							problems += 1
	for a in k.SPOTS:
		for b in k.SPOTS:
			if a != b and k._route(a, b).is_empty():
				print("NO ROUTE ", a, " -> ", b)
				problems += 1
	print("route problems: ", problems)

	# 2. pictures in the yard: from the road like the user's screenshot, and close
	k.global_position = Vector3(-110.3, 0.0, -6.4)
	k.rotation.y = 0.6
	k.at = "corner"
	for i in 3:
		await physics_frame
	look(Vector3(-104.5, 1.7, 10.5), Vector3(-108.0, 1.2, -9.0), 60.0)
	await shot("yard")
	look(k.global_position + Vector3(1.6, 1.55, 2.2), k.global_position + Vector3(0, 1.1, 0), 45.0)
	await shot("corner")

	# 3. walks: round the parked car to the workshop gates, then to Ewonka's and back to the corner
	Engine.time_scale = 6.0
	var ok := problems == 0
	ok = await walk_to(k, "gates", 200.0) and ok
	look(k.global_position + Vector3(2.4, 1.6, 1.6), k.global_position + Vector3(0, 1.0, 0), 50.0)
	await shot("gates")
	ok = await walk_to(k, "ewonka", 400.0) and ok
	look(k.global_position + Vector3(0.3, 1.5, 3.0), k.global_position + Vector3(0, 1.0, 0), 50.0)
	await shot("ewonka")
	ok = await walk_to(k, "corner", 400.0) and ok
	Engine.time_scale = 1.0

	# 4. the player stops him on the way
	look(Vector3(0, 60, 300), Vector3.ZERO)
	k._go("barn")
	for i in 90:
		await physics_frame
	var here: Vector3 = k.global_position
	look(here + Vector3(1.5, 1.6, 1.5), here)
	for i in 30:
		await physics_frame
	var stopped: bool = k.state == "stopped"
	print("stopped by the player: ", stopped)
	ok = ok and stopped
	print("Krzychu yard check passed: ", ok)
	game.queue_free()
	await create_timer(.3).timeout
	quit(0 if ok else 1)
