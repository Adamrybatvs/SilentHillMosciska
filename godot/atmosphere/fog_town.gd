## Weather and time of day over the street. Three looks:
##   day   - main.gd's own sky and sun, untouched;
##   fog   - Silent Hill style: thick grey fog (depth + volumetric), weak cold light, washed-out colours,
##           ash drifting down around the camera, film grain and vignette (N);
##   night - near-black sky, faint blue moonlight, dark volumetric fog that shows the flashlight beam,
##           sodium street lamps (one flickers and buzzes), low drone, heavy grain. The flashlight
##           comes on by itself (T). Mikuś, the creepy kid (characters/mikus), only exists in this look.
## Q switches the flashlight in any look. It hangs from the camera, lags a little behind it when
## turning and flickers now and then at night; flicker() lets other nodes make it stutter.
## main.gd's environment values are saved the first time a look is switched on and put back for day.
## Every run starts in day; --dark starts in fog, --night at night. In normal play
## story/outbreak.gd later turns day into fog with blend_to_fog(): the same end state as N, reached
## gradually over some seconds.
extends Node

signal mode_changed(mode: String)
signal blend_started(seconds: float)     # blend_to_fog began; mode_changed("fog") follows at its end

const FOG := Color(0.50, 0.51, 0.50)
const NIGHT_FOG := Color(0.014, 0.016, 0.022)

# fog_mode must come before fog_density in every dictionary: in Godot 4.8 setting fog_mode also
# rewrites fog_density
const ENV_FOG := {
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
	"adjustment_brightness": 0.94,
	"adjustment_contrast": 1.10,
	"adjustment_saturation": 0.46,
	"tonemap_exposure": 0.98,
	"ssao_intensity": 2.15,
	"ssr_enabled": false,
	"glow_enabled": false,
}
const ENV_NIGHT := {
	"background_mode": Environment.BG_COLOR,
	"background_color": NIGHT_FOG,
	"ambient_light_source": Environment.AMBIENT_SOURCE_COLOR,
	"ambient_light_color": Color(0.28, 0.37, 0.56),
	"ambient_light_energy": 0.28,
	"reflected_light_source": Environment.REFLECTION_SOURCE_BG,
	"fog_mode": Environment.FOG_MODE_EXPONENTIAL,
	"fog_density": 0.029,
	"fog_light_color": NIGHT_FOG,
	"fog_light_energy": 1.0,
	"fog_sky_affect": 1.0,
	"fog_aerial_perspective": 0.0,
	"volumetric_fog_enabled": true,
	"volumetric_fog_density": 0.016,
	"volumetric_fog_albedo": Color(0.72, 0.76, 0.84),
	"volumetric_fog_emission": Color(0.0, 0.0, 0.0),
	"volumetric_fog_ambient_inject": 0.08,
	"volumetric_fog_anisotropy": 0.58,
	"volumetric_fog_length": 44.0,
	"adjustment_enabled": true,
	"adjustment_brightness": 1.03,
	"adjustment_contrast": 1.12,
	"adjustment_saturation": 0.46,
	"tonemap_exposure": 1.32,
	"ssao_intensity": 2.0,
	"ssr_enabled": false,
	"glow_enabled": true,
	"glow_intensity": 0.65,
	"glow_bloom": 0.05,
	"glow_hdr_threshold": 0.95,
}
const SUN_FOG := {
	"light_energy": 0.38,
	"light_specular": 0.22,
	"light_color": Color(0.84, 0.89, 0.95),
	"light_angular_distance": 0.0,               # any size switches on contact-soft shadows: 20 ms at 1440p here
	"shadow_blur": 4.0,
	"light_volumetric_fog_energy": 0.6,
	"directional_shadow_max_distance": 60.0,      # the fog hides anything farther
}
const SUN_NIGHT := {                     # the sun becomes a faint moon
	"light_energy": 0.19,
	"light_specular": 0.35,
	"light_color": Color(0.54, 0.67, 0.96),
	"light_angular_distance": 0.0,
	"shadow_blur": 2.2,
	"light_volumetric_fog_energy": 0.45,
	"directional_shadow_max_distance": 60.0,      # the fog hides anything farther
}
const FOG_FAR := 170.0                   # m, exp(-0.029 * 170) = 0.7 %
const POST := {                          # film look per mode: tint, grain, vignette
	"day": [Color.WHITE, 0.0, 0.0],
	"fog": [Color(0.99, 0.98, 0.94), 0.032, 0.48],
	"night": [Color(0.90, 0.95, 1.04), 0.045, 0.72],
}

var main: Node
var mode := "day"
var before_night := "day"
var saved_env := {}
var day_basis: Basis
var saved_sun := {}
var saved_wind := 0.0
var ash: GPUParticles3D
var post: CanvasLayer
var post_mat: ShaderMaterial
var hangover_active := false
var lamps: Node3D
var windows: Node3D
var drone: AudioStreamPlayer
var flashlight: SpotLight3D
var torch_on := false
var torch_auto := false                  # switched on by nightfall, so nightfall's end switches it off
var torch_q := Quaternion.IDENTITY
var flicker_left := 0.0
var flicker_next := 30.0
var blackout_left := 0.0
var blend_t := -1.0                       # >= 0 while blend_to_fog runs
var blend_len := 1.0
var blend_from := {}                      # env/sun/post values when the blend started
var dark: bool:                          # true in fog or night (kept for older callers)
	get: return mode != "day"


func _ready() -> void:
	main = get_parent()
	await main.ready                     # main.gd builds the environment and sun in its own _ready
	_make_ash()
	_make_post()
	lamps = preload("res://atmosphere/street_lamps.gd").new()
	lamps.name = "StreetLamps"
	main.add_child(lamps)
	windows = preload("res://atmosphere/window_lights.gd").new()
	windows.name = "WindowLights"
	main.add_child(windows)
	drone = AudioStreamPlayer.new()
	drone.bus = &"SFX"
	drone.name = "NightDrone"
	drone.stream = preload("res://audio/night_drone.wav")
	drone.volume_db = -21.0                       # under the night score (soundtrack.gd)
	add_child(drone)
	var args := OS.get_cmdline_user_args()
	if "--night" in args:
		set_mode("night")
	elif "--dark" in args:
		set_mode("fog")
	var score := preload("res://atmosphere/soundtrack.gd").new()   # after the start look is set
	score.name = "Soundtrack"
	add_child(score)


## Kept for older callers: on = fog, off = day.
func set_dark(on: bool) -> void:
	set_mode("fog" if on else "day")


func set_mode(m: String) -> void:
	if m == mode:
		return
	var env: Environment = main.env
	var sun: DirectionalLight3D = main.sun
	var wind: AudioStreamPlayer = main.get_node_or_null("Wind")
	if blend_t >= 0.0:
		_end_blend()                     # a key during the blend: finish it, then switch
		if m == mode:
			return
	if mode == "day":
		_save_day()
	else:
		for k in saved_env:              # back to day first, then the new look on top
			env.set(k, saved_env[k])
		for k in saved_sun:
			sun.set(k, saved_sun[k])
	if m == "night" and mode != "night":
		before_night = mode
	mode = m
	sun.basis = day_basis if m == "day" else main.weather_sun_basis
	main.mats.set_weather(m)
	if m != "day":
		var e: Dictionary = ENV_FOG if m == "fog" else ENV_NIGHT
		var s: Dictionary = SUN_FOG if m == "fog" else SUN_NIGHT
		for k in e:
			env.set(k, e[k])
		for k in s:
			sun.set(k, s[k])
	post_mat.set_shader_parameter("tint", POST[m][0])
	post_mat.set_shader_parameter("grain", POST[m][1])
	post_mat.set_shader_parameter("vignette", POST[m][2])
	if wind:
		wind.volume_db = {"day": saved_wind, "fog": -11.0, "night": -17.0}[m]
	var fog := m == "fog"
	ash.visible = fog
	ash.emitting = fog
	post.visible = hangover_active or m != "day"
	lamps.set_on(m == "night")
	windows.set_on(m == "night")
	if m == "night":
		drone.play()
		if not torch_on:
			set_flashlight(true)
			torch_auto = true
	else:
		drone.stop()
		if torch_auto:
			set_flashlight(false)
	mode_changed.emit(m)


## Night on, or back to the look before it (T and the debug switch in the Esc menu).
func toggle_night() -> void:
	set_mode(before_night if mode == "night" else "night")


## Saves main.gd's day values for every key a look changes (read them all before setting any,
## see the fog_mode note above). The blend also moves the depth-fog range and sky contribution.
func _save_day() -> void:
	var env: Environment = main.env
	var sun: DirectionalLight3D = main.sun
	var wind: AudioStreamPlayer = main.get_node_or_null("Wind")
	saved_env.clear()
	saved_sun.clear()
	day_basis = sun.basis
	for d in [ENV_FOG, ENV_NIGHT, BLEND_EXTRA]:
		for k in d:
			if not saved_env.has(k):
				saved_env[k] = env.get(k)
	for d in [SUN_FOG, SUN_NIGHT]:
		for k in d:
			saved_sun[k] = sun.get(k)
	if wind:
		saved_wind = wind.volume_db


const BLEND_EXTRA := {"fog_depth_begin": 0, "fog_depth_end": 0, "ambient_light_sky_contribution": 0}


## Day turns into the fog look over `seconds`: the fog thickens and covers the sky, light and
## colour drain, the street gets wet, ash starts falling, grain and vignette creep in. Ends in exactly
## the state set_mode("fog") gives. Only from day.
func blend_to_fog(seconds: float) -> void:
	if mode != "day" or blend_t >= 0.0:
		return
	var env: Environment = main.env
	var sun: DirectionalLight3D = main.sun
	_save_day()
	blend_from = {"sun": {}, "wind": saved_wind}
	for k in SUN_FOG:
		blend_from["sun"][k] = sun.get(k)
	blend_from["fog_light_color"] = env.fog_light_color
	blend_from["ambient_light_energy"] = env.ambient_light_energy
	blend_from["tonemap_exposure"] = env.tonemap_exposure
	blend_from["ssao_intensity"] = env.ssao_intensity
	# switched now, invisible at the start values: exponential fog as thin as the day haze,
	# empty volumetric fog, retaining the current daylight grade and sky contribution
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0015
	env.ssr_enabled = false
	env.volumetric_fog_enabled = true
	for k in ["volumetric_fog_albedo", "volumetric_fog_emission", "volumetric_fog_ambient_inject",
			"volumetric_fog_anisotropy", "volumetric_fog_length"]:
		env.set(k, ENV_FOG[k])
	env.volumetric_fog_density = 0.0
	env.adjustment_enabled = true
	env.ambient_light_color = ENV_FOG["ambient_light_color"]
	env.ambient_light_sky_contribution = 1.0
	post_mat.set_shader_parameter("tint", Color.WHITE)
	post_mat.set_shader_parameter("grain", 0.0)
	post_mat.set_shader_parameter("vignette", 0.0)
	post.visible = true
	ash.visible = true
	ash.emitting = true
	ash.amount_ratio = 0.0
	blend_len = maxf(seconds, 0.1)
	blend_t = 0.0
	blend_started.emit(blend_len)


func _blend(delta: float) -> void:
	blend_t += delta
	var p := smoothstep(0.0, 1.0, clampf(blend_t / blend_len, 0.0, 1.0))
	var env: Environment = main.env
	var sun: DirectionalLight3D = main.sun
	env.fog_density = 0.0015 * pow(ENV_FOG["fog_density"] / 0.0015, p)        # thickens evenly to the eye
	env.volumetric_fog_density = ENV_FOG["volumetric_fog_density"] * p
	env.fog_sky_affect = p
	env.fog_light_color = (blend_from["fog_light_color"] as Color).lerp(FOG, p)
	env.ambient_light_sky_contribution = 1.0 - p
	env.ambient_light_energy = lerpf(blend_from["ambient_light_energy"], ENV_FOG["ambient_light_energy"], p)
	env.adjustment_brightness = lerpf(saved_env["adjustment_brightness"], ENV_FOG["adjustment_brightness"], p)
	env.adjustment_contrast = lerpf(saved_env["adjustment_contrast"], ENV_FOG["adjustment_contrast"], p)
	env.adjustment_saturation = lerpf(saved_env["adjustment_saturation"], ENV_FOG["adjustment_saturation"], p)
	env.tonemap_exposure = lerpf(blend_from["tonemap_exposure"], ENV_FOG["tonemap_exposure"], p)
	env.ssao_intensity = lerpf(blend_from["ssao_intensity"], ENV_FOG["ssao_intensity"], p)
	sun.basis = day_basis.slerp(main.weather_sun_basis, p)
	for k in SUN_FOG:
		var a = blend_from["sun"][k]
		sun.set(k, a.lerp(SUN_FOG[k], p) if a is Color else lerpf(a, SUN_FOG[k], p))
	main.mats.set_dampness(0.87 * p)
	post_mat.set_shader_parameter("tint", Color.WHITE.lerp(POST["fog"][0], p))
	post_mat.set_shader_parameter("grain", POST["fog"][1] * p)
	post_mat.set_shader_parameter("vignette", POST["fog"][2] * p)
	ash.amount_ratio = p
	var wind: AudioStreamPlayer = main.get_node_or_null("Wind")
	if wind:
		wind.volume_db = lerpf(blend_from["wind"], -11.0, p)
	if blend_t >= blend_len:
		_end_blend()


## Puts the full fog look in place (also when a key cuts the blend short) and announces it.
func _end_blend() -> void:
	blend_t = -1.0
	var env: Environment = main.env
	var sun: DirectionalLight3D = main.sun
	sun.basis = main.weather_sun_basis
	for k in BLEND_EXTRA:                   # not part of the fog look: back to day values
		env.set(k, saved_env[k])
	for k in ENV_FOG:
		env.set(k, ENV_FOG[k])
	for k in SUN_FOG:
		sun.set(k, SUN_FOG[k])
	ash.amount_ratio = 1.0
	mode = "fog"
	main.mats.set_weather("fog")
	post_mat.set_shader_parameter("tint", POST["fog"][0])
	post_mat.set_shader_parameter("grain", POST["fog"][1])
	post_mat.set_shader_parameter("vignette", POST["fog"][2])
	var wind: AudioStreamPlayer = main.get_node_or_null("Wind")
	if wind:
		wind.volume_db = -11.0
	mode_changed.emit("fog")


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_N:
				set_mode("day" if mode == "fog" else "fog")
			KEY_T:
				toggle_night()
			KEY_Q:
				set_flashlight(not torch_on)


func _process(delta: float) -> void:
	if blend_t >= 0.0:
		_blend(delta)
	var cam := get_viewport().get_camera_3d()
	if cam:                              # past FOG_FAR under 1 % of an object shows through the fog
		if mode != "day" and cam.far > FOG_FAR:
			cam.set_meta("day_far", cam.far)
			cam.far = FOG_FAR
		elif mode == "day" and cam.has_meta("day_far"):
			cam.far = cam.get_meta("day_far")
			cam.remove_meta("day_far")
	if cam and ash.visible:
		ash.global_position = cam.global_position + Vector3.UP * 4.0
	if torch_on and is_instance_valid(flashlight):
		# the beam trails the view a little, like a torch held in a hand
		var want := cam.global_basis.get_rotation_quaternion() if cam else torch_q
		torch_q = torch_q.slerp(want, clampf(delta * 11.0, 0.0, 1.0))
		flashlight.global_basis = Basis(torch_q)
		_flicker(delta)


## Makes the flashlight stutter for `seconds` (Mikuś's scream calls this).
func flicker(seconds: float) -> void:
	flicker_left = maxf(flicker_left, seconds)


## Kills the flashlight completely for `seconds` (end of a spider attack).
func blackout(seconds: float) -> void:
	blackout_left = maxf(blackout_left, seconds)


func _flicker(delta: float) -> void:
	var base := 11.5 if mode == "night" else 4.5
	if blackout_left > 0.0:
		blackout_left -= delta
		flashlight.light_energy = 0.0
		return
	if mode == "night":
		flicker_next -= delta
		if flicker_next <= 0.0:
			flicker_left = randf_range(0.2, 0.9)
			flicker_next = randf_range(25.0, 70.0)
	if flicker_left > 0.0:
		flicker_left -= delta
		flashlight.light_energy = base * (0.0 if randf() < 0.4 else randf_range(0.15, 1.0))
		if flicker_left <= 0.0:
			flashlight.light_energy = base
	else:
		flashlight.light_energy = base


func set_flashlight(v: bool) -> void:
	torch_auto = false
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if flashlight == null or not is_instance_valid(flashlight):
		flashlight = SpotLight3D.new()
		flashlight.name = "Flashlight"
		flashlight.position = Vector3(0.18, -0.2, 0.05)          # held at the chest, a little to the right
		flashlight.light_color = Color(1.0, 0.92, 0.78)
		flashlight.light_energy = 4.5
		flashlight.spot_range = 28.0
		flashlight.spot_angle = 26.0
		flashlight.spot_angle_attenuation = 0.95
		flashlight.spot_attenuation = 1.05
		flashlight.light_projector = _torch_pattern()
		flashlight.shadow_enabled = true
		flashlight.shadow_blur = 1.4
		flashlight.light_volumetric_fog_energy = 2.2
		flashlight.visible = false
		cam.add_child(flashlight)
	torch_on = v
	torch_q = cam.global_basis.get_rotation_quaternion()
	flashlight.visible = v


## Bright hot spot, a darker band, a faint outer ring: the uneven beam of a cheap reflector.
func _torch_pattern() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.18, 0.3, 0.42, 0.5, 0.62, 0.8, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1), Color(0.95, 0.95, 0.95), Color(0.5, 0.5, 0.5),
		Color(0.62, 0.62, 0.62), Color(0.42, 0.42, 0.42), Color(0.2, 0.2, 0.2), Color(0.07, 0.07, 0.07), Color(0, 0, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 256
	t.height = 256
	return t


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


func set_hangover(effect: Vector3) -> void:
	hangover_active = effect.x > 0.0
	post_mat.set_shader_parameter("hangover", effect)
	post.visible = hangover_active or mode != "day" or blend_t >= 0.0


func _make_post() -> void:
	post = CanvasLayer.new()
	post.name = "FilmLook"
	post.layer = 5                        # above the HUD, below the dialogue window (10)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_mat = ShaderMaterial.new()
	post_mat.shader = preload("res://atmosphere/post.gdshader")
	rect.material = post_mat
	post.add_child(rect)
	post.visible = false
	add_child(post)
