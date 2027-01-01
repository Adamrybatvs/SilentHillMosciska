extends CanvasLayer

## Minimal atmospheric HUD for the Drzewo Życia DLC:
## HP bar + Bimber heal ([H]), Objective, Interact prompt, Dialogue subtitles,
## Trunk crack overlay (Scene 06), and Lore/Mythology Notebook ([J]).

const LORE_ENTRIES := [
	{
		"id": "mikus",
		"title": "MIKUŚ (pierworodny)",
		"body": "Owoc miłości Basi i Bezimiennego, pierwsze zmutowane dziecko Drzewa Życia. Długie kończyny, wygięty kark, skóra w korze i czarnej żywicy."
	},
	{
		"id": "bezimienny",
		"title": "BEZIMIENNY",
		"body": "Partner Basi. Kochali się w lesie pod Drzewem Życia. Teraz poluje w lesie na ludzkie ofiary dla drzewa — zabrał ciało leśniczego Zenona K."
	},
	{
		"id": "basia",
		"title": "BASIA (potwór wyższy)",
		"body": "Dawniej zwykła kobieta; przeżyła wypadek pod traktorem. Po pochłonięciu przez Drzewo Życia stała się potworem wyższym, związanym z jego korzeniami."
	},
	{
		"id": "pochloniecie",
		"title": "POCHŁONIĘCIE",
		"body": "Drzewo Życia pochłania Basię i Bezimiennego — oboje zmieniają się w potwory. Po tym drzewo zaczyna tworzyć kolejne dzieci."
	},
	{
		"id": "roj",
		"title": "RÓJ (Dzieci Basi)",
		"body": "Setki człekokształtnych dzieci rodzących się z energii Drzewa Życia. Modlą się pod kapliczką, a potem biegną do pnia, aby chłonąć jego moc."
	},
]

var hp := 65.0
var max_hp := 100.0
var player: CharacterBody3D

var _hp_bar: ProgressBar
var _hp_label: Label
var _bimber_hint: Label
var _objective_panel: PanelContainer
var _objective_label: Label
var _prompt_label: Label
var _toast_label: Label
var _toast_timer := 0.0

var _dialogue_panel: PanelContainer
var _speaker_label: Label
var _text_label: Label
var _skip_label: Label
var _lines: Array = []
var _line_idx := -1
var _line_timer := 0.0
var _on_done: Callable
var _dialogue_active := false

var _trunk_top: ColorRect
var _trunk_bottom: ColorRect

var _notebook_panel: PanelContainer
var _notebook_body: RichTextLabel
var _notebook_open := false
var _unlocked_lore: Dictionary = {"mikus": true, "basia": true, "pochloniecie": true, "roj": true}


func _ready() -> void:
	layer = 20
	_build_ui()


func setup(p: CharacterBody3D) -> void:
	player = p
	_update_hp_ui()


func _build_ui() -> void:
	# HP + Bimber (top-left)
	var hp_box := VBoxContainer.new()
	hp_box.position = Vector2(22, 18)
	hp_box.add_theme_constant_override("separation", 4)
	add_child(hp_box)

	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 10)
	hp_box.add_child(hp_row)

	_hp_label = Label.new()
	_hp_label.text = "HP: 65 / 100"
	_hp_label.add_theme_font_size_override("font_size", 17)
	_hp_label.add_theme_color_override("font_color", Color("efe3d4"))
	_hp_label.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.01, 0.92))
	_hp_label.add_theme_constant_override("outline_size", 4)
	hp_row.add_child(_hp_label)

	_bimber_hint = Label.new()
	_bimber_hint.text = ""
	_bimber_hint.add_theme_font_size_override("font_size", 15)
	_bimber_hint.add_theme_color_override("font_color", Color("f4c975"))
	_bimber_hint.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.01, 0.92))
	_bimber_hint.add_theme_constant_override("outline_size", 3)
	hp_row.add_child(_bimber_hint)

	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(220, 14)
	_hp_bar.min_value = 0.0
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_hp_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.08, 0.05, 0.05, 0.85)
	bar_bg.set_corner_radius_all(2)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color("9e2620")
	bar_fill.set_corner_radius_all(2)
	_hp_bar.add_theme_stylebox_override("background", bar_bg)
	_hp_bar.add_theme_stylebox_override("fill", bar_fill)
	hp_box.add_child(_hp_bar)

	# Objective panel (below HP)
	_objective_panel = PanelContainer.new()
	_objective_panel.position = Vector2(22, 66)
	var obj_style := StyleBoxFlat.new()
	obj_style.bg_color = Color(0.05, 0.04, 0.05, 0.72)
	obj_style.border_color = Color("7b2c25")
	obj_style.set_border_width_all(1)
	obj_style.set_border_width(SIDE_LEFT, 3)
	obj_style.content_margin_left = 12
	obj_style.content_margin_right = 14
	obj_style.content_margin_top = 6
	obj_style.content_margin_bottom = 6
	_objective_panel.add_theme_stylebox_override("panel", obj_style)
	_objective_panel.visible = false
	add_child(_objective_panel)

	_objective_label = Label.new()
	_objective_label.add_theme_font_size_override("font_size", 16)
	_objective_label.add_theme_color_override("font_color", Color("f2e7d8"))
	_objective_panel.add_child(_objective_label)

	# Tiny journal hint (top-right)
	var j_hint := Label.new()
	j_hint.text = "[J] Notatnik"
	j_hint.anchor_left = 1.0
	j_hint.anchor_right = 1.0
	j_hint.offset_left = -130
	j_hint.offset_right = -20
	j_hint.offset_top = 18
	j_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	j_hint.add_theme_font_size_override("font_size", 15)
	j_hint.add_theme_color_override("font_color", Color("d2c5b5"))
	j_hint.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.01, 0.9))
	j_hint.add_theme_constant_override("outline_size", 3)
	add_child(j_hint)

	# Toast message (upper center)
	_toast_label = Label.new()
	_toast_label.anchor_left = 0.25
	_toast_label.anchor_right = 0.75
	_toast_label.anchor_top = 0.12
	_toast_label.anchor_bottom = 0.18
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 21)
	_toast_label.add_theme_color_override("font_color", Color("ffd987"))
	_toast_label.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.01, 0.95))
	_toast_label.add_theme_constant_override("outline_size", 5)
	_toast_label.visible = false
	add_child(_toast_label)

	# Interact prompt (center-bottom)
	_prompt_label = Label.new()
	_prompt_label.anchor_left = 0.2
	_prompt_label.anchor_right = 0.8
	_prompt_label.anchor_top = 0.71
	_prompt_label.anchor_bottom = 0.77
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 22)
	_prompt_label.add_theme_color_override("font_color", Color("f7ecd9"))
	_prompt_label.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.01, 0.95))
	_prompt_label.add_theme_constant_override("outline_size", 5)
	_prompt_label.visible = false
	add_child(_prompt_label)

	# Trunk crack bars (Scene 06 — tight peephole slit framing Zenon's corpse)
	_trunk_top = ColorRect.new()
	_trunk_top.color = Color(0.01, 0.01, 0.01, 0.96)
	_trunk_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trunk_top.anchor_left = 0.0
	_trunk_top.anchor_right = 1.0
	_trunk_top.anchor_top = 0.0
	_trunk_top.anchor_bottom = 0.37
	_trunk_top.visible = false
	add_child(_trunk_top)

	_trunk_bottom = ColorRect.new()
	_trunk_bottom.color = Color(0.01, 0.01, 0.01, 0.96)
	_trunk_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trunk_bottom.anchor_left = 0.0
	_trunk_bottom.anchor_right = 1.0
	_trunk_bottom.anchor_top = 0.63
	_trunk_bottom.anchor_bottom = 1.0
	_trunk_bottom.visible = false
	add_child(_trunk_bottom)

	# Dialogue panel (bottom)
	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.anchor_left = 0.12
	_dialogue_panel.anchor_right = 0.88
	_dialogue_panel.anchor_top = 0.78
	_dialogue_panel.anchor_bottom = 0.95
	var dlg_style := StyleBoxFlat.new()
	dlg_style.bg_color = Color(0.04, 0.03, 0.04, 0.84)
	dlg_style.border_color = Color("7b322a")
	dlg_style.set_border_width_all(1)
	dlg_style.set_border_width(SIDE_TOP, 2)
	dlg_style.set_corner_radius_all(4)
	dlg_style.content_margin_left = 20
	dlg_style.content_margin_right = 20
	dlg_style.content_margin_top = 12
	dlg_style.content_margin_bottom = 10
	_dialogue_panel.add_theme_stylebox_override("panel", dlg_style)
	_dialogue_panel.visible = false
	add_child(_dialogue_panel)

	var dlg_vb := VBoxContainer.new()
	dlg_vb.add_theme_constant_override("separation", 4)
	_dialogue_panel.add_child(dlg_vb)

	var head_row := HBoxContainer.new()
	dlg_vb.add_child(head_row)

	_speaker_label = Label.new()
	_speaker_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speaker_label.add_theme_font_size_override("font_size", 19)
	_speaker_label.add_theme_color_override("font_color", Color("f2be7e"))
	head_row.add_child(_speaker_label)

	_skip_label = Label.new()
	_skip_label.text = "[Spacja / E] Dalej   [Esc] Pomiń"
	_skip_label.add_theme_font_size_override("font_size", 13)
	_skip_label.add_theme_color_override("font_color", Color("a99d91"))
	head_row.add_child(_skip_label)

	_text_label = Label.new()
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.add_theme_font_size_override("font_size", 21)
	_text_label.add_theme_color_override("font_color", Color("f2e8dc"))
	dlg_vb.add_child(_text_label)

	# Lore Notebook panel ([J])
	_notebook_panel = PanelContainer.new()
	_notebook_panel.anchor_left = 0.22
	_notebook_panel.anchor_right = 0.78
	_notebook_panel.anchor_top = 0.14
	_notebook_panel.anchor_bottom = 0.86
	var nb_style := StyleBoxFlat.new()
	nb_style.bg_color = Color(0.06, 0.05, 0.05, 0.94)
	nb_style.border_color = Color("8c3f34")
	nb_style.set_border_width_all(2)
	nb_style.set_corner_radius_all(5)
	nb_style.content_margin_left = 24
	nb_style.content_margin_right = 24
	nb_style.content_margin_top = 18
	nb_style.content_margin_bottom = 18
	_notebook_panel.add_theme_stylebox_override("panel", nb_style)
	_notebook_panel.visible = false
	add_child(_notebook_panel)

	var nb_vb := VBoxContainer.new()
	nb_vb.add_theme_constant_override("separation", 10)
	_notebook_panel.add_child(nb_vb)

	var nb_title := Label.new()
	nb_title.text = "NOTATNIK — DRZEWO ŻYCIA (LORE / MITOLOGIA)   [J / Esc zamknij]"
	nb_title.add_theme_font_size_override("font_size", 19)
	nb_title.add_theme_color_override("font_color", Color("f4c986"))
	nb_vb.add_child(nb_title)

	_notebook_body = RichTextLabel.new()
	_notebook_body.bbcode_enabled = true
	_notebook_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_notebook_body.add_theme_font_size_override("normal_font_size", 16)
	nb_vb.add_child(_notebook_body)
	_refresh_notebook()


func set_hp(val: float) -> void:
	hp = clampf(val, 0.0, max_hp)
	_update_hp_ui()


func heal(amount: float) -> void:
	set_hp(hp + amount)


func _update_hp_ui() -> void:
	if is_instance_valid(_hp_bar):
		_hp_bar.value = hp
	if is_instance_valid(_hp_label):
		_hp_label.text = "HP: %d / %d" % [int(round(hp)), int(round(max_hp))]
	if is_instance_valid(_bimber_hint):
		var has_bimber := is_instance_valid(player) and (player.get("inventory") as Array).has("Bimber")
		_bimber_hint.text = "[H] Bimber" if (has_bimber and hp < max_hp) else ("Bimber w torbie" if has_bimber else "")


func set_objective(text: String) -> void:
	if is_instance_valid(_objective_label):
		_objective_label.text = text
	if is_instance_valid(_objective_panel):
		_objective_panel.visible = text != ""


func set_prompt(text: String) -> void:
	if is_instance_valid(_prompt_label):
		_prompt_label.text = text
		_prompt_label.visible = text != "" and not _dialogue_active and not _notebook_open


func show_toast(text: String, duration := 3.2) -> void:
	if is_instance_valid(_toast_label):
		_toast_label.text = text
		_toast_label.visible = true
	_toast_timer = duration


func set_trunk_view(enabled: bool) -> void:
	if is_instance_valid(_trunk_top):
		_trunk_top.visible = enabled
	if is_instance_valid(_trunk_bottom):
		_trunk_bottom.visible = enabled


func unlock_lore(id: String) -> void:
	_unlocked_lore[id] = true
	_refresh_notebook()


func _refresh_notebook() -> void:
	if not is_instance_valid(_notebook_body):
		return
	var txt := ""
	for entry in LORE_ENTRIES:
		var eid: String = entry["id"]
		if _unlocked_lore.get(eid, false):
			txt += "[color=#f2be7e][b]%s[/b][/color]\n%s\n\n" % [entry["title"], entry["body"]]
		else:
			txt += "[color=#776e66][b]??? (nieodkryte)[/b][/color]\n\n"
	_notebook_body.text = txt


func is_dialogue_active() -> bool:
	return _dialogue_active


func play_dialogue(lines: Array, on_done := Callable()) -> void:
	_lines = lines
	_line_idx = 0
	_line_timer = 0.0
	_on_done = on_done
	_dialogue_active = not lines.is_empty()
	if not _dialogue_active:
		if _on_done.is_valid():
			_on_done.call()
		return
	_dialogue_panel.visible = true
	_prompt_label.visible = false
	_show_current_line()


func _show_current_line() -> void:
	if _line_idx < 0 or _line_idx >= _lines.size():
		_finish_dialogue()
		return
	var item: Dictionary = _lines[_line_idx]
	_speaker_label.text = str(item.get("speaker", ""))
	_text_label.text = str(item.get("text", ""))
	_line_timer = maxf(2.2, float(item.get("duration", 4.5)))
	var cb = item.get("on_show")
	if cb is Callable and (cb as Callable).is_valid():
		(cb as Callable).call()


func _finish_dialogue() -> void:
	_dialogue_active = false
	_dialogue_panel.visible = false
	_lines = []
	_line_idx = -1
	var cb := _on_done
	_on_done = Callable()
	if cb.is_valid():
		cb.call()


func _process(delta: float) -> void:
	_update_hp_ui()
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and is_instance_valid(_toast_label):
			_toast_label.visible = false
	if _dialogue_active and not get_tree().paused:
		_line_timer -= delta
		if _line_timer <= 0.0:
			_line_idx += 1
			_show_current_line()


func _input(event: InputEvent) -> void:
	if get_tree().paused or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var code: int = event.keycode
	if _dialogue_active:
		if code == KEY_SPACE or code == KEY_E or code == KEY_ENTER or code == KEY_KP_ENTER:
			get_viewport().set_input_as_handled()
			_line_idx += 1
			_show_current_line()
		elif code == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_finish_dialogue()
		return
	if code == KEY_J:
		get_viewport().set_input_as_handled()
		_notebook_open = not _notebook_open
		_notebook_panel.visible = _notebook_open
		if _notebook_open:
			_refresh_notebook()
			_prompt_label.visible = false
		return
	if _notebook_open and code == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_notebook_open = false
		_notebook_panel.visible = false
		return
	if code == KEY_H and is_instance_valid(player):
		var inv: Array = player.get("inventory")
		if inv.has("Bimber") and hp < max_hp:
			get_viewport().set_input_as_handled()
			heal(40.0)
			show_toast("Wypiłeś łyk bimbru (+40 HP)", 3.0)
