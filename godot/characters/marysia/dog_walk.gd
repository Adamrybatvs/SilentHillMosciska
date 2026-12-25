## Marysia takes Pingo to the pitch by the gallery, run by marysia.gd in its state "dog_walk". They leave by Ewonka's
## door and walk east along the street, he with his yellow ball; on the pitch he drops it and waits for her
## "Pingo! Szukaj kreta!": then he tears across the grass, throws himself at a molehill (characters/pingo/molehills.gd),
## digs like a madman and listens for the mole while she comes after him and watches; at the next one again; then home.
## Every second time she goes out it is with him (walk_next), and always first thing in the morning. Only by day, in the
## story only when enough of the day is left and never on Friday. When the fog or the night comes they hurry home.
## The street is 220 m long: the part of the way nobody sees is skipped, as in gallery/visits.gd.
extends Node3D

const SPEED := 1.40                              # m/s
const STROLL := 0.95                             # on the pitch
const LANE := 7.55
const WAY := [Vector3(-0.2, 0.0, 4.9), Vector3(0.0, 0.0, 5.7), Vector3(1.4, 0.0, 6.9), Vector3(6.0, 0.0, LANE),
	Vector3(219.5, 0.0, LANE), Vector3(223.4, 0.0, 6.98), Vector3(225.7, 0.0, 7.0), Vector3(226.5, 0.0, 6.2),
	Vector3(226.4, 0.0, 2.6), Vector3(226.4, 0.0, 0.9)]
const LAST_ROAD := 4                             # the last point of WAY on the street
const HALL_DOG := Vector3(0.32, 0.69, 0.75)
const HALL_HER := Vector3(-0.28, 0.69, 0.62)
const DAY_NEEDED := 100.0                        # seconds of day that must be left in the story
const HILLS_PER_WALK := 3
const RUN_UP := 5.5                              # metres to the first molehill, so that he can show what he can do
const LEAP_FROM := 2.1
const PLAYER_ROOM := 0.85
const OTHERS := ["Marian/Outing/Man", "Marian/Outing/Granda"]      # they walk to Jacek past Ewonka's gate
const FORESIGHT := 2.4                           # seconds

var m: Node3D                                    # marysia.gd
var main: Node
var pingo: Node3D
var hills: Node3D
var dropped: MeshInstance3D                      # the ball on the grass
var ball_speed := Vector3.ZERO

var walk_next := true
var state := "off"                               # off, open_out, leave, out, pitch, back, open_in, enter
var state_time := 0.0
var act := ""                                    # on the pitch: order (she sends him), run, pounce, set, dig, peek, listen, come, sit, fetch, grab
var act_time := 0.0
var waited := 0.0                                # how long the player has been in his way
var todo: Array[int] = []                        # molehills to visit, the first is the one at hand
var fresh := -1                                  # the one that rises meanwhile
var spot := Vector3.ZERO                         # where he stands to dig
var bout := 0.0                                  # how far this bout of digging goes
var called := 0.0                                # seconds left of her command, 0: not given yet
var stand_by := Vector3.INF                      # where she is going to watch, once she has let her arm down
var bark_again := 0.0
var done := 0                                    # holes dug on this walk
var halt := 0.0                                  # she has stopped for the player
var greeted := false
var hurry := false
var trail: Array[Vector3] = []                   # where she has walked, the newest last
var aside := 1.0                                 # 0: he is at her side, 1: behind her
var elapsed := 0.0
var pace := SPEED                                # how fast she walks just now
var unseen := 0.0
var bark_left := 12.0
var others := {}                                 # OTHERS out on the pavement: node -> [place, velocity]
var gave_way := 0.0                              # how long she has been letting them pass; below zero: not again yet


func build(owner_node: Node3D) -> void:
	m = owner_node
	main = m.get_parent()
	top_level = true
	m.add_child(self)
	pingo = preload("res://characters/pingo/pingo.gd").new()
	pingo.name = "Pingo"
	add_child(pingo)
	pingo.skip.append(m.body_col.get_rid())
	pingo.floors = func(p: Vector3): return 0.69 if absf(p.x) < 0.9 and p.z > 0.0 and p.z < 3.0 else NAN      # the hall
	pingo.stroke.connect(func(side: int, strength: float):
		if act == "dig" and not todo.is_empty():
			hills.tear(todo[0], side, strength, pingo.global_position, 1.6))
	hills = preload("res://characters/pingo/molehills.gd").new()
	hills.name = "Molehills"
	main.add_child.call_deferred(hills)
	dropped = pingo.ball.duplicate()
	dropped.name = "Ball"
	dropped.visible = false
	add_child(dropped)
	_show(false)
	var weather := main.get_node_or_null("Atmosphere")
	if weather:
		weather.mode_changed.connect(func(mode):
			if mode == "day":
				walk_next = true)


func _show(on: bool) -> void:
	pingo.visible = on
	pingo.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	pingo.body.get_child(0).disabled = not on


func _daytime() -> bool:
	var weather := main.get_node_or_null("Atmosphere")
	if weather and (weather.mode != "day" or weather.blend_t >= 0.0):
		return false
	var story := main.get_node_or_null("Outbreak")
	return not story or story.daylight()


## Does she go with the dog this time?
func due() -> bool:
	if not walk_next or not _daytime():
		return false
	var story := main.get_node_or_null("Outbreak")
	return not story or story.left > DAY_NEEDED


func start() -> void:
	walk_next = false
	hurry = false
	greeted = false
	halt = 0.0
	done = 0
	fresh = -1
	act = ""
	todo.clear()
	aside = 1.0
	stand_by = Vector3.INF
	unseen = 0.0
	gave_way = 0.0
	others.clear()
	bark_left = randf_range(6.0, 14.0)
	dropped.visible = false
	_show(true)
	m.global_position = m.INSIDE
	m.rotation.y = PI                            # facing +Z, out of the house
	m.visible = true
	m.body_col.process_mode = Node.PROCESS_MODE_INHERIT
	m.jar.visible = false
	pingo.place(HALL_DOG, 0.0)
	pingo.happy = 0.95
	pingo.perk = 0.0
	pingo.carry(true)
	pingo.set_dampness(0.0)
	trail.assign([HALL_DOG, m.global_position])
	m.door.swing(1.0, 1.3)
	_set_state("open_out")


func _set_state(next: String) -> void:
	state = next
	state_time = 0.0


func _set_act(next: String) -> void:
	act = next
	act_time = 0.0
	waited = 0.0


## Both are at home again.
func _finish() -> void:
	pingo.hush()
	_show(false)
	dropped.visible = false
	_set_state("off")
	m.path.clear()
	m.visible = false
	m.body_col.process_mode = Node.PROCESS_MODE_DISABLED
	m.hurry = false
	m.wait = randf_range(m.HOME_TIME.x, m.HOME_TIME.y)
	m._set_state("home")


func outdoors() -> bool:
	return state in ["out", "pitch", "back"]


## What she looks at when the player does not interest her.
func her_eyes() -> Vector3:
	return pingo.global_position + Vector3.UP * 0.35


# ---------------------------------------------------------------- the walk
func run(dt: float, camera: Camera3D, near: float, to_player: Vector3) -> void:
	state_time += dt
	if not _daytime() and not hurry:
		_hurry_home()
	var ahead: bool = near < 6.0 and m._facing(to_player) > 0.2
	match state:
		"open_out":
			m._settle(dt)
			if state_time > 1.4:
				m.path.assign([Vector3(_hall_x(), 0.69, 2.2), Vector3(_hall_x(), 0.69, 2.75), Vector3(-0.2, 0.69, 3.3), m.LANDING])
				_set_state("leave")
		"leave":
			if m._walk(dt, m.SPEED * 0.8):
				m.path.assign(WAY)
				_set_state("out")
		"out":
			_shut_the_door()
			if _stroll(dt, near, to_player, ahead):
				_arrive()
			else:
				_skip_the_road(dt, camera)
		"pitch":
			if halt > 0.0:
				_stop_for_player(dt, near, to_player)
			elif m.path.is_empty() or m._walk(dt, SPEED if _flat(m.path[-1] - m.global_position).length() > 1.5 else STROLL) or near < PLAYER_ROOM and ahead:
				m._settle(dt)
				var to: Vector3 = (hills.hills[todo[0]]["at"] if act == "order" else pingo.global_position) - m.global_position
				if near > 3.0 or not ahead:
					m.rotation.y = lerp_angle(m.rotation.y, atan2(-to.x, -to.z), clampf(dt * 4.0, 0.0, 1.0))
			if near < m.STOP_DISTANCE and ahead and not greeted and act != "order":
				_greet()
		"back":
			_shut_the_door()
			if hurry:
				m._mutter(dt)
			if _stroll(dt, near, to_player, ahead):
				_set_state("open_in")
			else:
				_skip_the_road(dt, camera)
		"open_in":
			m._settle(dt)
			m.rotation.y = lerp_angle(m.rotation.y, 0.0, clampf(dt * 4.0, 0.0, 1.0))
			# the player must not stand in the doorway, and the dog has to be here
			if m._door_free() and (state_time > 10.0 or not _luna_on_the_steps()) and (_flat(pingo.global_position - m.global_position).length() < 2.5 or state_time > 12.0):
				m.door.swing(1.0, 1.3)
				m.path.assign([m.LANDING, Vector3(-0.2, 0.69, 3.3), Vector3(_hall_x(), 0.69, 2.75), Vector3(_hall_x(), 0.69, 1.9), HALL_HER])
				_set_state("enter")
		"enter":
			var inside: bool = m._walk(dt, m.SPEED * 0.8)
			if inside:
				m._settle(dt)
			if inside and (pingo.global_position.z < 1.6 or state_time > 14.0):
				_shut_the_door(true)
				if m.door.angle > -0.08:
					_finish()
					return
	if state != "off":
		tend(dt, camera)


## Pingo's part; marysia.gd calls it by itself while she talks with the player.
func tend(dt: float, camera: Camera3D) -> void:
	elapsed += dt
	if trail.is_empty() or trail[-1].distance_to(m.global_position) > 0.12:
		trail.append(m.global_position)
		if trail.size() > 40:
			trail.pop_front()
	var eye := camera.global_position
	var d := _flat(eye - pingo.global_position)
	pingo.look_at_point = Vector3.INF
	pingo.blocked = d.length() < PLAYER_ROOM and d.normalized().dot(pingo.global_basis.z) > 0.4 and absf(eye.y - pingo.global_position.y) < 2.4 and pingo.moving
	_watch_the_others(dt)
	if state in ["out", "back"] and pingo.moving and not others.is_empty():
		pingo.blocked = pingo.blocked or _would_meet(pingo.global_position, [pingo.goal], maxf(pingo.speed, 0.8), 0.30)
	pingo.on_steps = pingo.global_position.z > 3.3 and pingo.global_position.z < 5.0 and pingo.global_position.x < 1.0
	if state == "pitch":
		_play(dt)
	else:
		_heel(dt)
	m.points = state == "pitch" and m.state != "talk" and halt <= 0.0 and (act == "order" and called > 0.0 or act == "run" and act_time < 0.5)
	if d.length() < 3.0 and pingo.speed < 0.3 and act not in ["order", "run", "pounce", "dig", "peek", "listen"] and fmod(elapsed, 9.0) < 5.0:
		pingo.look_at_point = eye
	if dropped.visible and ball_speed != Vector3.ZERO:
		_roll(dt)
	pingo.update(dt, camera)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## She walks along `path`; stops for the player once, later only when he stands in her way. True at the end.
func _stroll(dt: float, near: float, to_player: Vector3, ahead: bool) -> bool:
	pace = m.HURRY if hurry else SPEED
	if m.global_position.z < 5.2 and m.global_position.x < 1.0:      # the steps
		pace = 0.70
	if halt > 0.0:
		_stop_for_player(dt, near, to_player)
		return false
	if near > 9.0:
		greeted = false
	if near < m.STOP_DISTANCE and ahead and not greeted and not hurry:
		_greet()
		return false
	var lag := _flat(pingo.global_position - m.global_position).length()
	if near < PLAYER_ROOM and ahead or lag > 5.0 and not hurry or lag > 9.0:      # she does not leave him behind
		m._settle(dt)
		return false
	if gave_way >= 0.0 and _would_meet(m.global_position, m.path, pace, 0.24):
		gave_way += dt
		if gave_way > 9.0:                       # the player keeps Marian standing there: she goes round him after all
			gave_way = -5.0
		m._settle(dt)
		return false
	gave_way = minf(gave_way + dt, 0.0) if gave_way < 0.0 else 0.0
	return m._walk(dt, pace)


func _watch_the_others(dt: float) -> void:
	for n: String in OTHERS:
		var other := main.get_node_or_null(n) as Node3D
		if not other or not other.is_visible_in_tree():
			others.erase(other)
			continue
		var at := other.global_position
		var was: Array = others.get(other, [at, Vector3.ZERO])
		others[other] = [at, (was[1] as Vector3).lerp(_flat(at - was[0]) / maxf(dt, 0.001), clampf(dt * 6.0, 0.0, 1.0))]


## Whether somebody `wide` metres in radius who goes on along `way` runs into Marian or Granda, and would not by standing still.
func _would_meet(from: Vector3, way: Array, v: float, wide: float) -> bool:
	for other: Node3D in others:
		var at: Vector3 = others[other][0]
		if _flat(at - from).length() > 7.0:
			continue
		var dog := other.name == "Granda"
		var fwd := _flat(other.global_basis.z).normalized()
		var going := INF
		var standing := INF
		var here := _flat(from)
		var leg := 0
		for i in 13:
			var there := _flat(at) + (others[other][1] as Vector3) * (FORESIGHT * i / 12.0)
			for who in 2:
				var d := (here if who == 0 else _flat(from)) - there
				if dog:                          # she is long
					d -= fwd * clampf(d.dot(fwd), -0.40, 0.50)
				if who == 0:
					going = minf(going, d.length())
				else:
					standing = minf(standing, d.length())
			var left := v * FORESIGHT / 12.0
			while leg < way.size() and left > 0.0:
				var to := _flat(way[leg]) - here
				if to.length() > left:
					here += to.normalized() * left
					break
				left -= to.length()
				here = _flat(way[leg])
				leg += 1
		if going < wide + (0.16 if dog else 0.22) + 0.15 and standing > going + 0.05:
			return true
	return false


func _greet() -> void:
	greeted = true
	halt = 2.5
	m._say_pool(m.EXTRA_GREETS)


func _stop_for_player(dt: float, near: float, to_player: Vector3) -> void:
	m._settle(dt)
	m.rotation.y = lerp_angle(m.rotation.y, atan2(-to_player.x, -to_player.z), clampf(dt * 3.5, 0.0, 1.0))
	if not m.voice.playing or near > 6.0:
		halt -= dt


## In front of the door Ewonka smokes on the right; when Luna is at home she sits on the left in the hall.
func _hall_x() -> float:
	return 0.20 if m.door.luna and m.door.luna.state != "out" else -0.15


## Ewonka's Luna is out by day too and comes down the steps in one leap: let her pass.
func _luna_on_the_steps() -> bool:
	var luna: Node3D = m.door.luna
	if luna == null or not luna.is_visible_in_tree():
		return false
	var at := luna.global_position
	return absf(at.x) < 1.0 and at.z > 2.9 and at.z < 5.1


func _shut_the_door(now := false) -> void:
	if m.door.angle < -1.0 and not m.door.tween.is_running() and (now or m.global_position.z > 4.4 and pingo.global_position.z > 4.4):
		m.door.swing(0.0, 1.5)


func _hurry_home() -> void:
	hurry = true
	m.hurry = true
	m.hurry_left = 2.0
	halt = 0.0
	_leave_the_hills()
	pingo.happy = 0.15
	if dropped.visible:                          # she has the ball in her pocket
		dropped.visible = false
	match state:
		"open_out", "leave":                     # only just out of the door
			m.path.clear()
			_set_state("open_in")
		"out", "pitch":
			_turn_back()


func _leave_the_hills() -> void:
	act = ""
	todo.clear()
	stand_by = Vector3.INF
	pingo.mad = false
	pingo.want_dig = false
	pingo.want_sit = false
	pingo.perk = 0.0
	pingo.sniff_left = 0.0
	pingo.queue.clear()
	pingo.face_to = Vector3.INF


## The points of the way that lie between her and the house.
func _turn_back() -> void:
	m.path.clear()
	var at: Vector3 = m.global_position
	for i in range(WAY.size() - 1, -1, -1):
		var p: Vector3 = WAY[i]
		var passed: bool = at.x < p.x + 0.3
		if i > LAST_ROAD + 2:                    # the way in from the pavement
			passed = at.x < 219.0 or at.z > p.z + 0.3
		if i < 3 and at.x < 3.0:
			passed = at.z < p.z - 0.2
		if not passed:
			m.path.append(p)
	_set_state("back")


# ---------------------------------------------------------------- the long street
func _out_of_sight(camera: Camera3D, p: Vector3, room := 12.0) -> bool:
	var far := camera.global_position.distance_to(p)
	return far > 80.0 or far > room and not camera.is_position_in_frustum(p + Vector3.UP)


## Nobody has seen them for two seconds: they are already farther along.
func _skip_the_road(dt: float, camera: Camera3D) -> void:
	var at: Vector3 = m.global_position
	var lost := _out_of_sight(camera, at, 30.0) and _out_of_sight(camera, pingo.global_position, 30.0)
	unseen = unseen + dt if lost else 0.0
	if unseen < 2.0 or halt > 0.0:
		return
	if state == "out":
		if at.x < 8.0 or m.door.angle < -0.05:
			return
		var x := 208.0
		while x > at.x + 14.0:
			if _out_of_sight(camera, Vector3(x, 0, LANE)):
				_put(x, Vector3.RIGHT)
				m.path.assign(WAY.slice(LAST_ROAD))
				return
			x -= 12.0
	else:
		if _out_of_sight(camera, Vector3(0, 0.7, 3.6)) and _out_of_sight(camera, Vector3(0, 0, 6.0)):
			_finish()
			return
		var x := 14.0
		while x < at.x - 14.0:
			if _out_of_sight(camera, Vector3(x, 0, LANE)):
				_put(x, Vector3.LEFT)
				_turn_back()
				return
			x += 12.0


func _put(x: float, way: Vector3) -> void:
	unseen = 0.0
	greeted = false
	m.global_position = Vector3(x, m.global_position.y, LANE)
	m.global_position.y = m._ground_y(m.global_position)
	m.rotation.y = atan2(-way.x, -way.z)
	pingo.place(m.global_position - way * 1.3, atan2(way.x, way.z))
	trail.assign([pingo.global_position, m.global_position])
	aside = 1.0


# ---------------------------------------------------------------- Pingo on the way
func _heel(dt: float) -> void:
	var fwd := -m.global_basis.z
	var at: Vector3 = m.global_position
	var waits := gave_way > 0.0                  # for Marian and Granda: Pingo comes back to her, out of their way
	var walking: bool = not m.path.is_empty() and halt <= 0.0 and m.state != "talk" and not waits
	var velocity: Vector3 = fwd * pace if walking else Vector3.ZERO
	pingo.want_sit = false
	pingo.face_to = Vector3.INF
	match state:
		"open_out":
			pingo.follow(HALL_DOG, Vector3.ZERO)
			pingo.look_at_point = Vector3(0, 1.2, 3.0)
			return
		"leave":
			velocity = fwd * m.SPEED * 0.8
		"enter":
			pingo.queue.clear()
			if m.path.is_empty():
				pingo.follow(Vector3(0.30, 0.69, 1.15), Vector3.ZERO)
				return
			velocity = fwd * m.SPEED * 0.8
		"open_in":
			velocity = Vector3.ZERO
	var narrow: bool = at.z < 6.8 and at.x < 4.0 or at.x > 217.0 or state in ["open_in", "enter", "leave"]
	if not narrow:                               # Marian, Granda and the others use the same pavement
		for n: String in ["Stasiu", "Krzychu", "Marian/Outing/Man", "Marian/Outing/Granda"]:
			var other := main.get_node_or_null(n) as Node3D
			if other and other.is_visible_in_tree() and other.global_position.distance_to(at + fwd * 0.6) < (6.0 if n.begins_with("Marian") else 2.8):
				narrow = true
	aside = move_toward(aside, 1.0 if narrow else 0.0, dt / 1.2)
	if not walking and aside < 0.5 and not waits:      # they stand: he sits down by her
		if pingo.arrived() or pingo.sit > 0.0:
			pingo.want_sit = m.state == "talk" or halt > 0.0
		pingo.follow(pingo.global_position if pingo.sit > 0.0 or pingo.arrived() else at + Vector3(0.0, 0.0, -0.65), Vector3.ZERO)
		return
	var he: Vector3 = pingo.global_position
	if pingo.queue.is_empty() and he.x > 215.0 and at.x > 205.0:      # the fence and the barriers are between them
		if he.z < 2.9 and at.z > 3.3:
			pingo.pace = 2.6
			pingo.queue.assign([Vector3(226.4, 0, 2.3), Vector3(226.4, 0, 5.7)])
		elif he.z < 6.4 and he.z > 2.9 and at.x < 225.6 and he.x > 224.0:
			pingo.queue.assign([Vector3(226.2, 0, 6.5)])
	# always on the side of the houses
	var left := -m.global_basis.x if state != "back" else m.global_basis.x
	var side := at + left * 0.62 + fwd * (0.35 + 0.35 * sin(elapsed * 0.31))
	pingo.follow(side.lerp(_behind(), smoothstep(0.0, 1.0, aside)), velocity)
	bark_left -= dt
	if bark_left < 0.0 and not hurry and not pingo.carries:
		bark_left = randf_range(14.0, 30.0)
		pingo.bark(["bark_1", "bark_2", "bark_3"].pick_random())


## The place on her own track a good metre behind her: round corners and through gates he walks there.
func _behind() -> Vector3:
	var left_over := 1.15
	var from: Vector3 = m.global_position
	for i in range(trail.size() - 1, -1, -1):
		var d := from.distance_to(trail[i])
		if d >= left_over:
			return from.lerp(trail[i], left_over / d)
		left_over -= d
		from = trail[i]
	return from


# ---------------------------------------------------------------- the pitch
func _arrive() -> void:
	_set_state("pitch")
	todo.clear()
	var camera := get_viewport().get_camera_3d()
	# old holes the player does not see are heaps again when few are left
	var left := []
	for i in hills.hills.size():
		if hills.whole(i):
			left.append(i)
	for i in hills.hills.size():
		if left.size() < 6 and hills.hills[i]["dug"] > 0.0 and _out_of_sight(camera, hills.hills[i]["at"], 25.0):
			hills.restore(i)
			left.append(i)
	var at: Vector3 = m.global_position
	while todo.size() < HILLS_PER_WALK and not left.is_empty():      # each time the nearest, but not always the same
		left.sort_custom(func(a, b): return hills.hills[a]["at"].distance_to(at) < hills.hills[b]["at"].distance_to(at))
		var near_ones := left.filter(func(a): return not todo.is_empty() or _flat(hills.hills[a]["at"] - at).length() > RUN_UP)
		if near_ones.is_empty():
			near_ones = left
		var i: int = near_ones[randi_range(0, mini(1, near_ones.size() - 1))]
		todo.append(i)
		left.erase(i)
		at = hills.hills[i]["at"]
	for i in hills.FRESH:                        # the last one is a new heap, if there is still a place for it
		if hills.hills[i]["risen"] == 0.0:
			if todo.size() == HILLS_PER_WALK:
				todo.pop_back()
			todo.append(i)
			fresh = i
			break
	_drop_ball()
	_next_hill()
	if act == "order":                           # he comes round her and stands before her, on the side of the molehill
		var way := _flat(hills.hills[todo[0]]["at"] - m.global_position).normalized()
		pingo.pace = 1.7
		pingo.queue.assign([m.global_position + Vector3(0.75 * signf(way.x), 0, 0.1)])
		pingo.follow(m.global_position + way * 1.25, Vector3.ZERO)


func _drop_ball() -> void:
	if not pingo.carries:
		return
	pingo.carry(false)
	dropped.visible = true
	dropped.global_transform = pingo.ball.global_transform
	ball_speed = pingo.global_basis.z * 0.9 + Vector3.UP * 0.3


func _roll(dt: float) -> void:
	const R := 0.039
	ball_speed.y -= 9.8 * dt
	var p := dropped.global_position + ball_speed * dt
	var floor_y: float = m._ground_y(p) + R - 0.004
	if p.y < floor_y:
		p.y = floor_y
		ball_speed.y = -ball_speed.y * 0.45 if ball_speed.y < -0.6 else 0.0
		ball_speed.x *= exp(-2.6 * dt)
		ball_speed.z *= exp(-2.6 * dt)
	var along := Vector3(ball_speed.x, 0, ball_speed.z)
	if along.length() > 0.02:
		dropped.global_basis = Basis(Vector3.UP.cross(along).normalized(), along.length() * dt / R) * dropped.global_basis
	elif ball_speed.y == 0.0:
		ball_speed = Vector3.ZERO
	dropped.global_position = p


func _next_hill() -> void:
	pingo.perk = 0.0
	pingo.want_dig = false
	pingo.want_sit = false
	pingo.face_to = Vector3.INF
	pingo.sniff_left = 0.0
	pingo.queue.clear()
	pingo.mad = false
	stand_by = Vector3.INF
	if todo.is_empty():
		_set_act("come")
		return
	pingo.follow(pingo.global_position, Vector3.ZERO)
	m.path.clear()
	called = 0.0
	_set_act("order")


## She has said it: off he goes.
func _charge() -> void:
	var hill: Vector3 = hills.hills[todo[0]]["at"]
	var from := _flat(pingo.global_position - hill)
	from = from.normalized() if from.length() > 0.3 else Vector3.BACK
	spot = hill + from * pingo.DIG_AT
	pingo.mad = true
	pingo.perk = 0.0
	pingo.pace = pingo.MAD_SPEED
	pingo.face_to = Vector3.INF
	pingo.queue.clear()
	pingo.follow(spot, Vector3.ZERO)
	pingo.bark("bark_1")
	_set_act("run")
	# she comes nearer, to one side of him
	var best := Vector3.INF
	for side: float in [-1.0, 1.0]:
		var p := hill + from.rotated(Vector3.UP, side * 1.25) * 2.1
		if best == Vector3.INF or p.distance_to(m.global_position) < best.distance_to(m.global_position):
			best = p
	stand_by = _round(best, hill)


## Not on top of a heap or a hole.
func _round(p: Vector3, hill: Vector3) -> Vector3:
	for h: Dictionary in hills.hills:
		var d := _flat(p - h["at"])
		if h["at"] != hill and d.length() < 0.8:
			p = h["at"] + d.normalized() * 0.9
	return p


func _play(dt: float) -> void:
	act_time += dt
	if pingo.blocked:
		waited += dt
		if waited > 5.0 and act in ["run", "set"]:      # the player will not let him through: somewhere else
			todo.pop_front()
			_next_hill()
			return
	if stand_by != Vector3.INF and (act != "run" or act_time > 1.1) and act_time > 0.3 and act != "order":
		m.path.assign([stand_by])
		stand_by = Vector3.INF
	var hill := Vector3.ZERO if todo.is_empty() else hills.hills[todo[0]]["at"] as Vector3
	match act:
		"order":                                 # all ears, until she says the word
			pingo.happy = 1.0
			pingo.perk = 1.0
			if not pingo.moving:
				pingo.face_to = m.global_position
			pingo.look_at_point = m.global_position + Vector3.UP * 1.45
			if m.state == "talk" or halt > 0.0:      # the player first, then from the beginning
				called = 0.0
				act_time = 0.0
				return
			if todo[0] == fresh and hills.hills[fresh]["risen"] < 1.0:
				hills.rise(fresh, dt * 3.0)
				pingo.look_at_point = hill + Vector3.UP * 0.1
				act_time = minf(act_time, 0.6)
			elif called > 0.0:
				called -= dt
				if called <= 0.0:
					_charge()
			elif act_time > 0.9 and not pingo.moving and not m.voice.playing or act_time > 6.0:
				called = m.voice.stream.get_length() if m._say_pool(m.SEEK) else 0.8
		"run":
			pingo.happy = 1.0
			pingo.look_at_point = hill
			var to := _flat(hill - pingo.global_position)
			var far := to.length()
			if far < LEAP_FROM and far > 0.9 and pingo.speed > 2.0 and not pingo.blocked and to.normalized().dot(pingo.global_basis.z) > 0.96:
				pingo.pounce(hill - to.normalized() * pingo.DIG_AT, hill)
				_set_act("pounce")
			elif far < 0.75 and not pingo.moving or act_time > 12.0:      # no room for a leap
				spot = hill - to.normalized() * pingo.DIG_AT
				pingo.follow(spot, Vector3.ZERO)
				_set_act("set")
		"pounce":
			pingo.look_at_point = hill
			pingo.want_dig = true
			if pingo.leap.is_empty():
				hills.face(todo[0], pingo.global_position)
				for side: int in [-1, 1]:                # he comes down on it with both forepaws
					hills.tear(todo[0], side, 2.0, pingo.global_position, 1.3)
				bout = 0.5
				bark_again = 0.5
				_set_act("dig")
		"set":
			pingo.face_to = hill
			var to := _flat(hill - pingo.global_position)
			var off := absf(wrapf(atan2(to.x, to.z) - pingo.rotation.y, -PI, PI))
			if not pingo.moving and pingo.speed < 0.05 and (off < 0.08 or act_time > 5.0) or act_time > 9.0:
				hills.face(todo[0], pingo.global_position)
				bout = 0.5
				bark_again = 0.5
				_set_act("dig")
		"dig":
			pingo.follow(pingo.global_position, Vector3.ZERO)
			pingo.happy = 1.0
			pingo.want_dig = true
			bark_again -= dt
			if bark_again < 0.0:
				bark_again = randf_range(0.9, 1.8)
				pingo.bark(["bark_1", "bark_2", "bark_3", "woof"].pick_random())
			var dug: float = hills.hills[todo[0]]["dug"]
			pingo.dig_depth = dug
			if dug >= bout or act_time > 24.0:
				pingo.want_dig = false
				if bout >= 1.0:
					done += 1
				_set_act("peek")
				pingo.start_sniffing(2.4 if bout >= 1.0 else 0.9)
		"peek":                                  # is it there? nose in the hole
			pingo.happy = 0.55
			if act_time > (2.7 if bout >= 1.0 else 1.2):
				if bout < 1.0:
					bout = 1.0
					_set_act("dig")
				else:
					_set_act("listen")
		"listen":
			pingo.mad = false
			pingo.perk = 1.0
			var other := hill + Vector3(1.5, 0.1, -1.0)
			if todo.size() > 1:
				other = hills.hills[todo[1]]["at"]
				if todo[1] == fresh:             # there it is, over there!
					hills.rise(fresh, dt)
			pingo.look_at_point = other
			if act_time > 1.4 and act_time - dt <= 1.4:
				pingo.bark("woof" if todo.size() > 1 and todo[1] != fresh else "bark_2")
			if act_time > 2.6:
				todo.pop_front()
				_next_hill()
		"come":                                  # no mole today
			pingo.happy = 0.8
			pingo.pace = 1.7
			var from := _flat(pingo.global_position - m.global_position)
			if from.length() > 1.2:
				pingo.follow(m.global_position + from.normalized() * 0.8, Vector3.ZERO)
			elif pingo.speed < 0.1 or act_time > 12.0:
				pingo.follow(pingo.global_position, Vector3.ZERO)
				_set_act("sit")
		"sit":
			pingo.want_sit = true
			pingo.face_to = m.global_position
			pingo.look_at_point = m.global_position + Vector3.UP * 1.45
			if act_time > 4.0:
				pingo.want_sit = false
				pingo.face_to = Vector3.INF
				if dropped.visible:
					_set_act("fetch")
				else:
					_go_back()
		"fetch":                                 # the ball
			pingo.happy = 1.0
			pingo.pace = 2.4
			var from := _flat(pingo.global_position - dropped.global_position).normalized()
			pingo.face_to = dropped.global_position
			if _flat(pingo.global_position - dropped.global_position).length() > 0.62:
				pingo.follow(dropped.global_position + from * 0.46, Vector3.ZERO)
			elif not pingo.moving and pingo.speed < 0.05:
				pingo.start_sniffing(0.8)
				_set_act("grab")
			if act_time > 20.0:
				_set_act("grab")
		"grab":
			if act_time > 0.6:
				dropped.visible = false
				pingo.carry(true)
				pingo.sniff_left = 0.0
				_go_back()


func _go_back() -> void:
	act = ""
	pingo.face_to = Vector3.INF
	pingo.queue.clear()
	pingo.happy = 0.7
	greeted = true
	_turn_back()
