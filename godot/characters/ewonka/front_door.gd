## The front door of the house as a real door Ewonka can go through, with Luna in the hall behind it.
## street.glb has the door as one solid block ("Door": frame slab + leaf) in front of a solid wall, so
## after main.gd's _ready this node, without changing the Blender files:
##   1. removes the flat back face of the door niche from "Walls" (plaster surface, z = -0.45),
##   2. closes the niche again with plaster around a door opening (UVs fitted to the removed face),
##   3. hides "Door" and builds a frame and a leaf on a hinge from the same materials,
##   4. builds a small dark hall behind it (lamp, floor, walls) and puts Luna in it.
## Coordinates of this node, which stands on the house front (HOUSE_DY in build_house.py, z 3.4 in main.tscn):
## the front is at z = 0, the niche back at z = -0.45, the landing at y = 0.69.
extends Node3D

signal moved(angle: float)

const NICHE_Z := -0.45
const FLOOR_Y := 0.69
const ARCH_R := 1.3
const ARCH_CY := 1.95
const NICHE_W := 0.97                 # half width of the niche
const OPEN_X := 0.55                  # half width of the frame
const FRAME_TOP := 2.80
const LEAF_X := 0.475
const LEAF_TOP := 2.72
const OPEN_ANGLE := -1.75             # radians; negative swings the leaf into the hall
const HALL := Rect2(-0.85, -3.3, 1.7, 2.85)   # x, z of the hall floor (z from -3.3 to -0.45)
const HALL_TOP := 3.0
const LUNA_AT := Vector3(-0.27, FLOOR_Y, -0.78)

var main: Node
var hinge: Node3D
var luna: Node3D
var angle := 0.0
var tween: Tween
var ready_done := false


func _ready() -> void:
	main = get_parent()
	await main.ready
	var walls := main.find_child("Walls", true, false) as MeshInstance3D
	var door := main.find_child("Door", true, false) as MeshInstance3D
	if walls == null or door == null:
		push_warning("FrontDoor: Walls or Door not found, door stays closed and solid")
		return
	var plaster := _cut_niche(walls)
	_build_frame_and_leaf(door)
	door.visible = false
	_build_hall()
	luna = preload("res://characters/luna/luna.gd").new()
	luna.name = "Luna"
	luna.position = LUNA_AT
	luna.rotation.y = 0.25            # a little towards the steps
	add_child(luna)
	ready_done = true
	if plaster == null:
		push_warning("FrontDoor: no niche face found in Walls")


## Height of the hall floor under p (global), -INF outside the hall. The floor is only drawn: a ray down
## goes through it and hits the plinth of the house 14 cm lower.
func hall_floor(p: Vector3) -> float:
	var at := to_local(p)
	return to_global(Vector3(0, FLOOR_Y, 0)).y if ready_done and HALL.has_point(Vector2(at.x, at.z)) else -INF


func is_open() -> bool:
	return angle < -0.3


## Swings the door to `to` (0 closed, 1 fully open) in `seconds`.
func swing(to: float, seconds: float) -> void:
	if not ready_done:
		return
	if tween:
		tween.kill()
	tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(_set_angle, angle, OPEN_ANGLE * to, seconds)


func _set_angle(a: float) -> void:
	angle = a
	hinge.rotation.y = a
	if luna:
		luna.excited = is_open()
	moved.emit(a)


# ---------------------------------------------------------------- 1 + 2: wall
## Removes the niche back triangles from the plaster surface and adds a plaster patch with a door hole.
## Returns the plaster material, or null when the face was not found.
func _cut_niche(walls: MeshInstance3D) -> Material:
	var old: ArrayMesh = walls.mesh
	var to_house := global_transform.affine_inverse() * walls.global_transform
	var to_walls := to_house.affine_inverse()
	var new_mesh := ArrayMesh.new()
	var overrides := []
	var target := -1
	var fit_pts: Array[Vector2] = []
	var fit_uv: Array[Vector2] = []
	for s in old.get_surface_count():
		overrides.append(walls.get_surface_override_material(s))
		var arrays := old.surface_get_arrays(s)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var keep := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			var hit := true
			for k in 3:
				var p: Vector3 = to_house * v[idx[t + k]]
				if absf(p.z - NICHE_Z) > 0.01 or absf(p.x) > NICHE_W + 0.02 or p.y < -0.05:
					hit = false
			if hit:
				target = s
				for k in 3:
					var p: Vector3 = to_house * v[idx[t + k]]
					fit_pts.append(Vector2(p.x, p.y))
					if uv.size() > 0:
						fit_uv.append(uv[idx[t + k]])
			else:
				keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
		arrays[Mesh.ARRAY_INDEX] = keep
		new_mesh.add_surface_from_arrays(old.surface_get_primitive_type(s), arrays)
		new_mesh.surface_set_material(s, old.surface_get_material(s))
	if target < 0:
		return null
	walls.mesh = new_mesh
	for s in overrides.size():
		walls.set_surface_override_material(s, overrides[s])
	var plaster: Material = walls.get_active_material(target)
	# UV of the removed face as an affine function of (x, y), least squares
	var uv_map := _fit_affine(fit_pts, fit_uv)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arch := func(x: float) -> float: return ARCH_CY + sqrt(ARCH_R * ARCH_R - x * x)
	var regions := []
	for side in [-1.0, 1.0]:                     # beside the frame, up to the arch
		var poly := PackedVector2Array([Vector2(NICHE_W * side, 0.0), Vector2(OPEN_X * side, 0.0)])
		for k in 9:
			var x: float = lerpf(OPEN_X, NICHE_W, k / 8.0) * side
			poly.append(Vector2(x, arch.call(x)))
		regions.append(poly)
	var top := PackedVector2Array([Vector2(-OPEN_X, FRAME_TOP), Vector2(OPEN_X, FRAME_TOP)])
	for k in 13:                                 # above the frame, up to the arch
		var x: float = lerpf(OPEN_X, -OPEN_X, k / 12.0)
		top.append(Vector2(x, arch.call(x)))
	regions.append(top)
	regions.append(PackedVector2Array([Vector2(-OPEN_X, 0), Vector2(OPEN_X, 0), Vector2(OPEN_X, FLOOR_Y), Vector2(-OPEN_X, FLOOR_Y)]))
	for poly in regions:
		var tris := Geometry2D.triangulate_polygon(poly)
		for t in range(0, tris.size(), 3):
			var a: Vector2 = poly[tris[t]]
			var b: Vector2 = poly[tris[t + 1]]
			var c: Vector2 = poly[tris[t + 2]]
			if (b - a).cross(c - a) > 0.0:        # Godot front faces are clockwise seen from the viewer (+z)
				var tmp := b; b = c; c = tmp
			for p in [a, b, c]:
				st.set_normal(Vector3(0, 0, 1))
				st.set_uv(uv_map.call(p))
				st.add_vertex(to_walls * Vector3(p.x, p.y, NICHE_Z))
	st.generate_tangents()
	var patch := MeshInstance3D.new()
	patch.name = "NichePatch"
	patch.mesh = st.commit()
	patch.material_override = plaster
	walls.add_child(patch)
	return plaster


func _fit_affine(pts: Array[Vector2], uvs: Array[Vector2]) -> Callable:
	if uvs.size() < 3:
		return func(p: Vector2) -> Vector2: return p
	# normal equations for u = a*x + b*y + c (same for v)
	var m := [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]
	var ru := [0.0, 0.0, 0.0]
	var rv := [0.0, 0.0, 0.0]
	for i in pts.size():
		var r := [pts[i].x, pts[i].y, 1.0]
		for a in 3:
			for b in 3:
				m[a][b] += r[a] * r[b]
			ru[a] += r[a] * uvs[i].x
			rv[a] += r[a] * uvs[i].y
	var cu := _solve3(m, ru)
	var cv := _solve3(m, rv)
	return func(p: Vector2) -> Vector2:
		return Vector2(cu[0] * p.x + cu[1] * p.y + cu[2], cv[0] * p.x + cv[1] * p.y + cv[2])


func _solve3(m: Array, r: Array) -> Array:
	var a := Basis(Vector3(m[0][0], m[1][0], m[2][0]), Vector3(m[0][1], m[1][1], m[2][1]), Vector3(m[0][2], m[1][2], m[2][2]))
	if absf(a.determinant()) < 1e-9:
		return [1.0, 0.0, 0.0]
	var x := a.inverse() * Vector3(r[0], r[1], r[2])
	return [x.x, x.y, x.z]


# ---------------------------------------------------------------- 3: frame and leaf
func _build_frame_and_leaf(door: MeshInstance3D) -> void:
	var paint := door.get_active_material(0)
	var glass := door.get_active_material(1)
	var metal := door.get_active_material(2)
	var frame := Node3D.new()
	frame.name = "DoorFrame"
	add_child(frame)
	_box(frame, Vector3(-OPEN_X, FLOOR_Y, NICHE_Z), Vector3(-LEAF_X, FRAME_TOP, -0.35), paint)
	_box(frame, Vector3(LEAF_X, FLOOR_Y, NICHE_Z), Vector3(OPEN_X, FRAME_TOP, -0.35), paint)
	_box(frame, Vector3(-OPEN_X, LEAF_TOP, NICHE_Z), Vector3(OPEN_X, FRAME_TOP, -0.35), paint)
	hinge = Node3D.new()
	hinge.name = "DoorHinge"
	hinge.position = Vector3(LEAF_X, 0, -0.40)
	add_child(hinge)
	var o := Vector3(-LEAF_X, 0, 0.40)               # leaf parts are given in house coordinates
	_box(hinge, Vector3(-LEAF_X, 0.70, -0.40) + o, Vector3(LEAF_X, LEAF_TOP, -0.35) + o, paint)
	_box(hinge, Vector3(0.05, 1.2, -0.36) + o, Vector3(0.19, 2.35, -0.345) + o, glass)
	_box(hinge, Vector3(0.05, 1.2, -0.405) + o, Vector3(0.19, 2.35, -0.39) + o, glass)
	# handle and plate: outside (as in build_house.py) and the same on the inside
	_box(hinge, Vector3(-0.36, 1.62, -0.35) + o, Vector3(-0.30, 1.66, -0.31) + o, metal)
	_box(hinge, Vector3(-0.40, 1.5, -0.35) + o, Vector3(-0.36, 1.75, -0.30) + o, metal)
	_box(hinge, Vector3(-0.36, 1.62, -0.44) + o, Vector3(-0.30, 1.66, -0.40) + o, metal)
	_box(hinge, Vector3(-0.40, 1.5, -0.45) + o, Vector3(-0.36, 1.75, -0.40) + o, metal)


func _box(parent: Node3D, a: Vector3, b: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = (b - a).abs()
	mi.mesh = bm
	mi.position = (a + b) / 2.0
	mi.material_override = m
	parent.add_child(mi)
	return mi


# ---------------------------------------------------------------- 4: hall
func _build_hall() -> void:
	var hall := Node3D.new()
	hall.name = "Hall"
	add_child(hall)
	var x0 := HALL.position.x
	var x1 := HALL.end.x
	var z0 := HALL.position.y
	var z1 := NICHE_Z - 0.002
	var floor_mat := _mat(Color(0.16, 0.1, 0.06), 0.6)
	var wall_mat := _mat(Color(0.32, 0.27, 0.2), 0.9)
	var dark_mat := _mat(Color(0.05, 0.04, 0.035), 0.9)
	var y0 := FLOOR_Y
	var y1 := HALL_TOP
	_quad(hall, [Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1)], Vector3.UP, floor_mat)
	_quad(hall, [Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1)], Vector3.DOWN, wall_mat)
	_quad(hall, [Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1)], Vector3.RIGHT, wall_mat)
	_quad(hall, [Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x1, y0, z1)], Vector3.LEFT, wall_mat)
	_quad(hall, [Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x0, y1, z0)], Vector3.BACK, wall_mat)
	# the inside of the front wall around the door (seen when looking out, keeps the house closed)
	for poly in [[Vector3(x0, y0, z1), Vector3(-OPEN_X, y0, z1), Vector3(-OPEN_X, y1, z1), Vector3(x0, y1, z1)],
			[Vector3(OPEN_X, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(OPEN_X, y1, z1)],
			[Vector3(-OPEN_X, FRAME_TOP, z1), Vector3(OPEN_X, FRAME_TOP, z1), Vector3(OPEN_X, y1, z1), Vector3(-OPEN_X, y1, z1)]]:
		_quad(hall, poly, Vector3.FORWARD, wall_mat)
	# a dark doorway further in, and a runner on the floor
	_quad(hall, [Vector3(-0.35, y0, z0 + 0.003), Vector3(0.35, y0, z0 + 0.003), Vector3(0.35, y0 + 2.05, z0 + 0.003),
		Vector3(-0.35, y0 + 2.05, z0 + 0.003)], Vector3.BACK, dark_mat)
	_quad(hall, [Vector3(-0.4, y0 + 0.004, z0 + 0.3), Vector3(0.4, y0 + 0.004, z0 + 0.3), Vector3(0.4, y0 + 0.004, -0.6),
		Vector3(-0.4, y0 + 0.004, -0.6)], Vector3.UP, _mat(Color(0.22, 0.06, 0.05), 0.95))
	var lamp := OmniLight3D.new()
	lamp.name = "HallLamp"
	lamp.position = Vector3(0.2, 2.75, -1.9)
	lamp.light_color = Color(1.0, 0.78, 0.5)
	lamp.light_energy = 0.7
	lamp.omni_range = 3.6
	lamp.omni_attenuation = 1.4
	lamp.shadow_enabled = true
	hall.add_child(lamp)
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 0.045; sm.height = 0.09
	bulb.mesh = sm
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1, 0.85, 0.6)
	glow.emission_enabled = true
	glow.emission = Color(1, 0.75, 0.45)
	glow.emission_energy_multiplier = 2.0
	bulb.material_override = glow
	bulb.position = lamp.position + Vector3(0, 0.1, 0)
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hall.add_child(bulb)


func _mat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


## One quad facing `n` (winding fixed here so the front face points along n).
func _quad(parent: Node3D, p: Array, n: Vector3, m: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri in [[0, 1, 2], [0, 2, 3]]:
		var a: Vector3 = p[tri[0]]
		var b: Vector3 = p[tri[1]]
		var c: Vector3 = p[tri[2]]
		if (b - a).cross(c - a).dot(n) > 0.0:        # clockwise seen from where n points
			var tmp := b; b = c; c = tmp
		for q in [a, b, c]:
			st.set_normal(n)
			st.set_uv(Vector2(q.x + q.z, q.y))
			st.add_vertex(q)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	parent.add_child(mi)
