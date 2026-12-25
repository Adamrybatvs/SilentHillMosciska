## Controls menu on Esc: invert mouse Y, mouse sensitivity, full screen, sound effects volume, list of keys,
## back to game / quit. The effects slider sets the "SFX" bus (default_bus_layout.tres): footsteps, spiders,
## Mikuś, lamps, heartbeat, wind and drones. Voices and Jacek's song stay on Master.
## F11 also toggles full screen at any time. The saved full-screen choice is applied at start (not in
## `--shots` runs, which need the window size they were given).
## "Jakość obrazu" sets the edge smoothing and the size the 3D picture is drawn at (QUALITY).
## "Noc (debug)" switches night on and off, also in the story chapters, where T is blocked; beside it, how hard the
## night is (characters/spider/spiders.gd, NIGHTS), which starts it anew when it is night already. Debug builds only
## (the editor and the Godot exe), so a release export does not have them.
## The game is paused while it is open. Settings are kept in user://settings.cfg.
## Mouse look: this node takes mouse motion in _input (before the player's _unhandled_input)
## and turns the player itself, so invert and sensitivity work without changing player.gd.
## It uses the same turn rate as player.gd (SENS 0.0025 rad per pixel) times the sensitivity.
## With standalone = true (set before add_child) it is the settings panel of the title screen
## (ui/title/title.gd): no pausing, no mouse capture, Esc only closes it, one "Wróć" button.
extends CanvasLayer

signal closed

const SETTINGS := "user://settings.cfg"
const BASE_SENS := 0.0025
const KEYS := [
	["WASD / strzałki", "ruch"], ["Shift", "bieg"], ["Spacja", "skok"], ["F", "latanie"],
	["E", "akcja: rozmowa, podnieś, przeczytaj"], ["Tab", "reklamówka"], ["N", "klimat Silent Hill"], ["T", "noc"], ["Q", "latarka"],
	["LPM", "nocą – zamach sztachetą"], ["F11", "pełny ekran"], ["Esc", "to menu"],
]

## name, edge smoothing, share of the screen's width and height that is really drawn (FSR enlarges it)
const QUALITY := [
	["Najwyższa", Viewport.MSAA_4X, 1.0],
	["Zrównoważona", Viewport.MSAA_2X, 1.0],
	["Wydajna", Viewport.MSAA_2X, 0.77],
]

var standalone := false
var quality := 1
var invert_y := false
var fullscreen := false
var full_box: CheckBox
var sensitivity := 1.0
var sfx_volume := 1.0                        # 0..1, linear
var sfx_slider: HSlider
var sfx_label: Label
var main: Node
var menu: Control
var invert_box: CheckBox
var sens_slider: HSlider
var sens_label: Label
var night_box: CheckButton                   # null on the title screen and in a release export
var level_pick: OptionButton                 # the same


func _ready() -> void:
	main = get_parent()
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	_load()
	_apply_sfx()
	if not Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--shots")):
		_apply_quality()
		if fullscreen:
			_apply_fullscreen()
	_build()
	menu.visible = false


func is_open() -> bool:
	return menu.visible


func open() -> void:
	menu.visible = true
	if standalone:
		return
	_refresh_night()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	menu.visible = false
	if standalone:
		_save()
		closed.emit()
		return
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_save()


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F11:
		get_viewport().set_input_as_handled()
		set_fullscreen(not fullscreen)
		return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		if not get_tree().get_nodes_in_group("modal").is_empty():
			return                                   # a conversation is open: Esc belongs to it
		if standalone and not is_open():
			return                                   # the title screen handles Esc itself
		get_viewport().set_input_as_handled()
		if is_open():
			close()
		else:
			open()
	elif e is InputEventMouseMotion and not is_open() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var player = main.get("player")
		if player == null or not player.is_processing_unhandled_input():
			return
		get_viewport().set_input_as_handled()
		var s := BASE_SENS * sensitivity
		player.rotation.y -= e.relative.x * s
		var dy: float = -e.relative.y if invert_y else e.relative.y
		player.cam.rotation.x = clampf(player.cam.rotation.x - dy * s, -1.5, 1.5)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		invert_y = cfg.get_value("mouse", "invert_y", false)
		sensitivity = cfg.get_value("mouse", "sensitivity", 1.0)
		fullscreen = cfg.get_value("display", "fullscreen", false)
		sfx_volume = cfg.get_value("audio", "sfx", 1.0)
		quality = clampi(cfg.get_value("display", "quality", 1), 0, QUALITY.size() - 1)


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value("mouse", "invert_y", invert_y)
	cfg.set_value("mouse", "sensitivity", sensitivity)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("display", "quality", quality)
	cfg.save(SETTINGS)


func _on_invert(on: bool) -> void:
	invert_y = on
	_save()


func _apply_fullscreen() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


func _apply_quality() -> void:
	var view := get_tree().root
	view.msaa_3d = QUALITY[quality][1]
	view.scaling_3d_scale = QUALITY[quality][2]
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if QUALITY[quality][2] < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR


func _on_quality(chosen: int) -> void:
	quality = chosen
	_apply_quality()
	_save()


func set_fullscreen(on: bool) -> void:
	fullscreen = on
	_apply_fullscreen()
	if full_box and full_box.button_pressed != on:
		full_box.set_pressed_no_signal(on)
	_save()


func _refresh_night() -> void:
	if night_box == null:
		return
	var story := main.get_node_or_null("Outbreak")
	night_box.set_pressed_no_signal(main.get_node("Atmosphere").mode == "night")
	night_box.disabled = story != null and not story.can_switch_night()
	level_pick.disabled = night_box.disabled
	level_pick.selected = mini(main.get_node("Spiders").night, level_pick.item_count) - 1


func _on_level(index: int) -> void:
	var spiders := main.get_node("Spiders")
	spiders.night = index + 1
	if main.get_node("Atmosphere").mode == "night":
		spiders.reset_all()


func _on_night(_on: bool) -> void:
	main.get_node("Atmosphere").toggle_night()
	_refresh_night()


func _on_sens(v: float) -> void:
	sensitivity = v
	sens_label.text = "%.2f×" % v
	_save()


func _apply_sfx() -> void:
	var bus := AudioServer.get_bus_index(&"SFX")
	if bus < 0:
		return
	AudioServer.set_bus_mute(bus, sfx_volume <= 0.001)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(sfx_volume, 0.001)))


func _on_sfx(v: float) -> void:
	sfx_volume = v / 100.0
	sfx_label.text = "%d%%" % roundi(v)
	_apply_sfx()
	_save()


func _build() -> void:
	menu = Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(menu)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP     # clicks stay in the menu
	menu.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.02, 0.02, 0.9)
	style.border_color = Color(1, 1, 1, 0.22)
	style.set_border_width_all(1)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	var title := Label.new()
	title.text = "Ustawienia" if standalone else "Sterowanie"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.85, 0.72, 0.42))
	var head := HBoxContainer.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	box.add_child(head)
	if not standalone and OS.is_debug_build():       # beside the title: a row of its own is too much at 720 lines
		level_pick = OptionButton.new()
		level_pick.name = "DebugLevel"
		for i in preload("res://characters/spider/spiders.gd").NIGHTS.size():
			level_pick.add_item("noc %d" % (i + 1))
		level_pick.add_theme_font_size_override("font_size", 20)
		level_pick.item_selected.connect(_on_level)
		head.add_child(level_pick)
		night_box = CheckButton.new()
		night_box.name = "DebugNight"
		night_box.text = "Noc (debug)"
		night_box.add_theme_font_size_override("font_size", 20)
		night_box.toggled.connect(_on_night)
		head.add_child(night_box)

	invert_box = CheckBox.new()
	invert_box.name = "InvertY"
	invert_box.text = "Odwróć oś Y myszy"
	invert_box.button_pressed = invert_y
	invert_box.add_theme_font_size_override("font_size", 20)
	invert_box.toggled.connect(_on_invert)
	box.add_child(invert_box)

	full_box = CheckBox.new()
	full_box.name = "Fullscreen"
	full_box.text = "Pełny ekran (F11)"
	full_box.button_pressed = fullscreen
	full_box.add_theme_font_size_override("font_size", 20)
	full_box.toggled.connect(set_fullscreen)
	box.add_child(full_box)

	var qrow := HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 12)
	var ql := Label.new()
	ql.text = "Jakość obrazu"
	ql.add_theme_font_size_override("font_size", 20)
	qrow.add_child(ql)
	var qpick := OptionButton.new()
	qpick.name = "Quality"
	for q in QUALITY:
		qpick.add_item(q[0])
	qpick.selected = quality
	qpick.add_theme_font_size_override("font_size", 20)
	qpick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qpick.item_selected.connect(_on_quality)
	qrow.add_child(qpick)
	box.add_child(qrow)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var sl := Label.new()
	sl.text = "Czułość myszy"
	sl.add_theme_font_size_override("font_size", 20)
	row.add_child(sl)
	sens_slider = HSlider.new()
	sens_slider.name = "Sensitivity"
	sens_slider.min_value = 0.25
	sens_slider.max_value = 3.0
	sens_slider.step = 0.05
	sens_slider.value = sensitivity
	sens_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sens_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(sens_slider)
	sens_label = Label.new()
	sens_label.custom_minimum_size.x = 64
	sens_label.text = "%.2f×" % sensitivity
	sens_label.add_theme_font_size_override("font_size", 20)
	row.add_child(sens_label)
	sens_slider.value_changed.connect(_on_sens)
	box.add_child(row)

	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 12)
	var sfl := Label.new()
	sfl.text = "Efekty dźwiękowe"
	sfl.add_theme_font_size_override("font_size", 20)
	srow.add_child(sfl)
	sfx_slider = HSlider.new()
	sfx_slider.name = "SfxVolume"
	sfx_slider.min_value = 0.0
	sfx_slider.max_value = 100.0
	sfx_slider.step = 1.0
	sfx_slider.value = sfx_volume * 100.0
	sfx_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sfx_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	srow.add_child(sfx_slider)
	sfx_label = Label.new()
	sfx_label.custom_minimum_size.x = 64
	sfx_label.text = "%d%%" % roundi(sfx_volume * 100.0)
	sfx_label.add_theme_font_size_override("font_size", 20)
	srow.add_child(sfx_label)
	sfx_slider.value_changed.connect(_on_sfx)
	box.add_child(srow)

	box.add_child(HSeparator.new())
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 2)
	for k in KEYS:
		var a := Label.new()
		a.text = k[0]
		a.add_theme_color_override("font_color", Color(0.85, 0.72, 0.42))
		grid.add_child(a)
		var b := Label.new()
		b.text = k[1]
		b.add_theme_color_override("font_color", Color(0.85, 0.85, 0.82))
		grid.add_child(b)
	box.add_child(grid)
	box.add_child(HSeparator.new())

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 16)
	var back := Button.new()
	back.name = "Back"
	back.text = "Wróć" if standalone else "Wróć do gry"
	back.add_theme_font_size_override("font_size", 20)
	back.pressed.connect(close)
	buttons.add_child(back)
	if standalone:
		box.add_child(buttons)
		return
	var to_title := Button.new()
	to_title.text = "Menu główne"
	to_title.add_theme_font_size_override("font_size", 20)
	to_title.pressed.connect(_to_title)
	buttons.add_child(to_title)
	var quit := Button.new()
	quit.text = "Wyjdź z gry"
	quit.add_theme_font_size_override("font_size", 20)
	quit.pressed.connect(func(): _save(); get_tree().quit())
	buttons.add_child(quit)
	box.add_child(buttons)


func _to_title() -> void:
	_save()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://ui/title/title.tscn")
