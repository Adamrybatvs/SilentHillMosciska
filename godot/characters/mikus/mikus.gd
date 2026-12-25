## Mikuś, the creepy kid: a small, fast boy in an oversized dirty T-shirt and shorts, barefoot, with
## short badly cut black hair and black eyes. He exists only at night (fog_town.gd mode "night"); in day and fog he is hidden and silent.
## The model is built here from primitives with joints (no glb), facing -Z like the other characters.
##
## Every 9-22 s he shows up somewhere near the player, picked with ray tests so he stands on ground
## at the player's level and runs only along clear lines (he has no collision body itself):
##   watch  - stands 11-19 m ahead, head tilted, twitching; then sprints screaming past the player
##            (1.3 m to one side) or runs off into the dark;
##   dash   - sprints screaming across in front of the player, 6-10 m away;
##   behind - stands 3.5 m behind the player and giggles; if the player turns and looks at him, he
##            screams in their face and runs; otherwise he is simply gone.
## Coming within 4 m, or holding the flashlight on him for 1.3 s, makes him scream and run.
## He vanishes at the end of a run; when that happens in view, the flashlight stutters to cover it.
## As the witness of story/days.gd (`on_told` set) he only watches, for longer, and lets himself be heard: whoever
## comes up to him without a light hears one word (state "tell"); from a light he runs, and comes back soon.
## Sounds: scream_N.mp3 / giggle_N.mp3 next to this file (ElevenLabs sound effects, see sounds.json),
## footsteps from audio/kid_step.wav.
extends Node3D

const RUN_SPEED := 7.5          # m/s; the player runs at 4.5
const STRIDE := 1.25            # metres per full step cycle
const HEAD := 1.05              # eye height, metres
const GONE_TIME := Vector2(18.0, 40.0)     # seconds between appearances
const FIRST_TIME := Vector2(5.0, 10.0)
# as the witness
const WAITS := 45.0
const BACK_IN := Vector2(6.0, 12.0)
const LET_COME := 2.4           # metres
const LURE := Vector2(3.5, 6.0) # seconds between giggles

var main: Node
var atmo: Node
var active := false
var state := "gone"             # gone, watch, behind, scream, run, tell
var on_told := Callable()       # called when he says it
var lure_left := 0.0
var timer := 0.0
var run_to := Vector3.ZERO
var lit_time := 0.0
var phase := 0.0
var twitch_left := 0.0
var snap := Vector3.ZERO
var last_sin := 0.0
var parts := {}
var voice: AudioStreamPlayer3D
var feet: AudioStreamPlayer3D
var screams: Array[AudioStream] = []
var giggles: Array[AudioStream] = []
var cut: Tween                   # fades a scream out early
var last_scream := -1


func _ready() -> void:
	visible = false
	for i in range(1, 9):
		for pair in [["scream_", screams], ["giggle_", giggles]]:
			var path := "res://characters/mikus/%s%d.mp3" % [pair[0], i]
			if ResourceLoader.exists(path):
				pair[1].append(load(path))
	_build()
	voice = AudioStreamPlayer3D.new()
	voice.bus = &"SFX"
	voice.position = Vector3(0, HEAD, 0)
	voice.unit_size = 3.0
	voice.max_db = 0.0
	voice.volume_db = -4.0
	voice.max_distance = 45.0
	voice.attenuation_filter_cutoff_hz = 6000.0
	add_child(voice)
	feet = AudioStreamPlayer3D.new()
	feet.bus = &"SFX"
	feet.stream = preload("res://audio/kid_step.wav")
	feet.unit_size = 1.6
	feet.volume_db = -3.0
	feet.max_distance = 25.0
	add_child(feet)
	main = get_parent()
	if not main.is_node_ready():
		await main.ready
	atmo = main.get_node("Atmosphere")
	atmo.mode_changed.connect(_on_mode)
	_on_mode(atmo.mode)            # the atmosphere may already have set night (--night)


func _on_mode(m: String) -> void:
	var night := m == "night"
	if night == active:
		return
	active = night
	visible = false
	voice.stop()
	state = "gone"
	timer = randf_range(FIRST_TIME.x, FIRST_TIME.y)


# ---------------------------------------------------------------- model

func _mat(c: Color, rough := 0.8) -> StandardMaterial3D:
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


func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 12
	c.rings = 4
	return c


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = 2.0 * r
	s.radial_segments = 20
	s.rings = 12
	return s


func _pivot(parent: Node3D, n: String, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = n
	p.position = pos
	parent.add_child(p)
	parts[n] = p
	return p


func _build() -> void:
	var skin := _mat(Color(0.56, 0.57, 0.55), 0.7)          # grey, bloodless
	var shirt := _mat(Color(0.42, 0.40, 0.36), 0.95)         # a grown-up's T-shirt, washed grey
	shirt.cull_mode = BaseMaterial3D.CULL_DISABLED
	var shorts := _mat(Color(0.11, 0.12, 0.15), 0.9)
	shorts.cull_mode = BaseMaterial3D.CULL_DISABLED
	var dirt := _mat(Color(0.16, 0.13, 0.10), 1.0)
	var smear := _mat(Color(0.30, 0.25, 0.19), 1.0)
	var hair := _mat(Color(0.014, 0.012, 0.011), 0.5)
	hair.cull_mode = BaseMaterial3D.CULL_DISABLED
	var hole := StandardMaterial3D.new()                     # eye sockets and mouth: flat black
	hole.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hole.albedo_color = Color(0, 0, 0)
	var glint := StandardMaterial3D.new()                    # pin-point pupils that catch any light
	glint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glint.albedo_color = Color(0.42, 0.42, 0.38)

	var body := _pivot(self, "body", Vector3.ZERO)
	for side: int in [-1, 1]:
		var k := "l" if side < 0 else "r"
		var hip := _pivot(body, "hip_" + k, Vector3(0.055 * side, 0.56, 0))
		_mesh(hip, _capsule(0.036, 0.31), Vector3(0, -0.14, 0), skin)
		var leg := CylinderMesh.new()                                 # shorts leg, loose
		leg.top_radius = 0.056
		leg.bottom_radius = 0.062
		leg.height = 0.17
		leg.radial_segments = 10
		leg.cap_top = false
		leg.cap_bottom = false
		_mesh(hip, leg, Vector3(0, -0.06, 0), shorts)
		var knee := _pivot(hip, "knee_" + k, Vector3(0, -0.28, 0))
		_mesh(knee, _capsule(0.029, 0.29), Vector3(0, -0.13, 0), skin)
		_mesh(knee, _sphere(0.03), Vector3(0.0, 0.0, -0.02), dirt, Vector3(1.0, 0.8, 0.5))   # scabbed knee
		var foot := BoxMesh.new()
		foot.size = Vector3(0.055, 0.028, 0.14)
		_mesh(knee, foot, Vector3(0, -0.268, -0.035), dirt)            # bare, filthy soles
	var torso := _pivot(body, "torso", Vector3(0, 0.56, 0))
	var pelvis := CylinderMesh.new()
	pelvis.top_radius = 0.095
	pelvis.bottom_radius = 0.108
	pelvis.height = 0.13
	_mesh(torso, pelvis, Vector3(0, 0.0, 0), shorts, Vector3(1.0, 1.0, 0.75))
	var tee := CylinderMesh.new()                                     # hangs loose to the hips
	tee.top_radius = 0.092
	tee.bottom_radius = 0.135
	tee.height = 0.46
	tee.radial_segments = 9
	tee.cap_top = false
	tee.cap_bottom = false
	_mesh(torso, tee, Vector3(0, 0.17, 0), shirt, Vector3(1.0, 1.0, 0.76))
	for d in [[0.035, 0.12, 0.9, 2.2, 0.25], [-0.045, 0.02, 0.6, 1.6, -0.15]]:   # old dirt down the front
		_mesh(torso, _sphere(0.05), Vector3(d[0], d[1], -0.084 - 0.1 * (0.17 - d[1])), smear, Vector3(d[2], d[3], 0.1), Vector3(-0.2, 0, d[4]))
	for side: int in [-1, 1]:
		var k := "l" if side < 0 else "r"
		var sh := _pivot(torso, "shoulder_" + k, Vector3(0.1 * side, 0.36, 0))
		var sleeve := CylinderMesh.new()
		sleeve.top_radius = 0.04
		sleeve.bottom_radius = 0.048
		sleeve.height = 0.13
		sleeve.cap_top = false
		sleeve.cap_bottom = false
		_mesh(sh, sleeve, Vector3(0, -0.05, 0), shirt)
		_mesh(sh, _capsule(0.025, 0.31), Vector3(0, -0.14, 0), skin)
		var el := _pivot(sh, "elbow_" + k, Vector3(0, -0.29, 0))
		_mesh(el, _capsule(0.021, 0.29), Vector3(0, -0.13, 0), skin)
		_mesh(el, _sphere(0.03), Vector3(0, -0.3, 0), skin, Vector3(0.75, 1.7, 0.45))   # long hands
	var neck := _pivot(torso, "neck", Vector3(0, 0.39, 0))
	_mesh(neck, _capsule(0.026, 0.12), Vector3(0, 0.04, 0), skin)
	var head := _pivot(neck, "head", Vector3(0, 0.08, 0))
	_mesh(head, _sphere(0.105), Vector3(0, 0.11, 0), skin, Vector3(0.93, 1.1, 1.0))
	for side: int in [-1, 1]:
		_mesh(head, _sphere(0.025), Vector3(0.037 * side, 0.125, -0.086), hole, Vector3(1.0, 1.25, 0.45))
		_mesh(head, _sphere(0.005), Vector3(0.037 * side, 0.122, -0.097), glint)
		_mesh(head, _sphere(0.022), Vector3(0.1 * side, 0.11, 0.0), skin, Vector3(0.4, 1.0, 0.8))   # ears
	parts["mouth"] = _mesh(head, _sphere(0.03), Vector3(0, 0.05, -0.093), hole, Vector3(0.8, 0.22, 0.4))
	var cap := SphereMesh.new()
	cap.radius = 0.113
	cap.height = 0.113
	cap.is_hemisphere = true
	_mesh(head, cap, Vector3(0, 0.13, 0.01), hair, Vector3(1.0, 0.95, 1.06))
	# short, uneven, badly cut hair: a ragged fringe that stops above the eyes, longer at the nape,
	# a few tufts sticking up on the crown
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	for i in 30:
		var a := float(i) / 30.0 * TAU
		var front := absf(wrapf(a - PI, -PI, PI))
		var l := rng.randf_range(0.05, 0.075) if front < 0.9 else (rng.randf_range(0.07, 0.1) if front < 2.0 else rng.randf_range(0.11, 0.15))
		if absf(wrapf(a - PI / 2.0, -PI, PI)) < 0.25 or absf(wrapf(a + PI / 2.0, -PI, PI)) < 0.25:
			l = 0.05                                                  # clear of the ears
		var strand := BoxMesh.new()
		strand.size = Vector3(0.032, l, 0.006)
		_mesh(head, strand, Vector3(sin(a) * 0.106, 0.215 - l * 0.5, cos(a) * 0.106), hair, Vector3.ONE,
			Vector3(-0.18 + rng.randf_range(-0.12, 0.12), a, rng.randf_range(-0.15, 0.15)))
	for i in 5:
		var tuft := BoxMesh.new()
		tuft.size = Vector3(0.025, 0.06, 0.006)
		var a := rng.randf_range(0.0, TAU)
		_mesh(head, tuft, Vector3(sin(a) * 0.03, 0.24, 0.02 + cos(a) * 0.03), hair, Vector3.ONE,
			Vector3(rng.randf_range(-0.6, 0.6), a, rng.randf_range(-0.6, 0.6)))
	for mi in find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


# ---------------------------------------------------------------- behaviour

func _player() -> Node3D:
	return main.get("player")


func _cam() -> Camera3D:
	return get_viewport().get_camera_3d()


func _physics_process(dt: float) -> void:
	if not active or _player() == null or _cam() == null:
		return
	timer -= dt
	var p := _player().global_position
	var flat := Vector2(p.x - global_position.x, p.z - global_position.z).length()
	match state:
		"gone":
			if timer <= 0.0:
				appear("watch" if on_told.is_valid() else ["watch", "watch", "dash", "behind"].pick_random())
		"tell":
			_face(p, dt * 6.0)
			_pose_watch(dt)
			_to("shoulder_r", Vector3(1.5, 0, 0.0), clampf(dt * 12.0, 0.0, 1.0))      # points at him
			_to("elbow_r", Vector3.ZERO, clampf(dt * 12.0, 0.0, 1.0))
			if timer <= 0.0:
				_vanish()
		"watch" when on_told.is_valid():
			_witness(dt, p, flat)
		"watch":
			_face(p, dt * 3.0)
			_pose_watch(dt)
			lit_time = lit_time + dt if _in_torch() else maxf(0.0, lit_time - dt)
			if flat < 4.0 or lit_time > 1.3:
				_scream_and_run(randf() < 0.4)
			elif timer <= 0.0:
				if randf() < 0.6:
					_scream_and_run(true)
				else:
					_start_run(_away_target(), false)
		"behind":
			_face(p, dt * 4.0)
			_pose_watch(dt)
			if _looked_at():
				_scream_and_run(false)
				atmo.flicker(0.7)
			elif timer <= 0.0:
				_vanish()
		"scream":
			_face(p, dt * 8.0)
			_pose_scream(dt)
			if timer <= 0.0:
				_start_run(run_to, false)
		"run":
			_run(dt, flat)


func _witness(dt: float, p: Vector3, flat: float) -> void:
	_face(p, dt * 3.0)
	_pose_watch(dt)
	lit_time = lit_time + dt if _in_torch() else maxf(0.0, lit_time - dt)
	lure_left -= dt
	if lit_time > 0.5 or (flat < 4.0 and atmo.torch_on):
		_scream_and_run(false)
	elif flat < LET_COME:
		state = "tell"
		timer = 3.2
		var told := on_told
		on_told = Callable()
		told.call()
	elif timer <= 0.0 or flat > 28.0:
		_vanish()
	elif lure_left <= 0.0 and not giggles.is_empty():
		lure_left = randf_range(LURE.x, LURE.y)
		_say(giggles.pick_random(), -3.0)


## Places Mikuś for one appearance. kind: watch, dash or behind. Returns false if no spot was found
## this time (it tries again in 2 s).
func appear(kind: String) -> bool:
	var pl := _player()
	var p := pl.global_position
	var fwd := -_cam().global_basis.z
	fwd = Vector3(fwd.x, 0, fwd.z).normalized()
	var side := fwd.cross(Vector3.UP)
	for attempt in 14:
		match kind:
			"watch":
				var d := fwd.rotated(Vector3.UP, deg_to_rad(randf_range(-40, 40)))
				var spot = _ground(p + d * randf_range(11.0, 19.0), p.y)
				if spot != null and _los(spot) and _clear(p, spot):
					_show(spot, "watch", WAITS if on_told.is_valid() else randf_range(3.0, 7.0))
					lure_left = randf_range(0.5, 1.5)
					if giggles.size() > 0 and randf() < 0.35:
						_say(giggles.pick_random(), -6.0)
					return true
			"dash":
				var mid := p + fwd.rotated(Vector3.UP, deg_to_rad(randf_range(-20, 20))) * randf_range(6.0, 10.0)
				var s := 1.0 if randf() < 0.5 else -1.0
				var a = _ground(mid - side * s * 10.0, p.y)
				var b = _ground(mid + side * s * 12.0, p.y)
				if a != null and b != null and _clear(a, b):
					_show(a, "run", 0.0)
					_scream()
					_start_run(b, false)
					return true
			"behind":
				var spot = _ground(p - fwd * randf_range(3.0, 4.0) + side * randf_range(-1.0, 1.0), p.y)
				if spot != null and _clear(p, spot):
					_show(spot, "behind", 6.0)
					if giggles.size() > 0:
						_say(giggles.pick_random(), -2.0)
					return true
	timer = 2.0
	return false


func _show(at: Vector3, s: String, t: float) -> void:
	global_position = at
	_face(_player().global_position, 1.0)
	visible = true
	state = s
	timer = t
	lit_time = 0.0
	twitch_left = 0.0


func _vanish() -> void:
	if visible and _on_screen() and global_position.distance_to(_cam().global_position) < 18.0:
		atmo.flicker(0.35)              # gone while the light stutters
	visible = false
	state = "gone"
	timer = randf_range(BACK_IN.x, BACK_IN.y) if on_told.is_valid() else randf_range(GONE_TIME.x, GONE_TIME.y)


func _scream() -> void:
	if screams.is_empty():
		return
	var i := randi() % screams.size()
	if i == last_scream and screams.size() > 1:
		i = (i + 1) % screams.size()
	last_scream = i
	_say(screams[i], -5.0, Vector2(0.86, 0.98))         # a touch lower: a boy, not a girl
	# the recordings run 4-5 s; a short yell is enough: fade out after 1.3-1.9 s
	cut = create_tween()
	cut.tween_interval(randf_range(1.3, 1.9))
	cut.tween_property(voice, "volume_db", -40.0, 0.35)
	cut.tween_callback(voice.stop)
	if global_position.distance_to(_player().global_position) < 12.0:
		atmo.flicker(0.6)


func _say(s: AudioStream, db: float, pitch := Vector2(0.94, 1.06)) -> void:
	if cut and cut.is_valid():
		cut.kill()
	voice.stream = s
	voice.volume_db = db
	voice.pitch_scale = randf_range(pitch.x, pitch.y)
	voice.play()


## Scream on the spot, then run: past the player (past = true) or away from them.
func _scream_and_run(past: bool) -> void:
	_scream()
	run_to = _past_target() if past else _away_target()
	state = "scream"
	timer = randf_range(0.5, 0.9)


func _start_run(to: Vector3, _unused: bool) -> void:
	if to == Vector3.INF:
		_vanish()
		return
	run_to = to
	state = "run"


func _past_target() -> Vector3:
	var p := _player().global_position
	var dir := Vector3(p.x - global_position.x, 0, p.z - global_position.z).normalized()
	var side := dir.cross(Vector3.UP)
	for s: float in [1.3, -1.3]:
		var t = _ground(p + side * s + dir * 14.0, p.y)
		if t != null and _clear(global_position, t):
			return t
	return _away_target()


func _away_target() -> Vector3:
	var p := _player().global_position
	var dir := Vector3(global_position.x - p.x, 0, global_position.z - p.z).normalized()
	for ang: float in [0.0, 40.0, -40.0, 80.0, -80.0]:
		var t = _ground(global_position + dir.rotated(Vector3.UP, deg_to_rad(ang)) * 15.0, global_position.y)
		if t != null and _clear(global_position, t):
			return t
	return Vector3.INF


func _run(dt: float, player_dist: float) -> void:
	var to := Vector3(run_to.x - global_position.x, 0, run_to.z - global_position.z)
	if to.length() < 0.4:
		_vanish()
		return
	var step := to.normalized() * minf(RUN_SPEED * dt, to.length())
	var next := global_position + step
	var g = _ground(next, global_position.y)
	if g == null:
		_vanish()
		return
	next.y = lerpf(global_position.y, g.y, clampf(dt * 15.0, 0.0, 1.0))
	global_position = next
	rotation.y = atan2(-to.x, -to.z)
	_pose_run(dt, RUN_SPEED * dt)
	if player_dist < 1.6:
		atmo.flicker(0.25)


func _face(target: Vector3, k: float) -> void:
	var d := Vector3(target.x - global_position.x, 0, target.z - global_position.z)
	if d.length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), clampf(k, 0.0, 1.0))


## Ground under p at about the player's level (ref_y), or null for walls, roofs and drops.
func _ground(p: Vector3, ref_y: float):
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, ref_y + 1.4, p.z), Vector3(p.x, ref_y - 2.5, p.z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or absf(hit.position.y - ref_y) > 0.9:
		return null
	return hit.position


## Nothing solid between a and b at shin and chest height.
func _clear(a: Vector3, b: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	for h: float in [0.35, 0.9]:
		var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, h, 0), b + Vector3(0, h, 0), 1)
		if not space.intersect_ray(q).is_empty():
			return false
	return true


func _los(spot: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(_cam().global_position, spot + Vector3(0, HEAD, 0), 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _on_screen() -> bool:
	var c := _cam()
	var to := (global_position + Vector3(0, 0.7, 0) - c.global_position).normalized()
	return to.dot(-c.global_basis.z) > 0.6


func _looked_at() -> bool:
	var c := _cam()
	var to := (global_position + Vector3(0, 0.8, 0) - c.global_position).normalized()
	return to.dot(-c.global_basis.z) > 0.82 and _los(global_position)


func _in_torch() -> bool:
	var f: SpotLight3D = atmo.flashlight
	if not atmo.torch_on or f == null or not is_instance_valid(f) or f.light_energy < 1.0:
		return false
	var to := global_position + Vector3(0, 0.8, 0) - f.global_position
	if to.length() > 22.0:
		return false
	return rad_to_deg(to.normalized().angle_to(-f.global_basis.z)) < f.spot_angle * 0.8 and _los(global_position)


# ---------------------------------------------------------------- poses

func _to(n: String, r: Vector3, k: float) -> void:
	parts[n].rotation = parts[n].rotation.lerp(r, k)


## Head turned to the camera, as far as the neck allows.
func _look(k: float, extra := Vector3.ZERO) -> void:
	var local: Vector3 = parts["torso"].to_local(_cam().global_position) - Vector3(0, 0.55, 0)
	var yaw := clampf(atan2(-local.x, -local.z), -1.3, 1.3)
	var pitch := clampf(atan2(local.y, Vector2(local.x, local.z).length()), -0.5, 0.5)
	_to("neck", Vector3(0, yaw * 0.4, 0), k)
	_to("head", Vector3(pitch, yaw * 0.6, 0) + extra, k)


func _pose_watch(dt: float) -> void:
	var k := clampf(dt * 8.0, 0.0, 1.0)
	for s in ["l", "r"]:
		var side := -1.0 if s == "l" else 1.0
		_to("hip_" + s, Vector3(0.02, 0, 0.03 * side), k)
		_to("knee_" + s, Vector3(-0.06, 0, 0), k)
		_to("shoulder_" + s, Vector3(0.0, 0, 0.05 * side), k)
		_to("elbow_" + s, Vector3(0.08, 0, 0), k)
	_to("torso", Vector3(0.06, 0, 0), k)
	parts["mouth"].scale.y = lerpf(parts["mouth"].scale.y, 0.22, k)
	# the head sits tilted and snaps to a new angle now and then, with no easing
	twitch_left -= dt
	if twitch_left <= 0.0:
		twitch_left = randf_range(0.5, 2.6)
		snap = Vector3(randf_range(-0.15, 0.2), randf_range(-0.35, 0.35), randf_range(0.35, 0.75) * (1.0 if randf() < 0.75 else -1.0))
		_look(1.0, snap)
	else:
		_look(clampf(dt * 2.0, 0.0, 1.0), snap)
	parts["body"].position = Vector3(0, 0, 0)
	parts["body"].rotation.z = 0.015 * sin(Time.get_ticks_msec() * 0.0011)


func _pose_scream(dt: float) -> void:
	var k := clampf(dt * 14.0, 0.0, 1.0)
	for s in ["l", "r"]:
		var side := -1.0 if s == "l" else 1.0
		_to("hip_" + s, Vector3(0, 0, 0.1 * side), k)
		_to("knee_" + s, Vector3(-0.15, 0, 0), k)
		_to("shoulder_" + s, Vector3(-0.25, 0, 0.75 * side), k)       # arms rigid, out and down
		_to("elbow_" + s, Vector3(0.0, 0, 0), k)
	_to("torso", Vector3(0.18, 0, 0), k)                              # leaning back
	_to("neck", Vector3(0.1, 0, 0), k)
	_to("head", Vector3(0.45, 0, randf_range(-0.08, 0.08)), k)         # face up, shaking
	parts["mouth"].scale.y = lerpf(parts["mouth"].scale.y, 1.5, k)
	parts["body"].position = Vector3(randf_range(-0.012, 0.012), 0, randf_range(-0.012, 0.012))


func _pose_run(dt: float, dist: float) -> void:
	phase = fmod(phase + dist / STRIDE * TAU, TAU)
	var s := sin(phase)
	var c := cos(phase)
	var k := clampf(dt * 20.0, 0.0, 1.0)
	for name_: String in ["l", "r"]:
		var side := -1.0 if name_ == "l" else 1.0
		var ls := s * side
		var lc := c * side
		_to("hip_" + name_, Vector3(0.95 * ls, 0, 0.02 * side), k)
		_to("knee_" + name_, Vector3(-(0.15 + 1.5 * maxf(0.0, lc) * maxf(0.0, 0.5 - ls)), 0, 0), k)
		# arms hang stiff and trail behind, barely swinging
		_to("shoulder_" + name_, Vector3(-0.55 + 0.1 * ls, 0, 0.16 * side), k)
		_to("elbow_" + name_, Vector3(0.05, 0, 0), k)
	_to("torso", Vector3(-0.34, 0.12 * s, 0), k)
	parts["mouth"].scale.y = lerpf(parts["mouth"].scale.y, 1.1 if voice.playing else 0.22, k)
	_look(k, Vector3(0.3, 0, 0))                                      # keeps staring at you
	parts["body"].position = Vector3(0, 0.06 * absf(s), 0)
	parts["body"].rotation.z = 0.06 * s
	if signf(s) != signf(last_sin):                                   # a foot lands
		feet.pitch_scale = randf_range(0.9, 1.15)
		feet.play()
	last_sin = s
