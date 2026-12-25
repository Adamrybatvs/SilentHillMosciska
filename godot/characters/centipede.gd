## The night centipede: about 3.2 m of plated flesh on 34 fingers, a blind face in front, two arms dragging behind.
## The model comes from build_centipede.py through centipede/centipede_model.gd.
##
## There are three (main.gd), each with a round of its own (ROUNDS), out from the night that spiders.gd says. It walks the round all
## night long, at a crawl, and is always really somewhere on it: it never turns up next to the player. At nightfall and after GAME OVER
## it starts at the point of the round furthest from them.
##   walk    - along the round, WALK m/s; off the round (after an attack) it crawls back to it first
##   feel    - now and then it stops, lifts its front a little and feels about
##   rear    - someone came within NOTICE of the head, or TOUCH of the body: it stands up, turns its face to them and rattles.
##             Whoever is still there after WARN seconds is attacked; who steps back beyond LET_GO is left alone
##   charge  - at them, CHARGE m/s, for CHASE seconds at most and no further than LEASH from its round
##   wrap    - it runs up them in a spiral, round the legs and the chest
##   hold    - the face stops in front of theirs, draws back, and bites: madness, on the ground, no torch
##   drop    - it falls off them into a ring on the ground, and crawls home
##   stagger - a blow of the plank stops it for a moment (not every one: see STEADY)
##   dead    - HITS blows kill it: it thrashes, rolls up on its side and stays there until the next night
## The attack goes through spiders.gd like a spider's: one attacker at a time, none in the light of a grave candle, none in the
## seconds after another attack. When it may not attack it only stands and rattles, for PATIENCE seconds.
##
## The round is a closed line of ground points every GRID metres (loop). Off it the body follows a line it lays itself (route), whose
## points also know which way is up, so that it can climb. Every segment sits on the line at its own distance behind the head, and
## every foot stands on one point of it until it is lifted, so nothing slides.
extends Node3D

const Model := preload("res://characters/centipede/centipede_model.gd")
const Spider := preload("res://characters/spider/spider_model.gd")
const ROUNDS := [                                # x, z
	# up the lane by Jacek's fence and back, across the road, into the drive opposite and back
	[Vector2(-9.3, 5.0), Vector2(-9.3, -12.0), Vector2(-10.5, -14.0), Vector2(-11.7, -12.0), Vector2(-11.7, 6.0),
		Vector2(-6.0, 12.6), Vector2(2.5, 14.5), Vector2(3.8, 22.0), Vector2(5.5, 25.0), Vector2(7.0, 22.0), Vector2(6.6, 14.0), Vector2(2.0, 9.2), Vector2(-5.0, 8.6)],
	# into Krzychu's yard and back, along the road, past the bus stop
	[Vector2(-102.6, 3.0), Vector2(-102.8, -14.0), Vector2(-103.8, -16.0), Vector2(-104.8, -14.0), Vector2(-104.8, 3.0),
		Vector2(-103.0, 8.5), Vector2(-98.0, 13.0), Vector2(-90.0, 15.5), Vector2(-82.0, 14.5), Vector2(-78.0, 11.5), Vector2(-82.0, 9.0), Vector2(-92.0, 7.0), Vector2(-99.0, 5.5)],
	# before the shop and round the bend with the pump
	[Vector2(-158.5, 20.0), Vector2(-164.0, 24.7), Vector2(-175.0, 25.2), Vector2(-177.0, 28.5), Vector2(-165.0, 30.0), Vector2(-152.0, 29.5),
		Vector2(-142.0, 26.0), Vector2(-139.0, 14.0), Vector2(-145.0, 6.5), Vector2(-155.0, 5.5), Vector2(-158.0, 12.0)],
]
const GRID := 0.05
const WALK := 0.55
const NOTICE := 4.2
const TOUCH := 1.2
const LET_GO := 6.5
const PATIENCE := 6.0
const CALM := 9.0
const WARN := 1.3
const CHARGE := 4.9                              # the player runs 4.5
const HOME := 1.0                                # crawling back to the round
const CHASE := 6.0
const LEASH := 12.0
const SEIZE := 1.25
const HOLD := 1.25
const DROP := 0.45
const SATED := 14.0                              # after a bite it takes no notice of anyone
const HITS := 5
const STAGGER := 0.85
const STEADY := 2.0                              # after one stagger, blows hurt but do not stop it for so long
const SIZE := 1.4                                # against the model
const COUNT := 17
const PITCH := 0.125                             # as in build_centipede.py
const HEIGHT := 0.100                            # middle of a segment above the ground
const LIFTED := 7                                # segments that leave the ground when it rears
const STRIDE := 0.19
const STANCE := 0.68                             # share of a step the foot is down
const FEMUR := 0.150
const TIBIA := 0.206                             # to the tip of the nail
const HEAD := 0.92 * SIZE
const LINKS := 6                                 # of a feeler
const SPOTS := 72                                # of the wet track
const KINDS := "PPNPMPPNPMPNPPMPT"               # Plate, Nest, Maw, Tail

var which := 0                                   # of ROUNDS
var loop := PackedVector3Array()
var length := 0.0
var s := 0.0                                     # where the head end is along the round
var state := "walk"
var timer := 0.0
var held := 0.0
var calm := 0.0
var speed := 0.0
var rear := 0.0                                  # 0 on the ground .. 1 up
var gape := 0.3
var yaw := 0.0                                   # where the lifted front turns, against the way it walks
var look := Vector3.FORWARD
var clock := 0.0
var travelled := 0.0
var active := false
var target := Vector3.ZERO                       # the player's face
var on_route := false                            # the body is on route, not on loop; s is then measured along route
var route := PackedVector3Array()
var ups := PackedVector3Array()
var heading := Vector3.FORWARD                   # the way it goes at the end of route
var joining := -1                                # the point of loop where route ends, while it gets back on it
var joined := 0
var path := PackedVector3Array()
var path_left := 0.0
var hug := 0.0                                   # 1 = the front clings to the line instead of being held above it
var fierce := 0.0                                # jaws and claws open
var phase := 0.0                                 # of the steps
var stretch := 1.0                               # longer steps when it runs
var hits := 0
var steady := 0.0
var sated := 0.0
var facing := Vector3.FORWARD                    # where the seized player looks
var stop_s := 0.0                                # of route: the face is in front of theirs
var fall_from := PackedVector3Array()
var fall_ups := PackedVector3Array()
var fall_to := PackedVector3Array()
var spine := PackedVector3Array()                # the pose at the moment of death
var frames: Array[Basis] = []
var torn := {}                                   # leg -> true
var debris: Array = []                           # {node, v, spin, floor}
var scream: AudioStreamPlayer3D
var atmo: Node
var glow: OmniLight3D                             # so that the face is seen when it is held up to theirs
var nav: Node
var player: Node3D

var sizes := PackedFloat32Array()
var behind := PackedFloat32Array()               # metres behind the front segment
var segments: Array[MeshInstance3D] = []
var femurs: Array[MeshInstance3D] = []
var tibias: Array[MeshInstance3D] = []
var head: Node3D
var face: MeshInstance3D
var fingers: MeshInstance3D
var claws: Array[Node3D] = []
var feelers: Array = []
var arms: Array[MeshInstance3D] = []
var hands: Array[MeshInstance3D] = []
var walk_sound: AudioStreamPlayer3D
var rattle: AudioStreamPlayer3D
var whisper: AudioStreamPlayer3D
var track: MultiMeshInstance3D
var track_at := PackedFloat32Array()             # clock when each spot was left
var track_next := 0
var track_s := 0.0


func _ready() -> void:
	add_to_group("centipedes")
	hide()
	set_physics_process(false)
	var atmosphere := get_node_or_null("../Atmosphere")
	if atmosphere == null:
		return                                       # alone in the studio of check_centipede.gd
	nav = get_node("../Spiders")
	player = get_parent().player
	atmo = atmosphere
	atmosphere.mode_changed.connect(_mode)
	_mode(atmosphere.mode)


func _mode(mode: String) -> void:
	active = mode == "night" and which < nav.level()["centipedes"]
	reset()


## Back to the start of a night: to the far side of its round.
func reset() -> void:
	hide()
	if state in ["wrap", "hold"]:
		_free_view()
	if nav and nav.attacker == self:
		nav.release_attack(self, false)
	for sound: AudioStreamPlayer3D in [walk_sound, rattle, whisper, scream]:
		if sound:
			sound.stop()
	state = "walk"
	timer = randf_range(8.0, 16.0)
	held = 0.0
	calm = 0.0
	speed = 0.0
	rear = 0.0
	yaw = 0.0
	on_route = false
	joining = -1
	hug = 0.0
	fierce = 0.0
	stretch = 1.0
	hits = 0
	steady = 0.0
	sated = 0.0
	for leg: int in torn:
		tibias[leg].show()
	torn.clear()
	for bit: Dictionary in debris:
		bit.node.queue_free()
	debris.clear()
	set_physics_process(active)
	if active and not loop.is_empty():
		_start()


func _start() -> void:
	if segments.is_empty():
		build()
	var best := -1.0
	for i in range(0, loop.size(), 20):
		var d := loop[i].distance_squared_to(player.global_position)
		if d > best:
			best = d
			s = i * GRID
	target = player.global_position + Vector3.UP * 1.6
	for i in SPOTS:
		track_at[i] = -INF
		track.multimesh.set_instance_custom_data(i, Color(0, 0, 0))
	track_s = s
	show()
	pose(0.0)


# ---------------------------------------------------------------- the round
## Walks the navigation mesh from point to point of its round and lays the line on the ground.
func _survey() -> void:
	var line := PackedVector3Array()
	var corners: Array = ROUNDS[which]
	for i in corners.size():
		var from: Vector2 = corners[i]
		var to: Vector2 = corners[(i + 1) % corners.size()]
		var a := Vector3(from.x, 0.2, from.y)
		var b := Vector3(to.x, 0.2, to.y)
		var leg: PackedVector3Array = nav.nav_path(a, b)
		if leg.is_empty() or leg[-1].distance_to(b) > 2.0:
			push_warning("Centipede: no way from %s to %s" % [a, b])
			continue
		line.append_array(leg.slice(0, -1))
	set_round(line)
	var space := get_world_3d().direct_space_state
	for i in loop.size():
		var p := loop[i]
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 0.7, 1))
		if not hit.is_empty():
			loop[i].y = hit.position.y
	print("%s: a round of %.0f m" % [name, length])


## A closed line from corner points: corners rounded, then a point every GRID metres.
func set_round(line: PackedVector3Array) -> void:
	var fine := PackedVector3Array()                 # so that cutting corners stays close to them
	for i in line.size():
		var a := line[i]
		var b := line[(i + 1) % line.size()]
		var n := maxi(1, roundi(a.distance_to(b) / 0.7))
		for k in n:
			fine.append(a.lerp(b, float(k) / n))
	for pass_ in 4:
		var cut := PackedVector3Array()
		for i in fine.size():
			cut.append(fine[i - 1] * 0.25 + fine[i] * 0.5 + fine[(i + 1) % fine.size()] * 0.25)
		fine = cut
	var total := 0.0
	for i in fine.size():
		total += fine[i].distance_to(fine[(i + 1) % fine.size()])
	var count := roundi(total / GRID)
	loop.clear()
	var j := 0
	var gone := 0.0
	for i in count:
		var want := total * i / count
		while gone + fine[j].distance_to(fine[(j + 1) % fine.size()]) < want and j < fine.size() - 1:
			gone += fine[j].distance_to(fine[j + 1])
			j += 1
		var span := fine[j].distance_to(fine[(j + 1) % fine.size()])
		loop.append(fine[j].lerp(fine[(j + 1) % fine.size()], clampf((want - gone) / maxf(span, 0.0001), 0.0, 1.0)))
	length = count * GRID


func at(d: float) -> Vector3:
	if on_route:
		var y := maxf(d, 0.0) / GRID
		var k := int(y)
		if k >= route.size() - 1:
			return route[-1] + heading * (d - (route.size() - 1) * GRID)
		return route[k].lerp(route[k + 1], y - k)
	var x := fposmod(d, length) / GRID
	var i := int(x)
	return loop[i % loop.size()].lerp(loop[(i + 1) % loop.size()], x - i)


func up_at(d: float) -> Vector3:
	return ups[clampi(roundi(d / GRID), 0, ups.size() - 1)] if on_route else Vector3.UP


func ahead(d: float) -> Vector3:
	var v := at(d + 0.12) - at(d - 0.12)
	var up := up_at(d)
	v -= up * v.dot(up)
	return v.normalized() if v.length() > 0.001 else heading


func side_at(d: float) -> Vector3:
	return ahead(d).cross(up_at(d)).normalized()


# ---------------------------------------------------------------- off the round
## From here on the body lies on route: at first the piece of the round under it.
func _leave_round() -> void:
	joining = -1
	if on_route:
		return
	var n := ceili((behind[-1] + 1.2) / GRID)
	var line := PackedVector3Array()
	for i in n + 1:
		line.append(at(s - (n - i) * GRID))
	heading = ahead(s)
	route = line
	ups = PackedVector3Array()
	ups.resize(n + 1)
	ups.fill(Vector3.UP)
	on_route = true
	s = n * GRID
	track_s = s


func _ground(p: Vector3) -> Vector3:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.6, p + Vector3.DOWN * 0.9, 1))
	return hit.position if not hit.is_empty() else p


## The nearest place with room for the body.
func _open(p: Vector3) -> Vector3:
	var q: Vector3 = NavigationServer3D.map_get_closest_point(nav.nav_map, p)
	return p if Vector2(p.x - q.x, p.z - q.z).length() < 0.02 else Vector3(q.x, p.y, q.z)


## Turns towards `goal` (round corners, by the navigation mesh) and lays the line for `step` metres.
func _steer(goal: Vector3, step: float, turn: float, dt: float) -> void:
	path_left -= dt
	var front := at(s)
	if path_left <= 0.0:
		path_left = 0.2
		path = nav.nav_path(front, goal)
	var aim := goal
	for p in path:
		if Vector2(p.x - front.x, p.z - front.z).length() > 0.45:
			aim = p
			break
	var to := Vector3(aim.x - front.x, 0, aim.z - front.z)
	if to.length() > 0.05:
		heading = heading.rotated(Vector3.UP, clampf(heading.signed_angle_to(to.normalized(), Vector3.UP), -turn * dt, turn * dt)).normalized()
	s += step
	while s >= route.size() * GRID:
		_lay(route[-1] + heading * GRID)


func _lay(p: Vector3) -> void:
	route.append(_ground(_open(p)))
	ups.append(Vector3.UP)


func _nearest(p: Vector3) -> int:
	var best := INF
	var found := 0
	for i in range(0, loop.size(), 4):
		var d := loop[i].distance_squared_to(p)
		if d < best:
			best = d
			found = i
	return found


## Back to the round; once the whole body lies on it, the round takes over.
func _go_home(step: float, dt: float) -> void:
	var front := at(s)
	if joining < 0:
		var i := _nearest(front)
		if front.distance_to(loop[i]) > 0.6:
			_steer(loop[(i + 12) % loop.size()], step, 2.2, dt)
			return
		joining = i + 1
		joined = 0
	s += step
	while s >= route.size() * GRID:
		var goal := loop[(joining + 8) % loop.size()] - route[-1]
		goal.y = 0.0
		heading = heading.rotated(Vector3.UP, clampf(heading.signed_angle_to(goal.normalized(), Vector3.UP), -0.12, 0.12)).normalized()
		route.append((route[-1] + heading * GRID).lerp(loop[joining % loop.size()], smoothstep(0.0, 26.0, joined)))
		ups.append(Vector3.UP)
		joining += 1
		joined += 1
	if joined > 28 + ceili((behind[-1] + 0.8) / GRID):
		var over := s - (route.size() - 1) * GRID
		s = fposmod((joining - 1) * GRID + over, length)
		on_route = false
		joining = -1
		track_s = s


# ---------------------------------------------------------------- what it does
func _physics_process(dt: float) -> void:
	if loop.is_empty():
		if not nav.nav_ok:
			return
		_survey()
		if loop.is_empty():
			set_physics_process(false)
			return
		_start()
	clock += dt * (1.0 if state != "dead" else lerpf(0.05, 1.6, exp(-held * 0.45)))     # everything about it slows down when it dies
	timer -= dt
	calm -= dt
	steady -= dt
	sated -= dt
	held += dt
	target = player.cam.global_position + Vector3.DOWN * 0.08
	var here := player.global_position
	var front := at(s)
	var to_head := Vector2(front.x - here.x, front.z - here.z).length()
	var to_body := INF
	for j in range(0, COUNT, 3):
		var p := at(s - behind[j])
		to_body = minf(to_body, Vector2(p.x - here.x, p.z - here.z).length())
	var level := absf(here.y - front.y) < 2.0
	var close := to_head < 2.0 or to_body < TOUCH
	var want := 0.0
	match state:
		"walk", "feel":
			want = 0.0 if state == "feel" else HOME if on_route and joining < 0 else WALK
			if level and sated <= 0.0 and not player.flying and (close or (calm <= 0.0 and to_head < NOTICE)):
				_stand_up()
			elif timer <= 0.0:
				state = "feel" if state == "walk" else "walk"
				timer = randf_range(2.0, 4.0) if state == "feel" else randf_range(7.0, 16.0)
		"rear":
			if not rattle.playing and held < PATIENCE:
				rattle.play()
			var near := minf(to_head, to_body)
			if held > WARN and level and near < LET_GO and _may_attack():
				_charge()
			elif held > 2.0 and not close and (near > LET_GO or held > PATIENCE):
				_calm_down()
		"stagger":
			if held > STAGGER:
				if _may_attack():
					_charge()
				else:
					_stand_up()
		"charge":
			want = CHARGE
			if held > CHASE or not level or player.flying or player.stunned > 0.0 or nav.lit(here) or loop[_nearest(front)].distance_to(front) > LEASH:
				nav.release_attack(self, false)
				_calm_down()
			elif to_head < SEIZE and rear < 0.45:
				_seize()
	if state == "walk" or state == "feel" or state == "rear" or state == "stagger" or state == "charge":
		if state == "walk" and rear > 0.35:
			want = 0.0
		speed = move_toward(speed, want, dt * (13.0 if state == "charge" or speed > 1.5 else 0.9))
	var step := speed * dt
	match state:
		"wrap":
			step = minf(speed * dt, stop_s - s)
			s += step
			if s >= stop_s - 0.001:
				state = "hold"
				held = 0.0
				speed = 0.0
				rattle.pitch_scale = 0.8
				rattle.play()
			_hold_player(dt)
		"hold":
			# it stares, draws back, strikes
			var back := 0.13 * smoothstep(0.72, 0.98, held / HOLD)
			var strike := smoothstep(0.90, 1.0, held / HOLD)
			s = stop_s + lerpf(-back, 0.20, strike)
			step = 0.0
			_hold_player(dt)
			if held >= HOLD:
				_bite()
		"drop":
			step = 0.0
			var w := smoothstep(0.0, 1.0, held / DROP)
			for i in route.size():
				route[i] = fall_from[i].lerp(fall_to[i], w) + Vector3.UP * 0.25 * sin(w * PI)
				ups[i] = fall_ups[i].lerp(Vector3.UP, w).normalized()
			if w >= 1.0:
				state = "walk"
				timer = randf_range(12.0, 18.0)
		"charge":
			_steer(_beside(front, here) if to_head < 2.4 else here, step, 4.4, dt)
		"dead":
			step = 0.0
			speed = 0.0
			if held > 60.0:
				set_physics_process(false)
		_:
			if on_route:
				_go_home(step, dt)
			else:
				s = fposmod(s + step, length)
	travelled += step
	stretch = lerpf(1.0, 2.1, smoothstep(WALK, 3.0, speed))
	phase += step / (STRIDE * stretch)
	hug = move_toward(hug, 1.0 if state in ["wrap", "hold"] else 0.0, dt * 5.0)
	fierce = move_toward(fierce, 1.0 if state in ["charge", "wrap", "hold", "stagger"] else 0.0, dt * 4.0)
	if state == "dead":
		_pose_dead()
	else:
		pose(dt)
	_fly(dt)
	_sounds()
	_leave_track()


func _may_attack() -> bool:
	return player.stunned <= 0.0 and not player.flying and nav.claim_attack(self)


func _stand_up() -> void:
	state = "rear"
	held = 0.0
	rattle.pitch_scale = randf_range(0.80, 0.96)
	rattle.play()


func _calm_down() -> void:
	state = "walk"
	timer = randf_range(7.0, 16.0)
	calm = CALM


func _shout(pitch: float) -> void:
	scream.stream = load("res://characters/spider/scream_%d.mp3" % randi_range(1, 3))
	scream.pitch_scale = pitch
	scream.play()


func _charge() -> void:
	_leave_round()
	state = "charge"
	held = 0.0
	path_left = 0.0
	atmo.flicker(0.8)
	_shout(randf_range(0.62, 0.70))


## In the last metres it does not run at them but past them, close by.
func _beside(front: Vector3, here: Vector3) -> Vector3:
	var to := Vector3(here.x - front.x, 0, here.z - front.z).normalized()
	var hand := 1.0 if heading.cross(to).y <= 0.0 else -1.0             # past the side it already leans to
	return here + to.cross(Vector3.UP) * -hand * 0.42


## Lays the line up the player: from the ground round the legs, up round the chest, out in front and at the face.
func _seize() -> void:
	state = "wrap"
	held = 0.0
	speed = CHARGE
	facing = -player.global_basis.z
	facing = Vector3(facing.x, 0, facing.z).normalized()
	var foot := _ground(player.global_position)
	var front := at(s)
	var out := Vector3(front.x - foot.x, 0, front.z - foot.z).normalized()
	var way := 1.0 if Vector3.UP.cross(out).dot(heading) > 0.0 else -1.0       # which way round
	var high := HEIGHT * SIZE
	var radius := 0.36
	var line := PackedVector3Array()                 # the middle of the body
	var over := PackedVector3Array()                 # and which way its back is
	# to the legs
	var q_out := out.rotated(Vector3.UP, way * 1.5)
	var a := front + Vector3.UP * high
	var q := foot + q_out * radius + Vector3.UP * 0.24
	var q_way := Vector3.UP.cross(q_out) * way
	for i in 16:
		var t := i / 16.0
		line.append(a.bezier_interpolate(a + heading * 0.40, q - q_way * 0.40, q, t))
		over.append(Vector3.UP.slerp(q_out, t * t))
	# round and up, until it is at their side
	var turn := fposmod(way * q_out.signed_angle_to(facing, Vector3.UP) - 1.25, TAU)
	if turn < 3.6:
		turn += TAU
	var top := 0.98
	var steps := ceili(turn / 0.08)
	for i in steps + 1:
		var t := float(i) / steps
		var o := q_out.rotated(Vector3.UP, way * turn * t)
		line.append(foot + o * radius + Vector3.UP * lerpf(0.24, top, t))
		over.append(o)
	# out in front of them, up along the belly side, and at the face
	var o1 := over[-1]
	var b := line[-1]
	var b_way := (Vector3.UP.cross(o1) * way + Vector3.UP * 0.05).normalized()
	var rise := (Vector3.UP * 0.80 - facing * 0.60).normalized()        # how the neck comes up
	var back := (facing * 0.80 + Vector3.UP * 0.60).normalized()
	var stop: Vector3 = foot + Vector3.UP * (player.EYE - 0.17) + facing * 0.66
	for i in range(1, 25):
		var t := i / 24.0
		line.append(b.bezier_interpolate(b + b_way * 0.55, stop - rise * 0.50, stop, t))
		over.append(o1.slerp(back, smoothstep(0.0, 0.8, t)))
	var straight := 10
	for i in straight:                                                  # the lunge
		line.append(stop + (Vector3.UP * 0.10 - facing).normalized() * 0.05 * (i + 1))
		over.append(back)
	# a point of route every GRID metres of that
	while s < (route.size() - 1) * GRID:
		route.resize(route.size() - 1)
	ups.resize(route.size())
	var last := a
	var end := 0
	for i in line.size():
		while last.distance_to(line[i]) >= GRID:
			last = last.move_toward(line[i], GRID)
			var up := (over[i] - Vector3.ZERO).normalized()
			route.append(last - up * high)
			ups.append(up)
		if i == line.size() - 1 - straight:
			end = route.size() - 1
	stop_s = end * GRID
	heading = -facing
	atmo.flicker(0.5)


## The seized player: cannot move, the view is dragged round to what is coming.
func _hold_player(dt: float) -> void:
	player.stunned = maxf(player.stunned, 0.15)
	var k := 1.0 - exp(-dt * 7.0)
	player.rotation.y = lerp_angle(player.rotation.y, atan2(-facing.x, -facing.z), k)
	var climb := clampf((s - stop_s) / 2.4 + 1.0, 0.0, 1.0)
	player.cam.rotation.x = lerpf(player.cam.rotation.x, lerpf(-0.75, -0.05, smoothstep(0.35, 0.95, climb)), k)
	var shake := 1.0 if state == "wrap" else 0.35 + 1.2 * smoothstep(0.88, 1.0, held / HOLD)
	player.cam.h_offset = 0.012 * shake * sin(clock * 53.0)
	player.cam.v_offset = 0.010 * shake * sin(clock * 41.0)
	nav.hit(0.25 if state == "wrap" else 0.35 + 0.55 * smoothstep(0.85, 1.0, held / HOLD))
	if state == "wrap" and randf() < dt * 5.0:
		atmo.flicker(0.1)
	glow.global_position = player.cam.global_position + facing * 0.04 + Vector3.DOWN * 0.05 - facing.cross(Vector3.UP) * 0.10
	glow.light_energy = 0.6 * smoothstep(0.55, 1.0, climb) * (1.0 - 0.75 * smoothstep(0.88, 1.0, held / HOLD) if state == "hold" else 1.0)


func _free_view() -> void:
	player.cam.h_offset = 0.0
	player.cam.v_offset = 0.0
	glow.light_energy = 0.0


func _bite() -> void:
	_free_view()
	nav.bite()
	atmo.blackout(0.8)
	player.knock_down(1.8)
	sated = SATED
	calm = SATED
	state = "drop"
	held = 0.0
	# where it falls: a ring round them, its head towards home
	var foot := player.global_position
	var n := ceili((behind[-1] + 1.2) / GRID)
	var last := mini(roundi(s / GRID), route.size() - 1)
	fall_from = route.slice(last - n, last + 1)
	fall_ups = ups.slice(last - n, last + 1)
	var home := loop[_nearest(at(s - behind[-1]))] - foot
	home = Vector3(home.x, 0, home.z).normalized() if Vector2(home.x, home.z).length() > 0.3 else -facing
	fall_to = PackedVector3Array()
	var shift := Vector3.ZERO
	var moved := Vector3.ZERO
	for i in n + 1:
		var o := home.rotated(Vector3.UP, -PI / 2.0 - (n - i) * GRID / 0.95)
		var p := foot + o * 0.95
		if i % 10 == 0:                                  # looking for room is slow: here and there is enough
			shift = _open(p) - p
		moved = moved.lerp(shift, 0.2) if i > 0 else shift
		fall_to.append(_ground(p + moved))
	heading = home
	route = fall_from.duplicate()
	ups = fall_ups.duplicate()
	s = n * GRID
	track_s = s
	joining = -1
	nav.release_attack(self, true)                       # the madness; perhaps GAME OVER


# ---------------------------------------------------------------- the plank
## It is coming at them: the plank meets it before anything else.
func upon_player() -> bool:
	return state == "charge"


## A blow of the plank (night_plank.gd). True when it hit something of the beast.
func strike(cam: Camera3D) -> bool:
	if not active or not visible or state in ["dead", "wrap", "hold", "drop"] or player.stunned > 0.0:
		return false
	var best := INF
	var hit := -1
	for j in COUNT:
		var delta := segments[j].global_position - cam.global_position
		if j == 0:
			delta = head.global_position - cam.global_position
		var along := -cam.global_basis.z.dot(delta.normalized())
		if delta.length() > 2.95 or along < 0.56 or delta.length() - along >= best:
			continue
		if not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + delta, 1)).is_empty():
			continue
		best = delta.length() - along
		hit = j
	if hit < 0:
		return false
	_wound(hit, cam.global_position)
	return true


func _wound(j: int, from: Vector3) -> void:
	hits += 1
	sated = 0.0
	var away := segments[j].global_position - from
	away = Vector3(away.x, 0, away.z).normalized()
	_splash(j, 0.5)
	var side := 0 if randf() < 0.5 else 1
	var off := 0
	for k in [j, j + 1, j - 1, j + 2, j - 2, j + 3, j - 3]:       # two or three legs come off
		if k < 0 or k >= COUNT or off >= (3 if hits % 2 == 1 else 2):
			continue
		var leg: int = k * 2 + side
		if torn.has(leg):
			leg = leg ^ 1
		if torn.has(leg):
			continue
		torn[leg] = true
		off += 1
		tibias[leg].hide()
		var bit := Model.part(self, "Tibia")
		bit.global_transform = tibias[leg].global_transform
		debris.append({"node": bit, "v": away * randf_range(0.8, 2.2) + Vector3(randf_range(-1, 1), randf_range(2.0, 3.6), randf_range(-1, 1)),
			"spin": Vector3(randf_range(-14, 14), randf_range(-14, 14), randf_range(-14, 14)), "floor": at(s - behind[k]).y})
	if hits >= HITS:
		_die()
	elif steady <= 0.0:
		steady = STEADY
		if state != "charge":
			_leave_round()
		state = "stagger"
		held = 0.0
		speed = 0.0
		_shout(randf_range(0.80, 0.90))


func _splash(j: int, size: float) -> void:
	var slime: Node3D = preload("res://characters/spider/slime.gd").new()
	add_child(slime)
	slime.position = at(s - behind[j]) + Vector3.UP * 0.02
	slime.rotation.y = randf() * TAU
	slime.scale = Vector3.ONE * size


func _die() -> void:
	if nav.attacker == self:
		nav.release_attack(self, false)
	_leave_round()
	state = "dead"
	held = 0.0
	for j in [3, 11]:
		_splash(j, 0.7)
	_shout(0.52)
	atmo.flicker(0.7)


## The torn legs: fly, land, lie there.
func _fly(dt: float) -> void:
	for bit: Dictionary in debris:
		if bit.v == Vector3.ZERO:
			continue
		var node: Node3D = bit.node
		bit.v += Vector3.DOWN * 9.8 * dt
		node.position += bit.v * dt
		node.basis = Basis.from_euler(bit.spin * dt) * node.basis
		if node.position.y < bit.floor + 0.03 and bit.v.y < 0.0:
			node.position.y = bit.floor + 0.03
			var x := node.basis.x
			var k := x.length()
			x = Vector3(x.x, 0, x.z).normalized()
			node.basis = Basis(x, Vector3.UP, x.cross(Vector3.UP)).scaled_local(Vector3.ONE * k)
			bit.v = Vector3.ZERO


func _sounds() -> void:
	walk_sound.position = at(s - 0.9)
	rattle.position = head.position
	whisper.position = head.position
	scream.position = head.position
	var moving := speed > 0.05
	if moving and not walk_sound.playing:
		walk_sound.play()
	elif not moving and walk_sound.playing:
		walk_sound.stop()
	walk_sound.pitch_scale = 0.55 + 0.45 * minf(speed / WALK, 1.0) + 0.9 * smoothstep(WALK, CHARGE, speed)
	walk_sound.volume_db = -9.0 + 8.0 * smoothstep(WALK, CHARGE, speed)
	if state == "dead":
		if held > 2.5:
			rattle.stop()
			whisper.stop()
	elif not whisper.playing:
		whisper.stream = load("res://characters/spider/whisper_%d.mp3" % randi_range(1, 3))
		whisper.pitch_scale = randf_range(0.52, 0.66)
		whisper.play()


func _leave_track() -> void:
	if absf(s - track_s) > 0.24:
		track_s = s
		var d := s - behind[-1]
		if up_at(d).y > 0.95 and state != "drop":
			var f := ahead(d)
			var size := Vector3(randf_range(0.26, 0.40), 1.0, randf_range(0.36, 0.50)) * SIZE
			var up := (at(d + 0.2) - at(d - 0.2)).normalized().cross(f.cross(Vector3.UP)) * -1.0
			var frame := Basis(f.cross(up).normalized(), up.normalized(), -f).orthonormalized()
			track.multimesh.set_instance_transform(track_next, Transform3D(frame.scaled_local(size), at(d) + Vector3.UP * 0.010 + f.cross(Vector3.UP) * randf_range(-0.03, 0.03)))
			track_at[track_next] = clock
			track_next = (track_next + 1) % SPOTS
	var i := Engine.get_physics_frames() % SPOTS                   # one of them dries a little every frame
	track.multimesh.set_instance_custom_data(i, Color(clampf(1.0 - (clock - track_at[i]) / 42.0, 0.0, 1.0), i / float(SPOTS), 0))
	var last := (track_next + SPOTS - 1) % SPOTS
	track.multimesh.set_instance_custom_data(last, Color(clampf((clock - track_at[last]) * 1.5, 0.0, 1.0), last / float(SPOTS), 0))


# ---------------------------------------------------------------- building
func build() -> void:
	var d := 0.0
	for j in COUNT:
		var k := 1.0
		if j < 3:
			k = [0.84, 0.92, 0.97][j]
		elif j > 9:
			k = lerpf(1.0, 0.64, (j - 9.0) / (COUNT - 10.0))
		k *= SIZE
		if j > 0:
			d += PITCH * (k + sizes[-1]) * 0.5
		sizes.append(k)
		behind.append(d)
		var part := Model.part(self, {"P": "Plate", "N": "Nest", "M": "Maw", "T": "Tail"}[KINDS[j]])
		part.set_instance_shader_parameter("beat", j * -0.9)
		segments.append(part)
		for side in 2:
			femurs.append(Model.part(self, "Femur"))
			tibias.append(Model.part(self, "Tibia"))
	head = Node3D.new()
	head.name = "Head"
	add_child(head)
	face = Model.part(head, "Head")
	fingers = Model.part(head, "Fingers")
	for side in 2:
		claws.append(Node3D.new())
		add_child(claws[side])
		Model.part(claws[side], "Claw")
		var chain: Array[Node3D] = []
		var parent: Node3D = head
		for i in LINKS:
			var link := Node3D.new()
			parent.add_child(link)
			Model.part(link, "Feeler")
			chain.append(link)
			parent = link
		feelers.append(chain)
		arms.append(Spider.part(self, "Arm"))
		hands.append(Spider.part(self, "HandL" if side == 0 else "HandR"))
	walk_sound = _player(preload("res://audio/centipede_walk.wav"), 2.4, -9.0, 14.0)
	rattle = _player(preload("res://audio/centipede_rattle.wav"), 4.0, 1.0, 26.0)
	whisper = _player(null, 1.6, -13.0, 9.0)
	scream = _player(null, 6.0, 3.0, 40.0)
	glow = OmniLight3D.new()
	glow.light_color = Color(1.0, 0.78, 0.58)
	glow.omni_range = 1.6
	glow.light_energy = 0.0
	glow.light_specular = 0.6
	add_child(glow)
	track = MultiMeshInstance3D.new()
	track.multimesh = MultiMesh.new()
	track.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	track.multimesh.use_custom_data = true
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	var wet := ShaderMaterial.new()
	wet.shader = preload("res://characters/centipede/trail.gdshader")
	wet.set_shader_parameter("detail", preload("res://characters/spider/skin_detail.png"))
	quad.material = wet
	track.multimesh.mesh = quad
	track.multimesh.instance_count = SPOTS
	track.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	track_at.resize(SPOTS)
	track_at.fill(-INF)
	add_child(track)
	for i in SPOTS:
		track.multimesh.set_instance_custom_data(i, Color(0, 0, 0))


func _player(stream: AudioStream, unit: float, db: float, dist: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = &"SFX"
	p.stream = stream
	p.unit_size = unit
	p.volume_db = db
	p.max_distance = dist
	add_child(p)
	return p


# ---------------------------------------------------------------- moving the body
## Slow, uneven wandering of a value, -1..1.
func _drift(k: float, rate := 1.0) -> float:
	var t := clock * rate + k * 13.7
	return 0.5 * sin(t) + 0.3 * sin(t * 2.3 + k) + 0.2 * sin(t * 4.1 + k * 2.0)


func _toward(from: Basis, to: Basis, share: float) -> Basis:
	return Basis(from.get_rotation_quaternion().slerp(to.get_rotation_quaternion(), clampf(share, 0.0, 1.0)))


func pose(dt: float) -> void:
	var want := 1.0 if state == "rear" else 0.60 if state == "stagger" else 0.34 if state == "feel" else 0.0
	rear = want if dt == 0.0 else lerpf(rear, want, 1.0 - exp(-dt * (4.2 if want > rear else 7.0 if state == "charge" else 1.7)))
	var base := at(s - behind[LIFTED])
	var f0 := ahead(s - behind[LIFTED])
	var to := target - base
	var upright := state == "rear" or state == "stagger"
	var turn := clampf(f0.signed_angle_to(Vector3(to.x, 0, to.z).normalized(), Vector3.UP), -2.3, 2.3) if upright else 0.55 * _drift(1.0, 0.8) if state == "feel" else 0.0
	if state == "stagger":
		turn += 1.3 * sin(held * 21.0) * exp(-held * 3.0)
	yaw = turn if dt == 0.0 else lerpf(yaw, turn, 1.0 - exp(-dt * (12.0 if state == "stagger" else 2.6)))
	var up_share := smoothstep(0.0, 1.0, rear)
	var run := smoothstep(WALK, CHARGE, speed) * (1.0 - hug)

	# the line of the body: points on the round, the front ones lifted off it link by link
	var points := PackedVector3Array()
	points.resize(COUNT)
	var fronts := PackedVector3Array()                # which way each link points
	fronts.resize(COUNT)
	var rights := PackedVector3Array()
	rights.resize(COUNT)
	for j in range(COUNT - 1, -1, -1):
		var d := s - behind[j]
		var f := ahead(d)
		var up := up_at(d)
		var right := f.cross(up)
		var sway := (0.022 + 0.045 * run) * SIZE * sin(travelled * 5.0 - j * 0.75) * (1.0 - hug) + 0.004 * sin(clock * 1.3 + j)
		var on_line := at(d) + right * sway + up * (HEIGHT * sizes[j] + 0.006 * sin(travelled * 23.0 + j * 1.6) + 0.003 * sin(clock * 2.1 + j))
		if j >= LIFTED or hug >= 1.0:
			points[j] = on_line
			fronts[j] = f
			rights[j] = right
			if hug > 0.0 and j < COUNT - 1:
				fronts[j] = f.lerp((on_line - points[j + 1]).normalized(), hug).normalized()
		else:
			var i := LIFTED - j                              # 1 for the first link off the ground
			var walking := [0.0, 0.0, 0.0, 0.0, 0.04, 0.16, 0.34, 0.46][i] as float
			var standing := [0.0, 0.42, 0.86, 1.15, 1.30, 1.24, 1.05, 0.72][i] as float
			var elevation := lerpf(walking, standing, up_share) + rear * 0.10 * _drift(i * 0.4, 1.7)
			var flat := Vector3(f.x, 0, f.z).normalized()
			var way := flat.slerp(f0, up_share).rotated(Vector3.UP, yaw * up_share * i / LIFTED + rear * 0.10 * _drift(3.0 + i * 0.3, 1.3))
			way = way.normalized()
			fronts[j] = (way * cos(elevation) + Vector3.UP * sin(elevation)).normalized().lerp(f, hug).normalized()
			rights[j] = way.cross(Vector3.UP).lerp(right, hug).normalized()
			points[j] = (points[j + 1] + fronts[j] * (behind[j + 1] - behind[j])).lerp(on_line, hug)
	spine = points
	frames.resize(COUNT)
	for j in COUNT:
		var f := fronts[j]
		if j > 0:
			f = (f + fronts[j - 1]).normalized()
		var right := (rights[j] - f * rights[j].dot(f)).normalized()
		var frame := Basis(right, right.cross(f), -f)
		frames[j] = frame
		_segment(j, frame, points[j], clampf(up_share * 1.35 * (LIFTED - j) / 3.0, 0.0, 1.0), 0.0)
	_head(dt, up_share)
	_tail()


func _segment(j: int, frame: Basis, middle: Vector3, raised: float, limp: float) -> void:
	var k := sizes[j]
	segments[j].transform = Transform3D(frame.scaled_local(Vector3.ONE * k), middle)
	var open := 0.42 + 0.34 * sin(clock * 1.9 + j * 1.3) + 0.6 * maxf(rear, fierce)
	segments[j].set_instance_shader_parameter("gape", clampf(open, 0.0, 1.0))
	for side in 2:
		_leg(j, side, frame, middle, k, raised, limp)


## Dying: it thrashes, falls on its side and rolls up round its own belly; the legs fold in and go on twitching.
func _pose_dead() -> void:
	rear = move_toward(rear, 0.0, 0.02)
	var t := held
	var settle := smoothstep(0.0, 0.9, t)
	var wild := exp(-t * 1.1)
	var curl := lerpf(0.02, 0.33, smoothstep(0.1, 2.8, t))
	var middle := 8
	var f := ahead(s - behind[middle])
	var ground := at(s - behind[middle])
	var points := PackedVector3Array()
	points.resize(COUNT)
	var ways := PackedVector3Array()
	ways.resize(COUNT)
	for j in COUNT:
		var bend := (middle - j) * curl * (1.0 + 0.012 * j) + 0.55 * wild * sin(t * 15.0 + j * 0.9) + 0.02 * sin(clock * 2.3 + j)
		ways[j] = f.rotated(Vector3.UP, bend)
	points[middle] = ground
	for j in range(middle - 1, -1, -1):
		points[j] = points[j + 1] + (ways[j] + ways[j + 1]).normalized() * (behind[j + 1] - behind[j])
	for j in range(middle + 1, COUNT):
		points[j] = points[j - 1] - (ways[j] + ways[j - 1]).normalized() * (behind[j] - behind[j - 1])
	var over := smoothstep(0.25, 1.3, t) * 0.90
	for j in COUNT:
		var right := ways[j].cross(Vector3.UP)
		var up := Vector3.UP.slerp(right, over).normalized()
		var high := sizes[j] * lerpf(HEIGHT, 0.125, over) + 0.30 * wild * absf(sin(t * 9.0 + j * 0.55)) * smoothstep(0.0, 0.2, t)
		var place := Vector3(points[j].x, at(s - behind[j]).y + high, points[j].z)
		var frame := Basis(ways[j].cross(up).normalized(), up, -ways[j])
		_segment(j, _toward(frames[j], frame, settle), spine[j].lerp(place, settle), 1.0, smoothstep(0.2, 1.8, t))
	_head(get_physics_process_delta_time(), 0.0)
	_tail()


## Two bones to a foot that stands still on the ground until its turn comes.
func _leg(j: int, side: int, frame: Basis, middle: Vector3, k: float, raised: float, limp: float) -> void:
	var out := 1.0 if side == 1 else -1.0
	var shoulder := middle + frame * (Vector3(0.112 * out, -0.022, -0.004) * k)
	var foot := Vector3.ZERO
	var rate := STRIDE * stretch * k
	var u := fposmod(phase / k + j * 0.17 + side * 0.5, 1.0)
	var reach := STANCE * rate * 0.5
	var lift := 0.0
	var off := reach
	if u < STANCE:
		off = reach * (1.0 - 2.0 * u / STANCE)
	else:
		u = (u - STANCE) / (1.0 - STANCE)
		off = reach * (2.0 * smoothstep(0.0, 1.0, u) - 1.0)
		lift = sin(u * PI) * 0.050 * k
	if raised < 1.0:
		var d := s - behind[j] + off + 0.012
		var wide := (0.262 + 0.020 * sin(j * 2.4 + side * 1.7)) * k
		foot = at(d) + side_at(d) * wide * out + up_at(d) * (lift + 0.004)
	if raised > 0.0:                                   # off the ground they claw at the air, one after another
		var t := clock * (3.0 + 5.0 * maxf(rear, limp)) - j * 0.8 + side * 1.4
		var grab := Vector3((0.205 + 0.045 * sin(t)) * out, -0.150 - 0.040 * cos(t), -0.035 + 0.060 * sin(t + 0.7))
		grab = grab.lerp(Vector3((0.075 + 0.030 * sin(t)) * out, -0.205, 0.015 + 0.020 * sin(j * 5.1)), limp)
		var held_out := middle + frame * (grab * k)
		foot = foot.lerp(held_out, raised) if raised < 1.0 else held_out
	var a := FEMUR * k
	var b := TIBIA * k
	var line := foot - shoulder
	var far := clampf(line.length(), 0.08 * k, (a + b) * 0.985)
	line = line.normalized()
	foot = shoulder + line * far
	var pole := frame.y + frame.x * out * 0.30
	pole = (pole - line * pole.dot(line)).normalized()
	var along := (a * a - b * b + far * far) / (2.0 * far)
	var knee := shoulder + line * along + pole * sqrt(maxf(0.0, a * a - along * along))
	var index := j * 2 + side
	femurs[index].transform = _bone(shoulder, knee, pole, k)
	tibias[index].transform = _bone(knee, foot, pole, k)


func _bone(from: Vector3, to: Vector3, pole: Vector3, k: float) -> Transform3D:
	var x := (to - from).normalized()
	var y := (pole - x * pole.dot(x)).normalized()
	return Transform3D(Basis(x * k, y * k, x.cross(y) * k), from)


func _head(dt: float, up_share: float) -> void:
	var neck := segments[0].transform
	var f := -neck.basis.z.normalized()
	var right := neck.basis.x.normalized()
	var where := neck.origin + (f * 0.135 + neck.basis.y.normalized() * 0.030) * SIZE
	# down the round it turns this way and that; standing up it faces whoever is there, though it has no eyes
	var way := (Vector3(f.x, 0, f.z).normalized() + Vector3.DOWN * 0.10).normalized()
	if state == "dead":
		way = (f + Vector3.DOWN * 0.12).normalized()
	elif state in ["rear", "charge", "hold", "stagger"] or rear > 0.5:
		way = way.slerp((target - where).normalized(), clampf(maxf(rear, fierce) * 1.3, 0.0, 1.0)) if way.dot((target - where).normalized()) > -0.95 else way
	else:
		way = way.rotated(Vector3.UP, 0.50 * _drift(2.0, 0.9)).rotated(right, 0.18 * _drift(5.0, 1.1))
	look = way if dt == 0.0 else look.slerp(way, 1.0 - exp(-dt * (14.0 if state in ["hold", "wrap", "charge"] else 5.0))).normalized()
	var bent := f.angle_to(look)                                # no further than the neck allows
	if bent > 1.25:
		look = f.slerp(look, 1.25 / bent).normalized()
	var jerk := floorf(clock * 1.9)                             # it tilts in jerks, as if something inside clicked over
	var tilt := (fposmod(sin(jerk * 91.7) * 437.5, 1.0) - 0.5) * lerpf(0.5, 1.5, maxf(up_share, hug))
	var frame := Basis.looking_at(look, Vector3.UP) * Basis(Vector3.BACK, tilt)
	frame = frame if dt == 0.0 else _toward(head.basis.orthonormalized(), frame, 1.0 - exp(-dt * 11.0))
	head.transform = Transform3D(frame.scaled_local(Vector3.ONE * HEAD), where)
	var wide := maxf(up_share, fierce)
	gape = clampf(0.34 + 0.12 * _drift(7.0, 2.6) + 0.66 * wide, 0.0, 1.0)
	for part in [face, fingers]:
		part.set_instance_shader_parameter("gape", gape)
	fingers.rotation = Vector3(0.025 * _drift(8.0, 3.1), 0.035 * _drift(9.0, 2.4), 0.03 * _drift(4.0, 2.8))
	for side in 2:
		var out := 1.0 if side == 1 else -1.0
		var spread := 0.16 + 0.10 * _drift(11.0 + side, 2.2) + 0.75 * wide
		if state == "hold":                                    # the claws snap shut on the bite
			spread = lerpf(spread, -0.05, smoothstep(0.93, 1.0, held / HOLD))
		var claw := neck.basis.orthonormalized() * Basis(Vector3.UP, -out * spread) * Basis(Vector3.RIGHT, -0.10 + 0.25 * up_share)
		claw = claw * Basis.from_scale(Vector3(-out, 1, 1) * 0.94 * SIZE)               # modelled closing towards +X: the left one
		claws[side].transform = Transform3D(claw, neck.origin + neck.basis * Vector3(0.062 * out, -0.030, -0.050))
		var chain: Array[Node3D] = feelers[side]
		for i in LINKS:
			var link := chain[i]
			var sweep := _drift(20.0 + side * 3.0 - i * 0.12, 2.0 + 1.5 * rear)
			var dip := _drift(26.0 + side * 3.0 - i * 0.12, 2.6)
			if i == 0:
				link.position = Vector3(0.0345 * out, 0.0225, -0.082)
				link.rotation = Vector3(0.42 + 0.30 * dip + 0.25 * up_share, -out * 0.42 + 0.28 * sweep, 0)
			else:
				link.position = Vector3(0, 0, -0.062)
				link.rotation = Vector3(-0.24 + 0.16 * dip + 0.10 * up_share, 0.13 * sweep - out * 0.05, 0)
				link.scale = Vector3.ONE * 0.93


## A pair of arms where a centipede has its last, longest legs. They are pulled along and catch at the ground.
func _tail() -> void:
	var end := segments[-1].transform
	for side in 2:
		var out := 1.0 if side == 1 else -1.0
		var pull := fposmod(travelled * 1.6 + side * 0.5, 1.0)
		var drag := 0.05 * smoothstep(0.0, 0.8, pull) * (1.0 - smoothstep(0.8, 1.0, pull))
		var d := s - behind[-1]
		var shoulder := end * Vector3(0.050 * out, -0.012, 0.070)
		var elbow := at(d - 0.21 * SIZE) + side_at(d - 0.21 * SIZE) * 0.105 * SIZE * out + up_at(d - 0.21 * SIZE) * (0.045 * SIZE + 0.02 * drag)
		var wrist := at(d - 0.40 * SIZE - drag) + side_at(d - 0.40 * SIZE) * (0.120 + 0.02 * sin(clock * 0.9 + side)) * SIZE * out + up_at(d - 0.40 * SIZE) * 0.028
		if state == "dead":                                      # they lie where the end of it lies
			var back := end.basis.z.normalized()
			var flat := Vector3(back.x, 0, back.z).normalized()
			elbow = shoulder + (flat + flat.cross(Vector3.UP) * 0.5 * out + Vector3.DOWN * 0.45).normalized() * 0.2
			wrist = elbow + (flat + flat.cross(Vector3.UP) * 0.2 * out + Vector3.DOWN * 0.10).normalized() * 0.2
		var k := 0.86 * SIZE
		var way := (elbow - shoulder).normalized()
		arms[side].transform = Transform3D(Basis.looking_at(way, Vector3.UP).scaled_local(Vector3.ONE * k), shoulder)
		elbow = shoulder + way * 0.17 * k
		hands[side].transform = Transform3D(Basis.looking_at((wrist - elbow).normalized(), Vector3.UP).scaled_local(Vector3.ONE * k), elbow)
