## Silver five-door hatchback inspired by the supplied reference image.
## Front points toward +Z in local space.
extends Node3D

const PLATE_TEXT := "MSC 1985"
const WHEEL_RADIUS := 0.315
const WHEEL_WIDTH := 0.21
const HALF_TRACK := 0.77


static func create() -> Node3D:
	var car := Node3D.new()
	car.name = "Srebrny_hatchback"

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.63, 0.67, 0.70)
	body_mat.metallic = 0.74
	body_mat.roughness = 0.24
	body_mat.clearcoat_enabled = true
	body_mat.clearcoat = 0.88
	body_mat.clearcoat_roughness = 0.11

	var trim_black := StandardMaterial3D.new()
	trim_black.albedo_color = Color(0.08, 0.085, 0.09)
	trim_black.roughness = 0.78

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.08, 0.12, 0.14, 0.94)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.metallic = 0.42
	glass_mat.roughness = 0.08
	glass_mat.clearcoat_enabled = true
	glass_mat.clearcoat = 1.0
	glass_mat.clearcoat_roughness = 0.05

	var interior_mat := StandardMaterial3D.new()
	interior_mat.albedo_color = Color(0.11, 0.11, 0.12)
	interior_mat.roughness = 0.92

	var tyre_mat := StandardMaterial3D.new()
	tyre_mat.albedo_color = Color(0.07, 0.07, 0.075)
	tyre_mat.roughness = 0.88

	var alloy_mat := StandardMaterial3D.new()
	alloy_mat.albedo_color = Color(0.80, 0.82, 0.85)
	alloy_mat.metallic = 0.86
	alloy_mat.roughness = 0.22

	var chrome_mat := StandardMaterial3D.new()
	chrome_mat.albedo_color = Color(0.92, 0.93, 0.95)
	chrome_mat.metallic = 0.96
	chrome_mat.roughness = 0.12

	var headlight_mat := StandardMaterial3D.new()
	headlight_mat.albedo_color = Color(0.94, 0.96, 1.0)
	headlight_mat.roughness = 0.12
	headlight_mat.metallic = 0.55
	headlight_mat.emission_enabled = true
	headlight_mat.emission = Color(0.85, 0.82, 0.70)
	headlight_mat.emission_energy_multiplier = 0.28

	var taillight_red := StandardMaterial3D.new()
	taillight_red.albedo_color = Color(0.56, 0.06, 0.06)
	taillight_red.roughness = 0.18
	taillight_red.metallic = 0.30
	taillight_red.emission_enabled = true
	taillight_red.emission = Color(0.45, 0.04, 0.03)
	taillight_red.emission_energy_multiplier = 0.22

	var taillight_smoked := StandardMaterial3D.new()
	taillight_smoked.albedo_color = Color(0.28, 0.20, 0.16)
	taillight_smoked.roughness = 0.20
	taillight_smoked.metallic = 0.25

	var amber_mat := StandardMaterial3D.new()
	amber_mat.albedo_color = Color(0.88, 0.48, 0.08)
	amber_mat.roughness = 0.25

	var plate_white := StandardMaterial3D.new()
	plate_white.albedo_color = Color(0.94, 0.95, 0.95)
	plate_white.roughness = 0.35

	var plate_blue := StandardMaterial3D.new()
	plate_blue.albedo_color = Color(0.08, 0.24, 0.62)
	plate_blue.roughness = 0.42

	# 1. Sculpted Golf IV hatchback body shell (lofted profile along Z: rear -2.06 .. front +2.06).
	var body_mesh := _build_body_shell()
	var body_inst := MeshInstance3D.new()
	body_inst.name = "Karoseria"
	body_inst.mesh = body_mesh
	body_inst.material_override = body_mat
	body_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	car.add_child(body_inst)

	# 2. Dark underbody sill & wheel wells so gaps behind tires look solid.
	_add_box(car, "Podwozie", Vector3(1.56, 0.16, 3.60), Vector3(0.0, 0.26, 0.0), trim_black)
	for axle_z in [-1.25, 1.28]:
		var az: float = float(axle_z)
		for side in [-1.0, 1.0]:
			var sx: float = float(side)
			_add_box(car, "Nadkole", Vector3(0.28, 0.44, 0.72), Vector3(sx * 0.68, 0.42, az), trim_black)

	# 3. Black rubbing strips (classic Golf IV signature) & lower bumper valances.
	for side in [-1.0, 1.0]:
		var sx: float = float(side)
		_add_box(car, "Listwa boczna", Vector3(0.035, 0.065, 2.02), Vector3(sx * 0.87, 0.56, 0.02), trim_black)
		_add_box(car, "Listwa progowa", Vector3(0.05, 0.08, 1.88), Vector3(sx * 0.83, 0.24, 0.02), trim_black)
		# Small amber side turn-signal repeater on front fender.
		_add_box(car, "Kierunkowskaz boczny", Vector3(0.025, 0.035, 0.08), Vector3(sx * 0.865, 0.72, 0.86), amber_mat)
		# Two black door handles (5-door Golf).
		for hz in [-0.46, 0.34]:
			_add_box(car, "Klamka", Vector3(0.045, 0.042, 0.16), Vector3(sx * 0.868, 0.84, float(hz)), trim_black)
		# Side wing mirror (silver cap + black stalk).
		_add_box(car, "Uchwyt lusterka", Vector3(0.11, 0.075, 0.12), Vector3(sx * 0.81, 0.96, 0.68), trim_black)
		_add_box(car, "Obudowa lusterka", Vector3(0.17, 0.11, 0.13), Vector3(sx * 0.92, 0.99, 0.64), trim_black)

	# Front bumper black strip & lower intake valence.
	_add_box(car, "Czarny zderzak przód", Vector3(1.62, 0.23, 0.17), Vector3(0.0, 0.43, 2.055), trim_black)
	for side in [-1.0, 1.0]:
		_add_box(car, "Bok zderzaka przód", Vector3(0.10, 0.21, 0.38), Vector3(float(side) * 0.79, 0.43, 1.91), trim_black)
	_add_box(car, "Dokładka przód", Vector3(1.52, 0.09, 0.18), Vector3(0.0, 0.25, 1.98), trim_black)
	_add_box(car, "Wlot dolny przód", Vector3(1.26, 0.12, 0.05), Vector3(0.0, 0.36, 2.05), trim_black)
	for slat_x in [-0.36, 0.36]:
		_add_box(car, "Poprzeczka wlotu", Vector3(0.035, 0.12, 0.07), Vector3(float(slat_x), 0.36, 2.06), body_mat)

	# Rear bumper black strip, lower diffuser & exhaust tip.
	_add_box(car, "Czarny zderzak tył", Vector3(1.60, 0.20, 0.16), Vector3(0.0, 0.43, -2.04), trim_black)
	_add_box(car, "Dokładka tył", Vector3(1.48, 0.10, 0.16), Vector3(0.0, 0.27, -1.96), trim_black)
	_add_cyl(car, "Wydech", 0.032, 0.032, 0.24, Vector3(-0.46, 0.26, -2.04), Vector3(PI * 0.5, 0.0, 0.0), chrome_mat, 10)

	# Narrow grille and small rectangular badge, as in the reference.
	_add_box(car, "Atrapa tło", Vector3(0.73, 0.16, 0.07), Vector3(0.0, 0.68, 2.065), trim_black)
	for gy in [0.63, 0.69, 0.74]:
		_add_box(car, "Żebro atrapy", Vector3(0.73, 0.014, 0.025), Vector3(0.0, float(gy), 2.104), chrome_mat)
	_add_box(car, "Emblemat", Vector3(0.084, 0.079, 0.028), Vector3(0.0, 0.69, 2.123), alloy_mat)

	# 5. Twin-reflector front headlights (+Z).
	for side in [-1.0, 1.0]:
		var sx: float = float(side)
		_add_box(car, "Obudowa reflektora", Vector3(0.44, 0.18, 0.09), Vector3(sx * 0.59, 0.69, 2.04), trim_black)
		_add_box(car, "Szkło reflektora", Vector3(0.34, 0.145, 0.05), Vector3(sx * 0.55, 0.69, 2.085), headlight_mat)
		_add_box(car, "Kierunkowskaz przód", Vector3(0.072, 0.14, 0.055), Vector3(sx * 0.77, 0.69, 2.08), amber_mat)
		_add_cyl(car, "Odbłyśnik duży", 0.050, 0.050, 0.025, Vector3(sx * 0.49, 0.69, 2.112), Vector3(PI * 0.5, 0.0, 0.0), chrome_mat, 12)
		_add_cyl(car, "Odbłyśnik mały", 0.035, 0.035, 0.025, Vector3(sx * 0.62, 0.69, 2.112), Vector3(PI * 0.5, 0.0, 0.0), chrome_mat, 12)

	# 6. Classic Golf IV rear taillights (-Z).
	for side in [-1.0, 1.0]:
		var sx: float = float(side)
		_add_box(car, "Lampa tył czerwona", Vector3(0.28, 0.25, 0.08), Vector3(sx * 0.67, 0.77, -1.96), taillight_red)
		_add_box(car, "Lampa tył pasek", Vector3(0.28, 0.058, 0.085), Vector3(sx * 0.67, 0.76, -1.965), taillight_smoked)

	# 7. Greenhouse windows (dark tinted), pillars, wipers, interior silhouettes & roof antenna.
	# Front windshield.
	var fw := _add_box(car, "Przednia szyba", Vector3(1.32, 0.58, 0.04), Vector3(0.0, 1.15, 0.69), glass_mat)
	fw.rotation.x = -0.96
	# Wipers at windshield base.
	for wx in [-0.26, 0.24]:
		var w := _add_box(car, "Wycieraczka", Vector3(0.42, 0.018, 0.025), Vector3(float(wx), 0.94, 0.92), trim_black)
		w.rotation.z = -0.06
	# Rear hatch window.
	var rw := _add_box(car, "Tylna szyba", Vector3(1.26, 0.50, 0.04), Vector3(0.0, 1.14, -1.63), glass_mat)
	rw.rotation.x = 0.68
	_add_box(car, "Wycieraczka tył", Vector3(0.32, 0.02, 0.025), Vector3(-0.14, 0.97, -1.80), trim_black)

	# Side windows (front door + rear door + small quarter pane, separated by black B-pillar).
	for side in [-1.0, 1.0]:
		var sx: float = float(side)
		var front_win := _add_box(car, "Szyba przód", Vector3(0.035, 0.41, 0.80), Vector3(sx * 0.735, 1.14, 0.14), glass_mat)
		front_win.rotation.z = sx * 0.28
		var rear_win := _add_box(car, "Szyba tył", Vector3(0.035, 0.41, 0.74), Vector3(sx * 0.735, 1.14, -0.78), glass_mat)
		rear_win.rotation.z = sx * 0.28
		var b_pillar := _add_box(car, "Słupek B", Vector3(0.055, 0.44, 0.11), Vector3(sx * 0.74, 1.14, -0.34), trim_black)
		b_pillar.rotation.z = sx * 0.28
		var c_div := _add_box(car, "Listwa szyby", Vector3(0.05, 0.41, 0.04), Vector3(sx * 0.738, 1.14, -1.16), trim_black)
		c_div.rotation.z = sx * 0.28

	# Simple dark interior (seats, headrests, dashboard).
	_add_box(car, "Deska rozdzielcza", Vector3(1.24, 0.26, 0.34), Vector3(0.0, 0.86, 0.56), interior_mat)
	for sx_seat in [-0.34, 0.34]:
		_add_box(car, "Fotel", Vector3(0.42, 0.38, 0.16), Vector3(float(sx_seat), 0.96, -0.05), interior_mat)
		_add_box(car, "Zagłówek", Vector3(0.20, 0.16, 0.11), Vector3(float(sx_seat), 1.22, -0.08), interior_mat)
	_add_box(car, "Kanapa tył", Vector3(1.22, 0.34, 0.20), Vector3(0.0, 0.94, -1.06), interior_mat)

	# Roof whip antenna.
	_add_box(car, "Baza anteny", Vector3(0.045, 0.03, 0.075), Vector3(0.0, 1.435, -1.18), trim_black)
	var ant := _add_cyl(car, "Antena", 0.004, 0.008, 0.34, Vector3(0.0, 1.58, -1.30), Vector3(-0.62, 0.0, 0.0), trim_black, 6)
	ant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 8. Four wheels with silver pressed hubcaps.
	for axle_z in [-1.25, 1.28]:
		var az: float = float(axle_z)
		for side in [-1.0, 1.0]:
			var sx: float = float(side)
			car.add_child(_build_wheel(Vector3(sx * HALF_TRACK, WHEEL_RADIUS, az), sx, tyre_mat, alloy_mat, trim_black))

	# 9. Front & rear license plates reading "LEŚNICZY".
	_add_license_plate(car, Vector3(0.0, 0.43, 2.15), 0.0, plate_white, plate_blue, trim_black)
	_add_license_plate(car, Vector3(0.0, 0.53, -2.14), PI, plate_white, plate_blue, trim_black)

	# 10. Solid physics collider box.
	var body_col := StaticBody3D.new()
	body_col.name = "Golf | kolizja"
	var shape_node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.76, 1.38, 4.18)
	shape_node.shape = box
	shape_node.position = Vector3(0.0, 0.72, 0.0)
	body_col.add_child(shape_node)
	car.add_child(body_col)

	return car


static func _build_body_shell() -> ArrayMesh:
	# Longitudinal slices from rear bumper (-2.04) to front bumper (+2.04).
	# Each slice: [z, bottom_y, belt_y, roof_y, half_w_bottom, half_w_belt, half_w_roof].
	var slices: Array = [
		[-2.04, 0.28, 0.72, 0.76, 0.73, 0.79, 0.70],
		[-1.92, 0.25, 0.88, 0.96, 0.79, 0.84, 0.73],
		[-1.72, 0.24, 0.92, 1.18, 0.82, 0.85, 0.67],
		[-1.40, 0.24, 0.93, 1.39, 0.83, 0.86, 0.62],
		[-0.90, 0.23, 0.93, 1.43, 0.83, 0.86, 0.61],
		[-0.25, 0.23, 0.92, 1.43, 0.83, 0.86, 0.61],
		[ 0.42, 0.23, 0.91, 1.39, 0.83, 0.86, 0.61],
		[ 0.95, 0.23, 0.89, 0.91, 0.83, 0.86, 0.78],
		[ 1.48, 0.23, 0.81, 0.83, 0.82, 0.85, 0.77],
		[ 1.88, 0.24, 0.72, 0.75, 0.79, 0.81, 0.72],
		[ 2.04, 0.26, 0.60, 0.64, 0.71, 0.74, 0.65],
	]

	var rings: Array[PackedVector3Array] = []
	for s in slices:
		var sl: Array = s
		var z: float = float(sl[0])
		var yb: float = float(sl[1])
		var ym: float = float(sl[2])
		var yt: float = float(sl[3])
		var wb: float = float(sl[4])
		var wm: float = float(sl[5])
		var wt: float = float(sl[6])
		var mid_y: float = (yb + ym) * 0.5
		var ring := PackedVector3Array([
			Vector3(0.0, yb, z),
			Vector3(wb, yb + 0.03, z),
			Vector3(wm, mid_y, z),
			Vector3(wm - 0.02, ym, z),
			Vector3(wt, yt, z),
			Vector3(0.0, yt + (0.03 if yt > 1.1 else 0.015), z),
			Vector3(-wt, yt, z),
			Vector3(-(wm - 0.02), ym, z),
			Vector3(-wm, mid_y, z),
			Vector3(-wb, yb + 0.03, z),
		])
		rings.append(ring)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols: int = rings[0].size()
	for i in range(rings.size() - 1):
		var r0: PackedVector3Array = rings[i]
		var r1: PackedVector3Array = rings[i + 1]
		for j in range(cols):
			var jn: int = (j + 1) % cols
			# Clockwise winding in Godot 4 right-handed space => outward-pointing normals (solid shell).
			st.add_vertex(r0[j])
			st.add_vertex(r1[jn])
			st.add_vertex(r0[jn])
			st.add_vertex(r0[j])
			st.add_vertex(r1[j])
			st.add_vertex(r1[jn])

	# Cap rear and front cross-sections (outward-pointing normals).
	var rear_center := Vector3(0.0, 0.54, -2.06)
	var r_first: PackedVector3Array = rings[0]
	for j in range(cols):
		var jn: int = (j + 1) % cols
		st.add_vertex(rear_center)
		st.add_vertex(r_first[j])
		st.add_vertex(r_first[jn])

	var front_center := Vector3(0.0, 0.48, 2.06)
	var r_last: PackedVector3Array = rings[rings.size() - 1]
	for j in range(cols):
		var jn: int = (j + 1) % cols
		st.add_vertex(front_center)
		st.add_vertex(r_last[jn])
		st.add_vertex(r_last[j])

	st.generate_normals()
	return st.commit() as ArrayMesh


static func _build_wheel(pos: Vector3, side: float, tyre_mat: Material, alloy_mat: Material, hub_mat: Material) -> Node3D:
	var wheel := Node3D.new()
	wheel.name = "Koło"
	wheel.position = pos

	# Rubber tyre.
	_add_cyl(wheel, "Opona", WHEEL_RADIUS, WHEEL_RADIUS, WHEEL_WIDTH, Vector3.ZERO, Vector3(0.0, 0.0, PI * 0.5), tyre_mat, 18)
	# Outer rim barrel.
	var face_x: float = side * (WHEEL_WIDTH * 0.5 + 0.008)
	_add_cyl(wheel, "Obręcz", 0.215, 0.215, 0.04, Vector3(side * (WHEEL_WIDTH * 0.5 - 0.015), 0.0, 0.0), Vector3(0.0, 0.0, PI * 0.5), hub_mat, 16)
	_add_cyl(wheel, "Rant felgi", 0.222, 0.222, 0.025, Vector3(face_x - side * 0.006, 0.0, 0.0), Vector3(0.0, 0.0, PI * 0.5), alloy_mat, 16)
	_add_cyl(wheel, "Dekielek", 0.068, 0.068, 0.035, Vector3(face_x + side * 0.007, 0.0, 0.0), Vector3(0.0, 0.0, PI * 0.5), alloy_mat, 16)
	for k in 10:
		var ang: float = TAU * float(k) / 10.0
		_add_cyl(wheel, "Otwór dekla", 0.023, 0.023, 0.012, Vector3(face_x + side * 0.009, cos(ang) * 0.153, sin(ang) * 0.153), Vector3(0.0, 0.0, PI * 0.5), hub_mat, 10)
	return wheel


static func _add_vw_badge(parent: Node3D, pos: Vector3, yaw: float, radius: float, chrome_mat: Material, bg_mat: Material) -> void:
	var badge := Node3D.new()
	badge.name = "Emblemat VW"
	badge.position = pos
	badge.rotation.y = yaw
	parent.add_child(badge)
	_add_cyl(badge, "Tło znaczka", radius, radius, 0.016, Vector3.ZERO, Vector3(PI * 0.5, 0.0, 0.0), bg_mat, 16)
	_add_cyl(badge, "Pierścień znaczka", radius * 1.08, radius * 1.08, 0.010, Vector3(0.0, 0.0, -0.002), Vector3(PI * 0.5, 0.0, 0.0), chrome_mat, 16)
	# Stylized simple silver "V" / "W" bars.
	for bar in [
		[Vector3(-radius * 0.22, radius * 0.18, 0.010), 0.38, radius * 0.72],
		[Vector3(radius * 0.22, radius * 0.18, 0.010), -0.38, radius * 0.72],
		[Vector3(-radius * 0.32, -radius * 0.14, 0.010), 0.38, radius * 0.72],
		[Vector3(radius * 0.32, -radius * 0.14, 0.010), -0.38, radius * 0.72],
	]:
		var entry: Array = bar
		var strip := _add_box(badge, "Litera VW", Vector3(radius * 0.13, float(entry[2]), 0.010), entry[0] as Vector3, chrome_mat)
		strip.rotation.z = float(entry[1])


static func _add_license_plate(parent: Node3D, pos: Vector3, yaw: float, white_mat: Material, blue_mat: Material, frame_mat: Material) -> void:
	var plate := Node3D.new()
	plate.name = "Tablica rejestracyjna"
	plate.position = pos
	plate.rotation.y = yaw
	parent.add_child(plate)

	# Black holder frame.
	_add_box(plate, "Ramka tablicy", Vector3(0.55, 0.135, 0.016), Vector3(0.0, 0.0, 0.0), frame_mat)
	# White reflective plate surface.
	_add_box(plate, "Tło tablicy", Vector3(0.52, 0.112, 0.012), Vector3(0.0, 0.0, 0.008), white_mat)
	# Blue left euro stripe.
	_add_box(plate, "Pasek PL", Vector3(0.052, 0.112, 0.013), Vector3(-0.234, 0.0, 0.009), blue_mat)

	var pl := Label3D.new()
	pl.name = "PL"
	pl.text = "PL"
	pl.font_size = 32
	pl.pixel_size = 0.00105
	pl.modulate = Color(1.0, 1.0, 1.0)
	pl.position = Vector3(-0.234, -0.022, 0.017)
	plate.add_child(pl)

	var text_label := Label3D.new()
	text_label.name = "Napis tablicy"
	text_label.text = PLATE_TEXT
	text_label.font_size = 56
	text_label.pixel_size = 0.00145
	text_label.modulate = Color(0.05, 0.05, 0.06)
	text_label.outline_size = 2
	text_label.outline_modulate = Color(0.05, 0.05, 0.06)
	text_label.position = Vector3(0.025, 0.0, 0.017)
	plate.add_child(text_label)


static func _add_box(parent: Node3D, label: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = label
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


static func _add_cyl(parent: Node3D, label: String, top_r: float, bot_r: float, height: float, pos: Vector3, rot: Vector3, mat: Material, segs: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = label
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = height
	cm.radial_segments = segs
	mi.mesh = cm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi
