## A grave candle put down at night. For LIFE seconds no spider steps into its light and none attacks
## whoever stands in it (characters/spider/spiders.gd asks `lit`); they come to the edge and stare. In the last
## seconds it gutters, so that he can see it coming.
extends Node3D

const LIFE := 60.0
const CIRCLE := 4.5                                   # metres
const GUTTER := 10.0
const Things = preload("res://story/items.gd")

var left := LIFE
var t := 0.0
var light := OmniLight3D.new()
var flame := MeshInstance3D.new()


func _ready() -> void:
	add_to_group("candles")
	var body := Things.model("znicz")
	body.position.y = 0.075
	add_child(body)
	var drop := SphereMesh.new()
	drop.radius = 0.012
	drop.height = 0.05
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(5.0, 2.2, 0.7)
	drop.material = glow
	flame.mesh = drop
	flame.position.y = 0.075
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flame)
	light.light_color = Color("ff5520")
	light.omni_range = CIRCLE * 1.3
	light.omni_attenuation = 0.55
	light.light_volumetric_fog_energy = 1.6
	light.position.y = 0.55                           # above the lid, so that the ground is lit evenly
	add_child(light)


func burning() -> bool:
	return left > 0.0


func covers(p: Vector3) -> bool:
	var to := p - global_position
	return burning() and Vector2(to.x, to.z).length() < CIRCLE and absf(to.y) < 3.0


func _process(dt: float) -> void:
	left -= dt
	t += dt
	if left <= 0.0:
		light.visible = false
		flame.visible = false
		if left < -30.0:
			queue_free()
		return
	var weak := smoothstep(0.0, GUTTER, left)
	var flicker := 0.88 + 0.08 * sin(t * 11.0) + 0.05 * sin(t * 23.0 + 1.3)
	if left < GUTTER:
		flicker *= 0.55 + 0.45 * absf(sin(t * 6.1) * sin(t * 2.3 + 0.7))
	light.light_energy = 7.0 * flicker * lerpf(0.35, 1.0, weak)
	flame.scale = Vector3.ONE * flicker * lerpf(0.4, 1.0, weak)
