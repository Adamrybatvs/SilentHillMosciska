## First-person walker: WASD / arrows, Shift to run, Space to jump, mouse to look,
## F to toggle flying (noclip), Esc to free the mouse, E (input action "interact") to use the
## Interactable in front (pick up, read, ...), Tab to look into the bag (ui/bag/bag.gd). Talking to a character on E is handled by that
## character's own _input, which runs first. There are no keys that jump to the render
## viewpoints; those are reached only by command-line arguments (main.gd) and story scripts.
extends CharacterBody3D

const Perimeter = preload("res://atmosphere/perimeter.gd")
const WALK := 1.6
const RUN := 4.5
const FOOTSTEP_GAIN_DB := -6.0206  # 50% linear gain
const FLY := 8.0
const JUMP := 4.2
const EYE := 1.65
const SENS := 0.0025
const RADIUS := 0.28
const STEP := 0.30                 # m, the highest kerb or stair the player walks up without jumping
const STEP_ROLL := 0.10            # m, what the round foot of the capsule climbs by itself (50 degrees at RADIUS)
const STEP_EASE := 12.0            # 1/s, how fast the view catches up after a step

var plank: Node3D
var cam: Camera3D
var flying := false
var viewpoints: Array = []
var current_view := -1
var view_names: Dictionary = {}
var inspecting := false
var inventory: Array[String] = []    # names of the things picked up with E; the bag shows them (ui/bag/bag.gd)
var bag: CanvasLayer
var focus: Interactable              # the thing E would use now, or null
var use_hint: Label
# knocked down (a spider's attack): the view falls sideways to the ground, stays there, gets up
var stunned := 0.0
var down_t := -1.0                 # seconds since the fall began, -1 = standing
var down_len := 0.0                # seconds on the ground
var down_side := 1.0
const DOWN_FALL := 0.45
const DOWN_RISE := 1.1
var rise_time := DOWN_RISE
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var feet: Footsteps                # footsteps by surface (audio/footsteps.gd)
var was_on_floor := true
var fall_speed := 0.0
var fall_respawn_position := Vector3(0.0, 0.5, 7.0)
var recover_to_last_safe_position := false
var last_safe_position := Vector3.ZERO
var step_lag := 0.0                # m the view is still below the eye height after a step up


func _ready() -> void:
	floor_max_angle = deg_to_rad(60.0)
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new()
	cap.radius = RADIUS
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
	var hint_layer := CanvasLayer.new()           # "[E]  ..." prompt, same look as the characters' one
	add_child(hint_layer)
	use_hint = Label.new()
	use_hint.add_theme_font_size_override("font_size", 22)
	use_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	use_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	use_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	use_hint.offset_top = -120
	use_hint.visible = false
	hint_layer.add_child(use_hint)
	bag = preload("res://ui/bag/bag.gd").new()
	add_child(bag)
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
	last_safe_position = global_position
	velocity = Vector3.ZERO
	var flat := Vector3(forward.x, 0, forward.z).normalized()
	rotation.y = atan2(-flat.x, -flat.z)
	cam.rotation = Vector3(asin(clamp(forward.normalized().y, -1.0, 1.0)), 0.0, 0.0)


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
	elif e.is_action_pressed("interact"):
		if is_instance_valid(focus) and stunned <= 0.0:
			get_viewport().set_input_as_handled()
			focus.interact(self)
			focus = null
			use_hint.visible = false
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_F:
				end_inspection()
				flying = not flying
				$CollisionShape3D.disabled = flying



## Knocks the player to the ground for `seconds`; no walking until they are back up.
func knock_down(seconds: float) -> void:
	rise_time = DOWN_RISE
	down_t = 0.0
	down_len = seconds
	down_side = 1.0 if randf() < 0.5 else -1.0
	stunned = DOWN_FALL + seconds + DOWN_RISE


## Starts the game lying on the ground: `lying` seconds down, then the slow get-up of knock_down.
func wake_up(lying: float, rise := DOWN_RISE) -> void:
	knock_down(lying)
	rise_time = rise
	if rise > DOWN_RISE:
		down_side = 1.0
	down_t = DOWN_FALL                                               # already down, no fall
	stunned = lying + rise_time


func _stand_up_now() -> void:
	down_t = -1.0
	stunned = 0.0
	step_lag = 0.0
	if cam:
		cam.position = Vector3(0, EYE, 0)
		cam.rotation.y = 0.0
		cam.rotation.z = 0.0


func _process(dt: float) -> void:
	_update_focus()
	if down_t < 0.0:
		if step_lag > 0.0:
			step_lag = step_lag * exp(-STEP_EASE * dt) if step_lag > 0.001 else 0.0
			cam.position.y = EYE - step_lag
		return
	down_t += dt
	var rising := down_t - DOWN_FALL - down_len
	var a := smoothstep(0.0, DOWN_FALL, down_t) * (1.0 - smoothstep(0.0, rise_time, rising))
	if rise_time > DOWN_RISE:
		# Prop up on one elbow, hesitate, then push off the ground.
		var t := rising / rise_time
		a = 1.0 - 0.43 * smoothstep(0.0, 0.4, t) - 0.57 * smoothstep(0.52, 1.0, t)
	a = pow(a, 0.7) if down_t < DOWN_FALL else a                     # drops fast, gets up slowly
	cam.position = Vector3(0.35 * down_side * a, lerpf(EYE, 0.28, a), 0.15 * a)
	cam.rotation.z = 1.2 * down_side * a                              # lying on one side
	if rising > rise_time:
		_stand_up_now()


## Picks the Interactable that E would use: within its reach of the eye, roughly in the middle
## of the view and not hidden behind a wall. None while a conversation or another window is open,
## while knocked down, or while a character offers its own "[E] talk" (talking comes first).
func _update_focus() -> void:
	focus = null
	if stunned <= 0.0 and is_processing_unhandled_input() and get_tree().get_nodes_in_group("modal").is_empty() \
			and not _someone_offers_talk():
		var eye := cam.global_position
		var ahead := -cam.global_basis.z
		var best := 0.0
		for n in get_tree().get_nodes_in_group("interactable"):
			var it := n as Interactable
			if it == null or not it.enabled or not it.is_visible_in_tree():
				continue
			var to := it.global_position - eye
			var d := to.length()
			if d > it.reach or d < 0.001:
				continue
			var aim := ahead.dot(to / d)
			if aim < 0.85 or aim - d * 0.02 <= best:
				continue
			var q := PhysicsRayQueryParameters3D.create(eye, it.global_position)
			q.exclude = [get_rid()]
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if hit and not it.is_ancestor_of(hit.collider) and hit.collider != it \
					and eye.distance_to(hit.position) < d - 0.15:
				continue
			best = aim - d * 0.02
			focus = it
	use_hint.visible = focus != null
	if focus:
		use_hint.text = "[E]  " + focus.get_prompt()


func _someone_offers_talk() -> bool:
	for n in get_parent().get_children():
		if n != self and n.get("can_talk") == true:
			return true
	return false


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
	if is_on_wall() and is_on_floor() and velocity.y <= 0.01:
		_step_up(dir)
	elif is_on_floor() and velocity.y <= 0.01 and not dir.is_zero_approx() \
			and (global_position - before).length() < 0.1 * speed * dir.length() * dt:
		_unstick(dir * speed * dt)
	_footsteps(before, run, inp)
	if is_on_floor() and recover_to_last_safe_position:
		last_safe_position = global_position
	if global_position.y < -20:
		global_position = last_safe_position if recover_to_last_safe_position else fall_respawn_position
		velocity = Vector3.ZERO
		fall_speed = 0.0



## Standing still on open ground although the player walks: thin ground patches lying a few millimetres over
## the lawn can hold the capsule with nothing but upward normals. Carries it over the seam.
func _unstick(step: Vector3) -> void:
	var lift := Vector3(0, 0.02, 0)
	if not test_move(global_transform.translated(lift), step):      # the lift alone would report the ground itself
		global_position += lift + step
		move_and_collide(-lift)                                         # back down at once, or the view shakes


## Walking into a low vertical edge (kerb, stair, threshold): the capsule would stop at it as at a wall.
## Lifts the player just enough for its round foot to roll over the edge; the view follows smoothly.
func _step_up(dir: Vector3) -> void:
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var into := -hit.get_normal()
		if -into.y >= cos(floor_max_angle):
			continue
		into.y = 0.0
		into = into.normalized()
		if into.dot(dir) < 0.2:
			continue
		var over := hit.get_position() + into * 0.03
		var from := Vector3(over.x, global_position.y + STEP + 0.05, over.z)
		var q := PhysicsRayQueryParameters3D.create(from, Vector3(over.x, global_position.y, over.z), collision_mask)
		q.exclude = [get_rid()]
		var top := get_world_3d().direct_space_state.intersect_ray(q)
		if top.is_empty() or top.normal.y < 0.7:
			continue
		var high: float = top.position.y - global_position.y
		if high > STEP or high <= STEP_ROLL:
			continue
		var lift := Vector3(0, high - STEP_ROLL, 0)
		if test_move(global_transform, lift) or test_move(global_transform.translated(lift), into * 0.03):
			continue                                    # something overhead, or a wall or fence on the step
		global_position += lift
		step_lag += lift.y
		cam.position.y = EYE - step_lag
		return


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
