class_name SkiChair
extends RefCounted
## One lift chair hanging from its grip: a damped pendulum along the cable and across it, and the cable's give under a load. Numbers only
## (check_ski.gd `_swing`); ski_lift.gd moves the models. Our own small steps, not rigid bodies: those jitter on a moving cable.

const LONG := 2.2        ## m from the grip to the seat
const G := 9.8
const STEP := 1.0 / 120.0
const MOST := 0.1        ## s made up in one call, so a freeze does not throw it about
const PITCH := 0.5       ## rad, the stops: never into a tower
const ROLL := 0.35
const DIP := 0.25        ## m the cable gives under the keeper

var pitch := 0.0         ## along the cable, forward positive
var roll := 0.0          ## across it
var drop := 0.0
var pitch_speed := 0.0
var roll_speed := 0.0
var drop_speed := 0.0
var _left := 0.0


## `pull`: the grip's acceleration along the cable, m/s2. `wind`: along and across, m/s, in the chair's own space. `load`: 0 empty to 1.
## `lean`: the walk keys, x across, y along. `turn`: the pull of a bend toward its middle, m/s2, to the left positive.
func step(dt: float, pull: float, wind: Vector2, load: float, lean: Vector2, turn := 0.0) -> void:
	_left = minf(_left + dt, MOST)
	var drag := 0.13 + 0.10 * load
	var gust := wind * wind.abs() * 0.048 / LONG * (1.0 - 0.5 * load)
	while _left >= STEP - 1e-9:
		_left -= STEP
		var p := _swing(pitch, pitch_speed, -pull / LONG * cos(pitch) + gust.x + 0.30 * lean.y, PITCH, drag)
		pitch = p.x
		pitch_speed = p.y
		var r := _swing(roll, roll_speed, gust.y - turn / LONG * cos(roll) + 0.30 * lean.x, ROLL, drag)
		roll = r.x
		roll_speed = r.y
		drop_speed += STEP * (-30.0 * (drop - DIP * load) - 3.0 * drop_speed)
		drop += drop_speed * STEP


## One small step of one axis: its new angle and speed. Past four fifths of the stop it meets a soft buffer.
static func _swing(a: float, v: float, push: float, stop: float, drag: float) -> Vector2:
	v += STEP * (-(G / LONG) * sin(a) - drag * v - 0.35 * v * absf(v) + push)
	var over := absf(a) - stop * 0.8
	if over > 0.0:
		v -= STEP * (signf(a) * over * 90.0 + v * 6.0 * over / (stop * 0.2))
	a += v * STEP
	if absf(a) > stop:
		return Vector2(signf(a) * stop, 0.0)
	return Vector2(a, v)


## A jolt: a tower's wheels under the grip, someone sitting down, the first pull.
func knock(k: float) -> void:
	pitch_speed += 0.35 * k
	roll_speed += 0.12 * k * (1.0 if roll_speed >= 0.0 else -1.0)
	drop_speed += 0.4 * k


## Where the chair's model goes; its front is +Z, the way it travels. `give`: how much of the drop
## shows, 0 where a tower holds the cable.
func pose(grip: Transform3D, give := 1.0) -> Transform3D:
	return Transform3D(grip.basis * Basis(Vector3.RIGHT, -pitch) * Basis(Vector3.BACK, roll), grip.origin + Vector3.DOWN * drop * give)
