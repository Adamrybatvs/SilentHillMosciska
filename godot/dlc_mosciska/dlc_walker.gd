extends RefCounted

## Unified walking / running animation controller for all DLC characters.
## Drives the original rig animations of Krzychu, Stasiu, Jacek, Henas, and Dzieci Basi,
## articulated placeholder rigs (Bezimienny, Sołtys Andrzej, Janusz Rola, Horse),
## and stride bob/sway for unrigged static .glb models (Zbychu Ludka, Timi).

const LifeTerrain := preload("res://dlc_mosciska/life_terrain.gd")

var node: Node3D
var rig_type := "rigid"
var placeholder_rig := false
var parts: Dictionary = {}
var skel: Skeleton3D
var anim_player: AnimationPlayer
var anim_idle := ""
var anim_walk := ""
var anim_attack := ""
var rests: Dictionary = {}
var visual: Node3D
var base_visual_y := 0.0

var phase := 0.0
var stride := 1.25
var idle_t := 0.0

var waypoints: Array[Vector3] = []
var walk_speed := 1.65
var face_at_end := Vector3.INF
var despawn_on_end := false
var walking := false


func _init(target: Node3D) -> void:
	node = target
	idle_t = randf_range(0.0, TAU)
	_detect_rig()


func _detect_rig() -> void:
	if not is_instance_valid(node):
		return
	placeholder_rig = bool(node.get_meta("placeholder_rig", false))

	# 1. Native AnimationPlayer rigs (e.g. Pokraka Drzewa Życia: "idle-loop", "walk-loop", "attack")
	var ap := node.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null:
		var a_walk := "walk" if ap.has_animation("walk") else ("walk-loop" if ap.has_animation("walk-loop") else "")
		var a_idle := "idle" if ap.has_animation("idle") else ("idle-loop" if ap.has_animation("idle-loop") else "")
		var a_atk := "attack" if ap.has_animation("attack") else ("attack-loop" if ap.has_animation("attack-loop") else "")
		if a_walk != "" or a_atk != "":
			rig_type = "anim_player"
			anim_player = ap
			anim_walk = a_walk
			anim_idle = a_idle
			anim_attack = a_atk
			stride = 0.81
			for nm in anim_player.get_animation_list():
				var a := anim_player.get_animation(nm)
				if a != null:
					a.loop_mode = Animation.LOOP_LINEAR
			return

	# 2. Krzychu rig (Leg-1/Leg1, Knee-1/Knee1, ArmL/R, ElbowR, Chest)
	var leg_l := node.find_child("Leg-1", true, false) as Node3D
	var leg_r := node.find_child("Leg1", true, false) as Node3D
	if leg_l != null and leg_r != null:
		rig_type = "krzychu"
		stride = 1.2
		parts["hip_l"] = leg_l
		parts["hip_r"] = leg_r
		parts["knee_l"] = node.find_child("Knee-1", true, false)
		parts["knee_r"] = node.find_child("Knee1", true, false)
		parts["arm_l"] = node.find_child("ArmL", true, false)
		parts["arm_r"] = node.find_child("ArmR", true, false)
		parts["elbow_r"] = node.find_child("ElbowR", true, false)
		parts["chest"] = node.find_child("Chest", true, false)
		visual = node.get_child(0) as Node3D if node.get_child_count() > 0 else null
		if visual != null:
			base_visual_y = visual.position.y
		return

	# 2. Horse rig
	var hfl := node.find_child("horse_fl", true, false) as Node3D
	if hfl != null:
		rig_type = "horse"
		stride = 2.1
		parts["fl"] = hfl
		parts["fr"] = node.find_child("horse_fr", true, false)
		parts["bl"] = node.find_child("horse_bl", true, false)
		parts["br"] = node.find_child("horse_br", true, false)
		parts["head"] = node.find_child("horse_head", true, false)
		return

	# 3. Skeleton rigs (Henas & Dzieci Basi)
	var skels := node.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty():
		var sk := skels[0] as Skeleton3D
		if sk.find_bone("udo.L") >= 0:
			rig_type = "ritual_child"
			stride = 1.05
			skel = sk
			_cache_rests()
			return
		if sk.find_bone("hip_l") >= 0:
			rig_type = "henas"
			stride = 1.32
			skel = sk
			_cache_rests()
			return

	# 4. Jacek / Stasiu / articulated placeholders (hip_l, hip_r, knee_l, knee_r, shoulder_l/r)
	var hip_l := node.find_child("hip_l", true, false) as Node3D
	var hip_r := node.find_child("hip_r", true, false) as Node3D
	if hip_l != null and hip_r != null:
		rig_type = "jacek_stasiu"
		stride = 1.55 if node.name == "Bezimienny" else 1.15
		parts["hip_l"] = hip_l
		parts["hip_r"] = hip_r
		parts["knee_l"] = node.find_child("knee_l", true, false)
		parts["knee_r"] = node.find_child("knee_r", true, false)
		parts["shoulder_l"] = node.find_child("shoulder_l", true, false)
		parts["shoulder_r"] = node.find_child("shoulder_r", true, false)
		parts["elbow_l"] = node.find_child("elbow_l", true, false)
		parts["elbow_r"] = node.find_child("elbow_r", true, false)
		parts["body"] = node.find_child("Body", true, false)
		if parts["body"] == null:
			parts["body"] = node.find_child("JacekModel", true, false)
		if parts["body"] == null and node.get_child_count() > 0:
			parts["body"] = node.get_child(0)
		return

	# 5. Fallback rigid stride bob/sway (Zbychu Ludka, Timi)
	rig_type = "rigid"
	stride = 1.25
	for c in node.get_children():
		if c is Node3D and not (c is Label3D):
			visual = c as Node3D
			base_visual_y = visual.position.y
			break


func _cache_rests() -> void:
	rests.clear()
	if not is_instance_valid(skel):
		return
	for i in skel.get_bone_count():
		rests[String(skel.get_bone_name(i))] = {
			"index": i,
			"local": skel.get_bone_rest(i).basis.get_rotation_quaternion(),
			"frame": skel.get_bone_global_rest(i).basis.orthonormalized(),
		}


func _bend(bone: String, angles: Vector3) -> void:
	if not is_instance_valid(skel) or not rests.has(bone):
		return
	var rest: Dictionary = rests[bone]
	var frame: Basis = rest["frame"]
	var turn := frame.inverse() * Basis.from_euler(angles) * frame
	var initial: Quaternion = rest["local"]
	skel.set_bone_pose_rotation(rest["index"], initial * turn.get_rotation_quaternion())


func walk_to(pts: Array[Vector3], speed := 1.65, face_target := Vector3.INF, despawn := false) -> void:
	waypoints = pts.duplicate()
	walk_speed = maxf(speed, 0.1)
	face_at_end = face_target
	despawn_on_end = despawn
	walking = not waypoints.is_empty()


func update(delta: float) -> bool:
	if not is_instance_valid(node):
		return false
	idle_t += delta
	if walking and not waypoints.is_empty():
		var target := waypoints[0]
		var pos := node.global_position
		var diff := target - pos
		diff.y = 0.0
		var dist := diff.length()
		var step := walk_speed * delta
		if dist <= maxf(step, 0.18):
			node.global_position = Vector3(target.x, LifeTerrain.height_at(Vector2(target.x, target.z)), target.z)
			waypoints.remove_at(0)
			animate_step(dist, walk_speed > 3.2)
			if waypoints.is_empty():
				walking = false
				if despawn_on_end:
					node.queue_free()
					return false
				if face_at_end.is_finite():
					var look_p := face_at_end
					look_p.y = node.global_position.y
					if node.global_position.distance_to(look_p) > 0.1:
						node.look_at(look_p, Vector3.UP, true)
		else:
			var dir := diff / dist
			var next_p := pos + dir * step
			next_p.y = LifeTerrain.height_at(Vector2(next_p.x, next_p.z))
			node.global_position = next_p
			var want_yaw := atan2(dir.x, dir.z)
			node.rotation.y = lerp_angle(node.rotation.y, want_yaw, clampf(delta * 6.0, 0.0, 1.0))
			animate_step(step, walk_speed > 3.2)
	else:
		settle(delta)
	return true


func animate_step(dist: float, running := false) -> void:
	if not is_instance_valid(node):
		return
	var cycle_len := stride * (1.2 if running else 1.0)
	phase = fmod(phase + maxf(dist, 0.001) / cycle_len * TAU, TAU)
	var s := sin(phase)
	var c := cos(phase)
	var amp := 1.25 if running else 1.0

	match rig_type:
		"anim_player":
			if is_instance_valid(anim_player) and anim_walk != "":
				var walk_speed_scale := 2.6 if running else 1.4
				if anim_player.current_animation != anim_walk:
					anim_player.get_animation(anim_walk).loop_mode = Animation.LOOP_LINEAR
					anim_player.play(anim_walk, 0.2, walk_speed_scale)
				else:
					anim_player.speed_scale = walk_speed_scale

		"krzychu":
			for side in [["l", -1.0], ["r", 1.0]]:
				var ls: float = s * side[1]
				var hip: Node3D = parts.get("hip_" + side[0])
				var knee: Node3D = parts.get("knee_" + side[0])
				if hip != null:
					hip.rotation.x = -0.38 * ls * amp
				if knee != null:
					knee.rotation.x = 0.08 + 0.70 * maxf(0.0, c * side[1]) * maxf(0.0, -ls + 0.4)
			var arm_l: Node3D = parts.get("arm_l")
			var arm_r: Node3D = parts.get("arm_r")
			var elbow_r: Node3D = parts.get("elbow_r")
			var chest: Node3D = parts.get("chest")
			if arm_l != null:
				arm_l.rotation.x = -0.32 * s * amp
			if arm_r != null:
				arm_r.rotation.x = -0.17 + 0.32 * s * amp
			if elbow_r != null:
				elbow_r.rotation.x = -0.22
			if chest != null:
				chest.rotation.z = 0.045 * s
			if visual != null:
				visual.position.y = base_visual_y - 0.015 * absf(c)
				visual.rotation.z = 0.035 * s

		"jacek_stasiu":
			var sign_dir := -1.0 if placeholder_rig else 1.0
			for side in [["l", -1.0], ["r", 1.0]]:
				var k: String = side[0]
				var ls: float = s * side[1]
				var lc: float = c * side[1]
				var hip: Node3D = parts.get("hip_" + k)
				var knee: Node3D = parts.get("knee_" + k)
				var sh: Node3D = parts.get("shoulder_" + k)
				var el: Node3D = parts.get("elbow_" + k)
				if hip != null:
					hip.rotation.x = sign_dir * 0.42 * ls * amp
				if knee != null:
					knee.rotation.x = -sign_dir * (0.08 + 0.72 * maxf(0.0, lc) * maxf(0.0, -ls + 0.4))
				if sh != null:
					sh.rotation.x = -sign_dir * 0.38 * ls * amp
					sh.rotation.z = 0.06 * side[1]
				if el != null:
					el.rotation.x = sign_dir * (0.22 + 0.18 * maxf(0.0, -ls))
			var body: Node3D = parts.get("body")
			if body != null:
				body.position.y = 0.024 * absf(c) - 0.010
				body.rotation.z = 0.025 * s
				body.rotation.y = 0.045 * s

		"henas":
			var gait := s * amp
			_bend("hip_l", Vector3(-0.46 * gait, 0.0, 0.0))
			_bend("hip_r", Vector3(0.46 * gait, 0.0, 0.0))
			_bend("knee_l", Vector3(maxf(0.0, -c) * 0.58 * amp, 0.0, 0.0))
			_bend("knee_r", Vector3(maxf(0.0, c) * 0.58 * amp, 0.0, 0.0))
			_bend("shoulder_l", Vector3(0.36 * gait, 0.0, 0.0))
			_bend("shoulder_r", Vector3(-0.36 * gait, 0.0, 0.0))
			_bend("elbow_l", Vector3(-0.25, 0.0, 0.0))
			_bend("elbow_r", Vector3(-0.25, 0.0, 0.0))
			_bend("torso", Vector3(0.08 * amp, 0.06 * s, 0.03 * s))

		"ritual_child":
			var gait := s * amp
			_bend("udo.L", Vector3(0.86 * gait, 0.0, 0.0))
			_bend("udo.R", Vector3(-0.86 * gait, 0.0, 0.0))
			_bend("lydka.L", Vector3(maxf(0.0, -gait) * 0.75, 0.0, 0.0))
			_bend("lydka.R", Vector3(maxf(0.0, gait) * 0.75, 0.0, 0.0))
			_bend("tulow", Vector3(0.24 if running else 0.12, 0.0, 0.05 * s))
			_bend("ramie.L", Vector3(-0.72 * gait, 0.0, -0.14))
			_bend("ramie.R", Vector3(0.72 * gait, 0.0, 0.14))
			_bend("przedramie.L", Vector3(-0.45, 0.0, 0.0))
			_bend("przedramie.R", Vector3(-0.45, 0.0, 0.0))

		"horse":
			var swing := (0.62 if running else 0.42)
			var fl: Node3D = parts.get("fl")
			var fr: Node3D = parts.get("fr")
			var bl: Node3D = parts.get("bl")
			var br: Node3D = parts.get("br")
			var hd: Node3D = parts.get("head")
			if running:
				# Canter / gallop beat
				if fl != null: fl.rotation.x = sin(phase) * swing
				if fr != null: fr.rotation.x = sin(phase + 0.55) * swing
				if bl != null: bl.rotation.x = sin(phase + PI) * swing
				if br != null: br.rotation.x = sin(phase + PI + 0.55) * swing
			else:
				# Diagonal trot
				if fl != null: fl.rotation.x = sin(phase) * swing
				if br != null: br.rotation.x = sin(phase) * swing
				if fr != null: fr.rotation.x = -sin(phase) * swing
				if bl != null: bl.rotation.x = -sin(phase) * swing
			if hd != null:
				hd.rotation.x = sin(phase * 2.0) * 0.08

		"rigid":
			if visual != null:
				visual.position.y = base_visual_y + absf(c) * (0.075 if running else 0.048)
				visual.rotation.z = s * 0.055
				visual.rotation.x = (0.08 if running else 0.03)


func settle(delta: float) -> void:
	if not is_instance_valid(node):
		return
	var k := clampf(delta * 6.0, 0.0, 1.0)
	match rig_type:
		"anim_player":
			if is_instance_valid(anim_player) and anim_idle != "":
				if anim_player.current_animation != anim_idle:
					anim_player.get_animation(anim_idle).loop_mode = Animation.LOOP_LINEAR
					anim_player.play(anim_idle, 0.25, 1.0)

		"krzychu":
			for n in ["hip_l", "hip_r", "knee_l", "knee_r", "arm_l", "arm_r", "chest"]:
				var p: Node3D = parts.get(n)
				if p != null:
					p.rotation.x = lerpf(p.rotation.x, 0.0, k)
					p.rotation.z = lerpf(p.rotation.z, 0.0, k)
			if visual != null:
				visual.position.y = lerpf(visual.position.y, base_visual_y, k)
				visual.rotation.z = lerpf(visual.rotation.z, 0.012 * sin(idle_t * 1.1), k)

		"jacek_stasiu":
			for k_side in ["l", "r"]:
				for j in ["hip_", "knee_", "shoulder_", "elbow_"]:
					var p: Node3D = parts.get(j + k_side)
					if p != null:
						p.rotation.x = lerpf(p.rotation.x, 0.0, k)
						p.rotation.z = lerpf(p.rotation.z, 0.0, k)
			var body: Node3D = parts.get("body")
			if body != null:
				body.position.y = lerpf(body.position.y, 0.0, k)
				body.rotation.z = lerpf(body.rotation.z, 0.012 * sin(idle_t * 1.15), k)
				body.rotation.y = lerpf(body.rotation.y, 0.0, k)

		"henas":
			_bend("hip_l", Vector3.ZERO)
			_bend("hip_r", Vector3.ZERO)
			_bend("knee_l", Vector3.ZERO)
			_bend("knee_r", Vector3.ZERO)
			_bend("shoulder_l", Vector3.ZERO)
			_bend("shoulder_r", Vector3.ZERO)
			_bend("torso", Vector3(0.0, 0.0, 0.015 * sin(idle_t * 1.1)))

		"ritual_child":
			_bend("udo.L", Vector3.ZERO)
			_bend("udo.R", Vector3.ZERO)
			_bend("lydka.L", Vector3.ZERO)
			_bend("lydka.R", Vector3.ZERO)
			_bend("tulow", Vector3(0.10 + 0.05 * sin(idle_t * 2.1), 0.0, 0.0))

		"horse":
			for n in ["fl", "fr", "bl", "br"]:
				var p: Node3D = parts.get(n)
				if p != null:
					p.rotation.x = lerpf(p.rotation.x, 0.0, k)
			var hd: Node3D = parts.get("head")
			if hd != null:
				hd.rotation.x = lerpf(hd.rotation.x, 0.03 * sin(idle_t * 1.2), k)

		"rigid":
			if visual != null:
				visual.position.y = lerpf(visual.position.y, base_visual_y, k)
				visual.rotation.z = lerpf(visual.rotation.z, 0.01 * sin(idle_t * 1.05), k)
				visual.rotation.x = lerpf(visual.rotation.x, 0.0, k)


func play_attack(speed := 1.0, seek_ratio := -1.0) -> void:
	if rig_type != "anim_player" or not is_instance_valid(anim_player) or anim_attack == "":
		return
	var a := anim_player.get_animation(anim_attack)
	a.loop_mode = Animation.LOOP_LINEAR
	if anim_player.current_animation != anim_attack:
		anim_player.play(anim_attack, 0.15, speed)
		if seek_ratio >= 0.0:
			anim_player.seek(a.length * clampf(seek_ratio, 0.0, 0.99), true)
	else:
		anim_player.speed_scale = speed


func pose_sitting(driving := false) -> void:
	if not is_instance_valid(node):
		return
	match rig_type:
		"krzychu":
			var hl: Node3D = parts.get("hip_l")
			var hr: Node3D = parts.get("hip_r")
			var kl: Node3D = parts.get("knee_l")
			var kr: Node3D = parts.get("knee_r")
			var al: Node3D = parts.get("arm_l")
			var ar: Node3D = parts.get("arm_r")
			var er: Node3D = parts.get("elbow_r")
			if hl != null: hl.rotation.x = -1.38
			if hr != null: hr.rotation.x = -1.38
			if kl != null: kl.rotation.x = 1.42
			if kr != null: kr.rotation.x = 1.42
			if al != null: al.rotation.x = -0.95 if driving else -0.38
			if ar != null: ar.rotation.x = -0.95 if driving else -0.38
			if er != null: er.rotation.x = -0.55 if driving else -0.75
			if visual != null:
				visual.position.y = base_visual_y - 0.50

		"jacek_stasiu":
			var sign_dir := -1.0 if placeholder_rig else 1.0
			for k_side in ["l", "r"]:
				var hip: Node3D = parts.get("hip_" + k_side)
				var knee: Node3D = parts.get("knee_" + k_side)
				var sh: Node3D = parts.get("shoulder_" + k_side)
				var el: Node3D = parts.get("elbow_" + k_side)
				if hip != null: hip.rotation.x = sign_dir * 1.42
				if knee != null: knee.rotation.x = -sign_dir * 1.42
				if sh != null:
					sh.rotation.x = sign_dir * (1.05 if driving else 0.48)
					sh.rotation.z = 0.05 * (-1.0 if k_side == "l" else 1.0)
				if el != null:
					el.rotation.x = sign_dir * (0.45 if driving else 0.82)
			var body: Node3D = parts.get("body")
			if body != null:
				body.position.y = -0.50 if not placeholder_rig else -0.52

		"henas":
			# Henas bone space: +X right, +Y up, looks along -Z (from body.gd).
			# Forward hip swing is +X, knee bend back is -X, reaching arm forward is +X.
			if is_instance_valid(skel):
				for mc in skel.get_children():
					if mc is MeshInstance3D:
						(mc as MeshInstance3D).extra_cull_margin = 0.6
			_bend("hip_l", Vector3(1.42, 0.0, 0.0))
			_bend("hip_r", Vector3(1.42, 0.0, 0.0))
			_bend("knee_l", Vector3(-1.42, 0.0, 0.0))
			_bend("knee_r", Vector3(-1.42, 0.0, 0.0))
			if driving:
				_bend("shoulder_l", Vector3(1.15, 0.0, -0.14))
				_bend("shoulder_r", Vector3(1.15, 0.0, 0.14))
				_bend("elbow_l", Vector3(0.55, 0.0, 0.0))
				_bend("elbow_r", Vector3(0.55, 0.0, 0.0))
				_bend("torso", Vector3(-0.08, 0.0, 0.0))
			else:
				_bend("shoulder_l", Vector3(0.42, 0.0, -0.08))
				_bend("shoulder_r", Vector3(0.42, 0.0, 0.08))
				_bend("elbow_l", Vector3(0.75, 0.0, 0.0))
				_bend("elbow_r", Vector3(0.75, 0.0, 0.0))
			if is_instance_valid(skel) and rests.has("hips"):
				var hi: int = rests["hips"]["index"]
				var rest_pos := skel.get_bone_rest(hi).origin
				skel.set_bone_pose_position(hi, rest_pos + Vector3(0.0, -0.44, 0.0))

		"rigid":
			if visual != null:
				visual.position.y = base_visual_y - 0.12
				visual.rotation.x = -0.05
