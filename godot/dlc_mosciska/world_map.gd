## Live 3D bird's-eye world map camera for Silent Hill: Mościska & Las DLC.
## Press [M] to toggle a true top-down orthographic camera over the real 3D game world.
## While open: [Scroll / +/-] zoom, [WASD / arrows] pan, [R] center on player, [M / Esc] close.
extends CanvasLayer

const MIN_SIZE := 120.0
const MAX_SIZE := 3200.0
const DEFAULT_SIZE := 920.0
const CAM_HEIGHT := 750.0
const FOG_FIELD_BOUNDS := Rect2(-335.0, -485.0, 2375.0, 730.0)
const FOG_FIELD_SIZE := Vector2i(1024, 320)

var main_road_points: PackedVector2Array = PackedVector2Array()
var trail_points: PackedVector2Array = PackedVector2Array()
var lodge_pos := Vector2(465.0, 10.5)
var crash_pos := Vector2(674.2, -67.3)
var tree_of_life_pos := Vector2(1110.0, -108.0)
var tree_positions: Array[Vector3] = []
var barrier_edge := PackedVector2Array()
var bound_max_x := 1888.0
var bound_min_z := -418.0
var bound_max_z := 170.0

var is_open := false
var _map_cam: Camera3D
var _map_view: SubViewport
var _map_texture: TextureRect
var _fog_material: ShaderMaterial
var _fog_field: ImageTexture
var _prev_cam: Camera3D
var _target_xz := Vector2(820.0, -110.0)
var _ortho_size := DEFAULT_SIZE
var _prev_mouse_mode := Input.MOUSE_MODE_CAPTURED
var _hidden_fog_nodes: Array[Node3D] = []
var _fog_prev_visible: Array[bool] = []

var _panel: Control
var _overlay: Control
var _hint: Label
var _coords_lbl: Label
var _player_ref: Node3D = null


func setup(
	road_pts: PackedVector2Array,
	trail_pts: PackedVector2Array,
	lodge: Vector2,
	crash: Vector2,
	tree_life: Vector2,
	max_x: float,
	min_z: float,
	max_z: float
) -> void:
	main_road_points = road_pts
	trail_points = trail_pts
	lodge_pos = lodge
	crash_pos = crash
	tree_of_life_pos = tree_life
	bound_max_x = max_x
	bound_min_z = min_z
	bound_max_z = max_z


func set_tree_positions(placements: Array[Dictionary]) -> void:
	tree_positions.clear()
	for item in placements:
		var point: Vector2 = item.point
		tree_positions.append(Vector3(point.x, 5.0 * float(item.scale), point.y))


func set_barrier(edge: PackedVector2Array) -> void:
	barrier_edge = edge


func _ready() -> void:
	name = "MapaSwiata"
	layer = 18

	# Render the live world separately so the map never replaces the player's camera.
	_map_view = SubViewport.new()
	_map_view.name = "MapaWidok3D"
	_map_view.world_3d = get_viewport().find_world_3d()
	_map_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_map_view.size = Vector2i(1280, 720)
	add_child(_map_view)
	_map_cam = Camera3D.new()
	_map_cam.name = "MapaCamera"
	_map_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_map_cam.size = _ortho_size
	_map_cam.near = 1.0
	_map_cam.far = 2400.0
	_map_cam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_map_cam.position = Vector3(_target_xz.x, CAM_HEIGHT, _target_xz.y)
	var map_env := Environment.new()
	map_env.background_mode = Environment.BG_COLOR
	map_env.background_color = Color(0.20, 0.24, 0.20)
	map_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	map_env.ambient_light_color = Color(0.80, 0.84, 0.77)
	map_env.ambient_light_energy = 0.8
	map_env.fog_enabled = false
	map_env.volumetric_fog_enabled = false
	_map_cam.environment = map_env
	_map_cam.set_cull_mask_value(20, false)
	_map_view.add_child(_map_cam)
	_map_cam.make_current()

	# Subtle HUD hint below the keybind bar during gameplay.
	_hint = Label.new()
	_hint.text = "M — mapa (lot ptaka)"
	_hint.add_theme_font_size_override("font_size", 17)
	_hint.add_theme_color_override("font_color", Color(0.92, 0.90, 0.84, 0.88))
	_hint.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_hint.position = Vector2(16.0, 42.0)
	add_child(_hint)

	# Fullscreen transparent overlay carrying live-projected landmark markers & controls bar.
	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	add_child(_panel)
	_map_texture = TextureRect.new()
	_map_texture.texture = _map_view.get_texture()
	_map_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_texture.stretch_mode = TextureRect.STRETCH_SCALE
	_map_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_texture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(_map_texture)

	var top_strip := ColorRect.new()
	top_strip.color = Color(0.04, 0.05, 0.04, 0.72)
	top_strip.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_strip.offset_bottom = 48.0
	top_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(top_strip)

	var title := Label.new()
	title.text = "MAPA ŚWIATA  —  WIDOK Z LOTU PTAKA"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.94, 0.90, 0.76))
	title.position = Vector2(20.0, 11.0)
	_panel.add_child(title)

	var compass := Label.new()
	compass.text = "N ↑"
	compass.add_theme_font_size_override("font_size", 19)
	compass.add_theme_color_override("font_color", Color(0.90, 0.86, 0.70))
	compass.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	compass.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	compass.offset_left = -90.0
	compass.offset_right = -20.0
	compass.offset_top = 11.0
	_panel.add_child(compass)

	var barrier_legend := Label.new()
	barrier_legend.text = "Gęsta mgła"
	barrier_legend.add_theme_font_size_override("font_size", 16)
	barrier_legend.add_theme_color_override("font_color", Color(0.79, 0.81, 0.81))
	barrier_legend.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	barrier_legend.offset_left = -260.0
	barrier_legend.offset_right = -100.0
	barrier_legend.offset_top = 13.0
	_panel.add_child(barrier_legend)

	var bot_strip := ColorRect.new()
	bot_strip.color = Color(0.04, 0.05, 0.04, 0.74)
	bot_strip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_strip.offset_top = -42.0
	bot_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(bot_strip)

	_coords_lbl = Label.new()
	_coords_lbl.add_theme_font_size_override("font_size", 15)
	_coords_lbl.add_theme_color_override("font_color", Color(0.90, 0.86, 0.74))
	_coords_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coords_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_coords_lbl.offset_top = -32.0
	_coords_lbl.offset_bottom = -8.0
	_panel.add_child(_coords_lbl)

	_overlay = _MapMarkerOverlay.new()
	(_overlay as _MapMarkerOverlay).owner_map = self
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_overlay)
	_panel.move_child(_overlay, 1)
	_create_map_fog()


func _create_map_fog() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform sampler2D distance_field : filter_linear, repeat_disable;
uniform vec2 field_origin;
uniform vec2 field_size;
uniform vec2 view_origin;
uniform vec2 view_span;
float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise21(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0)), f.x), f.y);
}
float clouds(vec2 p) {
	float n = noise21(p) * 0.52;
	p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 7.1;
	n += noise21(p) * 0.26;
	p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 3.4;
	n += noise21(p) * 0.14;
	n += noise21(p * 2.07 + 13.0) * 0.08;
	return n;
}
void fragment() {
	vec2 world = view_origin + UV * view_span;
	vec2 field_uv = (world - field_origin) / field_size;
	float d = -70.0;
	if (all(greaterThanEqual(field_uv, vec2(0.0))) && all(lessThanEqual(field_uv, vec2(1.0)))) {
		d = (texture(distance_field, field_uv).r * 2.0 - 1.0) * 70.0;
	}
	vec2 drift = vec2(TIME * 0.018, TIME * 0.009);
	float cloud = clouds(world * 0.022 + drift);
	float detail = noise21(world * 0.061 - drift * 0.7);
	float billow = cloud * 0.82 + detail * 0.18;
	float visible = smoothstep(7.0 + billow * 12.0, 30.0 + billow * 22.0, d);
	vec3 shade = mix(vec3(0.39, 0.41, 0.42), vec3(0.76, 0.77, 0.77), smoothstep(0.12, 0.88, billow));
	COLOR = vec4(shade, 1.0 - visible);
}
"""
	_fog_material = ShaderMaterial.new()
	_fog_material.shader = shader
	_fog_material.set_shader_parameter("field_origin", FOG_FIELD_BOUNDS.position)
	_fog_material.set_shader_parameter("field_size", FOG_FIELD_BOUNDS.size)
	var fog := ColorRect.new()
	fog.name = "Mgła mapy"
	fog.material = _fog_material
	fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fog.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(fog)
	# Fog covers markers outside the boundary, and stays below the controls.
	_panel.move_child(fog, 2)


func _ensure_fog_field() -> void:
	if _fog_field != null or barrier_edge.size() < 3:
		return
	var w := FOG_FIELD_SIZE.x
	var h := FOG_FIELD_SIZE.y
	var inside := PackedByteArray()
	inside.resize(w * h)
	# Rasterize the polygon one scanline at a time.
	for y in h:
		var z := FOG_FIELD_BOUNDS.position.y + (float(y) + 0.5) * FOG_FIELD_BOUNDS.size.y / float(h)
		var crossings: Array[float] = []
		for i in barrier_edge.size():
			var a := barrier_edge[i]
			var b := barrier_edge[(i + 1) % barrier_edge.size()]
			if (a.y > z) != (b.y > z):
				crossings.append(a.x + (z - a.y) * (b.x - a.x) / (b.y - a.y))
		crossings.sort()
		for i in range(0, crossings.size() - 1, 2):
			var x0 := clampi(ceili((crossings[i] - FOG_FIELD_BOUNDS.position.x) * float(w) / FOG_FIELD_BOUNDS.size.x - 0.5), 0, w)
			var x1 := clampi(floori((crossings[i + 1] - FOG_FIELD_BOUNDS.position.x) * float(w) / FOG_FIELD_BOUNDS.size.x - 0.5), 0, w - 1)
			for x in range(x0, x1 + 1):
				inside[y * w + x] = 1
	# Two distance passes give a continuous soft edge around the same collision polygon.
	var dist := PackedFloat32Array()
	dist.resize(w * h)
	dist.fill(1000.0)
	for y in h:
		for x in w:
			var k := y * w + x
			if (x > 0 and inside[k] != inside[k - 1]) or (y > 0 and inside[k] != inside[k - w]):
				dist[k] = 0.0
	for y in h:
		for x in w:
			var k := y * w + x
			if x > 0:
				dist[k] = minf(dist[k], dist[k - 1] + 1.0)
			if y > 0:
				dist[k] = minf(dist[k], dist[k - w] + 1.0)
				if x > 0:
					dist[k] = minf(dist[k], dist[k - w - 1] + 1.4142)
				if x < w - 1:
					dist[k] = minf(dist[k], dist[k - w + 1] + 1.4142)
	for y in range(h - 1, -1, -1):
		for x in range(w - 1, -1, -1):
			var k := y * w + x
			if x < w - 1:
				dist[k] = minf(dist[k], dist[k + 1] + 1.0)
			if y < h - 1:
				dist[k] = minf(dist[k], dist[k + w] + 1.0)
				if x > 0:
					dist[k] = minf(dist[k], dist[k + w - 1] + 1.4142)
				if x < w - 1:
					dist[k] = minf(dist[k], dist[k + w + 1] + 1.4142)
	var data := PackedByteArray()
	data.resize(w * h)
	var cell_m := FOG_FIELD_BOUNDS.size.x / float(w)
	for k in data.size():
		var signed_dist := minf(70.0, dist[k] * cell_m) * (1.0 if inside[k] == 1 else -1.0)
		data[k] = roundi(clampf(0.5 + signed_dist / 140.0, 0.0, 1.0) * 255.0)
	var image := Image.create_from_data(w, h, false, Image.FORMAT_R8, data)
	_fog_field = ImageTexture.create_from_image(image)
	_fog_material.set_shader_parameter("distance_field", _fog_field)


func _update_map_fog_projection() -> void:
	if _fog_material == null or _map_cam == null or not _map_cam.is_inside_tree():
		return
	var corner_a := _map_cam.project_ray_origin(Vector2.ZERO)
	var corner_b := _map_cam.project_ray_origin(Vector2(_map_view.size))
	_fog_material.set_shader_parameter("view_origin", Vector2(corner_a.x, corner_a.z))
	_fog_material.set_shader_parameter("view_span", Vector2(corner_b.x - corner_a.x, corner_b.z - corner_a.z))


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var code: int = event.keycode
		if code == KEY_M:
			set_open(not is_open)
			get_viewport().set_input_as_handled()
		elif is_open and code == KEY_ESCAPE:
			set_open(false)
			get_viewport().set_input_as_handled()
		elif is_open and code == KEY_R:
			var p := _get_player()
			if p != null:
				_target_xz = Vector2(p.global_position.x, p.global_position.z)
				_ortho_size = 380.0
				_apply_cam()
			get_viewport().set_input_as_handled()
		elif is_open and (code == KEY_EQUAL or code == KEY_KP_ADD):
			_zoom(0.82)
			get_viewport().set_input_as_handled()
		elif is_open and (code == KEY_MINUS or code == KEY_KP_SUBTRACT):
			_zoom(1.22)
			get_viewport().set_input_as_handled()
	elif is_open and event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(0.85)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(1.18)
			get_viewport().set_input_as_handled()


func _zoom(factor: float) -> void:
	_ortho_size = clampf(_ortho_size * factor, MIN_SIZE, MAX_SIZE)
	_apply_cam()


func _apply_cam() -> void:
	if _map_cam == null:
		return
	_target_xz.x = clampf(_target_xz.x, -300.0, bound_max_x + 30.0)
	_target_xz.y = clampf(_target_xz.y, -440.0, 190.0)
	_map_cam.size = _ortho_size
	_map_cam.position = Vector3(_target_xz.x, CAM_HEIGHT, _target_xz.y)
	_update_map_fog_projection()


func _resize_map_view() -> void:
	if _map_view == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	_map_view.size = Vector2i(maxi(2, roundi(viewport_size.x)), maxi(2, roundi(viewport_size.y)))
	_update_map_fog_projection()


func _fit_world() -> void:
	var left := -275.0
	var right := bound_max_x + 30.0
	var top := bound_min_z - 20.0
	var bottom := bound_max_z + 20.0
	_target_xz = Vector2((left + right) * 0.5, (top + bottom) * 0.5)
	var aspect := float(_map_view.size.x) / float(_map_view.size.y)
	# Orthographic size is the visible height with KEEP_HEIGHT.
	_ortho_size = clampf(maxf(bottom - top, (right - left) / aspect) * 1.06, MIN_SIZE, MAX_SIZE)
	_apply_cam()


func _set_fog_blanket_hidden(hide_it: bool) -> void:
	var forest := get_parent()
	if forest == null:
		return
	if hide_it:
		_hidden_fog_nodes.clear()
		_fog_prev_visible.clear()
		for child in forest.get_children():
			var nm := String(child.name)
			if child is Node3D and (nm.begins_with("Mgła |") or nm.begins_with("Granica mgły") or nm.begins_with("Ściana mgły")):
				var n3 := child as Node3D
				_hidden_fog_nodes.append(n3)
				_fog_prev_visible.append(n3.visible)
				n3.visible = false
	else:
		for i in _hidden_fog_nodes.size():
			var n3 := _hidden_fog_nodes[i]
			if is_instance_valid(n3):
				n3.visible = _fog_prev_visible[i]
		_hidden_fog_nodes.clear()
		_fog_prev_visible.clear()


func set_open(open_state: bool) -> void:
	if open_state == is_open:
		return
	is_open = open_state
	var p := _get_player()
	if is_open:
		_resize_map_view()
		_ensure_fog_field()
		if DisplayServer.get_name() != "headless":
			_prev_mouse_mode = Input.mouse_mode
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if p != null:
			p.set_physics_process(false)
			p.set_process_input(false)
		_fit_world()
		_map_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		if _panel != null:
			_panel.visible = true
		if _hint != null:
			_hint.visible = false
	else:
		_map_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if _panel != null:
			_panel.visible = false
		if _hint != null:
			_hint.visible = true
		if p != null:
			p.set_physics_process(true)
			p.set_process_input(true)
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = _prev_mouse_mode


func _process(delta: float) -> void:
	if not is_open:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if Vector2(_map_view.size) != viewport_size:
		_resize_map_view()
	var pan_speed: float = _ortho_size * 0.72 * delta
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1.0
	if dir != Vector2.ZERO:
		_target_xz += dir.normalized() * pan_speed
		_apply_cam()

	var p := _get_player()
	if _coords_lbl != null:
		if p != null:
			_coords_lbl.text = "[WASD] przesuń   |   [Scroll / +/-] zoom   |   [R] na gracza   |   [M / Esc] zamknij   |   Gracz: X=%.0f  Z=%.0f" % [p.global_position.x, p.global_position.z]
		else:
			_coords_lbl.text = "[WASD] przesuń   |   [Scroll / +/-] zoom   |   [M / Esc] zamknij"
	if _overlay != null:
		_overlay.queue_redraw()


func _get_player() -> Node3D:
	if _player_ref != null and is_instance_valid(_player_ref):
		return _player_ref
	var n := get_parent()
	while n != null:
		var found := n.get_node_or_null("Player") as Node3D
		if found != null:
			_player_ref = found
			return _player_ref
		n = n.get_parent()
	return null


class _MapMarkerOverlay extends Control:
	var owner_map: CanvasLayer

	func _draw() -> void:
		if owner_map == null:
			return
		var cam: Camera3D = owner_map.get("_map_cam") as Camera3D
		if cam == null or not cam.is_inside_tree():
			return
		var vp := get_viewport_rect().size
		var font := ThemeDB.fallback_font

		# Crown symbols follow the actual tree placements, even beyond the game's distance culling.
		var trees: Array = owner_map.get("tree_positions")
		var world_height: float = owner_map.get("_ortho_size")
		var pixels_per_meter := vp.y / maxf(world_height, 1.0)
		for tree in trees:
			var crown: Vector3 = tree
			var sp := cam.unproject_position(Vector3(crown.x, 0.0, crown.z))
			var radius := maxf(1.7, crown.y * pixels_per_meter)
			if sp.x < -radius or sp.y < 48.0 + radius or sp.x > vp.x + radius or sp.y > vp.y - 42.0 - radius:
				continue
			draw_circle(sp + Vector2(radius * 0.22, radius * 0.28), radius, Color(0.08, 0.15, 0.10, 0.48))
			draw_circle(sp, radius * 0.90, Color(0.19, 0.34, 0.20, 0.90))
			draw_circle(sp - Vector2(radius * 0.22, radius * 0.24), radius * 0.49, Color(0.32, 0.46, 0.25, 0.82))

		var marks: Array = [
			{"pos": Vector3(0.0, 2.0, 0.0), "label": "MOŚCISKA", "col": Color(0.95, 0.92, 0.76), "kind": "text"},
			{"pos": Vector3(owner_map.lodge_pos.x, 2.0, owner_map.lodge_pos.y), "label": "Leśniczówka", "col": Color(0.98, 0.64, 0.24), "kind": "square"},
			{"pos": Vector3(owner_map.crash_pos.x, 2.0, owner_map.crash_pos.y), "label": "Wypadek", "col": Color(1.0, 0.50, 0.16), "kind": "cross"},
			{"pos": Vector3(owner_map.tree_of_life_pos.x, 18.0, owner_map.tree_of_life_pos.y), "label": "DRZEWO ŻYCIA", "col": Color(1.0, 0.22, 0.20), "kind": "tree"},
		]
		for m in marks:
			var entry: Dictionary = m
			var wp: Vector3 = entry["pos"]
			var sp: Vector2 = cam.unproject_position(wp)
			if sp.x < -60.0 or sp.x > vp.x + 60.0 or sp.y < -60.0 or sp.y > vp.y + 60.0:
				continue
			var col: Color = entry["col"]
			var kind: String = String(entry["kind"])
			var lbl: String = String(entry["label"])
			if kind == "square":
				draw_rect(Rect2(sp - Vector2(6, 6), Vector2(12, 12)), col, true)
				draw_rect(Rect2(sp - Vector2(6, 6), Vector2(12, 12)), Color(0.08, 0.06, 0.04), false, 1.5)
				draw_string(font, sp + Vector2(10, 5), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
			elif kind == "cross":
				draw_line(sp + Vector2(-7, -7), sp + Vector2(7, 7), col, 3.0)
				draw_line(sp + Vector2(7, -7), sp + Vector2(-7, 7), col, 3.0)
				draw_string(font, sp + Vector2(10, 5), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
			elif kind == "tree":
				var pulse_r: float = 11.0 + 5.0 * (0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.006))
				draw_circle(sp, pulse_r, Color(1.0, 0.14, 0.14, 0.28))
				draw_circle(sp, 5.5, col)
				draw_arc(sp, pulse_r + 3.0, 0.0, TAU, 24, Color(1.0, 0.26, 0.22, 0.90), 2.0)
				draw_string(font, sp + Vector2(14, 5), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)
			else:
				draw_string(font, sp + Vector2(-38, 6), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)

		# Live Player marker directly over the player's actual 3D body!
		var player: Node3D = owner_map.call("_get_player") as Node3D
		if player != null:
			var pm: Vector2 = cam.unproject_position(player.global_position + Vector3(0.0, 2.0, 0.0))
			var yaw: float = player.rotation.y
			var fwd := Vector2(-sin(yaw), -cos(yaw)).normalized()
			var right := Vector2(-fwd.y, fwd.x)
			var tri := PackedVector2Array([
				pm + fwd * 12.0,
				pm - fwd * 7.5 + right * 7.0,
				pm - fwd * 7.5 - right * 7.0,
			])
			draw_circle(pm, 12.0, Color(1.0, 0.92, 0.25, 0.30))
			draw_colored_polygon(tri, Color(1.0, 0.92, 0.25))
			draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0.08, 0.08, 0.04), 1.8)
