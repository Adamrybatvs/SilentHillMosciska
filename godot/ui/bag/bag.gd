## The player's bag: the plastic one Halinka packs his errands into. Tab spills it on a checked oilcloth;
## the game stands still meanwhile. Arrows, WASD or the mouse wheel choose a thing, E or a click tries to use
## it, Tab or Esc packs up. It shows whatever is in player.inventory: scripts go on adding and removing names
## there, and every change is announced on the right-hand side of the screen. The same name twice lies on the
## cloth once, with its number.
## Models and words: story/items.gd and items.json. A thing that does something has a Callable in `actions`
## under its name (the bag closes first), and if it does not always work, one in `conditions` that says whether
## it does now. The others only make him talk to himself.
## The cloth lies in a world of its own, so fog, night and the lamps of the village do not reach it.
## Pictures and the rustle are made by make_bag.py.
extends CanvasLayer

const Things = preload("res://story/items.gd")
const COLUMNS := 4
const PAGE := 8                                       # things on the cloth at once
const SLOT := Vector2(0.185, 0.17)
const FIRST := Vector3(-0.13, 0, -0.10)
const BAG_AT := Vector3(-0.375, 0.001, -0.02)
const GOLD := Color(0.85, 0.72, 0.42)
const ASLEEP := Vector2i(64, 64)                       # size of the closed picture; at 1440p it held 380 MB
const TOAST := 5.0                                    # seconds a change stays on the screen
const NOTHING_YET := "W kieszeni stówa, której nikt nie rozmieni. Reklamówkę dają w sklepie."
const EMPTY := "Pusto. Został paragon i zapach kiełbasy."

var player: Node
var actions := {}                                     # name of a thing -> Callable
var conditions := {}                                  # name of a thing -> Callable that returns a bool
var selected := 0
var names: Array[String] = []                         # different things, in the order they came
var holders: Array[Node3D] = []                       # those on the cloth now, from `first` on
var first := 0
var seen: Array[String] = []                          # the inventory as last announced
var owned := false                                    # he has been given the bag
var t := 0.0
var view := SubViewport.new()
var frame := SubViewportContainer.new()
var sheet: MeshInstance3D                             # the bag itself
var ui := Control.new()
var name_label := Label.new()
var text_label := Label.new()
var hint_label := Label.new()
var toast_ui := Control.new()
var toast := Label.new()
var toast_left := 0.0
var rustle := AudioStreamPlayer.new()


func _ready() -> void:
	name = "Bag"
	player = get_parent()
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 11
	_build_table()
	_build_words()
	rustle.stream = preload("res://ui/bag/szelest.wav")
	rustle.bus = &"SFX"
	add_child(rustle)
	hide()
	get_viewport().size_changed.connect(_fit)
	_fit()
	_warm_up()


## Draws every thing once while the village loads; drawn for the first time in play they cost 0.1 s.
func _warm_up() -> void:
	var all := Node3D.new()
	view.add_child(all)
	for thing in Things.texts:
		all.add_child(Things.model(Things.texts[thing]["model"]))
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	for i in 3:
		await get_tree().process_frame
	all.queue_free()


func _allowed() -> bool:
	return not get_tree().paused and player.stunned <= 0.0 and player.is_processing_unhandled_input() \
			and get_tree().get_nodes_in_group("modal").is_empty()


func open() -> void:
	if visible or not _allowed():
		return
	add_to_group("modal")                             # Esc belongs to the bag, not to the menu
	get_tree().paused = true
	selected = 0
	_spill()
	show()
	_fit()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_rustle(1.0)


func close() -> void:
	if not visible:
		return
	hide()
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.size = ASLEEP
	remove_from_group("modal")
	get_tree().paused = false
	_rustle(1.25)


func use() -> void:
	if names.is_empty():
		return
	var thing := names[selected]
	if actions.has(thing) and (not conditions.has(thing) or conditions[thing].call()):
		close()
		actions[thing].call()
	else:
		text_label.text = Things.texts.get(thing, {}).get("use", "Na razie się nie przyda.")
		_rustle(1.5)


func choose(index: int) -> void:
	if names.is_empty():
		return
	selected = posmod(index, names.size())
	@warning_ignore("integer_division")
	if selected / PAGE * PAGE != first:
		_lay_out()
	_describe()


func _input(e: InputEvent) -> void:
	var key := e as InputEventKey
	var code := KEY_NONE
	if key and key.pressed and not key.echo:
		code = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	if not visible:
		if code == KEY_TAB and not key.alt_pressed and _allowed():
			get_viewport().set_input_as_handled()
			open()
		return
	if key and key.keycode == KEY_F11:
		return
	get_viewport().set_input_as_handled()
	var click := e as InputEventMouseButton
	if click and click.pressed:
		match click.button_index:
			MOUSE_BUTTON_WHEEL_UP: choose(selected - 1)
			MOUSE_BUTTON_WHEEL_DOWN: choose(selected + 1)
			MOUSE_BUTTON_LEFT: use()
	match code:
		KEY_TAB, KEY_ESCAPE: close()
		KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: use()
		KEY_LEFT, KEY_A: choose(selected - 1)
		KEY_RIGHT, KEY_D: choose(selected + 1)
		KEY_UP, KEY_W:
			if selected >= COLUMNS: choose(selected - COLUMNS)
		KEY_DOWN, KEY_S:
			if selected + COLUMNS < names.size(): choose(selected + COLUMNS)


func _process(dt: float) -> void:
	if player.inventory != seen:
		_announce()
	if visible:
		t += dt
		for i in holders.size():
			_pose(holders[i], first + i == selected, 1.0 - exp(-10.0 * dt))
	toast_ui.visible = toast_left > 0.0 and get_tree().get_nodes_in_group("modal").is_empty()
	if toast_ui.visible:
		toast_left -= dt
		toast.modulate.a = clampf(toast_left / 0.8, 0.0, 1.0)


## The chosen thing rises towards his eyes and turns from side to side; the others lie where they fell.
func _pose(holder: Node3D, up: bool, share: float) -> void:
	var rest: Vector3 = holder.get_meta("rest")
	var yaw: float = holder.get_meta("yaw")
	holder.position = holder.position.lerp(rest + (Vector3(0, 0.10, 0.045) if up else Vector3.ZERO), share)
	holder.rotation.x = lerpf(holder.rotation.x, 0.5 if up else 0.0, share)
	holder.rotation.y = lerpf(holder.rotation.y, sin(t * 1.3) * 0.35 if up else yaw, share)


# ---------------------------------------------------------------- what is in it
func _announce() -> void:
	var gone: Array[String] = seen.duplicate()
	var come: Array[String] = []
	for thing: String in player.inventory:
		if thing in gone:
			gone.erase(thing)
		else:
			come.append(thing)
	seen = player.inventory.duplicate()
	owned = owned or not seen.is_empty()
	var lines := PackedStringArray()
	for change: Array in [["+  ", come], ["–  ", gone]]:
		var told: Array[String] = []
		for thing: String in change[1]:
			if thing not in told:
				told.append(thing)
				lines.append(change[0] + _counted(thing, change[1].count(thing)))
	lines.append("[Tab]  Reklamówka")
	toast.text = "\n".join(lines)
	toast_left = TOAST


func _spill() -> void:
	names.clear()
	for thing: String in player.inventory:
		if thing not in names:
			names.append(thing)
	sheet.visible = owned
	_lay_out()
	_describe()


func _lay_out() -> void:
	for holder in holders:
		holder.queue_free()
	holders.clear()
	@warning_ignore("integer_division")
	first = selected / PAGE * PAGE
	for i in range(first, mini(first + PAGE, names.size())):
		var model := Things.model(Things.texts.get(names[i], {}).get("model", ""))
		var holder := Node3D.new()
		holder.add_child(model)
		view.add_child(holder)
		var bounds := _bounds(model)
		model.position = -bounds.get_center()
		@warning_ignore("integer_division")
		var row := (i - first) / COLUMNS
		var rest := FIRST + Vector3((i % COLUMNS) * SLOT.x, bounds.size.y / 2.0, row * SLOT.y)
		holder.set_meta("rest", rest)
		holder.set_meta("yaw", 0.28 * sin(names[i].hash() % 97))
		_pose(holder, i == selected, 1.0)
		holders.append(holder)


func _bounds(model: Node3D) -> AABB:
	var all := AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var at := mesh.transform
		var up := mesh.get_parent() as Node3D
		while up != model:
			at = up.transform * at
			up = up.get_parent() as Node3D
		var box := at * mesh.mesh.get_aabb()
		all = box if all.size == Vector3.ZERO else all.merge(box)
	return all


func _describe() -> void:
	if names.is_empty():
		name_label.text = "Reklamówka" if owned else "Kieszenie"
		text_label.text = EMPTY if owned else NOTHING_YET
		hint_label.text = "[Tab]  Schowaj"
		return
	var thing := names[selected]
	name_label.text = _counted(thing, player.inventory.count(thing))
	text_label.text = Things.texts.get(thing, {}).get("text", "Nie wiem, co to, ale szkoda wyrzucić.")
	hint_label.text = "[E]  Użyj      [←] [→]  Wybierz      [Tab]  Schowaj"


func _counted(thing: String, count: int) -> String:
	return thing + ("   ×%d" % count if count > 1 else "")


func _rustle(pitch: float) -> void:
	rustle.pitch_scale = pitch * randf_range(0.94, 1.06)
	rustle.play()


# ---------------------------------------------------------------- the table
func _build_table() -> void:
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	view.size = ASLEEP
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.positional_shadow_atlas_size = 4096
	view.set_positional_shadow_atlas_quadrant_subdiv(0, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1)
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	frame.add_child(view)

	var camera := Camera3D.new()
	camera.fov = 32.0
	view.add_child(camera)
	camera.look_at_from_position(Vector3(0, 0.80, 0.74), Vector3(0, 0, 0.075))
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d6cdc0")
	env.ambient_light_energy = 0.26
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.sky = Sky.new()
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = env
	view.add_child(world)
	var lamp := SpotLight3D.new()                     # the kitchen lamp, above the table and to the left
	lamp.light_color = Color("ffdcae")
	lamp.light_energy = 1.7
	lamp.light_size = 0.05
	lamp.spot_range = 3.0
	lamp.spot_angle = 42.0
	lamp.spot_angle_attenuation = 0.8
	lamp.shadow_enabled = true
	lamp.shadow_bias = 0.01
	lamp.shadow_normal_bias = 0.3
	view.add_child(lamp)
	lamp.look_at_from_position(Vector3(-0.42, 1.15, -0.25), Vector3(0.0, 0, 0.03))

	var cloth := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.7, 1.133)
	cloth.mesh = plane
	var oilcloth := StandardMaterial3D.new()
	oilcloth.albedo_texture = preload("res://ui/bag/cerata.png")
	oilcloth.roughness = 0.46
	oilcloth.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	cloth.material_override = oilcloth
	view.add_child(cloth)

	sheet = MeshInstance3D.new()
	var foil := PlaneMesh.new()
	foil.size = Vector2(0.30, 0.45)
	foil.subdivide_width = 63
	foil.subdivide_depth = 95
	sheet.mesh = foil
	var plastic := ShaderMaterial.new()
	plastic.shader = preload("res://ui/bag/bag.gdshader")
	plastic.set_shader_parameter("print_map", preload("res://ui/bag/reklamowka.png"))
	plastic.set_shader_parameter("normal_map", preload("res://ui/bag/reklamowka_n.png"))
	plastic.set_shader_parameter("height_map", preload("res://ui/bag/reklamowka_h.png"))
	sheet.material_override = plastic
	sheet.position = BAG_AT
	sheet.rotation.y = 0.05
	view.add_child(sheet)


func _build_words() -> void:
	add_child(ui)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	panel.anchor_left = 0.15
	panel.anchor_right = 0.85
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_bottom = -28
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var style := StyleBoxFlat.new()                   # the look of the dialogue window
	style.bg_color = Color(0.02, 0.02, 0.02, 0.86)
	style.border_color = Color(1, 1, 1, 0.22)
	style.set_border_width_all(1)
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", style)
	ui.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	name_label.add_theme_font_size_override("font_size", 24)
	name_label.add_theme_color_override("font_color", GOLD)
	box.add_child(name_label)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size.y = 62
	text_label.add_theme_font_size_override("font_size", 22)
	text_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.92))
	box.add_child(text_label)
	hint_label.add_theme_font_size_override("font_size", 16)
	hint_label.add_theme_color_override("font_color", Color(0.66, 0.66, 0.62))
	box.add_child(hint_label)

	var corner := CanvasLayer.new()                   # seen while the bag is closed
	corner.layer = 5
	add_child(corner)
	corner.add_child(toast_ui)
	toast_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_ui.hide()
	toast.anchor_left = 1.0
	toast.anchor_right = 1.0
	toast.anchor_top = 0.6
	toast.anchor_bottom = 0.6
	toast.offset_right = -24
	toast.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	toast.add_theme_font_size_override("font_size", 19)
	toast.add_theme_color_override("font_color", Color("fff0cb"))
	toast.add_theme_constant_override("outline_size", 5)
	toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	toast_ui.add_child(toast)


## Words keep their share of the screen: drawn for 900 lines, enlarged for more.
func _fit() -> void:
	var screen := get_viewport().get_visible_rect().size
	var k := screen.y / 900.0
	if visible:
		view.size = screen
	for root: Control in [ui, toast_ui]:
		root.scale = Vector2.ONE * k
		root.size = screen / k
