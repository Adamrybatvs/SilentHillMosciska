## First-person walker: WASD / arrows, Shift to run, Space to jump, mouse to look,
## F to toggle flying (noclip), Esc to free the mouse, 1-9/0 or Tab to jump between the render viewpoints.
extends CharacterBody3D

const Perimeter = preload("res://atmosphere/perimeter.gd")
const WALK := 1.6
const RUN := 4.5
const FOOTSTEP_GAIN_DB := -6.0206  # 50% linear gain
const FLY := 8.0
const JUMP := 4.2
const EYE := 1.65
const SENS := 0.0025

var plank: Node3D
var cam: Camera3D
var flying := false
var viewpoints: Array = []
var current_view := -1
var view_names: Dictionary = {}
var inspecting := false
const SHORTCUTS := {KEY_HOME: "CamTrasa01", KEY_U: "CamSklep26", KEY_Y: "CamSklep13", KEY_R: "CamSklep01", KEY_P: "CamPrzystanek1", KEY_Z: "CamZjazd1", KEY_B: "CamBrama1", KEY_M: "CamMosciska", KEY_E: "CamWschod1", KEY_G: "CamNr12_1", KEY_H: "CamKamienny1", KEY_L: "CamWiata10", KEY_J: "CamWiata1"}
var krzychu: Node3D
# knocked down (a spider's attack): the view falls sideways to the ground, stays there, gets up
var stunned := 0.0
var down_t := -1.0                 # seconds since the fall began, -1 = standing
var down_len := 0.0                # seconds on the ground
var down_side := 1.0
const DOWN_FALL := 0.45
const DOWN_RISE := 1.1
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var feet: Footsteps                # footsteps by surface (audio/footsteps.gd)
var was_on_floor := true
var fall_speed := 0.0


func _ready() -> void:
	floor_max_angle = deg_to_rad(60.0)
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.8
	shape.shape = cap
	shape.position.y = 0.9
	add_child(shape)
	cam = Camera3D.new()
	cam.position.y = EYE
	cam.fov = 70.0
	cam.near = 0.05
	cam.far = 900.0
	add_child(cam)
	cam.make_current()
	plank = preload("res://night_plank.gd").new()
	cam.add_child(plank)
	feet = Footsteps.new()
	feet.name = "Feet"
	feet.position = Vector3(0, 0.05, 0)
	feet.exclude = [get_rid()]
	feet.unit_size = 3.0
	feet.gain_db = FOOTSTEP_GAIN_DB
	add_child(feet)
	if not Array(OS.get_cmdline_user_args()).any(func(arg): return arg.begins_with("--shots=")):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func show_view() -> void:
	var view: Dictionary = viewpoints[current_view]
	place(view["position"], view["forward"])
	if view["gate_fov"] > 0.0:
		inspecting = true
		cam.keep_aspect = Camera3D.KEEP_WIDTH
		cam.fov = view["gate_fov"]


func end_inspection() -> void:
	inspecting = false
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.fov = 70.0


func place(pos: Vector3, forward: Vector3) -> void:
	end_inspection()
	_stand_up_now()
	global_position = Perimeter.confine(pos - Vector3(0, EYE, 0))
	velocity = Vector3.ZERO
	var flat := Vector3(forward.x, 0, forward.z).normalized()
	rotation.y = atan2(-flat.x, -flat.z)
	cam.rotation.x = asin(clamp(forward.normalized().y, -1.0, 1.0))


func jump_to_view(view_name: String) -> void:
	if view_names.has(view_name):
		current_view = view_names[view_name]
		show_view()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotation.y -= e.relative.x * SENS
		cam.rotation.x = clamp(cam.rotation.x - e.relative.y * SENS, -1.5, 1.5)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			plank.swing()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_F:
				end_inspection()
				flying = not flying
				$CollisionShape3D.disabled = flying
			KEY_K:
				if is_instance_valid(krzychu):
					# in front of him if that is clear, else to the +Z, behind or to a side
					var chest := krzychu.global_position + Vector3.UP * 1.2
					for a in [krzychu.rotation.y, 0.0, krzychu.rotation.y + PI, krzychu.rotation.y + PI / 2, krzychu.rotation.y - PI / 2]:
						var f := Vector3(sin(a), 0, cos(a))
						var q := PhysicsRayQueryParameters3D.create(chest, chest + f * 3.2)
						q.exclude = [get_rid()]
						if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
							place(krzychu.global_position + f * 2.68 + Vector3.UP * 1.71, Vector3(-f.x, -.19, -f.z))
							break
			KEY_HOME, KEY_M, KEY_E, KEY_G, KEY_H, KEY_J, KEY_L, KEY_B, KEY_Z, KEY_P, KEY_R, KEY_Y, KEY_U:
				jump_to_view(SHORTCUTS[e.keycode])
			KEY_TAB:
				if viewpoints.size() > 0:
					current_view = (current_view + (viewpoints.size() - 1 if e.shift_pressed else 1)) % viewpoints.size()
					show_view()
			_:
				var i: int = 9 if e.keycode == KEY_0 else e.keycode - KEY_1
				if i >= 0 and i < viewpoints.size() and (e.keycode == KEY_0 or i < 9):
					current_view = i
					place(viewpoints[i]["position"], viewpoints[i]["forward"])


## Knocks the player to the ground for `seconds`; no walking until they are back up.
func knock_down(seconds: float) -> void:
	down_t = 0.0
	down_len = seconds
	down_side = 1.0 if randf() < 0.5 else -1.0
	stunned = DOWN_FALL + seconds + DOWN_RISE


## Starts the game lying on the ground: `lying` seconds down, then the slow get-up of knock_down.
func wake_up(lying: float) -> void:
	knock_down(lying)
	down_t = DOWN_FALL                                               # already down, no fall
	stunned = lying + DOWN_RISE


func _stand_up_now() -> void:
	down_t = -1.0
	stunned = 0.0
	if cam:
		cam.position = Vector3(0, EYE, 0)
		cam.rotation.z = 0.0


func _process(dt: float) -> void:
	if down_t < 0.0:
		return
	down_t += dt
	var a := smoothstep(0.0, DOWN_FALL, down_t) * (1.0 - smoothstep(DOWN_FALL + down_len, DOWN_FALL + down_len + DOWN_RISE, down_t))
	a = pow(a, 0.7) if down_t < DOWN_FALL else a                     # drops fast, gets up slowly
	cam.position = Vector3(0.35 * down_side * a, lerpf(EYE, 0.28, a), 0.15 * a)
	cam.rotation.z = 1.2 * down_side * a                              # lying on one side
	if down_t > DOWN_FALL + down_len + DOWN_RISE:
		_stand_up_now()


func _physics_process(dt: float) -> void:
	_move_player(dt)
	# Keep sliding along the edge, including while flying or getting up.
	var bounded := Perimeter.confine(global_position)
	if flying:
		bounded.y = clampf(bounded.y, -0.5, 18.0)
	if bounded != global_position:
		global_position = bounded


func _move_player(dt: float) -> void:
	if stunned > 0.0:
		stunned -= dt
		velocity.x = 0.0
		velocity.z = 0.0
		if not flying:
			velocity.y = velocity.y - gravity * dt if not is_on_floor() else 0.0
			move_and_slide()
		return
	var inp := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if Input.is_physical_key_pressed(KEY_A): inp.x -= 1
	if Input.is_physical_key_pressed(KEY_D): inp.x += 1
	if Input.is_physical_key_pressed(KEY_W): inp.y -= 1
	if Input.is_physical_key_pressed(KEY_S): inp.y += 1
	if inspecting:
		if inp.is_zero_approx() and not Input.is_physical_key_pressed(KEY_SPACE) and not Input.is_physical_key_pressed(KEY_CTRL):
			return
		end_inspection()
	inp = inp.limit_length(1.0)
	var run := Input.is_physical_key_pressed(KEY_SHIFT)
	if flying:
		var dir := (cam.global_basis * Vector3(inp.x, 0, inp.y))
		if Input.is_physical_key_pressed(KEY_SPACE): dir.y += 1
		if Input.is_physical_key_pressed(KEY_CTRL): dir.y -= 1
		global_position += dir * FLY * (3.0 if run else 1.0) * dt
		velocity = Vector3.ZERO
		return
	var speed := RUN if run else WALK
	var before := global_position
	var dir := global_basis * Vector3(inp.x, 0, inp.y)
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if is_on_floor():
		if Input.is_physical_key_pressed(KEY_SPACE):
			velocity.y = JUMP
	else:
		velocity.y -= gravity * dt
	if not is_on_floor():
		fall_speed = maxf(fall_speed, -velocity.y)
	move_and_slide()
	_footsteps(before, run, inp)
	if global_position.y < -20:
		global_position = Vector3(0, 0.5, 7.0)



## Steps every half stride while walking on the ground; a heavier step on landing.
func _footsteps(before: Vector3, run: bool, inp: Vector2) -> void:
	var on_floor := is_on_floor()
	if on_floor and not was_on_floor and fall_speed > 2.5:
		feet.step(clampf(fall_speed - 4.0, 0.0, 5.0))
		feet.reset()
	if on_floor:
		fall_speed = 0.0
	was_on_floor = on_floor
	if not on_floor or inp.is_zero_approx():
		feet.reset()
		return
	feet.stride = 2.8 if run else 1.5
	feet.gain_db = FOOTSTEP_GAIN_DB + (2.0 if run else -1.0)
	var moved := global_position - before
	moved.y = 0.0
	feet.walked(moved.length())
