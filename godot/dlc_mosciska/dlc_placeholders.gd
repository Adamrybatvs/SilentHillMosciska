extends RefCounted

## Reusable factory for DLC characters, props, vehicles & barrier dome.
## Replace any placeholder by passing a real .glb path later.

const BARRIER_SHADER := """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 rim_color : source_color = vec4(0.28, 0.78, 1.0, 1.0);
uniform vec4 hit_color : source_color = vec4(1.0, 0.16, 0.10, 1.0);
uniform vec3 hit_pos = vec3(145.0, 4.0, 0.0);
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform float crack_amount : hint_range(0.0, 1.0) = 0.0;
uniform float alpha_strength : hint_range(0.0, 1.0) = 0.34;

varying vec3 world_pos;
varying vec3 world_nrm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - world_pos);
	float ndv = abs(dot(normalize(world_nrm), view_dir));
	float fresnel = pow(1.0 - ndv, 2.2);

	float wave = 0.5 + 0.5 * sin(world_pos.y * 0.55 - TIME * 1.9 + sin(world_pos.x * 0.18 + world_pos.z * 0.18) * 3.0);
	float grid_x = abs(fract(world_pos.x * 0.22 + world_pos.z * 0.12) - 0.5);
	float grid_y = abs(fract(world_pos.y * 0.22) - 0.5);
	float hex_line = smoothstep(0.45, 0.495, max(grid_x, grid_y));

	float d_hit = distance(world_pos, hit_pos);
	float ripple = smoothstep(28.0, 0.0, d_hit) * (0.55 + 0.45 * sin(d_hit * 1.4 - TIME * 14.0)) * hit_flash;

	float crack_n = abs(sin(world_pos.x * 0.31 + sin(world_pos.y * 0.43) * 2.2) * cos(world_pos.z * 0.29 - world_pos.y * 0.27));
	float crack_mask = smoothstep(0.14 * crack_amount, 0.02, crack_n) * step(0.01, crack_amount);

	vec3 base_col = mix(rim_color.rgb, vec3(0.95, 0.92, 0.65), hex_line * 0.32 + wave * 0.16);
	base_col = mix(base_col, hit_color.rgb, clamp(ripple * 1.4, 0.0, 1.0));
	base_col = mix(base_col, vec3(1.0, 0.35, 0.22), crack_mask * 1.2);

	float alpha = (fresnel * 0.72 + hex_line * 0.24 + wave * 0.08 + ripple * 0.85 + crack_mask * 0.95) * alpha_strength;
	alpha *= smoothstep(-4.0, 3.0, world_pos.y);
	ALBEDO = base_col * (1.2 + hit_flash * 1.1 + crack_amount * 1.8);
	ALPHA = clamp(alpha, 0.0, 0.95);
}
"""


static func _make_mat(col: Color, rough := 0.78, metal := 0.0, emit := Color.BLACK, emit_energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_energy > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_energy
	return m


static func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_cyl(parent: Node3D, top_r: float, bot_r: float, height: float, pos: Vector3, mat: Material, rot := Vector3.ZERO, segs := 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = top_r
	cyl.bottom_radius = bot_r
	cyl.height = height
	cyl.radial_segments = segs
	mi.mesh = cyl
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_sphere(parent: Node3D, radius: float, pos: Vector3, mat: Material, scale_v := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	sph.radial_segments = 12
	sph.rings = 8
	mi.mesh = sph
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale_v
	parent.add_child(mi)
	return mi


static func add_label(parent: Node3D, text: String, y: float, col := Color("f0e4d2"), font_size := 28) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.position = Vector3(0.0, y, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = false
	lbl.font_size = font_size
	lbl.outline_size = 6
	lbl.modulate = col
	lbl.outline_modulate = Color(0.04, 0.03, 0.03, 0.92)
	lbl.pixel_size = 0.0052
	parent.add_child(lbl)
	return lbl


static func _apply_character_materials(inst: Node3D, glb_path: String) -> void:
	if glb_path == "res://characters/krzychu/krzychu.glb":
		var straight := ShaderMaterial.new()
		straight.shader = load("res://characters/krzychu/flannel.gdshader")
		var diagonal := straight.duplicate() as ShaderMaterial
		diagonal.set_shader_parameter("bias", true)
		var portrait := ShaderMaterial.new()
		portrait.shader = load("res://characters/krzychu/face.gdshader")
		portrait.set_shader_parameter("portrait", load("res://characters/krzychu/krzychu_face.webp"))
		var replacements := {"Flannel": straight, "Bias": diagonal, "Face": portrait}
		for mesh_node in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mesh_node as MeshInstance3D
			if mi.mesh == null:
				continue
			for i in mi.mesh.get_surface_count():
				var source: Material = mi.mesh.surface_get_material(i)
				if source and replacements.has(source.resource_name):
					mi.set_surface_override_material(i, replacements[source.resource_name])
	elif glb_path == "res://characters/jacek/jacek.glb":
		var face := ShaderMaterial.new()
		face.shader = load("res://characters/jacek/face.gdshader")
		face.set_shader_parameter("portrait", load("res://characters/jacek/portrait.png"))
		for mesh_node in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mesh_node as MeshInstance3D
			if mi.mesh == null:
				continue
			for i in mi.mesh.get_surface_count():
				var source: Material = mi.mesh.surface_get_material(i)
				if source and source.resource_name == "Face":
					mi.set_surface_override_material(i, face)


static func _load_gltf_runtime(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return null
	if doc.append_from_buffer(bytes, "", state) != OK:
		return null
	return doc.generate_scene(state) as Node3D


static func _fit_model_to_height(inst: Node3D, target_height: float) -> void:
	var meshes := inst.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		return
	var has_bounds := false
	var min_y := 0.0
	var max_y := 0.0
	for n in meshes:
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var aabb := mi.mesh.get_aabb()
		var xf := Transform3D.IDENTITY
		var cur: Node = mi
		while cur != null and cur != inst:
			if cur is Node3D:
				xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		for cx in [aabb.position.x, aabb.end.x]:
			for cy in [aabb.position.y, aabb.end.y]:
				for cz in [aabb.position.z, aabb.end.z]:
					var p: Vector3 = xf * Vector3(cx, cy, cz)
					if not has_bounds:
						min_y = p.y
						max_y = p.y
						has_bounds = true
					else:
						min_y = minf(min_y, p.y)
						max_y = maxf(max_y, p.y)
	if not has_bounds:
		return
	var raw_h := max_y - min_y
	if raw_h <= 0.001:
		return
	var sc := 1.0
	if raw_h < target_height * 0.75 or raw_h > target_height * 1.25:
		sc = target_height / raw_h
		inst.scale = Vector3.ONE * sc
	inst.position.y = -min_y * sc


static func load_or_placeholder(glb_path: String, label_text: String, coat_col: Color, accent_col: Color, height := 1.75) -> Node3D:
	var root := Node3D.new()
	root.name = label_text
	var inst: Node3D = null
	if glb_path != "" and ResourceLoader.exists(glb_path):
		var res = load(glb_path)
		if res is PackedScene:
			inst = (res as PackedScene).instantiate() as Node3D
	if inst == null and glb_path != "" and FileAccess.file_exists(glb_path):
		inst = _load_gltf_runtime(glb_path)
		if inst != null:
			_fit_model_to_height(inst, height)
	if inst != null:
		_apply_character_materials(inst, glb_path)
		if glb_path in [
			"res://characters/jacek/jacek.glb",
			"res://characters/stasiu/stasiu.glb",
			"res://characters/henas/henas.glb",
		]:
			inst.rotation.y = PI
		root.add_child(inst)
		if label_text != "":
			add_label(root, label_text, height + 0.35)
		return root
	var body := make_humanoid(label_text, coat_col, accent_col, height)
	root.add_child(body)
	return root


static func make_humanoid(label_text: String, coat_col: Color, accent_col: Color, height := 1.75) -> Node3D:
	var root := Node3D.new()
	root.name = label_text if label_text != "" else "Postac"
	root.set_meta("placeholder_rig", true)
	var s := height / 1.75
	var coat := _make_mat(coat_col, 0.85)
	var accent := _make_mat(accent_col, 0.72)
	var skin := _make_mat(Color("d6b298"), 0.78)
	var boot := _make_mat(Color("221c18"), 0.88)

	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)

	# Articulated legs (pivot at hips, facing +Z)
	for pair in [["l", -0.11 * s], ["r", 0.11 * s]]:
		var side: String = pair[0]
		var lx: float = pair[1]
		var hip := Node3D.new()
		hip.name = "hip_" + side
		hip.position = Vector3(lx, 0.80 * s, 0.0)
		body.add_child(hip)
		_add_cyl(hip, 0.09 * s, 0.082 * s, 0.40 * s, Vector3(0.0, -0.20 * s, 0.0), accent)
		var knee := Node3D.new()
		knee.name = "knee_" + side
		knee.position = Vector3(0.0, -0.39 * s, 0.0)
		hip.add_child(knee)
		_add_cyl(knee, 0.08 * s, 0.072 * s, 0.38 * s, Vector3(0.0, -0.19 * s, 0.0), accent)
		_add_box(knee, Vector3(0.14 * s, 0.10 * s, 0.24 * s), Vector3(0.0, -0.36 * s, 0.05 * s), boot)

	# Torso & shoulders
	_add_box(body, Vector3(0.42 * s, 0.56 * s, 0.24 * s), Vector3(0.0, 1.08 * s, 0.0), coat)
	_add_box(body, Vector3(0.46 * s, 0.12 * s, 0.26 * s), Vector3(0.0, 1.32 * s, 0.0), accent)

	# Articulated arms
	for pair in [["l", -0.28 * s, 0.08], ["r", 0.28 * s, -0.08]]:
		var side: String = pair[0]
		var ax: float = pair[1]
		var tilt: float = pair[2]
		var sh := Node3D.new()
		sh.name = "shoulder_" + side
		sh.position = Vector3(ax, 1.32 * s, 0.0)
		sh.rotation.z = tilt
		body.add_child(sh)
		_add_cyl(sh, 0.068 * s, 0.058 * s, 0.30 * s, Vector3(0.0, -0.15 * s, 0.0), coat)
		var elbow := Node3D.new()
		elbow.name = "elbow_" + side
		elbow.position = Vector3(0.0, -0.28 * s, 0.0)
		sh.add_child(elbow)
		_add_cyl(elbow, 0.056 * s, 0.048 * s, 0.28 * s, Vector3(0.0, -0.14 * s, 0.0), coat)
		_add_sphere(elbow, 0.055 * s, Vector3(0.0, -0.30 * s, 0.0), skin)

	# Neck & head
	_add_cyl(body, 0.065 * s, 0.075 * s, 0.12 * s, Vector3(0.0, 1.40 * s, 0.0), skin)
	_add_sphere(body, 0.14 * s, Vector3(0.0, 1.56 * s, 0.0), skin, Vector3(0.95, 1.08, 1.0))
	# Hat/cap accent
	_add_cyl(body, 0.135 * s, 0.145 * s, 0.09 * s, Vector3(0.0, 1.66 * s, 0.0), accent)

	if label_text != "":
		add_label(root, label_text, height + 0.35)
	return root


static func make_ghost_grzes() -> Node3D:
	var root := Node3D.new()
	root.name = "Duch Grzegorza Szulca"

	var ghost_mat := StandardMaterial3D.new()
	ghost_mat.albedo_color = Color(0.55, 0.92, 1.0, 0.62)
	ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_mat.emission_enabled = true
	ghost_mat.emission = Color(0.42, 0.88, 1.0)
	ghost_mat.emission_energy_multiplier = 2.4
	ghost_mat.roughness = 0.25
	ghost_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var visual: Node3D = null
	var glb_path := "res://monument/grzes.glb"
	if ResourceLoader.exists(glb_path):
		var res = load(glb_path)
		if res is PackedScene:
			visual = (res as PackedScene).instantiate() as Node3D
	if visual == null:
		visual = make_humanoid("", Color(0.55, 0.92, 1.0), Color(0.95, 0.84, 0.45), 1.88)
	root.add_child(visual)

	for node in visual.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		mi.material_override = ghost_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Golden ghostly crown halo
	var crown_mat := _make_mat(Color(1.0, 0.88, 0.42, 0.85), 0.2, 0.6, Color(1.0, 0.82, 0.32), 2.8)
	crown_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var crown := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.19
	torus.outer_radius = 0.25
	crown.mesh = torus
	crown.material_override = crown_mat
	crown.position = Vector3(0.0, 2.08, 0.0)
	root.add_child(crown)

	var glow := OmniLight3D.new()
	glow.light_color = Color(0.48, 0.88, 1.0)
	glow.light_energy = 3.2
	glow.omni_range = 10.0
	glow.position = Vector3(0.0, 1.6, 0.0)
	root.add_child(glow)

	add_label(root, "Duch Grzegorza Szulca\n(Król • Premier • Papież • Prezydent)", 2.58, Color("b9f4ff"), 24)
	return root


static func make_bezimienny() -> Node3D:
	var root := Node3D.new()
	root.name = "Bezimienny"
	root.set_meta("placeholder_rig", true)

	var cloak := _make_mat(Color("161213"), 0.88)
	var bark := _make_mat(Color("261c17"), 0.90)
	var resin := _make_mat(Color("09070a"), 0.08, 0.18)
	resin.clearcoat_enabled = true
	resin.clearcoat = 1.0
	resin.clearcoat_roughness = 0.05
	var eye_mat := _make_mat(Color("f5f0dc"), 0.2, 0.0, Color("ffe8b8"), 4.2)

	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)

	# Articulated tall gaunt legs (hip -> knee -> shin)
	for pair in [["l", -0.15], ["r", 0.15]]:
		var side: String = pair[0]
		var lx: float = pair[1]
		var hip := Node3D.new()
		hip.name = "hip_" + side
		hip.position = Vector3(lx, 1.15, 0.0)
		body.add_child(hip)
		_add_cyl(hip, 0.085, 0.072, 0.58, Vector3(0.0, -0.29, 0.0), bark)
		var knee := Node3D.new()
		knee.name = "knee_" + side
		knee.position = Vector3(0.0, -0.58, 0.0)
		hip.add_child(knee)
		_add_cyl(knee, 0.070, 0.055, 0.57, Vector3(0.0, -0.285, 0.0), bark)
		_add_box(knee, Vector3(0.13, 0.09, 0.26), Vector3(0.0, -0.53, 0.06), bark)

	# Hooded cloak body (~2.45m)
	_add_cyl(body, 0.24, 0.40, 1.18, Vector3(0.0, 1.42, 0.0), cloak)
	_add_box(body, Vector3(0.62, 0.22, 0.34), Vector3(0.0, 1.88, 0.0), bark)

	# Articulated long twisted arms (shoulder -> elbow -> forearm)
	for pair in [["l", -0.35, 0.14], ["r", 0.35, -0.14]]:
		var side: String = pair[0]
		var ax: float = pair[1]
		var tilt: float = pair[2]
		var sh := Node3D.new()
		sh.name = "shoulder_" + side
		sh.position = Vector3(ax, 1.84, 0.04)
		sh.rotation.z = tilt
		body.add_child(sh)
		_add_cyl(sh, 0.062, 0.048, 0.56, Vector3(0.0, -0.28, 0.0), bark)
		var elbow := Node3D.new()
		elbow.name = "elbow_" + side
		elbow.position = Vector3(0.0, -0.55, 0.0)
		sh.add_child(elbow)
		_add_cyl(elbow, 0.048, 0.036, 0.58, Vector3(0.0, -0.29, 0.04), bark, Vector3(0.16, 0.0, 0.0))

	# Black resin drips on shoulders
	_add_sphere(body, 0.065, Vector3(-0.28, 1.78, 0.10), resin, Vector3(0.8, 2.2, 0.8))
	_add_sphere(body, 0.055, Vector3(0.30, 1.74, 0.08), resin, Vector3(0.8, 2.0, 0.8))

	# Head & glowing pale eyes
	_add_sphere(body, 0.17, Vector3(0.0, 2.18, 0.04), cloak, Vector3(0.92, 1.15, 1.05))
	_add_sphere(body, 0.028, Vector3(-0.06, 2.19, 0.19), eye_mat)
	_add_sphere(body, 0.028, Vector3(0.06, 2.19, 0.19), eye_mat)

	# Antler / branch crown silhouette
	_add_cyl(body, 0.015, 0.045, 0.65, Vector3(-0.18, 2.48, -0.02), bark, Vector3(-0.18, 0.0, 0.42))
	_add_cyl(body, 0.012, 0.028, 0.34, Vector3(-0.35, 2.66, -0.04), bark, Vector3(0.12, 0.0, 0.85))
	_add_cyl(body, 0.015, 0.045, 0.65, Vector3(0.18, 2.48, -0.02), bark, Vector3(-0.18, 0.0, -0.42))
	_add_cyl(body, 0.012, 0.028, 0.34, Vector3(0.35, 2.66, -0.04), bark, Vector3(0.12, 0.0, -0.85))

	add_label(root, "BEZIMIENNY", 3.05, Color("ff9e8e"), 30)
	return root


static func make_ritual_child_node() -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var data := FileAccess.get_file_as_bytes("res://dlc_mosciska/ritual_creature.bin")
	if not data.is_empty() and doc.append_from_buffer(data, "", state) == OK:
		var model := doc.generate_scene(state) as Node3D
		if model != null:
			var palette := {
				"Skora_kora": Color("79675c"), "Czern": Color("302723"),
				"Galezie": Color("514034"), "Plaszcz": Color("493c33")
			}
			for node in model.find_children("*", "MeshInstance3D", true, false):
				var mi := node as MeshInstance3D
				for surface in mi.mesh.get_surface_count():
					var source := mi.get_active_material(surface) as StandardMaterial3D
					if source != null and palette.has(source.resource_name):
						var lit := source.duplicate() as StandardMaterial3D
						lit.albedo_color = palette[source.resource_name]
						lit.emission_enabled = false
						mi.set_surface_override_material(surface, lit)
			return model
	return make_humanoid("Dziecko Basi", Color("3a3028"), Color("211915"), 1.15)


static func make_horse() -> Node3D:
	var root := Node3D.new()
	root.name = "Koń Janusza Roli"
	var coat := _make_mat(Color("5d3922"), 0.80)
	var mane := _make_mat(Color("1c130d"), 0.90)
	var saddle := _make_mat(Color("3a2214"), 0.65)
	var hoof := _make_mat(Color("1a1614"), 0.85)

	# Body facing +Z
	_add_box(root, Vector3(0.62, 0.64, 1.52), Vector3(0.0, 1.16, 0.0), coat)
	_add_box(root, Vector3(0.68, 0.16, 0.62), Vector3(0.0, 1.50, -0.05), saddle)

	# Articulated legs (pivot at y = 0.96)
	var leg_defs := [
		["horse_fl", -0.21, 0.54],
		["horse_fr", 0.21, 0.54],
		["horse_bl", -0.21, -0.56],
		["horse_br", 0.21, -0.56],
	]
	for ld in leg_defs:
		var pivot := Node3D.new()
		pivot.name = ld[0]
		pivot.position = Vector3(ld[1], 0.96, ld[2])
		root.add_child(pivot)
		_add_cyl(pivot, 0.075, 0.055, 0.88, Vector3(0.0, -0.44, 0.0), coat)
		_add_cyl(pivot, 0.068, 0.072, 0.10, Vector3(0.0, -0.91, 0.0), hoof)

	# Articulated neck, head, ears & mane
	var head_pivot := Node3D.new()
	head_pivot.name = "horse_head"
	head_pivot.position = Vector3(0.0, 1.36, 0.56)
	root.add_child(head_pivot)
	_add_box(head_pivot, Vector3(0.28, 0.72, 0.38), Vector3(0.0, 0.26, 0.10), coat, Vector3(0.55, 0.0, 0.0))
	_add_box(head_pivot, Vector3(0.26, 0.28, 0.56), Vector3(0.0, 0.52, 0.42), coat, Vector3(0.32, 0.0, 0.0))
	_add_box(head_pivot, Vector3(0.06, 0.18, 0.08), Vector3(-0.09, 0.72, 0.28), coat, Vector3(-0.2, 0.0, 0.15))
	_add_box(head_pivot, Vector3(0.06, 0.18, 0.08), Vector3(0.09, 0.72, 0.28), coat, Vector3(-0.2, 0.0, -0.15))
	_add_box(head_pivot, Vector3(0.10, 0.62, 0.14), Vector3(0.0, 0.32, -0.04), mane, Vector3(0.55, 0.0, 0.0))
	_add_cyl(root, 0.04, 0.09, 0.76, Vector3(0.0, 0.92, -0.82), mane, Vector3(-0.26, 0.0, 0.0))

	add_label(root, "Koń Janusza Roli", 2.48, Color("f0dfc4"), 26)
	return root


static func make_ursus_c330_with_trailer() -> Node3D:
	var root := Node3D.new()
	root.name = "Ursus C-330 z przyczepą"

	var yellow := _make_mat(Color("d99a1e"), 0.52, 0.25)
	var red := _make_mat(Color("9c251c"), 0.58, 0.22)
	var iron := _make_mat(Color("2b2d30"), 0.55, 0.65)
	var tire := _make_mat(Color("191a1c"), 0.92)
	var wood := _make_mat(Color("6c4c2f"), 0.88)
	var steel := _make_mat(Color("aeb5bc"), 0.30, 0.85)
	var glass_g := _make_mat(Color("2d6d34"), 0.25, 0.1)
	var glass_a := _make_mat(Color("8a5a1e"), 0.25, 0.1)
	var lamp_mat := _make_mat(Color("fff2c4"), 0.1, 0.0, Color("ffe29a"), 5.5)

	# --- Tractor (front at +Z = 2.6, rear axle at +Z = 0.6) ---
	var tractor := Node3D.new()
	tractor.name = "Ursus C-330"
	root.add_child(tractor)

	# Chassis & hood
	_add_box(tractor, Vector3(0.86, 0.55, 2.55), Vector3(0.0, 0.95, 1.55), red)
	_add_box(tractor, Vector3(0.92, 0.72, 1.85), Vector3(0.0, 1.52, 1.85), yellow)
	_add_box(tractor, Vector3(0.88, 0.52, 0.10), Vector3(0.0, 1.50, 2.78), iron) # grille
	# Exhaust stack
	_add_cyl(tractor, 0.055, 0.055, 1.05, Vector3(0.36, 2.32, 2.15), iron)
	# Rear fenders & seat
	_add_box(tractor, Vector3(0.46, 0.20, 1.25), Vector3(-0.78, 1.48, 0.62), yellow)
	_add_box(tractor, Vector3(0.46, 0.20, 1.25), Vector3(0.78, 1.48, 0.62), yellow)
	_add_box(tractor, Vector3(0.55, 0.18, 0.52), Vector3(0.0, 1.42, 0.58), iron)
	_add_box(tractor, Vector3(0.55, 0.42, 0.12), Vector3(0.0, 1.66, 0.34), iron)
	# Steering column & wheel
	_add_cyl(tractor, 0.035, 0.035, 0.72, Vector3(0.0, 1.72, 1.05), iron, Vector3(-0.45, 0.0, 0.0))
	var wheel_r := Vector3(0.0, 0.0, PI * 0.5)
	# Big rear wheels
	for sx in [-0.82, 0.82]:
		_add_cyl(tractor, 0.74, 0.74, 0.36, Vector3(sx, 0.74, 0.62), tire, wheel_r, 18)
		_add_cyl(tractor, 0.40, 0.40, 0.39, Vector3(sx, 0.74, 0.62), yellow, wheel_r, 14)
	# Small front wheels
	for sx in [-0.66, 0.66]:
		_add_cyl(tractor, 0.40, 0.40, 0.22, Vector3(sx, 0.40, 2.52), tire, wheel_r, 14)
		_add_cyl(tractor, 0.22, 0.22, 0.24, Vector3(sx, 0.40, 2.52), yellow, wheel_r, 10)
	# Headlights
	for sx in [-0.52, 0.52]:
		_add_sphere(tractor, 0.11, Vector3(sx, 1.44, 2.74), lamp_mat)
		var spot := SpotLight3D.new()
		spot.light_color = Color("ffe6a8")
		spot.light_energy = 7.5
		spot.spot_range = 42.0
		spot.spot_angle = 36.0
		spot.position = Vector3(sx, 1.44, 2.82)
		spot.rotation = Vector3(-0.08, PI, 0.0)
		tractor.add_child(spot)

	# --- Hitch bar ---
	_add_box(root, Vector3(0.16, 0.12, 1.35), Vector3(0.0, 0.62, -0.45), iron)

	# --- Trailer (center at Z = -3.35) ---
	var trailer := Node3D.new()
	trailer.name = "Przyczepa"
	trailer.position = Vector3(0.0, 0.0, -3.35)
	root.add_child(trailer)

	_add_box(trailer, Vector3(2.15, 0.18, 4.45), Vector3(0.0, 0.92, 0.0), wood)
	# Wooden sideboards
	_add_box(trailer, Vector3(0.12, 0.62, 4.45), Vector3(-1.02, 1.32, 0.0), wood)
	_add_box(trailer, Vector3(0.12, 0.62, 4.45), Vector3(1.02, 1.32, 0.0), wood)
	_add_box(trailer, Vector3(2.15, 0.62, 0.12), Vector3(0.0, 1.32, 2.16), wood)
	_add_box(trailer, Vector3(2.15, 0.62, 0.12), Vector3(0.0, 1.32, -2.16), wood)
	# Trailer axles & wheels
	for sx in [-1.05, 1.05]:
		for sz in [-1.35, 1.25]:
			_add_cyl(trailer, 0.45, 0.45, 0.28, Vector3(sx, 0.45, sz), tire, wheel_r, 14)
			_add_cyl(trailer, 0.22, 0.22, 0.30, Vector3(sx, 0.45, sz), red, wheel_r, 10)

	# Cargo: Grunwald swords, shields & crates of vodka/jabole/bimber
	_add_box(trailer, Vector3(0.85, 0.42, 0.62), Vector3(-0.42, 1.22, 1.35), wood)
	for i in 5:
		_add_cyl(trailer, 0.055, 0.055, 0.28, Vector3(-0.68 + i * 0.13, 1.56, 1.35), glass_g if i % 2 == 0 else glass_a)
	for i in 4:
		_add_box(trailer, Vector3(0.06, 0.03, 1.35), Vector3(0.32 + i * 0.16, 1.18, 0.95), steel, Vector3(0.14, 0.0, 0.0))
	_add_box(trailer, Vector3(0.55, 0.68, 0.07), Vector3(0.55, 1.36, 1.85), red)

	add_label(root, "URSUS C-330", 3.15, Color("ffd97d"), 32)
	return root


static func make_grunwald_cellar() -> Node3D:
	var root := Node3D.new()
	root.name = "Piwniczka Sołtysa"

	var stone := _make_mat(Color("5d5a54"), 0.94)
	var wood := _make_mat(Color("4c3422"), 0.90)
	var steel := _make_mat(Color("c2c8ce"), 0.28, 0.88)
	var gold := _make_mat(Color("c99b32"), 0.35, 0.78)
	var red := _make_mat(Color("8a1f19"), 0.65)

	# Earth-covered stone cellar mound & open arched wooden door
	_add_box(root, Vector3(4.6, 2.35, 4.2), Vector3(0.0, 1.15, -1.6), stone)
	_add_box(root, Vector3(5.0, 0.45, 4.6), Vector3(0.0, 2.45, -1.6), _make_mat(Color("2e3a22"), 0.96))
	_add_box(root, Vector3(1.55, 1.95, 0.24), Vector3(0.0, 0.98, 0.52), _make_mat(Color("15110e"), 0.95))
	_add_box(root, Vector3(1.10, 1.85, 0.14), Vector3(-1.18, 0.95, 0.85), wood, Vector3(0.0, 0.95, 0.0))

	# Weapon & armor rack outside entrance
	var rack := Node3D.new()
	rack.position = Vector3(1.75, 0.0, 1.25)
	root.add_child(rack)
	_add_box(rack, Vector3(1.9, 0.12, 0.45), Vector3(0.0, 0.08, 0.0), wood)
	_add_box(rack, Vector3(0.12, 1.55, 0.12), Vector3(-0.82, 0.82, 0.0), wood)
	_add_box(rack, Vector3(0.12, 1.55, 0.12), Vector3(0.82, 0.82, 0.0), wood)
	_add_box(rack, Vector3(1.76, 0.12, 0.12), Vector3(0.0, 1.38, 0.0), wood)

	# Grunwald swords
	for i in 3:
		var sx := -0.45 + i * 0.45
		_add_box(rack, Vector3(0.06, 1.12, 0.02), Vector3(sx, 0.88, 0.10), steel)
		_add_box(rack, Vector3(0.28, 0.05, 0.05), Vector3(sx, 1.28, 0.10), gold)
		_add_cyl(rack, 0.028, 0.028, 0.26, Vector3(sx, 1.44, 0.10), wood)
	# Grunwald shield & helmet
	_add_box(rack, Vector3(0.62, 0.78, 0.08), Vector3(-1.35, 0.85, 0.12), red)
	_add_box(rack, Vector3(0.14, 0.62, 0.095), Vector3(-1.35, 0.85, 0.12), gold)
	_add_sphere(rack, 0.19, Vector3(1.25, 1.22, 0.12), steel, Vector3(0.95, 1.1, 1.05))

	var lantern := OmniLight3D.new()
	lantern.light_color = Color("ffb35c")
	lantern.light_energy = 3.8
	lantern.omni_range = 10.5
	lantern.position = Vector3(0.0, 2.25, 1.4)
	root.add_child(lantern)

	add_label(root, "PIWNICZKA SOŁTYSA\n(Miecze i zbroje z Grunwaldu)", 3.15, Color("ffe2a6"), 28)
	return root


static func make_paddock() -> Node3D:
	var root := Node3D.new()
	root.name = "Posesja Janusza Roli"
	var wood := _make_mat(Color("5b422a"), 0.90)

	# Rectangular wooden fence enclosure (9m x 7m) with gate gap facing -Z
	var posts := [
		Vector3(-4.5, 0, -3.5), Vector3(-1.5, 0, -3.5),
		Vector3(1.5, 0, -3.5), Vector3(4.5, 0, -3.5),
		Vector3(-4.5, 0, 0.0), Vector3(4.5, 0, 0.0),
		Vector3(-4.5, 0, 3.5), Vector3(0.0, 0, 3.5), Vector3(4.5, 0, 3.5),
	]
	for p in posts:
		_add_box(root, Vector3(0.18, 1.35, 0.18), p + Vector3(0, 0.675, 0), wood)

	# Rails
	for ry in [0.55, 1.05]:
		_add_box(root, Vector3(9.0, 0.10, 0.08), Vector3(0.0, ry, 3.5), wood)
		_add_box(root, Vector3(0.08, 0.10, 7.0), Vector3(-4.5, ry, 0.0), wood)
		_add_box(root, Vector3(0.08, 0.10, 7.0), Vector3(4.5, ry, 0.0), wood)
		_add_box(root, Vector3(3.0, 0.10, 0.08), Vector3(-3.0, ry, -3.5), wood)
		_add_box(root, Vector3(3.0, 0.10, 0.08), Vector3(3.0, ry, -3.5), wood)

	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffc070")
	lamp.light_energy = 3.2
	lamp.omni_range = 10.0
	lamp.position = Vector3(-1.5, 2.0, -3.5)
	root.add_child(lamp)

	add_label(root, "POSESJA JANUSZA ROLI", 2.95, Color("f5dec0"), 28)
	return root


static func make_barrier_dome(radius := 145.0) -> MeshInstance3D:
	var dome := MeshInstance3D.new()
	dome.name = "Bariera Grzegorza Szulca"
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	sph.radial_segments = 48
	sph.rings = 24
	dome.mesh = sph

	var shader := Shader.new()
	shader.code = BARRIER_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("hit_pos", Vector3(240.0, 4.0, 5.0))
	mat.set_shader_parameter("hit_flash", 0.0)
	mat.set_shader_parameter("crack_amount", 0.0)
	mat.set_shader_parameter("alpha_strength", 0.34)
	dome.material_override = mat
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return dome
