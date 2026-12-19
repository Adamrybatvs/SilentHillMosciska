## Inside of GS shop no. 22 (shop/sklep_wnetrze.glb, built by build_shop_interior.py in world coordinates).
## After main.gd's _ready it cuts out of the street's meshes what would close the shop: the front wall
## of "Sklep" (both plaster surfaces of the front plane), the old door leaf of "Wejście sklepu" and the
## opaque sky-reflection glass of "Witryna i gablotka"; their trimesh collisions are rebuilt. The model
## brings a new front wall with real openings (outer face in the street's own "Front sklepu" material),
## glass, the room, and a hinged door that opens when the player or Marysia comes within 2.4 m, with a
## small bell over it. Its materials get the textures of shop/tex (TEXTURED: shop_textures.py sets with
## UVs in metres; "Labels": the printed-label atlas of shop_labels.py). Fluorescent tubes light the room
## with soft-shadowed spots, a VoxelGI baked when the shop loads gives the bounced light, a reflection
## probe replaces the sky reflections inside and a negative fog volume keeps the volumetric fog out.
extends Node3D

const MODEL := preload("res://shop/sklep_wnetrze.glb")
const FRONT_X := -146.30                      # everything of the street's front wall lies at x > this
const DOOR_BOX := AABB(Vector3(-146.30, 0.09, 7.24), Vector3(0.20, 2.455, 1.56))
const DOOR_CENTER := Vector3(-146.4, 1.0, 8.02)
const OPEN_ANGLE := -1.45                     # radians; negative swings the leaf into the shop
const OPEN_DISTANCE := 2.4
const LEAF_SIZE := Vector3(0.09, 2.42, 1.50)  # leaf in its own space: x across, y up, z from the hinge
const LAMPS := [Vector2(-148.4, 8.9), Vector2(-148.4, 13.4), Vector2(-151.0, 8.9), Vector2(-151.0, 13.4),
	Vector2(-154.3, 8.9), Vector2(-154.3, 13.4)]
const ROOM := AABB(Vector3(-155.56, 0.12, 6.35), Vector3(9.0, 2.83, 10.0))
const CEILING := 2.95
const COLLIDE := ["GS_Sciany", "GS_Podloga", "GS_Lada", "GS_Regaly", "GS_Wyposazenie", "GS_Szyby"]
const TEX := "res://shop/tex/"
## texture set and its repeat in metres (shop_textures.SIZES)
const SETS := {"floor": 1.2, "lamperia": 1.5, "plaster": 1.5, "walltile": 0.6, "veneer": 1.0, "laminate": 0.8,
	"steel": 0.5, "paint": 0.6, "pine": 1.0, "cardboard": 0.6}
## material -> [set, tint]: tint true keeps the imported colour as a multiplier, a Color multiplies by
## that, false uses the texture's own colour
const TEXTURED := {
	"Floor": ["floor", false], "WallLow": ["lamperia", false], "WallUp": ["plaster", false],
	"Reveal": ["plaster", false], "Ceiling": ["plaster", false], "Tile": ["walltile", false],
	"Veneer": ["veneer", false], "VeneerDark": ["veneer", Color(0.55, 0.5, 0.47)], "Laminate": ["laminate", false],
	"Metal": ["steel", true], "Steel": ["steel", true], "Crate": ["pine", false], "Cardboard": ["cardboard", false],
	"Enamel": ["paint", true], "ShelfGreen": ["paint", true], "ShelfGrey": ["paint", true],
	"FridgeBody": ["paint", true], "LampHousing": ["paint", true], "DoorBrown": ["paint", true],
	"Plastic": ["paint", true], "Skirting": ["paint", true], "DadoLine": ["paint", true],
	"CrateRed": ["paint", true], "CrateYellow": ["paint", true], "Dial": ["paint", true], "Cable": ["paint", true],
	"PriceStrip": ["paint", true],
}
const FOODS := {
	"Cheese": ["cheese", false, 2.8],
	"Sausage": ["sausage", false, 4.5],
	"SausageDark": ["sausage", Color(0.62, 0.52, 0.48), 4.5],
	"Ham": ["ham", false, 3.5],
	"Bread": ["bread", false, 3.2],
	"BreadDark": ["bread", Color(0.62, 0.54, 0.48), 3.2],
	"Potato": ["produce", true, 5.0],
	"Onion": ["produce", true, 5.0],
	"Apple": ["produce", true, 5.0],
	"Pot": ["produce", true, 4.0],
	"Leaf": ["produce", true, 6.0],
}

var main: Node
var model: Node3D
var leaf: Node3D
var angle := 0.0
var close_wait := 0.0
var was_closed := true
var bell: AudioStreamPlayer3D
var tubes: Array[SpotLight3D] = []
var gi: VoxelGI
var textured := {}               # material name -> the textured copy (shared by all surfaces)
var flicker := 0.0
var ready_done := false


func _ready() -> void:
	main = get_parent()
	await main.ready
	var shell := main.find_child("Sklep", true, false) as MeshInstance3D
	var entrance := main.find_child("Wejście sklepu", true, false) as MeshInstance3D
	var windows := main.find_child("Witryna i gablotka", true, false) as MeshInstance3D
	if shell == null or entrance == null or windows == null:
		push_warning("Shop: street meshes of the shop not found, the shop stays closed")
		return
	var front: Material = null
	for s in shell.mesh.get_surface_count():
		var src := shell.mesh.surface_get_material(s)
		if src and src.resource_name == "Front sklepu":
			front = shell.get_active_material(s)
	_cut(shell, func(n: String, a: Vector3, b: Vector3, c: Vector3) -> bool:
		return n in ["Tynk sklepu", "Front sklepu"] and minf(a.x, minf(b.x, c.x)) > FRONT_X \
			and maxf(a.y, maxf(b.y, c.y)) > 0.45)
	_cut(entrance, func(_n: String, a: Vector3, b: Vector3, c: Vector3) -> bool:
		return DOOR_BOX.has_point(a) and DOOR_BOX.has_point(b) and DOOR_BOX.has_point(c))
	_cut(windows, func(n: String, _a: Vector3, _b: Vector3, _c: Vector3) -> bool:
		return n == "Odbicie nieba")
	model = MODEL.instantiate()
	model.name = "Model"
	add_child(model)
	_fix_materials(front)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		if mi.name in COLLIDE:
			mi.create_trimesh_collision()
		if mi.name == "GS_Towary":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	leaf = model.find_child("GS_Drzwi", true, false)
	var body := StaticBody3D.new()
	body.name = "LeafBody"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = LEAF_SIZE
	shape.shape = box
	shape.position = Vector3(0, 0.11 + LEAF_SIZE.y / 2, LEAF_SIZE.z / 2)
	body.add_child(shape)
	leaf.add_child(body)
	_make_lights()
	bell = AudioStreamPlayer3D.new()
	bell.name = "Bell"
	bell.stream = _bell_sound()
	bell.position = Vector3(-146.62, 2.45, 7.4)
	bell.unit_size = 3.0
	bell.volume_db = -6.0
	add_child(bell)
	ready_done = true


## Rebuilds `mi` without the triangles `drop` returns true for (name of the surface's material and the
## triangle's three world corners), keeps its materials and rebuilds its trimesh collision.
func _cut(mi: MeshInstance3D, drop: Callable) -> void:
	var old: ArrayMesh = mi.mesh
	var xf := mi.global_transform
	var mesh := ArrayMesh.new()
	var active := []
	for s in old.get_surface_count():
		var src := old.surface_get_material(s)
		var n := src.resource_name if src else ""
		var arrays := old.surface_get_arrays(s)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			for i in v.size():
				idx.append(i)
		var keep := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			if not drop.call(n, xf * v[idx[t]], xf * v[idx[t + 1]], xf * v[idx[t + 2]]):
				keep.append(idx[t])
				keep.append(idx[t + 1])
				keep.append(idx[t + 2])
		if keep.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = keep
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, src)
		active.append(mi.get_active_material(s))
	mi.mesh = mesh
	for i in active.size():
		mi.set_surface_override_material(i, active[i])
	for child in mi.get_children():
		if child is StaticBody3D:
			mi.remove_child(child)
			child.free()
	mi.create_trimesh_collision()


func _fix_materials(front: Material) -> void:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if m == null:
				continue
			var n := m.resource_name
			if n == "ShopFront":
				if front:
					mi.set_surface_override_material(s, front)
				continue
			if mi.name == "GS_Szyby" and n == "Glass":
				# Soften the reflection of the wide ceiling lights on the shop window and door pane.
				var pane := _material(m)
				pane.roughness = 0.24
				pane.metallic_specular = 0.10
				pane.albedo_color = Color(0.80, 0.87, 0.87, 0.10)
				mi.set_surface_override_material(s, pane)
				continue
			if not textured.has(n):
				textured[n] = _material(m)
			mi.set_surface_override_material(s, textured[n])


func _tex(file: String) -> Texture2D:
	return load(TEX + file) as Texture2D


func _material(src: StandardMaterial3D) -> StandardMaterial3D:
	var n := src.resource_name
	var m := src.duplicate() as StandardMaterial3D
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if TEXTURED.has(n):
		var set_name: String = TEXTURED[n][0]
		var tint = TEXTURED[n][1]
		m.albedo_texture = _tex(set_name + "_alb.png")
		if tint is Color:
			m.albedo_color = tint
		elif not tint:
			m.albedo_color = Color.WHITE
		m.roughness_texture = _tex(set_name + "_rough.png")
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness = 1.0
		m.normal_enabled = true
		m.normal_texture = _tex(set_name + "_nor.png")
		m.normal_scale = 1.0
		var k := 1.0 / float(SETS[set_name])
		m.uv1_scale = Vector3(k, k, 1.0)
		return m
	if n == "Labels":
		m.albedo_texture = _tex("labels.png")
		m.albedo_color = Color.WHITE
		m.roughness = 0.42
		m.metallic_specular = 0.35
		return m
	if n.begins_with("BottleGlass_") or n.begins_with("Jar_"):
		# opaque stand-in for glass with something in it: deep tint, crisp clearcoat reflections
		var c := m.albedo_color
		m.albedo_color = Color(c.r * 0.52, c.g * 0.52, c.b * 0.52)
		m.roughness = 0.16
		m.metallic_specular = 0.55
		m.clearcoat_enabled = true
		m.clearcoat = 0.85
		m.clearcoat_roughness = 0.08
		return m
	if n.begins_with("Cap_") or n.begins_with("Lid_"):
		m.albedo_texture = _tex("paint_alb.png")
		m.roughness_texture = _tex("paint_rough.png")
		m.roughness = 0.55
		m.metallic_specular = 0.55
		m.uv1_scale = Vector3(1.0 / 0.6, 1.0 / 0.6, 1.0)
		return m
	if FOODS.has(n):
		var fs: Array = FOODS[n]
		var fset: String = fs[0]
		var alb := _tex(fset + "_alb.png")
		var rgh := _tex(fset + "_rough.png")
		var nor := _tex(fset + "_nor.png")
		if alb and rgh and nor:
			m.albedo_texture = alb
			m.roughness_texture = rgh
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
			m.roughness = 1.0
			m.normal_enabled = true
			m.normal_texture = nor
			m.normal_scale = 0.85 if fset != "produce" else 0.55
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			var sc: float = fs[2]
			m.uv1_scale = Vector3(sc, sc, sc)
			if fs[1] is Color:
				m.albedo_color = fs[1]
			elif not fs[1]:
				m.albedo_color = Color.WHITE
			if n == "Apple":
				m.roughness = 0.42
				m.clearcoat_enabled = true
				m.clearcoat = 0.45
				m.clearcoat_roughness = 0.22
			return m
	match n:
		"Glass":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.80, 0.87, 0.87, 0.11)
			m.roughness = 0.08
			m.metallic_specular = 0.28
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"Curtain":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.93, 0.93, 0.9, 0.55)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"Tube", "FridgeLight", "Display":
			m.emission_enabled = true
			m.emission_energy_multiplier = 2.35 if n == "Tube" else 1.25
		"Fat":
			m.roughness = 0.28
			m.metallic_specular = 0.48
			var pn := _tex("produce_nor.png")
			if pn:
				m.normal_enabled = true
				m.normal_texture = pn
				m.normal_scale = 0.35
				m.uv1_triplanar = true
				m.uv1_world_triplanar = true
				m.uv1_scale = Vector3(4.0, 4.0, 4.0)
	return m


func _make_lights() -> void:
	for p in LAMPS:
		var l := SpotLight3D.new()
		l.position = Vector3(p.x, CEILING - 0.11, p.y)
		l.rotation.x = -PI / 2
		l.spot_range = 5.0
		l.spot_angle = 82.0
		l.spot_attenuation = 0.35
		l.light_energy = 2.2
		l.light_color = Color(0.94, 0.97, 1.0)
		l.light_size = 0.28                      # soft shadows without oversized white specular discs on glass
		l.shadow_enabled = true
		l.shadow_blur = 1.6
		l.shadow_bias = 0.06
		l.shadow_normal_bias = 2.5
		l.light_specular = 0.20
		add_child(l)
		tubes.append(l)
		var up := OmniLight3D.new()            # open fittings also light the ceiling round them
		up.position = Vector3(p.x, CEILING - 0.3, p.y)
		up.omni_range = 2.4
		up.omni_attenuation = 1.6
		up.light_energy = 0.55
		up.light_color = l.light_color
		up.light_specular = 0.0
		add_child(up)
	var fridge := OmniLight3D.new()
	fridge.position = Vector3(-147.7, 1.1, 6.6)
	fridge.omni_range = 1.0
	fridge.light_energy = 0.6
	add_child(fridge)
	var probe := ReflectionProbe.new()
	probe.position = ROOM.get_center()
	probe.size = ROOM.size + Vector3(0.1, 0.1, 0.1)
	probe.interior = true
	probe.box_projection = true
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.18, 0.18, 0.17)
	probe.ambient_color_energy = 1.0
	add_child(probe)
	gi = VoxelGI.new()
	gi.position = ROOM.get_center() + Vector3(0.15, 0.1, 0)
	gi.size = ROOM.size + Vector3(0.6, 0.4, 0.4)
	gi.subdiv = VoxelGI.SUBDIV_128
	add_child(gi)
	var t := Time.get_ticks_msec()
	gi.bake(model, false)
	gi.data.interior = true
	gi.data.energy = 1.25
	gi.data.propagation = 0.82
	gi.data.bias = 1.5
	gi.data.normal_bias = 1.2
	print("Shop: VoxelGI baked in %d ms" % (Time.get_ticks_msec() - t))
	_make_decals()
	var clear := FogVolume.new()
	clear.position = ROOM.get_center()
	clear.size = ROOM.size
	clear.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	var fm := FogMaterial.new()
	fm.density = -1.0
	clear.material = fm
	add_child(clear)


## Dirt that makes the room lived in: a worn path from the door to the counter, grime along the foot
## of the counter and in corners, water stains on the ceiling, scuffs low on the wall by the door.
func _make_decals() -> void:
	var grime := _tex("decal_grime.png")
	var path := _tex("decal_path.png")
	var stain := _tex("decal_stain.png")
	var floor_y := ROOM.position.y
	# [texture, centre, size (x across, y projection depth, z along), yaw, roll]
	var list := [
		[path, Vector3(-149.6, floor_y, 9.3), Vector3(6.6, 0.3, 2.0), atan2(-2.4, -6.0), 0.0],
		[path, Vector3(-147.2, floor_y, 8.0), Vector3(1.6, 0.3, 1.3), 0.0, 0.0],
		[grime, Vector3(-152.75, floor_y, 10.8), Vector3(0.7, 0.3, 9.4), 0.0, 0.0],
		[grime, Vector3(-146.95, floor_y, 7.0), Vector3(1.0, 0.3, 1.2), 0.4, 0.0],
		[grime, Vector3(-149.6, floor_y, 15.4), Vector3(1.8, 0.3, 0.7), 0.0, 0.0],
		[grime, Vector3(-151.9, floor_y, 15.65), Vector3(2.2, 0.3, 0.6), 0.0, 0.0],
		[grime, Vector3(-147.1, floor_y, 10.7), Vector3(0.9, 0.3, 2.6), 0.0, 0.0],
		[grime, Vector3(-150.4, floor_y, 6.55), Vector3(4.6, 0.3, 0.5), 0.0, 0.0],
		[stain, Vector3(-150.4, CEILING, 12.6), Vector3(1.3, 0.3, 1.1), 0.7, PI],
		[stain, Vector3(-154.6, CEILING, 7.3), Vector3(0.8, 0.3, 0.9), 0.2, PI],
		[stain, Vector3(-147.4, CEILING, 15.6), Vector3(1.0, 0.3, 0.8), 1.3, PI],
		[grime, Vector3(-146.56, 0.45, 9.25), Vector3(0.7, 0.3, 0.9), 0.0, -PI / 2],
		[grime, Vector3(-146.56, 0.4, 6.75), Vector3(0.6, 0.3, 0.7), 0.0, -PI / 2],
	]
	for e in list:
		var d := Decal.new()
		d.texture_albedo = e[0]
		d.position = e[1]
		d.size = e[2]
		d.rotation = Vector3(0.0, e[3], e[4])
		d.upper_fade = 0.2
		d.lower_fade = 0.2
		d.cull_mask = 1
		add_child(d)


## A small brass shop bell: a few inharmonic partials with a fast decay, two strikes.
func _bell_sound() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 1.4)
	var data := PackedByteArray()
	data.resize(n * 2)
	var partials := [[2093.0, 1.0, 3.2], [2637.0, 0.55, 4.5], [3951.0, 0.35, 6.0], [5620.0, 0.2, 8.0]]
	for i in n:
		var t := float(i) / rate
		var s := 0.0
		for strike in [0.0, 0.17]:
			var u: float = t - strike
			if u < 0.0:
				continue
			var amp := 1.0 if strike == 0.0 else 0.6
			for p in partials:
				s += amp * float(p[1]) * sin(TAU * float(p[0]) * u) * exp(-float(p[2]) * u) * minf(1.0, u * 800.0)
		data.encode_s16(i * 2, int(clampf(s * 0.28, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w


func _physics_process(delta: float) -> void:
	if not ready_done:
		return
	var want := false
	var cam := get_viewport().get_camera_3d()
	var who: Array[Vector3] = []
	if cam:
		who.append(cam.global_position)
	var marysia := main.get_node_or_null("Marysia") as Node3D
	if marysia and marysia.visible:
		who.append(marysia.global_position)
	for p in who:
		if Vector2(p.x - DOOR_CENTER.x, p.z - DOOR_CENTER.z).length() < OPEN_DISTANCE and p.y < 3.5:
			want = true
	if want:
		close_wait = 1.2
	else:
		close_wait -= delta
	var target := OPEN_ANGLE if close_wait > 0.0 else 0.0
	if was_closed and target != 0.0:
		bell.play()
	angle = move_toward(angle, target, delta * (2.2 if target != 0.0 else 1.6))
	was_closed = absf(angle) < 0.01
	leaf.rotation.y = angle
	_flicker(delta)


## At night one tube near the back stutters now and then.
func _flicker(delta: float) -> void:
	var atm := main.get_node_or_null("Atmosphere")
	var night: bool = atm != null and String(atm.get("mode")) == "night"
	var l := tubes[4]
	if not night:
		l.light_energy = 2.2
		return
	flicker -= delta
	if flicker <= 0.0:
		flicker = randf_range(0.04, 0.12) if randf() < 0.35 else randf_range(1.5, 6.0)
		l.light_energy = randf_range(0.0, 0.6) if l.light_energy > 1.0 else 2.2


func is_open() -> bool:
	return absf(angle) > 1.0
