## A short rural coach. Local +X is forward and +Z is the passenger side.
extends Node3D

const IVORY := "e7dcb8"
const RED := "a42c22"
const RUBBER := "191b1d"
const STEEL := "93958b"
const SEAT := "366072"
const RAIL := "e3ac37"
const GLASS := "5b8d9d"
var paint := {}
var wheels: Array[Node3D] = []
var doors: Array[Node3D] = []
var boards: Array[Label3D] = []                       # where it goes, on both ends


func _part(parent: Node3D, at: Vector3, mesh: Mesh, colour: String) -> MeshInstance3D:
	if not paint.has(colour):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(colour)
		mat.roughness = 0.62
		if colour == GLASS:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color.a = 0.16
			mat.roughness = 0.19
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		elif colour == STEEL:
			mat.metallic = 0.55
			mat.roughness = 0.35
		paint[colour] = mat
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = paint[colour]
	item.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC      # it drives away: SDFGI would keep its shadow in the road
	if colour == GLASS:
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.position = at
	parent.add_child(item)
	return item


func _box(at: Vector3, size: Vector3, colour: String, parent: Node3D = self) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _part(parent, at, mesh, colour)


func _round(at: Vector3, size: Vector3, colour: String) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 16
	mesh.rings = 8
	var item := _part(self, at, mesh, colour)
	item.scale = size
	return item


func _axle(parent: Node3D, at: Vector3, r: float, length: float, colour: String) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = length
	_part(parent, at, mesh, colour).rotation.x = PI / 2


func _sign(at: Vector3, angle: float, text: String, height: float, ink: String) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.rotation.y = angle
	label.text = text
	label.font_size = 64
	label.pixel_size = height / 48.0
	label.outline_size = 0
	label.modulate = Color(ink)
	add_child(label)
	return label


func _ready() -> void:
	_box(Vector3(0, 0.76, 0), Vector3(9.4, 0.12, 2.4), "494943")
	_box(Vector3(0, 0.51, 0), Vector3(9.26, 0.4, 2.3), RUBBER)
	_box(Vector3(0, 2.92, 0), Vector3(9.46, 0.17, 2.46), IVORY)
	_box(Vector3(0, 3.03, 0), Vector3(9.28, 0.08, 2.32), IVORY)
	for side in [-1, 1]:
		var z: float = 1.18 * side
		_box(Vector3(0, 2.75, z), Vector3(9.4, 0.19, 0.08), IVORY)
		_box(Vector3(0, 2.84, z * 1.04), Vector3(9.44, 0.033, 0.035), RED)
		# The front door takes the last bay on the right.
		var length := 9.40 if side < 0 else 8.00
		var mid := -4.7 + length * 0.5
		_box(Vector3(mid, 0.94, z), Vector3(length, 1.23, 0.085), IVORY)
		_box(Vector3(mid, 0.76, z * 1.038), Vector3(length, 0.84, 0.017), RED)
		_box(Vector3(mid, 1.27, z * 1.038), Vector3(length, 0.056, 0.018), RED)
		_box(Vector3(mid, 0.44, z * 1.041), Vector3(length, 0.052, 0.022), RUBBER)
		_box(Vector3(mid, 1.55, z), Vector3(length, 0.072, 0.116), RUBBER)
		_box(Vector3(mid, 2.65, z), Vector3(length, 0.05, 0.116), RUBBER)
		_box(Vector3(mid, 2.1, z), Vector3(length, 1.08, 0.012), GLASS)
		_box(Vector3(mid, 2.39, z), Vector3(length, 0.035, 0.051), RUBBER)
		for x in [-4.65, -3.08, -1.5, 0.1, 1.7, 3.28, 4.65]:
			_box(Vector3(x, 2.10, z), Vector3(0.104, 1.16, 0.10), RUBBER)
			_box(Vector3(x, 2.10, z), Vector3(0.061, 1.18, 0.11), IVORY)
		for x in [-2.86, 2.54]:
			var wheel := Node3D.new()
			add_child(wheel)
			wheel.position = Vector3(x, 0.49, z)
			wheels.append(wheel)
			_axle(wheel, Vector3.ZERO, 0.49, 0.258, RUBBER)
			_axle(wheel, Vector3(0, 0, side * 0.136), 0.305, 0.03, STEEL)
			_axle(wheel, Vector3(0, 0, side * 0.17), 0.126, 0.075, RUBBER)
			for i in 8:
				var a := i * TAU / 8.0
				_axle(wheel, Vector3(0.212 * cos(a), 0.212 * sin(a), side * 0.157), 0.042, 0.014, RUBBER)
			_box(Vector3(x - 0.53, 0.32, z), Vector3(0.04, 0.33, 0.26), RUBBER)
		# Paired passenger seats, aluminium frames and luggage shelves.
		for row in 8:
			var x := -4.26 + row * 0.92
			_box(Vector3(x + 0.15, 1.01, side * 0.73), Vector3(0.11, 0.4, 0.47), STEEL)
			for offset in [0.51, 0.94]:
				var seat_z: float = side * offset
				_box(Vector3(x + 0.16, 1.23, seat_z), Vector3(0.48, 0.13, 0.41), SEAT)
				_box(Vector3(x - 0.08, 1.53, seat_z), Vector3(0.12, 0.68, 0.41), SEAT).rotation.z = 0.12
				_box(Vector3(x - 0.127, 1.855, seat_z), Vector3(0.13, 0.076, 0.414), "243d45")
				_box(Vector3(x - 0.145, 1.93, seat_z), Vector3(0.032, 0.032, 0.24), STEEL)
				for d in [-0.105, 0.105]:
					_box(Vector3(x - 0.145, 1.89, seat_z + d), Vector3(0.03, 0.09, 0.03), STEEL)
		_box(Vector3(-0.88, 2.57, side * 0.91), Vector3(7.5, 0.043, 0.5), STEEL)
		_box(Vector3(-0.88, 2.61, side * 0.655), Vector3(7.5, 0.09, 0.03), IVORY)
		_box(Vector3(-0.88, 2.57, side * 0.32), Vector3(7.5, 0.034, 0.034), RAIL)
		for x in [-3.6, -0.84, 2.88]:
			_box(Vector3(x, 1.82, side * 0.32), Vector3(0.039, 2.01, 0.039), RAIL)
		# End panels with glass, lights and bumpers.
		var end_x: float = side * 4.66
		_box(Vector3(end_x, 0.91, 0), Vector3(0.1, 1.16, 2.4), IVORY)
		_box(Vector3(side * 4.72, 0.77, 0), Vector3(0.04, 0.86, 2.42), RED)
		_box(Vector3(end_x, 2.05, 0), Vector3(0.018, 1.17, 2.35), GLASS)
		_box(Vector3(end_x, 2.74, 0), Vector3(0.11, 0.35, 2.37), IVORY)
		_box(Vector3(end_x, 2.04, 0), Vector3(0.054, 1.15, 0.043), RUBBER)
		_box(Vector3(side * 4.65, 0.44, 0), Vector3(0.32, 0.18, 2.49), RUBBER)
		for dz in [-0.93, 0.93]:
			_box(Vector3(side * 4.75, 0.78, dz), Vector3(0.044, 0.19, 0.33), RUBBER)
			_box(Vector3(side * 4.78, 0.78, dz), Vector3(0.03, 0.135, 0.25), "f6c974" if side == 1 else "e12818")
			_box(Vector3(side * 4.77, 0.98, dz), Vector3(0.03, 0.08, 0.25), "f59924")
		_box(Vector3(side * 4.73, 2.74, 0), Vector3(0.04, 0.32, 1.93), RUBBER)
		boards.append(_sign(Vector3(side * 4.76, 2.74, 0), side * PI / 2, "17   MOŚCISKA", 0.158, "ffe0a1"))
	_box(Vector3(-4.75, 0.72, 0), Vector3(0.03, 0.16, 0.63), RUBBER)
	_sign(Vector3(-4.775, 0.72, 0), -PI / 2, "W  48231", 0.09, "ffffff")
	for i in 6:
		_box(Vector3(-4.752, 0.93 + i * 0.041, 0), Vector3(0.028, 0.023, 1.33), RUBBER)
	_sign(Vector3(0, 0.86, 1.24), 0, "P K S", 0.34, "f5e4bd")
	_sign(Vector3(-3.92, 1.39, 1.23), 0, "218", 0.12, RUBBER)
	# Front doorway, steps, and folding panels hinged at the outer edges.
	_box(Vector3(3.96, 0.4, 1.235), Vector3(1.34, 0.2, 0.24), RUBBER)
	_box(Vector3(3.96, 0.48, 1.245), Vector3(1.34, 0.035, 0.24), STEEL)
	_box(Vector3(3.96, 0.51, 1.35), Vector3(1.34, 0.024, 0.039), RAIL)
	_box(Vector3(3.96, 0.817, 1.18), Vector3(1.34, 0.024, 0.056), RAIL)
	for side in [-1, 1]:
		var door := Node3D.new()
		var hinge := Node3D.new()
		hinge.position = Vector3(3.97 + side * 0.64, 0, 1.24)
		add_child(hinge)
		hinge.add_child(door)
		door.position.x = -side * 0.32
		doors.append(hinge)
		_box(Vector3(0, 1.08, 0), Vector3(0.647, 1.48, 0.06), RED, door)
		for x in [-0.30, 0.30]:
			_box(Vector3(x, 1.57, 0), Vector3(0.05, 2.19, 0.07), RUBBER, door)
		_box(Vector3(0, 1.56, 0), Vector3(0.56, 0.49, 0.069), IVORY, door)
		_box(Vector3(0, 2.23, 0), Vector3(0.55, 0.84, 0.012), GLASS, door)
		_box(Vector3(side * 0.22, 1.86, -0.087), Vector3(0.031, 0.9, 0.031), RAIL, door)
	_box(Vector3(3.2, 1.67, 0.82), Vector3(0.038, 1.89, 0.038), RAIL)
	_box(Vector3(4.43, 1.38, -0.5), Vector3(0.42, 0.36, 1.29), RUBBER)
	_box(Vector3(3.18, 1.48, -0.63), Vector3(0.18, 1.03, 0.63), "302f2e")
	_driver()
	_box(Vector3(4.35, 2.44, -0.29), Vector3(0.04, 0.16, 0.39), RUBBER)
	_box(Vector3(4.32, 2.44, -0.29), Vector3(0.03, 0.13, 0.36), STEEL)
	for x in [-3.1, -0.4, 2.3]:
		_box(Vector3(x, 2.816, 0), Vector3(1.13, 0.047, 0.16), "f9ecc9")
	_sign(Vector3(3.14, 1.775, -0.63), -PI / 2, "NIE ROZMAWIAĆ\nZ KIEROWCĄ", 0.039, "ffffff")


func _driver() -> void:
	const SKIN := "c38c6d"
	const SHIRT := "506580"
	_box(Vector3(3.45, 1.01, -0.63), Vector3(0.24, 0.4, 0.29), RUBBER)
	_box(Vector3(3.5, 1.23, -0.63), Vector3(0.57, 0.14, 0.56), RUBBER)
	_round(Vector3(3.47, 1.59, -0.63), Vector3(0.37, 0.655, 0.48), SHIRT).rotation.z = 0.09
	_round(Vector3(3.49, 1.9, -0.63), Vector3(0.17, 0.22, 0.16), SKIN)
	_round(Vector3(3.53, 2.04, -0.63), Vector3(0.233, 0.29, 0.216), SKIN)
	_round(Vector3(3.53, 2.13, -0.63), Vector3(0.262, 0.15, 0.24), "222834")
	_round(Vector3(3.63, 2.1, -0.63), Vector3(0.214, 0.028, 0.23), "222834")
	_round(Vector3(3.64, 2.035, -0.63), Vector3(0.067, 0.066, 0.052), SKIN)
	_round(Vector3(3.434, 2.04, -0.63), Vector3(0.091, 0.179, 0.22), "514136")
	var ring := TorusMesh.new()
	ring.inner_radius = 0.19
	ring.outer_radius = 0.22
	_part(self, Vector3(3.99, 1.66, -0.63), ring, RUBBER).rotation.z = -0.65
	_box(Vector3(4.05, 1.47, -0.63), Vector3(0.085, 0.43, 0.08), RUBBER).rotation.z = 0.39
	for side in [-1, 1]:
		var z: float = -0.63 + side * 0.21
		_round(Vector3(3.498, 2.025, -0.63 + side * 0.1), Vector3(0.055, 0.085, 0.047), SKIN)
		_round(Vector3(3.53, 1.685, z), Vector3(0.157, 0.335, 0.149), SHIRT).rotation.z = 0.44
		_round(Vector3(3.65, 1.53, z), Vector3(0.39, 0.102, 0.105), SKIN).rotation.z = -0.49
		_round(Vector3(3.82, 1.55, z), Vector3(0.105, 0.34, 0.103), SKIN).rotation.z = -0.99
		_round(Vector3(3.95, 1.649, z), Vector3(0.13, 0.101, 0.09), SKIN)
		_round(Vector3(3.67, 1.346, -0.63 + side * 0.118), Vector3(0.56, 0.186, 0.2), "282d37")
		_round(Vector3(3.93, 1.126, -0.63 + side * 0.118), Vector3(0.154, 0.5, 0.158), "282d37").rotation.z = 0.29


func show_town(town: String) -> void:
	for board in boards:
		board.text = "17   " + town


func animate(distance: float, opening: float) -> void:
	for wheel in wheels:
		wheel.rotation.z = -distance / 0.49
	for i in 2:
		var side := 2 * i - 1
		doors[i].rotation.y = -side * opening * 1.51

