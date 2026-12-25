## Pingo, Marysia's dog (model from build_pingo.py; his voice is Granda's, higher). characters/marysia/dog_walk.gd
## tells him where to be (follow, queue) and what to do (sniff, dig, sit); how he gets there is his own business:
## he walks, trots or gallops with paws that stay where they were put, wags the curled tail, pricks his ears.
## The skeleton rests upright without rotations, so every joint is posed in the plane of his body
## (y up, +z forwards) by angles about X; turns of the head and the tail are added about Y.
extends Node3D

const DISPLAY_NAME := "Pingo"
const DIR := "res://characters/pingo/"
const HERS := "res://characters/granda/"             # hair pictures and dog sounds
const GAIT := preload("res://characters/marian/gait.gd")
const WALK_STRIDE := 0.50
const TROT_STRIDE := 0.76
const RUN_STRIDE := 1.30
const TROT_FROM := 0.85                          # m/s
const RUN_FROM := 2.05
const TOP_SPEED := 3.0
const MAD_SPEED := 4.4                          # after the mole
const APEX := 0.34                               # of the leap onto a molehill, metres
const G := 9.8
const TURN := 3.0
const RADIUS := 0.18
const FORE_Z := 0.1815                           # neutral places of the paws
const HIND_Z := -0.2428
const SIDE_X := 0.0677
const REACH := 0.335                             # of a digging paw
const DIG_AT := 0.37                             # what he digs lies so far in front of him
const LOUD := {"bark_1": 0.20, "bark_2": 0.22, "bark_3": 0.20, "woof": 0.08, "pant": 0.018}   # wanted peak

signal stroke(side: int, strength: float)        # a forepaw has torn out some soil

var sk: Skeleton3D
var bone := {}                                   # name -> index
var rest := {}                                   # name -> rest place in the model
var coat: ShaderMaterial
var short_coat: ShaderMaterial
var skin: ShaderMaterial
var ball: Node3D
var voice: AudioStreamPlayer3D
var pant: AudioStreamPlayer3D
var scratch: AudioStreamPlayer3D
var feet: Footsteps
var dirt: Array = []                             # sounds of a paw in the soil
var tag: Label3D
var body: AnimatableBody3D
var sounds := {}                                 # name -> {stream, gain, loudness}

var paws := {}                                   # "FL" ... -> gait.gd
var goal := Vector3.ZERO
var goal_velocity := Vector3.ZERO
var queue: Array[Vector3] = []                   # places to pass before the goal
var pace := 1.4                                  # speed along the queue
var face_to := Vector3.INF                       # where to turn when he has arrived
var want_sit := false
var want_dig := false
var dig_depth := 0.0                             # 0..1: how deep the hole under his paws is
var happy := 0.5                                 # 0..1: how high the tail and how fast
var perk := 0.0                                  # 0..1: ears pricked
var look_at_point := Vector3.INF
var blocked := false                             # somebody stands in his way
var on_steps := false                            # on a flight of steps he takes them with the forepaws and the hind paws together
var carries := false                             # the yellow ball in his mouth
var mad := false                                 # after the mole: faster, digs like a madman
var leap := {}                                   # from, to, T, t, yaw0, yaw1 while he flies at a molehill

var speed := 0.0
var phase := 0.0
var trot := 0.0
var run := 0.0
var hop := 0.0
var sit := 0.0
var sniff := 0.0
var sniff_left := 0.0
var dig := 0.0
var dig_phase := 0.0
var moving := false
var jaw := 0.0
var bark_name := ""
var bark_time := 0.0
var elapsed := 0.0
var glance := Vector2.ZERO
var glance_left := 0.0
var mood := 0.5
var ears := 0.0
var wag := 0.0
var slope := 0.0
var fore_lift := 0.0                             # how much higher than he the ground under the forepaws is
var turning := 0.0
var skip: Array[RID] = []
var floors := Callable()                         # place -> height of a floor without a collision, NAN elsewhere


func _ready() -> void:
	var model: Node3D = preload("res://characters/pingo/pingo.glb").instantiate()
	model.name = "Model"
	add_child(model)
	sk = model.find_children("*", "Skeleton3D", true, false)[0]
	for i in sk.get_bone_count():
		bone[sk.get_bone_name(i)] = i
		rest[sk.get_bone_name(i)] = sk.get_bone_global_rest(i).origin
	_dress(model)
	ball = model.find_child("PingoBall", true, false)
	var hold := BoneAttachment3D.new()
	hold.name = "Mouth"
	hold.bone_name = "Head"
	sk.add_child(hold)
	var at: Vector3 = sk.global_transform.affine_inverse() * ball.global_position - rest["Head"]
	ball.reparent(hold, false)
	ball.transform = Transform3D(ball.transform.basis, at)
	ball.visible = false
	body = AnimatableBody3D.new()
	body.name = "Collision"
	body.sync_to_physics = false
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.12
	capsule.height = 0.66
	shape.shape = capsule
	shape.rotation.x = PI / 2
	shape.position = Vector3(0, 0.35, 0.02)
	body.add_child(shape)
	add_child(body)
	skip = [body.get_rid()]
	voice = _player("Voice", 6.0, 55.0)
	pant = _player("Pant", 1.4, 8.0)
	scratch = _player("Scratch", 1.6, 14.0)
	for s: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(HERS + "sounds.json"))["sounds"]:
		var key: String = s["name"]
		sounds[key] = {"stream": load(HERS + key + ".mp3"), "loudness": s["loudness"], "gain": linear_to_db(LOUD[key] / float(s["peak"]))}
	pant.stream = sounds["pant"]["stream"].duplicate()
	pant.stream.loop = true
	pant.pitch_scale = 1.18
	pant.volume_db = sounds["pant"]["gain"]
	feet = Footsteps.new()
	feet.name = "Feet"
	feet.gain_db = -20.0
	feet.pitch_base = 1.9
	feet.exclude = skip
	add_child(feet)
	dirt = Footsteps._samples.get("dirt", [])
	tag = Label3D.new()
	tag.name = "Nameplate"
	tag.text = DISPLAY_NAME
	tag.position = Vector3(0, 0.92, 0.1)
	tag.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	tag.font_size = 30
	tag.outline_size = 10
	tag.pixel_size = 0.0040
	tag.modulate = Color(0.96, 0.94, 0.86)
	tag.visible = false
	add_child(tag)
	# his walk: left hind, left fore, right hind, right fore
	for q in [["FL", 1, FORE_Z, 0.25], ["FR", -1, FORE_Z, 0.75], ["HL", 1, HIND_Z, 0.0], ["HR", -1, HIND_Z, 0.5]]:
		paws[q[0]] = GAIT.new(Vector3(SIDE_X * q[1], 0, q[2]), q[3], 0.62, 0.050 if q[0][0] == "F" else 0.042, _ground)
		paws[q[0]].step_time = 0.17
		paws[q[0]].slack = 0.33 if q[0][0] == "F" else 0.36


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
	coat.shader = preload("res://characters/pingo/fur.gdshader")
	coat.set_shader_parameter("fur", preload("res://characters/granda/fur.png"))
	short_coat = coat.duplicate()
	short_coat.set_shader_parameter("shade", 0.0)
	short_coat.set_shader_parameter("fur", preload("res://characters/granda/fuzz.png"))
	skin = ShaderMaterial.new()
	skin.shader = preload("res://characters/pingo/skin.gdshader")
	skin.set_shader_parameter("strands", preload("res://characters/granda/strands.png"))
	var eye := StandardMaterial3D.new()
	eye.albedo_texture = preload("res://characters/pingo/eye.png")
	eye.roughness = 0.04
	eye.metallic_specular = 0.6
	eye.clearcoat_enabled = true
	eye.clearcoat_roughness = 0.02
	var nose := StandardMaterial3D.new()
	nose.vertex_color_use_as_albedo = true
	nose.roughness = 0.5
	nose.normal_enabled = true
	nose.normal_scale = 0.5
	nose.normal_texture = preload("res://characters/pingo/nose.png")
	var by_name := {"Coat": coat, "Short": short_coat, "Skin": skin, "Eye": eye, "Nose": nose}
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		mi.extra_cull_margin = 0.4
		for i in mi.mesh.get_surface_count():
			var own: Material = mi.mesh.surface_get_material(i)
			var m = by_name.get(own.resource_name)
			if own.resource_name == "Whisker":           # single hairs, seen from both sides
				m = own.duplicate()
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
			if m:
				mi.set_surface_override_material(i, m)


## 0 dry, 1 soaked (fog and night make him damp).
func set_dampness(d: float) -> void:
	for m: ShaderMaterial in [coat, short_coat, skin]:
		m.set_shader_parameter("dampness", d)


func _ground(p: Vector3) -> float:
	if floors.is_valid():
		var y: float = floors.call(p)
		if not is_nan(y):
			return y
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, global_position.y + 0.40, p.z), Vector3(p.x, global_position.y - 0.6, p.z), 1)
	q.exclude = skip
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else global_position.y


## Puts him down at once.
func place(at: Vector3, yaw: float) -> void:
	global_position = at
	rotation.y = yaw
	global_position.y = _ground(at)
	speed = 0.0
	turning = 0.0
	slope = 0.0
	fore_lift = 0.0
	sit = 0.0
	sniff = 0.0
	sniff_left = 0.0
	dig = 0.0
	want_dig = false
	want_sit = false
	moving = false
	face_to = Vector3.INF
	look_at_point = Vector3.INF
	queue.clear()
	mad = false
	leap = {}
	stay()
	for p in paws.values():
		p.put(global_transform)


func stay() -> void:
	goal = global_position + global_basis.z * speed * speed / 6.0      # the way he needs to stop
	goal_velocity = Vector3.ZERO


## Keep at a place that itself moves with `velocity`.
func follow(point: Vector3, velocity: Vector3) -> void:
	goal = point
	goal_velocity = velocity


func arrived() -> bool:
	return queue.is_empty() and not moving and _flat(goal - global_position).length() < 0.40


## Throws himself at `hill` from the run and lands at `to`, forepaws first.
func pounce(to: Vector3, hill: Vector3) -> void:
	var way := _flat(hill - global_position)
	var there := Vector3(to.x, _ground(to), to.z)
	leap = {"from": global_position, "to": there, "T": 2.0 * sqrt(2.0 * APEX / G), "t": 0.0, "yaw0": rotation.y,
			"yaw1": rotation.y + wrapf(atan2(way.x, way.z) - rotation.y, -PI, PI)}
	queue.clear()
	follow(there, Vector3.ZERO)


func start_sniffing(seconds: float) -> void:
	sniff_left = seconds


func carry(yes: bool) -> void:
	carries = yes
	ball.visible = yes


func bark(key: String) -> void:
	if voice.playing or carries:
		return
	bark_name = key
	bark_time = 0.0
	voice.stream = sounds[key]["stream"]
	voice.volume_db = sounds[key]["gain"] + randf_range(-1.5, 0.5)
	voice.pitch_scale = randf_range(1.20, 1.30)
	voice.play()


func hush() -> void:
	voice.stop()
	pant.stop()
	scratch.stop()


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func update(dt: float, camera: Camera3D) -> void:
	elapsed += dt
	if leap.is_empty():
		_travel(dt)
		_step(dt)
	else:
		_fly(dt)
	_mood(dt, camera)
	_pose(dt)
	tag.visible = camera.global_position.distance_to(global_position) < 4.5


# ---------------------------------------------------------------- where he goes
func _travel(dt: float) -> void:
	var fwd := global_basis.z
	var target := goal
	var velocity := goal_velocity
	if not queue.is_empty():
		target = queue[0]
		velocity = Vector3.ZERO
		if _flat(target - global_position).length() < 0.25 + speed * 0.06:
			queue.pop_front()
	var to := _flat(target - global_position)
	var dist := to.length()
	var going := velocity.length() > 0.05 or not queue.is_empty()
	if going or dist > (0.05 if moving else 0.35):
		moving = true
	else:
		moving = false
	sit = move_toward(sit, 1.0 if want_sit and not moving else 0.0, dt / (0.8 if want_sit else 0.55))
	dig = move_toward(dig, 1.0 if want_dig and not moving and sit == 0.0 and speed < 0.05 else 0.0, dt / (0.15 if mad else 0.45))
	var want := 0.0
	var yaw := rotation.y
	if moving and sit < 0.25 and dig < 0.2:
		var aim := to + velocity * 0.9
		yaw = atan2(aim.x, aim.z)
		if not queue.is_empty():
			want = pace if queue.size() > 1 or mad else minf(pace, 0.5 + 1.6 * (dist + _flat(goal - target).length()))
		else:
			want = velocity.length() + (3.0 if mad else 1.5) * (to.dot(velocity.normalized()) if going else dist)
			if not going:
				want = minf(want, maxf(pace, 0.8))
		want = clampf(want, 0.0, MAD_SPEED if mad else TOP_SPEED)
		if going and want < 0.12:                    # he is ahead: waits for her with his nose down
			yaw = rotation.y
			want = 0.0
	elif not moving and dig < 0.05 and face_to != Vector3.INF:
		var f := _flat(face_to - global_position)
		if f.length() > 0.15:
			yaw = atan2(f.x, f.z)
	if dist > 2.2 and going:                     # she is getting away: no more sniffing
		sniff_left = 0.0
	if blocked or sniff_left > 0.0 and queue.is_empty():
		want = 0.0
	var diff := wrapf(yaw - rotation.y, -PI, PI)
	var most := TURN * (1.6 if mad else 1.0)
	var rate := clampf(diff * 5.5, -most, most) * (1.0 if want > 0.0 or absf(diff) > 0.06 else 0.0) * (1.0 - sit) * (1.0 - dig)
	if speed < 0.1:                              # on the spot he turns only as fast as his paws can follow
		var behind := 0.0
		for p in paws.values():
			behind = maxf(behind, p.off_by(global_transform))
		rate *= clampf(1.5 - behind / 0.08, 0.0, 1.0)
	turning = lerpf(turning, rate, clampf(dt * 8.0, 0.0, 1.0))
	rotation.y += turning * dt
	want *= clampf(cos(diff) * 1.2, 0.18, 1.0)
	speed = move_toward(speed, want, (7.0 if mad else 2.2 if want > speed else 3.6) * dt)
	global_position += fwd * speed * dt


## In the air: nose up at first, then down at the heap, the forepaws stretched out for it.
func _fly(dt: float) -> void:
	leap["t"] += dt
	var T: float = leap["T"]
	var u := minf(leap["t"] / T, 1.0)
	var a: Vector3 = leap["from"]
	var b: Vector3 = leap["to"]
	global_position = a.lerp(b, u) + Vector3.UP * 4.0 * APEX * u * (1.0 - u)
	rotation.y = lerpf(leap["yaw0"], leap["yaw1"], smoothstep(0.0, 0.7, u))
	speed = _flat(b - a).length() / T
	turning = 0.0
	slope = lerpf(slope, 0.55 * cos(PI * u) * (1.0 - smoothstep(0.85, 1.0, u)), 1.0 - exp(-22.0 * dt))
	fore_lift = tan(slope) * (FORE_Z - HIND_Z) / 2.0
	var tilt := Transform3D(Basis(Vector3.RIGHT, -slope), Vector3(0, 0.33, 0))
	var land := smoothstep(0.75, 1.0, u)
	dig = 0.6 * smoothstep(0.70, 1.0, u)              # he comes down digging
	for k: String in paws:
		var neutral: Vector3 = paws[k].side
		var p := neutral - Vector3(0, 0.33, 0)
		if k[0] == "F":                              # tucked in, then out in front
			p += Vector3(0, 0.12, 0.04) * sin(PI * minf(u * 1.3, 1.0)) + Vector3(0, 0.06, 0.09) * smoothstep(0.35, 0.8, u)
		else:                                        # pushed off backwards, then drawn up under the belly
			var kick := 1.0 - smoothstep(0.15, 0.55, u)
			p += Vector3(0, 0.03 + 0.07 * (1.0 - kick), -0.10 * kick + 0.06 * (1.0 - kick))
		var touch := Vector3(neutral.x, b.y - global_position.y, neutral.z)
		paws[k].place = global_transform * (tilt * p).lerp(touch, land)
		paws[k].plant = paws[k].place
		paws[k].swing = clampf(u, 0.05, 0.999)
	if u >= 1.0:
		leap = {}
		speed = 0.0
		moving = false
		slope = 0.0
		fore_lift = 0.0
		for p in paws.values():
			p.put(global_transform)
		feet.global_position = b
		feet.step()


func _step(dt: float) -> void:
	trot = move_toward(trot, 1.0 if speed > TROT_FROM + (0.0 if trot > 0.5 else 0.12) else 0.0, dt / 0.45)
	run = move_toward(run, 1.0 if speed > RUN_FROM + (0.0 if run > 0.5 else 0.15) else 0.0, dt / 0.40)
	var stride := lerpf(WALK_STRIDE, TROT_STRIDE, trot) * lerpf(0.75, 1.08, clampf(speed / lerpf(0.8, 1.8, trot), 0.0, 1.0))
	stride = lerpf(stride, RUN_STRIDE * lerpf(0.85, 1.05, clampf((speed - 1.8) / 1.2, 0.0, 1.0)) * lerpf(1.0, 1.14, clampf((speed - TOP_SPEED) / 1.4, 0.0, 1.0)), run)
	paws["FL"].start = lerpf(lerpf(0.25, 0.5, trot), 0.46, run)      # trot: diagonal pairs; gallop: hind paws, then fore paws
	paws["FR"].start = lerpf(lerpf(0.75, 1.0, trot), 0.60, run)
	paws["HR"].start = lerpf(0.5, 0.13, run)
	hop = move_toward(hop, 1.0 if on_steps else 0.0, dt / 0.3)
	if hop > 0.0:
		stride = lerpf(stride, 0.60, hop)
		paws["FL"].start = lerpf(paws["FL"].start, 0.46, hop)
		paws["FR"].start = lerpf(paws["FR"].start, 0.54, hop)
		paws["HR"].start = lerpf(paws["HR"].start, 0.08, hop)
	var fwd := global_basis.z
	if speed > 0.06:
		phase = fposmod(phase + speed * dt / stride, 1.0)
		for k: String in paws:
			paws[k].slack = minf(0.36 if k[0] == "H" else 0.33, 0.20 / stride)      # as far as the leg reaches in a turn
			paws[k].duty = lerpf(lerpf(0.62, 0.45, trot), 0.25, run)
			paws[k].duty = lerpf(paws[k].duty, 0.60, hop)
			if paws[k].walk(global_transform, fwd, stride, phase) and k[0] == "F":
				feet.global_position = paws[k].place
				feet.step()
	else:
		var tuck := sit * sit
		paws["HL"].side = Vector3(SIDE_X + 0.050 * tuck, 0, lerpf(HIND_Z, SIT_Z, tuck))
		paws["HR"].side = Vector3(-SIDE_X - 0.050 * tuck, 0, lerpf(HIND_Z, SIT_Z, tuck))
		# one diagonal pair at a time
		var moving_pair := -1
		for k: String in paws:
			if paws[k].swing < 1.0:
				moving_pair = 0 if k in ["FL", "HR"] else 1
		for k: String in ["FL", "HR", "FR", "HL"]:
			var pair := 0 if k in ["FL", "HR"] else 1
			if paws[k].stand(global_transform, dt, moving_pair in [-1, pair], 0.040):
				moving_pair = pair
	if speed > 0.06 and sit == 0.0:
		paws["HL"].side = Vector3(SIDE_X, 0, HIND_Z)
		paws["HR"].side = Vector3(-SIDE_X, 0, HIND_Z)
	# he stands on his paws: the height and the slope come from where they are planted. On the steps the lower
	# paw of a pair counts for more: a leg can fold, but not grow longer
	var front: float = _pair(paws["FL"].plant.y, paws["FR"].plant.y)
	var hind: float = _pair(paws["HL"].plant.y, paws["HR"].plant.y)
	var k := clampf(dt * 9.0, 0.0, 1.0)
	global_position.y = lerpf(global_position.y, (front + hind) / 2.0, k)
	slope = lerpf(slope, atan2(front - hind, FORE_Z - HIND_Z), k)
	fore_lift = lerpf(fore_lift, (front - hind) / 2.0, k)
	# digging: the forepaws tear by turns, now and then he stops for a breath with his nose in the hole
	if dig > 0.5:
		var rhythm := smoothstep(-0.55, -0.25, sin(elapsed * 1.15) + 0.35 * sin(elapsed * 2.7))
		if mad:                                  # no breath
			rhythm = maxf(rhythm, 0.8)
		var before := dig_phase
		dig_phase += dt * (5.6 if mad else 3.3) * rhythm
		for side in 2:
			if floorf(before + side * 0.5) != floorf(dig_phase + side * 0.5):
				stroke.emit(1 if side == 0 else -1, rhythm)
				if not dirt.is_empty():
					scratch.stream = dirt.pick_random()
					scratch.pitch_scale = randf_range(0.9, 1.15)
					scratch.play()
		digging_hard = lerpf(digging_hard, rhythm, clampf(dt * 8.0, 0.0, 1.0))
	else:
		digging_hard = move_toward(digging_hard, 0.0, dt * 4.0)


static func _pair(a: float, b: float) -> float:
	return lerpf((a + b) / 2.0, minf(a, b), 0.35)


const SIT_Z := 0.045
var digging_hard := 0.0


# ---------------------------------------------------------------- what he feels like
func _mood(dt: float, camera: Camera3D) -> void:
	mood = lerpf(mood, happy, clampf(dt * 2.0, 0.0, 1.0))
	ears = lerpf(ears, perk, clampf(dt * 9.0, 0.0, 1.0))
	wag += dt * lerpf(4.0, 17.0, mood)
	sniff_left = maxf(0.0, sniff_left - dt)
	sniff = move_toward(sniff, 1.0 if sniff_left > 0.0 and sit < 0.1 and dig == 0.0 else 0.0, dt / 0.45)
	glance_left -= dt
	if glance_left <= 0.0:
		glance_left = randf_range(0.9, 2.8)
		glance = Vector2(randf_range(-0.7, 0.7), randf_range(-0.12, 0.15)) if randf() < 0.7 else Vector2.ZERO
	# jaw: barks from the recording, otherwise panting while he rests after a run
	var opening := 0.0
	if voice.playing:
		bark_time += dt * voice.pitch_scale
		var loud: Array = sounds[bark_name]["loudness"]
		var i := int(bark_time * 50.0)
		opening = float(loud[i]) if i < loud.size() else 0.0
		opening = sqrt(opening) * (0.55 if bark_name != "woof" else 0.16) + SHUT
	var resting := speed < 0.3 and sniff == 0.0 and dig == 0.0 and not voice.playing and not carries
	var near := camera.global_position.distance_to(global_position) < pant.max_distance
	if resting and near and perk < 0.5 and not pant.playing:
		pant.play(randf() * 6.0)
	elif pant.playing and (not resting or not near or perk >= 0.5):
		pant.stop()
	if not voice.playing:
		opening = SHUT
		if resting and perk < 0.5:
			opening = 0.14 + 0.04 * sin(elapsed * 20.0)
	if carries:
		opening = HOLD
	jaw = lerpf(jaw, opening, 1.0 - exp(-(38.0 if voice.playing else 8.0) * dt))


const SHUT := -0.07                              # the model has its lips a little apart
const HOLD := 0.52                               # round the ball


# ---------------------------------------------------------------- the pose
static func _turned(v: Vector2, a: float) -> Vector2:           # (y, z) about X
	return Vector2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a))


func _yz(from: String, to: String) -> Vector2:
	var d: Vector3 = rest[to] - rest[from]
	return Vector2(d.y, d.z)


func _set_bone(n: String, pitch: float, yaw := 0.0, roll := 0.0) -> void:
	sk.set_bone_pose_rotation(bone[n], (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)).get_rotation_quaternion())


## Where a digging forepaw is: forwards through the air, down into the soil, back under the belly.
func _paddle(side: String) -> Vector3:
	var t := fposmod(dig_phase + (0.0 if side == "L" else 0.5), 1.0)
	var pull := t / 0.55                         # the first part of the turn tears, the rest brings the paw forward again
	var z: float
	var y: float
	if pull < 1.0:
		z = lerpf(REACH, FORE_Z - 0.075, smoothstep(0.0, 1.0, pull))
		y = lerpf(0.045, -0.015, sin(PI * minf(pull * 0.9, 1.0))) - 0.055 * dig_depth * sin(PI * pull)
	else:
		var u := (pull * 0.55 - 0.55) / 0.45
		z = lerpf(FORE_Z - 0.075, REACH, smoothstep(0.0, 1.0, u))
		y = 0.045 + 0.075 * sin(PI * u)
	return Vector3((SIDE_X - 0.012) * (1.0 if side == "L" else -1.0), y, z)


func _pose(dt: float) -> void:
	var s := smoothstep(0.0, 1.0, sit)
	var go := clampf(speed / 0.7, 0.0, 1.0)
	var beat := phase * TAU
	var kick := jaw if voice.playing else 0.0
	var low := smoothstep(0.0, 1.0, sniff)
	var d := smoothstep(0.0, 1.0, dig)
	var hard := digging_hard * d * (1.7 if mad else 1.0)
	var tear := dig_phase * TAU

	# the trunk; in the gallop it folds and stretches
	var bound := run * sin(beat + 0.5)
	var hips := -0.66 * s - slope * (1.0 - s) + 0.012 * sin(2.0 * beat) * go * (1.0 - run) - 0.13 * bound + 0.17 * d
	var spine := 0.06 * s - 0.018 * sin(2.0 * beat + 0.6) * go * (1.0 - run) + 0.16 * bound + 0.04 * d
	var chest := 0.06 * s + 0.12 * low - 0.05 * kick + 0.06 * bound + (0.05 + 0.04 * dig_depth) * d + 0.025 * hard * sin(tear * 2.0)
	var h := Vector2(rest["Hips"].y, rest["Hips"].z)
	var chest_joint := h + _turned(_yz("Hips", "Spine"), hips) + _turned(_yz("Spine", "Chest"), hips + spine)
	var trunk := hips + spine + chest
	var shoulder := chest_joint + _turned(_yz("Chest", "ForeL"), trunk)
	var want := Vector2(rest["ForeL"].y + 0.5 * fore_lift - 0.010 - 0.010 * go - 0.045 * low - (0.105 + 0.030 * dig_depth) * d
			+ lerpf(lerpf(0.004, 0.012, trot), 0.022, run) * cos((2.0 if run < 0.5 else 1.0) * beat - 1.2 * run) * go
			+ 0.004 * kick + 0.006 * hard * sin(tear * 2.0 + 1.0), rest["ForeL"].z + 0.030 * s)
	if s == 0.0:
		want = Vector2(want.x, shoulder.y)
	h += (want - shoulder) * Vector2(1.0, s)
	chest_joint += (want - shoulder) * Vector2(1.0, s)
	shoulder = chest_joint + _turned(_yz("Chest", "ForeL"), trunk)
	var sway := 0.010 * sin(beat) * go * (1.0 - trot) + 0.008 * hard * sin(tear)
	sk.set_bone_pose_position(bone["Hips"], Vector3(sway, h.x, h.y))
	var bend := clampf(turning * 0.10, -0.26, 0.26)
	_set_bone("Hips", hips, -bend * 0.6, 0.035 * sin(beat) * go * (1.0 - trot))
	_set_bone("Spine", spine, bend + 0.03 * sin(beat) * go * (1.0 - run))
	_set_bone("Chest", chest, bend, 0.05 * hard * sin(tear))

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
			if d > 0.0:
				var q := _paddle(side)
				p = p.lerp(q, d)
				fold = lerpf(fold, 0.15 + 1.0 * smoothstep(FORE_Z + 0.10, FORE_Z - 0.07, q.z), d)
			var wrist := _turned(Vector2(0.0835, -0.0247), fold)
			var slide := clampf((p.z + wrist.y - (shoulder.y - 0.004)) * 0.30, -0.035, 0.040)     # the shoulder blade
			_leg("Chest", ["Fore" + side, "Arm" + side, "Paw" + side], p + Vector3(0, wrist.x, wrist.y), slide, fold, -1.0, 0.0)
		else:
			var flat := -1.10 * s
			var push := lerpf(0.30, 0.42, trot) * late
			if flying:
				push = lerpf(0.36, -0.12, smoothstep(0.4, 1.0, air)) * maxf(go, 0.3) + 0.35 * sin(PI * air)
			var hock := _turned(Vector2(0.1278, -0.0179), flat + push)
			_leg("Hips", ["Thigh" + side, "Shank" + side, "Foot" + side], p + Vector3(0, hock.x, hock.y), 0.0, flat + push, 1.0,
					(0.24 * s) * (1.0 if side == "L" else -1.0))

	# neck and head: level against the trunk, turned to what he looks at
	var busy := maxf(low, d)
	var yaw := glance.x * (1.0 - busy)
	var pitch := glance.y
	if look_at_point != Vector3.INF and not voice.playing or look_at_point != Vector3.INF and speed < 0.2:
		var head_at := global_transform * sk.get_bone_global_pose(bone["Head"]).origin
		var to := global_basis.inverse() * (look_at_point - head_at)
		var a := atan2(to.x, to.z)
		if absf(a) < 2.2:
			yaw = clampf(a, -1.45, 1.45)
			pitch = clampf(-atan2(to.y, Vector2(to.x, to.z).length()), -0.45, 0.6)
	yaw *= 1.0 - busy
	yaw += 0.30 * low * sin(elapsed * 1.9) + 0.10 * d * sin(elapsed * 1.3)       # the nose follows a scent from side to side
	var head_level := lerpf(lerpf(pitch, 1.02, low), 0.92 - 0.10 * dig_depth, d) + 0.035 * sin(2.0 * beat + 1.0) * go - 0.20 * kick
	var neck_level := lerpf(0.10 * go + 0.4 * pitch - 0.06 * s + 0.12 * run, 1.62, low) + (0.07 * sin(elapsed * 5.0) * low) - 0.10 * kick
	neck_level = lerpf(neck_level, 0.92 + 0.20 * dig_depth, d) + 0.05 * hard * sin(tear * 2.0)
	if mad:                                      # he tears at it with his teeth too
		yaw += 0.38 * d * sin(elapsed * 21.0) * smoothstep(-0.2, 0.4, sin(elapsed * 3.1))
	var smooth_k := 1.0 - exp(-(20.0 if mad and d > 0.0 else 7.0) * dt)
	head_yaw = lerp_angle(head_yaw, yaw, smooth_k)
	head_pitch = lerpf(head_pitch, head_level, 1.0 - exp(-(30.0 if voice.playing else 8.0) * dt))
	neck_pitch = lerpf(neck_pitch, neck_level, 1.0 - exp(-(30.0 if voice.playing else 7.0) * dt))
	_set_bone("Neck", neck_pitch - trunk, head_yaw * 0.45)
	_set_bone("Head", head_pitch - neck_pitch, head_yaw * 0.55, 0.13 * sin(elapsed * 0.6) * (1.0 - go) * (1.0 - busy) + 0.22 * ears * (1.0 - go) * sin(elapsed * 0.9))
	_set_bone("Jaw", jaw)

	# ears swing with the step and with every bark, the curled tail with his mood
	var flap := (0.06 * sin(2.0 * beat + 0.8) * go * (1.0 + trot) + 0.35 * kick + 0.02 * sin(elapsed * 1.7) + 0.05 * hard * sin(tear * 2.0 + 0.7)
			- 0.10 * low + 0.34 * ears)
	_set_bone("EarL", -0.1 * go - 0.35 * run + 0.18 * ears, 0.0, flap)
	_set_bone("EarR", -0.1 * go - 0.35 * run + 0.18 * ears, 0.0, -flap)
	var raise := lerpf(-1.05, 0.10, smoothstep(0.0, 0.45, mood)) - 0.35 * run + 0.62 * s
	var beat_tail := lerpf(0.03, 0.42, mood) * (1.0 - 0.45 * run)
	var curl := lerpf(-0.42, 0.04, smoothstep(0.0, 0.45, mood)) - 0.10 * run
	for i in 6:
		_set_bone("Tail%d" % (i + 1), (raise - hips * (1.0 - s) if i == 0 else curl),
				beat_tail * (0.85 if i == 0 else 0.22) * sin(wag - i * 0.5))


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
