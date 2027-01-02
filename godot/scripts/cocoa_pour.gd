class_name CocoaPour
extends RefCounted
## Pouring a mug of cocoa, the rule of it: how far the kettle leans, what runs from its spout and is still in the air, and how full the mug is.
## Metres, seconds, and mugs of cocoa; (0, 0) is the middle of the mug's foot, x to the right, y up. No drawing, sound or game state: CocoaMug does those.

const STEP := 1.0 / 120.0
const RATE := 0.3       ## mugs a second at full flow
const GRAV := 9.8
const REST := 0.12      ## the kettle's lean (rad) while it waits
const LEAN := 0.82      ## and while it pours
const FLOWS := 0.35     ## it runs from this lean on
const READY := 0.95     ## s until the kettle hangs over the mug
const RIM := 0.106      ## m, the mug (Item_mug)
const INNER := 0.040    ## m, its inside's radius
const FLOOR := 0.016    ## the cocoa's top with nothing in it, ...
const FULL := 0.098     ## ... and full (fill 1)
const SPOUT := Vector3(0.24, 0.215, 0.0)   ## the kettle's lip, in its own model
const HOLDS := 1.01     ## more than this runs over

var tilt := REST
var slide := 0.0        ## 0 the kettle on the hearth, 1 in place
var landed := 0.0       ## mugs in the mug so far, spilled or not
var air: Array = []     ## falling lumps {x, y, vx, vy, r, v}
var hit := 0.0          ## 1 where the stream is landing, fading
var hit_x := 0.0
var t := 0.0
var _acc := 0.0
var _drop := 0.0


## The kettle over the mug: its spout stays by the mug as it tips, coming down to it.
static func kettle(lean: float) -> Transform3D:
	var k := smoothstep(REST, LEAN, lean)
	var b := Basis(Vector3.BACK, lean) * Basis(Vector3.UP, PI)
	return Transform3D(b, Vector3(lerpf(0.075, 0.056, k), RIM + lerpf(0.16, 0.075, k), 0.0) - b * SPOUT)


## The level the cocoa settles at once everything has landed: 0 empty, 1 full, more has gone over.
func fill() -> float:
	return landed


## The top of the cocoa, m from the mug's foot.
static func level(f: float) -> float:
	return lerpf(FLOOR, FULL, clampf(f, 0.0, HOLDS))


func spilled() -> float:
	return maxf(0.0, landed - HOLDS)


func flowing() -> bool:
	return slide >= 1.0 and tilt > FLOWS


## Nothing left to land.
func quiet() -> bool:
	return air.is_empty() and not flowing()


## `hold`: the player is pouring. `leave`: it is over, the kettle goes back to the hearth.
func step(dt: float, hold: bool, leave := false) -> void:
	_acc = minf(_acc + dt, 0.1)
	while _acc >= STEP:
		_acc -= STEP
		_tick(STEP, hold, leave)


func _tick(dt: float, hold: bool, leave: bool) -> void:
	t += dt
	slide = move_toward(slide, 0.0 if leave else 1.0, dt / READY)
	tilt = move_toward(tilt, LEAN if hold and slide >= 1.0 else REST, dt * (1.3 if hold else 2.8))
	hit = move_toward(hit, 0.0, dt * 6.0)
	if flowing():
		_drop += dt
		if _drop >= 1.0 / 60.0:
			_drop -= 1.0 / 60.0
			var flow := smoothstep(FLOWS - 0.1, LEAN, tilt)
			var lump := 1.0 + 0.16 * sin(t * 23.0) + 0.10 * sin(t * 41.0 + 1.0)   # it glugs: thick and thin
			var lip := kettle(tilt) * SPOUT
			air.append({"x": lip.x, "y": lip.y, "vx": -0.16 - 0.14 * flow, "vy": -0.05, "r": (0.0035 + 0.0045 * flow) * lump, "v": RATE / 60.0 * flow})
	else:
		_drop = 0.0
	var keep := []
	var top := level(landed)
	for b in air:
		b.vy -= GRAV * dt
		b.x += b.vx * dt
		if b.y < RIM:
			b.x = maxf(b.x, -INNER + b.r)
		b.y += b.vy * dt
		if b.y > top:
			keep.append(b)
		else:
			landed += b.v
			hit_x = b.x
			hit = 1.0
	air = keep
