## Local Y follows the surface under the spider, including walls and ceilings.
extends MultiMeshInstance3D

const COUNT := 56
const LIFE := 5.8
var age := 0.0
var drops: Array[Vector3] = []
var sizes: Array[float] = []


func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.19
	mat.emission_enabled = true
	mat.emission = Color(0.23, 0.96, 0.015)
	mat.emission_energy_multiplier = 0.58
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
	var bead := SphereMesh.new()
	bead.radius = 1.0
	bead.height = 2.0
	bead.radial_segments = 10
	bead.rings = 5
	bead.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = bead
	multimesh.instance_count = COUNT
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rng := RandomNumberGenerator.new()
	for i in COUNT:
		var angle := rng.randf_range(0, TAU)
		var speed := rng.randf_range(0.8, 3.8)
		var lift := rng.randf_range(0.85, 4.6)
		var radius := rng.randf_range(0.014, 0.046)
		if i < 10: # overlapping lobes form an irregular puddle
			speed = rng.randf_range(0.6, 2.45)
			lift = 0.0
			radius = rng.randf_range(0.13, 0.23)
		drops.append(Vector3(cos(angle)*speed, lift, sin(angle)*speed))
		sizes.append(radius)
		multimesh.set_instance_color(i, Color(0.13, 0.52, 0.012).lerp(Color(0.63, 1, 0.04), rng.randf()))
	_process(0.0)


func _process(dt: float) -> void:
	age += dt
	if age >= LIFE:
		queue_free()
		return
	if age > 0.85 and age - dt > 0.85 and age < LIFE - 1.0:
		return
	for i in COUNT:
		var v := drops[i]
		var r := sizes[i]
		var flight := (v.y + sqrt(v.y*v.y + 3.84)) / 12.0
		var t := minf(age, flight)
		var pos := v*t + Vector3.UP*(0.16 - 6.0*t*t)
		var axes := Basis.IDENTITY
		if age < flight and i >= 10:
			axes = Basis.looking_at(v - Vector3.UP*12.0*t, Vector3.UP)
			axes = axes.scaled_local(Vector3(r, r, r*2.7))
		else:
			var spread := smoothstep(0, 0.13, age) if i < 10 else 1.0
			pos = Vector3(v.x, 0, v.z) * t * spread
			pos.y = -0.015 + 0.0003*i
			var width := r * (0.1 + spread) * (1.0 - smoothstep(LIFE-1.0, LIFE, age))
			axes = Basis(Vector3.UP, atan2(v.x,v.z)).scaled_local(Vector3(width, width*0.16, width*1.65))
		multimesh.set_instance_transform(i, Transform3D(axes, pos))

