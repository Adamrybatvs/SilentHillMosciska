extends SceneTree

func _initialize() -> void:
	call_deferred("prepare")

func prepare() -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_file("res://dlc_mosciska/lesniczy.glb", state)
	if error != OK:
		push_error("Nie można otworzyć modelu: %s" % error_string(error))
		quit(1)
		return
	var original := document.generate_scene(state)
	root.add_child(original)
	var groups := {}
	for node in original.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		if instance.mesh == null:
			continue
		for surface in instance.mesh.get_surface_count():
			var mat := instance.get_active_material(surface)
			var key := str(mat.get_instance_id()) if mat else "default"
			if not groups.has(key):
				var tool := SurfaceTool.new()
				tool.begin(Mesh.PRIMITIVE_TRIANGLES)
				if mat:
					tool.set_material(mat)
				groups[key] = tool
			(groups[key] as SurfaceTool).append_from(instance.mesh, surface, instance.global_transform)
	var model := Node3D.new()
	model.name = "Lesniczy"
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton"
	model.add_child(skeleton)
	skeleton.owner = model
	var bones := [
		["hips", -1, Vector3(0, 0.94, 0)], ["chest", 0, Vector3(0, 1.18, 0)],
		["head", 1, Vector3(0, 1.59, 0)], ["thigh_l", 0, Vector3(0.10, 0.94, 0)],
		["shin_l", 3, Vector3(0.10, 0.51, 0)], ["foot_l", 4, Vector3(0.10, 0.10, 0)],
		["thigh_r", 0, Vector3(-0.10, 0.94, 0)], ["shin_r", 6, Vector3(-0.10, 0.51, 0)],
		["foot_r", 7, Vector3(-0.10, 0.10, 0)], ["arm_l", 1, Vector3(0.24, 1.45, 0)],
		["forearm_l", 9, Vector3(0.28, 1.18, 0)], ["arm_r", 1, Vector3(-0.24, 1.45, 0)],
		["forearm_r", 11, Vector3(-0.28, 1.18, 0)]]
	for i in bones.size():
		var bone: Array = bones[i]
		skeleton.add_bone(bone[0])
		var parent: int = bone[1]
		var origin: Vector3 = bone[2]
		if parent >= 0:
			skeleton.set_bone_parent(i, parent)
			origin -= bones[parent][2] as Vector3
		skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY, origin))
	skeleton.reset_bone_poses()
	var skin := Skin.new()
	for i in bones.size():
		skin.add_bind(i, skeleton.get_bone_global_rest(i).affine_inverse())
	var mesh := ArrayMesh.new()
	for key in groups:
		var combined: ArrayMesh = (groups[key] as SurfaceTool).commit()
		if combined == null or combined.get_surface_count() == 0:
			continue
		var arrays := combined.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices := PackedInt32Array()
		var weights := PackedFloat32Array()
		indices.resize(vertices.size() * 4)
		weights.resize(vertices.size() * 4)
		for v in vertices.size():
			var influences := _influences(vertices[v])
			influences.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y > b.y)
			var total := 0.0
			for k in 4:
				total += influences[k].y
			for k in 4:
				indices[v * 4 + k] = int(influences[k].x)
				weights[v * 4 + k] = influences[k].y / maxf(total, 0.00001)
		arrays[Mesh.ARRAY_BONES] = indices
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, combined.surface_get_material(0))
	var visual := MeshInstance3D.new()
	visual.name = "Model"
	visual.mesh = mesh
	visual.skin = skin
	visual.skeleton = NodePath("..")
	visual.extra_cull_margin = 1.5
	skeleton.add_child(visual)
	visual.owner = model
	var packed := PackedScene.new()
	error = packed.pack(model)
	if error == OK:
		error = ResourceSaver.save(packed, "res://dlc_mosciska/lesniczy.scn", ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Leśniczy: %s, powierzchnie: %d" % [error_string(error), mesh.get_surface_count()])
	model.free()
	quit(0 if error == OK else 1)

func _influences(p: Vector3) -> Array[Vector2]:
	var hip := smoothstep(0.83, 1.10, p.y)
	var chest := smoothstep(1.02, 1.30, p.y)
	var head := smoothstep(1.50, 1.65, p.y)
	var left := smoothstep(-0.035, 0.035, p.x)
	var knee := smoothstep(0.40, 0.64, p.y)
	var foot := 1.0 - smoothstep(0.08, 0.22, p.y)
	var arm := smoothstep(0.19, 0.255, absf(p.x)) * smoothstep(0.70, 0.84, p.y) * (1.0 - smoothstep(1.47, 1.59, p.y))
	var forearm := 1.0 - smoothstep(1.10, 1.26, p.y)
	var lower := (1.0 - hip) * (1.0 - arm)
	var upper := hip * (1.0 - arm)
	return [Vector2(0, upper * (1.0 - chest)), Vector2(1, upper * chest * (1.0 - head)),
		Vector2(2, upper * chest * head), Vector2(3, lower * left * knee),
		Vector2(4, lower * left * (1.0 - knee) * (1.0 - foot)), Vector2(5, lower * left * (1.0 - knee) * foot),
		Vector2(6, lower * (1.0 - left) * knee), Vector2(7, lower * (1.0 - left) * (1.0 - knee) * (1.0 - foot)),
		Vector2(8, lower * (1.0 - left) * (1.0 - knee) * foot), Vector2(9, arm * left * (1.0 - forearm)),
		Vector2(10, arm * left * forearm), Vector2(11, arm * (1.0 - left) * (1.0 - forearm)),
		Vector2(12, arm * (1.0 - left) * forearm)]
