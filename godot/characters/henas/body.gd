## The skeleton of Henas (henas.glb, built by build_henas.py). Every bone of it rests unturned, so the turn of a
## bone in his own space is the turn of that part of the body from the pose he was modelled in: standing straight,
## arms down, palms to the thighs. His own space: +x to his right, y up, he looks along -z.
## The parts are set from the trunk outwards: turn_to() for one bone, limb() for an arm or a leg, fingers().
extends RefCounted

const DOWN := Vector3.DOWN               # where the fingers point in the rest pose
const FINGERS := ["f1", "f2", "f3", "f4"]
const TIP := Vector3(0.0, -0.021, 0.0)   # from the last joint of a finger to its tip

var skel: Skeleton3D
var id := {}                             # bone name -> index
var up := {}                             # bone name -> name of the bone it hangs on
var rest := {}                           # bone name -> place in the rest pose
var at := {}                             # bone name -> place now
var turn := {}                           # bone name -> turn now (Basis)


func _init(skeleton: Skeleton3D) -> void:
	skel = skeleton
	for b in skel.get_bone_count():
		var n := skel.get_bone_name(b)
		id[n] = b
		up[n] = skel.get_bone_name(skel.get_bone_parent(b)) if skel.get_bone_parent(b) >= 0 else ""
		rest[n] = skel.get_bone_global_rest(b).origin
		at[n] = rest[n]
		turn[n] = Basis.IDENTITY


## The hips carry everything: moved by `off` from the rest pose and turned to `b`.
func hips(off: Vector3, b: Basis) -> void:
	at["hips"] = rest["hips"] + off
	turn["hips"] = b
	skel.set_bone_pose_position(id["hips"], at["hips"])
	skel.set_bone_pose_rotation(id["hips"], b.get_rotation_quaternion())


## Turns bone `n` to `b` (his space). The bone it hangs on must be set already.
func turn_to(n: String, b: Basis) -> void:
	var p: String = up[n]
	at[n] = at[p] + turn[p] * (rest[n] - rest[p])
	turn[n] = b
	skel.set_bone_pose_rotation(id[n], (turn[p].inverse() * b).get_rotation_quaternion())


## Where a point given in the rest pose is now, if it belongs to bone `n`.
func point(n: String, p: Vector3) -> Vector3:
	return at[n] + turn[n] * (p - rest[n])


## The frame of bone `n` for things hung on it: its place and turn.
func frame(n: String) -> Transform3D:
	return Transform3D(turn[n], at[n])


## Two bones a, b with the end c put at `target`; the middle joint points to `pole`. `hinge` is the axis of the middle
## joint in the rest pose. `twist` turns the lower bone about its own length.
func limb(a: String, b: String, c: String, target: Vector3, pole: Vector3, hinge: Vector3, twist := 0.0) -> void:
	var p: String = up[a]
	var s: Vector3 = at[p] + turn[p] * (rest[a] - rest[p])
	var ua: Vector3 = rest[b] - rest[a]
	var ub: Vector3 = rest[c] - rest[b]
	var la := ua.length()
	var lb := ub.length()
	var d := clampf(s.distance_to(target), absf(la - lb) + 0.02, (la + lb) * 0.9995)
	var dir := (target - s).normalized()
	var out := (pole - dir * pole.dot(dir)).normalized()
	var axis := out.cross(dir).normalized()
	var ca := clampf((la * la + d * d - lb * lb) / (2.0 * la * d), -1.0, 1.0)
	var e := s + dir * la * ca + out * la * sqrt(1.0 - ca * ca)
	var upper := (e - s).normalized()
	var lower := (s + dir * d - e).normalized()
	turn_to(a, lay(upper, axis) * lay(ua.normalized(), hinge).inverse())
	turn_to(b, Basis(lower, twist) * lay(lower, axis) * lay(ub.normalized(), hinge).inverse())


## An arm: the wrist at hand.origin, the hand turned to hand.basis. Half of the turn of the hand about the length of
## the forearm is taken by the forearm, as in a real one.
func arm(side: String, hand: Transform3D, pole: Vector3) -> void:
	var a := "shoulder_" + side
	var b := "elbow_" + side
	var c := "hand_" + side
	limb(a, b, c, hand.origin, pole, Vector3.RIGHT)
	var along: Vector3 = (rest[c] - rest[b]).normalized()
	var q: Quaternion = (turn[b].inverse() * hand.basis).get_rotation_quaternion()
	var half := wrapf(2.0 * atan2(Vector3(q.x, q.y, q.z).dot(along), q.w), -PI, PI) * 0.55
	turn_to(b, turn[b] * Basis(along, half))
	turn_to(c, hand.basis)


func leg(side: String, ankle: Vector3, foot: Basis, pole: Vector3) -> void:
	limb("hip_" + side, "knee_" + side, "foot_" + side, ankle, pole, Vector3.LEFT)
	turn_to("foot_" + side, foot)


# ---------------------------------------------------------------- hands
static func palm(side: String) -> Vector3:
	return Vector3.LEFT if side == "r" else Vector3.RIGHT


## The turn of a hand whose fingers point along `along` and whose palm faces `facing`.
static func hand_turn(side: String, along: Vector3, facing: Vector3) -> Basis:
	return lay(along.normalized(), facing) * lay(DOWN, palm(side)).inverse()


static func lay(along: Vector3, side: Vector3) -> Basis:
	var x := (side - along * side.dot(along)).normalized()
	return Basis(x, along, x.cross(along))


## From the wrist to the tip of finger `f` (0..3) of a hand turned to `b` with these bends.
func tip(side: String, f: int, b: Basis, bends: Array) -> Vector3:
	var axis := DOWN.cross(palm(side))
	var from: Vector3 = rest["hand_" + side]
	var out := Vector3.ZERO
	var t := b
	var bend: Array = bends[f]
	for k in 3:
		var n: String = FINGERS[f] + "abc"[k] + "_" + side
		out += t * (rest[n] - from)
		from = rest[n]
		t = t * Basis(axis, bend[k])
	return out + t * TIP


## `bends`: for the four fingers the bend of the three joints (radians, + towards the palm) and the spread as a
## fourth value; `thumb`: [across the palm, bend of its last joint, away from the fingers].
func fingers(side: String, bends: Array, thumb: Array) -> void:
	var face := palm(side)
	var axis := DOWN.cross(face)
	for f in 4:
		var bend: Array = bends[f]
		for k in 3:
			var q := Quaternion(axis, bend[k])
			if k == 0 and bend.size() > 3:
				q = Quaternion(face, bend[3]) * q
			skel.set_bone_pose_rotation(id[FINGERS[f] + "abc"[k] + "_" + side], q)
	var a := "ta_" + side
	var b := "tb_" + side
	var d: Vector3 = (rest[b] - rest[a]).normalized()
	var over := d.cross(face).normalized()
	skel.set_bone_pose_rotation(id[a], Quaternion(over, thumb[0]) * Quaternion(face, thumb[2] * (1.0 if side == "r" else -1.0)))
	skel.set_bone_pose_rotation(id[b], Quaternion(over, thumb[1]))
