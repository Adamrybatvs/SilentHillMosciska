## One spider with a human head. Built here from primitives (no glb): a black, glossy spider about
## 1.5 m across the legs, with a life-size, sickly human head where the jaws should be; eye whites
## that catch the torch, a mouth that opens far too wide.
## spiders.gd creates five of them and calls setup() with a surface point, its normal and a forward hint.
## Model frame: +Y is the surface normal, the head points to -Z.
##
## Night only. While it lurks it whispers and breathes (quietly, heard within ~9 m), twitches a leg
## now and then and turns its head to follow the player once they are within 18 m.
## The player "notices" it by looking straight at it (within 15 degrees, or within the torch beam)
## from 14 m or less with a clear line of sight.
## Attack: looked at from 6 m or less (or noticed and then closer than 5 m), it rears up screaming,
## leaps at the player's face and clings to it: the player is knocked to the ground, the view shakes
## and goes red, the torch strobes. Then the torch dies, it is gone, and a heartbeat pounds while the
## player gets up. Only one spider attacks at a time (spiders.gd); a second one just screams and flees.
## It also attacks without being looked at once the player comes within 3.5 m in its line of sight.
## While it waits it scratches and chitters now and then (short sounds, heard from ~20 m).
## Each attack takes a quarter of the sanity bar (ui/sanity.gd); at zero the game is over.
## It comes back to its spot after 60 s, once the player is more than 30 m away.
extends Node3D

const NOTICE_DIST := 14.0
const NOTICE_ANGLE := 15.0
const SCREAM_DIST := 5.0
const APPROACH_DIST := 3.5
const FORGET_DIST := 25.0
const COOLDOWN := 60.0
const RETURN_DIST := 30.0
const FLEE_SPEED := 4.5
const ATTACK_DIST := 6.0
const WINDUP_TIME := 0.5
const LEAP_TIME := 0.38
const LATCH_TIME := 1.6
const LATCH_DIST := 0.78        # spider origin in front of the camera; puts the face ~0.45 m from the eye
const FEMUR := 0.42
const TIBIA := 0.6
const HIP_Y := 0.2

var atmo: Node
var spot := Transform3D.IDENTITY
var normal := Vector3.UP
var state := "off"              # off, lurk, scream, flee, windup, leap, latch, gone
var leap_from := Vector3.ZERO
var noticed := false
var timer := 0.0
var t := 0.0
var flee_dir := Vector3.ZERO
var twitch_left := 1.0
var twitch_leg := -1
var twitch_time := 0.0
var parts := {}
var legs: Array = []            # {hip, femur, knee, yaw, lift, tilt, group}
var whisper: AudioStreamPlayer3D
var voice: AudioStreamPlayer3D
var skitter: AudioStreamPlayer3D
var scratcher: AudioStreamPlayer3D
var scratches: Array[AudioStream] = []
var scratch_left := 3.0
var screams: Array[AudioStream] = []
var whispers: Array[AudioStream] = []


func _ready() -> void:
	visible = false
	for i in range(1, 9):
		for pair in [["scream_", screams], ["whisper_", whispers]]:
			var path := "res://characters/spider/%s%d.mp3" % [pair[0], i]
			if ResourceLoader.exists(path):
				pair[1].append(load(path))
	_build()
	whisper = _player(Vector3(0, 0.25, -0.3), 1.2, -8.0, 9.0)
	voice = _player(Vector3(0, 0.25, -0.3), 6.0, 4.0, 90.0)
	voice.max_db = 6.0
	skitter = _player(Vector3(0, 0.1, 0), 2.0, -4.0, 25.0)
	skitter.stream = preload("res://audio/spider_skitter.wav")
	scratcher = _player(Vector3(0, 0.1, 0), 2.5, -2.0, 22.0)
	for i in range(1, 5):
		scratches.append(load("res://audio/spider_scratch_%d.wav" % i))


func _player(pos: Vector3, unit: float, db: float, dist: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.position = pos
	p.unit_size = unit
	p.volume_db = db
	p.max_distance = dist
	p.attenuation_filter_cutoff_hz = 7000.0
	add_child(p)
	return p


## pos on the surface, n its normal, fwd_hint which way the head should point (projected onto the surface).
func setup(pos: Vector3, n: Vector3, fwd_hint: Vector3) -> void:
	normal = n.normalized()
	var f := fwd_hint.slide(normal)
	if f.length() < 0.05:
		f = Vector3.FORWARD.slide(normal)
	spot = Transform3D(_basis(normal, f.normalized()), pos)
	global_transform = spot


func _basis(up: Vector3, fwd: Vector3) -> Basis:
	var z := -fwd.slide(up).normalized()           # the head points to -Z
	return Basis(up.cross(z).normalized(), up, z).orthonormalized()


func set_active(on: bool) -> void:
	if on:
		_return()
	else:
		if state in ["windup", "leap", "latch"]:
			_end_attack(false)
		state = "off"
		visible = false
		whisper.stop()
		voice.stop()
		skitter.stop()
		scratcher.stop()


func _return() -> void:
	global_transform = spot
	state = "lurk"
	noticed = false
	visible = true
	parts["body"].rotation = Vector3.ZERO
	parts["mouth"].position.y = -0.045
	if whispers.size() > 0:
		whisper.stream = whispers.pick_random()
		whisper.play(randf() * 3.0)


# ---------------------------------------------------------------- model

func _mat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, scl := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = 2.0 * r
	s.radial_segments = 18
	s.rings = 10
	return s


func _rod(r: float, length: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = length + 2.0 * r
	c.radial_segments = 8
	c.rings = 2
	return c


func _pivot(parent: Node3D, n: String, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = n
	p.position = pos
	parent.add_child(p)
	parts[n] = p
	return p


func _build() -> void:
	var chitin := _mat(Color(0.035, 0.03, 0.028), 0.5)               # wet black shell
	var bristle := _mat(Color(0.09, 0.075, 0.06), 0.9)
	var skin := _mat(Color(0.50, 0.42, 0.34), 0.55)                   # sallow, waxy
	skin.subsurf_scatter_enabled = true
	skin.subsurf_scatter_strength = 0.25
	var sclera := _mat(Color(0.82, 0.79, 0.66), 0.15)
	var pupil := _mat(Color(0.02, 0.015, 0.01), 0.1)
	var hole := StandardMaterial3D.new()
	hole.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hole.albedo_color = Color(0, 0, 0)
	var teeth := _mat(Color(0.62, 0.56, 0.38), 0.4)
	var hair := _mat(Color(0.03, 0.025, 0.02), 0.45)
	hair.cull_mode = BaseMaterial3D.CULL_DISABLED

	var body := _pivot(self, "body", Vector3.ZERO)
	_mesh(body, _sphere(0.16), Vector3(0, HIP_Y, -0.02), chitin, Vector3(1.0, 0.7, 1.1))
	var abdomen := _pivot(body, "abdomen", Vector3(0, 0.26, 0.38))
	_mesh(abdomen, _sphere(0.26), Vector3.ZERO, chitin, Vector3(1.0, 0.78, 1.25))
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in 26:                                                       # stiff bristles on the abdomen
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.1, 1), rng.randf_range(-0.7, 1)).normalized()
		var b := BoxMesh.new()
		b.size = Vector3(0.006, rng.randf_range(0.05, 0.11), 0.006)
		var mi := _mesh(abdomen, b, dir * Vector3(0.25, 0.19, 0.31), bristle)
		mi.basis = Basis(Quaternion(Vector3.UP, dir)) * mi.basis
	# legs: four a side, splayed from front to back; each hip turns about the normal,
	# the femur rises from it and the tibia comes down to the surface
	var angles := [62.0, 24.0, -14.0, -52.0]
	for side: int in [1, -1]:
		for i in 4:
			var a := deg_to_rad(angles[i] + rng.randf_range(-4, 4))
			var hip := Node3D.new()
			hip.position = Vector3(0.1 * side, HIP_Y, -0.11 + 0.065 * i)
			var yaw := a if side > 0 else PI - a
			hip.rotation.y = yaw
			body.add_child(hip)
			var lift := deg_to_rad(rng.randf_range(42, 50))
			var femur := Node3D.new()
			femur.rotation.z = lift
			hip.add_child(femur)
			_mesh(femur, _rod(0.022, FEMUR), Vector3(FEMUR * 0.5, 0, 0), chitin, Vector3.ONE, Vector3(0, 0, -PI / 2))
			var knee := Node3D.new()
			knee.position = Vector3(FEMUR, 0, 0)
			var drop := asin(clampf((HIP_Y + FEMUR * sin(lift)) / TIBIA, -1.0, 1.0))
			knee.rotation.z = -(lift + drop)
			femur.add_child(knee)
			_mesh(knee, _sphere(0.028), Vector3.ZERO, chitin)
			_mesh(knee, _rod(0.014, TIBIA), Vector3(TIBIA * 0.5, 0, 0), chitin, Vector3.ONE, Vector3(0, 0, -PI / 2))
			legs.append({"hip": hip, "femur": femur, "knee": knee, "yaw": yaw, "lift": lift,
				"tilt": -(lift + drop), "group": (i + (1 if side > 0 else 0)) % 2, "front": i < 2})
	# the human head, life size, on a short neck where the jaws should be
	var neck := _pivot(body, "neck", Vector3(0, 0.22, -0.17))
	_mesh(neck, _rod(0.045, 0.1), Vector3(0, 0, -0.05), skin, Vector3.ONE, Vector3(PI / 2, 0, 0))
	var head := _pivot(neck, "head", Vector3(0, 0.0, -0.13))
	# lights the face from below while it clings to the player's face (the torch is at the chest)
	var glow := OmniLight3D.new()
	glow.name = "FaceGlow"
	glow.position = Vector3(0, -0.18, -0.32)
	glow.light_color = Color(0.9, 0.85, 0.55)              # sickly yellow
	glow.light_energy = 0.0
	glow.omni_range = 0.9
	glow.omni_attenuation = 1.6
	head.add_child(glow)
	parts["glow"] = glow
	_mesh(head, _sphere(0.115), Vector3(0, 0.01, -0.02), skin, Vector3(0.86, 1.08, 1.0))
	for s: int in [-1, 1]:
		_mesh(head, _sphere(0.021), Vector3(0.039 * s, 0.035, -0.112), sclera, Vector3(1.0, 0.8, 0.55))
		_mesh(head, _sphere(0.0085), Vector3(0.039 * s, 0.035, -0.124), pupil)
		_mesh(head, _sphere(0.024), Vector3(0.101 * s, 0.01, -0.01), skin, Vector3(0.35, 1.0, 0.7))      # ears
		_mesh(head, _sphere(0.03), Vector3(0.04 * s, 0.058, -0.103), skin, Vector3(1.1, 0.35, 0.6))      # brow
	_mesh(head, _sphere(0.02), Vector3(0, 0.002, -0.13), skin, Vector3(0.8, 1.4, 1.1))                 # nose
	parts["mouth"] = _mesh(head, _sphere(0.036), Vector3(0, -0.045, -0.112), hole, Vector3(1.1, 0.14, 0.4))
	for k in 7:                                                        # crooked yellow teeth on top
		var tooth := BoxMesh.new()
		tooth.size = Vector3(0.008, 0.012, 0.006)
		_mesh(head, tooth, Vector3(-0.027 + 0.009 * k, -0.04, -0.126 + 0.004 * absf(k - 3)), teeth, Vector3.ONE, Vector3(0, 0, rng.randf_range(-0.2, 0.2)))
	for k in 14:                                                       # thin greasy hair, long, matted
		var a := rng.randf_range(-2.2, 2.2)
		var strand := BoxMesh.new()
		var l := rng.randf_range(0.14, 0.3)
		strand.size = Vector3(0.016, l, 0.004)
		_mesh(head, strand, Vector3(sin(a) * 0.1, 0.05 - l * 0.35, 0.03 + cos(a) * 0.06), hair, Vector3.ONE,
			Vector3(rng.randf_range(0.3, 0.7), a, rng.randf_range(-0.2, 0.2)))
	head.rotation.z = 0.5                                              # held at a wrong angle
	for mi in find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


# ---------------------------------------------------------------- behaviour

func _cam() -> Camera3D:
	return get_viewport().get_camera_3d()


func _process(dt: float) -> void:
	if state == "off" or _cam() == null:
		return
	t += dt
	timer -= dt
	var cam := _cam()
	var centre := global_position + normal * 0.25
	var d := cam.global_position.distance_to(centre)
	match state:
		"lurk":
			if d > 60.0:
				return
			var looking := d < NOTICE_DIST and _sees(cam, centre, d)
			if looking:
				noticed = true
			elif d > FORGET_DIST:
				noticed = false
			if (looking and d < ATTACK_DIST) or (noticed and d < SCREAM_DIST):
				if get_parent().claim_attack(self):
					_windup(d)
				else:
					_scream(d)
			elif d < APPROACH_DIST and _clear_to(cam, centre):
				if get_parent().claim_attack(self):
					_windup(d)
				else:
					_scream(d)
			if state == "lurk":
				_pose_lurk(dt, d)
				_scratch(dt, d)
		"windup":
			_pose_scream(dt)
			if timer <= 0.0:
				_leap()
		"leap":
			var u := clampf(1.0 - timer / LEAP_TIME, 0.0, 1.0)
			var to := _latch_xform(cam)
			var p := leap_from.lerp(to.origin, u * u) + Vector3.UP * sin(PI * u) * 0.5
			global_transform = Transform3D(Basis.looking_at(cam.global_position - p, Vector3.UP), p)
			_pose_grab(dt)
			if timer <= 0.0:
				_latch(cam)
		"latch":
			var x := _latch_xform(cam)
			x.origin += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.015
			global_transform = x
			_pose_latch(dt)
			cam.h_offset = randf_range(-0.03, 0.03)
			cam.v_offset = randf_range(-0.03, 0.03)
			get_parent().hit(0.75 + 0.25 * sin(t * 14.0))
			if randf() < dt * 6.0:
				atmo.flicker(0.12)
			if timer <= 0.0:
				_end_attack(true)
		"scream":
			_pose_scream(dt)
			if timer <= 0.0:
				_flee(cam)
		"flee":
			_move_flee(dt)
			if timer <= 0.0:
				visible = false
				skitter.stop()
				state = "gone"
				timer = COOLDOWN
		"gone":
			if timer <= 0.0 and cam.global_position.distance_to(spot.origin) > RETURN_DIST:
				_return()


## Short claw scratching or chittering every few seconds, with a twitch of one leg to match.
func _scratch(dt: float, d: float) -> void:
	scratch_left -= dt
	if scratch_left > 0.0:
		return
	scratch_left = randf_range(2.5, 7.0)
	if d > 30.0 or scratches.is_empty() or scratcher.playing:
		return
	scratcher.stream = scratches.pick_random()
	scratcher.pitch_scale = randf_range(0.85, 1.15)
	scratcher.play()
	twitch_left = 0.0


func _clear_to(cam: Camera3D, centre: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, centre + normal * 0.1, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _sees(cam: Camera3D, centre: Vector3, d: float) -> bool:
	var to := (centre - cam.global_position).normalized()
	var looking := rad_to_deg(to.angle_to(-cam.global_basis.z)) < NOTICE_ANGLE
	var f: SpotLight3D = atmo.flashlight if atmo else null
	if not looking and f and is_instance_valid(f) and atmo.torch_on:
		var tf: Vector3 = (centre - f.global_position).normalized()
		looking = rad_to_deg(tf.angle_to(-f.global_basis.z)) < f.spot_angle * 0.8 and d < f.spot_range
	if not looking:
		return false
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, centre + normal * 0.1, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Where the spider sits while it clings to the face: in front of the camera, head on the view axis,
## turned to face the camera, upright with the view (also when the view lies on its side).
func _latch_xform(cam: Camera3D) -> Transform3D:
	var b := cam.global_basis
	var origin := cam.global_position - b.z * LATCH_DIST - b.y * 0.22
	return Transform3D(Basis.looking_at(cam.global_position - origin, b.y), origin)


func _windup(d: float) -> void:
	noticed = true
	_scream(d)
	state = "windup"
	timer = WINDUP_TIME


func _leap() -> void:
	state = "leap"
	timer = LEAP_TIME
	leap_from = global_position
	parts["body"].rotation = Vector3.ZERO
	skitter.stop()


func _latch(cam: Camera3D) -> void:
	state = "latch"
	parts["glow"].light_energy = 0.6
	timer = LATCH_TIME
	get_parent().bite()
	atmo.flicker(0.4)
	var pl := cam.get_parent()
	if pl and pl.has_method("knock_down"):
		pl.knock_down(LATCH_TIME + 0.5)


## Torch dies, the spider is gone; with `hit` false (night ended mid-attack) nothing else happens.
func _end_attack(hit: bool) -> void:
	var cam := _cam()
	if cam:
		cam.h_offset = 0.0
		cam.v_offset = 0.0
	parts["glow"].light_energy = 0.0
	if hit:
		atmo.blackout(0.8)
	visible = false
	global_transform = spot
	parts["body"].rotation = Vector3.ZERO
	parts["body"].position = Vector3.ZERO
	state = "gone"
	timer = COOLDOWN
	get_parent().release_attack(self, hit)


func _scream(d: float) -> void:
	state = "scream"
	timer = 1.7
	whisper.stop()
	if screams.size() > 0:
		voice.stream = screams.pick_random()
		voice.pitch_scale = randf_range(0.9, 1.05)
		voice.play()
	if atmo and d < 12.0:
		atmo.flicker(1.1)


func _flee(cam: Camera3D) -> void:
	state = "flee"
	timer = 1.4
	flee_dir = (global_position - cam.global_position).slide(normal)
	if flee_dir.length() < 0.1:
		flee_dir = global_basis.x
	flee_dir = (flee_dir.normalized() + global_basis.x * randf_range(-0.6, 0.6)).slide(normal).normalized()
	global_basis = _basis(normal, flee_dir)
	parts["body"].rotation = Vector3.ZERO
	skitter.play()


## Runs along the surface; stops where the surface ends (no hit under it).
func _move_flee(dt: float) -> void:
	var next := global_position + flee_dir * FLEE_SPEED * dt
	var q := PhysicsRayQueryParameters3D.create(next + normal * 0.35, next - normal * 0.4, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		timer = minf(timer, 0.05)
		return
	global_position = hit.position
	_gait(dt, 9.0)


# ---------------------------------------------------------------- poses

func _leg(l: Dictionary, lift_add: float, yaw_add: float, k: float) -> void:
	l["femur"].rotation.z = lerpf(l["femur"].rotation.z, l["lift"] + lift_add, k)
	l["hip"].rotation.y = lerpf(l["hip"].rotation.y, l["yaw"] + yaw_add, k)
	l["knee"].rotation.z = lerpf(l["knee"].rotation.z, l["tilt"] - lift_add * 0.6, k)


func _look(dt: float, rate: float) -> void:
	var head: Node3D = parts["head"]
	var neck: Node3D = parts["neck"]
	var local: Vector3 = neck.to_local(_cam().global_position)
	var yaw := clampf(atan2(-local.x, -local.z), -1.3, 1.3)
	var pitch := clampf(atan2(local.y, Vector2(local.x, local.z).length()), -1.45, 1.45)   # on a wall: face turned out at you
	var k := clampf(dt * rate, 0.0, 1.0)
	head.rotation.y = lerp_angle(head.rotation.y, yaw, k)
	head.rotation.x = lerp_angle(head.rotation.x, pitch, k)


func _pose_lurk(dt: float, d: float) -> void:
	var k := clampf(dt * 6.0, 0.0, 1.0)
	parts["abdomen"].scale = Vector3.ONE * (1.0 + 0.04 * sin(t * 1.9))     # breathing
	if d < 18.0:
		_look(dt, 1.1 if not noticed else 2.5)                               # slowly turns to you
		parts["head"].rotation.z = lerpf(parts["head"].rotation.z, 0.5 + 0.08 * sin(t * 0.7), k)
	parts["mouth"].scale.y = lerpf(parts["mouth"].scale.y, 0.14 + (0.1 if noticed else 0.0), k)
	# one leg at a time lifts and taps
	twitch_left -= dt
	if twitch_left <= 0.0:
		twitch_left = randf_range(0.6, 3.0)
		twitch_leg = randi() % legs.size()
		twitch_time = 0.18
	twitch_time -= dt
	for i in legs.size():
		var up := 0.35 if i == twitch_leg and twitch_time > 0.0 else 0.0
		_leg(legs[i], up, 0.0, clampf(dt * 18.0, 0.0, 1.0))


func _pose_scream(dt: float) -> void:
	var k := clampf(dt * 12.0, 0.0, 1.0)
	parts["body"].rotation.x = lerpf(parts["body"].rotation.x, 0.4, k)        # rears up on its back legs
	for l in legs:
		_leg(l, (1.1 if l["front"] else -0.05) + randf_range(-0.12, 0.12), randf_range(-0.1, 0.1), k)
	_look(dt, 8.0)
	parts["head"].rotation.z = randf_range(-0.25, 0.75)                     # violent shaking
	parts["mouth"].scale.y = lerpf(parts["mouth"].scale.y, 1.55, k)
	parts["mouth"].position.y = -0.045 - 0.03 * parts["mouth"].scale.y / 1.55


## Mid-leap: every leg thrown forward and open, ready to wrap round a head.
func _pose_grab(dt: float) -> void:
	var k := clampf(dt * 20.0, 0.0, 1.0)
	for l in legs:
		_leg(l, 0.9, -0.35 if l["yaw"] < PI / 2.0 else 0.35, k)
	_look(dt, 10.0)
	parts["mouth"].scale.y = lerpf(parts["mouth"].scale.y, 1.55, k)


## On the face: legs clawing, head thrashing, mouth wide open.
func _pose_latch(dt: float) -> void:
	var k := clampf(dt * 25.0, 0.0, 1.0)
	for i in legs.size():
		_leg(legs[i], 0.75 + 0.35 * sin(t * 22.0 + i * 1.3), 0.35 * sin(t * 17.0 + i), k)
	_look(dt, 12.0)
	parts["head"].rotation.z = randf_range(-0.35, 0.35)
	parts["head"].rotation.x += randf_range(-0.12, 0.12)
	parts["mouth"].scale.y = 1.45 + randf_range(0.0, 0.25)
	parts["mouth"].position.y = -0.075
	parts["abdomen"].scale = Vector3.ONE * (1.0 + 0.08 * sin(t * 30.0))
	parts["glow"].light_energy = 0.0 if randf() < 0.12 else randf_range(0.35, 0.7)


func _gait(dt: float, freq: float) -> void:
	var k := clampf(dt * 25.0, 0.0, 1.0)
	for l in legs:
		var p: float = t * freq * TAU + (PI if l["group"] == 1 else 0.0)
		_leg(l, 0.45 * maxf(0.0, sin(p)), 0.28 * cos(p), k)
	parts["body"].position.y = 0.025 * absf(sin(t * freq * TAU))
	parts["mouth"].scale.y = lerpf(parts["mouth"].scale.y, 0.9, k)
