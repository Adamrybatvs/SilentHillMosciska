extends Node3D

## The clearing and its worshippers remain in the world after the escape.
const LifeTerrain = preload("res://dlc_mosciska/life_terrain.gd")
const MODEL := "res://dlc_mosciska/ritual_creature.bin"
const SHRINE := Vector3(1025.0, 0.0, -48.0)
const COVER := Vector3(1013.0, 0.0, -59.0)
const RUN_TURN := Vector3(665.5, 0.0, -78.8)
const RUN_BEND := Vector3(642.0, 0.0, -120.0)
const COUNT := 20
const TREE := Vector3(1110.0, 0.0, -108.0)
const RUN_APPROACH := Vector3(999.0, 0.0, -70.0)
const VOICE_DIR := "res://dlc_mosciska/prayer_voice/"
const RUN_SECONDS := 20.0

var worshippers: Array[Skeleton3D] = []
var bodies: Array[Node3D] = []
var rests: Dictionary = {}
var phases: Array[float] = []
var rng := RandomNumberGenerator.new()
var built := false
var fire_light: OmniLight3D
var state := "idle"
var state_time := 0.0
var anim_time := 0.0
var anim_tick := 0.0
var line_index := -1
var lines: Array = []
var voices: Array[AudioStreamPlayer3D] = []
var starts: Array[Vector3] = []
var targets: Array[Vector3] = []
var tree: Node
var sky_material: ShaderMaterial
var ritual_env: Environment
var sky_ready := false
var caption: Label
var caption_layer: CanvasLayer
var red_amount := 0.0
var sky_cam: Camera3D
var sky_player: CharacterBody3D
var camera_rest := Transform3D.IDENTITY
var player_physics := false
var player_input := false
var player_unhandled := false

static func reserved(point: Vector2) -> bool:
	var shrine := Vector2(SHRINE.x, SHRINE.z)
	var cover := Vector2(COVER.x, COVER.z)
	var turn := Vector2(RUN_TURN.x, RUN_TURN.z)
	var bend := Vector2(RUN_BEND.x, RUN_BEND.z)
	if point.distance_to(shrine) < 9.5:
		return true
	for segment in [[turn, bend], [Vector2(RUN_APPROACH.x, RUN_APPROACH.z), cover], [cover, shrine]]:
		var closest := Geometry2D.get_closest_point_to_segment(point, segment[0], segment[1])
		if point.distance_to(closest) < 1.55:
			return true
	return false

func build() -> void:
	if built:
		return
	built = true
	rng.seed = 734219
	var toward_cover := (COVER - SHRINE).normalized()
	var shrine_root := Node3D.new()
	shrine_root.name = "Kapliczka Drzewa Życia"
	add_child(shrine_root)
	shrine_root.global_position = SHRINE
	shrine_root.rotation.y = atan2(toward_cover.x, toward_cover.z)
	_build_shrine(shrine_root)
	_build_fire(shrine_root)
	_build_cover(toward_cover)
	_build_worshippers(toward_cover)
	_build_barrier()
	_build_audio_and_caption()
	animate(0.0)

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	node.mesh = box
	node.material_override = mat
	node.position = pos
	parent.add_child(node)
	return node

func _tube(parent: Node3D, a: Vector3, b: Vector3, r0: float, r1: float, mat: Material) -> void:
	var node := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.bottom_radius = r0
	tube.top_radius = r1
	tube.height = a.distance_to(b)
	tube.radial_segments = 8
	node.mesh = tube
	node.material_override = mat
	node.position = (a + b) * 0.5
	node.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	parent.add_child(node)

func _build_shrine(parent: Node3D) -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_texture = load("res://textures/proc_stone_alb.png")
	stone.normal_enabled = true
	stone.normal_texture = load("res://textures/proc_stone_nor.png")
	stone.roughness_texture = load("res://textures/proc_stone_rough.png")
	stone.albedo_color = Color("777267")
	stone.roughness = 0.96
	stone.uv1_scale = Vector3(1.4, 1.4, 1.4)
	var edge := stone.duplicate() as StandardMaterial3D
	edge.albedo_color = Color("938979")
	var dark := stone.duplicate() as StandardMaterial3D
	dark.albedo_color = Color("443b33")
	var moss := StandardMaterial3D.new()
	moss.albedo_texture = load("res://textures/proc_foliage_alb.png")
	moss.normal_enabled = true
	moss.normal_texture = load("res://textures/proc_foliage_nor.png")
	moss.albedo_color = Color("536238")
	moss.roughness = 1.0
	var wood := StandardMaterial3D.new()
	wood.albedo_texture = load("res://textures/proc_bark_alb.png")
	wood.normal_enabled = true
	wood.normal_texture = load("res://textures/proc_bark_nor.png")
	wood.albedo_color = Color("55402d")
	wood.roughness = 0.94
	var ember := StandardMaterial3D.new()
	ember.albedo_color = Color("9c311c")
	ember.emission_enabled = true
	ember.emission = Color("c13819")
	ember.emission_energy_multiplier = 0.7
	# Trzy stopnie, kamienny cokół i wnęka z płaskorzeźbą drzewa.
	_box(parent, Vector3(3.2, 0.18, 2.5), Vector3(0, 0.09, 0), dark)
	_box(parent, Vector3(2.85, 0.20, 2.15), Vector3(0, 0.28, 0), stone)
	_box(parent, Vector3(2.48, 0.19, 1.82), Vector3(0, 0.47, 0), edge)
	_box(parent, Vector3(2.10, 0.48, 1.45), Vector3(0, 0.79, 0), stone)
	_box(parent, Vector3(2.32, 0.15, 1.60), Vector3(0, 1.09, 0), edge)
	_box(parent, Vector3(1.80, 1.40, 0.33), Vector3(0, 1.85, -0.40), stone)
	_box(parent, Vector3(1.18, 1.12, 0.06), Vector3(0, 1.80, -0.20), dark)
	for side in [-1.0, 1.0]:
		_box(parent, Vector3(0.39, 0.14, 0.72), Vector3(side * 0.80, 1.23, -0.02), edge)
		_box(parent, Vector3(0.27, 1.20, 0.50), Vector3(side * 0.80, 1.87, -0.03), stone)
		_box(parent, Vector3(0.40, 0.15, 0.70), Vector3(side * 0.80, 2.47, -0.03), edge)
		for j in 3:
			_box(parent, Vector3(0.30, 0.025, 0.52), Vector3(side * 0.80, 1.53 + 0.31 * j, -0.03), dark)
	_box(parent, Vector3(2.13, 0.18, 1.10), Vector3(0, 2.60, -0.18), edge)
	for side in [-1.0, 1.0]:
		var roof := _box(parent, Vector3(1.38, 0.16, 1.19), Vector3(side * 0.56, 2.92, -0.18), stone)
		roof.rotation.z = -side * 0.49
	_box(parent, Vector3(0.30, 0.14, 1.20), Vector3(0, 3.23, -0.18), edge)
	# Korzenie i konary są rzeźbione przed tylną płytą.
	var trunk := [Vector3(0, 1.36, 0.02), Vector3(-0.06, 1.73, 0.04), Vector3(0.04, 2.08, 0.04), Vector3(0, 2.34, 0.03)]
	for i in 3:
		_tube(parent, trunk[i], trunk[i + 1], 0.105 - i * 0.022, 0.085 - i * 0.022, wood)
	for side in [-1.0, 1.0]:
		for i in 3:
			var start := Vector3(0, 1.66 + i * 0.20, 0.04)
			var tip := Vector3(side * (0.36 - i * 0.035), 1.92 + i * 0.20, 0.04)
			var mid := start.lerp(tip, 0.53) + Vector3.UP * 0.045
			_tube(parent, start, mid, 0.044, 0.028, wood)
			_tube(parent, mid, tip, 0.028, 0.009, wood)
		for i in 2:
			_tube(parent, Vector3(0, 1.48, 0.04), Vector3(side * (0.25 + i * 0.15), 1.32, 0.08 - i * 0.12), 0.048, 0.012, wood)
	_box(parent, Vector3(0.035, 0.53, 0.035), Vector3(0, 1.90, 0.13), ember)
	# Niskie płaty mchu na kamieniu.
	for i in 24:
		var patch := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		sphere.radial_segments = 8
		sphere.rings = 4
		patch.mesh = sphere
		patch.material_override = moss
		var ledges := [0.19, 0.38, 0.565, 1.17]
		patch.position = Vector3(rng.randf_range(-1.0, 1.0), ledges[i % 4], rng.randf_range(-0.65, 0.65))
		patch.scale = Vector3(rng.randf_range(0.05, 0.22), rng.randf_range(0.008, 0.025), rng.randf_range(0.05, 0.16))
		parent.add_child(patch)
func _build_fire(parent: Node3D) -> void:
	var fire := Node3D.new()
	fire.name = "Ognisko"
	fire.position = Vector3(0, 0, 2.35)
	parent.add_child(fire)
	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color("51443a")
	rock.roughness = 1.0
	var charcoal := StandardMaterial3D.new()
	charcoal.albedo_color = Color("302018")
	charcoal.roughness = 1.0
	var coal := StandardMaterial3D.new()
	coal.albedo_color = Color("762013")
	coal.emission_enabled = true
	coal.emission = Color("e34613")
	coal.emission_energy_multiplier = 1.8
	for i in 12:
		var a := TAU * float(i) / 12.0
		var pebble := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		sphere.radial_segments = 7
		sphere.rings = 4
		pebble.mesh = sphere
		pebble.material_override = rock
		pebble.position = Vector3(cos(a) * 0.76, 0.12, sin(a) * 0.76)
		pebble.scale = Vector3(rng.randf_range(0.18, 0.26), rng.randf_range(0.13, 0.19), rng.randf_range(0.17, 0.24))
		pebble.rotation.y = a
		fire.add_child(pebble)
	for i in 7:
		var a := TAU * float(i) / 7.0
		var dir := Vector3(cos(a), 0, sin(a))
		_tube(fire, dir * 0.55 + Vector3.UP * 0.16, -dir * 0.40 + Vector3.UP * 0.34, 0.095, 0.075, charcoal)
		_tube(fire, dir * 0.35 + Vector3.UP * 0.18, dir * 0.12 + Vector3.UP * 0.20, 0.045, 0.025, coal)
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform float phase = 0.0;
float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float noise21(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0)), f.x), f.y);
}
void fragment() {
	float h = 1.0 - UV.y;
	float x = UV.x * 2.0 - 1.0;
	float t = TIME + phase;
	float n = noise21(vec2(x * 3.8, h * 5.0 - t * 2.7));
	n = n * 0.72 + noise21(vec2(x * 8.0, h * 10.0 - t * 4.0)) * 0.28;
	float bend = sin(h * 6.0 - t * 2.2) * h * 0.22;
	float edge = mix(0.87, 0.08, h) - abs(x + bend) + (n - 0.5) * 0.46;
	float alpha = smoothstep(0.0, 0.20, edge) * smoothstep(0.0, 0.12, h)
		* (1.0 - smoothstep(0.79, 1.0, h));
	vec3 outer = mix(vec3(0.65, 0.025, 0.002), vec3(1.0, 0.25, 0.008),
		clamp((1.0 - h) * 0.7 + n * 0.25, 0.0, 1.0));
	float heat = (1.0 - smoothstep(0.0, 0.48, abs(x + bend))) * (1.0 - smoothstep(0.3, 0.85, h));
	ALBEDO = mix(outer, vec3(1.0, 0.69, 0.10), heat);
	ALPHA = alpha * 0.78;
}
"""
	for i in 5:
		var flame_mat := ShaderMaterial.new()
		flame_mat.shader = shader
		flame_mat.set_shader_parameter("phase", float(i) * 0.83)
		var flame := MeshInstance3D.new()
		var quad := QuadMesh.new()
		var height := 1.10 + float(i % 3) * 0.20
		quad.size = Vector2(0.76 - float(i % 2) * 0.12, height)
		flame.mesh = quad
		flame.material_override = flame_mat
		flame.position = Vector3(0, 0.22 + height * 0.5, 0)
		flame.rotation.y = PI * float(i) / 5.0
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fire.add_child(flame)
	fire_light = OmniLight3D.new()
	fire_light.light_color = Color("ff7830")
	fire_light.light_energy = 5.5
	fire_light.omni_range = 12.0
	fire_light.omni_attenuation = 0.8
	fire_light.shadow_enabled = true
	fire_light.position = Vector3.UP * 0.85
	fire.add_child(fire_light)
	var sparks := CPUParticles3D.new()
	sparks.amount = 28
	sparks.lifetime = 2.0
	sparks.direction = Vector3.UP
	sparks.spread = 20.0
	sparks.initial_velocity_min = 0.7
	sparks.initial_velocity_max = 1.65
	sparks.gravity = Vector3(0.08, -0.12, 0.03)
	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.012
	spark_mesh.height = 0.032
	spark_mesh.radial_segments = 5
	spark_mesh.rings = 3
	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.albedo_color = Color("ff792b")
	spark_mesh.material = spark_mat
	sparks.mesh = spark_mesh
	sparks.position = Vector3.UP * 0.52
	fire.add_child(sparks)

func _build_worshippers(toward_cover: Vector3) -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes(MODEL), "", state) != OK:
		push_error("Nie można wczytać stworów przy kapliczce.")
		return
	var prototype := doc.generate_scene(state) as Node3D
	if prototype == null:
		return
	# The supplied model has almost-black materials. Lift their values so the
	# faces and branches remain readable in the night scene.
	var palette := {
		"Skora_kora": Color("79675c"), "Czern": Color("302723"),
		"Galezie": Color("514034"), "Plaszcz": Color("493c33")
	}
	for node in prototype.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for surface in mi.mesh.get_surface_count():
			var source := mi.get_active_material(surface) as StandardMaterial3D
			if source != null and palette.has(source.resource_name):
				var lit := source.duplicate() as StandardMaterial3D
				lit.albedo_color = palette[source.resource_name]
				lit.emission_enabled = false
				mi.set_surface_override_material(surface, lit)
	var side := Vector3.UP.cross(toward_cover).normalized()
	var clean_prototype := prototype.duplicate() as Node3D
	var poses: Array[Vector3] = []
	for ring in 2:
		var amount := 12 if ring == 0 else 8
		var radius := 5.7 if ring == 0 else 3.45
		for i in amount:
			var angle := lerpf(0.67 if ring == 0 else 0.88, TAU - (0.67 if ring == 0 else 0.88), float(i) / float(amount - 1))
			var radial := toward_cover * cos(angle) + side * sin(angle)
			poses.append(SHRINE + radial * (radius + rng.randf_range(-0.18, 0.18)))
	for i in poses.size():
		var root: Node3D = prototype if i == 0 else clean_prototype.duplicate() as Node3D
		add_child(root)
		root.name = "Modlący_%02d" % (i + 1)
		root.global_position = poses[i]
		var face := SHRINE - poses[i]
		root.rotation.y = atan2(face.x, face.z)
		root.scale = Vector3.ONE * rng.randf_range(0.88, 1.10)
		var found := root.find_children("*", "Skeleton3D", true, false)
		if found.is_empty():
			continue
		var sk := found[0] as Skeleton3D
		if rests.is_empty():
			for j in sk.get_bone_count():
				rests[String(sk.get_bone_name(j))] = {
					"index": j, "local": sk.get_bone_rest(j).basis.get_rotation_quaternion(),
					"frame": sk.get_bone_global_rest(j).basis.orthonormalized()
				}
		starts.append(poses[i])
		var tree_side := (SHRINE - TREE).normalized()
		var arc := lerpf(-1.22, 1.22, float(i) / float(COUNT - 1))
		var radial := Basis(Vector3.UP, arc) * tree_side
		var target := TREE + radial * (5.7 + float(i % 2) * 1.45)
		target.y = LifeTerrain.height_at(Vector2(target.x, target.z))
		targets.append(target)
		var solid := StaticBody3D.new()
		solid.name = "Niedostępny uczestnik"
		var col := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 1.25
		capsule.height = 2.7
		col.shape = capsule
		col.position.y = 1.30
		solid.add_child(col)
		root.add_child(solid)
		worshippers.append(sk)
		bodies.append(root)
		phases.append(rng.randf_range(0.0, TAU))
	clean_prototype.free()

func _bend(sk: Skeleton3D, bone: String, angles: Vector3) -> void:
	if not rests.has(bone):
		return
	var rest: Dictionary = rests[bone]
	var frame: Basis = rest["frame"]
	var turn := frame.inverse() * Basis.from_euler(angles) * frame
	var initial: Quaternion = rest["local"]
	sk.set_bone_pose_rotation(rest["index"], initial * turn.get_rotation_quaternion())

func _build_cover(toward_cover: Vector3) -> void:
	var side := Vector3.UP.cross(toward_cover).normalized()
	var forward := -toward_cover
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stems := SurfaceTool.new()
	stems.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stem_mesh := CylinderMesh.new()
	stem_mesh.bottom_radius = 0.024
	stem_mesh.top_radius = 0.005
	stem_mesh.height = 1.0
	stem_mesh.radial_segments = 5
	stem_mesh.rings = 0
	var bushes: Array[Vector3] = []
	var heights: Array[float] = []
	# Dwa nieregularne pierścienie wokół kapliczki. Wąska szczelina prowadzi do kryjówki.
	for ring in 2:
		var count := 25 if ring == 0 else 20
		var radius := 8.6 if ring == 0 else 7.0
		for i in count:
			var angle := TAU * float(i) / float(count) + float(ring) * 0.12
			var folded := absf(wrapf(angle, -PI, PI))
			if folded < (0.19 if ring == 0 else 0.25):
				continue
			var dir := toward_cover * cos(angle) + side * sin(angle)
			# Przejście w stronę pnia pozwala dzieciom przebiec między krzewami.
			if dir.dot((TREE - SHRINE).normalized()) > cos(0.53 if ring == 0 else 0.62):
				continue
			bushes.append(SHRINE + dir * (radius + rng.randf_range(-0.3, 0.3)))
			heights.append(rng.randf_range(0.55, 0.80) if folded < 0.72 else rng.randf_range(1.25, 2.15))
	# Krzewy otaczają także gracza z tyłu i po bokach.
	for i in 23:
		var angle := TAU * float(i) / 23.0
		var dir := forward * cos(angle) + side * sin(angle)
		bushes.append(COVER + dir * rng.randf_range(2.0, 2.65))
		var slit := absf(wrapf(angle, -PI, PI)) < 0.52
		heights.append(0.60 if slit else rng.randf_range(1.75, 2.55))
	for i in 8:
		var angle := TAU * float(i) / 8.0
		bushes.append(COVER + (forward * cos(angle) + side * sin(angle)) * 1.3)
		heights.append(0.62 if absf(wrapf(angle, -PI, PI)) < 0.78 else rng.randf_range(1.2, 1.75))
	for i in bushes.size():
		var center := bushes[i]
		var height := heights[i]
		for twig in 12:
			var angle := TAU * float(twig) / 12.0 + rng.randf_range(-0.25, 0.25)
			var spread := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(0.22, 0.58)
			var start := center + spread * 0.12 + Vector3.UP * 0.02
			var tip := center + spread + Vector3.UP * height * rng.randf_range(0.72, 1.0)
			var axis := tip - start
			var basis := Basis(Quaternion(Vector3.UP, axis.normalized())) * Basis.from_scale(Vector3(1, axis.length(), 1))
			stems.append_from(stem_mesh, 0, Transform3D(basis, (start + tip) * 0.5))
			for j in 18:
				var pos := start.lerp(tip, rng.randf_range(0.42, 1.0))
				pos += Vector3(rng.randf_range(-0.14, 0.14), rng.randf_range(-0.08, 0.10), rng.randf_range(-0.14, 0.14))
				var axis_leaf := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.35, 0.7), rng.randf_range(-1, 1)).normalized()
				var cross := axis_leaf.cross(Vector3.UP).normalized() * rng.randf_range(0.036, 0.061)
				var end := pos + axis_leaf * rng.randf_range(0.13, 0.22)
				var mid := pos.lerp(end, 0.48)
				var ridge := mid + Vector3.UP * 0.018
				var col := Color("304523").lerp(Color("75804a"), rng.randf() * 0.85)
				for v in [pos, mid - cross, ridge, pos, ridge, mid + cross, mid - cross, end, ridge, ridge, end, mid + cross]:
					leaves.set_color(col)
					leaves.add_vertex(v)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("443b28")
	var twigs := MeshInstance3D.new()
	twigs.mesh = stems.commit()
	twigs.material_override = wood
	add_child(twigs)
	leaves.generate_normals()
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.vertex_color_use_as_albedo = true
	leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf_mat.roughness = 0.91
	var foliage := MeshInstance3D.new()
	foliage.mesh = leaves.commit()
	foliage.material_override = leaf_mat
	add_child(foliage)
func _build_barrier() -> void:
	# Zamknięty obszar obejmuje uczestników modlitwy, także od góry.
	var wall := StaticBody3D.new()
	wall.name = "Granica kręgu"
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 9.6
	cylinder.height = 14.0
	shape.shape = cylinder
	shape.position = SHRINE + Vector3.UP * 6.8
	wall.add_child(shape)
	add_child(wall)

func _build_audio_and_caption() -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(VOICE_DIR + "lines.json"))
	if parsed is Array:
		lines = parsed
	for i in 3:
		var voice := AudioStreamPlayer3D.new()
		voice.name = "Głos modlitwy %d" % (i + 1)
		voice.bus = &"SFX"
		voice.unit_size = 8.0
		voice.max_distance = 65.0
		voice.volume_db = -6.0
		var side := Vector3.UP.cross((COVER - SHRINE).normalized())
		voice.position = SHRINE + side * (float(i) - 1.0) * 2.8 + Vector3.UP * 1.2
		add_child(voice)
		voices.append(voice)
	caption_layer = CanvasLayer.new()
	caption_layer.layer = 12
	add_child(caption_layer)
	caption = Label.new()
	caption.add_theme_font_size_override("font_size", 25)
	caption.add_theme_color_override("font_color", Color("e9d8ca"))
	caption.add_theme_color_override("font_outline_color", Color(0.03, 0.01, 0.01, 0.96))
	caption.add_theme_constant_override("outline_size", 6)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.anchor_left = 0.16
	caption.anchor_right = 0.84
	caption.anchor_top = 0.79
	caption.anchor_bottom = 0.96
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.visible = false
	caption_layer.add_child(caption)

func start_prayer() -> void:
	if state != "idle":
		return
	state = "prayer"
	state_time = 0.0
	_start_line(0)

func _start_line(index: int) -> void:
	line_index = index
	for i in voices.size():
		var voice := voices[i]
		voice.stop()
		voice.set_meta("started", false)
		var path := VOICE_DIR + "line_%d_%d.wav" % [index, i]
		var wav := AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes(path))
		voice.stream = wav
	if is_instance_valid(caption) and index < lines.size():
		caption.text = "Dzieci: „%s”" % str(lines[index]["text"])

func _stop_voices() -> void:
	for voice in voices:
		voice.stop()
	if is_instance_valid(caption):
		caption.visible = false

func _prepare_sky() -> void:
	if sky_ready:
		return
	tree = get_tree().get_first_node_in_group("dlc_tree_of_life")
	ritual_env = get_world_3d().environment
	if ritual_env == null or ritual_env.sky == null:
		return
	var old_mat := ritual_env.sky.sky_material as ShaderMaterial
	if old_mat == null:
		return
	sky_material = ShaderMaterial.new()
	sky_material.shader = load("res://dlc_mosciska/ritual_sky.gdshader")
	for uniform in old_mat.shader.get_shader_uniform_list():
		var key := String(uniform["name"])
		var value = old_mat.get_shader_parameter(key)
		if value != null:
			sky_material.set_shader_parameter(key, value)
	var sky := ritual_env.sky.duplicate() as Sky
	sky.sky_material = sky_material
	ritual_env.sky = sky
	ritual_env.set_meta("ritual_fog_color", ritual_env.fog_light_color)
	ritual_env.set_meta("ritual_ambient_color", ritual_env.ambient_light_color)
	ritual_env.set_meta("ritual_ambient_energy", ritual_env.ambient_light_energy)
	sky_ready = true

func _set_red(amount: float) -> void:
	red_amount = clampf(amount, 0.0, 1.0)
	_prepare_sky()
	if sky_ready:
		sky_material.set_shader_parameter("ritual_red", red_amount)
		var fog_base: Color = ritual_env.get_meta("ritual_fog_color")
		var ambient_base: Color = ritual_env.get_meta("ritual_ambient_color")
		var energy_base: float = ritual_env.get_meta("ritual_ambient_energy")
		ritual_env.fog_light_color = fog_base.lerp(Color("9c262b"), red_amount)
		if red_amount > 0.0:
			ritual_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			ritual_env.ambient_light_color = ambient_base.lerp(Color("b83b35"), red_amount)
			ritual_env.ambient_light_energy = lerpf(energy_base, 0.72, red_amount)
	if not is_instance_valid(tree):
		tree = get_tree().get_first_node_in_group("dlc_tree_of_life")
	if is_instance_valid(tree) and tree.has_method("set_ritual_power"):
		tree.call("set_ritual_power", red_amount)

func finish_ritual() -> void:
	_stop_voices()
	state = "done"
	state_time = 0.0
	_set_red(1.0)
	animate(anim_time)
	set_process(false)

func _process(delta: float) -> void:
	if not built:
		return
	anim_time += delta
	anim_tick += delta
	state_time += delta
	match state:
		"prayer":
			if lines.is_empty():
				state = "charge"
				state_time = 0.0
				_begin_sky_view()
			else:
				for i in voices.size():
					if state_time >= float(i) * 0.12 and not voices[i].get_meta("started", false):
						voices[i].set_meta("started", true)
						if voices[i].stream != null:
							voices[i].play()
				var camera := get_viewport().get_camera_3d()
				if is_instance_valid(caption):
					caption.visible = camera != null and camera.global_position.distance_to(SHRINE) < 55.0
				if state_time >= float(lines[line_index]["duration"]):
					state_time = 0.0
					if line_index + 1 < lines.size():
						_start_line(line_index + 1)
					else:
						_stop_voices()
						state = "charge"
						_begin_sky_view()
		"charge":
			_update_sky_view(state_time)
			_set_red(smoothstep(0.12, 2.6, state_time))
			if state_time >= 3.1:
				_end_sky_view()
				state = "run"
				state_time = 0.0
		"run":
			if state_time >= RUN_SECONDS + float(COUNT - 1) * 0.055:
				state = "done"
				state_time = 0.0
				animate(anim_time)
				set_process(false)
				return
	if anim_tick >= 1.0 / 20.0:
		anim_tick = 0.0
		animate(anim_time)

## Bieg po łuku wokół kapliczki, następnie przez przejście do pnia.
func _run_position(index: int, u: float) -> Vector3:
	var start: Vector3 = starts[index]
	var target: Vector3 = targets[index]
	var radial := start - SHRINE
	var to_tree := (TREE - SHRINE).normalized()
	var side := Vector3.UP.cross(to_tree).normalized()
	var start_angle := atan2(radial.x, radial.z)
	var exit_angle := atan2(to_tree.x, to_tree.z)
	if u < 0.60:
		var turn := smoothstep(0.0, 0.42, u)
		var angle := lerp_angle(start_angle, exit_angle, turn)
		var radius := lerpf(radial.length(), 6.1, smoothstep(0.0, 0.35, u))
		radius = lerpf(radius, 10.1, smoothstep(0.35, 0.60, u))
		var offset := side * (float(index % 5) - 2.0) * 0.40 * smoothstep(0.4, 0.6, u)
		return SHRINE + Vector3(sin(angle), 0.0, cos(angle)) * radius + offset
	var gate := SHRINE + to_tree * 10.1 + side * (float(index % 5) - 2.0) * 0.40
	return gate.lerp(target, smoothstep(0.60, 1.0, u))
func animate(t: float) -> void:
	if is_instance_valid(fire_light):
		fire_light.light_energy = 5.5 + 0.9 * sin(t * 11.0) + 0.6 * sin(t * 19.3 + 0.8)
	for i in worshippers.size():
		var sk := worshippers[i]
		var base: Node3D = bodies[i]
		var bow := 0.5 + 0.5 * sin(t * 1.65 + phases[i])
		var run := 0.0
		var gait := sin(t * 11.0 + phases[i])
		if state == "run" or state == "done":
			var u := 1.0 if state == "done" else clampf((state_time - float(i) * 0.055) / RUN_SECONDS, 0.0, 1.0)
			var start: Vector3 = starts[i]
			var target: Vector3 = targets[i]
			base.global_position = _run_position(i, u)
			var direction := (_run_position(i, minf(u + 0.015, 1.0)) - _run_position(i, maxf(u - 0.015, 0.0))).normalized()
			run = smoothstep(0.0, 0.13, u) * (1.0 - smoothstep(0.88, 1.0, u))
			var heading := atan2(direction.x, direction.z)
			var initial := atan2(SHRINE.x - start.x, SHRINE.z - start.z)
			base.rotation.y = lerp_angle(initial, heading, smoothstep(0.0, 0.12, u))
			var ground_y := LifeTerrain.height_at(Vector2(base.global_position.x, base.global_position.z))
			base.global_position.y = ground_y + lerpf(-0.19 * base.scale.y, 0.0, smoothstep(0.0, 0.14, u))
			base.global_position.y += absf(gait) * 0.045 * run
			if u >= 1.0:
				base.rotation.y = atan2(TREE.x - target.x, TREE.z - target.z)
		else:
			base.global_position.y = -0.19 * base.scale.y
		var kneel := 1.0 if state in ["idle", "prayer", "charge"] else 1.0 - run
		if state == "done":
			kneel = 0.0
		_bend(sk, "udo.L", Vector3(-1.02 * kneel + 0.86 * gait * run, 0, 0))
		_bend(sk, "udo.R", Vector3(-1.02 * kneel - 0.86 * gait * run, 0, 0))
		_bend(sk, "lydka.L", Vector3(1.82 * kneel + maxf(0.0, -gait) * 0.75 * run, 0, 0))
		_bend(sk, "lydka.R", Vector3(1.82 * kneel + maxf(0.0, gait) * 0.75 * run, 0, 0))
		_bend(sk, "stopa.L", Vector3(-0.45 * kneel, 0, 0))
		_bend(sk, "stopa.R", Vector3(-0.45 * kneel, 0, 0))
		_bend(sk, "tulow", Vector3((0.22 + 0.47 * bow) * kneel + 0.20 * run, 0, 0.055 * sin(t * 1.1 + phases[i])))
		_bend(sk, "glowa", Vector3((0.12 + 0.24 * bow) * kneel, 0, 0))
		for side in [".L", ".R"]:
			var sign_side := 1.0 if side == ".L" else -1.0
			_bend(sk, "ramie" + side, Vector3((-0.92 - 0.12 * bow) * kneel - sign_side * gait * 0.7 * run, -sign_side * 0.48 * kneel, -sign_side * 0.16 * kneel))
			_bend(sk, "przedramie" + side, Vector3(-0.85 * kneel - 0.45 * run, -sign_side * 0.18 * kneel, 0))
			_bend(sk, "dlon" + side, Vector3(-0.15 * kneel, 0, 0))





func _begin_sky_view() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_to(COVER + Vector3.UP) > 3.5:
		return
	var candidate := camera.get_parent() as CharacterBody3D
	if candidate == null:
		return
	sky_cam = camera
	sky_player = candidate
	camera_rest = camera.transform
	player_physics = candidate.is_physics_processing()
	player_input = candidate.is_processing_input()
	player_unhandled = candidate.is_processing_unhandled_input()
	candidate.set_physics_process(false)
	candidate.set_process_input(false)
	candidate.set_process_unhandled_input(false)

func _update_sky_view(t: float) -> void:
	if not is_instance_valid(sky_cam):
		return
	var height := lerpf(5.0, 62.0, smoothstep(0.1, 2.45, t))
	var aim := TREE + Vector3.UP * (height + LifeTerrain.height_at(Vector2(TREE.x, TREE.z))) - sky_cam.global_position
	if aim.length_squared() > 0.01:
		var rest_basis := sky_player.global_basis * camera_rest.basis
		sky_cam.global_basis = rest_basis.slerp(Basis.looking_at(aim, Vector3.UP), smoothstep(0.0, 0.75, t))

func _end_sky_view() -> void:
	if is_instance_valid(sky_cam):
		sky_cam.transform = camera_rest
	if is_instance_valid(sky_player):
		sky_player.set_physics_process(player_physics)
		sky_player.set_process_input(player_input)
		sky_player.set_process_unhandled_input(player_unhandled)
	sky_cam = null
	sky_player = null

func _exit_tree() -> void:
	_end_sky_view()

