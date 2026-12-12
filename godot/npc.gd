## A pedestrian built from primitive meshes, with a procedural walk cycle.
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
	var skin := _mat(Color(0.80, 0.62, 0.52), 0.6)
	var jacket := _mat(Color(0.20, 0.32, 0.22))
	var jeans := _mat(Color(0.16, 0.22, 0.38))
	var shoes := _mat(Color(0.08, 0.07, 0.07), 0.5)
	var hair := _mat(Color(0.20, 0.13, 0.08))
	var shirt := _mat(Color(0.85, 0.84, 0.80))

	var body := _pivot(self, "body", Vector3.ZERO)
	var singing := AudioStreamPlayer3D.new()
	singing.name = "Singing"
	singing.stream = preload("res://audio/wierzba.wav")
	singing.position = Vector3(0, 1.68, -0.11)
	singing.volume_db = -3.0
	singing.unit_size = 4.0
	singing.max_db = 0.0
	singing.max_distance = 36.0
	singing.attenuation_filter_cutoff_hz = 4200.0
	body.add_child(singing)
	# torso, collar, neck, head, hair
	_mesh(body, _capsule(0.17, 0.66), Vector3(0, 1.26, 0), jacket, Vector3(1.15, 1.0, 0.72))
	_mesh(body, _capsule(0.155, 0.3), Vector3(0, 1.02, 0), jeans, Vector3(1.12, 1.0, 0.75))   # hips
	_mesh(body, _capsule(0.05, 0.16), Vector3(0, 1.6, 0), shirt)
	var head := SphereMesh.new(); head.radius = 0.105; head.height = 0.24
	_mesh(body, head, Vector3(0, 1.73, -0.01), skin)
	var cap := SphereMesh.new(); cap.radius = 0.112; cap.height = 0.12; cap.is_hemisphere = true
	_mesh(body, cap, Vector3(0, 1.755, 0.012), hair, Vector3(1.0, 1.0, 1.06))
	var nose := BoxMesh.new(); nose.size = Vector3(0.025, 0.04, 0.03)
	_mesh(body, nose, Vector3(0, 1.72, -0.115), skin)
	# legs: hip -> thigh -> knee -> shin -> foot (forward is -Z)
	for side: int in [-1, 1]:
		var s := "l" if side < 0 else "r"
		var hip := _pivot(body, "hip_" + s, Vector3(0.095 * side, 0.95, 0))
		_mesh(hip, _capsule(0.075, 0.48), Vector3(0, -0.23, 0), jeans)
		var knee := _pivot(hip, "knee_" + s, Vector3(0, -0.45, 0))
		_mesh(knee, _capsule(0.062, 0.46), Vector3(0, -0.22, 0), jeans)
		var foot := BoxMesh.new(); foot.size = Vector3(0.1, 0.07, 0.25)
		_mesh(knee, foot, Vector3(0, -0.465, -0.05), shoes)
		# arms: shoulder -> upper arm -> elbow -> forearm -> hand
		var sh := _pivot(body, "shoulder_" + s, Vector3(0.215 * side, 1.5, 0))
		_mesh(sh, _capsule(0.052, 0.32), Vector3(0, -0.15, 0), jacket)
		var el := _pivot(sh, "elbow_" + s, Vector3(0, -0.29, 0))
		_mesh(el, _capsule(0.045, 0.28), Vector3(0, -0.13, 0), jacket)
		var hand := SphereMesh.new(); hand.radius = 0.045; hand.height = 0.1
		_mesh(el, hand, Vector3(0, -0.3, 0), skin)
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
