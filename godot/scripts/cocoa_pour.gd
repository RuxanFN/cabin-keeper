class_name CocoaPour
extends RefCounted
## The cocoa in the pour pad: the kettle's lean, thick blobs falling from the spout, and what is in the mug, as a row of
## columns that pass cocoa to their neighbours (so it piles up where it lands, sloshes and settles, and none is lost).
## Coordinates are CozyPad's 224 x 160 pixels. No drawing, sound or game state: CozyCocoa paints it, CocoaPads runs it.

const MX := 140.0       ## the middle of the mug
const HALF := 30        ## half the inside's width
const RIM := 62.0
const IN_TOP := 66.0    ## the level of a full mug (fill 1)
const IN_BOT := 142.0
const ROUND := 12.0     ## the inside's rounded corners
const COLS := HALF      ## columns 2 px wide
const STEP := 1.0 / 120.0
const RATE := 0.3       ## mugs a second at full flow
const WAVE := 85.0      ## how fast a heap spreads, px/s; thick, so slower than water
const DAMP := 2.6
const GRAV := 480.0
const REST := 0.12      ## the kettle's lean while it waits
const LEAN := 0.82      ## and while it pours
const FLOWS := 0.35     ## it runs from this lean on

var h := PackedFloat32Array()      ## cocoa in each column, px
var q := PackedFloat32Array()      ## flow from each column to the next, px2/s
var air: Array = []                ## falling blobs {x, y, vx, vy, r, v}
var spill: Array = []              ## blobs over the rim {x, y, vx, vy, r}
var foam: Array = []               ## froth on top {x, r}
var tilt := REST
var slide := 0.0                   ## 0 off the pad, 1 in place
var landed := 0.0                  ## px2 in the mug so far, spilled or not
var puddle := 0.0                  ## px2 on the coaster
var splash_x := -1.0               ## where a blob landed in the last step(), or -1
var hit := 0.0                     ## 1 where the stream is landing, fading
var hit_x := MX
var t := 0.0
var _bed := PackedFloat32Array()
var _acc := 0.0
var _drop := 0.0


func _init() -> void:
	h.resize(COLS)
	q.resize(COLS)
	_bed.resize(COLS)
	for i in COLS:
		_bed[i] = bed(col_x(i) - MX)


static func col_x(i: int) -> float:
	return MX - HALF + i * 2 + 1.0


## How far the rounded bottom rises above IN_BOT, `dx` from the middle.
static func bed(dx: float) -> float:
	var e := maxf(0.0, absf(dx) - (HALF - ROUND))
	return ROUND - sqrt(maxf(0.0, ROUND * ROUND - e * e))


## Cocoa needed for a level mug, px2, for a fill of 0 to 1 (and past it).
func volume(fill: float) -> float:
	var v := 0.0
	for b in _bed:
		v += maxf(0.0, fill * (IN_BOT - IN_TOP) - b) * 2.0
	return v


## The level the cocoa settles at once everything has landed: 0 empty, 1 full, more has gone over.
func fill() -> float:
	var lo := 0.0
	var hi := 2.0
	for i in 16:
		var mid := (lo + hi) * 0.5
		if volume(mid) < landed:
			lo = mid
		else:
			hi = mid
	return hi if landed > 0.0 else 0.0


## A still mug at this level (checks and screenshots).
func set_fill(f: float) -> void:
	landed = volume(f)
	q.fill(0.0)
	for i in COLS:
		h[i] = maxf(0.0, f * (IN_BOT - IN_TOP) - _bed[i])


static func level_y(f: float) -> float:
	return IN_BOT - f * (IN_BOT - IN_TOP)


## The top of the cocoa at `x`, smoothed between columns.
func surface(x: float) -> float:
	var f := clampf((x - MX + HALF - 1.0) / 2.0, 0.0, COLS - 1.0)
	var i := int(f)
	var j := mini(i + 1, COLS - 1)
	return IN_BOT - lerpf(h[i] + _bed[i], h[j] + _bed[j], f - i)


func flowing() -> bool:
	return slide >= 1.0 and tilt > FLOWS


## Nothing left to land.
func quiet() -> bool:
	return air.is_empty() and not flowing()


## `hold`: the player is pouring. `leave`: it is over, the kettle goes back out of the picture.
func step(dt: float, hold: bool, leave := false) -> void:
	splash_x = -1.0
	_acc = minf(_acc + dt, 0.1)
	while _acc >= STEP:
		_acc -= STEP
		_tick(STEP, hold, leave)


func _tick(dt: float, hold: bool, leave: bool) -> void:
	t += dt
	slide = move_toward(slide, 0.0 if leave else 1.0, dt * (4.5 if leave else 3.6))
	tilt = move_toward(tilt, LEAN if hold and slide >= 1.0 else REST, dt * (1.3 if hold else 2.8))
	hit = move_toward(hit, 0.0, dt * 6.0)
	if flowing():
		_drop += dt
		if _drop >= 1.0 / 60.0:
			_drop -= 1.0 / 60.0
			var flow := smoothstep(FLOWS - 0.1, LEAN, tilt)
			var lump := 1.0 + 0.22 * sin(t * 23.0) + 0.14 * sin(t * 41.0 + 1.0)   # it glugs: thick and thin
			var tip: Vector2 = CozyCocoa.kettle_at(tilt)[1]
			air.append({"x": tip.x + 1.0, "y": tip.y, "vx": 34.0 + 22.0 * flow, "vy": 16.0, "r": (2.2 + 2.0 * flow) * lump,
				"v": volume(1.0) * RATE / 60.0 * flow})
	else:
		_drop = 0.0
	var keep := []
	for b in air:
		b.vy += GRAV * dt
		b.x = clampf(b.x + b.vx * dt, 0.0, MX + HALF - 3.0)
		b.y += b.vy * dt
		if b.y < surface(b.x):
			keep.append(b)
		else:
			_land(b)
	air = keep
	_flow(dt)
	keep = []
	for b in spill:
		b.vy += GRAV * 0.8 * dt
		b.x += b.vx * dt
		b.y += b.vy * dt
		if b.y < 151.0:
			keep.append(b)
		else:
			puddle += b.r * b.r * PI
	spill = keep
	for n in foam.size():   # carried by the slosh, slowly spreading over the whole top
		var f: Dictionary = foam[n]
		f.x = move_toward(f.x, MX - HALF + 3.0 + fmod(n * 0.618, 1.0) * (HALF * 2 - 6.0), dt * 12.0)
		var i := clampi(int((f.x - MX + HALF) / 2.0), 0, COLS - 1)
		f.x = clampf(f.x + q[i] / maxf(h[i], 8.0) * dt * 1.5, MX - HALF + f.r, MX + HALF - f.r)


func _land(b: Dictionary) -> void:
	landed += b.v
	splash_x = b.x
	hit_x = b.x
	hit = 1.0
	var c := clampi(int((b.x - MX + HALF) / 2.0), 0, COLS - 1)
	var a := maxi(0, c - 2)
	var z := mini(COLS - 1, c + 2)
	for i in range(a, z + 1):
		h[i] += b.v / (2.0 * (z - a + 1))
		q[i] += b.v * 4.5   # it lands moving to the right, and pushes the rest that way
	if foam.size() < 22 and fmod(t, 0.11) < 0.018:
		foam.append({"x": b.x + sin(t * 57.0) * 5.0, "r": 1.6 + 1.2 * absf(sin(t * 31.0))})


func _flow(dt: float) -> void:
	var k := WAVE * WAVE * 0.5 * dt
	var damp := exp(-DAMP * dt)
	for i in COLS - 1:
		q[i] = (q[i] + k * (h[i] + _bed[i] - h[i + 1] - _bed[i + 1])) * damp
		if q[i] > 0.0:   # a column can only give what it has (half to each side)
			q[i] = minf(q[i], h[i] / dt)
		else:
			q[i] = maxf(q[i], -h[i + 1] / dt)
	q[COLS - 1] = 0.0
	for i in COLS - 1:
		h[i] -= q[i] * dt * 0.5
		h[i + 1] += q[i] * dt * 0.5
	for e in [0, COLS - 1]:   # over the rim: the skin holds a little, then it goes
		var over := h[e] + _bed[e] - (IN_BOT - RIM + 1.0)
		if over > 2.0:
			h[e] -= over
			var s := -1.0 if e == 0 else 1.0
			spill.append({"x": MX + s * (HALF + 4.0), "y": RIM - 1.0, "vx": s * (24.0 + 16.0 * absf(sin(t * 37.0))),
				"vy": -40.0 - 30.0 * absf(sin(t * 53.0)), "r": clampf(sqrt(over * 2.0 / PI) * 1.9, 2.4, 4.0)})
