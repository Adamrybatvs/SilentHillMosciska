@tool
extends Node3D

## Parametry dnia zapisuje scena. Pogoda zmienia wyłącznie ich kopie w grze.
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial


var preview: Node3D

## Wyświetla zabudowę w edytorze 3D. Wyłącz, aby zwolnić pamięć podczas edycji.
@export var podglad_moscisk := true:
	set(value):
		podglad_moscisk = value
		if Engine.is_editor_hint() and is_node_ready():
			_update_preview.call_deferred()


@export_group("Słońce")
@export_range(0, 10, 0.05) var moc_slonca := 3.55:
	set(value):
		moc_slonca = value
		_refresh()
@export_color_no_alpha var kolor_slonca := Color(1.0, 0.932, 0.82):
	set(value):
		kolor_slonca = value
		_refresh()
@export_range(1, 89, 0.01, "degrees") var wysokosc_slonca := 33.670876:
	set(value):
		wysokosc_slonca = value
		_refresh()
@export_range(-180, 180, 0.01, "degrees") var azymut := 46.101614:
	set(value):
		azymut = value
		_refresh()
@export_range(0, 5, 0.01) var miekkosc_cieni := 0.72:
	set(value):
		miekkosc_cieni = value
		_refresh()

@export_group("Światło i obraz")
@export_range(0, 2, 0.01) var jasnosc_cieni := 0.62:
	set(value):
		jasnosc_cieni = value
		_refresh()
@export_range(0.1, 4, 0.01) var ekspozycja := 1.16:
	set(value):
		ekspozycja = value
		_refresh()
@export_range(0.5, 1.5, 0.005) var kontrast := 1.055:
	set(value):
		kontrast = value
		_refresh()
@export_range(0, 2, 0.005) var nasycenie := 1.075:
	set(value):
		nasycenie = value
		_refresh()

@export_group("Niebo i chmury")
@export_range(0, 100, 1, "suffix:%") var zachmurzenie := 68.0:
	set(value):
		zachmurzenie = value
		_refresh()
@export_range(0.25, 4, 0.01) var rozmiar_chmur := 1.0:
	set(value):
		rozmiar_chmur = value
		_refresh()
@export_range(0, 5, 0.01) var predkosc_chmur := 1.0:
	set(value):
		predkosc_chmur = value
		_refresh()
@export_color_no_alpha var kolor_nieba := Color(0.22, 0.43, 0.69):
	set(value):
		kolor_nieba = value
		_refresh()
@export_color_no_alpha var kolor_horyzontu := Color(0.74, 0.81, 0.9):
	set(value):
		kolor_horyzontu = value
		_refresh()


func _ready() -> void:
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = preload("res://shaders/cloudy_sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.adjustment_enabled = true
	env.ssao_enabled = true
	env.ssao_radius = 0.85
	env.ssao_intensity = 1.85
	env.ssao_sharpness = 0.98
	# Bounced light: walls lit by the sunny ground, dark porches and gate mouths.
	env.sdfgi_enabled = true
	env.sdfgi_use_occlusion = false       # it drew a black strip along the kerb
	env.sdfgi_cascades = 5
	env.sdfgi_min_cell_size = 0.2
	env.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT
	env.sdfgi_bounce_feedback = 0.45
	env.sdfgi_energy = 1.0
	env.sdfgi_probe_bias = 3.0               # the 12 cm kerb face samples probes above the road, not under it
	env.ssil_enabled = true
	env.ssil_radius = 3.5
	env.ssil_intensity = 0.85
	env.ssr_enabled = true
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.2
	env.glow_enabled = true
	env.glow_intensity = 0.18
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.25
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 95.0
	env.fog_depth_end = 520.0
	env.fog_light_color = Color(0.75, 0.82, 0.91)
	env.fog_density = 0.45
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 120.0
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_split_1 = 0.07
	sun.directional_shadow_split_2 = 0.18
	sun.directional_shadow_split_3 = 0.45
	_refresh()
	add_child(world, false, Node.INTERNAL_MODE_BACK)
	add_child(sun, false, Node.INTERNAL_MODE_BACK)
	if Engine.is_editor_hint():
		_update_preview.call_deferred()


func _update_preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if not podglad_moscisk:
		if is_instance_valid(preview):
			preview.queue_free()
			preview = null
		return
	if is_instance_valid(preview):
		return
	# No owner: the imported meshes stay out of main.tscn when saving.
	preview = StreetMaterials.new().create_street()
	preview.name = "PodgladMoscisk"
	add_child(preview, false, Node.INTERNAL_MODE_BACK)
	print_verbose("Mościska preview: ", preview.find_children("*", "MeshInstance3D", true, false).size(), " meshes")


func _refresh() -> void:
	if not is_instance_valid(sun):
		return
	var angle := deg_to_rad(azymut)
	var elevation := deg_to_rad(wysokosc_slonca)
	var direction := Vector3(sin(angle) * cos(elevation), -sin(elevation), -cos(angle) * cos(elevation))
	sun.basis = Basis.looking_at(direction, Vector3.UP)
	sun.light_energy = moc_slonca
	sun.light_color = kolor_slonca
	sun.light_angular_distance = miekkosc_cieni
	env.ambient_light_energy = jasnosc_cieni
	env.tonemap_exposure = ekspozycja
	env.adjustment_contrast = kontrast
	env.adjustment_saturation = nasycenie
	sky_mat.set_shader_parameter("coverage", zachmurzenie / 100.0)
	sky_mat.set_shader_parameter("cloud_scale", 1.24 / rozmiar_chmur)
	sky_mat.set_shader_parameter("wind", Vector2(0.006, 0.0025) * predkosc_chmur)
	sky_mat.set_shader_parameter("zenith_color", kolor_nieba)
	sky_mat.set_shader_parameter("horizon_color", kolor_horyzontu)

