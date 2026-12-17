## Pani Halinka, the shop assistant behind the counter of GS nr 22 (model: build_halinka.py).
## She stands with her arms crossed, follows customers with her head and is rude to everyone.
## Barks (voice.json, subtitled at the bottom of the screen):
##   - "Drzwi zamykać!" now and then when the player walks in,
##   - "Czego?" when he comes up to the counter,
##   - every 14-26 s while he hangs about inside ("Nie macać towaru!" only when he is at the shelves),
##   - "Znowu majonez?" when Marysia reaches the counter.
## E at the counter opens dialogue.json, starting at start / start_fog / start_night by the hour.
extends StaticBody3D

const DISPLAY_NAME := "Pani Halinka"
const VOICE_DIR := "res://characters/halinka/voice/"
const DIALOGUE_FILE := "res://characters/halinka/dialogue.json"
const STARTS := {"day": "start", "fog": "start_fog", "night": "start_night"}
const ROOM := AABB(Vector3(-155.56, 0.12, 6.35), Vector3(9.0, 2.83, 10.0))   # same as shop_interior.gd
const COUNTER_X := -153.0                # customer side of the counter
const MARYSIA_SPOT := Vector2(-152.45, 10.75)
const TALK_DISTANCE := 2.7               # from her, in xz, on the customer side
const HEAD_HEIGHT := 1.5
const BARKS := {
	"czego": "Czego?",
	"zeszyt": "Na zeszyt nie daję!",
	"drzwi": "Drzwi zamykać! Nie w stodole!",
	"macac": "Nie macać towaru! Nie macać!",
	"drobne": "Drobne proszę. Reszty nie mam.",
	"zamykam": "Szybciej, szybciej, bo zamykam.",
	"nie_ma": "Nie ma.",
	"majonez": "Znowu majonez? Jeden? No jasne, że jeden.",
}
const IDLE_BARKS := ["zeszyt", "drobne", "zamykam", "nie_ma"]
const IDLE_INTERVAL := Vector2(14.0, 26.0)

@onready var model: Node3D = $Model
@onready var tag: Label3D = $Nameplate
var head: Node3D
var torso: Node3D
var joints := {}                 # name -> [node, rest quaternion]
var voice: AudioStreamPlayer3D
var dialogue: DialogueBox
var can_talk := false
var talk_hint: Label
var sub_box: PanelContainer
var sub_label: Label
var sub_tween: Tween
var was_inside := false
var enter_left := -1.0
var greeted := false
var idle_left := 0.0
var last_bark := ""
var marysia: Node3D
var marysia_greeted := false
var marysia_left := -1.0
var atmosphere: Node
var clock := 0.0
var head_yaw := 0.0
var head_pitch := 0.0
var glance_left := 3.0
var glance_yaw := 0.0


func _ready() -> void:
	head = model.find_child("Head", true, false)
	torso = model.find_child("Torso", true, false)
	for n in ["Torso", "Head", "shoulder_r", "elbow_r", "shoulder_l", "elbow_l"]:
		var j: Node3D = model.find_child(n, true, false)
		joints[n] = [j, j.quaternion]
	voice = AudioStreamPlayer3D.new()
	voice.name = "Voice"
	voice.position = Vector3(0, HEAD_HEIGHT, -0.1)
	voice.unit_size = 4.0
	voice.max_distance = 25.0
	add_child(voice)
	tag.text = DISPLAY_NAME
	tag.visible = false
	idle_left = randf_range(IDLE_INTERVAL.x, IDLE_INTERVAL.y)
	marysia = get_parent().get_node_or_null("Marysia")
	_make_ui()


func _make_ui() -> void:
	var ui_layer := CanvasLayer.new()
	ui_layer.name = "HalinkaUI"
	ui_layer.layer = 5
	add_child(ui_layer)
	talk_hint = Label.new()
	talk_hint.text = "[E]  Zagadaj do ekspedientki"
	talk_hint.add_theme_font_size_override("font_size", 22)
	talk_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	talk_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	talk_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	talk_hint.offset_top = -120
	talk_hint.visible = false
	ui_layer.add_child(talk_hint)
	var wrap := CenterContainer.new()
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.anchor_left = 0.0
	wrap.anchor_right = 1.0
	wrap.anchor_top = 1.0
	wrap.anchor_bottom = 1.0
	wrap.grow_vertical = Control.GROW_DIRECTION_BEGIN
	wrap.offset_bottom = -156
	ui_layer.add_child(wrap)
	sub_box = PanelContainer.new()
	sub_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.02, 0.02, 0.72)
	style.border_color = Color(1.0, 1.0, 1.0, 0.16)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(10)
	style.content_margin_left = 16
	style.content_margin_right = 16
	sub_box.add_theme_stylebox_override("panel", style)
	sub_box.visible = false
	wrap.add_child(sub_box)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	sub_box.add_child(row)
	var who := Label.new()
	who.text = "Ekspedientka:"
	who.add_theme_font_size_override("font_size", 19)
	who.add_theme_color_override("font_color", Color(0.85, 0.72, 0.42))
	row.add_child(who)
	sub_label = Label.new()
	sub_label.add_theme_font_size_override("font_size", 19)
	sub_label.add_theme_color_override("font_color", Color(0.95, 0.94, 0.90))
	row.add_child(sub_label)


func _process(delta: float) -> void:
	clock += delta
	var camera := get_viewport().get_camera_3d()
	var talking := dialogue != null
	var modal_open := not get_tree().get_nodes_in_group("modal").is_empty()
	var look_at := Vector3.INF
	can_talk = false
	if camera:
		var cam := camera.global_position
		var inside := ROOM.has_point(cam)
		var eye := to_local(cam) - Vector3.UP * HEAD_HEIGHT
		var flat := Vector2(eye.x, eye.z).length()
		var at_counter := inside and cam.x > COUNTER_X and flat < TALK_DISTANCE
		if inside and not was_inside:
			enter_left = 0.8
			idle_left = randf_range(IDLE_INTERVAL.x, IDLE_INTERVAL.y)
		was_inside = inside
		if not talking and not modal_open:
			if enter_left > 0.0:
				enter_left -= delta
				if enter_left <= 0.0 and randf() < 0.6:
					bark("drzwi")
			if at_counter and not greeted:
				greeted = true
				bark("czego", true)
			elif greeted and not inside:
				greeted = false
			if inside:
				idle_left -= delta
				if idle_left <= 0.0:
					var pool: Array = IDLE_BARKS.duplicate()
					if flat > 3.6:
						pool.append("macac")
						pool.append("macac")
					pool.erase(last_bark)
					bark(pool.pick_random())
					idle_left = randf_range(IDLE_INTERVAL.x, IDLE_INTERVAL.y)
			can_talk = at_counter
		tag.visible = inside and flat < 4.5 and not talking
		if talking or (inside and flat < 7.0):
			look_at = cam
	talk_hint.visible = can_talk
	var m := _marysia(delta)
	if look_at == Vector3.INF and m != Vector3.INF:
		look_at = m
	_animate(delta, look_at)


## Marysia at the counter: greets her once per visit, returns her head position to look at.
func _marysia(delta: float) -> Vector3:
	if marysia == null:
		return Vector3.INF
	var state = marysia.get("state")
	var here: bool = marysia.visible and state == "in_shop" \
		and Vector2(marysia.global_position.x, marysia.global_position.z).distance_to(MARYSIA_SPOT) < 0.8
	if not here:
		marysia_greeted = false
		marysia_left = -1.0
		return Vector3.INF
	if not marysia_greeted:
		marysia_greeted = true
		marysia_left = 0.9
	if marysia_left > 0.0:
		marysia_left -= delta
		if marysia_left <= 0.0 and dialogue == null:
			bark("majonez", true)
	return marysia.global_position + Vector3.UP * 1.45


func _animate(delta: float, target: Vector3) -> void:
	var want_yaw := 0.0
	var want_pitch := -0.22                       # looks down at the counter when nobody is there
	if target != Vector3.INF:
		var e := to_local(target) - Vector3.UP * HEAD_HEIGHT
		var flat := Vector2(e.x, e.z).length()
		want_yaw = clampf(atan2(-e.x, -e.z), -1.0, 1.0)
		want_pitch = clampf(atan2(e.y, flat), -0.45, 0.35)
	else:
		glance_left -= delta
		if glance_left <= 0.0:                    # now and then a bored look round the shop
			glance_yaw = randf_range(-0.7, 0.7) if glance_yaw == 0.0 else 0.0
			glance_left = randf_range(3.0, 7.0)
		want_yaw = glance_yaw
		if glance_yaw != 0.0:
			want_pitch = -0.05
	var speaking := voice.playing
	if speaking:
		want_pitch += 0.035 * sin(clock * 8.3) + 0.02 * sin(clock * 13.1)
		want_yaw += 0.03 * sin(clock * 5.7)
	var k := clampf(delta * 4.0, 0.0, 1.0)
	head_yaw = lerpf(head_yaw, want_yaw, k)
	head_pitch = lerpf(head_pitch, want_pitch, k)
	var j: Array = joints["Head"]
	j[0].quaternion = j[1] * Quaternion(Vector3.UP, 0.8 * head_yaw) * Quaternion(Vector3.RIGHT, head_pitch)
	# breathing, a slow weight shift, and the hands patting the forearms while she talks
	j = joints["Torso"]
	j[0].quaternion = j[1] * Quaternion(Vector3.RIGHT, 0.012 * sin(clock * 1.5)) \
		* Quaternion(Vector3.FORWARD, 0.018 * sin(clock * 0.31))
	model.rotation.y = 0.04 * sin(clock * 0.23) + 0.2 * head_yaw       # the body follows the head a little
	var pat := 0.07 * sin(clock * 6.0) if speaking else 0.0
	j = joints["elbow_r"]
	j[0].quaternion = j[1] * Quaternion(Vector3.RIGHT, pat)
	j = joints["elbow_l"]
	j[0].quaternion = j[1] * Quaternion(Vector3.RIGHT, -0.5 * pat)


## Says line `key` (voice/<key>_1|2.mp3) with a subtitle. Does nothing while she is already
## talking, unless `urgent` (then the current bark is cut off).
func bark(key: String, urgent := false) -> void:
	if dialogue != null or (voice.playing and not urgent):
		return
	var path := VOICE_DIR + "%s_%d.mp3" % [key, randi_range(1, 2)]
	var stream := load(path) as AudioStream
	if stream == null:
		push_warning("Missing " + path)
		return
	voice.stream = stream
	voice.play()
	last_bark = key
	_show_sub(BARKS.get(key, ""), stream.get_length())


func _show_sub(line: String, length: float) -> void:
	sub_label.text = "„" + line + "”"
	sub_box.visible = true
	sub_box.modulate.a = 0.0
	if sub_tween:
		sub_tween.kill()
	sub_tween = create_tween()
	sub_tween.tween_property(sub_box, "modulate:a", 1.0, 0.2)
	sub_tween.tween_interval(maxf(length, 1.2) + 0.8)
	sub_tween.tween_property(sub_box, "modulate:a", 0.0, 0.5)
	sub_tween.tween_callback(func(): sub_box.visible = false)


func _hide_sub() -> void:
	if sub_tween:
		sub_tween.kill()
		sub_tween = null
	sub_box.visible = false


func _current_mode() -> String:
	if atmosphere == null:
		atmosphere = get_parent().get_node_or_null("Atmosphere")
	if atmosphere == null:
		return "day"
	var m = atmosphere.get("mode")
	return String(m) if m != null else "day"


## E at the counter talks to her (runs before the player's _unhandled_input).
func _input(e: InputEvent) -> void:
	if can_talk and e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_E:
		get_viewport().set_input_as_handled()
		start_dialogue()


func start_dialogue() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(DIALOGUE_FILE))
	if not data is Dictionary:
		push_error("Cannot read " + DIALOGUE_FILE)
		return
	data["start"] = STARTS.get(_current_mode(), "start")
	var camera := get_viewport().get_camera_3d()
	var who: Node = camera.get_parent() if camera and camera.get_parent() is CharacterBody3D else null
	voice.stop()
	_hide_sub()
	can_talk = false
	talk_hint.visible = false
	dialogue = DialogueBox.new()
	add_child(dialogue)
	dialogue.closed.connect(_on_dialogue_closed)
	dialogue.open(data, DIALOGUE_FILE.get_base_dir(), voice, who)


func _on_dialogue_closed() -> void:
	dialogue = null
	greeted = true
	idle_left = randf_range(IDLE_INTERVAL.x, IDLE_INTERVAL.y)
