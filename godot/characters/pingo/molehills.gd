## Molehills on the pitch by the gallery, and the holes Pingo makes of them (characters/marysia/dog_walk.gd).
## Every place is a disc shaped by molehill.gdshader and a cloud of clods: some lie at the foot of the heap, the rest
## are thrown out by his paws, fly and stay where they fall.
extends Node3D

const PLACES := [Vector2(229.6, -0.9), Vector2(231.9, -2.9), Vector2(222.4, -1.4), Vector2(220.4, -4.2), Vector2(227.3, -3.6),
	Vector2(231.2, -5.4), Vector2(237.4, -4.6), Vector2(241.3, -3.9), Vector2(239.4, -7.6), Vector2(218.6, -7.4)]
const FRESH := [4, 6, 9]                         # not there yet: the mole throws them up while Pingo digs elsewhere
const FOOT := 70                                 # clods lying round a heap from the beginning
const CLODS := 800

var hills: Array[Dictionary] = []                # at, node, clods, dug, risen, used, flying
var shader := ShaderMaterial.new()


func _ready() -> void:
	shader.shader = preload("res://characters/pingo/molehill.gdshader")
	var disc := _disc()
	var clod := _clod()
	var earth := StandardMaterial3D.new()
	earth.albedo_color = Color(0.052, 0.034, 0.022).linear_to_srgb()
	earth.roughness = 1.0
	earth.metallic_specular = 0.08
	clod.surface_set_material(0, earth)
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 41
	for i in PLACES.size():
		var node := MeshInstance3D.new()
		node.name = "Kretowisko%d" % i
		node.mesh = disc
		node.material_override = shader
		node.visibility_range_end = 90.0
		add_child(node)
		node.global_position = Vector3(PLACES[i].x, 0.0, PLACES[i].y)
		node.set_instance_shader_parameter("seed", rnd.randf() * 20.0)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = clod
		many.instance_count = CLODS
		many.visible_instance_count = 0
		many.custom_aabb = AABB(Vector3(-3.5, -0.2, -3.5), Vector3(7, 1.8, 7))
		var clods := MultiMeshInstance3D.new()
		clods.name = "Grudki"
		clods.multimesh = many
		clods.visibility_range_end = 35.0
		node.add_child(clods)
		var hill := {"at": node.global_position, "node": node, "clods": many, "dug": 0.0, "risen": 1.0, "used": 0, "flying": [], "clock": 0.0}
		hills.append(hill)
		restore(i)
		if i in FRESH:
			_grow(hill, 0.0)
	set_physics_process(false)


## Rings of points, closer together where the hole will be.
func _disc() -> ArrayMesh:
	var points := PackedVector3Array([Vector3.ZERO])
	var faces := PackedInt32Array()
	const RINGS := 26
	const ROUND := 44
	for r in RINGS:
		for s in ROUND:
			var a := TAU * (s + 0.5 * (r % 2)) / ROUND
			var far := 0.58 * pow((r + 1.0) / RINGS, 1.25)
			points.append(Vector3(cos(a) * far, 0, sin(a) * far))
	for s in ROUND:
		faces.append_array([0, 1 + s, 1 + (s + 1) % ROUND])
	for r in RINGS - 1:
		for s in ROUND:
			var a := 1 + r * ROUND + s
			var b := 1 + r * ROUND + (s + 1) % ROUND
			faces.append_array([a, a + ROUND, b, b, a + ROUND, b + ROUND])
	var normals := PackedVector3Array()
	normals.resize(points.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(-0.6, -0.06, -0.6), Vector3(1.2, 0.32, 1.2))
	return mesh


## A crumbling lump with edges, about a metre across before it is scaled.
func _clod() -> ArrayMesh:
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 7
	ball.rings = 4
	var from := ball.get_mesh_arrays()
	var points: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)                    # flat faces
	for i: int in from[Mesh.ARRAY_INDEX]:
		var p := points[i]
		var k := p.snappedf(0.01)
		tool.add_vertex(p * (0.62 + 0.62 * absf(fposmod(sin(k.x * 127.1 + k.y * 311.7 + k.z * 74.7) * 43.7, 1.0))))
	tool.generate_normals()
	return tool.commit()


func _size() -> Basis:
	var s := lerpf(0.005, 0.034, pow(randf(), 3.2))
	return Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, 0)).scaled(Vector3(s, s * randf_range(0.6, 1.0), s * randf_range(0.7, 1.2)))


func _grow(hill: Dictionary, risen: float) -> void:
	hill["risen"] = risen
	hill["node"].visible = risen > 0.0
	hill["node"].set_instance_shader_parameter("risen", risen)
	hill["clods"].visible_instance_count = int(FOOT * risen)


func _dig(hill: Dictionary, dug: float) -> void:
	hill["dug"] = dug
	hill["node"].set_instance_shader_parameter("dug", dug)


## A heap again, as if the mole had come back.
func restore(i: int) -> void:
	var hill := hills[i]
	hill["flying"].clear()
	hill["used"] = FOOT
	for k in FOOT:
		var a := randf() * TAU
		var r := randf_range(0.19, 0.36) + 0.14 * pow(randf(), 3.0)
		hill["clods"].set_instance_transform(k, Transform3D(_size(), Vector3(cos(a) * r, 0.006, sin(a) * r)))
	_dig(hill, 0.0)
	_grow(hill, 1.0)


func whole(i: int) -> bool:
	return hills[i]["dug"] == 0.0 and hills[i]["risen"] == 1.0


## The mole at work: call it every frame while the heap grows. True when it is done.
func rise(i: int, dt: float) -> bool:
	var hill := hills[i]
	hill["clock"] += dt
	var push := maxf(0.0, sin(hill["clock"] * 6.1))      # it heaves in jerks
	_grow(hill, minf(1.0, hill["risen"] + dt * 0.34 * push))
	return hill["risen"] >= 1.0


## Turns the low side of the rim to the dog. Only for a heap nobody has touched.
func face(i: int, dog: Vector3) -> void:
	var to: Vector3 = dog - hills[i]["at"]
	if hills[i]["dug"] == 0.0:
		hills[i]["node"].rotation.y = atan2(to.x, to.z)


## One stroke of a paw: the hole deepens and soil flies back between the dog's legs, `wild` times as fast and as much.
func tear(i: int, side: int, strength: float, dog: Vector3, wild := 1.0) -> void:
	var hill := hills[i]
	_dig(hill, minf(1.0, hill["dug"] + 0.0145 * strength))
	var node: Node3D = hill["node"]
	var back: Vector3 = node.global_basis.inverse() * (dog - hill["at"])
	var way := Vector2(back.x, back.z).normalized()
	for n in int(round(6.0 * strength * wild)):
		if hill["used"] >= CLODS:
			return
		var turn := way.rotated(randfn(0.0, 0.30 * wild))
		var fast := randf_range(1.1, 3.0) * wild
		hill["flying"].append({"k": hill["used"], "at": Vector3(way.x * 0.05 + 0.05 * side, 0.03, way.y * 0.05), "size": _size().scaled(Vector3.ONE * lerpf(1.0, 1.5, clampf(wild - 1.0, 0.0, 1.0))),
				"v": Vector3(turn.x * fast, randf_range(0.7, 2.1) * wild, turn.y * fast)})
		hill["used"] += 1
	hill["clods"].visible_instance_count = hill["used"]
	for f: Dictionary in hill["flying"]:
		hill["clods"].set_instance_transform(f["k"], Transform3D(f["size"], f["at"]))
	set_physics_process(true)


func _physics_process(dt: float) -> void:
	var any := false
	for hill in hills:
		var left := []
		for f: Dictionary in hill["flying"]:
			f["v"].y -= 9.8 * dt
			f["at"] += f["v"] * dt
			if f["at"].y < 0.006 and f["v"].y < 0.0:
				f["at"].y = 0.006
			else:
				left.append(f)
			hill["clods"].set_instance_transform(f["k"], Transform3D(f["size"], f["at"]))
		hill["flying"] = left
		any = any or not left.is_empty()
	set_physics_process(any)
