## Luna, Ewonka's terrier mix. Stands still, breathes, wags her tail and watches the player
## (or `look_target` when set). `excited` (set by the front door when it opens) makes the
## tail go fast and the head bob. The coat colour comes from the mesh's vertex colours (build_luna.py).
extends Node3D

@export var excited := false
var look_target: Node3D
var model: Node3D
var body: Node3D
var head: Node3D
var tail: Node3D
var ears: Array[Node3D] = []
var t := 0.0
var tilt := 0.0
var tilt_target := 0.0
var next_tilt := 3.0


func _ready() -> void:
	model = load("res://characters/luna/luna.glb").instantiate()
	add_child(model)
	var coat := StandardMaterial3D.new()
	coat.vertex_color_use_as_albedo = true
	coat.roughness = 0.92
	coat.cull_mode = BaseMaterial3D.CULL_DISABLED
	coat.backlight_enabled = true
	coat.backlight = Color(0.25, 0.14, 0.06)
	var eye := StandardMaterial3D.new()
	eye.albedo_color = Color(0.035, 0.018, 0.01)
	eye.roughness = 0.05
	eye.metallic_specular = 0.9
	var nose := StandardMaterial3D.new()
	nose.albedo_color = Color(0.02, 0.016, 0.016)
	nose.roughness = 0.3
	var by_name := {"Coat": coat, "Eye": eye, "Nose": nose}
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(i)
			if src and by_name.has(src.resource_name):
				mi.set_surface_override_material(i, by_name[src.resource_name])
	body = model.find_child("Body", true, false)
	head = model.find_child("Head", true, false)
	tail = model.find_child("Tail", true, false)
	for n in ["ear_l", "ear_r"]:
		ears.append(model.find_child(n, true, false))
	t = randf() * 10.0


func _process(delta: float) -> void:
	t += delta
	var wag_speed := 11.0 if excited else 3.2
	var wag_size := 0.55 if excited else 0.22
	tail.rotation.z = wag_size * sin(t * wag_speed)
	tail.rotation.x = -0.15 if excited else 0.05
	body.position.y = 0.0025 * sin(t * (7.0 if excited else 2.4))      # breathing / panting
	# head: look at the target, a curious tilt now and then
	var want_yaw := 0.0
	var want_pitch := 0.0
	var target := look_target
	if target == null:
		var cam := get_viewport().get_camera_3d()
		target = cam
	if target:
		var local := to_local(target.global_position) - Vector3(0, 0.37, 0)
		if local.z > 0.0 and local.length() < 8.0:
			want_yaw = clampf(atan2(local.x, local.z), -0.7, 0.7)
			want_pitch = clampf(-atan2(local.y, Vector2(local.x, local.z).length()), -0.5, 0.3)
	next_tilt -= delta
	if next_tilt <= 0.0:
		tilt_target = 0.0 if tilt_target != 0.0 else randf_range(-0.35, 0.35)
		next_tilt = randf_range(1.5, 4.0)
	tilt = lerpf(tilt, tilt_target, clampf(delta * 4.0, 0.0, 1.0))
	var follow := clampf(delta * 5.0, 0.0, 1.0)
	head.rotation.y = lerp_angle(head.rotation.y, want_yaw, follow)
	head.rotation.x = lerpf(head.rotation.x, want_pitch + (0.06 * sin(t * 9.0) if excited else 0.0), follow)
	head.rotation.z = tilt
	for i in ears.size():
		var s := 1.0 if i == 0 else -1.0
		ears[i].rotation.z = s * (0.08 * sin(t * 1.7 + i) + (0.12 if excited else 0.0))
