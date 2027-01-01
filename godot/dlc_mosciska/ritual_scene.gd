extends Node3D

## The clearing and its worshippers remain in the world after the escape.
const LifeTerrain = preload("res://dlc_mosciska/life_terrain.gd")
const TreeOfLife = preload("res://dlc_mosciska/tree_of_life.gd")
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
var ground_targets: Array[Vector3] = []
var attach_angles: Array[float] = []
var attach_heights: Array[float] = []
var tree: Node
var sky_material: ShaderMaterial
var ritual_env: Environment
var sky_ready := false
var caption: Label
var skip_hint: Label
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
		var to_shrine_ang := atan2(SHRINE.z - TREE.z, SHRINE.x - TREE.x)
		# Bias ~12 children toward the side facing the shrine/approach and ~8 wrapping around the back/sides.
		var ang: float
		if i < 12:
			ang = to_shrine_ang + lerpf(-1.32, 1.32, float(i) / 11.0) + rng.randf_range(-0.10, 0.10)
		else:
			var back_idx := i - 12
			ang = to_shrine_ang + PI + lerpf(-1.55, 1.55, float(back_idx) / 7.0) + rng.randf_range(-0.14, 0.14)
		# Stagger heights between 0.75m and 7.4m so clinging children don't overlap directly.
		var attach_h := lerpf(0.75, 7.4, fmod(float(i) * 0.37 + 0.12, 1.0))
		var tree_base_y := LifeTerrain.height_at(Vector2(TREE.x, TREE.z))
		var ground_r := TreeOfLife.trunk_radius_at(0.5, ang) + 0.45
		var gx := TREE.x + cos(ang) * ground_r
		var gz := TREE.z + sin(ang) * ground_r
		var ground_pos := Vector3(gx, LifeTerrain.height_at(Vector2(gx, gz)), gz)
		ground_targets.append(ground_pos)
		var tc := TreeOfLife.trunk_center_at(attach_h)
		var attach_r := TreeOfLife.trunk_radius_at(attach_h, ang) - 0.05
		var attach_pos := Vector3(TREE.x + tc.x + cos(ang) * attach_r, tree_base_y + attach_h, TREE.z + tc.z + sin(ang) * attach_r)
		targets.append(attach_pos)
		attach_angles.append(ang)
		attach_heights.append(attach_h)
		var solid := StaticBody3D.new()
		solid.name = "Niedostępny uczestnik"
		var col := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.55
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
	var to_tree := (TREE - SHRINE).normalized()

	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stems := SurfaceTool.new()
	stems.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stem_mesh := CylinderMesh.new()
	stem_mesh.bottom_radius = 1.0
	stem_mesh.top_radius = 0.62
	stem_mesh.height = 1.0
	stem_mesh.radial_segments = 5
	stem_mesh.rings = 0

	var bushes: Array[Dictionary] = []

	# Helper to add a bush only if it respects the player's breathing pocket,
	# the shrine clearing interior, the worshipper escape corridor, and the sightline.
	var try_add_bush := func(pos_xz: Vector3, height: float, spread: float, species: int, density: float, allow_near_cover: bool = false) -> void:
		var flat_cover := Vector2(pos_xz.x - COVER.x, pos_xz.z - COVER.z)
		var dist_cover := flat_cover.length()
		if dist_cover < (1.28 if allow_near_cover else 1.48):
			return
		var flat_shrine := Vector2(pos_xz.x - SHRINE.x, pos_xz.z - SHRINE.z)
		var dist_shrine := flat_shrine.length()
		if dist_shrine < 6.4:
			return
		var dir_from_shrine := Vector3(flat_shrine.x, 0.0, flat_shrine.y).normalized()
		if dist_shrine < 13.5 and dir_from_shrine.dot(to_tree) > cos(0.58):
			return
		# Keep the direct viewing corridor from COVER to SHRINE open so both shrine and kneeling worshippers are clearly visible.
		var along := (pos_xz - COVER).dot(forward)
		var across := absf((pos_xz - COVER).dot(side))
		var cover_to_shrine_dist := COVER.distance_to(SHRINE)
		if along > 0.2 and along < cover_to_shrine_dist - 4.2:
			var corridor_half := lerpf(1.35, 3.10, clampf(along / (cover_to_shrine_dist - 4.2), 0.0, 1.0))
			if across < corridor_half:
				if along > 3.0:
					return
				height = minf(height, 0.34)
				spread = minf(spread, 0.48)
		# Keep a narrow natural approach opening behind COVER so the escape camera doesn't clip through tall trunks.
		if along < -0.6 and along > -5.5 and across < 1.05:
			height = minf(height, 0.42)
			spread = minf(spread, 0.50)
		var y := LifeTerrain.height_at(Vector2(pos_xz.x, pos_xz.z))
		bushes.append({
			"pos": Vector3(pos_xz.x, y, pos_xz.z),
			"height": height,
			"spread": spread,
			"species": species,
			"density": density,
		})

	# 1. Natural, asymmetric woodland thickets around the hiding spot (COVER) —
	#    NO geometric circles: overlapping irregular clumps that blend into the forest.
	var cover_clumps := [
		# Left-front framing thicket (sprawls out left and slightly forward)
		{"off": forward * 1.70 - side * 2.05, "count": 5, "r": 1.45, "h0": 0.95, "h1": 1.75, "sp": 0},
		{"off": forward * 3.10 - side * 3.65, "count": 6, "r": 2.15, "h0": 1.35, "h1": 2.45, "sp": 1},
		# Deep left-back bramble & hazel tangle
		{"off": -forward * 0.95 - side * 2.55, "count": 6, "r": 1.90, "h0": 1.25, "h1": 2.35, "sp": 2},
		{"off": -forward * 2.80 - side * 4.00, "count": 5, "r": 2.30, "h0": 1.45, "h1": 2.55, "sp": 0},
		# Right-front thicket (staggered differently from left for natural asymmetry)
		{"off": forward * 2.15 + side * 2.00, "count": 5, "r": 1.40, "h0": 0.90, "h1": 1.65, "sp": 1},
		{"off": forward * 3.75 + side * 3.45, "count": 5, "r": 2.10, "h0": 1.30, "h1": 2.30, "sp": 0},
		# Right-side & right-rear sprawling undergrowth
		{"off": -forward * 0.55 + side * 2.85, "count": 6, "r": 2.05, "h0": 1.30, "h1": 2.45, "sp": 1},
		{"off": -forward * 2.75 + side * 2.65, "count": 5, "r": 2.15, "h0": 1.40, "h1": 2.50, "sp": 2},
		# Irregular rear cover clusters flanking the approach trail from RUN_APPROACH
		{"off": -forward * 2.35 - side * 1.15, "count": 4, "r": 1.35, "h0": 1.15, "h1": 2.10, "sp": 0},
		{"off": -forward * 3.45 + side * 1.15, "count": 4, "r": 1.55, "h0": 1.20, "h1": 2.25, "sp": 1},
	]
	for clump in cover_clumps:
		var base_pos: Vector3 = COVER + clump["off"]
		var count: int = clump["count"]
		var rad: float = clump["r"]
		var base_sp: int = clump["sp"]
		for k in count:
			var a := rng.randf_range(0.0, TAU)
			var dist := rad * sqrt(rng.randf())
			var pos := base_pos + (forward * cos(a) + side * sin(a)) * dist
			var h := rng.randf_range(clump["h0"], clump["h1"]) * (1.0 if k < 2 else rng.randf_range(0.55, 0.92))
			var sp := base_sp if rng.randf() < 0.7 else rng.randi_range(0, 3)
			var spread := clampf(h * rng.randf_range(0.52, 0.78), 0.45, 1.45)
			try_add_bush.call(pos, h, spread, sp, rng.randf_range(0.85, 1.15), false)

	# 2. Low, ragged foreground screen & ferns directly around COVER (strictly below eye level)
	#    so the character peeks cleanly over/through natural foliage without blocking the shrine or worshippers.
	for i in 10:
		var f_dist := rng.randf_range(1.45, 2.85)
		var s_off := rng.randf_range(-1.95, 1.95)
		var pos := COVER + forward * f_dist + side * s_off
		var is_edge := absf(s_off) > 1.30
		var h := rng.randf_range(0.58, 1.02) if is_edge else rng.randf_range(0.20, 0.34)
		var sp := 3 if (not is_edge and rng.randf() < 0.70) else rng.randi_range(0, 3)
		try_add_bush.call(pos, h, rng.randf_range(0.32, 0.52), sp, rng.randf_range(0.70, 0.95), true)

	# Low fern/bramble tufts tucked near the sides & back of the pocket
	for i in 10:
		var a := rng.randf_range(0.40 * PI, 1.60 * PI)
		var dist := rng.randf_range(1.35, 2.05)
		var pos := COVER + (forward * cos(a) + side * sin(a)) * dist
		var h := rng.randf_range(0.45, 0.95)
		try_add_bush.call(pos, h, rng.randf_range(0.46, 0.78), 3 if rng.randf() < 0.55 else 2, 0.9, true)

	# 3. Scattered satellite shrubs fading organically into the surrounding forest
	for i in 24:
		var a := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(3.6, 8.8)
		var pos := COVER + (forward * cos(a) + side * sin(a)) * dist
		var h := rng.randf_range(0.55, 2.15)
		var spread := clampf(h * rng.randf_range(0.55, 0.82), 0.45, 1.45)
		try_add_bush.call(pos, h, spread, rng.randi_range(0, 3), rng.randf_range(0.7, 1.05), false)

	# 4. Organic, undulating woodland edge around the shrine clearing (replacing rigid rings)
	var edge_clumps := 16
	for c in edge_clumps:
		var base_angle := TAU * float(c) / float(edge_clumps) + rng.randf_range(-0.18, 0.18)
		var folded := absf(wrapf(base_angle, -PI, PI))
		if folded < 0.20:
			continue
		var dir := toward_cover * cos(base_angle) + side * sin(base_angle)
		if dir.dot(to_tree) > cos(0.56):
			continue
		# Multi-frequency undulating clearing border (not a circle!)
		var wave := 1.45 * sin(base_angle * 2.0 + 0.7) + 1.05 * cos(base_angle * 3.0 - 1.1) + 0.65 * sin(base_angle * 5.0 + 2.2)
		var clump_radius := clampf(8.2 + wave + rng.randf_range(-0.6, 1.2), 6.8, 11.4)
		var clump_center := SHRINE + dir * clump_radius
		var clump_sp := rng.randi_range(0, 2)
		var sub_count := rng.randi_range(3, 5)
		for k in sub_count:
			var sub_a := rng.randf_range(0.0, TAU)
			var sub_r := 0.0 if k == 0 else rng.randf_range(0.75, 2.15)
			var pos := clump_center + Vector3(cos(sub_a), 0.0, sin(sub_a)) * sub_r
			var h := rng.randf_range(1.35, 2.35) if k == 0 else rng.randf_range(0.55, 1.55)
			if folded < 0.55:
				h = minf(h, rng.randf_range(0.50, 0.95))
			var sp := clump_sp if k < 2 else rng.randi_range(0, 3)
			var spread := clampf(h * rng.randf_range(0.52, 0.78), 0.45, 1.40)
			try_add_bush.call(pos, h, spread, sp, rng.randf_range(0.8, 1.1), false)

	# Build realistic multi-stem crooked woody branches + layered alpha-tested leaf sprig cards
	for bush in bushes:
		_append_realistic_bush(stems, leaves, stem_mesh, bush["pos"], bush["height"], bush["spread"], bush["species"], bush["density"])

	var bark := StandardMaterial3D.new()
	bark.albedo_texture = load("res://textures/proc_bark_alb.png")
	bark.normal_enabled = true
	bark.normal_texture = load("res://textures/proc_bark_nor.png")
	bark.roughness_texture = load("res://textures/proc_bark_rough.png")
	bark.albedo_color = Color("4b3f30")
	bark.roughness = 0.95
	bark.uv1_scale = Vector3(1.0, 2.5, 1.0)
	var twigs := MeshInstance3D.new()
	twigs.name = "Galazki_Krzakow"
	twigs.mesh = stems.commit()
	twigs.material_override = bark
	add_child(twigs)

	leaves.generate_tangents()
	var leaf_mat := ShaderMaterial.new()
	leaf_mat.shader = load("res://shaders/leaf_cards.gdshader")
	leaf_mat.set_shader_parameter("atlas_col", load("res://textures/foliage_atlas_col.png"))
	leaf_mat.set_shader_parameter("atlas_dat", load("res://textures/foliage_atlas_dat.png"))
	leaf_mat.set_shader_parameter("roughness", 0.68)
	leaf_mat.set_shader_parameter("wind", 0.85)
	leaf_mat.set_shader_parameter("dampness", 0.28)
	var foliage := MeshInstance3D.new()
	foliage.name = "Liscie_Krzakow"
	foliage.mesh = leaves.commit()
	foliage.material_override = leaf_mat
	add_child(foliage)

func _append_branch_segment(stems: SurfaceTool, stem_mesh: CylinderMesh, a: Vector3, b: Vector3, radius: float) -> void:
	var axis := b - a
	var length := axis.length()
	if length < 0.03:
		return
	var basis := Basis(Quaternion(Vector3.UP, axis / length)) * Basis.from_scale(Vector3(radius, length, radius))
	stems.append_from(stem_mesh, 0, Transform3D(basis, (a + b) * 0.5))

func _append_leaf_sprig(
	leaves: SurfaceTool,
	base: Vector3,
	growth_dir: Vector3,
	crown_center: Vector3,
	length: float,
	width: float,
	tile: Vector2i,
	color_base: Color,
	color_tip: Color
) -> void:
	var dir := growth_dir.normalized()
	var tip_check := base + dir * length
	var cam_eye := COVER + Vector3.UP * 0.95
	if base.distance_to(cam_eye) < 0.85 or tip_check.distance_to(cam_eye) < 0.82:
		return
	var ref_up := Vector3.UP if absf(dir.y) < 0.92 else Vector3.RIGHT
	var right := dir.cross(ref_up).normalized()
	var up := right.cross(dir).normalized()
	# Slight natural roll around the sprig stem
	var roll := rng.randf_range(-0.65, 0.65)
	var c_r := cos(roll)
	var s_r := sin(roll)
	var r_rot := right * c_r + up * s_r
	var u_rot := -right * s_r + up * c_r

	# Gently arched & cupped 2x2 sprig quad (4 triangles) so cards never look like stiff flat planes
	var mid := base + dir * (length * 0.52) + u_rot * (length * 0.08)
	var tip := base + dir * length - u_rot * (length * 0.09)
	var hw_base := width * 0.42
	var hw_mid := width * 0.52
	var hw_tip := width * 0.46
	var cup := width * 0.09

	var b_l := base - r_rot * hw_base + u_rot * cup
	var b_r := base + r_rot * hw_base + u_rot * cup
	var m_l := mid - r_rot * hw_mid
	var m_r := mid + r_rot * hw_mid
	var t_l := tip - r_rot * hw_tip + u_rot * cup
	var t_r := tip + r_rot * hw_tip + u_rot * cup

	# 4x4 atlas tile UVs (small inset avoids mipmap bleed between tiles).
	# In foliage_atlas_col.png, sprig stem base is at bottom (v1) and tip is at top (v0).
	var pad := 0.005
	var u0 := float(tile.x) * 0.25 + pad
	var u1 := float(tile.x + 1) * 0.25 - pad
	var v0 := float(tile.y) * 0.25 + pad
	var v1 := float(tile.y + 1) * 0.25 - pad
	var vm := (v0 + v1) * 0.5

	# Smooth outward crown normal so leaf_cards.gdshader shades the bush volumetrically
	var n_base := ((base - crown_center).normalized() + Vector3.UP * 0.35).normalized()
	var n_mid := ((mid - crown_center).normalized() + Vector3.UP * 0.45).normalized()
	var n_tip := ((tip - crown_center).normalized() + Vector3.UP * 0.55).normalized()
	var color_mid := color_base.lerp(color_tip, 0.55)

	var verts := [
		b_l, m_l, m_r,  b_l, m_r, b_r,
		m_l, t_l, t_r,  m_l, t_r, m_r,
	]
	var uvs := [
		Vector2(u0, v1), Vector2(u0, vm), Vector2(u1, vm),  Vector2(u0, v1), Vector2(u1, vm), Vector2(u1, v1),
		Vector2(u0, vm), Vector2(u0, v0), Vector2(u1, v0),  Vector2(u0, vm), Vector2(u1, v0), Vector2(u1, vm),
	]
	var norms := [
		n_base, n_mid, n_mid,  n_base, n_mid, n_base,
		n_mid, n_tip, n_tip,   n_mid, n_tip, n_mid,
	]
	var cols := [
		color_base, color_mid, color_mid,  color_base, color_mid, color_base,
		color_mid, color_tip, color_tip,   color_mid, color_tip, color_mid,
	]
	for idx in 12:
		leaves.set_normal(norms[idx])
		leaves.set_uv(uvs[idx])
		leaves.set_color(cols[idx])
		leaves.add_vertex(verts[idx])

func _append_realistic_bush(
	stems: SurfaceTool,
	leaves: SurfaceTool,
	stem_mesh: CylinderMesh,
	center: Vector3,
	height: float,
	spread: float,
	species: int,
	density: float
) -> void:
	# 4 woodland species palettes mapped to 4x4 tiles in foliage_atlas_col.png
	var tile_sets := [
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(3, 0), Vector2i(1, 2)], # Hazel / broadleaf
		[Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 2)], # Dense woodland dogwood
		[Vector2i(2, 0), Vector2i(0, 2), Vector2i(1, 1), Vector2i(3, 1)], # Wild bramble / ivy-like
		[Vector2i(0, 1), Vector2i(2, 2), Vector2i(3, 3), Vector2i(1, 1)], # Fern / narrow woodland shoots
	]
	var base_tints := [
		Color(0.20, 0.31, 0.14),
		Color(0.17, 0.27, 0.13),
		Color(0.15, 0.24, 0.14),
		Color(0.22, 0.33, 0.15),
	]
	var tip_tints := [
		Color(0.32, 0.42, 0.19),
		Color(0.28, 0.38, 0.17),
		Color(0.25, 0.34, 0.18),
		Color(0.35, 0.44, 0.20),
	]
	var dry_tint := Color(0.28, 0.25, 0.13)

	var tiles: Array = tile_sets[species % tile_sets.size()]
	var sp_base: Color = base_tints[species % base_tints.size()]
	var sp_tip: Color = tip_tints[species % tip_tints.size()]
	var bush_var := rng.randf_range(0.84, 1.16)
	sp_base = Color(sp_base.r * bush_var, sp_base.g * bush_var, sp_base.b * bush_var)
	sp_tip = Color(sp_tip.r * bush_var, sp_tip.g * bush_var, sp_tip.b * bush_var)

	var crown_center := center + Vector3.UP * (height * 0.42)
	var is_low := height < 0.72
	var stem_count := rng.randi_range(3, 5) if is_low else clampi(int(round(lerpf(4.0, 8.0, clampf(height / 2.2, 0.0, 1.0)) * density)), 4, 9)

	for s in stem_count:
		# Irregular angular spacing so the bush silhouette is never symmetrical
		var az := TAU * (float(s) + rng.randf_range(-0.35, 0.35)) / float(stem_count) + rng.randf_range(-0.2, 0.2)
		var radial_dir := Vector3(cos(az), 0.0, sin(az))
		var root_off := radial_dir * rng.randf_range(0.04, spread * 0.28)
		var p0 := center + root_off - Vector3.UP * 0.04
		var stem_h := height * rng.randf_range(0.68, 1.05)
		var stem_r := spread * rng.randf_range(0.55, 1.08)

		# Two-segment crooked woody stem arching outward
		var bend_side := Vector3(-radial_dir.z, 0.0, radial_dir.x) * rng.randf_range(-0.18, 0.18) * spread
		var p1 := p0 + radial_dir * (stem_r * 0.48) + bend_side + Vector3.UP * (stem_h * rng.randf_range(0.46, 0.62))
		var p2 := p0 + radial_dir * stem_r + bend_side * 1.45 + Vector3.UP * stem_h

		var r_base := clampf(0.011 + height * 0.009, 0.012, 0.032) * rng.randf_range(0.8, 1.2)
		_append_branch_segment(stems, stem_mesh, p0, p1, r_base)
		_append_branch_segment(stems, stem_mesh, p1, p2, r_base * 0.62)

		# Collect branch segments (main upper stem + 1-2 forked side twigs) for leaf attachment
		var twigs_seg := [[p1, p2]]
		var forks := 1 if is_low else rng.randi_range(1, 2)
		for f in forks:
			var fork_origin := p1.lerp(p2, rng.randf_range(0.05, 0.55))
			var fork_az := az + rng.randf_range(-1.05, 1.05)
			var fork_dir := Vector3(cos(fork_az), rng.randf_range(0.18, 0.72), sin(fork_az)).normalized()
			var fork_len := stem_h * rng.randf_range(0.28, 0.48)
			var fork_tip := fork_origin + fork_dir * fork_len
			_append_branch_segment(stems, stem_mesh, fork_origin, fork_tip, r_base * 0.42)
			twigs_seg.append([fork_origin, fork_tip])

		# Place layered leafy sprig cards along the branches & forks
		for seg_idx in twigs_seg.size():
			var seg: Array = twigs_seg[seg_idx]
			var seg_a: Vector3 = seg[0]
			var seg_b: Vector3 = seg[1]
			var seg_dir := (seg_b - seg_a).normalized()
			var sprig_count := rng.randi_range(3, 5) if seg_idx == 0 else rng.randi_range(2, 4)
			for j in sprig_count:
				var t := rng.randf_range(0.18, 1.0)
				var attach := seg_a.lerp(seg_b, t)
				attach += Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.06, 0.06), rng.randf_range(-0.08, 0.08))
				var out := (attach - crown_center).normalized()
				var growth := (seg_dir * 0.55 + out * 0.45 + Vector3(rng.randf_range(-0.45, 0.45), rng.randf_range(-0.18, 0.42), rng.randf_range(-0.45, 0.45))).normalized()
				var card_len := clampf(lerpf(0.32, 0.62, clampf(height / 2.0, 0.0, 1.0)) * rng.randf_range(0.78, 1.24), 0.26, 0.72)
				var card_w := card_len * rng.randf_range(0.72, 1.05)

				# Volumetric self-shadowing: deeper/lower cards are darker, outer tips brighter
				var rel_h := clampf((attach.y - center.y) / maxf(height, 0.25), 0.0, 1.0)
				var rel_r := clampf(Vector2(attach.x - center.x, attach.z - center.z).length() / maxf(spread, 0.3), 0.0, 1.0)
				var shade := clampf(0.36 + 0.38 * rel_h + 0.30 * rel_r, 0.32, 1.05)
				var dry := rng.randf() < 0.14
				var c0 := (dry_tint if dry else sp_base) * (shade * 0.72)
				var c1 := (dry_tint.lightened(0.15) if dry else sp_tip) * shade
				var tile: Vector2i = tiles[rng.randi_range(0, tiles.size() - 1)]
				_append_leaf_sprig(leaves, attach, growth, crown_center, card_len, card_w, tile, c0, c1)

	# Ground-level leafy undergrowth shoots around the base so bushes root into the forest floor
	var base_sprigs := rng.randi_range(4, 7) if is_low else rng.randi_range(5, 9)
	for b in base_sprigs:
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(0.08, spread * 0.62)
		var attach := center + Vector3(cos(a) * r, rng.randf_range(0.03, minf(0.32, height * 0.45)), sin(a) * r)
		var growth := Vector3(cos(a) * rng.randf_range(0.55, 1.0), rng.randf_range(0.35, 0.95), sin(a) * rng.randf_range(0.55, 1.0)).normalized()
		var card_len := rng.randf_range(0.32, 0.56)
		var card_w := card_len * rng.randf_range(0.75, 1.05)
		var shade := rng.randf_range(0.42, 0.68)
		var tile: Vector2i = tiles[rng.randi_range(0, tiles.size() - 1)]
		_append_leaf_sprig(leaves, attach, growth, crown_center, card_len, card_w, tile, sp_base * (shade * 0.75), sp_tip * shade)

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
	skip_hint = Label.new()
	skip_hint.text = "[Spacja / Esc] Pomiń cutscenkę"
	skip_hint.add_theme_font_size_override("font_size", 18)
	skip_hint.add_theme_color_override("font_color", Color("d8cbbd"))
	skip_hint.add_theme_color_override("font_outline_color", Color(0.03, 0.01, 0.01, 0.92))
	skip_hint.add_theme_constant_override("outline_size", 4)
	skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	skip_hint.anchor_left = 0.62
	skip_hint.anchor_right = 0.97
	skip_hint.anchor_top = 0.92
	skip_hint.anchor_bottom = 0.98
	skip_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	skip_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skip_hint.visible = false
	caption_layer.add_child(skip_hint)

func start_prayer() -> void:
	if state != "idle":
		return
	state = "prayer"
	state_time = 0.0
	_start_line(0)

func is_prayer_cutscene_active() -> bool:
	return state == "prayer" or state == "charge"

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
	if is_instance_valid(skip_hint):
		skip_hint.visible = false

func _prepare_sky() -> void:
	if sky_ready:
		return
	tree = get_tree().get_first_node_in_group("dlc_tree_of_life")
	ritual_env = get_world_3d().environment
	if ritual_env == null:
		return
	sky_material = ShaderMaterial.new()
	sky_material.shader = load("res://dlc_mosciska/ritual_sky.gdshader")
	if ritual_env.sky != null and ritual_env.sky.sky_material is ShaderMaterial:
		var old_mat := ritual_env.sky.sky_material as ShaderMaterial
		for uniform in old_mat.shader.get_shader_uniform_list():
			var key := String(uniform["name"])
			var value = old_mat.get_shader_parameter(key)
			if value != null:
				sky_material.set_shader_parameter(key, value)
	var sky: Sky
	if ritual_env.sky == null:
		sky = Sky.new()
		sky.radiance_size = Sky.RADIANCE_SIZE_256
		sky.process_mode = Sky.PROCESS_MODE_REALTIME
	else:
		sky = ritual_env.sky.duplicate() as Sky
	sky.sky_material = sky_material
	ritual_env.sky = sky
	ritual_env.set_meta("ritual_bg_mode", ritual_env.background_mode)
	ritual_env.set_meta("ritual_bg_color", ritual_env.background_color)
	ritual_env.set_meta("ritual_fog_color", ritual_env.fog_light_color)
	ritual_env.set_meta("ritual_fog_sky_affect", ritual_env.fog_sky_affect)
	ritual_env.set_meta("ritual_vfog_albedo", ritual_env.volumetric_fog_albedo)
	ritual_env.set_meta("ritual_vfog_emission", ritual_env.volumetric_fog_emission)
	ritual_env.set_meta("ritual_ambient_color", ritual_env.ambient_light_color)
	ritual_env.set_meta("ritual_ambient_energy", ritual_env.ambient_light_energy)
	ritual_env.set_meta("ritual_saturation", ritual_env.adjustment_saturation)
	sky_ready = true

func _set_red(amount: float) -> void:
	red_amount = clampf(amount, 0.0, 1.0)
	_prepare_sky()
	if sky_ready:
		sky_material.set_shader_parameter("ritual_red", red_amount)
		var bg_base: Color = ritual_env.get_meta("ritual_bg_color")
		var fog_base: Color = ritual_env.get_meta("ritual_fog_color")
		var fog_sky_base: float = ritual_env.get_meta("ritual_fog_sky_affect")
		var vfog_albedo_base: Color = ritual_env.get_meta("ritual_vfog_albedo")
		var vfog_em_base: Color = ritual_env.get_meta("ritual_vfog_emission")
		var ambient_base: Color = ritual_env.get_meta("ritual_ambient_color")
		var energy_base: float = ritual_env.get_meta("ritual_ambient_energy")
		var sat_base: float = ritual_env.get_meta("ritual_saturation")
		if red_amount > 0.0:
			ritual_env.background_mode = Environment.BG_SKY
			ritual_env.background_color = bg_base.lerp(Color("6b0b0e"), red_amount)
			ritual_env.fog_sky_affect = lerpf(fog_sky_base, 0.22, red_amount)
			ritual_env.fog_light_color = fog_base.lerp(Color("b8161a"), red_amount)
			ritual_env.volumetric_fog_albedo = vfog_albedo_base.lerp(Color("d92226"), red_amount)
			ritual_env.volumetric_fog_emission = vfog_em_base.lerp(Color("3b0507"), red_amount)
			ritual_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			ritual_env.ambient_light_color = ambient_base.lerp(Color("c92424"), red_amount)
			ritual_env.ambient_light_energy = lerpf(energy_base, 0.58, red_amount)
			ritual_env.adjustment_saturation = lerpf(sat_base, 1.08, red_amount)
	if not is_instance_valid(tree):
		tree = get_tree().get_first_node_in_group("dlc_tree_of_life")
	if is_instance_valid(tree) and tree.has_method("set_ritual_power"):
		tree.call("set_ritual_power", red_amount)

func finish_ritual() -> void:
	_stop_voices()
	_end_sky_view()
	if is_instance_valid(skip_hint):
		skip_hint.visible = false
	state = "done"
	state_time = 0.0
	_set_red(1.0)
	animate(anim_time)
	set_process(false)
	set_process_input(false)

func _input(event: InputEvent) -> void:
	if not built or not is_prayer_cutscene_active() or get_tree().paused:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		finish_ritual()

func _process(delta: float) -> void:
	if not built:
		return
	anim_time += delta
	anim_tick += delta
	state_time += delta
	if is_instance_valid(skip_hint):
		skip_hint.visible = is_prayer_cutscene_active()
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

## Bieg po łuku wokół kapliczki, następnie do pnia i wspinaczka po korze.
func _run_position(index: int, u: float) -> Vector3:
	var start: Vector3 = starts[index]
	var ground_target: Vector3 = ground_targets[index]
	var radial := start - SHRINE
	var to_tree := (TREE - SHRINE).normalized()
	var side := Vector3.UP.cross(to_tree).normalized()
	var start_angle := atan2(radial.x, radial.z)
	var exit_angle := atan2(to_tree.x, to_tree.z)
	if u < 0.55:
		var turn := smoothstep(0.0, 0.38, u)
		var angle := lerp_angle(start_angle, exit_angle, turn)
		var radius := lerpf(radial.length(), 6.1, smoothstep(0.0, 0.32, u))
		radius = lerpf(radius, 10.1, smoothstep(0.32, 0.55, u))
		var offset := side * (float(index % 5) - 2.0) * 0.40 * smoothstep(0.38, 0.55, u)
		var pos := SHRINE + Vector3(sin(angle), 0.0, cos(angle)) * radius + offset
		pos.y = LifeTerrain.height_at(Vector2(pos.x, pos.z))
		return pos
	if u < 0.82:
		var gate := SHRINE + to_tree * 10.1 + side * (float(index % 5) - 2.0) * 0.40
		var pos := gate.lerp(ground_target, smoothstep(0.55, 0.82, u))
		pos.y = LifeTerrain.height_at(Vector2(pos.x, pos.z))
		return pos
	var climb_t := smoothstep(0.82, 1.0, u)
	var ang := attach_angles[index]
	var tree_base_y := LifeTerrain.height_at(Vector2(TREE.x, TREE.z))
	var h := lerpf(0.0, attach_heights[index], climb_t)
	var tc := TreeOfLife.trunk_center_at(h)
	var r := lerpf(TreeOfLife.trunk_radius_at(0.5, ang) + 0.45, TreeOfLife.trunk_radius_at(h, ang) - 0.05, climb_t)
	var climb_y := lerpf(ground_target.y, tree_base_y + attach_heights[index], climb_t)
	return Vector3(TREE.x + tc.x + cos(ang) * r, climb_y, TREE.z + tc.z + sin(ang) * r)

func animate(t: float) -> void:
	if is_instance_valid(fire_light):
		fire_light.light_energy = 5.5 + 0.9 * sin(t * 11.0) + 0.6 * sin(t * 19.3 + 0.8)
	for i in worshippers.size():
		var sk := worshippers[i]
		var base: Node3D = bodies[i]
		var bow := 0.5 + 0.5 * sin(t * 1.65 + phases[i])
		var run := 0.0
		var cling := 0.0
		var gait := sin(t * 11.0 + phases[i])
		if state == "run" or state == "done":
			var u := 1.0 if state == "done" else clampf((state_time - float(i) * 0.055) / RUN_SECONDS, 0.0, 1.0)
			var start: Vector3 = starts[i]
			var pos := _run_position(i, u)
			base.global_position = pos
			cling = 1.0 if state == "done" else smoothstep(0.82, 1.0, u)
			run = smoothstep(0.0, 0.13, u) * (1.0 - smoothstep(0.76, 0.88, u))
			var initial := atan2(SHRINE.x - start.x, SHRINE.z - start.z)
			if u >= 0.82 or state == "done":
				var h_now := lerpf(0.0, attach_heights[i], cling)
				var tc := TreeOfLife.trunk_center_at(h_now)
				var to_trunk_yaw := atan2(TREE.x + tc.x - pos.x, TREE.z + tc.z - pos.z)
				base.rotation.y = to_trunk_yaw
				base.rotation.x = lerpf(0.0, 0.22, cling)
			else:
				var direction := (_run_position(i, minf(u + 0.015, 1.0)) - _run_position(i, maxf(u - 0.015, 0.0))).normalized()
				var heading := atan2(direction.x, direction.z)
				base.rotation.y = lerp_angle(initial, heading, smoothstep(0.0, 0.12, u))
				base.rotation.x = 0.0
				var ground_y := LifeTerrain.height_at(Vector2(pos.x, pos.z))
				base.global_position.y = ground_y + lerpf(-0.19 * base.scale.y, 0.0, smoothstep(0.0, 0.14, u)) + absf(gait) * 0.045 * run
		else:
			base.global_position.y = -0.19 * base.scale.y
			base.rotation.x = 0.0
		var kneel := (1.0 if state in ["idle", "prayer", "charge"] else (1.0 - run)) * (1.0 - cling)
		var twitch := sin(t * 2.1 + phases[i]) * 0.04 * cling
		_bend(sk, "udo.L", Vector3(-1.02 * kneel + 0.86 * gait * run - 0.95 * cling, 0, 0))
		_bend(sk, "udo.R", Vector3(-1.02 * kneel - 0.86 * gait * run - 0.95 * cling, 0, 0))
		_bend(sk, "lydka.L", Vector3(1.82 * kneel + maxf(0.0, -gait) * 0.75 * run + 1.65 * cling, 0, 0))
		_bend(sk, "lydka.R", Vector3(1.82 * kneel + maxf(0.0, gait) * 0.75 * run + 1.65 * cling, 0, 0))
		_bend(sk, "stopa.L", Vector3(-0.45 * kneel - 0.35 * cling, 0, 0))
		_bend(sk, "stopa.R", Vector3(-0.45 * kneel - 0.35 * cling, 0, 0))
		_bend(sk, "tulow", Vector3((0.22 + 0.47 * bow) * kneel + 0.20 * run + 0.18 * cling, 0, 0.055 * sin(t * 1.1 + phases[i]) + twitch))
		_bend(sk, "glowa", Vector3((0.12 + 0.24 * bow) * kneel - 0.28 * cling, 0, 0))
		for side in [".L", ".R"]:
			var sign_side := 1.0 if side == ".L" else -1.0
			_bend(sk, "ramie" + side, Vector3((-0.92 - 0.12 * bow) * kneel - sign_side * gait * 0.7 * run - 1.45 * cling, -sign_side * (0.48 * kneel + 0.55 * cling), -sign_side * (0.16 * kneel + 0.35 * cling)))
			_bend(sk, "przedramie" + side, Vector3(-0.85 * kneel - 0.45 * run - 0.95 * cling, -sign_side * 0.18 * kneel, 0))
			_bend(sk, "dlon" + side, Vector3(-0.15 * kneel - 0.25 * cling, 0, 0))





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

