## Ten spiders with human heads hidden round the village, night only (fog_town.gd mode "night").
## Their places are drawn anew at every start (and after GAME OVER) from four kinds of hiding place,
## found by rays from random open points of the map:
##   high    - walls and roofs 2-7 m up (the easy ones to spot)
##   low     - walls, fences and sheds 0.4-2 m up, at the height of the player's legs
##   ground  - on the ground pressed against the foot of a wall, fence, car or shed, facing out
##   ceiling - under porch roofs, eaves and shelters, upside down, over an open-sided space
## Every place needs a flat patch the spider fits on (four side rays find the same plane) and room in
## front of it; cars are never sat on. QUOTA says how many of each kind; places are at least MIN_GAP
## apart and START_CLEAR from where the player starts. Short of a kind, the others fill in; short of
## all, the hand-picked SPOTS do (re-cast against their surfaces).
## Also owns what the attacks share: only one spider may attack at a time (claim_attack), the red
## pulsing screen while one clings to the face (hit), the bite and the heartbeat afterwards.
extends Node3D

const FX_SHADER := """
shader_type canvas_item;
uniform float amount = 0.0;
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.35, 1.0);
	float edge = smoothstep(0.17, 0.68, length(p));
	vec3 tint = mix(vec3(0.34, 0.006, 0.0), vec3(0.045, 0.0, 0.0), edge);
	COLOR = vec4(tint, amount * (0.12 + 0.88 * edge));
}
"""

const QUOTA := {"high": 3, "low": 2, "ground": 3, "ceiling": 2}
const COUNT := 10
const AREA := Rect2(-95.0, -8.0, 305.0, 50.0)   # Godot x, z of the sampled area
const TRIES := 9000
const MIN_GAP := 16.0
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
	for i in mini(spiders.size(), spots.size()):
		var sp: Array = spots[i]
		spiders[i].setup(sp[0], sp[1], sp[2])
		spiders[i].set_meta("kind", sp[3])
		print("Spider%d at %s (%s)" % [i, (sp[0] as Vector3).snapped(Vector3.ONE * 0.1), sp[3]])


func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))


## [[position, normal, head direction, kind], ...] for every spider.
func _random_spots() -> Array:
	var space := get_world_3d().direct_space_state
	var start: Vector3 = main.player.global_position if main.get("player") else Vector3(0, 0, 9)
	var pools := {}
	for kind in QUOTA:
		pools[kind] = []
	for k in TRIES:
		var full := true
		for kind in QUOTA:
			full = full and pools[kind].size() >= QUOTA[kind] * 5
		if full:
			break
		var x := randf_range(AREA.position.x, AREA.end.x)
		var z := randf_range(AREA.position.y, AREA.end.y)
		if Vector2(x - start.x, z - start.z).length() < START_CLEAR:
			continue
		var down := _ray(space, Vector3(x, 40.0, z), Vector3(x, -10.0, z))
		if down.is_empty():
			continue
		if down.normal.y > 0.85 and down.position.y < 2.0:          # open ground, sky above
			var g: Vector3 = down.position
			for c in [_high(space, g), _low(space, g), _ground(space, g)]:
				if not c.is_empty():
					pools[c[3]].append(c)
		elif down.position.y > 2.0:                                 # under some roof
			var c := _ceiling(space, down.position)
			if not c.is_empty():
				pools["ceiling"].append(c)
	var out: Array = []
	for kind in QUOTA:                                             # each kind its share first
		pools[kind].shuffle()
		_take(out, pools[kind], QUOTA[kind])
	var rest: Array = []
	for kind in QUOTA:
		rest.append_array(pools[kind])
	rest.shuffle()
	_take(out, rest, COUNT - out.size())
	if out.size() < COUNT:
		push_warning("Only %d random spider spots found, filling from the hand-picked ones" % out.size())
		var spare := SPOTS.duplicate()
		spare.shuffle()
		for sp in spare:
			if out.size() >= COUNT:
				break
			var n: Vector3 = (sp[2] as Vector3).normalized()
			var hit := _ray(space, sp[1] + n * 0.5, sp[1] - n * 0.5)
			if not hit.is_empty():
				out.append([hit.position, hit.normal, sp[3], sp[0]])
	return out


## Moves up to `n` candidates from `pool` to `out`, keeping MIN_GAP to everything already in `out`.
func _take(out: Array, pool: Array, n: int) -> void:
	var taken := 0
	for c in pool:
		if taken >= n:
			return
		var ok := true
		for o in out:
			ok = ok and (o[0] as Vector3).distance_to(c[0]) >= MIN_GAP
		if ok:
			out.append(c)
			taken += 1


func _sits_on_car(hit: Dictionary) -> bool:
	var owner_name := String(hit.collider.get_parent().name).to_lower() if hit.collider else ""
	return SKIP.any(func(w): return w in owner_name)


## A wall or roof 2-7 m up, seen from standing height at `g`.
func _high(space: PhysicsDirectSpaceState3D, g: Vector3) -> Array:
	var eye := g + Vector3(0, 1.7, 0)
	var pitch := deg_to_rad(randf_range(5.0, 50.0))
	var dir := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * cos(pitch) + Vector3.UP * sin(pitch)
	var hit := _ray(space, eye, eye + dir * randf_range(8.0, 25.0))
	if hit.is_empty() or _sits_on_car(hit):
		return []
	var p: Vector3 = hit.position
	var n: Vector3 = hit.normal
	var hy := p.y - g.y
	if hy < 2.0 or hy > 7.0 or n.y > 0.92 or p.distance_to(eye) < 3.0 or not _fits(space, p, n):
		return []
	return [p, n, Vector3.DOWN, "high"]


## A wall, fence or shed side at leg height (0.4-2 m), found by a level ray from `g`.
func _low(space: PhysicsDirectSpaceState3D, g: Vector3) -> Array:
	var eye := g + Vector3(0, randf_range(0.6, 1.6), 0)
	var dir := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	var hit := _ray(space, eye, eye + dir * randf_range(3.0, 15.0))
	if hit.is_empty() or _sits_on_car(hit):
		return []
	var p: Vector3 = hit.position
	var n: Vector3 = hit.normal
	var hy := p.y - g.y
	if hy < 0.4 or hy > 2.0 or absf(n.y) > 0.3 or not _fits(space, p, n):
		return []
	return [p, n, Vector3.DOWN if randf() < 0.5 else Vector3.UP, "low"]


## On the ground at the foot of something upright (wall, fence, car, shed), facing away from it.
func _ground(space: PhysicsDirectSpaceState3D, g: Vector3) -> Array:
	var a := g + Vector3(0, 0.3, 0)
	var start_yaw := randf() * TAU
	for i in 8:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, start_yaw + i * TAU / 8.0)
		var hit := _ray(space, a, a + dir * 1.6)
		if hit.is_empty() or absf(hit.normal.y) > 0.4:
			continue
		var out: Vector3 = Vector3(hit.normal.x, 0, hit.normal.z).normalized()
		var spot: Vector3 = Vector3(hit.position.x, 0, hit.position.z) + out * 0.55
		var floor := _ray(space, Vector3(spot.x, g.y + 1.0, spot.z), Vector3(spot.x, g.y - 1.0, spot.z))
		if floor.is_empty() or floor.normal.y < 0.85 or not _fits(space, floor.position, floor.normal):
			return []
		return [floor.position, floor.normal, out.rotated(Vector3.UP, randf_range(-0.6, 0.6)), "ground"]
	return []


## Under a roof whose top was hit at `roof`: the underside 2-5 m over open-sided ground.
func _ceiling(space: PhysicsDirectSpaceState3D, roof: Vector3) -> Array:
	var below := _ray(space, roof - Vector3(0, 0.3, 0), roof - Vector3(0, 12.0, 0))
	if below.is_empty() or below.normal.y < 0.85:
		return []
	var g: Vector3 = below.position
	var open := 0
	for i in 4:                                                    # a porch or shelter, not a room
		var dir := Vector3.FORWARD.rotated(Vector3.UP, i * PI / 2.0)
		open += int(_ray(space, g + Vector3(0, 1.2, 0), g + Vector3(0, 1.2, 0) + dir * 5.0).is_empty())
	if open < 2:
		return []
	var up := _ray(space, g + Vector3(0, 0.5, 0), roof + Vector3(0, 0.1, 0))
	if up.is_empty() or up.normal.y > -0.7:
		return []
	var p: Vector3 = up.position
	if p.y - g.y < 2.0 or p.y - g.y > 5.0 or _sits_on_car(up) or not _fits(space, p, up.normal):
		return []
	return [p, up.normal, Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), "ceiling"]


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
	bite_player.bus = &"SFX"
	bite_player.stream = preload("res://audio/spider_bite.wav")
	bite_player.volume_db = 2.0
	add_child(bite_player)
	heart = AudioStreamPlayer.new()
	heart.bus = &"SFX"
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
