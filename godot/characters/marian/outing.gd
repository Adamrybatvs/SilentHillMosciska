## Marian's walk to Jacek's fence, run by marian.gd in its state "out". From behind the house he comes to the
## brown gate, opens the wicket (yard_gate.gd), limps along the pavement leaning on a garden rake instead of a
## cane, Granda at his side (characters/granda/granda.gd), talks with Jacek (npc.gd, host) and walks home the
## same way. The model is a second instance of marian.glb with the legs, the rake and the closed right hand.
## His bad leg is the left one: it carries him for a shorter time, and the rake in the other hand comes down with it.
extends Node3D

const GAIT := preload("res://characters/marian/gait.gd")
const SCENES := {
	"d": ["d_j1", "d_m1", "d_j2", "d_m2", "d_j3"],
	"e": ["e_m1", "e_j1", "e_m2", "e_j2", "e_m3"],
	"f": ["f_m1", "f_j1", "f_m2", "f_j2", "f_m3"],
}
const HELLOS := ["w_hej_1", "w_hej_2"]
const ENDS := ["w_end_1", "w_end_2"]
const MUTTERS := ["w_noga", "w_kuleje"]

const SPEED := 0.74                              # m/s
const STRIDE := 0.92
const TURN := 1.9
const PLAYER_ROOM := 0.95                        # waits when the player stands this near in front of him

const HIDDEN := Vector3(5.6, 0.0, -7.3)          # behind the brick house
const YARD := [Vector3(7.9, 0.0, -6.6), Vector3(7.95, 0.0, 0.6)]
const AT_GATE := Vector3(8.40, 0.0, 2.33)        # at the shut wicket, the handle in front of him
const STREET := [Vector3(7.965, 0.0, 2.0), Vector3(8.02, 0.0, 3.3), Vector3(8.55, 0.0, 4.9),       # round the corner
	Vector3(8.6, 0.0, 6.0), Vector3(7.7, 0.0, 6.42),                                               # of the fence
	Vector3(-5.0, 0.0, 6.42), Vector3(-6.2, 0.0, 6.6), Vector3(-9.4, 0.0, 6.6), Vector3(-11.05, 0.0, 6.55)]
const DOG_CORNER := Vector3(8.88, 0.0, 6.35)     # round the corner of the fence
const DOG_SEAT := Vector3(-11.75, 0.0, 7.15)
const DOG_YARD := [Vector3(8.75, 0.0, 3.8), Vector3(7.97, 0.0, 3.2), Vector3(7.96, 0.0, 1.9), Vector3(9.2, 0.0, 0.6)]
const SWING_TIME := 2.2

var m: Node3D                                    # marian.gd
var man: Node3D
var base: Node3D
var parts := {}
var rake: Node3D
var gate: Node3D
var granda: Node3D
var voice: AudioStreamPlayer3D
var feet: Footsteps
var tap: AudioStreamPlayer3D
var tag: Label3D
var body: AnimatableBody3D
var skip: Array[RID] = []

var state := "off"                               # off, to_gate, open, walk, hello, chat, bye, back, dog_in, in, close, leave
var state_time := 0.0
var path: Array[Vector3] = []
var speed := 0.0
var phase := 0.0
var elapsed := 0.0
var foot := {}                                   # l, r, rake -> gait.gd
var scene_order: Array = []
var mutter_order: Array = []
var hand_out := 0.0
var talk_hand := 0.0
var bark_left := 10.0
var hush_after := false
var first_bark := true
var greeted := false
var told_off := false
var dog_ahead := 0.0
var trail: Array[Vector3] = []                   # where he has walked, the newest last
var dog_steps_aside := 0.0


func build(owner_node: Node3D) -> void:
	m = owner_node
	m.add_child(self)
	gate = preload("res://characters/marian/yard_gate.gd").new()
	m.main.add_child(gate)
	gate.build(m.main)
	man = preload("res://characters/marian/marian.glb").instantiate()
	man.name = "Man"
	add_child(man)
	base = man.find_child("MarianModel", true, false)
	for n: String in ["Torso", "Head", "Mouth", "shoulder_l", "shoulder_r", "elbow_l", "elbow_r", "hip_l", "hip_r",
			"knee_l", "knee_r", "foot_l", "foot_r"]:
		parts[n] = man.find_child(n, true, false)
	man.find_child("open_r", true, false).visible = false
	rake = man.find_child("Rake", true, false)
	body = AnimatableBody3D.new()
	body.name = "Collision"
	body.sync_to_physics = false
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.28
	cylinder.height = 1.7
	shape.shape = cylinder
	shape.position.y = 0.86
	body.add_child(shape)
	man.add_child(body)
	skip = [body.get_rid()]
	voice = AudioStreamPlayer3D.new()
	voice.name = "Voice"
	voice.position = Vector3(0, 1.6, -0.12)
	voice.unit_size = 5.0
	voice.max_distance = 34.0
	man.add_child(voice)
	feet = Footsteps.new()
	feet.name = "Feet"
	feet.exclude = skip
	feet.gain_db = -3.0
	man.add_child(feet)
	tap = AudioStreamPlayer3D.new()
	tap.name = "RakeTap"
	tap.stream = preload("res://audio/steps/wood_1.wav")
	tap.bus = &"SFX"
	tap.volume_db = -19.0
	tap.unit_size = 1.8
	tap.max_distance = 20.0
	man.add_child(tap)
	tag = Label3D.new()
	tag.name = "Nameplate"
	tag.text = m.DISPLAY_NAME
	tag.position = Vector3(0, 2.02, 0)
	tag.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	tag.font_size = 34
	tag.outline_size = 10
	tag.pixel_size = 0.0045
	tag.modulate = Color(0.96, 0.94, 0.86)
	tag.visible = false
	man.add_child(tag)
	foot = {
		"l": GAIT.new(Vector3(-0.112, 0, 0), 0.0, 0.56, 0.035, _ground),
		"r": GAIT.new(Vector3(0.112, 0, 0), 0.43, 0.67, 0.060, _ground),
		"rake": GAIT.new(Vector3(0.305, 0, -0.20), 0.97, 0.60, 0.075, _ground),
	}
	foot["l"].slack = 0.32
	foot["r"].slack = 0.35
	granda = preload("res://characters/granda/granda.gd").new()
	granda.name = "Granda"
	add_child(granda)
	granda.skip.append(body.get_rid())
	skip.append(granda.body.get_rid())
	_show(false)


func _show(on: bool) -> void:
	for n: Node3D in [man, granda]:
		n.visible = on
		n.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	body.get_child(0).disabled = not on
	granda.body.get_child(0).disabled = not on


func _ground(p: Vector3) -> float:
	var y := man.global_position.y
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 0.45, p.z), Vector3(p.x, y - 0.6, p.z), 1)
	q.exclude = skip
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else y


## Nobody may see him appear or vanish behind the house.
func _unseen(camera: Camera3D) -> bool:
	for p: Vector3 in [HIDDEN + Vector3(0, 1.7, 0), HIDDEN + Vector3(0.9, 0.5, 0.2)]:
		if camera.is_position_in_frustum(p) and camera.global_position.distance_to(p) < 80.0:
			var q := PhysicsRayQueryParameters3D.create(camera.global_position, p, 1)
			q.exclude = skip
			if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				return false
	return true


func can_start(camera: Camera3D) -> bool:
	return gate.ready_to_use and gate.open == 0.0 and _unseen(camera) and camera.global_position.distance_to(HIDDEN) > 6.0


func start() -> void:
	m.jacek.host(man)
	_show(true)
	man.global_position = HIDDEN
	man.global_position.y = _ground(HIDDEN)
	man.rotation.y = -PI / 2                     # towards +x
	for f in foot.values():
		f.put(man.global_transform)
	granda.place(HIDDEN + Vector3(-1.1, 0, -0.3), PI / 2)
	trail.assign([granda.global_position, HIDDEN])
	granda.happy = 0.45
	granda.set_dampness(0.45 if m.atmosphere.mode == "fog" else 0.0)
	path.assign(YARD + [AT_GATE])
	speed = 0.0
	phase = 0.56                                 # the bad leg goes first
	bark_left = randf_range(5.0, 11.0)
	hush_after = false
	first_bark = true
	greeted = false
	told_off = false
	mutter_order = MUTTERS.duplicate()
	m.speaker = voice
	m.alone = true                               # Jacek's singing does not stop his muttering
	m._script([], 0.0)
	_set_state("to_gate")


func abort() -> void:
	voice.stop()
	granda.hush()
	gate.set_open(0.0)
	gate.held = false
	if is_instance_valid(m.jacek):
		m.jacek.release_guest()
	if m.sub_tween:
		m.sub_tween.kill()
	m.sub_box.hide()
	_finish()


func _finish() -> void:
	granda.hush()
	_show(false)
	state = "off"
	m.came_back()


func _set_state(next: String) -> void:
	state = next
	state_time = 0.0
	match next:
		"open", "close":
			gate.held = true                     # he leaves it open while he is away
		"walk":
			path.assign(STREET)
			granda.queue.assign([Vector3(7.95, 0, 1.7), Vector3(7.97, 0, 3.1)])      # straight through the gate
		"hello":
			granda.happy = 1.0
			granda.queue.clear()
			m.alone = false
			m._script([HELLOS.pick_random(), "j_hej"], 0.5)
		"chat":
			if scene_order.is_empty():
				scene_order = SCENES.keys()
				scene_order.shuffle()
			granda.happy = 0.6
			m._script(SCENES[scene_order.pop_back()], 0.7)
		"bye":
			m._script([ENDS.pick_random(), "j_pa"], 0.8)
		"back":
			m.alone = true
			m._script([], 0.0)
			granda.want_sit = false
			granda.happy = 0.5
			path.assign(_way_home())
			bark_left = randf_range(6.0, 14.0)
		"dog_in":
			granda.queue.assign(DOG_YARD)
			if _before_the_corner(granda.global_position):
				granda.queue.push_front(DOG_CORNER)
			granda.follow(DOG_YARD[-1], Vector3.ZERO)
		"in":
			path.assign([Vector3(8.0, 0, 3.4), Vector3(7.965, 0, 1.75), _at_leaf(1.0)])
		"leave":
			gate.held = false
			path.assign([YARD[1], YARD[0], HIDDEN])


func _way_home() -> Array[Vector3]:
	var way: Array[Vector3] = []
	for i in range(STREET.size() - 2, 1, -1):    # the points that lie ahead of him; he lets the dog in first
		if STREET[i].x > man.global_position.x + 0.3 or STREET[i].z < man.global_position.z - 0.3:
			way.append(STREET[i])
	return way


## Where he stands with the wicket's handle in his hand.
func _at_leaf(f: float) -> Vector3:
	var a: float = gate.OPEN_ANGLE * f
	var h: Vector3 = gate.HINGE + Vector3(gate.GRIP.x * cos(a), 0, -gate.GRIP.x * sin(a))
	return h + Vector3(0.15, 0, -0.52).lerp(Vector3(0.74, 0, -0.16), smoothstep(0.0, 1.0, f))


# ---------------------------------------------------------------- what he does
func run(dt: float, camera: Camera3D) -> void:
	elapsed += dt
	state_time += dt
	var eye := camera.global_position
	var near := eye.distance_to(man.global_position + Vector3(0, 1.4, 0))
	var night: bool = m.atmosphere.mode == "night"
	if night and state in ["walk", "hello", "chat", "bye"]:
		voice.stop()
		_set_state("back")
	var stop := _in_the_way(eye)
	match state:
		"to_gate":
			if _walk(dt, stop):
				_set_state("open")
		"open", "close":
			if state == "close" and _in_the_gate(eye):
				state_time -= dt                 # lets the player through first
			var f := smoothstep(0.0, 1.0, (state_time - 0.5) / SWING_TIME)
			if state == "close":
				f = 1.0 - f
			gate.set_open(f)
			_stand(dt, gate.grip(), _at_leaf(f))
			if state_time > SWING_TIME + 0.6:
				_set_state("walk" if state == "open" else "leave")
		"walk":
			if _walk(dt, stop):
				_set_state("hello")
		"hello":
			_stand(dt, m.jacek.global_position)
			if m._talk(dt, near) and state_time > 2.0:
				_set_state("chat")
		"chat":
			_stand(dt, m.jacek.global_position)
			if m._talk(dt, near):
				_set_state("bye")
		"bye":
			_stand(dt, m.jacek.global_position)
			if m._talk(dt, near):
				_set_state("back")
		"back":
			if m.jacek.is_hosting() and man.global_position.distance_to(m.jacek.global_position) > 7.5:
				m.jacek.release_guest()
			if _walk(dt, stop):
				_set_state("dog_in")
		"dog_in":
			_stand(dt, Vector3(7.96, 0, 2.0))
			if granda.global_position.z < 1.5 or state_time > 9.0:
				_set_state("in")
		"in":
			if _walk(dt, stop):
				_set_state("close")
		"leave":
			if _walk(dt, stop) and _unseen(camera):
				_finish()
				return
	_guide_dog(dt, eye)
	_mutter(dt, near)
	granda.update(dt, camera)
	_pose(dt, camera)
	tag.visible = near < 6.5


func _in_the_gate(eye: Vector3) -> bool:
	return eye.x > 7.1 and eye.x < 8.8 and eye.z > 1.9 and eye.z < 3.4 and eye.y < 2.6


func _in_the_way(eye: Vector3) -> bool:
	var d := eye - man.global_position
	d.y = 0.0
	return d.length() < PLAYER_ROOM and d.normalized().dot(-man.global_basis.z) > 0.35


## Where Granda should be: at his left, one after the other in the gate, sitting while they talk.
func _guide_dog(dt: float, eye: Vector3) -> void:
	var fwd := -man.global_basis.z
	var left := -man.global_basis.x
	var at := man.global_position
	var velocity := fwd * speed
	granda.look_at_point = Vector3.INF
	granda.face_to = Vector3.INF
	granda.blocked = false
	var behind := _behind()
	var d := eye - granda.global_position
	d.y = 0.0
	if d.length() < 0.85 and d.normalized().dot(granda.global_basis.z) > 0.4 and granda.speed > 0.0:
		granda.blocked = true
	match state:
		"to_gate":
			granda.follow(behind, velocity)
		"open", "close":
			granda.follow(Vector3(9.1, 0, 0.9), Vector3.ZERO)
			granda.face_to = gate.HINGE + Vector3(0.5, 0, 0)
		"walk", "back":
			# Marianna and the others walk here too: then Granda keeps behind him
			var crowd := false
			for n: String in ["Marysia", "Stasiu", "Krzychu"]:
				var other := m.main.get_node_or_null(n) as Node3D
				var room := 6.0 if n == "Marysia" else 2.2      # she comes towards them with Pingo: in good time
				if other and other.visible and other.global_position.distance_to(at + left * 0.6) < room:
					crowd = true
			if granda.queue.is_empty():          # he is round the corner and she is not yet
				var she := granda.global_position
				if state == "walk" and at.z > 5.9 and she.z < 5.8 or state == "back" and at.z < 6.1 and _before_the_corner(she):
					granda.queue.append(DOG_CORNER)
			dog_steps_aside = move_toward(dog_steps_aside, 1.0 if crowd or at.z < 6.2 or granda.global_position.z < 6.2 else 0.0, dt / 1.2)
			dog_ahead = 0.25 + 0.30 * sin(elapsed * 0.23)
			# always on the road side: on the other there are the fence and a pole
			var side := at + (left * 0.68 if state == "walk" else -left * 0.86) + fwd * dog_ahead
			granda.follow(side.lerp(behind, smoothstep(0.0, 1.0, dog_steps_aside)), velocity)
			if granda.sniff_left == 0.0 and speed > 0.5 and dog_steps_aside == 0.0 and randf() < dt / 9.0:
				granda.start_sniffing(randf_range(1.2, 2.4))
		"hello", "chat", "bye":
			granda.follow(DOG_SEAT, Vector3.ZERO)
			granda.face_to = m.jacek.global_position
			granda.want_sit = state != "hello" and granda.arrived()
			var talker: Node3D = m.jacek if m.speaking == m.jacek.voice else man
			granda.look_at_point = talker.global_position + Vector3(0, 1.55, 0)
		"leave":
			granda.follow(behind, velocity)
	if d.length() < 3.2 and granda.speed < 0.3 and fmod(elapsed, 9.0) < 4.0:
		granda.look_at_point = eye               # she likes everybody


## On the pavement, with the fence between her and the gate?
static func _before_the_corner(p: Vector3) -> bool:
	return p.x < 8.45 and p.z > 5.5


## The place on his own track a good metre behind him: round the corners and through the gate she walks there.
func _behind() -> Vector3:
	var at := man.global_position
	if trail[-1].distance_to(at) > 0.12:
		trail.append(at)
		if trail.size() > 40:
			trail.pop_front()
	var left_over := 1.2
	var from := at
	for i in range(trail.size() - 1, -1, -1):
		var d := from.distance_to(trail[i])
		if d >= left_over:
			return from.lerp(trail[i], left_over / d)
		left_over -= d
		from = trail[i]
	return from


## Her barks and what he says on the way.
func _mutter(dt: float, near: float) -> void:
	bark_left -= dt
	var at := man.global_position
	var walking := state in ["walk", "back"]
	if bark_left <= 0.0 and not voice.playing and not m.jacek.dialogue and state != "off":
		var hearing := m.speaking != null
		bark_left = randf_range(11.0, 26.0)
		if not hearing:
			granda.bark("bark_3" if state == "hello" else ["bark_1", "bark_2", "bark_1", "woof"].slice(0, 3 if first_bark else 4).pick_random())
			first_bark = false
			hush_after = state == "walk" and at.x < -1.0
	if not walking:
		return
	if m._talk(dt, near):                        # nothing being said
		if not greeted and near < 4.0 and at.z > 4.5:
			greeted = true
			if randf() < 0.6 and not granda.voice.playing:
				granda.bark("bark_2")
			m._script(["w_player"], 1.4)
		elif hush_after and not granda.voice.playing:
			hush_after = false
			if not told_off:
				told_off = true
				m._script(["w_cicho"], 0.1)
		elif state == "walk" and not mutter_order.is_empty() and at.z > 6.0 and at.x < (4.5 if mutter_order.size() == 2 else -2.0):
			m._script([mutter_order.pop_front()], 0.0)


# ---------------------------------------------------------------- how he moves
func _walk(dt: float, stop: bool) -> bool:
	if path.is_empty():
		_stand(dt, man.global_position - man.global_basis.z)
		return speed < 0.02
	var to := path[0] - man.global_position
	to.y = 0.0
	var last := path.size() == 1
	if to.length() < (0.12 if last else 0.32):
		path.pop_front()
		return false
	var diff := wrapf(atan2(-to.x, -to.z) - man.rotation.y, -PI, PI)
	man.rotation.y += clampf(diff * 3.0, -TURN, TURN) * dt * (0.35 if stop else 1.0)
	var want := 0.0 if stop else SPEED * clampf(1.15 - absf(diff) / 1.3, 0.12, 1.0)
	if last:
		want = minf(want, 0.15 + to.length() * 1.2)
	_advance(dt, want, to.normalized() if to.length() < 0.5 else -man.global_basis.z)
	return false


func _advance(dt: float, want: float, dir: Vector3) -> void:
	speed = move_toward(speed, want, 1.3 * dt)
	# he hurries off the bad leg and rests on the good one
	var gait := 1.0 + 0.16 * sin((phase - 0.10) * TAU)
	man.global_position += dir * speed * gait * dt
	_steps(dt, speed * gait, dir)


## Stands (or shifts to `at`) and turns to `look`.
func _stand(dt: float, look: Vector3, at := Vector3.INF) -> void:
	var to := look - man.global_position
	var diff := wrapf(atan2(-to.x, -to.z) - man.rotation.y, -PI, PI)
	man.rotation.y += clampf(diff * 2.5, -1.4, 1.4) * dt
	speed = move_toward(speed, 0.0, 1.6 * dt)
	if at != Vector3.INF:
		var shift := at - man.global_position
		shift.y = 0.0
		man.global_position += shift * minf(1.0, dt * 5.0)
	elif speed > 0.0:
		man.global_position -= man.global_basis.z * speed * dt
	_steps(dt, speed, -man.global_basis.z)


func _steps(dt: float, v: float, dir: Vector3) -> void:
	var root := man.global_transform
	if speed > 0.05:
		phase = fposmod(phase + v * dt / STRIDE, 1.0)
		for k: String in foot:
			if foot[k].walk(root, dir, STRIDE, phase):
				if k == "rake":
					tap.pitch_scale = randf_range(1.5, 1.8)
					tap.play()
				else:
					feet.global_position = foot[k].place
					feet.step(-4.0 if k == "l" else 0.0)     # he puts the bad one down softly
	else:
		var free: bool = foot.values().all(func(f): return f.swing >= 1.0)
		for k: String in ["l", "r", "rake"]:
			if foot[k].stand(root, dt, free, 0.07):
				free = false
	var y: float = (foot["l"].plant.y + foot["r"].plant.y) / 2.0
	man.global_position.y = lerpf(man.global_position.y, minf(y, minf(foot["l"].plant.y, foot["r"].plant.y) + 0.06), clampf(dt * 7.0, 0.0, 1.0))


# ---------------------------------------------------------------- pose
func _pose(dt: float, camera: Camera3D) -> void:
	var talking: bool = m.speaking == voice and voice.playing
	var go := clampf(speed / 0.5, 0.0, 1.0)
	var bad: float = sin(PI * foot["l"].stance) * go if foot["l"].swing >= 1.0 else 0.0
	var good: float = sin(PI * foot["r"].stance) * go if foot["r"].swing >= 1.0 else 0.0
	var fwd := -man.global_basis.z
	var right := man.global_basis.x
	base.position = Vector3(0.018 * bad + 0.020 * good * 0.5, -0.014 - 0.012 * go - 0.016 * bad, 0.0)
	base.rotation = Vector3(0.0, 0.05 * sin(phase * TAU) * go, -0.040 * bad + 0.012 * good)
	var torso: Node3D = parts["Torso"]
	torso.rotation = Vector3(-0.055 - 0.035 * go - 0.045 * bad + 0.010 * sin(elapsed * 1.5) - (0.02 * sin(elapsed * 4.6) if talking else 0.0),
			-0.07 * sin(phase * TAU) * go, 0.018 * bad)

	# legs: from the hip to the ankle of the planted shoe
	for side: String in ["l", "r"]:
		var f = foot[side]
		var air: float = f.swing
		var roll := 0.0
		if air < 1.0:
			roll = lerpf(-0.42, 0.20, smoothstep(0.1, 0.9, air)) * go * (1.0 if side == "r" else 0.6)
		else:
			roll = (0.20 * (1.0 - smoothstep(0.0, 0.16, f.stance)) - 0.42 * smoothstep(0.62, 1.0, f.stance)) * go * (1.0 if side == "r" else 0.55)
		var toe := maxf(0.0, -roll) * 0.125         # the heel rises over the toes
		var heel := maxf(0.0, roll) * 0.05
		var ankle: Vector3 = f.place + Vector3(0, 0.085 + toe + heel, 0) + fwd * (toe * 0.4)
		_leg(side, ankle, roll)

	# the rake: its end where it was planted, the closed hand round it
	var tip: Vector3 = foot["rake"].place
	var hold: Vector3 = man.global_position + right * (0.335 - 0.02 * bad) + fwd * (0.235 + 0.03 * go) + Vector3(0, 1.0 - 0.02 * bad, 0)
	var staff := (hold - tip).normalized()
	var elbow: Node3D = parts["elbow_r"]
	var pole := -fwd * 0.8 + right * 0.45 - Vector3.UP * 0.5
	m._reach("r", hold + right * 0.03, pole, 0.0, parts)
	var fore: Vector3 = -elbow.global_basis.y
	var up := (staff - fore * staff.dot(fore)).normalized()
	elbow.global_basis = Basis(fore.cross(up), -fore, -up)
	staff = (elbow.to_global(Vector3(-0.030, -0.362, 0.0)) - tip).normalized()       # through the hand as it is
	var x := (right - staff * right.dot(staff)).normalized()
	rake.global_transform = Transform3D(Basis(x, staff, x.cross(staff)), tip)

	# the left arm swings, opens the gate, or talks
	var s: Vector3 = parts["shoulder_l"].global_position
	var target := s - right * 0.075 + fwd * (0.05 - 0.13 * sin(phase * TAU) * go) - Vector3.UP * 0.585
	pole = -fwd - right * 0.4
	var twist := 0.0
	hand_out = move_toward(hand_out, 1.0 if state in ["open", "close"] and state_time < SWING_TIME + 0.4 else 0.0, dt * 2.2)
	if hand_out > 0.0:
		target = target.lerp(gate.grip(), smoothstep(0.0, 1.0, hand_out))
		pole = pole.lerp(-right - Vector3.UP * 0.8, hand_out)
	talk_hand = move_toward(talk_hand, 1.0 if talking and go < 0.2 and fmod(elapsed, 5.0) < 3.4 else 0.0, dt * 1.8)
	if talk_hand > 0.0:
		var g := smoothstep(0.0, 1.0, talk_hand)
		target = target.lerp(s + fwd * (0.33 + 0.04 * sin(elapsed * 3.1)) - right * 0.05 + Vector3.UP * (-0.24 + 0.06 * sin(elapsed * 4.3)), g)
		pole = pole.lerp(-Vector3.UP - right * 0.5, g)
		twist = -1.1 * g
	m._reach("l", target, pole, twist, parts)

	# head
	var look: Vector3 = man.global_position + fwd * 6.0 + Vector3(0, 0.9, 0) + right * 1.5 * sin(elapsed * 0.4)
	if state in ["hello", "chat", "bye"]:
		look = m.jacek.global_position + Vector3(0, 1.62, 0)
		if talking and voice.stream.resource_path.get_file() in ["e_m3.mp3", "w_end_1.mp3"]:
			look = granda.global_position + Vector3(0, 0.5, 0)
	elif state in ["open", "close"]:
		look = gate.grip()
	elif talking:
		look = granda.global_position + Vector3(0, 0.5, 0)
		if voice.stream.resource_path.ends_with("w_player.mp3"):
			look = camera.global_position
	elif fmod(elapsed, 13.0) < 2.2:
		look = granda.global_position + Vector3(0, 0.4, 0)
	var head: Node3D = parts["Head"]
	var to := torso.global_basis.orthonormalized().inverse() * (look - head.global_position)
	var k := 1.0 - exp(-4.5 * dt)
	var nod := 0.05 * sin(elapsed * 7.3) * sin(elapsed * 2.1) if talking else 0.0
	head.rotation.y = lerp_angle(head.rotation.y, clampf(atan2(-to.x, -to.z), -1.0, 1.0), k)
	head.rotation.x = lerpf(head.rotation.x, clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.55, 0.4) + nod, k)
	var opening := absf(sin(elapsed * 11.0) * sin(elapsed * 4.3 + 0.7)) if talking else 0.0
	var mouth: MeshInstance3D = parts["Mouth"]
	mouth.set_blend_shape_value(0, lerpf(mouth.get_blend_shape_value(0), opening, 1.0 - exp(-25.0 * dt)))


## Hip and knee bend in the plane of the walk so that the ankle comes to `ankle`; `roll` = pitch of the shoe.
func _leg(side: String, ankle: Vector3, roll: float) -> void:
	var hip: Node3D = parts["hip_" + side]
	var knee: Node3D = parts["knee_" + side]
	var shoe: Node3D = parts["foot_" + side]
	var t: Vector3 = base.global_transform.affine_inverse() * ankle - hip.position
	var a := absf(knee.position.y)
	var b := absf(shoe.position.y)
	var spread := atan2(t.x, -t.y)
	var down := Vector2(t.x, t.y).length()
	var d := clampf(Vector2(down, t.z).length(), 0.3, a + b - 0.0015)
	var bend := acos(clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0))
	var knee_angle := PI - acos(clampf((a * a + b * b - d * d) / (2.0 * a * b), -1.0, 1.0))
	var swing := atan2(-t.z, down) + bend
	hip.rotation = Vector3(swing, 0.0, spread)
	knee.rotation = Vector3(-knee_angle, 0.0, 0.0)
	shoe.rotation = Vector3(roll - swing + knee_angle, 0.0, -spread)
