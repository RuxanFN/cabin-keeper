class_name CarSteer
extends RefCounted
## How a car is steered, the keeper's (drive_car.gd) and everybody else's (Christian, 2027-01-01): one wheel, eased the same way, and for the cars that drive
## themselves the way they go round a bend. Their rear axle never slides sideways: it goes where the car points, as a real one's does, and the front wheels
## stand at the angle that turn takes, backwards too. Each has one of these: `aim` it every step, then `turn` its wheels.

const MAX := 0.64        ## rad at a crawl (Kevin: tighter than the old .52 for the village lane's hairpins, not as sharp as .72)
const RATE := 3.0        ## share of full lock per second the wheel turns, at most
const IN := 3.5          ## 1/s: it ramps in, so the wheel eases into a turn instead of jumping
const OUT := 5.0         ## 1/s: letting go, the wheel comes back a little quicker (self-centring)
const EASE := 7.0        ## 1/s: the wheel slows as it nears where it is going, instead of stopping dead
const AHEAD := 0.3       ## s ahead a driver steers for, about what the easing takes
const SOFT := 1.5        ## 1/s: the last of a stop, slower and slower (stop_speed)
const WIDE := 0.25       ## m
const STEP := 0.5        ## m between a way's points (town_lanes.py)

var _in := 0.0
var wheel := 0.0         ## -1..1 of full lock, + is left


## The hands on the wheel, then the wheel itself.
static func ramp(was: float, to: float, dt: float) -> float:
	return move_toward(was, to, (IN if absf(to) > absf(was) else OUT) * dt)


static func eased(was: float, to: float, dt: float) -> float:
	return move_toward(was, lerpf(was, to, 1.0 - exp(-EASE * dt)), RATE * dt)


## Toward what a car `base` m between its axles needs to turn by `bend` radians a metre (+ left; going backwards, - left).
func aim(bend: float, base: float, dt: float) -> void:
	_in = ramp(_in, clampf(atan(base * bend) / MAX, -1.0, 1.0), dt)
	wheel = eased(wheel, _in, dt)


## `wheels` (FL, FR, BL, BR) rolled `roll` radians forward, the front two steered.
func turn(wheels: Array, roll: float) -> void:
	for i in 4:
		if wheels[i]:
			(wheels[i] as Node3D).rotation = Vector3(-roll, wheel * MAX if i < 2 else 0.0, 0)


## The speed from which it stops comfortably (`a` m/s2) in `d` metres, the last of it softly.
static func stop_speed(d: float, a: float) -> float:
	return minf(sqrt(2.0 * a * d), SOFT * d + 0.05) if d > 0.05 else 0.0


## The checks: whether a car with its rear axle `rear` m behind its middle slid sideways on it between two steps.
static func slid(was: Transform3D, now: Transform3D, rear: float) -> bool:
	var d := (now * Vector3(0, 0, rear) - was * Vector3(0, 0, rear)) * Vector3(1, 0, 1)
	return absf(d.dot(now.basis.x)) > 0.1 * d.length() + 0.005


# ---------------------------------------------------------------- laying a way for the rear axle

static func yaw(d: Vector3) -> float:
	return atan2(-d.x, -d.z)


## The way a car points at each of `pts`, pulled along them by a point `pull` m ahead of its rear axle (0: the axle itself is on them).
static func yaws(pts: PackedVector3Array, pull: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(pts.size())
	var rear := pts[0] - (pts[1] - pts[0]).normalized() * pull
	for i in pts.size():
		var d := pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
		if pull > 0.0:
			for p: Vector3 in [(pts[maxi(i - 1, 0)] + pts[i]) / 2.0, pts[i]]:   # in half steps, or it slid a little where a lane turns sharply
				d = p - rear
				d.y = 0.0
				rear = p - d.normalized() * pull
		out[i] = yaw(d)
	return out


## `pts` bowed out of their bends, up to WIDE m in the tightest: the back wheels cut them, and went over the kerb.
static func wide(pts: PackedVector3Array) -> PackedVector3Array:
	var out := pts.duplicate()
	for i in range(4, pts.size() - 4):
		var a := pts[i] - pts[i - 4]
		var bend := a.signed_angle_to(pts[i + 4] - pts[i], Vector3.UP) / (4.0 * STEP)
		out[i] = pts[i] + a.normalized().cross(Vector3.UP) * clampf(bend, -WIDE, WIDE)
	return out


## The bend from `line` into the axis that ends at `e`: the one circle that touches both, its middle on `side` (a unit vector) of `e`. [points from the line
## to `e`, the index on the line where it leaves it].
static func swing(line: PackedVector3Array, e: Vector3, side: Vector3) -> Array:
	var lo := 1.0
	var hi := 12.0
	var at := 0
	for _k in 24:
		var r := (lo + hi) / 2.0
		var near := INF
		for i in line.size():
			var d := line[i].distance_to(e + side * r)
			if d < near:
				near = d
				at = i
		if near > r:
			lo = r
		else:
			hi = r
	var c := e + side * lo
	var a := line[at] - c
	var all := a.signed_angle_to(e - c, Vector3.UP)
	var pts := PackedVector3Array()
	for i in 20:
		pts.append(c + (a.normalized() * lo).rotated(Vector3.UP, all * i / 19.0))
	return [pts, at]


## `a` in steps of STEP, level with its first point, its corners eased so the wheel has time to turn.
static func even(a: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array([a[0]])
	for p in a:
		p.y = out[0].y
		while out[-1].distance_to(p) > STEP:
			out.append(out[-1] + (p - out[-1]).normalized() * STEP)
	for _k in 3:
		var was := out.duplicate()
		for i in range(1, out.size() - 1):
			out[i] = (was[i - 1] + was[i] * 2.0 + was[i + 1]) / 4.0
	return out
