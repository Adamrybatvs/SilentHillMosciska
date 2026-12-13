## Krzychu stands by the fence; every 25-50 s he staggers out onto the main road, walks a lap
## along it and comes back. While walking he shouts now and then. When the player comes close he
## stops, turns to him and asks "Co jest kurwa?!"; then E starts the conversation as usual.
## At night (T) he grumbles "Kurwa, co tu tak ciemno, do chuja?" every 20-40 s.
## Not in --shots runs (the shot cameras expect him by the fence).
extends StaticBody3D

const DISPLAY_NAME := "Krzychu Manikowski"
const TITLE := "Dziecko Boga"
const CHECK := preload("res://characters/krzychu/flannel.gdshader")
const FACE := preload("res://characters/krzychu/face.gdshader")
const PORTRAIT := preload("res://characters/krzychu/portrait.png")
# "Do chin kurwa!", two takes from ElevenLabs (eleven_v4, voice "Mikail", drunk/slurred direction)
const LINES := [preload("res://characters/krzychu/do_chin_1.mp3"), preload("res://characters/krzychu/do_chin_2.mp3")]
# "Co się kurwa gapisz? Wypierdalaj do Chin!" when the player stands right next to him
const STARE_LINES := [preload("res://characters/krzychu/gapisz_1.mp3"), preload("res://characters/krzychu/gapisz_2.mp3")]
const STARE_DISTANCE := 1.6         # metres, measured flat from the camera to him
const STARE_TIME := 5.0             # seconds that close before he snaps
const STARE_COOLDOWN := 8.0
# conversation: stand close in front of him and press E (dialogue text in dialogue.json)
const DIALOGUE_FILE := "res://characters/krzychu/dialogue.json"
const TALK_DISTANCE := 2.5
# walking: "Ja was kurwa wszystkich wyślę na wycieczkę do Chin!" now and then on the way,
# "Co jest kurwa?!" when the player stops him (same voice and direction, voice.json)
const SHOUT_LINES := [preload("res://characters/krzychu/wycieczka_1.mp3"), preload("res://characters/krzychu/wycieczka_2.mp3")]
const WHAT_LINES := [preload("res://characters/krzychu/co_jest_1.mp3"), preload("res://characters/krzychu/co_jest_2.mp3")]
# "Kurwa, co tu tak ciemno, do chuja?" now and then while the atmosphere is in night mode
const DARK_LINES := [preload("res://characters/krzychu/ciemno_1.mp3"), preload("res://characters/krzychu/ciemno_2.mp3")]
const DARK_TIME := Vector2(20.0, 40.0)       # seconds between the lines; the first comes 4-10 s after nightfall
const STAND_TIME := Vector2(25.0, 50.0)      # seconds by the fence between laps
const SHOUT_TIME := Vector2(12.0, 25.0)      # seconds between shouts while walking
const WALK_SPEED := 0.8
const STRIDE := 1.2                          # metres per full step cycle
const STOP_DISTANCE := 3.0                   # the player this close stops him
const RESUME_DISTANCE := 5.0                 # and he walks on when the player is this far for 2 s
# the lap, as offsets from his place by the fence (Godot x, z): onto the road (near lane,
# z 8.25-14.45 world), east, over to the far side of the near lane, west, and back
const LAP := [Vector2(0.4, 4.1), Vector2(25.0, 4.4), Vector2(25.4, 5.4), Vector2(-6.0, 5.2),
	Vector2(-6.3, 4.1), Vector2(-0.4, 4.0), Vector2(0.0, 0.0)]

@onready var model: Node3D = $Model
@onready var head: Node3D = model.find_child("Head",true,false)
@onready var chest: Node3D = model.find_child("Chest",true,false)
@onready var arm: Node3D = model.find_child("ArmR",true,false)
@onready var forearm: Node3D = model.find_child("ElbowR",true,false)
@onready var other_arm: Node3D = model.find_child("ArmL",true,false)
@onready var tag: Label3D = $Nameplate
var elapsed := 0.0
var wave_time := 5.0
var nearby := false
var voice: AudioStreamPlayer3D
var feet: Footsteps
var stare := 0.0
var since_stare_line := STARE_COOLDOWN
var can_talk := false
var dialogue: DialogueBox
var talk_hint: Label
var state := "stand"                         # stand, walk, stopped, home
var state_time := 0.0
var stand_left := 0.0
var shout_left := 0.0
var home: Vector3
var track: Vector3                           # point on the lap; he weaves around it
var path: Array[Vector3] = []
var walked := 0.0
var gait := 0.0
var away := 0.0
var legs := {}                               # hip_r, knee_r, hip_l, knee_l
var atmosphere: Node
var dark_left := 0.0
var was_night := false

func _ready() -> void:
	var straight := ShaderMaterial.new()
	straight.shader = CHECK
	var diagonal := straight.duplicate() as ShaderMaterial
	diagonal.set_shader_parameter("bias",true)
	var portrait := ShaderMaterial.new()
	portrait.shader = FACE
	portrait.set_shader_parameter("portrait",PORTRAIT)
	var replacements := {"Flannel":straight, "Bias":diagonal, "Face":portrait}
	for mesh_node in model.find_children("*","MeshInstance3D",true,false):
		for i in mesh_node.mesh.get_surface_count():
			var source: Material = mesh_node.mesh.surface_get_material(i)
			if source and replacements.has(source.resource_name):
				mesh_node.set_surface_override_material(i,replacements[source.resource_name])
	tag.text = DISPLAY_NAME + "\n„" + TITLE + "”"
	tag.visible = false
	model.find_child("ElbowL",true,false).rotation.x = -.19
	voice = AudioStreamPlayer3D.new()
	voice.name = "Voice"
	voice.position = Vector3(0, 1.6, 0.1)
	voice.unit_size = 5.0
	voice.max_distance = 30.0
	add_child(voice)
	feet = Footsteps.new()
	feet.name = "Feet"
	feet.stride = STRIDE
	feet.position = Vector3(0, 0.05, 0)
	feet.exclude = [get_rid()]
	feet.gain_db = -1.0                       # shuffling, a little softer
	add_child(feet)
	var hint_layer := CanvasLayer.new()
	add_child(hint_layer)
	talk_hint = Label.new()
	talk_hint.text = "[E]  Pogadaj z Krzychem"
	talk_hint.add_theme_font_size_override("font_size", 22)
	talk_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	talk_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	talk_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	talk_hint.offset_top = -120
	talk_hint.visible = false
	hint_layer.add_child(talk_hint)
	for s in [["r", "-1"], ["l", "1"]]:
		legs["hip_" + s[0]] = model.find_child("Leg" + s[1], true, false)
		legs["knee_" + s[0]] = model.find_child("Knee" + s[1], true, false)
	home = position
	track = position
	stand_left = randf_range(15.0, 30.0)
	if Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--shots=")):
		stand_left = INF

func _process(delta: float) -> void:
	elapsed += delta
	wave_time += delta
	var camera := get_viewport().get_camera_3d()
	if camera == null: return
	var eye := to_local(camera.global_position) - Vector3.UP*1.65
	var distance := eye.length()
	var in_front := eye.z > 0.0
	var watching := in_front and distance < 6.0
	var talking := dialogue != null
	_move(camera, delta, talking)
	_grumble_in_the_dark(delta, talking)
	if state == "walk":
		watching = false
		nearby = true                          # no "Do chin" greeting on the move
	elif not nearby and in_front and distance < 3.8:
		nearby = true
		wave_time = 0.0
		voice.stream = LINES.pick_random()          # he shouts while he waves
		voice.play()
	elif distance > 5.0:
		nearby = false
	tag.visible = watching and distance < 4.5
	var flat := Vector2(eye.x, eye.z)
	var reach := STOP_DISTANCE + 0.3 if state == "stopped" else TALK_DISTANCE   # he stopped for you: talk from there
	can_talk = not talking and in_front and flat.length() < reach and state != "walk"
	talk_hint.visible = can_talk
	if not talking and state != "walk":
		_check_stare(camera, delta)
	var yaw := clampf(atan2(eye.x,eye.z),-.82,.82) if watching else .11*sin(.72*elapsed)
	var pitch := clampf(-atan2(eye.y,eye.length()),-.32,.35) if watching else .04
	var follow := 1.0-exp(-5.0*delta)
	head.rotation.y = lerp_angle(head.rotation.y,yaw,follow)
	head.rotation.x = lerpf(head.rotation.x,pitch,follow)+.002*sin(2.1*elapsed)*follow
	chest.rotation.z = .018*sin(elapsed*1.31)
	chest.rotation.x = .015*sin(elapsed*1.84)
	other_arm.rotation.z = .034+.024*sin(elapsed*1.48)
	var wave := smoothstep(0.0,.62,wave_time)*(1.0-smoothstep(1.95,2.65,wave_time))
	var swing := 0.3 * sin(gait) if state == "walk" else 0.0
	other_arm.rotation.x = lerpf(other_arm.rotation.x, -swing, follow)
	arm.rotation.z = -.04 - wave*1.1
	arm.rotation.x = -.17 - wave*.36 + swing*(1.0-wave)
	forearm.rotation.x = -.22 - .16*wave
	forearm.rotation.z = -wave*(1.71+.30*sin(9.8*wave_time))


func _grumble_in_the_dark(delta: float, talking: bool) -> void:
	if atmosphere == null:
		atmosphere = get_parent().get_node_or_null("Atmosphere")
		if atmosphere == null:
			return
	var night: bool = atmosphere.get("mode") == "night"
	if night and not was_night:
		dark_left = randf_range(4.0, 10.0)
	was_night = night
	if not night or talking:
		return
	dark_left -= delta
	if dark_left <= 0.0 and not voice.playing:
		voice.stream = DARK_LINES.pick_random()
		voice.play()
		wave_time = 0.0                          # throws his arm up at the dark
		dark_left = randf_range(DARK_TIME.x, DARK_TIME.y)


## Counts how long the player has stood within STARE_DISTANCE of him; after STARE_TIME he tells you off.
func _check_stare(camera: Camera3D, delta: float) -> void:
	since_stare_line += delta
	var flat := camera.global_position - global_position
	flat.y = 0.0
	var close := flat.length() < STARE_DISTANCE
	stare = stare + delta if close else maxf(0.0, stare - 2.0 * delta)
	if stare >= STARE_TIME and since_stare_line >= STARE_COOLDOWN and not voice.playing:
		voice.stream = STARE_LINES.pick_random()
		voice.play()
		stare = 0.0
		since_stare_line = 0.0


## E next to him opens the conversation. _input runs before the player's _unhandled_input,
## so here E talks instead of jumping to the east viewpoint.
func _input(e: InputEvent) -> void:
	if can_talk and e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_E:
		get_viewport().set_input_as_handled()
		start_dialogue()


func start_dialogue() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(DIALOGUE_FILE))
	if not data is Dictionary:
		push_error("Cannot read " + DIALOGUE_FILE)
		return
	var camera := get_viewport().get_camera_3d()
	var who: Node = camera.get_parent() if camera and camera.get_parent() is CharacterBody3D else null
	voice.stop()
	can_talk = false
	talk_hint.visible = false
	dialogue = DialogueBox.new()
	add_child(dialogue)
	dialogue.closed.connect(_on_dialogue_closed)
	dialogue.open(data, DIALOGUE_FILE.get_base_dir(), voice, who)


func _on_dialogue_closed() -> void:
	dialogue = null
	stare = 0.0
	since_stare_line = 0.0


# ---------------------------------------------------------------- walking the road
func _move(camera: Camera3D, delta: float, talking: bool) -> void:
	state_time += delta
	var to_player := camera.global_position - global_position
	to_player.y = 0.0
	var player_far := to_player.length()
	match state:
		"stand":
			stand_left -= delta
			if stand_left <= 0.0 and not talking and dialogue == null and player_far > STOP_DISTANCE:
				path.clear()
				for p in LAP:
					path.append(home + Vector3(p.x, 0.0, p.y))
				track = position
				shout_left = randf_range(4.0, 9.0)
				_set_state("walk")
		"walk":
			if player_far < STOP_DISTANCE:
				_set_state("stopped")
				voice.stream = WHAT_LINES.pick_random()
				voice.play()
				wave_time = 0.0                    # throws his arm up
				return
			shout_left -= delta
			if shout_left <= 0.0 and not voice.playing:
				voice.stream = SHOUT_LINES.pick_random()
				voice.play()
				wave_time = 0.0
				shout_left = randf_range(SHOUT_TIME.x, SHOUT_TIME.y)
			if _walk(delta):
				_set_state("home")
		"stopped":                               # face the player and wait for him to go
			var want := atan2(to_player.x, to_player.z)
			rotation.y = lerp_angle(rotation.y, want, clampf(delta * 3.0, 0.0, 1.0))
			_settle(delta)
			away = away + delta if player_far > RESUME_DISTANCE and not talking else 0.0
			if away > 2.0 and not voice.playing:
				_set_state("walk")
		"home":                                  # turn back to the street
			rotation.y = lerp_angle(rotation.y, 0.0, clampf(delta * 3.0, 0.0, 1.0))
			_settle(delta)
			if state_time > 1.2:
				rotation.y = 0.0
				stand_left = randf_range(STAND_TIME.x, STAND_TIME.y)
				nearby = false
				_set_state("stand")


func _set_state(next: String) -> void:
	state = next
	state_time = 0.0
	away = 0.0


## Moves `track` along `path` and Krzychu around it with a drunken weave. True at the end.
func _walk(delta: float) -> bool:
	if path.is_empty():
		return true
	var to := path[0] - track
	to.y = 0.0
	var step := WALK_SPEED * delta * (0.85 + 0.15 * sin(walked * 1.7))
	if to.length() <= step:
		track = Vector3(path[0].x, track.y, path[0].z)
		path.pop_front()
		if path.is_empty():
			position = Vector3(home.x, position.y, home.z)
			return true
		return false
	var dir := to.normalized()
	track += dir * step
	walked += step
	# the weave fades out near the ends of the lap, so he leaves and arrives on his spot
	var ends := clampf(minf(track.distance_to(home), 1e9) / 1.5, 0.0, 1.0)
	var side := Vector3(dir.z, 0.0, -dir.x) * 0.28 * sin(walked * 0.85) * ends
	var before := position
	var p := track + side
	p.y = lerpf(position.y, _ground_y(p), clampf(delta * 10.0, 0.0, 1.0))
	position = p
	var moved := position - before
	moved.y = 0.0
	if moved.length() > 0.0001:
		rotation.y = lerp_angle(rotation.y, atan2(moved.x, moved.z), clampf(delta * 5.0, 0.0, 1.0))
	_step(moved.length())
	model.rotation.z = 0.05 * sin(walked * 0.85)            # leans into the stagger
	return false


func _ground_y(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.5, 0), p - Vector3(0, 2.0, 0), 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else p.y


## Leg swing for `dist` metres (model faces +Z: a forward swing is a negative X turn of the hip).
func _step(dist: float) -> void:
	gait = fmod(gait + dist / STRIDE * TAU, TAU)
	feet.walked(dist)
	var sw := sin(gait)
	for side in [["r", 1.0], ["l", -1.0]]:
		var ls: float = sw * side[1]
		legs["hip_" + side[0]].rotation.x = -0.38 * ls
		legs["knee_" + side[0]].rotation.x = 0.08 + 0.7 * maxf(0.0, cos(gait) * side[1]) * maxf(0.0, -ls + 0.4)
	model.position.y = -0.01 * absf(cos(gait))


func _settle(delta: float) -> void:
	var k := clampf(delta * 6.0, 0.0, 1.0)
	for n in legs:
		legs[n].rotation.x = lerpf(legs[n].rotation.x, 0.0, k)
	model.position.y = lerpf(model.position.y, 0.0, k)
	model.rotation.z = lerpf(model.rotation.z, 0.0, k)
