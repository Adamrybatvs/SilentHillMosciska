extends CanvasLayer

signal chosen(instrument: String)
signal dismissed

const SONGS := [
	["Śpiewka na Drzewo Życia", "gitara"],
	["Oberek weselny", "akordeon"],
	["Mazurek", "skrzypce"],
	["Tango", "trabka"],
]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.018, 0.02, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("202522")
	style.border_color = Color("73604b")
	style.set_border_width_all(2)
	style.set_corner_radius_all(7)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 340
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var title := Label.new()
	title.text = "Koncert życzeń Henasa"
	title.add_theme_font_size_override("font_size", 25)
	column.add_child(title)
	var hint := Label.new()
	hint.text = "Wybierz utwór do zagrania."
	hint.modulate = Color("c2b9a7")
	column.add_child(hint)
	var first: Button
	for song: Array in SONGS:
		var button := Button.new()
		button.text = song[0]
		button.custom_minimum_size.y = 42
		button.pressed.connect(func(): chosen.emit(str(song[1])))
		column.add_child(button)
		if first == null:
			first = button
	var back := Button.new()
	back.text = "Wróć"
	back.pressed.connect(func(): dismissed.emit())
	column.add_child(back)
	first.grab_focus()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		dismissed.emit()
