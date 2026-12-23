## Granda, Marian's dog (model from build_granda.py, sounds in sounds.json). characters/marian/outing.gd tells
## her where to be (follow, go) and what mood she is in; how she gets there is her own business: she walks or
## trots with paws that stay where they were put, sniffs, looks round, wags, pants, sits down and barks.
## The skeleton rests upright without rotations, so every joint is posed in the plane of her body
## (y up, +z forwards) by angles about X; turns of the head and the tail are added about Y.
extends Node3D

const DISPLAY_NAME := "Granda"
const DIR := "res://characters/granda/"
const GAIT := preload("res://characters/marian/gait.gd")
const WALK_STRIDE := 0.50
const TROT_STRIDE := 0.86
const TROT_FROM := 1.15                          # m/s
const TOP_SPEED := 2.1
const TURN := 2.2
const RADIUS := 0.20
const LOUD := {"bark_1": 0.30, "bark_2": 0.34, "bark_3": 0.30, "woof": 0.10, "pant": 0.022}   # wanted peak

var sk: Skeleton3D
var bone := {}                                   # name -> index
var rest := {}                                   # name -> rest place in the model
var coat: ShaderMaterial
var short_coat: ShaderMaterial
var skin: ShaderMaterial
var voice: AudioStreamPlayer3D
var pant: AudioStreamPlayer3D
var feet: Footsteps
var tag: Label3D
var body: AnimatableBody3D
var sounds := {}                                 # name -> {stream, gain, loudness}

var paws := {}                                   # "FL" ... -> gait.gd
var goal := Vector3.ZERO
var goal_velocity := Vector3.ZERO
var queue: Array[Vector3] = []                   # places to pass before the goal
var face_to := Vector3.INF                       # where to turn when she has arrived
var want_sit := false
var happy := 0.4                                 # 0..1: how high the tail and how fast
var look_at_point := Vector3.INF
var blocked := false                             # somebody stands in her way

var speed := 0.0
var phase := 0.0
var trot := 0.0
var sit := 0.0
var sniff := 0.0
var sniff_left := 0.0
var moving := false
var jaw := 0.0
var bark_name := ""
var bark_time := 0.0
var elapsed := 0.0
var glance := Vector2.ZERO
var glance_left := 0.0
var mood := 0.4
var wag := 0.0
var slope := 0.0
var turning := 0.0
var skip: Array[RID] = []


func _ready() -> void:
	var model: Node3D = preload("res://characters/granda/granda.glb").instantiate()
	model.name = "Model"
	add_child(model)
	sk = model.find_children("*", "Skeleton3D", true, false)[0]
	for i in sk.get_bone_count():
		bone[sk.get_bone_name(i)] = i
		rest[sk.get_bone_name(i)] = sk.get_bone_global_rest(i).origin
	_dress(model)
	body = AnimatableBody3D.new()
	body.name = "Collision"
	body.sync_to_physics = false
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.15
	capsule.height = 0.80
	shape.shape = capsule
	shape.rotation.x = PI / 2
	shape.position = Vector3(0, 0.40, 0)
	body.add_child(shape)
	add_child(body)
	skip = [body.get_rid()]
	voice = _player("Voice", 7.0, 60.0)
	pant = _player("Pant", 1.6, 9.0)
	for s: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(DIR + "sounds.json"))["sounds"]:
		var key: String = s["name"]
		sounds[key] = {"stream": load(DIR + key + ".mp3"), "loudness": s["loudness"], "gain": linear_to_db(LOUD[key] / float(s["peak"]))}
	pant.stream = sounds["pant"]["stream"].duplicate()
	pant.stream.loop = true
	pant.volume_db = sounds["pant"]["gain"]
	feet = Footsteps.new()
	feet.name = "Feet"
	feet.gain_db = -17.0
	feet.pitch_base = 1.7
	feet.exclude = skip
	add_child(feet)
	tag = Label3D.new()
	tag.name = "Nameplate"
	tag.text = DISPLAY_NAME
	tag.position = Vector3(0, 1.02, 0.2)
	tag.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	tag.font_size = 30
	tag.outline_size = 10
	tag.pixel_size = 0.0040
	tag.modulate = Color(0.96, 0.94, 0.86)
	tag.visible = false
	add_child(tag)
	# her walk: left hind, left fore, right hind, right fore
	for q in [["FL", 1, 0.236, 0.25], ["FR", -1, 0.236, 0.75], ["HL", 1, -0.334, 0.0], ["HR", -1, -0.334, 0.5]]:
		paws[q[0]] = GAIT.new(Vector3(0.080 * q[1], 0, q[2]), q[3], 0.62, 0.055 if q[0][0] == "F" else 0.045, _ground)
		paws[q[0]].step_time = 0.20
		paws[q[0]].slack = 0.33 if q[0][0] == "F" else 0.38


func _player(n: String, size: float, far: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.name = n
	p.unit_size = size
	p.max_distance = far
	p.bus = &"SFX"
	add_child(p)
	return p


func _dress(model: Node3D) -> void:
	coat = ShaderMaterial.new()
	coat.shader = preload("res://characters/granda/fur.gdshader")
	coat.set_shader_parameter("fur", preload("res://characters/granda/fur.png"))
	short_coat = coat.duplicate()
	short_coat.set_shader_parameter("shade", 0.0)
	short_coat.set_shader_parameter("fur", preload("res://characters/granda/fuzz.png"))
	skin = ShaderMaterial.new()
	skin.shader = preload("res://characters/granda/skin.gdshader")
	skin.set_shader_parameter("strands", preload("res://characters/granda/strands.png"))
	var eye := StandardMaterial3D.new()
	eye.albedo_texture = preload("res://characters/granda/eye.png")
	eye.roughness = 0.04
	eye.metallic_specular = 0.6
	eye.clearcoat_enabled = true
	eye.clearcoat_roughness = 0.02
	var nose := StandardMaterial3D.new()
	nose.vertex_color_use_as_albedo = true
	nose.roughness = 0.42
	var by_name := {"Coat": coat, "Short": short_coat, "Skin": skin, "Eye": eye, "Nose": nose}
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		mi.extra_cull_margin = 0.4
		for i in mi.mesh.get_surface_count():
			var m = by_name.get(mi.mesh.surface_get_material(i).resource_name)
			if m:
				mi.set_surface_override_material(i, m)


## 0 dry, 1 soaked (fog and night make her damp).
func set_dampness(d: float) -> void:
	for m: ShaderMaterial in [coat, short_coat, skin]:
		m.set_shader_parameter("dampness", d)


func _ground(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, global_position.y + 0.40, p.z), Vector3(p.x, global_position.y - 0.6, p.z), 1)
	q.exclude = skip
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else global_position.y


## Puts her down at once.
func place(at: Vector3, yaw: float) -> void:
	global_position = at
	rotation.y = yaw
	global_position.y = _ground(at)
	speed = 0.0
	sit = 0.0
	sniff = 0.0
	sniff_left = 0.0
	want_sit = false
	moving = false
	queue.clear()
	stay()
	for p in paws.values():
		p.put(global_transform)


func stay() -> void:
	goal = global_position + global_basis.z * speed * speed / 5.0      # the way she needs to stop
	goal_velocity = Vector3.ZERO


## Keep at a place that itself moves with `velocity`.
func follow(point: Vector3, velocity: Vector3) -> void:
	goal = point
	goal_velocity = velocity


func arrived() -> bool:
	return queue.is_empty() and not moving and _flat(goal - global_position).length() < 0.45


func start_sniffing(seconds: float) -> void:
	sniff_left = seconds


func bark(key: String) -> void:
	if voice.playing:
		return
	bark_name = key
	bark_time = 0.0
	voice.stream = sounds[key]["stream"]
	voice.volume_db = sounds[key]["gain"] + randf_range(-1.5, 0.5)
	voice.pitch_scale = randf_range(0.97, 1.05)
	voice.play()


func hush() -> void:
	voice.stop()
	pant.stop()


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func update(dt: float, camera: Camera3D) -> void:
	elapsed += dt
	_travel(dt)
	_step(dt)
	_mood(dt, camera)
	_pose(dt)
	tag.visible = camera.global_position.distance_to(global_position) < 4.5


# ---------------------------------------------------------------- where she goes
func _travel(dt: float) -> void:
	var fwd := global_basis.z
	var target := goal
	var velocity := goal_velocity
	if not queue.is_empty():
		target = queue[0]
		velocity = Vector3.ZERO
		if _flat(target - global_position).length() < 0.28:
			queue.pop_front()
	var to := _flat(target - global_position)
	var dist := to.length()
	var going := velocity.length() > 0.05 or not queue.is_empty()
	if going or dist > (0.10 if moving else 0.42):
		moving = true
	else:
		moving = false
	if want_sit and not moving:
		sit = move_toward(sit, 1.0, dt / 0.9)
	else:
		sit = move_toward(sit, 0.0, dt / 0.6)
	var want := 0.0
	var yaw := rotation.y
	if moving and sit < 0.25:
		var aim := to + velocity * 0.9
		yaw = atan2(aim.x, aim.z)
		if not queue.is_empty():
			want = 1.15
		else:
			want = velocity.length() + 1.5 * (to.dot(velocity.normalized()) if going else dist)
		want = clampf(want, 0.0, TOP_SPEED)
		if going and want < 0.12:                    # she is ahead: waits for him with her nose down
			yaw = rotation.y
			want = 0.0
	elif not moving and face_to != Vector3.INF:
		var f := _flat(face_to - global_position)
		if f.length() > 0.2:
			yaw = atan2(f.x, f.z)
	if dist > 1.3:                               # he is getting away: no more sniffing
		sniff_left = 0.0
	if blocked or sniff_left > 0.0 and queue.is_empty():
		want = 0.0
	var diff := wrapf(yaw - rotation.y, -PI, PI)
	var rate := clampf(diff * 5.0, -TURN, TURN) * (1.0 if want > 0.0 or absf(diff) > 0.25 else 0.0) * (1.0 - sit)
	if speed < 0.1:                              # on the spot she turns only as fast as her paws can follow
		var behind := 0.0
		for p in paws.values():
			behind = maxf(behind, p.off_by(global_transform))
		rate *= clampf(1.5 - behind / 0.09, 0.0, 1.0)
	turning = lerpf(turning, rate, clampf(dt * 8.0, 0.0, 1.0))
	rotation.y += turning * dt
	want *= clampf(cos(diff) * 1.2, 0.18, 1.0)
	speed = move_toward(speed, want, (1.6 if want > speed else 3.0) * dt)
	global_position += fwd * speed * dt


func _step(dt: float) -> void:
	trot = move_toward(trot, 1.0 if speed > TROT_FROM + (0.0 if trot > 0.5 else 0.12) else 0.0, dt / 0.5)
	var stride := lerpf(WALK_STRIDE, TROT_STRIDE, trot) * lerpf(0.75, 1.1, clampf(speed / lerpf(0.8, 1.9, trot), 0.0, 1.0))
	paws["FL"].start = lerpf(0.25, 0.5, trot)        # trot: diagonal pairs
	paws["FR"].start = lerpf(0.75, 1.0, trot)
	paws["HR"].start = 0.5
	var fwd := global_basis.z
	if speed > 0.06:
		phase = fposmod(phase + speed * dt / stride, 1.0)
		for k: String in paws:
			paws[k].duty = lerpf(0.62, 0.48, trot)
			if paws[k].walk(global_transform, fwd, stride, phase) and k[0] == "F":
				feet.global_position = paws[k].place
				feet.step()
	else:
		var tuck := sit * sit
		paws["HL"].side = Vector3(0.080 + 0.045 * tuck, 0, lerpf(-0.334, -0.045, tuck))
		paws["HR"].side = Vector3(-0.080 - 0.045 * tuck, 0, lerpf(-0.334, -0.045, tuck))
		# one diagonal pair at a time
		var moving_pair := -1
		for k: String in paws:
			if paws[k].swing < 1.0:
				moving_pair = 0 if k in ["FL", "HR"] else 1
		for k: String in ["FL", "HR", "FR", "HL"]:
			var pair := 0 if k in ["FL", "HR"] else 1
			if paws[k].stand(global_transform, dt, moving_pair in [-1, pair], 0.045):
				moving_pair = pair
	if speed > 0.06 and sit == 0.0:
		paws["HL"].side = Vector3(0.080, 0, -0.334)
		paws["HR"].side = Vector3(-0.080, 0, -0.334)
	# she stands on her paws: the height and the slope come from where they are planted
	var front: float = (paws["FL"].plant.y + paws["FR"].plant.y) / 2.0
	var hind: float = (paws["HL"].plant.y + paws["HR"].plant.y) / 2.0
	var k := clampf(dt * 9.0, 0.0, 1.0)
	global_position.y = lerpf(global_position.y, (front + hind) / 2.0, k)
	slope = lerpf(slope, atan2(front - hind, 0.57), k)


# ---------------------------------------------------------------- what she feels like
func _mood(dt: float, camera: Camera3D) -> void:
	mood = lerpf(mood, happy, clampf(dt * 2.0, 0.0, 1.0))
	wag += dt * lerpf(5.0, 15.0, mood)
	sniff_left = maxf(0.0, sniff_left - dt)
	sniff = move_toward(sniff, 1.0 if sniff_left > 0.0 and sit < 0.1 else 0.0, dt / 0.55)
	glance_left -= dt
	if glance_left <= 0.0:
		glance_left = randf_range(1.2, 3.6)
		glance = Vector2(randf_range(-0.6, 0.6), randf_range(-0.12, 0.15)) if randf() < 0.7 else Vector2.ZERO
	# jaw: barks from the recording, otherwise panting while she rests after the walk
	var opening := 0.0
	if voice.playing:
		bark_time += dt * voice.pitch_scale
		var loud: Array = sounds[bark_name]["loudness"]
		var i := int(bark_time * 50.0)
		opening = float(loud[i]) if i < loud.size() else 0.0
		opening = sqrt(opening) * (0.55 if bark_name != "woof" else 0.16)
	var resting := speed < 0.3 and sniff == 0.0 and not voice.playing
	var near := camera.global_position.distance_to(global_position) < pant.max_distance
	if resting and near and not pant.playing:
		pant.play(randf() * 6.0)
	elif pant.playing and (not resting or not near):
		pant.stop()
	if resting:
		opening = 0.15 + 0.04 * sin(elapsed * 19.0)
	jaw = lerpf(jaw, opening, 1.0 - exp(-(38.0 if voice.playing else 8.0) * dt))


# ---------------------------------------------------------------- the pose
static func _turned(v: Vector2, a: float) -> Vector2:           # (y, z) about X
	return Vector2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a))


func _yz(from: String, to: String) -> Vector2:
	var d: Vector3 = rest[to] - rest[from]
	return Vector2(d.y, d.z)


func _set_bone(n: String, pitch: float, yaw := 0.0, roll := 0.0) -> void:
	sk.set_bone_pose_rotation(bone[n], (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)).get_rotation_quaternion())


func _pose(dt: float) -> void:
	var s := smoothstep(0.0, 1.0, sit)
	var go := clampf(speed / 0.7, 0.0, 1.0)
	var beat := phase * TAU
	var kick := jaw if voice.playing else 0.0
	var low := smoothstep(0.0, 1.0, sniff)

	# the trunk
	var hips := -0.80 * s - slope * (1.0 - s) + 0.012 * sin(2.0 * beat) * go
	var spine := 0.10 * s - 0.018 * sin(2.0 * beat + 0.6) * go
	var chest := 0.10 * s + 0.10 * low - 0.05 * kick
	var h := Vector2(rest["Hips"].y, rest["Hips"].z)
	var chest_joint := h + _turned(_yz("Hips", "Spine"), hips) + _turned(_yz("Spine", "Chest"), hips + spine)
	var trunk := hips + spine + chest
	var shoulder := chest_joint + _turned(_yz("Chest", "ForeL"), trunk)
	var want := Vector2(rest["ForeL"].y - 0.014 - 0.012 * go - 0.030 * low + lerpf(0.004, 0.012, trot) * cos(2.0 * beat) * go
			+ 0.004 * kick, rest["ForeL"].z + 0.045 * s)
	if s == 0.0:
		want = Vector2(want.x, shoulder.y)
	h += (want - shoulder) * Vector2(1.0, s)
	chest_joint += (want - shoulder) * Vector2(1.0, s)
	shoulder = chest_joint + _turned(_yz("Chest", "ForeL"), trunk)
	var sway := 0.012 * sin(beat) * go * (1.0 - trot)
	sk.set_bone_pose_position(bone["Hips"], Vector3(sway, h.x, h.y))
	var bend := clampf(turning * 0.10, -0.22, 0.22)
	_set_bone("Hips", hips, -bend * 0.6, 0.035 * sin(beat) * go * (1.0 - trot))
	_set_bone("Spine", spine, bend + 0.03 * sin(beat) * go)
	_set_bone("Chest", chest, bend)

	# legs
	var inv := global_transform.affine_inverse()
	for k: String in paws:
		var side := "L" if k[1] == "L" else "R"
		var p: Vector3 = inv * paws[k].place
		var air: float = paws[k].swing
		var flying := air < 1.0
		var late: float = smoothstep(0.55, 1.0, paws[k].stance) * go
		if k[0] == "F":
			var fold := 0.42 * late
			if flying:
				fold = lerpf(0.42, -0.10, smoothstep(0.45, 1.0, air)) + 0.75 * sin(PI * minf(air * 1.25, 1.0))
				fold *= maxf(go, 0.4)
			var wrist := _turned(Vector2(0.092, -0.031), fold)
			var slide := clampf((p.z + wrist.y - (shoulder.y - 0.004)) * 0.28, -0.035, 0.035)     # the shoulder blade
			_leg("Chest", ["Fore" + side, "Arm" + side, "Paw" + side], p + Vector3(0, wrist.x, wrist.y), slide, fold, -1.0, 0.0)
		else:
			var flat := -1.02 * s
			var push := lerpf(0.30, 0.42, trot) * late
			if flying:
				push = lerpf(0.36, -0.12, smoothstep(0.4, 1.0, air)) * maxf(go, 0.3) + 0.35 * sin(PI * air)
			var hock := _turned(Vector2(0.142, -0.036), flat + push)
			_leg("Hips", ["Thigh" + side, "Shank" + side, "Foot" + side], p + Vector3(0, hock.x, hock.y), 0.0, flat + push, 1.0,
					(0.22 * s) * (1.0 if side == "L" else -1.0))

	# neck and head: level against the trunk, turned to what she looks at
	var yaw := glance.x * (1.0 - low)
	var pitch := glance.y
	if look_at_point != Vector3.INF and not voice.playing or look_at_point != Vector3.INF and speed < 0.2:
		var head_at := global_transform * sk.get_bone_global_pose(bone["Head"]).origin
		var d := global_basis.inverse() * (look_at_point - head_at)
		var a := atan2(d.x, d.z)
		if absf(a) < 2.0:
			yaw = clampf(a, -1.25, 1.25)
			pitch = clampf(-atan2(d.y, Vector2(d.x, d.z).length()), -0.45, 0.5)
	yaw *= 1.0 - low
	var head_level := lerpf(pitch, 1.05, low) + 0.035 * sin(2.0 * beat + 1.0) * go - 0.20 * kick
	var neck_level := lerpf(0.10 * go + 0.4 * pitch - 0.10 * s, 1.25, low) + (0.10 * sin(elapsed * 5.0) * low) - 0.10 * kick
	var smooth_k := 1.0 - exp(-7.0 * dt)
	head_yaw = lerp_angle(head_yaw, yaw, smooth_k)
	head_pitch = lerpf(head_pitch, head_level, 1.0 - exp(-(30.0 if voice.playing else 7.0) * dt))
	neck_pitch = lerpf(neck_pitch, neck_level, 1.0 - exp(-(30.0 if voice.playing else 6.0) * dt))
	_set_bone("Neck", neck_pitch - trunk, head_yaw * 0.45)
	_set_bone("Head", head_pitch - neck_pitch, head_yaw * 0.55, 0.10 * sin(elapsed * 0.6) * (1.0 - go))
	_set_bone("Jaw", jaw)

	# ears swing with the step and with every bark, the tail with her mood
	var flap := 0.05 * sin(2.0 * beat + 0.8) * go * (1.0 + trot) + 0.35 * kick + 0.02 * sin(elapsed * 1.7)
	_set_bone("EarL", -0.1 * go, 0.0, 0.05 + flap)
	_set_bone("EarR", -0.1 * go, 0.0, -0.05 - flap)
	var raise := lerpf(-0.05, 0.95, mood) * (1.0 - s) + (1.45 - 0.0) * s
	var beat_tail := lerpf(0.05, 0.42, mood) * (1.0 - 0.35 * s)
	for i in 4:
		var n := "Tail%d" % (i + 1)
		_set_bone(n, (raise - hips * (1.0 - s) if i == 0 else lerpf(0.02, 0.20, mood) * (1.0 - s) - 0.05 * s),
				beat_tail * (0.7 if i == 0 else 0.45) * sin(wag - i * 0.65))


var head_yaw := 0.0
var head_pitch := 0.0
var neck_pitch := 0.0


## Two bones from the trunk (bone `parent`) to `joint`, the wrist or the hock above the planted paw, in the space
## of the model. The leg bends in its own plane, which leans sideways to reach the paw and is turned out by
## `splay`; `slide` moves the shoulder, `paw` is the pitch of the paw, `knee` = +1 bends forwards.
func _leg(parent: String, names: Array, joint: Vector3, slide: float, paw: float, knee: float, splay: float) -> void:
	var trunk := sk.get_bone_global_pose(bone[parent])
	var root: Vector3 = trunk * (rest[names[0]] - rest[parent]) + Vector3(0, 0, slide)
	sk.set_bone_pose_position(bone[names[0]], trunk.affine_inverse() * root)
	var out := Basis(Vector3.UP, splay)
	var way := joint - root
	var upright := 1.0 - smoothstep(0.0, 0.6, sit) if parent == "Hips" else 1.0      # a folded leg does not lean
	var lean := clampf(atan2(way.x, -way.y), -0.6, 0.6) * upright
	var to := Vector2(lerpf(way.y, -Vector2(way.x, way.y).length(), upright), way.z)
	var v1 := _yz(names[0], names[1])
	var v2 := _yz(names[1], names[2])
	var a := v1.length()
	var b := v2.length()
	var d := clampf(to.length(), absf(a - b) + 0.004, a + b - 0.002)
	var dir := to.normalized()
	var c := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var across := Vector2(-dir.y, dir.x)
	if across.y * knee < 0.0:
		across = -across
	var bend := dir * a * c + across * a * sqrt(1.0 - c * c)
	var g1 := bend.angle() - v1.angle()
	var g2 := (dir * d - bend).angle() - v2.angle()
	var plane := out * Basis(Vector3.BACK, lean)
	_turn(names[0], trunk.basis.inverse() * plane * Basis(Vector3.RIGHT, g1))
	_turn(names[1], Basis(Vector3.RIGHT, g2 - g1))
	_turn(names[2], Basis(Vector3.RIGHT, -g2) * plane.inverse() * Basis(Vector3.RIGHT, paw))


func _turn(n: String, turned: Basis) -> void:
	sk.set_bone_pose_rotation(bone[n], turned.get_rotation_quaternion())
