## Each transform is driven by the existing gameplay rig. Meshes and material are shared.
extends RefCounted

const LIBRARY = preload("res://characters/nocturne.glb")
static var meshes := {}
static var tissue: ShaderMaterial

static func part(parent: Node3D, key: String) -> MeshInstance3D:
	if meshes.is_empty():
		var library := LIBRARY.instantiate()
		for item in library.find_children("*","MeshInstance3D",true,false):
			meshes[item.name] = item.mesh
		library.free()
		tissue = ShaderMaterial.new()
		tissue.shader = preload("res://characters/tissue.gdshader")
	var item := MeshInstance3D.new()
	item.name = key
	item.mesh = meshes[key]
	item.material_override = tissue
	parent.add_child(item)
	match key:
		"Widow": item.set_instance_shader_parameter("travel",0.087)
		"Choir": item.set_instance_shader_parameter("travel",0.098)
		"Mourner": item.set_instance_shader_parameter("travel",0.092)
		"Heron": item.set_instance_shader_parameter("travel",0.133)
		"Cervical":
			item.set_instance_shader_parameter("cervical",true)
			item.custom_aabb = AABB(Vector3(-12,-12,-12),Vector3(24,18,24))
	return item

static func span(item: Node3D, a: Vector3, b: Vector3) -> void:
	var v := b-a
	if v.length_squared()<0.000001:
		return
	item.position = a
	item.basis = Basis(Quaternion(Vector3.UP,v.normalized()))*Basis.from_scale(Vector3(1,v.length(),1))
