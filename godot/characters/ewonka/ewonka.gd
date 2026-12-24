## Ewonka (Iwona / "Giniowo") stands in the door niche and smokes: every 7-11 s she raises the
## cigarette to her mouth, draws (the ember glows), lowers it and blows the smoke out. A thin stream
## of smoke rises from the ember all the time. She turns her head to the player when he is close,
## shows her name, mutters sarcastic text-only remarks now and then ("Jeden problem to nie problem...
## dwa problemy to jest problem."), and opens a voiced dialogue on [E] (day / fog / night).
## The arm poses are quaternions solved offline (numerical IK) for the pivots of build_ewonka.py.
## Every 40-75 s she goes into the house: turns to the door, reaches for the handle, the door opens
## Luna, who is out with her by day, comes running and goes in first, she walks in and the door shuts.
## 14-28 s later the door opens from inside, Luna shoots out (luna.gd), she walks out with a fresh
## cigarette and the door shuts behind her. The door, the
## hall and Luna belong to the sibling node "FrontDoor" (front_door.gd). Not in --shots runs.
extends StaticBody3D

const DISPLAY_NAME := "Ewonka"
const FACE := preload("res://characters/ewonka/face.gdshader")
const PORTRAIT := preload("res://characters/ewonka/portrait.png")
# "Chcesz zagepardzić?", two takes from ElevenLabs (eleven_v4, voice "Babcia Bożenka", hoarse smoker direction)
const LINES := [preload("res://characters/ewonka/zagepardzic_1.mp3"), preload("res://characters/ewonka/zagepardzic_2.mp3")]
const TALK_DISTANCE := 3.0          # she speaks / can talk when the player comes this close in front of her
const LEAVE_DISTANCE := 5.0         # and greets again only after he has gone this far away
const DIALOGUE_FILE := "res://characters/ewonka/dialogue.json"
signal memories_recovered
var opening_dialogue := false
const DIALOGUE_FILES := {
	"day": "res://characters/ewonka/dialogue.json",
	"fog": "res://characters/ewonka/dialogue_fog.json",
	"night": "res://characters/ewonka/dialogue_night.json",
}
const PROBLEM_LINE := "Jeden problem to nie problem... dwa problemy to jest problem."
const MUTTER_VOICE_DIR := "res://characters/ewonka/voice/"
const MUTTER_LINES := [
	"Marian, kurwa, znowu pyta gdzie co leży, jak ma przed nosem...",
	"Luna, przestań drapać w te drzwi, bo wyjdę z siebie i stanę obok...",
	"Tusk, kurwa, następny podatek niech wymyśli — od szluga na własnym ganku...",
	"Wszystko mnie dzisiaj wkurwia. Absolutnie wszystko.",
	"Jeszcze jeden taki dzień z Marianem i Luną i osiwieję do reszty...",
]
const MUTTER_DISTANCE := 14.0
const MUTTER_FIRST := Vector2(7.0, 14.0)
const MUTTER_INTERVAL := Vector2(20.0, 38.0)
const MUTTER_HOLD := 5.2

const REST_R_SHOULDER := Quaternion(-0.2833, -0.0299, 0.1689, 0.9436)
const REST_R_ELBOW := Quaternion(-0.8396, -0.0490, 0.0769, 0.5355)
const DRAG_R_SHOULDER := Quaternion(-0.4538, 0.4105, -0.0528, 0.7892)
const DRAG_R_ELBOW := Quaternion(-0.8630, -0.1171, 0.2337, 0.4323)
const REST_L_SHOULDER := Quaternion(-0.0691, -0.5890, 0.0605, 0.8029)
const REST_L_ELBOW := Quaternion(-0.4029, 0.5949, -0.5237, 0.4577)

# cigarette between the right index and middle fingers, in the elbow pivot's frame:
# filter on the palm side (+X), lit end on the back of the hand (-X)
const FILTER := Vector3(0.028, -0.395, 0.017)
const LENGTH := 0.08

const RAISE := 1.0
const DRAW := 1.3
const LOWER := 0.9
const EXHALE := 1.6

const OUT_TIME := Vector2(40.0, 75.0)       # seconds outside between trips in
const IN_TIME := Vector2(14.0, 28.0)        # seconds in the house
const WALK_SPEED := 0.65
const DOOR_STOP := Vector3(0.05, 0.69, 3.3)   # in front of the closed leaf (parent coordinates)
const INSIDE := Vector3(0.08, 0.69, 0.85)     # far end of the hall, in the dark
const DOG_PATIENCE := 9.0                      # seconds she holds the door for Luna
const REACH_L_SHOULDER := Quaternion(Vector3.RIGHT, -1.05)
const REACH_L_ELBOW := Quaternion(Vector3.RIGHT, -0.45)

@onready var model: Node3D = $Model
@onready var tag: Label3D = $Nameplate
var head: Node3D
var shoulder_r: Node3D
var elbow_r: Node3D
var ember: MeshInstance3D
var ember_mat: StandardMaterial3D
var exhale: GPUParticles3D
var clock := 0.0
var wait := 4.0
var head_yaw := 0.0
var voice: AudioStreamPlayer3D
var feet: Footsteps
var greeted := false
var cigarette: Node3D
var shoulder_l: Node3D
var elbow_l: Node3D
var legs := {}                  # hip_r, hip_l, knee_r, knee_l
var door: Node
var home: Vector3
var state := "out"
var state_time := 0.0
var out_left := 0.0
var gait := 0.0
var path: Array[Vector3] = []
var reach := 0.0
var in_time := 0.0
var can_talk := false
var dialogue: DialogueBox
var talk_hint: Label
var atmosphere: Node
var mutter_box: PanelContainer
var mutter_label: Label
var mutter_tween: Tween
var mutter_left := 0.0
var said_problem_once := false
var last_mutter := ""
var mutter_playing := false


func _ready() -> void:
	var face := ShaderMaterial.new()
	face.shader = FACE
	face.set_shader_parameter("portrait", PORTRAIT)
	for mesh_node in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh_node.mesh.get_surface_count():
			var source: Material = mesh_node.mesh.surface_get_material(i)
			if source and source.resource_name == "Face":
				mesh_node.set_surface_override_material(i, face)
	head = model.find_child("Head", true, false)
	shoulder_r = model.find_child("shoulder_r", true, false)
	elbow_r = model.find_child("elbow_r", true, false)
	shoulder_l = model.find_child("shoulder_l", true, false)
	elbow_l = model.find_child("elbow_l", true, false)
	shoulder_l.quaternion = REST_L_SHOULDER
	elbow_l.quaternion = REST_L_ELBOW
	for n in ["hip_r", "hip_l", "knee_r", "knee_l"]:
		legs[n] = model.find_child(n, true, false)
	home = position
	out_left = randf_range(20.0, 35.0)            # the first trip comes a little sooner
	mutter_left = randf_range(MUTTER_FIRST.x, MUTTER_FIRST.y)
	if Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--shots=")):
		out_left = INF                             # shots compare with Blender: she stays put
		mutter_left = INF
	door = get_parent().get_node_or_null("FrontDoor")
	_make_cigarette()
	exhale = _smoke(0.22, 160, 2.8, Vector3(0, -0.15, 1), 14.0, Vector2(0.35, 0.6), 0.4)
	exhale.emitting = false
	exhale.position = Vector3(0, 0.048, 0.125)          # just in front of the lips
	head.add_child(exhale)
	voice = AudioStreamPlayer3D.new()
	voice.name = "Voice"
	voice.position = Vector3(0, 1.5, 0.1)
	voice.unit_size = 5.0
	voice.max_distance = 30.0
	add_child(voice)
	feet = Footsteps.new()
	feet.name = "Feet"
	feet.stride = 0.95                        # same cycle as _step's leg swing
	feet.position = Vector3(0, 0.05, 0)
	feet.exclude = [get_rid()]
	feet.gain_db = -3.0
	feet.pitch_base = 1.12                    # lighter, smaller steps
	add_child(feet)
	tag.text = DISPLAY_NAME
	tag.visible = false
	_make_ui()
	_pose(0.0)
	wait = randf_range(2.0, 5.0)


func _make_ui() -> void:
	var ui_layer := CanvasLayer.new()
	ui_layer.name = "EwonkaUI"
	ui_layer.layer = 5
	add_child(ui_layer)
	talk_hint = Label.new()
	talk_hint.text = "[E]  Pogadaj z Ewonką"
	talk_hint.add_theme_font_size_override("font_size", 22)
	talk_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	talk_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	talk_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	talk_hint.offset_top = -120
	talk_hint.visible = false
	ui_layer.add_child(talk_hint)
	var mutter_wrap := CenterContainer.new()
	mutter_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mutter_wrap.anchor_left = 0.0
	mutter_wrap.anchor_right = 1.0
	mutter_wrap.anchor_top = 1.0
	mutter_wrap.anchor_bottom = 1.0
	mutter_wrap.grow_vertical = Control.GROW_DIRECTION_BEGIN
	mutter_wrap.offset_bottom = -156
	ui_layer.add_child(mutter_wrap)
	mutter_box = PanelContainer.new()
	mutter_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.02, 0.02, 0.72)
	style.border_color = Color(1.0, 1.0, 1.0, 0.16)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(10)
	style.content_margin_left = 16
	style.content_margin_right = 16
	mutter_box.add_theme_stylebox_override("panel", style)
	mutter_box.modulate.a = 0.0
	mutter_box.visible = false
	mutter_wrap.add_child(mutter_box)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	mutter_box.add_child(row)
	var who := Label.new()
	who.text = "Ewonka:"
	who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	who.add_theme_font_size_override("font_size", 19)
	who.add_theme_color_override("font_color", Color(0.85, 0.72, 0.42))
	row.add_child(who)
	mutter_label = Label.new()
	mutter_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mutter_label.add_theme_font_size_override("font_size", 19)
	mutter_label.add_theme_color_override("font_color", Color(0.95, 0.94, 0.90))
	row.add_child(mutter_label)


func _make_cigarette() -> void:
	var stick := Node3D.new()
	cigarette = stick
	stick.position = FILTER
	stick.rotation.z = PI / 2                       # cylinder axis Y -> along -X
	elbow_r.add_child(stick)
	var paper := CylinderMesh.new()
	paper.top_radius = 0.0042; paper.bottom_radius = 0.0042; paper.height = LENGTH - 0.022
	paper.radial_segments = 10; paper.rings = 1
	var white := StandardMaterial3D.new(); white.albedo_color = Color(0.92, 0.91, 0.88); white.roughness = 0.7
	var p := MeshInstance3D.new(); p.mesh = paper; p.material_override = white
	p.position = Vector3(0, 0.022 + (LENGTH - 0.022) / 2, 0)
	stick.add_child(p)
	var filter := CylinderMesh.new()
	filter.top_radius = 0.0043; filter.bottom_radius = 0.0043; filter.height = 0.022
	filter.radial_segments = 10; filter.rings = 1
	var cork := StandardMaterial3D.new(); cork.albedo_color = Color(0.78, 0.5, 0.25); cork.roughness = 0.6
	var f := MeshInstance3D.new(); f.mesh = filter; f.material_override = cork
	f.position = Vector3(0, 0.011, 0)
	stick.add_child(f)
	var tip := SphereMesh.new(); tip.radius = 0.0045; tip.height = 0.006; tip.radial_segments = 10; tip.rings = 4
	ember_mat = StandardMaterial3D.new()
	ember_mat.albedo_color = Color(0.25, 0.22, 0.2)
	ember_mat.emission_enabled = true
	ember_mat.emission = Color(1.0, 0.32, 0.05)
	ember = MeshInstance3D.new(); ember.mesh = tip; ember.material_override = ember_mat
	ember.position = Vector3(0, LENGTH, 0)
	stick.add_child(ember)
	var stream := _smoke(0.12, 120, 4.5, Vector3(0, 1, 0), 8.0, Vector2(0.03, 0.07), 0.0)
	stream.position = Vector3(0, LENGTH + 0.004, 0)
	stick.add_child(stream)


func _smoke(opacity: float, amount: int, life: float, dir: Vector3, spread: float, speed: Vector2, damping: float) -> GPUParticles3D:
	# GPU particles: CPUParticles3D in Godot 4.8 drew a black dot at the emitter (seen in an isolated test)
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5); tex.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0))
	tex.gradient = g
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var quad := QuadMesh.new(); quad.size = Vector2(0.035, 0.035); quad.material = m
	var pm := ParticleProcessMaterial.new()
	pm.direction = dir
	pm.spread = spread
	pm.initial_velocity_min = speed.x
	pm.initial_velocity_max = speed.y
	pm.damping_min = damping
	pm.damping_max = damping * 1.4
	pm.gravity = Vector3(0, 0.05, 0)
	pm.angle_min = -180.0; pm.angle_max = 180.0
	pm.angular_velocity_min = -30.0; pm.angular_velocity_max = 30.0
	pm.scale_min = 0.5; pm.scale_max = 0.9
	var grow := Curve.new(); grow.add_point(Vector2(0, 0.3)); grow.add_point(Vector2(1, 4.0))
	var grow_tex := CurveTexture.new(); grow_tex.curve = grow
	pm.scale_curve = grow_tex
	var fade := Gradient.new()
	fade.set_color(0, Color(0.86, 0.87, 0.9, 0.0))
	fade.set_color(1, Color(0.8, 0.82, 0.85, 0.0))
	fade.add_point(0.12, Color(0.86, 0.87, 0.9, opacity))
	var fade_tex := GradientTexture1D.new(); fade_tex.gradient = fade
	pm.color_ramp = fade_tex
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	pm.turbulence_noise_scale = 3.0
	pm.turbulence_influence_min = 0.02
	pm.turbulence_influence_max = 0.06
	var ps := GPUParticles3D.new()
	ps.process_material = pm
	ps.draw_pass_1 = quad
	ps.amount = amount
	ps.lifetime = life
	ps.local_coords = false
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ps.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))
	return ps

func _pose(t: float) -> void:
	var e := t * t * (3.0 - 2.0 * t)
	shoulder_r.quaternion = REST_R_SHOULDER.slerp(DRAG_R_SHOULDER, e)
	elbow_r.quaternion = REST_R_ELBOW.slerp(DRAG_R_ELBOW, e)


func _process(delta: float) -> void:
	if state != "out":
		can_talk = false
		talk_hint.visible = false
		_hide_mutter()
		_trip(delta)
		return
	var talking := dialogue != null
	if not talking and not can_talk:
		out_left -= delta
	if out_left <= 0.0 and not talking and not can_talk and clock < wait and door and door.ready_done:
		_enter("turn_in")
		return
	clock += delta
	var glow := 1.2 + 0.4 * sin(clock * 3.1)
	var raise := 0.0
	var c := clock - wait
	if c < 0.0:
		raise = 0.0
		exhale.emitting = false
	elif c < RAISE:
		raise = c / RAISE
	elif c < RAISE + DRAW:
		raise = 1.0
		glow = 6.0 + 2.0 * sin(c * 9.0)
	elif c < RAISE + DRAW + LOWER:
		raise = 1.0 - (c - RAISE - DRAW) / LOWER
		exhale.emitting = c > RAISE + DRAW + 0.35
	elif c < RAISE + DRAW + LOWER + EXHALE:
		exhale.emitting = true
	else:
		exhale.emitting = false
		clock = 0.0
		wait = randf_range(7.0, 11.0)
	_pose(raise)
	ember_mat.emission_energy_multiplier = glow
	_look(delta, raise, talking)


func _look(delta: float, raise: float, talking: bool) -> void:
	var camera := get_viewport().get_camera_3d()
	var want := 0.0
	var pitch := 0.12 * raise                      # bows her head a little to the cigarette
	var modal_open := not get_tree().get_nodes_in_group("modal").is_empty()
	can_talk = false
	if camera:
		var eye := to_local(camera.global_position) - Vector3.UP * 1.5
		var dist := eye.length()
		var flat := Vector2(eye.x, eye.z).length()
		var near := dist < 5.0 and eye.z > 0.3
		tag.visible = dist < 4.0 and not talking
		if not talking and not modal_open:
			if not opening_dialogue and not greeted and dist < TALK_DISTANCE and eye.z > 0.3:
				greeted = true
				voice.stream = LINES.pick_random()
				voice.play()
			elif greeted and dist > LEAVE_DISTANCE:
				greeted = false
			can_talk = eye.z > 0.15 and flat < TALK_DISTANCE and absf(eye.y) < 2.2
		if near or talking:
			want = clampf(atan2(eye.x, eye.z), -0.9, 0.9) * (1.0 - 0.6 * raise)
		_update_mutter(delta, dist, talking or modal_open or opening_dialogue)
	else:
		_hide_mutter()
	talk_hint.visible = can_talk
	head_yaw = lerpf(head_yaw, want, clampf(delta * 3.0, 0.0, 1.0))
	head.quaternion = Quaternion(Vector3.UP, head_yaw) * Quaternion(Vector3.RIGHT, pitch)


func _current_mode() -> String:
	if atmosphere == null:
		atmosphere = get_parent().get_node_or_null("Atmosphere")
	if atmosphere == null:
		return "day"
	var m = atmosphere.get("mode")
	return String(m) if m != null else "day"


func _update_mutter(delta: float, dist: float, blocked: bool) -> void:
	if blocked or dist > MUTTER_DISTANCE + 4.0:
		_hide_mutter()
		return
	if dist > MUTTER_DISTANCE or mutter_box.visible or voice.playing:
		return
	mutter_left -= delta
	if mutter_left <= 0.0:
		_show_mutter(_pick_mutter())
		mutter_left = randf_range(MUTTER_INTERVAL.x, MUTTER_INTERVAL.y)


func _pick_mutter() -> String:
	if not said_problem_once:
		said_problem_once = true
		last_mutter = PROBLEM_LINE
		return PROBLEM_LINE
	if last_mutter != PROBLEM_LINE and randf() < 0.45:
		last_mutter = PROBLEM_LINE
		return PROBLEM_LINE
	var pool: Array[String] = []
	for line: String in MUTTER_LINES:
		if line != last_mutter and (_luna_in() or not line.contains("drapać")):      # nobody scratches at the door while she is out
			pool.append(line)
	var chosen: String = pool.pick_random() if not pool.is_empty() else PROBLEM_LINE
	last_mutter = chosen
	return chosen


func _show_mutter(line: String) -> void:
	mutter_label.text = "„" + line + "”"
	mutter_box.visible = true
	mutter_box.modulate.a = 0.0
	var stem := "mutter_problem"
	if line != PROBLEM_LINE:
		var idx := MUTTER_LINES.find(line)
		stem = "mutter_%d" % (idx + 1) if idx >= 0 else ""
	if stem != "" and voice and not voice.playing:
		var path := MUTTER_VOICE_DIR + "%s_%d.mp3" % [stem, randi_range(1, 2)]
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			if stream:
				voice.stream = stream
				voice.play()
				mutter_playing = true
	if mutter_tween:
		mutter_tween.kill()
	mutter_tween = create_tween()
	mutter_tween.tween_property(mutter_box, "modulate:a", 1.0, 0.25)
	mutter_tween.tween_interval(MUTTER_HOLD)
	mutter_tween.tween_property(mutter_box, "modulate:a", 0.0, 0.55)
	mutter_tween.tween_callback(func():
		mutter_box.visible = false
		mutter_playing = false)


func _hide_mutter() -> void:
	if mutter_playing and voice:
		voice.stop()
	mutter_playing = false
	if mutter_tween:
		mutter_tween.kill()
		mutter_tween = null
	if mutter_box:
		mutter_box.visible = false
		mutter_box.modulate.a = 0.0


## E next to her opens the conversation. _input runs before the player's _unhandled_input,
## so here E talks instead of jumping to the east viewpoint.
func _input(e: InputEvent) -> void:
	if can_talk and e.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		start_dialogue()


func start_dialogue() -> void:
	var mode_now := _current_mode()
	var path: String = DIALOGUE_FILES.get(mode_now, DIALOGUE_FILE)
	if opening_dialogue:
		path = "res://characters/ewonka/dialogue_opening.json"
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_error("Cannot read " + path)
		return
	var camera := get_viewport().get_camera_3d()
	var who: Node = camera.get_parent() if camera and camera.get_parent() is CharacterBody3D else null
	voice.stop()
	_hide_mutter()
	can_talk = false
	talk_hint.visible = false
	dialogue = DialogueBox.new()
	add_child(dialogue)
	dialogue.closed.connect(_on_dialogue_closed)
	dialogue.open(data, path.get_base_dir(), voice, who)


func _on_dialogue_closed() -> void:
	voice.stop()
	if opening_dialogue and dialogue.node_id == "jacek":
		opening_dialogue = false
		memories_recovered.emit()
	dialogue = null
	greeted = true
	mutter_left = randf_range(12.0, 24.0)


# ---------------------------------------------------------------- trips into the house
func _enter(next: String) -> void:
	state = next
	state_time = 0.0
	match next:
		"turn_in":
			tag.visible = false
			can_talk = false
			talk_hint.visible = false
			_hide_mutter()
			head_yaw = 0.0
			head.quaternion = Quaternion.IDENTITY
			exhale.emitting = false
			_pose(0.0)
		"to_door":
			path = [DOOR_STOP]
		"walk_in":
			path = [INSIDE]
		"inside":
			in_time = randf_range(IN_TIME.x, IN_TIME.y)
			visible = false
			$Collision.disabled = true
			door.swing(0.0, 1.4)
		"open_out":
			visible = true
			position = INSIDE
			rotation.y = 0.0
			cigarette.visible = true               # a fresh one
			door.swing(1.0, 1.3)
		"walk_out":
			path = [DOOR_STOP + Vector3(0, 0, -0.2), home]
		"close_out":
			$Collision.disabled = false
			door.swing(0.0, 1.5)
		"out":
			rotation.y = 0.0
			clock = 0.0
			wait = randf_range(3.0, 6.0)
			out_left = randf_range(OUT_TIME.x, OUT_TIME.y)


func _trip(delta: float) -> void:
	state_time += delta
	match state:
		"turn_in":                                # half a turn on the spot, small steps
			rotation.y = lerp_angle(0.0, PI, smoothstep(0.0, 1.0, state_time / 1.1))
			_step(delta * 0.25)
			if state_time >= 1.1:
				_enter("to_door")
		"to_door":
			if _walk(delta):
				_enter("open_in")
		"open_in":                                # reach for the handle, push the door open
			reach = clampf(state_time / 0.6, 0.0, 1.0) if state_time < 1.6 else clampf(1.0 - (state_time - 1.6) / 0.5, 0.0, 1.0)
			if state_time >= 0.5 and not door.is_open() and door.angle > -0.05:
				door.swing(1.0, 1.3)
				cigarette.visible = false          # put out on the step before going in
			if state_time >= 2.1 and (_luna_in() or state_time > DOG_PATIENCE):
				_enter("walk_in")
		"walk_in":
			var done := _walk(delta)
			if position.z < 1.8 and door.angle < -1.0 and not door.tween.is_running():
				door.swing(0.0, 1.4)
			if done:
				_enter("inside")
		"inside":
			if state_time >= in_time:
				_enter("open_out")
		"open_out":                               # the door opens from inside: Luna shoots out
			if state_time >= 1.6:
				_enter("walk_out")
		"walk_out":
			if _walk(delta):
				_enter("close_out")
		"close_out":
			_settle(delta)
			rotation.y = lerp_angle(rotation.y, 0.0, clampf(delta * 4.0, 0.0, 1.0))   # face the street again
			if state_time >= 1.6:
				_enter("out")
	_reach_pose()
	ember_mat.emission_energy_multiplier = 1.2


func _luna_in() -> bool:
	return door == null or door.luna == null or door.luna.is_home()


## Walks along `path` (parent coordinates), turning to face the way she goes. True when there.
func _walk(delta: float) -> bool:
	if path.is_empty():
		_settle(delta)
		return true
	var to := path[0] - position
	to.y = 0.0
	var dist := to.length()
	var step := WALK_SPEED * delta
	if dist <= step:
		position = Vector3(path[0].x, position.y, path[0].z)
		path.pop_front()
		_step(step)
		return path.is_empty()
	position += to / dist * step
	rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), clampf(delta * 6.0, 0.0, 1.0))
	_step(step)
	return false


## Leg swing for `dist` metres walked (model faces +Z: a forward swing is a negative X turn of the hip).
func _step(dist: float) -> void:
	gait = fmod(gait + dist / 0.95 * TAU, TAU)
	feet.walked(dist)
	var sw := sin(gait)
	for side in [["r", 1.0], ["l", -1.0]]:
		var ls: float = sw * side[1]
		legs["hip_" + side[0]].rotation.x = -0.36 * ls
		legs["knee_" + side[0]].rotation.x = 0.08 + 0.6 * maxf(0.0, cos(gait) * side[1]) * maxf(0.0, -ls + 0.4)
	model.position.y = -0.008 * absf(cos(gait))


func _settle(delta: float) -> void:
	var k := clampf(delta * 6.0, 0.0, 1.0)
	for n in legs:
		legs[n].rotation.x = lerpf(legs[n].rotation.x, 0.0, k)
	model.position.y = lerpf(model.position.y, 0.0, k)


func _reach_pose() -> void:
	var e := reach * reach * (3.0 - 2.0 * reach)
	shoulder_l.quaternion = REST_L_SHOULDER.slerp(REACH_L_SHOULDER, e)
	elbow_l.quaternion = REST_L_ELBOW.slerp(REACH_L_ELBOW, e)
