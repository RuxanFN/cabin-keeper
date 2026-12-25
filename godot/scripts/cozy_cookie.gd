class_name CozyCookie
extends CozyPad
## The cookie pads, repainted (art revamp): picking the dough off little plates on a gingham cloth, rolling it out and
## cutting it on parchment, icing the baked cookies on a plate, and the Dutch oven on its coals with the cookies browning and a brass doneness gauge. Each cookie is shaded
## by hand (a dome lit from the top left, a browner rim, chips, sprinkles, cinnamon or icing) and cached per kind and
## doneness. Same game state and numbers as PadArt's cookie pads (cocoa_pads.gd and cocoa.gd own it); 1.0's 112x80 pad
## coordinates are doubled here.

const OVEN_SPOTS := [[64, 70], [100, 70], [136, 70], [64, 100], [100, 100], [136, 100]]
const SPRINKLES := [Color("f2a0b6"), Color("95c4e8"), Color("f5d677"), Color("fff8ee")]
const GINGER := [[0, -0.55, 0.36, 0.34], [0, 0.05, 0.42, 0.46], [-0.55, -0.08, 0.34, 0.17], [0.55, -0.08, 0.34, 0.17], [-0.25, 0.62, 0.18, 0.34], [0.25, 0.62, 0.18, 0.34]]
const DECO_AT := Vector2(112, 80)   ## the cookie being iced, and its size
const DECO_R := 44
const OX := 100.0   ## the Dutch oven
const OY := 86.0
const GX := 200     ## the doneness gauge
const GY := 16
const GH := 128

static var _cache := {}
var _selx := -1.0     ## the pick ring, on a spring
var _selv := 0.0
var _sel := -1
var _lift: Array = []
var _placed := 0      ## dough balls on the tray last frame, to plop the new one
var _nb := 0.0        ## the oven needle, on a spring
var _pin_last := Vector2(-999, -999)
var _pin_ang := 0.0   ## the rolling pin's axis, turning to lie across the stroke
var _pin_roll := 0.0  ## how far it has rolled, for its grain
var _pin_dust := 0.0
var _nbv := 0.0


static func col(C: Dictionary, b: float) -> Color:
	return Color(PadArt.cookie_col(C, b))


static func _hash(i: int) -> float:
	return fposmod(sin(i * 12.9898) * 43758.5453, 1.0)


## A cutter's outline at (u, w), both -1..1 across the cookie: round, star, tree or mitten; a gingerbread round is the man.
static func shape_inside(shape: String, k: String, u: float, w: float) -> bool:
	match shape:
		"star":
			var rr := sqrt(u * u + w * w)
			var f := fposmod(atan2(w, u) + PI / 2.0 + 0.0001, TAU / 5.0) / (TAU / 5.0)
			return rr <= lerpf(0.5, 1.02, absf(1.0 - 2.0 * f))
		"tree":
			if absf(u) < 0.2 and w > 0.55 and w < 0.98:
				return true   # the trunk
			for i in 3:
				var yt := -0.98 + i * 0.4
				var yb := yt + 0.62
				if w >= yt and w <= yb and absf(u) <= (0.5 + i * 0.22) * (w - yt) / (yb - yt) + 0.06:
					return true
			return false
		"mitten":
			if absf(u - 0.12) < 0.5 and w > 0.5 and w < 0.98:
				return true   # the cuff, narrower than the hand
			if Vector2((u - 0.14) / 0.52, (w + 0.12) / 0.8).length() <= 1.0 and w < 0.55:
				return true   # the hand
			var tu := u + 0.42   # the thumb, sticking out and up a little
			var tw := w - 0.08
			return Vector2((tu * 0.9 + tw * 0.45) / 0.2, (-tu * 0.45 + tw * 0.9) / 0.36).length() <= 1.0
	if k != "ginger":
		return u * u + (w / 0.88) * (w / 0.88) <= 1.0
	for p in GINGER:
		var du: float = (u - p[0]) / p[2]
		var dw: float = (w - p[1]) / p[3]
		if du * du + dw * dw <= 1.0:
			return true
	return false


## The dotted line to pipe on a cookie of radius `r` at `at`: the shape's edge pulled in to 72%, one point every few pixels.
static func icing_line(shape: String, k: String, at: Vector2, r: int) -> Array:
	var pts := []
	var q := r * 0.72
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var ins := func(dx: int, dy: int) -> bool: return shape_inside(shape, k, (x + dx + 0.5) / q, (y + dy + 0.5) / q)
			if ins.call(0, 0) and not (ins.call(1, 0) and ins.call(-1, 0) and ins.call(0, 1) and ins.call(0, -1)):
				var p := at + Vector2(x, y)
				if pts.all(func(o): return o.distance_to(p) >= 3.0):
					pts.append(p)
	return pts


## One cookie, painted once into its own little image and kept: lit dome, browner rim, outline, and the kind's toppings.
static func _cookie_img(C: Dictionary, k: String, b: float, raw: bool, r: int, v: int, shape := "round") -> Image:
	var bq := snappedf(b, 0.04)
	var key := "%s|%d|%s|%d|%d|%s" % [k, int(bq * 100.0), raw, r, v, shape]
	if _cache.has(key):
		return _cache[key]
	var s := r * 2 + 8
	var c := s / 2
	var im := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var inside := func(x: int, y: int) -> bool:
		return shape_inside(shape, k, (x + 0.5 - c) / float(r), (y + 0.5 - c) / float(r))
	var base := col(C, bq)
	var ramp := [base.darkened(0.5), base.darkened(0.28), base.darkened(0.1), base, base.lightened(0.14), base.lightened(0.28)]
	var line := base.darkened(0.62).lerp(P.ink, 0.4)
	for y in s:
		for x in s:
			if not inside.call(x, y):
				if inside.call(x - 1, y) or inside.call(x + 1, y) or inside.call(x, y - 1) or inside.call(x, y + 1):
					im.set_pixel(x, y, line)
				continue
			var u := (x + 0.5 - c) / float(r)
			var w := (y + 0.5 - c) / float(r)
			var sh := 0.6 - (u * 0.45 + w * 0.55) * 0.35   # lit from the top left
			if not inside.call(x + 2, y + 2):
				sh -= 0.28   # the rim turning away, bottom right
			elif not inside.call(x - 2, y - 2):
				sh += 0.22   # the lit edge
			if raw:
				sh = 0.62 + (sh - 0.6) * 0.5 + (_hash(x * 31 + y * 17 + v) - 0.5) * 0.25   # soft, lumpy dough
			elif not inside.call(x + 3, y) or not inside.call(x - 3, y) or not inside.call(x, y + 3) or not inside.call(x, y - 3):
				sh -= 0.1   # a browner rim, a paler middle
			im.set_pixel(x, y, tone(ramp, sh, x, y))
	var put := func(x: int, y: int, cl: Color) -> void:
		if x >= 0 and y >= 0 and x < s and y < s and inside.call(x, y):
			im.set_pixel(x, y, cl)
	var sd := v * 7 + r
	match k:
		"choc":
			for i in (3 if raw else 6):
				var a := sd + i * 2.1
				var q := r * (0.22 + (i % 3) * 0.22)
				var x := int(c + cos(a) * q)
				var y := int(c + sin(a) * q * 0.85)
				for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)]:
					put.call(x + d.x, y + d.y, Color("3e2416"))
				put.call(x, y, Color("7a5038"))   # the melty shine on a chip
		"snick":
			for i in 14:
				var a := sd + i * 1.3
				var q := r * (0.15 + (i % 4) * 0.2)
				put.call(int(c + cos(a) * q), int(c + sin(a) * q * 0.85), Color("8e5228") if i % 3 else Color("b0703a"))
			if not raw:
				for i in 4:   # the crackle on top
					var a := sd + i * 1.7
					var x0 := c + cos(a) * r * 0.2
					var y0 := c + sin(a) * r * 0.2
					for j in 5:
						put.call(int(x0 + cos(a) * j), int(y0 + sin(a + j * 0.4) * j * 0.8), base.darkened(0.3))
		"sugar":
			for i in 10:
				var a := sd + i * 1.1
				var q := r * (0.15 + (i % 3) * 0.24)
				var x := int(c + cos(a) * q)
				var y := int(c + sin(a) * q * 0.85)
				if raw:
					put.call(x, y, P.white)   # sugar sparkle
				else:
					put.call(x, y, SPRINKLES[i % 4])
					put.call(x + (1 if i % 2 else 0), y + (0 if i % 2 else 1), SPRINKLES[i % 4])
		"ginger":
			if not raw and shape == "round":
				var ic: Color = P.white
				put.call(int(c - r * 0.16), int(c - r * 0.62), P.ink)   # eyes, a smile
				put.call(int(c + r * 0.14), int(c - r * 0.62), P.ink)
				for j in 3:
					put.call(int(c - 1 + j), int(c - r * 0.42 + (0 if j == 1 else -1) + 1), ic)
				var dys := [-0.08, 0.17, 0.42]
				for i in 3:   # candy buttons
					var bc: Color = Color("4e9a4e") if i == 1 else Color("d23a3a")
					put.call(int(c), int(c + dys[i] * r), bc)
					put.call(int(c) + 1, int(c + dys[i] * r), bc.lightened(0.3))
				for sx in [-1, 1]:   # icing zigzags on the arms and legs
					for j in 3:
						put.call(int(c + sx * r * 0.72), int(c - r * 0.18 + j), ic if j != 1 else base)
						put.call(int(c + sx * r * 0.72) + (1 if j == 1 else 0), int(c - r * 0.18 + j), ic)
					for j in 3:
						put.call(int(c + sx * r * 0.25) - 1 + j, int(c + r * 0.82 + (j % 2)), ic)
	if not raw:
		put.call(int(c - r * 0.45), int(c - r * 0.48), Color(P.cream, 1.0).lerp(base, 0.3))   # a little shine
		put.call(int(c - r * 0.45) + 1, int(c - r * 0.48), Color(P.cream, 1.0).lerp(base, 0.5))
		if bq > 1.0:
			for i in 8:   # scorched speckles
				put.call(int(c + (_hash(i + v) - 0.5) * r * 1.4), int(c + (_hash(i * 3 + 1) - 0.5) * r * 1.2), Color("2a1a12"))
	_cache[key] = im
	return im


func cookie(C: Dictionary, cx: float, cy: float, r: int, k: String, b: float, raw: bool, v := 0, shadow := true, shape := "round") -> void:
	if shadow:
		ell(cx + 1, cy + r * 0.7, r * 0.95, r * 0.35, Color(P.ink, 0.3))
	var im := _cookie_img(C, k, b, raw, r, v, shape)
	var s := im.get_width()
	img.blend_rect(im, Rect2i(0, 0, s, s), Vector2i(int(cx) - s / 2, int(cy) - s / 2))


# ---------------------------------------------------------------- picking the dough

static func pick_x(i: int, n: int) -> float:
	return 68.0 + i * 88.0 if n == 2 else 34.0 + i * (W - 68.0) / float(n - 1)


func draw_pick(dt: float, D: Dictionary, cookies: Dictionary, t: float) -> void:
	var n: int = D.kinds.size()
	if not ensure_base("pick%d" % n):
		paint_card()
		for y in range(30, 140):   # a gingham cloth with a lit fold and a shadow under it
			for x in range(10, W - 10):
				var a := int((x - 10) / 8) % 2 + int((y - 30) / 8) % 2
				var cl: Color = [P.cream, P.blush, P.rose][a]
				if y == 30 or y == 139 or x == 10 or x == W - 11:
					cl = P.plum
				elif (x + y) % 7 == 0 and a == 0:
					cl = P.cream.darkened(0.06)
				px(x, y, cl)
		rect(12, 140, W - 22, 2, Color(P.ink, 0.4))
		for i in n:   # a plate for each dough
			var cx := pick_x(i, n)
			ell(cx + 2, 102, 26, 11, Color(P.ink, 0.3))
			ell(cx, 98, 27, 12, P.plum)
			ell(cx, 97, 26, 11, P.iron4)
			ell(cx, 97, 22, 9, P.white)
			ell(cx, 98, 18, 7, P.snow)
			ring(cx, 97, 26, 11, 1, Color(P.rose, 0.8))
		store_base()
	begin()
	if _lift.size() != n:
		_lift.resize(n)
		_lift.fill(0.0)
		_selx = pick_x(D.sel, n)
	if D.sel != _sel:
		if _sel >= 0:
			sparks(pick_x(D.sel, n), 80, 8, 40.0, [P.gold, P.white])
		_sel = D.sel
	var sp := spring(_selx, _selv, pick_x(D.sel, n), dt, 260.0, 15.0)
	_selx = sp[0]
	_selv = sp[1]
	var glow := 0.6 + 0.4 * sin(t * 5.0)
	ring(_selx, 97, 30, 14, 2, Color(P.gold, glow))   # the ring slides to your pick
	ring(_selx, 97, 32, 15, 1, Color(P.white, glow * 0.5))
	for i in n:
		var on: bool = i == D.sel
		_lift[i] = lerpf(_lift[i], 8.0 if on else 0.0, 1.0 - exp(-dt * 12.0))
		var cx := pick_x(i, n)
		var bob: float = sin(t * 4.0) * 1.5 * _lift[i] / 8.0
		cookie(cookies[D.kinds[i]], cx, 90 - _lift[i] + bob, 20, D.kinds[i], 0.5, false, i, false)
		if not on:
			ell(cx, 90, 18, 16, Color(P.ink, 0.14))   # the others wait a little dimmer
	for i in 3:   # sparkles circling your pick
		var a := t * 2.0 + i * TAU / 3.0
		twinkle(int(_selx + cos(a) * 30), int(84 + sin(a) * 14 - _lift[D.sel]), 1 if int(t * 6.0 + i) % 2 else 2, Color(P.white, 0.9))
	draw_fx(dt)


# ---------------------------------------------------------------- rolling and cutting the dough, icing the cookies

## The baking sheet the dough is rolled and cut on: a rolled steel rim, then parchment with a dusting of flour.
func _paint_sheet() -> void:
	paint_card()
	rect(18, 34, 188, 116, P.ink)
	var steel := [P.iron, P.iron2, P.iron3, P.iron4]
	for y in range(35, 149):
		for x in range(19, 205):
			var e := mini(mini(x - 19, 204 - x), mini(y - 35, 148 - y))
			if e > 5:
				continue
			var lit := 0.75 if (x - 19 < 6 or y - 35 < 6) and not (204 - x < 6 or 148 - y < 6) else 0.3
			px(x, y, tone(steel, lit + sin(e / 5.0 * PI) * 0.25 - 0.1, x, y))
	for y in range(41, 143):
		for x in range(25, 199):
			var n := sin(x * 0.21 + sin(y * 0.13) * 2.0) * sin(y * 0.17 + x * 0.05)
			px(x, y, P.cream.darkened(0.07) if n > 0.6 else (P.white if n < -0.75 else P.cream))
	rect(25, 41, 174, 1, P.iron2)
	rect(25, 41, 1, 102, P.iron2)
	for i in 12:
		px(30 + int(_hash(i) * 164), 46 + int(_hash(i + 40) * 92), P.white)


## The rolled dough from its thickness grid, in 2 x 2 blocks: lit from the top left by its own slopes, so lumps and
## ridges read as lumps, a soft darker edge where it thins out, holes where it was cut.
func _sheet(g: PackedFloat32Array, C: Dictionary, k := "") -> void:
	var cols: int = DoughSheet.COLS
	var rows: int = DoughSheet.ROWS
	var cell: float = DoughSheet.CELL
	var o: Vector2 = DoughSheet.GRID0
	var bw := int(cols * cell / 2.0)
	var bh := int(rows * cell / 2.0)
	var th := PackedFloat32Array()
	th.resize(bw * bh)
	for by in bh:
		for bx in bw:
			var fx := (bx * 2.0 + 1.0) / cell - 0.5
			var fy := (by * 2.0 + 1.0) / cell - 0.5
			var x0 := clampi(floori(fx), 0, cols - 1)
			var y0 := clampi(floori(fy), 0, rows - 1)
			var x1 := mini(x0 + 1, cols - 1)
			var y1 := mini(y0 + 1, rows - 1)
			var tx := clampf(fx - x0, 0.0, 1.0)
			var ty := clampf(fy - y0, 0.0, 1.0)
			var top := lerpf(g[y0 * cols + x0], g[y0 * cols + x1], tx)
			var bot := lerpf(g[y1 * cols + x0], g[y1 * cols + x1], tx)
			th[by * bw + bx] = lerpf(top, bot, ty)
	var base := col(C, 0.0)
	var warm: Color = P.caramel   # shade toward a warm brown, never grey, so pale dough stays dough
	var ramp := [base.lerp(warm, 0.75).darkened(0.15), base.lerp(warm, 0.5), base.lerp(warm, 0.25), base, base.lerp(P.white, 0.3), base.lerp(P.white, 0.6)]
	var on := func(bx: int, by: int) -> bool: return bx >= 0 and by >= 0 and bx < bw and by < bh and th[by * bw + bx] >= 0.3
	for by in bh:   # its shadow on the parchment, down and right
		for bx in bw:
			if on.call(bx, by) and not on.call(bx + 1, by + 1):
				rect(int(o.x) + bx * 2 + 2, int(o.y) + by * 2 + 2, 2, 2, Color(P.ink, 0.22))
	var line := base.darkened(0.5).lerp(P.ink, 0.25)
	for by in bh:
		for bx in bw:
			var v := th[by * bw + bx]
			if v < 0.3:
				continue
			if not (on.call(bx + 1, by) and on.call(bx - 1, by) and on.call(bx, by + 1) and on.call(bx, by - 1)):
				rect(int(o.x) + bx * 2, int(o.y) + by * 2, 2, 2, line)   # the edge, outlined as the cookies are
				continue
			var gx := th[by * bw + mini(bx + 1, bw - 1)] - th[by * bw + maxi(bx - 1, 0)]
			var gy := th[mini(by + 1, bh - 1) * bw + bx] - th[maxi(by - 1, 0) * bw + bx]
			var sh := 0.55 - (gx * 0.45 + gy * 0.55) * 1.6 + clampf(v - 1.0, -0.4, 0.8) * 0.12
			if v < 0.45:
				sh -= 0.12   # thin near the edge
			var x := int(o.x) + bx * 2
			var y := int(o.y) + by * 2
			for dy in 2:
				for dx in 2:
					px(x + dx, y + dy, tone(ramp, sh + (_hash((x + dx) * 7 + (y + dy) * 13) - 0.5) * 0.08, x + dx, y + dy))
			var hh := _hash(bx * 41 + by * 97)
			if hh > 0.965:
				px(x, y, Color(P.white, 0.85))   # a dusting of flour
			elif hh < (0.012 if k == "choc" else 0.0):
				rect(x, y, 2, 2, Color("3e2416"))   # a chip in the dough, with its shine
				px(x, y, Color("7a5038"))
			elif hh < (0.05 if k == "snick" else 0.0):
				px(x, y, Color("8e5228"))   # cinnamon


func draw_roll(dt: float, D: Dictionary, kind: String, cookies: Dictionary, t: float) -> void:
	if not ensure_base("sheet"):
		_paint_sheet()
		store_base()
	begin()
	_sheet(D.grid, cookies[kind], kind)
	var p: Vector2 = D.cur
	var mv := p - _pin_last if _pin_last.x > -900.0 else Vector2.ZERO
	_pin_last = p
	if mv.length() > 0.4:   # the pin turns to lie across the stroke, and rolls as far as it went
		var want := atan2(mv.y, mv.x) + PI / 2.0
		want = wrapf(want, -PI / 2.0, PI / 2.0)   # a pin has no front: never spin it the long way round
		var d := wrapf(want - _pin_ang, -PI / 2.0, PI / 2.0)
		_pin_ang += d * (1.0 - exp(-dt * 9.0))
		_pin_roll += mv.length() * (1.0 if mv.dot(Vector2(-sin(_pin_ang), cos(_pin_ang))) > 0.0 else -1.0)
		_pin_dust += mv.length()
		if _pin_dust > 14.0:   # flour puffs off the ends
			_pin_dust = 0.0
			for e in [-1.0, 1.0]:
				var end: Vector2 = p + Vector2(cos(_pin_ang), sin(_pin_ang)) * 30.0 * e
				emit(end.x, end.y + 2, randf_range(-10, 10), randf_range(-16, -6), Color(P.white, 0.85), 0.55, -6.0, 1, INF, "puff")
	_pin(p, _pin_ang, _pin_roll)
	var e: float = DoughSheet.evenness(D.grid)
	stars(8, 8, 3 if e >= 0.8 else (2 if e >= 0.55 else (1 if e >= 0.3 else 0)), 3)
	draw_fx(dt)


## Where a cutter went through the sheet: a cookie-shaped hole down to the parchment, its far edge in shadow.
func _hole(x: float, y: float, r: int, shape: String, k: String) -> void:
	for dy in range(-r - 2, r + 3):
		for dx in range(-r - 2, r + 3):
			if shape_inside(shape, k, (dx + 0.5) / r, (dy + 0.5) / r):
				var shade := not shape_inside(shape, k, (dx + 0.5) / r, (dy - 1.5) / r)
				px(int(x) + dx, int(y) + dy, P.caramel.darkened(0.2) if shade else P.cream.darkened(0.06))


## A wooden rolling pin at `p`, its axis at `ang`, turned `roll` pixels about its axis: a lit cylinder with grain lines
## that travel round it as it rolls, rounded ends, and turned handles; its soft shadow first.
func _pin(p: Vector2, ang: float, roll: float) -> void:
	var a := Vector2(cos(ang), sin(ang))
	var n := Vector2(-a.y, a.x)
	ell(p.x + 3, p.y + 10, 30 * absf(a.x) + 9, 4 + 7 * absf(a.y), Color(P.ink, 0.28))
	var wood := [P.bark, P.wood, P.wood2, P.wood3, P.butter]
	var lit_side := -signf(n.x * 0.45 + n.y * 0.55)   # which edge faces the light (top left)
	var grains := []
	for j in 3:   # grain lines carried round as it rolls: they slide across the body and go over its edge
		grains.append(fposmod(roll * 0.28 + j * 4.3, 13.0) - 6.5)
	for y in range(int(p.y) - 42, int(p.y) + 43):
		for x in range(int(p.x) - 42, int(p.x) + 43):
			var q := Vector2(x + 0.5, y + 0.5) - p
			var al := q.dot(a)
			var ac := q.dot(n)
			var bal := absf(al)
			var c := Color(0, 0, 0, 0)
			if bal <= 29.0 and absf(ac) <= 6.5:   # the body: a lit cylinder
				if absf(ac) > 5.4 or bal > 28.0:
					c = P.ink
				else:
					var u := ac / 5.4
					var s := 0.62 + u * lit_side * 0.3 - u * u * 0.32 + (0.22 if absf(u * lit_side + 0.45) < 0.14 else 0.0)
					for gph in grains:
						if absf(ac - gph) < 0.5 and absf(gph) < 5.0 and fposmod(al + gph * 3.0, 17.0) < 11.0:
							s -= 0.22
					c = tone(wood, s, x, y)
			elif bal > 29.0 and bal <= 38.0 and absf(ac) <= 2.6:   # the handles
				c = P.ink if absf(ac) > 1.6 else (P.butter if ac * lit_side > 0.3 else P.wood3)
			elif Vector2(bal - 39.0, ac).length() <= 4.3:   # a round knob on each end
				var k := Vector2(bal - 39.0, ac).length()
				c = P.ink if k > 3.3 else (P.butter if ac * lit_side > 1.0 else P.wood3)
			if c.a > 0.0:
				px(x, y, c)


## The outline of a cutter, `r` across, centred on (x, y), in `c` with an ink edge.
func cutter(x: float, y: float, r: int, shape: String, k: String, c: Color) -> void:
	for pass_ in 2:
		for dy in range(-r - 3, r + 4):
			for dx in range(-r - 3, r + 4):
				var ins := func(ox: int, oy: int, rr: float) -> bool: return shape_inside(shape, k, (dx + ox + 0.5) / rr, (dy + oy + 0.5) / rr)
				var edge: bool = ins.call(0, 0, r + 1.0) and not ins.call(0, 0, r - 1.2)
				if pass_ == 0 and ins.call(0, 0, r + 2.2) and not ins.call(0, 0, r - 2.2):
					px(int(x) + dx, int(y) + dy, P.ink)
				elif pass_ == 1 and edge:
					px(int(x) + dx, int(y) + dy, c.lightened(0.3) if dy < 0 and dx < 0 else c)


func draw_cut(dt: float, D: Dictionary, live: bool, kind: String, cookies: Dictionary, t: float) -> void:
	if not ensure_base("sheet"):
		_paint_sheet()
		store_base()
	begin()
	var C: Dictionary = cookies[kind]
	_sheet(D.get("look", D.grid), C, kind)   # the sheet as rolled; the cuts are drawn as cookie-shaped holes below
	var placed: Array = D.placed
	if placed.size() > _placed:   # a new cut: a puff of flour
		var q: Dictionary = placed[placed.size() - 1]
		for i in 5:
			emit(q.px + randf_range(-10, 10), q.py + 6, randf_range(-14, 14), randf_range(-18, -6), Color(P.white, 0.8), 0.6, -4.0, 1, INF, "puff")
	_placed = placed.size()
	for i in placed.size():
		var q: Dictionary = placed[i]
		if q.grade == "miss":
			for j in 6:   # torn scraps
				ell(q.px + (_hash(i * 9 + j) - 0.5) * 18.0, q.py + (_hash(i * 5 + j + 3) - 0.5) * 14.0, 3, 2, col(C, 0.0).darkened(0.15))
		else:
			_hole(q.px, q.py, 13, q.shape, kind)
			cookie(C, q.px, q.py - 2, 12 if q.grade == "perfect" else 13, kind, 0.0, true, i, true, q.shape)   # lifted out, its shadow in the hole
	var cur: String = Cocoa.SHAPES[int(D.shape)]
	if live and not D.done:
		var p: Vector2 = D.cur
		var gr: String = DoughSheet.cut_grade(D.grid, p)
		cutter(p.x, p.y, 12, cur, kind, P.gold if gr == "perfect" else (P.sage if gr == "good" else P.iron3))
		rect(int(p.x) - 3, int(p.y) - 17, 7, 3, P.ink)   # a little handle on top
		rect(int(p.x) - 2, int(p.y) - 16, 5, 1, P.iron4)
	for i in Cocoa.SHAPES.size():   # the cutters on a peg, the one in hand ringed
		var x := 150 + i * 18
		var on: bool = Cocoa.SHAPES[i] == cur
		if on:
			ell(x, 18, 9, 9, Color(P.gold, 0.35))
		cutter(x, 18, 6, Cocoa.SHAPES[i], kind, P.gold if on else P.iron3)
	var perf := placed.filter(func(q): return q.grade == "perfect").size()
	stars(8, 8, perf, 6)
	draw_fx(dt)


func draw_deco(dt: float, D: Dictionary, live: bool, kind: String, cookies: Dictionary, t: float) -> void:
	if not ensure_base("deco"):
		paint_card()
		ell(112, 86, 70, 52, P.ink)   # a plate on the table
		ell(112, 84, 68, 50, P.snow)
		ell(112, 86, 54, 38, P.white)
		ell(112, 86, 52, 36, P.snow)
		for i in 28:
			var a := i * TAU / 28.0
			px(int(112 + cos(a) * 61), int(84 + sin(a) * 44), P.dteal)   # a painted rim
		store_base()
	begin()
	var C: Dictionary = cookies[kind]
	var at: Vector2 = DECO_AT
	if D.has("shape"):
		cookie(C, at.x, at.y, DECO_R, kind, 0.5, false, 0, true, D.shape)
		var line: Array = D.line
		for i in line.size():   # the dotted line, where icing still has to go
			if not D.hit[i] and (i + int(t * 6.0)) % 3 != 0:
				px(int(line[i].x), int(line[i].y), Color(P.gold, 0.9))
		for q in D.dots:   # the icing: a little shadow, then the white
			rect(int(q.x) - 1, int(q.y), 3, 2, Color(P.ink, 0.25))
		for q in D.dots:
			rect(int(q.x) - 1, int(q.y) - 1, 3, 2, P.white)
			px(int(q.x) - 1, int(q.y) - 1, P.snow)
	if live and not D.done:   # the piping bag, its tip on the cursor
		var p: Vector2 = D.cur
		var sq := 1.0 if D.hold else 0.0   # squeezed: a touch fatter
		var dir := Vector2(0.55, -0.83)
		for pass_ in 2:   # a cloth cone, wide at the top, to a metal tip on the cursor
			for j in 14:
				var q := p + dir * (4.0 + j * 1.6)
				var r := 1.2 + j * 0.42 + sq * 0.6 * (j / 13.0)
				if pass_ == 0:
					ell(q.x, q.y, r + 1.2, r + 1.2, P.ink)
				else:
					ell(q.x, q.y, r, r, P.cream if j < 11 else P.white)
					px(int(q.x - r * 0.5), int(q.y - r * 0.4), P.white)
		var top := p + dir * 27.0
		ell(top.x, top.y, 5, 3, P.ink)   # the twist
		ell(top.x, top.y, 4, 2, P.rose)
		rect(int(p.x) - 1, int(p.y) - 4, 4, 4, P.ink)   # the tip
		rect(int(p.x), int(p.y) - 3, 2, 2, P.iron4)
		px(int(p.x), int(p.y) - 1, P.white)
	for i in D.todo.size():   # the row: which cookies are done
		var x: int = 16 + int(i) * 18
		ell(x, 148, 7, 6, P.ink)
		ell(x, 147, 6, 5, col(C, 0.5))
		if i < D.res.size():
			sprite(x - 3, 144, [".....o", "....oa", "o..oa.", "oaoa..", ".oa..."], {"o": P.ink, "a": P.sage if D.res[i] != "miss" else P.iron3})
	draw_fx(dt)


# ---------------------------------------------------------------- the oven

func draw_oven(dt: float, oven: String, b: float, k: String, n: int, cookies: Dictionary, t: float, shapes: Array = []) -> void:
	if not ensure_base("oven" + k):
		_paint_oven(cookies[k])
	begin()
	for i in 16:   # coals glowing round the pot, flickering
		var a := 0.15 + i * 0.19
		var f := 0.5 + 0.5 * sin(t * (5.0 + i % 3) + i * 1.7)
		var ex := OX + cos(a) * 90.0
		var ey := OY + 4 + sin(a) * 64.0
		if ey < OY + 40:
			continue
		ell(ex, ey, 4, 3, P.soot)
		px(int(ex), int(ey), P.orange if f > 0.4 else P.red)
		if f > 0.7:
			px(int(ex) - 1, int(ey) - 1, P.gold)
	if k in ["bread", "pie"]:
		img.blend_rect(CozyBake.picture(k, b), Rect2i(0, 0, W, H), Vector2i.ZERO)
		n = 6
	else:
		_tray(b, k, n, cookies, shapes)
	if oven == "baking" or b < 0.3:   # heat shimmer over the tray
		for i in 5:
			var ph := fposmod(t * 0.5 + i * 0.2, 1.0)
			for j in 6:
				px(int(56 + i * 22 + sin(ph * 9.0 + j) * 2.0), int(110 - ph * 60 - j), Color(P.cream, 0.25 * sin(ph * PI)))
	if b >= 0.37 and b <= 0.63:   # golden: they sparkle
		for i in 3:
			var sp: Array = OVEN_SPOTS[int(t * 3.0 + i * 2) % mini(n, 6)]
			twinkle(sp[0] + 8 - i * 3, sp[1] - 8 + i * 2, 2 if int(t * 8.0 + i) % 2 else 1, Color(P.white, 0.9))
	if b > 0.9:
		for i in 5:   # smoke, thicker and darker as they burn
			var ph := fposmod(t * 0.6 + i * 0.2, 1.0)
			var r := 3.0 + ph * 8.0
			var dark := clampf((b - 0.9) * 2.0, 0.0, 1.0)
			ell(60 + i * 20 + sin(t * 2.0 + i) * 4.0, 90 - ph * 70, r, r * 0.8, Color(Color("7a706c").lerp(P.soot, dark), (0.55 - ph * 0.5) * (0.6 + dark * 0.4)))
	var toY := func(v: float) -> float: return GY + GH - 1 - clampf(v / 1.3, 0.0, 1.0) * (GH - 2)
	if oven == "ready":
		var s := spring(_nb, _nbv, b, dt, 240.0, 14.0)
		_nb = s[0]
		_nbv = s[1]
		var ny := int(toY.call(_nb))
		sprite(GX - 12, ny - 4, ["....oo", "..ooao", "ooaaao", "oaaaao", "ooaaao", "..ooao", "....oo"], {"o": P.ink, "a": P.white if b <= 1.0 or int(t * 8.0) % 2 else P.rose})
		rect(GX + 2, ny, 11, 1, P.white)
		rect(GX + 2, ny + 1, 11, 1, P.ink)
	else:
		_nb = 0.0
	if int(t * 6.0) % 2 == 0 and b >= 0.37 and b <= 0.63:
		var g0: int = int(toY.call(0.63))
		for x in range(GX + 3, GX + 12):
			px(x, g0, P.white)
	draw_fx(dt)


func _tray(b: float, k: String, n: int, cookies: Dictionary, shapes: Array) -> void:
	for i in mini(n, 6):
		var sp: Array = OVEN_SPOTS[i]
		var rise := minf(b, 0.5) * 2.0   # they puff up a little as they bake
		cookie(cookies[k], sp[0], sp[1] - rise * 0.5, 12 + int(rise), k, b, false, i, true, shapes[i] if i < shapes.size() else "round")


func _paint_oven(C: Dictionary) -> void:
	paint_card()
	ell(OX + 4, OY + 10, 92, 70, Color(P.ink, 0.45))   # the pot's shadow, then a cast-iron rim lit top left
	ell(OX, OY, 86, 64, P.ink)
	var iron := [P.ink, P.soot, P.iron, P.iron2, P.iron3, P.iron4]
	for y in range(int(OY - 64), int(OY + 64)):
		for x in range(int(OX - 86), int(OX + 86)):
			var nx := (x + 0.5 - OX) / 85.0
			var ny := (y + 0.5 - OY) / 63.0
			var ro := sqrt(nx * nx + ny * ny)
			var ri := Vector2((x + 0.5 - OX) / 74.0, (y + 0.5 - OY - 2) / 53.0).length()
			if ro > 1.0 or ri <= 1.0:
				continue
			var across := clampf((1.0 - ro) / 0.13, 0.0, 1.0)
			var facing := (-nx * 0.62 - ny * 0.78) / maxf(ro, 0.01)
			px(x, y, tone(iron, 0.42 + sin(across * PI) * 0.22 + facing * 0.28, x, y))
	for i in 40:
		var a := -2.85 + i * 0.035
		if i % 8 != 3:
			px(int(OX + cos(a) * 80), int(OY - 1 + sin(a) * 59), P.white if i % 4 == 0 else P.iron4)
	ell(OX, OY + 2, 74, 53, P.ink)   # inside: dark iron, warm at the bottom from the coals
	for y in range(int(OY - 52), int(OY + 55)):
		for x in range(int(OX - 73), int(OX + 73)):
			var r2 := Vector2((x + 0.5 - OX) / 73.0, (y + 0.5 - OY - 2) / 52.0).length_squared()
			if r2 <= 1.0:
				px(x, y, tone([P.ink, P.soot, P.iron, Color("6b3a2a")], 0.3 + (y - OY) / 160.0 + (1.0 - r2) * 0.2, x, y))
	rect(42, 50, 116, 70, P.ink)   # the tray, with parchment
	rect(43, 51, 114, 68, P.iron3)
	rect(43, 51, 114, 2, P.iron4)
	rect(43, 117, 114, 2, P.iron2)
	rect(47, 55, 106, 60, P.cream)
	rect(47, 55, 106, 1, P.white)
	for i in 10:
		px(50 + int(_hash(i) * 100), 58 + int(_hash(i + 9) * 54), P.cream.darkened(0.08))
	rect(GX - 3, GY - 5, 21, GH + 10, P.ink)   # the gauge: brass, the cookie going from dough to burnt inside the glass
	var brass: Array = CozyStir.BRASS
	for y in range(GY - 4, GY + GH + 4):
		for x in range(GX - 2, GX + 17):
			px(x, y, tone(brass, 0.9 - absf((x - (GX - 2)) / 18.0 - 0.3) * 1.5, x, y))
	rect(GX + 2, GY, 11, GH, P.ink)
	var toY := func(v: float) -> float: return GY + GH - 1 - clampf(v / 1.3, 0.0, 1.0) * (GH - 2)
	for y in range(GY + 1, GY + GH - 1):
		var v := (GY + GH - 1 - y) / float(GH - 2) * 1.3
		for x in range(GX + 3, GX + 12):
			var c := col(C, v)
			if y >= int(toY.call(0.8)) and y < int(toY.call(0.2)) and x >= GX + 9:
				c = P.sage if y % 3 else P.moss   # fine
			if y >= int(toY.call(0.63)) and y < int(toY.call(0.37)) and x >= GX + 8:
				c = P.gold   # golden
			px(x, y, c)
	rect(GX + 3, GY + 1, 1, GH - 2, Color(P.white, 0.35))
	for kk in 9:
		rect(GX - 1, GY + 4 + kk * 15, 2, 1, brass[0])
	store_base()
