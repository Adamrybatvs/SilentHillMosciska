extends Node3D
## Boundary traced around the playable area. X/Z coordinates are shared with the world map.
const EDGE := [
	Vector2(-276.45, -120.21),
	Vector2(-231.25, -140.97),
	Vector2(-198.27, -161.74),
	Vector2(-176.28, -160.52),
	Vector2(-159.17, -122.65),
	Vector2(-145.74, -60.35),
	Vector2(-91.99, -65.23),
	Vector2(-17.47, -54.24),
	Vector2(142.56, -53.02),
	Vector2(145.00, -92.11),
	Vector2(162.11, -121.43),
	Vector2(204.86, -126.31),
	Vector2(257.39, -121.43),
	Vector2(281.82, -154.41),
	Vector2(328.24, -156.85),
	Vector2(331.91, -242.37),
	Vector2(325.80, -329.10),
	Vector2(325.80, -388.96),
	Vector2(336.79, -417.05),
	Vector2(357.56, -428.05),
	Vector2(377.11, -423.16),
	Vector2(386.88, -407.28),
	Vector2(386.88, -380.41),
	Vector2(379.55, -335.21),
	Vector2(507.82, -335.21),
	Vector2(524.92, -324.21),
	Vector2(533.47, -241.14),
	Vector2(578.67, -239.92),
	Vector2(639.75, -259.47),
	Vector2(682.51, -272.90),
	Vector2(711.83, -269.24),
	Vector2(765.58, -294.89),
	Vector2(816.88, -315.66),
	Vector2(902.39, -341.31),
	Vector2(1000.12, -358.42),
	Vector2(1097.85, -370.63),
	Vector2(1195.58, -376.74),
	Vector2(1458.22, -377.96),
	Vector2(1488.76, -384.07),
	Vector2(1922.43, -385.29),
	Vector2(1918.76, -279.01),
	Vector2(1922.43, -187.39),
	Vector2(1943.20, -83.56),
	Vector2(1973.74, 14.17),
	Vector2(1952.97, 89.91),
	Vector2(1949.30, 148.55),
	Vector2(1898.00, 153.43),
	Vector2(1415.47, 153.43),
	Vector2(1085.63, 136.33),
	Vector2(939.04, 144.88),
	Vector2(670.29, 160.76),
	Vector2(389.32, 164.43),
	Vector2(334.35, 153.43),
	Vector2(325.80, 93.57),
	Vector2(325.80, 42.27),
	Vector2(300.15, 32.49),
	Vector2(242.73, 50.82),
	Vector2(145.00, 72.81),
	Vector2(-89.54, 74.03),
	Vector2(-139.63, 89.91),
	Vector2(-194.60, 97.24),
	Vector2(-221.48, 52.04),
	Vector2(-258.12, 14.17),
	Vector2(-280.11, -31.03),
	Vector2(-281.33, -81.11)
]

func _ready() -> void:
	add_to_group("dlc_fog_barrier")
	var body := StaticBody3D.new()
	body.name = "Bariera mgły | kolizja"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var mist := FogMaterial.new()
	mist.albedo = Color(0.58, 0.63, 0.66)
	mist.density = 0.85
	mist.height_falloff = 0.035
	mist.edge_fade = 0.48
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform vec3 tint : source_color = vec3(0.58, 0.63, 0.66);
uniform float strength = 1.0;
uniform float length_m = 100.0;
varying vec3 world_pos;
float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise21(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0)), f.x), f.y);
}
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float h = 1.0 - UV.y;
	vec2 p = vec2(world_pos.x + world_pos.z * 0.73, world_pos.y) * 0.10;
	p += vec2(TIME * 0.025, 0.0);
	float clouds = noise21(p) * 0.62 + noise21(p * 2.13 + 8.0) * 0.26
		+ noise21(p * 4.31 - 5.0) * 0.12;
	float fade = smoothstep(0.0, 0.035, h) * (1.0 - smoothstep(0.72, 1.0, h + (clouds - 0.5) * 0.12));
	ALBEDO = tint * (0.72 + 0.42 * clouds);
	ALPHA = strength * fade;
}
"""
	for i in EDGE.size():
		var a: Vector2 = EDGE[i]
		var b: Vector2 = EDGE[(i + 1) % EDGE.size()]
		var delta := b - a
		var length := delta.length()
		if length < 0.1:
			continue
		var mid := (a + b) * 0.5
		var yaw := -atan2(delta.y, delta.x)
		var shape := BoxShape3D.new()
		shape.size = Vector3(length + 1.8, 100.0, 2.4)
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = Vector3(mid.x, 35.0, mid.y)
		collider.rotation.y = yaw
		body.add_child(collider)
		var volume := FogVolume.new()
		volume.name = "Mgła bariery %02d" % i
		volume.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		volume.size = Vector3(length + 5.0, 38.0, 8.0)
		volume.position = Vector3(mid.x, 14.0, mid.y)
		volume.rotation.y = yaw
		volume.material = mist
		add_child(volume)
		var normal := Vector2(-delta.y, delta.x).normalized()
		for layer_index in 2:
			var offset := -1.4 if layer_index == 0 else 1.4
			var at := mid + normal * offset
			var quad := QuadMesh.new()
			quad.size = Vector2(length + 4.0, 34.0 if layer_index == 0 else 40.0)
			var material := ShaderMaterial.new()
			material.shader = shader
			material.set_shader_parameter("length_m", length + 4.0)
			material.set_shader_parameter("strength", 1.0 if layer_index == 0 else 0.88)
			var curtain := MeshInstance3D.new()
			curtain.name = "Ściana mgły %02d_%d" % [i, layer_index]
			curtain.mesh = quad
			curtain.position = Vector3(at.x, 13.0, at.y)
			curtain.rotation.y = yaw
			curtain.layers = 1 << 19
			curtain.material_override = material
			curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(curtain)


# Flying bypasses CharacterBody collisions, so sweep the horizontal movement against the same wall.
func constrain_flight(from: Vector3, to: Vector3) -> Vector3:
	var start := Vector2(from.x, from.z)
	var goal := Vector2(to.x, to.z)
	for iteration in 3:
		var movement := goal - start
		if movement.length_squared() < 0.000001:
			break
		var best_t := 1.0
		var hit_normal := Vector2.ZERO
		for i in EDGE.size():
			var a: Vector2 = EDGE[i]
			var b: Vector2 = EDGE[(i + 1) % EDGE.size()]
			var tangent := (b - a).normalized()
			var normal := Vector2(-tangent.y, tangent.x)
			var distance := (start - a).dot(normal)
			if distance < 0.0:
				normal = -normal
				distance = -distance
			var approach := movement.dot(normal)
			if approach >= 0.0:
				continue
			var t := (1.55 - distance) / approach
			if t < 0.0 or t > best_t:
				continue
			var along := (start + movement * t - a).dot(tangent)
			if along < -1.0 or along > a.distance_to(b) + 1.0:
				continue
			best_t = t
			hit_normal = normal
		if hit_normal == Vector2.ZERO:
			break
		start += movement * maxf(0.0, best_t - 0.001)
		var rest := goal - start
		goal = start + rest - hit_normal * minf(rest.dot(hit_normal), 0.0)
	return Vector3(goal.x, to.y, goal.y)


var _player: Node3D
var _previous := Vector3.ZERO
var _has_previous := false


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_player):
		var ancestor := get_parent()
		while ancestor != null and _player == null:
			_player = ancestor.get_node_or_null("Player") as Node3D
			ancestor = ancestor.get_parent()
	if _player == null:
		return
	var current := _player.global_position
	# The flight mode moves directly, so apply the same wall to each flight step.
	if _has_previous and _player.get("flying") == true and _previous.distance_to(current) < 3.0:
		var constrained := constrain_flight(_previous, current)
		if constrained.distance_squared_to(current) > 0.000001:
			_player.global_position = constrained
			current = constrained
	_previous = current
	_has_previous = true

