## Marysia (characters/marysia, built by build_marysia.py; hair and clothes from the
## user's photos, the face modelled).
## A Brazilian girl who lives at Ewonka's. By day she goes from Ewonka's front door out through the
## garden gate and west along the main street (about 146 m) to the shop, muttering "jeden majonez...
## kupić majonez" to herself, goes in, buys the jar at the counter (the conversation with the shop
## assistant is run by characters/halinka/halinka.gd, which sets `served`), and walks back home.
## She stops for the player (says "Oi! Przepraszam..." or invites a chat), shows ambient subtitles,
## and opens a voiced [E] conversation (day / day with jar / fog / night). In fog or at night she
## hurries home and stays inside until day, though the player can still catch her and press [E].
## Uses Ewonka's door (sibling node "FrontDoor") only when Ewonka is not passing through it.
## Every second time she goes out with the dog Pingo to the pitch instead (state "dog_walk", dog_walk.gd);
## --pingo starts the game with that walk.
## Stays put in --shots runs.
extends Node3D

const LookedAt = preload("res://characters/looked_at.gd")
const DISPLAY_NAME := "Marysia"

const SPEED := 1.08                              # m/s, a steady errand pace
const SHOP_SPEED := 1.60
const HURRY := 1.75                              # m/s, going home when the fog comes
const STRIDE := 1.22
const TURN := 3.6

# Route in Main coordinates (Godot). Ewonka's landing is at y 0.69; she stands at x 0.25, so
# Marysia passes on the left half of the door.
const INSIDE := Vector3(-0.15, 0.69, 1.1)
const DOORWAY := Vector3(-0.2, 0.69, 3.15)
const LANDING := Vector3(-0.3, 0.69, 3.75)
const OUT_PATH := [Vector3(-0.2, 0.0, 4.9), Vector3(0.0, 0.0, 5.7), Vector3(-0.6, 0.0, 6.9),
	Vector3(-9.0, 0.0, 7.3), Vector3(-56.5, 0.0, 7.6),
	Vector3(-100.0, 0.0, 7.7), Vector3(-141.0, 0.0, 7.7), Vector3(-164.4, 0.0, 10.95)]
const SHOP_DOOR := Vector3(-169.15, 0.0, 11.0)    # in front of the shop door (front at x -169.5)
const SHOP_YAW := PI / 2                         # facing -X, the door
const SHOP_IN := Vector3(-170.8, 0.0, 11.0)       # just inside the door (shop/shop_interior.gd)
const COUNTER := Vector3(-175.85, 0.0, 13.75)    # in front of the scale on the counter

const HOME_TIME := Vector2(35.0, 70.0)           # seconds at home between errands
const SHOP_TIME := Vector2(18.0, 35.0)           # seconds inside the shop
const MUTTER_GAP := Vector2(5.0, 10.0)           # seconds between muttered lines
const STOP_DISTANCE := 2.4
const RESUME_DISTANCE := 4.2
const TALK_DISTANCE := 3.2
const SUB_DISTANCE := 14.5
const HURRY_GAP := Vector2(9.0, 15.0)
const TALK_STATES := ["to_shop", "to_home", "stopped", "at_shop", "leave", "shop_in", "shop_out", "dog_walk"]

const DIALOGUE_FILES := {
	"day": "res://characters/marysia/dialogue.json",
	"fog": "res://characters/marysia/dialogue_fog.json",
	"night": "res://characters/marysia/dialogue_night.json",
}
const VOICE_DIR := "res://characters/marysia/voice/"

const MUTTER := [preload("res://characters/marysia/majonez_1.mp3"), preload("res://characters/marysia/majonez_2.mp3"),
	preload("res://characters/marysia/majonez_3.mp3"), preload("res://characters/marysia/majonez_4.mp3")]
const GREET := [preload("res://characters/marysia/oi_1.mp3"), preload("res://characters/marysia/oi_2.mp3")]
const GOT_IT := [preload("res://characters/marysia/mam_1.mp3"), preload("res://characters/marysia/mam_2.mp3")]

const LEGACY_SUBS := {
	"res://characters/marysia/majonez_1.mp3": "Jeden majonez… kupować… kupić majonez. Jeden majonez.",
	"res://characters/marysia/majonez_2.mp3": "Jeden majonez… kupować… kupić majonez. Jeden majonez.",
	"res://characters/marysia/majonez_3.mp3": "Majonez, majonez… jeden. Nie dwa. Jeden majonez. Kupić… kupić majonez.",
	"res://characters/marysia/majonez_4.mp3": "Majonez, majonez… jeden. Nie dwa. Jeden majonez. Kupić… kupić majonez.",
	"res://characters/marysia/oi_1.mp3": "Oi! Przepraszam… ja idę kupić majonez. Jeden majonez!",
	"res://characters/marysia/oi_2.mp3": "Oi! Przepraszam… ja idę kupić majonez. Jeden majonez!",
	"res://characters/marysia/mam_1.mp3": "Mam majonez! Jeden majonez… Tá bom, tá bom.",
	"res://characters/marysia/mam_2.mp3": "Mam majonez! Jeden majonez… Tá bom, tá bom.",
}
const EXTRA_MUTTERS := [
	["mutter_ewonka", "Ewonka mówi „zagepardzić”… ja nie widziałam żaden gepard. Tylko dym i Marian."],
	["mutter_drobne", "Sto złotych… nie, drobne! Baby money. Jak ja mam to policzyć?"],
]
const JAR_MUTTERS := [
	["mutter_jar", "Ten słoik jest ciężki… jak mój ex! Ale przynajmniej nie pyta gdzie jest masło."],
]
const EXTRA_GREETS := [
	["greet_polski", "Oi! Ty mówisz po polsku? Super, ja… pół na pół! Chcesz pogadać?"],
	["greet_port", "Przepraszam, nie masz trochę portugalski? Nie? Tá bom, próbujemy polski!"],
]
## To Pingo on the pitch; he throws himself at a molehill (dog_walk.gd).
const SEEK := [
	["pingo_szukaj", "Pingo! Szukaj kreta!"],
]
const HURRY_FOG := [
	["hurry_fog", "Do domu, szybko!"],
]
const HURRY_NIGHT := [
	["hurry_night", "Nie dziś, obrigada!"],
]

var parts := {}
var jar: Node3D
var body_col: StaticBody3D
var voice: AudioStreamPlayer3D
var feet: Footsteps
var tag: Label3D
var door: Node
var ewonka: Node
var atmosphere: Node

var state := "to_shop"           # home, open_out, leave, to_shop, at_shop, shop_in, in_shop, shop_out, to_home, open_in, enter, stopped, talk
var resume := "to_shop"
var resume_time := 0.0
var state_time := 0.0
var wait := 0.0
var path: Array[Vector3] = []
var phase := 0.0
var elapsed := 0.0
var mutter_left := 3.0
var hurry_left := 4.0
var greeted := false
var away := 0.0
var hurry := false
var frozen := false
var paying := false
var served := false              # set by the shop assistant after the last line
var look_target := Vector3.INF   # set by the shop assistant while they talk
var points := false              # her right arm stretched out: over there!
var flap := 0.0                  # seconds left of flapping her elbows like a hen ("ko-ko-ko")
var can_talk := false
var offers := false                      # could talk, but perhaps the player looks at somebody else (looked_at.gd)
var dialogue: DialogueBox
var talk_hint: Label
var sub_box: PanelContainer
var sub_label: Label
var sub_tween: Tween
var last_mutter_key := ""
var dog_walk: Node3D              # characters/marysia/dog_walk.gd, with Pingo
var skip: Array[RID] = []        # what her feet do not stand on


func _ready() -> void:
	var model: Node3D = preload("res://characters/marysia/marysia.glb").instantiate()
	model.name = "body"
	add_child(model)
	parts["body"] = model.find_child("MarysiaModel", true, false)
	parts["head"] = model.find_child("Head", true, false)
	for side: String in ["l", "r"]:
		for joint: String in ["hip_", "knee_", "shoulder_", "elbow_"]:
			parts[joint + side] = model.find_child(joint + side, true, false)
	jar = model.find_child("Majonez", true, false)
	jar.visible = false

	body_col = StaticBody3D.new()
	body_col.name = "Collision"
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.26
	cyl.height = 1.6
	cs.shape = cyl
	cs.position.y = 0.8
	body_col.add_child(cs)
	add_child(body_col)

	feet = Footsteps.new()
	feet.name = "Feet"
	feet.stride = STRIDE
	feet.pitch_base = 1.12
	feet.gain_db = -3.0
	feet.position = Vector3(0, 0.05, 0)
	feet.exclude = [body_col.get_rid()]
	add_child(feet)

	voice = AudioStreamPlayer3D.new()
	voice.name = "Voice"
	voice.position = Vector3(0, 1.5, -0.1)
	voice.unit_size = 3.5
	voice.max_distance = 26.0
	add_child(voice)

	tag = Label3D.new()
	tag.text = DISPLAY_NAME
	tag.position = Vector3(0, 1.9, 0)
	tag.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	tag.font_size = 34
	tag.outline_size = 10
	tag.pixel_size = 0.0045
	tag.modulate = Color(0.96, 0.94, 0.86)
	tag.visible = false
	add_child(tag)
	_make_ui()

	door = get_parent().get_node_or_null("FrontDoor")
	ewonka = get_parent().get_node_or_null("Ewonka")
	atmosphere = get_parent().get_node_or_null("Atmosphere")
	dog_walk = preload("res://characters/marysia/dog_walk.gd").new()
	dog_walk.name = "DogWalk"
	dog_walk.build(self)
	skip = [body_col.get_rid(), dog_walk.pingo.body.get_rid()]
	feet.exclude = skip

	# start somewhere along the street, already on her way to the shop
	var x := randf_range(-60.0, -14.0)
	global_position = Vector3(x, 0.0, 7.45)
	rotation.y = SHOP_YAW
	for p in OUT_PATH:
		if p.x < x - 0.5:
			path.append(p)
	path.append(SHOP_DOOR)
	_set_state("to_shop")
	if "--pingo" in OS.get_cmdline_user_args():
		visible = false
		body_col.process_mode = Node.PROCESS_MODE_DISABLED
		wait = 2.0
		_set_state("home")
	if Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--shots=")):
		frozen = true
		global_position = Vector3(-2.0, 0.0, 7.0)
		rotation.y = PI * 0.8
	global_position.y = _ground_y(global_position)


func _ground_y(p: Vector3) -> float:
	if not is_inside_tree():
		return p.y
	var top := maxf(p.y, global_position.y) + 1.1
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.z), Vector3(p.x, top - 3.0, p.z), 1)
	q.exclude = skip
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var y: float = hit.position.y if hit else p.y
	return maxf(y, door.hall_floor(p)) if door else y


func _set_state(next: String) -> void:
	if next == "in_shop":
		served = false
		jar.visible = false
	state = next
	state_time = 0.0
	away = 0.0


func _make_ui() -> void:
	var ui_layer := CanvasLayer.new()
	ui_layer.name = "MarysiaUI"
	ui_layer.layer = 5
	add_child(ui_layer)
	talk_hint = Label.new()
	talk_hint.text = "[E]  Pogadaj z Marysią"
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
	sub_box.modulate.a = 0.0
	sub_box.visible = false
	wrap.add_child(sub_box)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	sub_box.add_child(row)
	var who := Label.new()
	who.text = "Marysia:"
	who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	who.add_theme_font_size_override("font_size", 19)
	who.add_theme_color_override("font_color", Color(0.55, 0.82, 0.62))
	row.add_child(who)
	sub_label = Label.new()
	sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_label.add_theme_font_size_override("font_size", 19)
	sub_label.add_theme_color_override("font_color", Color(0.95, 0.94, 0.90))
	row.add_child(sub_label)


func _current_mode() -> String:
	if atmosphere == null:
		atmosphere = get_parent().get_node_or_null("Atmosphere") if get_parent() else null
	if atmosphere == null:
		return "day"
	var m = atmosphere.get("mode")
	return String(m) if m != null else "day"


func _day() -> bool:
	return _current_mode() == "day"


func _door_free() -> bool:
	if door == null or not door.ready_done:
		return false
	if door.tween and door.tween.is_running():
		return false
	var e: String = str(ewonka.get("state")) if ewonka else "out"
	return e == "out" or e == "inside"


func _physics_process(dt: float) -> void:
	elapsed += dt
	flap = maxf(0.0, flap - dt)
	var camera := get_viewport().get_camera_3d()
	if camera == null or frozen:
		can_talk = false
		if talk_hint:
			talk_hint.visible = false
		_hide_sub()
		_settle(dt)
		return
	var to_player := camera.global_position - global_position
	to_player.y = 0.0
	var near := to_player.length()
	var outside := state != "home"
	var modal_open := not get_tree().get_nodes_in_group("modal").is_empty()
	if state != "talk" and not _day() and not hurry:
		if state in ["to_shop", "at_shop", "stopped"]:
			_go_home(true)
			hurry_left = 2.0
		elif state in ["open_out", "leave"]:          # only just out of the door: straight back in
			hurry = true
			path.clear()
			_set_state("open_in")
	state_time += dt

	match state:
		"talk":
			_settle(dt)
			if resume == "dog_walk":
				dog_walk.tend(dt, camera)
			rotation.y = lerp_angle(rotation.y, atan2(-to_player.x, -to_player.z), clampf(dt * 4.5, 0.0, 1.0))
			var talk_eye := to_local(camera.global_position) - Vector3.UP * 1.5
			can_talk = false
			if talk_hint:
				talk_hint.visible = false
			tag.visible = false
			_head(dt, talk_eye, true, false)
			return
		"home":
			visible = false
			if state_time > wait and _door_free() and dog_walk.due():
				dog_walk.start()
				_set_state("dog_walk")
				return
			var clerk := get_parent().get_node_or_null("Halinka")
			if clerk and clerk.is_in_group("gallery_visitor"):
				return
			if state_time > wait and _day() and _door_free():
				global_position = INSIDE
				rotation.y = PI                    # facing +Z, out of the house
				visible = true
				body_col.process_mode = Node.PROCESS_MODE_INHERIT
				door.swing(1.0, 1.3)
				_set_state("open_out")
		"dog_walk":
			dog_walk.run(dt, camera, near, to_player)
		"open_out":
			_settle(dt)
			if state_time > 1.4:
				path.assign([DOORWAY, LANDING])
				_set_state("leave")
		"leave":
			if _walk(dt, SPEED * 0.8):
				if door.angle < -1.0 and not door.tween.is_running():
					door.swing(0.0, 1.5)
				path.assign(OUT_PATH)
				path.append(SHOP_DOOR)
				mutter_left = 2.0
				_set_state("to_shop")
		"to_shop", "to_home":
			if near < STOP_DISTANCE and not hurry and _facing(to_player) > -0.2:
				resume = state
				_set_state("stopped")
				if not greeted:
					greeted = true
					_say_greet()
				return
			if near > RESUME_DISTANCE + 2.0:
				greeted = false
			_mutter(dt)
			var pace := SHOP_SPEED if state == "to_shop" else SPEED
			if _walk(dt, HURRY if hurry else pace):
				if state == "to_shop":
					_set_state("at_shop")
				else:
					_set_state("open_in")
		"stopped":
			_settle(dt)
			rotation.y = lerp_angle(rotation.y, atan2(-to_player.x, -to_player.z), clampf(dt * 3.5, 0.0, 1.0))
			away = away + dt if near > RESUME_DISTANCE else 0.0
			if away > 1.2 and not voice.playing:
				_set_state(resume)
		"at_shop":                              # the shop door opens as she comes near it
			_settle(dt)
			rotation.y = lerp_angle(rotation.y, SHOP_YAW, clampf(dt * 4.0, 0.0, 1.0))
			var shop := get_parent().get_node_or_null("Shop")
			if shop == null or not shop.ready_done:
				if state_time > 1.3:                # no shop interior: she just goes out of sight
					visible = false
					body_col.process_mode = Node.PROCESS_MODE_DISABLED
					wait = randf_range(SHOP_TIME.x, SHOP_TIME.y)
					_set_state("in_shop")
			elif state_time > 0.8 and shop.is_open():
				path.assign([SHOP_IN, COUNTER])
				_set_state("shop_in")
		"shop_in", "shop_out":
			if near < 1.1 and _facing(to_player) > 0.3:   # someone in her way between the shelves
				_settle(dt)
				return
			if _walk(dt, SPEED * 0.8):
				if state == "shop_in":
					wait = randf_range(SHOP_TIME.x, SHOP_TIME.y)
					_set_state("in_shop")
				else:
					_go_home(not _day())
		"in_shop":
			if visible:                             # at the counter, facing the shelves
				_settle(dt)
				rotation.y = lerp_angle(rotation.y, SHOP_YAW, clampf(dt * 4.0, 0.0, 1.0))
			# Once at the counter, finish the purchase even if fog rolls in.
			var talk := visible and get_parent().get_node_or_null("Halinka") != null
			var done := served if talk else (state_time > wait or not _day())
			if done:
				look_target = Vector3.INF
				if jar.visible and _day():
					_say(GOT_IT)
				if visible:
					path.assign([SHOP_IN, SHOP_DOOR])
					_set_state("shop_out")
				else:
					visible = true
					body_col.process_mode = Node.PROCESS_MODE_INHERIT
					rotation.y = -PI / 2            # out of the door, facing +X
					_go_home(not _day())
		"open_in":
			_settle(dt)
			rotation.y = lerp_angle(rotation.y, 0.0, clampf(dt * 4.0, 0.0, 1.0))
			if _door_free():
				door.swing(1.0, 1.3)
				path.assign([LANDING, DOORWAY, INSIDE])
				_set_state("enter")
		"enter":
			var done := _walk(dt, SPEED * 0.8)
			if global_position.z < 1.8 and door.angle < -1.0 and not door.tween.is_running():
				door.swing(0.0, 1.4)
			if done:
				visible = false
				body_col.process_mode = Node.PROCESS_MODE_DISABLED
				jar.visible = false
				hurry = false
				dog_walk.walk_next = true
				wait = randf_range(HOME_TIME.x, HOME_TIME.y)
				_set_state("home")

	var talking := look_target != Vector3.INF
	var eye := to_local(look_target if talking else camera.global_position) - Vector3.UP * 1.5
	var walking := state in ["to_shop", "to_home", "leave", "enter", "shop_in", "shop_out"]
	var with_dog: bool = state == "dog_walk" and (near > 3.0 or not dog_walk.greeted)
	if with_dog:
		eye = to_local(dog_walk.her_eyes()) - Vector3.UP * 1.5
	offers = visible and not talking and not modal_open and dialogue == null \
		and state in TALK_STATES and near < TALK_DISTANCE and absf(to_local(camera.global_position).y - 1.5) < 2.2 \
		and (state != "dog_walk" or dog_walk.outdoors())
	can_talk = offers and LookedAt.most(self, camera)
	if talk_hint:
		talk_hint.visible = can_talk
	if talking or modal_open or not visible:
		_hide_sub()
	tag.visible = visible and outside and near < 4.5 and dialogue == null and (eye.z < 0.2 or talking)
	_head(dt, eye, talking or with_dog and eye.z < 0.1 or (near < 6.0 and eye.z < 0.1 and not hurry), walking)


func _input(e: InputEvent) -> void:
	if can_talk and e.is_action_pressed("interact") and get_tree().get_nodes_in_group("modal").is_empty():
		get_viewport().set_input_as_handled()
		start_dialogue()


func start_dialogue() -> void:
	var mode_now := _current_mode()
	var path: String = DIALOGUE_FILES.get(mode_now, DIALOGUE_FILES["day"])
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_error("Cannot read " + path)
		return
	if mode_now == "day" and jar and jar.visible and data.get("nodes", {}).has("start_jar"):
		data["start"] = "start_jar"
	elif mode_now == "day" and state == "dog_walk":      # "start" is about the shop
		data["start"] = "menu"
	var camera := get_viewport().get_camera_3d()
	var who: Node = camera.get_parent() if camera and camera.get_parent() is CharacterBody3D else null
	voice.stop()
	_hide_sub()
	can_talk = false
	if talk_hint:
		talk_hint.visible = false
	if state != "talk":
		if state != "stopped":
			resume = state
			resume_time = state_time
		else:
			resume_time = 0.0
		state = "talk"
		state_time = 0.0
	dialogue = DialogueBox.new()
	add_child(dialogue)
	dialogue.closed.connect(_on_dialogue_closed)
	dialogue.open(data, path.get_base_dir(), voice, who)


func _on_dialogue_closed() -> void:
	voice.stop()
	dialogue = null
	greeted = true
	state = resume
	state_time = resume_time
	away = 0.0
	mutter_left = randf_range(MUTTER_GAP.x, MUTTER_GAP.y) + 3.0
	hurry_left = randf_range(HURRY_GAP.x, HURRY_GAP.y)


func _go_home(fast: bool) -> void:
	hurry = fast
	path.clear()
	var back := OUT_PATH.duplicate()
	back.reverse()
	for p: Vector3 in back:
		if p.x > global_position.x + 0.5 or absf(p.x - global_position.x) < 0.5:
			path.append(p)
	_set_state("to_home")


func _facing(to_player: Vector3) -> float:
	var fwd := -global_basis.z
	return Vector2(fwd.x, fwd.z).normalized().dot(Vector2(to_player.x, to_player.z).normalized())


func _say(lines: Array) -> void:
	var stream: AudioStream = lines.pick_random()
	var sub: String = LEGACY_SUBS.get(stream.resource_path, "")
	_play_stream(stream, sub)


func _say_pool(pool: Array, avoid_repeat := false) -> bool:
	var choices := pool.duplicate()
	if avoid_repeat and choices.size() > 1:
		choices = choices.filter(func(e): return e[0] != last_mutter_key)
	choices.shuffle()
	for entry in choices:
		var take_path := VOICE_DIR + "%s_%d.mp3" % [entry[0], randi_range(1, 2)]
		if not ResourceLoader.exists(take_path):
			var alt := VOICE_DIR + "%s_1.mp3" % entry[0]
			if not ResourceLoader.exists(alt):
				continue
			take_path = alt
		var stream := load(take_path) as AudioStream
		if stream:
			last_mutter_key = entry[0]
			_play_stream(stream, entry[1])
			return true
	return false


func _say_greet() -> void:
	if jar.visible:
		_say(GOT_IT)
	elif randf() < 0.6 and _say_pool(EXTRA_GREETS):
		return
	else:
		_say(GREET)


func _play_stream(stream: AudioStream, subtitle: String) -> void:
	voice.stream = stream
	voice.play()
	mutter_left = randf_range(MUTTER_GAP.x, MUTTER_GAP.y) + 3.0
	if subtitle != "" and dialogue == null and look_target == Vector3.INF:
		var camera := get_viewport().get_camera_3d()
		if camera and camera.global_position.distance_to(global_position + Vector3.UP * 1.5) < SUB_DISTANCE:
			_show_sub(subtitle, stream.get_length())


func _show_sub(line: String, length: float) -> void:
	if sub_box == null:
		return
	sub_label.text = "„" + line + "”"
	sub_box.visible = true
	sub_box.modulate.a = 0.0
	if sub_tween:
		sub_tween.kill()
	sub_tween = create_tween()
	sub_tween.tween_property(sub_box, "modulate:a", 1.0, 0.2)
	sub_tween.tween_interval(maxf(length, 1.4) + 0.8)
	sub_tween.tween_property(sub_box, "modulate:a", 0.0, 0.5)
	sub_tween.tween_callback(func(): sub_box.visible = false)


func _hide_sub() -> void:
	if sub_tween:
		sub_tween.kill()
		sub_tween = null
	if sub_box:
		sub_box.visible = false
		sub_box.modulate.a = 0.0


func _mutter(dt: float) -> void:
	if voice.playing:
		return
	if hurry:
		hurry_left -= dt
		if hurry_left <= 0.0:
			var pool := HURRY_NIGHT if _current_mode() == "night" else HURRY_FOG
			_say_pool(pool)
			hurry_left = randf_range(HURRY_GAP.x, HURRY_GAP.y)
		return
	mutter_left -= dt
	if mutter_left <= 0.0:
		if state == "to_shop":
			if randf() < 0.45 and _say_pool(EXTRA_MUTTERS, true):
				return
			_say(MUTTER)
		elif randf() < 0.4:                      # on the way back only now and then
			if jar.visible and randf() < 0.45 and _say_pool(JAR_MUTTERS):
				return
			_say(GOT_IT)
		else:
			mutter_left = randf_range(MUTTER_GAP.x, MUTTER_GAP.y)


func _walk(dt: float, speed: float) -> bool:
	if path.is_empty():
		return true
	var goal: Vector3 = path[0]
	var flat := Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
	var tolerance := 0.035 if state == "shop_in" and path.size() == 1 else 0.3
	if flat.length() < tolerance:
		path.pop_front()
		return path.is_empty()
	var want := atan2(-flat.x, -flat.z)
	var diff := wrapf(want - rotation.y, -PI, PI)
	rotation.y += clampf(diff, -TURN * dt, TURN * dt)
	var v := speed * clampf(1.0 - absf(diff) / PI, 0.3, 1.0)
	var fwd := -global_basis.z
	var p := global_position + Vector3(fwd.x, 0.0, fwd.z).normalized() * minf(v * dt, flat.length())
	p.y = lerpf(global_position.y, _ground_y(p), clampf(dt * 12.0, 0.0, 1.0))
	global_position = p
	_animate_walk(v * dt, v / SPEED)
	return false


func _animate_walk(dist: float, pace: float) -> void:
	feet.stride = STRIDE * clampf(sqrt(pace), 1.0, 1.22)
	phase = fmod(phase + dist / feet.stride * TAU, TAU)
	feet.walked(dist)
	var s := sin(phase)
	var c := cos(phase)
	var swing := clampf(sqrt(pace), 0.8, 1.3)
	for side: int in [-1, 1]:
		var k := "l" if side < 0 else "r"
		var ls: float = s * side
		var lc: float = c * side
		parts["hip_" + k].rotation.x = 0.38 * ls * swing
		parts["knee_" + k].rotation.x = -(0.08 + 0.7 * swing * maxf(0.0, lc) * maxf(0.0, -ls + 0.4))
		var arm := 0.12 if (k == "r" and jar.visible) else 0.3
		parts["shoulder_" + k].rotation.x = -arm * ls * swing
		parts["shoulder_" + k].rotation.z = 0.05 * side
		parts["elbow_" + k].rotation.x = (0.55 if (k == "r" and jar.visible) else 0.22) + 0.15 * maxf(0.0, -ls)
	var body: Node3D = parts["body"]
	body.position.y = 0.02 * absf(c) - 0.01
	body.rotation.z = 0.035 * s                  # a little hip sway
	body.rotation.y = 0.04 * s


func _settle(dt: float) -> void:
	var k := clampf(dt * 6.0, 0.0, 1.0)
	for side: String in ["l", "r"]:
		parts["hip_" + side].rotation.x = lerpf(parts["hip_" + side].rotation.x, 0.0, k)
		parts["knee_" + side].rotation.x = lerpf(parts["knee_" + side].rotation.x, 0.0, k)
		var reach := paying and side == "l"
		var there := points and side == "r"
		parts["shoulder_" + side].rotation.x = lerpf(parts["shoulder_" + side].rotation.x, 0.72 if reach else 1.38 if there else 0.0, k)
		parts["shoulder_" + side].rotation.z = lerpf(parts["shoulder_" + side].rotation.z, 0.04 * (-1.0 if side == "l" else 1.0), k)
		var bend := 0.5 if (side == "r" and jar and jar.visible) else 0.12
		if reach:
			bend = 0.59
		if there:
			bend = 0.05
		if flap > 0.0:                          # hands in the armpits, elbows flapping
			var sgn := -1.0 if side == "l" else 1.0
			parts["shoulder_" + side].rotation.z = sgn * (0.45 + 0.35 * sin(elapsed * 16.0))
			parts["shoulder_" + side].rotation.x = -0.25
			bend = 2.1
			k = clampf(dt * 14.0, 0.0, 1.0)
		parts["elbow_" + side].rotation.x = lerpf(parts["elbow_" + side].rotation.x, bend, k)
	var body: Node3D = parts["body"]
	body.position.y = lerpf(body.position.y, 0.0, k)
	body.rotation.z = lerpf(body.rotation.z, 0.01 * sin(elapsed * 1.2), k)
	body.rotation.y = lerpf(body.rotation.y, 0.0, k)


func _head(dt: float, eye: Vector3, watching: bool, walking: bool) -> void:
	var head: Node3D = parts.get("head")
	if head == null:
		return
	var follow := 1.0 - exp(-5.0 * dt)
	# muttering: small nods while a line plays; the long curls keep the turn modest
	var nod := 0.05 * sin(elapsed * 7.0) if voice.playing else 0.0
	var yaw := clampf(atan2(-eye.x, -eye.z), -0.6, 0.6) if watching else (0.0 if walking else 0.12 * sin(0.6 * elapsed))
	var pitch := clampf(atan2(eye.y, Vector2(eye.x, eye.z).length()), -0.25, 0.25) if watching else 0.06
	head.rotation.y = lerp_angle(head.rotation.y, yaw, follow)
	head.rotation.x = lerpf(head.rotation.x, pitch + nod, follow)
