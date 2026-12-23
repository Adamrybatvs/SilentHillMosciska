## One real resident at a time. Their normal route, timers and dialogue stay suspended
## while we move the same actor (including its collider) along the road and around the hall.
extends Node

const STORY := preload("res://story/outbreak.gd")
const MOTION := preload("res://gallery/visitor_motion.gd")
enum Leg { APPROACH, TOUR, RETURN }
const ROAD_SPEED := 1.4
const ROAD_Z := 13.55
# From the road to the hall, in the gallery's own coordinates.
const DOOR := 1.65                                # same as gallery.gd
const ENTRY := [Vector3(DOOR, -0.367, -7.05), Vector3(DOOR, -0.357, -1.82),
	Vector3(DOOR, 0, -1.04), Vector3(DOOR, 0, 1.5)]
# Stay a little to the side of each plaque. The two benches are at local z = 3.25.
const STOPS := {
	"01": Vector3(-6.34, 0, 1.55), "02": Vector3(-6.34, 0, 4.77),
	"03": Vector3(-5.32, 0, 5.42), "04": Vector3(-0.49, 0, 5.42),
	"05": Vector3(3.72, 0, 5.42), "06": Vector3(5.36, 0, 5.33),
	"07": Vector3(5.36, 0, 3.19), "08": Vector3(5.36, 0, 1.02),
}

@onready var gallery: Node3D = get_parent()
@onready var main := gallery.get_parent()
@onready var weather := main.get_node("Atmosphere")
var comments: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://gallery/comments.json"))
var queue := []
var cooldown := randf_range(18.0, 42.0)
var resident: Node3D
var actor: Node3D
var origin: Transform3D
var motion: RefCounted
var route: Array[Vector3] = []
var works := []
var current := ""
var dwell := 0.0
var remark_left := 0.0
var caption_left := 0.0
var caption := Label.new()
var voice_playing := false
var leg := Leg.APPROACH
var was_processing := false
var was_physics := false
var tag_visible := false


func _ready() -> void:
	weather.mode_changed.connect(func(mode):
		if mode != "day":
			_cancel())
	weather.blend_started.connect(func(_seconds): _cancel())
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(caption)
	caption.anchor_left = 0.17
	caption.anchor_right = 0.83
	caption.anchor_top = 1.0
	caption.anchor_bottom = 1.0
	caption.offset_top = -128
	caption.offset_bottom = -128
	caption.grow_vertical = Control.GROW_DIRECTION_BEGIN
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.add_theme_font_size_override("font_size", 22)
	caption.add_theme_color_override("font_color", Color("fff0cb"))
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.035, 0.025, 0.017, 0.88)
	panel.set_content_margin_all(12)
	caption.add_theme_stylebox_override("normal", panel)
	caption.hide()


func _daytime() -> bool:
	if weather.mode != "day" or weather.blend_t >= 0.0:
		return false
	var story := main.get_node_or_null("Outbreak")
	return not story or story.chapter == STORY.Chapter.FRIDAY or (
		story.chapter == STORY.Chapter.FREE and story.phase == "day" and not story.busy)


func _physics_process(dt: float) -> void:
	if not _daytime():
		_cancel()
		return
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var modal := not get_tree().get_nodes_in_group("modal").is_empty()
	if not resident:
		cooldown -= dt
		if cooldown <= 0.0 and not modal:
			_pick(camera)
		return
	var near := actor.global_position.distance_to(camera.global_position)
	resident.tag.visible = near < 4.5 and not modal
	if current != "":
		_view(dt, camera, modal)
	else:
		_walk(dt, camera)


func _available(npc: Node3D, camera: Camera3D) -> bool:
	if not npc.visible or not npc.can_process() or npc.dialogue or npc.can_talk or npc.voice.playing:
		return false
	if not _out_of_sight(camera, npc.global_position):
		return false
	var story := main.get_node_or_null("Outbreak")
	if story and story.chapter == STORY.Chapter.FRIDAY and npc.name in [&"Walker", &"Ewonka"]:
		return false
	match npc.name:
		&"Walker":
			return npc.state == "stand" and not npc.singing.playing
		&"Krzychu":
			return npc.state == "stand" and not npc.talk_partner
		&"Stasiu":
			return npc.state == "stand" and not npc.frozen
		&"Ewonka":
			return npc.state == "out" and not npc.opening_dialogue and npc.clock < npc.wait
		&"Marysia":
			return npc.state == "to_shop" and not npc.frozen and npc.global_position.x > -158
		&"Halinka":
			# Only take a break once Marianna has finished at the counter.
			return npc.scene_step < 0 and npc.marysia.state in ["to_home", "open_in", "enter", "home"]
		&"Mlody":
			return not npc.frozen and npc.state != "talk"
	return false


func _out_of_sight(camera: Camera3D, pos: Vector3) -> bool:
	var distance := camera.global_position.distance_to(pos)
	return distance > 80.0 or (distance > 12.0 and not camera.is_position_in_frustum(pos + Vector3.UP))


func _pick(camera: Camera3D) -> void:
	cooldown = 5.0
	# The far side of the village is up to 340 metres away. Skip the unseen part
	# of the journey, starting farther down the road if the player is watching it.
	var start := Vector3(202.5, 0.02, ROAD_Z)
	while not _out_of_sight(camera, start):
		start.x -= 12.0
	var story := main.get_node_or_null("Outbreak")
	if story and story.chapter == STORY.Chapter.FREE:
		# Don't send anyone out just before a scheduled siren.
		if story.left < 147.0 + (224.5 - start.x) / ROAD_SPEED:
			return
	if queue.is_empty():
		queue = comments.keys()
		queue.shuffle()
	for id in queue.duplicate():
		var npc := main.get_node(id) as Node3D
		if _available(npc, camera):
			queue.erase(id)
			_begin(npc, start)
			return
	# An unavailable resident (e.g. Jacek during the prologue) mustn't stall the queue.
	queue.clear()


func _begin(npc: Node3D, start: Vector3) -> void:
	resident = npc
	actor = npc.actor if npc.name == &"Mlody" else npc
	origin = actor.global_transform
	was_processing = npc.is_processing()
	was_physics = npc.is_physics_processing()
	tag_visible = npc.tag.visible
	npc.set_process(false)
	npc.set_physics_process(false)
	npc.add_to_group("gallery_visitor")
	npc.can_talk = false
	npc.talk_hint.hide()
	npc.tag.hide()
	motion = MOTION.new(npc)
	actor.global_position = start
	actor.rotation.y = motion.yaw(Vector3.RIGHT)
	route.assign(ENTRY.map(gallery.to_global))
	works = STOPS.keys()
	if randf() < 0.5:
		works.reverse()
	leg = Leg.APPROACH


func _walk(dt: float, camera: Camera3D) -> void:
	var pos := actor.global_position
	if leg == Leg.RETURN and pos.x < 212.5 and _out_of_sight(camera, pos) and _out_of_sight(camera, origin.origin):
		_finish()
		return
	var goal := route.front() as Vector3
	var delta := goal - pos
	var pace := ROAD_SPEED if gallery.to_local(pos).z < -2.0 else 0.93
	var step := minf(delta.length(), dt * pace)
	actor.rotation.y = lerp_angle(actor.rotation.y, motion.yaw(delta), minf(1.0, 7.0 * dt))
	var toward: Vector3 = main.player.global_position - pos
	if absf(toward.y) < 1.6 and Vector2(toward.x, toward.z).length() < 0.82 and toward.dot(delta) > 0.0:
		motion.pose(dt, 0.0)
		# If someone is reading the plaque, look at the work from a step away.
		if leg == Leg.TOUR and delta.length() < 1.2:
			route.pop_front()
			_stop_at_work()
		return
	actor.global_position = pos.move_toward(goal, step)
	motion.pose(dt, step)
	if step < delta.length():
		return
	route.pop_front()
	if not route.is_empty():
		return
	if leg == Leg.RETURN:
		_finish()
	elif leg == Leg.APPROACH:
		leg = Leg.TOUR
		route.append(gallery.to_global(STOPS[works.front()]))
	else:
		_stop_at_work()


func _stop_at_work() -> void:
	current = works.pop_front()
	dwell = randf_range(13.5, 18.5)
	var story := main.get_node_or_null("Outbreak")
	if story and story.chapter == STORY.Chapter.FREE:
		# Reserve walking time between exhibits and out through the gate on shorter days.
		var budget: float = story.left - 15.0 - works.size() * 3.0
		dwell = clampf(budget / (works.size() + 1), 11.5, dwell)
	remark_left = randf_range(1.2, 2.8)
	caption_left = 0.0


func _view(dt: float, camera: Camera3D, modal: bool) -> void:
	var exhibit := gallery.get_node(current) as Node3D
	var direction := exhibit.global_position - actor.global_position
	actor.rotation.y = lerp_angle(actor.rotation.y, motion.yaw(direction), minf(1.0, 5.0 * dt))
	motion.pose(dt, 0.0)
	var eye := gallery.to_local(camera.global_position)
	var listening := (not modal and eye.z > 0.0 and eye.z < 7.0 and absf(eye.x) < 7.8
		and eye.y < 3.0 and camera.global_position.distance_to(actor.global_position) < 9.0)
	if modal:
		caption.hide()
		_stop_voice()
		return
	dwell -= dt
	remark_left -= dt
	caption_left -= dt
	if listening and remark_left <= 0.0:
		var id := String(resident.name)
		var line: String = comments[id][current]
		caption.text = resident.DISPLAY_NAME + "  —  " + line
		var speech_len := _play_comment(id, current)
		caption_left = maxf(maxf(5.0, line.length() / 14.0), speech_len + 0.4)
		dwell = maxf(dwell, caption_left + 0.6)
		remark_left = INF
	caption.visible = listening and caption_left > 0.0
	if dwell > 0.0:
		return
	current = ""
	if not works.is_empty():
		route.append(gallery.to_global(STOPS[works.front()]))
	else:
		leg = Leg.RETURN
		route.assign(ENTRY.map(gallery.to_global))
		route.reverse()
		route.append(Vector3(2.0, 0.02, ROAD_Z))


func _cancel() -> void:
	if resident:
		_finish()
		cooldown = randf_range(18.0, 42.0)


func _play_comment(id: String, work: String) -> float:
	_stop_voice()
	if not resident or not resident.voice:
		return 0.0
	var take := randi_range(1, 2)
	var path := "res://gallery/voice/%s/%s_%d.mp3" % [id.to_lower(), work, take]
	if not ResourceLoader.exists(path):
		path = "res://gallery/voice/%s/%s_1.mp3" % [id.to_lower(), work]
		if not ResourceLoader.exists(path):
			return 0.0
	var stream := load(path) as AudioStream
	if not stream:
		return 0.0
	resident.voice.stream = stream
	resident.voice.play()
	voice_playing = true
	return stream.get_length()


func _stop_voice() -> void:
	if voice_playing and resident and resident.voice:
		resident.voice.stop()
	voice_playing = false


func _finish() -> void:
	_stop_voice()
	caption.hide()
	current = ""
	route.clear()
	works.clear()
	motion.restore()
	motion = null
	actor.global_transform = origin
	resident.tag.visible = tag_visible
	resident.remove_from_group("gallery_visitor")
	resident.set_process(was_processing)
	resident.set_physics_process(was_physics)
	actor = null
	resident = null
	cooldown = randf_range(75.0, 155.0)
