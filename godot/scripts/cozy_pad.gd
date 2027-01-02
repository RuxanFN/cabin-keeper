class_name CozyPad
extends RefCounted
## The revamped mini-game pad (art revamp, 2026-12): a 224 x 160 hand-painted canvas, twice 1.0's 112 x 80, shown in the same
## place and at the same screen size as PadFrame. One look for every pad: the shared warm palette `P`, one light from the top
## left, deep plum outlines instead of black, and Bayer-dithered shading ramps instead of flat fills.
## Pads extend this: paint what never moves into `base` once (`ensure_base`), then each frame `begin()` copies it back and
## the moving parts are painted on top, then `present` puts it on screen with its label. Bursts, the miss shake and the
## slide-in work like PadArt's.

const W := 224
const H := 160
const P := {
	"ink": Color("2a1b2e"), "plum": Color("45293f"), "plum2": Color("6b3d5a"), "mauve": Color("9a6a85"),
	"bark": Color("4a2f28"), "wood": Color("7a4e34"), "wood2": Color("a06a44"), "wood3": Color("c8925e"),
	"caramel": Color("c08552"), "butter": Color("f2c46d"), "gold": Color("ffd86b"), "cream": Color("fff1d6"),
	"white": Color("fff9ee"), "rose": Color("e8828a"), "blush": Color("f4b3a8"), "red": Color("c8524a"),
	"orange": Color("f07a2e"), "peach": Color("f7a86b"), "moss": Color("6e9a4f"), "sage": Color("a8c98a"),
	"leaf": Color("4f7a3c"), "teal": Color("2f4b57"), "dteal": Color("5e8c93"), "ice": Color("a9d3d6"),
	"snow": Color("e3eef0"), "soot": Color("2e2629"), "iron": Color("4a4048"), "iron2": Color("6e6470"),
	"iron3": Color("9a8f98"), "iron4": Color("c9bfc4"),
}
const COPPER := [Color("3a1a12"), Color("6e3420"), Color("a8582c"), Color("d4843e"), Color("f0b070"), Color("ffe6bc")]   ## coffee and syrup pans
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const LIGHT := Vector3(-0.45, -0.55, 0.70)   ## from the top left, toward the viewer

var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
var base := Image.create(W, H, false, Image.FORMAT_RGBA8)
var _base_key := ""
var _tex: ImageTexture
var fx: Array = []
var _shake := 9.0
var _in := 9.0
var shown := false


static func dith(x: int, y: int) -> float:
	return (BAYER[(x & 3) + (y & 3) * 4] + 0.5) / 16.0


## Picks from a dark-to-light ramp at s (0..1), dithered between neighbouring tones so shading reads smooth in big pixels.
static func tone(ramp: Array, s: float, x: int, y: int) -> Color:
	var f := clampf(s, 0.0, 1.0) * (ramp.size() - 1)
	var i := int(floorf(f + dith(x, y)))   # whole steps stay flat; only the in-betweens dither
	return ramp[clampi(i, 0, ramp.size() - 1)]


# ---------------------------------------------------------------- the canvas

## True (and paints nothing) when `key` matches what `base` already holds; otherwise clears `img` for a fresh base.
func ensure_base(key: String) -> bool:
	if key == _base_key:
		return true
	_base_key = key
	img.fill(Color(0, 0, 0, 0))
	return false


func store_base() -> void:
	base.copy_from(img)


func begin() -> void:
	if not shown:
		shown = true
		_in = 0.0
	img.copy_from(base)
	splash = Color(0, 0, 0, 0)   # a pad over liquid sets it again after this


func hide() -> void:
	_perfect_chain = 0
	shown = false
	fx.clear()
	parts.clear()
	_star_n = -1
	_stop = 0.0
	_stop_next = 0.0


func px(x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= W or y >= H or c.a <= 0.0:
		return
	if c.a >= 1.0:
		img.set_pixel(x, y, c)
	else:
		img.set_pixel(x, y, img.get_pixel(x, y).blend(c))


func rect(x: int, y: int, w: int, h: int, c: Color) -> void:
	var x0 := maxi(x, 0)
	var y0 := maxi(y, 0)
	var x1 := mini(x + w, W)
	var y1 := mini(y + h, H)
	if x1 <= x0 or y1 <= y0:
		return
	if c.a >= 1.0:
		img.fill_rect(Rect2i(x0, y0, x1 - x0, y1 - y0), c)
		return
	for yy in range(y0, y1):
		for xx in range(x0, x1):
			px(xx, yy, c)


func ell(cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	for y in range(int(floorf(cy - ry)), int(ceilf(cy + ry)) + 1):
		var dy := (y + 0.5 - cy) / ry
		if absf(dy) > 1.0:
			continue
		var hw := rx * sqrt(1.0 - dy * dy)
		var x0 := int(roundf(cx - hw))
		rect(x0, y, int(roundf(cx + hw)) - x0, 1, c)


## A ring between two ellipses (outer rx, ry and `w` pixels in).
func ring(cx: float, cy: float, rx: float, ry: float, w: float, c: Color) -> void:
	for y in range(int(floorf(cy - ry)), int(ceilf(cy + ry)) + 1):
		for x in range(int(floorf(cx - rx)), int(ceilf(cx + rx)) + 1):
			var a := Vector2((x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry).length_squared()
			var b := Vector2((x + 0.5 - cx) / maxf(rx - w, 0.5), (y + 0.5 - cy) / maxf(ry - w, 0.5)).length_squared()
			if a <= 1.0 and b > 1.0:
				px(x, y, c)


## A rounded bump (a dome seen from above, lit from the top left) shaded along `ramp`; `bias` lifts or sinks it.
func dome(cx: float, cy: float, rx: float, ry: float, ramp: Array, bias := 0.0) -> void:
	for y in range(int(floorf(cy - ry)), int(ceilf(cy + ry)) + 1):
		for x in range(int(floorf(cx - rx)), int(ceilf(cx + rx)) + 1):
			var nx := (x + 0.5 - cx) / rx
			var ny := (y + 0.5 - cy) / ry
			var r2 := nx * nx + ny * ny
			if r2 > 1.0:
				continue
			var s := Vector3(nx, ny, sqrt(1.0 - r2)).dot(LIGHT) * 0.6 + 0.45 + bias
			px(x, y, tone(ramp, s, x, y))


func line(x0: float, y0: float, x1: float, y1: float, c: Color, w := 1) -> void:
	var n := int(maxf(absf(x1 - x0), absf(y1 - y0))) + 1
	var o := (w - 1) / 2
	for i in n + 1:
		var f := float(i) / n
		var x := int(roundf(lerpf(x0, x1, f)))
		var y := int(roundf(lerpf(y0, y1, f)))
		if w == 1:
			px(x, y, c)
		else:
			rect(x - o, y - o, w, w, c)


## A four-point twinkle, the cute sparkle used everywhere.
func twinkle(x: int, y: int, r: int, c: Color) -> void:
	px(x, y, c)
	for i in range(1, r + 1):
		var a := c if i < r else Color(c, c.a * 0.55)
		px(x + i, y, a)
		px(x - i, y, a)
		px(x, y + i, a)
		px(x, y - i, a)
	if r >= 3:
		var d := Color(c, c.a * 0.5)
		for s in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			px(x + s.x, y + s.y, d)


## A small sprite from rows of characters, `key` mapping each character to a colour (anything else is see-through).
func sprite(x: int, y: int, rows: Array, key: Dictionary) -> void:
	for j in rows.size():
		var row: String = rows[j]
		for i in row.length():
			var ch := row[i]
			if key.has(ch):
				px(x + i, y + j, key[ch])


## The star row (how many stars the dish has so far): plump gold stars with a shine, empty ones in plum. A newly earned
## star hops up white-hot, lands with a squash and throws sparkles; now and then a glint runs along the earned ones.
func stars(x: int, y: int, n: int, of: int) -> void:
	var shape := ["......o......", ".....oxo.....", ".....oxo.....", "....oxxxo....", "ooooxxxxxoooo", "oxxxxxxxxxxxo",
		".oxxxxxxxxxo.", "..oxxxxxxxo..", "..oxxxxxxxo..", ".oxxxxoxxxxo.", ".oxxxo.oxxxo.", "oxxoo...ooxxo", "ooo.......ooo"]
	if _star_n >= 0 and n > _star_n:
		_star_t = 0.0
		_punch = 0.0
		_punch_amp = 0.035
		var c := Vector2(x + (n - 1) * 15 + 6, y + 6)
		for i in 6:
			var a := i * TAU / 6.0 - PI / 2.0
			emit(c.x, c.y, cos(a) * 70.0, sin(a) * 55.0 - 20.0, P.gold if i % 2 else P.white, 0.55, 120.0, 1, INF, "star", 4.0)
	_star_n = n
	for i in of:
		var on := i < n
		var sx := x + i * 15
		var sy := y
		var fresh := on and i == n - 1 and _star_t < 0.5
		var rows := shape
		if fresh:   # the hop: up and back down, then a squash where it lands
			var hk := _star_t / 0.5
			sy -= int(roundf(sin(minf(hk / 0.7, 1.0) * PI) * 7.0))
			if hk > 0.7 and hk < 0.86:
				rows = shape.slice(0, 2) + shape.slice(3)   # one row shorter for a moment: it lands
				sy += 1
		sprite(sx, sy, rows, {"o": P.ink, "x": (P.white if fresh and _star_t < 0.12 else P.gold) if on else P.plum})
		if on:
			sprite(sx, sy + rows.size() - 2, ["..bb.....bb.."], {"b": P.caramel})
			px(sx + 5, sy + 4, P.white)
			px(sx + 4, sy + 5, P.white)
			px(sx + 5, sy + 5, P.cream)
			if fposmod(_in - i * 0.09, 3.0) < 0.18:   # the glint running along the row
				twinkle(sx + 8, sy + 4, 2, P.white)
		else:
			px(sx + 5, sy + 5, P.plum2)
			px(sx + 4, sy + 6, P.plum2)


## The board every pad sits on: warm planks with grain, firelight from the bottom left, a dithered vignette, rounded
## corners and a cream rim lit along the top.
func paint_card() -> void:
	var ramp := [P.ink, P.bark, Color("5e3b2d"), P.wood]
	for y in H:
		var plank := int(y / 40.0)
		var seam := y % 40 == 0
		for x in W:
			var u := (x + 0.5) / W
			var v := (y + 0.5) / H
			var g := sin(x * 0.11 + plank * 7.0 + sin(x * 0.031 + plank) * 3.0 + y * 0.9) * 0.5 + 0.5   # wood grain
			var s := 0.55 + (g - 0.5) * 0.18
			s += pow(1.0 - u, 2.0) * (v * 0.6 + 0.2) * 0.35   # firelight from the bottom left
			var e := maxf(absf(u - 0.5) * 2.0, absf(v - 0.5) * 2.0)
			s -= smoothstep(0.62, 1.0, e) * 0.45
			var c: Color = P.ink if seam else tone(ramp, s, x, y)
			if not seam and y % 40 == 1:
				c = c.lightened(0.08)   # the lit edge of each plank
			img.set_pixel(x, y, c)
	for plank in 4:   # nail heads
		for x in [10, W - 11]:
			var y := plank * 40 + 20
			px(x, y, P.iron)
			px(x - 1, y - 1, P.iron3)
	paint_rim()


## Rounded corners and the cream rim lit along the top, over whatever board a pad painted.
func paint_rim() -> void:
	var corners := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 1)]
	for c in corners:
		for m in [Vector2i(c.x, c.y), Vector2i(W - 1 - c.x, c.y), Vector2i(c.x, H - 1 - c.y), Vector2i(W - 1 - c.x, H - 1 - c.y)]:
			img.set_pixel(m.x, m.y, Color(0, 0, 0, 0))
	for x in range(3, W - 3):   # the rim
		img.set_pixel(x, 0, P.ink)
		img.set_pixel(x, H - 1, P.ink)
		img.set_pixel(x, 1, P.cream.darkened(0.25))
		img.set_pixel(x, H - 2, P.bark)
	for y in range(3, H - 3):
		img.set_pixel(0, y, P.ink)
		img.set_pixel(W - 1, y, P.ink)
		img.set_pixel(1, y, P.wood2.darkened(0.2))
		img.set_pixel(W - 2, y, P.bark)
	for c in [Vector2i(2, 1), Vector2i(1, 2), Vector2i(W - 3, 1), Vector2i(W - 2, 2), Vector2i(2, H - 2), Vector2i(1, H - 3), Vector2i(W - 3, H - 2), Vector2i(W - 2, H - 3)]:
		img.set_pixel(c.x, c.y, P.ink)


# ---------------------------------------------------------------- motion

## A damped spring for anything that should settle with a little overshoot (needles, markers): returns [position, velocity].
static func spring(pos: float, vel: float, target: float, dt: float, stiff := 220.0, damp := 13.0) -> Array:
	dt = minf(dt, 0.05)
	vel += ((target - pos) * stiff - vel * damp) * dt
	return [pos + vel * dt, vel]


## A particle: flies with gravity `g`, bounces off `floor_y` (losing most of its speed), fades over `life` seconds; `drag`
## slows it in the air, so a burst flies out fast and then floats.
## kind: "px" a square of `size` that shrinks as it fades, "tw" a twinkle that blinks out, "puff" a soft growing blob,
## "heart" and "star" little outlined sprites that shrink through three sizes.
func emit(x: float, y: float, vx: float, vy: float, c: Color, life: float, g := 160.0, size := 1, floor_y := INF, kind := "px", drag := 0.0) -> void:
	parts.append({"x": x, "y": y, "vx": vx, "vy": vy, "c": c, "life": life, "t": 0.0, "g": g, "s": size, "fl": floor_y, "k": kind, "d": drag})


## A ring of sparks thrown out from (x, y).
func sparks(x: float, y: float, n: int, speed: float, cols: Array, life := 0.55, g := 140.0) -> void:
	for i in n:
		var a := i * TAU / n + randf() * 0.5
		var sp := speed * (0.6 + randf() * 0.6)
		emit(x, y, cos(a) * sp, sin(a) * sp * 0.75 - speed * 0.25, cols[i % cols.size()], life * (0.7 + randf() * 0.5), g, 2 if randf() < 0.5 else 1, INF, "tw" if i % 3 == 0 else "px", 2.0)


const HEART := [[".oo.oo.", "oaboaao", "oaaaaao", ".oaaao.", "..oao..", "...o..."], [".o.o.", "oaoao", "oaaao", ".oao.", "..o.."], [".a.", "aaa", ".a."]]
const STAR := [["...o...", "..oao..", "ooabaoo", "oaaaaao", ".oaaao.", ".oaoao.", ".o...o."], ["..o..", ".oao.", "oaaao", ".oao.", ".o.o."], [".a.", "aaa", ".a."]]


func draw_parts(dt: float) -> void:
	var keep := []
	for q in parts:
		q.t += dt
		if q.t >= q.life:
			continue
		keep.append(q)
		q.vy += q.g * dt
		if q.d > 0.0:
			var f := exp(-q.d * dt)
			q.vx *= f
			q.vy *= f
		q.x += q.vx * dt
		q.y += q.vy * dt
		if q.y > q.fl and q.vy > 0.0:   # a bounce, then it settles
			q.y = q.fl
			q.vy *= -0.32
			q.vx *= 0.55
		var k: float = 1.0 - q.t / q.life
		var c := Color(q.c, float(q.c.a) * minf(1.0, k * 2.0))
		match q.k:
			"tw":
				if k > 0.3 or int(q.t * 20.0) % 2 == 0:   # blinks out
					twinkle(int(q.x), int(q.y), 2 if k > 0.5 else 1, c)
			"puff":
				var r: float = 1.5 + q.t * 6.0
				ell(q.x, q.y, r, r * 0.8, Color(c, c.a * 0.5))
			"heart", "star":
				var sz := 0 if k > 0.55 else (1 if k > 0.25 else 2)
				var rows: Array = (HEART if q.k == "heart" else STAR)[sz]
				var w: int = (rows[0] as String).length()
				sprite(int(q.x) - w / 2, int(q.y) - rows.size() / 2, rows, {"o": P.ink, "a": q.c, "b": P.white})
			_:
				var s: int = maxi(1, int(ceilf(q.s * minf(1.0, k * 1.6))))   # shrinks as it fades
				rect(int(q.x) - s / 2, int(q.y) - s / 2, s, s, c)
	parts = keep


# ---------------------------------------------------------------- bursts

const WORDS := {"perfect": "PERFECT!", "good": "NICE!", "miss": "OOPS"}
## a 3 x 5 pixel font, only the letters the words need
const F3 := {"P": "110101110100100", "E": "111100110100111", "R": "110101110101101", "F": "111100110100100",
	"C": "011100100100011", "T": "111010010010010", "!": "010010010000010", "N": "110101101101101", "I": "111010010010111",
	"O": "010101101101010", "S": "011100010001110"}

var splash := Color(0, 0, 0, 0)   ## a pad over liquid sets its colour: a hit there splashes the broth instead of ringing
var _stop := 0.0                  ## hit-stop: the picture holds this long on a hit's first frame
var _perfect_chain := 0
var _stop_next := 0.0


## A hit. Perfect: a white impact star, gold hearts and stars thrown up, a bouncy PERFECT!, a hit-stop and a squash of the
## pad. Good: a smaller star, a few sage sparkles and NICE!. Miss: a soft grey cloud puffs up, OOPS wobbles, the pad shakes.
## Over liquid (`splash`), a hit also throws a crown of drops and leaves a broken ripple in the broth's own colour.
func burst(x: float, y: float, grade: String, chime := true) -> void:
	_perfect_chain = _perfect_chain + 1 if grade == "perfect" else 0
	if chime and _perfect_chain > 0 and Sfx.is_node_ready():
		Sfx.play("perfect_run" if _perfect_chain % 3 == 0 else "perfect_hit")
	for f in fx:
		f.hush = true   # one word at a time: the newest hit's
	fx.append({"x": x, "y": y, "t": 0.0, "g": grade, "sp": splash, "hush": false})
	match grade:
		"perfect":
			for i in 7:
				var a := -PI / 2.0 + (i - 3) * 0.42 + randf_range(-0.12, 0.12)
				var sp := randf_range(95.0, 130.0)
				emit(x, y - 2, cos(a) * sp, sin(a) * sp, P.rose if i % 2 else P.gold, randf_range(0.8, 1.0), 140.0, 1, INF, "heart" if i % 2 else "star", 3.2)
			sparks(x, y, 10, 80.0, [P.gold, P.white, P.butter])
			_punch = 0.0
			_punch_amp = 0.06
			_flash = 0.0
			_stop_next = 0.07
		"good":
			for i in 3:
				var a := -PI / 2.0 + (i - 1) * 0.6
				emit(x, y - 2, cos(a) * 80.0, sin(a) * 80.0, P.sage, 0.7, 140.0, 1, INF, "star", 3.2)
			sparks(x, y, 6, 55.0, [P.sage, P.cream])
			_punch = 0.0
			_punch_amp = 0.03
			_stop_next = 0.035
		"miss":
			_shake = 0.0
			for i in 4:
				emit(x + randf_range(-6, 6), y, randf_range(-14, 14), randf_range(-12, -4), Color(P.iron3, 0.6), 0.45, 20.0, 1, INF, "puff")
	if splash.a > 0.0 and grade != "miss":
		for i in (10 if grade == "perfect" else 6):
			var a := -PI / 2.0 + (i / 9.0 - 0.5) * 2.6
			emit(x + cos(a) * 3.0, y, cos(a) * randf_range(30, 55), -randf_range(60, 110), splash.lightened(0.25 + (i % 3) * 0.15), 0.6, 330.0, 2 if i % 3 == 0 else 1, y + randf_range(2, 8))


## A star of four points, chunky and outlined (the impact), `r` long.
func pow_star(x: int, y: int, r: int, c: Color, core: Color) -> void:
	for pass_ in 2:
		var o := 1 if pass_ == 0 else 0
		for dy in range(-r - o, r + o + 1):
			for dx in range(-r - o, r + o + 1):
				var ax := absf(dx)
				var ay := absf(dy)
				var a := ax / (r + o) + ay / (r * 0.28 + o)
				var b := ay / (r + o) + ax / (r * 0.28 + o)
				if a <= 1.0 or b <= 1.0 or ax + ay <= r * 0.42 + o:
					px(x + dx, y + dy, P.ink if pass_ == 0 else (core if ax + ay <= r * 0.3 else c))


## The cloud of a miss: three soft lumps with a plum outline, puffing up and drifting.
func cloud(x: float, y: float, s: float, a: float) -> void:
	var lumps := [Vector3(-5, 1, 5), Vector3(0, -2, 6.5), Vector3(6, 1, 4.5)]
	for l in lumps:
		ell(x + l.x * s, y + l.y * s, l.z * s + 1.2, l.z * s * 0.8 + 1.2, Color(P.plum, a))
	for l in lumps:
		ell(x + l.x * s, y + l.y * s, l.z * s, l.z * s * 0.8, Color(P.iron3, a))
	for l in lumps:
		ell(x + l.x * s - 1, y + l.y * s - 1.5 * s, l.z * s * 0.55, l.z * s * 0.4, Color(P.iron4, a))


## The grade's word in the 3 x 5 font at twice size with an ink outline, each letter hopping in after the last.
func word(text: String, cx: float, y: float, t: float, c: Color, a: float) -> void:
	var w := text.length() * 9 - 3
	var x0 := int(clampf(cx - w / 2.0, 4.0, W - 4.0 - w))
	for i in text.length():
		var lt := t - i * 0.03
		if lt < 0.0 or not F3.has(text[i]):
			continue
		var hop := -absf(sin(minf(lt / 0.16, 1.0) * PI)) * 3.0 if lt < 0.16 else 0.0   # each letter hops once as it appears
		var bits: String = F3[text[i]]
		var lx := x0 + i * 9
		var ly := int(roundf(y + hop))
		for pass_ in 2:
			for b in 15:
				if bits[b] != "1":
					continue
				var bx := lx + (b % 3) * 2
				var by := ly + (b / 3) * 2
				if pass_ == 0:
					rect(bx - 1, by - 1, 4, 4, Color(P.ink, a))
				else:
					rect(bx, by, 2, 2, Color(c.lightened(0.45) if b < 3 else c, a))


## Rings spreading on a liquid where something landed, `t` seconds ago, out to `size`: two soft broken arcs in the
## liquid's own colour, lit on top with a shaded front, fading as they go.
func ripple(x: float, y: float, t: float, size: float, col: Color) -> void:
	for j in 2:
		var rt := t - j * 0.14
		if rt <= 0.0 or rt >= 0.8:
			continue
		var r := 3.0 + (1.0 - pow(1.0 - rt / 0.8, 2.0)) * size * (1.0 - j * 0.3)
		var al := (1.0 - rt / 0.8) * 0.85
		var n := int(clampf(r * 1.4, 10.0, 36.0))
		for i in n:
			if (i + j) % 4 == 3:
				continue   # broken, like a real ripple
			var a := i * TAU / n + j * 0.3
			var rx := int(x + cos(a) * r)
			var ry := int(y + sin(a) * r * 0.62)
			px(rx, ry, Color(col.lightened(0.35), al))
			if sin(a) > 0.2:
				px(rx, ry + 1, Color(col.darkened(0.3), al * 0.7))   # its shaded front


func draw_fx(dt: float) -> void:
	if _stop > 0.0:   # the hit-stop holds everything
		dt = 0.0
	var keep := []
	for f in fx:
		f.t += dt
		if f.t < 0.9:
			keep.append(f)
	fx = keep
	for f in fx:
		var t: float = f.t
		var g: String = f.g
		var sp: Color = f.sp
		if sp.a > 0.0 and g != "miss":
			ripple(f.x, f.y, t, 26.0 if g == "perfect" else 18.0, sp)
		match g:
			"perfect", "good":
				var big := g == "perfect"
				if t < 0.16:   # the impact star: out fast, then gone
					var e := t / 0.16
					var r := int(roundf(lerpf(5.0, 13.0 if big else 9.0, sin(e * PI * 0.5)) * (1.0 - e * 0.5)))
					pow_star(int(f.x), int(f.y), r, P.white if e < 0.5 else (P.gold if big else P.sage), P.white)
				if big and t < 0.3:
					for i in 4:   # four little twinkles flung to the corners
						var a := PI / 4.0 + i * PI / 2.0
						var d := 6.0 + t * 70.0
						twinkle(int(f.x + cos(a) * d), int(f.y + sin(a) * d * 0.8), 2 if t < 0.18 else 1, Color(P.white, 1.0 - t / 0.3))
			"miss":
				if t < 0.6:
					var e := t / 0.6
					cloud(f.x, f.y - 4 - e * 10.0, 0.6 + sqrt(e) * 0.6, 0.85 * (1.0 - e * e))
		var wy := clampf(f.y - 30.0, 24.0, H - 16.0) - t * 8.0   # under the star row
		if g == "miss":
			wy += sin(t * 18.0) * 1.5 * (1.0 - t)   # a little dejected wobble
		f.wy = wy
	draw_parts(dt)
	for f in fx:   # the words last, over the hearts and sparks
		if f.hush:
			continue
		var g: String = f.g
		word(WORDS[g], f.x, f.wy, f.t, P.gold if g == "perfect" else (P.sage if g == "good" else P.rose), clampf((0.9 - f.t) / 0.25, 0.0, 1.0))


# ---------------------------------------------------------------- on screen

var parts: Array = []
var _punch := 9.0      ## seconds since a hit's pop
var _punch_amp := 0.05
var pivot := Vector2(0.5, 1.0)   ## what the pop swells from, as a share of the pad
var _flash := 9.0      ## seconds since a perfect's flash
var _star_n := -1      ## stars last frame, to hop a new one
var _star_t := 9.0
var jitter := 0.0      ## pixels of shake while something rattles (a boiling pot, tired arms)
var bump := 0.0        ## a downward knock (an axe landing), decays on its own
var tug := Vector2.ZERO  ## a pull on the whole pad, in screen pixels (a bolting fish)
var layers: Array = []   ## textures drawn straight over the pad this frame, moving and flashing with it
var big := false             ## large and in the middle: nothing behind it to watch
static var drawn := -9     ## the last frame any pad was on screen: the prompt under the crosshair steps aside (hud.gd)
var last_rect := Rect2()   ## where the pad went on screen this frame (for layers drawn over it)


## Puts the pad on screen where PadFrame puts 1.0's, with its label; returns the label height for the next layout.
## Squash and stretch about the pad's bottom: it pops in tall and settles wide; a hit squashes it, then it springs back.
func present(ci: CanvasItem, dt: float, label: String, lh: float) -> float:
	drawn = Engine.get_process_frames()
	label = Keys.say(label, true)
	var held := _stop > 0.0
	_stop = maxf(0.0, _stop - dt)
	if held:
		dt = 0.0   # the hit-stop: the pad holds still with its first frame of the hit
	_shake += dt
	_in += dt
	_punch += dt
	_flash += dt
	_star_t += dt
	bump = move_toward(bump, 0.0, dt * 30.0)
	var lay := PadFrame.big(ci.get_viewport_rect().size, lh, W) if big else PadFrame.layout(ci.get_viewport_rect().size, lh)
	var o: Vector2 = lay.o
	if _shake < 0.36:
		var f := _shake / 0.36
		var keys := [0.0, -5.0, 4.0, -3.0, 2.0, -1.0, 0.0]
		var i := mini(int(f * 6.0), 5)
		o.x += lerpf(keys[i], keys[i + 1], f * 6.0 - i)
	if jitter > 0.0:
		o += Vector2(randf_range(-jitter, jitter), randf_range(-jitter, jitter)).round()
	o.y += roundf(bump)
	o += tug.round()
	var a := 1.0
	var sc := Vector2.ONE
	if _in < 0.45:   # pops up: stretched tall on the way, squashed wide as it lands, then settles
		var e := _in / 0.45
		a = minf(1.0, e * 3.0)
		var w := exp(-e * 5.0) * cos(e * 15.0)
		sc = Vector2(1.0 - w * 0.16, 1.0 + w * 0.16) * (0.9 + 0.1 * minf(1.0, e * 4.0))
		o.y += 14.0 * (1.0 - ease(e, 0.35))
	if _punch < 0.34:   # a hit: squashed wide first, then a springy stretch back
		var p := _punch / 0.34
		var w := sin(p * PI * 2.5) * pow(1.0 - p, 2.0) * _punch_amp
		sc *= Vector2(1.0 + w, 1.0 - w)
	if not held:
		if _tex == null:
			_tex = ImageTexture.create_from_image(img)
		else:
			_tex.update(img.duplicate())   # a copy: the render thread reads it while this one is painted on
	if _stop_next > 0.0:
		_stop = _stop_next
		_stop_next = 0.0
	var sz := Vector2(PadFrame.W, PadFrame.H) * float(lay.k)
	var r := Rect2(o + sz * (Vector2.ONE - sc) * pivot, sz * sc)
	last_rect = r
	ci.draw_texture_rect(_tex, Rect2(r.position + Vector2(0, 5), r.size), false, Color(0.05, 0.02, 0.05, 0.35 * a))
	ci.draw_texture_rect(_tex, r, false, Color(1, 1, 1, a))
	for l in layers:
		ci.draw_texture_rect(l, r, false, Color(1, 1, 1, a))
	if _flash < 0.14:   # a perfect's flash
		ci.draw_rect(r.grow(-2.0), Color(1, 0.97, 0.88, 0.22 * (1.0 - _flash / 0.14)))
	if label == "":
		return lh
	return PadFrame.label(ci, {"o": o, "k": lay.k, "cw": lay.cw}, label)
