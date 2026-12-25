## Krzychu lives in the yard by the workshops: the asphalt drive between the block (Blok przy drodze)
## and the west terrace, and the yard behind it by the workshop gates and the barn. He stands on one
## spot there for 20-45 s, then staggers to another one. Every 4-8 minutes he walks along the main
## road to his old place by Ewonka's fence, hangs about there for 1-2 minutes and goes back.
## While walking he shouts now and then. When the player comes close he stops, turns to him and
## asks "Co jest kurwa?!"; then E starts the conversation as usual.
## At night (T) he grumbles "Kurwa, co tu tak ciemno, do chuja?" every 20-40 s.
## Not in --shots runs: there he stays where main.tscn puts him, facing +Z.
## Stasiu (characters/stasiu) follows him round the yard; while the brothers talk he sets
## `talk_partner`, and Krzychu turns to him and stays on his spot. E goes to the nearer of the two.
extends StaticBody3D

const LookedAt = preload("res://characters/looked_at.gd")
const DISPLAY_NAME := "Krzychu Manikowski"
const TITLE := "Dziecko Boga"
const CHECK := preload("res://characters/krzychu/flannel.gdshader")
const FACE := preload("res://characters/krzychu/face.gdshader")
const PORTRAIT := preload("res://characters/krzychu/krzychu_face.webp")
# "Do chin kurwa!", two takes from ElevenLabs (eleven_v4, voice "Mikail", drunk/slurred direction)
const LINES := [preload("res://characters/krzychu/do_chin_1.mp3"), preload("res://characters/krzychu/do_chin_2.mp3")]
# "Co się kurwa gapisz? Wypierdalaj do Chin!" when the player stands right next to him
const STARE_LINES := [preload("res://characters/krzychu/gapisz_1.mp3"), preload("res://characters/krzychu/gapisz_2.mp3")]
const STARE_DISTANCE := 1.6         # metres, measured flat from the camera to him
const STARE_TIME := 5.0             # seconds that close before he snaps
const STARE_COOLDOWN := 8.0
# conversation: stand close in front of him and press E (dialogue changes by day / fog / night)
const DIALOGUE_FILE := "res://characters/krzychu/dialogue.json"
const DIALOGUE_FILES := {
	"day": "res://characters/krzychu/dialogue.json",
	"fog": "res://characters/krzychu/dialogue_fog.json",
	"night": "res://characters/krzychu/dialogue_night.json",
}
const TALK_DISTANCE := 2.5
# walking: "Ja was kurwa wszystkich wyślę na wycieczkę do Chin!" now and then on the way,
# "Co jest kurwa?!" when the player stops him (same voice and direction, voice.json)
const SHOUT_LINES := [preload("res://characters/krzychu/wycieczka_1.mp3"), preload("res://characters/krzychu/wycieczka_2.mp3")]
const WHAT_LINES := [preload("res://characters/krzychu/co_jest_1.mp3"), preload("res://characters/krzychu/co_jest_2.mp3")]
# night mode: classic grumble + fearless "Ja się kurwa niczego nie boję, bo jestem Dzieckiem Boga!"
const DARK_LINES := [preload("res://characters/krzychu/ciemno_1.mp3"), preload("res://characters/krzychu/ciemno_2.mp3")]
const FEARLESS_LINES := [preload("res://characters/krzychu/nie_boje_1.mp3"), preload("res://characters/krzychu/nie_boje_2.mp3")]
const DARK_TIME := Vector2(20.0, 40.0)       # seconds between the lines; the first comes 4-10 s after nightfall
const STAND_TIME := Vector2(25.0, 55.0)      # seconds on one spot in the yard; Stasiu needs ~40 s to cross it
const VISIT_TIME := Vector2(60.0, 120.0)     # seconds by Ewonka's fence
const VISIT_EVERY := Vector2(240.0, 480.0)   # seconds of yard life between visits to Ewonka
const SHOUT_TIME := Vector2(12.0, 25.0)      # seconds between shouts while walking
const WALK_SPEED := 0.8
const STRIDE := 1.2                          # metres per full step cycle
const STOP_DISTANCE := 3.0                   # the player this close stops him
const RESUME_DISTANCE := 5.0                 # and he walks on when the player is this far for 2 s
# Spots he stands on (Godot x, z) and the way he faces there (yaw, 0 = +Z, towards the road).
const SPOTS := {
	"corner": [Vector2(-110.3, -6.4), 0.6],      # corner of the block by the drive, watching the road
	"mouth": [Vector2(-107.0, 4.6), 0.0],        # end of the drive, at the road
	"drive": [Vector2(-106.8, -10.0), 0.2],
	"front": [Vector2(-114.5, -3.0), 1.4],       # by the garden fence, under the block's windows
	"gates": [Vector2(-108.6, -25.3), 0.8],      # by the old garages and the workshop, looking over the yard
	"barn": [Vector2(-103.6, -23.6), 1.57],
	"car": [Vector2(-111.6, -22.4), 0.5],        # behind the white car in the yard
	"ewonka": [Vector2(-1.9, 6.35), 0.0],       # his old place by Ewonka's fence
	# only where the story sends him (story/days.gd):
	"lane": [Vector2(-11.4, 3.4), 0.9],          # in the lane by Jacek's, passing by quite by chance
	"table": [Vector2(-15.9, 5.05), 0.0],        # behind the table of crates in front of Jacek's fence
	"stop": [Vector2(-91.0, 17.4), PI],          # on the pavement by the bus shelter
}
const FAVOURITE := ["corner", "corner", "corner", "mouth", "mouth", "drive", "front", "gates", "barn", "car"]
# junctions: j* in the yard (round the parked car), r* along the main road east to Ewonka's
# (z 8.4, north of Marysia's lane)
const JUNCTIONS := {
	"j1": Vector2(-107.6, -1.5), "j2": Vector2(-106.6, -14.0), "j3": Vector2(-105.3, -23.9),
	"j4": Vector2(-111.6, -16.6), "r1": Vector2(-105.0, 8.4), "r2": Vector2(-79.0, 8.4),
	"r3": Vector2(-77.0, 8.6), "r4": Vector2(-58.0, 8.6), "r5": Vector2(-56.0, 8.3),
	"r6": Vector2(-9.0, 8.0), "r7": Vector2(-1.4, 7.3),
}
const EDGES := [["corner", "j1"], ["mouth", "j1"], ["front", "j1"], ["drive", "j1"], ["drive", "j2"],
	["j2", "j3"], ["j3", "gates"], ["j2", "barn"], ["j3", "barn"], ["j2", "j4"], ["j4", "car"],
	["car", "gates"], ["mouth", "r1"], ["r1", "r2"], ["r2", "r3"], ["r3", "r4"], ["r4", "r5"],
	["r5", "r6"], ["r6", "r7"], ["r7", "ewonka"], ["r6", "lane"], ["lane", "table"], ["r2", "stop"]]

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
var offers := false                      # could talk, but perhaps the player looks at somebody else (looked_at.gd)
var dialogue: DialogueBox
var talk_hint: Label
var state := "stand"                         # stand, walk, stopped, arrive
var state_time := 0.0
var stand_left := 0.0
var shout_left := 0.0
var at := "corner"                           # the spot he stands on, or is walking to
var visit_left := 0.0                        # seconds until the next walk to Ewonka's
var walk_from: Vector3
var walk_to: Vector3
var track: Vector3                           # point on the path; he weaves around it
var path: Array[Vector3] = []
var walked := 0.0
var gait := 0.0
var away := 0.0
var legs := {}                               # hip_r, knee_r, hip_l, knee_l
var atmosphere: Node
var dark_left := 0.0
var was_night := false
var aura_light: OmniLight3D
var glory := 1.0                         # how much of it: story/days.gd dims him at the table and lets him shine at 23:59
var aura_halo: MeshInstance3D
var aura_mat: StandardMaterial3D
var talk_partner: Node3D                     # set by Stasiu while the brothers talk: face him, stay put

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
	_make_night_aura()
	visit_left = randf_range(VISIT_EVERY.x * 0.5, VISIT_EVERY.y)
	stand_left = randf_range(10.0, 25.0)
	if Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--shots=")):
		stand_left = INF
		at = _nearest_spot()
	else:
		at = FAVOURITE.pick_random()
		var spot: Array = SPOTS[at]
		position = Vector3(spot[0].x, 0.0, spot[0].y)
		rotation.y = spot[1]
	track = position


func _make_night_aura() -> void:
	# Subtle warm-golden divine aura ("Dziecko Boga") active only in night mode.
	aura_light = OmniLight3D.new()
	aura_light.name = "DivineAuraLight"
	aura_light.position = Vector3(0.0, 1.34, 0.32)
	aura_light.light_color = Color(1.0, 0.88, 0.56)
	aura_light.light_energy = 2.8
	aura_light.omni_range = 6.5
	aura_light.omni_attenuation = 1.15
	aura_light.light_volumetric_fog_energy = 4.2
	aura_light.shadow_enabled = false
	aura_light.visible = false
	add_child(aura_light)

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.28, 0.65, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.94, 0.74, 1.0),
		Color(1.0, 0.86, 0.50, 0.52),
		Color(0.95, 0.76, 0.36, 0.14),
		Color(0.9, 0.70, 0.30, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128

	aura_mat = StandardMaterial3D.new()
	aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	aura_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	aura_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	aura_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	aura_mat.albedo_texture = tex
	aura_mat.albedo_color = Color(1.5, 1.25, 0.72, 0.34)

	var quad := QuadMesh.new()
	quad.size = Vector2(2.35, 2.55)
	quad.material = aura_mat
	aura_halo = MeshInstance3D.new()
	aura_halo.name = "DivineAuraHalo"
	aura_halo.mesh = quad
	aura_halo.position = Vector3(0.0, 1.28, -0.05)
	aura_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aura_halo.visible = false
	add_child(aura_halo)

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
	var hushed := has_meta(&"no_talk")         # the story has him busy with something else (story/days.gd)
	_move(camera, delta, talking)
	_grumble_in_the_dark(delta, talking)
	if state == "walk":
		watching = false
		nearby = true                          # no "Do chin" greeting on the move
	elif not nearby and in_front and distance < 3.8 and not hushed:
		nearby = true
		if not voice.playing:                  # not over his own line in a talk with Stasiu
			wave_time = 0.0
			var mode_now := _current_mode()
			voice.stream = FEARLESS_LINES.pick_random() if mode_now == "night" else LINES.pick_random()
			voice.play()
	elif distance > 5.0:
		nearby = false
	tag.visible = watching and distance < 4.5 and not hushed
	var flat := Vector2(eye.x, eye.z)
	var reach := STOP_DISTANCE + 0.3 if state == "stopped" else TALK_DISTANCE   # he stopped for you: talk from there
	offers = not talking and not hushed and in_front and flat.length() < reach and state != "walk"
	can_talk = offers and LookedAt.most(self, camera)
	talk_hint.visible = can_talk
	if not talking and not hushed and state != "walk":
		_check_stare(camera, delta)
	var look := eye
	if talk_partner and not talking and not (in_front and distance < 3.0):
		look = to_local(talk_partner.global_position + Vector3.UP * 1.55) - Vector3.UP * 1.65
		watching = true
	var yaw := clampf(atan2(look.x,look.z),-.82,.82) if watching else .11*sin(.72*elapsed)
	var pitch := clampf(-atan2(look.y,look.length()),-.32,.35) if watching else .04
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


func _current_mode() -> String:
	if atmosphere == null:
		atmosphere = get_parent().get_node_or_null("Atmosphere")
	if atmosphere == null:
		return "day"
	var m = atmosphere.get("mode")
	return String(m) if m != null else "day"


func _grumble_in_the_dark(delta: float, talking: bool) -> void:
	var night := _current_mode() == "night"
	if aura_light:
		aura_light.visible = night
		if night:
			var pulse := 0.5 + 0.5 * sin(elapsed * 1.85)
			aura_light.light_energy = (2.55 + 0.65 * pulse) * glory
			if aura_halo and aura_mat:
				aura_halo.visible = true
				aura_mat.albedo_color.a = (0.28 + 0.10 * pulse) * minf(1.0, 0.4 + 0.6 * glory)
		elif aura_halo:
			aura_halo.visible = false
	if night and not was_night:
		dark_left = randf_range(4.0, 10.0)
	was_night = night
	if not night or talking or has_meta(&"no_talk") and get_tree().has_group("modal"):
		return
	dark_left -= delta
	if dark_left <= 0.0 and not voice.playing:
		voice.stream = FEARLESS_LINES.pick_random() if randf() < 0.6 else DARK_LINES.pick_random()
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
	if can_talk and e.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		start_dialogue()


func start_dialogue() -> void:
	var mode_now := _current_mode()
	var path: String = DIALOGUE_FILES.get(mode_now, DIALOGUE_FILE)
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_error("Cannot read " + path)
		return
	var camera := get_viewport().get_camera_3d()
	var who: Node = camera.get_parent() if camera and camera.get_parent() is CharacterBody3D else null
	voice.stop()
	can_talk = false
	talk_hint.visible = false
	dialogue = DialogueBox.new()
	add_child(dialogue)
	dialogue.closed.connect(_on_dialogue_closed)
	dialogue.open(data, path.get_base_dir(), voice, who)


func _on_dialogue_closed() -> void:
	dialogue = null
	stare = 0.0
	since_stare_line = 0.0


# ---------------------------------------------------------------- life in the yard
func _move(camera: Camera3D, delta: float, talking: bool) -> void:
	state_time += delta
	if at != "ewonka":
		visit_left -= delta
	var to_player := camera.global_position - global_position
	to_player.y = 0.0
	var player_far := to_player.length()
	match state:
		"stand":
			stand_left -= delta
			if talk_partner:                     # talking to Stasiu: turn to him and stay
				stand_left = maxf(stand_left, 3.0)
				var d := talk_partner.global_position - global_position
				rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), clampf(delta * 2.0, 0.0, 1.0))
			if stand_left <= 0.0 and not talking and dialogue == null and player_far > STOP_DISTANCE:
				_go(_next_spot())
		"walk":
			if player_far < STOP_DISTANCE and not has_meta(&"no_talk"):
				_set_state("stopped")
				voice.stream = WHAT_LINES.pick_random()
				voice.play()
				wave_time = 0.0                    # throws his arm up
				return
			shout_left -= delta
			if shout_left <= 0.0 and not voice.playing and not has_meta(&"no_talk"):
				voice.stream = SHOUT_LINES.pick_random()
				voice.play()
				wave_time = 0.0
				shout_left = randf_range(SHOUT_TIME.x, SHOUT_TIME.y)
			if _walk(delta):
				_set_state("arrive")
		"stopped":                               # face the player and wait for him to go
			var want := atan2(to_player.x, to_player.z)
			rotation.y = lerp_angle(rotation.y, want, clampf(delta * 3.0, 0.0, 1.0))
			_settle(delta)
			away = away + delta if player_far > RESUME_DISTANCE and not talking else 0.0
			if away > 2.0 and not voice.playing:
				_set_state("walk")
		"arrive":                                # turn the way he likes to stand there
			rotation.y = lerp_angle(rotation.y, SPOTS[at][1], clampf(delta * 3.0, 0.0, 1.0))
			_settle(delta)
			if state_time > 1.2:
				var t: Vector2 = VISIT_TIME if at == "ewonka" else STAND_TIME
				if stand_left != INF:            # INF: the story told him to wait here
					stand_left = randf_range(t.x, t.y)
				nearby = false
				_set_state("stand")


## Stands on `spot` until let_go(), when the story needs him to be found (story/errands.gd, first_fog.gd, days.gd).
func keep_at(spot: String) -> void:
	at = spot
	path.clear()
	var p := _point(spot)
	global_position = Vector3(p.x, _ground_y(Vector3(p.x, 0, p.y)), p.y)
	rotation.y = SPOTS[spot][1]
	track = position
	_set_state("stand")
	stand_left = INF
	visit_left = INF


func let_go() -> void:
	stand_left = randf_range(10.0, 25.0)
	visit_left = randf_range(VISIT_EVERY.x, VISIT_EVERY.y)


func _next_spot() -> String:
	if at == "ewonka":
		visit_left = randf_range(VISIT_EVERY.x, VISIT_EVERY.y)
		return "corner"
	if visit_left <= 0.0:
		return "ewonka"
	var pick: String = at
	while pick == at:
		pick = FAVOURITE.pick_random()
	return pick


func _go(target: String) -> void:
	path.clear()
	for n in _route(at, target):
		path.append(Vector3(n.x, position.y, n.y))
	at = target
	walk_from = position
	walk_to = path[-1] if not path.is_empty() else position
	track = position
	shout_left = randf_range(4.0, 9.0)
	_set_state("walk")


func _point(name: String) -> Vector2:
	return SPOTS[name][0] if SPOTS.has(name) else JUNCTIONS[name]


func _nearest_spot() -> String:
	var best := "corner"
	for n in SPOTS:
		if _point(n).distance_to(Vector2(position.x, position.z)) < _point(best).distance_to(Vector2(position.x, position.z)):
			best = n
	return best


## Shortest way between two spots over EDGES (Dijkstra; the graph is tiny), without the start point.
func _route(from: String, to: String) -> Array[Vector2]:
	var dist := {from: 0.0}
	var prev := {}
	var open := [from]
	while not open.is_empty():
		open.sort_custom(func(a, b): return dist[a] < dist[b])
		var cur: String = open.pop_front()
		if cur == to:
			break
		for e in EDGES:
			var nxt: String = e[1] if e[0] == cur else (e[0] if e[1] == cur else "")
			if nxt == "":
				continue
			var d: float = dist[cur] + _point(cur).distance_to(_point(nxt))
			if not dist.has(nxt) or d < dist[nxt]:
				dist[nxt] = d
				prev[nxt] = cur
				open.append(nxt)
	var out: Array[Vector2] = []
	var n := to
	while prev.has(n):
		out.push_front(_point(n))
		n = prev[n]
	return out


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
			position = Vector3(walk_to.x, position.y, walk_to.z)
			return true
		return false
	var dir := to.normalized()
	track += dir * step
	walked += step
	# the weave fades out near both ends, so he leaves and arrives on his spot
	var ends := clampf(minf(track.distance_to(walk_from), track.distance_to(walk_to)) / 1.5, 0.0, 1.0)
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
