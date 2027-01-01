## Conversation window at the bottom of the screen. It reads a dialogue JSON
## ({"speaker", "start", "nodes": {id: {"text", "choices": [{"text", "next"}], "voice": [mp3...], "end"}}}),
## where a node may name another "speaker" (who speaks through his own player if the dialogue has "mouths": {name:
## player}), and an answer may have "do" instead of "next": the function
## of that name in the dialogue's "deeds" does something and returns the next node (story/gear.gd),
## types each line out, and lists the answers as buttons (click or keys 1-9).
## While it is open the player cannot walk or turn and the mouse is free; every key press is
## swallowed so the player's own keys do not fire. Esc closes it; E ("interact"), Space or Enter
## first shows the whole line, then ends a closing line.
class_name DialogueBox
extends CanvasLayer

signal closed

const CHARS_PER_SECOND := 45.0

var data: Dictionary
var folder: String
var voice: AudioStreamPlayer3D
var player: Node
var node_id := ""
var name_label: Label
var text_label: Label
var choice_list: VBoxContainer
var typing: Tween
var mouth: Node                                       # the player that has the present line
var spoken := 0.0                                     # seconds of its recording still to come


## Opens the conversation. `folder` is where the node's "voice" files live,
## `voice_player` plays them, `who` is the player node to freeze (may be null).
func open(dialogue: Dictionary, files_folder: String, voice_player: AudioStreamPlayer3D, who: Node) -> void:
	if get_parent().has_meta("dlc_no_dialogue"):
		# Preserve the closed signal for callers without opening a modal window.
		set_process(false)
		set_process_input(false)
		set_process_unhandled_input(false)
		hide()
		_dismiss_blocked.call_deferred()
		return
	# A story scene may temporarily give its speaker a different conversation.
	# Its "done" is called with the last node shown, after the speaker has heard `closed`.
	data = get_parent().get_meta(&"dialogue_override", dialogue)
	if data.has("done"):
		closed.connect(func(): data["done"].call(node_id))
	folder = files_folder
	voice = voice_player
	player = who
	layer = 10
	add_to_group("modal")                      # the Esc menu leaves Esc to us while we are open
	_build()
	if player:
		player.set_physics_process(false)
		player.set_process_unhandled_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show_node(data.get("start", "start"))

func _dismiss_blocked() -> void:
	closed.emit()
	queue_free()


func close() -> void:
	if player and is_instance_valid(player):
		player.set_physics_process(true)
		player.set_process_unhandled_input(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()
	queue_free()


func show_node(id: String) -> void:
	var nodes: Dictionary = data["nodes"]
	if not nodes.has(id):
		push_warning("Dialogue node '%s' not found" % id)
		close()
		return
	node_id = id
	var node: Dictionary = nodes[id]
	name_label.text = node.get("speaker", data.get("speaker", ""))
	text_label.text = node["text"]
	text_label.visible_ratio = 0.0
	if typing:
		typing.kill()
	typing = create_tween()
	typing.tween_property(text_label, "visible_ratio", 1.0, text_label.text.length() / CHARS_PER_SECOND)
	spoken = 0.0
	if mouth:
		mouth.stop()
	mouth = data.get("mouths", {}).get(name_label.text, voice)
	if mouth:
		mouth.stop()
		var files: Array = node.get("voice", [])
		if not files.is_empty():
			var path := folder.path_join(files.pick_random())
			if ResourceLoader.exists(path):
				mouth.stream = load(path) as AudioStream
				if mouth.stream:
					mouth.play()
					spoken = mouth.stream.get_length()
	for child in choice_list.get_children():
		child.queue_free()
	if node.get("end", false) or not node.has("choices"):
		_add_choice("Zakończ", -1)
	else:
		var choices: Array = node["choices"]
		for i in choices.size():
			_add_choice(choices[i]["text"], i)


func _process(dt: float) -> void:
	spoken -= dt


## Has the present line been typed out and said to the end?
func finished() -> bool:
	return text_label.visible_ratio >= 1.0 and spoken <= 0.0


## Picks answer `index` of the current node (-1 ends the conversation).
func choose(index: int) -> void:
	var node: Dictionary = data["nodes"][node_id]
	if index < 0 or node.get("end", false):
		close()
		return
	var choices: Array = node.get("choices", [])
	if index >= choices.size():
		return
	var answer: Dictionary = choices[index]
	var next = data["deeds"][answer["do"]].call(answer) if answer.has("do") else answer.get("next")
	if next == null:
		close()
	else:
		show_node(next)


func _input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	get_viewport().set_input_as_handled()
	var node: Dictionary = data["nodes"][node_id]
	var ending: bool = node.get("end", false) or not node.has("choices")
	var go: bool = e.is_action("interact") or e.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
	if e.keycode == KEY_ESCAPE:
		close()
	elif text_label.visible_ratio < 1.0 and go:
		typing.kill()
		text_label.visible_ratio = 1.0                  # first press shows the whole line
	elif ending and (go or e.keycode == KEY_1):
		close()
	elif e.keycode >= KEY_1 and e.keycode <= KEY_9:
		choose(e.keycode - KEY_1)


func _add_choice(text: String, index: int) -> void:
	var b := Button.new()
	b.text = ("%d.  %s" % [index + 1, text]) if index >= 0 else "[E]  " + text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.flat = true
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", Color(0.78, 0.78, 0.74))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.62))
	b.pressed.connect(choose.bind(index))
	choice_list.add_child(b)


func _build() -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 0.15
	panel.anchor_right = 0.85
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_bottom = -28
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.02, 0.02, 0.82)
	style.border_color = Color(1, 1, 1, 0.22)
	style.set_border_width_all(1)
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	name_label = Label.new()
	name_label.add_theme_font_size_override("font_size", 18)
	name_label.add_theme_color_override("font_color", Color(0.85, 0.72, 0.42))
	box.add_child(name_label)
	text_label = Label.new()
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size.y = 56
	text_label.add_theme_font_size_override("font_size", 23)
	text_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.92))
	box.add_child(text_label)
	box.add_child(HSeparator.new())
	choice_list = VBoxContainer.new()
	choice_list.add_theme_constant_override("separation", 0)
	box.add_child(choice_list)
