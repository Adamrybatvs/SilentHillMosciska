## Title screen, the first scene. The painting (title_bg.png, made by title_screen.py from
## textures/title_source.webp) covers the window; the game title is part of the painting.
## 1. "Naciśnij dowolny klawisz" pulses at the bottom while main.tscn loads in a background thread.
## 2. Any key or click brings in the menu on the right, where the painting had its own menu:
##    Nowa gra, Wczytaj grę (greyed: there are no saves yet), Ustawienia, Autorzy, Wyjście.
##    The selected item gets the red brush stroke (title_stroke.png). Mouse, arrows/WS, Enter.
## 3. Nowa gra shows "Wczytywanie…" and switches to main.tscn; the window holds this picture
##    while main.gd builds the street. "Menu główne" in the Esc menu comes back here, straight to 2.
## Runs with --shots skip the title and go to main.tscn at once.
extends Control

const MAIN := "res://main.tscn"
const BG := preload("res://ui/title/title_bg.png")
const STROKE := preload("res://ui/title/title_stroke.png")
const CREDITS := "res://ui/title/credits.txt"
const SRC := Vector2(1672, 941)                  # source painting size; layout below is in its pixels
const MENU_AT := Vector2(1262, 478)              # top left of the painted menu
const ITEM_H := 62.0
const MENU_W := 330.0
const PRESS_Y := 877.0
const INK := Color(0.80, 0.78, 0.74)
const INK_HOT := Color(0.97, 0.95, 0.90)
const INK_OFF := Color(0.55, 0.53, 0.50, 0.55)

static var seen_intro := false                   # back from the game: skip "press any key"

var bg: TextureRect
var press: Control
var press_label: Label
var menu: Control
var stroke: TextureRect
var items: Array[Button] = []
var lines: Array[ColorRect] = []
var credits: Control
var settings: CanvasLayer
var wind: AudioStreamPlayer
var state := "press"                             # press, menu, panel, loading
var t := 0.0
var font: FontVariation
var back_to: Button                              # menu item that opened a panel
var small_font: FontVariation
var body_font: FontVariation                 # credits text, tighter spacing for long lines


func _ready() -> void:
	if Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--shots")):
		get_tree().change_scene_to_file.call_deferred(MAIN)
		return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ResourceLoader.load_threaded_request(MAIN)

	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Cinzel", "Trajan Pro", "Constantia", "Georgia", "Times New Roman", "serif"])
	font = FontVariation.new()
	font.base_font = serif
	small_font = FontVariation.new()
	small_font.base_font = serif
	body_font = FontVariation.new()
	body_font.base_font = serif

	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	bg = TextureRect.new()
	bg.texture = BG
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_build_press()
	_build_menu()
	_build_credits()

	settings = preload("res://ui/controls_menu.gd").new()
	settings.standalone = true
	add_child(settings)
	settings.closed.connect(_panel_closed)

	wind = AudioStreamPlayer.new()
	wind.stream = preload("res://audio/wind.wav")
	wind.bus = &"SFX"
	wind.volume_db = -40.0
	add_child(wind)
	wind.play()
	create_tween().tween_property(wind, "volume_db", -20.0, 3.0)

	resized.connect(_layout)
	_layout()
	if seen_intro:
		_show_menu(false)
	else:
		modulate = Color.BLACK
		create_tween().tween_property(self, "modulate", Color.WHITE, 1.6)


func _build_press() -> void:
	press = Control.new()
	add_child(press)
	press_label = Label.new()
	press_label.text = "NACIŚNIJ DOWOLNY KLAWISZ"
	press_label.add_theme_font_override("font", small_font)
	press_label.add_theme_color_override("font_color", INK)
	press_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	press_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	press_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	press.add_child(press_label)
	for side in 2:
		var line := ColorRect.new()
		line.color = Color(INK, 0.45)
		line.name = "Line%d" % side
		press.add_child(line)


func _build_menu() -> void:
	menu = Control.new()
	menu.visible = false
	add_child(menu)
	stroke = TextureRect.new()
	stroke.texture = STROKE
	stroke.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stroke.stretch_mode = TextureRect.STRETCH_SCALE
	stroke.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(stroke)
	var labels := [["NOWA GRA", _new_game], ["WCZYTAJ GRĘ", Callable()], ["USTAWIENIA", _open_settings],
		["AUTORZY", _open_credits], ["WYJŚCIE", _quit]]
	var empty := StyleBoxEmpty.new()
	for i in labels.size():
		var b := Button.new()
		b.name = labels[i][0].replace(" ", "_")
		b.text = labels[i][0]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.flat = true
		for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			b.add_theme_stylebox_override(st, empty)
		b.add_theme_font_override("font", font)
		b.add_theme_color_override("font_color", INK)
		b.add_theme_color_override("font_hover_color", INK_HOT)
		b.add_theme_color_override("font_focus_color", INK_HOT)
		b.add_theme_color_override("font_pressed_color", INK_HOT)
		b.add_theme_color_override("font_hover_pressed_color", INK_HOT)
		b.add_theme_color_override("font_disabled_color", INK_OFF)
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
		b.add_theme_constant_override("outline_size", 3)
		var call: Callable = labels[i][1]
		if call.is_valid():
			b.pressed.connect(call)
		else:
			b.disabled = true                    # no save system yet
			b.focus_mode = Control.FOCUS_NONE
			b.tooltip_text = "Zapisywanie gry jeszcze nie istnieje"
		b.mouse_entered.connect(_hover.bind(b))
		b.focus_entered.connect(_move_stroke.bind(b))
		menu.add_child(b)
		items.append(b)
		if i > 0:
			var line := ColorRect.new()
			line.color = Color(INK, 0.22)
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			menu.add_child(line)
			lines.append(line)


func _build_credits() -> void:
	credits = Control.new()
	credits.visible = false
	credits.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(credits)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	credits.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	credits.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)
	var head := Label.new()
	head.name = "Head"
	head.text = "AUTORZY"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_override("font", font)
	head.add_theme_color_override("font_color", Color(0.72, 0.12, 0.10))
	box.add_child(head)
	var body := Label.new()
	body.name = "Body"
	body.text = FileAccess.get_file_as_string(CREDITS).strip_edges()
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_font_override("font", body_font)
	body.add_theme_color_override("font_color", INK)
	box.add_child(body)
	var back := Button.new()
	back.name = "Back"
	back.text = "WRÓĆ"
	back.flat = true
	for st in ["normal", "hover", "pressed", "focus"]:
		back.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	back.add_theme_font_override("font", small_font)
	back.add_theme_color_override("font_color", INK)
	back.add_theme_color_override("font_hover_color", INK_HOT)
	back.add_theme_color_override("font_focus_color", INK_HOT)
	back.pressed.connect(_panel_closed)
	box.add_child(back)


## Places everything over the painting, which is scaled to cover the window (cropped at the sides
## or top/bottom when the window is not 16:9).
func _layout() -> void:
	var k := maxf(size.x / SRC.x, size.y / SRC.y)
	var off := (size - SRC * k) * 0.5
	var at := func(p: Vector2) -> Vector2: return off + p * k
	font.spacing_glyph = roundi(7 * k)
	small_font.spacing_glyph = roundi(5 * k)
	body_font.spacing_glyph = roundi(1.5 * k)

	press_label.add_theme_font_size_override("font_size", roundi(19 * k))
	press_label.size = Vector2(600, 40) * k
	press_label.position = at.call(Vector2(SRC.x * 0.5, PRESS_Y)) - press_label.size * 0.5
	var lw := 70.0 * k
	var lp: Vector2 = at.call(Vector2(SRC.x * 0.5, PRESS_Y))
	press.get_node("Line0").position = lp + Vector2(-230 * k - lw, 0)
	press.get_node("Line0").size = Vector2(lw, maxf(1.0, k))
	press.get_node("Line1").position = lp + Vector2(230 * k, 0)
	press.get_node("Line1").size = Vector2(lw, maxf(1.0, k))

	var top: Vector2 = at.call(MENU_AT)
	for i in items.size():
		var b := items[i]
		b.add_theme_font_size_override("font_size", roundi(27 * k))
		b.position = top + Vector2(0, i * ITEM_H * k)
		b.size = Vector2(MENU_W * k, ITEM_H * k * 0.9)
		b.add_theme_constant_override("h_separation", 0)
		var pad := StyleBoxEmpty.new()
		pad.content_margin_left = 66 * k
		for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			b.add_theme_stylebox_override(st, pad)
	for i in lines.size():
		lines[i].position = top + Vector2(40 * k, ((i + 1) * ITEM_H - 4) * k)
		lines[i].size = Vector2((MENU_W - 70) * k, maxf(1.0, k))
	var focused := get_viewport().gui_get_focus_owner()
	_move_stroke(focused if focused in items else items[0], false)

	var head: Label = credits.find_child("Head", true, false)
	head.add_theme_font_size_override("font_size", roundi(34 * k))
	var body: Label = credits.find_child("Body", true, false)
	body.add_theme_font_size_override("font_size", roundi(19 * k))
	body.add_theme_constant_override("line_spacing", roundi(6 * k))
	var back: Button = credits.find_child("Back", true, false)
	back.add_theme_font_size_override("font_size", roundi(21 * k))


func _move_stroke(b: Button, animate := true) -> void:
	var k := maxf(size.x / SRC.x, size.y / SRC.y)
	var target := Rect2(b.position + Vector2(-8 * k, -4 * k), Vector2(MENU_W * k + 16 * k, b.size.y + 8 * k))
	if animate and stroke.visible:
		var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(stroke, "position", target.position, 0.16)
		tw.parallel().tween_property(stroke, "size", target.size, 0.16)
	else:
		stroke.position = target.position
		stroke.size = target.size


func _process(dt: float) -> void:
	t += dt
	# the painting breathes: a slow push-in and back, about a minute per cycle
	var z := 1.0 + 0.018 * (0.5 - 0.5 * cos(t * TAU / 60.0))
	bg.pivot_offset = bg.size * Vector2(0.5, 0.45)
	bg.scale = Vector2(z, z)
	if state == "press":
		press_label.modulate.a = 0.45 + 0.55 * (0.5 + 0.5 * sin(t * 2.6))
	elif state == "loading":
		press_label.modulate.a = 0.6 + 0.4 * (0.5 + 0.5 * sin(t * 5.0))


func _unhandled_input(e: InputEvent) -> void:
	if state == "press":
		var key: bool = e is InputEventKey and e.pressed and not e.echo
		var click: bool = e is InputEventMouseButton and e.pressed
		var pad: bool = e is InputEventJoypadButton and e.pressed
		if key or click or pad:
			get_viewport().set_input_as_handled()
			_show_menu(true)
	elif state == "panel" and credits.visible:
		if (e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE) or e.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_panel_closed()


func _show_menu(animate: bool) -> void:
	seen_intro = true
	state = "menu"
	menu.visible = true
	items[0].grab_focus()
	_move_stroke(items[0], false)
	if animate:
		menu.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(press, "modulate:a", 0.0, 0.35)
		tw.tween_property(menu, "modulate:a", 1.0, 0.6)
	else:
		press.modulate.a = 0.0


func _new_game() -> void:
	if state != "menu":
		return
	state = "loading"
	press_label.text = "WCZYTYWANIE…"
	var tw := create_tween()
	tw.tween_property(menu, "modulate:a", 0.0, 0.3)
	tw.parallel().tween_property(press, "modulate:a", 1.0, 0.3)
	tw.parallel().tween_property(wind, "volume_db", -40.0, 0.6)
	await tw.finished
	await get_tree().process_frame
	await get_tree().process_frame                # the loading text is on screen before the freeze
	var scene := ResourceLoader.load_threaded_get(MAIN) as PackedScene
	if scene == null:
		scene = load(MAIN)
	get_tree().change_scene_to_packed(scene)


func _hover(b: Button) -> void:
	if not b.disabled and state == "menu":
		b.grab_focus()


func _open_settings() -> void:
	back_to = get_viewport().gui_get_focus_owner() as Button
	state = "panel"
	menu.visible = false
	settings.open()


func _open_credits() -> void:
	back_to = get_viewport().gui_get_focus_owner() as Button
	state = "panel"
	menu.visible = false
	credits.visible = true
	credits.find_child("Back", true, false).grab_focus()


func _panel_closed() -> void:
	credits.visible = false
	state = "menu"
	menu.visible = true
	(back_to if back_to in items else items[0]).grab_focus()


func _quit() -> void:
	get_tree().quit()
