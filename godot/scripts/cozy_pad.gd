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


func hide() -> void:
	shown = false
	fx.clear()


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


## The star row (how many stars the dish has so far): plump gold stars with a shine, empty ones in plum.
func stars(x: int, y: int, n: int, of: int) -> void:
	var shape := ["......o......", ".....oxo.....", ".....oxo.....", "....oxxxo....", "ooooxxxxxoooo", "oxxxxxxxxxxxo",
		".oxxxxxxxxxo.", "..oxxxxxxxo..", "..oxxxxxxxo..", ".oxxxxoxxxxo.", ".oxxxo.oxxxo.", "oxxoo...ooxxo", "ooo.......ooo"]
	for i in of:
		var on := i < n
		var k := {"o": P.ink, "x": P.gold if on else P.plum}
		var sx := x + i * 15
		sprite(sx, y, shape, k)
		if on:
			sprite(sx, y, ["", "", "", "", "", "", "", "", "", "", "", "..bb.....bb..", ""], {"b": P.caramel})
			px(sx + 5, y + 4, P.white)
			px(sx + 4, y + 5, P.white)
			px(sx + 5, y + 5, P.cream)
		else:
			px(sx + 5, y + 5, P.plum2)
			px(sx + 4, y + 6, P.plum2)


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


# ---------------------------------------------------------------- bursts

## A hit: a ring with twinkles flying out (perfect), a smaller sage ring (good), a rose puff and a shake (miss).
func burst(x: float, y: float, grade: String) -> void:
	fx.append({"x": x, "y": y, "t": 0.0, "g": grade})
	if grade == "miss":
		_shake = 0.0


func draw_fx(dt: float) -> void:
	var keep := []
	for f in fx:
		f.t += dt
		if f.t < 0.6:
			keep.append(f)
	fx = keep
	for f in fx:
		var t: float = f.t
		var k := 1.0 - t / 0.6
		var c: Color = P.gold if f.g == "perfect" else (P.sage if f.g == "good" else P.rose)
		var r := 3.0 + t * (70.0 if f.g == "perfect" else 50.0)
		ring(f.x, f.y, r, r * 0.72, 1.5, Color(c, k))
		if f.g == "perfect":
			ring(f.x, f.y, r * 0.6, r * 0.43, 1.2, Color(P.white, k * 0.8))
			for i in 6:
				var a := i * TAU / 6.0 + 0.3
				twinkle(int(f.x + cos(a) * r * 1.1), int(f.y + sin(a) * r * 0.8), 2 if t > 0.3 else 3, Color(P.white if i % 2 else P.gold, k))
		elif f.g == "good":
			for i in 4:
				var a := i * TAU / 4.0 + 0.8
				twinkle(int(f.x + cos(a) * r), int(f.y + sin(a) * r * 0.72), 1, Color(P.cream, k))


# ---------------------------------------------------------------- on screen

## Puts the pad on screen where PadFrame puts 1.0's, with its label; returns the label height for the next layout.
func present(ci: CanvasItem, dt: float, label: String, lh: float) -> float:
	_shake += dt
	_in += dt
	var lay := PadFrame.layout(ci.get_viewport_rect().size, lh)
	var o: Vector2 = lay.o
	if _shake < 0.32:
		var f := _shake / 0.32
		var keys := [0.0, -5.0, 4.0, -3.0, 2.0, 0.0]
		var i := mini(int(f * 5.0), 4)
		o.x += lerpf(keys[i], keys[i + 1], f * 5.0 - i)
	var a := 1.0
	var sc := 1.0
	if _in < 0.28:   # slides up with a little overshoot
		var e := _in / 0.28
		a = ease(e, 0.5)
		sc = 0.94 + 0.06 * (1.0 + 2.7 * pow(e - 1.0, 3.0) + 1.7 * pow(e - 1.0, 2.0))
		o.y += 10.0 * (1.0 - a)
	if _tex == null:
		_tex = ImageTexture.create_from_image(img)
	else:
		_tex.update(img)
	var sz := Vector2(PadFrame.W, PadFrame.H) * float(lay.k)
	var r := Rect2(o + sz * (1.0 - sc) * 0.5, sz * sc)
	ci.draw_texture_rect(_tex, Rect2(r.position + Vector2(0, 5), r.size), false, Color(0.05, 0.02, 0.05, 0.35 * a))
	ci.draw_texture_rect(_tex, r, false, Color(1, 1, 1, a))
	if label == "":
		return lh
	return PadFrame.label(ci, {"o": o, "k": lay.k, "cw": lay.cw}, label)
