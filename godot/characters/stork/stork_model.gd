## The parts of the night stork, made by build_stork.py: meshes and materials. Skin, hair and eyes use the spiders' shaders.
extends RefCounted

const SPIDER := "res://characters/spider/"
const HAIR_NEAR := 7.0            # closer than this all the feathers are drawn, further off the big and a few of the small ones
const FAR := 45.0                 # lost in the night fog anyway
const DETAIL := {"Head": 0.6, "Trunk": 0.5, "Neck": 0.5}   # how long a mesh keeps its full detail
const DETAIL_REST := 0.4
# the jaw: the same numbers as BILL in build_stork.py
const BILL := {"hinge": Vector3(0.058, -0.018, 0.012), "pitch": deg_to_rad(24.0), "shift": Vector3(0, -0.008, -0.002)}
const FILES := [
	preload("res://characters/stork/body.glb"),
	preload("res://characters/stork/legs.glb"),
	preload("res://characters/stork/wings.glb"),
	preload("res://characters/stork/neck.glb"),
	preload("res://characters/stork/head.glb"),
]

static var meshes := {}


static func _material(shader: Shader, values: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	for k: String in values:
		m.set_shader_parameter(k, values[k])
	return m


static func _load() -> void:
	var skin := {"detail": preload("res://characters/spider/skin_detail.png"), "grain": 30.0, "push": 0.007}
	var hairs := {"hairs": preload("res://characters/spider/hairs.png")}
	var feathers := {"hairs": preload("res://characters/stork/feathers.png"), "shiver": 0.0035}
	var hair_shader: Shader = preload("res://characters/spider/hair.gdshader")
	var neck_hair: Shader = preload("res://characters/stork/neck_hair.gdshader")
	var plain := {
		"Skin": _material(preload("res://characters/spider/skin.gdshader"), skin),
		"Hair": _material(hair_shader, hairs), "Feather": _material(hair_shader, feathers),
		"Eye": _material(preload("res://characters/spider/eye.gdshader"), {}),
	}
	var head := plain.duplicate()
	head["Skin"] = _material(preload("res://characters/spider/skin.gdshader"), skin.merged(BILL))
	var neck := {
		"Skin": _material(preload("res://characters/stork/neck_skin.gdshader"), skin),
		"Hair": _material(neck_hair, hairs), "Feather": _material(neck_hair, feathers),
	}
	for file: PackedScene in FILES:
		var library: Node = file.instantiate()
		for item: MeshInstance3D in library.find_children("*", "MeshInstance3D", true, false):
			var key := String(item.name)
			var of: Dictionary = neck if key.begins_with("Neck") else (head if key == "Head" else plain)
			for i in item.mesh.get_surface_count():
				item.mesh.surface_set_material(i, of[String(item.mesh.surface_get_material(i).resource_name).get_slice("_", 0).get_slice(".", 0)])
			meshes[key] = item.mesh
		library.free()


## Hangs part `key` with its near and far feathers under `parent`; returns the skin's MeshInstance3D.
static func part(parent: Node3D, key: String) -> MeshInstance3D:
	if meshes.is_empty():
		_load()
	var skin: MeshInstance3D
	for coat: String in ["", "Hair", "HairFar"]:
		if not meshes.has(key + coat):
			continue
		var item := MeshInstance3D.new()
		item.name = key + coat
		item.mesh = meshes[key + coat]
		item.visibility_range_end = HAIR_NEAR if coat == "Hair" else FAR
		if key == "Neck":
			item.custom_aabb = AABB(Vector3(-9, -7, -9), Vector3(18, 14, 18))     # wherever it reaches
		if coat == "":
			skin = item
			item.lod_bias = DETAIL.get(key, DETAIL_REST)
			parent.add_child(item)
		else:
			item.lod_bias = 100.0                            # loose cards do not survive automatic LOD
			item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			item.extra_cull_margin = 0.3
			if coat == "HairFar":
				item.visibility_range_begin = HAIR_NEAR
			skin.add_child(item)
	return skin
