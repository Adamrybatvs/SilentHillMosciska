## Opening DLC cutscene at the sharp forest bend (~22 s, no screen fades):
## The game's own PKS bus ("PEKIN") drives FROM Mościska past the forester's lodge,
## the silver VW Golf IV ("LEŚNICZY") hurtles out of the deep foggy forest,
## they collide bumper-to-front-corner WITHOUT overlapping inside each other,
## and the bus skids off the bend into a pine tree.
## Silences base game background music during the cutscene.
extends Node3D

const FLOOR_Y := 0.008
const CRASH_POINT := Vector2(674.2, -67.3)
const TREE_POS := Vector2(688.8, -65.2)

# Exact non-overlapping impact points along curve tangent T=(+0.572, -0.820) and normal N=(+0.820, +0.572).
# Bus half-length=4.725m, Golf half-length=2.08m => ~6.95m center-to-center bumper kiss (no interpenetration).
const BUS_IMPACT := Vector2(671.82, -63.12)
const GOLF_IMPACT := Vector2(674.84, -69.47)

# Diverging post-impact resting spots so the two wrecks separate cleanly after colliding.
const BUS_REST := Vector3(684.3, FLOOR_Y, -65.8)
const GOLF_REST := Vector3(670.2, FLOOR_Y + 0.04, -74.2)

const T_SHOT2 := 5.8
const T_SHOT3 := 10.6
const T_SHOT4 := 14.1
const T_IMPACT := 15.0
const T_TREE_HIT := 16.3
const T_SHOT5 := 18.2
const T_END := 22.0
const INTRO_MUSIC_PATH := "res://dlc_mosciska/intro_music.ogg"
const Things = preload("res://story/items.gd")
const FLASHLIGHT_NAME := "Latarka"
const Forester = preload("res://dlc_mosciska/lesniczy_actor.gd")
const ZenonDialogue := preload("res://dlc_mosciska/zenon_dialogue.gd")
const ZenonAmbush := preload("res://dlc_mosciska/zenon_ambush.gd")

var bus: Node3D
var golf: Node3D
var cam: Camera3D
var player: CharacterBody3D
var main_road_points: PackedVector2Array
var street_source: Node3D
var atmosphere: Node
var flashlight_locked := true
var driver_door: Node3D
var forester: Node3D
var zenon_dialogue: Node
var zenon_ambush: Node3D
var _registered_flashlight := false

var _elapsed := 0.0
var _active := true
var _finished := false
var _horn_played := false
var _screech_played := false
var _heartbeat_started := false
var _crash_played := false
var _tree_hit_played := false
var _sparks_spawned := false

var _canvas: CanvasLayer
var _top_bar: ColorRect
var _bot_bar: ColorRect
var _title_lbl: Label
var _hint_lbl: Label

var _bus_spots: Array[SpotLight3D] = []
var _golf_spots: Array[SpotLight3D] = []
var _audio_music: AudioStreamPlayer
var _audio_bus: AudioStreamPlayer
var _audio_heart: AudioStreamPlayer
var _audio_sfx: AudioStreamPlayer
var _audio_boom: AudioStreamPlayer
var _audio_horn: AudioStreamPlayer
var _base_soundtrack_nodes: Array[AudioStreamPlayer] = []
var _base_soundtrack_vols: Array[float] = []
var _smoke_bus: CPUParticles3D
var _smoke_golf: CPUParticles3D
var _sparks: CPUParticles3D
var _rng := RandomNumberGenerator.new()

var _bend_curve: PackedVector2Array = PackedVector2Array()
var _bus_path: PackedVector2Array = PackedVector2Array()
var _golf_path: PackedVector2Array = PackedVector2Array()
var _bus_impact_yaw := 0.96
var _golf_impact_yaw := -2.53


func setup(road_points: PackedVector2Array, street: Node3D) -> void:
	main_road_points = road_points
	street_source = street
	_rng.seed = 9182736


func _ready() -> void:
	_build_paths()
	_build_crash_tree()
	_spawn_vehicles()
	_build_effects()
	_build_audio()
	_build_ui()

	cam = Camera3D.new()
	cam.name = "CutsceneCamera"
	cam.fov = 58.0
	cam.near = 0.08
	cam.far = 900.0
	add_child(cam)

	_grab_player_and_start()
	zenon_dialogue = ZenonDialogue.new()
	add_child(zenon_dialogue)
	zenon_dialogue.setup(player, forester)
	zenon_ambush = ZenonAmbush.new()
	add_child(zenon_ambush)
	zenon_ambush.setup(player, forester)
	zenon_dialogue.encounter_finished.connect(zenon_ambush.start)


func _bezier(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, steps: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var u: float = 1.0 - t
		out.append(p0 * (u * u * u) + p1 * (3.0 * u * u * t) + p2 * (3.0 * u * t * t) + p3 * (t * t * t))
	return out


func _build_paths() -> void:
	_bend_curve = _bezier(Vector2(605.0, -15.0), Vector2(675.0, -15.0), Vector2(668.0, -118.0), Vector2(760.0, -124.0), 48)
	var curve2 := _bezier(Vector2(870.0, -120.0), Vector2(950.0, -108.0), Vector2(945.0, -20.0), Vector2(1060.0, -24.0), 32)

	# BUS drives FROM Mościska (west, x=415 past the forester's lodge at x=465) -> into Curve 1 -> BUS_IMPACT.
	_bus_path.clear()
	for x in [415.0, 440.0, 465.0, 490.0, 520.0, 550.0, 580.0, 600.0]:
		var px: float = float(x)
		var pz: float = -9.0 - (px - 420.0) * (6.0 / 185.0)
		_bus_path.append(Vector2(px, pz))
	for i in range(0, 22):
		_bus_path.append(_bend_curve[i])
	_bus_path.append(BUS_IMPACT)
	var b_last_dir: Vector2 = (_bus_path[_bus_path.size() - 1] - _bus_path[_bus_path.size() - 2]).normalized()
	_bus_impact_yaw = atan2(-b_last_dir.y, b_last_dir.x)

	# GOLF drives FROM the deep forest (east, x=1060) -> Curve 2 reversed -> straight -> Curve 1 reversed -> GOLF_IMPACT.
	_golf_path.clear()
	for i in range(curve2.size() - 1, -1, -1):
		_golf_path.append(curve2[i])
	for x in [850.0, 820.0, 790.0, 760.0]:
		_golf_path.append(Vector2(float(x), -124.5))
	for i in range(47, 25, -1):
		_golf_path.append(_bend_curve[i])
	_golf_path.append(GOLF_IMPACT)
	var g_last_dir: Vector2 = (_golf_path[_golf_path.size() - 1] - _golf_path[_golf_path.size() - 2]).normalized()
	_golf_impact_yaw = atan2(g_last_dir.x, g_last_dir.y)


func _build_crash_tree() -> void:
	var tree := Node3D.new()
	tree.name = "Drzewo wypadku"
	tree.position = Vector3(TREE_POS.x, FLOOR_Y, TREE_POS.y)
	add_child(tree)

	var bark := StandardMaterial3D.new()
	bark.albedo_texture = load("res://textures/proc_bark_alb.png")
	bark.normal_enabled = true
	bark.normal_texture = load("res://textures/proc_bark_nor.png")
	bark.roughness_texture = load("res://textures/proc_bark_rough.png")
	bark.albedo_color = Color(0.42, 0.35, 0.28)
	bark.roughness = 0.94

	var needles := StandardMaterial3D.new()
	needles.albedo_texture = load("res://textures/proc_foliage_alb.png")
	needles.normal_enabled = true
	needles.normal_texture = load("res://textures/proc_foliage_nor.png")
	needles.albedo_color = Color(0.18, 0.28, 0.22)
	needles.roughness = 0.96

	var trunk := MeshInstance3D.new()
	trunk.name = "Pień drzewa wypadku"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.42
	cyl.bottom_radius = 0.72
	cyl.height = 18.0
	cyl.radial_segments = 12
	trunk.mesh = cyl
	trunk.position.y = 9.0
	trunk.material_override = bark
	trunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	tree.add_child(trunk)

	for layer in [
		[4.6, 11.5, 6.2],
		[3.6, 14.8, 5.4],
		[2.5, 17.8, 4.6],
		[1.4, 20.5, 3.8],
	]:
		var larr: Array = layer
		var crown := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.12
		cone.bottom_radius = float(larr[0])
		cone.height = float(larr[2])
		cone.radial_segments = 10
		crown.mesh = cone
		crown.position.y = float(larr[1])
		crown.material_override = needles
		crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		tree.add_child(crown)

	var col := StaticBody3D.new()
	col.name = "Drzewo wypadku | kolizja"
	var sh := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.68
	cap.height = 18.0
	sh.shape = cap
	sh.position.y = 9.0
	col.add_child(sh)
	tree.add_child(col)


func _spawn_vehicles() -> void:
	# Reuse the existing bus model from the game! (Local +X is forward, +Z is passenger side.)
	var bus_script := load("res://story/bus.gd") as Script
	if bus_script != null:
		bus = bus_script.new() as Node3D
		bus.name = "Autobus_PEKIN"
		add_child(bus)
		var boards_var = bus.get("boards")
		if boards_var is Array:
			for b in boards_var:
				if b is Label3D:
					(b as Label3D).text = "PEKIN"
		for side in [-1.0, 1.0]:
			var spot := SpotLight3D.new()
			spot.name = "Reflektor autobusu"
			spot.light_color = Color(1.0, 0.90, 0.64)
			spot.light_energy = 9.5
			spot.light_volumetric_fog_energy = 2.4
			spot.spot_range = 48.0
			spot.spot_angle = 32.0
			spot.shadow_enabled = false
			spot.position = Vector3(4.85, 0.80, float(side) * 0.93)
			spot.rotation.y = -PI * 0.5
			spot.rotation.x = -0.05
			bus.add_child(spot)
			_bus_spots.append(spot)
		var bcol := StaticBody3D.new()
		bcol.name = "Autobus | kolizja"
		var bsh := CollisionShape3D.new()
		var bbox := BoxShape3D.new()
		bbox.size = Vector3(9.45, 2.95, 2.46)
		bsh.shape = bbox
		bsh.position = Vector3(0.0, 1.55, 0.0)
		bcol.add_child(bsh)
		bus.add_child(bcol)

	# Reuse the actual street car parked by the shop. Its local +X is the front.
	golf = _make_shop_car()
	if golf != null:
		add_child(golf)
		forester = Forester.new()
		forester.name = "Zenon K"
		forester.set_meta("display_name", "Zenon K")
		add_child(forester)
		for side in [-1.0, 1.0]:
			var gspot := SpotLight3D.new()
			gspot.name = "Reflektor samochodu"
			gspot.light_color = Color(0.95, 0.94, 0.82)
			gspot.light_energy = 7.0
			gspot.light_volumetric_fog_energy = 1.9
			gspot.spot_range = 36.0
			gspot.spot_angle = 28.0
			gspot.shadow_enabled = false
			gspot.position = Vector3(float(side) * 0.57, 0.69, 2.08)
			gspot.rotation.y = PI
			gspot.rotation.x = -0.04
			golf.add_child(gspot)
			_golf_spots.append(gspot)

func _make_shop_car() -> Node3D:
	if street_source == null:
		push_error("Brak sceny ulicy dla samochodu z okolicy sklepu.")
		return null
	var source := street_source.find_child("Auto klienta", true, false) as MeshInstance3D
	if source == null or source.mesh == null:
		push_error("Nie znaleziono modelu Auto klienta przy sklepie.")
		return null
	var car := Node3D.new()
	car.name = "Auto klienta | wrak"
	var bounds := source.mesh.get_aabb()
	var turn := Basis(Vector3.UP, -PI * 0.5)
	var base_center := Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	var visual_transform := Transform3D(turn, -(turn * base_center))
	_add_car_with_door(car, source, visual_transform)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(bounds.size.z, bounds.size.y, bounds.size.x)
	shape.shape = box
	shape.position.y = bounds.size.y * 0.5
	body.add_child(shape)
	car.add_child(body)
	return car

func _add_car_with_door(car: Node3D, source: MeshInstance3D, at: Transform3D) -> void:
	var shell := ArrayMesh.new()
	var door_mesh := ArrayMesh.new()
	for surface in source.mesh.get_surface_count():
		var arrays := source.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if indices.is_empty():
			indices.resize(vertices.size())
			for i in vertices.size():
				indices[i] = i
		var fixed := PackedInt32Array()
		var moving := PackedInt32Array()
		for i in range(0, indices.size() - 2, 3):
			var a := indices[i]
			var b := indices[i + 1]
			var c := indices[i + 2]
			var center: Vector3 = at * ((vertices[a] + vertices[b] + vertices[c]) / 3.0)
			var is_door := center.x > 0.60 and center.z > -0.34 and center.z < 0.92 and center.y > 0.35 and center.y < 1.40
			if is_door:
				moving.append(a)
				moving.append(b)
				moving.append(c)
			else:
				fixed.append(a)
				fixed.append(b)
				fixed.append(c)
		for pair in [[shell, fixed], [door_mesh, moving]]:
			var destination: ArrayMesh = pair[0]
			var subset: PackedInt32Array = pair[1]
			if subset.is_empty():
				continue
			var part_arrays := arrays.duplicate()
			part_arrays[Mesh.ARRAY_INDEX] = subset
			destination.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part_arrays)
			destination.surface_set_material(destination.get_surface_count() - 1, source.get_active_material(surface))
	var visual := MeshInstance3D.new()
	visual.mesh = shell
	visual.transform = at
	car.add_child(visual)
	driver_door = Node3D.new()
	driver_door.name = "Drzwi kierowcy"
	driver_door.position = Vector3(0.84, 0, 0.92)
	car.add_child(driver_door)
	var panel := MeshInstance3D.new()
	panel.mesh = door_mesh
	panel.transform = at
	panel.position -= driver_door.position
	driver_door.add_child(panel)


func _build_effects() -> void:
	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = 0.42
	puff_mesh.height = 0.84
	puff_mesh.radial_segments = 8
	puff_mesh.rings = 5

	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.albedo_color = Color(0.32, 0.34, 0.36, 0.55)
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.roughness = 1.0
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_smoke_bus = CPUParticles3D.new()
	_smoke_bus.name = "Dym autobusu"
	_smoke_bus.mesh = puff_mesh
	_smoke_bus.material_override = smoke_mat
	_smoke_bus.amount = 28
	_smoke_bus.lifetime = 3.5
	_smoke_bus.emitting = false
	_smoke_bus.direction = Vector3(0.15, 1.0, -0.1)
	_smoke_bus.spread = 28.0
	_smoke_bus.initial_velocity_min = 0.9
	_smoke_bus.initial_velocity_max = 1.9
	_smoke_bus.gravity = Vector3(0.15, 0.28, -0.08)
	_smoke_bus.scale_amount_min = 0.75
	_smoke_bus.scale_amount_max = 2.8
	_smoke_bus.position = Vector3(BUS_REST.x + 3.8, FLOOR_Y + 1.8, BUS_REST.z)
	add_child(_smoke_bus)

	_smoke_golf = CPUParticles3D.new()
	_smoke_golf.name = "Dym Golfa"
	_smoke_golf.mesh = puff_mesh
	_smoke_golf.material_override = smoke_mat
	_smoke_golf.amount = 20
	_smoke_golf.lifetime = 2.8
	_smoke_golf.emitting = false
	_smoke_golf.direction = Vector3(0.0, 1.0, 0.0)
	_smoke_golf.spread = 24.0
	_smoke_golf.initial_velocity_min = 0.7
	_smoke_golf.initial_velocity_max = 1.5
	_smoke_golf.gravity = Vector3(0.10, 0.22, -0.05)
	_smoke_golf.scale_amount_min = 0.55
	_smoke_golf.scale_amount_max = 1.85
	_smoke_golf.position = Vector3(GOLF_REST.x + 0.6, FLOOR_Y + 0.95, GOLF_REST.z + 0.8)
	add_child(_smoke_golf)

	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.10, 0.10, 0.24)
	var spark_mat := StandardMaterial3D.new()
	spark_mat.albedo_color = Color(1.0, 0.78, 0.28)
	spark_mat.emission_enabled = true
	spark_mat.emission = Color(1.0, 0.65, 0.16)
	spark_mat.emission_energy_multiplier = 4.8
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_sparks = CPUParticles3D.new()
	_sparks.name = "Iskry wypadku"
	_sparks.mesh = spark_mesh
	_sparks.material_override = spark_mat
	_sparks.amount = 52
	_sparks.lifetime = 1.0
	_sparks.one_shot = true
	_sparks.explosiveness = 0.96
	_sparks.emitting = false
	_sparks.direction = Vector3(0.0, 0.7, 0.0)
	_sparks.spread = 115.0
	_sparks.initial_velocity_min = 5.5
	_sparks.initial_velocity_max = 13.5
	_sparks.gravity = Vector3(0.0, -14.0, 0.0)
	_sparks.position = Vector3(CRASH_POINT.x, FLOOR_Y + 0.9, CRASH_POINT.y)
	add_child(_sparks)


func _build_audio() -> void:
	# The optional music file is supplied by the project owner.
	_audio_music = AudioStreamPlayer.new()
	_audio_music.name = "MuzykaCutscenki"
	_audio_music.bus = &"SFX"
	_audio_music.volume_db = -3.0
	if FileAccess.file_exists(INTRO_MUSIC_PATH):
		_audio_music.stream = AudioStreamOggVorbis.load_from_file(INTRO_MUSIC_PATH)
	add_child(_audio_music)

	# Real recorded bus engine/drive sound from the game.
	_audio_bus = AudioStreamPlayer.new()
	_audio_bus.name = "SilnikAutobusu"
	_audio_bus.bus = &"SFX"
	_audio_bus.volume_db = -6.0
	_audio_bus.stream = _bus_engine_without_dialogue()
	add_child(_audio_bus)

	# Real pounding heartbeat leading up to & following the crash.
	_audio_heart = AudioStreamPlayer.new()
	_audio_heart.name = "BicieSerca"
	_audio_heart.bus = &"SFX"
	_audio_heart.volume_db = -10.0
	_audio_heart.stream = load("res://audio/heartbeat.wav")
	add_child(_audio_heart)

	_audio_horn = AudioStreamPlayer.new()
	_audio_horn.bus = &"SFX"
	_audio_horn.volume_db = -5.0
	_audio_horn.stream = _make_horn_wav()
	add_child(_audio_horn)

	_audio_sfx = AudioStreamPlayer.new()
	_audio_sfx.bus = &"SFX"
	_audio_sfx.volume_db = -1.0
	add_child(_audio_sfx)

	_audio_boom = AudioStreamPlayer.new()
	_audio_boom.bus = &"SFX"
	_audio_boom.volume_db = 0.0
	add_child(_audio_boom)

func _bus_engine_without_dialogue() -> AudioStreamWAV:
	return AudioStreamWAV.load_from_file("res://dlc_mosciska/autobus_silnik.wav")


func _make_horn_wav() -> AudioStreamWAV:
	var rate := 22050
	var dur := 1.25
	var n := int(rate * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t: float = float(i) / float(rate)
		var env: float = clampf(t / 0.035, 0.0, 1.0) * clampf((dur - t) / 0.14, 0.0, 1.0)
		var w1: float = sin(TAU * 196.0 * t) + 0.35 * sin(TAU * 392.0 * t) + 0.15 * sin(TAU * 588.0 * t)
		var w2: float = sin(TAU * 246.9 * t) + 0.30 * sin(TAU * 493.8 * t)
		var s: float = tanh((w1 * 0.42 + w2 * 0.38) * 1.35) * env * 0.55
		var v: int = clampi(int(s * 32767.0), -32768, 32767)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav


func _make_screech_wav() -> AudioStreamWAV:
	var rate := 22050
	var dur := 1.05
	var n := int(rate * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4211
	var bp := 0.0
	for i in n:
		var t: float = float(i) / float(rate)
		var env: float = clampf(t / 0.05, 0.0, 1.0) * clampf((dur - t) / 0.14, 0.0, 1.0)
		var mod: float = sin(t * 24.0) * 95.0 + sin(t * 6.3) * 140.0
		var noise: float = rng.randf_range(-1.0, 1.0)
		bp = lerpf(bp, noise, 0.25)
		var squeal: float = sin(TAU * (1520.0 + mod) * t) * 0.30 + sin(TAU * (2110.0 - mod * 0.6) * t) * 0.20
		var s: float = tanh((squeal + (noise - bp) * 0.35) * 1.2) * env * 0.52
		var v: int = clampi(int(s * 32767.0), -32768, 32767)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav


func _make_crash_wav(heavy_wood: bool) -> AudioStreamWAV:
	var rate := 22050
	var dur := 1.85 if heavy_wood else 1.55
	var n := int(rate * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001 if heavy_wood else 7331
	var lp1 := 0.0
	var lp2 := 0.0
	for i in n:
		var t: float = float(i) / float(rate)
		var env: float = exp(-t * (2.2 if heavy_wood else 2.8))
		var noise: float = rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, noise, 0.09 if heavy_wood else 0.28)
		lp2 = lerpf(lp2, lp1, 0.08 if heavy_wood else 0.22)
		var sub: float = sin(TAU * (46.0 if heavy_wood else 66.0) * t * exp(-t * 1.8)) * exp(-t * 3.8) * 0.85
		var crunch: float = lp1 * 0.72 + lp2 * 0.55
		var detail := 0.0
		if heavy_wood:
			detail = noise * exp(-t * 9.0) * 0.42 + sin(TAU * 138.0 * t) * exp(-t * 7.5) * 0.35
		else:
			detail = (sin(TAU * 520.0 * t) * 0.22 + sin(TAU * 1190.0 * t) * 0.16 + sin(TAU * 2840.0 * t) * 0.10) * exp(-t * 5.8)
			if t > 0.06 and t < 0.75 and rng.randf() < 0.03:
				detail += rng.randf_range(-0.9, 0.9) * exp(-(t - 0.06) * 3.0)
		var s: float = tanh((sub + crunch + detail) * env * 1.45) * 0.88
		var v: int = clampi(int(s * 32767.0), -32768, 32767)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav


func _build_ui() -> void:
	_canvas = CanvasLayer.new()
	_canvas.name = "CutsceneUI"
	_canvas.layer = 20
	add_child(_canvas)

	_top_bar = ColorRect.new()
	_top_bar.color = Color(0.0, 0.0, 0.0, 1.0)
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.offset_bottom = 78.0
	_canvas.add_child(_top_bar)

	_bot_bar = ColorRect.new()
	_bot_bar.color = Color(0.0, 0.0, 0.0, 1.0)
	_bot_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bot_bar.offset_top = -78.0
	_canvas.add_child(_bot_bar)

	_title_lbl = Label.new()
	_title_lbl.text = "MOŚCISKA  —  LAS"
	_title_lbl.add_theme_font_size_override("font_size", 42)
	_title_lbl.add_theme_color_override("font_color", Color(0.92, 0.90, 0.85, 0.0))
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_title_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_title_lbl.offset_top = 108.0
	_canvas.add_child(_title_lbl)

	_hint_lbl = Label.new()
	_hint_lbl.text = "Spacja / Enter / Esc — pomiń"
	_hint_lbl.add_theme_font_size_override("font_size", 18)
	_hint_lbl.add_theme_color_override("font_color", Color(0.82, 0.82, 0.80, 0.78))
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint_lbl.offset_left = -310.0
	_hint_lbl.offset_right = -24.0
	_hint_lbl.offset_top = -48.0
	_hint_lbl.offset_bottom = -16.0
	_canvas.add_child(_hint_lbl)


func _suppress_base_music(mute: bool) -> void:
	# Stop / silence the base game's soundtrack (day_music, farmyard, dogs, fog_music, etc.) during cutscene.
	var parent_node := get_parent()
	if parent_node == null:
		return
	var grand := parent_node.get_parent()
	if grand == null:
		return
	if mute:
		_base_soundtrack_nodes.clear()
		_base_soundtrack_vols.clear()
		for node in grand.find_children("*", "AudioStreamPlayer", true, false):
			var ap := node as AudioStreamPlayer
			if ap == null or is_ancestor_of(ap):
				continue
			var n := String(ap.name)
			if n in ["day_music", "day_farmyard", "day_dogs", "fog_music", "fog_whispers", "fog_distant_voices", "night_music", "night_whispers", "night_moan"]:
				_base_soundtrack_nodes.append(ap)
				_base_soundtrack_vols.append(ap.volume_db)
				ap.volume_db = -80.0
				ap.stream_paused = true
	else:
		for i in _base_soundtrack_nodes.size():
			var ap := _base_soundtrack_nodes[i]
			if is_instance_valid(ap):
				ap.stream_paused = false
				ap.volume_db = _base_soundtrack_vols[i]


func _grab_player_and_start() -> void:
	var parent_node := get_parent()
	if parent_node != null:
		var grand := parent_node.get_parent()
		if grand != null:
			player = grand.get_node_or_null("Player") as CharacterBody3D
			atmosphere = grand.get_node_or_null("Atmosphere")
			if atmosphere != null and atmosphere.has_method("set_mode"):
				atmosphere.call("set_mode", "night")
			if atmosphere != null and atmosphere.has_method("set_flashlight"):
				atmosphere.call("set_flashlight", false)
	if player != null:
		# Hide first-person held visuals for this DLC scene.
		var player_camera := player.get("cam") as Camera3D
		if player_camera != null:
			for child in player_camera.get_children():
				if child is Node3D and not child.find_children("*", "GeometryInstance3D", true, false).is_empty():
					(child as Node3D).visible = false
					child.process_mode = Node.PROCESS_MODE_DISABLED
		player.set_physics_process(false)
		player.set_process_input(false)
	if cam != null:
		cam.make_current()
	_suppress_base_music(true)
	if DisplayServer.get_name() != "headless":
		if _audio_music != null and _audio_music.stream != null:
			_audio_music.play()
		if _audio_bus != null and _audio_bus.stream != null:
			_audio_bus.play(0.0)
	_update_scene(0.0)


func _input(event: InputEvent) -> void:
	if flashlight_locked and event is InputEventKey and event.keycode == KEY_Q:
		get_viewport().set_input_as_handled()
		return
	if not _active or _finished:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var code: int = event.keycode
		if code == KEY_SPACE or code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_ESCAPE:
			_finish_cutscene()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if flashlight_locked and is_instance_valid(atmosphere) and atmosphere.get("torch_on") == true:
		atmosphere.call("set_flashlight", false)
	if _finished:
		if not get_tree().paused and is_instance_valid(forester) and is_instance_valid(player) and not bool(zenon_ambush.get("active")) and not bool(zenon_ambush.get("resolved")):
			forester.call("watch", player.global_position + Vector3.UP * 1.65, delta)
		_refresh_bag_flashlight()
		_flicker_wreck_lights(delta)
		return
	_elapsed += delta
	if _elapsed >= T_END:
		_finish_cutscene()
		return
	# Keep base soundtrack silenced throughout the entire cutscene (in case Atmosphere finishes fading in).
	for ap in _base_soundtrack_nodes:
		if is_instance_valid(ap) and not ap.stream_paused:
			ap.stream_paused = true
			ap.volume_db = -80.0
	_update_scene(_elapsed)


func _sample_poly(poly: PackedVector2Array, u: float) -> Dictionary:
	var clamped: float = clampf(u, 0.0, 1.0)
	var fidx: float = clamped * float(poly.size() - 1)
	var i0: int = clampi(int(floor(fidx)), 0, poly.size() - 2)
	var frac: float = fidx - float(i0)
	var pos: Vector2 = poly[i0].lerp(poly[i0 + 1], frac)
	var dir: Vector2 = (poly[i0 + 1] - poly[i0]).normalized()
	return {"pos": pos, "dir": dir}


func _update_scene(t: float) -> void:
	if DisplayServer.get_name() != "headless":
		if t < T_IMPACT and _audio_bus != null and _audio_bus.stream != null and not _audio_bus.playing:
			_audio_bus.play(0.0)

	if t >= 11.4 and not _heartbeat_started:
		_heartbeat_started = true
		if DisplayServer.get_name() != "headless" and _audio_heart != null and _audio_heart.stream != null:
			_audio_heart.play()
	if t >= 12.1 and not _horn_played:
		_horn_played = true
		if DisplayServer.get_name() != "headless" and _audio_horn != null:
			_audio_horn.play()
	if t >= 14.05 and not _screech_played:
		_screech_played = true
		if DisplayServer.get_name() != "headless" and _audio_sfx != null:
			_audio_sfx.stream = _make_screech_wav()
			_audio_sfx.play()
	if t >= T_IMPACT and not _crash_played:
		_crash_played = true
		if _audio_bus != null:
			_audio_bus.stop()
		if DisplayServer.get_name() != "headless" and _audio_sfx != null:
			_audio_sfx.stream = _make_crash_wav(false)
			_audio_sfx.play()
		if not _sparks_spawned and _sparks != null:
			_sparks_spawned = true
			_sparks.restart()
			_sparks.emitting = true
		if _smoke_golf != null:
			_smoke_golf.emitting = true
	if t >= T_TREE_HIT and not _tree_hit_played:
		_tree_hit_played = true
		if DisplayServer.get_name() != "headless" and _audio_boom != null:
			_audio_boom.stream = _make_crash_wav(true)
			_audio_boom.play()
		if _smoke_bus != null:
			_smoke_bus.emitting = true

	# Vehicle positions & rotations — strictly bumper-to-bumper contact, NO interpenetration!
	if t < T_IMPACT:
		var u: float = clampf(t / T_IMPACT, 0.0, 1.0)
		var b_info: Dictionary = _sample_poly(_bus_path, u)
		var b_pos: Vector2 = b_info["pos"]
		var b_dir: Vector2 = b_info["dir"]
		if bus != null:
			bus.position = Vector3(b_pos.x, FLOOR_Y, b_pos.y)
			bus.rotation = Vector3(0.0, atan2(-b_dir.y, b_dir.x), 0.0)
			if bus.has_method("animate"):
				bus.call("animate", t * 11.5, 0.0)

		var g_info: Dictionary = _sample_poly(_golf_path, u)
		var g_pos: Vector2 = g_info["pos"]
		var g_dir: Vector2 = g_info["dir"]
		if golf != null:
			golf.position = Vector3(g_pos.x, FLOOR_Y + 0.03, g_pos.y)
			golf.rotation = Vector3(0.0, atan2(g_dir.x, g_dir.y), 0.0)
	else:
		# Diverging rebounds: Golf kicks north-west to GOLF_REST while Bus skids east-south-east into the tree.
		var gt: float = clampf((t - T_IMPACT) / 1.35, 0.0, 1.0)
		var g_ease: float = 1.0 - pow(1.0 - gt, 3.0)
		if golf != null:
			golf.position = Vector3(GOLF_IMPACT.x, FLOOR_Y + 0.03, GOLF_IMPACT.y).lerp(GOLF_REST, g_ease)
			golf.rotation = Vector3(-0.03 * g_ease, lerpf(_golf_impact_yaw, -0.58, g_ease), 0.04 * g_ease)

		if bus != null:
			if t < T_TREE_HIT:
				var bt: float = (t - T_IMPACT) / (T_TREE_HIT - T_IMPACT)
				var b_ease: float = 1.0 - pow(1.0 - bt, 2.0)
				bus.position = Vector3(BUS_IMPACT.x, FLOOR_Y, BUS_IMPACT.y).lerp(BUS_REST, b_ease)
				bus.rotation = Vector3(0.0, lerpf(_bus_impact_yaw, -0.14, b_ease), 0.0)
			else:
				var settle: float = clampf((t - T_TREE_HIT) / 0.65, 0.0, 1.0)
				var jolt: float = sin(settle * PI) * (1.0 - settle)
				bus.position = BUS_REST + Vector3(-0.34 * jolt, 0.0, 0.0)
				bus.rotation = Vector3(0.03 * settle, -0.14, -0.045 * settle - 0.06 * jolt)

	_update_forester(t)
	# Camera shots — NO black screen fades!
	var shake := Vector3.ZERO
	if t >= T_IMPACT and t < T_IMPACT + 0.50:
		var s: float = (1.0 - (t - T_IMPACT) / 0.50) * 0.44
		shake = Vector3(_rng.randf_range(-s, s), _rng.randf_range(-s, s), _rng.randf_range(-s, s))
	elif t >= T_TREE_HIT and t < T_TREE_HIT + 0.55:
		var s2: float = (1.0 - (t - T_TREE_HIT) / 0.55) * 0.58
		shake = Vector3(_rng.randf_range(-s2, s2), _rng.randf_range(-s2, s2), _rng.randf_range(-s2, s2))

	if cam != null:
		if t < T_SHOT2:
			var p: float = t / T_SHOT2
			cam.position = Vector3(490.0, 2.8, -2.5).lerp(Vector3(568.0, 2.6, -5.5), p)
			var look_b: Vector3 = bus.position + Vector3(0.0, 1.7, 0.0) if bus != null else Vector3(465.0, 1.7, -10.0)
			cam.look_at(look_b, Vector3.UP)
			cam.fov = 56.0
		elif t < T_SHOT3:
			var p: float = (t - T_SHOT2) / (T_SHOT3 - T_SHOT2)
			cam.position = Vector3(825.0, 2.2, -110.0).lerp(Vector3(730.0, 2.0, -108.0), p)
			var look_g: Vector3 = golf.position + Vector3(0.0, 0.9, 0.0) if golf != null else Vector3(860.0, 1.0, -120.0)
			cam.look_at(look_g, Vector3.UP)
			cam.fov = 54.0
		elif t < T_SHOT4:
			var p: float = (t - T_SHOT3) / (T_SHOT4 - T_SHOT3)
			cam.position = Vector3(662.0, 1.7, -58.0).lerp(Vector3(666.0, 1.85, -62.0), p)
			var look_b2: Vector3 = bus.position + Vector3(0.0, 1.65, 0.0) if bus != null else Vector3(620.0, 1.6, -20.0)
			cam.look_at(look_b2, Vector3.UP)
			cam.fov = 54.0
		elif t < 16.8:
			var p: float = (t - T_SHOT4) / (T_SHOT5 - T_SHOT4)
			cam.position = Vector3(650.0, 4.9, -46.0).lerp(Vector3(655.0, 3.8, -50.0), p) + shake
			cam.look_at(Vector3(CRASH_POINT.x + 4.5, 1.4, CRASH_POINT.y + 0.8), Vector3.UP)
			cam.fov = 62.0
		elif t < 20.8 and golf != null:
			var p := smoothstep(16.8, 20.8, t)
			cam.global_position = golf.to_global(Vector3(4.0, 1.65, 2.3).lerp(Vector3(4.5, 1.75, 0.9), p))
			var focus := golf.to_global(Vector3(0.65, 1.0, 0.10).lerp(Vector3(2.7, 1.15, -0.65), p))
			cam.look_at(focus, Vector3.UP)
			cam.fov = 52.0
		else:
			var p: float = clampf((t - 20.8) / (T_END - 20.8), 0.0, 1.0)
			cam.position = Vector3(658.0, 2.6, -63.0).lerp(Vector3(663.5, 1.9, -68.0), p)
			cam.look_at(GOLF_REST.lerp(BUS_REST, p * 0.68) + Vector3(0.0, 1.15, 0.0), Vector3.UP)
			cam.fov = 58.0

	var title_a: float = clampf(t / 1.0, 0.0, 1.0) * clampf((4.4 - t) / 1.0, 0.0, 1.0)
	_title_lbl.add_theme_color_override("font_color", Color(0.92, 0.90, 0.85, title_a))

func _update_forester(t: float) -> void:
	if golf == null or forester == null:
		return
	var opening := smoothstep(16.65, 17.4, t)
	if driver_door != null:
		driver_door.rotation.y = -1.12 * opening
	forester.visible = t >= 16.75
	var swivel := smoothstep(16.85, 17.8, t)
	var exit := smoothstep(17.25, 18.5, t)
	var step := smoothstep(18.5, 20.8, t)
	var seated := 1.0 - smoothstep(17.55, 18.65, t)
	var walking := smoothstep(18.1, 18.65, t) * (1.0 - smoothstep(20.3, 20.9, t))
	var local := Vector3(0.34, 0, 0.12).lerp(Vector3(1.7, 0, 0.05), exit)
	local = local.lerp(Vector3(3.1, 0, -0.8), step)
	forester.global_position = golf.to_global(local)
	forester.global_position.y = FLOOR_Y + 0.015
	var yaw := golf.global_rotation.y + PI * 0.5 * swivel
	if bus != null:
		var toward_bus := bus.global_position - forester.global_position
		var bus_yaw := atan2(toward_bus.x, toward_bus.z)
		yaw = lerp_angle(yaw, bus_yaw, smoothstep(20.3, 21.9, t))
	forester.global_rotation = Vector3(0, yaw, 0)
	forester.call("pose", seated, walking, (t - 18.1) * 8.5, 0.0)


func _flicker_wreck_lights(_delta: float) -> void:
	var t_now: float = float(Time.get_ticks_msec()) * 0.001
	var flicker_g: float = 0.25 if sin(t_now * 19.0) * cos(t_now * 7.3) > 0.35 else 4.2
	for i in _golf_spots.size():
		_golf_spots[i].light_energy = flicker_g if i == 0 else 0.0
	var flicker_b: float = 1.6 if sin(t_now * 11.0 + 1.2) > -0.4 else 5.2
	for i in _bus_spots.size():
		_bus_spots[i].light_energy = flicker_b if i == 1 else 0.4


func _finish_cutscene() -> void:
	if _finished:
		return
	_finished = true
	_active = false
	# The bag pauses the world while open. Its flashlight model still needs updating.
	process_mode = Node.PROCESS_MODE_ALWAYS
	if atmosphere != null and atmosphere.has_method("set_mode"):
		atmosphere.call("set_mode", "night")

	for ap in [_audio_music, _audio_bus, _audio_heart]:
		if ap != null:
			var tw := create_tween()
			tw.tween_property(ap, "volume_db", -50.0, 1.4)
			tw.tween_callback(ap.stop)

	# Keep base soundtrack silenced so the forest feels quiet & tense after the crash (or toggleable with N/T).
	if golf != null:
		golf.position = GOLF_REST
		golf.rotation = Vector3(-0.03, -0.58, 0.04)
	_update_forester(T_END)
	if bus != null:
		bus.position = BUS_REST
		bus.rotation = Vector3(0.03, -0.14, -0.045)
		if bus.has_method("animate"):
			bus.call("animate", 0.0, 1.0)
	_give_flashlight()
	if _smoke_bus != null:
		_smoke_bus.emitting = true
	if _smoke_golf != null:
		_smoke_golf.emitting = true
	if _canvas != null:
		_canvas.visible = false

	if player != null:
		player.set_physics_process(true)
		player.set_process_input(true)
		# The front passenger door is at local (3.97, 0, 1.24).
		# Keep the capsule outside the bus collider, even with its final tilt.
		var start_pos := Vector3(BUS_REST.x, FLOOR_Y + 1.65, BUS_REST.z + 2.5)
		var look_dir := Vector3(0.0, 0.0, -1.0)
		if bus != null:
			start_pos = bus.to_global(Vector3(3.97, 0.0, 2.35))
			start_pos.y = FLOOR_Y + 1.65
			look_dir = (bus.to_global(Vector3(3.97, 1.3, 1.24)) - start_pos).normalized()
		if player.has_method("place"):
			player.call("place", start_pos, look_dir)
		if player.get("cam") != null:
			(player.get("cam") as Camera3D).make_current()
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	print("Cutscenka zakończona — gracz przy drzwiach autobusu")
	if is_instance_valid(zenon_dialogue):
		zenon_dialogue.enable()

func is_zenon_dialogue_done() -> bool:
	return is_instance_valid(zenon_dialogue) and bool(zenon_dialogue.get("done"))

func is_zenon_ambush_seen() -> bool:
	return is_instance_valid(zenon_ambush) and bool(zenon_ambush.get("resolved"))

func is_zenon_sequence_active() -> bool:
	return is_instance_valid(zenon_ambush) and bool(zenon_ambush.get("active"))

func set_zenon_dialogue_done(value: bool, ambush_seen := false) -> void:
	if value and is_instance_valid(zenon_dialogue):
		zenon_dialogue.set("done", true)
		if is_instance_valid(zenon_ambush):
			if ambush_seen:
				zenon_ambush.restore_after()
			else:
				zenon_ambush.queue_when_near()

func _give_flashlight() -> void:
	flashlight_locked = false
	if player == null:
		return
	var inventory: Array = player.get("inventory")
	if not inventory.has(FLASHLIGHT_NAME):
		inventory.append(FLASHLIGHT_NAME)
	Things.texts[FLASHLIGHT_NAME] = {"model": "latarka", "text": "Ręczna latarka. Działa na baterie.", "use": ""}
	_registered_flashlight = true
	var bag: Node = player.get("bag")
	if bag != null:
		var actions: Dictionary = bag.get("actions")
		actions[FLASHLIGHT_NAME] = _toggle_flashlight

func _toggle_flashlight() -> void:
	if is_instance_valid(atmosphere):
		atmosphere.call("set_flashlight", not bool(atmosphere.get("torch_on")))

func _refresh_bag_flashlight() -> void:
	if player == null:
		return
	var bag: Node = player.get("bag")
	if bag == null or not bool(bag.get("visible")):
		return
	var names: Array = bag.get("names")
	var holders: Array = bag.get("holders")
	var first: int = bag.get("first")
	for i in holders.size():
		if first + i >= names.size() or names[first + i] != FLASHLIGHT_NAME:
			continue
		var holder: Node3D = holders[i]
		if holder.has_meta("flashlight_model"):
			continue
		for old in holder.get_children():
			if old is Node3D:
				(old as Node3D).hide()
				old.queue_free()
		var model := _make_flashlight_model()
		holder.add_child(model)
		var rest: Vector3 = holder.get_meta("rest")
		rest.y = 0.079
		holder.set_meta("rest", rest)
		holder.set_meta("flashlight_model", true)

func _make_flashlight_model() -> Node3D:
	var model := Node3D.new()
	var casing := StandardMaterial3D.new()
	casing.albedo_color = Color(0.13, 0.15, 0.14)
	casing.metallic = 0.55
	casing.roughness = 0.48
	var rim := StandardMaterial3D.new()
	rim.albedo_color = Color(0.32, 0.34, 0.32)
	rim.metallic = 0.75
	rim.roughness = 0.3
	var lens := StandardMaterial3D.new()
	lens.albedo_color = Color(0.65, 0.73, 0.70)
	lens.metallic = 0.4
	lens.roughness = 0.18
	_flashlight_part(model, 0.042, 0.042, 0.26, -0.04, casing)
	_flashlight_part(model, 0.075, 0.042, 0.075, 0.115, casing)
	_flashlight_part(model, 0.079, 0.079, 0.025, 0.155, rim)
	_flashlight_part(model, 0.061, 0.061, 0.008, 0.171, lens)
	_flashlight_part(model, 0.046, 0.046, 0.025, -0.17, rim)
	return model

func _flashlight_part(parent: Node3D, top: float, bottom: float, length: float, z: float, mat: Material) -> void:
	var part := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = length
	cylinder.radial_segments = 20
	part.mesh = cylinder
	part.material_override = mat
	part.rotation.x = PI * 0.5
	part.position.z = z
	parent.add_child(part)

func _exit_tree() -> void:
	if _registered_flashlight:
		Things.texts.erase(FLASHLIGHT_NAME)
