## Pan Awokado out of the photograph (awokado.gd is the one posing with the team by day): in the fog and at
## night a figure of him walks the village with a stick. In the fog he strolls near the player and talks on E.
## At night he shouts like across a pitch and beats one spider at a time, with a rest after each, so the
## night stays dangerous. His kills do not count for the player. Spiders do not notice him.
## Away by day and while the story keeps the village empty. Texts: lines.json and fog.json; a recording
## voice/<key>.mp3 is played when it is there.
extends Node3D

const GAIT := preload("res://characters/marian/gait.gd")
const DIR := "res://characters/awokado/"
const MODEL := DIR + "patrol.glb"
const SPEAKER := "Pan Awokado"
const SPLATS := [preload("res://audio/slime_1.wav"), preload("res://audio/slime_2.wav"), preload("res://audio/slime_3.wav")]

const BODY_LAYER := 1 << 9                     # his own: only the player collides, no ray of the game sees it
const APPEAR := Vector2(18.0, 40.0)            # metres from the player
const TOO_FAR := 55.0
const FOG_RING := Vector2(6.0, 22.0)
const NIGHT_RING := Vector2(8.0, 20.0)
const FOG_SPEED := 1.3
const NIGHT_SPEED := 1.8
const RUN_SPEED := 4.6
const QUERY_EVERY := 0.3                       # seconds between navigation path queries
const POSE_DIST := 60.0

const HUNT_RANGE := 14.0
const CHASER_RANGE := 30.0
const TARGETS := ["wander", "spot", "chase", "search", "feast"]
const SWING_FROM := 1.6                        # metres to the spider at the blow; running, the stick goes up sooner
const HIT_REACH := 2.2                         # a spider further than this at the blow has got away
const SWING_TIME := 0.8
const BLOW_AT := 0.5
const REST := 14.0
const GIVE_UP := 9.0
const SETTLE := 8.0                            # after nightfall (or a restart) before the first spider

const VOICE_DIST := 45.0
# who may cut off whom: a warning (WARNING and up) interrupts any lesser line
const PRIORITY := {"plecy": 6, "stoisz": 5, "wstawaj": 4, "doliczony": 3, "trafiony": 2, "seria": 2, "chodzi": 1}
const WARNING := 5

var main: Node
var atmo: Node
var spiders: Node
var man: Node3D                                # everything that is seen and heard of him
var base: Node3D
var parts := {}
var stick: Node3D
var talk: Interactable                         # follows his chest; E on it
var body: AnimatableBody3D
var shape: CollisionShape3D
var voice: AudioStreamPlayer3D
var splat: AudioStreamPlayer3D
var feet: Footsteps
var lamp: OmniLight3D
var sub_box: PanelContainer
var sub_label: Label
var sub_tween: Tween
var dialogue: DialogueBox
var lines := {}
var fog_talk := {}

var ready_to_walk := false
var out := false                               # placed in the village and visible
var mode := ""                                 # "", "fog" or "night" (the last one seen)
var act := "walk"                              # walk, pause, talk, chase, swing
var act_t := 0.0
var path := PackedVector3Array()
var path_i := 0
var dest := Vector3.INF
var speed := 0.0
var phase := 0.0
var elapsed := 0.0
var foot := {}                                 # l, r -> gait.gd
var query_left := 0.0
var far_left := 0.5
var pause_left := 0.0
var in_way_t := 0.0
var pressed_t := 0.0
var pelvis := 0.0
var leg_len := 0.8
var hip_height := 0.876
var ankle_height := 0.085

var target: Node3D                             # the spider he is after
var chase_t := 0.0
var repath_left := 0.0
var rest := 0.0
var ignored := {}                              # hunter -> elapsed time until which he leaves it
var swing_t := 0.0
var struck := false
var kills := 0

var line_left := 0.0
var line_prio := 0
var line_key := ""
var silence := 0.0
var chodzi_wait := 45.0
var plecy_left := 0.0
var stoisz_left := 0.0
var wstawaj_in := -1.0
var trafiony_in := -1.0
var trafiony_until := 0.0
var last_trafiony := ""
var doliczony_said := false
var last_rest := 0.0

# the stick: where the right fist holds it (his own space), how it points (angle from forward over up
# to back, and a lean to the side), and how much the left hand is on it too
var grip := Vector3(0.19, 1.22, -0.27)
var angle := 2.35
var lean := 0.08
var both := 0.0
var from_grip := Vector3.ZERO
var from_angle := 0.0
var from_lean := 0.0
var hit_grip := Vector3(0.03, 0.86, -0.52)
var hit_angle := -0.5
var hit_lean := 0.0


func _init() -> void:
	name = "AwokadoPatrol"


func _ready() -> void:
	set_physics_process(false)
	main = get_parent()
	if not main.is_node_ready():
		await main.ready
	atmo = main.get_node_or_null("Atmosphere")
	spiders = main.get_node_or_null("Spiders")
	if atmo == null or spiders == null:
		return
	lines = _json("lines.json")
	fog_talk = _json("fog.json")
	_build()
	_make_ui()
	spiders.was_reset.connect(_restart)
	main.player.collision_mask |= BODY_LAYER
	ready_to_walk = true
	set_physics_process(true)


func _json(file: String) -> Dictionary:
	var data = JSON.parse_string(FileAccess.get_file_as_string(DIR + file)) if FileAccess.file_exists(DIR + file) else null
	return data if data is Dictionary else {}


func _build() -> void:
	man = Node3D.new()
	man.name = "Man"
	add_child(man)
	var model: Node3D = (load(MODEL) as PackedScene).instantiate()
	man.add_child(model)
	base = model.find_child("PatrolModel", true, false)
	for n: String in ["Torso", "Head", "Mouth", "shoulder_l", "shoulder_r", "elbow_l", "elbow_r", "hip_l", "hip_r",
			"knee_l", "knee_r", "foot_l", "foot_r"]:
		parts[n] = model.find_child(n, true, false)
	stick = model.find_child("Stick", true, false)
	var scale_y := base.scale.y
	leg_len = (absf(parts["knee_l"].position.y) + absf(parts["foot_l"].position.y)) * scale_y
	hip_height = parts["hip_l"].position.y * scale_y
	ankle_height = hip_height + (parts["knee_l"].position.y + parts["foot_l"].position.y) * scale_y

	voice = AudioStreamPlayer3D.new()
	voice.name = "Voice"
	voice.position = Vector3(0, 1.6, -0.12)
	voice.bus = &"SFX"
	voice.unit_size = 10.0
	voice.max_distance = VOICE_DIST
	man.add_child(voice)
	splat = AudioStreamPlayer3D.new()
	splat.name = "Splat"
	splat.bus = &"SFX"
	splat.unit_size = 6.0
	splat.max_distance = 40.0
	man.add_child(splat)
	splat.top_level = true                       # sounds where the spider is
	feet = Footsteps.new()
	feet.name = "Feet"
	feet.gain_db = -2.0
	man.add_child(feet)
	lamp = OmniLight3D.new()                     # the phone at the end of the stick
	lamp.name = "Phone"
	lamp.position = Vector3(0, 1.05, 0)
	lamp.light_color = Color(0.82, 1.0, 0.86)
	lamp.omni_range = 3.5
	lamp.shadow_enabled = false
	stick.add_child(lamp)

	talk = Interactable.new()
	talk.name = "Talk"
	talk.prompt = "Pogadaj z Panem Awokado"
	talk.reach = 2.65
	talk.enabled = false
	add_child(talk)
	talk.used.connect(_on_use)
	body = AnimatableBody3D.new()                # child of `talk`, so the E ray counts it as him
	body.name = "Collision"
	body.sync_to_physics = false
	body.collision_layer = BODY_LAYER
	body.collision_mask = 0
	body.position.y = -1.25 + 0.86
	shape = CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.28
	cylinder.height = 1.7
	shape.shape = cylinder
	shape.disabled = true
	body.add_child(shape)
	talk.add_child(body)

	for side: String in ["l", "r"]:
		foot[side] = GAIT.new(Vector3(-0.11 if side == "l" else 0.11, 0, 0), 0.0 if side == "l" else 0.5,
				0.58, 0.05, _ground)
		foot[side].slack = 0.34
	_show(false)


func _make_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "AwokadoUI"
	layer.layer = 5
	add_child(layer)
	var wrap := CenterContainer.new()
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.anchor_left = 0.0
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
	who.text = SPEAKER + ":"
	who.add_theme_font_size_override("font_size", 19)
	who.add_theme_color_override("font_color", Color(0.92, 0.62, 0.34))
	row.add_child(who)
	sub_label = Label.new()
	sub_label.add_theme_font_size_override("font_size", 19)
	sub_label.add_theme_color_override("font_color", Color(0.95, 0.94, 0.90))
	row.add_child(sub_label)


# ---------------------------------------------------------------- when he is there
## "fog" or "night" when he belongs in the village now, otherwise "".
func _wanted() -> String:
	var story := main.get_node_or_null("Outbreak")
	if story and story.get("chapter") != 0:      # Chapter.FREE: in the investigation the village is empty
		return ""
	return atmo.mode if atmo.mode in ["fog", "night"] else ""


func _show(on: bool) -> void:
	out = on
	man.visible = on
	man.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if not on:
		talk.enabled = false
		shape.disabled = true


func _vanish() -> void:
	_close_talk()
	_hush()
	target = null
	path = PackedVector3Array()
	dest = Vector3.INF
	speed = 0.0
	_show(false)


func _on_mode_change(next: String) -> void:
	_close_talk()
	_hush()
	mode = next
	target = null
	rest = SETTLE if next == "night" else 0.0
	doliczony_said = false
	silence = 0.0
	chodzi_wait = randf_range(12.0, 25.0)
	wstawaj_in = -1.0
	trafiony_in = -1.0
	act = "pause"
	pause_left = 0.5
	dest = Vector3.INF
	if next != "":
		lamp.light_energy = 0.45 if next == "night" else 0.05


## spiders.reset_all(): a restart after GAME OVER.
func _restart() -> void:
	_vanish()
	_on_mode_change(_wanted())
	ignored.clear()


## True when the player cannot see a man standing at `p`: behind them, or walls in the way.
func _unseen(p: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return true
	var eye := cam.global_position
	var ahead := -cam.global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized()
	var to: Vector3 = p - eye
	var side := Vector3(-to.z, 0, to.x).normalized() * 0.4
	to.y = 0.0
	if to.length() > 2.0 and ahead.dot(to.normalized()) < 0.3:     # further round than 72 degrees
		return true
	var space := get_world_3d().direct_space_state
	for point: Vector3 in [p + Vector3(0, 1.8, 0), p + Vector3(0, 1.0, 0), p + Vector3(0, 0.3, 0),
			p + side + Vector3(0, 1.3, 0), p - side + Vector3(0, 1.3, 0)]:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, point, 1)).is_empty():
			return false
	return true


## One candidate per path query: on the navigation mesh, 18-40 m from the player, unseen, on the road's side.
func _try_place() -> void:
	if query_left > 0.0:
		return
	var me: Vector3 = main.player.global_position
	var p := Vector3.INF
	for i in 8:
		var c := NavigationServer3D.map_get_closest_point(spiders.nav_map,
				me + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(APPEAR.x + 1.0, APPEAR.y - 1.0))
		var d := _flat(c - me)
		if d >= APPEAR.x and d <= APPEAR.y and absf(c.y - me.y) < 5.0 and _unseen(c):
			p = c
			break
	if p == Vector3.INF:
		query_left = 0.1
		return
	query_left = QUERY_EVERY
	if not spiders._connected(p):
		return
	place(p)


## Puts him on the ground at `p` (also for check_patrol.gd).
func place(p: Vector3) -> void:
	_show(true)
	man.global_position = p
	man.global_position.y = _ground_at(p, p.y + 0.6, p.y)
	var to: Vector3 = main.player.global_position - p
	man.rotation = Vector3(0, atan2(-to.x, -to.z) + randf_range(-1.5, 1.5), 0)
	for f in foot.values():
		f.put(man.global_transform)
	talk.global_position = man.global_position + Vector3(0, 1.25, 0)
	path = PackedVector3Array()
	dest = Vector3.INF
	speed = 0.0
	pelvis = 0.0
	act = "pause"
	pause_left = randf_range(0.3, 1.0)
	target = null
	far_left = 1.0
	_pose(1.0)


func _ground_at(p: Vector3, top: float, fallback: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.z), Vector3(p.x, top - 1.8, p.z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else fallback


func _ground(p: Vector3) -> float:
	var y := man.global_position.y
	return _ground_at(p, y + 0.45, y)


static func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


# ---------------------------------------------------------------- what he does
func _physics_process(dt: float) -> void:
	if not ready_to_walk or not spiders.nav_ok:
		return
	elapsed += dt
	query_left -= dt
	var next := _wanted()
	if next != mode:
		_on_mode_change(next)
	if mode == "":
		if out:
			_vanish()
		return
	rest = maxf(0.0, rest - dt)
	if not out:
		_try_place()
		_voice_tick(dt)
		return
	var eye: Vector3 = main.player.global_position
	var away := _flat(eye - man.global_position)
	far_left -= dt
	if far_left <= 0.0:
		far_left = 0.6
		if away > TOO_FAR and _unseen(man.global_position):
			_vanish()
			return
	if mode == "night":
		_night(dt)
	else:
		_fog(dt)
	_settle_on_ground(dt)
	talk.global_position = man.global_position + Vector3(0, 1.25, 0)
	talk.enabled = away < 2.8 and not _talking_box()
	_collide(dt, away)
	_voice_tick(dt)
	if act == "swing":
		_swing(dt)
	if away < POSE_DIST:
		_pose(dt)


func _talking_box() -> bool:
	return is_instance_valid(dialogue) and not dialogue.is_queued_for_deletion()


func _close_talk() -> void:
	if _talking_box():
		dialogue.close()
	dialogue = null


func _on_use(player: Node) -> void:
	if mode == "night":
		say("seria")
		return
	if _talking_box() or fog_talk.is_empty():
		return
	_hush()
	act = "talk"
	dialogue = DialogueBox.new()
	add_child(dialogue)
	dialogue.open(fog_talk.duplicate(true), DIR, voice, player)


func _fog(dt: float) -> void:
	var me: Vector3 = main.player.global_position
	if act == "talk":
		_brake(dt)
		_turn(me - man.global_position, 3.5, dt)
		if not _talking_box():
			voice.stop()
			act = "pause"
			pause_left = 1.5
		return
	if main.player.focus == talk:                # looked at from close by: he stops for you
		_brake(dt)
		_turn(me - man.global_position, 3.0, dt)
		return
	_stroll(dt, FOG_SPEED, FOG_RING, Vector2(1.0, 4.0))


## Between points round the player, with a pause to look about.
func _stroll(dt: float, pace: float, ring: Vector2, pauses: Vector2) -> void:
	var me: Vector3 = main.player.global_position
	if act == "pause":
		_brake(dt)
		pause_left -= dt
		if pause_left <= 0.0:
			act = "walk"
			dest = Vector3.INF
		return
	act = "walk"
	if dest != Vector3.INF and _flat(dest - me) > ring.y + 6.0:
		dest = Vector3.INF                       # the player has moved on
	if dest == Vector3.INF:
		_brake(dt)
		if query_left <= 0.0:
			_pick_destination(me, ring)
		return
	var hurry := 1.35 if _flat(me - man.global_position) > ring.y + 8.0 else 1.0
	if _follow(dt, pace * hurry):
		act = "pause"
		pause_left = randf_range(pauses.x, pauses.y)
		dest = Vector3.INF


func _pick_destination(me: Vector3, ring: Vector2) -> void:
	var at := man.global_position
	var p := NavigationServer3D.map_get_closest_point(spiders.nav_map,
			me + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(ring.x, ring.y))
	var d := _flat(p - me)
	if d < ring.x - 0.5 or d > ring.y + 0.5 or _flat(p - at) < 4.0 or absf(p.y - me.y) > 5.0:
		return                                   # no query spent: another one next frame
	query_left = QUERY_EVERY
	var way: PackedVector3Array = spiders.nav_path(at, p)
	if way.size() < 2 or _flat(way[way.size() - 1] - p) > 1.0:
		return
	var length := 0.0
	var space := get_world_3d().direct_space_state
	for i in range(1, way.size()):
		length += way[i].distance_to(way[i - 1])
		# the mesh is baked for something 0.7 m high: nothing to walk into at chest height
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(way[i - 1] + Vector3.UP * 1.1,
				way[i] + Vector3.UP * 1.1, 1)).is_empty():
			return
	if length > _flat(p - at) * 2.5 + 8.0:
		return
	dest = p
	path = way
	path_i = 1


## Along the path; true at its end.
func _follow(dt: float, pace: float) -> bool:
	while path_i < path.size() and _flat(path[path_i] - man.global_position) < (0.15 if path_i == path.size() - 1 else 0.3):
		path_i += 1
	if path_i >= path.size():
		return true
	_head_for(dt, path[path_i], pace)
	return false


func _head_for(dt: float, point: Vector3, pace: float) -> void:
	var at := man.global_position
	var to: Vector3 = point - at
	to.y = 0.0
	if to.length() < 0.05:
		_brake(dt)
		return
	var dir := to.normalized()
	var running := pace > 3.0
	var diff := absf(_turn(to, 7.0 if running else 3.2, dt))
	var want := pace * clampf(1.2 - diff / 1.4, 0.1, 1.0)
	# gives way: never walks into the player
	var d: Vector3 = main.player.global_position - at
	d.y = 0.0
	if d.length() < 1.15 and d.normalized().dot(dir) > 0.35:
		want = 0.0
		speed = 0.0
		in_way_t += dt
		if in_way_t > (0.4 if running else 1.5):
			in_way_t = 0.0
			dest = Vector3.INF
			if running:
				_give_up(3.0)
			else:
				act = "pause"
				pause_left = 1.0
		return
	in_way_t = 0.0
	speed = move_toward(speed, want, (9.0 if running else 2.0) * dt)
	man.global_position += dir * minf(speed * dt, to.length())


## Turns towards `to`; returns the angle that was left.
func _turn(to: Vector3, rate: float, dt: float) -> float:
	if _flat(to) < 0.01:
		return 0.0
	var diff := wrapf(atan2(-to.x, -to.z) - man.rotation.y, -PI, PI)
	man.rotation.y += clampf(diff * rate * 1.5, -rate, rate) * dt
	return diff


func _brake(dt: float) -> void:
	speed = move_toward(speed, 0.0, (10.0 if speed > 2.5 else 2.5) * dt)
	if speed > 0.0:
		man.global_position -= man.global_basis.z * speed * dt


func _settle_on_ground(dt: float) -> void:
	var at := man.global_position
	var y := _ground_at(at, at.y + 0.6, at.y)
	man.global_position.y = lerpf(at.y, y, clampf(dt * 10.0, 0.0, 1.0))


func _collide(dt: float, away: float) -> void:
	# pressed against him for a moment (a narrow place): let the player through
	if away < 0.64:
		pressed_t += dt
	elif away > 1.0:
		pressed_t = 0.0
	var through := pressed_t > 0.6 or (shape.disabled and away < 0.62)
	if shape.disabled != through:
		shape.disabled = through


# ---------------------------------------------------------------- the night
func _night(dt: float) -> void:
	if act == "talk":
		act = "walk"
	if act == "swing":
		var reaching := is_instance_valid(target) and target.visible and swing_t < BLOW_AT
		if reaching:                             # the last steps go with the wind-up
			var to: Vector3 = target.global_position - man.global_position
			_turn(to, 9.0, dt)
			speed = minf(speed, maxf(0.0, _flat(to) - 1.45) * 6.0)
			man.global_position -= man.global_basis.z * speed * dt
		else:
			_brake(dt)
		return
	if act == "chase":
		_chase(dt)
		return
	if rest <= 0.0 and query_left <= 0.0:
		_look_for_spider()
		if act == "chase":
			return
	_stroll(dt, NIGHT_SPEED, NIGHT_RING, Vector2(0.4, 1.6))


func _huntable(s: Node3D) -> bool:
	return is_instance_valid(s) and s.visible and s.state in TARGETS


## The player's chaser first, otherwise the nearest hunter in sight, if there is a way to it.
func _look_for_spider() -> void:
	var at := man.global_position
	var found: Node3D
	var chaser: Node3D = spiders.chaser if is_instance_valid(spiders.chaser) else null
	if chaser and _huntable(chaser) and ignored.get(chaser, 0.0) < elapsed and _flat(chaser.global_position - at) < CHASER_RANGE:
		found = chaser
	else:
		var best := HUNT_RANGE
		for h: Node3D in spiders.hunters:
			if _huntable(h) and ignored.get(h, 0.0) < elapsed:
				var d := _flat(h.global_position - at)
				if d < best:
					best = d
					found = h
	if found == null:
		return
	query_left = QUERY_EVERY
	var way: PackedVector3Array = spiders.nav_path(at, found.global_position)
	if way.size() < 2 or _flat(way[way.size() - 1] - found.global_position) > 1.2:
		ignored[found] = elapsed + 5.0
		return
	target = found
	path = way
	path_i = 1
	dest = Vector3.INF
	repath_left = QUERY_EVERY
	chase_t = 0.0
	act = "chase"


func _give_up(seconds: float) -> void:
	if is_instance_valid(target):
		ignored[target] = elapsed + seconds
	target = null
	dest = Vector3.INF
	rest = maxf(rest, 1.5)
	act = "walk"


func _chase(dt: float) -> void:
	chase_t += dt
	repath_left -= dt
	if not is_instance_valid(target) or not target.visible or not (target.state in TARGETS or target.state in ["windup", "leap"]):
		target = null                            # the player got it first, or it is on his face
		act = "walk"
		dest = Vector3.INF
		return
	var to: Vector3 = target.global_position - man.global_position
	var d := _flat(to)
	if chase_t > GIVE_UP or d > CHASER_RANGE + 6.0:
		_give_up(12.0)
		return
	if d < SWING_FROM + speed * 0.15 and absf(to.y) < 1.4:
		_start_swing()
		return
	if repath_left <= 0.0 and query_left <= 0.0:
		query_left = QUERY_EVERY
		repath_left = QUERY_EVERY
		path = spiders.nav_path(man.global_position, target.global_position)
		path_i = 1
	if _follow(dt, RUN_SPEED):
		if d < 3.0:
			_head_for(dt, target.global_position, RUN_SPEED * 0.6)
		else:
			_brake(dt)


func _start_swing() -> void:
	act = "swing"
	swing_t = 0.0
	struck = false
	from_grip = grip
	from_angle = angle
	from_lean = lean
	_aim()


## Where the blow goes: the far end of the stick on the spider's back.
func _aim() -> void:
	var t := Vector3(0, 0.25, -1.45)
	if is_instance_valid(target):
		t = man.to_local(target.global_position + Vector3(0, 0.22, 0))
	hit_grip = Vector3(0.03, 0.85, clampf(t.z + 0.86, -0.65, -0.3))
	var v := t - hit_grip
	hit_angle = clampf(atan2(v.y, maxf(-v.z, 0.15)), -1.35, 0.3)
	hit_lean = clampf(v.x / maxf(v.length(), 0.3), -0.45, 0.45)


func _swing(dt: float) -> void:
	swing_t += dt
	if not struck and swing_t >= BLOW_AT:
		struck = true
		var hit := false
		if is_instance_valid(target) and target.visible:
			var to: Vector3 = target.global_position - man.global_position
			var spot := target.global_position
			if _flat(to) <= HIT_REACH and absf(to.y) < 1.6 and spiders.club(target):
				hit = true
				kills += 1
				splat.global_position = spot
				splat.stream = SPLATS.pick_random()
				splat.pitch_scale = randf_range(0.93, 1.06)
				splat.play()
				trafiony_in = 0.45
				print("Awokado: clubbed %s (%d), %.1f m from the player" % [target.name, kills,
						_flat(spot - main.player.global_position)])
		if hit:
			rest = REST
		else:
			rest = 1.0                           # got away: after it again in a moment
	if swing_t >= SWING_TIME:
		target = null
		dest = Vector3.INF
		act = "pause"
		pause_left = 0.6


# ---------------------------------------------------------------- his voice
## Says line `key` if nothing as important is being said. True when it was.
func say(key: String) -> bool:
	var kind := key.get_slice("_", 0)
	var prio: int = PRIORITY.get(kind, 1)
	if not lines.has(key) or not out or not _may_speak():
		return false
	if line_left > 0.0 and (prio < WARNING or prio <= line_prio):
		return false
	_hush()
	line_key = key
	line_prio = prio
	line_left = 1.6 + 0.055 * String(lines[key]).length()
	var file := DIR + "voice/%s.mp3" % key
	if ResourceLoader.exists(file):
		voice.stream = load(file) as AudioStream
		if voice.stream:
			voice.play()
			line_left = voice.stream.get_length()
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_to(voice.global_position) <= VOICE_DIST:
		sub_label.text = lines[key]
		sub_box.modulate.a = 1.0
		sub_box.visible = true
		sub_tween = create_tween()
		sub_tween.tween_interval(line_left)
		sub_tween.tween_property(sub_box, "modulate:a", 0.0, 0.4)
		sub_tween.tween_callback(sub_box.hide)
	print("Awokado says %s" % key)
	return true


func _may_speak() -> bool:
	var sanity := main.get_node_or_null("Sanity")
	return get_tree().get_nodes_in_group("modal").is_empty() and not (sanity and sanity.over)


func _hush() -> void:
	line_left = 0.0
	line_prio = 0
	if voice:
		voice.stop()
	if sub_tween:
		sub_tween.kill()
		sub_tween = null
	if sub_box:
		sub_box.hide()


func _voice_tick(dt: float) -> void:
	if line_left > 0.0:
		line_left -= dt
		silence = 0.0
		if line_left <= 0.0:
			line_prio = 0
	else:
		silence += dt
	plecy_left -= dt
	stoisz_left -= dt
	# the bite is over: spiders.rest jumps back to its full time
	if spiders.rest > last_rest + 1.0:
		wstawaj_in = 1.2
	last_rest = spiders.rest
	if mode != "night" or not out:
		return
	if not _may_speak():
		if line_left > 0.0 and act != "talk":
			_hush()
		return
	if plecy_left <= 0.0 and _behind_the_player() and say("plecy_%d" % randi_range(1, 2)):
		plecy_left = 12.0
	if stoisz_left <= 0.0 and spiders.still_t > 4.5 and say("stoisz"):
		stoisz_left = 25.0
	if wstawaj_in >= 0.0:
		wstawaj_in -= dt
		if wstawaj_in < 0.0 and not say("wstawaj") and wstawaj_in > -3.0:
			wstawaj_in = 0.0                     # a moment later
	var story := main.get_node_or_null("Outbreak")
	if not doliczony_said and story and story.get("phase") == "night" and story.left < 60.0 and say("doliczony"):
		doliczony_said = true
	if trafiony_in >= 0.0:
		trafiony_in -= dt
		if trafiony_in < 0.0:
			trafiony_until = elapsed + 4.0
	if trafiony_until > elapsed:
		var pool := ["trafiony_1", "trafiony_2", "trafiony_3"]
		pool.erase(last_trafiony)
		var key: String = pool.pick_random()
		if say(key):
			last_trafiony = key
			trafiony_until = 0.0
	if silence > chodzi_wait and say("chodzi"):
		chodzi_wait = randf_range(35.0, 60.0)


## The hunter after the player is coming up behind them.
func _behind_the_player() -> bool:
	var c: Node3D = spiders.chaser if is_instance_valid(spiders.chaser) else null
	if c == null or not c.visible or not c.state in ["spot", "chase"]:
		return false
	var cam := get_viewport().get_camera_3d()
	var to: Vector3 = c.global_position - main.player.global_position
	to.y = 0.0
	if cam == null or to.length() > 18.0 or to.length() < 0.1:
		return false
	var ahead := -cam.global_basis.z
	ahead.y = 0.0
	return ahead.normalized().dot(to.normalized()) < cos(deg_to_rad(70.0))


# ---------------------------------------------------------------- how he moves
func _pose(dt: float) -> void:
	var running := speed > 2.6
	var go := clampf(speed / 0.6, 0.0, 1.0)
	var run := clampf((speed - 2.0) / 2.0, 0.0, 1.0)
	_steps(dt, running)
	var swinging := act == "swing"
	var strike := 0.0                            # bend into the blow
	var coil := 0.0                              # and back before it
	if swinging:
		strike = smoothstep(0.38, BLOW_AT, swing_t) * (1.0 - smoothstep(0.62, SWING_TIME, swing_t))
		coil = smoothstep(0.0, 0.3, swing_t) * (1.0 - smoothstep(0.36, 0.48, swing_t))

	# the hips come down as far as the legs need to reach their feet
	var bob := 0.0 if go == 0.0 else 0.022 * run * absf(sin(phase * TAU))
	var want := -0.012 - 0.02 * go - 0.14 * strike + bob
	base.position = Vector3.ZERO
	base.rotation = Vector3(0.0, 0.05 * sin(phase * TAU) * go, 0.0)
	for side: String in ["l", "r"]:
		var hip: Vector3 = base.to_global(parts["hip_" + side].position)
		var ankle: Vector3 = foot[side].place + Vector3(0, ankle_height, 0)
		var h := _flat(ankle - hip)
		var reach := sqrt(maxf(leg_len * leg_len - h * h, 0.12)) - 0.004
		want = minf(want, ankle.y + reach - man.global_position.y - hip_height)
	want = maxf(want, -0.26)
	pelvis = want if want < pelvis else lerpf(pelvis, want, 1.0 - exp(-10.0 * dt))
	base.position = Vector3(0, pelvis, 0)
	var torso: Node3D = parts["Torso"]
	torso.rotation = Vector3(-0.04 - 0.05 * go - 0.14 * run - 0.55 * strike + 0.14 * coil + 0.012 * sin(elapsed * 1.6),
			-0.07 * sin(phase * TAU) * go * (1.0 - run * 0.5), 0.0)

	for side: String in ["l", "r"]:
		var f = foot[side]
		var roll := 0.0
		if f.swing < 1.0:
			roll = lerpf(-0.45, 0.2, smoothstep(0.1, 0.9, f.swing)) * go
		elif go > 0.0:
			roll = (0.18 * (1.0 - smoothstep(0.0, 0.16, f.stance)) - 0.3 * smoothstep(0.7, 1.0, f.stance)) * go
		var toe := maxf(0.0, -roll) * 0.08
		_leg(side, f.place + Vector3(0, ankle_height + toe, 0), roll)

	_stick_and_arms(dt, go, run)
	_head_and_mouth(dt)


func _steps(dt: float, running: bool) -> void:
	var root := man.global_transform
	if _flat(foot["l"].place - man.global_position) > 1.3:           # not posed for a while
		for f in foot.values():
			f.put(root)
	var stride := 2.3 if running else (1.3 if mode == "night" else 1.15)
	for f in foot.values():
		f.duty = 0.3 if running else (0.52 if mode == "night" else 0.58)
		f.lift = 0.17 if running else 0.05
		f.slack = 0.3 if running else 0.5
	if speed > 0.08:
		phase = fposmod(phase + speed * dt / stride, 1.0)
		var dir := -man.global_basis.z
		for k: String in foot:
			if foot[k].walk(root, dir, stride, phase):
				feet.global_position = foot[k].place
				feet.step(3.0 if running else 0.0)
	else:
		var free: bool = foot.values().all(func(f): return f.swing >= 1.0)
		for k: String in foot:
			if foot[k].stand(root, dt, free, 0.09):
				free = false


## Hip and knee bend in the plane of the walk so that the ankle comes to `ankle`; `roll` = pitch of the shoe.
func _leg(side: String, ankle: Vector3, roll: float) -> void:
	var hip: Node3D = parts["hip_" + side]
	var knee: Node3D = parts["knee_" + side]
	var shoe: Node3D = parts["foot_" + side]
	var t: Vector3 = base.global_transform.affine_inverse() * ankle - hip.position
	var a := absf(knee.position.y)
	var b := absf(shoe.position.y)
	var spread := atan2(t.x, -t.y)
	var down := Vector2(t.x, t.y).length()
	var d := clampf(Vector2(down, t.z).length(), 0.3, a + b - 0.0015)
	var bend := acos(clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0))
	var knee_angle := PI - acos(clampf((a * a + b * b - d * d) / (2.0 * a * b), -1.0, 1.0))
	var swing := atan2(-t.z, down) + bend
	hip.basis = Basis(Vector3.BACK, spread) * Basis(Vector3.RIGHT, swing)     # spread outside the swing: exact
	knee.basis = Basis(Vector3.RIGHT, -knee_angle)
	shoe.basis = (hip.basis * knee.basis).inverse() * Basis(Vector3.RIGHT, roll)


func _stick_and_arms(dt: float, go: float, run: float) -> void:
	if act == "swing":
		_swing_keys()
	else:
		var g := Vector3(0.19, 1.22, -0.27)      # over the shoulder
		var a := 2.36
		var l := 0.08
		var two := 0.0
		if mode == "night":                      # at the ready, in both hands
			g = Vector3(0.09, 1.11, -0.34).lerp(Vector3(0.11, 1.2, -0.31), run)
			a = lerpf(1.08, 1.35, run)
			l = -0.12
			two = 1.0
		var k := 1.0 - exp(-7.0 * dt)
		grip = grip.lerp(g, k)
		angle = lerpf(angle, a, k)
		lean = lerpf(lean, l, k)
		both = move_toward(both, two, dt * 3.0)

	var right := man.global_basis.x
	var fwd := -man.global_basis.z
	var bounce := Vector3(0, pelvis * 0.8 + 0.012 * sin(phase * TAU * 2.0) * go, 0)
	var at := man.to_global(grip) + bounce
	var along := (man.global_basis * Vector3(lean, sin(angle), -cos(angle))).normalized()
	var high := smoothstep(1.35, 1.75, grip.y)

	_reach("r", at, (right * 0.7 - Vector3.UP * 0.6 - fwd * 0.4).lerp(right + fwd * 0.5, high), along)
	# the stick in the right hand as it came out, so that it never leaves it
	var held := _grip_point("r")
	var x := right - along * right.dot(along)
	x = x.normalized() if x.length() > 0.05 else fwd
	stick.global_transform = Transform3D(Basis(x, along, x.cross(along)), held)

	# the left arm: swings, or takes hold below the right
	var s: Vector3 = parts["shoulder_l"].global_position
	var sway := sin(phase * TAU) * go
	var free := s - right * 0.08 + fwd * (0.05 - (0.14 + 0.16 * run) * sway) - Vector3.UP * (0.6 - 0.2 * run)
	var target_at := free.lerp(held - along * 0.19, both)
	var pole := (-fwd - right * 0.4).lerp((-right * 0.7 - Vector3.UP * 0.6 - fwd * 0.3).lerp(-right + fwd * 0.5, high), both)
	_reach("l", target_at, pole, along if both > 0.5 else Vector3.ZERO)


## Wind-up over the head, the blow, the follow-through, back to the ready.
func _swing_keys() -> void:
	var up := Vector3(0.06, 1.86, -0.04)
	var up_angle := 2.8
	var t := swing_t
	if t < 0.3:
		var k := smoothstep(0.0, 0.3, t)
		grip = from_grip.lerp(up, k)
		angle = lerpf(from_angle, up_angle, k)
		lean = lerpf(from_lean, 0.0, k)
	elif t < 0.38:
		grip = up
		angle = up_angle
		lean = 0.0
	elif t < BLOW_AT:
		if not struck and t < 0.47:
			_aim()
		var k := pow((t - 0.38) / (BLOW_AT - 0.38), 1.6)
		grip = up.lerp(hit_grip, k) + Vector3(0, 0.1, -0.2) * sin(PI * k)
		angle = lerpf(up_angle, hit_angle, k)        # over the top and down in front
		lean = lerpf(0.0, hit_lean, k)
	elif t < 0.62:
		var k := clampf((t - BLOW_AT - 0.03) / 0.09, 0.0, 1.0)
		grip = hit_grip.lerp(hit_grip + Vector3(-0.01, -0.06, 0.03), k)
		angle = hit_angle - 0.12 * k
		lean = hit_lean
	else:
		var k := smoothstep(0.62, SWING_TIME, t)
		grip = hit_grip.lerp(Vector3(0.09, 1.11, -0.34), k)
		angle = lerpf(hit_angle - 0.12, 1.08, k)
		lean = lerpf(hit_lean, -0.12, k)
	both = 1.0


## The hole of a closed fist, in the elbow's space.
static func _fist(_side: String) -> Vector3:
	return Vector3(0.0, -0.362, 0.0)


func _grip_point(side: String) -> Vector3:
	return (parts["elbow_" + side] as Node3D).to_global(_fist(side))


## Arm IK as marian.gd's _reach(), for a fist: `target` is where the hole of the fist goes, `along` what it holds.
func _reach(side: String, target_at: Vector3, pole: Vector3, along: Vector3) -> void:
	var arm: Node3D = parts["shoulder_" + side]
	var elbow: Node3D = parts["elbow_" + side]
	var off := _fist(side)
	var hand := off.length()
	var s := arm.global_position
	var a := elbow.position.length()
	var away := s.distance_to(target_at)
	if away < 0.001:
		return
	var dir := (target_at - s) / away
	var d := clampf(away, 0.14, a + hand - 0.004)
	var bend := pole - dir * pole.dot(dir)
	if bend.length() < 0.01:
		bend = dir.cross(man.global_basis.x)
	bend = bend.normalized()
	var c := clampf((a * a + d * d - hand * hand) / (2.0 * a * d), -1.0, 1.0)
	var e := s + dir * a * c + bend * a * sqrt(1.0 - c * c)
	var upper := (e - s).normalized()
	var fore := (s + dir * d - e).normalized()
	var axis := upper.cross(fore)
	axis = axis.normalized() if axis.length() > 0.001 else bend.cross(dir).normalized()
	arm.global_basis = _frame(upper, axis) * _frame(elbow.position.normalized(), Vector3.RIGHT).inverse()
	elbow.global_basis = _frame(fore, axis) * _frame(off / hand, Vector3.RIGHT).inverse()
	if along == Vector3.ZERO:
		return
	# roll the forearm round the line to the fist until the hole (the elbow's -Z) lies along what it holds
	var line := (elbow.global_basis * off).normalized()
	var have := -elbow.global_basis.z
	have -= line * have.dot(line)
	var goal := along - line * along.dot(line)
	if have.length() > 0.05 and goal.length() > 0.05:
		elbow.global_basis = Basis(line, have.signed_angle_to(goal, line)) * elbow.global_basis


static func _frame(along: Vector3, side: Vector3) -> Basis:
	var x := (side - along * side.dot(along)).normalized()
	return Basis(x, along, x.cross(along))


func _head_and_mouth(dt: float) -> void:
	var at := man.global_position
	var fwd := -man.global_basis.z
	var eye: Vector3 = main.player.cam.global_position
	var talking := act == "talk" and _talking_box() and (voice.playing or dialogue.text_label.visible_ratio < 1.0)
	talking = talking or line_left > 0.0
	var look := at + fwd * 6.0 + Vector3(0, 1.4, 0)
	if act == "pause":
		look += man.global_basis.x * 6.0 * sin(elapsed * 1.1)
	if is_instance_valid(target) and act in ["chase", "swing"]:
		look = target.global_position + Vector3(0, 0.3, 0)
	elif act == "talk" or main.player.focus == talk or (eye.distance_to(at + Vector3(0, 1.5, 0)) < 4.0 and mode == "fog"):
		look = eye
	var head: Node3D = parts["Head"]
	var to: Vector3 = (parts["Torso"] as Node3D).global_basis.orthonormalized().inverse() * (look - head.global_position)
	var k := 1.0 - exp(-5.0 * dt)
	var nod := 0.06 * sin(elapsed * 7.3) * sin(elapsed * 2.1) if talking else 0.0
	head.rotation.y = lerp_angle(head.rotation.y, clampf(atan2(-to.x, -to.z), -1.1, 1.1), k)
	head.rotation.x = lerpf(head.rotation.x, clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.6, 0.45) + nod, k)
	var mouth := parts["Mouth"] as MeshInstance3D
	if mouth and mouth.get_blend_shape_count() > 0:
		var opening := absf(sin(elapsed * 11.0) * sin(elapsed * 4.3 + 0.7)) if talking else 0.0
		mouth.set_blend_shape_value(0, lerpf(mouth.get_blend_shape_value(0), opening, 1.0 - exp(-25.0 * dt)))
