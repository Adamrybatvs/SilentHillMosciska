## Jacek Helikopter (characters/jacek, built by build_jacek.py).
## Stands by the brown fence corner of house 16/17 (next to Ewonka's brick house) and now and then
## takes a short stroll either up the cobbled lane or east past Ewonka's house and back.
## Sings a single verse of "Cicho szumi stara wierzba" only occasionally (never nonstop),
## stops when the player approaches, greets him with voice, and opens a voiced dialogue on [E].
## Marian (characters/marian/marian.gd) calls him under his window now and then: visit_window(); or comes to his
## fence himself (outing.gd): host().
extends Node3D

const LookedAt = preload("res://characters/looked_at.gd")
const DISPLAY_NAME := "Jacek Helikopter"
const DIALOGUE_FILE := "res://characters/jacek/dialogue.json"

# Home spot: right at the corner of the brown fence of house 16/17 at the lane mouth (Godot coords).
const HOME_POS := Vector3(-12.1, 0.02, 5.3)
const HOME_YAW := PI                             # model faces local -Z -> PI faces +Z (the road)

const SPEED := 1.15                              # m/s casual village stroll
const STRIDE := 1.42                             # metres per full step cycle
const TURN := 3.4                                # rad/s

const STAND_TIME := Vector2(22.0, 45.0)          # seconds by the fence between strolls
const PAUSE_TIME := Vector2(4.5, 8.5)            # seconds pausing at the turnaround point
const SING_FIRST := Vector2(18.0, 35.0)          # delay before first song after spawn
const SING_COOLDOWN := Vector2(45.0, 95.0)       # quiet seconds between songs
const NIGHT_TIME := Vector2(45.0, 85.0)          # occasional night grumble

const TALK_DISTANCE := 2.8
const GREET_DISTANCE := 3.6
const LEAVE_DISTANCE := 5.5
const STOP_DISTANCE := 3.0
const RESUME_DISTANCE := 5.0
const GUEST_NEAR := 7.0                          # turns to a guest from here on
const SEAT := -0.42                              # how much lower he is on a crate

# Route A: a short walk up the cobbled lane into the back yards and back.
const LANE_OUT := [Vector3(-11.2, 0.0, 4.4), Vector3(-10.8, 0.0, -5.0), Vector3(-10.5, 0.0, -12.5)]
const LANE_BACK := [Vector3(-10.8, 0.0, -5.0), Vector3(-11.4, 0.0, 4.2), HOME_POS]

# Route B: out onto the pavement, east past Ewonka's brick house & Krzychu, and back.
const EWONKA_OUT := [Vector3(-11.4, 0.0, 6.9), Vector3(-8.2, 0.0, 7.0), Vector3(-2.5, 0.0, 7.1), Vector3(4.5, 0.0, 7.0)]
const EWONKA_BACK := [Vector3(-2.5, 0.0, 7.1), Vector3(-8.2, 0.0, 7.0), Vector3(-11.5, 0.0, 6.7), HOME_POS]

# On call: from the fence round the thuja to Marian's window in the side wall of the brick house.
const WINDOW_WAY := [Vector3(-10.9, 0.0, 4.6), Vector3(-10.3, 0.0, 2.9)]

# Spoken lines: ElevenLabs "Warsaw Raw" voice, two takes each (characters/jacek/voice.json).
const GREET_LINES := [
	preload("res://characters/jacek/hej_1.mp3"),
	preload("res://characters/jacek/hej_1_b.mp3"),
	preload("res://characters/jacek/hej_2.mp3"),
	preload("res://characters/jacek/hej_2_b.mp3"),
]
const STOP_LINES := [preload("res://characters/jacek/stoj_1.mp3"), preload("res://characters/jacek/stoj_1_b.mp3")]
const NIGHT_LINES := [preload("res://characters/jacek/ciemno_1.mp3"), preload("res://characters/jacek/ciemno_1_b.mp3")]

var waypoints: Array = []                        # kept for backwards compatibility
var parts := {}
var body_col: StaticBody3D
var singing: AudioStreamPlayer3D
var voice: AudioStreamPlayer3D
var feet: Footsteps
var tag: Label3D
var talk_hint: Label
var dialogue: DialogueBox

var home: Vector3 = HOME_POS
var guest: Node3D                                # who has come to him (state host)
var state := "stand"                             # stand, walk_out, pause, walk_back, stopped, home,
                                                 # to_window, window, from_window (visiting Marian), host,
												 # to_post, post (where the story put him, post())
var post_yaw := 0.0
var sits := false                                # on a crate, at his post
var resume_state := "walk_out"
var state_time := 0.0
var elapsed := 0.0
var phase := 0.0
var path: Array[Vector3] = []
var active_route := 0                            # 0 = lane, 1 = ewonka
var stand_left := 0.0
var pause_left := 0.0
var away := 0.0

var sing_left := 0.0
var was_singing := false
var sing_after_dialogue := false
var nearby := false
var can_talk := false
var offers := false                      # could talk, but perhaps the player looks at somebody else (looked_at.gd)

var atmosphere: Node
var night_left := 0.0
var was_night := false


func _ready() -> void:
	var model: Node3D = preload("res://characters/jacek/jacek.glb").instantiate()
	model.name = "body"                          # keeps path Walker/body/Singing
	add_child(model)
	var face := ShaderMaterial.new()
	face.shader = preload("res://characters/jacek/face.gdshader")
	face.set_shader_parameter("portrait", preload("res://characters/jacek/portrait.png"))
	for mesh_node in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh_node.mesh.get_surface_count():
			var source: Material = mesh_node.mesh.surface_get_material(i)
			if source and source.resource_name == "Face":
				mesh_node.set_surface_override_material(i, face)

	parts["body"] = model.find_child("JacekModel", true, false)
	parts["torso"] = model.find_child("Torso", true, false)
	parts["head"] = model.find_child("Head", true, false)
	for side: String in ["l", "r"]:
		for joint: String in ["hip_", "knee_", "shoulder_", "elbow_"]:
			parts[joint + side] = model.find_child(joint + side, true, false)

	# Solid cylinder collision so the player does not walk through Jacek.
	body_col = StaticBody3D.new()
	body_col.name = "Collision"
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.28
	cyl.height = 1.75
	cs.shape = cyl
	cs.position.y = 0.88
	body_col.add_child(cs)
	add_child(body_col)
	feet = Footsteps.new()
	feet.name = "Feet"
	feet.stride = STRIDE
	feet.position = Vector3(0, 0.05, 0)
	feet.exclude = [body_col.get_rid()]
	add_child(feet)

	# 3D Nameplate above Jacek's head.
	tag = Label3D.new()
	tag.name = "Nameplate"
	tag.text = DISPLAY_NAME
	tag.position = Vector3(0, 2.02, 0)
	tag.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	tag.font_size = 34
	tag.outline_size = 10
	tag.pixel_size = 0.0045
	tag.modulate = Color(0.96, 0.94, 0.86)
	tag.visible = false
	add_child(tag)

	# Singing player (single verse at a time, no endless looping).
	singing = AudioStreamPlayer3D.new()
	singing.name = "Singing"
	var wierzba: AudioStreamWAV = preload("res://audio/wierzba.wav").duplicate()
	wierzba.loop_mode = AudioStreamWAV.LOOP_DISABLED
	singing.stream = wierzba
	singing.position = Vector3(0, 1.68, -0.11)
	singing.volume_db = -3.5
	singing.unit_size = 4.0
	singing.max_db = 0.0
	singing.max_distance = 34.0
	singing.attenuation_filter_cutoff_hz = 4200.0
	model.add_child(singing)

	# Spoken voice player (greetings & dialogue).
	voice = AudioStreamPlayer3D.new()
	voice.name = "Voice"
	voice.position = Vector3(0, 1.62, -0.10)
	voice.unit_size = 5.0
	voice.max_distance = 30.0
	add_child(voice)

	# [E] talk prompt at bottom of screen (matches Krzychu's UI).
	var hint_layer := CanvasLayer.new()
	add_child(hint_layer)
	talk_hint = Label.new()
	talk_hint.text = "[E]  Pogadaj z Jackiem"
	talk_hint.add_theme_font_size_override("font_size", 22)
	talk_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	talk_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	talk_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	talk_hint.offset_top = -120
	talk_hint.visible = false
	hint_layer.add_child(talk_hint)

	home = HOME_POS
	global_position = home
	global_position.y = _ground_y(home)
	home.y = global_position.y
	rotation.y = HOME_YAW

	stand_left = randf_range(16.0, 30.0)
	sing_left = randf_range(SING_FIRST.x, SING_FIRST.y)
	if Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--shots=")):
		stand_left = INF
		sing_left = INF


func _ground_y(p: Vector3) -> float:
	if not is_inside_tree():
		return p.y
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.0, 0), p - Vector3(0, 3.0, 0), 1)
	if body_col:
		q.exclude = [body_col.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else p.y


func _physics_process(dt: float) -> void:
	elapsed += dt
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return

	var eye := to_local(camera.global_position) - Vector3.UP * 1.65
	var distance := eye.length()
	var in_front := eye.z < 0.15                 # model faces -Z
	var talking := dialogue != null
	var walking := state in ["walk_out", "walk_back", "to_window", "from_window", "to_post"]
	var with_guest := state == "host" and is_instance_valid(guest) and guest.global_position.distance_to(global_position) < GUEST_NEAR
	if (state == "window" or with_guest) and distance < 6.0:
		in_front = true                          # he faces the window; talk to him from any side

	_update_state(camera, dt, talking)
	_update_singing(dt, talking, distance)
	_update_night(dt, talking)

	var watching := in_front and distance < 6.0 and not walking
	if (state == "stand" or state == "host" and not with_guest) and not talking:
		if not nearby and in_front and distance < GREET_DISTANCE:
			nearby = true
			if not voice.playing and not singing.playing:
				voice.stream = GREET_LINES.pick_random()
				voice.play()
		elif distance > LEAVE_DISTANCE:
			nearby = false

	tag.visible = watching and distance < 4.8 and not has_meta(&"no_talk")
	var flat_eye := Vector2(eye.x, eye.z)
	var reach := STOP_DISTANCE + 0.4 if state == "stopped" else TALK_DISTANCE
	offers = not talking and in_front and flat_eye.length() < reach and not walking and not has_meta(&"no_talk")
	can_talk = offers and LookedAt.most(self, camera)
	talk_hint.visible = can_talk

	if state == "window" and not talking:        # looks up at Marian
		eye = Vector3(0.0, 0.42, -1.3)
	elif with_guest and not talking:
		eye = to_local(guest.global_position)
	_animate_idle_and_head(dt, eye, watching or state == "window" or with_guest, walking)


func _update_state(camera: Camera3D, dt: float, talking: bool) -> void:
	state_time += dt
	var to_player := camera.global_position - global_position
	to_player.y = 0.0
	var player_far := to_player.length()

	match state:
		"stand":
			_settle(dt)
			stand_left -= dt
			if stand_left <= 0.0 and not talking and player_far > STOP_DISTANCE + 0.5:
				active_route = 1 - active_route if randf() < 0.7 else randi() % 2
				path.clear()
				var route := LANE_OUT if active_route == 0 else EWONKA_OUT
				for p in route:
					path.append(p)
				_set_state("walk_out")
		"walk_out", "walk_back":
			if player_far < STOP_DISTANCE and not talking:
				resume_state = state
				_set_state("stopped")
				singing.stop()
				if not voice.playing:
					voice.stream = STOP_LINES.pick_random()
					voice.play()
				return
			if _walk(dt):
				if state == "walk_out":
					pause_left = randf_range(PAUSE_TIME.x, PAUSE_TIME.y)
					_set_state("pause")
				else:
					_set_state("home")
		"pause":
			_settle(dt)
			if player_far < STOP_DISTANCE and not talking:
				var want_p := atan2(-to_player.x, -to_player.z)
				rotation.y = lerp_angle(rotation.y, want_p, clampf(dt * 3.0, 0.0, 1.0))
				return
			pause_left -= dt
			if pause_left <= 0.0 and not talking:
				path.clear()
				var back := LANE_BACK if active_route == 0 else EWONKA_BACK
				for p in back:
					path.append(p)
				_set_state("walk_back")
		"stopped":
			var want := atan2(-to_player.x, -to_player.z)
			rotation.y = lerp_angle(rotation.y, want, clampf(dt * 3.5, 0.0, 1.0))
			_settle(dt)
			away = away + dt if player_far > RESUME_DISTANCE and not talking else 0.0
			if away > 2.0 and not voice.playing:
				_set_state(resume_state)
		"to_window", "from_window":
			var ahead := -global_basis.z.dot(to_player) > 0.5 * player_far
			if player_far < 0.9 and ahead:       # waits until the player gets out of the way
				_settle(dt)
			elif _walk(dt):
				_set_state("window" if state == "to_window" else "home")
		"window":
			var look := to_player if talking else Vector3(1.0, 0.0, 0.0)
			rotation.y = lerp_angle(rotation.y, atan2(-look.x, -look.z), clampf(dt * 3.5, 0.0, 1.0))
			_settle(dt)
		"to_post":
			if _walk(dt):
				_set_state("post")
		"post":
			rotation.y = lerp_angle(rotation.y, atan2(-to_player.x, -to_player.z) if talking and not sits else post_yaw, clampf(dt * 3.0, 0.0, 1.0))
			_settle(dt)
		"host":
			var turn := HOME_YAW
			if talking and player_far > 0.1:
				turn = atan2(-to_player.x, -to_player.z)
			elif is_instance_valid(guest) and guest.global_position.distance_to(global_position) < GUEST_NEAR:
				var to_guest := guest.global_position - global_position
				turn = atan2(-to_guest.x, -to_guest.z)
			rotation.y = lerp_angle(rotation.y, turn, clampf(dt * 3.0, 0.0, 1.0))
			_settle(dt)
		"home":
			rotation.y = lerp_angle(rotation.y, HOME_YAW, clampf(dt * 3.2, 0.0, 1.0))
			_settle(dt)
			if state_time > 1.2:
				rotation.y = HOME_YAW
				if stand_left != INF:            # INF: the story told him to wait here
					stand_left = randf_range(STAND_TIME.x, STAND_TIME.y)
				nearby = false
				_set_state("stand")


func _set_state(next: String) -> void:
	state = next
	state_time = 0.0
	away = 0.0


## Free to be called over by Marian.
func can_visit() -> bool:
	return state == "stand" and dialogue == null and not singing.playing and not voice.playing \
			and not is_in_group("gallery_visitor")


func is_visiting() -> bool:
	return state in ["to_window", "window"]


## Walks to `spot` under the window and stays there until leave_window().
func visit_window(spot: Vector3) -> void:
	path.assign(WINDOW_WAY + [spot])
	_set_state("to_window")


func leave_window() -> void:
	path.assign([WINDOW_WAY[1], WINDOW_WAY[0], HOME_POS])
	_set_state("from_window")


## Stays by his fence and turns to `who` when he comes near, until release_guest().
func host(who: Node3D) -> void:
	guest = who
	_set_state("host")


func is_hosting() -> bool:
	return state == "host"


func release_guest() -> void:
	guest = null
	if state == "host":
		_set_state("home")


## Stands (or sits) at `at` (x, z) turned to `look` until go_home(); with `walks` he goes there on foot first.
func post(at: Vector2, look: Vector2, sit := false, walks := false) -> void:
	guest = null
	sits = sit
	singing.stop()
	post_yaw = atan2(at.x - look.x, at.y - look.y)
	path.clear()
	if walks:
		path.append(Vector3(at.x, 0.0, at.y))
		_set_state("to_post")
		return
	global_position = Vector3(at.x, 0.0, at.y)
	global_position.y = _ground_y(global_position)
	rotation.y = post_yaw
	_set_state("post")


## Back at his fence at once; with `wait` he stays there instead of taking his strolls.
func go_home(wait := false) -> void:
	guest = null
	sits = false
	path.clear()
	global_position = home
	rotation.y = HOME_YAW
	nearby = false
	stand_left = INF if wait else randf_range(STAND_TIME.x, STAND_TIME.y)
	_set_state("stand")


func _walk(dt: float) -> bool:
	if path.is_empty():
		return true
	var goal: Vector3 = path[0]
	var flat := Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
	if flat.length() < 0.35:
		path.pop_front()
		if path.is_empty():
			return true
		return false
	var want := atan2(-flat.x, -flat.z)
	var diff := wrapf(want - rotation.y, -PI, PI)
	rotation.y += clampf(diff, -TURN * dt, TURN * dt)
	var speed := SPEED * clampf(1.0 - absf(diff) / PI, 0.35, 1.0)
	var fwd := -global_basis.z
	var p := global_position + Vector3(fwd.x, 0.0, fwd.z).normalized() * speed * dt
	p.y = lerpf(global_position.y, _ground_y(p), clampf(dt * 12.0, 0.0, 1.0))
	global_position = p
	_animate_walk(speed * dt)
	return false


func _update_singing(dt: float, talking: bool, distance: float) -> void:
	if _is_night():                                  # the cheerful song belongs to the day
		sing_after_dialogue = false
		singing.stop()
		if was_singing:
			was_singing = false
			sing_left = randf_range(SING_COOLDOWN.x, SING_COOLDOWN.y)
		return
	if sing_after_dialogue and not talking and not voice.playing:
		sing_after_dialogue = false
		singing.play()
		was_singing = true
		return
	if singing.playing:
		was_singing = true
		return
	if was_singing:
		was_singing = false
		sing_left = randf_range(SING_COOLDOWN.x, SING_COOLDOWN.y)
		return
	if talking or voice.playing or distance < 3.5 or state in ["stopped", "to_window", "window", "host", "to_post", "post"]:
		return
	sing_left -= dt
	if sing_left <= 0.0:
		singing.play()
		was_singing = true


func _is_night() -> bool:
	if atmosphere == null:
		atmosphere = get_parent().get_node_or_null("Atmosphere")
	return atmosphere != null and atmosphere.get("mode") == "night"


func _update_night(dt: float, talking: bool) -> void:
	var night := _is_night()
	if night and not was_night:
		night_left = randf_range(12.0, 26.0)
	was_night = night
	if not night or talking or has_meta(&"no_talk") and get_tree().has_group("modal"):
		return
	night_left -= dt
	if night_left <= 0.0 and not voice.playing and not singing.playing:
		voice.stream = NIGHT_LINES.pick_random()
		voice.play()
		night_left = randf_range(NIGHT_TIME.x, NIGHT_TIME.y)


func _input(e: InputEvent) -> void:
	if can_talk and e.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		start_dialogue()


func start_dialogue() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(DIALOGUE_FILE))
	if not data is Dictionary:
		push_error("Cannot read " + DIALOGUE_FILE)
		return
	var camera := get_viewport().get_camera_3d()
	var who: Node = camera.get_parent() if camera and camera.get_parent() is CharacterBody3D else null
	singing.stop()
	voice.stop()
	was_singing = false
	sing_left = randf_range(SING_COOLDOWN.x, SING_COOLDOWN.y)
	can_talk = false
	talk_hint.visible = false
	dialogue = DialogueBox.new()
	add_child(dialogue)
	dialogue.closed.connect(_on_dialogue_closed)
	dialogue.open(data, DIALOGUE_FILE.get_base_dir(), voice, who)


func _on_dialogue_closed() -> void:
	if dialogue and dialogue.node_id == "zaspiewaj":
		sing_after_dialogue = true
	dialogue = null
	nearby = true


func _animate_walk(dist: float) -> void:
	phase = fmod(phase + dist / STRIDE * TAU, TAU)
	feet.walked(dist)
	var s := sin(phase)
	var c := cos(phase)
	for side: int in [-1, 1]:
		var k := "l" if side < 0 else "r"
		var ls: float = s * side
		var lc: float = c * side
		parts["hip_" + k].rotation.x = 0.42 * ls
		parts["knee_" + k].rotation.x = -(0.08 + 0.75 * maxf(0.0, lc) * maxf(0.0, -ls + 0.4))
		parts["shoulder_" + k].rotation.x = -0.38 * ls
		parts["shoulder_" + k].rotation.z = 0.06 * side
		parts["elbow_" + k].rotation.x = 0.25 + 0.2 * maxf(0.0, -ls)
	var body: Node3D = parts["body"]
	body.position.y = 0.025 * absf(c) - 0.012
	body.rotation.z = 0.025 * s
	body.rotation.y = 0.05 * s


func _settle(dt: float) -> void:
	var k := clampf(dt * 6.0, 0.0, 1.0)
	var down := sits and state == "post"
	for side: String in ["l", "r"]:
		parts["hip_" + side].rotation.x = lerpf(parts["hip_" + side].rotation.x, 1.42 if down else 0.0, k)
		parts["knee_" + side].rotation.x = lerpf(parts["knee_" + side].rotation.x, -1.42 if down else 0.0, k)
		parts["shoulder_" + side].rotation.x = lerpf(parts["shoulder_" + side].rotation.x, 0.5 if down else 0.0, k)
		parts["shoulder_" + side].rotation.z = lerpf(parts["shoulder_" + side].rotation.z, 0.04 * (-1.0 if side == "l" else 1.0), k)
		parts["elbow_" + side].rotation.x = lerpf(parts["elbow_" + side].rotation.x, 0.85 if down else 0.14, k)
	var body: Node3D = parts["body"]
	body.position.y = lerpf(body.position.y, SEAT if down else 0.0, k)
	body.rotation.z = lerpf(body.rotation.z, 0.012 * sin(elapsed * 1.15), k)
	body.rotation.y = lerpf(body.rotation.y, 0.0, k)


func _animate_idle_and_head(dt: float, eye: Vector3, watching: bool, walking: bool) -> void:
	var head: Node3D = parts.get("head")
	if head == null:
		return
	var follow := 1.0 - exp(-5.0 * dt)
	var yaw := clampf(atan2(-eye.x, -eye.z), -0.82, 0.82) if watching else (0.0 if walking else 0.14 * sin(0.65 * elapsed))
	var pitch := clampf(atan2(eye.y, Vector2(eye.x, eye.z).length()), -0.30, 0.32) if watching else 0.02
	head.rotation.y = lerp_angle(head.rotation.y, yaw, follow)
	head.rotation.x = lerpf(head.rotation.x, pitch, follow)
