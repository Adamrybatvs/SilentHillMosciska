## One foot (a paw, or the end of the rake) that stays where it was put down until its next step.
## walk() moves it by the phase of the gait, stand() takes single small steps back to the neutral place.
extends RefCounted

var side: Vector3                    # neutral place in the walker's own space, y = 0
var start: float                     # phase (0..1) at which it lands
var duty: float                      # share of the cycle on the ground
var lift: float                      # metres at the top of the swing
var slack := 0.62                    # how far it may be left behind, as a share of the stride
var step_time := 0.30                # seconds for a single step while standing

var place := Vector3.ZERO            # where it is now (world)
var plant := Vector3.ZERO            # where it stands or will stand
var from := Vector3.ZERO
var swing := 1.0                     # 0..1 in the air, 1 = on the ground
var stance := 0.5                    # 0..1 through the time on the ground
var ground: Callable                 # world position -> height


func _init(neutral: Vector3, at: float, share: float, high: float, height: Callable) -> void:
	side = neutral
	start = at
	duty = share
	lift = high
	ground = height


func put(root: Transform3D) -> void:
	plant = _on_ground(root * side)
	place = plant
	from = plant
	swing = 1.0
	stance = 0.5


## `ahead` = unit vector of travel in world space, `stride` = metres per cycle. True when it lands.
func walk(root: Transform3D, ahead: Vector3, stride: float, phase: float) -> bool:
	var p := fposmod(phase - start, 1.0)
	var landed := false
	if p < duty:
		landed = swing < 1.0
		swing = 1.0
		stance = p / duty
		place = plant
		# a turn or a push leaves a foot behind: pull it along instead of tearing the leg
		var rest := root * side
		var off := place - rest
		off.y = 0.0
		if off.length() > stride * slack:
			plant = _on_ground(rest + off.normalized() * stride * slack)
			place = plant
	else:
		if swing >= 1.0:
			from = plant
			swing = 0.0
		swing = clampf((p - duty) / (1.0 - duty), swing, 0.999)
		plant = _on_ground(root * side + ahead * ((1.0 - p) * stride + duty * stride * 0.5))
		_fly(lift)
	return landed


## Standing: at most one foot of the walker steps at a time (`free`). True while it is in the air.
func stand(root: Transform3D, dt: float, free: bool, tolerance := 0.06) -> bool:
	if swing < 1.0:
		plant = _on_ground(root * side)
		swing = minf(swing + dt / step_time, 1.0)
		_fly(lift * 0.6)
		return swing < 1.0
	stance = lerpf(stance, 0.5, clampf(dt * 6.0, 0.0, 1.0))
	place = plant
	var off := root * side - plant
	off.y = 0.0
	if free and off.length() > tolerance:
		from = plant
		swing = 0.0
		return true
	return false


## How far the planted foot is from its neutral place.
func off_by(root: Transform3D) -> float:
	var off := root * side - plant
	return Vector2(off.x, off.z).length() if swing >= 1.0 else 0.0


func _fly(high: float) -> void:
	var t := smoothstep(0.0, 1.0, swing)
	place = from.lerp(plant, t)
	place.y = lerpf(from.y, plant.y, t) + sin(PI * swing) * maxf(high, absf(plant.y - from.y) * 0.7)


func _on_ground(p: Vector3) -> Vector3:
	p.y = ground.call(p)
	return p
