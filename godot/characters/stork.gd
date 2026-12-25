## The night stork (characters/stork/, built by build_stork.py). It sits on a roof near the player, plucked and hunched, its face
## turned away. Whoever comes near hears the bill clatter; the head comes round, the neck rises over the eaves, waits, and
## the last few metres it crosses in a single jerk and hangs before the player's eyes. That is the warning: whoever does not get
## out of its reach (or under a roof, or into the light of a candle) and does not hit it with the plank within WARN seconds is
## taken by the head, lifted off the ground, shaken like a frog and dropped. HITS blows of the plank kill it for the night: it
## falls off the roof. Attacks go through spiders.gd, as those of the spiders and the centipede: one monster at a time.
## There are three (main.gd), out from the night that spiders.gd says, never two within reach of the same spot (APART).
## Local forward is -Z, the origin is on the roof between its feet.
extends Node3D

const Model := preload("res://characters/stork/stork_model.gd")
const SIZE := 1.2                                       # everything below is in the bird's own units; about 2.2 m to the top of the neck
const HIP := Vector3(0, 0.845, 0.05)
const NECK_ROOT := Vector3(0, 0.300, -0.300)            # from the hip, as SHOULDER
const SHOULDER := Vector3(0.128, 0.272, -0.205)
const UPPER := 0.302                                    # shoulder to elbow
const REST := Vector3(-0.17, 1.10, -0.62)               # the head, tucked in
const NECK := 1.70                                      # length of the neck as modelled (neck.gdshaderinc)
const HEAD := 0.98                                      # size of the head
const REACH := 7.5                                      # how far the neck can go (9 m)
const FACE := 0.84                                      # metres from the player's eyes to the middle of the head; the bill ends 0.5 m closer
const WARN := 1.7                                       # seconds it hangs there before it takes hold
const PATIENCE := 6.0                                   # it gives up when it may not attack
const SNAP := 0.26                                      # the bill closes round the head
const SHAKE_AT := 0.9                                   # of the lift: up first, then shaken
const LIFT := 2.5                                       # seconds until it lets go
const HIGH := 2.3                                       # metres off the ground, if there is room
const GRIP := 0.40                                      # metres from the eyes to the middle of its head: they are between its jaws
const SATED := 16.0                                     # seconds of peace after an attack
const SORE := 5.0                                       # and after a blow
const HITS := 3
const GROUND := 0.145                                   # lying on its side: from its middle to the ground
const APART := 2.0 * REACH * SIZE                       # metres between the roofs of two of them
const PLACES := 30                                      # to look at for its fall
const TIP := 0.40                                       # dying: it sways, then falls
## seconds at which the bill strikes in audio/stork_clatter.mp3
const STRIKES := [0.74, 0.94, 1.02, 1.07, 1.2, 1.28, 1.38, 1.57, 1.77, 1.92, 2.18, 2.44, 2.57, 2.71, 2.86, 2.95, 3.01, 3.08,
	3.15, 3.21, 3.28, 3.35, 3.42, 3.48, 3.57, 3.63, 3.71, 3.86, 3.92, 4.0, 4.07, 4.16, 4.3, 4.46, 4.64, 4.69]

var which := 0                                          # of the three
var relocating := false
var sweep := 0.0
var cam: Camera3D
var head := Node3D.new()
var face: MeshInstance3D
var trunk := Node3D.new()
var neck: MeshInstance3D
var arms := {}                                          # side -> [upper arm, forearm]
var clicks := AudioStreamPlayer3D.new()
var shriek := AudioStreamPlayer3D.new()
var glow := OmniLight3D.new()                           # a little light on the face when it hangs before the player
var elapsed := 0.0
var reach := 0.0
var wait := 0.0
var tilt := 0.0
var next_click := 0.0
var target := REST
var state := "sit"                                      # sit, snap, lift, dead
var held := 0.0                                         # seconds in this state
var hang := 0.0                                         # seconds before the player's face
var calm := 0.0                                         # it leaves the player alone for so long
var sore := 0.0
var hits := 0
var player: Node3D
var nav: Node                                           # spiders.gd
var atmo: Node
var base := Vector3.ZERO                                # where the seized player stood
var room := 0.0                                         # how far up there is room for them
var facing := Vector3.FORWARD                           # where they look
var fall_from := Transform3D.IDENTITY
var fall_to := Transform3D.IDENTITY
var curve := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var limp_from := []                                     # the neck and the head at the moment of death
var landed := false
var cloud := CPUParticles3D.new()
var place := {}                                         # where it would fall: position, normal, way
var place_worth := -INF
var place_next := PLACES
var thud := AudioStreamPlayer3D.new()


func _ready() -> void:
	add_to_group("storks")
	player = get_parent().player
	cam = player.cam
	nav = get_node_or_null("../Spiders")
	atmo = get_node("../Atmosphere")
	atmo.mode_changed.connect(_mode)
	_mode(atmo.mode)


func _mode(mode: String) -> void:
	reset_perch()
	var out: bool = mode == "night" and (nav == null or which < nav.level()["storks"])
	if out and not face:
		build()
	set_physics_process(out)


## The start of a night: alive and whole, not on any roof yet.
func reset_perch() -> void:
	if state in ["snap", "lift"]:
		_free_view()
	if nav and nav.attacker == self:
		nav.release_attack(self, false)
	state = "sit"
	hits = 0
	calm = 0.0
	sore = 0.0
	relocating = false
	_leave()


## Off this roof; it will look for another one.
func _leave() -> void:
	hide()
	place = {}
	place_next = PLACES
	sweep = 0.0
	for sound: AudioStreamPlayer3D in [clicks, shriek, thud]:
		if sound.is_inside_tree():
			sound.stop()
	elapsed = 0.0
	held = 0.0
	hang = 0.0
	wait = 0.27 * which                                 # looking for a roof is slow: never two in the same frame
	reach = 0.0
	tilt = 0.0
	next_click = 0.8
	target = REST


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1))

## Another of them sits too near `p`.
func _taken(p: Vector3) -> bool:
	for bird in get_tree().get_nodes_in_group("storks"):
		if bird != self and bird.visible and bird.state != "dead" and bird.global_position.distance_to(p) < APART:
			return true
	return false


func _perch(eye: Vector3) -> void:
	# Look for a roof with a free drop on the near side and support under both hands.
	var forward := -cam.global_basis.z
	for i in 48:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, sweep + i * 2.4 + cam.global_rotation.y)
		if forward.dot(dir) > 0.3:                      # it is there when they turn round; it does not appear before their eyes
			continue
		var p := eye + dir * (10.0 if i == 0 else 4.0 + fmod(i * 3.7, 12.0))
		var hit := _ray(p + Vector3.UP*12, p + Vector3.UP*0.7)
		if hit.is_empty() or hit.normal.y < 0.65:
			continue
		p = hit.position
		if p.y < 2.6 or p.y > 8.5 or _taken(p):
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
		if not _ray(eye,p+Vector3.UP*1.7).is_empty():
			continue
		global_position = p
		look_at(p-dir)
		show()
		return
	sweep += 0.37


func _physics_process(dt: float) -> void:
	var eye := cam.global_position
	held += dt
	calm -= dt
	sore = maxf(0.0, sore - dt)
	if state == "dead":
		_fall(dt)
		return
	if place_next < PLACES:
		_look_for_place(place_next)
		place_next += 1
	if state != "sit":
		elapsed += dt
		_hold(dt)
		return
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
		_leave()
		relocating = true
		return
	elapsed += dt
	var near: bool = local.length() < REACH and local.z < -0.65 and elapsed > 1.4 and calm <= 0.0 \
			and player.stunned <= 0.0 and not player.flying and not (nav and nav.lit(player.global_position))
	var end := eye + (to_global(Vector3(0, 1.3, -0.3)) - eye).normalized() * (FACE + 0.20 * smoothstep(WARN - 0.55, WARN - 0.05, hang))
	if near:
		near = _ray(to_global(Vector3(0, 1.9, -0.8)), eye).is_empty()
	# Hesitate over the eaves, then cross the last few metres in a single jerk.
	var speed := 0.46 if reach < 0.46 else (0.13 if reach < 0.60 else 1.95)
	if near and reach < 0.6 and reach + dt * speed >= 0.6:
		next_click = elapsed + 1.6
		clicks.stop()
		shriek.pitch_scale = randf_range(0.72, 0.84)
		shriek.play()
	reach = move_toward(reach, 1.0 if near else 0.0, dt * (speed if near else (3.0 if sore > 0.0 else 0.85)))
	if near:
		target = target.lerp(to_local(end), 1.0 - exp(-dt * 5))
	hang = hang + dt if near and reach >= 1.0 else 0.0
	pose(eye, dt)
	if hang > WARN and _may_attack():
		_grab()
		return
	if hang > PATIENCE:
		calm = 8.0
	if elapsed >= next_click and local.length() < 20 and not shriek.playing:
		clicks.pitch_scale = randf_range(0.80, 0.96)
		clicks.play()
		next_click = elapsed + randf_range(8, 15)


# ---------------------------------------------------------------- the attack

func _may_attack() -> bool:
	return nav != null and player.stunned <= 0.0 and get_tree().get_nodes_in_group("modal").is_empty() and nav.claim_attack(self)


func _grab() -> void:
	state = "snap"
	held = 0.0
	hang = 0.0
	base = player.global_position
	facing = Vector3(global_position.x - base.x, 0, global_position.z - base.z).normalized()
	# how far up they fit
	var ball := PhysicsShapeQueryParameters3D.new()
	ball.shape = SphereShape3D.new()
	ball.shape.radius = 0.34
	ball.collision_mask = 1
	ball.exclude = [player.get_rid()]
	ball.transform.origin = base + Vector3.UP * 1.45
	ball.motion = Vector3.UP * (HIGH + 0.5)
	room = maxf(0.0, get_world_3d().direct_space_state.cast_motion(ball)[0] * (HIGH + 0.5) - 0.5)
	clicks.stop()
	shriek.pitch_scale = randf_range(0.95, 1.05)
	shriek.play()
	atmo.flicker(0.6)


## The seized player: cannot move, looks down its throat, goes up with it.
func _hold(dt: float) -> void:
	var close := smoothstep(0.0, SNAP, held) if state == "snap" else 1.0
	var up := 0.0
	var shake := 0.0
	if state == "lift":
		up = room * smoothstep(0.0, SHAKE_AT, held)
		shake = smoothstep(SHAKE_AT - 0.25, SHAKE_AT + 0.1, held)
		up -= 0.22 * shake * absf(sin(held * 11.0)) * minf(room, 1.0)
	player.stunned = maxf(player.stunned, 0.15)
	player.velocity = Vector3.ZERO
	player.global_position = base + Vector3.UP * up
	var k := 1.0 - exp(-dt * 16.0)
	player.rotation.y = lerp_angle(player.rotation.y, atan2(-facing.x, -facing.z), k)
	cam.rotation.x = lerpf(cam.rotation.x, 0.30 + 0.10 * shake * sin(held * 17.0), k)
	cam.rotation.z = shake * 0.42 * sin(held * 11.0)
	cam.h_offset = (0.004 + 0.018 * shake) * sin(elapsed * 47.0)
	cam.v_offset = (0.004 + 0.014 * shake) * sin(elapsed * 39.0)
	nav.hit(0.25 * close + 0.30 * shake)
	var eye := cam.global_position
	var along := (facing + Vector3.UP * 0.31).normalized()
	var over := (Vector3.UP - along * along.y).normalized()
	target = to_local(eye + along * lerpf(FACE + 0.2, GRIP, close) + over * 0.075 * close)
	reach = 1.0
	pose(eye, dt)
	if state == "snap" and held >= SNAP:
		state = "lift"
		held = 0.0
		nav.bite()
		atmo.flicker(LIFT)
	elif state == "lift" and held >= LIFT:
		_let_go()


func _free_view() -> void:
	cam.h_offset = 0.0
	cam.v_offset = 0.0
	cam.rotation.z = 0.0


## Dropped where they stood: they fall by themselves (player.gd).
func _let_go() -> void:
	_free_view()
	state = "sit"
	held = 0.0
	calm = SATED
	next_click = elapsed + 2.5
	atmo.blackout(0.8)
	player.velocity = Vector3.ZERO
	player.knock_down(1.6)
	nav.release_attack(self, true)                       # the madness; perhaps GAME OVER


## Its face hangs before theirs and nobody else is at them: the plank meets it before anything else.
func upon_player() -> bool:
	return reach > 0.9 and nav.attacker == null


## A blow of the plank (night_plank.gd). True when it hit the head.
func strike(from: Camera3D) -> bool:
	if not visible or state != "sit" or player.stunned > 0.0:
		return false
	var delta := head.global_position - from.global_position
	if delta.length() > 2.95 or -from.global_basis.z.dot(delta.normalized()) < 0.56 or not _ray(from.global_position, head.global_position).is_empty():
		return false
	hits += 1
	if hits < HITS:
		place = {}
		place_worth = -INF
		place_next = 0
	hang = 0.0
	sore = 0.8
	calm = SORE
	_feathers(head.global_position, delta.normalized())
	clicks.stop()
	shriek.pitch_scale = randf_range(1.05, 1.2)
	shriek.play()
	next_click = elapsed + 3.0
	if hits >= HITS:
		_die()
	return true


# ---------------------------------------------------------------- its death

func _die() -> void:
	if nav and nav.attacker == self:
		nav.release_attack(self, false)
	state = "dead"
	held = 0.0
	landed = false
	glow.hide()
	shriek.pitch_scale = 0.62
	shriek.play()
	fall_from = global_transform
	fall_to = _landing()
	var root := trunk.transform * NECK_ROOT
	limp_from = [curve[0], curve[1], root + curve[2], head.basis.orthonormalized().get_rotation_quaternion(), arms[1][0].transform,
		arms[1][1].transform, arms[-1][0].transform, arms[-1][1].transform]


## Looks for a place where it would come to lie: on the ground below the eaves, with room for it, where the player sees it.
## It starts with the first blow, one spot a frame, because all of it at once would hold up the picture.
func _look_for_place(i: int) -> void:
	var out := -global_basis.z
	out = Vector3(out.x, 0, out.z).normalized()
	var far: float = [1.2, 1.7, 2.3, 3.0, 3.8, 4.6][i / 5]
	var along: float = [0.0, -1.5, 1.5, -3.0, 3.0][i % 5]
	var spot := global_position + out * far + out.cross(Vector3.UP) * along
	var hit := _ray(spot + Vector3.UP * 0.5, spot + Vector3.DOWN * 12.0)
	if hit.is_empty() or hit.normal.y < 0.8:
		return
	var worth := -0.12 * far - 0.05 * absf(along)
	if hit.position.y > player.global_position.y + 0.35:                     # not on a hedge or a shed
		worth -= 3.0
	if _ray(cam.global_position, hit.position + Vector3.UP * 0.4).is_empty():
		worth += 1.5
	for turn in 8:
		var lie := out.rotated(Vector3.UP, turn * TAU / 8.0)
		var free := worth
		for d: float in [0.8, 1.6, 2.4]:                                     # level ground under all of it
			var there: Vector3 = hit.position + lie * d
			var under := _ray(there + Vector3.UP * 0.9, there + Vector3.DOWN * 0.6)
			free += 1.0 if not under.is_empty() and absf(under.position.y - hit.position.y) < 0.2 else 0.0
		for high: float in [0.25, 0.7]:                                     # and nothing in the way
			var from: Vector3 = hit.position + Vector3.UP * high
			for a: float in [-0.35, 0.0, 0.35]:
				free += 0.5 if _ray(from, from + lie.rotated(Vector3.UP, a) * 2.5).is_empty() else 0.0
			free += 1.0 if _ray(from, from - lie * 0.5).is_empty() else 0.0
		if free > place_worth:
			place_worth = free
			place = {"position": hit.position, "normal": hit.normal, "way": lie}


func _landing() -> Transform3D:
	var at := place
	if at.is_empty():                                    # it dies on the roof
		at = {"position": global_position, "normal": Vector3.UP, "way": -global_basis.z.normalized()}
	var x: Vector3 = -at.normal
	var way: Vector3 = at.way
	var y := (way - x * way.dot(x)).normalized()
	return Transform3D(Basis(x, y, x.cross(y)).scaled_local(Vector3.ONE * SIZE), at.position - x * GROUND * SIZE)


## Sways, topples over the eaves, lies there for the rest of the night.
func _fall(_dt: float) -> void:
	var drop := maxf(0.05, fall_from.origin.y - fall_to.origin.y)
	var whole := TIP + sqrt(drop / 4.9)
	if held > whole + 2.0:
		return
	var turn := smoothstep(0.0, whole, held)
	var there := fall_from.origin.lerp(fall_to.origin, smoothstep(0.1, whole, held))
	there.y = maxf(fall_to.origin.y, fall_from.origin.y - 4.9 * maxf(0.0, held - TIP) ** 2)
	var after := held - whole
	if after > 0.0:
		there.y += 0.09 * absf(sin(after * 9.0)) * exp(-after * 6.0)
		if not landed:
			landed = true
			thud.play()
			_feathers(fall_to * Vector3(0, 0.9, 0), Vector3.UP)
			var slime: Node3D = preload("res://characters/spider/slime.gd").new()
			get_parent().add_child(slime)
			slime.global_position = fall_to * Vector3(GROUND - 0.02, 0.9, 0)
			slime.scale = Vector3.ONE * 0.6
	var q := fall_from.basis.orthonormalized().get_rotation_quaternion().slerp(fall_to.basis.orthonormalized().get_rotation_quaternion(), turn)
	global_transform = Transform3D(Basis(q).scaled_local(Vector3.ONE * SIZE), there)
	# the neck and the wings go limp
	var w := smoothstep(0.05, whole + 0.25, held)
	var root := trunk.transform * NECK_ROOT
	var end := Vector3(GROUND - 0.075, 1.72, -0.98)
	head.position = (limp_from[2] as Vector3).lerp(end, w)
	var rest := Basis.looking_at(Vector3(0, -0.50, -0.86), Vector3(0, 0.86, -0.50)).get_rotation_quaternion()
	head.basis = Basis((limp_from[3] as Quaternion).slerp(rest, w)).scaled_local(Vector3.ONE * HEAD)
	var last := head.transform * Vector3(0, -0.012, 0.030) - root
	var low := GROUND - 0.055 - root.x
	_neck(root, (limp_from[0] as Vector3).lerp(Vector3(low, 0.62, -0.75), w), (limp_from[1] as Vector3).lerp(Vector3(low, last.y + 0.50, last.z + 0.85), w), last, Vector3.BACK)
	var limp := [Vector3(0.05, 0.25, 0.95), Vector3(0.02, -0.55, 0.80), Vector3(0.30, 0.45, -0.80), Vector3(0.80, 0.10, -0.55)]
	for s: int in arms:
		var n := 0 if s > 0 else 2
		var shoulder := trunk.transform * (SHOULDER * Vector3(s, 1, 1))
		var a: Transform3D = limp_from[4 + n]
		var b: Transform3D = limp_from[5 + n]
		var up := (a.basis.x * s).lerp(limp[n], w).normalized()
		var down := (b.basis.x * s).lerp(limp[n + 1], w).normalized()
		_bone(arms[s][0], s, shoulder, up, (-a.basis.y).lerp(Vector3(0.1, -1, 0.2), w))
		_bone(arms[s][1], s, shoulder + up * UPPER, down, (-b.basis.y).lerp(Vector3(0.1, -1, 0.2), w))
	face.set_instance_shader_parameter("gape", lerpf(0.9, 0.45, w))


## A handful of its feathers.
func _feathers(at: Vector3, away: Vector3) -> void:
	cloud.global_position = at
	cloud.direction = away + Vector3.UP * 0.4
	cloud.restart()


## Made once: a new one at every blow held up the picture for 22 ms.
func _make_cloud() -> void:
	var card := QuadMesh.new()
	card.size = Vector2(0.065, 0.15)
	var m := StandardMaterial3D.new()
	m.albedo_texture = preload("res://characters/stork/feathers.png")
	m.albedo_color = Color(0.80, 0.74, 0.62)
	m.uv1_scale = Vector3(0.125, 1, 1)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	card.material = m
	cloud.mesh = card
	cloud.amount = 26
	cloud.one_shot = true
	cloud.explosiveness = 0.95
	cloud.lifetime = 3.2
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cloud.emission_sphere_radius = 0.12
	cloud.spread = 65.0
	cloud.initial_velocity_min = 0.8
	cloud.initial_velocity_max = 2.8
	cloud.damping_min = 1.0
	cloud.damping_max = 2.0
	cloud.gravity = Vector3(0, -1.5, 0)
	cloud.angle_max = 360.0
	cloud.angular_velocity_min = -220.0
	cloud.angular_velocity_max = 220.0
	cloud.scale_amount_min = 0.6
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.emitting = false
	cloud.top_level = true                               # it does not go with the bird
	add_child(cloud)


## Everything follows from `reach` (0 tucked in, 0.45 up over the eaves, 1 in the player's face), `target` and the clock.
func pose(eye: Vector3, dt: float) -> void:
	var k := smoothstep(0.56, 1.0, reach)
	var rise := smoothstep(0.0, 0.44, reach)
	var breath := sin(elapsed * 1.5)
	var gulp := maxf(0.0, sin(elapsed * 0.47)) ** 24                     # a shudder now and then
	trunk.position = HIP
	trunk.rotation = Vector3(0.16 - 0.30 * rise + 0.22 * k + 0.014 * breath, 0.05 * sin(elapsed * 0.31), 0.035 * sin(elapsed * 0.43) + 0.02 * gulp * sin(elapsed * 41))

	# ---- head: turned away at first; it comes round like an owl's
	head.position = REST.lerp(Vector3(0.20, 1.92, -0.98), rise).lerp(target, k) + Vector3(0.012 * sin(elapsed * 1.6), 0.016 * breath, 0.0)
	var gaze := to_local(eye) - head.position
	if gaze.length() > 0.01:
		var up := Vector3.UP if absf(gaze.normalized().y) < 0.99 else Vector3.FORWARD
		head.basis = Basis.looking_at(gaze, up)
		head.rotate_object_local(Vector3.UP, 2.45 * (1 - smoothstep(0.23, 0.41, reach)) + (0.20 * k if state == "sit" else 0.0))       # a little from the side: the bill does not hide the face
		tilt = lerpf(tilt, 0.14 if reach > 0.61 else -0.51, 1 - exp(-dt * 9))             # the right way up when it comes for the player
		var jerk := floorf(elapsed * 1.7)
		head.rotate_object_local(Vector3.BACK, tilt + 0.09 * sin(jerk * 12.9) * rise + 0.02 * sin(elapsed * 3) + sore * 0.8 * sin(elapsed * 43))
	head.basis = head.basis.orthonormalized().scaled_local(Vector3.ONE * HEAD)

	glow.visible = k > 0.02
	glow.light_energy = 0.55 * k
	glow.position = head.position + (to_local(eye) - head.position).limit_length(0.42) + Vector3(0.22, -0.14, 0)

	# ---- neck
	var root := trunk.transform * NECK_ROOT
	var last := head.transform * Vector3(0, -0.012, 0.030) - root
	var way := Vector3(last.x, 0, last.z)
	way = way.normalized() if way.length() > 0.05 else Vector3.FORWARD
	var high := lerpf(0.86, 1.05, rise)
	var c1 := Vector3(0.30 - 0.18 * rise, high, 0.10).lerp(Vector3(0.05, 0.95, 0) - way * 0.15, k)
	var c2 := last + Vector3(-0.16, high - 0.10, 0.10).lerp(Vector3(0, 0.75, 0) - way * minf(1.0, last.length() * 0.35), k)
	_neck(root, c1, c2, last, way.cross(Vector3.UP))

	# ---- wings: folded like a vulture's, spread as it rises
	for s: int in arms:
		var beat := 0.05 * sin(elapsed * 1.1 + s) + 0.10 * gulp * sin(elapsed * 37 + s) + (0.55 * sin(elapsed * 15.0) if state == "lift" or sore > 0.0 else 0.0)
		var up := Vector3(s * 0.45, 0.12, 0.80).lerp(Vector3(s * 0.80, 0.62, 0.05), rise).lerp(Vector3(s * 0.70, 0.25, 0.60), 0.6 * k)
		var down := Vector3(s * 0.10, -0.62, -0.62).lerp(Vector3(s * 0.62, -0.42, -0.40), rise).lerp(Vector3(s * 0.42, -0.70, -0.35), 0.6 * k)
		up.y += beat
		down.x += s * beat
		var trail := Vector3(s * 0.25, -0.45, 1.0).lerp(Vector3(s * 0.05, -1.0, 0.45), rise)
		var shoulder := trunk.transform * (SHOULDER * Vector3(s, 1, 1))
		_bone(arms[s][0], s, shoulder, up.normalized(), trail)
		_bone(arms[s][1], s, shoulder + up.normalized() * UPPER, down.normalized(), trail)

	var gape := 0.10 + 0.04 * breath + smoothstep(0.43, 0.97, reach) * 0.85
	gape = maxf(gape, smoothstep(WARN - 0.5, WARN, hang))
	if state == "snap":
		gape = 1.0 - 0.45 * smoothstep(0.75, 1.0, held / SNAP)
	elif state == "lift":
		gape = 0.55 + 0.08 * sin(elapsed * 13.0)
	elif clicks.playing:
		var t := clicks.get_playback_position()
		var off := 9.0
		for strike: float in STRIKES:
			off = minf(off, absf(t - strike))
		if t > STRIKES[0] - 0.2 and t < STRIKES[-1] + 0.1:
			gape = minf(gape + 0.25, 0.02 + off * 9.0)
	face.set_instance_shader_parameter("gape", clampf(gape, 0.0, 1.0))


## Bends the neck (neck.gdshaderinc) from `root` along the curve through the pull of c1 and c2 to `last`, all measured from root.
func _neck(root: Vector3, c1: Vector3, c2: Vector3, last: Vector3, across: Vector3) -> void:
	curve = [c1, c2, last]
	neck.position = root
	var length := 0.0
	var before := Vector3.ZERO
	for i in range(1, 13):
		var p := Vector3.ZERO.bezier_interpolate(c1, c2, last, i / 12.0)
		length += p.distance_to(before)
		before = p
	for item: MeshInstance3D in [neck] + neck.get_children():
		item.set_instance_shader_parameter("c1", c1)
		item.set_instance_shader_parameter("c2", c2)
		item.set_instance_shader_parameter("c3", last)
		item.set_instance_shader_parameter("across", across)
		item.set_instance_shader_parameter("slim", clampf(pow(NECK / length, 0.42), 0.58, 1.05))


## A limb modelled along +X (the left one along -X) with its feathers towards -Y.
func _bone(item: Node3D, s: int, from: Vector3, dir: Vector3, trail: Vector3) -> void:
	var x := dir * s
	var y := -(trail - dir * trail.dot(dir)).normalized()
	item.transform = Transform3D(Basis(x, y, x.cross(y)), from)


func build() -> void:
	scale = Vector3.ONE * SIZE
	Model.part(self, "LegR")
	Model.part(self, "LegL")
	add_child(trunk)
	trunk.name = "Trunk"
	var body := Model.part(trunk, "Trunk")
	body.set_instance_shader_parameter("beat", 2.0)
	for s: int in [1, -1]:
		var side := "R" if s > 0 else "L"
		arms[s] = [Model.part(self, "Arm" + side), Model.part(self, "Fore" + side)]
	neck = Model.part(self, "Neck")
	add_child(head)
	face = Model.part(head, "Head")
	add_child(glow)
	_make_cloud()
	glow.light_color = Color(0.86, 0.90, 1.0)
	glow.omni_range = 1.5
	glow.light_specular = 0.4
	glow.shadow_enabled = false
	for sound: Array in [[clicks, preload("res://audio/stork_clatter.mp3"), 26.0, 3.0], [shriek, preload("res://audio/stork_shriek.mp3"), 45.0, 6.0],
			[thud, preload("res://audio/slime_3.wav"), 30.0, 4.0]]:
		var voice: AudioStreamPlayer3D = sound[0]
		head.add_child(voice)
		voice.stream = sound[1]
		voice.bus = &"SFX"
		voice.unit_size = 5
		voice.max_distance = sound[2]
		voice.volume_db = sound[3]
