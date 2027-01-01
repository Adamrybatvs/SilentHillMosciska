extends CanvasLayer

signal back_requested

const ART := "res://dlc_mosciska/loadingmosciska.png"
var root: Control
var track: ColorRect
var fill: ColorRect
var dot: Panel
var caption: Label
var percent: Label
var hint: Label
var back: Button
var target := 0.0
var shown := 0.0
var failed := false

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := TextureRect.new()
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var image := Image.new()
	if FileAccess.file_exists(ART) and image.load_png_from_buffer(FileAccess.get_file_as_bytes(ART)) == OK:
		background.texture = ImageTexture.create_from_image(image)
	# Cover the lettering and example percentage baked into the supplied artwork.
	var shade := TextureRect.new()
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(0.008, 0.008, 0.008, 0), Color(0.008, 0.008, 0.008, 1)])
	var fade := GradientTexture2D.new()
	fade.gradient = gradient
	fade.fill_from = Vector2(0, 0.80)
	fade.fill_to = Vector2(0, 0.875)
	shade.texture = fade
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var system := SystemFont.new()
	system.font_names = PackedStringArray(["Cinzel", "Constantia", "Georgia", "Times New Roman", "serif"])
	var spaced := FontVariation.new()
	spaced.base_font = system
	spaced.spacing_glyph = 5
	caption = _label("WCZYTYWANIE...", spaced, Color("e8e0d5"))
	_rect(caption, 0.058, 0.87, 0.55, 0.916)
	percent = _label("0%", system, Color("e8e0d5"))
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rect(percent, 0.70, 0.87, 0.942, 0.916)
	track = ColorRect.new()
	track.color = Color("343032")
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(track)
	_rect(track, 0.058, 0.919, 0.942, 0.927)
	fill = ColorRect.new()
	fill.color = Color("a91d20")
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(fill)
	dot = Panel.new()
	var circle := StyleBoxFlat.new()
	circle.bg_color = Color("ff917e")
	circle.set_corner_radius_all(20)
	circle.shadow_color = Color(0.9, 0.2, 0.12, 0.55)
	circle.shadow_size = 5
	dot.add_theme_stylebox_override("panel", circle)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(dot)
	hint = _label("Wskazówka: nie ufaj drzewu, które świeci w ciemności.", system, Color("bcb0a5"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rect(hint, 0.06, 0.938, 0.94, 0.985)
	back = Button.new()
	back.text = "Wróć do menu"
	back.pressed.connect(func(): back_requested.emit())
	root.add_child(back)
	_rect(back, 0.40, 0.78, 0.60, 0.84)
	back.hide()
	root.resized.connect(_resize)
	_resize()

func _label(text: String, font: Font, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", font)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(label)
	return label

func _rect(node: Control, left: float, top: float, right: float, bottom: float) -> void:
	node.anchor_left = left
	node.anchor_top = top
	node.anchor_right = right
	node.anchor_bottom = bottom
	node.offset_left = 0
	node.offset_top = 0
	node.offset_right = 0
	node.offset_bottom = 0

func _resize() -> void:
	if caption == null or root == null:
		return
	var scale := clampf(minf(root.size.x / 1600.0, root.size.y / 900.0), 0.65, 2.5)
	caption.add_theme_font_size_override("font_size", roundi(23 * scale))
	percent.add_theme_font_size_override("font_size", roundi(23 * scale))
	hint.add_theme_font_size_override("font_size", roundi(19 * scale))
	dot.size = Vector2.ONE * roundf(11 * scale)
	_update_bar()

func set_progress(value: float) -> void:
	target = maxf(target, clampf(value, 0.0, 1.0))

func _process(delta: float) -> void:
	if failed:
		return
	shown = move_toward(shown, target, delta * 0.95)
	_update_bar()

func _update_bar() -> void:
	if track == null or fill == null or dot == null:
		return
	fill.size = Vector2(track.size.x * shown, track.size.y)
	dot.position = Vector2(track.size.x * shown - dot.size.x * 0.5, (track.size.y - dot.size.y) * 0.5)
	percent.text = "%d%%" % roundi(shown * 100.0)

func wait_until(value: float) -> void:
	while shown < value:
		await get_tree().process_frame

func finish() -> void:
	set_progress(1.0)
	await wait_until(0.999)
	await get_tree().create_timer(0.15).timeout
	var tween := create_tween()
	tween.tween_property(root, "modulate:a", 0.0, 0.4)
	await tween.finished
	queue_free()

func show_error(message: String) -> void:
	failed = true
	caption.text = "BŁĄD WCZYTYWANIA"
	hint.text = message
	back.show()
	back.grab_focus()

func _input(_event: InputEvent) -> void:
	if not failed:
		get_viewport().set_input_as_handled()
