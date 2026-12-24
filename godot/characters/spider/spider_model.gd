## The parts of a night spider, made by build_spider.py: meshes and materials shared by all of them.
## Three heads: 0 the widow, 1 the split jaw, 2 the grin.
extends RefCounted

const HEADS := 3
const HAIR_NEAR := 6.0            # closer than this the full coat is drawn, further off the thin one
const DETAIL := {"Head": 0.5}   # how long a mesh keeps its full detail; the sculpted parts are far denser than the screen
const DETAIL_REST := 0.3
const FAR := 45.0                 # lost in the night fog anyway
# hinge, pitch, yaw, shift of the open jaw: the same numbers as JAW in build_spider.py
const JAW := [
	[Vector3(0.058, -0.018, 0.012), deg_to_rad(37.0), 0.0, Vector3(0, -0.012, -0.010)],
	[Vector3(0.058, -0.018, 0.012), deg_to_rad(20.0), deg_to_rad(30.0), Vector3(0, -0.008, -0.004)],
	[Vector3(0.058, -0.014, 0.012), deg_to_rad(31.0), 0.0, Vector3(0, -0.008, -0.006)],
]
const FILES := {
	"": preload("res://characters/spider/body.glb"),
	"0": preload("res://characters/spider/head_0.glb"),
	"1": preload("res://characters/spider/head_1.glb"),
	"2": preload("res://characters/spider/head_2.glb"),
}

static var meshes := {}


static func _load() -> void:
	var hair := ShaderMaterial.new()
	hair.shader = preload("res://characters/spider/hair.gdshader")
	hair.set_shader_parameter("hairs", preload("res://characters/spider/hairs.png"))
	var eye := ShaderMaterial.new()
	eye.shader = preload("res://characters/spider/eye.gdshader")
	for tag: String in FILES:
		var skin := ShaderMaterial.new()
		skin.shader = preload("res://characters/spider/skin.gdshader")
		skin.set_shader_parameter("detail", preload("res://characters/spider/skin_detail.png"))
		if tag != "":
			var jaw: Array = JAW[int(tag)]
			skin.set_shader_parameter("hinge", jaw[0])
			skin.set_shader_parameter("pitch", jaw[1])
			skin.set_shader_parameter("yaw", jaw[2])
			skin.set_shader_parameter("shift", jaw[3])
			skin.set_shader_parameter("grain", 34.0)
		else:
			skin.set_shader_parameter("push", 0.006)
		var of := {"Skin": skin, "Hair": hair, "Eye": eye}
		var library: Node = FILES[tag].instantiate()
		for item: MeshInstance3D in library.find_children("*", "MeshInstance3D", true, false):
			var mesh := item.mesh
			for i in mesh.get_surface_count():
				mesh.surface_set_material(i, of[String(mesh.surface_get_material(i).resource_name).get_slice("_", 0).get_slice(".", 0)])
			meshes[String(item.name) + tag] = mesh
		library.free()


## Hangs part `key` with its near and far hair under `parent`; returns the skin's MeshInstance3D.
static func part(parent: Node3D, key: String, tag := "") -> MeshInstance3D:
	if meshes.is_empty():
		_load()
	var skin: MeshInstance3D
	for coat: String in ["", "Hair", "HairFar"]:
		if not meshes.has(key + coat + tag):
			continue
		var item := MeshInstance3D.new()
		item.name = key + coat
		item.mesh = meshes[key + coat + tag]
		item.visibility_range_end = HAIR_NEAR if coat == "Hair" else FAR
		if coat == "":
			skin = item
			item.lod_bias = DETAIL.get(key, DETAIL_REST)
			parent.add_child(item)
		else:
			item.lod_bias = 100.0                            # loose cards do not survive automatic LOD
			item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			item.extra_cull_margin = 0.3                     # long hair falls out of the mesh's own box
			if coat == "HairFar":
				item.visibility_range_begin = HAIR_NEAR
			skin.add_child(item)
	return skin
