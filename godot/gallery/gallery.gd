## Galeria Sztuki Mościska, inside the hall with the red roof. boisko.py lays that building out square
## to the axes and then places it whole, so everything here is in the building's own coordinates:
## the origin is on the facade at x 187 of that layout, +Z into the hall, the door at x = DOOR.
extends Node3D

const ART := "res://gallery/art/"
const HEIGHT := 2.90
const DOOR := 1.65
const CREAM := Color("fff0cb")
const INK := Color("251d19")
const GOLD := Color("ebbf72")
const LAMPS := [Vector2(-5.4, 3.5), Vector2(-0.5, 3.5), Vector2(4.4, 3.5)]      # ceiling panels, x and z

var oak := _finish("815039", "veneer", 1.2)
var dark := _finish("402a24", "veneer", 1.2)
var brass := _finish("ca9350")
var paper := _finish("f5e6bf")
var green := _finish("204642", "plaster", 1.5)
var red := _finish("792d32", "plaster", 1.5)
var charcoal := _finish("201d1a")
var gate: AnimatableBody3D
var visits: Node
var book: Interactable                                                        # the guest book by the door
var entry: Node3D                                                             # what is written in it


func start_visits() -> void:
	if Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--shots")):
		return
	visits = preload("res://gallery/visits.gd").new()
	visits.name = "Visits"
	add_child(visits)


func build(street: Node3D) -> void:
	var hall := street.find_child("Budynek przy boisku", true, false) as MeshInstance3D
	var entry := street.find_child("Wejście | stopnie, daszek i krata", true, false) as MeshInstance3D
	if not hall or not entry:
		push_warning("Gallery: missing hall or entry in street.glb")
		set_physics_process(false)
		return
	transform = hall.global_transform * Transform3D(Basis(), Vector3(187, 0.387, 20.6))
	brass.metallic = 0.55
	brass.roughness = 0.32
	_entrance(hall, entry)
	_room()
	_lamps()
	_hang_collection()
	_guest_book()


func _entrance(hall: MeshInstance3D, entry: MeshInstance3D) -> void:
	var facade := hall.get_active_material(0)
	var here := global_transform.affine_inverse()      # cut_mesh passes world coordinates
	StreetMaterials.cut_mesh(hall, func(_n, a, b, c):
		return maxf((here * a).z, maxf((here * b).z, (here * c).z)) < 0.01)
	var base := hall.get_parent().find_child("Ubytki na elewacji przy placu", true, false) as MeshInstance3D
	if base:
		StreetMaterials.cut_mesh(base, func(_n, a, b, c):
			return absf((here * ((a + b + c) / 3)).x - DOOR) < 0.72)
	# Keep the original tiled canopy and steps. Slide the barred door clear of the opening.
	var leaf := MeshInstance3D.new()
	leaf.mesh = entry.mesh
	entry.add_sibling(leaf)
	leaf.transform = entry.transform
	for i in entry.mesh.get_surface_count():
		leaf.set_surface_override_material(i, entry.get_active_material(i))
	var is_door := func(n, a, b, c):
		a = here * a
		b = here * b
		c = here * c
		if n == "Oksydowana krata":
			return minf(a.z, minf(b.z, c.z)) > -0.27 and maxf(a.y, maxf(b.y, c.y)) < 2.413
		return n == "WoodDark" or (n == "DarkTrim" and maxf(a.x, maxf(b.x, c.x)) < DOOR + 0.7)
	StreetMaterials.cut_mesh(entry, is_door, false)
	StreetMaterials.cut_mesh(leaf, func(n, a, b, c): return not is_door.call(n, a, b, c), false)
	gate = AnimatableBody3D.new()
	gate.name = "Grille"
	gate.position.x = DOOR
	add_child(gate)
	leaf.reparent(gate)
	_shape(gate, Vector3(0, 1.19, -0.12), Vector3(1.28, 2.38, 0.21))
	_box(gate, Vector3(0, 1.18, 0.01), Vector3(1.28, 2.36, 0.025), oak)
	for y in [0.17, 1.05, 2.19]:
		_box(gate, Vector3(0, y, 0.032), Vector3(1.28, 0.075, 0.024), dark)
	# Smooth collision over the three 12 cm risers for the walking capsule.
	_solid(self, Vector3(DOOR, -0.20, -0.53), Vector3(1.86, 0.40, 1.06))
	var ramp := _solid(self, Vector3(DOOR, -0.25, -1.42), Vector3(2.1, 0.15, 0.90))
	ramp.rotation.x = -atan(0.36 / 0.78)
	_solid(self, Vector3(DOOR, 2.52, -0.63), Vector3(1.94, 0.12, 1.26))
	# Match the existing exterior plaster on either side of the door and above it.
	for span in [Vector2(-8, DOOR - 0.64), Vector2(DOOR + 0.64, 7), Vector2(DOOR - 0.64, DOOR + 0.64)]:
		var low := 2.36 if span.x < DOOR and span.y > DOOR else -0.387
		var p := Vector3((span.x + span.y) / 2, (low + 2.963) / 2, 0.09)
		var size := Vector3(span.y - span.x, 2.963 - low, 0.18)
		_box(self, p, size, facade)
		_solid(self, p, size)
		_box(self, p + Vector3(0, 0, 0.1), Vector3(size.x, size.y, 0.025), green)
		if low < 0:
			_box(self, Vector3(p.x, 0.085, 0.22), Vector3(size.x, 0.17, 0.044), dark)
			_box(self, Vector3(p.x, 0.18, 0.22), Vector3(size.x, 0.014, 0.044), brass)
	_box(self, Vector3(-0.5, 2.83, 0.24), Vector3(14.6, 0.14, 0.08), dark)
	_box(self, Vector3(-0.5, 2.75, 0.23), Vector3(14.6, 0.02, 0.064), brass)
	for x in [DOOR - 0.66, DOOR + 0.66]:
		_box(self, Vector3(x, 1.2, 0.218), Vector3(0.09, 2.4, 0.06), dark)
	_box(self, Vector3(DOOR, 2.38, 0.218), Vector3(1.41, 0.09, 0.06), dark)
	var sign := _mount(Vector3(DOOR, 2.66, -1.31), PI)
	_box(sign, Vector3.ZERO, Vector3(3.84, 0.51, 0.075), brass)
	_box(sign, Vector3(0, 0, 0.04), Vector3(3.80, 0.47, 0.02), green)
	_label(sign, "G A L E R I A   S Z T U K I", 0.086, 0.199, CREAM, 0.055)
	_label(sign, "M  O  Ś  C  I  S  K  A", -0.125, 0.127, GOLD, 0.055)


func _physics_process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := to_local(cam.global_position)
	var near := absf(eye.x - DOOR) < 1.65 and absf(eye.z) < 2.5 and absf(eye.y - 1.45) < 2
	if visits and visits.actor:
		var guest := to_local(visits.actor.global_position)
		near = near or (absf(guest.x - DOOR) < 1.0 and absf(guest.z) < 2.0)
	var target := DOOR - 1.38 if near else DOOR
	if gate.position.x != target:
		gate.position.x = move_toward(gate.position.x, target, dt * 3.2)


func _room() -> void:
	var floor_mat := _finish("c5afa1", "floor", 1.2)
	var plaster := _finish("e3d8c6", "plaster", 1.6)
	for surface in [[-0.09, floor_mat], [HEIGHT + 0.09, plaster]]:
		var p := Vector3(-0.5, surface[0], 3.6)
		var size := Vector3(14.98, 0.18, 7.18)
		_box(self, p, size, surface[1])
		_solid(self, p, size)
	for wall in [[Vector3(-0.5, 0, 7), PI, 14.8, green],
			[Vector3(-7.8, 0, 3.6), PI / 2, 6.8, green],
			[Vector3(6.8, 0, 3.6), -PI / 2, 6.8, red]]:
		var panel := _mount(wall[0], wall[1])
		var p := Vector3(0, HEIGHT / 2, -0.09)
		var size := Vector3(wall[2], HEIGHT, 0.18)
		_box(panel, p, size, wall[3])
		_solid(panel, p, size)
		_box(panel, Vector3(0, 0.085, 0.022), Vector3(size.x, 0.17, 0.044), dark)
		_box(panel, Vector3(0, 0.18, 0.022), Vector3(size.x, 0.014, 0.044), brass)
		_box(panel, Vector3(0, 2.83, 0.04), Vector3(size.x, 0.14, 0.08), dark)
		_box(panel, Vector3(0, 2.75, 0.032), Vector3(size.x, 0.02, 0.064), brass)
	for x in [-3.65, 3.65]:
		var bench := _mount(Vector3(x, 0, 3.25), 0)
		for dx in [-0.84, 0.84]:
			_box(bench, Vector3(dx, 0.20, 0), Vector3(0.105, 0.40, 0.44), charcoal)
		for i in [-1, 0, 1]:
			_box(bench, Vector3(0, 0.43, i * 0.17), Vector3(2.15, 0.09, 0.16), oak)
		_solid(bench, Vector3(0, 0.235, 0), Vector3(2.15, 0.47, 0.5))
	var title := _mount(Vector3(-4.22, 1.58, 0.22), 0)
	_label(title, "G A L E R I A    S Z T U K I    M O Ś C I S K A", 0.51, 0.088, GOLD)
	_label(title, "Dziecko Boga", 0.08, 0.46, CREAM)
	_label(title, "Krzychu Manikowski   /   Retrospektywa", -0.38, 0.134, CREAM)
	_label(title, "Kurator wystawy   •   również Krzychu Manikowski", -0.6, 0.092, GOLD)
	var quote := _mount(Vector3(4.55, 1.55, 0.22), 0)
	_label(quote, "„Góra mnie pilnuje,\nrozumiesz, chuju złoty?”", 0.11, 0.245, CREAM)
	_label(quote, "K R Z Y C H U    M A N I K O W S K I", -0.41, 0.084, GOLD)
	var exit_sign := _mount(Vector3(DOOR, 2.6, 0.23), 0)
	_label(exit_sign, "↓   WYJŚCIE", 0, 0.11, CREAM)
	var clear := FogVolume.new()
	clear.position = Vector3(-0.5, HEIGHT / 2, 3.6)
	clear.size = Vector3(14.6, HEIGHT, 6.8)
	clear.material = FogMaterial.new()
	clear.material.density = -1.0
	add_child(clear)


## General light. The picture spots alone left the hall to the bounced light (SDFGI), which changes with
## the place of the camera and often gave black floor and walls.
func _lamps() -> void:
	var opal := StandardMaterial3D.new()
	opal.albedo_color = Color("fff3dc")
	opal.emission_enabled = true
	opal.emission = Color("ffe9c8")
	opal.emission_energy_multiplier = 1.6
	for p in LAMPS:
		_box(self, Vector3(p.x, HEIGHT - 0.03, p.y), Vector3(1.66, 0.06, 0.46), brass)
		var panel := _box(self, Vector3(p.x, HEIGHT - 0.055, p.y), Vector3(1.58, 0.03, 0.38), opal)
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var down := SpotLight3D.new()
		down.position = Vector3(p.x, HEIGHT - 0.09, p.y)
		down.rotation.x = -PI / 2
		down.spot_range = 6.5
		down.spot_angle = 82
		down.spot_attenuation = 0.35
		down.light_energy = 1.9
		down.light_size = 0.25
		down.shadow_enabled = true               # keeps the light inside the walls
		down.shadow_bias = 0.06
		down.shadow_normal_bias = 2.5
		var up := OmniLight3D.new()              # ceiling and the upper walls
		up.position = Vector3(p.x, HEIGHT - 0.75, p.y)
		up.omni_range = 4.8
		up.omni_attenuation = 0.8
		up.light_energy = 0.9
		for light: Light3D in [down, up]:
			light.light_color = Color("ffeacd")
			light.light_specular = 0.15
			light.distance_fade_enabled = true
			light.distance_fade_begin = 22.0
			light.distance_fade_shadow = 22.0
			light.distance_fade_length = 6.0
			add_child(light)
	var probe := ReflectionProbe.new()          # an even base for the corners, whatever the weather outside
	probe.position = Vector3(-0.5, HEIGHT / 2, 3.6)
	probe.size = Vector3(14.7, HEIGHT + 0.1, 6.9)
	probe.interior = true
	probe.box_projection = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.34, 0.31, 0.27)
	add_child(probe)


func _hang_collection() -> void:
	# UV windows keep the photographs untouched and omit the surrounding museum walls.
	_exhibit(Vector3(-7.8, 0, 1.98), PI / 2, "Modernist Fur-Hat Portrait of Krzychu",
		Rect2(0.081, 0.261, 0.858, 0.429), 1.41, "01   /   Ambasador w Chinach",
		"Do Chin wysłał już całą wieś.\nSam utknął u fotografa.\nKazali mu zdjąć czapkę.")
	_exhibit(Vector3(-7.8, 0, 5.18), PI / 2, "Surreal museum painting with umbrella and portrait",
		Rect2(0.080, 0.25, 0.904, 0.574), 1.44, "02   /   Pod okiem Opatrzności",
		"W lewym rogu oko Opatrzności.\nPo prawej Krzychu w spodniach.\nJedno i drugie widziano we wsi tylko raz.")
	_exhibit(Vector3(-4.84, 0, 7), PI, "Armored Portrait with a Familiar Smile",
		Rect2(0.01, 0.25, 0.926, 0.54), 1.48, "03   /   Rycerz spod GS-u",
		"Zbroja płytowa, stal hartowana.\nJedyny strój, w którym po imprezie\nwrócił do domu kompletnie ubrany.")
	_exhibit(Vector3(0, 0, 7), PI, "Pickle and thumbs-up at the flower market",
		Rect2(0.175, 0.012, 0.587, 0.90), 1.52, "04   /   Martwa natura z żywym ogórem",
		"Przyszedł po kwiaty na przeprosiny.\nWziął ogórka i numer do kwiaciarki.\nTeraz musi kupić dwa bukiety.")
	_exhibit(Vector3(4.21, 0, 7), PI, "Late Gothic Saint Anne and Virgin Relief",
		Rect2(0.012, 0.032, 0.971, 0.925), 1.52, "05   /   Dziecko Boga",
		"Święta Anna podaje jabłko Jezusowi.\nKrzychu z ostatniego rzędu już liczy,\nile z tego wyjdzie wina.")
	_exhibit(Vector3(6.8, 0, 5.78), -PI / 2, "Krzychu in a monochrome sculpture trio",
		Rect2(0, 0.175, 1, 0.725), 1.33, "06   /   Trzy Gracje z GS-u",
		"Jedna trzyma drugą, druga trzecią.\nPo usunięciu środkowej figury\ncała kompozycja idzie w pizdu.", true)
	_exhibit(Vector3(6.8, 0, 3.60), -PI / 2, "Patinated bust of Krzychu",
		Rect2(0.10, 0.178, 0.876, 0.573), 1.29, "07   /   Popiersie na zeszyt",
		"Rzeźbiarz zaczął od głowy.\nResztę dorobi, jak Krzychu\nodda za głowę.", true)
	_exhibit(Vector3(6.8, 0, 1.43), -PI / 2, "Museum statuette with a cheerful terracotta portrait",
		Rect2(0.16, 0.17, 0.641, 0.685), 1.33, "08   /   Święty od jutra",
		"Patron tych, co od jutra nie piją.\nFigurkę wypalono w piecu.\nModel wypalił się sam.", true)
	# No number: Krzychu says on Friday that there are eight works.
	_exhibit(Vector3(-1.48, 0, 0.2), 0, "KSU album cover by the village sign",
		Rect2(0, 0, 1, 1), 1.40, "Bonus   /   Trzy akordy, cztery zęby",
		"KSU: Krzychu, Spirytus, Uzębienie.\nDwa pierwsze grają do dziś.\nTrzecie spierdoliło w połowie trasy.", false,
		"Z lewej basista, co przyszedł tylko oddać wiertarkę. Z prawej ona: obiecali jej Jarocin, "
		+ "dowieźli pod tablicę. Strona A: trzy akordy i bełt. Strona B: pusta, bo kapela już leżała w rowie.")


## On a stand between the title and the door. On Friday errands.gd keeps the page blank until the end.
func _guest_book() -> void:
	var stand := _mount(Vector3(0.12, 0, 0.62), 0)
	stand.name = "GuestBook"
	_box(stand, Vector3(0, 0.03, 0), Vector3(0.46, 0.06, 0.40), dark)
	_box(stand, Vector3(0, 0.5, -0.02), Vector3(0.10, 0.92, 0.10), dark)
	_solid(stand, Vector3(0, 0.55, 0), Vector3(0.60, 1.10, 0.42))
	var top := _mount(Vector3(0, 1.02, 0), 0, stand)
	top.rotation.x = 0.40                               # leans towards the reader
	_box(top, Vector3.ZERO, Vector3(0.66, 0.03, 0.46), oak)
	_box(top, Vector3(0, 0.025, 0.222), Vector3(0.66, 0.035, 0.016), oak)
	_box(top, Vector3(0, 0.021, -0.01), Vector3(0.52, 0.012, 0.36), red)
	for side in [-1, 1]:
		_box(top, Vector3(0.123 * side, 0.038, -0.01), Vector3(0.242, 0.024, 0.335), paper).rotation.z = -0.05 * side
	_box(top, Vector3(0.29, 0.024, 0.05), Vector3(0.011, 0.011, 0.15), charcoal)
	entry = _mount(Vector3(0.123, 0.053, -0.04), 0, top)
	entry.rotation = Vector3(-PI / 2, 0.05, 0.05)
	_label(entry, "Byłem\npięć razy.\nSzósty raz\nnie wchodź.", 0, 0.034, Color("1f2f66"), 0.004)
	var sign := _mount(Vector3(0.12, 1.72, 0.22), 0)
	_label(sign, "Księga gości", 0.05, 0.13, GOLD)
	_label(sign, "Wpisywać się kulturalnie", -0.06, 0.055, CREAM)
	book = Interactable.new()
	book.name = "Book"
	book.kind = "read"
	book.title = "Księga gości"
	book.text = "„Byłem pięć razy. Szósty raz nie wchodź.”"
	book.reach = 2.4
	book.position = Vector3(0, 1.16, 0.02)
	stand.add_child(book)


func _exhibit(at: Vector3, yaw: float, file: String, crop: Rect2, height: float,
		title: String, caption: String, plinth := false, more := "") -> void:
	var stand := _mount(at, yaw)
	stand.name = title.get_slice(" ", 0)                # "01" to "08" or "Bonus", as in visits.gd
	var print_mat := StandardMaterial3D.new()
	var photo := load(ART + file + ".png") as Texture2D
	print_mat.albedo_texture = photo
	print_mat.uv1_scale = Vector3(crop.size.x, crop.size.y, 1)
	print_mat.uv1_offset = Vector3(crop.position.x, crop.position.y, 0)
	print_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	print_mat.metallic_specular = 0.08
	print_mat.emission_enabled = true
	print_mat.emission_texture = photo
	print_mat.emission_energy_multiplier = 0.38
	var width := height * photo.get_width() * crop.size.x / (photo.get_height() * crop.size.y)
	var z := 0.36 if plinth else 0.0
	var center := Vector3(0, 1.64, z)
	_box(stand, center + Vector3(0, 0, 0.04), Vector3(width + 0.16, height + 0.16, 0.08), dark)
	_box(stand, center + Vector3(0, 0, 0.08), Vector3(width + 0.104, height + 0.104, 0.02), brass)
	_box(stand, center + Vector3(0, 0, 0.09), Vector3(width + 0.068, height + 0.068, 0.02), charcoal)
	var art := MeshInstance3D.new()
	var canvas := QuadMesh.new()
	canvas.size = Vector2(width, height)
	canvas.material = print_mat
	art.mesh = canvas
	art.position = center + Vector3(0, 0, 0.103)
	stand.add_child(art)
	var bottom := center.y - height / 2 - 0.08
	if plinth:
		var size := Vector3(1.25, bottom, 0.68)
		_box(stand, Vector3(0, bottom / 2, 0.38), size, dark)
		_box(stand, Vector3(0, bottom - 0.027, 0.38), Vector3(1.30, 0.054, 0.73), oak)
		_solid(stand, Vector3(0, 1.18, 0.38), Vector3(size.x, 2.36, size.z))
	var plaque := _mount(Vector3(0, bottom - 0.244, 0.721 if plinth else 0.012), 0, stand)
	_box(plaque, Vector3.ZERO, Vector3(1.14, 0.328, 0.024), brass)
	_box(plaque, Vector3(0, 0, 0.013), Vector3(1.12, 0.31, 0.008), paper)
	_label(plaque, title, 0.1, 0.051, INK, 0.02)
	_label(plaque, caption, -0.04, 0.046, INK, 0.02)
	var note := Interactable.new()
	note.kind = "read"
	note.title = title
	note.text = (caption.replace("\n", " ") + " " + more).strip_edges()      # `more` does not fit the plaque
	note.prompt = "Przeczytaj opis"
	note.reach = 2.75
	note.position = Vector3(0, 1.18, plaque.position.z + 0.08)
	stand.add_child(note)
	var spot := SpotLight3D.new()
	spot.position = Vector3(0, HEIGHT - 0.17, z + 1.43)
	spot.rotation.x = -0.72
	spot.light_color = Color("ffe4bf")
	spot.light_energy = 3.2
	spot.light_specular = 0.15
	spot.spot_angle = 42
	spot.spot_angle_attenuation = 0.85
	spot.spot_range = 3.5
	spot.spot_attenuation = 0.7
	stand.add_child(spot)
	_box(stand, spot.position + Vector3(0, 0.09, 0), Vector3(0.085, 0.18, 0.085), charcoal)
	_box(stand, spot.position, Vector3(0.15, 0.15, 0.26), charcoal).rotation.x = spot.rotation.x
	_box(stand, spot.position - spot.basis.z * 0.133, Vector3(0.124, 0.124, 0.01), paper).rotation.x = spot.rotation.x


func _mount(at: Vector3, yaw: float, parent: Node3D = self) -> Node3D:
	var node := Node3D.new()
	node.position = at
	node.rotation.y = yaw
	parent.add_child(node)
	return node


func _finish(color: String, texture := "", scale := 1.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	if texture != "":
		mat.albedo_texture = load("res://shop/tex/" + texture + "_alb.png")
		mat.normal_enabled = true
		mat.normal_texture = load("res://shop/tex/" + texture + "_nor.png")
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3.ONE / scale
	return mat


func _box(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = mat
	mi.mesh = box
	mi.position = at
	parent.add_child(mi)
	return mi


func _shape(body: PhysicsBody3D, at: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	collider.position = at
	body.add_child(collider)


func _solid(parent: Node3D, at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	_shape(body, Vector3.ZERO, size)
	parent.add_child(body)
	return body


func _label(parent: Node3D, copy: String, y: float, height: float, color: Color, z := 0.0) -> void:
	var label := Label3D.new()
	label.position = Vector3(0, y, z)
	label.font_size = 24 if height < 0.08 else 64
	label.pixel_size = height / label.font_size
	label.text = copy
	label.modulate = color
	label.outline_size = 0
	label.double_sided = false
	parent.add_child(label)
