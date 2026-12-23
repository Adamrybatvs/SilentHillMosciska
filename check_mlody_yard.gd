# Młody, his shovel and the dog keep out of the privet hedge and the house wall while they move about.
# Godot_console --path godot --headless --fixed-fps 30 --script ../check_mlody_yard.gd -- --no-story
extends SceneTree

const SECONDS := 150.0                 # game time; Młody's whole round takes about 50 s

var cloud := {}                        # Mesh -> its outermost points in 26 directions


func _initialize() -> void:
	run.call_deferred()


func outer(mesh: Mesh) -> PackedVector3Array:
	if not cloud.has(mesh):
		var all := PackedVector3Array()
		for s in mesh.get_surface_count():
			all.append_array(mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
		var points := PackedVector3Array()
		for x in [-1, 0, 1]:
			for y in [-1, 0, 1]:
				for z in [-1, 0, 1]:
					var best := -INF
					var at := Vector3.ZERO
					for v in all:
						if v.dot(Vector3(x, y, z)) > best:
							best = v.dot(Vector3(x, y, z))
							at = v
					points.append(at)
		cloud[mesh] = points
	return cloud[mesh]


## Smallest and largest world x of everything visible under `node`, below 2 m.
func span(node: Node3D) -> Vector2:
	var r := Vector2(INF, -INF)
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh and mi.is_visible_in_tree():
			for v in outer(mi.mesh):
				var p := mi.global_transform * v
				if p.y < 2.0:
					r = Vector2(minf(r.x, p.x), maxf(r.y, p.x))
	return r


func run() -> void:
	var game := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	for i in 5:
		await physics_frame
	var mlody: Node3D = game.get_node("Mlody")
	var dog: Node3D = game.get_node("Brutus")
	var hedge := INF
	for mi: MeshInstance3D in game.find_children("Żywopłot przy bramie*", "MeshInstance3D", true, false):
		for v in outer(mi.mesh):
			hedge = minf(hedge, (mi.global_transform * v).x)
	var wall := -INF
	for mi: MeshInstance3D in game.find_children("Bliźniak | część*", "MeshInstance3D", true, false):
		for v in outer(mi.mesh):
			wall = maxf(wall, (mi.global_transform * v).x)
	print("house wall x %.2f, hedge from x %.2f, clear drive %.2f m" % [wall, hedge, hedge - wall])
	var player: Node3D = game.get_node("Player")
	var worst := {"Mlody": Vector2(INF, INF), "Brutus": Vector2(INF, INF)}
	var acts := {}
	var t := 0.0
	var step := 0
	while t < SECONDS:
		# half of the time by the gate, where the dog comes to greet, half across the road
		player.global_position = mlody.to_global(Vector3(1.2, 0.05, 9.6 if fmod(t, 30.0) < 15.0 else 16.0))
		for i in 4:
			await physics_frame
			t += 1.0 / 60.0
		step += 1
		acts[String(mlody.get("act")) if mlody.get("act") != null else String(mlody.get("state"))] = true
		for who: Node3D in [mlody.get("actor"), dog]:
			var s := span(who)
			var key := "Brutus" if who == dog else "Mlody"
			worst[key] = Vector2(minf(worst[key].x, s.x - wall), minf(worst[key].y, hedge - s.y))
	print("%d samples over %.0f s, acts %s" % [step, t, acts.keys()])
	var ok := wall > -INF and hedge < INF
	for key in worst:
		print("%s: nearest to the wall %.2f m, to the hedge %.2f m" % [key, worst[key].x, worst[key].y])
		ok = ok and worst[key].x > 0.0 and worst[key].y > 0.0
	print("Yard check passed: ", ok)
	quit(0 if ok else 1)
