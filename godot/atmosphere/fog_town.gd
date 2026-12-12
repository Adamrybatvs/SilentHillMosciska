## Silent Hill style weather over the street: thick grey fog (depth + volumetric), weak cold light,
## washed-out colours, ash drifting down around the camera, film grain and vignette.
## N switches the whole look on and off, L switches the player's flashlight.
## It changes the Environment and sun that main.gd builds, after main.gd's _ready, and puts the old
## values back when switched off. In --shots runs it stays off (so Godot shots still match the Blender
## renders) unless --dark is also given.
extends Node

const FOG := Color(0.50, 0.51, 0.50)

const ENV_DARK := {
	"background_mode": Environment.BG_COLOR,
	"background_color": FOG,
	"ambient_light_source": Environment.AMBIENT_SOURCE_COLOR,
	"ambient_light_color": Color(0.60, 0.62, 0.61),
	"ambient_light_energy": 0.5,
	"reflected_light_source": Environment.REFLECTION_SOURCE_BG,
	"fog_mode": Environment.FOG_MODE_EXPONENTIAL,
	"fog_density": 0.034,
	"fog_light_color": FOG,
	"fog_light_energy": 1.0,
	"fog_sky_affect": 1.0,
	"fog_aerial_perspective": 0.0,
	"volumetric_fog_enabled": true,
	"volumetric_fog_density": 0.016,
	"volumetric_fog_albedo": Color(0.86, 0.87, 0.86),
	"volumetric_fog_emission": Color(0.0, 0.0, 0.0),
	"volumetric_fog_ambient_inject": 0.7,
	"volumetric_fog_anisotropy": 0.25,
	"volumetric_fog_length": 48.0,
	"adjustment_enabled": true,
	"adjustment_brightness": 0.93,
	"adjustment_contrast": 1.12,
	"adjustment_saturation": 0.42,
	"tonemap_exposure": 0.95,
	"ssao_intensity": 2.2,
	"glow_enabled": false,
}
const SUN_DARK := {
	"light_energy": 0.32,
	"light_color": Color(0.84, 0.89, 0.95),
	"light_angular_distance": 9.0,
	"shadow_blur": 2.5,
	"light_volumetric_fog_energy": 0.6,
}

var main: Node
var dark := false
var saved_env := {}
var saved_sun := {}
var saved_wind := 0.0
var ash: GPUParticles3D
var post: CanvasLayer
var flashlight: SpotLight3D


func _ready() -> void:
	main = get_parent()
	await main.ready                     # main.gd builds the environment and sun in its own _ready
	_make_ash()
	_make_post()
	var args := OS.get_cmdline_user_args()
	var shots := Array(args).any(func(a): return a.begins_with("--shots="))
	set_dark("--dark" in args or not shots)


func set_dark(on: bool) -> void:
	var env: Environment = main.env
	var sun: DirectionalLight3D = main.sun
	var wind: AudioStreamPlayer = main.get_node_or_null("Wind")
	if on == dark:
		return
	dark = on
	if on:
		# read everything first: in Godot 4.8 changing fog_mode also rewrites fog_density
		for k in ENV_DARK:
			saved_env[k] = env.get(k)
		for k in ENV_DARK:                  # fog_mode comes before fog_density in both dictionaries
			env.set(k, ENV_DARK[k])
		for k in SUN_DARK:
			saved_sun[k] = sun.get(k)
			sun.set(k, SUN_DARK[k])
		if wind:
			saved_wind = wind.volume_db
			wind.volume_db = -11.0
	else:
		for k in saved_env:
			env.set(k, saved_env[k])
		for k in saved_sun:
			sun.set(k, saved_sun[k])
		if wind:
			wind.volume_db = saved_wind
	ash.visible = on
	ash.emitting = on
	post.visible = on


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_N:
			set_dark(not dark)
		elif e.keycode == KEY_L:
			_toggle_flashlight()


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and ash.visible:
		ash.global_position = cam.global_position + Vector3.UP * 4.0


func _toggle_flashlight() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if flashlight == null or not is_instance_valid(flashlight):
		flashlight = SpotLight3D.new()
		flashlight.name = "Flashlight"
		flashlight.position = Vector3(0.18, -0.2, 0.05)          # held at the chest, a little to the right
		flashlight.light_color = Color(1.0, 0.91, 0.74)
		flashlight.light_energy = 4.0
		flashlight.spot_range = 22.0
		flashlight.spot_angle = 21.0
		flashlight.spot_angle_attenuation = 1.6
		flashlight.spot_attenuation = 1.2
		flashlight.shadow_enabled = true
		flashlight.light_volumetric_fog_energy = 2.0
		flashlight.visible = false
		cam.add_child(flashlight)
	flashlight.visible = not flashlight.visible


## Grey flakes falling slowly in a box that follows the camera.
func _make_ash() -> void:
	ash = GPUParticles3D.new()
	ash.name = "Ash"
	ash.amount = 2600
	ash.lifetime = 16.0
	ash.preprocess = 16.0
	ash.local_coords = false
	ash.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(18.0, 5.0, 18.0)
	pm.direction = Vector3(0.15, -1.0, 0.05)
	pm.spread = 25.0
	pm.initial_velocity_min = 0.25
	pm.initial_velocity_max = 0.55
	pm.gravity = Vector3(0.05, -0.12, 0.0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 3.5
	pm.turbulence_noise_speed_random = 0.4
	pm.turbulence_influence_min = 0.05
	pm.turbulence_influence_max = 0.15
	pm.scale_min = 0.5
	pm.scale_max = 1.4
	pm.angle_min = 0.0
	pm.angle_max = 360.0
	ash.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.022, 0.022)
	var flake := GradientTexture2D.new()            # soft round flake instead of a square
	flake.fill = GradientTexture2D.FILL_RADIAL
	flake.fill_from = Vector2(0.5, 0.5)
	flake.fill_to = Vector2(0.5, 0.0)
	flake.width = 32
	flake.height = 32
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	flake.gradient = g
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.82, 0.82, 0.80, 0.85)
	m.albedo_texture = flake
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA   # flakes right at the lens fade out
	m.distance_fade_min_distance = 0.4
	m.distance_fade_max_distance = 1.6
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = m
	ash.draw_pass_1 = quad
	ash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ash.visible = false
	ash.emitting = false
	main.add_child(ash)


func _make_post() -> void:
	post = CanvasLayer.new()
	post.name = "FilmLook"
	post.layer = 5                        # above the HUD, below the dialogue window (10)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://atmosphere/post.gdshader")
	rect.material = sm
	post.add_child(rect)
	post.visible = false
	add_child(post)
