## How Henas holds and plays each instrument (instrumenty.glb). hold() says where the instrument is on him, hands()
## where the hands are on it at second `t` of the recording: the bellows, the bow, the fingers and the valves follow
## tempo.json, worked out from the recordings by sound_design/envelope_henas.py.
## Frames of the instruments: see build_henas_scena.py. His own space: +x to his right, he looks along -z.
extends RefCounted

const Body := preload("body.gd")
const NAMES := ["akordeon", "gitara", "skrzypce", "trabka"]
const LIPS := Vector3(0.0, 1.7585, -0.131)               # in the rest pose
const BELLOWS_TURN := 27.0                               # degrees, as OPEN_TURN in build_henas_scena.py
const CHORDS := [0.47, 0.40, 0.44, 0.35]                 # along the guitar's neck
const VALVES := [0.180, 0.2065, 0.233]

var tempo: Dictionary
var fps := 30.0
var open := 0.0                          # the bellows now, 0..1
var bow_s := 0.36                        # metres from his hand to the strings, along the bow
var tilt := 0.0                          # of the bow: which string
var key_y := 0.02                        # his right hand along the keys


func _init() -> void:
	tempo = JSON.parse_string(FileAccess.get_file_as_string("res://characters/henas/tempo.json"))
	fps = tempo["fps"]


## Value `key` (0..1) of piece `what` at second t.
func value(what: String, key: String, t: float) -> float:
	return _at(tempo["muzyka"][what].get(key, []), t)


## How far the mouth is open at second t of the spoken line `key`.
func speech(key: String, t: float) -> float:
	return _at(tempo["voice"].get(key, []), t)


func _at(list: Array, t: float) -> float:
	var x := t * fps
	var i := int(x)
	if x < 0.0 or i >= list.size():
		return 0.0
	return lerpf(list[i], list[mini(i + 1, list.size() - 1)], x - i) / 99.0


## The note sounding at second t: [its number, seconds since it began, seconds until the next].
func note(what: String, t: float) -> Array:
	var list: Array = tempo["muzyka"][what]["notes"]
	var i: int = list.bsearch(t, false) - 1
	if i < 0:
		return [-1, 9.0, list[0] - t]
	return [i, t - list[i], (list[i + 1] - t) if i + 1 < list.size() else 9.0]


## A steady "random" number 0..1 for note i.
static func pick(i: int, salt: int) -> float:
	return fposmod(sin(i * 12.9898 + salt * 78.233) * 43758.5453, 1.0)


## Brings the bellows and the bow to where second t of the recording wants them; nothing jumps when he starts or stops.
func follow(dt: float, what: String, t: float, playing: bool) -> void:
	open = move_toward(open, value("akordeon", "draw", t) if playing and what == "akordeon" else 0.0, dt * 1.3)
	var bowing := playing and what == "skrzypce"
	var n := note("skrzypce", t) if bowing else []
	bow_s = move_toward(bow_s, lerpf(0.12, 0.56, value("skrzypce", "draw", t)) if bowing else 0.36, dt * 1.6)
	tilt = move_toward(tilt, _string(n[0]) if bowing else 0.0, dt * 5.0)
	var on_keys := playing and what == "akordeon"
	key_y = move_toward(key_y, _key(note("akordeon", t)[0]) if on_keys else 0.02, dt * 1.5)


# ---------------------------------------------------------------- where the instrument is
## In his own space, held ready to play.
func hold(what: String, body: Body) -> Transform3D:
	var torso := body.frame("torso")
	match what:
		"akordeon":
			return torso * Transform3D(Basis(Vector3.RIGHT, 0.05), Vector3(0.0, 0.205, -0.232))
		"gitara":
			var x := Vector3(-0.93, 0.35, 0.10).normalized()
			return torso * Transform3D(_from_xz(x, Vector3(0.02, 0.10, -1.0)), Vector3(0.075, 0.035, -0.262))
		"skrzypce":
			var x := Vector3(-0.60, -0.03, -0.80).normalized()
			return torso * Transform3D(_from_xz(x, Vector3(0.24, 1.0, -0.05)), Vector3(-0.062, 0.470, -0.072))
	var head := body.frame("head")
	return head * Transform3D(_from_xy(Vector3(0.0, -0.17, -1.0), Vector3.UP), LIPS - body.rest["head"])


func _from_xz(x: Vector3, z: Vector3) -> Basis:
	z = (z - x * z.dot(x)).normalized()
	return Basis(x, z.cross(x), z)


func _from_xy(x: Vector3, y: Vector3) -> Basis:
	x = x.normalized()
	y = (y - x * y.dot(x)).normalized()
	return Basis(x, y, x.cross(y))


## The bow in his own space; `violin` is where the violin is.
func bow(violin: Transform3D) -> Transform3D:
	var x := Vector3(0.0, cos(tilt), sin(tilt))              # across the strings, to the G side
	var z := Vector3(0.0, -sin(tilt), cos(tilt))
	return violin * Transform3D(Basis(x, z.cross(x), z), Vector3(0.232, 0.0, 0.0345) - x * bow_s + z * 0.0215)


## The angle of the bow on the string of note i.
func _string(i: int) -> float:
	return lerpf(-0.20, 0.24, pick(i, 3))


# ---------------------------------------------------------------- where the hands are
## {"l"/"r": {"hand": Transform3D (wrist, his space), "bends", "thumb", "pole"}} for the instrument at `it`.
func hands(what: String, it: Transform3D, body: Body, t: float, playing: bool, bow_at := Transform3D()) -> Dictionary:
	match what:
		"akordeon":
			return _accordion(it, body, t, playing)
		"gitara":
			return _guitar(it, body, t, playing)
		"skrzypce":
			return _violin(it, body, t, playing, bow_at)
	return _trumpet(it, body, t, playing)


func _grip(side: String, along: Vector3, facing: Vector3, bends: Array, thumb: Array, pole: Vector3) -> Dictionary:
	return {"hand": Transform3D(Body.hand_turn(side, along, facing), Vector3.ZERO), "bends": bends, "thumb": thumb, "pole": pole}


func _bends(a: float, b: float, c: float) -> Array:
	return [[a, b, c, 0.0], [a, b, c, 0.0], [a, b, c, 0.0], [a, b, c, 0.0]]


func _accordion(it: Transform3D, body: Body, t: float, playing: bool) -> Dictionary:
	# right hand on the keys
	var bends := _bends(0.62, 0.50, 0.25)
	if playing:
		var n := note("akordeon", t)
		var f: int = int(pick(n[0], 5) * 4.0)
		for k in 4:
			bends[k][0] += (0.13 if k == f else -0.10) * smoothstep(0.0, 0.05, n[1]) * (1.0 - 0.6 * smoothstep(0.1, 0.35, n[1]))
	var r := _grip("r", it.basis * Vector3(-1.0, 0.10, 0.10), it.basis * Vector3(0.12, 0.0, 1.0), bends, [0.25, 0.25, 0.10],
		Vector3(0.95, -0.55, 0.25))
	r["hand"].origin = it * Vector3(0.232, key_y, -0.060) - body.tip("r", 1, r["hand"].basis, _bends(0.62, 0.50, 0.25))
	# left hand under the strap of the bass side, which swings out with the bellows
	var k := open
	var a := deg_to_rad(BELLOWS_TURN) * k
	var swing := Basis(Vector3.BACK, a)
	var pivot := Vector3(-0.130, -0.26, 0.0)
	var spot := swing * (Vector3(-0.262, 0.0, 0.020) - pivot) + pivot + Vector3(-0.186 * k, 0.0, 0.0)
	var push := _bends(0.30, 0.45, 0.30)
	if playing:
		var n := note("akordeon", t)
		var f: int = 1 + int(pick(n[0], 9) * 2.99)
		push[f][0] += 0.22 * (1.0 - smoothstep(0.04, 0.22, n[1]))
	var l := _grip("l", it.basis * swing * Vector3(0.10, 0.16, -1.0), it.basis * swing * Vector3(1.0, 0.0, 0.05), push, [0.0, 0.2, 0.25],
		Vector3(-0.75, -0.55, 0.65))
	l["hand"].origin = it * spot - l["hand"].basis * (Body.palm("l") * 0.018 + Vector3(0.0, -0.050, 0.0))
	return {"l": l, "r": r}


func _key(i: int) -> float:
	return 0.095 * sin(i * 0.83) * cos(i * 0.31) + 0.05 * (pick(i, 1) - 0.5)


func _guitar(it: Transform3D, body: Body, t: float, playing: bool) -> Dictionary:
	var x := it.basis.x
	var y := it.basis.y
	var z := it.basis.z
	# right hand over the hole: plucks on every note, with a little stroke over the strings
	var off := 0.0
	var bends := _bends(0.50, 0.55, 0.30)
	if playing:
		var n := note("gitara", t)
		var e: float = 1.0 - smoothstep(0.0, 0.22, n[1])
		off = 0.022 * sin(minf(n[1] / 0.16, 1.0) * PI) * (1.0 if int(n[0]) % 2 == 0 else -1.0)
		var f: int = int(n[0]) % 3
		for k in 4:
			bends[k][0] += 0.30 * e if k == f else 0.04 * sin(t * 3.0 + k)
	var r := _grip("r", x * 0.80 - y * 0.62 - z * 0.16, -z + x * 0.25, bends, [0.05, 0.1, 0.35], Vector3(0.80, -0.10, 0.55))
	r["hand"].origin = it * Vector3(0.030, 0.004 - off, 0.020) - body.tip("r", 1, r["hand"].basis, _bends(0.50, 0.55, 0.30))
	# left hand round the neck: another chord every few notes
	var along: float = CHORDS[0]
	var press := _bends(1.05, 1.25, 0.75)
	if playing:
		var n := note("gitara", t)
		var c: int = maxi(int(n[0]), 0) / 6
		var last: float = CHORDS[maxi(c - 1, 0) % 4]
		var since: float = n[1] if int(n[0]) % 6 == 0 else 9.0
		along = lerpf(last, CHORDS[c % 4], smoothstep(0.0, 0.22, since))
		for f in 4:
			press[f][0] += 0.22 * (pick(c * 7 + f, 2) - 0.4) - 0.30 * sin(clampf(since / 0.22, 0.0, 1.0) * PI)
	var l := _grip("l", (z * 0.80 + y * 0.35 + x * 0.10).normalized(), y - z * 0.35, press, [0.55, 0.35, 0.0], Vector3(-0.35, -0.85, 0.40))
	l["hand"].origin = it * Vector3(along, 0.004, 0.012) - body.tip("l", 1, l["hand"].basis, _bends(1.05, 1.25, 0.75))
	return {"l": l, "r": r}


func _violin(it: Transform3D, body: Body, t: float, playing: bool, bow_at: Transform3D) -> Dictionary:
	var x := it.basis.x
	var y := it.basis.y
	var z := it.basis.z
	var press := _bends(0.95, 1.15, 0.65)
	var shift := 0.0
	if playing:
		var n := note("skrzypce", t)
		var f: int = int(pick(n[0], 4) * 5.0)
		for k in 4:
			press[k][0] -= 0.0 if k <= f - 1 else 0.28 * smoothstep(0.0, 0.05, n[1])
		shift = 0.0025 * sin(t * 36.0) * smoothstep(0.15, 0.4, n[1])     # vibrato on the long notes
	var l := _grip("l", (z * 0.72 - y * 0.62 + x * 0.12).normalized(), y + z * 0.45, press, [0.35, 0.3, 0.1], Vector3(0.05, -1.0, 0.10))
	l["hand"].origin = it * Vector3(0.435 + shift, 0.002, 0.020) - body.tip("l", 1, l["hand"].basis, _bends(0.95, 1.15, 0.65))
	# the bow hangs in the right hand: knuckles over the stick, the index finger towards the tip
	var b := bow_at.basis
	var far := b.x.cross(b.z).normalized()                                   # away from him, across the bow
	var r := _grip("r", far * 0.62 - b.z * 0.70 + b.x * 0.22, -far * 0.75 - b.z * 0.62, _bends(0.42, 0.62, 0.40), [0.75, 0.55, 0.0],
		Vector3(0.55, -0.80, 0.25))
	r["hand"].origin = bow_at.origin + b.x * 0.012 - b.z * 0.006 - body.tip("r", 1, r["hand"].basis, _bends(0.42, 0.62, 0.40)) * 0.86
	return {"l": l, "r": r}


func _trumpet(it: Transform3D, body: Body, t: float, playing: bool) -> Dictionary:
	var x := it.basis.x
	var y := it.basis.y
	var z := it.basis.z                                                      # to his right
	var press := _bends(0.95, 0.80, 0.42)
	if playing:
		var n := note("trabka", t)
		var combo: int = [0, 1, 2, 3, 6, 5][int(pick(n[0], 6) * 6.0)]
		for f in 3:
			if combo & (1 << f):
				press[f][0] += 0.17 * smoothstep(0.0, 0.05, n[1])
	var r := _grip("r", x * 0.52 - z * 0.62 + y * 0.62, -y - z * 0.55 + x * 0.35, press, [0.25, 0.2, 0.0], Vector3(0.42, -1.0, 0.10))
	r["hand"].origin = it * Vector3(VALVES[1], 0.066, 0.004) - body.tip("r", 1, r["hand"].basis, _bends(0.95, 0.80, 0.42))
	var l := _grip("l", x * 0.62 + z * 0.62 + y * 0.18, z * 0.75 - x * 0.62, _bends(0.95, 1.15, 0.6), [0.55, 0.5, 0.0], Vector3(-0.42, -1.0, 0.10))
	l["hand"].origin = it * Vector3(0.212, -0.020, -0.030) - l["hand"].basis * (Body.palm("l") * 0.020 + Vector3(0.0, -0.082, 0.0))
	return {"l": l, "r": r}
