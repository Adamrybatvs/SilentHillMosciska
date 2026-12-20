extends StaticBody3D

var lights: Array[OmniLight3D] = []
var elapsed := 0.0


func _ready() -> void:
	var monument := preload("res://monument/grzes.glb").instantiate()
	add_child(monument)
	_apply_marble(monument.get_node("Grzegorz"))
	_apply_marble(monument.get_node("Portrait"))
	_box(Vector3(0, 0.02, 0), Vector3(4.18, 0.44, 2.96))
	_box(Vector3(0, 1.12, 0), Vector3(1.59, 1.78, 1.17))
	_box(Vector3(0, 2.48, 0), Vector3(1.59, 0.94, 0.81))
	_box(Vector3(0, 3.38, 0), Vector3(0.55, 0.91, 0.59))
	_box(Vector3(0, 3.87, 0.03), Vector3(0.71, 0.32, 0.75))
	_box(Vector3(-0.91, 3.04, 0.55), Vector3(0.35, 1.3, 0.36))
	_box(Vector3(0, 0.38, 1), Vector3(2.35, 0.28, 0.33))
	for side in [-1, 1]:
		_box(Vector3(side * 1.35, 0.95, 0.24), Vector3(1, 1.42, 0.64))
		var light := OmniLight3D.new()
		light.position = Vector3(side * 0.69, 0.78, 1.23)
		light.light_color = Color("ffac60")
		light.omni_range = 2.15
		light.light_volumetric_fog_energy = 0.25
		light.distance_fade_enabled = true
		light.distance_fade_begin = 28.0
		add_child(light)
		lights.append(light)

	# A narrow beam from the plinth keeps the portrait legible after dark.
	var accent := SpotLight3D.new()
	accent.position = Vector3(-0.65, 1.65, 1.52)
	accent.light_color = Color("fff1db")
	accent.light_energy = 1.65
	accent.light_volumetric_fog_energy = 0.1
	accent.spot_range = 4.0
	accent.spot_angle = 33.0
	accent.distance_fade_enabled = true
	accent.distance_fade_begin = 28.0
	add_child(accent)
	accent.look_at(to_global(Vector3(0, 3.48, 0.24)))

	var flame := SphereMesh.new()
	flame.radius = 0.028
	flame.height = 0.108
	flame.rings = 8
	flame.radial_segments = 12
	var fire := ShaderMaterial.new()
	fire.shader = preload("res://monument/flame.gdshader")
	flame.material = fire
	for wick in monument.find_children("Wick*", "Node3D", true, false):
		var tip := MeshInstance3D.new()
		tip.mesh = flame
		tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tip.visibility_range_end = 42.0
		wick.add_child(tip)


func _apply_marble(statue: MeshInstance3D) -> void:
	for index in statue.mesh.get_surface_count():
		var source := statue.mesh.surface_get_material(index) as StandardMaterial3D
		if not source.resource_name.begins_with("Marble") and source.resource_name != "Portrait":
			continue
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://monument/weathering.gdshader")
		mat.set_shader_parameter("surface_masks", preload("res://textures/surface_masks.png"))
		mat.set_shader_parameter("tint", source.albedo_color)
		mat.set_shader_parameter("rough", source.roughness)
		mat.set_shader_parameter("portrait", source.resource_name == "Portrait")
		statue.set_surface_override_material(index, mat)


func _box(center: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	collider.position = center
	add_child(collider)


func _process(delta: float) -> void:
	elapsed += delta
	for i in lights.size():
		var t := elapsed + 1.7 * i
		lights[i].light_energy = 0.76 + 0.06 * sin(9.0 * t) + 0.04 * sin(15.7 * t)
