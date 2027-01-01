## Colossal leafless weeping-willow-like "Drzewo Życia" with a pulsing red laser beam
## shooting straight into the sky. Placed in a wide eerie clearing just off the forest road.
extends Node3D

const TRUNK_HEIGHT := 21.0
const LASER_HEIGHT := 340.0

var _laser_core: MeshInstance3D
var _laser_halo: MeshInstance3D
var _core_orb: MeshInstance3D
var _red_light: OmniLight3D
var _ritual_power := 0.0
var _beam_origin := Vector3.ZERO
var _crimson_mist: FogVolume
var _base_mat_core: StandardMaterial3D
var _base_mat_halo: StandardMaterial3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 6662026
	_build_tree()
	add_to_group("dlc_tree_of_life")
	_build_laser()
	_build_crimson_mist()
	_update_ritual_light()


func _build_tree() -> void:
	var bark := StandardMaterial3D.new()
	bark.albedo_texture = load("res://textures/proc_bark_alb.png")
	bark.normal_enabled = true
	bark.normal_texture = load("res://textures/proc_bark_nor.png")
	bark.roughness_texture = load("res://textures/proc_bark_rough.png")
	bark.albedo_color = Color(0.26, 0.21, 0.20)
	bark.roughness = 0.94
	bark.uv1_scale = Vector3(2.2, 3.0, 1.0)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Massive twisted gnarled trunk rising from flared base to crown fork (~21m).
	var segs := 10
	var sides := 11
	var prev_ring: Array[Vector3] = []
	for i in range(segs + 1):
		var t: float = float(i) / float(segs)
		var y: float = t * TRUNK_HEIGHT
		var radius: float = lerpf(3.45, 1.15, pow(t, 0.72)) + (0.65 * pow(1.0 - t, 3.0))
		var twist_x: float = sin(t * 4.2) * 0.85 * t
		var twist_z: float = cos(t * 3.4) * 0.75 * t
		var ring: Array[Vector3] = []
		for j in range(sides):
			var ang: float = TAU * float(j) / float(sides) + t * 0.55
			var fluted: float = radius * (1.0 + 0.14 * sin(ang * 4.0 + t * 3.0))
			ring.append(Vector3(twist_x + cos(ang) * fluted, y, twist_z + sin(ang) * fluted))
		if i > 0:
			for j in range(sides):
				var jn: int = (j + 1) % sides
				st.set_uv(Vector2(float(j) / sides, t))
				st.add_vertex(prev_ring[j])
				st.set_uv(Vector2(float(jn) / sides, t))
				st.add_vertex(ring[jn])
				st.set_uv(Vector2(float(jn) / sides, t - 1.0 / segs))
				st.add_vertex(prev_ring[jn])
				st.set_uv(Vector2(float(j) / sides, t))
				st.add_vertex(prev_ring[j])
				st.set_uv(Vector2(float(j) / sides, t + 1.0 / segs))
				st.add_vertex(ring[j])
				st.set_uv(Vector2(float(jn) / sides, t))
				st.add_vertex(ring[jn])
		prev_ring = ring

	# 2. Eight sprawling exposed gnarled roots gripping the ground.
	for r_idx in 8:
		var ang: float = TAU * float(r_idx) / 8.0 + _rng.randf_range(-0.18, 0.18)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var reach: float = _rng.randf_range(9.5, 14.5)
		var pts: Array[Vector3] = [
			dir * 1.4 + Vector3(0.0, 4.4, 0.0),
			dir * (reach * 0.36) + Vector3(0.0, 2.2 + _rng.randf_range(-0.3, 0.5), 0.0),
			dir * (reach * 0.72) + Vector3(0.0, 0.65, 0.0),
			dir * reach + Vector3(0.0, -0.35, 0.0),
		]
		_add_tube(st, pts, [1.05, 0.72, 0.42, 0.12], 7)

	# 3. Twelve huge arching leafless limbs curving outward and drooping like a weeping willow!
	var fork_top := Vector3(sin(4.2) * 0.85, 18.6, cos(3.4) * 0.75)
	for b_idx in 12:
		var ang: float = TAU * float(b_idx) / 12.0 + _rng.randf_range(-0.16, 0.16)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var reach: float = _rng.randf_range(12.5, 19.5)
		var apex_y: float = _rng.randf_range(26.5, 34.0)
		var start_y: float = _rng.randf_range(14.5, 19.5)
		var p0 := Vector3(fork_top.x * 0.6, start_y, fork_top.z * 0.6) + dir * 0.8
		var p1 := p0 + dir * (reach * 0.34) + Vector3(0.0, (apex_y - start_y) * 0.82, 0.0)
		var p2 := p0 + dir * (reach * 0.70) + Vector3(0.0, (apex_y - start_y) * 0.68, 0.0)
		var p3 := p0 + dir * reach + Vector3(0.0, _rng.randf_range(-4.5, 1.5), 0.0)
		var b_pts: Array[Vector3] = [p0, p1, p2, p3]
		_add_tube(st, b_pts, [0.92, 0.56, 0.30, 0.08], 6)

		# Secondary bare drooping willow whip tendrils hanging off each arching limb (ZERO leaves!).
		var whip_count: int = 8
		for w_idx in whip_count:
			var wu: float = 0.28 + float(w_idx) / float(whip_count) * 0.70
			var anchor: Vector3 = _sample_curve(b_pts, wu)
			var side_off := Vector3(_rng.randf_range(-1.4, 1.4), 0.0, _rng.randf_range(-1.4, 1.4))
			var drop: float = _rng.randf_range(8.5, 17.5)
			var sway_x: float = _rng.randf_range(-1.6, 1.6)
			var sway_z: float = _rng.randf_range(-1.6, 1.6)
			var wp0 := anchor
			var wp1 := anchor + side_off * 0.45 + Vector3(sway_x * 0.3, -drop * 0.32, sway_z * 0.3)
			var wp2 := anchor + side_off * 0.75 + Vector3(sway_x * 0.7, -drop * 0.70, sway_z * 0.7)
			var wp3 := anchor + side_off + Vector3(sway_x, -drop, sway_z)
			if wp3.y < 1.2:
				wp3.y = _rng.randf_range(1.2, 3.2)
			_add_tube(st, [wp0, wp1, wp2, wp3], [0.13, 0.085, 0.05, 0.018], 4)

	# 4. A few twisted upright dead crown prongs around the glowing laser emitter fork.
	for p_idx in 5:
		var ang: float = TAU * float(p_idx) / 5.0 + 0.35
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var base := fork_top + dir * 0.9 + Vector3(0.0, -1.2, 0.0)
		var mid := base + dir * _rng.randf_range(2.2, 3.6) + Vector3(0.0, _rng.randf_range(7.0, 10.5), 0.0)
		var tip := mid + dir * _rng.randf_range(0.8, 2.2) + Vector3(0.0, _rng.randf_range(6.5, 11.0), 0.0)
		_add_tube(st, [base, mid, tip], [0.58, 0.28, 0.05], 6)

	st.generate_normals()
	var mesh := st.commit() as ArrayMesh
	var mi := MeshInstance3D.new()
	mi.name = "Pień i gałęzie | wierzba"
	mi.mesh = mesh
	mi.material_override = bark
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)

	# Solid physics collision around the massive trunk so players cannot walk through it.
	var col := StaticBody3D.new()
	col.name = "Drzewo Życia | kolizja"
	var sh := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 2.9
	cap.height = 22.0
	sh.shape = cap
	sh.position.y = 11.0
	col.add_child(sh)
	add_child(col)


func _sample_curve(pts: Array[Vector3], u: float) -> Vector3:
	var n: int = pts.size() - 1
	var f: float = clampf(u, 0.0, 1.0) * float(n)
	var i0: int = clampi(int(floor(f)), 0, n - 1)
	var frac: float = f - float(i0)
	return pts[i0].lerp(pts[i0 + 1], frac)


func _add_tube(st: SurfaceTool, pts: Array[Vector3], radii: Array, sides: int) -> void:
	var prev_ring: Array[Vector3] = []
	for i in range(pts.size()):
		var p: Vector3 = pts[i]
		var r: float = float(radii[i])
		var tangent: Vector3
		if i == 0:
			tangent = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			tangent = (pts[i] - pts[i - 1]).normalized()
		else:
			tangent = (pts[i + 1] - pts[i - 1]).normalized()
		var ref := Vector3.UP if absf(tangent.y) < 0.92 else Vector3.RIGHT
		var u_ax := tangent.cross(ref).normalized()
		var v_ax := u_ax.cross(tangent).normalized()
		var ring: Array[Vector3] = []
		for j in range(sides):
			var ang: float = TAU * float(j) / float(sides)
			ring.append(p + (u_ax * cos(ang) + v_ax * sin(ang)) * r)
		if i > 0:
			for j in range(sides):
				var jn: int = (j + 1) % sides
				st.set_uv(Vector2(float(j) / sides, float(i) * 0.5))
				st.add_vertex(prev_ring[j])
				st.set_uv(Vector2(float(jn) / sides, float(i) * 0.5))
				st.add_vertex(ring[jn])
				st.set_uv(Vector2(float(jn) / sides, float(i - 1) * 0.5))
				st.add_vertex(prev_ring[jn])
				st.set_uv(Vector2(float(j) / sides, float(i) * 0.5))
				st.add_vertex(prev_ring[j])
				st.set_uv(Vector2(float(j) / sides, float(i + 1) * 0.5))
				st.add_vertex(ring[j])
				st.set_uv(Vector2(float(jn) / sides, float(i) * 0.5))
				st.add_vertex(ring[jn])
		prev_ring = ring


func _build_laser() -> void:
	var origin := Vector3(sin(4.2) * 0.85 * 0.6, 18.2, cos(3.4) * 0.75 * 0.6)
	_beam_origin = origin

	# Glowing crimson energy orb inside the willow fork.
	var orb_mat := StandardMaterial3D.new()
	orb_mat.albedo_color = Color(1.0, 0.20, 0.16)
	orb_mat.emission_enabled = true
	orb_mat.emission = Color(1.0, 0.08, 0.08)
	orb_mat.emission_energy_multiplier = 10.0
	orb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core_orb = MeshInstance3D.new()
	_core_orb.name = "Rdzeń lasera"
	var sph := SphereMesh.new()
	sph.radius = 1.15
	sph.height = 2.3
	_core_orb.mesh = sph
	_core_orb.position = origin
	_core_orb.material_override = orb_mat
	add_child(_core_orb)

	# Inner bright red-white laser beam shooting straight up into the sky!
	_base_mat_core = StandardMaterial3D.new()
	_base_mat_core.albedo_color = Color(1.0, 0.24, 0.22)
	_base_mat_core.emission_enabled = true
	_base_mat_core.emission = Color(1.0, 0.08, 0.08)
	_base_mat_core.emission_energy_multiplier = 14.0
	_base_mat_core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_laser_core = MeshInstance3D.new()
	_laser_core.name = "Czerwony laser | rdzeń"
	var cyl_c := CylinderMesh.new()
	cyl_c.top_radius = 0.22
	cyl_c.bottom_radius = 0.34
	cyl_c.height = LASER_HEIGHT
	cyl_c.radial_segments = 12
	_laser_core.mesh = cyl_c
	_laser_core.position = origin + Vector3(0.0, LASER_HEIGHT * 0.5, 0.0)
	_laser_core.material_override = _base_mat_core
	_laser_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_laser_core)

	# Outer translucent additive crimson beam sheath visible from far across the whole map!
	_base_mat_halo = StandardMaterial3D.new()
	_base_mat_halo.albedo_color = Color(1.0, 0.04, 0.05, 0.36)
	_base_mat_halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_base_mat_halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_base_mat_halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_base_mat_halo.cull_mode = BaseMaterial3D.CULL_DISABLED
	_laser_halo = MeshInstance3D.new()
	_laser_halo.name = "Czerwony laser | poświata"
	var cyl_h := CylinderMesh.new()
	cyl_h.top_radius = 1.65
	cyl_h.bottom_radius = 1.05
	cyl_h.height = LASER_HEIGHT
	cyl_h.radial_segments = 14
	_laser_halo.mesh = cyl_h
	_laser_halo.position = origin + Vector3(0.0, LASER_HEIGHT * 0.5, 0.0)
	_laser_halo.material_override = _base_mat_halo
	_laser_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_laser_halo)

	# Red beacon light illuminating the bare willow limbs & foggy clearing.
	_red_light = OmniLight3D.new()
	_red_light.name = "Światło lasera"
	_red_light.light_color = Color(1.0, 0.12, 0.10)
	_red_light.light_energy = 12.0
	_red_light.light_volumetric_fog_energy = 4.5
	_red_light.omni_range = 48.0
	_red_light.shadow_enabled = false
	_red_light.position = origin + Vector3(0.0, 1.5, 0.0)
	add_child(_red_light)


func _build_crimson_mist() -> void:
	var fog_mat := FogMaterial.new()
	fog_mat.albedo = Color(0.68, 0.11, 0.12)
	fog_mat.emission = Color(0.32, 0.02, 0.03)
	fog_mat.density = 0.065
	fog_mat.height_falloff = 0.14
	fog_mat.edge_fade = 0.5
	var fv := FogVolume.new()
	fv.name = "Czerwona mgła | Drzewo Życia"
	fv.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
	fv.size = Vector3(52.0, 16.0, 52.0)
	fv.position = Vector3(0.0, 5.5, 0.0)
	fv.material = fog_mat
	add_child(fv)
	_crimson_mist = fv


## 0 przed modlitwą, 1 po rozbłysku.
func set_ritual_power(value: float) -> void:
	_ritual_power = clampf(value, 0.0, 1.0)
	_update_ritual_light()

func _update_ritual_light() -> void:
	var visible_beam := _ritual_power > 0.002
	if is_instance_valid(_laser_core):
		_laser_core.visible = visible_beam
		_laser_core.position = _beam_origin + Vector3.UP * LASER_HEIGHT * _ritual_power * 0.5
	if is_instance_valid(_laser_halo):
		_laser_halo.visible = visible_beam
		_laser_halo.position = _beam_origin + Vector3.UP * LASER_HEIGHT * _ritual_power * 0.5
	if is_instance_valid(_core_orb):
		_core_orb.visible = visible_beam
	if is_instance_valid(_red_light):
		_red_light.light_energy = (11.0 + 3.8 * sin(float(Time.get_ticks_msec()) * 0.0038)) * _ritual_power
	if is_instance_valid(_crimson_mist):
		_crimson_mist.visible = visible_beam

func _process(_delta: float) -> void:
	var t := float(Time.get_ticks_msec()) * 0.001
	var pulse := 0.88 + 0.12 * sin(t * 3.8) + 0.06 * sin(t * 11.3)
	if is_instance_valid(_laser_core):
		_laser_core.scale = Vector3(pulse, maxf(_ritual_power, 0.001), pulse)
	if is_instance_valid(_laser_halo):
		var h_pulse := 0.92 + 0.16 * sin(t * 2.6 + 0.8)
		_laser_halo.scale = Vector3(h_pulse, maxf(_ritual_power, 0.001), h_pulse)
	if is_instance_valid(_core_orb):
		_core_orb.scale = Vector3.ONE * (0.94 + 0.12 * sin(t * 5.2)) * maxf(_ritual_power, 0.01)
	_update_ritual_light()


