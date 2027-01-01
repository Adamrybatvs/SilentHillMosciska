extends Control

signal closed
signal preview_requested(data: Dictionary, artwork: Texture2D)

var entries: Array[Dictionary] = []
var chooser: CenterContainer
var first_button: Button
var font: Font

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var system := SystemFont.new()
	system.font_names = PackedStringArray(["Cinzel", "Constantia", "Georgia", "Times New Roman", "serif"])
	font = system
	var shade := ColorRect.new()
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.color = Color(0.018, 0.023, 0.027, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_find_entries()
	_build_chooser()
	first_button.grab_focus()

func _find_entries() -> void:
	var directories := ["res://dlc", OS.get_executable_path().get_base_dir().path_join("dlc"), OS.get_user_data_dir()]
	var seen := {}
	for directory: String in directories:
		var dir := DirAccess.open(directory)
		if dir == null:
			continue
		for filename in dir.get_files():
			if not filename.begins_with("dlc_") or not filename.ends_with(".pck") or seen.has(filename):
				continue
			var path := directory.path_join(filename)
			if directory.begins_with("res://"):
				path = ProjectSettings.globalize_path(path)
			var slug := filename.get_basename()
			if not ProjectSettings.load_resource_pack(path, false):
				continue
			var manifest := "res://" + slug + "/manifest.json"
			if not FileAccess.file_exists(manifest):
				continue
			var data = JSON.parse_string(FileAccess.get_file_as_string(manifest))
			if not data is Dictionary or not data.has("title") or not data.has("entry"):
				continue
			if not ResourceLoader.exists(str(data["entry"])):
				continue
			seen[filename] = true
			data["id"] = slug
			entries.append(data)
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["title"]).naturalnocasecmp_to(str(b["title"])) < 0)

func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func _button(text: String, primary := false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(180, 48)
	button.add_theme_font_override("font", font)
	button.add_theme_font_size_override("font_size", 19)
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("642321") if primary else Color("22282b")
		if state in ["hover", "pressed", "focus"]:
			style.bg_color = Color("92332d") if primary else Color("394044")
		style.border_color = Color("a64d43") if state == "focus" or primary else Color("4d5355")
		style.set_border_width_all(1)
		style.set_corner_radius_all(3)
		style.content_margin_left = 18
		style.content_margin_right = 18
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color("e5dcd0"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	return button

func _build_chooser() -> void:
	chooser = CenterContainer.new()
	chooser.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(chooser)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("14191bef")
	style.border_color = Color("75312c")
	style.set_border_width_all(1)
	style.set_border_width(SIDE_TOP, 3)
	style.set_corner_radius_all(4)
	style.content_margin_left = 32
	style.content_margin_right = 32
	style.content_margin_top = 24
	style.content_margin_bottom = 24
	panel.add_theme_stylebox_override("panel", style)
	chooser.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	box.add_child(_label("DODATKI", 32, Color("e4d8c8")))
	box.add_child(_label("Wybierz dodatek fabularny", 17, Color("aaa5a0")))
	var line := HSeparator.new()
	box.add_child(line)
	if entries.is_empty():
		box.add_child(_label("Brak zainstalowanych dodatków.", 19, Color("d0c6ba")))
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	if not entries.is_empty():
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(370, minf(entries.size() * 58.0, 290.0))
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		box.add_child(scroll)
		scroll.add_child(list)
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in entries.size():
		var item := _button(str(entries[i]["title"]), true)
		item.custom_minimum_size.x = 360
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.pressed.connect(_select.bind(i))
		list.add_child(item)
		if first_button == null:
			first_button = item
	var back := _button("Wróć do menu")
	back.pressed.connect(func(): closed.emit())
	box.add_child(back)
	if first_button == null:
		first_button = back

func _select(index: int) -> void:
	var image := Image.new()
	var texture: Texture2D
	var path := str(entries[index].get("background", ""))
	if not path.is_empty() and FileAccess.file_exists(path):
		var bytes := FileAccess.get_file_as_bytes(path)
		if image.load_jpg_from_buffer(bytes) == OK:
			texture = ImageTexture.create_from_image(image)
	preview_requested.emit(entries[index], texture)

func select_id(id: String) -> bool:
	for i in entries.size():
		if entries[i].get("id") == id:
			_select(i)
			return true
	return false

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		closed.emit()
