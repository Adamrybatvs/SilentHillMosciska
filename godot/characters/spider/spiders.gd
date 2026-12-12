## Five spiders with human heads hidden along the street, night only (fog_town.gd mode "night").
## Spots were found by casting rays from the street at the models (probe run 2026-12-12); at start
## each one is re-cast against the surface along its normal, so a small change in the Blender scene
## still leaves the spider on the surface. A spot whose surface is gone is skipped with a warning.
## Heads point down the surface (on the ceiling: towards the road).
## Also owns what the attacks share: only one spider may attack at a time (claim_attack), the red
## pulsing screen while one clings to the face (hit), the bite and the heartbeat afterwards.
extends Node3D

const FX_SHADER := """
shader_type canvas_item;
uniform float amount = 0.0;
void fragment() {
	float edge = smoothstep(0.15, 0.75, length(UV - 0.5));
	COLOR = vec4(0.32, 0.0, 0.0, amount * (0.3 + 0.7 * edge));
}
"""

# name, point on the surface (Godot world), surface normal, which way the head points
const SPOTS := [
	["zachodni szereg, piętro", Vector3(-81.79, 4.36, 0.70), Vector3(0, 0, 1), Vector3.DOWN],
	["szary segment naprzeciwko", Vector3(-40.0, 2.5, 26.9), Vector3(0, 0, -1), Vector3.DOWN],
	["belki pod okapem za nr 14", Vector3(50.0, 2.5, 21.24), Vector3(-0.91, 0, -0.42), Vector3.DOWN],
	["dach kamiennego domu", Vector3(101.71, 3.92, 1.58), Vector3(0, 0.71, 0.71), Vector3.DOWN],
	["sufit wiaty", Vector3(161.0, 4.02, 22.3), Vector3(0, -1, 0), Vector3(0, 0, -1)],
]

var main: Node
var atmo: Node
var spiders: Array = []
var attacker: Node = null
var fx: ColorRect
var fx_amount := 0.0
var fx_target := 0.0
var bite_player: AudioStreamPlayer
var heart: AudioStreamPlayer


func _ready() -> void:
	main = get_parent()
	if not main.is_node_ready():
		await main.ready
	await get_tree().physics_frame                # the street's collision must exist for the re-cast
	atmo = main.get_node("Atmosphere")
	_make_fx()
	var space := get_world_3d().direct_space_state
	for s in SPOTS:
		var p: Vector3 = s[1]
		var n: Vector3 = (s[2] as Vector3).normalized()
		var q := PhysicsRayQueryParameters3D.create(p + n * 0.5, p - n * 0.5, 1)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			push_warning("Spider spot '%s' has no surface any more, skipped" % s[0])
			continue
		var spider: Node3D = preload("res://characters/spider/spider.gd").new()
		spider.name = "Spider%d" % spiders.size()
		add_child(spider)
		spider.atmo = atmo
		spider.setup(hit.position, hit.normal, s[3])
		spiders.append(spider)
	atmo.mode_changed.connect(_on_mode)
	_on_mode(atmo.mode)


func _make_fx() -> void:
	var layer := CanvasLayer.new()
	layer.name = "AttackFX"
	layer.layer = 6                          # over the film look (5), under the dialogue (10)
	fx = ColorRect.new()
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = FX_SHADER
	m.shader = sh
	fx.material = m
	fx.visible = false
	layer.add_child(fx)
	add_child(layer)
	bite_player = AudioStreamPlayer.new()
	bite_player.stream = preload("res://audio/spider_bite.wav")
	bite_player.volume_db = 2.0
	add_child(bite_player)
	heart = AudioStreamPlayer.new()
	heart.stream = preload("res://audio/heartbeat.wav")
	heart.volume_db = -2.0
	add_child(heart)


func claim_attack(s: Node) -> bool:
	if attacker != null and attacker != s:
		return false
	attacker = s
	return true


func release_attack(s: Node, hit_player: bool) -> void:
	if attacker == s:
		attacker = null
	fx_target = 0.0
	if not hit_player:
		return
	var sanity := main.get_node_or_null("Sanity")
	if sanity and sanity.hurt(sanity.ATTACK_COST):
		return                                 # game over: the sanity screen takes it from here
	heart.play()


## Every spider back on its spot (a restart after game over).
func reset_all() -> void:
	attacker = null
	fx_target = 0.0
	fx_amount = 0.0
	for s in spiders:
		s.set_active(false)
		s.set_active(atmo.mode == "night")


func hit(amount: float) -> void:
	fx_target = amount


func bite() -> void:
	bite_player.play()


func _process(delta: float) -> void:
	if fx == null:
		return
	fx_amount = move_toward(fx_amount, fx_target, delta * (6.0 if fx_target > fx_amount else 0.7))
	fx.visible = fx_amount > 0.01
	(fx.material as ShaderMaterial).set_shader_parameter("amount", fx_amount)


func _on_mode(m: String) -> void:
	for s in spiders:
		s.set_active(m == "night")
