## Colossal leafless weeping-willow-like "Drzewo Życia" with a pulsing red laser beam
## shooting straight into the sky. Detailed ancient bark, spiralling root-ribs, burls,
## black corrupted earth underneath, and glossy black resin streaks, puddles & falling drops.
extends Node3D

const LifeTerrain = preload("res://dlc_mosciska/life_terrain.gd")
const TREE_WORLD := Vector2(1110.0, -108.0)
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
var _limb_drop_anchors: Array[Vector3] = []
var _root_drop_anchors: Array[Vector3] = []
var _rng := RandomNumberGenerator.new()


static func trunk_center_at(y: float) -> Vector3:
	var t := clampf(y / TRUNK_HEIGHT, 0.0, 1.0)
	return Vector3(sin(t * 4.2) * 0.85 * t, y, cos(t * 3.4) * 0.75 * t)


static func trunk_radius_at(y: float, ang: float) -> float:
	var t := clampf(y / TRUNK_HEIGHT, 0.0, 1.0)
	var base_r := lerpf(3.55, 1.18, pow(t, 0.72)) + 0.75 * pow(1.0 - t, 3.0)
	var flute := (
		1.0
		+ 0.14 * sin(ang * 5.0 + t * 5.2)
		+ 0.07 * sin(ang * 9.0 - t * 3.4)
		+ 0.06 * cos(ang * 3.0 + t * 2.1)
	)
	return base_r * flute


func _local_ground_y(x: float, z: float, base_y: float) -> float:
	return LifeTerrain.height_at(Vector2(TREE_WORLD.x + x, TREE_WORLD.y + z)) - base_y


func _ready() -> void:
	_rng.seed = 6662026
	_build_tree()
	_build_black_earth()
	_build_black_resin()
	add_to_group("dlc_tree_of_life")
	_build_laser()
	_build_crimson_mist()
	_update_ritual_light()


func _build_tree() -> void:
	var base_y := LifeTerrain.height_at(TREE_WORLD)

	var bark := StandardMaterial3D.new()
	bark.albedo_texture = load("res://textures/proc_bark_alb.png")
	bark.normal_enabled = true
	bark.normal_texture = load("res://textures/proc_bark_nor.png")
	bark.roughness_texture = load("res://textures/proc_bark_rough.png")
	bark.albedo_color = Color(0.22, 0.18, 0.17)
	bark.roughness = 0.92
	bark.uv1_scale = Vector3(2.8, 4.0, 1.0)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Higher-resolution sculpted gnarled trunk rising from flared base to crown fork (~21m).
	var segs := 22
	var sides := 20
	var prev_ring: Array[Vector3] = []
	for i in range(segs + 1):
		var t: float = float(i) / float(segs)
		var y: float = t * TRUNK_HEIGHT
		var center := trunk_center_at(y)
		var ring: Array[Vector3] = []
		for j in range(sides):
			var ang: float = TAU * float(j) / float(sides) + t * 0.55
			var r: float = trunk_radius_at(y, ang)
			ring.append(Vector3(center.x + cos(ang) * r, y, center.z + sin(ang) * r))
		if i > 0:
			var t_prev := float(i - 1) / float(segs)
			for j in range(sides):
				var jn: int = (j + 1) % sides
				var u0 := float(j) / float(sides)
				var u1 := float(j + 1) / float(sides)
				st.set_uv(Vector2(u0, t_prev))
				st.add_vertex(prev_ring[j])
				st.set_uv(Vector2(u1, t))
				st.add_vertex(ring[jn])
				st.set_uv(Vector2(u1, t_prev))
				st.add_vertex(prev_ring[jn])
				st.set_uv(Vector2(u0, t_prev))
				st.add_vertex(prev_ring[j])
				st.set_uv(Vector2(u0, t))
				st.add_vertex(ring[j])
				st.set_uv(Vector2(u1, t))
				st.add_vertex(ring[jn])
		prev_ring = ring

	# 2. Eight spiraling sinewy bark root-ribs hugging the trunk from base up into the crown.
	for rib_idx in 8:
		var base_ang: float = TAU * float(rib_idx) / 8.0 + _rng.randf_range(-0.14, 0.14)
		var top_y: float = _rng.randf_range(14.0, 18.0)
		var rib_pts: Array[Vector3] = []
		var rib_radii: Array = []
		var rib_steps := 10
		var twist_dir := 1.0 if (rib_idx % 2 == 0) else -1.0
		var twist_amt := _rng.randf_range(0.55, 1.15) * twist_dir
		for k in range(rib_steps + 1):
			var u := float(k) / float(rib_steps)
			var y := lerpf(0.0, top_y, u)
			var ang := base_ang + u * twist_amt
			var c := trunk_center_at(y)
			var r := trunk_radius_at(y, ang) * lerpf(1.03, 0.94, u)
			var px := c.x + cos(ang) * r
			var pz := c.z + sin(ang) * r
			var py := y
			if k == 0:
				py = _local_ground_y(px, pz, base_y) - 0.18
			rib_pts.append(Vector3(px, py, pz))
			rib_radii.append(lerpf(0.68, 0.16, pow(u, 0.78)))
		_add_tube(st, rib_pts, rib_radii, 6)

	# Helper to append a transformed MeshDataTool mesh directly via add_vertex (avoids SurfaceTool format conflicts).
	var emit_mdt := func(mdt: MeshDataTool, xform: Transform3D, uv_scale: float) -> void:
		for fi in mdt.get_face_count():
			for vi in 3:
				var idx := mdt.get_face_vertex(fi, vi)
				var vp := xform * mdt.get_vertex(idx)
				st.set_uv(Vector2(vp.x * uv_scale + vp.z * uv_scale, vp.y * uv_scale))
				st.add_vertex(vp)

	# 3. Ten gnarled burls / bark knots protruding from the trunk.
	var burl_sphere := SphereMesh.new()
	burl_sphere.radius = 1.0
	burl_sphere.height = 2.0
	burl_sphere.radial_segments = 8
	burl_sphere.rings = 5
	var burl_base := ArrayMesh.new()
	burl_base.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, burl_sphere.get_mesh_arrays())
	for b_idx in 10:
		var by := _rng.randf_range(1.8, 13.5)
		var ang := _rng.randf_range(0.0, TAU)
		var c := trunk_center_at(by)
		var r := trunk_radius_at(by, ang)
		var outward := Vector3(cos(ang), 0.0, sin(ang))
		var pos := c + outward * (r * 0.80)
		var sx := _rng.randf_range(0.22, 0.44)
		var sy := _rng.randf_range(0.32, 0.65)
		var sz := _rng.randf_range(0.24, 0.46)
		var b_basis := Basis(Vector3.UP, -ang + _rng.randf_range(-0.35, 0.35)) * Basis.from_scale(Vector3(sx, sy, sz))
		var mdt := MeshDataTool.new()
		mdt.create_from_surface(burl_base, 0)
		for vi in mdt.get_vertex_count():
			var v := mdt.get_vertex(vi)
			var n := 1.0 + 0.18 * sin(v.x * 4.3 + b_idx) * cos(v.y * 3.7 - b_idx * 0.5)
			mdt.set_vertex(vi, v * n)
		emit_mdt.call(mdt, Transform3D(b_basis, pos), 0.4)

	# 4. Ten primary sprawling gnarled roots conforming to local terrain + 14 secondary forked surface roots.
	var secondary_count := 0
	for r_idx in 10:
		var ang: float = TAU * float(r_idx) / 10.0 + _rng.randf_range(-0.18, 0.18)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var reach: float = _rng.randf_range(10.5, 16.5)
		var pts: Array[Vector3] = []
		var radii: Array = [1.18, 0.88, 0.64, 0.44, 0.25, 0.09]
		var heights_above := [4.6, 2.5, 1.35, 0.58, 0.18, -0.22]
		var bend := _rng.randf_range(-1.4, 1.4)
		for k in 6:
			var u := float(k) / 5.0
			var dist := lerpf(1.45, reach, u)
			var off := side * (bend * sin(u * PI * 1.35))
			var px := dir.x * dist + off.x
			var pz := dir.z * dist + off.z
			var gy := _local_ground_y(px, pz, base_y)
			var arch := float(heights_above[k]) + (0.0 if k == 0 or k == 5 else _rng.randf_range(-0.18, 0.28))
			pts.append(Vector3(px, gy + arch, pz))
		_add_tube(st, pts, radii, 7)
		_root_drop_anchors.append(_sample_curve(pts, _rng.randf_range(0.22, 0.55)) + Vector3(0.0, -0.32, 0.0))

		# Forked secondary surface roots branching off the primary roots.
		var forks_here := 2 if secondary_count < 14 and (r_idx % 2 == 0 or secondary_count < 10) else 1
		for f_idx in forks_here:
			if secondary_count >= 14:
				break
			secondary_count += 1
			var f_anchor := _sample_curve(pts, _rng.randf_range(0.32, 0.68))
			var f_ang := ang + (1.0 if f_idx % 2 == 0 else -1.0) * _rng.randf_range(0.42, 0.95)
			var f_dir := Vector3(cos(f_ang), 0.0, sin(f_ang))
			var f_len := _rng.randf_range(3.6, 6.8)
			var f_pts: Array[Vector3] = []
			for k in 4:
				var u := float(k) / 3.0
				var px := f_anchor.x + f_dir.x * (f_len * u)
				var pz := f_anchor.z + f_dir.z * (f_len * u)
				var gy := _local_ground_y(px, pz, base_y)
				var py := f_anchor.y if k == 0 else gy + lerpf(0.36, -0.18, u)
				f_pts.append(Vector3(px, py, pz))
			_add_tube(st, f_pts, [0.34, 0.22, 0.13, 0.05], 5)

	# 5. Fourteen massive arching leafless limbs with forked secondary boughs & drooping willow whips.
	var fork_top := trunk_center_at(18.6)
	for b_idx in 14:
		var ang: float = TAU * float(b_idx) / 14.0 + _rng.randf_range(-0.15, 0.15)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var reach: float = _rng.randf_range(13.0, 20.5)
		var apex_y: float = _rng.randf_range(26.5, 35.0)
		var start_y: float = _rng.randf_range(14.5, 19.5)
		var start_c := trunk_center_at(start_y)
		var bend := _rng.randf_range(-2.2, 2.2)
		var p0 := start_c + dir * 0.85
		var p1 := p0 + dir * (reach * 0.20) + side * (bend * 0.35) + Vector3(0.0, (apex_y - start_y) * 0.56, 0.0)
		var p2 := p0 + dir * (reach * 0.42) + side * (bend * 0.72) + Vector3(0.0, (apex_y - start_y) * 0.90, 0.0)
		var p3 := p0 + dir * (reach * 0.65) + side * (bend * 0.92) + Vector3(0.0, (apex_y - start_y) * 0.82, 0.0)
		var p4 := p0 + dir * (reach * 0.85) + side * (bend * 0.60) + Vector3(0.0, (apex_y - start_y) * 0.34, 0.0)
		var p5 := p0 + dir * reach + side * (bend * 0.25) + Vector3(0.0, _rng.randf_range(-5.5, 0.8), 0.0)
		var b_pts: Array[Vector3] = [p0, p1, p2, p3, p4, p5]
		_add_tube(st, b_pts, [0.96, 0.72, 0.52, 0.34, 0.19, 0.075], 8)
		_limb_drop_anchors.append(_sample_curve(b_pts, _rng.randf_range(0.25, 0.65)) + Vector3(0.0, -0.26, 0.0))
		_limb_drop_anchors.append(_sample_curve(b_pts, _rng.randf_range(0.45, 0.85)) + Vector3(0.0, -0.20, 0.0))

		# Two crooked forked secondary boughs off each arching limb.
		for sb_idx in 2:
			var sb_u := _rng.randf_range(0.28, 0.62)
			var sb_origin := _sample_curve(b_pts, sb_u)
			var sb_ang := ang + (1.0 if sb_idx == 0 else -1.0) * _rng.randf_range(0.45, 0.95)
			var sb_dir := Vector3(cos(sb_ang), 0.0, sin(sb_ang))
			var sb_len := _rng.randf_range(5.0, 9.2)
			var sb_pts: Array[Vector3] = [
				sb_origin,
				sb_origin + sb_dir * (sb_len * 0.38) + Vector3(0.0, _rng.randf_range(1.6, 4.0), 0.0),
				sb_origin + sb_dir * (sb_len * 0.74) + Vector3(0.0, _rng.randf_range(-0.4, 2.2), 0.0),
				sb_origin + sb_dir * sb_len + Vector3(0.0, _rng.randf_range(-5.5, -1.8), 0.0),
			]
			_add_tube(st, sb_pts, [0.36, 0.22, 0.12, 0.045], 6)

		# Ten drooping bare willow whip tendrils per arching limb (some with tiny forked dead tips).
		var whip_count := 10
		for w_idx in whip_count:
			var wu: float = 0.24 + float(w_idx) / float(whip_count) * 0.74
			var anchor: Vector3 = _sample_curve(b_pts, wu)
			var side_off := Vector3(_rng.randf_range(-1.6, 1.6), 0.0, _rng.randf_range(-1.6, 1.6))
			var drop: float = _rng.randf_range(8.5, 18.0)
			var sway_x: float = _rng.randf_range(-1.8, 1.8)
			var sway_z: float = _rng.randf_range(-1.8, 1.8)
			var wp0 := anchor
			var wp1 := anchor + side_off * 0.45 + Vector3(sway_x * 0.3, -drop * 0.32, sway_z * 0.3)
			var wp2 := anchor + side_off * 0.75 + Vector3(sway_x * 0.7, -drop * 0.70, sway_z * 0.7)
			var wp3 := anchor + side_off + Vector3(sway_x, -drop, sway_z)
			if wp3.y < 1.3:
				wp3.y = _rng.randf_range(1.3, 3.3)
			_add_tube(st, [wp0, wp1, wp2, wp3], [0.12, 0.08, 0.045, 0.016], 4)
			if w_idx % 3 == 0:
				var tip_dir := Vector3(_rng.randf_range(-1.0, 1.0), -_rng.randf_range(0.6, 1.2), _rng.randf_range(-1.0, 1.0)).normalized()
				var tip_end := wp2 + tip_dir * _rng.randf_range(1.6, 3.1)
				if tip_end.y < 1.0:
					tip_end.y = 1.0
				_add_tube(st, [wp2, wp2.lerp(tip_end, 0.5), tip_end], [0.04, 0.024, 0.012], 4)

	# 6. Seven jagged upright dead crown prongs around the glowing laser emitter fork.
	for p_idx in 7:
		var ang: float = TAU * float(p_idx) / 7.0 + 0.25
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var base := fork_top + dir * 0.95 + Vector3(0.0, -1.2, 0.0)
		var mid := base + dir * _rng.randf_range(2.2, 3.8) + Vector3(0.0, _rng.randf_range(7.0, 11.2), 0.0)
		var tip := mid + dir * _rng.randf_range(0.8, 2.5) + Vector3(0.0, _rng.randf_range(6.5, 11.8), 0.0)
		_add_tube(st, [base, mid, tip], [0.60, 0.28, 0.05], 6)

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


func _build_black_earth() -> void:
	var base_y := LifeTerrain.height_at(TREE_WORLD)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var rings := 10
	var sides := 36
	var col_center := Color(0.012, 0.010, 0.012)
	var col_rim := Color(0.038, 0.032, 0.029)

	var grid: Array = []
	for r_idx in range(rings + 1):
		var u := float(r_idx) / float(rings)
		var ring_verts: Array[Vector3] = []
		var ring_cols: Array[Color] = []
		for s_idx in range(sides):
			var ang := TAU * float(s_idx) / float(sides)
			var wave := (
				1.35 * sin(ang * 2.0 + 0.6)
				+ 1.05 * cos(ang * 3.0 - 1.1)
				+ 0.72 * sin(ang * 5.0 + 2.3)
				+ 0.42 * cos(ang * 7.0 + 0.4)
			)
			var max_r := clampf(16.8 + wave, 14.5, 19.5)
			var dist := max_r * u
			var px := cos(ang) * dist
			var pz := sin(ang) * dist
			var lift := lerpf(0.055, -0.08, smoothstep(0.62, 1.0, u))
			if r_idx == rings:
				lift = -0.08
			var py := _local_ground_y(px, pz, base_y) + lift
			ring_verts.append(Vector3(px, py, pz))
			var shade := smoothstep(0.0, 1.0, u)
			var speck := _rng.randf_range(-0.008, 0.010)
			var c := col_center.lerp(col_rim, shade)
			ring_cols.append(Color(clampf(c.r + speck, 0.01, 1.0), clampf(c.g + speck, 0.01, 1.0), clampf(c.b + speck, 0.01, 1.0)))
		grid.append({"verts": ring_verts, "cols": ring_cols})

	for r_idx in range(rings):
		var v0: Array[Vector3] = grid[r_idx]["verts"]
		var c0: Array[Color] = grid[r_idx]["cols"]
		var v1: Array[Vector3] = grid[r_idx + 1]["verts"]
		var c1: Array[Color] = grid[r_idx + 1]["cols"]
		var u0 := float(r_idx) / float(rings)
		var u1 := float(r_idx + 1) / float(rings)
		for s_idx in range(sides):
			var sn := (s_idx + 1) % sides
			var a := v0[s_idx]
			var b := v0[sn]
			var c := v1[sn]
			var d := v1[s_idx]
			st.set_color(c0[s_idx]); st.set_uv(Vector2(a.x * 0.22, a.z * 0.22)); st.add_vertex(a)
			st.set_color(c1[sn]);    st.set_uv(Vector2(c.x * 0.22, c.z * 0.22)); st.add_vertex(c)
			st.set_color(c0[sn]);    st.set_uv(Vector2(b.x * 0.22, b.z * 0.22)); st.add_vertex(b)
			st.set_color(c0[s_idx]); st.set_uv(Vector2(a.x * 0.22, a.z * 0.22)); st.add_vertex(a)
			st.set_color(c1[s_idx]); st.set_uv(Vector2(d.x * 0.22, d.z * 0.22)); st.add_vertex(d)
			st.set_color(c1[sn]);    st.set_uv(Vector2(c.x * 0.22, c.z * 0.22)); st.add_vertex(c)
			var _ignore := u0 + u1

	# ~32 small blackened earth / charred root mounds scattered around the root flare.
	var mound_sph := SphereMesh.new()
	mound_sph.radius = 1.0
	mound_sph.height = 2.0
	mound_sph.radial_segments = 7
	mound_sph.rings = 4
	var mound_base := ArrayMesh.new()
	mound_base.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mound_sph.get_mesh_arrays())
	for m_idx in 32:
		var ang := _rng.randf_range(0.0, TAU)
		var dist := _rng.randf_range(2.6, 12.2)
		var px := cos(ang) * dist
		var pz := sin(ang) * dist
		var py := _local_ground_y(px, pz, base_y)
		var sx := _rng.randf_range(0.35, 1.15)
		var sy := _rng.randf_range(0.10, 0.34)
		var sz := _rng.randf_range(0.35, 1.15)
		var m_col := col_center.lerp(col_rim, _rng.randf_range(0.0, 0.45))
		var mdt := MeshDataTool.new()
		mdt.create_from_surface(mound_base, 0)
		var m_xform := Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)) * Basis.from_scale(Vector3(sx, sy, sz)), Vector3(px, py - sy * 0.15, pz))
		for fi in mdt.get_face_count():
			for vi in 3:
				var idx := mdt.get_face_vertex(fi, vi)
				var vp := m_xform * mdt.get_vertex(idx)
				st.set_color(m_col)
				st.set_uv(Vector2(vp.x * 0.4, vp.z * 0.4))
				st.add_vertex(vp)

	st.generate_normals()
	var earth_mat := StandardMaterial3D.new()
	earth_mat.vertex_color_use_as_albedo = true
	earth_mat.normal_enabled = true
	earth_mat.normal_texture = load("res://textures/proc_foliage_nor.png")
	earth_mat.normal_scale = 1.25
	earth_mat.roughness = 0.78
	earth_mat.uv1_scale = Vector3(1.8, 1.8, 1.8)

	var earth := MeshInstance3D.new()
	earth.name = "Czarna ziemia | Drzewo Życia"
	earth.mesh = st.commit()
	earth.material_override = earth_mat
	add_child(earth)


func _build_black_resin() -> void:
	var base_y := LifeTerrain.height_at(TREE_WORLD)

	var resin_mat := StandardMaterial3D.new()
	resin_mat.albedo_color = Color(0.015, 0.012, 0.018)
	resin_mat.roughness = 0.07
	resin_mat.metallic = 0.14
	resin_mat.clearcoat_enabled = true
	resin_mat.clearcoat = 1.0
	resin_mat.clearcoat_roughness = 0.05

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var drop_mesh := SphereMesh.new()
	drop_mesh.radius = 1.0
	drop_mesh.height = 2.0
	drop_mesh.radial_segments = 7
	drop_mesh.rings = 5
	var drop_arr := ArrayMesh.new()
	drop_arr.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, drop_mesh.get_mesh_arrays())
	var drop_mdt := MeshDataTool.new()
	drop_mdt.create_from_surface(drop_arr, 0)
	var emit_drop := func(pos: Vector3, scale_v: Vector3) -> void:
		var xf := Transform3D(Basis.from_scale(scale_v), pos)
		for fi in drop_mdt.get_face_count():
			for vi in 3:
				var idx := drop_mdt.get_face_vertex(fi, vi)
				var vp := xf * drop_mdt.get_vertex(idx)
				st.set_uv(Vector2(vp.x, vp.y))
				st.add_vertex(vp)

	# 1. 32 thick oozing black resin rivulets running down the trunk surface with a teardrop blob at the bottom.
	for rv_idx in 32:
		var ang := _rng.randf_range(0.0, TAU)
		var y_start := _rng.randf_range(3.8, 14.5)
		var y_end := maxf(0.15, y_start - _rng.randf_range(2.2, 8.8))
		var steps := 7
		var r_pts: Array[Vector3] = []
		var r_radii: Array = []
		var wobble := _rng.randf_range(-0.18, 0.18)
		for k in range(steps + 1):
			var u := float(k) / float(steps)
			var y := lerpf(y_start, y_end, u)
			var a := ang + sin(u * PI * 2.0 + rv_idx) * wobble
			var c := trunk_center_at(y)
			var r := trunk_radius_at(y, a) + 0.04
			r_pts.append(Vector3(c.x + cos(a) * r, y, c.z + sin(a) * r))
			r_radii.append(lerpf(0.04, 0.105, u) * _rng.randf_range(0.85, 1.25))
		_add_tube(st, r_pts, r_radii, 5)
		var tip := r_pts[r_pts.size() - 1]
		var blob_r := float(r_radii[r_radii.size() - 1]) * 1.65
		emit_drop.call(tip - Vector3.UP * (blob_r * 0.7), Vector3(blob_r, blob_r * 1.65, blob_r))

	# 2. Hanging black resin droplets anchored directly beneath real arching limbs and roots.
	for pos in _limb_drop_anchors:
		var dr := _rng.randf_range(0.08, 0.16)
		emit_drop.call(pos, Vector3(dr, dr * 2.3, dr))
	for pos in _root_drop_anchors:
		var dr := _rng.randf_range(0.07, 0.14)
		emit_drop.call(pos, Vector3(dr, dr * 2.1, dr))

	# 3. 14 glossy black resin puddles pooled on the black earth between the roots.
	for p_idx in 14:
		var ang := TAU * float(p_idx) / 14.0 + _rng.randf_range(-0.22, 0.22)
		var dist := _rng.randf_range(3.6, 12.6)
		var cx := cos(ang) * dist
		var cz := sin(ang) * dist
		var p_rad := _rng.randf_range(0.75, 2.05)
		var p_sides := 16
		var center_y := _local_ground_y(cx, cz, base_y) + 0.065
		var center_v := Vector3(cx, center_y, cz)
		var rim: Array[Vector3] = []
		for k in p_sides:
			var pa := TAU * float(k) / float(p_sides)
			var pr := p_rad * (1.0 + 0.24 * sin(pa * 3.0 + p_idx) + 0.14 * cos(pa * 5.0 - p_idx * 0.7))
			var px := cx + cos(pa) * pr
			var pz := cz + sin(pa) * pr
			rim.append(Vector3(px, _local_ground_y(px, pz, base_y) + 0.06, pz))
		for k in p_sides:
			var kn := (k + 1) % p_sides
			st.add_vertex(center_v)
			st.add_vertex(rim[kn])
			st.add_vertex(rim[k])

	st.generate_normals()
	var resin_mi := MeshInstance3D.new()
	resin_mi.name = "Czarna żywica | smugi i kałuże"
	resin_mi.mesh = st.commit()
	resin_mi.material_override = resin_mat
	resin_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(resin_mi)

	# 4. Two animated CPUParticles3D emitters dripping glossy black resin droplets continuously.
	var teardrop := SphereMesh.new()
	teardrop.radius = 0.045
	teardrop.height = 0.19
	teardrop.radial_segments = 6
	teardrop.rings = 4
	teardrop.material = resin_mat

	var trunk_drips := CPUParticles3D.new()
	trunk_drips.name = "Krople żywicy | pień"
	trunk_drips.amount = 28
	trunk_drips.lifetime = 2.2
	trunk_drips.preprocess = 1.5
	trunk_drips.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	trunk_drips.emission_ring_axis = Vector3.UP
	trunk_drips.emission_ring_radius = 2.6
	trunk_drips.emission_ring_inner_radius = 1.8
	trunk_drips.emission_ring_height = 2.4
	trunk_drips.direction = Vector3.DOWN
	trunk_drips.spread = 4.0
	trunk_drips.initial_velocity_min = 0.25
	trunk_drips.initial_velocity_max = 0.65
	trunk_drips.gravity = Vector3(0.0, -6.5, 0.0)
	trunk_drips.mesh = teardrop
	trunk_drips.position = Vector3(0.0, 11.5, 0.0)
	add_child(trunk_drips)

	var canopy_drips := CPUParticles3D.new()
	canopy_drips.name = "Krople żywicy | korona"
	canopy_drips.amount = 36
	canopy_drips.lifetime = 2.6
	canopy_drips.preprocess = 1.8
	canopy_drips.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	canopy_drips.emission_ring_axis = Vector3.UP
	canopy_drips.emission_ring_radius = 9.5
	canopy_drips.emission_ring_inner_radius = 3.2
	canopy_drips.emission_ring_height = 3.2
	canopy_drips.direction = Vector3.DOWN
	canopy_drips.spread = 3.5
	canopy_drips.initial_velocity_min = 0.2
	canopy_drips.initial_velocity_max = 0.55
	canopy_drips.gravity = Vector3(0.0, -6.5, 0.0)
	canopy_drips.mesh = teardrop
	canopy_drips.position = Vector3(0.0, 14.0, 0.0)
	add_child(canopy_drips)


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
	var origin := trunk_center_at(18.2)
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
