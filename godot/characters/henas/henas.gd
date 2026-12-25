## Henas (node "Henas"), two metres tall, thin, the village bard: he plays every instrument and is the whole band
## "Czar PRL". His stage is an old farm trailer on the grass by the monument, its side let down to the road (scena.glb
## from build_henas_scena.py). The origin of this node is on the ground under the place where he plays, he looks along
## its -z; stairs at the tail (+x) lead up to him.
## By day he gives a concert: takes the accordion, the guitar (and sings), the violin and the trumpet in turn, plays the
## piece, says a word to the public, puts the instrument back and takes the next. Everything he has to do is a list of
## steps (`plan`). E opens dialogue.json; the music waits meanwhile, and a piece asked for there is the next one.
## When the siren goes (blend_started of fog_town.gd) he ends the concert and goes home behind the shrubs. In fog and at
## night only the empty stage is left; when it is day again he is back.
## In --shots runs he stands still with the accordion. Voice and music: voice.json and muzyka.json (ElevenLabs).
extends Node3D

const Figure := preload("figure.gd")
const DIR := "res://characters/henas/"
const LINES_FILE := DIR + "lines.json"
const DIALOGUE_FILE := DIR + "dialogue.json"
const ORDER := ["akordeon", "gitara", "skrzypce", "trabka"]
const AFTER := {"akordeon": "after_2", "gitara": "after_1", "skrzypce": "after_3", "trabka": "after_4"}
const SPOTS := {                         # where he stands on the boards to reach an instrument
	"akordeon": Vector2(-0.44, -0.04), "gitara": Vector2(0.45, -0.04), "skrzypce": Vector2(-0.46, 0.36), "trabka": Vector2(0.12, 0.08)}
const DECK := 1.12                       # height of the boards; these five as in build_henas_scena.py
const BED := [2.15, -1.12, 1.18]         # half its length, the edge to the public, the far edge
const STAIRS := [2.24, -0.86, -0.06, 1.08]        # first x, z from and to, how far they reach out
const TREADS := 4
const BALES := [[Vector2(-1.55, -2.55), 14.0], [Vector2(-2.75, -2.05), -38.0]]
const EXIT := [Vector2(0.55, -0.62), Vector2(1.45, -0.62), Vector2(2.10, -0.46), Vector2(3.65, -0.46), Vector2(4.1, 1.4)]   # down the stairs and round, on its own axes
const HOME_WAY := [Vector2(-72.6, 23.4), Vector2(-75.2, 26.6), Vector2(-76.0, 33.0)]   # world x, z: behind the shrubs
const STAGE_SPEED := 0.75
const LEAVE_SPEED := 1.45
const STAIR_SPEED := 0.62
const SUB_DISTANCE := 15.0
const TALK_DISTANCE := 2.9
const MUSIC_DB := -3.0
const HUSH_DB := -40.0
const DAY_MUSIC_DB := -18.0              # of "day_music" in atmosphere/soundtrack.gd
const DAY_MUSIC_DUCK := 22.0             # it makes way for him
const NAME_COLOR := Color(0.72, 0.80, 0.92)

var man: Figure
var body: StaticBody3D
var voice: AudioStreamPlayer3D
var music: AudioStreamPlayer3D
var steps: Footsteps
var tag: Label3D
var atmosphere: Node
var lines: Dictionary
var dialogue: DialogueBox
var can_talk := false
var talk_hint: Label
var sub_box: PanelContainer
var sub_label: Label
var sub_tween: Tween

var plan: Array = []                     # what he does next, the first is what he does now: [kind, ...]
var step_time := 0.0
var turn_no := 0                         # which instrument of ORDER comes next
var state := "concert"                   # concert, leaving, gone
var frozen := false
var talked := false                      # the next conversation starts from "again"
var wish := ""                           # the instrument asked for
var greet_wait := 0.0
var greet_no := 1
var hush := 0.0                          # 0 plays .. 1 silent while he talks
var ducked := false
var skipped := 0.0
var fwd_yaw := 0.0                       # turn of his body on the stage
var last_mode := "day"
var blending := false
var way: Array = []
var stage_mesh: Node3D


func _ready() -> void:
	lines = JSON.parse_string(FileAccess.get_file_as_string(LINES_FILE))
	stage_mesh = (load(DIR + "scena.glb") as PackedScene).instantiate()
	stage_mesh.name = "Stage"
	add_child(stage_mesh)
	_stage_collision()
	man = Figure.new()
	add_child(man)
	man.position = Vector3(0.0, DECK, 0.0)
	man.home_node = self
	man.ground = _ground
	for n: String in Figure.NODES:
		man.homes[n] = (stage_mesh.get_node("Rest_" + Figure.NODES[n]) as Node3D).global_transform
	man.build()
	_make_body()
	_make_ui()
	atmosphere = get_parent().get_node_or_null("Atmosphere")
	if atmosphere:
		atmosphere.blend_started.connect(func(_seconds: float) -> void:
			blending = true
			leave())
	if Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--shots=")):
		frozen = true
		man.what = "akordeon"
		man.grab = 1.0
		man.lift = 1.0
		man.apply(0.0)
	else:
		_concert()


# ---------------------------------------------------------------- what he is made of
func _make_body() -> void:
	body = StaticBody3D.new()
	body.name = "Body"
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.25
	capsule.height = 1.98
	shape.shape = capsule
	shape.position.y = 0.99
	body.add_child(shape)
	man.add_child(body)
	voice = _player("Voice", Vector3(0.0, 1.76, -0.14), 5.0, 30.0)
	music = _player("Music", Vector3(0.0, 1.35, -0.25), 6.0, 42.0)
	music.volume_db = MUSIC_DB
	steps = Footsteps.new()
	steps.name = "Feet"
	steps.pitch_base = 0.95
	steps.gain_db = -3.0
	steps.position = Vector3(0.0, 0.05, 0.0)
	steps.exclude = [body.get_rid()]
	man.add_child(steps)
	tag = Label3D.new()
	tag.text = "Henas"
	tag.position = Vector3(0.0, 2.2, 0.0)
	tag.pixel_size = 0.0016
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 32
	tag.outline_size = 8
	tag.modulate = Color(1.0, 0.94, 0.8)
	tag.outline_modulate = Color(0.05, 0.025, 0.018, 0.94)
	tag.visible = false
	man.add_child(tag)


func _player(n: String, at: Vector3, size: float, far: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.name = n
	p.position = at
	p.unit_size = size
	p.max_distance = far
	p.bus = &"SFX"
	man.add_child(p)
	return p


## The trailer as one block, a slope for the stairs, and the things on the boards one cannot walk through.
func _stage_collision() -> void:
	var solid := StaticBody3D.new()
	solid.name = "StageBody"
	solid.set_meta("footstep_kind", "wood")
	add_child(solid)
	var x0: float = STAIRS[0] - 0.05
	_hull(solid, [Vector2(x0, DECK), Vector2(STAIRS[0] + STAIRS[3] + 0.12, 0.0), Vector2(x0, 0.0)], STAIRS[1], STAIRS[2])
	_hull(solid, [Vector2(x0, 0.5), Vector2(x0, DECK * 0.8 + 0.95), Vector2(3.32, 1.03), Vector2(3.32, 0.0)], STAIRS[2] - 0.01, STAIRS[2] + 0.03)   # the rail
	for b: Array in [                                             # middle, size
			[Vector3(0.0, DECK * 0.5, 0.03), Vector3(2.0 * BED[0] + 0.06, DECK, BED[2] - BED[1] + 0.10)],
			[Vector3(0.0, DECK + 0.26, BED[2] + 0.02), Vector3(2.0 * BED[0], 0.52, 0.05)],             # the far side
			[Vector3(-BED[0] - 0.02, DECK + 0.26, 0.03), Vector3(0.05, 0.52, 2.3)],                     # over the drawbar
			[Vector3(-2.82, 0.30, 0.03), Vector3(1.30, 0.60, 0.50)],                                    # drawbar
			[Vector3(1.10, DECK + 0.30, 0.72), Vector3(0.62, 0.62, 0.50)],                              # bass drum
			[Vector3(-1.18, DECK + 0.25, 0.76), Vector3(0.56, 0.52, 0.32)],                             # amplifier
			[Vector3(-0.98, DECK + 0.27, -0.22), Vector3(0.42, 0.56, 0.34)],                            # stool and accordion
			[Vector3(-0.98, DECK + 0.17, -0.86), Vector3(0.54, 0.36, 0.40)],                            # crate with the cassettes
			[Vector3(0.98, DECK + 0.40, -0.14), Vector3(0.36, 0.80, 0.26)]]:                            # guitar
		_box(solid, b[0], b[1], 0.0)
	# the monsters cannot climb it: without this hole their map has an island up there and they stop anywhere near it
	var hole := NavigationObstacle3D.new()
	hole.affect_navigation_mesh = true
	hole.avoidance_enabled = false
	hole.height = DECK + 1.2
	hole.vertices = PackedVector3Array([Vector3(-BED[0], 0, BED[1]), Vector3(BED[0], 0, BED[1]), Vector3(BED[0], 0, BED[2]), Vector3(-BED[0], 0, BED[2])])
	add_child(hole)
	for bale: Array in BALES:
		_box(solid, Vector3(bale[0].x, 0.185, bale[0].y), Vector3(0.88, 0.37, 0.46), bale[1])


func _box(to: Node, at: Vector3, size: Vector3, turned: float) -> void:
	var box := BoxShape3D.new()
	box.size = size
	_shape(to, box, at).rotation_degrees.y = turned


## An outline in x, y pulled from z0 to z1.
func _hull(to: Node, outline: Array, z0: float, z1: float) -> void:
	var pts := PackedVector3Array()
	for p: Vector2 in outline:
		pts.append(Vector3(p.x, p.y, z0))
		pts.append(Vector3(p.x, p.y, z1))
	var hull := ConvexPolygonShape3D.new()
	hull.points = pts
	_shape(to, hull, Vector3.ZERO)


func _shape(to: Node, shape: Shape3D, at: Vector3) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	c.shape = shape
	c.position = at
	to.add_child(c)
	return c


func _make_ui() -> void:
	var ui_layer := CanvasLayer.new()
	ui_layer.name = "HenasUI"
	ui_layer.layer = 5
	add_child(ui_layer)
	talk_hint = Label.new()
	talk_hint.text = "[E]  Pogadaj z Henasem"
	talk_hint.add_theme_font_size_override("font_size", 22)
	talk_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	talk_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	talk_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	talk_hint.offset_top = -120
	talk_hint.visible = false
	ui_layer.add_child(talk_hint)
	var wrap := CenterContainer.new()
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	var who := Label.new()
	who.text = "Henas:"
	who.add_theme_font_size_override("font_size", 19)
	who.add_theme_color_override("font_color", NAME_COLOR)
	row.add_child(who)
	sub_label = Label.new()
	sub_label.add_theme_font_size_override("font_size", 19)
	sub_label.add_theme_color_override("font_color", Color(0.95, 0.94, 0.90))
	row.add_child(sub_label)


# ---------------------------------------------------------------- helpers
func _mode() -> String:
	return String(atmosphere.mode) if atmosphere else "day"


## Height of the ground under a foot: the boards, a tread of the stairs, or the world.
func _ground(p: Vector3) -> float:
	var q := to_local(p)
	if absf(q.x) < STAIRS[0] - 0.02 and q.z > BED[1] - 0.05 and q.z < BED[2] + 0.05:
		return global_position.y + DECK
	if _on_stairs(q):
		return global_position.y + DECK * (TREADS - int((q.x - STAIRS[0] + 0.02) / (STAIRS[3] / TREADS))) / (TREADS + 1.0)
	if state != "leaving":
		return global_position.y
	var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, p.y + 1.0, p.z), Vector3(p.x, p.y - 2.0, p.z), 1)
	ray.exclude = [body.get_rid(), (get_node("StageBody") as StaticBody3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position.y if hit else p.y


## The same for the man as a whole: an even slope over the stairs.
func _level(p: Vector3) -> float:
	var q := to_local(p)
	if _on_stairs(q):
		return global_position.y + DECK * (1.0 - clampf((q.x - STAIRS[0]) / (STAIRS[3] + 0.12), 0.0, 1.0))
	return _ground(p)


static func _on_stairs(q: Vector3) -> bool:
	return q.x >= STAIRS[0] - 0.02 and q.x < STAIRS[0] + STAIRS[3] - 0.02 and q.z > STAIRS[1] - 0.1 and q.z < STAIRS[2] + 0.1


## Yaw on the stage at which he faces the point `to` (stage x, z) from `from`.
static func _facing(from: Vector2, to: Vector2) -> float:
	var d := to - from
	return atan2(-d.x, -d.y)


func _near() -> float:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return INF
	var d := camera.global_position - man.global_position
	return Vector2(d.x, d.z).length()


func say(key: String) -> float:
	voice.stream = load(DIR + "voice/" + key + ".mp3")
	voice.play()
	var length := voice.stream.get_length()
	if _near() < SUB_DISTANCE:
		sub_label.text = "„" + lines[key] + "”"
		sub_box.visible = true
		sub_box.modulate.a = 0.0
		if sub_tween:
			sub_tween.kill()
		sub_tween = create_tween()
		sub_tween.tween_property(sub_box, "modulate:a", 1.0, 0.2)
		sub_tween.tween_interval(length + 0.6)
		sub_tween.tween_property(sub_box, "modulate:a", 0.0, 0.5)
		sub_tween.tween_callback(func(): sub_box.visible = false)
	return length


# ---------------------------------------------------------------- the programme
## Fills `plan` with the next number: fetch the instrument, play, a word to the public, put it back.
func _concert() -> void:
	var name_now: String = wish if wish != "" else ORDER[turn_no % ORDER.size()]
	if wish == "":
		turn_no += 1
	else:
		turn_no = ORDER.find(wish) + 1
	wish = ""
	if man.what != "" and man.what != name_now:
		_add_put()
	if man.what != name_now:
		_add_walk_to(name_now)
		plan.append(["take", name_now])
	plan.append(["go", Vector2.ZERO, 0.0])
	plan.append(["wait", 0.7])
	plan.append(["play", name_now])
	plan.append(["wait", 0.9])
	plan.append(["say", AFTER[name_now]])
	plan.append(["next"])
	step_time = 0.0


func _add_walk_to(thing: String) -> void:
	var home: Vector3 = to_local((man.homes[thing] as Transform3D).origin)
	plan.append(["go", SPOTS[thing], _facing(SPOTS[thing], Vector2(home.x, home.z))])


func _add_put() -> void:
	_add_walk_to(man.what)
	plan.append(["put"])


func _done() -> void:
	plan.pop_front()
	step_time = 0.0


## One frame of the step he is at.
func _act(dt: float) -> void:
	if plan.is_empty():
		_concert()
	var step: Array = plan[0]
	step_time += dt
	match step[0]:
		"go":
			if _go(dt, step[1], step[2]):
				_done()
		"take":
			man.what = step[1]
			man.grab = move_toward(man.grab, 1.0, dt / 0.75)
			if man.grab >= 1.0:
				man.lift = move_toward(man.lift, 1.0, dt / 1.15)
			if man.lift >= 1.0:
				_done()
		"put":
			if man.lift > 0.0:
				man.lift = move_toward(man.lift, 0.0, dt / 1.15)
			else:
				man.grab = move_toward(man.grab, 0.0, dt / 0.6)
				if man.grab <= 0.0:
					man.what = ""
					_done()
		"wait":
			if step_time > step[1] and not voice.playing:
				_done()
		"play":
			if not man.playing:
				music.stream = load(DIR + "muzyka/" + step[1] + ".mp3")
				music.volume_db = MUSIC_DB
				music.play()
				man.track = 0.0
				man.playing = true
			elif not music.playing and not music.stream_paused:
				man.playing = false
				_done()
		"say":
			if step.size() < 3:
				step.append(true)
				say(step[1])
			elif not voice.playing:
				_done()
		"next":
			plan.clear()
			var follows: String = wish if wish != "" else ORDER[turn_no % ORDER.size()]
			if man.what != "" and man.what != follows:
				_add_put()
			plan.append(["go", Vector2.ZERO, 0.0])
			plan.append(["wait", 0.4 if wish != "" else randf_range(3.0, 7.0)])
			plan.append(["start"])
			step_time = 0.0
		"start":
			plan.clear()
			_concert()


## Steps on the boards towards `spot`, turning to `yaw` on the way.
func _go(dt: float, spot: Vector2, yaw: float) -> bool:
	man.shuffle = true
	var here := Vector2(man.position.x, man.position.z)
	var left := here.distance_to(spot)
	var pace := STAGE_SPEED * clampf(left / 0.25, 0.25, 1.0) * clampf(step_time / 0.3, 0.15, 1.0)
	here = here.move_toward(spot, pace * dt)
	man.position = Vector3(here.x, DECK, here.y)
	fwd_yaw = lerp_angle(fwd_yaw, yaw, 1.0 - exp(-3.2 * dt))
	man.rotation.y = fwd_yaw
	return left < 0.005 and absf(angle_difference(fwd_yaw, yaw)) < 0.06


# ---------------------------------------------------------------- the end of the concert
## The siren: he stops, says his line, puts the instrument down and goes home.
func leave() -> void:
	if state != "concert" or frozen:
		return
	state = "leaving"
	if dialogue:
		dialogue.close()
	_stop_music()
	plan.clear()
	plan.append(["wait", 1.6])
	plan.append(["say", "siren"])
	if man.what != "":
		if man.lift > 0.98:
			_add_put()
		else:
			plan.append(["put"])
	plan.append(["go", Vector2.ZERO, 0.0])
	plan.append(["home"])
	step_time = 0.0
	way = EXIT.map(func(p: Vector2) -> Vector3: return to_global(Vector3(p.x, 0.0, p.y))) + HOME_WAY.map(func(p: Vector2) -> Vector3: return Vector3(p.x, 0.0, p.y))


func _stop_music() -> void:
	man.playing = false
	music.stream_paused = false
	music.stop()
	hush = 0.0


func _walk_home(dt: float) -> void:
	if way.is_empty():
		vanish()
		return
	var to: Vector3 = way[0] - man.global_position
	to.y = 0.0
	if to.length() < 0.35:
		way.pop_front()
		return
	man.shuffle = false
	var want := atan2(-to.x, -to.z)
	var off := angle_difference(man.global_rotation.y, want)
	man.global_rotation.y += clampf(off, -2.6 * dt, 2.6 * dt)
	var q := to_local(man.global_position)
	var steep := q.x > STAIRS[0] - 0.45 and q.x < STAIRS[0] + STAIRS[3] + 0.1 and q.y > 0.05
	man.stride = 2.0 * STAIRS[3] / TREADS if steep else Figure.STRIDE       # one tread at a time
	var p := man.global_position - man.global_basis.z * (STAIR_SPEED if steep else LEAVE_SPEED) * dt * clampf(1.0 - absf(off) / 1.6, 0.15, 1.0) * clampf(step_time / 0.5, 0.2, 1.0)
	p.y = lerpf(man.global_position.y, _level(p), 1.0 - exp(-9.0 * dt))
	man.global_position = p


func vanish() -> void:
	state = "gone"
	plan.clear()
	_stop_music()
	voice.stop()
	man.put_all_away()
	man.apply(0.0)                                    # the instruments go back to their places
	man.visible = false
	body.collision_layer = 0
	sub_box.visible = false
	_hide_hints()


func _return() -> void:
	state = "concert"
	blending = false
	man.put_all_away()
	man.visible = true
	body.collision_layer = 1
	man.position = Vector3(0.0, DECK, 0.0)
	fwd_yaw = 0.0
	man.rotation.y = 0.0
	man.stride = Figure.STRIDE
	man.stand_here()
	turn_no = 0
	plan.clear()
	_concert()


func _hide_hints() -> void:
	can_talk = false
	talk_hint.visible = false
	tag.visible = false


# ---------------------------------------------------------------- every frame
func _physics_process(dt: float) -> void:
	var mode := _mode()
	if mode != last_mode:
		last_mode = mode
		if mode == "day" and state != "concert":
			_return()
		elif mode != "day" and state == "concert":
			vanish()                                  # N or T: from one moment to the next
		elif mode == "night":
			vanish()
	if state == "gone":
		_duck_day_music(dt, INF)
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var near := _near()
	if state == "leaving" and not plan.is_empty() and plan[0][0] == "home":
		step_time += dt
		_walk_home(dt)
		if state == "gone":
			return
		if near > 14.0 and mode != "day" and not camera.is_position_in_frustum(man.global_position + Vector3.UP):
			vanish()
			return
	elif not frozen and dialogue == null:
		_act(dt)
	if dialogue != null and state == "concert":
		_turn_to(camera.global_position, dt)
	_music(dt)
	_greet(dt, near, camera)
	_talk_check(camera, near)
	_look(camera, near)
	_duck_day_music(dt, near)
	# far away nobody sees his fingers: fewer frames, and none beyond 80 m
	skipped += dt
	if near > 80.0 and state != "leaving":
		skipped = minf(skipped, 0.1)
		return
	if near > 28.0 and Engine.get_physics_frames() % 3 != 0:
		return
	man.apply(skipped)
	skipped = 0.0
	if man.landed and near < 28.0:
		steps.step()


func _turn_to(at: Vector3, dt: float) -> void:
	var q := to_local(at)
	fwd_yaw = lerp_angle(fwd_yaw, clampf(_facing(Vector2(man.position.x, man.position.z), Vector2(q.x, q.z)), -1.0, 1.0), 1.0 - exp(-2.5 * dt))
	man.rotation.y = fwd_yaw


## The music goes quiet while he talks with the player, and comes back.
func _music(dt: float) -> void:
	var quiet := dialogue != null
	hush = move_toward(hush, 1.0 if quiet else 0.0, dt / 0.35)
	man.waits = hush
	if man.playing:
		if hush >= 1.0 and not music.stream_paused:
			music.stream_paused = true
		elif hush < 1.0 and music.stream_paused:
			music.stream_paused = false
		var under := -9.0 if voice.playing and not quiet else 0.0        # he speaks over his own playing
		music.volume_db = lerpf(move_toward(music.volume_db, MUSIC_DB + under, dt * 40.0) if hush <= 0.0 else MUSIC_DB, HUSH_DB, hush)
		if not music.stream_paused:
			man.track += dt
			var heard := music.get_playback_position() + AudioServer.get_time_since_last_mix()
			if absf(heard - man.track) > 0.07:
				man.track = heard
	# the mouth: what he says, or the ballad
	man.talking = voice.playing
	var open := 0.0
	if voice.playing and voice.stream:
		open = man.moves.speech(voice.stream.resource_path.get_file().get_basename(), voice.get_playback_position() + AudioServer.get_time_since_last_mix())
	elif man.playing and man.what == "gitara" and hush < 0.5:
		open = man.moves.value("gitara", "mouth", man.track)
	man.mouth = lerpf(man.mouth, open, 1.0 - exp(-28.0 * dt))


## Someone comes up to the stage. He greets them between the pieces, or over the accordion and the violin.
func _greet(dt: float, near: float, camera: Camera3D) -> void:
	greet_wait -= dt
	if frozen or state != "concert" or dialogue != null or near > 7.0 or greet_wait > 0.0 or voice.playing or plan.is_empty():
		return
	var free: bool = plan[0][0] == "wait" or (plan[0][0] == "play" and man.playing and man.what in ["akordeon", "skrzypce"] and man.track > 2.0)
	if not free or to_local(camera.global_position).z > -0.3 or not get_tree().get_nodes_in_group("modal").is_empty():
		return
	say("greet_%d" % greet_no)
	greet_no = 3 - greet_no
	greet_wait = 100.0


func _look(camera: Camera3D, near: float) -> void:
	var at_player := dialogue != null or (near < 11.0 and (voice.playing or not man.playing or fmod(man.clock, 11.0) < 6.0))
	man.look = camera.global_position if at_player and not (state == "leaving" and man.stride_now > 0.3) else null


## The score of the day steps back near the stage: two tunes at once are one too many.
func _duck_day_music(dt: float, near: float) -> void:
	var w := 0.0
	if man.playing and not music.stream_paused:
		w = 1.0 - smoothstep(18.0, 40.0, near)
	if w <= 0.0 and not ducked:
		return
	var score := atmosphere.get_node_or_null("Soundtrack") if atmosphere else null
	if score == null or _mode() != "day" or blending:
		ducked = false                                # the fade to the fog is not his business
		return
	var fade: Tween = score.tweens.get("day_music")
	if fade != null and fade.is_running():
		return
	var p: AudioStreamPlayer = score.players["day_music"]
	p.volume_db = move_toward(p.volume_db, DAY_MUSIC_DB - DAY_MUSIC_DUCK * w, dt * 14.0)
	ducked = p.volume_db < DAY_MUSIC_DB - 0.01


# ---------------------------------------------------------------- talking to the player
func _talk_check(camera: Camera3D, near: float) -> void:
	var in_front := man.to_local(camera.global_position).z < 0.3
	var settled: bool = frozen or (not plan.is_empty() and plan[0][0] in ["wait", "play", "say"])
	can_talk = state == "concert" and settled and dialogue == null and in_front and near < TALK_DISTANCE \
		and get_tree().get_nodes_in_group("modal").is_empty()
	talk_hint.visible = can_talk
	tag.visible = near < 5.0 and in_front


func _input(e: InputEvent) -> void:
	if can_talk and e.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		start_dialogue()


## Below the stage his face is at the upper edge of the view or beyond it, and the talk covers the lower half.
func _raise_view(camera: Camera3D) -> void:
	var to: Vector3 = man.to_global(Vector3(0.0, 1.85, 0.0)) - camera.global_position
	var up := atan2(to.y, Vector2(to.x, to.z).length())
	var half := tan(deg_to_rad(camera.fov * 0.5))
	var now := tan(clampf(up - camera.rotation.x, -1.5, 1.5)) / half             # 0 the middle, 1 the upper edge
	if now < 0.15 or now > 0.70:
		create_tween().set_trans(Tween.TRANS_SINE).tween_property(camera, "rotation:x", up - atan(0.5 * half), 0.7)


func start_dialogue() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(DIALOGUE_FILE))
	if not data is Dictionary:
		push_error("Cannot read " + DIALOGUE_FILE)
		return
	if talked:
		data["start"] = "again"
	data["deeds"] = {"zagraj": func(answer: Dictionary) -> String:
		wish = answer["what"]
		return "gram_" + wish}
	var camera := get_viewport().get_camera_3d()
	var who: Node = camera.get_parent() if camera and camera.get_parent() is CharacterBody3D else null
	voice.stop()
	if sub_tween:
		sub_tween.kill()
	sub_box.visible = false
	_hide_hints()
	greet_wait = 100.0
	talked = true
	if who:
		_raise_view(camera)
	dialogue = DialogueBox.new()
	add_child(dialogue)
	dialogue.closed.connect(_on_dialogue_closed)
	dialogue.open(data, DIR.trim_suffix("/"), voice, who)


func _on_dialogue_closed() -> void:
	dialogue = null
	if state != "concert" or frozen:
		return
	if wish != "":                                    # the piece asked for, from its beginning
		_stop_music()
		plan.clear()
		_concert()
	else:
		plan.push_front(["go", Vector2.ZERO, 0.0])      # turns back to the public; the piece goes on
