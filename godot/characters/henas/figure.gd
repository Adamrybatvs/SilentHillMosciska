## Henas himself: the model with its skeleton, his instruments and everything that moves on him. henas.gd says what he
## does (where he stands, what he holds and plays, where he looks) and calls apply(dt) once a frame.
##   what, grab, lift   the instrument in his hands: grab 0..1 brings the hands to it, lift 0..1 brings it from its
##                      place on the stage (homes) up to the playing position
##   playing, track     he plays, and at which second of the recording
## Feet stay where they are put down (characters/marian/gait.gd), so he does not slide.
extends Node3D

const Body := preload("body.gd")
const Playing := preload("playing.gd")
const Gait := preload("res://characters/marian/gait.gd")
const NODES := {"akordeon": "Akordeon", "gitara": "Gitara", "skrzypce": "Skrzypce", "trabka": "Trabka", "smyczek": "Smyczek"}
const STRAPS := {"akordeon": "AkordeonPas", "gitara": "GitaraPas"}
const STRIDE := 1.32                     # metres per two steps
const ANKLE := 0.098
const IDLE := [[0.30, 0.38, 0.22], [0.34, 0.42, 0.25], [0.40, 0.46, 0.26], [0.46, 0.50, 0.28]]
const HEAD_TURN := 1.0
const HEAD_NOD := 0.45

var body: Body
var moves := Playing.new()
var face: MeshInstance3D
var things := {}                         # name -> Node3D, also "smyczek"
var straps := {}
var homes := {}                          # name -> Transform3D of its place on the stage (world)
var home_node: Node3D                    # instruments not in his hands hang here

var what := ""
var grab := 0.0
var lift := 0.0
var playing := false
var track := 0.0
var mouth := 0.0                         # 0..1, how far it is open
var talking := false
var waits := 0.0                          # 0..1, the piece is stopped for a talk
var look = null                          # Vector3 in the world, or null to look ahead
var clock := 0.0
var ground := func(p: Vector3) -> float: return p.y
var landed := false                      # a foot came down in this frame

var feet: Array = []
var goals_feet := [Transform3D.IDENTITY, Transform3D.IDENTITY]        # ankle and turn of each foot
var drop := 0.0                          # hips lowered so that both feet reach
var phase := 0.0
var stride := STRIDE                      # shorter on the stairs
var stride_now := 0.0                    # 0 standing .. 1 walking
var shuffle := false                     # on the boards he moves with single short steps
var trunk_now := Vector4(0.02, 0.0, 0.0, 0.014)   # forward, to the side, turned, down; smoothed
var was: Vector3
var yaw := 0.0                           # of the head, smoothed
var nod := 0.0
var glance := Vector2.ZERO               # of the eyes
var blink_left := 2.0
var gesture := 0.0


func _init() -> void:
	name = "Man"


func build() -> void:
	var model: Node3D = (load("res://characters/henas/henas.glb") as PackedScene).instantiate()
	model.name = "Model"
	add_child(model)
	body = Body.new(model.get_node("Rig/Skeleton3D"))
	face = body.skel.get_node("Face")
	for m: MeshInstance3D in body.skel.get_children():
		m.extra_cull_margin = 0.6            # the arms leave the box he was modelled in
	var hair: MeshInstance3D = body.skel.get_node("Hair")
	var plain := hair.mesh.surface_get_material(0) as StandardMaterial3D
	var locks := ShaderMaterial.new()
	locks.shader = load("res://characters/henas/hair.gdshader")
	locks.set_shader_parameter("colour", plain.albedo_texture)
	hair.set_surface_override_material(0, locks)
	var set_node: Node3D = (load("res://characters/henas/instrumenty.glb") as PackedScene).instantiate()
	for n: String in NODES:
		var thing: Node3D = set_node.get_node(NODES[n])
		set_node.remove_child(thing)
		thing.owner = null
		home_node.add_child(thing)
		things[n] = thing
	for n: String in STRAPS:
		var strap: Node3D = set_node.get_node(STRAPS[n])
		set_node.remove_child(strap)
		strap.owner = null
		add_child(strap)
		strap.visible = false
		straps[n] = strap
	set_node.free()
	things["akordeon"].extra_cull_margin = 0.6
	for s: float in [-1.0, 1.0]:
		feet.append(Gait.new(Vector3(0.112 * s, 0.0, 0.0), 0.0 if s < 0.0 else 0.5, 0.60, 0.085, func(p: Vector3) -> float: return ground.call(p)))
	stand_here()


## After he is moved at once to another place: both feet under him.
func stand_here() -> void:
	was = global_position
	for f in feet:
		f.put(global_transform)


func put_all_away() -> void:
	what = ""
	grab = 0.0
	lift = 0.0
	playing = false


# ---------------------------------------------------------------- one frame
func apply(dt: float) -> void:
	clock += dt
	var inv := global_transform.affine_inverse()
	var up := smoothstep(0.0, 1.0, lift)
	var hold_w := smoothstep(0.0, 1.0, grab)
	var reach := hold_w * (1.0 - up)                         # bent down to an instrument on the stage
	var now := track if playing else 0.0
	_walk(dt)
	moves.follow(dt, what, track, playing and up > 0.98)

	# ---- trunk
	var breath := sin(clock * 1.35)
	var sway := sin(clock * 0.55) * 0.010 * (1.0 - stride_now)
	var bow_fwd := 0.015 + 0.006 * breath + 0.50 * reach + 0.03 * stride_now
	var side := sway * 1.2
	var twist := 0.0
	var dip := 0.014 + 0.20 * reach
	var beat := 0.0
	if playing:
		var n := moves.note(what, track)
		beat = exp(-6.0 * n[1])
		match what:
			"akordeon":
				var k := moves.open
				side += 0.05 * (k - 0.5) + 0.018 * sin(track * 4.1)
				twist += 0.10 * (0.5 - k)
				dip += 0.010 * beat
			"gitara":
				side += 0.022 * sin(track * 1.9)
				bow_fwd += 0.05
				twist += 0.03 * sin(track * 0.95)
			"skrzypce":
				var k := moves.value("skrzypce", "draw", track)
				side += 0.03 * sin(track * 3.2)
				twist += 0.07 * (0.5 - k)
				dip += 0.012 * beat
			"trabka":
				var l := moves.value("trabka", "loud", track)
				bow_fwd -= 0.07 * l
				side += 0.012 * sin(track * 1.4)
	if what != "" and reach > 0.0:
		var to: Vector3 = inv * (homes[what] as Transform3D).origin
		twist += reach * clampf(atan2(-to.x, -to.z), -0.7, 0.7)
	if look != null:                                         # he bends to whoever stands below the stage
		bow_fwd += 0.30 * maxf(0.0, -nod - 0.12)
	trunk_now = trunk_now.lerp(Vector4(bow_fwd, side, twist, dip), 1.0 - exp(-9.0 * dt))
	bow_fwd = trunk_now.x
	side = trunk_now.y
	twist = trunk_now.z
	dip = trunk_now.w
	var step := sin(phase * TAU) * stride_now
	for i in 2:
		goals_feet[i] = _foot(i, inv)
	var hips := Vector3(sway * 1.6 + 0.014 * step, -dip - 0.022 * stride_now + 0.018 * stride_now * cos(phase * TAU * 2.0), 0.10 * reach)
	var short := _short(hips)
	drop = move_toward(drop, short, 1.8 * dt) if short > drop else lerpf(drop, short, 1.0 - exp(-7.0 * dt))
	body.hips(hips - Vector3(0.0, drop, 0.0),
		Basis(Vector3.UP, twist * 0.25 - 0.07 * step) * Basis(Vector3.BACK, 0.025 * step))
	var trunk := Basis(Vector3.UP, twist + 0.06 * step) * Basis(Vector3.BACK, -side) * Basis(Vector3.RIGHT, -bow_fwd)
	body.turn_to("torso", trunk)
	_head(dt, inv, trunk, up, reach)

	# ---- instrument
	for s: String in straps:
		straps[s].visible = s == what and up > 0.93
		straps[s].transform = body.frame("torso")
	var it := Transform3D.IDENTITY
	var bow_at := Transform3D.IDENTITY
	for n: String in things:
		if n != what and not (n == "smyczek" and what == "skrzypce"):
			things[n].global_transform = homes[n]
	if what != "":
		it = (inv * homes[what]).interpolate_with(moves.hold(what, body), up)
		things[what].global_transform = global_transform * it
		if what == "skrzypce":
			bow_at = (inv * homes["smyczek"]).interpolate_with(moves.bow(moves.hold(what, body)), up)
			things["smyczek"].global_transform = global_transform * bow_at
	(things["akordeon"] as MeshInstance3D).set_blend_shape_value(0, moves.open)

	# ---- arms
	var goals := moves.hands(what, it, body, now, playing and up > 0.98, bow_at) if what != "" else {}
	gesture = move_toward(gesture, 1.0 if talking and hold_w < 0.05 and stride_now < 0.3 else 0.0, dt * 2.0)
	for s: String in ["l", "r"]:
		var idle := _idle_hand(s)
		if goals.is_empty() or hold_w <= 0.0:
			body.arm(s, idle["hand"], idle["pole"])
			body.fingers(s, idle["bends"], idle["thumb"])
			continue
		var g: Dictionary = goals[s]
		var bends := []
		for f in 4:
			var b := []
			for j in 4:
				var from: float = idle["bends"][f][j] if j < idle["bends"][f].size() else 0.0
				b.append(lerpf(from, g["bends"][f][j], hold_w))
			bends.append(b)
		var thumb := []
		for j in 3:
			thumb.append(lerpf(idle["thumb"][j], g["thumb"][j], hold_w))
		body.arm(s, (idle["hand"] as Transform3D).interpolate_with(g["hand"], hold_w), (idle["pole"] as Vector3).lerp(g["pole"], hold_w))
		body.fingers(s, bends, thumb)
	_legs()
	_face(dt)


# ---------------------------------------------------------------- arms at rest
func _idle_hand(s: String) -> Dictionary:
	var x := 1.0 if s == "r" else -1.0
	var swing := sin(phase * TAU) * x * stride_now                 # opposite to the leg of the same side
	var off := Vector3(0.022 * x, 0.028 + 0.02 * absf(swing), -0.055 + 0.17 * swing)
	var wrist := body.point("torso", body.rest["hand_" + s] + off)
	var turn := Body.hand_turn(s, body.turn["torso"] * Vector3(0.02 * x, -1.0, -0.16 + 0.25 * swing), Vector3(-x, 0.0, 0.22))
	var bends := IDLE
	var pole := Vector3(0.35 * x, -0.1, 1.0)
	if gesture > 0.0 and s == "r":                                # he explains with an open hand
		var g := smoothstep(0.0, 1.0, gesture)
		var at := body.point("torso", Vector3(0.27 + 0.05 * sin(clock * 1.7), 1.25 + 0.05 * sin(clock * 2.3 + 1.0), -0.33 + 0.03 * sin(clock * 3.1)))
		var open := Body.hand_turn(s, Vector3(0.15 + 0.2 * sin(clock * 1.9), 0.55, -0.85), Vector3(-0.45, 0.85, 0.1))
		var to := Transform3D(turn, wrist).interpolate_with(Transform3D(open, at), g)
		wrist = to.origin
		turn = to.basis
		pole = pole.lerp(Vector3(0.6, -0.9, 0.3), g)
	return {"hand": Transform3D(turn, wrist), "bends": bends, "thumb": [0.12, 0.2, 0.0], "pole": pole}


# ---------------------------------------------------------------- head, eyes, mouth
func _head(dt: float, inv: Transform3D, trunk: Basis, up: float, reach: float) -> void:
	var to := Vector3(0.0, 0.0, -1.0)
	var eye: Vector3 = body.rest["head"] + Vector3(0.0, 0.12, 0.0)
	if reach > 0.25:
		to = inv * (homes[what] as Transform3D).origin - eye
	elif look != null:
		to = inv * (look as Vector3) - eye
	elif playing and what == "akordeon" and fmod(track, 9.0) > 6.0:
		to = Vector3(0.35, -0.45, -0.8)                          # a look at the keys
	elif playing and what == "gitara" and fmod(track, 8.0) > 5.0:
		to = Vector3(-0.55, -0.40, -0.8)                         # and at the chords
	var want_yaw := atan2(-to.x, -to.z)
	var want_nod := atan2(to.y, Vector2(to.x, to.z).length())
	if absf(want_yaw) > 1.9:                                     # behind him
		want_yaw = 0.0
		want_nod = 0.0
	var free := 1.0
	var set_yaw := 0.0
	var set_nod := 0.0
	var roll := 0.0
	if what == "skrzypce":                                       # the chin holds the violin
		free = 1.0 - 0.85 * up
		set_yaw = 0.42 * up
		set_nod = -0.10 * up
		roll = 0.17 * up
	elif what == "trabka":
		free = 1.0 - 0.80 * up
		set_nod = 0.05 * up
	var k := 1.0 - exp(-4.5 * dt)
	yaw = lerpf(yaw, clampf(want_yaw, -HEAD_TURN, HEAD_TURN), k)
	nod = lerpf(nod, clampf(want_nod, -HEAD_NOD - 0.5 * reach, HEAD_NOD), k)
	var move := 0.0
	if talking:
		move = 0.035 * sin(clock * 4.3) + 0.02 * sin(clock * 7.1)
	elif playing and what in ["akordeon", "gitara"]:
		move = 0.03 * sin(clock * 3.7)
	var b := Basis(Vector3.UP, yaw * free + set_yaw) * Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, nod * free + set_nod + move)
	b = Basis.IDENTITY.slerp(trunk, 0.35) * b
	body.turn_to("head", b)
	var left := Vector2(clampf(want_yaw - yaw * free - set_yaw, -0.42, 0.42), clampf(want_nod - nod * free - set_nod, -0.28, 0.22))
	glance = glance.lerp(left, 1.0 - exp(-14.0 * dt))
	var e := b * Basis(Vector3.UP, glance.x) * Basis(Vector3.RIGHT, glance.y)
	body.turn_to("eye_l", e)
	body.turn_to("eye_r", e)


func _face(dt: float) -> void:
	face.set_blend_shape_value(0, mouth)
	blink_left -= dt
	if blink_left < 0.0:
		blink_left = randf_range(1.8, 5.5)
	var shut := 1.0 - clampf(absf(blink_left - 0.09) / 0.09, 0.0, 1.0)
	if playing and what == "trabka":
		shut = maxf(shut, 0.45 * moves.value("trabka", "loud", track))
	elif playing and what == "gitara":
		shut = maxf(shut, 0.35 * mouth)
	face.set_blend_shape_value(1, shut)


# ---------------------------------------------------------------- legs
func _walk(dt: float) -> void:
	var moved := global_position - was
	was = global_position
	moved.y = 0.0
	var dist := moved.length()
	landed = false
	var walking := dist > 0.0005 and dt > 0.0 and not shuffle
	if walking and stride_now <= 0.0:
		phase = 0.6                                              # the left foot starts, the right one stands
	stride_now = move_toward(stride_now, clampf(dist / maxf(dt, 0.001) / 1.0, 0.0, 1.0) if walking else 0.0, dt * 3.5)
	if walking:
		phase = fposmod(phase + dist / stride, 1.0)
		for f in feet:
			landed = f.walk(global_transform, moved.normalized(), stride, phase) or landed
	else:
		var ahead := global_transform
		if shuffle and dt > 0.0:                                 # put down where he will be when the step is done
			ahead.origin += moved / dt * 0.25
		var free: bool = feet.all(func(f) -> bool: return f.swing >= 1.0)
		for f in feet:
			var before: float = f.swing
			var flying: bool = f.stand(ahead, dt, free)
			landed = landed or (before < 1.0 and not flying)
			free = free and not flying


## Where the ankle of foot `i` belongs and how the foot is turned (his space).
func _foot(i: int, inv: Transform3D) -> Transform3D:
	var x := -1.0 if i == 0 else 1.0
	var f = feet[i]
	var place: Vector3 = inv * f.place
	var tilt := 0.0                                              # + toes up
	if f.swing < 1.0:
		tilt = lerpf(-0.55, 0.24, smoothstep(0.0, 0.8, f.swing)) * stride_now
	else:
		tilt = (0.24 * (1.0 - smoothstep(0.0, 0.14, f.stance)) - 0.55 * smoothstep(0.62, 1.0, f.stance)) * stride_now
	if i == 1 and playing and what != "skrzypce" and stride_now < 0.05:          # he beats time with his right foot
		var n := moves.note(what, track)
		if int(n[0]) % 2 == 1:
			tilt += 0.20 * (1.0 - smoothstep(0.0, 0.16, n[2])) * (1.0 - waits)
	var out := Basis(Vector3.UP, -0.17 * x)
	var foot := out * Basis(Vector3.RIGHT, tilt)
	var pivot := Vector3(0.0, 0.0, 0.05 if tilt > 0.0 else -0.13)                # on the heel or on the ball
	return Transform3D(foot, place + out * pivot + foot * (Vector3(0.0, ANKLE, 0.016) - pivot))


## How far the hips must come down for both legs to reach: a foot may stand a tread lower than the other.
func _short(at_hips: Vector3) -> float:
	var need := 0.0
	for i in 2:
		var s := "l" if i == 0 else "r"
		var hip: Vector3 = body.rest["hip_" + s]
		var knee: Vector3 = body.rest["knee_" + s]
		var length := (hip.distance_to(knee) + knee.distance_to(body.rest["foot_" + s])) * 0.995
		var to: Vector3 = hip + at_hips - (goals_feet[i] as Transform3D).origin
		need = maxf(need, to.y - sqrt(maxf(0.0, length * length - to.x * to.x - to.z * to.z)))
	return clampf(need, 0.0, 0.32)


func _legs() -> void:
	for i in 2:
		var g: Transform3D = goals_feet[i]
		body.leg("l" if i == 0 else "r", g.origin, g.basis, Vector3(-0.16 if i == 0 else 0.16, 0.0, -1.0))
