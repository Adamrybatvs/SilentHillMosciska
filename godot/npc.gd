## The pedestrian Jacek Helikopter (characters/jacek, built by build_jacek.py), with a procedural walk cycle.
## Follows `waypoints` (Godot world positions, y ignored) in a loop and keeps its feet on
## whatever collision surface is below (ray on layer 1).
extends Node3D

const SPEED := 1.3          # m/s
const STRIDE := 1.45        # metres per full step cycle (left + right)
const TURN := 3.0           # rad/s

var waypoints: Array = []
var target := 0
var phase := 0.0
var parts := {}


func _mat(c: Color, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scl
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 16
	c.rings = 6
	return c


func _pivot(parent: Node3D, name_: String, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = name_
	p.position = pos
	parent.add_child(p)
	parts[name_] = p
	return p


func _ready() -> void:
	# Jacek Helikopter: model from build_jacek.py, face from a frame of the video
	var model: Node3D = preload("res://characters/jacek/jacek.glb").instantiate()
	model.name = "body"                                    # keeps the path body/Singing
	add_child(model)
	var face := ShaderMaterial.new()
	face.shader = preload("res://characters/jacek/face.gdshader")
	face.set_shader_parameter("portrait", preload("res://characters/jacek/portrait.png"))
	for mesh_node in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh_node.mesh.get_surface_count():
			var source: Material = mesh_node.mesh.surface_get_material(i)
			if source and source.resource_name == "Face":
				mesh_node.set_surface_override_material(i, face)
	# joints the walk cycle swings; "body" is the whole figure (bob and sway)
	parts["body"] = model.find_child("JacekModel", true, false)
	for side: String in ["l", "r"]:
		for joint: String in ["hip_", "knee_", "shoulder_", "elbow_"]:
			parts[joint + side] = model.find_child(joint + side, true, false)
	var body: Node3D = parts["body"]

	var singing := AudioStreamPlayer3D.new()
	singing.name = "Singing"
	singing.stream = preload("res://audio/wierzba.wav")
	singing.position = Vector3(0, 1.68, -0.11)
	singing.volume_db = -3.0
	singing.unit_size = 4.0
	singing.max_db = 0.0
	singing.max_distance = 36.0
	singing.attenuation_filter_cutoff_hz = 4200.0
	model.add_child(singing)
	if waypoints.size() > 0:
		global_position = waypoints[0]
		target = 1 % waypoints.size()
	singing.play()


func _ground_y(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.0, 0), p - Vector3(0, 3.0, 0), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else p.y


func _physics_process(dt: float) -> void:
	if waypoints.size() < 2:
		return
	var goal: Vector3 = waypoints[target]
	var flat := Vector3(goal.x - global_position.x, 0, goal.z - global_position.z)
	if flat.length() < 0.35:
		target = (target + 1) % waypoints.size()
		return
	# turn towards the goal, walk along the current heading
	var want := atan2(-flat.x, -flat.z)
	var diff := wrapf(want - rotation.y, -PI, PI)
	rotation.y += clampf(diff, -TURN * dt, TURN * dt)
	var speed := SPEED * clampf(1.0 - absf(diff) / PI, 0.35, 1.0)
	var fwd := -global_basis.z
	var p := global_position + Vector3(fwd.x, 0, fwd.z).normalized() * speed * dt
	p.y = lerpf(global_position.y, _ground_y(p), clampf(dt * 12.0, 0.0, 1.0))
	global_position = p
	_animate(speed * dt)


func _animate(dist: float) -> void:
	phase = fmod(phase + dist / STRIDE * TAU, TAU)
	var s := sin(phase)
	var c := cos(phase)
	for side: int in [-1, 1]:
		var k := "l" if side < 0 else "r"
		var ls: float = s * side                     # this leg's swing (+ = forward)
		var lc: float = c * side
		parts["hip_" + k].rotation.x = 0.42 * ls
		parts["knee_" + k].rotation.x = -(0.08 + 0.75 * maxf(0.0, lc) * maxf(0.0, -ls + 0.4))
		parts["shoulder_" + k].rotation.x = -0.38 * ls
		parts["shoulder_" + k].rotation.z = 0.06 * side
		parts["elbow_" + k].rotation.x = 0.25 + 0.2 * maxf(0.0, -ls)
	var body: Node3D = parts["body"]
	body.position.y = 0.025 * absf(c) - 0.012
	body.rotation.z = 0.025 * s
	body.rotation.y = 0.05 * s
