## Pani Halinka, the shop assistant behind the counter of GS nr 22 (model: build_halinka.py).
## She stands with her arms crossed, follows customers with her head and is rude to everyone.
## Barks (voice.json, subtitled at the bottom of the screen):
##   - "Drzwi zamykać!" now and then when the player walks in,
##   - "Czego?" when he comes up to the counter,
##   - every 14-26 s while he hangs about inside ("Nie macać towaru!" only when he is at the shelves),
## When Marianna (node "Marysia") reaches the counter the two of them play the scene in SCENE
## (lada/*.mp3, Marianna's lines from her own voice player): she asks for mayonnaise, gets lost in
## Polish, and finally finds exact change. Then `served` lets her go home. While the scene runs
## the player's barks and E are held back; an open dialogue pauses it.
## E at the counter opens dialogue.json, starting at start / start_fog / start_night by the hour.
## Buying and returning bottles is story/gear.gd's business.
extends StaticBody3D

const DISPLAY_NAME := "Pani Halinka"
const VOICE_DIR := "res://characters/halinka/voice/"
const DIALOGUE_FILE := "res://characters/halinka/dialogue.json"
const STARTS := {"day": "start", "fog": "start_fog", "night": "start_night"}
const ROOM := AABB(Vector3(-178.96, 0.12, 9.35), Vector3(9.0, 2.83, 10.0))   # shop_interior.gd: ROOM + MOVED
const COUNTER_X := -176.4                # customer side of the counter
const MARYSIA_SPOT := Vector2(-175.85, 13.75)
const SCENE_SUB_DISTANCE := 5.0         # metres from Marianna at the counter, inside the shop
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
}
const SCENE_DIR := "res://characters/halinka/lada/"
## [who, file key, subtitle]; "m" = Marianna, "h" = Halinka. The jar goes into Marianna's hand
## after the coins land, and she flaps her elbows like a hen on FLAP_KEY.
const SCENE := [
	["m", "m_masz", "Masz majonez?"],
	["h", "h_masz", "Znowu ty? Nie „masz”, tylko „ma pani”. Duży czy mały?"],
	["m", "m_ma_pani", "Ma pani... majonez? Duży... mały... Średni!"],
	["h", "h_sredni", "Średniego nie ma. Jest duży i jest mały."],
	["m", "m_jajko", "To ten... z jajko! Jajko! Kura robi... ko-ko-ko!"],
	["h", "h_kokocze", "Niech mi pani tu nie kokocze! Wszystkie są z jajka! Duży czy mały?!"],
	["m", "m_jeden", "Jeden! Jeden majonez. Duży... jak mały."],
	["h", "h_cena", "Matko Boska... Duży. Cztery dziewięćdziesiąt."],
	["m", "m_sto", "Cztery... dziewięć... dziesiąt? Ja mam sto złotych!"],
	["h", "h_sto", "Sto?! Za majonez? A drobnych to nie ma?"],
	["m", "m_drobne", "Drobne? Co to jest drobne? Ja nie rozumiem... Tá bom, tá bom."],
	["m", "payment", "[Kładzie na ladzie 4,90 zł]"],
	["m", "m_obrigada", "Obrigada! Dziękuję! Jutro... jeden majonez!"],
	["h", "h_jezus", "Jezus Maria..."],
]
const PAY_KEY := "payment"
const PRICE := 490
const CHANGE := [200, 200, 50, 20, 20] # grosze
const COIN_SOUND := preload("res://characters/halinka/lada/drobne.wav")
const FLAP_KEY := "m_jajko"
const SCENE_GAP := 0.35                  # pause between two lines
const NAMES := {"h": "Ekspedientka:", "m": "Marianna:"}
const NAME_COLORS := {"h": Color(0.85, 0.72, 0.42), "m": Color(0.55, 0.82, 0.62)}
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
var sub_who: Label
var sub_tween: Tween
var was_inside := false
var enter_left := -1.0
var greeted := false
var idle_left := 0.0
var last_bark := ""
var marysia: Node3D
var scene_step := -1             # next SCENE line; -1 = Marianna not at the counter, SCENE.size() = last line playing
var scene_wait := 0.0
var coins: Array[MeshInstance3D] = []
var paid := 0
var clink: AudioStreamPlayer3D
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
	clink = AudioStreamPlayer3D.new()
	clink.stream = COIN_SOUND
	clink.max_distance = 12.0
	clink.bus = &"SFX"
	add_child(clink)
	clink.global_position = Vector3(-176.403, 0.977, 13.89)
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
	sub_box.add_to_group("remark")                    # ui/caption.gd keeps clear of it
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
	sub_who = Label.new()
	sub_who.add_theme_font_size_override("font_size", 19)
	row.add_child(sub_who)
	sub_label = Label.new()
	sub_label.add_theme_font_size_override("font_size", 19)
	sub_label.add_theme_color_override("font_color", Color(0.95, 0.94, 0.90))
	row.add_child(sub_label)


func _process(delta: float) -> void:
	clock += delta
	var camera := get_viewport().get_camera_3d()
	var talking := dialogue != null
	var modal_open := not get_tree().get_nodes_in_group("modal").is_empty()
	var busy := _serving()     # serving Marianna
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
		if not talking and not modal_open and not busy:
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
		if talking or (inside and flat < 7.0 and not busy):
			look_at = cam
	talk_hint.visible = can_talk
	var m := _marysia(delta)
	# The sale keeps going off-screen. Recheck even mid-line when the player walks in or out.
	if sub_tween and sub_tween.is_running():
		sub_box.visible = camera != null and not modal_open and _in_subtitle_range(camera.global_position)
	if m != Vector3.INF and (busy or look_at == Vector3.INF):
		look_at = m
	_animate(delta, look_at)


## Marianna at the counter: runs SCENE once per visit, returns her head position to look at.
func _marysia(delta: float) -> Vector3:
	if marysia == null:
		return Vector3.INF
	var state = marysia.get("state")
	var here: bool = marysia.visible and state == "in_shop" \
		and Vector2(marysia.global_position.x, marysia.global_position.z).distance_to(MARYSIA_SPOT) < 0.8
	if not here:
		if scene_step >= 0:
			scene_step = -1
			marysia.set("look_target", Vector3.INF)
			marysia.set("paying", false)
			for coin in coins:
				coin.queue_free()
			coins.clear()
			paid = 0
		return Vector3.INF
	if scene_step < 0:
		scene_step = 0
		scene_wait = 0.9
	var target := marysia.global_position + Vector3.UP * 1.45
	if not _serving() or dialogue != null:
		return target
	marysia.set("look_target", global_position + Vector3.UP * HEAD_HEIGHT)
	scene_wait -= delta
	if marysia.get("paying"):
		_count_change()
	if scene_wait > 0.0 or voice.playing or marysia.get("voice").playing or clink.playing:
		return target
	if marysia.get("paying"):
		marysia.set("paying", false)
		marysia.get("jar").visible = paid == PRICE
	if scene_step < SCENE.size():
		scene_wait = _scene_line(SCENE[scene_step]) + SCENE_GAP
		scene_step += 1
	else:
		scene_wait = -1.0
		marysia.set("look_target", Vector3.INF)
		marysia.set("served", true)
	return target


func _serving() -> bool:
	return scene_step >= 0 and not marysia.get("served")


func _count_change() -> void:
	# Leave time to reach across the counter, then match the five impacts in drobne.wav.
	var elapsed := 1.6 + SCENE_GAP - scene_wait
	while coins.size() < CHANGE.size() and elapsed >= 0.6 + coins.size() * 0.14:
		var i := coins.size()
		if i == 0:
			clink.play()
		var coin := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.height = 0.003
		disc.top_radius = [0.012, 0.012, 0.010, 0.009, 0.009][i]
		disc.bottom_radius = disc.top_radius
		disc.radial_segments = 20
		var metal := StandardMaterial3D.new()
		metal.albedo_color = Color("e4b458") if CHANGE[i] == 200 else Color("d8dce2")
		metal.metallic = 0.65
		metal.roughness = 0.32
		disc.material = metal
		coin.mesh = disc
		add_child(coin)
		coin.global_position = clink.global_position + Vector3(-0.032 * (i % 2), 0.0, (i - 2) * 0.031)
		coins.append(coin)
		paid += CHANGE[i]


func _scene_line(line: Array) -> float:
	var key: String = line[1]
	last_bark = key
	if key == PAY_KEY:
		marysia.set("paying", true)
		_show_sub(line[2], 1.6, line[0])
		sub_label.text = line[2]
		return 1.6
	var path := SCENE_DIR + "%s_%d.mp3" % [key, randi_range(1, 2)]
	var stream := load(path) as AudioStream
	if stream == null:
		push_warning("Missing " + path)
		return 1.5
	var length := stream.get_length()
	var player: AudioStreamPlayer3D = voice if line[0] == "h" else marysia.get("voice")
	if player == null:
		player = voice
	player.stream = stream
	player.play()
	if key == FLAP_KEY:
		marysia.set("flap", length)
	_show_sub(line[2], length, line[0])
	return length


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
	if _serving() or dialogue != null or (voice.playing and not urgent):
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


func _in_subtitle_range(eye: Vector3) -> bool:
	if not ROOM.has_point(eye):
		return false
	# Halinka's ordinary greetings are addressed to customers anywhere in the shop.
	return BARKS.has(last_bark) or Vector2(eye.x, eye.z).distance_to(MARYSIA_SPOT) <= SCENE_SUB_DISTANCE


func _show_sub(line: String, length: float, who := "h") -> void:
	sub_who.text = NAMES[who]
	sub_who.add_theme_color_override("font_color", NAME_COLORS[who])
	sub_label.text = "„" + line + "”"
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
	if can_talk and e.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		start_dialogue()


func start_dialogue() -> void:
	if _serving():
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(DIALOGUE_FILE))
	if not data is Dictionary:
		push_error("Cannot read " + DIALOGUE_FILE)
		return
	data["start"] = STARTS.get(_current_mode(), "start")
	get_parent().get_node("Gear").serve(data)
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
