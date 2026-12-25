extends Node3D
## Młody — village gym bro ("koksiarz") at the twin duplex yard.
## Local +Z faces the street. Digs at two lawn spots beside the house and takes workout breaks
## on the driveway to pump biceps (curls), back (bent-over rows), shoulders (overhead press),
## and hit a double-bicep / lat flex with his shovel.
## Shows gym-bro barks (subtitles) when the player is nearby and opens a dialogue on [E].

const LookedAt = preload("res://characters/looked_at.gd")
const DISPLAY_NAME := "Młody"
const VOICE_DIR := "res://characters/mlody/voice/"
const DIALOGUE_FILES := {
	"day": "res://characters/mlody/dialogue.json",
	"fog": "res://characters/mlody/dialogue_fog.json",
	"night": "res://characters/mlody/dialogue_fog.json",
}

const SKIN = "c48c72"
const BLACK = "191b24"
const SPAN = 2.85

const BLOW := 0.42             # seconds from raising the shovel to the blow
const WALK_SPEED := 1.25
const TURN_SPEED := 4.5
const TALK_DISTANCE := 3.8
const GREET_DISTANCE := 4.8
const LEAVE_DISTANCE := 7.0
const SUB_DISTANCE := 14.5

## Yard circuit in local XZ (house east wall at x=-0.8, gate at z=+4.6, privet hedge from x=+2.4).
## Each stop: {"pos": Vector2, "yaw": float, "acts": Array of [act_name, duration_sec]}
const ROUTE := [
	{"pos": Vector2(0.0, 0.0), "yaw": 0.29, "acts": [["dig", 6.2]]},
	{"pos": Vector2(1.05, 2.55), "yaw": 0.12, "acts": [["curl", 6.2], ["row", 5.8], ["flex", 3.4]]},
	{"pos": Vector2(0.0, -SPAN), "yaw": 0.29, "acts": [["dig", 6.2]]},
	{"pos": Vector2(1.05, -1.20), "yaw": 0.26, "acts": [["row", 5.4], ["press", 5.2], ["flex", 3.2]]},
]

const BARKS := {
	"curl": [
		"Raz... dwa... trzy... Bicek aż krzyczy! Czterdzieści osiem na pompie, byku!",
		"Szpadel czy gryf — dla mięśnia to bez różnicy, liczy się napięcie!",
		"Łokcie przy żebrach i ciągniesz w górę! Bez bicka nie ma szacunku na wsi!",
		"O kurde, ale żyła na przedramieniu wyszła... Pompa siedzi jak złoto!",
	],
	"row": [
		"Łopatki ściągnięte! Plecy mają być szerokie jak wrota od stodoły!",
		"Wiosło szpadlem w opadzie — wchodzi w najszerszy grzbietu lepiej niż na siłce!",
		"Najpierw plecy, potem bicek — klasyk, mordo! W furtce się zaraz bokiem nie zmieszczę!",
		"Ciągnij do brzucha, plecy prosto! Kaptury same się nie zbudują!",
	],
	"press": [
		"Wyciskanie żołnierskie szpadlem! Barki jak kule armatnie, byku!",
		"Z błotem na łopacie jest lepsza progresja ciężaru! Dawaj, jeszcze dwa powtórzenia!",
		"Góra... kontrola w dół... Nic tak nie pompuje barków jak porządny szpadel!",
	],
	"flex": [
		"Spójrz na tego bicka... Rękawki zaraz pękną!",
		"Szerokie plecy to podstawa, mordo. Jak drzwi od Żuka!",
		"Forma na lato gotowa! Twaróg i piętnaście jajek robią robotę!",
	],
	"dig": [
		"Kopanie to najlepsze cardio. I jeszcze przedramię pali!",
		"Ziemia ciężka dzisiaj — idealnie na masę!",
		"Dwa ruchy szpadlem i zaraz lecę dobić serię na bica!",
	],
	"greet": [
		"Siema, byku! Ile bierzesz na klatę?",
		"O, mordo! Wpadłeś pooglądać pompę?",
		"Elo! Widzisz te plecy? Z boku już w furtkę nie wchodzę!",
	],
	"fog": [
		"Mgła czy nie mgła, trening sam się nie zrobi, mordo!",
		"Coś tam łazi za żywopłotem? Jak nie ma czterdziestu w łapie, niech nawet nie podchodzi!",
		"W wilgotnym powietrzu żyły lepiej wychodzą! Nie odpuszczam bicka przez pogodę!",
		"Stres podnosi kortyzol, byku — trzeba dobić serię na plecy, żeby masa nie spadła!",
	],
	"brutus": [
		"Brutus, spierdalaj!",
	],
}

var parts := {}
var actor := Node3D.new()
var chest := Node3D.new()
var tool_root := Node3D.new()
var tag := Label3D.new()

# State machine
var stop_idx := 0
var act_idx := 0
var state := "dig"            # dig, curl, row, press, flex, walk, talk, post (where the story put him, post())
var post_yaw := 0.0
var blow := -1.0              # seconds since he brought the shovel down on something, at his post
var resume_state := "dig"
var state_time := 0.0
var act_duration := 6.2
var walk_dist := 0.0
var elapsed := 0.0
var frozen := false

# Smoothed pose state (eliminates snapping between states)
var sm_chest_pos := Vector3(0, 0.94, 0)
var sm_chest_rot := Vector3.ZERO
var sm_tool_pos := Vector3(0.105, -0.072, 0.47)
var sm_tool_quat := Quaternion.IDENTITY
var sm_foot := [Vector3(-0.149, 0.079, -0.067), Vector3(0.149, 0.079, 0.147)]
var sm_boot_rot := [Vector3(0, -0.11, 0), Vector3(0, 0.11, 0)]
var sm_hand := [Vector3(-0.2, 1.1, 0.3), Vector3(0.2, 1.0, 0.3)]
var sm_elbow := [Vector3(-0.3, 1.1, 0.1), Vector3(0.3, 1.1, 0.1)]
var pose_ready := false

# Dialogue & ambient subtitle UI
var atmosphere: Node
var voice: AudioStreamPlayer3D
var dialogue: DialogueBox
var talk_hint: Label
var sub_box: PanelContainer
var sub_who: Label
var sub_label: Label
var sub_tween: Tween
var can_talk := false
var offers := false                      # could talk, but perhaps the player looks at somebody else (looked_at.gd)
var nearby := false
var bark_cooldown := 2.5
var last_bark := ""


func piece(parent: Node3D, key: String, pos: Vector3, size: Vector3, color: String, shape := "oval"):
	var obj := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.from_string(color, Color.WHITE)
	mat.roughness = .82
	if shape == "box":
		obj.mesh = BoxMesh.new()
	elif shape == "rod":
		var rod := CylinderMesh.new()
		rod.height = 1
		rod.radial_segments = 12
		obj.mesh = rod
	else:
		var ball := SphereMesh.new()
		ball.height = 1
		ball.radial_segments = 20
		ball.rings = 12
		obj.mesh = ball
	obj.material_override = mat
	parent.add_child(obj)
	obj.position = pos
	obj.scale = size
	parts[key] = obj
	return obj


func head_mesh():
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings = [[0,.033,.047,.045],[.018,.055,.067,.028],[.055,.073,.085,.012],[.1,.08,.096,0],[.15,.079,.1,-.002],[.19,.073,.091,-.005],[.218,.052,.065,-.006],[.232,.026,.034,-.006],[.236,.001,.001,0]]
	for j in 65:
		var h := .236*j/64
		var k := 1
		while k < rings.size()-1 and rings[k][0] < h:
			k += 1
		var a: Array = rings[k-1]
		var b: Array = rings[k]
		var f := inverse_lerp(float(a[0]),float(b[0]),h)
		for i in 64:
			var t := TAU*i/64
			var x: float = sin(t)*lerpf(a[1],b[1],f)
			var z: float = cos(t)*lerpf(a[2],b[2],f)+lerpf(a[3],b[3],f)
			if cos(t)>0:
				z += .024*bump(x,h,.087,.013,.017)+.012*bump(x,h,.11,.01,.03)
				z += .006*bump(x,h,.047,.027,.012)+.005*bump(abs(x)-.03,h,.14,.024,.009)-.005*bump(abs(x)-.03,h,.121,.016,.009)
			st.add_vertex(Vector3(x,h,z))
			if j:
				var n := j*64+i
				var m := j*64+(i+1)%64
				for idx in [n-64,n,m,m,m-64,n-64]:
					st.add_index(idx)
	st.generate_normals()
	var obj := MeshInstance3D.new()
	obj.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("face.gdshader")
	mat.set_shader_parameter("face",preload("face.webp"))
	obj.material_override = mat
	chest.add_child(obj)
	obj.position = Vector3(0,.655,.053)
	obj.scale = Vector3(1.21,1.14,1.15)
	for s in [-1,1]:
		piece(obj,"ear"+str(s),Vector3(s*.078,.095,0),Vector3(.026,.053,.035),SKIN)


func bump(x:float,h:float,y:float,w:float,r:float)->float:
	return exp(-pow(x/w,2)-pow((h-y)/r,2))


func _ready():
	add_child(actor)
	actor.add_child(chest)
	actor.add_child(tool_root)
	head_mesh()
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = .31
	shape.height = 1.84
	collider.shape = shape
	actor.add_child(body)
	body.add_child(collider)
	collider.position.y = .93
	var model = preload("mlody.glb").instantiate()
	actor.add_child(model)
	for key in ["Jersey","Pelvis","ArmL","ArmR","WristL","WristR","ThighL","ThighR","CalfL","CalfR","BootL","BootR"]:
		parts[key] = model.find_child(key,true,false)
	parts["Jersey"].reparent(chest,false)
	for side in [-1,1]:
		var id := str(side)
		for j in 4:
			piece(actor,"finger"+id+str(j),Vector3.ZERO,Vector3.ONE,"b77e64")
		piece(actor,"thumb"+id,Vector3.ZERO,Vector3.ONE,SKIN)
		piece(actor,"hand"+id,Vector3.ZERO,Vector3.ONE,SKIN)
	piece(tool_root,"shaft",Vector3(0,.688,0),Vector3(.038,.967,.038),"a77342","rod")
	piece(tool_root,"socket",Vector3(0,.28,0),Vector3(.048,.175,.048),"393b3e","rod")
	piece(tool_root,"blade",Vector3(0,.159,0),Vector3(.212,.245,.023),"575b60","box")
	piece(tool_root,"edge",Vector3(0,.049,0),Vector3(.212,.102,.026),"67645d")
	for side in [-1,1]:
		piece(tool_root,"fork"+str(side),Vector3(.044*side,1.19,0),Vector3(.023,.163,.025),BLACK,"rod").rotation.z = -.44*side
	piece(tool_root,"grip",Vector3(0,1.258,0),Vector3(.038,.174,.038),"b94722","rod").rotation.z = PI/2
	for i in 7:
		piece(actor,"soil"+str(i),Vector3.ZERO,Vector3(.065,.046,.054),"543721")
	for i in 2:
		piece(self,"earth"+str(i),Vector3(.19,.012,.44-i*SPAN),Vector3(.56,.094,.46),"533821")
		for j in 6:
			piece(self,"clod%s_%s"%[i,j],Vector3(.03+.047*j,.056,.55+.048*sin(j*4.)-i*SPAN),Vector3(.105,.058+.035*cos(j*3.),.082),"69462d")
	actor.add_child(tag)
	tag.text = DISPLAY_NAME
	tag.position.y = 2.1
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 34
	tag.pixel_size = .0028
	tag.outline_size = 8
	tag.visibility_range_end = 10
	tag.visibility_range_end_margin = 2

	voice = AudioStreamPlayer3D.new()
	voice.name = "Voice"
	voice.position = Vector3(0, 1.65, 0.1)
	voice.unit_size = 4.0
	voice.max_distance = 25.0
	actor.add_child(voice)

	_make_ui()
	atmosphere = get_parent().get_node_or_null("Atmosphere") if get_parent() else null
	if Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--shots=")):
		frozen = true

	var first: Dictionary = ROUTE[0]
	actor.position = Vector3(first["pos"].x, 0.0, first["pos"].y)
	actor.rotation.y = first["yaw"]
	_enter_act(0, 0)
	_apply_pose(1.0)


func _make_ui() -> void:
	var ui_layer := CanvasLayer.new()
	ui_layer.name = "MlodyUI"
	ui_layer.layer = 5
	add_child(ui_layer)

	talk_hint = Label.new()
	talk_hint.text = "[E]  Pogadaj z Młodym"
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
	sub_who.text = "Młody:"
	sub_who.add_theme_font_size_override("font_size", 19)
	sub_who.add_theme_color_override("font_color", Color(0.92, 0.62, 0.34))
	row.add_child(sub_who)

	sub_label = Label.new()
	sub_label.add_theme_font_size_override("font_size", 19)
	sub_label.add_theme_color_override("font_color", Color(0.95, 0.94, 0.90))
	row.add_child(sub_label)


func _mode() -> String:
	if atmosphere == null and get_parent():
		atmosphere = get_parent().get_node_or_null("Atmosphere")
	if atmosphere == null:
		return "day"
	var m = atmosphere.get("mode")
	return String(m) if m != null else "day"


func _enter_act(s_idx: int, a_idx: int) -> void:
	stop_idx = s_idx
	act_idx = a_idx
	var acts: Array = ROUTE[stop_idx]["acts"]
	var act: Array = acts[act_idx]
	state = act[0]
	act_duration = float(act[1])
	state_time = 0.0


## Stands at `at` (x, z in the world) turned to `look`, leaning on his shovel, until go_home().
func post(at: Vector2, look: Vector2) -> void:
	var from := Vector3(at.x, 1.5, at.y)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0, 1))
	actor.global_position = Vector3(at.x, hit.position.y if hit else 0.0, at.y)
	post_yaw = atan2(look.x - at.x, look.y - at.y) - global_rotation.y
	actor.rotation.y = post_yaw
	state = "post"
	state_time = 0.0
	blow = -1.0
	_hide_bark()


func go_home() -> void:
	var first: Dictionary = ROUTE[0]
	actor.position = Vector3(first["pos"].x, 0.0, first["pos"].y)
	actor.rotation.y = first["yaw"]
	blow = -1.0
	_enter_act(0, 0)


## From his post: one blow of the shovel at `point`. It lands after BLOW seconds.
func strike(point: Vector3) -> void:
	var to := to_local(point) - actor.position
	actor.rotation.y = atan2(to.x, to.z)
	blow = 0.0


func _show_bark(category: String, duration := 4.8) -> void:
	if dialogue != null or has_meta(&"no_talk"):
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	if camera.global_position.distance_to(actor.global_position + Vector3(0, 1.4, 0)) > SUB_DISTANCE:
		return
	var pool: Array = BARKS.get(category, [])
	if pool.is_empty():
		return
	var idx := randi() % pool.size()
	if pool.size() > 1 and pool[idx] == last_bark:
		idx = (idx + 1) % pool.size()
	var line: String = pool[idx]
	last_bark = line
	_play_bark_voice(category, idx)
	sub_label.text = line
	sub_box.modulate.a = 1.0
	sub_box.visible = true
	if sub_tween:
		sub_tween.kill()
	sub_tween = create_tween()
	sub_tween.tween_interval(duration)
	sub_tween.tween_property(sub_box, "modulate:a", 0.0, 0.5)
	sub_tween.tween_callback(func(): sub_box.visible = false)


func _play_bark_voice(category: String, idx: int) -> void:
	if voice == null or voice.playing:
		return
	var path := VOICE_DIR + "%s_%d_%d.mp3" % [category, idx, randi_range(1, 2)]
	if ResourceLoader.exists(path):
		var stream := load(path) as AudioStream
		if stream:
			voice.stream = stream
			voice.play()


func _hide_bark() -> void:
	if sub_tween:
		sub_tween.kill()
	if sub_box:
		sub_box.visible = false


## Called by Brutus when the dog pesters Młody too closely or barks right beside him.
func scold_brutus() -> void:
	if dialogue != null:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_to(actor.global_position + Vector3(0, 1.4, 0)) > SUB_DISTANCE:
		return
	_show_bark("brutus", 3.4)
	bark_cooldown = maxf(bark_cooldown, 4.5)


func _input(e: InputEvent) -> void:
	if can_talk and e.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		start_dialogue()


func start_dialogue() -> void:
	var path: String = DIALOGUE_FILES.get(_mode(), DIALOGUE_FILES["day"])
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_error("Cannot read " + path)
		return
	var camera := get_viewport().get_camera_3d()
	var who: Node = camera.get_parent() if camera and camera.get_parent() is CharacterBody3D else null
	_hide_bark()
	if voice:
		voice.stop()
	can_talk = false
	talk_hint.visible = false
	if state != "talk":
		resume_state = state
		state = "talk"
		state_time = 0.0
	dialogue = DialogueBox.new()
	add_child(dialogue)
	dialogue.closed.connect(_on_dialogue_closed)
	dialogue.open(data, path.get_base_dir(), voice, who)


func _on_dialogue_closed() -> void:
	if voice:
		voice.stop()
	dialogue = null
	nearby = true
	state = resume_state
	state_time = 0.0
	bark_cooldown = 4.5


func span(key:String,a:Vector3,b:Vector3,w:float,depth:float):
	var obj:MeshInstance3D = parts[key]
	var axis := (b-a).normalized()
	var cross := axis.cross(Vector3.FORWARD).normalized()
	if cross.length_squared()<.01:
		cross = Vector3.RIGHT
	obj.transform = Transform3D(Basis(cross*w,axis*(a.distance_to(b)+w*.67),cross.cross(axis)*depth),(a+b)*.5)


func limb(key:String, a:Vector3, b:Vector3, length_m:float):
	var axis := b-a
	var basis := Basis(Quaternion(Vector3.DOWN,axis.normalized()))
	basis.y *= axis.length()/length_m
	parts[key].transform = Transform3D(basis,a)


func _physics_process(delta: float) -> void:
	elapsed += delta
	if not frozen:
		state_time += delta
		_update_routine(delta)
	_update_player_interaction(delta)
	_apply_pose(delta, state if state != "post" else ("blow" if blow >= 0.0 else "talk"))


func _update_routine(dt: float) -> void:
	if state == "talk":
		var camera := get_viewport().get_camera_3d()
		if camera:
			var local_cam := to_local(camera.global_position) - actor.position
			var want := atan2(local_cam.x, local_cam.z)
			actor.rotation.y = lerp_angle(actor.rotation.y, want, clampf(dt * 5.0, 0.0, 1.0))
		return

	if state == "post":
		if blow >= 0.0:
			blow = blow + dt if blow < 1.3 else -1.0
		else:
			actor.rotation.y = lerp_angle(actor.rotation.y, post_yaw, clampf(dt * 3.8, 0.0, 1.0))
		return

	if state == "walk":
		var goal2: Vector2 = ROUTE[stop_idx]["pos"]
		var goal := Vector3(goal2.x, 0.0, goal2.y)
		var diff := goal - actor.position
		diff.y = 0.0
		var dist := diff.length()
		if dist < 0.08:
			actor.position.x = goal.x
			actor.position.z = goal.z
			_enter_act(stop_idx, 0)
			if bark_cooldown <= 0.0:
				_try_activity_bark()
			return
		var want_yaw := atan2(diff.x, diff.z)
		actor.rotation.y = lerp_angle(actor.rotation.y, want_yaw, clampf(dt * TURN_SPEED, 0.0, 1.0))
		var step_len := minf(WALK_SPEED * dt, dist)
		actor.position += diff.normalized() * step_len
		walk_dist += step_len
		return

	# Performing an activity at the current stop
	var target_yaw: float = ROUTE[stop_idx]["yaw"]
	actor.rotation.y = lerp_angle(actor.rotation.y, target_yaw, clampf(dt * 3.8, 0.0, 1.0))
	if state_time >= act_duration:
		var acts: Array = ROUTE[stop_idx]["acts"]
		if act_idx + 1 < acts.size():
			_enter_act(stop_idx, act_idx + 1)
			if bark_cooldown <= 0.0:
				_try_activity_bark()
		else:
			stop_idx = (stop_idx + 1) % ROUTE.size()
			act_idx = 0
			state = "walk"
			state_time = 0.0


func _try_activity_bark() -> void:
	var mode := _mode()
	if mode != "day" and randf() < 0.55:
		_show_bark("fog", 5.0)
	else:
		_show_bark(state, 4.6)
	bark_cooldown = randf_range(7.5, 13.0)


func _update_player_interaction(dt: float) -> void:
	bark_cooldown = maxf(0.0, bark_cooldown - dt)
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var dist := camera.global_position.distance_to(actor.global_position + Vector3(0, 1.4, 0))
	var talking := dialogue != null

	if not talking:
		if not nearby and dist < GREET_DISTANCE:
			nearby = true
			if bark_cooldown <= 1.5:
				_show_bark("greet" if _mode() == "day" else "fog", 4.5)
				bark_cooldown = 9.0
		elif dist > LEAVE_DISTANCE:
			nearby = false
		elif dist < SUB_DISTANCE and bark_cooldown <= 0.0 and state != "walk":
			_try_activity_bark()

	offers = not talking and dist < TALK_DISTANCE and not has_meta(&"no_talk")
	can_talk = offers and LookedAt.most(self, get_viewport().get_camera_3d())
	talk_hint.visible = can_talk
	tag.visible = not has_meta(&"no_talk")


func _apply_pose(dt: float, pose: String = state) -> void:
	var c_pos := Vector3(0, 0.94, 0)
	var c_rot := Vector3(0.03, 0.0, 0.0)
	var t_pos := Vector3(0.36, -0.02, 0.26)
	var t_quat := Quaternion.IDENTITY
	var f_pos := [Vector3(-0.15, 0.079, -0.04), Vector3(0.15, 0.079, 0.04)]
	var b_rot := [Vector3(0, -0.11, 0), Vector3(0, 0.11, 0)]
	var h_pos := [Vector3.ZERO, Vector3.ZERO]
	var e_pos := [Vector3.ZERO, Vector3.ZERO]

	var show_soil := false
	var dig_cycle := 0.0

	match pose:
		"dig":
			dig_cycle = fmod(state_time, 2.85)
			var push := smoothstep(.32, .91, dig_cycle) * (1. - smoothstep(1.38, 2.35, dig_cycle))
			var lift := smoothstep(1.32, 1.98, dig_cycle) * (1. - smoothstep(2., 2.8, dig_cycle))
			c_pos = Vector3(0.0, .94 - .119 * push + .005 * sin(elapsed * 4.0), -.087 * push)
			c_rot = Vector3(.055 + .59 * push, -.42 * lift, -.042 * lift)
			t_pos = Vector3(.105 + .32 * lift, -.072 - .085 * push + .49 * lift, .47 + .15 * lift)
			t_quat = Quaternion.from_euler(Vector3(-.12 + .31 * push - .6 * lift, 0.0, .2 * lift))
			f_pos = [Vector3(-0.149, 0.079, 0.04 - 0.107), Vector3(0.149, 0.079, 0.04 + 0.107)]
			show_soil = dig_cycle > 1.46 and dig_cycle < 2.64
			var t_xform := Transform3D(Basis(t_quat), t_pos)
			var c_xform := Transform3D(Basis.from_euler(c_rot), c_pos)
			for idx in 2:
				var side := -1 if idx == 0 else 1
				var sh := c_xform * Vector3(.226 * side, .508, 0)
				h_pos[idx] = t_xform * Vector3(0, 1.255 if side < 0 else .93, 0)
				e_pos[idx] = _ik_elbow(sh, h_pos[idx], Vector3(.46 * side, -1.0, -.54))

		"walk":
			var phase_step := walk_dist * 1.45
			var step_angle := phase_step * TAU
			var stride := cos(step_angle)
			c_pos = Vector3(.024 * sin(step_angle), .94 - .032 * absf(stride), 0.0)
			c_rot = Vector3(.05, .11 * stride, .04 * sin(step_angle))
			# Carry shovel casually in right hand, angled slightly forward
			t_pos = Vector3(.34, .12 + .02 * absf(stride), .30 - .05 * stride)
			t_quat = Quaternion.from_euler(Vector3(.18 - .06 * stride, 0.0, -.06))
			var t_xform := Transform3D(Basis(t_quat), t_pos)
			var c_xform := Transform3D(Basis.from_euler(c_rot), c_pos)
			for idx in 2:
				var side := -1 if idx == 0 else 1
				var ph := fposmod(phase_step + (0.5 if side < 0 else 0.0), 1.0)
				var swing := maxf(0.0, (ph - 0.5) * 2.0)
				var travel := 0.25 - ph if ph < 0.5 else 0.5 * smoothstep(0.0, 1.0, swing) - 0.25
				f_pos[idx] = Vector3(side * 0.10, 0.079 + 0.095 * sin(PI * swing), 0.03 + travel * 0.92)
				b_rot[idx] = Vector3(0.22 * sin(TAU * swing), 0.08 * side, 0.0)
				var sh := c_xform * Vector3(.226 * side, .508, 0)
				if side < 0:
					h_pos[idx] = Vector3(-.30, .89, .08 + .22 * stride)
				else:
					h_pos[idx] = t_xform * Vector3(0, .76, 0)
				e_pos[idx] = _ik_elbow(sh, h_pos[idx], Vector3(.42 * side, -1.0, -.55))

		"curl":
			# Bicep curls with the shovel held horizontally like a barbell!
			var rep_phase := state_time * 3.8
			var raw := 0.5 - 0.5 * cos(rep_phase)
			var rep := smoothstep(0.04, 0.96, raw)
			c_pos = Vector3(0.0, 0.94 + 0.014 * rep, -0.02 * rep)
			c_rot = Vector3(0.02 - 0.09 * rep, 0.03 * sin(rep_phase * 0.5), 0.0)
			var bar_y := lerpf(0.88, 1.31, rep)
			var bar_z := 0.19 + 0.14 * sin(PI * rep)
			t_pos = Vector3(0.66, bar_y, bar_z)
			t_quat = Quaternion.from_euler(Vector3(0.0, 0.0, PI * 0.5))
			f_pos = [Vector3(-0.17, 0.079, -0.02), Vector3(0.17, 0.079, 0.03)]
			var t_xform := Transform3D(Basis(t_quat), t_pos)
			var c_xform := Transform3D(Basis.from_euler(c_rot), c_pos)
			for idx in 2:
				var side := -1 if idx == 0 else 1
				var sh := c_xform * Vector3(.226 * side, .508, 0)
				h_pos[idx] = t_xform * Vector3(0, 0.92 if side < 0 else 0.40, 0)
				e_pos[idx] = _ik_elbow(sh, h_pos[idx], Vector3(0.18 * side, -1.0, -0.28))

		"row":
			# Bent-over barbell rows with the shovel — hitting the back (plecy)!
			var rep_phase := state_time * 4.2
			var raw := 0.5 - 0.5 * cos(rep_phase)
			var rep := smoothstep(0.05, 0.95, raw)
			c_pos = Vector3(0.0, 0.85 + 0.02 * rep, -0.07)
			c_rot = Vector3(0.64 - 0.07 * rep, 0.0, 0.0)
			var bar_y := lerpf(0.68, 0.99, rep)
			var bar_z := lerpf(0.45, 0.25, rep)
			t_pos = Vector3(0.66, bar_y, bar_z)
			t_quat = Quaternion.from_euler(Vector3(0.0, 0.0, PI * 0.5))
			f_pos = [Vector3(-0.20, 0.079, -0.03), Vector3(0.20, 0.079, 0.03)]
			var t_xform := Transform3D(Basis(t_quat), t_pos)
			var c_xform := Transform3D(Basis.from_euler(c_rot), c_pos)
			for idx in 2:
				var side := -1 if idx == 0 else 1
				var sh := c_xform * Vector3(.226 * side, .508, 0)
				h_pos[idx] = t_xform * Vector3(0, 0.92 if side < 0 else 0.40, 0)
				e_pos[idx] = _ik_elbow(sh, h_pos[idx], Vector3(0.48 * side, 0.45, -1.0))

		"press":
			# Overhead military press with the shovel — shoulders & upper back!
			var rep_phase := state_time * 3.6
			var raw := 0.5 - 0.5 * cos(rep_phase)
			var rep := smoothstep(0.05, 0.95, raw)
			c_pos = Vector3(0.0, 0.94 + 0.015 * rep, -0.02 * rep)
			c_rot = Vector3(-0.04 - 0.05 * rep, 0.0, 0.0)
			var bar_y := lerpf(1.37, 1.94, rep)
			var bar_z := lerpf(0.22, 0.11, rep)
			t_pos = Vector3(0.66, bar_y, bar_z)
			t_quat = Quaternion.from_euler(Vector3(0.0, 0.0, PI * 0.5))
			f_pos = [Vector3(-0.18, 0.079, -0.04), Vector3(0.18, 0.079, 0.04)]
			var t_xform := Transform3D(Basis(t_quat), t_pos)
			var c_xform := Transform3D(Basis.from_euler(c_rot), c_pos)
			for idx in 2:
				var side := -1 if idx == 0 else 1
				var sh := c_xform * Vector3(.226 * side, .508, 0)
				h_pos[idx] = t_xform * Vector3(0, 0.92 if side < 0 else 0.40, 0)
				e_pos[idx] = _ik_elbow(sh, h_pos[idx], Vector3(0.65 * side, -0.85, 0.25))

		"blow":
			# Both hands on the shaft: up over the head, then the blade flat on the ground in front of him
			var up := smoothstep(0.0, 0.26, blow) * (1.0 - smoothstep(0.30, BLOW, blow))
			var low := smoothstep(0.30, BLOW, blow) * (1.0 - smoothstep(0.8, 1.25, blow))
			c_pos = Vector3(0.0, 0.94 - 0.12 * low, -0.05 * low)
			c_rot = Vector3(-0.18 * up + 0.62 * low, 0.0, 0.0)
			# the shaft runs from the hands (y 1.25) to the blade (y 0.05)
			t_quat = Quaternion.from_euler(Vector3(lerpf(lerpf(PI * 0.75, PI * 1.05, up), PI * 0.545, low), 0.0, 0.0))
			t_pos = Vector3(0.0, lerpf(lerpf(1.45, 2.65, up), 0.16, low), lerpf(lerpf(1.0, 0.1, up), 1.72, low))
			f_pos = [Vector3(-0.20, 0.079, -0.12), Vector3(0.20, 0.079, 0.16)]
			var t_xform := Transform3D(Basis(t_quat), t_pos)
			var c_xform := Transform3D(Basis.from_euler(c_rot), c_pos)
			for idx in 2:
				var side := -1 if idx == 0 else 1
				var sh := c_xform * Vector3(.226 * side, .508, 0)
				h_pos[idx] = t_xform * Vector3(0, 1.22 if side < 0 else 0.86, 0)
				e_pos[idx] = _ik_elbow(sh, h_pos[idx], Vector3(0.6 * side, -0.8, -0.2))

		"flex":
			# Classic gym-bro double-bicep + lat spread flex, shovel planted beside him!
			var sway := sin(state_time * 2.2)
			var pump := 0.5 + 0.5 * sin(state_time * 5.0)
			c_pos = Vector3(0.0, 0.955 + 0.01 * pump, 0.0)
			c_rot = Vector3(-0.09, 0.22 * sway, -0.04 * sway)
			t_pos = Vector3(0.46, -0.04, 0.20)
			t_quat = Quaternion.from_euler(Vector3(0.05, 0.0, -0.09))
			f_pos = [Vector3(-0.19, 0.079, -0.03), Vector3(0.19, 0.079, 0.05)]
			var c_xform := Transform3D(Basis.from_euler(c_rot), c_pos)
			for idx in 2:
				var side := -1 if idx == 0 else 1
				var sh := c_xform * Vector3(.226 * side, .508, 0)
				h_pos[idx] = sh + Vector3(side * (0.172 - 0.015 * pump), 0.345 + 0.015 * pump, 0.095)
				e_pos[idx] = sh + Vector3(side * 0.305, 0.055 + 0.01 * pump, 0.018)

		"talk":
			# Leaning casually on the shovel while talking to the player
			var breath := sin(elapsed * 2.4)
			c_pos = Vector3(0.0, 0.945 + 0.008 * breath, 0.0)
			c_rot = Vector3(-0.02, 0.05 * sin(elapsed * 1.1), 0.02)
			t_pos = Vector3(0.36, -0.02, 0.26)
			t_quat = Quaternion.from_euler(Vector3(0.06, 0.0, -0.05))
			f_pos = [Vector3(-0.16, 0.079, -0.02), Vector3(0.16, 0.079, 0.04)]
			var t_xform := Transform3D(Basis(t_quat), t_pos)
			var c_xform := Transform3D(Basis.from_euler(c_rot), c_pos)
			for idx in 2:
				var side := -1 if idx == 0 else 1
				var sh := c_xform * Vector3(.226 * side, .508, 0)
				if side < 0:
					# Left hand proudly on hip / slight gesture
					h_pos[idx] = Vector3(-0.26, 0.99 + 0.02 * sin(elapsed * 3.1), 0.09)
					e_pos[idx] = _ik_elbow(sh, h_pos[idx], Vector3(-0.9, -0.2, -0.3))
				else:
					h_pos[idx] = t_xform * Vector3(0, 1.24, 0)
					e_pos[idx] = _ik_elbow(sh, h_pos[idx], Vector3(0.55, -0.8, -0.35))

	# Smoothly blend toward target pose
	var k := 1.0 if not pose_ready else clampf(1.0 - exp((-10.0 if pose != "blow" else -28.0) * dt), 0.0, 1.0)
	pose_ready = true
	sm_chest_pos = sm_chest_pos.lerp(c_pos, k)
	sm_chest_rot = sm_chest_rot.lerp(c_rot, k)
	sm_tool_pos = sm_tool_pos.lerp(t_pos, k)
	sm_tool_quat = sm_tool_quat.slerp(t_quat, k)
	for idx in 2:
		sm_foot[idx] = sm_foot[idx].lerp(f_pos[idx], k)
		sm_boot_rot[idx] = sm_boot_rot[idx].lerp(b_rot[idx], k)
		sm_hand[idx] = sm_hand[idx].lerp(h_pos[idx], k)
		sm_elbow[idx] = sm_elbow[idx].lerp(e_pos[idx], k)

	# Apply transforms to skeleton & shovel
	chest.position = sm_chest_pos
	chest.rotation = sm_chest_rot
	parts.Pelvis.position = sm_chest_pos
	tool_root.position = sm_tool_pos
	tool_root.basis = Basis(sm_tool_quat)

	for j in 7:
		var soil: MeshInstance3D = parts["soil" + str(j)]
		soil.visible = show_soil
		if soil.visible:
			var u := clampf((dig_cycle - 1.97 - .018 * j) / .55, 0.0, 1.0)
			var start := tool_root.transform * Vector3((j - 3) * .022, .171, .035)
			var end := Vector3(.11 + j * .032, .038, .52 + .088 * sin(j * 5.0))
			soil.position = start.lerp(end, u) + Vector3.UP * .13 * sin(PI * u)

	for idx in 2:
		var side := -1 if idx == 0 else 1
		var id := str(side)
		var suffix := "L" if side < 0 else "R"
		var foot: Vector3 = sm_foot[idx]
		var hip := chest.position + Vector3(.099 * side, 0, 0)
		var knee_axis := (foot - hip).normalized()
		var knee := (hip + foot) * .5 + Vector3(.11 * side, 0, 1).slide(knee_axis).normalized() * sqrt(maxf(.001, .44 * .44 - hip.distance_squared_to(foot) * .25))
		limb("Thigh" + suffix, hip, knee, .45)
		limb("Calf" + suffix, knee, foot, .43)
		parts["Boot" + suffix].position = foot
		parts["Boot" + suffix].rotation = sm_boot_rot[idx]

		var shoulder := chest.transform * Vector3(.226 * side, .508, 0)
		var hand: Vector3 = sm_hand[idx]
		var elbow: Vector3 = sm_elbow[idx]
		var axis := (hand - elbow).normalized()
		if axis.length_squared() < 0.001:
			axis = Vector3.DOWN
		limb("Arm" + suffix, shoulder, elbow, .35)
		limb("Wrist" + suffix, elbow, hand, .328)
		span("hand" + id, hand - axis * .04, hand + axis * .035, .109, .115)

		var palm := parts["hand" + id] as MeshInstance3D
		for j in 4:
			var finger := hand + palm.basis.y.normalized() * (j - 1.5) * .021 + Vector3(0, 0, .041)
			span("finger" + id + str(j), finger - Vector3.RIGHT * .029, finger + Vector3.RIGHT * .029, .024, .027)
		span("thumb" + id, hand + Vector3(side * .041, .025, .013), hand + Vector3(.009 * side, .012, .052), .036, .034)


func _ik_elbow(shoulder: Vector3, hand: Vector3, bend_hint: Vector3) -> Vector3:
	var axis := (hand - shoulder).normalized()
	if axis.length_squared() < 0.001:
		axis = Vector3.DOWN
	var bend := bend_hint.slide(axis)
	if bend.length_squared() < 0.001:
		bend = Vector3.BACK.slide(axis)
	bend = bend.normalized()
	return (hand + shoulder) * 0.5 + bend * sqrt(maxf(0.003, 0.344 * 0.344 - hand.distance_squared_to(shoulder) * 0.25))
