extends Node3D

## A one-time cinematic at the end of the DLC conversation.
const MODEL := "res://dlc_mosciska/zenon_creature_model.bin"
const Ritual := preload("res://dlc_mosciska/ritual_scene.gd")
const IMPACT := 1.15
const RUN_START := 2.45
const RUN_TIME := 10.5
const WATCH_TIME := 7.0

var player: CharacterBody3D
var actor: Node3D
var cam: Camera3D
var creature: Node3D
var creature_skeleton: Skeleton3D
var bone_rest: Dictionary = {}
var stain: Node3D
var light: OmniLight3D
var active := false
var resolved := false
var pending := false
var elapsed := 0.0
var pending_time := 0.0
var burst_mask := 0
var origin := Vector3.ZERO
var direction := Vector3.FORWARD
var fall_direction := Vector3.FORWARD
var launch := Vector3.ZERO
var attack_side := Vector3.RIGHT
var landing := Vector3.ZERO
var camera_start := Vector3.ZERO
var actor_transform := Transform3D.IDENTITY
var camera_transform := Transform3D.IDENTITY
var camera_basis := Basis.IDENTITY
var physics_was_on := true
var input_was_on := true
var unhandled_was_on := true
var blood := StandardMaterial3D.new()
var rng := RandomNumberGenerator.new()
var ritual: Ritual
var escaping := false
var escape_elapsed := 0.0
var escape_curve: Curve3D
var final_curve: Curve3D
var fade_layer: CanvasLayer
var escape_fade: ColorRect
var escape_basis := Basis.IDENTITY
var camera_fov := 70.0
var hiding := false
var prayer_locked := false
var hidden_camera_y := 1.65
var feed_clock := 0.0
var feed_tick := 0.0
var ritual_clock := 0.0
var ritual_tick := 0.0

func setup(who: CharacterBody3D, forester: Node3D) -> void:
	player = who
	actor = forester
	rng.seed = 192834
	blood.albedo_color = Color("570b0b")
	blood.roughness = 0.38
	blood.cull_mode = BaseMaterial3D.CULL_DISABLED

func _prepare() -> bool:
	if not is_instance_valid(actor) or not is_instance_valid(player):
		return false
	origin = actor.global_position
	direction = origin - player.global_position
	direction.y = 0.0
	if direction.length_squared() < 0.01:
		direction = Vector3.FORWARD
	direction = direction.normalized()
	fall_direction = actor.global_basis.z
	fall_direction.y = 0.0
	if fall_direction.length_squared() < 0.01:
		fall_direction = direction
	fall_direction = fall_direction.normalized()
	attack_side = fall_direction.cross(Vector3.UP).normalized()
	if attack_side.dot(player.global_position - origin) > 0.0:
		attack_side = -attack_side
	landing = origin + fall_direction * 2.05 + attack_side * 0.48
	launch = landing + attack_side * 3.8 + fall_direction * 1.8
	actor_transform = actor.global_transform
	return true

func _make_creature() -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var data := FileAccess.get_file_as_bytes(MODEL)
	if data.is_empty() or doc.append_from_buffer(data, "", state) != OK:
		push_warning("Nie udało się wczytać modelu stwora.")
		return
	var model := doc.generate_scene(state) as Node3D
	if model == null:
		return
	creature = Node3D.new()
	add_child(creature)
	creature.add_child(model)
	creature.scale = Vector3.ONE * 1.85
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		creature_skeleton = skeletons[0] as Skeleton3D
		bone_rest.clear()
		for i in creature_skeleton.get_bone_count():
			bone_rest[creature_skeleton.get_bone_name(i)] = {
				"index": i,
				"local": creature_skeleton.get_bone_rest(i).basis.get_rotation_quaternion(),
				"global": creature_skeleton.get_bone_global_rest(i).basis.orthonormalized()
			}

## Angles are expressed in the model's rest coordinate system.
func _bend_bone(bone: String, angles: Vector3) -> void:
	if not is_instance_valid(creature_skeleton) or not bone_rest.has(bone):
		return
	var rest: Dictionary = bone_rest[bone]
	var frame: Basis = rest["global"]
	var turn := Basis.from_euler(angles)
	var local_turn := frame.inverse() * turn * frame
	var initial: Quaternion = rest["local"]
	creature_skeleton.set_bone_pose_rotation(rest["index"], initial * local_turn.get_rotation_quaternion())

func _animate_creature(t: float) -> void:
	var windup := smoothstep(0.08, 0.42, t) * (1.0 - smoothstep(0.48, 0.85, t))
	var leap := smoothstep(0.42, 0.76, t) * (1.0 - smoothstep(1.15, 1.65, t))
	var attack := smoothstep(1.55, 1.95, t)
	# Separate, short alternating strikes keep the head and arms readable.
	var strike_l := 0.0
	var strike_r := 0.0
	for hit in [1.95, 2.65, 3.40, 4.05]:
		var phase := smoothstep(hit - 0.19, hit, t) * (1.0 - smoothstep(hit, hit + 0.28, t))
		if int(round((hit - 1.95) / 0.73)) % 2 == 0:
			strike_l += phase
		else:
			strike_r += phase
	_bend_bone("Hips", Vector3.ZERO)
	_bend_bone("Spine", Vector3(0.18 * windup + 0.23 * leap + 0.94 * attack, 0, 0))
	_bend_bone("Chest", Vector3(0.08 * windup + 0.15 * leap + 0.46 * attack, (strike_r - strike_l) * 0.28, 0))
	_bend_bone("Neck", Vector3(-0.15 * windup + 0.16 * attack, 0, 0))
	_bend_bone("Head", Vector3(-0.13 * windup + 0.20 * (strike_l + strike_r), 0, 0))
	for side in [".L", ".R"]:
		var sign_side := 1.0 if side == ".L" else -1.0
		var hit: float = strike_l if side == ".L" else strike_r
		var swing := 0.0
		_bend_bone("UpperArm" + side, Vector3(0.55 * windup - 1.85 * leap - 1.30 * attack - 0.80 * hit + 0.60 * swing, 0, sign_side * (0.18 + 0.48 * leap + 0.20 * hit)))
		_bend_bone("Forearm" + side, Vector3(-0.42 * leap - 0.32 * attack + 0.40 * hit, 0, 0))
		_bend_bone("Hand" + side, Vector3(0.20 * hit, 0, 0))
		_bend_bone("Thigh" + side, Vector3(-0.48 * windup - 0.40 * leap - 0.72 * attack + 0.65 * swing, 0, 0))
		_bend_bone("Shin" + side, Vector3(0.80 * windup + 0.48 * leap + 1.36 * attack + 0.35 * absf(swing), 0, 0))
		_bend_bone("Foot" + side, Vector3(-0.25 * leap, 0, 0))

func start() -> void:
	if active or resolved or not _prepare():
		return
	cam = player.get("cam") as Camera3D
	if cam == null:
		return
	_make_creature()
	pending = false
	active = true
	elapsed = 0.0
	burst_mask = 0
	camera_transform = cam.transform
	camera_fov = cam.fov
	camera_start = cam.global_position
	camera_basis = cam.global_basis
	physics_was_on = player.is_physics_processing()
	input_was_on = player.is_processing_input()
	unhandled_was_on = player.is_processing_unhandled_input()
	player.set_physics_process(false)
	player.set_process_input(false)
	player.set_process_unhandled_input(false)
	add_to_group("modal")
	light = OmniLight3D.new()
	light.light_color = Color("ae6240")
	light.light_energy = 1.8
	light.omni_range = 6.0
	light.omni_attenuation = 0.7
	add_child(light)
	light.global_position = origin + Vector3.UP * 2.0
	_update_creature(0.0)

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if (escaping or resolved) and is_instance_valid(creature):
		feed_clock += delta
		feed_tick += delta
		if feed_tick >= 1.0 / 24.0:
			feed_tick = 0.0
			_animate_creature(1.95 + fmod(feed_clock, 2.9))
	if prayer_locked and is_instance_valid(player):
		if not is_instance_valid(ritual) or not ritual.is_prayer_cutscene_active():
			prayer_locked = false
			player.set_physics_process(physics_was_on)
		else:
			player.set_physics_process(false)
			player.velocity = Vector3.ZERO
	if resolved and hiding and not prayer_locked and is_instance_valid(player) and is_instance_valid(cam):
		var flat := player.global_position - Ritual.COVER
		flat.y = 0.0
		if flat.length() > 0.65:
			cam.position.y = hidden_camera_y
			hiding = false
	if escaping:
		escape_elapsed += delta
		_update_escape()
		if escape_elapsed >= RUN_TIME + WATCH_TIME:
			_finish_sequence()
		return
	if pending:
		if is_instance_valid(player) and is_instance_valid(actor) and player.global_position.distance_to(actor.global_position) < 14.0:
			pending_time += delta
			if pending_time >= 0.8:
				start()
		else:
			pending_time = 0.0
		return
	if not active:
		return
	elapsed += delta
	_update_creature(elapsed)
	if elapsed >= 0.25 and (burst_mask & 8) == 0:
		burst_mask |= 8
		_scream("ambush_scream_1.mp3", launch + Vector3.UP * 1.4, 0.92)
	if elapsed >= IMPACT and (burst_mask & 1) == 0:
		burst_mask |= 1
		_scream("zenon_voice/zenek7.mp3", origin + Vector3.UP * 1.1, 0.94)
		_splatter(origin + Vector3.UP * 0.9)
		_make_stain()
	if elapsed >= 2.55 and (burst_mask & 2) == 0:
		burst_mask |= 2
		_scream("ambush_scream_2.mp3", origin + Vector3.UP * 0.6, 0.84)
	if elapsed >= 3.65 and (burst_mask & 4) == 0:
		burst_mask |= 4
		_scream("ambush_scream_3.mp3", origin + Vector3.UP * 0.6, 0.91)
	for i in 4:
		var hit_time: float = [1.95, 2.65, 3.40, 4.05][i]
		var flag := 16 << i
		if elapsed >= hit_time and (burst_mask & flag) == 0:
			burst_mask |= flag
			_splatter(origin + fall_direction * 1.15 + Vector3.UP * 0.38)
	_update_camera()
	if elapsed >= RUN_START:
		_begin_escape()

func _update_creature(t: float) -> void:
	var leap := clampf((t - 0.45) / (IMPACT - 0.45), 0.0, 1.0)
	var fall := smoothstep(IMPACT, 1.9, t)
	if is_instance_valid(creature):
		var jump := sin(leap * PI) * 1.55
		var travel := smoothstep(0.0, 1.0, leap)
		creature.global_position = launch.lerp(landing, travel)
		var crouch := smoothstep(1.55, 1.95, t)
		creature.global_position.y = origin.y + jump - 0.08 * fall - 0.23 * crouch
		var face := (origin + fall_direction * 1.18 - creature.global_position)
		face.y = 0.0
		var yaw := atan2(face.x, face.z)
		creature.global_rotation = Vector3(0, yaw, 0)
		_animate_creature(t)
		creature.visible = t >= 0.20
	if is_instance_valid(actor):
		_pose_body(fall)

func _pose_body(fall: float) -> void:
	actor.global_position = actor_transform.origin + fall_direction * (0.25 * fall)
	var yaw := atan2(fall_direction.x, fall_direction.z)
	var fall_basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 1.48)
	actor.global_basis = actor_transform.basis.orthonormalized().slerp(fall_basis, fall)
	if fall >= 1.0 and actor.has_method("pose"):
		actor.call("pose", 0.0, 0.0, 0.0, 0.0)
	actor.visible = true

func _update_camera() -> void:
	if not is_instance_valid(cam):
		return
	var side_view := smoothstep(0.0, 0.85, elapsed)
	var view_pos := origin - attack_side * 3.5 + fall_direction * 0.8 + Vector3.UP * 1.65
	cam.global_position = camera_start.lerp(view_pos, side_view)
	var focus := origin + fall_direction * (0.85 * smoothstep(IMPACT, 1.9, elapsed)) + Vector3.UP * lerpf(1.35, 0.65, smoothstep(IMPACT, 1.9, elapsed))
	if elapsed < IMPACT:
		focus = (launch + Vector3.UP * 1.4).lerp(focus, smoothstep(0.45, IMPACT, elapsed))
	var toward := focus - cam.global_position
	if toward.length_squared() < 0.01:
		return
	var aim := Basis.looking_at(toward, Vector3.UP)
	cam.global_basis = camera_basis.slerp(aim, smoothstep(0.0, 0.42, elapsed))
	var shake := (1.0 - smoothstep(IMPACT, 1.9, elapsed)) * 0.035 if elapsed >= IMPACT else 0.0
	cam.rotate_object_local(Vector3.RIGHT, sin(elapsed * 53.0) * shake)
	cam.rotate_object_local(Vector3.FORWARD, cos(elapsed * 41.0) * shake)

func _make_stain() -> void:
	if is_instance_valid(stain):
		return
	stain = Node3D.new()
	add_child(stain)
	stain.global_position = origin + fall_direction * 1.08 + Vector3.UP * 0.035
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points: Array[Vector3] = []
	var across := fall_direction.cross(Vector3.UP).normalized()
	for i in 48:
		var a := TAU * float(i) / 48.0
		var r := 1.0 + 0.12 * sin(3.0 * a + 0.7) + 0.08 * sin(7.0 * a)
		points.append(fall_direction * cos(a) * 0.76 * r + across * sin(a) * 0.46 * r)
	for i in points.size():
		for p in [Vector3.ZERO, points[(i + 1) % points.size()], points[i]]:
			surface.set_normal(Vector3.UP)
			surface.add_vertex(p)
	var mesh := MeshInstance3D.new()
	mesh.mesh = surface.commit()
	mesh.material_override = blood
	stain.add_child(mesh)
	for i in 18:
		var drop := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = rng.randf_range(0.018, 0.075)
		disc.bottom_radius = disc.top_radius
		disc.height = 0.004
		disc.radial_segments = 10
		drop.mesh = disc
		drop.material_override = blood
		var angle := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(0.75, 1.65)
		drop.position = Vector3(cos(angle) * dist, 0.003, sin(angle) * dist)
		stain.add_child(drop)

func _splatter(at: Vector3) -> void:
	var spray := CPUParticles3D.new()
	spray.emitting = false
	spray.one_shot = true
	spray.amount = 42
	spray.lifetime = 0.85
	spray.explosiveness = 0.95
	spray.direction = Vector3.UP
	spray.spread = 70.0
	spray.initial_velocity_min = 1.1
	spray.initial_velocity_max = 3.8
	spray.gravity = Vector3(0, -9.8, 0)
	var drop := SphereMesh.new()
	drop.radius = 0.025
	drop.height = 0.07
	drop.radial_segments = 6
	drop.rings = 3
	drop.material = blood
	spray.mesh = drop
	add_child(spray)
	spray.global_position = at
	spray.emitting = true
	get_tree().create_timer(1.2).timeout.connect(spray.queue_free)

func _scream(file: String, at: Vector3, pitch: float) -> void:
	var stream := AudioStreamMP3.load_from_file("res://dlc_mosciska/" + file)
	if stream == null:
		return
	var sound := AudioStreamPlayer3D.new()
	sound.bus = &"SFX"
	sound.stream = stream
	sound.pitch_scale = pitch
	sound.unit_size = 5.0
	sound.max_distance = 35.0
	add_child(sound)
	sound.global_position = at
	sound.finished.connect(sound.queue_free)
	sound.play()

func _animate_ritual(delta: float) -> void:
	ritual_clock += delta
	ritual_tick += delta
	if ritual_tick >= 1.0 / 15.0 and is_instance_valid(ritual):
		ritual_tick = 0.0
		ritual.animate(ritual_clock)

func _ensure_ritual() -> void:
	if is_instance_valid(ritual):
		return
	ritual = Ritual.new()
	add_child(ritual)
	ritual.build()

func _begin_escape() -> void:
	if escaping:
		return
	_ensure_ritual()
	feed_clock = maxf(0.0, elapsed - 1.95)
	escaping = true
	escape_elapsed = 0.0
	escape_basis = cam.global_basis
	escape_curve = _make_curve([
		cam.global_position, Vector3(670.8, 1.58, -78.8),
		Ritual.RUN_TURN + Vector3.UP * 1.58, Ritual.RUN_BEND + Vector3.UP * 1.55
	])
	final_curve = _make_curve([
		Ritual.RUN_APPROACH + Vector3.UP * 1.58,
		Ritual.RUN_APPROACH.lerp(Ritual.COVER, 0.5) + Vector3.UP * 1.58,
		Ritual.COVER + Vector3.UP * 0.95
	])
	fade_layer = CanvasLayer.new()
	fade_layer.layer = 90
	add_child(fade_layer)
	escape_fade = ColorRect.new()
	escape_fade.color = Color.BLACK
	escape_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	escape_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	escape_fade.modulate.a = 0.0
	fade_layer.add_child(escape_fade)

func _make_curve(points: Array) -> Curve3D:
	var curve := Curve3D.new()
	curve.bake_interval = 0.12
	for i in points.size():
		var tangent := Vector3.ZERO
		if i > 0 and i < points.size() - 1:
			tangent = (Vector3(points[i + 1]) - Vector3(points[i - 1])) * 0.20
		curve.add_point(points[i], -tangent, tangent)
	return curve

func _update_escape() -> void:
	if not is_instance_valid(cam) or escape_curve == null or final_curve == null:
		return
	# Krótkie wygaszenie skraca przebieg przez głęboką część lasu.
	var cut := 4.1
	var fade := smoothstep(3.2, cut, escape_elapsed) * (1.0 - smoothstep(cut, 5.0, escape_elapsed))
	if is_instance_valid(escape_fade):
		escape_fade.modulate.a = fade
	var first := escape_elapsed < cut
	var curve := escape_curve if first else final_curve
	var u := clampf(escape_elapsed / cut, 0.0, 1.0) if first else clampf((escape_elapsed - cut) / (RUN_TIME - cut), 0.0, 1.0)
	var travel := smoothstep(0.0, 1.0, u)
	var length := curve.get_baked_length()
	var pos := curve.sample_baked(length * travel, true)
	var moving := sin(u * PI)
	var ahead := curve.sample_baked(minf(length, length * travel + 2.4), true)
	cam.global_position = pos + Vector3.UP * sin(escape_elapsed * 17.0) * 0.045 * moving
	var focus := ahead + Vector3.UP * 0.05
	var watching := clampf((escape_elapsed - RUN_TIME) / WATCH_TIME, 0.0, 1.0)
	if not first:
		var shrine_focus := Ritual.SHRINE + Vector3.UP * 1.5
		if watching > 0.0:
			var right := (Ritual.SHRINE - Ritual.COVER).cross(Vector3.UP).normalized()
			var peek := sin(watching * TAU) * sin(watching * PI)
			cam.global_position += right * (0.32 * peek)
			shrine_focus += right * (1.3 * peek)
		focus = focus.lerp(shrine_focus, smoothstep(0.45, 0.98, u))
	var look := focus - cam.global_position
	if look.length_squared() > 0.01:
		var aim := Basis.looking_at(look, Vector3.UP)
		cam.global_basis = escape_basis.slerp(aim, smoothstep(0.0, 0.65, escape_elapsed))
		cam.rotate_object_local(Vector3.FORWARD, sin(escape_elapsed * 8.5) * 0.018 * moving)
	var zoom := smoothstep(0.55, 1.0, u) * (1.0 - smoothstep(RUN_TIME + WATCH_TIME - 0.65, RUN_TIME + WATCH_TIME, escape_elapsed)) if not first else 0.0
	cam.fov = lerpf(camera_fov, 52.0, zoom)
	if escape_elapsed >= RUN_TIME and is_instance_valid(ritual):
		ritual.start_prayer()

func _input(event: InputEvent) -> void:
	if not active or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if escaping and escape_elapsed >= RUN_TIME and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		_finish_sequence(true)
	elif event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_finish_sequence(false)

func _finish_sequence(skip_ritual := false) -> void:
	if not active:
		return
	_ensure_ritual()
	if skip_ritual:
		ritual.finish_ritual()
	else:
		ritual.start_prayer()
	if is_instance_valid(fade_layer):
		fade_layer.queue_free()
	active = false
	escaping = false
	resolved = true
	if is_instance_valid(creature):
		_update_creature(2.4)
		feed_clock = 0.45
	_make_stain()
	if is_instance_valid(actor):
		_pose_body(1.0)
	if is_instance_valid(cam):
		cam.transform = camera_transform
		cam.fov = camera_fov
	if is_instance_valid(player):
		var gaze := (Ritual.SHRINE + Vector3.UP * 1.4 - (Ritual.COVER + Vector3.UP * 0.95)).normalized()
		if player.has_method("place"):
			player.call("place", Ritual.COVER + Vector3.UP * 1.65, gaze)
		player.set_process_input(input_was_on)
		player.set_process_unhandled_input(unhandled_was_on)
		if is_instance_valid(ritual) and ritual.is_prayer_cutscene_active():
			player.set_physics_process(false)
			player.velocity = Vector3.ZERO
			prayer_locked = true
		else:
			player.set_physics_process(physics_was_on)
			prayer_locked = false
	if is_instance_valid(cam):
		hidden_camera_y = camera_transform.origin.y
		cam.position.y = 0.95
		cam.make_current()
		hiding = true
	remove_from_group("modal")

func queue_when_near() -> void:
	if not resolved:
		pending = true
		pending_time = 0.0

func restore_after() -> void:
	if resolved or not _prepare():
		return
	resolved = true
	_make_stain()
	_pose_body(1.0)
	_make_creature()
	_update_creature(2.4)
	feed_clock = 0.45
	_ensure_ritual()
	ritual.finish_ritual()
	call_deferred("_restore_hiding_if_near")

func _restore_hiding_if_near() -> void:
	if not is_instance_valid(player):
		return
	cam = player.get("cam") as Camera3D
	if not is_instance_valid(cam):
		return
	var flat := player.global_position - Ritual.COVER
	flat.y = 0.0
	# Older saves placed the observer at the previous forest cover.
	var old_cover := Vector3(647.0, 0, -102.0)
	var old_distance := player.global_position - old_cover
	old_distance.y = 0.0
	var previous_distance := player.global_position - Vector3(1075.0, 0.0, -134.0)
	previous_distance.y = 0.0
	if (old_distance.length() < 0.65 or previous_distance.length() < 0.65) and player.has_method("place"):
		var gaze := (Ritual.SHRINE + Vector3.UP * 1.4 - (Ritual.COVER + Vector3.UP * 0.95)).normalized()
		player.call("place", Ritual.COVER + Vector3.UP * 1.65, gaze)
		flat = Vector3.ZERO
	if flat.length() < 0.65:
		hidden_camera_y = cam.position.y
		cam.position.y = 0.95
		hiding = true


