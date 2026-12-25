## Marian, Ewonka's husband (node "Marian", model from build_marian.py, voice in voice.json).
## Every minute or two, when the player is around, he comes to the kitchen window in the side wall of the
## brick house, opens it, leans out and calls Jacek Helikopter over for a chat. Jacek (npc.gd,
## visit_window) answers, walks up under the window, they talk (SCENES), say goodbye, Marian shuts the
## window and Jacek goes back to his fence. If Jacek is away he grumbles and shuts it again.
## Every other time he comes out instead, through the brown gate, with a rake for a cane and his dog Granda, and
## walks to Jacek's fence for the talk: outing.gd (state "out"; it borrows the lines and the subtitles from here).
## By day and in fog; not at night, not in --shots runs, and not while the story keeps Jacek hidden.
##
## The window of street.glb ("SideWin", a pane with a painted room behind it) is replaced after main.gd's
## _ready, without touching the Blender files: the back of its recess is cut out of "Walls", the kitchen
## (kuchnia.glb, moved with the house) stands behind it, and a frame, a hinged sash and a net curtain are
## built here. The wall's and window's collision stays as it was.
extends Node3D

const DISPLAY_NAME := "Marian"
const DIR := "res://characters/marian/"
const SCENES := {
	"a": ["a_m1", "a_j1", "a_m2", "a_j2", "a_m3"],
	"b": ["b_m1", "b_j1", "b_m2", "b_j2", "b_m3"],
	"c": ["c_m1", "c_j1", "c_m2", "c_j2", "c_m3"],
}
const CALLS := ["call_1", "call_2", "call_3"]
const ANSWERS := ["j_ide_1", "j_ide_2"]
const ENDS := ["end_1", "end_2"]
const NAME_COLORS := {"marian": Color(0.62, 0.74, 0.90), "jacek": Color(0.80, 0.80, 0.62)}

# the opening in the wall (Godot metres): outside at x -7, back of the recess at x -6.78
const RECESS_X := -6.78
const WIN_Z := Vector2(1.05, 2.00)              # the house front is at z 3.4 (HOUSE_DY in build_house.py)
const WIN_Y := Vector2(1.50, 2.80)
const PANE_X := -6.88
const MID_Z := 1.525
const FLOOR_Y := 0.69
const OPEN_ANGLE := 1.64

const ROOM_X := -4.95                    # where he stands when out of sight
const HANDLE_X := -6.30                  # at the closed window
const BACK_X := -5.72                    # clear of the swinging sash
const LEAN_X := -6.55
const LEAN := 0.95                       # radians
const UNDER_WINDOW := Vector3(-8.5, 0.0, MID_Z)

const FIRST_WAIT := Vector2(25.0, 45.0)
const WAIT := Vector2(75.0, 140.0)
const NEAR := 45.0                       # he only comes when the player is this near
const SUB_DISTANCE := 16.0
const GREET_DISTANCE := 5.0
const GAP := 0.4                         # seconds between lines
const TIMES := {"enter": 1.4, "open": 1.5, "lean": 1.1, "unlean": 1.0, "close": 1.4, "leave": 1.4}

var main: Node3D
var jacek: Node3D
var atmosphere: Node
var model: Node3D
var parts := {}
var voice: AudioStreamPlayer3D
var speaker: AudioStreamPlayer3D          # where his lines come from: `voice` at the window or the one outside
var outing: Node3D
var latch: AudioStreamPlayer3D
var hinge: Node3D
var handle: Node3D
var curtain: Node3D
var lamp: OmniLight3D
var daylight: OmniLight3D
var tag: Label3D
var sub_box: PanelContainer
var sub_who: Label
var sub_label: Label
var sub_tween: Tween
var lines := {}                          # key -> {who, text}

var built := false
var frozen := false
var state := "idle"                      # idle, enter, open, lean, call, answer, wait, chat, bye, unlean, close, leave; out, favour
var state_time := 0.0
var idle_left := 0.0
var pause_left := 0.0
var script_lines: Array = []             # keys still to be said in this state
var speaking: AudioStreamPlayer3D
var scene_order: Array = []
var last_call := ""
var alone := false                       # Jacek is not there to hear him
var greeted := false
var elapsed := 0.0
var hip_x := ROOM_X
var lean := 0.0
var wave := 0.0
var favour := false                      # Friday: he has a question for the player (story/errands.gd)
var walk_next := false                   # the window and the walk take turns


func _ready() -> void:
	main = get_parent()
	for l in JSON.parse_string(FileAccess.get_file_as_string(DIR + "voice.json"))["lines"]:
		lines[l["name"]] = l
	frozen = Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--shots="))
	idle_left = randf_range(FIRST_WAIT.x, FIRST_WAIT.y)
	_make_ui()
	set_physics_process(false)
	await main.ready
	jacek = main.get_node("Walker")
	atmosphere = main.get_node("Atmosphere")
	var walls := main.find_child("Walls", true, false) as MeshInstance3D
	var old := main.find_child("SideWin", true, false) as MeshInstance3D
	if walls == null or old == null:
		push_warning("Marian: Walls or SideWin not found, the window stays shut")
		return
	_cut_recess(walls)
	_build_window(old)
	old.hide()                               # its collision stays
	_build_kitchen()
	_build_man()
	atmosphere.mode_changed.connect(func(_m): _set_lamp())
	_set_lamp()
	outing = preload("res://characters/marian/outing.gd").new()
	outing.name = "Outing"
	outing.build(self)
	built = true
	set_physics_process(true)


# ---------------------------------------------------------------- building
func _cut_recess(walls: MeshInstance3D) -> void:
	var bodies := walls.get_children().filter(func(c): return c is StaticBody3D)
	for b in bodies:
		walls.remove_child(b)                # cut_mesh() would free the collision
	StreetMaterials.cut_mesh(walls, func(_n: String, a: Vector3, b: Vector3, c: Vector3) -> bool:
		return [a, b, c].all(func(p: Vector3) -> bool:
			return absf(p.x - RECESS_X) < 0.01 and p.z > WIN_Z.x - 0.02 and p.z < WIN_Z.y + 0.02 \
					and p.y > WIN_Y.x - 0.02 and p.y < WIN_Y.y + 0.02), false)
	for b in bodies:
		walls.add_child(b)


func _build_window(old: MeshInstance3D) -> void:
	var pvc := old.get_active_material(0)
	var glass := StandardMaterial3D.new()
	glass.resource_name = "MarianGlass"
	glass.albedo_color = Color(0.55, 0.62, 0.62, 0.16)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.04
	glass.metallic_specular = 0.7
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.72, 0.72, 0.70)
	metal.metallic = 0.6
	metal.roughness = 0.4
	var frame := Node3D.new()
	frame.name = "WindowFrame"
	add_child(frame)
	var a := WIN_Z.x
	var b := WIN_Z.y
	_ring(frame, Vector3(PANE_X - 0.035, WIN_Y.x, a), Vector3(PANE_X + 0.02, WIN_Y.y, b), 0.045, pvc)
	_box(frame, Vector3(-7.07, WIN_Y.x - 0.03, a - 0.03), Vector3(-6.9, WIN_Y.x + 0.004, b + 0.03), metal)
	hinge = Node3D.new()
	hinge.name = "Sash"
	hinge.position = Vector3(PANE_X + 0.03, 0, a + 0.035)
	add_child(hinge)
	var width := b - a - 0.07
	var y0 := WIN_Y.x + 0.035
	var y1 := WIN_Y.y - 0.035
	_ring(hinge, Vector3(-0.025, y0, 0), Vector3(0.03, y1, width), 0.06, pvc)
	var pane := _box(hinge, Vector3(-0.004, y0 + 0.05, 0.05), Vector3(0.004, y1 - 0.05, width - 0.05), glass)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	handle = Node3D.new()
	handle.position = Vector3(0.05, 2.06, width - 0.03)
	hinge.add_child(handle)
	_box(handle, Vector3(-0.02, -0.03, -0.012), Vector3(0.012, 0.03, 0.012), metal)
	_box(handle, Vector3(0.012, -0.11, -0.01), Vector3(0.026, 0.02, 0.01), metal)
	latch = AudioStreamPlayer3D.new()
	latch.name = "Latch"
	latch.stream = preload("res://audio/steps/wood_4.wav")
	latch.bus = &"SFX"
	latch.position = Vector3(PANE_X, 2.0, MID_Z)
	latch.unit_size = 3.0
	latch.max_distance = 25.0
	add_child(latch)


## Four bars round the rectangle a..b in the y-z plane, `w` wide.
func _ring(parent: Node3D, a: Vector3, b: Vector3, w: float, m: Material) -> void:
	_box(parent, a, Vector3(b.x, a.y + w, b.z), m)
	_box(parent, Vector3(a.x, b.y - w, a.z), b, m)
	_box(parent, Vector3(a.x, a.y + w, a.z), Vector3(b.x, b.y - w, a.z + w), m)
	_box(parent, Vector3(a.x, a.y + w, b.z - w), Vector3(b.x, b.y - w, b.z), m)


func _box(parent: Node3D, a: Vector3, b: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = (b - a).abs()
	mi.mesh = bm
	mi.position = (a + b) / 2.0
	mi.material_override = m
	parent.add_child(mi)
	return mi


func _build_kitchen() -> void:
	var room: Node3D = preload("res://characters/marian/kuchnia.glb").instantiate()
	room.name = "Kitchen"
	room.position.z = 3.4                    # kuchnia.glb was modelled with the house front at z = 0
	add_child(room)
	for mi: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
		mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	var net := StandardMaterial3D.new()
	net.resource_name = "MarianNet"
	net.albedo_color = Color(0.80, 0.79, 0.75, 0.80)
	net.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net.cull_mode = BaseMaterial3D.CULL_DISABLED
	net.roughness = 0.95
	curtain = Node3D.new()
	curtain.name = "Curtain"
	curtain.position = Vector3(-6.70, 0, WIN_Z.y + 0.14)
	add_child(curtain)
	_cloth(curtain, 0.62, 1.44, 3.0, 0.014, 0.0, net)
	var valance := Node3D.new()
	valance.position = Vector3(-6.67, 0, WIN_Z.y + 0.14)
	add_child(valance)
	_cloth(valance, 1.24, 2.70, 3.0, 0.012, 0.03, net)
	lamp = OmniLight3D.new()
	lamp.name = "KitchenLamp"
	lamp.position = Vector3(-5.2, 2.62, 1.45)
	lamp.light_color = Color(1.0, 0.80, 0.55)
	lamp.light_energy = 1.1
	lamp.omni_range = 4.2
	lamp.shadow_enabled = true
	lamp.visible = false
	add_child(lamp)
	daylight = OmniLight3D.new()             # what the window lets in; the sun never reaches this wall's room
	daylight.name = "Daylight"
	daylight.position = Vector3(-5.75, 2.25, 1.4)
	daylight.omni_range = 2.9
	daylight.omni_attenuation = 0.6
	daylight.light_specular = 0.0
	add_child(daylight)


## Pleated cloth hanging in the y-z plane, from the node's place towards -z.
func _cloth(parent: Node3D, width: float, y0: float, y1: float, depth: float, scallop: float, m: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 72
	for i in n + 1:
		var z := -width * i / n
		var x := depth * (sin(z * 105.0) + 0.5 * sin(z * 61.0 + 1.0))
		var low := y0 + scallop * absf(sin(z * 16.0))
		for y in [low, y1]:
			st.set_uv(Vector2(z, y))
			st.add_vertex(Vector3(x, y, z))
	for i in n:
		var k := i * 2
		for j in [k, k + 1, k + 2, k + 1, k + 3, k + 2]:
			st.add_index(j)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _build_man() -> void:
	model = preload("res://characters/marian/marian.glb").instantiate()
	model.name = "Model"
	model.rotation.y = PI / 2                # faces -x, out of the window
	add_child(model)
	for n: String in ["Torso", "Head", "Mouth", "shoulder_l", "shoulder_r", "elbow_l", "elbow_r"]:
		parts[n] = model.find_child(n, true, false)
	for n: String in ["fist_r", "hip_l", "hip_r", "Rake"]:       # for the walk only
		model.find_child(n, true, false).visible = false
	voice = AudioStreamPlayer3D.new()
	voice.name = "Voice"
	voice.position = Vector3(-7.15, 2.05, MID_Z)
	voice.unit_size = 6.0                    # he shouts across the lane
	voice.max_distance = 40.0
	add_child(voice)
	speaker = voice
	tag = Label3D.new()
	tag.name = "Nameplate"
	tag.text = DISPLAY_NAME
	tag.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	tag.font_size = 34
	tag.outline_size = 10
	tag.pixel_size = 0.0045
	tag.modulate = Color(0.96, 0.94, 0.86)
	tag.visible = false
	add_child(tag)
	model.visible = false


func _make_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "MarianUI"
	layer.layer = 5
	add_child(layer)
	var wrap := CenterContainer.new()
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.anchor_right = 1.0
	wrap.anchor_top = 1.0
	wrap.anchor_bottom = 1.0
	wrap.grow_vertical = Control.GROW_DIRECTION_BEGIN
	wrap.offset_bottom = -156
	layer.add_child(wrap)
	sub_box = PanelContainer.new()
	sub_box.add_to_group("remark")                    # ui/caption.gd keeps clear of it
	sub_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.02, 0.02, 0.72)
	style.border_color = Color(1.0, 1.0, 1.0, 0.16)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(10)
	sub_box.add_theme_stylebox_override("panel", style)
	sub_box.visible = false
	wrap.add_child(sub_box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	sub_box.add_child(row)
	sub_who = Label.new()
	sub_label = Label.new()
	for l: Label in [sub_who, sub_label]:
		l.add_theme_font_size_override("font_size", 19)
		row.add_child(l)
	sub_label.add_theme_color_override("font_color", Color(0.95, 0.94, 0.90))


## By day a soft fill, dimmer in fog. The kitchen light follows the plan of window_lights.gd: only if SideWin is one of its lit windows.
func _set_lamp() -> void:
	var lights := main.get_node_or_null("WindowLights")
	daylight.visible = atmosphere.mode != "night"
	daylight.light_energy = 0.12 if atmosphere.mode == "fog" else 0.5
	daylight.light_color = Color(0.86, 0.92, 1.0)
	lamp.visible = atmosphere.mode == "night" and lights != null \
			and lights.windows.any(func(w): return w["mi"].name == "SideWin")


# ---------------------------------------------------------------- behaviour
func _physics_process(dt: float) -> void:
	elapsed += dt
	state_time += dt
	var camera := get_viewport().get_camera_3d()
	if camera == null or frozen:
		return
	var near := camera.global_position.distance_to(Vector3(-7.0, 2.0, MID_Z))
	if state == "idle":
		idle_left -= dt
		if idle_left <= 0.0:
			_try_to_appear(near)
		return
	if state == "out":
		if _jacek_here():
			outing.run(dt, camera)
		else:
			outing.abort()
		return
	if not _jacek_here() and not alone:
		_vanish()                            # the story took Jacek away
		return
	_run(dt, near)
	if state != "idle":
		_pose(dt, camera)
		tag.visible = near < 6.5 and lean > 0.5
		tag.global_position = parts["Head"].global_position + Vector3(-0.1, 0.42, 0)


func _jacek_here() -> bool:
	return is_instance_valid(jacek) and jacek.visible and jacek.can_process()


func _try_to_appear(near: float) -> void:
	idle_left = 2.0                          # ask again soon
	if atmosphere.mode == "night" or near > NEAR or not _jacek_here() \
			or not get_tree().get_nodes_in_group("modal").is_empty():
		return
	if jacek.is_in_group("gallery_visitor"):
		appear(true)
	elif jacek.can_visit():
		if walk_next and outing.can_start(get_viewport().get_camera_3d()):
			go_out()
		else:
			appear(false)


## He comes out through the gate and walks to Jacek.
func go_out() -> void:
	alone = false
	walk_next = false
	_set_state("out")
	outing.start()


## Called by outing.gd when he is back behind the house.
func came_back() -> void:
	speaker = voice
	alone = false
	_set_state("idle")


## Starts the whole visit; `nobody` = Jacek is away and will not answer.
func appear(nobody := false) -> void:
	alone = nobody
	greeted = false
	walk_next = true
	model.visible = true
	_set_state("enter")


## Comes to the window for errands.gd, which speaks for him in the state "favour" and then clears `favour`.
func lean_out() -> void:
	favour = true
	appear(true)


func _set_state(next: String) -> void:
	state = next
	state_time = 0.0
	match next:
		"open":
			latch.play()
		"call":
			var pool := CALLS.filter(func(c): return c != last_call)
			last_call = "call_fog" if atmosphere.mode == "fog" else pool.pick_random()
			_script([last_call] if not alone else [last_call, "", "nobody"], 0.2)
		"answer":
			if not jacek.can_visit():        # he set off, or the player is talking to him
				alone = true
				_script(["", "nobody"], 0.5)
			else:
				jacek.visit_window(UNDER_WINDOW)
				_script([ANSWERS.pick_random()], 0.3)
		"chat":
			if scene_order.is_empty():
				scene_order = SCENES.keys()
				scene_order.shuffle()
			_script(SCENES[scene_order.pop_back()], 0.7)
		"bye":
			_script([ENDS.pick_random(), "j_nara"], 0.8)
		"unlean":
			if jacek.is_visiting():
				jacek.leave_window()
		"idle":
			model.visible = false
			tag.visible = false
			idle_left = randf_range(WAIT.x, WAIT.y)


func _run(dt: float, near: float) -> void:
	var f := smoothstep(0.0, 1.0, state_time / float(TIMES.get(state, 1.0)))
	match state:
		"enter":
			hip_x = lerpf(ROOM_X, HANDLE_X, f)
			curtain.scale.z = lerpf(1.0, 0.34, smoothstep(0.6, 1.0, f))
			_next(f, "open")
		"open":
			_swing(f)
			_next(f, "lean")
		"lean":
			hip_x = lerpf(BACK_X, LEAN_X, smoothstep(0.0, 0.6, f))
			lean = LEAN * smoothstep(0.35, 1.0, f)
			_next(f, "favour" if favour else "call")
		"favour":
			if not favour or state_time > 45.0:
				favour = false
				_set_state("unlean")
		"call":
			if _talk(dt, near):
				if alone:
					_set_state("unlean")
				elif jacek.can_visit() or state_time > 14.0:   # let him finish what he is saying
					_set_state("answer")
		"answer":
			if _talk(dt, near):
				_set_state("unlean" if alone else "wait")
		"wait":
			if jacek.dialogue:
				state_time = 0.0
			if not greeted and near < GREET_DISTANCE and state_time > 0.8 and script_lines.is_empty() \
					and not jacek.dialogue:
				greeted = true
				_script(["player"], 0.0)
			var quiet := _talk(dt, near)
			if quiet and jacek.state == "window" and state_time > 0.9:   # a moment for the greeting first
				_set_state("chat")
			elif state_time > 45.0:          # something keeps him
				_set_state("unlean")
		"chat":
			if _talk(dt, near):
				_set_state("bye")
		"bye":
			if _talk(dt, near):
				_set_state("unlean")
		"unlean":
			lean = LEAN * (1.0 - smoothstep(0.0, 0.7, f))
			hip_x = lerpf(LEAN_X, BACK_X, smoothstep(0.4, 1.0, f))
			_next(f, "close")
		"close":
			_swing(1.0 - f)
			if f >= 1.0:
				latch.play()
			_next(f, "leave")
		"leave":
			hip_x = lerpf(HANDLE_X, ROOM_X, f)
			curtain.scale.z = lerpf(0.34, 1.0, smoothstep(0.0, 0.4, f))
			_next(f, "idle")
	if state in ["call", "answer", "wait", "chat"] and atmosphere.mode == "night":
		voice.stop()
		_set_state("unlean")


func _next(f: float, to: String) -> void:
	if f >= 1.0:
		_set_state(to)


## The sash at `f` (0 shut, 1 open); he walks back with the handle.
func _swing(f: float) -> void:
	hinge.rotation.y = OPEN_ANGLE * f
	hip_x = clampf(handle.global_position.x + 0.52, HANDLE_X, BACK_X)


func _script(keys: Array, delay: float) -> void:
	script_lines = keys.duplicate()
	speaking = null
	pause_left = delay


## Says the lines of script_lines in turn; true when all have been said. "" is a silence of 3 s.
func _talk(dt: float, near: float) -> bool:
	if jacek.dialogue or jacek.singing.playing and not alone:
		if speaking == speaker:
			speaker.stop()
		pause_left = 0.9                     # let the player finish with him first
		return false
	if speaking and speaking.playing:
		return false
	if speaking:
		speaking = null
		pause_left = GAP
	pause_left -= dt
	if pause_left > 0.0:
		return false
	if script_lines.is_empty():
		return true
	var key: String = script_lines.pop_front()
	if key == "":
		pause_left = 3.0
		return false
	var line: Dictionary = lines[key]
	speaking = speaker if line["who"] == "marian" else jacek.voice
	speaking.stream = load(DIR + "voice/" + key + ".mp3")
	speaking.play()
	if near < SUB_DISTANCE:
		_show_sub(line, speaking.stream.get_length())
	return false


func _show_sub(line: Dictionary, length: float) -> void:
	sub_who.text = "Marian:" if line["who"] == "marian" else "Jacek:"
	sub_who.add_theme_color_override("font_color", NAME_COLORS[line["who"]])
	sub_label.text = "„" + line["text"] + "”"
	sub_box.visible = true
	sub_box.modulate.a = 0.0
	if sub_tween:
		sub_tween.kill()
	sub_tween = create_tween()
	sub_tween.tween_property(sub_box, "modulate:a", 1.0, 0.15)
	sub_tween.tween_interval(length + 0.1)
	sub_tween.tween_property(sub_box, "modulate:a", 0.0, 0.2)
	sub_tween.tween_callback(sub_box.hide)


func _vanish() -> void:
	voice.stop()
	if is_instance_valid(jacek) and jacek.is_visiting():
		jacek.leave_window()                 # when he is let out again he goes home, not under a shut window
	if sub_tween:
		sub_tween.kill()
	sub_box.hide()
	hinge.rotation.y = 0.0
	curtain.scale.z = 1.0
	lean = 0.0
	hip_x = ROOM_X
	_set_state("idle")


# ---------------------------------------------------------------- pose
func _pose(dt: float, camera: Camera3D) -> void:
	var talking := speaking == voice and voice.playing
	var walking := state in ["enter", "leave"]
	model.position = Vector3(hip_x, FLOOR_Y + (0.012 * absf(sin(elapsed * 6.0)) if walking else 0.0), MID_Z)
	var torso: Node3D = parts["Torso"]
	torso.rotation = Vector3(-lean + 0.012 * sin(elapsed * 1.6) - (0.03 * sin(elapsed * 5.0) if talking else 0.0),
			0.05 * sin(elapsed * 0.7) * lean, 0.03 * sin(elapsed * 6.0) if walking else 0.0)

	# the head turns to Jacek; to the player when greeting him or passing the time
	var head: Node3D = parts["Head"]
	var look := Vector3(-12.0, 1.6, 5.0)
	if state in ["wait", "chat", "bye", "answer"] and not alone:
		look = jacek.global_position + Vector3(0, 1.65, 0)
	if favour or talking and voice.stream.resource_path.ends_with("player.mp3"):
		look = camera.global_position
	if lean < 0.3:
		look = Vector3(-20.0, 2.2, MID_Z)
	var to := torso.global_basis.orthonormalized().inverse() * (look - head.global_position)
	var yaw := clampf(atan2(-to.x, -to.z), -1.1, 1.1)
	var pitch := clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.7, 1.05)
	var k := 1.0 - exp(-6.0 * dt)
	var nod := 0.05 * sin(elapsed * 7.3) * sin(elapsed * 2.1) if talking else 0.0
	head.rotation.y = lerp_angle(head.rotation.y, yaw, k)
	head.rotation.x = lerpf(head.rotation.x, pitch + nod, k)
	var jaw := absf(sin(elapsed * 11.0) * sin(elapsed * 4.3 + 0.7)) if talking else 0.0
	var mouth: MeshInstance3D = parts["Mouth"]
	var opening := lerpf(mouth.get_blend_shape_value(0), jaw, 1.0 - exp(-25.0 * dt))
	mouth.set_blend_shape_value(0, opening)

	# hands: hanging, at the handle, on the sill; the right one beckons while he calls
	var out := smoothstep(0.25, 0.95, lean / LEAN)
	wave = move_toward(wave, 1.0 if state == "call" and talking and not voice.stream.resource_path.ends_with("nobody.mp3") else 0.0, dt * 2.5)
	for side: String in ["l", "r"]:
		var sz := 1.0 if side == "l" else -1.0     # his left is towards the road (+z)
		var s: Vector3 = parts["shoulder_" + side].global_position
		var hang := s + Vector3(-0.08, -0.58, 0.04 * sz)
		var sill := Vector3(-7.03, WIN_Y.x + 0.055, MID_Z + 0.27 * sz)
		var target := hang.lerp(sill, out)
		var pole := Vector3(0.9, -0.2, 0.45 * sz)
		var twist := 1.2 * out
		if side == "l" and state in ["open", "close"]:
			var grip := smoothstep(0.0, 0.12, state_time / float(TIMES[state]))
			grip *= 1.0 - smoothstep(0.88, 1.0, state_time / float(TIMES[state]))
			target = target.lerp(handle.global_position + Vector3(0.05, 0, 0), grip)
		if side == "r" and wave > 0.0:
			var beck := 0.5 + 0.5 * sin(elapsed * 8.0)
			target = target.lerp(s + Vector3(-0.42 + 0.14 * beck, 0.24 + 0.08 * beck, -0.02), smoothstep(0.0, 1.0, wave))
			pole = pole.lerp(Vector3(-0.6, -1.0, -0.15), wave)
			twist = lerpf(twist, 0.6, wave)
		_reach(side, target, pole, twist * -sz)


const HAND := 0.35                           # metres from the elbow to the palm

## Two-bone reach: puts the palm of arm `side` at `target`, the elbow bent towards `pole`.
func _reach(side: String, target: Vector3, pole: Vector3, twist: float, man: Dictionary = {}) -> void:
	if man.is_empty():
		man = parts
	var arm: Node3D = man["shoulder_" + side]
	var elbow: Node3D = man["elbow_" + side]
	var s := arm.global_position
	var a := elbow.position.length()
	var d := clampf(s.distance_to(target), 0.12, a + HAND - 0.004)
	var dir := (target - s).normalized()
	var bend := (pole - dir * pole.dot(dir)).normalized()
	var c := clampf((a * a + d * d - HAND * HAND) / (2.0 * a * d), -1.0, 1.0)
	var e := s + dir * a * c + bend * a * sqrt(1.0 - c * c)
	var upper := (e - s).normalized()
	var fore := (s + dir * d - e).normalized()
	var axis := upper.cross(fore).normalized()
	arm.global_basis = _frame(upper, axis) * _frame(elbow.position.normalized(), Vector3.RIGHT).inverse()
	elbow.global_basis = Basis(fore, twist) * _frame(fore, axis) * _frame(Vector3.DOWN, Vector3.RIGHT).inverse()


func _frame(along: Vector3, side: Vector3) -> Basis:
	var x := (side - along * side.dot(along)).normalized()
	return Basis(x, along, x.cross(along))
