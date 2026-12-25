## The things that fit in the player's bag, as models: held up before his eyes when found
## (story/errands.gd) and laid out on the oilcloth (ui/bag/bag.gd). All are in their real size and lie
## face up. Names, descriptions and what he says when he tries to use them are in items.json, keyed by
## the name used in player.inventory. "said" is what he says when he does use one of the things that work
## (story/gear.gd), "voice" its recording in characters/player/voice; "use" is then his excuse for not using it now. A new thing needs an entry there and a model here; without them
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
		"zlotowka":
			for at in [Vector3(-0.019, 0, 0.004), Vector3(0.016, 0, -0.012), Vector3(0.012, 0.0024, 0.014)]:
				var coin := _part(thing, _disc(0.0118, 0.0022), at, steel)
				_print(coin, "1 ZŁ", Vector3(0, 0.0014, 0), 0.0075, Color(0.13, 0.13, 0.14)).rotation.y = at.x * 22.0
		"butelka":                                    # a stubby third of a litre, on its side
			var bottle := Node3D.new()
			bottle.rotation = Vector3(PI / 2, 0, 0)
			thing.add_child(bottle)
			var brown := _mat("4a2508", 0.07)
			_part(bottle, _lathe([Vector2(0, -0.088), Vector2(0.027, -0.088), Vector2(0.0305, -0.083), Vector2(0.0305, 0.018),
				Vector2(0.027, 0.034), Vector2(0.0165, 0.054), Vector2(0.0130, 0.066), Vector2(0.0126, 0.080),
				Vector2(0.0143, 0.081), Vector2(0.0143, 0.087), Vector2(0.0105, 0.088), Vector2(0.0100, 0.070)]), Vector3.ZERO, brown)
			_part(bottle, _lathe([Vector2(0.0308, -0.062), Vector2(0.0308, -0.006)]), Vector3.ZERO, _mat("d9cda8", 0.8))
			_part(bottle, _lathe([Vector2(0.0310, -0.052), Vector2(0.0310, -0.038)]), Vector3.ZERO, _mat("8f1d1a", 0.8))
		"wino":                                       # the village's cheapest, on its side, label up; three quarters of its size
			var flask := Node3D.new()
			flask.rotation.x = -PI / 2
			flask.scale = Vector3.ONE * 0.75
			thing.add_child(flask)
			_part(flask, _lathe([Vector2(0, -0.145), Vector2(0.034, -0.145), Vector2(0.0385, -0.139), Vector2(0.0385, 0.030),
				Vector2(0.034, 0.055), Vector2(0.0165, 0.088), Vector2(0.0140, 0.100), Vector2(0.0135, 0.128),
				Vector2(0.0158, 0.129), Vector2(0.0158, 0.136), Vector2(0.0140, 0.137)]), Vector3.ZERO, _mat("16301a", 0.06))
			_part(flask, _lathe([Vector2(0.0144, 0.104), Vector2(0.0146, 0.128), Vector2(0.0166, 0.1285), Vector2(0.0166, 0.140),
				Vector2(0.0150, 0.142), Vector2(0, 0.142)]), Vector3.ZERO, _mat("7c1518", 0.45))
			_part(flask, _lathe([Vector2(0.0389, -0.105), Vector2(0.0389, 0.012)]), Vector3.ZERO, _mat("d8d2c0", 0.85))
			_part(flask, _lathe([Vector2(0.0391, -0.082), Vector2(0.0391, -0.040)]), Vector3.ZERO, _mat("8b979b", 0.85))
			for side in 2:                                # the name can be read from both sides
				var turn := PI * side
				for words: Array in [["MGŁA", 0.018, -0.006], ["z Mościsk", 0.0095, -0.025], ["wino owocowe", 0.0062, -0.092]]:
					var ink := _print(flask, words[0], Vector3(sin(turn), 0, cos(turn)) * 0.0402 + Vector3.UP * words[2], words[1], Color("23292b"))
					ink.rotation = Vector3(0, turn, 0)
		"ogorki":
			var brine := _mat("8f9440", 0.35)
			var dill := _mat("3c5520", 0.9)
			for i in 7:
				var sprig := _part(thing, _box(0.0022, 0.075 - 0.006 * (i % 3), 0.0022), Vector3(0.0417 * cos(i * 2.1), -0.014 + 0.004 * (i % 4), 0.0417 * sin(i * 2.1)), dill)   # it is cloudy, only what touches the glass shows
				sprig.rotation = Vector3(0.12 * sin(i * 1.9), -i * 2.1, 0.0)
				sprig.rotate_object_local(Vector3.RIGHT, 0.2 * cos(i * 2.7))
			var clove := SphereMesh.new()
			clove.radius = 0.010
			clove.height = 0.017
			_part(thing, clove, Vector3(0.016, -0.050, 0.035), _mat("ece5cf", 0.5))
			_part(thing, _lathe([Vector2(0, -0.066), Vector2(0.040, -0.066), Vector2(0.0425, -0.060), Vector2(0.0425, 0.026), Vector2(0, 0.027)]), Vector3.ZERO, brine)
			_part(thing, _lathe([Vector2(0, -0.069), Vector2(0.041, -0.069), Vector2(0.0445, -0.063), Vector2(0.0445, 0.034),
				Vector2(0.0385, 0.052), Vector2(0.0385, 0.058)]), Vector3.ZERO, _glass("dfe9d8", 0.16))
			_part(thing, _lathe([Vector2(0.0405, 0.052), Vector2(0.0405, 0.067), Vector2(0.039, 0.069), Vector2(0, 0.069)]), Vector3.ZERO, gold)
			_print(thing, "OGÓRKI\n(sama woda)", Vector3(0, 0.0698, 0), 0.0105, Color("3a2408"))
		"majonez":
			var cream := _mat("f1e4b4", 0.3)
			_part(thing, _lathe([Vector2(0, -0.055), Vector2(0.034, -0.055), Vector2(0.0385, -0.050), Vector2(0.0385, 0.022),
				Vector2(0.034, 0.036), Vector2(0.034, 0.042)]), Vector3.ZERO, cream)
			_part(thing, _lathe([Vector2(0.0388, -0.040), Vector2(0.0388, 0.014)]), Vector3.ZERO, _mat("f6c21c", 0.45))
			_part(thing, _lathe([Vector2(0.0390, -0.030), Vector2(0.0390, -0.022)]), Vector3.ZERO, _mat("1f7a35", 0.45))
			_part(thing, _lathe([Vector2(0.0362, 0.036), Vector2(0.0362, 0.050), Vector2(0.0350, 0.052), Vector2(0, 0.052)]), Vector3.ZERO, _mat("1f7a35", 0.3, 0.2))
			_print(thing, "MAJONEZ\nduży", Vector3(0, 0.0528, 0), 0.0125, Color.WHITE)
		"znicz":
			_part(thing, _lathe([Vector2(0, -0.075), Vector2(0.026, -0.075), Vector2(0.0285, -0.071), Vector2(0.036, 0.012),
				Vector2(0.036, 0.030), Vector2(0.033, 0.034)]), Vector3.ZERO, _mat("8e0b0c", 0.08))
			_part(thing, _lathe([Vector2(0.0385, 0.030), Vector2(0.0385, 0.037), Vector2(0.030, 0.050), Vector2(0.0225, 0.055),
				Vector2(0.0225, 0.060), Vector2(0.012, 0.070), Vector2(0, 0.073)]), Vector3.ZERO, gold)
			for i in 6:
				_part(thing, _box(0.004, 0.010, 0.004), Vector3(0.0315 * cos(i * TAU / 6), 0.0445, 0.0315 * sin(i * TAU / 6)), _mat("1b1206", 0.9))
		"plama":                                      # what is left of a thrown jar
			var edge := PackedVector2Array()
			for i in 40:
				var a := TAU * i / 40.0
				edge.append(Vector2.from_angle(a) * (0.27 + 0.07 * sin(a * 3.0 + 1.0) + 0.045 * sin(a * 7.0) + 0.02 * sin(a * 11.0 + 2.0)))
			_part(thing, _slab(edge, 0.014, 0.0, 0.006), Vector3(0, 0.006, 0), _mat("f1e4b4", 0.22))
			for i in 9:
				var shard := _part(thing, _slab(PackedVector2Array([Vector2(-0.02, -0.012), Vector2(0.024, -0.004), Vector2(-0.004, 0.022)]), 0.003),
					Vector3(0.24 * cos(i * 2.3) * sqrt(i / 9.0), 0.018, 0.24 * sin(i * 2.3) * sqrt(i / 9.0)), _glass("e8efe6", 0.45))
				shard.rotation = Vector3(0.5 * sin(i * 1.3), i * 1.1, 0.5 * cos(i * 2.2))
			_part(thing, _lathe([Vector2(0.0362, -0.008), Vector2(0.0362, 0.006), Vector2(0.0350, 0.008), Vector2(0, 0.008)]),
				Vector3(0.20, 0.022, -0.12), _mat("1f7a35", 0.3, 0.2)).rotation.x = 0.25
		"telefon", "telefon_zdechly":
			var dark := _mat("17181b", 0.25)
			_part(thing, _slab(_rect(0.076, 0.156), 0.009, 0.011, 0.002), Vector3.ZERO, dark)
			_part(thing, _slab(_rect(0.070, 0.150), 0.001, 0.009), Vector3(0, 0.0043, 0), _mat("10222c" if what == "telefon" else "08090a", 0.12))
			if what == "telefon":
				_print(thing, "23:59", Vector3(0, 0.0052, -0.038), 0.021, Color("bfe9ff"))
				_print(thing, "wtorek", Vector3(0, 0.0052, -0.018), 0.009, Color("8fb4c4"))
				_print(thing, "1 nagranie", Vector3(0, 0.0052, 0.022), 0.010, Color("e2f1f5"))
		_:
			var news := _mat("cfcabb", 0.9)
			_part(thing, _box(0.12, 0.05, 0.08), Vector3.ZERO, news)
			_part(thing, _box(0.1204, 0.0504, 0.004), Vector3.ZERO, _mat("8a6b3c", 0.95))
			_part(thing, _box(0.004, 0.0504, 0.0804), Vector3.ZERO, _mat("8a6b3c", 0.95))
	return thing


## A small star of light that shows a small thing lying in the grass.
static func glint() -> MeshInstance3D:
	var star := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.22, 0.22)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var glow := GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	glow.gradient = Gradient.new()
	glow.gradient.offsets = [0.0, 0.18, 1.0]
	glow.gradient.colors = [Color(1, 0.97, 0.85), Color(0.55, 0.5, 0.36), Color.BLACK]
	mat.albedo_texture = glow
	quad.material = mat
	star.mesh = quad
	star.position.y = 0.16
	star.visibility_range_end = 45.0
	var tw := star.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	tw.tween_property(star, "scale", Vector3.ONE * 0.35, 0.8)
	tw.tween_property(star, "scale", Vector3.ONE, 0.5)
	tw.tween_interval(randf_range(0.3, 0.7))
	return star


static func _mat(color: String, roughness: float, metallic := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


static func _glass(color: String, alpha: float) -> StandardMaterial3D:
	var mat := _mat(color, 0.05)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color.a = alpha
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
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


## A round thing turned from `profile`: (radius, height) from the bottom up along the outside.
static func _lathe(profile: PackedVector2Array) -> ArrayMesh:
	const AROUND := 28
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var group := 0
	for k in profile.size() - 1:
		var along := (profile[k + 1] - profile[k]).normalized()
		if k > 0 and along.dot((profile[k] - profile[k - 1]).normalized()) < 0.75:
			group += 1                                # a real edge, not a curve
		tool.set_smooth_group(group)
		for i in AROUND:
			var ring: Array[Vector3] = []
			for at: Array in [[k, i], [k, i + 1], [k + 1, i + 1], [k + 1, i]]:
				var a: float = TAU * (at[1] % AROUND) / AROUND
				ring.append(Vector3(profile[at[0]].x * cos(a), profile[at[0]].y, profile[at[0]].x * sin(a)))
			for v in [0, 1, 2, 0, 2, 3]:
				tool.add_vertex(ring[v])
	tool.generate_normals()
	return tool.commit()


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
