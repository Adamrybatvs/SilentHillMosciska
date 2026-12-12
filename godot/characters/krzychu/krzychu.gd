extends StaticBody3D

const DISPLAY_NAME := "Krzychu Manikowski"
const TITLE := "Dziecko Boga"
const CHECK := preload("res://characters/krzychu/flannel.gdshader")
const FACE := preload("res://characters/krzychu/face.gdshader")
const PORTRAIT := preload("res://characters/krzychu/portrait.png")

@onready var model: Node3D = $Model
@onready var head: Node3D = model.find_child("Head",true,false)
@onready var chest: Node3D = model.find_child("Chest",true,false)
@onready var arm: Node3D = model.find_child("ArmR",true,false)
@onready var forearm: Node3D = model.find_child("ElbowR",true,false)
@onready var other_arm: Node3D = model.find_child("ArmL",true,false)
@onready var tag: Label3D = $Nameplate
var elapsed := 0.0
var wave_time := 5.0
var nearby := false

func _ready() -> void:
	var straight := ShaderMaterial.new()
	straight.shader = CHECK
	var diagonal := straight.duplicate() as ShaderMaterial
	diagonal.set_shader_parameter("bias",true)
	var portrait := ShaderMaterial.new()
	portrait.shader = FACE
	portrait.set_shader_parameter("portrait",PORTRAIT)
	var replacements := {"Flannel":straight, "Bias":diagonal, "Face":portrait}
	for mesh_node in model.find_children("*","MeshInstance3D",true,false):
		for i in mesh_node.mesh.get_surface_count():
			var source: Material = mesh_node.mesh.surface_get_material(i)
			if source and replacements.has(source.resource_name):
				mesh_node.set_surface_override_material(i,replacements[source.resource_name])
	tag.text = DISPLAY_NAME + "\n„" + TITLE + "”"
	tag.visible = false
	model.find_child("ElbowL",true,false).rotation.x = -.19

func _process(delta: float) -> void:
	elapsed += delta
	wave_time += delta
	var camera := get_viewport().get_camera_3d()
	if camera == null: return
	var eye := to_local(camera.global_position) - Vector3.UP*1.65
	var distance := eye.length()
	var in_front := eye.z > 0.0
	var watching := in_front and distance < 6.0
	if not nearby and in_front and distance < 3.8:
		nearby = true
		wave_time = 0.0
	elif distance > 5.0:
		nearby = false
	tag.visible = watching and distance < 4.5
	var yaw := clampf(atan2(eye.x,eye.z),-.82,.82) if watching else .11*sin(.72*elapsed)
	var pitch := clampf(-atan2(eye.y,eye.length()),-.32,.35) if watching else .04
	var follow := 1.0-exp(-5.0*delta)
	head.rotation.y = lerp_angle(head.rotation.y,yaw,follow)
	head.rotation.x = lerpf(head.rotation.x,pitch,follow)+.002*sin(2.1*elapsed)*follow
	chest.rotation.z = .018*sin(elapsed*1.31)
	chest.rotation.x = .015*sin(elapsed*1.84)
	other_arm.rotation.z = .034+.024*sin(elapsed*1.48)
	var wave := smoothstep(0.0,.62,wave_time)*(1.0-smoothstep(1.95,2.65,wave_time))
	arm.rotation.z = -.04 - wave*1.1
	arm.rotation.x = -.17 - wave*.36
	forearm.rotation.x = -.22 - .16*wave
	forearm.rotation.z = -wave*(1.71+.30*sin(9.8*wave_time))
