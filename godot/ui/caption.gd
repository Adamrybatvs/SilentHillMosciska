## One line of what the hero mutters, or of what is said to him, at the bottom of the screen, and the voice; hidden while a
## window is open. When a villager's words stand there too (group "remark"), it moves above them.
extends CanvasLayer

const BOTTOM := -156.0

var label := Label.new()
var left := 0.0
var voice := AudioStreamPlayer.new()
var mouth: Node                                       # whoever says the present line: `voice`, or a villager's own player


func _ready() -> void:
	layer = 5
	label.anchor_left = 0.17
	label.anchor_right = 0.83
	label.anchor_top = 1.0
	label.anchor_bottom = 1.0
	label.offset_top = BOTTOM
	label.offset_bottom = BOTTOM
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 23)
	label.add_theme_color_override("font_color", Color("fff0cb"))
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.02, 0.02, 0.02, 0.78)
	panel.set_content_margin_all(12)
	label.add_theme_stylebox_override("normal", panel)
	label.hide()
	add_child(label)
	voice.bus = &"SFX"
	voice.volume_db = -1.0                            # like the notes in story/outbreak.gd
	add_child(voice)


## `take` is the name of his recording in characters/player/voice, if there is one. A villager's recording is given with
## its whole path, and `from` is the player it comes from.
func say(text: String, take := "", from: Node = null) -> void:
	hush()
	label.text = text
	left = maxf(2.4, text.length() / 13.0)
	var path := take if take.begins_with("res://") else "res://characters/player/voice/%s.mp3" % take
	if take != "" and ResourceLoader.exists(path):
		mouth = from if from else voice
		mouth.stream = load(path)
		mouth.play()
		left = maxf(left, mouth.stream.get_length() + 0.4)


## Breaks off the line.
func hush() -> void:
	if left > 0.0 and is_instance_valid(mouth):
		mouth.stop()
	mouth = null
	left = 0.0


func _process(dt: float) -> void:
	left -= dt
	label.visible = left > 0.0 and get_tree().get_nodes_in_group("modal").is_empty()
	if not label.visible:
		return
	var bottom := BOTTOM
	for remark: Control in get_tree().get_nodes_in_group("remark"):
		if remark.is_visible_in_tree():
			bottom = minf(bottom, remark.get_global_rect().position.y - get_viewport().get_visible_rect().size.y - 8.0)
	label.offset_top = bottom
	label.offset_bottom = bottom
