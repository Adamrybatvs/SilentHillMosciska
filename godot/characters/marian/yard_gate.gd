## The wicket in the brown gate beside the brick house. street.glb has the gate in one piece ("Gate", shut);
## at the start the triangles of the wicket are moved to a leaf on hinges and the collision is split, without
## touching the Blender files. outing.gd swings the leaf with set_open(). From inside the yard it opens by
## itself, so that nobody who slips in behind Marian is locked up.
extends Node3D

const HINGE := Vector3(7.475, 0.0, 2.85)
const LEAF_X := Vector2(7.49, 8.43)              # the leaf between the hinge post and the big leaf
const LEAF_Y := Vector2(0.155, 2.112)
const OPEN_ANGLE := 1.62                         # radians, into the yard
const GRIP := Vector3(0.775, 1.06, -0.085)       # a hand on the handle inside, from the hinge

var leaf: Node3D
var solid: CollisionShape3D
var latch: AudioStreamPlayer3D
var creak: AudioStreamPlayer3D
var open := 0.0
var held := false                                # outing.gd has it: shut, open or left open
var ready_to_use := false


func build(main: Node3D) -> void:
	name = "YardGate"
	var gate := main.find_child("Gate", true, false) as MeshInstance3D
	if gate == null:
		push_warning("YardGate: mesh Gate not found")
		return
	leaf = Node3D.new()
	leaf.name = "Wicket"
	add_child(leaf)
	leaf.global_position = HINGE
	for mi: MeshInstance3D in [gate, main.find_child("Odpryski emalii", true, false)]:
		if mi:
			_take(mi)
	for part in [[Vector3(6.99, 0.0, 2.74), Vector3(7.49, 2.19, 2.93)], [Vector3(8.435, 0.0, 2.74), Vector3(10.9, 2.19, 2.93)]]:
		_block(self, part[0], part[1], StaticBody3D.new())
	solid = _block(leaf, HINGE + Vector3(0.015, LEAF_Y.x, -0.04), HINGE + Vector3(0.955, LEAF_Y.y, 0.04), AnimatableBody3D.new())
	latch = _sound(preload("res://audio/steps/wood_4.wav"), 1.35)
	creak = _sound(preload("res://audio/steps/wood_2.wav"), 0.55)
	ready_to_use = true


## Moves the wicket's triangles of `mi` to the leaf.
func _take(mi: MeshInstance3D) -> void:
	var xf := mi.global_transform
	var old := mi.mesh as ArrayMesh
	var mesh := ArrayMesh.new()
	var active := []
	for s in old.get_surface_count():
		var arrays := old.surface_get_arrays(s)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var mine := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			if _is_leaf(xf * v[idx[t]], xf * v[idx[t + 1]], xf * v[idx[t + 2]]):
				mine.append_array([idx[t], idx[t + 1], idx[t + 2]])
		if mine.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = mine
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, old.surface_get_material(s))
		active.append(mi.get_active_material(s))
	if active.is_empty():
		return
	var copy := MeshInstance3D.new()
	copy.name = "Leaf" if mi.name == "Gate" else "LeafFlakes"
	copy.mesh = mesh
	copy.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	copy.cast_shadow = mi.cast_shadow
	leaf.add_child(copy)
	copy.global_transform = xf
	for i in active.size():
		copy.set_surface_override_material(i, active[i])
	StreetMaterials.cut_mesh(mi, func(_n: String, a: Vector3, b: Vector3, c: Vector3) -> bool: return _is_leaf(a, b, c), false)


static func _is_leaf(a: Vector3, b: Vector3, c: Vector3) -> bool:
	var m := (a + b + c) / 3.0
	if m.x <= LEAF_X.x + 0.004 or m.x >= LEAF_X.y:
		return m.x > LEAF_X.x - 0.004 and m.x < LEAF_X.y and [a, b, c].all(func(p: Vector3) -> bool:
				return p.y > LEAF_Y.x and p.y < LEAF_Y.y)
	return m.y > LEAF_Y.x and m.y < LEAF_Y.y


func _block(parent: Node3D, a: Vector3, b: Vector3, body: PhysicsBody3D) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = b - a
	shape.shape = box
	body.add_child(shape)
	body.set_meta("footstep_kind", "wood")
	parent.add_child(body)
	body.global_position = (a + b) / 2.0
	return shape


func _sound(stream: AudioStream, pitch: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.pitch_scale = pitch
	p.bus = &"SFX"
	p.unit_size = 3.0
	p.max_distance = 28.0
	leaf.add_child(p)
	p.position = GRIP
	return p


## 0 = shut, 1 = wide open. The leaf is solid only when shut: it must not push or trap anybody.
func set_open(f: float) -> void:
	f = clampf(f, 0.0, 1.0)
	if (open == 0.0) != (f == 0.0):
		latch.play()
		if f > 0.0:
			creak.play(0.0)
	open = f
	leaf.rotation.y = OPEN_ANGLE * f
	solid.disabled = f > 0.0


func grip() -> Vector3:
	return leaf.to_global(GRIP)


func _physics_process(dt: float) -> void:
	if not ready_to_use or held:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var p := camera.global_position
	var inside := p.y < 2.6 and p.x > 6.9 and p.x < 10.9 and p.z < 3.6 and p.z > (1.0 if open == 0.0 else -0.2)
	if open == 0.0 and (not inside or p.z > 2.75):
		return
	set_open(move_toward(open, 1.0 if inside else 0.0, dt / 1.1))
