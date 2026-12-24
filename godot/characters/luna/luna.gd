## Luna, Ewonka's terrier mix. By day she is out whenever Ewonka is: she shoots through the opening door before her,
## jumps off the steps, tears round the front garden and the pavement, bounces on the spot like a terrier, bows,
## sniffs, says hello to the player and sits down for a while. When Ewonka goes in she comes running and goes in first
## (ewonka.gd waits for her with the door). Marianna and Pingo use the same steps: she jumps only when the whole way is
## free, on the side that is, and gets off the landing when they come (dog_walk.gd waits for her as well). In fog and at night she stays in the hall, as Ewonka says in her talks.
## `excited` (set by the front door when it opens) makes the tail go fast and the head bob. Not in --shots runs.
## The model comes from build_luna.py: a skinned mesh under a coat of hair cards. body, rump, neck, head, tail and ears
## are plain nodes in the places of the bones, pose() hands their turns to the skeleton and bends the legs to the paws,
## which stay where they were put (marian/gait.gd).
extends Node3D

const HERE := "res://characters/luna/"
const GAIT := preload("res://characters/marian/gait.gd")
const FORE_Z := 0.163                            # neutral places of the paws
const HIND_Z := -0.189
const SIT_Z := 0.035
const SIDE_X := 0.0565
const WALK_STRIDE := 0.37
const TROT_STRIDE := 0.58
const RUN_STRIDE := 1.02
const TROT_FROM := 0.70                          # m/s
const RUN_FROM := 1.75
const TOP_SPEED := 3.3
const G := 9.81
const HALL_Z := 3.35                             # behind this line there is only the floor of the hall and the landing
const HALL_Y := 0.69
const TOP_Z := 3.95                              # the edge of the landing
# where she may be (x, z), between the house, the fence and the kerb
const ZONES := {
	"door": Rect2(-0.38, 2.45, 0.34, 1.0), "top": Rect2(-0.66, 3.30, 1.0, 0.56), "steps": Rect2(-0.60, 3.6, 1.05, 1.2),
	"path": Rect2(-0.95, 4.78, 1.90, 1.36), "left": Rect2(-3.60, 4.50, 2.95, 0.80), "right": Rect2(0.65, 4.82, 2.75, 0.48),
	"street": Rect2(-4.60, 6.05, 10.2, 1.65),
}
const PORTAL := {"left": Vector3(-0.85, 0, 4.97), "right": Vector3(0.85, 0, 4.97), "street": Vector3(0, 0, 5.95)}
const DOWN := [-0.28, 0.50, -0.76]               # x where she lands below the steps, the first free one
const UP := [-0.40, 0.46, -0.76]                 # and where she starts from on the way up
const CORRIDOR := Rect2(-1.35, 3.9, 3.75, 2.95)  # where the neighbours walk between the steps and the pavement
const REFUGE := [Vector3(-2.0, 0, 4.80), Vector3(2.75, 0, 4.98), Vector3(-2.5, 0, 6.45), Vector3(3.6, 0, 6.25)]
const ASIDE := Vector3(-0.64, 0, 3.46)           # on the landing out of everybody's way
const DOOR_WIDE := -1.15                         # the leaf is far enough open for her

@export var excited := false
var look_target: Node3D
var allowed := true                              # may leave the hall at all
var model: Node3D
var skeleton: Skeleton3D
var coat: ShaderMaterial
var body: Node3D
var rump: Node3D
var neck: Node3D
var head: Node3D
var tail: Node3D
var ears: Array[Node3D] = []
var bones := {}                 # node -> index of its bone
var bone := {}                  # name -> index
var rest := {}                  # name -> rest place in the model
var head_height := 0.43
var body_height := 0.30
var t := 0.0
var tilt := 0.0
var tilt_target := 0.0
var next_tilt := 3.0

# what she does
var state := "home"             # home, out, called (Ewonka goes in), alone (fog came: home without Ewonka)
var state_time := 0.0
var plan: Array = []            # steps: {do = go | leap | hop | bow | sniff | sit | stand, ...}
var step_time := 0.0
var jump := {}
var energy := 1.0
var hello_left := 0.0           # until she greets the player again
var stuck := 0.0
var opened := false
var ewonka: Node3D
var door: Node3D
var hall_spot := Vector3.INF
var hall_yaw := 0.0
var last_did := ""

# how she moves
var paws := {}                  # "FL" ... -> gait.gd
var feet: Footsteps
var skip: Array[RID] = []       # Ewonka
var not_floor: Array[RID] = []  # nobody's back is a floor
var speed := 0.0
var turning := 0.0
var phase := 0.0
var trot := 0.0
var run := 0.0
var sit := 0.0
var bow := 0.0
var sniff := 0.0
var dip := 0.0                  # how far the body is let down on bent legs
var slope := 0.0
var air := 0.0                  # 0..1: the legs hang on her, not on the ground
var air_paws := {}
var air_pitch := 0.0
var want_sit := false
var want_bow := false
var want_sniff := false
var want_wag := 0.0
var wag := 0.0
var wag_phase := 0.0
var ear := 0.0
var ear_speed := 0.0
var last_y := 0.0
var last_vy := 0.0
var last_at := Vector3.INF
var drift := Vector3.ZERO
var glance := Vector2.ZERO
var glance_left := 0.0
var crowd_left := 0.0
var crowded := false
var dodge := 0.0                # she goes round somebody: so far off her way (radians)
var dodge_left := 0.0
var folk := {}                  # everybody who walks about: body -> [where they were, how fast they go]
var folk_since := 0.0
var passing := 0                # somebody is in the corridor: 1 stands there, 2 walks
var room_left := 0.0
var folk_near := false          # somebody within reach


func _ready() -> void:
	model = load(HERE + "luna.glb").instantiate()
	add_child(model)
	_dress()
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	for i in skeleton.get_bone_count():
		bone[skeleton.get_bone_name(i)] = i
		rest[skeleton.get_bone_name(i)] = skeleton.get_bone_global_rest(i).origin
	body = _joint("Body", self)
	rump = _joint("Rump", body)
	neck = _joint("Neck", body)
	head = _joint("Head", neck)
	tail = _joint("Tail", rump)
	for n in ["ear_l", "ear_r"]:
		ears.append(_joint(n, head))
	head_height = rest["Head"].y
	body_height = body.position.y
	t = randf() * 10.0
	feet = Footsteps.new()
	feet.name = "Feet"
	feet.gain_db = -19.0
	feet.pitch_base = 2.0
	add_child(feet)
	var ground := _ground
	paws = {
		"FL": GAIT.new(Vector3(SIDE_X, 0, FORE_Z), 0.25, 0.62, 0.040, ground), "FR": GAIT.new(Vector3(-SIDE_X, 0, FORE_Z), 0.75, 0.62, 0.040, ground),
		"HL": GAIT.new(Vector3(SIDE_X, 0, HIND_Z), 0.0, 0.62, 0.035, ground), "HR": GAIT.new(Vector3(-SIDE_X, 0, HIND_Z), 0.5, 0.62, 0.035, ground)}
	for p in paws.values():
		p.step_time = 0.20
	if Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--shots=")):
		allowed = false                          # like Ewonka: she stays put
	hall_spot = global_position
	hall_yaw = rotation.y
	_put_paws()


func _dress() -> void:
	coat = ShaderMaterial.new()
	coat.shader = preload("res://characters/luna/fur.gdshader")
	coat.set_shader_parameter("fur", preload("res://characters/luna/fur.png"))
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://characters/granda/skin.gdshader")
	skin.set_shader_parameter("strands", preload("res://characters/granda/strands.png"))
	var eye := ShaderMaterial.new()
	eye.shader = preload("res://characters/luna/eye.gdshader")
	eye.set_shader_parameter("iris", preload("res://characters/luna/eye.png"))
	var nose := StandardMaterial3D.new()
	nose.vertex_color_use_as_albedo = true
	nose.roughness = 0.45
	nose.metallic_specular = 0.45
	var by_name := {"Coat": coat, "Skin": skin, "Eye": eye, "Nose": nose}
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		mi.extra_cull_margin = 0.35
		for i in mi.mesh.get_surface_count():
			var m = by_name.get(mi.mesh.surface_get_material(i).resource_name)
			if m:
				mi.set_surface_override_material(i, m)


## A node in the place of the bone `n`; the rests have no rotation, so its turn is the turn of the bone.
func _joint(n: String, parent: Node3D) -> Node3D:
	var j := Node3D.new()
	j.name = n
	var i := skeleton.find_bone(n)
	parent.add_child(j)
	j.position = skeleton.get_bone_rest(i).origin
	bones[j] = i
	return j


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	t += dt
	if last_at == Vector3.INF or _flat(global_position - last_at).length() > 0.5:       # somebody has put her here
		_put_paws()
	_decide(dt)
	_act(dt)
	_step(dt)
	_animate(dt)
	last_at = global_position
	pose()


# ---------------------------------------------------------------- what she wants
func is_home() -> bool:
	return state == "home"


func _set_state(s: String) -> void:
	state = s
	state_time = 0.0
	plan.clear()


func _decide(dt: float) -> void:
	state_time += dt
	hello_left -= dt
	if not allowed:
		return
	if ewonka == null:
		var main := get_parent().get_parent() if get_parent() else null
		ewonka = main.get_node_or_null("Ewonka") if main else null
		door = get_parent() as Node3D
		if ewonka == null or not door.has_method("swing"):
			allowed = false
			return
		skip = [ewonka.get_rid()]                 # their ways are laid so that they do not meet
		not_floor = skip.duplicate()
		for kind: String in ["StaticBody3D", "AnimatableBody3D", "CharacterBody3D"]:
			for who: Node3D in main.find_children("*", kind, true, false):
				if who != ewonka and not str(who.get_path()).contains("/street/"):
					folk[who] = [who.global_position, Vector3.ZERO]
					not_floor.append(who.get_rid())
		feet.exclude = not_floor
		if _day() and ewonka.state == "out":      # the game begins with the two of them outside
			_appear()
	if state != "home":
		_watch_folk(dt)
	var hers: String = ewonka.state
	match state:
		"home":
			if door.angle < -0.02 and hers in ["out", "inside"] or last_did == "wall":
				_let_pass()
			if not _day():
				return
			if hers == "open_out" and door.angle < DOOR_WIDE:
				_set_state("out")                  # and she is off
				energy = 1.0
				plan = _way(Vector3(randf_range(-0.3, 0.3), 0, 5.4), 2.7)
				_tear_about(3)
			elif hers == "out" and state_time > 4.0 and door.angle > -0.01 and _unseen():
				_appear()
		"out":
			if not _day():
				_set_state("alone")
				opened = false
			elif hers in ["turn_in", "to_door", "open_in"]:
				_set_state("called")
				if jump.is_empty():
					plan = _way(Vector3(-0.42, 0, 3.52), 3.0)
			elif _on_top() and jump.is_empty() and last_did != "away" and _visitors():
				_off_the_landing()
			elif passing > 0 and not _on_top() and jump.is_empty() and _in_the_way():
				_step_aside()
			elif ewonka.dialogue != null and last_did not in ["listen", "away"]:
				plan.clear()                      # they talk: she sits down and listens
				last_did = "listen"
				plan.append({"do": "sit", "time": 6.0, "face": ewonka})
			elif plan.is_empty() and jump.is_empty():
				_think()
		"called":
			if hers in ["inside", "open_out", "walk_out", "close_out", "out"]:      # Ewonka did not wait any longer
				_set_state("out")
			elif plan.is_empty() and jump.is_empty():
				_to_the_hall(hers == "open_in")
		"alone":
			if _day():
				_set_state("out")
			elif _doorway_busy(4.6 if _on_top() else 5.3) and global_position.z > 2.95:      # Marianna and Pingo first
				if plan.is_empty() and jump.is_empty():
					if _on_top():
						plan = [{"do": "go", "to": ASIDE, "pace": 1.2}, {"do": "stand", "time": 0.4, "face": Vector3(-0.64, 0, 9.0)}]
					else:
						_step_aside()
			elif _unseen():
				_put_home()
			elif plan.is_empty() and jump.is_empty():
				if _on_top() and not opened and door.angle > -0.01 and hers in ["out", "inside"] and not (door.tween and door.tween.is_running()):
					opened = true                 # Marian lets her in
					door.swing(1.0, 1.2)
				_to_the_hall(opened)


func _day() -> bool:
	return ewonka._current_mode() == "day"


func _on_top() -> bool:
	return global_position.z < TOP_Z


## One thing after the other on the way in: up the steps, wait for the door, through it, turn round.
func _to_the_hall(open: bool) -> void:
	if not _on_top():
		if is_nan(_lane(UP)) or passing == 2 or passing == 1 and state == "alone":      # after them
			_step_aside()
		else:
			plan = _way(Vector3(-0.42, 0, 3.52), 3.0)
	elif global_position.z > 2.95:
		if open and door.angle < DOOR_WIDE:
			plan = [{"do": "go", "to": Vector3(-0.30, 0, 3.10), "pace": 1.6}, {"do": "go", "to": hall_spot, "pace": 1.3}]
		else:
			plan = [{"do": "stand", "time": 0.25, "face": door.global_position + Vector3(-0.2, 0, -1.5)}]
	elif absf(wrapf(hall_yaw - rotation.y, -PI, PI)) > 0.25:
		plan = [{"do": "stand", "time": 0.2, "face": global_position + Vector3(sin(hall_yaw), 0, cos(hall_yaw))}]
	else:
		if state == "alone" and opened and not _doorway_busy() and ewonka.state in ["out", "inside"]:
			door.swing(0.0, 1.4)
		_set_state("home")


## Somebody wants to pass the steps (not the player, who has come to talk): out of the door or up to it.
func _visitors() -> bool:
	if door.angle < -0.02 and ewonka.state == "out":
		return true
	var who := _who(Vector3(-0.1, 0, 4.9), 0.9)
	return who != null and not who is CharacterBody3D


## Somebody is on the steps, in the door or in the hall.
func _doorway_busy(to_z := 5.3) -> bool:
	for who in folk:
		if is_instance_valid(who) and not who is CharacterBody3D and who.is_visible_in_tree() \
				and Rect2(-1.0, 0.4, 2.0, to_z - 0.4).has_point(Vector2(who.global_position.x, who.global_position.z)):
			return true
	return false


## In the hall: nearer to the wall as long as they come through.
func _let_pass() -> void:
	if not plan.is_empty():
		return
	var there := last_did == "wall"
	if _doorway_busy() == there:
		return
	last_did = "" if there else "wall"
	step_time = 0.0
	plan = [{"do": "shift", "to": hall_spot + (Vector3.ZERO if there else Vector3(-0.27, 0, -0.10)), "face": hall_spot + Vector3(sin(hall_yaw), 0, cos(hall_yaw)) * 9.0}]


func _off_the_landing() -> void:
	last_did = "away"
	step_time = 0.0
	if is_nan(_lane(DOWN)):
		plan = [{"do": "go", "to": ASIDE, "pace": 1.2}, {"do": "stand", "time": 0.4, "face": Vector3(-0.64, 0, 9.0)}]
		return
	plan = _way(REFUGE[1] if _lane(DOWN) > 0.0 else REFUGE[0], 2.0)
	plan.append({"do": "stand", "time": 2.0, "face": Vector3(-0.2, 0, 4.3)})


## Would she run into those who are walking between the gate and the steps?
func _in_the_way() -> bool:
	if last_did == "aside" and not plan.is_empty():
		return false
	var here := Vector2(global_position.x, global_position.z)
	if CORRIDOR.has_point(here):
		return true
	if plan.is_empty() or plan[0]["do"] != "go":
		return false
	var to := Vector2(plan[0]["to"].x, plan[0]["to"].z)
	for i in 5:
		if CORRIDOR.has_point(here.lerp(to, i / 4.0)):
			return true
	return false


## To the side of the garden or the pavement she can reach without crossing their way; there she watches them.
func _step_aside() -> void:
	last_did = "aside"
	step_time = 0.0
	var best := global_position
	if CORRIDOR.has_point(Vector2(best.x, best.z)):
		var most := -INF
		for to: Vector3 in REFUGE:
			if (to.z < 5.5) != (global_position.z < 5.55):      # not through the gate
				continue
			var room := 9.0
			for i in [1, 2, 3, 4]:
				var p := _flat(global_position).lerp(to, i / 4.0)
				for who in folk:
					if is_instance_valid(who) and who.is_visible_in_tree():
						for ahead: float in [0.0, 0.5, 1.0]:
							room = minf(room, _flat(who.global_position + folk[who][1] * ahead - p).length())
			if minf(room, 1.2) * 3.0 - _flat(to - global_position).length() * 0.3 > most:
				most = minf(room, 1.2) * 3.0 - _flat(to - global_position).length() * 0.3
				best = to
	plan = []
	if best != global_position:
		plan.append({"do": "go", "to": best, "pace": 2.2, "leapt": true})
	plan.append({"do": "stand", "time": 0.8, "face": Vector3(0.0, 0, 5.3), "glad": 0.8})


func _put_home() -> void:
	if opened and door.angle < -0.01:
		door.swing(0.0, 1.4)
	_set_state("home")
	_place(hall_spot, hall_yaw)


## Out in front of the house at once: only when nobody sees it.
func _appear() -> void:
	_set_state("out")
	energy = 0.7
	_place(Vector3(-0.45, 0, 5.0), 0.4)


func _place(at: Vector3, yaw: float) -> void:
	jump = {}
	air = 0.0
	speed = 0.0
	turning = 0.0
	global_position = at
	if at != hall_spot:
		global_position.y = 0.4
		global_position.y = _ground(at)
	rotation.y = yaw
	last_at = global_position
	_put_paws()


func _unseen() -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return true
	if cam.global_position.distance_to(global_position) > 45.0:
		return true
	for p in [global_position + Vector3(0, 0.3, 0), hall_spot, Vector3(-0.45, 0.3, 5.0)]:
		if cam.global_position.distance_to(p) < 6.0 or cam.is_position_in_frustum(p):
			return false
	return true


## What next? She plays until she is tired, rests, and plays again.
func _think() -> void:
	var cam := get_viewport().get_camera_3d()
	var hers: String = ewonka.state
	var waiting := hers in ["inside", "open_out"]                       # Ewonka is in and she is left outside
	if ewonka.dialogue != null:
		plan.append({"do": "sit" if randf() < 0.7 else "stand", "time": randf_range(4.0, 8.0), "face": ewonka})
		return
	last_did = "" if last_did in ["listen", "away", "aside"] else last_did
	if cam and hello_left <= 0.0 and not waiting:
		var p := cam.global_position
		var near := _reach(p)
		if _flat(p - near).length() < 1.7 and _flat(p - global_position).length() < 7.0 and absf(p.y - 1.7) < 1.6:
			hello_left = randf_range(22.0, 40.0)
			energy = maxf(0.0, energy - 0.25)
			var from := _flat(global_position - p).normalized() if _flat(global_position - p).length() > 0.3 else Vector3.BACK
			plan = _way(_reach(p + from * 0.95), 2.6)
			plan.append({"do": "hop", "n": randi_range(2, 4), "high": 0.24, "rear": 0.42, "face": cam})
			plan.append({"do": "stand", "time": 1.5, "face": cam, "glad": 1.0})
			plan.append({"do": "sit", "time": randf_range(3.0, 5.0), "face": cam, "glad": 0.9})
			last_did = "hello"
			return
	var r := randf()
	if waiting:
		energy = 0.2
	if energy > 0.35 and last_did != "tear" and r < 0.50:
		_tear_about(randi_range(2, 4))
	elif energy > 0.25 and last_did != "bounce" and r < 0.85:
		energy -= 0.35                            # up and down in front of Ewonka: come on, play
		plan = _way(Vector3(randf_range(-0.55, 0.45), 0, randf_range(5.0, 5.5)), 2.0)
		plan.append({"do": "hop", "n": randi_range(2, 5), "high": 0.20, "rear": 0.30, "face": ewonka})
		if randf() < 0.6:
			plan.append({"do": "bow", "time": randf_range(0.8, 1.4), "face": ewonka})
			plan.append({"do": "hop", "n": 2, "high": 0.13, "rear": 0.1, "spin": true})
		last_did = "bounce"
	elif last_did != "sniff" and r < 0.55:
		for i in randi_range(1, 3):
			plan.append_array(_way(_anywhere(), 0.55, plan))
			plan.append({"do": "sniff", "time": randf_range(1.8, 4.0)})
		energy = minf(1.0, energy + 0.10)
		last_did = "sniff"
	else:
		var at_her := randf() < 0.5 and not waiting and not _visitors()
		plan = _way(Vector3(-0.44, 0, 3.55) if at_her else Vector3(randf_range(-0.6, 0.5), 0, randf_range(4.95, 5.6)), 1.1)
		plan.append({"do": "sit", "time": randf_range(9.0, 18.0), "face": Vector3(randf_range(-2.0, 2.0), 0, 9.0)})
		energy = minf(1.0, energy + 0.6)
		last_did = "rest"


## The mad half minute: from corner to corner at a gallop, with leaps over nothing.
func _tear_about(corners: int) -> void:
	last_did = "tear"
	energy = maxf(0.0, energy - 0.55)
	var side := 1.0 if randf() < 0.5 else -1.0
	for i in corners:
		var to: Vector3
		if i % 3 == 2:
			to = _anywhere()
		else:
			to = Vector3(side * randf_range(1.6, 3.8) + 0.4, 0, randf_range(6.5, 7.5))
			side = -side
		plan.append_array(_way(to, randf_range(2.6, TOP_SPEED), plan))
	if randf() < 0.7:
		plan.append({"do": "bow", "time": randf_range(0.6, 1.2)})
		plan.append({"do": "hop", "n": randi_range(2, 3), "high": 0.16, "rear": 0.15, "spin": true})


func _anywhere() -> Vector3:
	var z: Rect2 = ZONES[["left", "street", "street", "path", "right"].pick_random()]
	return Vector3(randf_range(z.position.x + 0.3, z.end.x - 0.1), 0, randf_range(z.position.y + 0.05, z.end.y - 0.05))


# ---------------------------------------------------------------- the ways between the parts of the garden
func _zone(p: Vector3) -> String:
	for n: String in ["path", "street", "left", "right"]:
		if ZONES[n].grow(0.02).has_point(Vector2(p.x, p.z)):
			return n
	return "path"


## The place she may stand in that is nearest to p.
func _reach(p: Vector3) -> Vector3:
	var best := Vector3.INF
	for n: String in ["path", "street", "left", "right"]:
		var z: Rect2 = ZONES[n]
		var q := Vector3(clampf(p.x, z.position.x, z.end.x), 0, clampf(p.z, z.position.y, z.end.y))
		if best == Vector3.INF or _flat(q - p).length() < _flat(best - p).length():
			best = q
	return best


## Steps that take her to `to`; `after` = a plan at whose end this one starts.
func _way(to: Vector3, pace: float, after: Array = []) -> Array:
	var here := global_position
	for s: Dictionary in after:
		here = s.get("to", here)
	var out := []
	if here.z < TOP_Z and to.z > TOP_Z:                                # off the landing in one leap
		out.append({"do": "go", "to": Vector3(clampf(here.x, -0.40, -0.25), 0, 3.62), "pace": minf(pace, 2.3)})
		var x := _lane(DOWN)
		here = Vector3(DOWN[0] if is_nan(x) else x, 0, 5.0)
		out.append({"do": "leap", "to": here, "apex": 0.12})
	var up := to.z < TOP_Z and here.z > TOP_Z
	var side := _lane(UP) if up else 0.0
	if is_nan(side):
		side = UP[0]
	var goal := Vector3(side, 0, 4.92) if up else to
	if goal.z > TOP_Z:
		var a := _zone(here)
		var b := _zone(goal)
		if a != b:
			for n: String in [a, b]:
				if n != "path":
					var q: Vector3 = PORTAL[n]
					if n == "street":
						q.x = clampf((here.x + goal.x) * 0.5, -0.55, 0.55)
					out.append({"do": "go", "to": q, "pace": minf(pace, 2.3)})
	if up:
		out.append({"do": "go", "to": goal, "pace": pace, "yaw": PI})
		out.append({"do": "leap", "to": Vector3(side, 0, 4.20), "apex": 0.10})
		out.append({"do": "leap", "to": Vector3(-0.42, 0, 3.55), "apex": 0.10})
	out.append({"do": "go", "to": to, "pace": pace})
	return out


## Never through the fence, the wall or over the kerb.
func _keep_in(p: Vector3) -> Vector3:
	if state == "called" and p.z < TOP_Z and _flat(ewonka.global_position - p).length() < 0.8:      # not through Ewonka at the door
		return Vector3(minf(p.x, maxf(ewonka.global_position.x - 0.34, -0.66)), p.y, p.z)
	if p.z < TOP_Z + 0.6 and absf(p.x) < 0.7 or state == "home":
		return p
	var q := _reach(p)
	return Vector3(q.x, p.y, q.z)


# ---------------------------------------------------------------- doing it
static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _spot(what) -> Vector3:
	if what is Node3D:
		return what.global_position if is_instance_valid(what) else global_position + global_basis.z
	return what


func _act(dt: float) -> void:
	want_sit = false
	want_bow = false
	want_sniff = false
	want_wag = 1.0 if excited or state == "called" else 0.45
	if not jump.is_empty():
		_fly(dt)
		return
	dip = lerpf(dip, 0.0, clampf(dt * 9.0, 0.0, 1.0))
	air = move_toward(air, 0.0, dt / 0.08)
	air_pitch = lerpf(air_pitch, 0.0, clampf(dt * 10.0, 0.0, 1.0))
	var want := 0.0
	var yaw := rotation.y
	var s: Dictionary = {} if plan.is_empty() else plan[0]
	step_time += dt
	if s:
		if s.get("face") != null:
			var f := _flat(_spot(s["face"]) - global_position)
			if f.length() > 0.1:
				yaw = atan2(f.x, f.z)
		var aligned := absf(wrapf(yaw - rotation.y, -PI, PI)) < 0.30
		match s["do"]:
			"go":
				var to := _flat(s["to"] - global_position)
				var next: Dictionary = plan[1] if plan.size() > 1 else {}
				var passing: bool = next.get("do", "") == "go"
				var dist := to.length()
				if dist < (0.16 + speed * 0.07 if passing or next.get("do", "") == "leap" else 0.07 + speed * 0.03) or step_time > 12.0:
					_done()
				elif dist < 1.1 and not _on_top() and _taken(s, passing):
					_done()
				else:
					yaw = atan2(to.x, to.z)
					want = s["pace"] if passing or next.get("do", "") == "leap" else minf(s["pace"], 0.30 + 2.6 * dist)
					# with a run-up and a clear way: a leap
					if want > 2.2 and speed > 2.0 and dist > 1.9 and not s.has("leapt") and absf(wrapf(yaw - rotation.y, -PI, PI)) < 0.12 and trot > 0.0 \
							and _zone(global_position) == "street" and dodge == 0.0:
						s["leapt"] = true
						var over := global_position + to.normalized() * randf_range(0.95, 1.25)
						if randf() < 0.75 and _clear(global_position, over, 0.40):
							_take_off(over, randf_range(0.16, 0.27), 0.05, 0.0)
							return
			"leap":
				var to := _flat(s["to"] - global_position)
				yaw = atan2(to.x, to.z)
				if absf(wrapf(yaw - rotation.y, -PI, PI)) < 0.22:
					if _clear(global_position, s["to"]) and (s["to"].z > 4.0 or _clear(s["to"], Vector3(-0.42, 0, 3.55))):
						_take_off(s["to"], s["apex"], 0.13 if speed < 1.0 else 0.06, 0.0)
						_done()
						return
					elif step_time > 0.25:        # somebody is there: another way, or something else
						plan.clear()
						last_did = ""
						step_time = 0.0
			"shift":                              # a few steps sideways
				var to := _flat(s["to"] - global_position)
				global_position += to.limit_length(0.36 * dt)
				if to.length() < 0.01 or step_time > 3.0:
					_done()
			"hop":
				if s.get("spin", false) or aligned:
					s["n"] -= 1
					var turn := 0.0
					if s.get("spin", false):
						turn = randf_range(0.7, 1.5) * (1.0 if randf() < 0.5 else -1.0)
					var hop := s["high"] * randf_range(0.75, 1.15) as float
					_take_off(_keep_in(global_position + global_basis.z * randf_range(-0.05, 0.07)), hop, 0.10, turn, s["rear"])
					if s["n"] <= 0:
						_done()
					return
			"bow":
				want_bow = step_time < s["time"] and aligned
				want_wag = 1.0
				if step_time > s["time"] + 0.12:
					_done()
			"sniff":
				want_sniff = step_time < s["time"]
				want_wag = 0.3
				want = 0.10 if want_sniff and fmod(step_time, 1.7) > 0.9 else 0.0
				if step_time > s["time"] + 0.3:
					_done()
			"sit":
				want_sit = aligned or sit > 0.0
				want_wag = s.get("glad", 0.35)
				if sit > 0.0:
					yaw = rotation.y
				if step_time > s["time"]:
					want_sit = false
					if sit < 0.05:
						_done()
			"stand":
				want_wag = maxf(want_wag, s.get("glad", 0.5))
				if step_time > s["time"] and aligned:
					_done()
	_travel(dt, want, yaw)


func _done() -> void:
	plan.pop_front()
	step_time = 0.0


func _travel(dt: float, want: float, yaw: float) -> void:
	want *= (1.0 - smoothstep(0.0, 0.4, sit)) * (1.0 - bow)
	crowd_left -= dt
	dodge_left -= dt
	if dodge_left <= 0.0:
		dodge = 0.0
	if want <= 0.05:
		crowded = false
	elif crowd_left <= 0.0:
		crowd_left = 0.08
		var far := 0.40 + speed * 0.16
		var soon := far / maxf(speed, 0.6)
		crowded = _somebody(_ahead(yaw + dodge, far), 0.17) or _meets(_ahead(yaw + dodge, far), soon, 0.20)
		if crowded:                               # round them, not between their legs
			var turn := 1.0 if dodge > 0.0 or dodge == 0.0 and randf() < 0.5 else -1.0
			for a: float in [0.55, -0.55, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3]:
				var at := _ahead(yaw + a * turn, far)
				if (_keep_in(at) - at).length() < 0.06 and not _somebody(at, 0.17) and not _meets(at, soon, 0.20):
					dodge = a * turn
					dodge_left = 0.35
					crowded = false
					break
	room_left -= dt
	if room_left <= 0.0 and folk_near and state != "home" and not _on_top():
		var who := _coming()
		room_left = 0.10
		if who:
			room_left = 0.45
			_make_room(who)
			return
	if dodge != 0.0:
		yaw += dodge
		want = minf(want, 1.5)
	if crowded:
		stuck += dt
		want = 0.0
		if stuck > 0.9 and state == "out":
			stuck = 0.0
			plan = _way(_reach(global_position - global_basis.z * 1.5), 1.2)
	else:
		stuck = maxf(0.0, stuck - dt)
	var diff := wrapf(yaw - rotation.y, -PI, PI)
	var quick := lerpf(4.2, 6.5, clampf(speed / 2.5, 0.0, 1.0))
	var rate := clampf(diff * 7.0, -quick, quick) * (1.0 - sit) * (1.0 - bow) if want > 0.0 or absf(diff) > 0.05 else 0.0
	if speed < 0.15:                              # on the spot only as fast as her paws can follow
		var behind := 0.0
		for p in paws.values():
			behind = maxf(behind, p.off_by(global_transform))
		rate *= clampf(1.6 - behind / 0.07, 0.0, 1.0)
	turning = lerpf(turning, rate, clampf(dt * 11.0, 0.0, 1.0))
	rotation.y += turning * dt
	want *= clampf(cos(diff) * 1.25, 0.12, 1.0) if absf(diff) < 1.1 else 0.0      # first round, then off
	speed = move_toward(speed, want, (5.0 if want > speed else 8.0) * dt)
	var move := global_basis.z * speed * dt
	if state != "home" and folk_near and not _on_top():
		for at: float in [0.13, -0.13]:           # her chest and her rump keep off other people's legs
			var who := _who(global_position + global_basis.z * at + move, 0.16)
			if who:                               # as fast as they walk, when it comes to that
				var off := _flat(global_position + global_basis.z * at - who.global_position).normalized()
				var v: Vector3 = folk[who][1] if who in folk else Vector3.ZERO
				if v.length() > 0.3:              # sideways off their line, not along before them
					var side := Vector3(v.z, 0, -v.x).normalized()
					off = (off * 0.4 + side * (1.0 if off.dot(side) >= 0.0 else -1.0)).normalized()
				move -= off * minf(0.0, move.dot(off))
				var pace: float = folk[who][1].dot(off) if who in folk else 0.0
				move += off * clampf(pace + 0.4, 0.6, 2.2) * dt
	var next := _keep_in(global_position + move)
	global_position = Vector3(next.x, global_position.y, next.z)


func _ahead(yaw: float, far: float) -> Vector3:
	return global_position + Vector3(sin(yaw), 0, cos(yaw)) * far


## Is there somebody at p (people, dogs, the player; Ewonka's place is known)?
func _somebody(p: Vector3, radius: float) -> bool:
	if state == "home":
		return false
	return _who(p, radius) != null


## The height of the ground there matters, not hers: Pingo two steps below her is in the way of a jump.
func _who(p: Vector3, radius: float) -> Node3D:
	var q := PhysicsShapeQueryParameters3D.new()
	var tube := CylinderShape3D.new()
	tube.radius = radius
	tube.height = 1.0
	q.shape = tube
	q.exclude = skip
	q.transform.origin = Vector3(p.x, 0.70 + (HALL_Y if p.z < TOP_Z else 0.25 if p.z < 4.6 else 0.03), p.z)
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 8):
		var who = hit["collider"]
		if who is CharacterBody3D or who is AnimatableBody3D or who is StaticBody3D and not str(who.get_path()).contains("/street/"):
			return who
	return null


func _watch_folk(dt: float) -> void:
	folk_since += dt
	if folk_since < 0.10:
		return
	var since := folk_since
	folk_since = 0.0
	passing = 0
	folk_near = false
	for who in folk.keys():
		if not is_instance_valid(who):
			folk.erase(who)
			continue
		var at: Vector3 = who.global_position
		var v := _flat(at - folk[who][0]) / since
		folk[who] = [at, v if v.length() < 4.0 else Vector3.ZERO]
		if _flat(at - global_position).length() < 2.2:
			folk_near = true
		if not who is CharacterBody3D and CORRIDOR.has_point(Vector2(at.x, at.z)) and who.is_visible_in_tree():
			passing = maxi(passing, 2 if v.length() > 0.15 else 1)


## Will somebody have come to p in `time` seconds?
func _meets(p: Vector3, time: float, radius: float) -> bool:
	for who in folk:
		if not is_instance_valid(who) or folk[who][1] == Vector3.ZERO:
			continue
		var there: Vector3 = who.global_position
		if _flat(there - p).length() < 4.0 and who.is_visible_in_tree() and _flat(there + folk[who][1] * time - p).length() < radius + 0.20:
			return true
	return false


## Is the whole way of a jump free, now and when she gets there?
func _clear(a: Vector3, b: Vector3, radius := 0.24) -> bool:
	for i in [1, 2, 3, 4]:
		var p := a.lerp(b, i / 4.0)
		if _somebody(p, radius) or _meets(p, 0.15 + 0.14 * i, radius) or i == 4 and _meets(p, 1.1, radius):
			return false
	return true


## Which side of the steps is free, for a jump down or up? NAN: none.
func _lane(sides: Array) -> float:
	for x: float in sides:
		if sides == DOWN and _clear(Vector3(-0.33, 0, 3.62), Vector3(x, 0, 5.0)):
			return x
		if sides == UP and not _somebody(Vector3(x, 0, 4.92), 0.24) and _clear(Vector3(x, 0, 4.92), Vector3(x, 0, 4.20)) \
				and _clear(Vector3(x, 0, 4.20), Vector3(-0.42, 0, 3.55)):
			return x
	return NAN


## Somebody stands where she wants to go: she passes beside them, or it was only an idea.
func _taken(s: Dictionary, passing: bool) -> bool:
	if crowd_left > 0.0 or not _somebody(s["to"], 0.34):
		return false
	if not passing or s.has("moved"):
		return not passing
	s["moved"] = true
	var way := _flat(s["to"] - global_position).normalized()
	for off: float in [0.6, -0.6]:
		var at := _reach(s["to"] + Vector3(way.z, 0, -way.x) * off)
		if not _somebody(at, 0.2):
			s["to"] = at
			break
	return false


## Who is about to walk into her, or stands on her toes?
func _coming() -> Node3D:
	var mine := global_basis.z * speed
	for who in folk:
		if not is_instance_valid(who) or not who.is_visible_in_tree():
			continue
		var there := _flat(who.global_position - global_position)
		if there.length() > 2.2 or absf(who.global_position.y - global_position.y) > 0.6 and not who is CharacterBody3D:
			continue
		if there.length() < 0.42 and speed < 0.3:
			return who
		if folk[who][1].length() > 0.2:
			for time: float in [0.25, 0.5, 0.75, 1.0]:
				if (there + (folk[who][1] - mine) * time).length() < 0.42:
					return who
	return null


## Out of the way of `who`: to where they will not be, rather straight on than back.
func _make_room(who: Node3D) -> void:
	var v: Vector3 = folk[who][1]
	if v.length() > 0.3:                          # one jump to the side
		var side := Vector3(v.z, 0, -v.x).normalized() * 0.55
		if side.dot(global_position - who.global_position) < 0.0:
			side = -side
		for to: Vector3 in [global_position + side, global_position - side]:
			if _flat(_reach(to) - to).length() < 0.08 and _clear(global_position, to, 0.20):
				_take_off(to, 0.07, 0.04, 0.0, 0.0, true)
				plan = [{"do": "stand", "time": 0.6, "face": who}]
				dodge = 0.0
				step_time = 0.0
				return
	var best := Vector3.INF
	var most := -INF
	for i in 16:
		var turn := wrapf(i * TAU / 16.0, -PI, PI)
		var at := _reach(_ahead(rotation.y + turn, 1.3))
		var room := 1.6
		for time: float in [0.0, 0.3, 0.6, 0.9, 1.2, 1.5]:
			var there: Vector3 = who.global_position + folk[who][1] * time
			room = minf(room, _flat(global_position.lerp(at, minf(time / 0.75, 1.0)) - there).length())
		room -= 0.10 * absf(turn)
		if room > most and not _somebody(at, 0.25):
			most = room
			best = at
	if best != Vector3.INF:
		plan = _way(best, 2.4)
		dodge = 0.0
		step_time = 0.0


# ---------------------------------------------------------------- jumps
## From where she stands to `to`, `apex` metres above the higher end. She bends her legs for `crouch` seconds first.
func _take_off(to: Vector3, apex: float, crouch: float, turn: float, rear := 0.0, sideways := false) -> void:
	var a := global_position
	var way := _flat(to - a)
	var yaw := atan2(way.x, way.z) if way.length() > 0.3 and not sideways else rotation.y + turn
	var b := Vector3(to.x, 0, to.z)
	var there := Transform3D(Basis(Vector3.UP, yaw), Vector3(b.x, a.y, b.z))
	var fore := (_ground(there * paws["FL"].side, 0.8) + _ground(there * paws["FR"].side, 0.8)) / 2.0
	var hind := (_ground(there * paws["HL"].side, 0.8) + _ground(there * paws["HR"].side, 0.8)) / 2.0
	b.y = (fore + hind) / 2.0
	var top := maxf(a.y, b.y) + apex
	var up := sqrt(2.0 * G * (top - a.y))
	jump = {"a": a, "b": b, "up": up, "T": up / G + sqrt(2.0 * (top - b.y) / G), "t": -crouch, "crouch": crouch, "yaw0": rotation.y,
			"yaw1": rotation.y + wrapf(yaw - rotation.y, -PI, PI) if way.length() > 0.3 and not sideways else yaw, "rear": rear, "apex": top - a.y,
			"far": way.length(), "sideways": sideways, "slope": atan2(fore - hind, FORE_Z - HIND_Z)}


func _fly(dt: float) -> void:
	var j := jump
	j["t"] += dt
	var at: float = j["t"]
	var far: float = j["far"]
	if at < 0.0:                                  # down on her haunches
		var k := smoothstep(0.0, 1.0, 1.0 + at / j["crouch"])
		dip = maxf(dip, 0.050 * k * clampf(j["apex"] / 0.18, 0.5, 1.2))
		air_pitch = lerpf(air_pitch, -0.10 - 0.25 * j["rear"], k * 0.4)
		if speed > 0.3:
			var on := _keep_in(global_position + global_basis.z * speed * dt)
			global_position = Vector3(on.x, global_position.y, on.z)
			j["a"] = global_position
		return
	var T: float = j["T"]
	var u := clampf(at / T, 0.0, 1.0)
	var a: Vector3 = j["a"]
	var b: Vector3 = j["b"]
	global_position = Vector3(lerpf(a.x, b.x, u), a.y + j["up"] * at - 0.5 * G * at * at, lerpf(a.z, b.z, u))
	rotation.y = lerpf(j["yaw0"], j["yaw1"], smoothstep(0.0, 1.0, u))
	speed = far / T
	dip = lerpf(dip, 0.0, clampf(dt * 22.0, 0.0, 1.0))
	slope = lerpf(slope, j["slope"] * smoothstep(0.5, 1.0, u), clampf(dt * 14.0, 0.0, 1.0))
	# nose up on the way up, down on the way down; a hop at somebody lifts the forepaws high
	var vy: float = j["up"] - G * at
	var steep := atan2(vy, maxf(speed, 1.6)) * 0.55
	air_pitch = lerpf(air_pitch, -steep * (1.0 - smoothstep(0.85, 1.0, u)) - j["rear"] * sin(PI * minf(u * 1.15, 1.0)), clampf(dt * 20.0, 0.0, 1.0))
	air = minf(1.0, air + dt / 0.06)
	var fold := clampf(j["apex"] / 0.20, 0.30, 1.0)
	var go := clampf(speed / 1.5, 0.0, 1.0)
	var ground: float = b.y - global_position.y
	var land := smoothstep(0.62, 0.98, u)
	for k: String in paws:
		var neutral: Vector3 = paws[k].side
		var p := neutral
		if k[0] == "F":
			p += Vector3(0, 0.05 + 0.105 * fold, 0.020 + 0.045 * go) * sin(PI * minf(u * 1.2, 1.0))
			p += Vector3(0, 0.03, 0.06 * go) * sin(PI * clampf(u * 2.0 - 0.9, 0.0, 1.0))
		else:
			var kick := 1.0 - smoothstep(0.15, 0.55, u)
			p += Vector3(0, 0.02 + 0.10 * fold * (1.0 - kick), -0.085 * go * kick + 0.075 * fold * (1.0 - kick))
		var hang := Transform3D(Basis(Vector3.RIGHT, air_pitch), Vector3(0, body_height, 0)) * (p - Vector3(0, body_height, 0))
		var touch := Vector3(neutral.x, maxf(ground, -0.35), neutral.z)
		air_paws[k] = hang.lerp(touch, land)
	if u >= 1.0:
		global_position = b
		jump = {}
		_put_paws()
		dip = clampf(0.030 + 0.012 * absf(vy), 0.03, 0.075)
		phase = 0.30
		speed = minf(speed, TOP_SPEED) if far > 0.3 and not j["sideways"] else 0.0
		feet.global_position = b
		feet.step(5.0)


# ---------------------------------------------------------------- the paws
func _ground(p: Vector3, high := 0.55) -> float:
	if state == "home" and _flat(p - hall_spot).length() < 0.6:
		return hall_spot.y
	if allowed and p.z < HALL_Z:                   # the hall has no floor to stand on, only one to see
		return HALL_Y
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, global_position.y + high, p.z), Vector3(p.x, global_position.y - 1.2, p.z), 1)
	q.exclude = not_floor
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else global_position.y


func _put_paws() -> void:
	for p in paws.values():
		p.put(global_transform)
	last_y = global_position.y + body.position.y      # no jolt for the ears


func _step(dt: float) -> void:
	trot = move_toward(trot, 1.0 if speed > TROT_FROM + (0.0 if trot > 0.5 else 0.10) else 0.0, dt / 0.25)
	run = move_toward(run, 1.0 if speed > RUN_FROM + (0.0 if run > 0.5 else 0.15) else 0.0, dt / 0.22)
	sit = move_toward(sit, 1.0 if want_sit and speed < 0.05 else 0.0, dt / (0.60 if want_sit else 0.35))
	bow = move_toward(bow, 1.0 if want_bow and speed < 0.3 else 0.0, dt / (0.22 if want_bow else 0.16))
	sniff = move_toward(sniff, 1.0 if want_sniff else 0.0, dt / 0.40)
	if not jump.is_empty() and jump["t"] >= 0.0:
		return
	var stride := lerpf(WALK_STRIDE, TROT_STRIDE, trot) * lerpf(0.78, 1.08, clampf(speed / lerpf(0.6, 1.6, trot), 0.0, 1.0))
	stride = lerpf(stride, RUN_STRIDE * lerpf(0.85, 1.08, clampf((speed - 1.6) / 1.5, 0.0, 1.0)), run)
	paws["FL"].start = lerpf(lerpf(0.25, 0.5, trot), 0.46, run)      # trot: diagonal pairs; gallop: hind paws, then forepaws
	paws["FR"].start = lerpf(lerpf(0.75, 1.0, trot), 0.58, run)
	paws["HR"].start = lerpf(0.5, 0.11, run)
	var tuck := sit * sit
	for k: String in ["HL", "HR"]:
		var s := 1.0 if k == "HL" else -1.0
		paws[k].side = Vector3(s * (SIDE_X + 0.032 * tuck), 0, lerpf(HIND_Z, SIT_Z, tuck))
	for k: String in ["FL", "FR"]:
		paws[k].side = Vector3((1.0 if k == "FL" else -1.0) * (SIDE_X + 0.012 * bow), 0, FORE_Z + 0.075 * bow)
	if speed > 0.05:
		phase = fposmod(phase + speed * dt / stride, 1.0)
		for k: String in paws:
			paws[k].duty = lerpf(lerpf(0.62, 0.46, trot), 0.24, run)
			paws[k].lift = lerpf(0.035, 0.055, maxf(trot, run))
			if paws[k].walk(global_transform, global_basis.z, stride, phase) and k[0] == "F":
				feet.global_position = paws[k].place
				feet.step()
	else:                                          # one diagonal pair at a time
		var pair_up := -1
		for k: String in paws:
			if paws[k].swing < 1.0:
				pair_up = 0 if k in ["FL", "HR"] else 1
		for k: String in ["FL", "HR", "FR", "HL"]:
			var pair := 0 if k in ["FL", "HR"] else 1
			if paws[k].stand(global_transform, dt, pair_up in [-1, pair], 0.030):
				pair_up = pair
	# she stands on her paws: the height and the slope come from where they are planted
	var front: float = (paws["FL"].plant.y + paws["FR"].plant.y) / 2.0
	var hind: float = (paws["HL"].plant.y + paws["HR"].plant.y) / 2.0
	var k := clampf(dt * 11.0, 0.0, 1.0)
	if state != "home":
		global_position.y = lerpf(global_position.y, (front + hind) / 2.0, k)
	slope = lerpf(slope, atan2(front - hind, FORE_Z - HIND_Z), k)


# ---------------------------------------------------------------- the pose
func _animate(dt: float) -> void:
	var go := clampf(speed / 0.6, 0.0, 1.0) * (1.0 - air)
	var beat := phase * TAU
	var s := smoothstep(0.0, 1.0, sit)
	var b := smoothstep(0.0, 1.0, bow)
	var low := smoothstep(0.0, 1.0, sniff)
	var gallop := run * sin(beat + 0.4) * go
	var panting := 7.0 if excited or energy < 0.4 and state == "out" else 2.4

	# trunk: folds and stretches in the gallop, sits, bows
	var pitch := -slope * (1.0 - s) - 0.62 * s + 0.40 * b + 0.16 * low - 0.11 * gallop + 0.012 * sin(2.0 * beat) * go * (1.0 - run) + air_pitch
	var shoulder: Vector3 = rest["ForeL"] - rest["Body"]
	var hold := Vector2(shoulder.y, shoulder.z)
	var turned := Vector2(hold.x * cos(pitch) - hold.y * sin(pitch), hold.x * sin(pitch) + hold.y * cos(pitch))
	var down := dip + 0.010 * go + 0.016 * run * go + 0.050 * low + 0.030 * b
	var y := body_height - down + 0.0025 * sin(t * panting) + lerpf(0.005, 0.010, trot) * cos((2.0 if run < 0.5 else 1.0) * beat - 1.1 * run) * go * (1.0 + 0.9 * run)
	# sitting, the shoulders stay over the forepaws and the rump goes down
	var place := Vector3(0.006 * sin(beat) * go * (1.0 - trot), y + (hold.x - turned.x) * s, (hold.y - turned.y) * s + 0.020 * s - 0.025 * b)
	body.position = place
	body.rotation = Vector3(pitch, -clampf(turning * 0.05, -0.20, 0.20) * go, -clampf(turning * speed * 0.018, -0.22, 0.22) + 0.03 * sin(beat) * go * (1.0 - trot))
	rump.rotation = Vector3(0.24 * gallop - 0.30 * maxf(0.0, -air_pitch) * air - 0.10 * s, clampf(turning * 0.09, -0.32, 0.32), 0.0)

	_look(dt, pitch, go, s, b, low, beat)

	# tail
	var gladness := maxf(want_wag, 0.95 * b)
	wag = lerpf(wag, gladness, clampf(dt * 3.0, 0.0, 1.0))
	wag_phase += dt * lerpf(2.6, 13.5, wag)
	tail.rotation.z = lerpf(0.10, 0.62, wag) * sin(wag_phase) * (1.0 - 0.5 * run * go)
	tail.rotation.x = lerpf(0.10, -0.18, wag) + 0.75 * s - 0.55 * run * go - 0.45 * b - pitch * 0.5 * (1.0 - s) + 0.35 * low

	# ears are thrown about by what the head does
	if dt > 0.0:
		var vy := (global_position.y + body.position.y - last_y) / dt
		var push := clampf((vy - last_vy) / dt, -30.0, 45.0)
		last_vy = lerpf(last_vy, vy, 0.6)
		last_y = global_position.y + body.position.y
		ear_speed += (-190.0 * ear - 13.0 * ear_speed - 9.5 * push) * dt
		ear = clampf(ear + ear_speed * dt, -0.55, 0.95)
		var wind := global_basis.inverse() * Vector3(0, -vy, 0) * 0.007 + Vector3(0, 0, -speed * 0.0045)
		drift = drift.lerp(wind.limit_length(0.018), clampf(dt * 9.0, 0.0, 1.0))
		coat.set_shader_parameter("drift", drift)
	for i in ears.size():
		var side := 1.0 if i == 0 else -1.0
		var perk := 0.12 if excited or b > 0.3 else 0.0
		ears[i].rotation = Vector3(-0.25 * run * go, 0.0, side * (0.06 * sin(t * 1.7 + i) + perk + ear + 0.10 * sin(2.0 * beat + 0.8 + i) * go))


## Turns the head to the player (or `look_target`), to Ewonka or to nothing in particular.
func _look(dt: float, pitch: float, go: float, s: float, b: float, low: float, beat: float) -> void:
	var want_yaw := 0.0
	var want_pitch := 0.0
	var target := look_target
	if target == null and state != "home" and not plan.is_empty() and plan[0].get("face") is Node3D:
		target = plan[0]["face"]
	if target == null and (state == "home" or go < 0.5):
		target = get_viewport().get_camera_3d()
	var seen := false
	if target and is_instance_valid(target):
		var there := target.global_position + (Vector3(0, 1.45, 0) if target == ewonka else Vector3.ZERO)
		var local := to_local(there) - Vector3(0, head_height, 0)
		if local.z > -0.2 and local.length() < 8.0:
			seen = true
			want_yaw = clampf(atan2(local.x, local.z), -1.0, 1.0)
			want_pitch = clampf(-atan2(local.y, Vector2(local.x, local.z).length()), -0.75, 0.3)
	if not seen:
		glance_left -= dt
		if glance_left <= 0.0:
			glance_left = randf_range(0.8, 2.6)
			glance = Vector2(randf_range(-0.8, 0.8), randf_range(-0.15, 0.15)) if randf() < 0.7 else Vector2.ZERO
		want_yaw = glance.x * (1.0 - 0.7 * run)
		want_pitch = glance.y
	next_tilt -= dt
	if next_tilt <= 0.0:
		tilt_target = 0.0 if tilt_target != 0.0 else randf_range(-0.35, 0.35)
		next_tilt = randf_range(1.5, 4.0)
	tilt = lerpf(tilt, tilt_target * (1.0 - go) * (1.0 - low), clampf(dt * 4.0, 0.0, 1.0))
	want_yaw = want_yaw * (1.0 - low) + 0.30 * low * sin(t * 1.9) + clampf(turning * 0.10, -0.4, 0.4) * go
	want_pitch += 0.06 * sin(t * 9.0) if excited else 0.0
	var follow := clampf(dt * 6.0, 0.0, 1.0)
	var stoop := lerpf(0.10 * go + 0.18 * run * go - 0.10 * s, 1.18, low) + 0.05 * sin(t * 5.0) * low
	neck.rotation = Vector3(lerpf(neck.rotation.x, stoop - pitch * 0.65, clampf(dt * 10.0, 0.0, 1.0)), 0, 0)
	head.rotation.y = lerp_angle(head.rotation.y, want_yaw, follow)
	head.rotation.x = lerpf(head.rotation.x, lerpf(want_pitch, 0.85, low) - pitch - neck.rotation.x + 0.03 * sin(2.0 * beat + 1.0) * go, clampf(dt * 9.0, 0.0, 1.0))
	head.rotation.z = tilt


func pose() -> void:
	for n: Node3D in bones:
		skeleton.set_bone_pose_position(bones[n], n.position)
		skeleton.set_bone_pose_rotation(bones[n], n.quaternion)
	var trunk := body.transform
	var rear := trunk * rump.transform
	var inv := global_transform.affine_inverse()
	var go := clampf(speed / 0.6, 0.0, 1.0) * (1.0 - air)
	var s := smoothstep(0.0, 1.0, sit)
	for k: String in paws:
		var side := "L" if k[1] == "L" else "R"
		var p: Vector3 = inv * paws[k].place
		var up: float = paws[k].swing
		var late: float = smoothstep(0.55, 1.0, paws[k].stance) * go
		if k[0] == "F":
			var fold := 0.40 * late
			if up < 1.0:
				fold = (lerpf(0.40, -0.10, smoothstep(0.45, 1.0, up)) + 0.80 * sin(PI * minf(up * 1.25, 1.0))) * maxf(go, 0.4)
			if air > 0.0:
				p = p.lerp(air_paws.get(k, p), air)
				fold = lerpf(fold, clampf((p.y - trunk.origin.y + body_height) / 0.13, -0.1, 1.0) * 1.15, air)
			var wrist := _spin(Vector2(0.066, -0.025), fold)
			var root: Vector3 = trunk * (rest["Fore" + side] - rest["Body"])
			var slide := clampf((p.z + wrist.y - root.z) * 0.30, -0.030, 0.034)      # the shoulder blade
			_leg("Body", trunk, ["Fore" + side, "Arm" + side, "Paw" + side], p + Vector3(0, wrist.x, wrist.y), slide, fold, -1.0, 0.0)
		else:
			var flat := -1.12 * s
			var push := lerpf(0.28, 0.40, trot) * late
			if up < 1.0:
				push = lerpf(0.34, -0.12, smoothstep(0.4, 1.0, up)) * maxf(go, 0.3) + 0.35 * sin(PI * up)
			if air > 0.0:
				p = p.lerp(air_paws.get(k, p), air)
				push = lerpf(push, clampf((-p.z + HIND_Z) * 6.0, 0.0, 0.7) + 0.2, air)
			var hock := _spin(Vector2(0.107, -0.028), flat + push)
			_leg("Rump", rear, ["Thigh" + side, "Shank" + side, "Foot" + side], p + Vector3(0, hock.x, hock.y), 0.0, flat + push, 1.0,
					0.26 * s * (1.0 if side == "L" else -1.0))


static func _spin(v: Vector2, a: float) -> Vector2:              # (y, z) about X
	return Vector2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a))


## Two bones from the trunk to `joint`, the wrist or the hock above the paw, in the space of the model (after pingo.gd).
## The leg bends in its own plane, which leans sideways to reach the paw and is turned out by `splay`; `slide` moves
## the shoulder, `paw` is the pitch of the paw, `knee` = +1 bends forwards.
func _leg(parent: String, trunk: Transform3D, names: Array, joint: Vector3, slide: float, paw: float, knee: float, splay: float) -> void:
	var root: Vector3 = trunk * (rest[names[0]] - rest[parent]) + Vector3(0, 0, slide)
	skeleton.set_bone_pose_position(bone[names[0]], trunk.affine_inverse() * root)
	var way := joint - root
	var upright := 1.0 - smoothstep(0.0, 0.6, sit) if parent == "Rump" else 1.0       # a folded leg does not lean
	var lean := clampf(atan2(way.x, -way.y), -0.6, 0.6) * upright if way.y < -0.02 else 0.0
	var to := Vector2(lerpf(way.y, -Vector2(way.x, way.y).length(), upright) if way.y < 0.0 else way.y, way.z)
	var d1: Vector3 = rest[names[1]] - rest[names[0]]
	var d2: Vector3 = rest[names[2]] - rest[names[1]]
	var v1 := Vector2(d1.y, d1.z)
	var v2 := Vector2(d2.y, d2.z)
	var a := v1.length()
	var b := v2.length()
	var d := clampf(to.length(), absf(a - b) + 0.004, a + b - 0.001)
	var dir := to.normalized()
	var c := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var across := Vector2(-dir.y, dir.x)
	if across.y * knee < 0.0:
		across = -across
	var bend := dir * a * c + across * a * sqrt(1.0 - c * c)
	var g1 := bend.angle() - v1.angle()
	var g2 := (dir * d - bend).angle() - v2.angle()
	var plane := Basis(Vector3.UP, splay) * Basis(Vector3.BACK, lean)
	_turn(names[0], trunk.basis.inverse() * plane * Basis(Vector3.RIGHT, g1))
	_turn(names[1], Basis(Vector3.RIGHT, g2 - g1))
	_turn(names[2], Basis(Vector3.RIGHT, -g2) * plane.inverse() * Basis(Vector3.RIGHT, paw))


func _turn(n: String, turned: Basis) -> void:
	skeleton.set_bone_pose_rotation(bone[n], turned.get_rotation_quaternion())
