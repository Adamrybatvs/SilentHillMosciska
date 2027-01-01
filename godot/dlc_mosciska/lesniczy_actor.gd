extends Node3D

var skeleton: Skeleton3D
var head_yaw := 0.0
var head_pitch := 0.0

func _ready() -> void:
	var scene := load("res://dlc_mosciska/lesniczy.scn") as PackedScene
	if scene == null:
		push_error("Nie można wczytać modelu leśniczego.")
		return
	var model := scene.instantiate() as Node3D
	add_child(model)
	skeleton = model.get_node("Skeleton") as Skeleton3D

func pose(seated: float, walking: float, phase: float, glance: float) -> void:
	if skeleton == null:
		return
	var swing := sin(phase) * walking
	var lift := absf(cos(phase)) * walking
	skeleton.set_bone_pose_position(0, Vector3(0, 0.94 - 0.24 * seated - 0.022 * lift, 0))
	_rotate(0, Vector3.UP, 0.0)
	_rotate(1, Vector3.RIGHT, 0.13 * seated + 0.06 * walking)
	_rotate(2, Vector3.UP, glance)
	_rotate(3, Vector3.RIGHT, -1.25 * seated + 0.52 * swing)
	_rotate(4, Vector3.RIGHT, 1.48 * seated + 0.20 * walking * maxf(0.0, -cos(phase)))
	_rotate(5, Vector3.RIGHT, -0.23 * seated)
	_rotate(6, Vector3.RIGHT, -1.25 * seated - 0.52 * swing)
	_rotate(7, Vector3.RIGHT, 1.48 * seated + 0.20 * walking * maxf(0.0, cos(phase)))
	_rotate(8, Vector3.RIGHT, -0.23 * seated)
	_rotate(9, Vector3.RIGHT, 0.3 * seated - 0.40 * swing)
	_rotate(10, Vector3.RIGHT, 0.16 * seated)
	_rotate(11, Vector3.RIGHT, 0.3 * seated + 0.40 * swing)
	_rotate(12, Vector3.RIGHT, 0.16 * seated)

func _rotate(bone: int, axis: Vector3, angle: float) -> void:
	skeleton.set_bone_pose_rotation(bone, Quaternion(axis, angle))

func watch(target: Vector3, delta: float) -> void:
	if skeleton == null:
		return
	var direction := to_local(target) - Vector3(0, 1.65, 0)
	var yaw := clampf(atan2(direction.x, direction.z), -1.25, 1.25)
	var pitch := clampf(-atan2(direction.y, Vector2(direction.x, direction.z).length()), -0.42, 0.42)
	var blend := 1.0 - exp(-5.0 * delta)
	head_yaw = lerpf(head_yaw, yaw, blend)
	head_pitch = lerpf(head_pitch, pitch, blend)
	skeleton.set_bone_pose_rotation(2, Quaternion(Vector3.UP, head_yaw) * Quaternion(Vector3.RIGHT, head_pitch))
