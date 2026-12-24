## A jar of mayonnaise thrown at night. Where it breaks, the hunters that smell it (spiders.gd, bait_for) leave
## whatever they were doing and lick it up for LIFE seconds. Meanwhile they can be hit with the plank.
extends Node3D

const LIFE := 12.0
const SMELL := 22.0                                   # metres
const EATERS := 3
const Things = preload("res://story/items.gd")
const SLURPS := [preload("res://audio/slime_1.wav"), preload("res://audio/slime_2.wav"), preload("res://audio/slime_3.wav")]

var velocity := Vector3.ZERO
var broken := false
var left := LIFE
var fallen := 0.0
var slurp_left := 0.0
var eaten := false                                    # someone is at it now; spider.gd sets it each frame
var jar: Node3D
var crash := AudioStreamPlayer3D.new()
var sound := AudioStreamPlayer3D.new()


func _ready() -> void:
	jar = Things.model("majonez")
	add_child(jar)
	for player: AudioStreamPlayer3D in [crash, sound]:
		player.bus = &"SFX"
		player.unit_size = 4.0
		player.max_distance = 40.0
		add_child(player)
	crash.stream = preload("res://ui/bag/brzek.wav")
	crash.pitch_scale = 0.8


func throw(from: Vector3, speed: Vector3) -> void:
	global_position = from
	velocity = speed


func _physics_process(dt: float) -> void:
	if broken:
		return
	fallen += dt
	velocity.y -= 9.8 * dt
	var next := global_position + velocity * dt
	var hit := _ray(global_position, next)
	jar.rotation += Vector3(7.0, 1.0, 3.0) * dt
	if hit.is_empty():
		global_position = next
		if fallen > 6.0:
			queue_free()                              # over the edge of the world
		return
	# Off a wall it slides down: they eat from the ground.
	if hit.normal.y < 0.6:
		var foot: Vector3 = hit.position + hit.normal * 0.35
		hit = _ray(foot, foot + Vector3.DOWN * 12.0)
		if hit.is_empty():
			queue_free()
			return
	_break(hit.position, hit.normal)


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))


func _break(at: Vector3, normal: Vector3) -> void:
	broken = true
	jar.queue_free()
	var side := normal.cross(Vector3.FORWARD).normalized()
	global_transform = Transform3D(Basis(side, normal, side.cross(normal)), at)
	add_child(Things.model("plama"))
	add_to_group("baits")
	crash.play()
	sound.stream = SLURPS[0]
	sound.play()


func smells() -> bool:
	return broken and left > 0.0


func _process(dt: float) -> void:
	if not broken:
		return
	left -= dt
	slurp_left -= dt
	if smells() and eaten and slurp_left <= 0.0:
		slurp_left = randf_range(0.5, 1.1)
		sound.stream = SLURPS.pick_random()
		sound.pitch_scale = randf_range(0.6, 0.85)
		sound.play()
	eaten = false
	if left < -40.0:
		queue_free()
