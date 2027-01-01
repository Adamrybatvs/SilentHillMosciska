## Shared footprint for movement and the weather-independent bank of mist.
extends MeshInstance3D

# Godot X/Z, in order around house 21, gardens, playground and farm lane.
const EDGE := [
	Vector2(-218.4, -83), Vector2(-156.4, -83), Vector2(-97, -54), Vector2(-85, -32),
	Vector2(148.5, -32), Vector2(164.5, -76), Vector2(210.5, -76), Vector2(222.5, -118),
	Vector2(292.5, -118), Vector2(800, -118), Vector2(800, -435), Vector2(292.5, -435),
	Vector2(292.5, -118), Vector2(292.5, 112), Vector2(172.5, 112), Vector2(148.5, 56),
	Vector2(-84, 56), Vector2(-106, 69),
	Vector2(-191.4, 69), Vector2(-218.4, 37)
]

var environment: Environment
var veil := ShaderMaterial.new()


static func nearest_edge(p: Vector2) -> Vector2:
	var nearest := Vector2.ZERO
	var distance := INF
	for i in EDGE.size():
		var q := Geometry2D.get_closest_point_to_segment(p, EDGE[i - 1], EDGE[i])
		if q.distance_squared_to(p) < distance:
			distance = q.distance_squared_to(p)
			nearest = q
	return nearest


static func confine(pos: Vector3) -> Vector3:
	# Let the player travel beyond the old road boundary into the expanded forest.
	return pos


func _ready() -> void:
	environment = get_parent().env
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	mesh = quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 1000
	ignore_occlusion_culling = true
	veil.shader = preload("res://atmosphere/perimeter.gdshader")
	veil.render_priority = 110
	veil.set_shader_parameter("edge", PackedVector2Array(EDGE))
	var noise := FastNoiseLite.new()
	noise.frequency = 0.024
	noise.fractal_octaves = 4
	var texture := NoiseTexture2D.new()
	texture.seamless = true
	texture.noise = noise
	veil.set_shader_parameter("wisps", texture)
	material_override = veil
	_process(0)


func _process(_delta: float) -> void:
	# Follow the gradual story transition as well as manual weather changes.
	veil.set_shader_parameter("mist_color", environment.fog_light_color)
