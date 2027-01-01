extends RefCounted

const CENTER := Vector2(1110.0, -108.0)
const TRACK_KNOTS := [
	Vector2(1007.0, -27.0), Vector2(1020.0, -34.0),
	Vector2(1037.0, -42.0), Vector2(1050.0, -52.0),
	Vector2(1065.0, -64.0), Vector2(1081.0, -78.0),
	Vector2(1095.0, -91.0), Vector2(1105.0, -102.0),
	Vector2(1108.0, -105.0)
]

static func height_at(p: Vector2) -> float:
	var d := p - CENTER
	var r := Vector2(d.x / 53.0, d.y / 46.0).length()
	if r >= 1.0:
		return 0.0
	var slope := 1.0 - smoothstep(0.30, 1.0, r)
	var uneven := 0.48 * sin(p.x * 0.13) * cos(p.y * 0.15)
	return maxf(0.0, 16.5 * slope + uneven * smoothstep(0.30, 0.55, r) * slope)

static func track_distance(p: Vector2) -> float:
	if p.x < 1000.0 or p.x > 1115.0 or p.y < -112.0 or p.y > -20.0:
		return INF
	var d := INF
	for i in range(TRACK_KNOTS.size() - 1):
		var a: Vector2 = TRACK_KNOTS[i]
		var b: Vector2 = TRACK_KNOTS[i + 1]
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return d

static func track_points(join_z: float) -> PackedVector2Array:
	var knots: Array = TRACK_KNOTS.duplicate()
	knots[0] = Vector2(1007.0, join_z)
	var result := PackedVector2Array()
	for i in range(knots.size() - 1):
		var p0: Vector2 = knots[maxi(0, i - 1)]
		var p1: Vector2 = knots[i]
		var p2: Vector2 = knots[i + 1]
		var p3: Vector2 = knots[mini(knots.size() - 1, i + 2)]
		var steps := maxi(2, ceili(p1.distance_to(p2)))
		for j in range(steps):
			var t := float(j) / float(steps)
			var t2 := t * t
			var t3 := t2 * t
			result.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	result.append(knots.back())
	return result
