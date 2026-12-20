## Reuse the villagers' own walk cycles. Their models have two different forward axes.
extends RefCounted

var npc: Node3D
var positive_z: bool
var knees: Array[Node3D] = []
var phase := 0.0
var time := 0.0


func _init(person: Node3D) -> void:
	npc = person
	positive_z = npc.name in [&"Krzychu", &"Mlody", &"Ewonka"]
	match npc.name:
		&"Ewonka":
			npc.cigarette.hide()
			npc.exhale.emitting = false
			npc._pose(0.0)
		&"Halinka":
			for key in ["knee_r", "knee_l"]:
				knees.append(npc.model.find_child(key, true, false))


func yaw(direction: Vector3) -> float:
	return atan2(direction.x, direction.z) + (0.0 if positive_z else PI)


func pose(dt: float, distance: float) -> void:
	time += dt
	var moving := distance > 0.0
	match npc.name:
		&"Mlody":
			npc.elapsed += dt
			npc.walk_dist += distance
			npc._apply_pose(dt, "walk" if moving else "talk")
		&"Halinka":
			npc.clock += dt
			npc._animate(dt, npc.to_global(Vector3(0, 1.53, -1.5)))
			phase = fmod(phase + distance * TAU / 0.86, TAU)
			for i in knees.size():
				var swing := sin(phase + i * PI) if moving else 0.0
				knees[i].rotation.x = lerpf(knees[i].rotation.x, swing * 0.32, minf(dt * 25.0, 1.0))
			npc.model.position.y = -0.015 * sin(phase) ** 2 if moving else 0.0
		&"Ewonka", &"Krzychu":
			if moving:
				npc._step(distance)
			else:
				npc._settle(dt)
			npc.head.rotation.y = 0.04 * sin(time * 0.73)
			npc.head.rotation.x = 0.05 + 0.06 * sin(time * 0.62)
			if npc.name == &"Krzychu":
				var swing: float = sin(npc.gait) * 0.27 if moving else 0.0
				npc.arm.rotation.x = -0.17 + swing
				npc.other_arm.rotation.x = -swing
				npc.chest.rotation.z = 0.02 * sin(time * 1.4)
		&"Marysia", &"Stasiu", &"Walker":
			npc.elapsed += dt
			if not moving:
				npc._settle(dt)
			elif npc.name == &"Marysia":
				npc._animate_walk(distance, distance / dt)
			else:
				npc._animate_walk(distance)
			var head: Node3D = npc.parts["head"]
			head.rotation.y = 0.09 * sin(time * 0.65)
			head.rotation.x = -0.04 + 0.06 * sin(time * 0.55)


func restore() -> void:
	pose(0.25, 0.0)
	if npc.name == &"Ewonka":
		npc.cigarette.show()
	elif npc.name == &"Mlody":
		npc.pose_ready = false
		npc._apply_pose(0.0)
