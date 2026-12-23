## Brutus — Młody's black shaggy mutt ("kudłaty burek"), Labrador-sized with long shaggy fur.
## Lives in the twin-duplex yard beside Młody (child of Main, finds ../Mlody).
## Runs (trot & rotary gallop zoomies), sniffs, jumps ballistically, wags his plumed tail,
## opens his jaw when panting/barking, plays 3D spatial barks, and reacts when Młody yells
## "Brutus, spierdalaj!".
extends Node3D

const DISPLAY_NAME := "Brutus"
const BARK_PATHS := [
	"res://characters/brutus/bark_1.mp3",
	"res://characters/brutus/bark_2.mp3",
	"res://characters/brutus/bark_3.mp3",
	"res://characters/brutus/bark_4.mp3",
	"res://characters/brutus/bark_5.mp3",
]
const PANT_PATH := "res://characters/brutus/pant.mp3"
var bark_streams: Array[AudioStream] = []

# Safe local yard bounds in Młody's coordinate frame (house x=-0.5, hedge x=+4.4, gate z=+4.6).
const YARD_MIN := Vector2(0.32, -2.75)       # his middle; the nose and the tail reach up to 0.95 m from it
const YARD_MAX := Vector2(1.35, 3.60)
const MOUNDS := [Vector2(0.19, 0.44), Vector2(0.19, -2.41)]

const TROT_SPEED := 2.05
const RUN_SPEED := 4.25
const TURN_SPEED := 6.8
const GRAVITY := 11.5
const SCOLD_DIST := 1.65
const SCOLD_PLAYER_RANGE := 18.0
const GATE_GREET_RANGE := 7.2

var model: Node3D
var body: Node3D
var neck: Node3D
var head: Node3D
var jaw: Node3D
var tail: Node3D
var tail_tip: Node3D
var ear_l: Node3D
var ear_r: Node3D
var leg_fl: Node3D
var leg_fr: Node3D
var leg_bl: Node3D
var leg_br: Node3D
var shin_fl: Node3D
var shin_fr: Node3D
var shin_bl: Node3D
var shin_br: Node3D

var fur_mat: ShaderMaterial
var voice: AudioStreamPlayer3D
var pant_audio: AudioStreamPlayer3D
var tag: Label3D

var mlody: Node3D
var atmosphere: Node

var state := "idle"          # idle, sniff, trot, run, jump, bark, scolded
var state_time := 0.0
var state_len := 2.5
var target_local := Vector2(2.2, 1.4)
var gait_phase := 0.0
var elapsed := 0.0
var cur_speed := 0.0

# Jump physics
var jump_y := 0.0
var jump_vy := 0.0
var jump_windup := 0.0
var jump_launched := false
var jump_barked := false
var post_jump_state := "run"

# Bark / jaw / scold timing
var bark_timer := 0.0
var bark_count := 0
var jaw_open := 0.0
var bark_cooldown := 3.5
var scold_cooldown := 11.0
var pant_cooldown := 4.0
var head_tilt := 0.0
var head_tilt_goal := 0.0
var tilt_timer := 2.0
var frozen := false
var damp := 0.0


func _ready() -> void:
	mlody = get_parent().get_node_or_null("Mlody") if get_parent() else null
	atmosphere = get_parent().get_node_or_null("Atmosphere") if get_parent() else null
	if Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--shots=")):
		frozen = true

	model = load("res://characters/brutus/brutus.glb").instantiate()
	add_child(model)
	_setup_materials()

	body = model.find_child("Body", true, false)
	neck = model.find_child("Neck", true, false)
	head = model.find_child("Head", true, false)
	jaw = model.find_child("Jaw", true, false)
	tail = model.find_child("Tail", true, false)
	tail_tip = model.find_child("TailTip", true, false)
	ear_l = model.find_child("ear_l", true, false)
	ear_r = model.find_child("ear_r", true, false)
	leg_fl = model.find_child("leg_fl", true, false)
	leg_fr = model.find_child("leg_fr", true, false)
	leg_bl = model.find_child("leg_bl", true, false)
	leg_br = model.find_child("leg_br", true, false)
	shin_fl = model.find_child("shin_fl", true, false)
	shin_fr = model.find_child("shin_fr", true, false)
	shin_bl = model.find_child("shin_bl", true, false)
	shin_br = model.find_child("shin_br", true, false)

	for p in BARK_PATHS:
		var s := load(p) as AudioStream
		if s:
			bark_streams.append(s)

	voice = AudioStreamPlayer3D.new()
	voice.bus = &"SFX"
	voice.unit_size = 5.5
	voice.max_distance = 48.0
	voice.volume_db = -1.5
	voice.position = Vector3(0, 0.58, 0.45)
	add_child(voice)

	pant_audio = AudioStreamPlayer3D.new()
	pant_audio.bus = &"SFX"
	pant_audio.stream = load(PANT_PATH) as AudioStream
	pant_audio.unit_size = 2.5
	pant_audio.max_distance = 12.0
	pant_audio.volume_db = -12.0
	pant_audio.position = Vector3(0, 0.58, 0.45)
	add_child(pant_audio)

	tag = Label3D.new()
	tag.text = DISPLAY_NAME
	tag.position.y = 0.96
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 28
	tag.pixel_size = 0.0024
	tag.outline_size = 7
	tag.visibility_range_end = 9.0
	tag.visibility_range_end_margin = 2.0
	add_child(tag)

	_pick_new_target(false)
	_enter_state("trot", randf_range(2.2, 4.0))


func _setup_materials() -> void:
	fur_mat = ShaderMaterial.new()
	fur_mat.shader = preload("res://characters/brutus/fur.gdshader")
	var fur_tex := load("res://characters/brutus/fur_tuft.png") as Texture2D
	if fur_tex:
		fur_mat.set_shader_parameter("fur_tex", fur_tex)

	var under := StandardMaterial3D.new()
	under.vertex_color_use_as_albedo = true
	under.roughness = 0.90
	under.metallic_specular = 0.22

	var eye := StandardMaterial3D.new()
	var eye_tex := load("res://characters/brutus/eye_tex.png") as Texture2D
	if eye_tex:
		eye.albedo_texture = eye_tex
	else:
		eye.albedo_color = Color(0.14, 0.06, 0.025)
	eye.roughness = 0.04
	eye.metallic_specular = 0.95
	eye.clearcoat_enabled = true
	eye.clearcoat = 1.0
	eye.clearcoat_roughness = 0.02

	var eyelid := StandardMaterial3D.new()
	eyelid.albedo_color = Color(0.012, 0.012, 0.014)
	eyelid.roughness = 0.85

	var nose := StandardMaterial3D.new()
	nose.albedo_color = Color(0.015, 0.014, 0.016)
	nose.roughness = 0.26
	nose.metallic_specular = 0.65
	var nose_nor := load("res://characters/brutus/nose_nor.png") as Texture2D
	if nose_nor:
		nose.normal_enabled = true
		nose.normal_texture = nose_nor
		nose.normal_scale = 0.45

	var tongue := StandardMaterial3D.new()
	tongue.albedo_color = Color(0.56, 0.14, 0.16)
	tongue.roughness = 0.22
	tongue.clearcoat_enabled = true
	tongue.clearcoat = 0.65

	var mouth := StandardMaterial3D.new()
	mouth.albedo_color = Color(0.012, 0.007, 0.008)
	mouth.roughness = 0.90

	var tooth := StandardMaterial3D.new()
	tooth.albedo_color = Color(0.86, 0.82, 0.72)
	tooth.roughness = 0.28

	var collar := StandardMaterial3D.new()
	collar.albedo_color = Color(0.11, 0.042, 0.022)
	collar.roughness = 0.62

	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.68, 0.48, 0.16)
	brass.metallic = 0.88
	brass.roughness = 0.30

	var paw := StandardMaterial3D.new()
	paw.albedo_color = Color(0.018, 0.016, 0.016)
	paw.roughness = 0.72

	var by_name := {
		"Coat": fur_mat,
		"Undercoat": under,
		"Eye": eye,
		"Eyelid": eyelid,
		"Nose": nose,
		"Tongue": tongue,
		"Mouth": mouth,
		"Tooth": tooth,
		"Collar": collar,
		"Brass": brass,
		"PawPad": paw,
	}
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(s)
			if src and by_name.has(src.resource_name):
				mi.set_surface_override_material(s, by_name[src.resource_name])


func _mode() -> String:
	if atmosphere == null and get_parent():
		atmosphere = get_parent().get_node_or_null("Atmosphere")
	if atmosphere == null:
		return "day"
	var m = atmosphere.get("mode")
	return String(m) if m != null else "day"


func _yard_origin() -> Vector3:
	return mlody.global_position if mlody else global_position


func _to_yard(world_p: Vector3) -> Vector2:
	if mlody:
		var lp := mlody.to_local(world_p)
		return Vector2(lp.x, lp.z)
	return Vector2(world_p.x, world_p.z)


func _from_yard(p2: Vector2, y := 0.0) -> Vector3:
	if mlody:
		return mlody.to_global(Vector3(p2.x, y, p2.y))
	return Vector3(p2.x, y, p2.y)


func _mlody_local() -> Vector2:
	if mlody and mlody.get("actor"):
		var a: Node3D = mlody.actor
		return Vector2(a.position.x, a.position.z)
	return Vector2(0.0, 0.0)


func _pick_new_target(away_from_mlody := false) -> void:
	var mp := _mlody_local()
	for _attempt in 16:
		var cand := Vector2(randf_range(YARD_MIN.x, YARD_MAX.x), randf_range(YARD_MIN.y, YARD_MAX.y))
		var too_close := false
		for m in MOUNDS:
			if cand.distance_to(m) < 0.72:
				too_close = true
		if away_from_mlody and cand.distance_to(mp) < 2.2:
			too_close = true
		elif cand.distance_to(mp) < 0.95:
			too_close = true
		if not too_close:
			target_local = cand
			return
	target_local = Vector2(1.3, 2.85) if mp.y < 0.0 else Vector2(1.3, -2.1)


func _enter_state(s: String, dur: float) -> void:
	state = s
	state_time = 0.0
	state_len = dur
	if s == "jump":
		jump_windup = 0.14
		jump_launched = false
		jump_barked = false
		jump_vy = randf_range(3.2, 4.0)
	elif s == "bark":
		bark_count = 0
		bark_timer = 0.05


func _play_bark(playful := false) -> void:
	if bark_streams.is_empty():
		jaw_open = 0.50
		return
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_to(global_position) > 52.0:
		return
	voice.stream = bark_streams.pick_random()
	voice.pitch_scale = randf_range(0.95, 1.05) if playful else randf_range(0.90, 1.00)
	voice.volume_db = randf_range(-2.0, 0.0)
	voice.play()
	jaw_open = 0.50
	bark_cooldown = randf_range(3.2, 7.5)


func _try_scold() -> void:
	if scold_cooldown > 0.0 or mlody == null or not mlody.has_method("scold_brutus"):
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position) > SCOLD_PLAYER_RANGE:
		return
	var my_l := _to_yard(global_position)
	var mp := _mlody_local()
	if my_l.distance_to(mp) > 3.6:
		return
	mlody.scold_brutus()
	scold_cooldown = randf_range(16.0, 32.0)
	_pick_new_target(true)
	_enter_state("scolded", 0.55)
	_play_bark(true)


func _steer_toward(goal2: Vector2, speed: float, dt: float) -> float:
	var my_l := _to_yard(global_position)
	var diff := goal2 - my_l
	var dist := diff.length()
	if dist < 0.05:
		cur_speed = lerpf(cur_speed, 0.0, clampf(dt * 8.0, 0.0, 1.0))
		return dist

	var dir := diff / dist
	# Keep softly clear of Młody's legs unless darting past
	var mp := _mlody_local()
	var to_m := my_l - mp
	var md := to_m.length()
	if md < 1.05 and md > 0.01:
		dir = (dir + (to_m / md) * (1.05 - md) * 1.4).normalized()

	# Short raycast obstacle check inside yard
	var world_dir := Vector3(dir.x, 0.0, dir.y)
	if mlody:
		world_dir = (mlody.global_basis * world_dir).normalized()
	var space := get_world_3d().direct_space_state
	var origin := global_position + Vector3(0, 0.38, 0)
	var q := PhysicsRayQueryParameters3D.create(origin, origin + world_dir * 0.72, 1)
	if not space.intersect_ray(q).is_empty():
		_pick_new_target(false)

	var want_yaw := atan2(world_dir.x, world_dir.z)
	rotation.y = lerp_angle(rotation.y, want_yaw, clampf(dt * TURN_SPEED, 0.0, 1.0))
	cur_speed = lerpf(cur_speed, speed, clampf(dt * 6.5, 0.0, 1.0))
	var step := minf(cur_speed * dt, dist)
	var fwd := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	var next_p := global_position + fwd * step
	var next_l := _to_yard(next_p)
	next_l.x = clampf(next_l.x, YARD_MIN.x, YARD_MAX.x)
	next_l.y = clampf(next_l.y, YARD_MIN.y, YARD_MAX.y)
	var clamped := _from_yard(next_l, _yard_origin().y)
	global_position.x = clamped.x
	global_position.z = clamped.z
	return dist


func _physics_process(delta: float) -> void:
	elapsed += delta
	bark_cooldown = maxf(0.0, bark_cooldown - delta)
	scold_cooldown = maxf(0.0, scold_cooldown - delta)
	pant_cooldown = maxf(0.0, pant_cooldown - delta)
	jaw_open = lerpf(jaw_open, 0.0, clampf(delta * 5.2, 0.0, 1.0))

	# Weather-reactive wet coat
	var mode := _mode()
	var target_damp := 0.0 if mode == "day" else (0.85 if mode == "fog" else 0.65)
	damp = lerpf(damp, target_damp, clampf(delta * 2.0, 0.0, 1.0))
	fur_mat.set_shader_parameter("dampness", damp)
	fur_mat.set_shader_parameter("wind_time", elapsed)
	fur_mat.set_shader_parameter("run_flutter", clampf(cur_speed / RUN_SPEED, 0.0, 1.0))

	if not frozen:
		state_time += delta
		_update_ai(delta, mode)
	_animate(delta)


func _update_ai(dt: float, mode: String) -> void:
	var cam := get_viewport().get_camera_3d()
	var player_dist := cam.global_position.distance_to(global_position) if cam else 999.0
	var my_l := _to_yard(global_position)
	var mp := _mlody_local()

	# Periodically Młody snaps "Brutus, spierdalaj!" when Brutus pesters him
	if my_l.distance_to(mp) < SCOLD_DIST and scold_cooldown <= 0.0 and state != "scolded":
		_try_scold()
		return

	match state:
		"idle":
			cur_speed = lerpf(cur_speed, 0.0, clampf(dt * 8.0, 0.0, 1.0))
			if pant_cooldown <= 0.0 and player_dist < 10.0 and pant_audio.stream != null:
				pant_audio.play()
				pant_cooldown = randf_range(3.5, 7.0)
			if state_time >= state_len:
				_choose_next(player_dist, mode)

		"sniff":
			cur_speed = lerpf(cur_speed, 0.0, clampf(dt * 6.0, 0.0, 1.0))
			if state_time >= state_len:
				_choose_next(player_dist, mode)

		"trot":
			var d := _steer_toward(target_local, TROT_SPEED, dt)
			gait_phase += dt * cur_speed * 3.1
			if d < 0.25 or state_time >= state_len:
				_choose_next(player_dist, mode)

		"run":
			var d := _steer_toward(target_local, RUN_SPEED, dt)
			gait_phase += dt * cur_speed * 2.95
			# Spontaneous joyful mid-zoomies leap!
			if jump_y <= 0.001 and state_time > 0.65 and state_time < state_len - 0.5 and randf() < dt * 0.55:
				post_jump_state = "run"
				_enter_state("jump", 1.2)
				return
			if d < 0.35 or state_time >= state_len:
				if randf() < 0.38:
					post_jump_state = "bark"
					_enter_state("jump", 1.2)
				else:
					_choose_next(player_dist, mode)

		"jump":
			if not jump_launched:
				jump_windup -= dt
				if post_jump_state == "run":
					_steer_toward(target_local, RUN_SPEED * 0.45, dt)
				if jump_windup <= 0.0:
					jump_launched = true
					state_time = 0.0
			else:
				if post_jump_state == "run":
					_steer_toward(target_local, RUN_SPEED * 0.85, dt)
				jump_y += jump_vy * dt
				jump_vy -= GRAVITY * dt
				if not jump_barked and jump_vy < 0.4 and bark_cooldown <= 0.2:
					jump_barked = true
					_play_bark(true)
				if jump_y <= 0.0:
					jump_y = 0.0
					jump_vy = 0.0
					if post_jump_state == "bark":
						_enter_state("bark", randf_range(1.6, 2.8))
					else:
						_pick_new_target(false)
						_enter_state("run", randf_range(1.5, 2.8))

		"bark":
			cur_speed = lerpf(cur_speed, 0.0, clampf(dt * 9.0, 0.0, 1.0))
			# Face either the player at the gate or Młody when barking
			var look_target := cam.global_position if (cam and player_dist < GATE_GREET_RANGE) else _from_yard(mp)
			var to_t := look_target - global_position
			if Vector2(to_t.x, to_t.z).length() > 0.2:
				rotation.y = lerp_angle(rotation.y, atan2(to_t.x, to_t.z), clampf(dt * 6.5, 0.0, 1.0))
			bark_timer -= dt
			if bark_timer <= 0.0 and bark_count < 3:
				_play_bark(player_dist < GATE_GREET_RANGE and mode == "day")
				bark_count += 1
				bark_timer = randf_range(0.55, 1.05)
				if my_l.distance_to(mp) < 3.4 and randf() < 0.55:
					_try_scold()
					return
			if state_time >= state_len:
				_choose_next(player_dist, mode)

		"scolded":
			# Startled hop backward/away from Młody, then sprint off across the yard!
			_steer_toward(target_local, RUN_SPEED * 1.12, dt)
			gait_phase += dt * cur_speed * 3.1
			if state_time >= state_len:
				_enter_state("run", randf_range(2.2, 3.6))


func _choose_next(player_dist: float, mode: String) -> void:
	var roll := randf()
	# Player right outside the fence gate: come greet, jump & bark!
	if player_dist < GATE_GREET_RANGE and roll < 0.55:
		target_local = Vector2(clampf(_to_yard(get_viewport().get_camera_3d().global_position).x, 0.4, 1.3), 3.35)
		if roll < 0.28 and bark_cooldown <= 0.5:
			post_jump_state = "bark"
			_enter_state("run", 1.8)
		else:
			_enter_state("bark", randf_range(1.6, 2.9))
		return

	if mode == "night":
		# Alert yard guard at night: patrols more, deeper barks at the dark
		if roll < 0.42:
			_pick_new_target(false)
			_enter_state("trot", randf_range(2.2, 4.2))
		elif roll < 0.65 and bark_cooldown <= 0.0:
			_enter_state("bark", randf_range(1.4, 2.4))
		elif roll < 0.84:
			_enter_state("idle", randf_range(2.2, 4.2))
		else:
			_pick_new_target(false)
			_enter_state("run", randf_range(1.4, 2.6))
		return

	# Daytime lively playful village burek!
	if roll < 0.34:
		_pick_new_target(false)
		_enter_state("run", randf_range(1.8, 3.4))
	elif roll < 0.54:
		_pick_new_target(false)
		_enter_state("trot", randf_range(2.4, 4.6))
	elif roll < 0.68:
		post_jump_state = "run"
		_enter_state("jump", 1.2)
	elif roll < 0.82:
		_enter_state("sniff", randf_range(2.0, 3.8))
	elif roll < 0.92 and bark_cooldown <= 0.0:
		_enter_state("bark", randf_range(1.5, 2.6))
	else:
		_enter_state("idle", randf_range(1.6, 3.2))


func _animate(dt: float) -> void:
	var k := clampf(dt * 12.0, 0.0, 1.0)
	var base_y := _yard_origin().y
	global_position.y = base_y + jump_y

	var body_y := 0.0
	var body_pitch := 0.0
	var body_roll := 0.0
	var neck_pitch := 0.0
	var head_pitch := 0.0
	var head_yaw := 0.0
	var wag_speed := 4.5
	var wag_amp := 0.28
	var tail_pitch := -0.05
	var ear_flop := 0.0
	var pant_jaw := 0.0

	var fl_x := 0.0
	var fr_x := 0.0
	var bl_x := 0.0
	var br_x := 0.0
	var sfl_x := 0.0
	var sfr_x := 0.0
	var sbl_x := 0.0
	var sbr_x := 0.0

	# Curious head tilt
	tilt_timer -= dt
	if tilt_timer <= 0.0:
		head_tilt_goal = 0.0 if absf(head_tilt_goal) > 0.05 else randf_range(-0.26, 0.26)
		tilt_timer = randf_range(1.6, 4.2)
	head_tilt = lerpf(head_tilt, head_tilt_goal, clampf(dt * 4.5, 0.0, 1.0))

	match state:
		"idle":
			body_y = 0.008 * sin(elapsed * 4.5)
			pant_jaw = 0.14 + 0.08 * sin(elapsed * 11.0)
			wag_speed = 5.5
			wag_amp = 0.34
			ear_flop = 0.05 * sin(elapsed * 2.2)

		"sniff":
			body_y = -0.032 + 0.006 * sin(elapsed * 6.0)
			body_pitch = 0.14
			neck_pitch = 0.56
			head_pitch = 0.32 + 0.08 * sin(elapsed * 10.5)
			head_yaw = 0.16 * sin(elapsed * 3.1)
			wag_speed = 8.0
			wag_amp = 0.24
			tail_pitch = 0.12

		"trot":
			var ph := gait_phase
			var a := sin(ph)
			var b := sin(ph + PI)
			body_y = 0.022 * absf(sin(ph)) - 0.008
			body_pitch = 0.04 * cos(ph * 2.0)
			body_roll = 0.035 * a
			fl_x = -0.42 * a; br_x = -0.38 * a
			fr_x = -0.42 * b; bl_x = -0.38 * b
			sfl_x = maxf(0.0, a) * 0.52; sbr_x = -maxf(0.0, a) * 0.36
			sfr_x = maxf(0.0, b) * 0.52; sbl_x = -maxf(0.0, b) * 0.36
			neck_pitch = 0.08 + 0.04 * sin(ph * 2.0)
			head_pitch = -0.06
			ear_flop = 0.14 * absf(a)
			wag_speed = 9.0
			wag_amp = 0.36
			pant_jaw = 0.12

		"run", "scolded":
			# Lively bounding rotary gallop!
			var ph := gait_phase
			var f1 := sin(ph)
			var f2 := sin(ph + 0.42)
			var r1 := sin(ph + PI + 0.18)
			var r2 := sin(ph + PI + 0.55)
			body_y = 0.052 * maxf(0.0, sin(ph + 0.3)) - 0.015
			body_pitch = 0.15 * cos(ph)
			fl_x = -0.72 * f1; fr_x = -0.72 * f2
			bl_x = -0.68 * r1; br_x = -0.68 * r2
			sfl_x = maxf(0.0, f1) * 0.85; sfr_x = maxf(0.0, f2) * 0.85
			sbl_x = -maxf(0.0, r1) * 0.55; sbr_x = -maxf(0.0, r2) * 0.55
			neck_pitch = 0.14 - 0.06 * cos(ph)
			head_pitch = -0.10
			tail_pitch = 0.10 if state == "scolded" else -0.12
			ear_flop = (-0.28 if state == "scolded" else 0.24) + 0.16 * absf(cos(ph))
			wag_speed = 13.0
			wag_amp = 0.42
			pant_jaw = 0.22

		"jump":
			if not jump_launched:
				# Crouch anticipation before springing upward
				body_y = -0.095
				body_pitch = -0.14
				fl_x = 0.35; fr_x = 0.35
				bl_x = -0.45; br_x = -0.45
				sfl_x = 0.55; sfr_x = 0.55
				sbl_x = -0.45; sbr_x = -0.45
				neck_pitch = -0.15
				ear_flop = -0.18
			else:
				# Ballistic arc: pitch nose up on launch, tuck legs, fly ears!
				body_pitch = clampf(-jump_vy * 0.16, -0.45, 0.42)
				fl_x = -0.65 if jump_vy > 0.0 else 0.42
				fr_x = -0.58 if jump_vy > 0.0 else 0.48
				bl_x = 0.62 if jump_vy > 0.0 else -0.42
				br_x = 0.58 if jump_vy > 0.0 else -0.36
				sfl_x = 0.72 if jump_vy > 0.0 else 0.20
				sfr_x = 0.68 if jump_vy > 0.0 else 0.22
				sbl_x = -0.35 if jump_vy > 0.0 else -0.15
				sbr_x = -0.32 if jump_vy > 0.0 else -0.12
				ear_flop = clampf(0.45 + jump_vy * 0.12, 0.15, 0.75)
				wag_speed = 14.0
				wag_amp = 0.52
				pant_jaw = 0.28

		"bark":
			var recoil := jaw_open * 0.26
			body_y = -0.025 + recoil * 0.05
			body_pitch = -0.10 - recoil * 0.22
			neck_pitch = -0.18 - recoil * 0.35
			head_pitch = -0.12 - recoil * 0.30
			fl_x = -0.22; fr_x = -0.22
			bl_x = 0.18; br_x = 0.18
			ear_flop = -0.15 - recoil * 0.2
			wag_speed = 11.5
			wag_amp = 0.44
			tail_pitch = -0.20

	# Track player or Młody subtly when calm
	if state in ["idle", "bark"]:
		var cam := get_viewport().get_camera_3d()
		var look_at_p: Vector3 = cam.global_position if (cam and cam.global_position.distance_to(global_position) < 9.0) else _from_yard(_mlody_local(), 1.2)
		var local_t := to_local(look_at_p) - Vector3(0, 0.62, 0.42)
		if local_t.z > 0.05:
			head_yaw = clampf(atan2(local_t.x, local_t.z), -0.65, 0.65)
			head_pitch += clampf(-atan2(local_t.y, Vector2(local_t.x, local_t.z).length()), -0.35, 0.25) * 0.55

	body.position.y = lerpf(body.position.y, 0.39 + body_y, k)
	body.rotation.x = lerpf(body.rotation.x, body_pitch, k)
	body.rotation.z = lerpf(body.rotation.z, body_roll, k)
	neck.rotation.x = lerpf(neck.rotation.x, neck_pitch, k)
	head.rotation.x = lerpf(head.rotation.x, head_pitch, k)
	head.rotation.y = lerp_angle(head.rotation.y, head_yaw, k)
	head.rotation.z = lerpf(head.rotation.z, head_tilt if state == "idle" else 0.0, k)

	var wag := sin(elapsed * wag_speed) * wag_amp
	tail.rotation.z = wag
	tail.rotation.x = lerpf(tail.rotation.x, tail_pitch, k)
	tail_tip.rotation.z = sin(elapsed * wag_speed - 0.65) * wag_amp * 0.72

	ear_l.rotation.z = lerpf(ear_l.rotation.z, ear_flop, k)
	ear_r.rotation.z = lerpf(ear_r.rotation.z, -ear_flop, k)
	jaw.rotation.x = lerpf(jaw.rotation.x, maxf(jaw_open, pant_jaw), clampf(dt * 14.0, 0.0, 1.0))

	leg_fl.rotation.x = lerpf(leg_fl.rotation.x, fl_x, k)
	leg_fr.rotation.x = lerpf(leg_fr.rotation.x, fr_x, k)
	leg_bl.rotation.x = lerpf(leg_bl.rotation.x, bl_x, k)
	leg_br.rotation.x = lerpf(leg_br.rotation.x, br_x, k)
	shin_fl.rotation.x = lerpf(shin_fl.rotation.x, sfl_x, k)
	shin_fr.rotation.x = lerpf(shin_fr.rotation.x, sfr_x, k)
	shin_bl.rotation.x = lerpf(shin_bl.rotation.x, sbl_x, k)
	shin_br.rotation.x = lerpf(shin_br.rotation.x, sbr_x, k)
