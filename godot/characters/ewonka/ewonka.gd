## Ewonka stands in the door niche and smokes: every 7-11 s she raises the cigarette to her mouth,
## draws (the ember glows), lowers it and blows the smoke out. A thin stream of smoke rises from the
## ember all the time. She turns her head to the player when he is close, and shows her name.
## The arm poses are quaternions solved offline (numerical IK) for the pivots of build_ewonka.py.
extends StaticBody3D

const FACE := preload("res://characters/ewonka/face.gdshader")
const PORTRAIT := preload("res://characters/ewonka/portrait.png")
# "Chcesz zagepardzić?", two takes from ElevenLabs (eleven_v4, voice "Babcia Bożenka", hoarse smoker direction)
const LINES := [preload("res://characters/ewonka/zagepardzic_1.mp3"), preload("res://characters/ewonka/zagepardzic_2.mp3")]
const TALK_DISTANCE := 3.0          # she speaks when the player comes this close in front of her
const LEAVE_DISTANCE := 5.0         # and again only after he has gone this far away

const REST_R_SHOULDER := Quaternion(-0.2833, -0.0299, 0.1689, 0.9436)
const REST_R_ELBOW := Quaternion(-0.8396, -0.0490, 0.0769, 0.5355)
const DRAG_R_SHOULDER := Quaternion(-0.4538, 0.4105, -0.0528, 0.7892)
const DRAG_R_ELBOW := Quaternion(-0.8630, -0.1171, 0.2337, 0.4323)
const REST_L_SHOULDER := Quaternion(-0.0691, -0.5890, 0.0605, 0.8029)
const REST_L_ELBOW := Quaternion(-0.4029, 0.5949, -0.5237, 0.4577)

# cigarette between the right index and middle fingers, in the elbow pivot's frame:
# filter on the palm side (+X), lit end on the back of the hand (-X)
const FILTER := Vector3(0.028, -0.395, 0.017)
const LENGTH := 0.08

const RAISE := 1.0
const DRAW := 1.3
const LOWER := 0.9
const EXHALE := 1.6

@onready var model: Node3D = $Model
@onready var tag: Label3D = $Nameplate
var head: Node3D
var shoulder_r: Node3D
var elbow_r: Node3D
var ember: MeshInstance3D
var ember_mat: StandardMaterial3D
var exhale: GPUParticles3D
var clock := 0.0
var wait := 4.0
var head_yaw := 0.0
var voice: AudioStreamPlayer3D
var greeted := false


func _ready() -> void:
	var face := ShaderMaterial.new()
	face.shader = FACE
	face.set_shader_parameter("portrait", PORTRAIT)
	for mesh_node in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh_node.mesh.get_surface_count():
			var source: Material = mesh_node.mesh.surface_get_material(i)
			if source and source.resource_name == "Face":
				mesh_node.set_surface_override_material(i, face)
	head = model.find_child("Head", true, false)
	shoulder_r = model.find_child("shoulder_r", true, false)
	elbow_r = model.find_child("elbow_r", true, false)
	model.find_child("shoulder_l", true, false).quaternion = REST_L_SHOULDER
	model.find_child("elbow_l", true, false).quaternion = REST_L_ELBOW
	_make_cigarette()
	exhale = _smoke(0.22, 160, 2.8, Vector3(0, -0.15, 1), 14.0, Vector2(0.35, 0.6), 0.4)
	exhale.emitting = false
	exhale.position = Vector3(0, 0.048, 0.125)          # just in front of the lips
	head.add_child(exhale)
	voice = AudioStreamPlayer3D.new()
	voice.name = "Voice"
	voice.position = Vector3(0, 1.5, 0.1)
	voice.unit_size = 5.0
	voice.max_distance = 30.0
	add_child(voice)
	tag.text = "Ewonka"
	tag.visible = false
	_pose(0.0)
	wait = randf_range(2.0, 5.0)


func _make_cigarette() -> void:
	var stick := Node3D.new()
	stick.position = FILTER
	stick.rotation.z = PI / 2                       # cylinder axis Y -> along -X
	elbow_r.add_child(stick)
	var paper := CylinderMesh.new()
	paper.top_radius = 0.0042; paper.bottom_radius = 0.0042; paper.height = LENGTH - 0.022
	paper.radial_segments = 10; paper.rings = 1
	var white := StandardMaterial3D.new(); white.albedo_color = Color(0.92, 0.91, 0.88); white.roughness = 0.7
	var p := MeshInstance3D.new(); p.mesh = paper; p.material_override = white
	p.position = Vector3(0, 0.022 + (LENGTH - 0.022) / 2, 0)
	stick.add_child(p)
	var filter := CylinderMesh.new()
	filter.top_radius = 0.0043; filter.bottom_radius = 0.0043; filter.height = 0.022
	filter.radial_segments = 10; filter.rings = 1
	var cork := StandardMaterial3D.new(); cork.albedo_color = Color(0.78, 0.5, 0.25); cork.roughness = 0.6
	var f := MeshInstance3D.new(); f.mesh = filter; f.material_override = cork
	f.position = Vector3(0, 0.011, 0)
	stick.add_child(f)
	var tip := SphereMesh.new(); tip.radius = 0.0045; tip.height = 0.006; tip.radial_segments = 10; tip.rings = 4
	ember_mat = StandardMaterial3D.new()
	ember_mat.albedo_color = Color(0.25, 0.22, 0.2)
	ember_mat.emission_enabled = true
	ember_mat.emission = Color(1.0, 0.32, 0.05)
	ember = MeshInstance3D.new(); ember.mesh = tip; ember.material_override = ember_mat
	ember.position = Vector3(0, LENGTH, 0)
	stick.add_child(ember)
	var stream := _smoke(0.12, 120, 4.5, Vector3(0, 1, 0), 8.0, Vector2(0.03, 0.07), 0.0)
	stream.position = Vector3(0, LENGTH + 0.004, 0)
	stick.add_child(stream)


func _smoke(opacity: float, amount: int, life: float, dir: Vector3, spread: float, speed: Vector2, damping: float) -> GPUParticles3D:
	# GPU particles: CPUParticles3D in Godot 4.8 drew a black dot at the emitter (seen in an isolated test)
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5); tex.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0))
	tex.gradient = g
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var quad := QuadMesh.new(); quad.size = Vector2(0.035, 0.035); quad.material = m
	var pm := ParticleProcessMaterial.new()
	pm.direction = dir
	pm.spread = spread
	pm.initial_velocity_min = speed.x
	pm.initial_velocity_max = speed.y
	pm.damping_min = damping
	pm.damping_max = damping * 1.4
	pm.gravity = Vector3(0, 0.05, 0)
	pm.angle_min = -180.0; pm.angle_max = 180.0
	pm.angular_velocity_min = -30.0; pm.angular_velocity_max = 30.0
	pm.scale_min = 0.5; pm.scale_max = 0.9
	var grow := Curve.new(); grow.add_point(Vector2(0, 0.3)); grow.add_point(Vector2(1, 4.0))
	var grow_tex := CurveTexture.new(); grow_tex.curve = grow
	pm.scale_curve = grow_tex
	var fade := Gradient.new()
	fade.set_color(0, Color(0.86, 0.87, 0.9, 0.0))
	fade.set_color(1, Color(0.8, 0.82, 0.85, 0.0))
	fade.add_point(0.12, Color(0.86, 0.87, 0.9, opacity))
	var fade_tex := GradientTexture1D.new(); fade_tex.gradient = fade
	pm.color_ramp = fade_tex
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	pm.turbulence_noise_scale = 3.0
	pm.turbulence_influence_min = 0.02
	pm.turbulence_influence_max = 0.06
	var ps := GPUParticles3D.new()
	ps.process_material = pm
	ps.draw_pass_1 = quad
	ps.amount = amount
	ps.lifetime = life
	ps.local_coords = false
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ps.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))
	return ps

func _pose(t: float) -> void:
	var e := t * t * (3.0 - 2.0 * t)
	shoulder_r.quaternion = REST_R_SHOULDER.slerp(DRAG_R_SHOULDER, e)
	elbow_r.quaternion = REST_R_ELBOW.slerp(DRAG_R_ELBOW, e)


func _process(delta: float) -> void:
	clock += delta
	var glow := 1.2 + 0.4 * sin(clock * 3.1)
	var raise := 0.0
	var c := clock - wait
	if c < 0.0:
		raise = 0.0
		exhale.emitting = false
	elif c < RAISE:
		raise = c / RAISE
	elif c < RAISE + DRAW:
		raise = 1.0
		glow = 6.0 + 2.0 * sin(c * 9.0)
	elif c < RAISE + DRAW + LOWER:
		raise = 1.0 - (c - RAISE - DRAW) / LOWER
		exhale.emitting = c > RAISE + DRAW + 0.35
	elif c < RAISE + DRAW + LOWER + EXHALE:
		exhale.emitting = true
	else:
		exhale.emitting = false
		clock = 0.0
		wait = randf_range(7.0, 11.0)
	_pose(raise)
	ember_mat.emission_energy_multiplier = glow
	_look(delta, raise)


func _look(delta: float, raise: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var want := 0.0
	var pitch := 0.12 * raise                      # bows her head a little to the cigarette
	if camera:
		var eye := to_local(camera.global_position) - Vector3.UP * 1.5
		var near := eye.length() < 5.0 and eye.z > 0.3
		tag.visible = eye.length() < 4.0
		if not greeted and eye.length() < TALK_DISTANCE and eye.z > 0.3:
			greeted = true
			voice.stream = LINES.pick_random()
			voice.play()
		elif greeted and eye.length() > LEAVE_DISTANCE:
			greeted = false
		if near:
			want = clampf(atan2(eye.x, eye.z), -0.9, 0.9) * (1.0 - 0.6 * raise)
	head_yaw = lerpf(head_yaw, want, clampf(delta * 3.0, 0.0, 1.0))
	head.quaternion = Quaternion(Vector3.UP, head_yaw) * Quaternion(Vector3.RIGHT, pitch)
