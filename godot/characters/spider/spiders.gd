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
## After an attack no spider may attack for a few seconds ("grace"), so the player can get up and run.
##
## The nights get harder: NIGHTS says who comes out in each and how long the player is left in peace. `night` is
## the number of the present or the next one (story/outbreak.gd counts them; without the story, and in the tests, it
## is the last one, with everything). --night-level=N starts with night N.
##
## Night survival: besides the ten that wait in hiding, HUNTERS more roam the village on a
## navigation mesh baked at start from the street's collision (spider.gd, role "hunter"). The pack
## keeps to the player: hunters come in out of sight SPAWN_MIN-SPAWN_MAX from the player (at
## nightfall and 20 s after each attack), 40 % of their roaming walks lead somewhere
## NEAR_WANDER of the player, and one that strays beyond LEASH (and does not see the player) is
## taken off and brought back into the ring. Only one hunter at a time may go after the player
## (claim_chase): from detection through the chase, the search and the attack; after an attack
## none may start for some seconds ("rest"), time to get up, run and hide. A player who stands still for STILL_LIMIT seconds is heard: the
## nearest roaming hunter (or the one already after them) comes straight to the place, at any
## distance; again every STILL_LIMIT seconds while they stay put.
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
const HUNTERS := 16
# lurking in hiding (of COUNT), roaming (of HUNTERS), and the other monsters (main.gd makes three of each);
# after an attack: seconds without another one, and without a chase
const NIGHTS := [
	{"lurkers": 4, "hunters": 8, "centipedes": 0, "storks": 0, "grace": 5.0, "rest": 12.0},
	{"lurkers": 6, "hunters": 12, "centipedes": 3, "storks": 0, "grace": 4.5, "rest": 10.0},
	{"lurkers": 10, "hunters": 16, "centipedes": 3, "storks": 3, "grace": 4.0, "rest": 8.0},
	{"lurkers": 10, "hunters": 16, "centipedes": 3, "storks": 3, "grace": 3.5, "rest": 6.0},
]
const SPAWN_MIN := 35.0
const SPAWN_MAX := 70.0
const LEASH := 90.0
const NEAR_CHANCE := 0.4                          # share of roaming walks that head for the player
const NEAR_WANDER := Vector2(12.0, 35.0)
const STILL_LIMIT := 8.0
const NAV_BOX := AABB(Vector3(-219, -6, -118), Vector3(512, 22, 230))
const ROAD := Vector3(0, 0, 9)                    # a point on the road by the shop: every place a
												  # spider walks to must connect to it
const AREA := Rect2(-95.0, -8.0, 304.5, 50.0)   # Godot x, z of the sampled area
const TRIES := 9000
const MIN_GAP := 16.0
const START_CLEAR := 20.0                         # metres kept free round the player's start
const SKIP := ["auto", "kombi", "car"]
# fallback: name, point on the surface (Godot world), surface normal, which way the head points
const SPOTS := [
	["zachodni szereg, piętro", Vector3(-74.38, 4.36, -4.42), Vector3(0.0732, 0, 0.9973), Vector3.DOWN],
	["szary segment naprzeciwko", Vector3(-50.5, 2.5, 26.9), Vector3(0, 0, -1), Vector3.DOWN],
	["belki pod okapem za nr 14", Vector3(56.31, 2.92, 22.03), Vector3(-0.79, 0, -0.61), Vector3.DOWN],
	["dach kamiennego domu", Vector3(108.21, 3.92, 1.58), Vector3(0, 0.71, 0.71), Vector3.DOWN],
	["sufit wiaty", Vector3(185.5, 4.02, 24.3), Vector3(0, -1, 0), Vector3(0, 0, -1)],
]

signal was_reset                                  # reset_all(): a restart after GAME OVER

var main: Node
var atmo: Node
var spiders: Array = []
var hunters: Array = []
var score := 0
var night := NIGHTS.size()
var attacker: Node = null
var chaser: Node = null                           # the one hunter after the player
var grace := 0.0
var rest := 0.0
var still_t := 0.0
var leash_left := 4.0
var respawn_budget := 2                           # places looked for per frame (each costs path queries)
var report_left := 15.0
var nav_map: RID
var nav_ok := false
var road := Vector3.ZERO
var fx: ColorRect
var fx_amount := 0.0
var fx_target := 0.0
var bite_player: AudioStreamPlayer
var heart: AudioStreamPlayer


func _ready() -> void:
	main = get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--night-level="):
			night = maxi(1, int(a.trim_prefix("--night-level=")))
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
	for i in HUNTERS:
		var hunter: Node3D = preload("res://characters/spider/spider.gd").new()
		hunter.name = "Hunter%d" % i
		hunter.role = "hunter"
		add_child(hunter)
		hunter.atmo = atmo
		hunters.append(hunter)
	scatter()
	_bake_nav()
	atmo.mode_changed.connect(_on_mode)
	_on_mode(atmo.mode)


## What the present night is like; the nights after the last of NIGHTS are like that one.
func level() -> Dictionary:
	return NIGHTS[clampi(night, 1, NIGHTS.size()) - 1]


## Draws new places for all spiders and puts them there (they stay hidden until set_active).
func scatter() -> void:
	var spots := _random_spots()
	spots.shuffle()                               # so that the few of the first night are of every kind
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


## True when hunter `s` may go after the player: nobody else is (a chaser that went back to
## roaming, was taken off or finished its attack no longer counts) and no attack just happened.
func claim_chase(s: Node) -> bool:
	if chaser == s:
		return true
	if rest > 0.0:
		return false
	if chaser != null and is_instance_valid(chaser) and chaser.visible \
			and chaser.state in ["spot", "chase", "search", "windup", "leap", "latch"]:
		return false
	chaser = s
	return true


## The burning candle (story/candle.gd) whose light covers `p`, or null.
func lit(p: Vector3) -> Node3D:
	for candle in get_tree().get_nodes_in_group("candles"):
		if candle.covers(p):
			return candle
	return null


## Whoever is within the circle of a candle just lit runs from it, even from the middle of a chase.
func drive_off(candle: Node3D) -> void:
	for s in spiders + hunters:
		if not s.visible or s.state in ["off", "gone", "crushed", "leap", "latch", "flee"] or not candle.covers(s.global_position):
			continue
		if s == attacker:
			release_attack(s, false)
		if s == chaser:
			chaser = null
		s.flee()


## The broken jar (story/bait.gd) that hunter `h` smells, unless enough of them are at it already.
func bait_for(h: Node3D) -> Node3D:
	for bait in get_tree().get_nodes_in_group("baits"):
		if not bait.smells() or bait.global_position.distance_to(h.global_position) > bait.SMELL or lit(bait.global_position):
			continue
		if h.state == "feast" or hunters.filter(func(o: Node3D) -> bool: return o.state == "feast").size() < bait.EATERS:
			return bait
	return null


func strike(cam: Camera3D) -> bool:
	if atmo == null or atmo.mode != "night" or main.player.stunned > 0.0:
		return false
	var victim: Node3D
	var best := INF
	for s in spiders + hunters:
		if not s.visible or s.state in ["off", "gone", "crushed", "latch"]:
			continue
		var centre: Vector3 = s.global_position + s.global_basis.y * 0.25
		var delta := centre - cam.global_position
		var distance := delta.length()
		var alignment := -cam.global_basis.z.dot(delta.normalized())
		if distance > 2.95 or alignment < 0.56 or not _ray(get_world_3d().direct_space_state, cam.global_position, centre).is_empty():
			continue
		var priority := distance - alignment - (3.0 if s == attacker else 0.0)
		if priority < best:
			victim = s
			best = priority
	if victim == null:
		return false
	if victim == attacker:
		release_attack(victim, false)
	if victim == chaser:
		chaser = null
	victim.crush()
	score += 1
	return true


## A blow of Pan Awokado's stick (characters/awokado/patrol.gd): crushed as by the player's plank, but
## the player's score stays.
func club(s: Node) -> bool:
	if not s.visible or s.state in ["off", "gone", "crushed", "latch"]:
		return false
	if s == attacker:
		release_attack(s, false)
	if s == chaser:
		chaser = null
	s.crush()
	return true


func claim_attack(s: Node) -> bool:
	if lit(_player_pos()):
		return false
	if grace > 0.0:
		return false
	if attacker != null and attacker != s:
		return false
	attacker = s
	return true


func release_attack(s: Node, hit_player: bool, damage_multiplier := 1.0) -> void:
	if attacker == s:
		attacker = null
	fx_target = 0.0
	if not hit_player:
		return
	grace = level()["grace"]
	rest = level()["rest"]
	var sanity := main.get_node_or_null("Sanity")
	if sanity and sanity.hurt(sanity.ATTACK_COST * damage_multiplier):
		return                                 # game over: the sanity screen takes it from here
	heart.play()


## Night enemies besides the spiders, shared by the plank, restart and midnight.
func beasts() -> Array:
	return get_tree().get_nodes_in_group("centipedes") + get_tree().get_nodes_in_group("storks") + get_tree().get_nodes_in_group("night_boss")


## Every monster back where it starts the night (after game over, or with another `night`).
func reset_all() -> void:
	score = 0
	attacker = null
	chaser = null
	fx_target = 0.0
	fx_amount = 0.0
	grace = 0.0
	rest = 0.0
	still_t = 0.0
	for s in spiders + hunters:
		s.set_active(false)
	scatter()
	_on_mode(atmo.mode)
	for beast in beasts():
		beast._mode(atmo.mode)
	was_reset.emit()


func hit(amount: float) -> void:
	fx_target = amount


func bite() -> void:
	bite_player.play()


func _process(delta: float) -> void:
	if fx == null:
		return
	respawn_budget = 2
	grace = maxf(0.0, grace - delta)
	_report(delta)
	rest = maxf(0.0, rest - delta)
	_check_still(delta)
	_keep_close(delta)
	fx_amount = move_toward(fx_amount, fx_target, delta * (6.0 if fx_target > fx_amount else 0.7))
	fx.visible = fx_amount > 0.01
	(fx.material as ShaderMaterial).set_shader_parameter("amount", fx_amount)


func _on_mode(m: String) -> void:
	for i in spiders.size():
		spiders[i].set_active(m == "night" and i < level()["lurkers"])
	for i in hunters.size():
		hunters[i].set_active(m == "night" and i < level()["hunters"])


# ---------------------------------------------------------------- hunters

func _bake_nav() -> void:
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.cell_size = 0.25
	nm.cell_height = 0.1
	nm.agent_radius = 0.5                         # keeps the legs off the walls
	nm.agent_height = 0.7
	nm.agent_max_climb = 0.3
	nm.agent_max_slope = 40.0
	nm.filter_baking_aabb = NAV_BOX
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, main)
	src.add_projected_obstruction(preload("res://story/table.gd").footprint(), 0.0, 1.0, true)   # it appears on Friday
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	nav_map = get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(nav_map, nm.cell_size)
	NavigationServer3D.map_set_cell_height(nav_map, nm.cell_height)
	var region := NavigationRegion3D.new()
	region.name = "SpiderNav"
	region.navigation_mesh = nm
	add_child(region)
	for i in 600:                                 # the map answers after its first sync
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(nav_map) > 0:
			road = NavigationServer3D.map_get_closest_point(nav_map, ROAD)
			if road != Vector3.ZERO:
				break
	nav_ok = road != Vector3.ZERO
	print("Spider navigation: %d polygons, %s" % [nm.get_polygon_count(), "ready" if nav_ok else "NOT READY"])


func nav_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	if not nav_ok:
		return PackedVector3Array()
	return NavigationServer3D.map_get_path(nav_map, from, to, true)


## True when a hunter can walk from `p` to the road (not a roof or a closed yard).
func _connected(p: Vector3) -> bool:
	if not Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), preload("res://atmosphere/perimeter.gd").EDGE):
		return false
	var q := NavigationServer3D.map_get_path(nav_map, p, road, true)
	return q.size() > 0 and q[q.size() - 1].distance_to(road) < 1.0


func _player_pos() -> Vector3:
	var pl = main.get("player")
	return pl.global_position if pl else ROAD


## A place a roaming hunter at `from` can walk to: often 12-35 m from the player, otherwise 8-25 m
## from where it is.
func wander_point(from: Vector3) -> Vector3:
	if not nav_ok:
		return from
	var me := _player_pos()
	for i in 12:
		var near := randf() < NEAR_CHANCE
		var around := me if near else from
		var r := randf_range(NEAR_WANDER.x, NEAR_WANDER.y) if near else randf_range(8.0, 25.0)
		var p := NavigationServer3D.map_get_closest_point(nav_map, around + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * r)
		var q := NavigationServer3D.map_get_path(nav_map, from, p, true)
		if q.size() > 1 and q[q.size() - 1].distance_to(p) < 1.0:
			return p
	return from


## Puts hunter `h` back in the village: out of sight, SPAWN_MIN-SPAWN_MAX from the player and 10 m
## from the other hunters (relaxed after many tries). Tries again a second later if nothing fits.
func respawn(h: Node) -> void:
	var replacing: bool = h.state == "crushed"
	if not nav_ok or atmo.mode != "night" or respawn_budget <= 0:
		h.state = "crushed" if replacing else "gone"
		h.timer = 1.0 if not nav_ok else randf_range(0.05, 0.3)
		h.visible = false
		return
	respawn_budget -= 1
	var cam := get_viewport().get_camera_3d()
	var eye: Vector3 = cam.global_position if cam else ROAD
	var me := _player_pos()
	var space := get_world_3d().direct_space_state
	for i in 40:
		var loose := i >= 25
		var p: Vector3
		if i < 35:
			var r := randf_range(SPAWN_MIN, SPAWN_MAX * (1.5 if loose else 1.0))
			p = NavigationServer3D.map_get_closest_point(nav_map, me + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * r)
		else:
			p = NavigationServer3D.map_get_random_point(nav_map, 1, true)
		if replacing and p.distance_to(h.global_position) < 12.0:
			continue
		if p.distance_to(me) < SPAWN_MIN * (0.6 if loose else 1.0) or not _connected(p):
			continue
		var crowded := false
		for o in hunters:
			crowded = crowded or (o != h and o.visible and (o.global_position as Vector3).distance_to(p) < 10.0)
		if crowded and not loose:
			continue
		if p.distance_to(eye) < 50.0 and _ray(space, eye, p + Vector3.UP * 0.4).is_empty():
			continue                               # the player would see it appear
		if h.role == "hunter":
			h.place_hunter(p)
		else:
			var floor_hit := _ray(space, p + Vector3.UP * 0.4, p + Vector3.DOWN)
			if floor_hit.is_empty() or not _fits(space, floor_hit.position, Vector3.UP):
				continue
			h.setup(floor_hit.position, Vector3.UP, me - p)
			h.set_meta("kind", "ground")
			h.set_active(true)
		h.parts["body"].scale = Vector3.ONE
		return
	h.state = "crushed" if replacing else "gone"
	h.timer = 1.0
	h.visible = false


## One line in the log every 15 s at night (where the player is, what the hunters do), so a log
## cut short shows the last moment before it.
func _report(delta: float) -> void:
	if atmo == null or atmo.mode != "night":
		return
	report_left -= delta
	if report_left > 0.0:
		return
	report_left = 15.0
	var c := {}
	for h in hunters:
		c[h.state] = c.get(h.state, 0) + 1
	var sanity := main.get_node_or_null("Sanity")
	print("Night: player %s, hunters %s, chaser %s, madness %s" % [_player_pos().snapped(Vector3.ONE),
		c, chaser.name if chaser and is_instance_valid(chaser) else "-", sanity.madness if sanity else "?"])


## Every few seconds: a roaming hunter that has strayed beyond LEASH is brought back into the ring.
func _keep_close(delta: float) -> void:
	leash_left -= delta
	if leash_left > 0.0 or atmo == null or atmo.mode != "night" or not nav_ok:
		return
	leash_left = 4.0
	var me := _player_pos()
	for h in hunters:
		if h.state in ["wander", "search"] and (h.global_position as Vector3).distance_to(me) > LEASH:
			h.set_active(false)
			respawn(h)


## Standing still at night is heard: every STILL_LIMIT seconds without moving, the hunter already
## after the player, or else the nearest roaming one, comes to the place, however far it is.
func _check_still(delta: float) -> void:
	var pl = main.get("player")
	if pl == null or atmo == null or atmo.mode != "night" or not nav_ok:
		still_t = 0.0
		return
	var v: Vector3 = pl.velocity
	if Vector2(v.x, v.z).length() < 0.4 and pl.stunned <= 0.0 and not pl.flying:
		still_t += delta
	else:
		still_t = 0.0
	if still_t < STILL_LIMIT:
		return
	still_t = 0.0
	var free := hunters.filter(func(h): return h.state in ["wander", "search"])
	free.sort_custom(func(a, b): return (a.global_position as Vector3).distance_to(pl.global_position) \
		< (b.global_position as Vector3).distance_to(pl.global_position))
	if chaser in free:
		free.erase(chaser)
		free.push_front(chaser)                      # the one already after them comes first
	for h in free:
		if claim_chase(h):
			h.alert(pl.global_position)
			return
