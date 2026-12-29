class_name SkiLine
extends RefCounted
## Where the ski hill's lines lie: the lift's cable, and on the map the ski run and the fence round the top. The cable is one loop, up one side, round the top wheel, down the other, round the motor's wheel. Built from the ground
## alone, so it needs no tree. A place on it is metres along the loop: 0 is the boarding mark, the uphill side comes first.

const FOOT := Vector2(-118, 162)     ## the bottom wheel's axle, world x, z: on the lot, by the lodge
const TOP := Vector2(-203, 291)      ## the top wheel's
const HALF := 2.2                    ## the cable's two sides, m off the middle (build_skihill.py HALF)
const TALL := 7.0                    ## a tower's cable over its foot
const LOW := 3.0                     ## the wheels' height over their floors
const SPAN := 25.0                   ## m between towers, about
const SAG := 0.35                    ## m the cable hangs between two
const RAISE := 1.2                   ## m a tower may stand up out of the ground (its foot runs 1.5 m into it)
const CLEAR := 4.6                   ## m of cable over the ground, away from the stations: a chair and 2.4 m
const FINE := 0.5
## On the map as (metres up the hill from the bottom wheel, metres to the side a chair goes up on): the middle of the ski run from its gate down to the
## lot, bending as the trail map paints it (blender/build_skimap.py), and the fence round the top, from one pole of the gate to the other.
const RUN := [Vector2(145, -6.5), Vector2(137, -8), Vector2(124, -19), Vector2(110, -21), Vector2(98, -10), Vector2(88, 3), Vector2(77, 12), Vector2(66, 3),
	Vector2(55, -10), Vector2(42, -21), Vector2(28, -22), Vector2(15, -15), Vector2(5, -12.5)]
const RING_A := [Vector2(150, -9.4), Vector2(156, -9.0)]                                                        ## up the cliff's edge to the lookout deck
const RING_B := [Vector2(172, -11), Vector2(177, -5), Vector2(178, 2), Vector2(175, 10), Vector2(166, 14), Vector2(154, 13.5), Vector2(146.5, 9), Vector2(143.5, 0)]   ## and on from it, round the back
const DECK := Vector2(164.5, -10.0)

static var run := _bend(RUN)
static var ring := _ring()

var foot: Vector3
var top: Vector3
var frame: Basis                     ## -Z up the hill, +X the side that goes up
var _towers: Array[Transform3D] = []
var _pts: PackedVector3Array = []
var _s: PackedFloat32Array = []      ## metres along at each point
var _yaw: PackedFloat32Array = []    ## which way a chair faces there
var _top_s := 0.0
var holds: PackedFloat32Array = []   ## metres along where a tower's wheels hold the cable, both ways
var _down_s := 0.0
var _home_s := 0.0


## `a`, `b`: the middle of each wheel's floor. `ground(x, z)`: the snow's height.
func _init(a: Vector3, b: Vector3, ground: Callable) -> void:
	foot = a
	top = b
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var d := flat.length()
	var up := flat / d
	frame = Basis(up.cross(Vector3.UP), Vector3.UP, -up)
	var n := roundi(d / SPAN)
	var hold: Array[Vector2] = [Vector2(0, a.y + LOW)]   # where the cable is held: metres out, height
	for i in range(1, n):
		var u := d * i / n
		var g := a + up * u
		g.y = ground.call(g.x, g.z)
		hold.append(Vector2(u, g.y + TALL))
		_towers.append(Transform3D(frame, g))
	hold.append(Vector2(d, b.y + LOW))
	for i in n:   # a bump in the snow between two of them: the towers stand up out of it
		for k in range(1, 25):
			var u := lerpf(hold[i].x, hold[i + 1].x, k / 25.0)
			if minf(u, d - u) < 11.0:
				continue
			var g := a + up * u
			var l := g - frame.x * HALF   # the snow tilts across the line: the higher side counts
			var r := g + frame.x * HALF
			var want: float = maxf(ground.call(l.x, l.z), ground.call(r.x, r.z)) + CLEAR + 0.15 - _hang(hold, u)
			if want > 0.0:
				var end := i == 0 or i == n - 1   # only one of the two is a tower
				for j in range(maxi(i, 1), mini(i + 1, n - 1) + 1):
					var by := want / (absf(u - hold[i if j > i else i + 1].x) / (hold[i + 1].x - hold[i].x)) if end else want
					by = minf(by, RAISE - (hold[j].y - TALL - ground.call(_towers[j - 1].origin.x, _towers[j - 1].origin.z)))
					hold[j].y += by
					_towers[j - 1].origin.y += by
	var side := frame.x * HALF
	var steps := int(d / FINE)
	for i in steps + 1:
		_add(a + up * (d * i / steps) + side, _hang(hold, d * i / steps), up)
	_top_s = _s[-1]
	for i in range(1, 16):   # round the top wheel, over its far side
		var w := PI * i / 16.0
		_add(b + side * cos(w) + up * HALF * sin(w), b.y + LOW, up * cos(w) - frame.x * sin(w))
	_down_s = _s[-1] + PI * HALF / 16.0
	for i in steps + 1:
		_add(a + up * (d * (steps - i) / steps) - side, _hang(hold, d * (steps - i) / steps), -up)
	_home_s = _s[-1]
	for i in range(1, 17):
		var w := PI * i / 16.0
		_add(a - side * cos(w) - up * HALF * sin(w), a.y + LOW, -up * cos(w) + frame.x * sin(w))
	for i in range(1, n):
		holds.append(_s[roundi(float(steps) * i / n)])
	for i in range(1, n):
		holds.append(_down_s + _home_s - _down_s - _s[roundi(float(steps) * i / n)])
	holds.sort()


## The cable's height `u` metres out from the foot.
func _hang(hold: Array[Vector2], u: float) -> float:
	for i in hold.size() - 1:
		if u <= hold[i + 1].x or i == hold.size() - 2:
			var f := clampf((u - hold[i].x) / (hold[i + 1].x - hold[i].x), 0.0, 1.0)
			return lerpf(hold[i].y, hold[i + 1].y, f) - SAG * (0.1 if i == 0 or i == hold.size() - 2 else 1.0) * 4.0 * f * (1.0 - f)   # drawn tight to the wheels
	return hold[-1].y


func _add(p: Vector3, y: float, way: Vector3) -> void:
	p.y = y
	_s.append(0.0 if _pts.is_empty() else _s[-1] + p.distance_to(_pts[-1]))
	_pts.append(p)
	_yaw.append(atan2(way.x, way.z))   # a chair's front is +Z


## The whole loop, m.
func length() -> float:
	return _s[-1]


## The getting-off mark, beside the top wheel.
func top_s() -> float:
	return _top_s


## Where you sit down to ride back, across the wheel from it, and where that ride ends.
func down_s() -> float:
	return _down_s


func home_s() -> float:
	return _home_s


func towers() -> Array[Transform3D]:
	return _towers


## The cable itself, for its mesh.
func points() -> PackedVector3Array:
	return _pts


## A chair's grip `s` metres along, facing the way it goes.
func at(s: float) -> Transform3D:
	s = fposmod(s, length())
	var i := clampi(_s.bsearch(s) - 1, 0, _s.size() - 2)
	var f := clampf((s - _s[i]) / maxf(_s[i + 1] - _s[i], 1e-5), 0.0, 1.0)
	return Transform3D(Basis(Vector3.UP, lerp_angle(_yaw[i], _yaw[i + 1], f)), _pts[i].lerp(_pts[i + 1], f))


# ---------------------------------------------------------------- on the map (static: the scatter asks from its worker thread)

## (metres up the hill, metres to the side) to world x, z.
static func put(p: Vector2) -> Vector2:
	var up := (TOP - FOOT).normalized()
	return FOOT + up * p.x + Vector2(-up.y, up.x) * p.y


static func _bend(pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pts.size() - 1:
		for k in 12:
			out.append(put((pts[i] as Vector2).cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, pts.size() - 1)], k / 12.0)))
	out.append(put(pts[-1]))
	return out


static func _ring() -> PackedVector2Array:
	var out := PackedVector2Array([put(RUN[0])])
	for p: Vector2 in RING_A + [DECK] + RING_B:
		out.append(put(p))
	return out


static func _off(p: Vector2, line: PackedVector2Array) -> float:
	var best := INF
	for i in line.size() - 1:
		best = minf(best, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])))
	return sqrt(best)


## Metres from the cable's middle, from the ski run's, and past the fence round the top (0 or less inside it).
static func near(x: float, z: float) -> float:
	return Vector2(x, z).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(x, z), FOOT, TOP))


static func off_run(x: float, z: float) -> float:
	return _off(Vector2(x, z), run)


static func off_top(x: float, z: float) -> float:
	var p := Vector2(x, z)
	return 0.0 if Geometry2D.is_point_in_polygon(p, ring) else minf(_off(p, ring), p.distance_to(ring[0]))


## Is x, z to be left clear of trees and rocks, `r` m to spare?
static func on_hill(x: float, z: float, r := 0.0) -> bool:
	if x > -70.0 or x < -250.0 or z < 130.0 or z > 340.0:
		return false
	return near(x, z) < 5.0 + r or off_run(x, z) < 9.0 + r or off_top(x, z) < 2.0 + r
