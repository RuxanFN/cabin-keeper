class_name CozyCocoa
extends CozyCookie
## The cocoa pads, repainted (art revamp): a copper kettle that really tips (the whole kettle turns, cached per angle), a
## glass mug you watch fill with a foamy rising cocoa, a stream that thickens the further you tip and splashes, spills down
## the glass when it overflows, and steam; then marshmallows with little faces that tumble from a knitted mitten into the
## sliding mug and plop. Also every cookie pad (CozyCookie), so one CocoaPads `art` draws all five. Same game state as
## PadArt's pads; 1.0's 112x80 coordinates are doubled here.

const COCOA := [Color("2e160e"), Color("4a2818"), Color("6a3c22"), Color("8a5432"), Color("b07a50")]
const COPPER := [Color("3a1a12"), Color("6e3420"), Color("a8582c"), Color("d4843e"), Color("f0b070"), Color("ffe6bc")]
const GLASS := Color("3d3a52")      ## the empty inside of the glass, over the dark board
const MX := 124.0                   ## the pour mug
const TOP := 60.0
const BOT := 146.0
const IN_TOP := 66.0
const IN_BOT := 140.0

static var _kettles := {}
static var _mallows := {}
var _land_n := 0      ## marshmallows in the mug last frame, to splash the new one
var _left := -1
var _rel := 9.0       ## since the mitten let go
var _drip := 0.0
var _slosh := 9.0     ## seconds since the stream stopped: the cocoa wobbles
var _was_on := false
var _kick := 9.0      ## since a marshmallow landed: the cocoa and the others rock
const MELT := 5.0     ## seconds for a marshmallow to soften as far as it goes
const MELT_STEPS := 6


## Turns a small sprite about `pivot`, nearest pixel, into a square `size` image centred on the pivot.
static func turned(src: Image, ang: float, pivot: Vector2, size: int) -> Image:
	var out := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var ca := cos(ang)
	var sa := sin(ang)
	var h := size / 2.0
	for y in size:
		for x in size:
			var dx := x + 0.5 - h
			var dy := y + 0.5 - h
			var sx := int(floorf(ca * dx + sa * dy + pivot.x))
			var sy := int(floorf(-sa * dx + ca * dy + pivot.y))
			if sx >= 0 and sy >= 0 and sx < src.get_width() and sy < src.get_height():
				var c := src.get_pixel(sx, sy)
				if c.a > 0.0:
					out.set_pixel(x, y, c)
	return out


## Paints into a fresh small image with the usual brushes (they draw into `img`), then gives `img` back.
func _paint_sprite(w: int, h: int, painter: Callable) -> Image:
	var keep := img
	img = Image.create(w, h, false, Image.FORMAT_RGBA8)
	painter.call()
	var out := img
	img = keep
	return out


# ---------------------------------------------------------------- the kettle

const KPIV := Vector2(34, 38)   ## the kettle's middle, in its sprite
const KTIP := Vector2(72, 22)   ## the spout's lip


func _kettle_img(tilt: float) -> Image:
	var q := int(roundf(clampf(tilt, 0.0, 1.0) * 24.0))
	if _kettles.has(q):
		return _kettles[q]
	if not _kettles.has("up"):
		_kettles["up"] = _paint_sprite(80, 64, func() -> void:
			line(52, 40, KTIP.x, KTIP.y, P.ink, 9)   # the spout
			line(52, 40, KTIP.x, KTIP.y, COPPER[2], 5)
			line(53, 37, KTIP.x - 1, KTIP.y - 1, COPPER[4], 1)
			ell(KTIP.x, KTIP.y, 3, 2, P.ink)
			for y in range(8, 30):   # the bail handle: a wooden grip on a bent iron loop
				for x in range(10, 60):
					var d := Vector2((x + 0.5 - KPIV.x) / 24.0, (y + 0.5 - 30.0) / 22.0).length()
					if d > 0.88 and d <= 1.0:
						px(x, y, P.ink if d > 0.97 or d < 0.9 else P.iron3)
			rect(22, 6, 24, 6, P.ink)
			rect(23, 7, 22, 4, P.wood2)
			rect(23, 7, 22, 1, P.wood3)
			ell(KPIV.x, KPIV.y + 1, 26, 21, P.ink)   # the body
			dome(KPIV.x, KPIV.y, 24.5, 19.5, COPPER, 0.05)
			rect(int(KPIV.x) - 22, int(KPIV.y) + 12, 44, 2, COPPER[1])   # a seam band round the bottom
			rect(int(KPIV.x) - 20, int(KPIV.y) + 11, 40, 1, COPPER[3])
			ell(KPIV.x, KPIV.y - 15, 13, 5, P.ink)   # the lid and its knob
			dome(KPIV.x, KPIV.y - 15.5, 12, 4, COPPER)
			ell(KPIV.x, KPIV.y - 21, 4, 3, P.ink)
			dome(KPIV.x, KPIV.y - 21.5, 3, 2.5, [P.bark, P.wood, P.wood3])
			px(int(KPIV.x) - 13, int(KPIV.y) - 6, P.white)   # the window, caught in the copper
			px(int(KPIV.x) - 12, int(KPIV.y) - 7, P.white)
			px(int(KPIV.x) - 14, int(KPIV.y) - 4, COPPER[5])
		)
	var im := turned(_kettles["up"], q / 24.0 * 0.95, KPIV, 112)
	_kettles[q] = im
	return im


## Where the kettle stands and where its spout is, for a tilt.
static func kettle_at(tilt: float) -> Array:
	var c := Vector2(66, 34 + tilt * 6.0)
	var a := tilt * 0.95
	var d := KTIP - KPIV
	return [c, c + Vector2(cos(a) * d.x - sin(a) * d.y, sin(a) * d.x + cos(a) * d.y)]


# ---------------------------------------------------------------- the glass mug

func _mug_back(cx: float, top: float, bot: float, handle_right: bool) -> void:
	var hx := cx + (30.0 if handle_right else -30.0)
	for y in range(int(top + 12), int(top + 52)):   # the handle: a thick glass loop
		for x in range(int(hx - 12), int(hx + 12)):
			var d := Vector2((x + 0.5 - hx) / 11.0, (y + 0.5 - top - 32) / 19.0).length()
			if d <= 1.0 and d > 0.5 and ((x > cx + 25) if handle_right else (x < cx - 25)):
				px(x, y, P.ink if d > 0.88 or d < 0.6 else (P.ice if d < 0.7 else Color("6f8fa0")))
	ell(cx + 3, bot + 2, 30, 4, Color(P.ink, 0.4))
	rect(int(cx) - 27, int(top), 54, int(bot - top) + 1, P.ink)
	rect(int(cx) - 26, int(top) + 1, 52, int(bot - top) - 1, GLASS)


func _mug_front(cx: float, top: float, bot: float) -> void:
	var t0 := int(top)
	var b0 := int(bot)
	rect(int(cx) - 26, t0 + 1, 3, b0 - t0 - 1, Color(P.ice, 0.55))   # the walls, catching the light on the left
	rect(int(cx) + 23, t0 + 1, 3, b0 - t0 - 1, Color("6f8fa0", 0.6))
	rect(int(cx) - 26, b0 - 6, 52, 6, Color(P.ice, 0.5))   # the thick bottom
	rect(int(cx) - 24, b0 - 6, 48, 1, Color(P.white, 0.5))
	rect(int(cx) - 26, t0 + 1, 52, 2, Color(P.white, 0.75))   # the rim
	rect(int(cx) - 19, t0 + 8, 2, b0 - t0 - 20, Color(P.white, 0.4))   # long shines down the glass
	rect(int(cx) - 15, t0 + 12, 1, 18, Color(P.white, 0.3))
	rect(int(cx) + 18, t0 + 10, 1, 10, Color(P.white, 0.3))
	px(int(cx) - 27, t0, Color(0, 0, 0, 0))
	px(int(cx) + 26, t0, Color(0, 0, 0, 0))


## Cocoa from `fy` down to the glass bottom: darker at the walls, a foamy top that ripples when the stream hits.
## `bulge` pixels it stands up in the middle (a brim-full mug holds more than it should), `lean` the slosh from side to side.
func _cocoa(cx: float, fy: float, bot: float, t: float, stir: float, bulge := 0.0, lean := 0.0) -> void:
	var b0 := int(bot) - 6
	for x in range(int(cx) - 23, int(cx) + 23):
		var u := (x - cx) / 23.0
		var y0 := int(roundf(fy + sin(x * 0.45 + t * 14.0) * stir - bulge * (1.0 - u * u) + lean * u))
		if y0 >= b0:
			continue
		rect(x, y0, 1, b0 - y0, tone(COCOA, 0.75 - u * u * 0.5 - u * 0.15, x, y0))
		px(x, y0, P.cream if (x * 7 + int(t * 6.0)) % 5 else P.caramel)   # foam
		px(x, y0 + 1, COCOA[4] if (x + int(t * 4.0)) % 3 else P.cream)
		if (x * 13 + int(t * 3.0)) % 11 == 0:
			px(x, y0 - 1, Color(P.cream, 0.8))   # a bubble


# ---------------------------------------------------------------- pouring

func draw_pour(dt: float, PP: Dictionary, pouring: bool, t: float) -> void:
	if not ensure_base("pour"):
		paint_card()
		ell(MX, BOT + 4, 40, 8, P.plum)   # a knitted coaster
		ell(MX, BOT + 3, 38, 7, P.rose)
		ring(MX, BOT + 3, 34, 6, 1, P.blush)
		_mug_back(MX, TOP, BOT, true)
		store_base()
	begin()
	splash = COCOA[3]   # a hit in the mug splashes cocoa
	var lvl := func(f: float) -> float: return IN_BOT - clampf(f, 0.0, 1.06) * (IN_BOT - IN_TOP)
	var fill: float = PP.fill
	var tilt: float = PP.tilt
	var fy: float = lvl.call(minf(1.0, fill))
	var on: bool = pouring and tilt > 0.03 and fill < 1.06
	if _was_on and not on:
		_slosh = 0.0
	_was_on = on
	_slosh += dt
	var wob := exp(-_slosh * 3.4) * minf(1.0, fill * 2.0) if not on else 0.0   # it stops: one wide slosh, then smaller ones
	if fill > 0.0:
		var bulge := smoothstep(0.72, 1.0, fill) * 7.0   # the skin holds it up over the brim
		_cocoa(MX, fy, BOT, t, 1.0 if on else 0.0, bulge * (1.0 + 0.35 * wob * sin(_slosh * 19.0)), 4.5 * wob * cos(_slosh * 13.0))
		if bulge > 2.0:   # light on the bulge
			var gx := int(MX - 9 + 4.0 * wob * cos(_slosh * 13.0))
			rect(gx, int(fy - bulge * 0.85) + 2, 7, 1, Color(P.white, 0.7))
	var gy0: float = lvl.call(PP.g.y)   # the marks: an etched green band, a gold line for a perfect pour
	var gy1: float = lvl.call(PP.g.x)
	var py0: float = lvl.call(PP.p.y)
	var py1: float = lvl.call(PP.p.x)
	var i := int(MX) - 22
	while i < int(MX) + 22:
		px(i, int((py0 + py1) / 2.0), Color(P.gold, 0.85))
		i += 3
	_mug_front(MX, TOP, BOT)
	var mx0 := int(MX) + 46
	rect(mx0 - 1, int(gy0) - 1, 8, int(gy1 - gy0) + 2, P.ink)
	rect(mx0, int(gy0), 6, int(gy1 - gy0), P.sage)
	rect(mx0, int(py0) - 1, 6, maxi(2, int(py1 - py0)) + 2, P.gold)
	sprite(mx0 + 7, int((py0 + py1) / 2.0) - 3, ["..o", ".oa", "oaa", ".oa", "..o"], {"o": P.ink, "a": P.gold})
	if fill > 1.0:   # over the brim: it runs down the glass and puddles
		var over := clampf((fill - 1.0) / 0.06, 0.0, 1.0)
		for s in [-1, 1]:
			var x: int = int(MX) + s * 27
			var run := int(over * (BOT - TOP))
			rect(x - 1, int(TOP), 3, run, COCOA[2])
			rect(x, int(TOP), 1, run, COCOA[3])
			ell(x, int(TOP) + run, 2.5, 2, COCOA[2])
		ell(MX, BOT + 3, 20 + over * 18, 3 + over * 2, Color(COCOA[1], 0.9))
	var k := kettle_at(tilt)
	var kc: Vector2 = k[0]
	var tip: Vector2 = k[1]
	if on:   # the stream: thicker the further you tip, wobbling, splashing where it lands
		var w := 6 if tilt > 0.6 else (4 if tilt > 0.25 else 2)
		for y in range(int(tip.y), int(fy)):
			var f := (y - tip.y) / maxf(1.0, fy - tip.y)
			var x := int(tip.x + f * 3.0 + sin(t * 30.0 + y * 0.3) * 0.6 * f) - w / 2
			rect(x, y, w, 1, COCOA[2])
			px(x + w / 2, y, COCOA[4])
			if w > 2:
				px(x, y, COCOA[1])
		var sx := tip.x + 3.0
		ell(sx, fy, w + 3, 2, Color(P.cream, 0.8))
		if randf() < 0.5:
			emit(sx + randf_range(-3, 3), fy - 1, randf_range(-40, 40), randf_range(-70, -30), COCOA[3] if randf() < 0.7 else P.cream, 0.4, 320.0, 1, fy)
	elif pouring:
		_drip += dt
		if _drip > 0.45:   # a drip off the spout
			_drip = 0.0
			emit(tip.x, tip.y + 2, 0, 20, COCOA[2], 0.8, 260.0, 1, fy)
	var ki := _kettle_img(tilt)
	img.blend_rect(ki, Rect2i(0, 0, 112, 112), Vector2i(int(kc.x) - 56, int(kc.y) - 56))
	if not on:   # the kettle puffs a little steam at the spout while it waits
		for j in 3:
			var ph := fposmod(t * 0.8 + j * 0.33, 1.0)
			var r := 2.0 + ph * 4.0
			ell(tip.x + 4 + sin(ph * 5.0 + t) * 3.0, tip.y - 6 - ph * 22, r, r * 0.8, Color(P.white, 0.4 * sin(ph * PI)))
	if fill > 0.2:
		for j in 4:   # steam off the cocoa
			var ph := fposmod(t * 0.35 + j * 0.25, 1.0)
			var r := 2.5 + ph * 5.0
			ell(MX - 14 + j * 9 + sin(ph * 6.0 + j + t) * (2.0 + ph * 6.0), TOP - 4 - ph * 46, r, r * 0.8, Color(P.cream, 0.4 * sin(ph * PI)))
	draw_fx(dt)


# ---------------------------------------------------------------- marshmallows

## A marshmallow with a little face (toasted gold for the last one), turned to `ang`.
func _mallow_img(gold: bool, ang: float) -> Image:
	var q := int(roundf(fposmod(ang, TAU) / TAU * 16.0)) % 16
	var key := "%s%d" % [gold, q]
	if _mallows.has(key):
		return _mallows[key]
	var up := "up%s" % gold
	if not _mallows.has(up):
		_mallows[up] = _paint_sprite(20, 20, func() -> void:
			var side := [Color("c6a4ae"), Color("e6d0d4"), P.white] if not gold else [Color("a8642e"), Color("d49a55"), P.butter]
			rect(3, 6, 14, 11, P.ink)
			rect(2, 7, 16, 9, P.ink)
			for y in range(7, 16):
				for x in range(3, 17):
					px(x, y, tone(side, 0.85 - (x - 3) / 14.0 * 0.6 + (0.1 if y < 9 else 0.0), x, y))
			ell(10, 7, 7.5, 3.5, P.ink)
			ell(10, 6.5, 6.5, 2.6, P.butter if gold else P.white)
			if gold:
				ell(11, 6.5, 3.5, 1.5, P.caramel)   # toasted
			px(7, 11, P.ink)   # a face
			px(12, 11, P.ink)
			px(9, 12, P.ink)
			px(10, 12, P.ink)
			px(6, 12, P.blush if not gold else P.peach)
			px(13, 12, P.blush if not gold else P.peach)
			px(4, 8, P.white)
		)
	var im := turned(_mallows[up], q / 16.0 * TAU, Vector2(10, 10), 28)
	_mallows[key] = im
	return im


## Softening in the cocoa: `m` 0 fresh to 1 as soft as it gets, painted wider and flatter with a drooping foot, the same
## face on it, its eyes closing happily.
func _soft_mallow(x: float, y: float, gold: bool, ang: float, m: float) -> void:
	var q := int(m * MELT_STEPS)
	if q == 0:
		mallow(x, y, gold, ang)
		return
	var turn := int(roundf(fposmod(ang, TAU) / TAU * 32.0)) % 32
	var key := "%s%d m%d" % [gold, turn, q]
	if not _mallows.has(key):
		var f := q / float(MELT_STEPS)
		var hw := 7.0 + 3.5 * f
		var top := int(7 + 4 * f)
		var up := _paint_sprite(28, 20, func() -> void:
			var side := [Color("c6a4ae"), Color("e6d0d4"), P.white] if not gold else [Color("a8642e"), Color("d49a55"), P.butter]
			for pass_ in 2:
				for yy in range(top, 17):
					var w := hw + (2.0 * f if yy > 13 else 0.0)   # the foot spreads where it meets the cocoa
					for xx in range(int(14 - w) - 1 + pass_, int(14 + w) + 1 - pass_):
						px(xx, yy, P.ink if pass_ == 0 or yy == 16 else tone(side, 0.85 - (xx - 14 + w) / (w * 2.0) * 0.6, xx, yy))
			ell(14, top, hw + 0.5, 3.4, P.ink)
			ell(14, top - 0.4, hw - 0.5, 2.5, P.butter if gold else P.white)
			if gold:
				ell(15, top - 0.5, hw * 0.5, 1.4, P.caramel)
			var fy := top + 4
			for e in [10, 17]:
				px(e, fy, P.ink)
				if f > 0.4:   # content: the eyes go to little lines
					px(e + 1, fy, P.ink)
			px(13, fy + 1, P.ink)
			px(14, fy + 1, P.ink)
			px(8, fy + 1, P.blush if not gold else P.peach)
			px(19, fy + 1, P.blush if not gold else P.peach))
		_mallows[key] = turned(up, turn / 32.0 * TAU, Vector2(14, 10), 32)
	img.blend_rect(_mallows[key], Rect2i(0, 0, 32, 32), Vector2i(int(x) - 16, int(y) - 16))


func mallow(x: float, y: float, gold: bool, ang := 0.0) -> void:
	img.blend_rect(_mallow_img(gold, ang), Rect2i(0, 0, 28, 28), Vector2i(int(x) - 14, int(y) - 14))


func _mitten(x: float, y: float) -> void:
	ell(x, y - 4, 12, 11, P.ink)   # a knitted mitten with a cream cuff, the thumb to the side
	dome(x, y - 5, 10.5, 9.5, [P.plum, P.red, P.rose, P.blush])
	ell(x + 10, y - 2, 5, 4, P.ink)
	dome(x + 10, y - 2.5, 3.8, 3, [P.plum, P.red, P.rose])
	for j in 4:   # the knit
		for i in 5:
			px(int(x) - 7 + i * 3 + (j % 2), int(y) - 11 + j * 3, Color(P.plum, 0.5))
	rect(int(x) - 9, int(y) - 22, 18, 7, P.ink)
	rect(int(x) - 8, int(y) - 21, 16, 5, P.cream)
	for i in 4:
		px(int(x) - 7 + i * 4, int(y) - 19, P.blush)
	twinkle(int(x) - 2, int(y) - 5, 1, P.white)   # a snowflake stitched on


func draw_drop(dt: float, D: Dictionary, live: bool, mug: float, t: float) -> void:
	if not ensure_base("drop"):
		paint_card()
		rect(10, 144, 204, 10, P.ink)   # the wooden tray
		rect(11, 145, 202, 8, P.wood)
		rect(11, 145, 202, 2, P.wood3)
		rect(11, 151, 202, 2, P.bark)
		store_base()
	begin()
	splash = COCOA[3]   # a hit in the mug splashes cocoa
	var mx := mug * 2.0
	var top := 100.0
	var bot := 144.0
	_mug_back(mx, top, bot, false)
	_kick += dt
	var rock := exp(-_kick * 3.5)
	_cocoa(mx, top + 6, bot, t, 0.4 + rock, 0.0, rock * 3.0 * cos(_kick * 14.0))
	for m in D.in_mug:   # melted cream spreads on top and trails down into the cocoa behind the glass
		var k := clampf(float(m.get("wet", 0.0)) / MELT, 0.0, 1.0)
		var cream: Color = P.butter if m.gold else P.white
		var cx := mx + float(m.off) * 2.0
		for x in range(int(maxf(cx - 5 - k * 13, mx - 22)), int(minf(cx + 5 + k * 13, mx + 22))):
			rect(x, int(top) + 6, 1, 2 + int(k * 5.0 * (0.6 + 0.4 * sin(x * 0.9 + t))), Color(cream, 0.3 + 0.55 * k))
		for j in 3:
			var ln := int(k * (12 + j * 5))
			for yy in ln:
				var sx := int(cx - 7 + j * 7 + sin(yy * 0.35 + t * 1.5 + j * 2.0) * 2.0)
				if absf(sx - mx) < 22:
					px(sx, int(top) + 9 + yy, Color(cream, 0.6 * (1.0 - yy / float(ln))))
	_mug_front(mx, top, bot)
	if D.in_mug.size() > _land_n:   # a plop: cocoa splashes out
		var m: Dictionary = D.in_mug[D.in_mug.size() - 1]
		for i in 7:
			emit(m.x * 2.0, top + 2, randf_range(-50, 50), randf_range(-110, -50), COCOA[3] if i % 3 else P.cream, 0.6, 360.0, 1, bot)
		_punch = 0.0
		_punch_amp = 0.03 if m.gold else 0.015
		_kick = 0.0
	_land_n = D.in_mug.size()
	for i in D.in_mug.size():
		var m: Dictionary = D.in_mug[i]
		var wet: float = float(m.get("wet", 0.0)) + dt
		m["wet"] = wet
		var dunk := 9.0 * exp(-wet * 4.0) * cos(wet * 11.0)   # ducks under, pops up, bobs to rest
		var nudge := rock * 2.5 * sin(_kick * 14.0 + i * 2.0) if i < D.in_mug.size() - 1 else 0.0
		_soft_mallow(mx + float(m.off) * 2.0, top + 2 + sin(t * 3.0 + i) * 1.2 + dunk + nudge, m.gold, sin(t * 2.0 + i) * 0.15 + nudge * 0.06, clampf(wet / MELT, 0.0, 1.0))
	for m in D.fall:
		if not m.get("in", false):
			mallow(m.x * 2.0, m.y * 2.0, m.gold, 0.0 if m.done else t * 7.0 + float(m.x))
	if _left >= 0 and D.left < _left:
		_rel = 0.0
	_left = D.left
	_rel += dt
	if live and D.left > 0:
		var g: bool = D.gold and D.left == 1
		var hx: float = D.hx * 2.0
		ell(hx, top + 3, 7, 2, Color(P.ink, 0.35))   # where it will land
		var y := 40
		while y < 94:
			px(int(hx), y + int(t * 20.0) % 6, Color(P.cream, 0.45))
			y += 6
		mallow(hx, 33, g, sin(t * 3.0) * 0.12)
		_mitten(hx, 22 - maxf(0.0, 4.0 - _rel * 20.0))
		if g:
			twinkle(int(hx) + 9, 22, 1 if int(t * 6.0) % 2 else 2, P.gold)
	for i in int(D.left):
		mallow(W - 16 - i * 18, 14, false)
	draw_fx(dt)
