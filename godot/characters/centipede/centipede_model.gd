## The parts of the night centipede, made by build_centipede.py: meshes and materials. Skin, hair and eyes use the spiders' shaders.
extends RefCounted

const SPIDER := "res://characters/spider/"
const HAIR_NEAR := 4.0            # closer than this the full hair is drawn, further off the thin one
const HAIR_FAR := 14.0
const FAR := 45.0                 # lost in the night fog anyway
const DETAIL := {"Head": 0.6, "Fingers": 0.6, "Plate": 0.4, "Nest": 0.5, "Maw": 0.5}   # how long a mesh keeps its full detail
const DETAIL_REST := 0.35
# what opens, and how: the same numbers as MAW and JAW3 in build_centipede.py
const OPENS := {
	"Maw": {"hinge": Vector3(0.078, 0.004, 0.0), "roll": 0.42},
	"Head": {"hinge": Vector3(0.058, -0.018, 0.012), "pitch": deg_to_rad(34.0), "shift": Vector3(0, -0.014, -0.008)},
}
const FILES := [
	preload("res://characters/centipede/body.glb"),
	preload("res://characters/centipede/limbs.glb"),
	preload("res://characters/centipede/head.glb"),
]

static var meshes := {}


static func _skin(opens: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://characters/spider/skin.gdshader")
	m.set_shader_parameter("detail", preload("res://characters/spider/skin_detail.png"))
	m.set_shader_parameter("grain", 32.0)
	m.set_shader_parameter("push", 0.0035)
	for k: String in opens:
		m.set_shader_parameter(k, opens[k])
	return m


static func _load() -> void:
	var hair := ShaderMaterial.new()
	hair.shader = preload("res://characters/spider/hair.gdshader")
	hair.set_shader_parameter("hairs", preload("res://characters/spider/hairs.png"))
	var eye := ShaderMaterial.new()
	eye.shader = preload("res://characters/spider/eye.gdshader")
	var worm := ShaderMaterial.new()
	worm.shader = preload("res://characters/centipede/maggot.gdshader")
	var plain := _skin({})
	var special := {"Maw": _skin(OPENS["Maw"]), "Head": _skin(OPENS["Head"])}
	special["Fingers"] = special["Head"]
	for file: PackedScene in FILES:
		var library: Node = file.instantiate()
		for item: MeshInstance3D in library.find_children("*", "MeshInstance3D", true, false):
			var key := String(item.name)
			var of := {"Skin": special.get(key, plain), "Hair": hair, "Eye": eye, "Worm": worm}
			for i in item.mesh.get_surface_count():
				item.mesh.surface_set_material(i, of[String(item.mesh.surface_get_material(i).resource_name).get_slice("_", 0).get_slice(".", 0)])
			meshes[key] = item.mesh
		library.free()


## Hangs part `key` with its near and far hair under `parent`; returns the skin's MeshInstance3D.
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
		if coat == "":
			skin = item
			item.visibility_range_end = FAR
			item.lod_bias = DETAIL.get(key, DETAIL_REST)
			parent.add_child(item)
		else:
			item.visibility_range_end = HAIR_NEAR if coat == "Hair" else HAIR_FAR
			item.lod_bias = 100.0                            # loose cards do not survive automatic LOD
			item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			item.extra_cull_margin = 0.3
			if coat == "HairFar":
				item.visibility_range_begin = HAIR_NEAR
			skin.add_child(item)
	return skin
