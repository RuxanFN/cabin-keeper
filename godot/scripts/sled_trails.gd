class_name SledTrails
## Where the dog sled goes (kennel.gd, dog_sled.gd): three loops from the kennel's yard over the bridge into the snowfield east of the wild river, one
## to each far cabin and home again. World metres (x, z). RoadScatter's trees keep off them (`near`).

const STEP := 0.5
const HALF := 1.3            ## the packed snow's half width
const WIDE := 2.4            ## as far off its middle as the sled gets
const OUT: Array[Vector2] = [Vector2(190, 428.5), Vector2(200, 430.5), Vector2(214, 431.5), Vector2(232, 430), Vector2(248, 426), Vector2(262, 420), Vector2(280, 411.5), Vector2(295, 405.5)]
const BACK: Array[Vector2] = [Vector2(295, 401.5), Vector2(281, 411), Vector2(262, 420), Vector2(247, 426.6), Vector2(230, 428), Vector2(212, 425.5), Vector2(199, 424.5), Vector2(190, 428.5)]
const LOOPS := [
	[Vector2(312, 406), Vector2(326, 416), Vector2(341, 423), Vector2(354, 418), Vector2(356, 405), Vector2(344, 396), Vector2(326, 396), Vector2(309, 398)],
	[Vector2(308, 394), Vector2(316, 378), Vector2(314, 360), Vector2(322, 345), Vector2(338, 340), Vector2(351, 348), Vector2(352, 364), Vector2(340, 377), Vector2(327, 387), Vector2(311, 396)],
	[Vector2(312, 409), Vector2(328, 424), Vector2(341, 444), Vector2(360, 461), Vector2(384, 473), Vector2(410, 474), Vector2(428, 462), Vector2(430, 443), Vector2(414, 430), Vector2(392, 426), Vector2(374, 412), Vector2(354, 398), Vector2(332, 393), Vector2(310, 397)]]
const STOPS := [Vector2(341, 423), Vector2(338, 340), Vector2(428, 462)]   ## where the parcel boxes stand
const NAMES := ["Rose Cottage", "Blue Gable", "Lantern Farm"]
const AFTER := [0, 2, 5]     ## parcels brought before each trail opens
const PAY := [8, 12, 18]
const YARD := Vector2(180, 426)
const YARD_R := 15.0
const BRIDGE := [Vector2(264.0, 419.1), Vector2(278.5, 412.3)]   ## its two ends

static var _lines: Array = []    ## a PackedVector2Array a loop, one point every STEP
static var _stops: Array = []    ## m along each


static func line(k: int) -> PackedVector2Array:
	if _lines.is_empty():
		for loop: Array in LOOPS:
			var pts: Array = OUT + loop + BACK
			var fine := PackedVector2Array()
			for i in pts.size() - 1:
				var a: Vector2 = pts[maxi(i - 1, 0)]
				var d: Vector2 = pts[mini(i + 2, pts.size() - 1)]
				for j in 12:
					fine.append((pts[i] as Vector2).cubic_interpolate(pts[i + 1], a, d, j / 12.0))
			fine.append(pts[-1])
			var even := PackedVector2Array([fine[0]])
			var left := STEP
			for i in fine.size() - 1:
				var from := fine[i]
				var gap := from.distance_to(fine[i + 1])
				while gap >= left:
					from = from.move_toward(fine[i + 1], left)
					even.append(from)
					gap -= left
					left = STEP
				left -= gap
			_lines.append(even)
		for n in 3:
			var best := 0
			for i in _lines[n].size():
				if _lines[n][i].distance_to(STOPS[n]) < _lines[n][best].distance_to(STOPS[n]):
					best = i
			_stops.append(best * STEP)
	return _lines[k]


static func length(k: int) -> float:
	return (line(k).size() - 1) * STEP


static func stop(k: int) -> float:
	line(k)
	return _stops[k]


## `l` m along loop `k`, `off` m to the right of its middle.
static func at(k: int, l: float, off := 0.0) -> Vector2:
	var P := line(k)
	var f := clampf(l / STEP, 0.0, P.size() - 1.001)
	var i := int(f)
	var p := P[i].lerp(P[i + 1], f - i)
	return p if off == 0.0 else p + way(k, l).orthogonal() * -off


## The way it runs there. In (x, z), right of it is (-y, x).
static func way(k: int, l: float) -> Vector2:
	return (at(k, minf(l + 0.8, length(k))) - at(k, maxf(l - 0.8, 0.0))).normalized()


static func yaw(k: int, l: float) -> float:
	var w := way(k, l)
	return atan2(-w.x, -w.y)


## How far off its middle a sled gets there: not through the bridge's rails, and close to the parcel box it comes to a stop at.
static func wide(k: int, l: float) -> float:
	var p := at(k, l)
	var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, BRIDGE[0], BRIDGE[1]))
	return lerpf(0.9, WIDE, minf(smoothstep(2.0, 9.0, d), smoothstep(1.0, 9.0, absf(l - stop(k)))))


## Metres from the nearest trail's middle.
static func off(p: Vector2) -> float:
	var best := INF
	for k in 3:
		var P := line(k)
		var i := 0
		while i < P.size():   # no nearer than it can have come since the last look
			var d := p.distance_to(P[i])
			best = minf(best, d)
			i += maxi(1, int((d - best) / STEP))
	return best


## Would a tree here stand on a trail, in the kennel's yard or at a cabin?
static func near(p: Vector3) -> bool:
	if p.x < 148.0 or p.x > 450.0 or p.z < 320.0 or p.z > 495.0:
		return false
	var q := Vector2(p.x, p.z)
	if q.distance_to(YARD) < YARD_R or q.x < 172.0 and absf(q.y - 427.0) < 8.0:   # and you see it from the road
		return true
	for k in 3:
		if q.distance_to(home(k)) < 9.0:
			return true
	return off(q) < 5.2


## The middle of the cabin at stop `k`, off the outside of the bend.
static func home(k: int) -> Vector2:
	return at(k, stop(k), HOME_OFF[k])


const HOME_OFF := [-13.0, -13.0, 13.0]   ## + right of the trail
