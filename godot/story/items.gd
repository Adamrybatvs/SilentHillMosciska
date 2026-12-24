## The things that fit in the player's bag, as models: held up before his eyes when found
## (story/errands.gd) and laid out on the oilcloth (ui/bag/bag.gd). All are in their real size and lie
## face up. Names, descriptions and what he says when he tries to use them are in items.json, keyed by
## the name used in player.inventory. A new thing needs an entry there and a model here; without them
## it shows as a parcel in newspaper.
extends RefCounted

static var texts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://story/items.json"))


static func model(what: String) -> Node3D:
	var thing := Node3D.new()
	var steel := _mat("c3c6c8", 0.32, 0.75)
	var gold := _mat("d0a24a", 0.32, 0.75)
	match what:
		"kapsel":
			var crimped := PackedVector2Array()
			for i in 84:
				crimped.append(Vector2.from_angle(TAU * i / 84.0) * (0.0152 + 0.0009 * cos(TAU * i / 4.0)))
			for at in [Vector3(-0.026, 0, 0), Vector3(0.022, 0, 0.012)]:
				var cap := _part(thing, _slab(crimped, 0.0055, 0.0, 0.0022), at, gold if at.x < 0 else _mat("a3262a", 0.35, 0.4))
				_print(cap, "PIWO", Vector3(0, 0.0029, 0), 0.0085, Color("3a1a10") if at.x < 0 else Color.WHITE).rotation.y = at.x * 20.0
		"lyzka":
			var bowl := SphereMesh.new()
			bowl.radius = 0.03
			bowl.height = 0.06
			_part(thing, bowl, Vector3(0.085, 0, 0), steel).scale = Vector3(1.4, 0.3, 0.9)
			var handle := PackedVector2Array([Vector2(-0.068, -0.0095), Vector2(-0.02, -0.0055), Vector2(0.05, -0.0045),
				Vector2(0.05, 0.0045), Vector2(-0.02, 0.0055), Vector2(-0.068, 0.0095)])
			_part(thing, _slab(handle, 0.0035, 0.006, 0.0012), Vector3(0, 0.002, 0), steel)
		"klucze":
			var ring := TorusMesh.new()
			ring.inner_radius = 0.0265
			ring.outer_radius = 0.0295
			_part(thing, ring, Vector3(0, 0.006, 0), steel)
			var blade := PackedVector2Array([Vector2(0.052, -0.004), Vector2(0.110, -0.004), Vector2(0.115, 0.0),
				Vector2(0.111, 0.0048), Vector2(0.105, 0.0022), Vector2(0.099, 0.0052), Vector2(0.092, 0.0020),
				Vector2(0.086, 0.0050), Vector2(0.079, 0.0030), Vector2(0.072, 0.0052), Vector2(0.052, 0.0052)])
			for i in 3:
				var key := Node3D.new()
				key.rotation.y = -0.6 + 0.6 * i
				key.position.y = 0.004 * i
				thing.add_child(key)
				var mat := gold if i == 1 else steel
				_part(key, _slab(blade, 0.0026, 0.0, 0.0005), Vector3.ZERO, mat)
				_part(key, _slab(_rect(0.032, 0.026), 0.003, 0.009, 0.0008), Vector3(0.040, 0, 0), mat)
				_part(key, _disc(0.0042, 0.0032), Vector3(0.029, 0, 0), _mat("241a14", 0.9))
		"twarog":
			var wedge := PackedVector2Array([Vector2(0, -0.075), Vector2(0.075, 0.058), Vector2(-0.075, 0.058)])
			_part(thing, _slab(wedge, 0.044, 0.024, 0.004), Vector3.ZERO, _mat("eceade", 0.5))
			_part(thing, _slab(_rect(0.088, 0.040), 0.001, 0.003), Vector3(0, 0.0222, 0.022), _mat("2a55a4", 0.4))
			_print(thing, "TWARÓG", Vector3(0, 0.0231, 0.015), 0.019, Color.WHITE)
			_print(thing, "klinek półtłusty", Vector3(0, 0.0231, 0.033), 0.009, Color.WHITE)
		"fajki":
			_part(thing, _box(0.058, 0.022, 0.09), Vector3.ZERO, _mat("eeeae0", 0.35))
			_part(thing, _box(0.0584, 0.0224, 0.034), Vector3(0, 0, -0.0282), _mat("a81f22", 0.35))
			_part(thing, _box(0.0586, 0.0226, 0.0012), Vector3(0, 0, -0.018), gold)
			_part(thing, _box(0.0584, 0.0224, 0.026), Vector3(0, 0, 0.0322), _mat("161616", 0.4))
			_print(thing, "MOCNE", Vector3(0, 0.0118, -0.030), 0.014, Color.WHITE)
			_print(thing, "20 szt.", Vector3(0, 0.0118, 0.002), 0.008, Color("333333"))
			_print(thing, "Palenie zabija.\nPowoli, jak PKS.", Vector3(0, 0.0118, 0.0322), 0.0068, Color.WHITE)
		"drobne":
			for i in 11:
				var at := Vector3(0.034 * cos(i * 2.4) * sqrt(i / 6.0), 0.0022 * (i % 4), 0.030 * sin(i * 2.4) * sqrt(i / 6.0))
				var coin := _part(thing, _disc(0.0085 + 0.0014 * (i % 3), 0.0021), at, gold if i % 3 else steel)
				coin.rotation = Vector3(0.10 * sin(i * 1.7), 0, 0.10 * cos(i * 2.9))
				_print(coin, ["2", "5", "10"][i % 3], Vector3(0, 0.0013, 0), 0.009, Color(0.16, 0.12, 0.06)).rotation.y = i * 1.3
		"telefon":
			var dark := _mat("17181b", 0.25)
			_part(thing, _slab(_rect(0.076, 0.156), 0.009, 0.011, 0.002), Vector3.ZERO, dark)
			_part(thing, _slab(_rect(0.070, 0.150), 0.001, 0.009), Vector3(0, 0.0043, 0), _mat("10222c", 0.12))
			_print(thing, "23:59", Vector3(0, 0.0052, -0.038), 0.021, Color("bfe9ff"))
			_print(thing, "wtorek", Vector3(0, 0.0052, -0.018), 0.009, Color("8fb4c4"))
			_print(thing, "1 nagranie", Vector3(0, 0.0052, 0.022), 0.010, Color("e2f1f5"))
		_:
			var news := _mat("cfcabb", 0.9)
			_part(thing, _box(0.12, 0.05, 0.08), Vector3.ZERO, news)
			_part(thing, _box(0.1204, 0.0504, 0.004), Vector3.ZERO, _mat("8a6b3c", 0.95))
			_part(thing, _box(0.004, 0.0504, 0.0804), Vector3.ZERO, _mat("8a6b3c", 0.95))
	return thing


static func _mat(color: String, roughness: float, metallic := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var box := BoxMesh.new()
	box.size = Vector3(x, y, z)
	return box


static func _disc(radius: float, height: float) -> CylinderMesh:
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = height
	disc.radial_segments = 24
	return disc


static func _rect(x: float, y: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(-x, -y) / 2, Vector2(x, -y) / 2, Vector2(x, y) / 2, Vector2(-x, y) / 2])


## A flat piece `height` thick cut along `outline` (seen from above), its corners rounded by about `corner`
## and its upper and lower edges bevelled.
static func _slab(outline: PackedVector2Array, height: float, corner := 0.0, bevel := 0.0) -> ArrayMesh:
	var n := outline.size()
	var line := PackedVector2Array()
	for i in n:
		var p := outline[i]
		if corner <= 0.0:
			line.append(p)
			continue
		var a := p + (outline[i - 1] - p).limit_length(minf(corner, p.distance_to(outline[i - 1]) * 0.45))
		var b := p + (outline[(i + 1) % n] - p).limit_length(minf(corner, p.distance_to(outline[(i + 1) % n]) * 0.45))
		for step in 7:
			line.append(a.bezier_interpolate(a.lerp(p, 0.55), b.lerp(p, 0.55), b, step / 6.0))
	n = line.size()
	if Geometry2D.is_polygon_clockwise(line):
		line.reverse()
	var inner := PackedVector2Array()
	for i in n:
		var along := (line[(i + 1) % n] - line[i - 1]).normalized()
		inner.append(line[i] + Vector2(-along.y, along.x) * bevel)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var levels := [[inner, -height / 2], [line, -height / 2 + bevel], [line, height / 2 - bevel], [inner, height / 2]]
	tool.set_smooth_group(0)
	for k in 3:
		for i in n:
			var quad: Array[Vector3] = []
			for at: Array in [[k, i], [k, (i + 1) % n], [k + 1, (i + 1) % n], [k + 1, i]]:
				var flat: Vector2 = levels[at[0]][0][at[1]]
				quad.append(Vector3(flat.x, levels[at[0]][1], flat.y))
			for v in [0, 1, 2, 0, 2, 3]:
				tool.add_vertex(quad[v])
	tool.set_smooth_group(1)
	var cap := Geometry2D.triangulate_polygon(inner)
	if cap.is_empty():
		push_error("The bevel is wider than a corner allows; the piece has no top.")
	for side: float in [-1.0, 1.0]:
		for i in range(0, cap.size(), 3):
			var tri: Array[Vector3] = []
			for v in 3:
				tri.append(Vector3(inner[cap[i + v]].x, side * height / 2, inner[cap[i + v]].y))
			if (tri[1] - tri[0]).cross(tri[2] - tri[0]).y * side > 0.0:     # front faces run clockwise
				tri.reverse()
			for v in tri:
				tool.add_vertex(v)
	tool.generate_normals()
	return tool.commit()


static func _part(parent: Node3D, mesh: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = mat
	part.position = at
	parent.add_child(part)
	return part


## Letters `tall` metres high, lying on the thing's upper side.
static func _print(parent: Node3D, text: String, at: Vector3, tall: float, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.outline_size = 0
	label.pixel_size = tall / 64.0
	label.modulate = color
	label.shaded = true
	label.position = at
	label.rotation.x = -PI / 2
	parent.add_child(label)
	return label
