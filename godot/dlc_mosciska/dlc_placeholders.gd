extends RefCounted

## Reusable factory for DLC characters, props, vehicles & barrier dome.
## Replace any placeholder by passing a real .glb path later.

static var _pokraka_doc: GLTFDocument
static var _pokraka_state: GLTFState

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
	var inst := _load_gltf_runtime("res://dlc_mosciska/bezimienny.glb")
	if inst != null:
		var root_glb := Node3D.new()
		root_glb.name = "Bezimienny"
		_fit_model_to_height(inst, 2.45)
		root_glb.add_child(inst)
		add_label(root_glb, "BEZIMIENNY", 2.85, Color("ff9e8e"), 30)
		return root_glb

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


static func make_pokraka_node() -> Node3D:
	if _pokraka_doc == null or _pokraka_state == null:
		var bytes := FileAccess.get_file_as_bytes("res://dlc_mosciska/pokraka_drzewa_zycia.glb")
		if not bytes.is_empty():
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			if doc.append_from_buffer(bytes, "", state) == OK:
				_pokraka_doc = doc
				_pokraka_state = state
	if _pokraka_doc != null and _pokraka_state != null:
		var model := _pokraka_doc.generate_scene(_pokraka_state) as Node3D
		if model != null:
			var root := Node3D.new()
			root.name = "Pokraka"
			root.add_child(model)
			var anim := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if anim != null:
				for anim_name in anim.get_animation_list():
					var a := anim.get_animation(anim_name)
					if a != null:
						a.loop_mode = Animation.LOOP_LINEAR
			return root
	return make_ritual_child_node()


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

	var yellow := _make_mat(Color("dfa220"), 0.44, 0.28)
	var yellow_dark := _make_mat(Color("b67e14"), 0.52, 0.24)
	var red := _make_mat(Color("9e261c"), 0.52, 0.26)
	var iron := _make_mat(Color("26282b"), 0.50, 0.68)
	var iron_dark := _make_mat(Color("18191b"), 0.62, 0.55)
	var chrome := _make_mat(Color("cfd4da"), 0.22, 0.90)
	var tire := _make_mat(Color("17181a"), 0.93)
	var lug_mat := _make_mat(Color("101113"), 0.95)
	var wood := _make_mat(Color("6d4c2f"), 0.88)
	var wood_dark := _make_mat(Color("4e341f"), 0.90)
	var seat_mat := _make_mat(Color("2c2018"), 0.84)
	var steel := _make_mat(Color("b5bcc4"), 0.28, 0.86)
	var gold := _make_mat(Color("cfa032"), 0.34, 0.80)
	var glass_g := _make_mat(Color("2d6d34"), 0.22, 0.1)
	var glass_a := _make_mat(Color("8a5a1e"), 0.22, 0.1)
	var glass_pane := _make_mat(Color(0.70, 0.82, 0.86, 0.26), 0.12, 0.0)
	glass_pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_pane.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lamp_mat := _make_mat(Color("fff2c4"), 0.1, 0.0, Color("ffe29a"), 6.0)
	var tail_mat := _make_mat(Color("c91f1a"), 0.22, 0.0, Color("e0261e"), 2.4)
	var wheel_r := Vector3(0.0, 0.0, PI * 0.5)

	# --- Tractor: Classic Polish Ursus C-330 (front at +Z = 2.85, rear axle at Z = 0.60) ---
	var tractor := Node3D.new()
	tractor.name = "Ursus C-330"
	root.add_child(tractor)

	# Cast-iron engine block, clutch housing & gearbox
	_add_box(tractor, Vector3(0.68, 0.58, 2.35), Vector3(0.0, 0.90, 1.56), iron)
	_add_box(tractor, Vector3(0.84, 0.38, 0.82), Vector3(0.0, 0.82, 0.62), iron_dark)
	# Rear axle trumpets
	_add_cyl(tractor, 0.15, 0.15, 1.72, Vector3(0.0, 0.78, 0.60), iron, wheel_r, 12)
	# Front axle beam & kingpins
	_add_box(tractor, Vector3(1.36, 0.12, 0.14), Vector3(0.0, 0.44, 2.52), iron)
	for sx in [-0.66, 0.66]:
		_add_cyl(tractor, 0.06, 0.06, 0.32, Vector3(sx, 0.48, 2.52), iron, Vector3.ZERO, 8)
	# Steering drag link
	_add_cyl(tractor, 0.025, 0.025, 1.30, Vector3(0.0, 0.48, 2.32), iron_dark, wheel_r, 8)
	# Front bumper & cast iron weights
	_add_box(tractor, Vector3(0.96, 0.18, 0.24), Vector3(0.0, 0.90, 2.90), iron_dark)
	for wx in [-0.28, -0.09, 0.09, 0.28]:
		_add_box(tractor, Vector3(0.14, 0.34, 0.16), Vector3(wx, 0.96, 2.94), red)

	# Classic rounded-top yellow Ursus hood (maska)
	_add_box(tractor, Vector3(0.86, 0.56, 1.80), Vector3(0.0, 1.48, 1.84), yellow)
	_add_cyl(tractor, 0.43, 0.43, 1.80, Vector3(0.0, 1.74, 1.84), yellow, Vector3(PI * 0.5, 0.0, 0.0), 14)
	# Lower yellow side skirt panels & cooling louvers
	for sx in [-0.445, 0.445]:
		_add_box(tractor, Vector3(0.03, 0.36, 1.50), Vector3(sx, 1.36, 1.88), yellow_dark)
		for li in 5:
			_add_box(tractor, Vector3(0.04, 0.035, 0.22), Vector3(sx, 1.48 - li * 0.075, 2.36), iron_dark)
	# Front mesh radiator grille + chrome URSUS badge bar
	_add_box(tractor, Vector3(0.76, 0.62, 0.08), Vector3(0.0, 1.54, 2.75), iron_dark)
	for gi in 5:
		_add_box(tractor, Vector3(0.68, 0.025, 0.10), Vector3(0.0, 1.32 + gi * 0.10, 2.76), chrome)
	_add_box(tractor, Vector3(0.46, 0.11, 0.05), Vector3(0.0, 1.90, 2.76), red)
	_add_box(tractor, Vector3(0.42, 0.06, 0.06), Vector3(0.0, 1.90, 2.77), chrome)

	# Tall vertical exhaust muffler (tłumik) with curved top tip + subtle smoke
	_add_cyl(tractor, 0.042, 0.042, 0.32, Vector3(0.38, 1.92, 2.22), iron_dark, Vector3.ZERO, 10)
	_add_cyl(tractor, 0.082, 0.082, 0.68, Vector3(0.38, 2.36, 2.22), iron_dark, Vector3.ZERO, 12)
	_add_cyl(tractor, 0.040, 0.040, 0.42, Vector3(0.38, 2.86, 2.22), iron_dark, Vector3.ZERO, 10)
	_add_cyl(tractor, 0.040, 0.040, 0.18, Vector3(0.42, 3.06, 2.16), iron_dark, Vector3(-0.65, 0.0, -0.35), 8)
	var exhaust_puff := SphereMesh.new()
	exhaust_puff.radius = 0.09
	exhaust_puff.height = 0.18
	var puff_mat := _make_mat(Color(0.22, 0.22, 0.24, 0.40), 1.0)
	puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	exhaust_puff.material = puff_mat
	var smoke := CPUParticles3D.new()
	smoke.amount = 14
	smoke.lifetime = 1.6
	smoke.direction = Vector3(0.2, 1.0, -0.3)
	smoke.spread = 22.0
	smoke.initial_velocity_min = 0.6
	smoke.initial_velocity_max = 1.4
	smoke.gravity = Vector3(0.0, 0.35, 0.0)
	smoke.scale_amount_min = 0.6
	smoke.scale_amount_max = 2.0
	smoke.mesh = exhaust_puff
	smoke.position = Vector3(0.44, 3.12, 2.12)
	tractor.add_child(smoke)

	# Footplates & steps
	for sx in [-0.46, 0.46]:
		_add_box(tractor, Vector3(0.30, 0.05, 0.88), Vector3(sx, 0.72, 1.12), iron_dark)
		_add_box(tractor, Vector3(0.22, 0.04, 0.28), Vector3(sx * 1.18, 0.48, 1.24), iron_dark)

	# Dashboard, gauges, gear levers & real steering wheel
	_add_box(tractor, Vector3(0.76, 0.48, 0.26), Vector3(0.0, 1.56, 1.08), yellow_dark)
	for gx in [-0.20, 0.0, 0.20]:
		_add_cyl(tractor, 0.055, 0.055, 0.04, Vector3(gx, 1.66, 0.94), chrome, Vector3(PI * 0.5, 0.0, 0.0), 10)
	_add_cyl(tractor, 0.02, 0.02, 0.56, Vector3(0.14, 1.24, 0.98), iron_dark, Vector3(0.25, 0.0, -0.15), 6)
	_add_sphere(tractor, 0.04, Vector3(0.19, 1.50, 0.91), red)
	_add_cyl(tractor, 0.026, 0.032, 0.56, Vector3(0.0, 1.78, 0.96), iron_dark, Vector3(-0.62, 0.0, 0.0), 8)
	var wheel_node := Node3D.new()
	wheel_node.position = Vector3(0.0, 2.00, 0.82)
	wheel_node.rotation = Vector3(-0.62, 0.0, 0.0)
	tractor.add_child(wheel_node)
	var sw := MeshInstance3D.new()
	var sw_torus := TorusMesh.new()
	sw_torus.inner_radius = 0.20
	sw_torus.outer_radius = 0.235
	sw.mesh = sw_torus
	sw.material_override = iron_dark
	wheel_node.add_child(sw)
	for sp in 3:
		var sa := TAU * float(sp) / 3.0
		_add_box(wheel_node, Vector3(0.03, 0.025, 0.22), Vector3(sin(sa) * 0.11, 0.0, cos(sa) * 0.11), iron_dark, Vector3(0.0, sa, 0.0))

	# Cushioned driver seat (top at y = 1.38, z = 0.52)
	_add_cyl(tractor, 0.06, 0.08, 0.28, Vector3(0.0, 1.18, 0.52), iron_dark, Vector3.ZERO, 8)
	_add_box(tractor, Vector3(0.54, 0.11, 0.48), Vector3(0.0, 1.33, 0.52), seat_mat)
	_add_box(tractor, Vector3(0.54, 0.42, 0.10), Vector3(0.0, 1.56, 0.29), seat_mat, Vector3(-0.14, 0.0, 0.0))

	# Open agricultural cab frame (rollbar + roof + windshield) — raised for Henas headroom
	for sx in [-0.56, 0.56]:
		_add_cyl(tractor, 0.032, 0.032, 1.84, Vector3(sx, 2.20, 1.06), iron_dark, Vector3(-0.10, 0.0, 0.0), 8)
		_add_cyl(tractor, 0.035, 0.035, 1.84, Vector3(sx, 2.22, 0.16), iron_dark, Vector3.ZERO, 8)
		_add_box(tractor, Vector3(0.05, 0.05, 1.00), Vector3(sx, 3.12, 0.58), iron_dark)
	_add_box(tractor, Vector3(1.26, 0.08, 1.16), Vector3(0.0, 3.16, 0.58), yellow)
	_add_box(tractor, Vector3(1.16, 0.05, 0.06), Vector3(0.0, 2.02, 1.08), iron_dark)
	_add_box(tractor, Vector3(1.06, 0.96, 0.03), Vector3(0.0, 2.54, 1.03), glass_pane, Vector3(-0.10, 0.0, 0.0))

	# Curved rear yellow fenders (błotniki) + taillights
	for sx in [-0.82, 0.82]:
		_add_box(tractor, Vector3(0.46, 0.09, 0.88), Vector3(sx, 1.66, 0.60), yellow)
		_add_box(tractor, Vector3(0.46, 0.09, 0.52), Vector3(sx, 1.54, 0.06), yellow, Vector3(0.48, 0.0, 0.0))
		_add_box(tractor, Vector3(0.46, 0.09, 0.52), Vector3(sx, 1.54, 1.14), yellow, Vector3(-0.48, 0.0, 0.0))
		_add_box(tractor, Vector3(0.05, 0.42, 1.02), Vector3(sx - signf(sx) * 0.22, 1.46, 0.60), yellow_dark)
		_add_sphere(tractor, 0.065, Vector3(sx, 1.54, -0.18), tail_mat)

	# Large rear wheels (radius 0.78) with 16 tread lugs & bolted yellow rims
	for sx in [-0.84, 0.84]:
		var rw := Node3D.new()
		rw.position = Vector3(sx, 0.78, 0.60)
		tractor.add_child(rw)
		_add_cyl(rw, 0.76, 0.76, 0.38, Vector3.ZERO, tire, wheel_r, 20)
		for li in 16:
			var la := TAU * float(li) / 16.0
			_add_box(rw, Vector3(0.39, 0.08, 0.11), Vector3(0.0, sin(la) * 0.75, cos(la) * 0.75), lug_mat, Vector3(-la, 0.0, 0.0))
		_add_cyl(rw, 0.44, 0.44, 0.40, Vector3.ZERO, yellow, wheel_r, 16)
		_add_cyl(rw, 0.18, 0.18, 0.44, Vector3.ZERO, red, wheel_r, 10)

	# Front wheels (radius 0.42) with hubcaps
	for sx in [-0.66, 0.66]:
		var fw := Node3D.new()
		fw.position = Vector3(sx, 0.42, 2.52)
		tractor.add_child(fw)
		_add_cyl(fw, 0.42, 0.42, 0.24, Vector3.ZERO, tire, wheel_r, 16)
		_add_cyl(fw, 0.24, 0.24, 0.26, Vector3.ZERO, yellow, wheel_r, 12)
		_add_cyl(fw, 0.09, 0.09, 0.29, Vector3.ZERO, red, wheel_r, 8)

	# Classic side-mounted round headlights on stalks
	for sx in [-0.56, 0.56]:
		_add_box(tractor, Vector3(0.18, 0.04, 0.04), Vector3(sx * 0.88, 1.54, 2.66), iron_dark)
		_add_cyl(tractor, 0.115, 0.095, 0.14, Vector3(sx, 1.54, 2.68), iron_dark, Vector3(PI * 0.5, 0.0, 0.0), 12)
		_add_sphere(tractor, 0.105, Vector3(sx, 1.54, 2.75), lamp_mat)
		var spot := SpotLight3D.new()
		spot.light_color = Color("ffe6a8")
		spot.light_energy = 8.5
		spot.spot_range = 46.0
		spot.spot_angle = 38.0
		spot.position = Vector3(sx, 1.54, 2.84)
		spot.rotation = Vector3(-0.08, PI, 0.0)
		tractor.add_child(spot)

	# --- Hitch bar & support jack ---
	_add_box(root, Vector3(0.18, 0.12, 1.50), Vector3(0.0, 0.62, -0.48), iron)
	_add_cyl(root, 0.04, 0.04, 0.42, Vector3(0.0, 0.42, -1.05), iron_dark, Vector3.ZERO, 8)

	# --- Farm Trailer (center at Z = -3.35) with wooden seating benches ---
	var trailer := Node3D.new()
	trailer.name = "Przyczepa"
	trailer.position = Vector3(0.0, 0.0, -3.35)
	root.add_child(trailer)

	# Steel underframe chassis rails
	for sx in [-0.72, 0.72]:
		_add_box(trailer, Vector3(0.14, 0.16, 4.30), Vector3(sx, 0.76, 0.0), iron_dark)
	_add_box(trailer, Vector3(2.15, 0.18, 4.45), Vector3(0.0, 0.92, 0.0), wood_dark)

	# Wooden sideboards & metal vertical corner/side braces
	_add_box(trailer, Vector3(0.11, 0.68, 4.45), Vector3(-1.04, 1.34, 0.0), wood)
	_add_box(trailer, Vector3(0.11, 0.68, 4.45), Vector3(1.04, 1.34, 0.0), wood)
	_add_box(trailer, Vector3(2.18, 0.68, 0.11), Vector3(0.0, 1.34, 2.18), wood)
	_add_box(trailer, Vector3(2.18, 0.68, 0.11), Vector3(0.0, 1.34, -2.18), wood)
	for sx in [-1.10, 1.10]:
		for sz in [-2.12, -0.72, 0.72, 2.12]:
			_add_box(trailer, Vector3(0.06, 0.74, 0.08), Vector3(sx, 1.34, sz), iron_dark)
		_add_sphere(trailer, 0.07, Vector3(sx * 0.85, 0.96, -2.24), tail_mat)

	# Two wooden seating benches along left & right walls (bench top y = 1.36)
	for sx in [-0.76, 0.76]:
		_add_box(trailer, Vector3(0.42, 0.07, 3.82), Vector3(sx, 1.325, -0.05), wood)
		for sz in [-1.55, 0.0, 1.45]:
			_add_box(trailer, Vector3(0.36, 0.32, 0.08), Vector3(sx, 1.14, sz), wood_dark)

	# Trailer axles & wheels
	for sx in [-1.05, 1.05]:
		for sz in [-1.35, 1.25]:
			_add_cyl(trailer, 0.45, 0.45, 0.28, Vector3(sx, 0.45, sz), tire, wheel_r, 16)
			_add_cyl(trailer, 0.24, 0.24, 0.30, Vector3(sx, 0.45, sz), red, wheel_r, 12)
			_add_cyl(trailer, 0.10, 0.10, 0.33, Vector3(sx, 0.45, sz), iron_dark, wheel_r, 8)

	# Center aisle cargo: vodka/jabole/bimber crates + Grunwald swords, shield & helmet
	_add_box(trailer, Vector3(0.68, 0.36, 0.56), Vector3(0.0, 1.18, 1.32), wood_dark)
	for i in 5:
		_add_cyl(trailer, 0.05, 0.05, 0.28, Vector3(-0.22 + i * 0.11, 1.48, 1.32), glass_g if i % 2 == 0 else glass_a)
	for i in 3:
		var sx := -0.18 + i * 0.18
		_add_box(trailer, Vector3(0.05, 0.025, 1.25), Vector3(sx, 1.08, -0.15), steel, Vector3(0.0, 0.08 * (i - 1), 0.0))
		_add_box(trailer, Vector3(0.22, 0.035, 0.04), Vector3(sx, 1.09, 0.35), gold)
	_add_box(trailer, Vector3(0.46, 0.56, 0.06), Vector3(0.0, 1.28, -1.62), red)
	_add_box(trailer, Vector3(0.10, 0.44, 0.075), Vector3(0.0, 1.28, -1.62), gold)
	_add_sphere(trailer, 0.16, Vector3(0.0, 1.16, -1.12), steel, Vector3(0.95, 1.05, 1.05))

	add_label(root, "URSUS C-330", 3.92, Color("ffd97d"), 32)
	return root


static func _add_static_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := _add_box(parent, size, pos, mat, rot)
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation = rot
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	parent.add_child(body)
	return mi


static func make_soltys_house_sign() -> Node3D:
	var root := Node3D.new()
	root.name = "TabliczkaSołtysa"

	var frame_mat := _make_mat(Color("f4f1ea"), 0.35, 0.1)
	var enamel_red := _make_mat(Color("9e1c1c"), 0.28, 0.18)
	var dark_metal := _make_mat(Color("222326"), 0.65, 0.72)

	# Backing plate + white enamel border + Polish red enamel center (facing -Z toward the road)
	_add_box(root, Vector3(0.84, 0.50, 0.035), Vector3(0.0, 0.0, 0.015), dark_metal)
	_add_box(root, Vector3(0.78, 0.44, 0.026), Vector3(0.0, 0.0, -0.005), frame_mat)
	_add_box(root, Vector3(0.71, 0.37, 0.022), Vector3(0.0, 0.0, -0.016), enamel_red)

	# Brass corner rivets
	var rivet_mat := _make_mat(Color("c9a24b"), 0.35, 0.85)
	for rx in [-0.33, 0.33]:
		for ry in [-0.16, 0.16]:
			_add_sphere(root, 0.014, Vector3(rx, ry, -0.028), rivet_mat)

	var main_lbl := Label3D.new()
	main_lbl.text = "SOŁTYS"
	main_lbl.position = Vector3(0.0, 0.055, -0.032)
	main_lbl.rotation.y = PI
	main_lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	main_lbl.font_size = 64
	main_lbl.outline_size = 4
	main_lbl.modulate = Color("fffdf8")
	main_lbl.outline_modulate = Color("3a0b0b")
	main_lbl.pixel_size = 0.0024
	root.add_child(main_lbl)

	var sub_lbl := Label3D.new()
	sub_lbl.text = "ANDRZEJ"
	sub_lbl.position = Vector3(0.0, -0.095, -0.032)
	sub_lbl.rotation.y = PI
	sub_lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sub_lbl.font_size = 38
	sub_lbl.outline_size = 3
	sub_lbl.modulate = Color("f6e7c1")
	sub_lbl.outline_modulate = Color("3a0b0b")
	sub_lbl.pixel_size = 0.0021
	root.add_child(sub_lbl)

	var light := OmniLight3D.new()
	light.light_color = Color("ffd99e")
	light.light_energy = 0.62
	light.omni_range = 5.5
	light.position = Vector3(0.0, 0.35, -0.78)
	root.add_child(light)

	return root


static func make_soltys_gate_sign() -> Node3D:
	var root := Node3D.new()
	root.name = "TabliczkaFurtkaSołtysa"

	var post_mat := _make_mat(Color("3b2b1d"), 0.88)
	var plate_mat := _make_mat(Color("f4f0e6"), 0.50)
	var border_mat := _make_mat(Color("8f1d1d"), 0.38)

	# Short timber post standing beside the driveway entrance
	_add_box(root, Vector3(0.10, 1.72, 0.10), Vector3(0.0, -0.64, 0.06), post_mat)
	_add_box(root, Vector3(1.06, 0.50, 0.032), Vector3(0.0, 0.02, -0.005), border_mat)
	_add_box(root, Vector3(0.96, 0.41, 0.028), Vector3(0.0, 0.02, -0.015), plate_mat)

	var lbl := Label3D.new()
	lbl.text = "DOM SOŁTYSA\nPIWNICZKA NA PODWÓRKU ↓"
	lbl.position = Vector3(0.0, 0.02, -0.036)
	lbl.rotation.y = PI
	lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	lbl.font_size = 38
	lbl.outline_size = 0
	lbl.modulate = Color("1f1110")
	lbl.pixel_size = 0.0018
	root.add_child(lbl)

	return root


static func make_cellar_hatch() -> Node3D:
	var root := Node3D.new()
	root.name = "Piwniczka Sołtysa (klapa)"

	var concrete := _make_mat(Color("5d5a53"), 0.94)
	var dark_pit := _make_mat(Color("090706"), 0.98)
	var wood := _make_mat(Color("523722"), 0.88)
	var wood_dark := _make_mat(Color("3b2718"), 0.92)
	var iron := _make_mat(Color("222427"), 0.56, 0.78)
	var brass := _make_mat(Color("b8913a"), 0.36, 0.84)

	# Concrete perimeter curb framing the underground stairwell
	_add_static_box(root, Vector3(2.40, 0.34, 0.24), Vector3(0.0, 0.17, -0.96), concrete)
	_add_static_box(root, Vector3(2.40, 0.34, 0.24), Vector3(0.0, 0.17, 0.96), concrete)
	_add_static_box(root, Vector3(0.24, 0.34, 1.68), Vector3(-1.08, 0.17, 0.0), concrete)
	_add_static_box(root, Vector3(0.24, 0.34, 1.68), Vector3(1.08, 0.17, 0.0), concrete)
	# Pitch-black pit & first few timber steps going down
	_add_box(root, Vector3(1.94, 0.08, 1.72), Vector3(0.0, 0.02, 0.0), dark_pit)
	for i in 3:
		_add_box(root, Vector3(1.82, 0.06, 0.28), Vector3(0.0, 0.05 + (2 - i) * 0.015, -0.52 + i * 0.36), wood_dark)

	# Hinged wooden double-plank hatch (pivots along +Z curb edge)
	var lid := Node3D.new()
	lid.name = "HatchLid"
	lid.position = Vector3(0.0, 0.35, 0.92)
	root.add_child(lid)
	for i in 6:
		var px := -0.82 + float(i) * 0.328
		_add_box(lid, Vector3(0.305, 0.07, 1.92), Vector3(px, 0.035, -0.96), wood if i % 2 == 0 else wood_dark)
	# Cross battens & heavy iron hinge straps
	_add_box(lid, Vector3(2.00, 0.06, 0.14), Vector3(0.0, 0.085, -0.30), wood_dark)
	_add_box(lid, Vector3(2.00, 0.06, 0.14), Vector3(0.0, 0.085, -1.62), wood_dark)
	for hx in [-0.68, 0.68]:
		_add_box(lid, Vector3(0.09, 0.025, 0.95), Vector3(hx, 0.082, -0.45), iron)
	# Iron hasp + padlock (front edge)
	var padlock := Node3D.new()
	padlock.name = "Padlock"
	padlock.position = Vector3(0.0, 0.09, -1.84)
	lid.add_child(padlock)
	_add_box(padlock, Vector3(0.10, 0.04, 0.20), Vector3(0.0, 0.02, 0.02), iron)
	_add_box(padlock, Vector3(0.11, 0.14, 0.06), Vector3(0.0, -0.05, -0.10), brass)
	var shackle := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.026
	torus.outer_radius = 0.044
	shackle.mesh = torus
	shackle.material_override = iron
	shackle.position = Vector3(0.0, 0.03, -0.10)
	shackle.rotation = Vector3(0.0, 0.0, 0.0)
	padlock.add_child(shackle)

	# Yard lantern post beside the hatch so it stands out in the night
	_add_box(root, Vector3(0.12, 1.95, 0.12), Vector3(-1.52, 0.975, -0.82), wood_dark)
	_add_box(root, Vector3(0.42, 0.08, 0.08), Vector3(-1.32, 1.88, -0.82), wood_dark)
	var lamp_glass := _make_mat(Color("ffe19c"), 0.2, 0.0, Color("ffb854"), 4.2)
	_add_box(root, Vector3(0.16, 0.22, 0.16), Vector3(-1.14, 1.72, -0.82), lamp_glass)
	var lantern := OmniLight3D.new()
	lantern.light_color = Color("ffb866")
	lantern.light_energy = 4.2
	lantern.omni_range = 10.5
	lantern.position = Vector3(-1.14, 1.68, -0.82)
	root.add_child(lantern)

	add_label(root, "PIWNICZKA SOŁTYSA\n[E] Zejdź do piwniczki", 2.28, Color("ffe2a6"), 28)
	return root


static func make_cellar_underground() -> Node3D:
	var root := Node3D.new()
	root.name = "PiwniczkaPodZiemia"

	var floor_mat := _make_mat(Color("3c3631"), 0.95)
	var brick_mat := _make_mat(Color("5b3d33"), 0.94)
	var brick_dark := _make_mat(Color("3b2923"), 0.96)
	var mortar_dark := _make_mat(Color("28221e"), 0.96)
	var wood := _make_mat(Color("4f3622"), 0.90)
	var wood_dark := _make_mat(Color("342316"), 0.94)
	var iron := _make_mat(Color("27292d"), 0.52, 0.80)
	var steel := _make_mat(Color("c4cbd2"), 0.28, 0.88)
	var chainmail_mat := _make_mat(Color("7b828a"), 0.42, 0.82)
	var gold := _make_mat(Color("cfa032"), 0.35, 0.78)
	var red := _make_mat(Color("8a1f19"), 0.65)
	var concrete := _make_mat(Color("55524c"), 0.94)

	# Solid enclosed room: X = -3.7..3.7, Z = -3.4..3.4, Y = 0.0..3.2
	_add_static_box(root, Vector3(7.8, 0.24, 7.2), Vector3(0.0, -0.12, 0.0), floor_mat)
	_add_static_box(root, Vector3(7.8, 0.24, 7.2), Vector3(0.0, 3.32, 0.0), mortar_dark)
	_add_static_box(root, Vector3(7.8, 3.4, 0.24), Vector3(0.0, 1.6, 3.52), brick_mat)    # south wall
	_add_static_box(root, Vector3(0.24, 3.4, 7.2), Vector3(-3.82, 1.6, 0.0), brick_mat)   # west wall
	_add_static_box(root, Vector3(0.24, 3.4, 7.2), Vector3(3.82, 1.6, 0.0), brick_mat)    # east wall

	# North wall split around the dirty basement window opening (X=-0.55..0.55, Y=1.84..2.46)
	_add_static_box(root, Vector3(7.8, 1.84, 0.24), Vector3(0.0, 0.92, -3.52), brick_mat)
	_add_static_box(root, Vector3(7.8, 0.94, 0.24), Vector3(0.0, 2.93, -3.52), brick_mat)
	_add_static_box(root, Vector3(3.25, 0.62, 0.24), Vector3(-2.175, 2.15, -3.52), brick_mat)
	_add_static_box(root, Vector3(3.25, 0.62, 0.24), Vector3(2.175, 2.15, -3.52), brick_mat)

	# Dark stone dado band & timber ceiling rafters for rich cellar depth
	for pz in [-3.37, 3.37]:
		_add_box(root, Vector3(7.4, 0.55, 0.05), Vector3(0.0, 0.275, pz), brick_dark)
	for px in [-3.67, 3.67]:
		_add_box(root, Vector3(0.05, 0.55, 6.8), Vector3(px, 0.275, 0.0), brick_dark)
	for rz in [-2.6, -1.3, 0.0, 1.3, 2.6]:
		_add_box(root, Vector3(7.45, 0.22, 0.18), Vector3(0.0, 3.09, rz), wood_dark)

	# --- Exit Staircase along east wall leading up to ceiling hatch ---
	var stairs := Node3D.new()
	stairs.name = "SchodyWyjscie"
	root.add_child(stairs)
	for i in 9:
		var sy := 0.16 + float(i) * 0.30
		var sz := 2.45 - float(i) * 0.30
		_add_static_box(stairs, Vector3(1.22, 0.28, 0.32), Vector3(2.85, sy, sz), wood)
	_add_box(stairs, Vector3(1.36, 0.10, 1.65), Vector3(2.85, 3.16, 0.20), wood_dark)
	_add_box(stairs, Vector3(0.08, 0.08, 3.0), Vector3(2.22, 1.85, 1.15), wood_dark, Vector3(0.76, 0.0, 0.0))
	var exit_lbl := Label3D.new()
	exit_lbl.text = "WYJŚCIE NA PODWÓRKO\n[E]"
	exit_lbl.position = Vector3(2.40, 1.68, 2.15)
	exit_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	exit_lbl.font_size = 26
	exit_lbl.outline_size = 5
	exit_lbl.modulate = Color("ffe6b0")
	exit_lbl.outline_modulate = Color(0.03, 0.02, 0.02, 0.94)
	exit_lbl.pixel_size = 0.0046
	root.add_child(exit_lbl)

	# --- Flickering Hanging Bare Bulb ---
	_add_cyl(root, 0.012, 0.012, 0.56, Vector3(0.0, 2.92, 0.0), iron, Vector3.ZERO, 6)
	_add_cyl(root, 0.045, 0.055, 0.08, Vector3(0.0, 2.66, 0.0), iron, Vector3.ZERO, 8)
	var bulb_mat := _make_mat(Color("fff1cc"), 0.1, 0.0, Color("ffd27d"), 5.5)
	var bulb := _add_sphere(root, 0.075, Vector3(0.0, 2.57, 0.0), bulb_mat, Vector3(0.95, 1.18, 0.95))
	bulb.name = "BulbMesh"
	var bulb_light := OmniLight3D.new()
	bulb_light.name = "BulbLight"
	bulb_light.light_color = Color("ffd995")
	bulb_light.light_energy = 5.2
	bulb_light.omni_range = 12.0
	bulb_light.shadow_enabled = true
	bulb_light.position = Vector3(0.0, 2.48, 0.0)
	root.add_child(bulb_light)

	# --- Dirty Basement Window (Okienko piwniczne) + hidden small hand ---
	var win := Node3D.new()
	win.name = "OkienkoPiwniczne"
	root.add_child(win)
	# Recessed frame around opening
	_add_box(win, Vector3(1.24, 0.09, 0.36), Vector3(0.0, 1.84, -3.50), concrete)
	_add_box(win, Vector3(1.24, 0.09, 0.36), Vector3(0.0, 2.46, -3.50), concrete)
	_add_box(win, Vector3(0.09, 0.70, 0.36), Vector3(-0.57, 2.15, -3.50), concrete)
	_add_box(win, Vector3(0.09, 0.70, 0.36), Vector3(0.57, 2.15, -3.50), concrete)
	# Security bars
	for bx in [-0.22, 0.22]:
		_add_cyl(win, 0.015, 0.015, 0.62, Vector3(bx, 2.15, -3.38), iron, Vector3.ZERO, 6)
	# Translucent dirty glass pane
	var glass_mat := _make_mat(Color(0.32, 0.36, 0.34, 0.54), 0.72, 0.05)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_box(win, Vector3(1.06, 0.54, 0.02), Vector3(0.0, 2.15, -3.40), glass_mat)
	# Dark exterior light-well box behind glass
	var well_mat := _make_mat(Color("0b0c10"), 0.98)
	_add_box(win, Vector3(1.4, 0.9, 0.08), Vector3(0.0, 2.18, -3.96), well_mat)
	_add_box(win, Vector3(0.08, 0.9, 0.60), Vector3(-0.68, 2.18, -3.68), well_mat)
	_add_box(win, Vector3(0.08, 0.9, 0.60), Vector3(0.68, 2.18, -3.68), well_mat)
	_add_box(win, Vector3(1.4, 0.08, 0.60), Vector3(0.0, 1.76, -3.68), well_mat)
	_add_box(win, Vector3(1.4, 0.08, 0.60), Vector3(0.0, 2.60, -3.68), well_mat)

	var win_light := OmniLight3D.new()
	win_light.name = "WindowLight"
	win_light.light_color = Color("9ab8d8")
	win_light.light_energy = 0.25
	win_light.omni_range = 3.6
	win_light.position = Vector3(0.0, 2.18, -3.66)
	root.add_child(win_light)

	# Small pale hand pressed against the dirty glass (shown during Scene 09A scare)
	var hand := Node3D.new()
	hand.name = "MalaDlon"
	hand.position = Vector3(0.0, 2.12, -3.445)
	hand.visible = false
	root.add_child(hand)
	var skin_mat := _make_mat(Color("b9ada0"), 0.78, 0.0, Color("7d7268"), 0.22)
	_add_box(hand, Vector3(0.16, 0.17, 0.032), Vector3(0.0, -0.02, 0.0), skin_mat)
	# Five spread fingers pressed flat against the glass
	var fingers := [
		Vector3(-0.10, -0.01, 0.0), Vector3(-0.058, 0.115, 0.0),
		Vector3(-0.014, 0.132, 0.0), Vector3(0.032, 0.122, 0.0),
		Vector3(0.072, 0.098, 0.0),
	]
	var f_rots := [0.68, 0.20, 0.03, -0.14, -0.32]
	var f_lens := [0.11, 0.14, 0.155, 0.142, 0.115]
	for fi in 5:
		_add_box(hand, Vector3(0.028, f_lens[fi], 0.028), fingers[fi], skin_mat, Vector3(0.0, 0.0, f_rots[fi]))
	# Faint dark smear wrist below palm
	_add_box(hand, Vector3(0.09, 0.12, 0.03), Vector3(0.01, -0.14, 0.0), skin_mat)

	# --- Dusty Grunwald Armory (Zbrojownia) along north & west walls ---
	var armory := Node3D.new()
	armory.name = "Zbrojownia"
	root.add_child(armory)

	# Main weapon rack on north-west wall
	var rack := Node3D.new()
	rack.position = Vector3(-1.85, 0.0, -2.78)
	armory.add_child(rack)
	_add_static_box(rack, Vector3(2.2, 0.14, 0.56), Vector3(0.0, 0.07, 0.0), wood_dark)
	_add_box(rack, Vector3(0.12, 1.85, 0.12), Vector3(-0.98, 0.92, 0.0), wood)
	_add_box(rack, Vector3(0.12, 1.85, 0.12), Vector3(0.98, 0.92, 0.0), wood)
	_add_box(rack, Vector3(2.08, 0.12, 0.12), Vector3(0.0, 1.62, 0.0), wood)
	for i in 3:
		var sx := -0.56 + float(i) * 0.56
		_add_box(rack, Vector3(0.065, 1.24, 0.024), Vector3(sx, 0.96, 0.12), steel)
		_add_box(rack, Vector3(0.30, 0.055, 0.055), Vector3(sx, 1.44, 0.12), gold)
		_add_cyl(rack, 0.028, 0.028, 0.28, Vector3(sx, 1.61, 0.12), wood_dark)

	# Armor stand with chainmail (kolczuga), breastplate (napierśnik), helmet (hełm) & shield
	var stand := Node3D.new()
	stand.position = Vector3(-3.05, 0.0, -0.55)
	stand.rotation.y = PI * 0.5
	armory.add_child(stand)
	_add_static_box(stand, Vector3(0.82, 0.14, 0.72), Vector3(0.0, 0.07, 0.0), wood_dark)
	_add_cyl(stand, 0.06, 0.07, 1.75, Vector3(0.0, 0.92, 0.0), wood)
	_add_box(stand, Vector3(0.76, 0.08, 0.08), Vector3(0.0, 1.48, 0.0), wood)
	_add_box(stand, Vector3(0.46, 0.58, 0.24), Vector3(0.0, 1.26, 0.04), chainmail_mat)
	_add_box(stand, Vector3(0.42, 0.44, 0.18), Vector3(0.0, 1.30, 0.11), steel)
	_add_sphere(stand, 0.19, Vector3(0.0, 1.78, 0.03), steel, Vector3(0.95, 1.12, 1.05))
	# Red & gold Grunwald shield leaning next to the stand
	_add_box(stand, Vector3(0.62, 0.84, 0.07), Vector3(0.68, 0.52, 0.18), red, Vector3(-0.18, -0.22, 0.0))
	_add_box(stand, Vector3(0.13, 0.68, 0.085), Vector3(0.68, 0.52, 0.19), gold, Vector3(-0.18, -0.22, 0.0))
	_add_box(stand, Vector3(0.48, 0.12, 0.085), Vector3(0.68, 0.60, 0.19), gold, Vector3(-0.18, -0.22, 0.0))

	# Spare sword, helmet & shield resting on crate at east-north corner
	_add_static_box(root, Vector3(1.15, 0.72, 0.82), Vector3(1.85, 0.36, -2.75), wood_dark)
	_add_box(root, Vector3(0.06, 0.025, 1.10), Vector3(1.72, 0.75, -2.75), steel, Vector3(0.0, 0.35, 0.0))
	_add_box(root, Vector3(0.28, 0.04, 0.05), Vector3(1.56, 0.75, -2.35), gold, Vector3(0.0, 0.35, 0.0))
	_add_sphere(root, 0.17, Vector3(2.15, 0.88, -2.72), steel, Vector3(0.95, 1.08, 1.05))

	# Barrels & preserve shelves for authentic Polish cellar feel
	for bp in [Vector3(-3.0, 0.0, 1.65), Vector3(-2.15, 0.0, 2.25)]:
		_add_cyl(root, 0.36, 0.34, 0.96, bp + Vector3(0.0, 0.48, 0.0), wood)
		_add_cyl(root, 0.37, 0.37, 0.06, bp + Vector3(0.0, 0.22, 0.0), iron)
		_add_cyl(root, 0.37, 0.37, 0.06, bp + Vector3(0.0, 0.78, 0.0), iron)
	_add_static_box(root, Vector3(0.46, 1.75, 1.45), Vector3(-3.36, 0.875, 0.55), wood_dark)
	var jar_mat := _make_mat(Color("a3632e"), 0.28, 0.05)
	for jy in [0.68, 1.18]:
		for jz in [0.18, 0.48, 0.78]:
			_add_cyl(root, 0.075, 0.075, 0.19, Vector3(-3.32, jy, jz), jar_mat, Vector3.ZERO, 8)

	return root


static func make_grunwald_cellar() -> Node3D:
	return make_cellar_hatch()


static func make_paddock() -> Node3D:
	var root := Node3D.new()
	root.name = "Posesja Janusza Roli"
	var wood := _make_mat(Color("5b422a"), 0.90)
	var wood_dark := _make_mat(Color("3c2a1a"), 0.92)
	var tile := _make_mat(Color("8a3420"), 0.82)
	var tile_dark := _make_mat(Color("6a2618"), 0.86)
	var straw := _make_mat(Color("a18442"), 0.96)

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

	# --- Wooden Stable (Stajnia) with pitched clay-tile roof along +Z edge ---
	var stable := Node3D.new()
	stable.name = "Stajnia"
	root.add_child(stable)
	# Floor bedding inside stall
	_add_box(stable, Vector3(7.4, 0.08, 3.5), Vector3(0.0, 0.04, 5.4), straw)
	# Side, back & split front walls (leaving wide doorway facing paddock -Z)
	_add_static_box(stable, Vector3(7.6, 2.75, 0.22), Vector3(0.0, 1.375, 7.1), wood_dark)
	_add_static_box(stable, Vector3(0.22, 2.75, 3.6), Vector3(-3.7, 1.375, 5.4), wood)
	_add_static_box(stable, Vector3(0.22, 2.75, 3.6), Vector3(3.7, 1.375, 5.4), wood)
	_add_static_box(stable, Vector3(2.4, 2.75, 0.22), Vector3(-2.5, 1.375, 3.7), wood)
	_add_static_box(stable, Vector3(2.4, 2.75, 0.22), Vector3(2.5, 1.375, 3.7), wood)
	_add_box(stable, Vector3(2.8, 0.45, 0.24), Vector3(0.0, 2.52, 3.7), wood_dark)
	# Pitched clay-tile roof (eave y = 2.75, ridge y = 4.30 at z = 5.4)
	_add_box(stable, Vector3(8.3, 0.14, 2.95), Vector3(0.0, 3.45, 4.30), tile, Vector3(-0.68, 0.0, 0.0))
	_add_box(stable, Vector3(8.3, 0.14, 2.95), Vector3(0.0, 3.45, 6.50), tile_dark, Vector3(0.68, 0.0, 0.0))
	_add_cyl(stable, 0.12, 0.12, 8.35, Vector3(0.0, 4.34, 5.40), tile_dark, Vector3(0.0, 0.0, PI * 0.5), 10)
	# Triangular wooden gable ends
	for gx in [-3.7, 3.7]:
		_add_box(stable, Vector3(0.22, 0.90, 2.2), Vector3(gx, 3.15, 5.40), wood_dark)
		_add_box(stable, Vector3(0.22, 0.55, 1.15), Vector3(gx, 3.78, 5.40), wood_dark)
	# Small dark creature perched on roof ridge (revealed during Scene 09B scare)
	var roof_creature := make_ritual_child_node()
	roof_creature.name = "StworNaDachu"
	roof_creature.position = Vector3(-2.4, 4.18, 5.05)
	roof_creature.scale = Vector3.ONE * 0.85
	roof_creature.visible = false
	stable.add_child(roof_creature)
	# Loose clay roof tile ready to drop off front eave
	var roof_tile := Node3D.new()
	roof_tile.name = "SpadajacaDachowka"
	roof_tile.position = Vector3(0.95, 2.86, 3.22)
	_add_box(roof_tile, Vector3(0.32, 0.05, 0.44), Vector3.ZERO, tile, Vector3(-0.68, 0.06, 0.0))
	stable.add_child(roof_tile)

	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffc070")
	lamp.light_energy = 3.8
	lamp.omni_range = 12.0
	lamp.position = Vector3(-1.5, 2.15, -3.5)
	root.add_child(lamp)

	var stable_lamp := OmniLight3D.new()
	stable_lamp.light_color = Color("ffba68")
	stable_lamp.light_energy = 3.2
	stable_lamp.omni_range = 10.0
	stable_lamp.position = Vector3(0.0, 2.25, 4.3)
	root.add_child(stable_lamp)

	add_label(root, "POSESJA JANUSZA ROLI", 4.95, Color("f5dec0"), 28)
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
