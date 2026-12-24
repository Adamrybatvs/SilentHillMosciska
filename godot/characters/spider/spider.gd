## One spider with a human head: a hairy spider about 1.6 m across the legs (spider_model.gd, built by build_spider.py)
## with a life-size dead human head where the jaws should be, one of three (`variant`). Its eyes follow the player and
## throw the torch back, the mouth opens far too wide and two fangs unfold out of it, starved human arms
## stand in for the palps, and somebody's face and hands press out of the abdomen from inside.
## spiders.gd creates ten of them and calls setup() with a surface point, its normal and a forward hint.
## Model frame: +Y is the surface normal, the head points to -Z.
##
## Night only. While it lurks it whispers and breathes (quietly, heard within ~9 m), twitches a leg
## now and then and turns its head to follow the player once they are within 18 m.
## The player "notices" it by looking straight at it (within 15 degrees, or within the torch beam)
## from 14 m or less with a clear line of sight.
## Attack: looked at from 6 m or less (or noticed and then closer than 5 m), it rears up,
## screams as it leaps at the player's face and clings to it: the player falls, the view shakes
## and goes red, the torch strobes. Then the torch dies, it is gone, and a heartbeat pounds while the
## player gets up. Only one spider attacks at a time (spiders.gd); a second one rears up and flees.
## It also attacks without being looked at once the player comes within 3.5 m in its line of sight.
## While it waits it scratches and chitters now and then (short sounds, heard from ~20 m).
## Each attack takes a quarter of the sanity bar (ui/sanity.gd); at zero the game is over.
## It comes back to its spot after 60 s, once the player is more than 30 m away.
##
## Hunters (role "hunter", spiders.gd makes them for the night survival) do not wait on a wall: they
## walk the village on the navigation mesh, stop now and then, and look ahead of them. They notice
## the player by sight (in front of them, clear line, 24 m with the torch on, 11 m with it off),
## by the noise of running (13 m) or when the player is right by them (4 m). Then one rears up,
## runs at the player (3.9 m/s: the player runs at 4.5) and leaps at the face from 2.3 m,
## the same attack as above. Only one hunter goes after the player at a time (spiders.gd
## claim_chase); the others that see them keep roaming. Out of sight for 4 s it loses the player,
## runs to where they were last seen, looks round there and goes back to roaming. After an attack it is gone for 20 s and comes
## back somewhere out of sight at least 35 m away.
##
## No spider enters the light of a grave candle or attacks a player standing in it (story/candle.gd): hunters
## stop at its edge and stare, the ones on the walls give up and flee. A hunter that smells a broken
## jar of mayonnaise goes and eats (state "feast", story/bait.gd).
extends Node3D

const NOTICE_DIST := 14.0
const NOTICE_ANGLE := 15.0
const NOTICED_ATTACK_DIST := 5.0
const APPROACH_DIST := 3.5
const FORGET_DIST := 25.0
const COOLDOWN := 60.0
const RETURN_DIST := 30.0
const FLEE_SPEED := 4.5
const ATTACK_DIST := 6.0
const WINDUP_TIME := 0.5
const LEAP_TIME := 0.38
const LATCH_TIME := 1.6
const SCREAM_DB := 4.0
const LATCH_DIST := 0.665       # leaves room for the jaw and nose at full extension
const FEMUR := 0.42
const TIBIA := 0.6
const HIP_Y := 0.2
# hunters
const WANDER_SPEED := 1.1
const SEARCH_SPEED := 3.0
const CHASE_SPEED := 3.9
const SIGHT_TORCH := 24.0       # how far a hunter sees the player with the torch on
const SIGHT_DARK := 11.0        # ... and with it off
const SIGHT_FOV := 70.0         # degrees either side of where it faces, while roaming
const FEEL_DIST := 4.0
const HEAR_RUN := 13.0
const LOSE_TIME := 4.0
const STRIKE_DIST := 2.3
const SPOT_TIME := 0.7
const HUNTER_COOLDOWN := 20.0

var slime: MultiMeshInstance3D
var atmo: Node
var spot := Transform3D.IDENTITY
var normal := Vector3.UP
var state := "off"              # off, lurk, rear, flee, windup, leap, latch, gone
								# hunters also: wander, spot, chase, search, feast
var role := "lurker"            # lurker (waits on its spot) or hunter (roams, spiders.gd)
var rear_time := 1.7
var path := PackedVector3Array()
var path_i := 0
var target := Vector3.ZERO
var repath_left := 0.0
var heading := Vector3.FORWARD
var last_seen := Vector3.ZERO
var lost_t := 0.0
var pause_left := 0.0
var look_left := 0.0
var leap_from := Vector3.ZERO
var noticed := false
var timer := 0.0
var t := 0.0
var flee_dir := Vector3.ZERO
var twitch_left := 1.0
var twitch_leg := -1
var twitch_time := 0.0
const Model = preload("res://characters/spider/spider_model.gd")
const LEG_SIZE := [1.16, 1.02, 0.90, 1.12]      # front to back; the front pair is the longest
var variant := -1               # which head (0-2); -1 = drawn when the spider is made
var gape := 0.0
var fangs: Array[Node3D] = []
var arms: Array = []            # {shoulder, elbow, side}: the human arms beside the face
var arms_out := 0.0             # 0 folded under the face, 1 reaching for the player
var parts := {}
var legs: Array = []            # {hip, femur, knee, yaw, lift, tilt, group}
var whisper: AudioStreamPlayer3D
var voice: AudioStreamPlayer3D
var skitter: AudioStreamPlayer3D
var step_speed := 0.0
var scratcher: AudioStreamPlayer3D
var scratches: Array[AudioStream] = []
var scratch_left := 3.0
var screams: Array[AudioStream] = []
var whispers: Array[AudioStream] = []


func _ready() -> void:
	process_priority = 1  # follow the camera after the player rolls onto their side
	visible = false
	for i in range(1, 9):
		for pair in [["scream_", screams], ["whisper_", whispers]]:
			var path := "res://characters/spider/%s%d.mp3" % [pair[0], i]
			if ResourceLoader.exists(path):
				pair[1].append(load(path))
	_build()
	whisper = _player(Vector3(0, 0.25, -0.3), 1.2, -8.0, 9.0)
	voice = _player(Vector3(0, 0.25, -0.3), 6.0, SCREAM_DB, 90.0)
	voice.max_db = 6.0
	skitter = _player(Vector3(0, 0.1, 0), 2.2, -12.0, 12.0)
	skitter.stream = preload("res://audio/spider_skitter.wav")
	scratcher = _player(Vector3(0, 0.1, 0), 2.5, -2.0, 22.0)
	for i in range(1, 5):
		scratches.append(load("res://audio/spider_scratch_%d.wav" % i))


func _player(pos: Vector3, unit: float, db: float, dist: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = &"SFX"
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


func crush() -> void:
	# A leaping spider lands on the surface below the point of contact.
	if state == "leap":
		var hit := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * 12.0, 1))
		if not hit.is_empty():
			setup(hit.position, hit.normal, Vector3.FORWARD)
		else:
			global_transform = spot
	state = "crushed"
	timer = HUNTER_COOLDOWN
	for sound in [voice, whisper, skitter, scratcher]:
		sound.stop()
	parts["body"].position = Vector3.ZERO
	parts["body"].rotation = Vector3.ZERO
	parts["glow"].light_energy = 0.0
	_jaw(0.0)
	global_position += global_basis.y * 0.025
	slime = preload("res://characters/spider/slime.gd").new()
	add_child(slime)


func set_active(on: bool) -> void:
	if is_instance_valid(slime):
		slime.queue_free()
		slime = null
	parts["body"].scale = Vector3.ONE
	if on:
		if role == "hunter":
			get_parent().respawn(self)
		else:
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
	_jaw(0.0)
	if whispers.size() > 0:
		whisper.stream = whispers.pick_random()
		whisper.play(randf() * 3.0)


# ---------------------------------------------------------------- model

func _pivot(parent: Node3D, n: String, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = n
	p.position = pos
	parent.add_child(p)
	parts[n] = p
	return p


func _build() -> void:
	var body := _pivot(self, "body", Vector3.ZERO)
	Model.part(body, "Carapace").position = Vector3(0, HIP_Y, -0.02)
	var abdomen := _pivot(body, "abdomen", Vector3(0, 0.26, 0.38))
	Model.part(abdomen, "Sac").set_instance_shader_parameter("beat", randf() * TAU)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	# legs: four a side, splayed from front to back; each hip turns about the normal,
	# the femur rises from it and the tibia comes down to the surface
	var angles := [62.0, 24.0, -14.0, -52.0]
	for side: int in [1, -1]:
		for i in 4:
			var a := deg_to_rad(angles[i] + rng.randf_range(-4, 4))
			var size: float = LEG_SIZE[i]
			var hip := Node3D.new()
			hip.position = Vector3(0.1 * side, HIP_Y, -0.11 + 0.065 * i)
			var yaw := a if side > 0 else PI - a
			hip.rotation.y = yaw
			hip.scale = Vector3.ONE * size
			body.add_child(hip)
			var lift := deg_to_rad(rng.randf_range(42, 50))
			var femur := Node3D.new()
			femur.rotation.z = lift
			hip.add_child(femur)
			Model.part(femur, "Femur")
			var knee := Node3D.new()
			knee.position = Vector3(FEMUR, 0, 0)
			var drop := asin(clampf((HIP_Y / size + FEMUR * sin(lift)) / TIBIA, -1.0, 1.0))
			knee.rotation.z = -(lift + drop)
			femur.add_child(knee)
			Model.part(knee, "Tibia")
			legs.append({"hip": hip, "femur": femur, "knee": knee, "yaw": yaw, "lift": lift,
				"tilt": -(lift + drop), "group": (i + (1 if side > 0 else 0)) % 2, "front": i < 2})
	# the human head, life size, on a short neck where the jaws should be
	var neck := _pivot(body, "neck", Vector3(0, 0.22, -0.17))
	Model.part(neck, "Neck")
	var head := _pivot(neck, "head", Vector3(0, 0.0, -0.13))
	# lights the face from below while it clings to the player's face (the torch is at the chest)
	var glow := OmniLight3D.new()
	glow.name = "FaceGlow"
	glow.position = Vector3(-0.155, -0.11, -0.29)
	glow.light_color = Color(0.86, 0.93, 0.77)              # sickly yellow
	glow.light_energy = 0.0
	glow.omni_range = 0.9
	glow.omni_attenuation = 1.6
	head.add_child(glow)
	parts["glow"] = glow
	for side: int in [-1, 1]:
		var fang := Node3D.new()
		fang.position = Vector3(0.0135 * side, -0.036, -0.056)
		head.add_child(fang)
		Model.part(fang, "Fang")
		fangs.append(fang)
		var shoulder := Node3D.new()
		shoulder.position = Vector3(0.078 * side, 0.165, -0.165)
		body.add_child(shoulder)
		Model.part(shoulder, "Arm")
		var elbow := Node3D.new()
		elbow.position = Vector3(0, 0, -0.17)
		shoulder.add_child(elbow)
		Model.part(elbow, "HandL" if side < 0 else "HandR")
		arms.append({"shoulder": shoulder, "elbow": elbow, "side": float(side)})
	dress(variant if variant >= 0 else randi() % Model.HEADS)
	head.rotation.z = 0.5                                              # held at a wrong angle
	palps(0.0)


## Puts on head `which` (0-2).
func dress(which: int) -> void:
	variant = which
	if parts.has("face"):
		parts["face"].free()
	parts["face"] = Model.part(parts["head"], "Head", str(which))
	_jaw(gape)


## The human arms: `out` 0 = folded under the face, fingers feeling the ground; 1 = reaching out past it.
func palps(out: float) -> void:
	arms_out = out
	for a in arms:
		var side: float = a["side"]
		var feel := sin(t * 2.6 + side * 1.4) * 0.09 + 0.12 * maxf(0.0, sin(t * 0.9 + side * 2.0)) * sin(t * 13.0)
		a["shoulder"].rotation = Vector3(lerpf(0.10, 0.34, out) + feel * 0.5, -side * lerpf(0.80, 0.86, out), 0.0)
		a["elbow"].rotation = Vector3(lerpf(-0.72, 0.10, out) + feel, side * lerpf(1.00, 1.12, out), side * 0.25)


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
	step_speed = 0.0
	match state:
		"wander", "spot", "chase", "search", "feast":
			_hunt(dt, cam, d)
		"lurk":
			if d > 60.0:
				return
			var looking := d < NOTICE_DIST and _sees(cam, centre, d)
			if looking:
				noticed = true
			elif d > FORGET_DIST:
				noticed = false
			if (looking and d < ATTACK_DIST) or (noticed and d < NOTICED_ATTACK_DIST) \
					or (d < APPROACH_DIST and _clear_to(cam, centre)):
				if get_parent().claim_attack(self):
					_windup()
				else:
					_rear_before_flee(d)
			if state == "lurk":
				_pose_lurk(dt, d)
				_scratch(dt, d)
		"windup":
			_pose_rear(dt)
			if timer <= WINDUP_TIME-0.12 and timer+dt > WINDUP_TIME-0.12:
				_flicker(d)
			if timer <= 0.0:
				_leap()
		"leap":
			var u := clampf(1.0 - timer / LEAP_TIME, 0.0, 1.0)
			var to := _latch_xform(cam)
			var p := leap_from.lerp(to.origin, u * u) + Vector3.UP * sin(PI * u) * 0.5
			global_transform = Transform3D(spot.basis.slerp(to.basis, smoothstep(0.0,0.88,u)), p)
			_pose_grab(dt)
			if timer <= 0.0:
				_latch(cam)
		"latch":
			global_transform = _latch_xform(cam)
			_pose_latch(dt)
			if randf() < dt * 6.0:
				atmo.flicker(0.12)
			if timer <= 0.0:
				_end_attack(true)
		"rear":
			_pose_rear(dt)
			if timer <= 0.0:
				_flee(cam)
		"flee":
			_move_flee(dt)
			if timer <= 0.0:
				visible = false
				state = "gone"
				timer = COOLDOWN
		"crushed":
			var age := HUNTER_COOLDOWN - timer
			parts["body"].scale = Vector3.ONE.lerp(Vector3(1.25, 0.065, 1.25), smoothstep(0.0, 0.11, age))
			visible = age < 6.0
			if timer <= 0.0:
				get_parent().respawn(self)
		"gone":
			if role == "hunter":
				if timer <= 0.0:
					get_parent().respawn(self)
			elif timer <= 0.0 and cam.global_position.distance_to(spot.origin) > RETURN_DIST:
				_return()
	_update_skitter(d)


## Only frames that animated a step should sound, including during searches and escapes.
func _update_skitter(d: float) -> void:
	if step_speed <= 0.0 or d >= skitter.max_distance or not visible:
		if skitter.playing:
			skitter.stop()
		return
	var pace := smoothstep(WANDER_SPEED, CHASE_SPEED, step_speed)
	skitter.pitch_scale = lerpf(0.58, 0.96, pace)
	skitter.volume_db = lerpf(-12.0, -8.0, pace)
	if not skitter.playing:
		skitter.play(randf() * skitter.stream.get_length())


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
	if state == "latch":
		var age := LATCH_TIME-timer
		origin += b.z*(0.052*exp(-pow((age-1.11)/0.13,2))-0.046*sin(age*PI/LATCH_TIME))
		origin += b.x*0.018*sin(age*7.0)
	return Transform3D(b.rotated(b.y, PI), origin)


func _windup() -> void:
	if role == "hunter":
		spot = global_transform                    # the leap starts from here
	rear_time = WINDUP_TIME
	noticed = true
	whisper.stop()
	scratcher.stop()
	state = "windup"
	timer = WINDUP_TIME


func _leap() -> void:
	state = "leap"
	timer = LEAP_TIME
	leap_from = global_position
	parts["body"].rotation = Vector3.ZERO
	if not screams.is_empty():
		voice.stream = screams.pick_random()
		voice.volume_db = SCREAM_DB
		voice.pitch_scale = randf_range(0.9, 1.05)
		voice.play()


func _latch(cam: Camera3D) -> void:
	state = "latch"
	parts["glow"].light_energy = 0.225
	timer = LATCH_TIME
	get_parent().bite()
	atmo.flicker(0.4)
	var pl := cam.get_parent()
	if pl and pl.has_method("knock_down"):
		pl.knock_down(LATCH_TIME + 0.5)


## Torch dies, the spider is gone; with `hit` false (night ended mid-attack) nothing else happens.
func _end_attack(hit: bool) -> void:
	voice.stop()
	scratcher.stop()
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
	timer = HUNTER_COOLDOWN if role == "hunter" else COOLDOWN
	get_parent().release_attack(self, hit)


func _rear_before_flee(d: float) -> void:
	state = "rear"
	timer = 1.7
	rear_time = timer
	whisper.stop()
	scratcher.stop()
	_flicker(d)


func _flicker(d: float) -> void:
	if atmo and d < 12.0:
		atmo.flicker(1.1)


func flee() -> void:
	whisper.stop()
	scratcher.stop()
	_flee(_cam())


func _flee(cam: Camera3D) -> void:
	state = "flee"
	timer = 1.4
	flee_dir = (global_position - cam.global_position).slide(normal)
	if flee_dir.length() < 0.1:
		flee_dir = global_basis.x
	flee_dir = (flee_dir.normalized() + global_basis.x * randf_range(-0.6, 0.6)).slide(normal).normalized()
	global_basis = _basis(normal, flee_dir)
	parts["body"].rotation = Vector3.ZERO


## Runs along the surface; stops where the surface ends (no hit under it).
func _move_flee(dt: float) -> void:
	var next := global_position + flee_dir * FLEE_SPEED * dt
	var q := PhysicsRayQueryParameters3D.create(next + normal * 0.35, next - normal * 0.4, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		timer = minf(timer, 0.05)
		return
	global_position = hit.position
	_gait(dt, FLEE_SPEED)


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


func _jaw(amount: float) -> void:
	gape = clampf(amount, 0, 1)
	parts["face"].set_instance_shader_parameter("gape", gape)
	# the fangs lie folded back in the mouth and swing out as it opens
	var out := smoothstep(0.12, 0.95, gape)
	for i in fangs.size():
		var side := -1.0 if i == 0 else 1.0
		var chew := 0.07 * sin(t * 9.0 + i * 1.9) * out
		fangs[i].rotation = Vector3(lerpf(-1.35, 0.42, out) + chew, 0.0, side * (0.05 + 0.20 * out))
		fangs[i].scale = Vector3.ONE * lerpf(0.45, 1.0, out)


func _pose_lurk(dt: float, d: float) -> void:
	var k := clampf(dt * 6.0, 0.0, 1.0)
	parts["abdomen"].scale = Vector3.ONE * (1.0 + 0.04 * sin(t * 1.9))     # breathing
	if d < 18.0:
		_look(dt, 1.1 if not noticed else 2.5)                               # slowly turns to you
		parts["head"].rotation.z = lerpf(parts["head"].rotation.z, 0.5 + 0.08 * sin(t * 0.7), k)
	_jaw(lerpf(gape, (0.24 if noticed else 0.06) + 0.05 * sin(t * 3.1) + 0.10 * maxf(0.0, sin(t * 0.8)) * sin(t * 21.0), k))
	palps(lerpf(arms_out, 0.25 if noticed else 0.0, k))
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


func _pose_rear(dt: float) -> void:
	var age := rear_time - timer
	var rear := smoothstep(0.12,0.32,age)
	var k := 1.0-exp(-24.0*dt)
	parts["body"].rotation.x = -0.13*sin(PI*minf(age/0.2,1.0)) + rear*0.46
	for l in legs:
		_leg(l, rear*(0.95 if l.front else -0.08), 0.0, k)
	_look(dt, 22.0)
	parts["head"].rotation.z = lerpf(0.53,-0.19,rear) + rear*0.06*sin(age*58.0)
	_jaw(smoothstep(0.10,0.29,age))
	palps(rear)


func _pose_grab(dt: float) -> void:
	var k := 1.0-exp(-20.0*dt)
	for l in legs:
		_leg(l, 0.36, (PI/2-l.yaw)*0.46, k)
	_look(dt, 18.0)
	_jaw(1.0)
	palps(1.0)


## A hard impact, a held stare, then a second snap at the lens.
func _pose_latch(dt: float) -> void:
	var age := LATCH_TIME-timer
	# The recorded screams outlast the attack. Fade before the spider disappears.
	if timer < 0.2:
		voice.volume_db = SCREAM_DB + linear_to_db(maxf(0.001, smoothstep(0.0, 0.2, timer)))
	if age >= 1.07 and age-dt < 1.07:
		scratcher.stream = scratches.pick_random()
		scratcher.pitch_scale = 0.78
		scratcher.play()
	var strike := exp(-age*9.0) + exp(-pow((age-1.11)/0.12,2))
	var k := 1.0-exp(-24.0*dt)
	for i in legs.size():
		var l: Dictionary = legs[i]
		var rake := sin(age*18+i*1.3)
		_leg(l, -0.28 + 0.32*rake, (PI/2-l.yaw)*0.48 + 0.11*sin(age*15+i), k)
	_look(dt, 26.0)
	parts["head"].rotation.z = -0.18 + 0.49*smoothstep(0.57,0.66,age) - 0.38*smoothstep(1.0,1.09,age) + strike*0.09*sin(age*48)
	_jaw(1.0-0.78*smoothstep(0.21,0.55,age)+0.78*smoothstep(0.92,1.07,age))
	palps(1.0 + 0.16 * sin(age * 23.0))
	parts["abdomen"].scale = Vector3.ONE * (1.0 + 0.08*sin(t*30.0))
	parts["glow"].light_energy = 0.15 + 0.075*strike
	var cam := _cam()
	cam.h_offset = (0.002+0.013*strike)*sin(age*57)
	cam.v_offset = (0.002+0.011*strike)*sin(age*43)
	get_parent().hit(0.53+0.46*strike)


func _gait(dt: float, speed: float) -> void:
	step_speed = speed
	var freq := 9.0 if state == "flee" else 1.4 + speed * 1.25
	var k := clampf(dt * 25.0, 0.0, 1.0)
	for l in legs:
		var p: float = t * freq * TAU + (PI if l["group"] == 1 else 0.0)
		_leg(l, 0.45 * maxf(0.0, sin(p)), 0.28 * cos(p), k)
	parts["body"].position.y = 0.025 * absf(sin(t * freq * TAU))
	_jaw(lerpf(gape,0.45,k))
	palps(lerpf(arms_out, 0.55 if speed > WANDER_SPEED else 0.15, k))


# ---------------------------------------------------------------- hunters

## Puts a hunter on the ground at `pos` (spiders.gd) and lets it roam.
func place_hunter(pos: Vector3) -> void:
	heading = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	normal = Vector3.UP
	global_transform = Transform3D(_basis(normal, heading), pos)
	parts["body"].rotation = Vector3.ZERO
	parts["body"].position = Vector3.ZERO
	_jaw(0.0)
	state = "wander"
	visible = true
	noticed = false
	path = PackedVector3Array()
	pause_left = randf_range(0.0, 3.0)
	lost_t = 0.0


## Someone heard the player (they stood still too long): go and look there.
func alert(pos: Vector3) -> void:
	if state in ["wander", "search"]:
		last_seen = pos
		_search()


func _search() -> void:
	state = "search"
	target = last_seen
	repath_left = 0.0
	look_left = -1.0


func _hunt(dt: float, cam: Camera3D, d: float) -> void:
	var bait: Node3D = get_parent().bait_for(self)
	if bait or state == "feast":
		_feast(bait, dt, d)
		return
	var pl := cam.get_parent() as Node3D
	var feet := pl.global_position if pl else cam.global_position - Vector3(0, 1.65, 0)
	var flat := Vector2(feet.x - global_position.x, feet.z - global_position.z).length()
	var seen := flat < 60.0 and _detects(pl, cam, flat)
	if seen:
		last_seen = feet
		lost_t = 0.0
	else:
		lost_t += dt
	match state:
		"wander":
			if seen and get_parent().claim_chase(self):     # one hunter after the player at a time
				_spotted(d)
				return
			if pause_left > 0.0:
				pause_left -= dt
				_pose_lurk(dt, d)
				if pause_left <= 0.0:
					target = get_parent().wander_point(global_position)
					repath_left = 0.0
			elif _walk(dt, WANDER_SPEED):
				pause_left = randf_range(1.0, 4.5)
		"spot":
			_pose_rear(dt)
			if timer <= 0.0:
				state = "chase"
				repath_left = 0.0
		"chase":
			if lost_t > LOSE_TIME:
				_search()
				return
			var ok_height := absf(feet.y - global_position.y) < 1.3
			var down: bool = pl != null and pl.get("stunned") != null and pl.stunned > 0.0
			if flat < STRIKE_DIST and ok_height and seen and not down:
				if get_parent().claim_attack(self):
					_windup()
					return
			if flat < STRIKE_DIST:
				_face(feet, dt)
				_pose_lurk(dt, d)                        # waits its turn, staring
				return
			target = last_seen
			_walk(dt, CHASE_SPEED)
			_look(dt, 6.0)
		"search":
			if seen and get_parent().claim_chase(self):
				_flicker(d)
				state = "chase"
				repath_left = 0.0
				return
			if look_left < 0.0:
				if _walk(dt, SEARCH_SPEED):
					look_left = 3.0
			else:
				look_left -= dt
				_pose_lurk(dt, d)
				global_basis = global_basis.rotated(normal, dt * 0.9 * sin(t * 1.3))   # looks round
				heading = -global_basis.z
				if look_left <= 0.0:
					state = "wander"
					pause_left = 0.5


func _feast(bait: Node3D, dt: float, d: float) -> void:
	if bait == null:
		state = "wander"
		pause_left = 1.0
		parts["body"].rotation = Vector3.ZERO
		return
	if state != "feast":
		state = "feast"
		target = bait.global_position
		repath_left = 0.0
		parts["body"].rotation = Vector3.ZERO
	if Vector2(bait.global_position.x - global_position.x, bait.global_position.z - global_position.z).length() > 0.75:
		_walk(dt, CHASE_SPEED)
		return
	bait.eaten = true
	_face(bait.global_position, dt)
	_pose_lurk(dt, d)
	var gulp := absf(sin(t * 5.3 + get_index()))
	parts["body"].rotation.x = -0.24 - 0.10 * gulp            # face down in it
	parts["head"].rotation.y = 0.35 * sin(t * 2.1)
	parts["head"].rotation.x = -0.45 - 0.25 * gulp
	_jaw(0.25 + 0.75 * gulp)


func _spotted(d: float) -> void:
	state = "spot"
	timer = SPOT_TIME
	rear_time = SPOT_TIME
	_flicker(d)


## True when this hunter notices the player now.
func _detects(pl: Node3D, cam: Camera3D, flat: float) -> bool:
	if flat < FEEL_DIST:
		return true
	if pl is CharacterBody3D:
		var v: Vector3 = (pl as CharacterBody3D).velocity
		if Vector2(v.x, v.z).length() > 3.0 and flat < HEAR_RUN:
			return true
	var eye := global_position + normal * 0.45
	var aim := cam.global_position - Vector3(0, 0.45, 0)
	var to := aim - eye
	var dist := to.length()
	var reach := SIGHT_TORCH if atmo and atmo.torch_on else SIGHT_DARK
	if state != "wander":
		reach *= 1.4                                       # it knows where to look
	if dist > reach:
		return false
	if state == "wander" and (-global_basis.z).dot(to / dist) < cos(deg_to_rad(SIGHT_FOV)):
		return false
	var q := PhysicsRayQueryParameters3D.create(eye, aim, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Walks the path to `target`; true once it is there.
func _walk(dt: float, speed: float) -> bool:
	repath_left -= dt
	if repath_left <= 0.0:
		path = get_parent().nav_path(global_position, target)
		path_i = 1
		repath_left = 0.3 if state == "chase" else 4.0
	while path_i < path.size():
		var step := path[path_i] - global_position
		step.y = 0.0
		if step.length() > 0.25:
			break
		path_i += 1
	if path_i >= path.size():
		return true
	var step := path[path_i] - global_position
	step.y = 0.0
	var dist := step.length()
	var dir := step / dist
	heading = heading.lerp(dir, clampf(dt * 7.0, 0.0, 1.0)).normalized()
	var pos := global_position + dir * minf(speed * dt, dist)
	var flame: Node3D = get_parent().lit(pos)
	if flame and pos.distance_to(flame.global_position) < global_position.distance_to(flame.global_position):
		_face(flame.global_position, dt)                   # no further than the edge of the light
		_pose_lurk(dt, _cam().global_position.distance_to(global_position))
		return true
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 1.2, pos + Vector3.DOWN * 2.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var n := Vector3.UP
	if not hit.is_empty() and absf(hit.position.y - path[path_i].y) < 0.8:
		pos.y = hit.position.y
		n = hit.normal
	else:
		pos.y = lerpf(pos.y, path[path_i].y, clampf(dt * 8.0, 0.0, 1.0))
	normal = normal.lerp(n, clampf(dt * 10.0, 0.0, 1.0)).normalized()
	global_transform = Transform3D(_basis(normal, heading), pos)
	_gait(dt, speed)
	return false


func _face(point: Vector3, dt: float) -> void:
	var to := (point - global_position).slide(normal)
	if to.length() > 0.1:
		heading = heading.lerp(to.normalized(), clampf(dt * 8.0, 0.0, 1.0)).normalized()
		global_basis = _basis(normal, heading)
