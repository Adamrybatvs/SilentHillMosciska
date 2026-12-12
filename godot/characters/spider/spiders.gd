## Five spiders with human heads hidden along the street, night only (fog_town.gd mode "night").
## Their places are drawn anew at every start (and after GAME OVER): rays are fired from random open
## points of the street (sky above them, ground under them) up at walls, roofs and ceilings. A hit is
## a candidate when it is 2-7 m above the ground the ray came from, the surface is not flat-up, it
## carries a 1.2 m patch (four side rays find the same plane) and there is room in front of it.
## Cars are skipped. Five candidates at least MIN_GAP apart and not near the player's start are kept.
## If too few are found, the hand-picked SPOTS fill the rest (re-cast against their surfaces).
## Heads point down the surface (on a ceiling: towards where the ray came from).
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

const COUNT := 5
const AREA := Rect2(-95.0, -6.0, 300.0, 38.0)   # Godot x, z of the sampled street area
const TRIES := 3000
const MIN_GAP := 30.0
const START_CLEAR := 20.0                         # metres kept free round the player's start
const SKIP := ["auto", "kombi", "car"]
# fallback: name, point on the surface (Godot world), surface normal, which way the head points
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
	for i in COUNT:
		var spider: Node3D = preload("res://characters/spider/spider.gd").new()
		spider.name = "Spider%d" % i
		add_child(spider)
		spider.atmo = atmo
		spiders.append(spider)
	scatter()
	atmo.mode_changed.connect(_on_mode)
	_on_mode(atmo.mode)


## Draws new places for all spiders and puts them there (they stay hidden until set_active).
func scatter() -> void:
	var spots := _random_spots()
	for i in spiders.size():
		var sp: Array = spots[i]
		spiders[i].setup(sp[0], sp[1], sp[2])
		print("Spider%d at %s (%s)" % [i, (sp[0] as Vector3).snapped(Vector3.ONE * 0.1), sp[3]])


func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))


## [[position, normal, head direction, label], ...] for every spider.
func _random_spots() -> Array:
	var space := get_world_3d().direct_space_state
	var start: Vector3 = main.player.global_position if main.get("player") else Vector3(0, 0, 9)
	var found: Array = []
	for k in TRIES:
		if found.size() >= COUNT * 6:
			break
		var x := randf_range(AREA.position.x, AREA.end.x)
		var z := randf_range(AREA.position.y, AREA.end.y)
		var down := _ray(space, Vector3(x, 40.0, z), Vector3(x, -10.0, z))
		if down.is_empty() or down.normal.y < 0.85 or down.position.y > 2.0:
			continue                                   # under a roof, in a tree, or not ground
		var ground: Vector3 = down.position
		var eye := ground + Vector3(0, 1.7, 0)
		var dir := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		dir = (dir * cos(deg_to_rad(randf_range(5.0, 50.0))) + Vector3.UP * sin(deg_to_rad(randf_range(5.0, 50.0)))).normalized()
		if randf() < 0.1:
			dir = Vector3.UP                           # now and then straight up: ceilings, eaves
		var hit := _ray(space, eye, eye + dir * randf_range(8.0, 25.0))
		if hit.is_empty():
			continue
		var p: Vector3 = hit.position
		var n: Vector3 = hit.normal
		var hy := p.y - ground.y
		if hy < 2.0 or hy > 7.0 or n.y > 0.92 or p.distance_to(eye) < 3.0:
			continue
		if Vector2(p.x - start.x, p.z - start.z).length() < START_CLEAR:
			continue
		var owner_name := String(hit.collider.get_parent().name).to_lower() if hit.collider else ""
		if SKIP.any(func(w): return w in owner_name):
			continue
		if not _fits(space, p, n):
			continue
		var head := Vector3.DOWN
		if n.y < -0.5:
			head = Vector3(eye.x - p.x, 0, eye.z - p.z)
		var far_enough := true
		for f in found:
			far_enough = far_enough and (f[0] as Vector3).distance_to(p) >= MIN_GAP
		if far_enough:
			found.append([p, n, head, "losowe"])
	found.shuffle()
	var out: Array = found.slice(0, COUNT)
	if out.size() < COUNT:
		push_warning("Only %d random spider spots found, filling from the hand-picked ones" % out.size())
		var spare := SPOTS.duplicate()
		spare.shuffle()
		for s in spare:
			if out.size() >= COUNT:
				break
			var n: Vector3 = (s[2] as Vector3).normalized()
			var hit := _ray(space, s[1] + n * 0.5, s[1] - n * 0.5)
			if not hit.is_empty():
				out.append([hit.position, hit.normal, s[3], s[0]])
	return out


## True when the surface round `p` is a flat patch at least 1.2 m across with 1 m of room in front.
func _fits(space: PhysicsDirectSpaceState3D, p: Vector3, n: Vector3) -> bool:
	if not _ray(space, p + n * 0.05, p + n * 1.0).is_empty():
		return false
	var t1 := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var t2 := n.cross(t1).normalized()
	for o in [t1, -t1, t2, -t2]:
		var a: Vector3 = p + o * 0.6 + n * 0.3
		var h := _ray(space, a, a - n * 0.6)
		if h.is_empty() or (h.normal as Vector3).dot(n) < 0.9 or absf((h.position - p).dot(n)) > 0.12:
			return false
	return true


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
	scatter()
	for s in spiders:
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
