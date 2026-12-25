## Stasiu, Krzychu's brother (node "Stasiu", model from build_stasiu.py, voice in voice.json).
## He keeps to the same yard by the workshops as Krzychu: whenever Krzychu settles on one of his
## spots, Stasiu shuffles over (along Krzychu's own path graph) and stands 1.3 m from him.
## By day, every 40-80 s while they stand together, the brothers talk it over (SCENES, Krzychu's
## lines from Krzychu's own voice player, subtitled when the player is near): what they drink
## today and who goes to Grabówno for supplies. After scene "a" or "b" Stasiu loses and goes:
## out of the drive and east along the main road, muttering, out of the player's sight for
## 2-3 minutes, then back with "Jest towar!".
## In fog and at night there are no trips (he turns back if he is on the way) and every 15-45 s
## he mutters that this is no ordinary fog: a curse or witchcraft has come down on Mościska.
## The player close in front gets a greeting; E opens dialogue.json, or dialogue_fog.json in fog
## or at night. Stays where main.tscn puts him in --shots runs.
extends StaticBody3D

const LookedAt = preload("res://characters/looked_at.gd")
const DISPLAY_NAME := "Stasiu"
const VOICE_DIR := "res://characters/stasiu/voice/"
const DIALOGUE_FILES := {
	"day": "res://characters/stasiu/dialogue.json",
	"fog": "res://characters/stasiu/dialogue_fog.json",
	"night": "res://characters/stasiu/dialogue_fog.json",
}
## [who, voice key, subtitle]; "s" = Stasiu, "k" = Krzychu
const SCENES := {
	"a": [
		["s", "a_s1", "Krzychu, co dzisiaj pijemy?"],
		["k", "a_k1", "Jak to co? Jabola, kurwa! Jak zawsze."],
		["s", "a_s2", "Jabola to wczoraj było. Dzisiaj się należy wódeczka."],
		["k", "a_k2", "A za co, kurwa, wódeczka? Ty masz pieniądze?"],
		["s", "a_s3", "Ja nie mam. Ale ty od wczoraj masz rentę."],
		["k", "a_k3", "Dobra, kurwa... Ale do Grabówna ty idziesz!"],
		["s", "a_s4", "No dobra, dobra, pójdę. Ale pierwszy łyk mój."],
	],
	"b": [
		["k", "b_k1", "Stasiu, skończyło się."],
		["s", "b_s1", "Jak to się skończyło? Przecież była cała flaszka!"],
		["k", "b_k2", "Była. Teraz jej nie ma. Ktoś musi iść do Grabówna."],
		["s", "b_s2", "Ja wczoraj szedłem. Teraz twoja kolej."],
		["k", "b_k3", "Ja nie mogę, kurwa! Dziecko Boga po sklepach nie lata!"],
		["s", "b_s3", "Dziecko Boga... A kto cię wczoraj z rowu wyciągał?"],
		["k", "b_k4", "Idziesz czy nie, kurwa?"],
		["s", "b_s4", "Idę już, idę... Trzy jabole i dla mnie piwo."],
	],
	"c": [
		["s", "c_s1", "Krzychu, która to godzina?"],
		["k", "c_k1", "Pora na piwo, kurwa."],
		["s", "c_s2", "W Grabównie zamykają o szóstej. Zdążysz?"],
		["k", "c_k2", "Ja zdążę wszędzie! Dawaj kasę, lecę!"],
		["s", "c_s3", "Kasy nie mam. Weź na zeszyt."],
		["k", "c_k3", "W Grabównie na zeszyt nie dają, kurwa! Dobra... jutro pójdziemy."],
	],
}
const TRIP_SCENES := ["a", "b"]          # these end with Stasiu walking to Grabówno
const BARKS := {
	"greet": "A ty czyj jesteś? Nie znam cię.",
	"mutter": "Zawsze ja... Zawsze Stasiu musi do Grabówna zapierdalać.",
	"back": "Jest towar! Krzychu, otwieraj, bo się zagrzeje!",
	"fog_1": "To nie jest zwykła mgła... Mówiłem, że to się źle skończy.",
	"fog_2": "Czary jakieś... Ktoś rzucił klątwę na Mościska, jak Boga kocham.",
	"fog_3": "Babka mi mówiła... jak mgła przyjdzie w biały dzień, to umarli wracają po swoje.",
	"fog_4": "Słyszysz? Tam w tej mgle coś chodzi... i to nie jest żaden pies.",
	"fog_5": "Matko Przenajświętsza... To kara za grzechy całej wsi.",
}
const FOG_KEYS := ["fog_1", "fog_2", "fog_3", "fog_4", "fog_5"]
const NAMES := {"s": "Stasiu:", "k": "Krzychu:"}
const NAME_COLORS := {"s": Color(0.78, 0.70, 0.52), "k": Color(0.86, 0.55, 0.45)}

const BESIDE := 1.3                      # metres from Krzychu's spot, along the path he came by
const ABREAST := Vector2(-108.3, 5.3)    # of Krzychu at "mouth"
const SEAT := -0.42                      # how much lower he is on a crate
const SPEED := 0.85
const STRIDE := 1.1
const TURN := 3.2
const FOLLOW_DELAY := Vector2(1.5, 4.0)  # seconds before he shuffles after Krzychu
const SCENE_EVERY := Vector2(40.0, 80.0)
const FIRST_SCENE := Vector2(15.0, 30.0)
const SCENE_GAP := 0.45
const AWAY_TIME := Vector2(120.0, 180.0) # seconds "in Grabówno"
const FOG_TIME := Vector2(15.0, 30.0)
const NIGHT_TIME := Vector2(25.0, 45.0)
const SUB_DISTANCE := 15.0               # subtitles only when the player is this near
const TALK_DISTANCE := 2.5
const STOP_DISTANCE := 2.2
const RESUME_DISTANCE := 4.0
# east along the main road after Krzychu's road nodes r1..r7 (Godot x, z): out towards Grabówno
const ROAD_EAST := [Vector3(12.0, 0.0, 7.9), Vector3(30.0, 0.0, 8.0)]
const HIDE_FROM_X := -79.0               # past this x he may vanish once the camera does not see him

@onready var model: Node3D = $Model
@onready var tag: Label3D = $Nameplate
var parts := {}
var voice: AudioStreamPlayer3D
var feet: Footsteps
var krzychu: Node3D
var k_edges: Array = []                  # Krzychu's path graph (krzychu.gd EDGES)
var atmosphere: Node
var dialogue: DialogueBox
var can_talk := false
var offers := false                      # could talk, but perhaps the player looks at somebody else (looked_at.gd)
var talk_hint: Label
var stays := false                       # no trips to Grabówno while the story needs him (keep_beside)
var sub_box: PanelContainer
var sub_label: Label
var sub_who: Label
var sub_tween: Tween

var state := "stand"                     # stand, walk, scene, trip_out, away, trip_back, stopped,
										 # to_post, post (where the story put him, post())
var post_yaw := 0.0
var sits := false                        # on a crate, at his post
var waves := false                       # beckons to the player from his post
var resume := "walk"
var state_time := 0.0
var frozen := false
var node_at := ""                        # graph node (Krzychu's spot or junction) he stands by
var beside := ""                         # Krzychu's spot he stands next to, "" if none
var target := ""                         # Krzychu's spot he is walking to
var follow_left := 0.0
var path: Array[Vector3] = []
var trip: Array[Vector3] = []            # the way to Grabówno, for the way back
var trip_done := 0                       # points of `trip` walked before he vanished
var trip_start := ""
var back_home := false                   # say "Jest towar!" on arrival next to Krzychu
var away_left := 0.0
var scene_left := 0.0
var scene_key := ""
var scene_step := 0
var scene_wait := 0.0
var scene_order: Array = []
var bark_left := 0.0
var last_mode := "day"
var greeted := false
var away := 0.0
var phase := 0.0
var elapsed := 0.0
var swig := 0.0                          # seconds left of a pull at the bottle


func _ready() -> void:
	parts["body"] = model.find_child("StasiuModel", true, false)
	parts["head"] = model.find_child("Head", true, false)
	parts["torso"] = model.find_child("Torso", true, false)
	for side: String in ["l", "r"]:
		for joint: String in ["hip_", "knee_", "shoulder_", "elbow_"]:
			parts[joint + side] = model.find_child(joint + side, true, false)
	voice = AudioStreamPlayer3D.new()
	voice.name = "Voice"
	voice.position = Vector3(0, 1.55, -0.1)
	voice.unit_size = 5.0
	voice.max_distance = 30.0
	add_child(voice)
	feet = Footsteps.new()
	feet.name = "Feet"
	feet.stride = STRIDE
	feet.pitch_base = 0.92
	feet.gain_db = -2.0
	feet.position = Vector3(0, 0.05, 0)
	feet.exclude = [get_rid()]
	add_child(feet)
	tag.text = DISPLAY_NAME
	tag.visible = false
	_make_ui()
	krzychu = get_parent().get_node_or_null("Krzychu") as Node3D
	if krzychu:
		k_edges = krzychu.get_script().get_script_constant_map().get("EDGES", [])
	atmosphere = get_parent().get_node_or_null("Atmosphere")
	scene_left = randf_range(FIRST_SCENE.x, FIRST_SCENE.y)
	bark_left = randf_range(4.0, 9.0)
	if Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--shots=")):
		frozen = true
	elif krzychu:
		_place_beside.call_deferred()       # Krzychu picks his first spot in his own _ready


func _make_ui() -> void:
	var ui_layer := CanvasLayer.new()
	ui_layer.name = "StasiuUI"
	ui_layer.layer = 5
	add_child(ui_layer)
	talk_hint = Label.new()
	talk_hint.text = "[E]  Pogadaj ze Stasiem"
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


# ---------------------------------------------------------------- helpers
func _mode() -> String:
	if atmosphere == null:
		atmosphere = get_parent().get_node_or_null("Atmosphere")
	if atmosphere == null:
		return "day"
	var m = atmosphere.get("mode")
	return String(m) if m != null else "day"


func _set_state(next: String) -> void:
	state = next
	state_time = 0.0
	away = 0.0


func _ground_y(p: Vector3) -> float:
	if not is_inside_tree():
		return p.y
	var top := maxf(p.y, global_position.y) + 1.1
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.z), Vector3(p.x, top - 3.0, p.z), 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else p.y


func _v3(p: Vector2) -> Vector3:
	return Vector3(p.x, 0.0, p.y)


## The spot Krzychu stands on and Stasiu should join, or "" (walking, or away at Ewonka's).
func _krzychu_spot() -> String:
	if krzychu == null or krzychu.is_in_group("gallery_visitor"):
		return ""
	var st := String(krzychu.get("state"))
	var at := String(krzychu.get("at"))
	if at == "ewonka" or not st in ["stand", "arrive"]:
		return ""
	return at


## Where to stand by Krzychu's `spot`: BESIDE metres from it towards `from` (the last point of the
## way there, which lies on a path Krzychu walks, so the place is clear of walls and cars).
func _beside_point(spot: String, from: Vector2) -> Vector3:
	var s: Vector2 = krzychu.call("_point", spot)
	var d := from - s
	if d.length() < 0.2:
		d = Vector2(1, 0)
	var p := s + d.normalized() * BESIDE
	return Vector3(p.x, global_position.y, p.y)


func _first_neighbour(spot: String) -> Vector2:
	for e in k_edges:
		if e[0] == spot:
			return krzychu.call("_point", e[1])
		if e[1] == spot:
			return krzychu.call("_point", e[0])
	return krzychu.call("_point", spot) + Vector2(1, 0)


func _place_beside() -> void:
	var spot := String(krzychu.get("at"))
	if spot == "ewonka":
		spot = "corner"
	var p := _beside_point(spot, _first_neighbour(spot))
	global_position = Vector3(p.x, _ground_y(p), p.z)
	node_at = spot
	beside = spot
	_face(_v3(krzychu.call("_point", spot)), 1.0)


## Stands abreast of Krzychu, who is kept at the end of his drive (krzychu.gd keep_at) and turns to him while they talk;
## until `stays` is false again he does not go to Grabówno.
func keep_beside() -> void:
	stays = true
	_place_beside()
	global_position = Vector3(ABREAST.x, _ground_y(_v3(ABREAST)), ABREAST.y)
	_face(krzychu.global_position, 1.0)
	_set_state("stand")


## Stands (or sits) at `at` (x, z) turned to `look` until leave_post(); with `walks` he goes there on foot first.
func post(at: Vector2, look: Vector2, sit := false, walks := false) -> void:
	_end_scene()
	stays = true
	visible = true
	collision_layer = 1
	back_home = false
	beside = ""
	sits = sit
	waves = false
	post_yaw = atan2(at.x - look.x, at.y - look.y)
	if walks and krzychu:
		path.clear()
		for p in krzychu.call("_route", node_at, "r6") if node_at != "" else []:
			path.append(_v3(p))
		path.append(_v3(at))
		_set_state("to_post")
		return
	node_at = ""
	path.clear()
	var p := _v3(at)
	global_position = Vector3(p.x, _ground_y(p), p.z)
	rotation.y = post_yaw
	_set_state("post")


## From the bus stop back over the road to Krzychu's drive.
func leave_post() -> void:
	waves = false
	sits = false
	if krzychu == null:
		return
	node_at = "r1"
	_go_to("mouth")
	path.push_front(_v3(krzychu.call("_point", "r1")))


## Walk path to the place beside Krzychu's `spot` over his graph.
func _go_to(spot: String) -> void:
	var route: Array = krzychu.call("_route", node_at, spot) if node_at != "" else []
	path.clear()
	var last := Vector2(global_position.x, global_position.z)
	for i in route.size() - 1:
		path.append(_v3(route[i]))
		last = route[i]
	path.append(_beside_point(spot, last))
	target = spot
	beside = ""
	_set_state("walk")


func _face(point: Vector3, k: float) -> void:
	var d := point - global_position
	if Vector2(d.x, d.z).length() < 0.05:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), clampf(k, 0.0, 1.0))


## Plays voice/<key>_1|2.mp3 on `player`; subtitled when the player is near. Returns the length.
func _say(key: String, who: String, text: String, player: AudioStreamPlayer3D, near: float) -> float:
	var stream: AudioStream = load(VOICE_DIR + key + "_" + str(randi_range(1, 2)) + ".mp3")
	player.stream = stream
	player.play()
	var length := stream.get_length()
	if near < SUB_DISTANCE:
		_show_sub(text, length, who)
	return length


func _show_sub(line: String, length: float, who: String) -> void:
	sub_who.text = NAMES[who]
	sub_who.add_theme_color_override("font_color", NAME_COLORS[who])
	sub_label.text = "„" + line + "”"
	sub_box.visible = true
	sub_box.modulate.a = 0.0
	if sub_tween:
		sub_tween.kill()
	sub_tween = create_tween()
	sub_tween.tween_property(sub_box, "modulate:a", 1.0, 0.2)
	sub_tween.tween_interval(maxf(length, 1.2) + 0.6)
	sub_tween.tween_property(sub_box, "modulate:a", 0.0, 0.5)
	sub_tween.tween_callback(func(): sub_box.visible = false)


func _busy() -> bool:
	if dialogue != null:
		return true
	return krzychu != null and krzychu.get("dialogue") != null


# ---------------------------------------------------------------- main loop
func _physics_process(dt: float) -> void:
	elapsed += dt
	swig = maxf(0.0, swig - dt)
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var to_player := camera.global_position - global_position
	to_player.y = 0.0
	var near := to_player.length()
	var mode := _mode()
	if mode != last_mode:
		last_mode = mode
		bark_left = randf_range(3.0, 8.0)
		if mode != "day":
			_end_scene()
			if state == "trip_out":
				_turn_back()
	state_time += dt
	if frozen:
		_settle(dt)
		_head(dt, camera, near)
		_talk_check(camera, near)
		return

	match state:
		"stand":
			_settle(dt)
			var spot := _krzychu_spot()
			if beside != "" and krzychu and spot == beside:
				_face(krzychu.global_position, dt * 2.0)
			if dialogue == null and spot != "" and spot != beside:
				follow_left -= dt
				if follow_left <= 0.0 and near > STOP_DISTANCE:
					_go_to(spot)
			else:
				follow_left = randf_range(FOLLOW_DELAY.x, FOLLOW_DELAY.y)
			if beside != "" and spot == beside and mode == "day" and not _busy():
				scene_left -= dt
				if scene_left <= 0.0 and not voice.playing and not krzychu.get("voice").playing:
					_start_scene()
		"walk":
			if _stopped_by_player(near, to_player):
				return
			if _walk(dt, SPEED):
				node_at = target
				beside = target
				_set_state("stand")
				follow_left = randf_range(FOLLOW_DELAY.x, FOLLOW_DELAY.y)
				if back_home and krzychu and krzychu.global_position.distance_to(global_position) < 4.0:
					back_home = false
					_say("back", "s", BARKS["back"], voice, near)
		"scene":
			_settle(dt)
			if krzychu:
				_face(krzychu.global_position, dt * 3.0)
			_run_scene(dt, near)
		"trip_out":
			if _stopped_by_player(near, to_player):
				return
			if state_time > 5.0 and state_time < 6.0 and not voice.playing:
				_say("mutter", "s", BARKS["mutter"], voice, near)
				state_time = 6.0
			var done := _walk(dt, SPEED)
			trip_done = trip.size() - path.size()
			var seen := camera.is_position_in_frustum(global_position + Vector3.UP) and near < 60.0
			if global_position.x > HIDE_FROM_X and (not seen or done) and not voice.playing:
				_vanish()
		"away":
			away_left -= dt
			var home_now := mode != "day"
			if (away_left <= 0.0 or home_now) and not camera.is_position_in_frustum(global_position + Vector3.UP):
				visible = true
				collision_layer = 1
				_turn_back()
		"trip_back":
			if _stopped_by_player(near, to_player):
				return
			if _walk(dt, SPEED):
				node_at = trip_start
				beside = ""
				back_home = true
				_set_state("stand")
				follow_left = 0.5
				if _krzychu_spot() == node_at:      # Krzychu is right here: no need to go to him
					beside = node_at
					back_home = false
					_say("back", "s", BARKS["back"], voice, near)
		"to_post":
			if _stopped_by_player(near, to_player):
				return
			if _walk(dt, SPEED):
				node_at = ""
				_set_state("post")
		"post":
			_settle(dt)
			if not sits and (dialogue != null or near < 6.0):
				_face(global_position + to_player, dt * 3.5)
			else:
				rotation.y = lerp_angle(rotation.y, post_yaw, clampf(dt * 3.0, 0.0, 1.0))
		"stopped":
			_settle(dt)
			_face(global_position + to_player, dt * 3.5)
			away = away + dt if near > RESUME_DISTANCE else 0.0
			if away > 1.5 and not voice.playing and dialogue == null:
				_set_state(resume)

	_greet_and_bark(dt, mode, near, to_player)
	_head(dt, camera, near)
	_talk_check(camera, near)


func _stopped_by_player(near: float, to_player: Vector3) -> bool:
	var fwd := -global_basis.z
	var facing := Vector2(fwd.x, fwd.z).normalized().dot(Vector2(to_player.x, to_player.z).normalized())
	if near < STOP_DISTANCE and facing > -0.2:
		resume = state
		_set_state("stopped")
		return true
	return false


func _greet_and_bark(dt: float, mode: String, near: float, to_player: Vector3) -> void:
	if state in ["away", "scene", "post", "to_post"] or dialogue != null:
		return
	var fwd := -global_basis.z
	var in_front := Vector2(fwd.x, fwd.z).normalized().dot(Vector2(to_player.x, to_player.z).normalized()) > 0.3
	if not greeted and near < 3.5 and in_front and not voice.playing:
		greeted = true
		if mode == "day":
			_say("greet", "s", BARKS["greet"], voice, near)
		else:
			var key: String = FOG_KEYS.pick_random()
			_say(key, "s", BARKS[key], voice, near)
			bark_left = randf_range(FOG_TIME.x, FOG_TIME.y)
	elif near > 6.0:
		greeted = false
	if mode == "day":
		return
	bark_left -= dt
	var k_voice: AudioStreamPlayer3D = krzychu.get("voice") if krzychu else null
	if bark_left <= 0.0 and not voice.playing and (k_voice == null or not k_voice.playing):
		var key: String = FOG_KEYS.pick_random()
		_say(key, "s", BARKS[key], voice, near)
		var t := FOG_TIME if mode == "fog" else NIGHT_TIME
		bark_left = randf_range(t.x, t.y)


# ---------------------------------------------------------------- talks with Krzychu
func _start_scene() -> void:
	if scene_order.is_empty():
		scene_order = SCENES.keys().filter(func(k): return not (stays and k in TRIP_SCENES))
		scene_order.shuffle()
	scene_key = scene_order.pop_front()
	scene_step = 0
	scene_wait = 0.3
	krzychu.set("talk_partner", self)
	_set_state("scene")


func _run_scene(dt: float, near: float) -> void:
	var lines: Array = SCENES[scene_key]
	var k_voice: AudioStreamPlayer3D = krzychu.get("voice")
	if voice.playing or k_voice.playing or _busy():
		scene_wait = SCENE_GAP
		return
	scene_wait -= dt
	if scene_wait > 0.0:
		return
	if scene_step >= lines.size():
		var trip_now := scene_key in TRIP_SCENES
		_end_scene()
		if trip_now:
			_start_trip()
		return
	var line: Array = lines[scene_step]
	scene_step += 1
	var player: AudioStreamPlayer3D = voice if line[0] == "s" else k_voice
	_say(line[1], line[0], line[2], player, minf(near, camera_distance_to(krzychu)))
	if line[0] == "k":
		krzychu.set("wave_time", 0.0)           # he throws his arm up as he talks
	elif line[1] == "a_s4":
		swig = 2.5                              # "pierwszy łyk mój": a pull at the bottle
	scene_wait = SCENE_GAP


func camera_distance_to(n: Node3D) -> float:
	var camera := get_viewport().get_camera_3d()
	return camera.global_position.distance_to(n.global_position) if camera and n else INF


func _end_scene() -> void:
	if krzychu:
		krzychu.set("talk_partner", null)
	scene_left = randf_range(SCENE_EVERY.x, SCENE_EVERY.y)
	if state == "scene":
		_set_state("stand")


# ---------------------------------------------------------------- to Grabówno and back
func _start_trip() -> void:
	trip.clear()
	for p in krzychu.call("_route", node_at, "r7"):
		trip.append(_v3(p))
	for p in ROAD_EAST:
		trip.append(p)
	path.assign(trip)
	trip_start = node_at
	trip_done = 0
	beside = ""
	_set_state("trip_out")


func _vanish() -> void:
	visible = false
	collision_layer = 0
	tag.visible = false
	away_left = randf_range(AWAY_TIME.x, AWAY_TIME.y)
	_set_state("away")


## Back along the way he came, from wherever he got to.
func _turn_back() -> void:
	path.clear()
	for i in range(trip_done - 1, -1, -1):
		path.append(trip[i])
	var nb := _first_neighbour(trip_start) if krzychu else Vector2(global_position.x, global_position.z)
	if path.is_empty() or path[-1].distance_to(_v3(krzychu.call("_point", trip_start))) > 0.5:
		path.append(_v3(krzychu.call("_point", trip_start)).lerp(_v3(nb), 0.3))
	_set_state("trip_back")


# ---------------------------------------------------------------- talking to the player
func _talk_check(camera: Camera3D, near: float) -> void:
	var eye := to_local(camera.global_position)
	var in_front := eye.z < 0.0
	var reach := TALK_DISTANCE + 0.6 if state == "stopped" else TALK_DISTANCE
	offers = visible and dialogue == null and in_front and near < reach \
		and state in ["stand", "stopped", "scene", "post"] and not has_meta(&"no_talk")
	if offers and krzychu and krzychu.get("dialogue") != null:
		offers = false
	can_talk = offers and LookedAt.most(self, camera)
	talk_hint.visible = can_talk
	tag.visible = visible and near < 4.5 and in_front and not has_meta(&"no_talk")


func _input(e: InputEvent) -> void:
	if can_talk and e.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		start_dialogue()


func start_dialogue() -> void:
	var file: String = DIALOGUE_FILES.get(_mode(), DIALOGUE_FILES["day"])
	var data = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not data is Dictionary:
		push_error("Cannot read " + file)
		return
	var camera := get_viewport().get_camera_3d()
	var who: Node = camera.get_parent() if camera and camera.get_parent() is CharacterBody3D else null
	voice.stop()
	if krzychu and state == "scene":
		krzychu.get("voice").stop()
	if sub_tween:
		sub_tween.kill()
	sub_box.visible = false
	can_talk = false
	talk_hint.visible = false
	dialogue = DialogueBox.new()
	add_child(dialogue)
	dialogue.closed.connect(_on_dialogue_closed)
	dialogue.open(data, file.get_base_dir(), voice, who)


func _on_dialogue_closed() -> void:
	dialogue = null
	greeted = true


# ---------------------------------------------------------------- body
func _walk(dt: float, speed: float) -> bool:
	if path.is_empty():
		return true
	var goal: Vector3 = path[0]
	var flat := Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
	if flat.length() < (0.3 if path.size() > 1 else 0.06):   # corners loosely, the last point exactly
		path.pop_front()
		return path.is_empty()
	var want := atan2(-flat.x, -flat.z) + 0.06 * sin(elapsed * 0.9)   # a slight tipsy wander
	var diff := wrapf(want - rotation.y, -PI, PI)
	rotation.y += clampf(diff, -TURN * dt, TURN * dt)
	var v := speed * clampf(1.0 - absf(diff) / PI, 0.3, 1.0) * (0.9 + 0.1 * sin(elapsed * 1.3))
	var fwd := -global_basis.z
	var p := global_position + Vector3(fwd.x, 0.0, fwd.z).normalized() * minf(v * dt, flat.length())
	p.y = lerpf(global_position.y, _ground_y(p), clampf(dt * 12.0, 0.0, 1.0))
	global_position = p
	_animate_walk(v * dt)
	return false


func _animate_walk(dist: float) -> void:
	phase = fmod(phase + dist / STRIDE * TAU, TAU)
	feet.walked(dist)
	var s := sin(phase)
	var c := cos(phase)
	for side: int in [-1, 1]:
		var k := "l" if side < 0 else "r"
		var ls: float = s * side
		var lc: float = c * side
		parts["hip_" + k].rotation.x = 0.34 * ls
		parts["knee_" + k].rotation.x = -(0.08 + 0.62 * maxf(0.0, lc) * maxf(0.0, -ls + 0.4))
		parts["shoulder_" + k].rotation.x = -0.24 * ls
		parts["shoulder_" + k].rotation.z = 0.06 * side
		parts["elbow_" + k].rotation.x = 0.2 + 0.12 * maxf(0.0, -ls)
	var body: Node3D = parts["body"]
	body.position.y = 0.018 * absf(c) - 0.01
	body.rotation.z = 0.045 * s                  # an old man's roll from foot to foot
	body.rotation.y = 0.035 * s


func _settle(dt: float) -> void:
	var k := clampf(dt * 6.0, 0.0, 1.0)
	var talking := voice.playing and state == "scene"
	var down := sits and state == "post"
	for side: String in ["l", "r"]:
		var sgn := -1.0 if side == "l" else 1.0
		parts["hip_" + side].rotation.x = lerpf(parts["hip_" + side].rotation.x, 1.42 if down else 0.0, k)
		parts["knee_" + side].rotation.x = lerpf(parts["knee_" + side].rotation.x, -1.42 if down else 0.0, k)
		var sx := 0.0
		var sz := 0.05 * sgn
		var bend := 0.14
		if side == "r" and swig > 0.0:          # bottle to the mouth
			sx = -1.25
			sz = 0.2
			bend = 1.9
		elif side == "r" and talking:           # waves his hand about as he argues
			sx = -0.35 - 0.12 * sin(elapsed * 4.1)
			bend = 0.9 + 0.25 * sin(elapsed * 5.3)
		elif side == "r" and waves and state == "post" and dialogue == null:
			sx = 2.5
			sz = 0.25 + 0.3 * sin(elapsed * 5.5)
			bend = 0.35
		elif down:                              # elbows towards the table
			sx = 0.5
			bend = 0.85
		parts["shoulder_" + side].rotation.x = lerpf(parts["shoulder_" + side].rotation.x, sx, k)
		parts["shoulder_" + side].rotation.z = lerpf(parts["shoulder_" + side].rotation.z, sz, k)
		parts["elbow_" + side].rotation.x = lerpf(parts["elbow_" + side].rotation.x, bend, k)
	var body: Node3D = parts["body"]
	body.position.y = lerpf(body.position.y, SEAT if down else 0.0, k)
	body.rotation.z = lerpf(body.rotation.z, 0.012 * sin(elapsed * 0.9), k)   # sways on his feet
	body.rotation.y = lerpf(body.rotation.y, 0.0, k)


func _head(dt: float, camera: Camera3D, near: float) -> void:
	var head: Node3D = parts.get("head")
	if head == null:
		return
	var look := camera.global_position
	var watching := near < 6.0
	if (state == "scene" or (state == "stand" and beside != "")) and krzychu and not krzychu.is_in_group("gallery_visitor") and not (near < 3.0):
		look = krzychu.global_position + Vector3.UP * 1.6
		watching = true
	var eye := to_local(look) - Vector3.UP * 1.5
	if eye.z > 0.3 and look == camera.global_position:
		watching = false                         # behind him
	var follow := 1.0 - exp(-5.0 * dt)
	var nod := 0.045 * sin(elapsed * 6.5) if voice.playing else 0.0
	var yaw := clampf(atan2(-eye.x, -eye.z), -0.8, 0.8) if watching else 0.1 * sin(0.5 * elapsed)
	var pitch := clampf(atan2(eye.y, Vector2(eye.x, eye.z).length()), -0.3, 0.3) if watching else -0.05
	if swig > 0.0:
		pitch = 0.45                              # head back for the pull
	head.rotation.y = lerp_angle(head.rotation.y, yaw, follow)
	head.rotation.x = lerpf(head.rotation.x, pitch + nod, follow)
