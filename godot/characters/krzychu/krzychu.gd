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
var stare := 0.0
var since_stare_line := STARE_COOLDOWN
var can_talk := false
var dialogue: DialogueBox
var talk_hint: Label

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

func _process(delta: float) -> void:
	elapsed += delta
	wave_time += delta
	var camera := get_viewport().get_camera_3d()
	if camera == null: return
	var eye := to_local(camera.global_position) - Vector3.UP*1.65
	var distance := eye.length()
	var in_front := eye.z > 0.0
	var watching := in_front and distance < 6.0
	if not nearby and in_front and distance < 3.8:
		nearby = true
		wave_time = 0.0
		voice.stream = LINES.pick_random()          # he shouts while he waves
		voice.play()
	elif distance > 5.0:
		nearby = false
	tag.visible = watching and distance < 4.5
	var talking := dialogue != null
	var flat := Vector2(eye.x, eye.z)
	can_talk = not talking and in_front and flat.length() < TALK_DISTANCE
	talk_hint.visible = can_talk
	if not talking:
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
	arm.rotation.z = -.04 - wave*1.1
	arm.rotation.x = -.17 - wave*.36
	forearm.rotation.x = -.22 - .16*wave
	forearm.rotation.z = -wave*(1.71+.30*sin(9.8*wave_time))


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
