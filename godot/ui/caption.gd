## One line of what the hero mutters, at the bottom of the screen, and his voice; hidden while a window is open.
extends CanvasLayer

var label := Label.new()
var left := 0.0
var voice := AudioStreamPlayer.new()


func _ready() -> void:
	layer = 5
	label.anchor_left = 0.17
	label.anchor_right = 0.83
	label.anchor_top = 1.0
	label.anchor_bottom = 1.0
	label.offset_top = -156
	label.offset_bottom = -156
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


## `take` is the name of his recording in characters/player/voice, if there is one.
func say(text: String, take := "") -> void:
	label.text = text
	left = maxf(2.4, text.length() / 13.0)
	voice.stop()
	var path := "res://characters/player/voice/%s.mp3" % take
	if take != "" and ResourceLoader.exists(path):
		voice.stream = load(path)
		voice.play()
		left = maxf(left, voice.stream.get_length() + 0.4)


func _process(dt: float) -> void:
	left -= dt
	label.visible = left > 0.0 and get_tree().get_nodes_in_group("modal").is_empty()
