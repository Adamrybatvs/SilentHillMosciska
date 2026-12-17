## A single night visitor. Local forward is -Z. Only the neck and face follow the walker.
extends Node3D

const Model = preload("res://characters/nocturne.gd")
const ROOT := Vector3(0, 1.96, -0.46)
const REST := Vector3(-0.19, 1.65, -0.92)
var wings: Array[Node3D] = []
const STRIKES := [0.0,0.12,0.21,0.29,0.61,0.68]
var relocating := false
var sweep := 0.0
var cam: Camera3D
var head := Node3D.new()
var face: MeshInstance3D
var clicks := AudioStreamPlayer3D.new()
var neck: MeshInstance3D
var elapsed := 0.0
var reach := 0.0
var wait := 0.0
var tilt := 0.0
var next_click := 0.0
var target := REST

func _ready() -> void:
	cam = get_parent().player.cam
	var atmosphere = get_node("../Atmosphere")
	atmosphere.mode_changed.connect(_mode)
	_mode(atmosphere.mode)

func _mode(mode: String) -> void:
	reset_perch()
	if mode == "night" and not face:
		_build()
	set_physics_process(mode == "night")

func reset_perch() -> void:
	hide()
	relocating = false
	sweep = 0.0
	if clicks.is_inside_tree():
		clicks.stop()
	elapsed = 0
	wait = 0
	reach = 0
	tilt = 0
	next_click = 0.8
	target = REST

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1))

func _perch(eye: Vector3) -> void:
	# Look for a roof with a free drop on the near side and support under both hands.
	var forward := -cam.global_basis.z
	for i in 48:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, sweep + i * 2.4 + cam.global_rotation.y)
		if relocating and forward.dot(dir) > 0.3:
			continue
		var p := eye + dir * (10.0 if i == 0 else 4.0 + fmod(i * 3.7, 12.0))
		var hit := _ray(p + Vector3.UP*12, p + Vector3.UP*0.7)
		if hit.is_empty() or hit.normal.y < 0.65:
			continue
		p = hit.position
		if p.y < 2.6 or p.y > 8.5:
			continue
		# Walk out to the eaves.
		for j in 9:
			var q := p - dir*0.32
			var edge := _ray(q + Vector3.UP*0.42, q - Vector3.UP*0.55)
			if edge.is_empty() or edge.normal.y < 0.6:
				break
			p = edge.position
		var side := dir.cross(Vector3.UP)*0.18
		if not _ray(p-dir*0.7+Vector3.UP, p-dir*0.7-Vector3.UP).is_empty():
			continue
		if _ray(p+side+Vector3.UP*0.16,p+side-Vector3.UP*0.16).is_empty() or _ray(p-side+Vector3.UP*0.16,p-side-Vector3.UP*0.16).is_empty():
			continue
		if not _ray(eye,p+Vector3.UP*2.0).is_empty():
			continue
		global_position = p
		look_at(p-dir)
		show()
		return
	sweep += 0.37

func _physics_process(dt: float) -> void:
	var eye := cam.global_position
	if not visible:
		wait -= dt
		if wait > 0:
			return
		_perch(eye)
		wait = 0.8
		if not visible:
			return
	var local := to_local(eye)
	if local.length() > 32:
		reset_perch()
		relocating = true
		return
	elapsed += dt
	var near := local.length() < 9 and local.z < -0.65 and elapsed > 1.4
	var end := eye + (global_position + Vector3.UP*2 - eye).normalized()*0.97
	var bend := Vector3(0,2.52,-1.3)
	if near:
		near = _ray(to_global(bend),eye).is_empty()
	# Hesitate over the eaves, then cross the last few metres in a single jerk.
	var speed := 0.46 if reach < 0.46 else (0.13 if reach < 0.60 else 1.95)
	if near and reach < 0.6 and reach + dt*speed >= 0.6:
		next_click = elapsed
	reach = move_toward(reach, 1.0 if near else 0.0, dt*(speed if near else 0.85))
	if near:
		target = target.lerp(to_local(end),1.0-exp(-dt*5))
	var k := smoothstep(0.56,1,reach)
	var rise := smoothstep(0.0,0.44,reach)
	var perch := REST.lerp(Vector3(0.24,2.95,-1.34),rise)
	head.position = perch.lerp(target,k) + Vector3(0.018*sin(elapsed*1.6),0.023*sin(elapsed*2),0)
	for wing in wings:
		var side := signf(wing.position.x)
		wing.rotation.z = side*(0.12+0.53*rise-0.24*k+side*0.17+0.025*sin(elapsed*4+side))
	var gaze := eye-head.global_position
	if gaze.length() > 0.01:
		head.look_at(eye,Vector3.UP if absf(gaze.normalized().y)<0.999 else Vector3.FORWARD)
		head.rotate_object_local(Vector3.UP,2.45*(1-smoothstep(0.23,0.41,reach)))
		tilt = lerpf(tilt, 2.72 if reach > 0.61 else -0.51, 1-exp(-dt*17))
		head.rotate_object_local(Vector3.BACK, tilt + 0.018*sin(elapsed*3))
	neck.set_instance_shader_parameter("chin",head.position)
	neck.set_instance_shader_parameter("arch",Vector3(-0.53,3.0,-0.93).lerp(bend,k))
	if elapsed >= next_click and local.length() < 18:
		clicks.pitch_scale = randf_range(0.86,1.05)
		clicks.play()
		next_click = elapsed + randf_range(4,8)
	var gape := 0.13 + smoothstep(0.43,0.97,reach)*0.87
	if clicks.playing:
		var t := clicks.get_playback_position()*clicks.pitch_scale
		for strike in STRIKES:
			gape = minf(gape,0.28+absf(t-strike)*13)
	face.set_instance_shader_parameter("gape",gape)

func _build() -> void:
	Model.part(self,"Roost")
	neck = Model.part(self,"Cervical")
	for s: int in [-1,1]:
		var wing := Model.part(self,"LeftWing" if s<0 else "RightWing")
		wing.position = Vector3(s*0.28,1.95,-0.27)
		wings.append(wing)
	add_child(head)
	face = Model.part(head,"Heron")
	face.scale = Vector3(1.93,2.08,1.96)
	head.add_child(clicks)
	clicks.stream = _clatter()
	clicks.bus = &"SFX"
	clicks.unit_size = 5
	clicks.max_distance = 23
	clicks.volume_db = -6

func _clatter() -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(2*wav.mix_rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = 97
	for strike in STRIKES:
		var pitch := rng.randf_range(0.87,1.15)
		for i in 1500:
			var t := i/22050.0
			var v := 0.38*sin(t*5600*pitch)+0.26*sin(t*15400*pitch)+rng.randf_range(-0.35,0.35)
			data.encode_s16(2*(int(strike*22050)+i),int(32000*v*exp(-t*95)))
	wav.data = data
	return wav

