class_name CozyCookie
extends CozyPad
## The cookie pads, repainted (art revamp): picking the dough off little plates on a gingham cloth, scooping it onto
## parchment, and the Dutch oven on its coals with the cookies browning and a brass doneness gauge. Each cookie is shaded
## by hand (a dome lit from the top left, a browner rim, chips, sprinkles, cinnamon or icing) and cached per kind and
## doneness. Same game state and numbers as PadArt's cookie pads (cocoa_pads.gd and cocoa.gd own it); 1.0's 112x80 pad
## coordinates are doubled here.

const SPOTS := [[60, 68], [112, 68], [164, 68], [60, 112], [112, 112], [164, 112]]   ## 1.0's dough marks, doubled
const OVEN_SPOTS := [[64, 70], [100, 70], [136, 70], [64, 100], [100, 100], [136, 100]]
const SPRINKLES := [Color("f2a0b6"), Color("95c4e8"), Color("f5d677"), Color("fff8ee")]
const GINGER := [[0, -0.55, 0.36, 0.34], [0, 0.05, 0.42, 0.46], [-0.55, -0.08, 0.34, 0.17], [0.55, -0.08, 0.34, 0.17], [-0.25, 0.62, 0.18, 0.34], [0.25, 0.62, 0.18, 0.34]]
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
var _land: Array = []
var _nb := 0.0        ## the oven needle, on a spring
var _nbv := 0.0


static func col(C: Dictionary, b: float) -> Color:
	return Color(PadArt.cookie_col(C, b))


static func _hash(i: int) -> float:
	return fposmod(sin(i * 12.9898) * 43758.5453, 1.0)


## One cookie, painted once into its own little image and kept: lit dome, browner rim, outline, and the kind's toppings.
static func _cookie_img(C: Dictionary, k: String, b: float, raw: bool, r: int, v: int) -> Image:
	var bq := snappedf(b, 0.04)
	var key := "%s|%d|%s|%d|%d" % [k, int(bq * 100.0), raw, r, v]
	if _cache.has(key):
		return _cache[key]
	var s := r * 2 + 8
	var c := s / 2
	var im := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var inside := func(x: int, y: int) -> bool:
		var u := (x + 0.5 - c) / float(r)
		var w := (y + 0.5 - c) / float(r)
		if k != "ginger":
			return u * u + (w / 0.88) * (w / 0.88) <= 1.0
		for p in GINGER:
			var du: float = (u - p[0]) / p[2]
			var dw: float = (w - p[1]) / p[3]
			if du * du + dw * dw <= 1.0:
				return true
		return false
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
			if not raw:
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


func cookie(C: Dictionary, cx: float, cy: float, r: int, k: String, b: float, raw: bool, v := 0, shadow := true) -> void:
	if shadow:
		ell(cx + 1, cy + r * 0.7, r * 0.95, r * 0.35, Color(P.ink, 0.3))
	var im := _cookie_img(C, k, b, raw, r, v)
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


# ---------------------------------------------------------------- scooping the dough

func draw_dough(dt: float, D: Dictionary, live: bool, kind: String, cookies: Dictionary, hx: float, t: float) -> void:
	if not ensure_base("dough"):
		paint_card()
		rect(18, 34, 188, 116, P.ink)   # the baking sheet: a rolled steel rim, then parchment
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
		for i in 12:   # a dusting of flour
			px(30 + int(_hash(i) * 164), 46 + int(_hash(i + 40) * 92), P.white)
		store_base()
	begin()
	var placed: Array = D.get("placed", [])
	if placed.size() < _placed:
		_land.clear()
	if placed.size() > _placed:   # a new one lands: a plop and a puff of flour
		var q: Dictionary = placed[placed.size() - 1]
		_land.resize(placed.size())
		_land[placed.size() - 1] = 0.0
		for i in 5:
			emit(q.x * 2.0 + randf_range(-10, 10), q.y * 2.0 + 6, randf_range(-14, 14), randf_range(-18, -6), Color(P.white, 0.8), 0.6, -4.0, 1, INF, "puff")
	_placed = placed.size()
	for i in _land.size():
		if _land[i] == null:
			_land[i] = 9.0
		_land[i] += dt
	for i in SPOTS.size():
		if i < placed.size():
			continue
		var sp: Array = SPOTS[i]
		var cur: bool = i == placed.size() and live and not D.done
		for k in 24:   # a pencil circle, its dashes marching on the next one
			var a := k * TAU / 24.0 + (t * 1.5 if cur else 0.0)
			if k % 3 != 2:
				px(int(sp[0] + cos(a) * 13), int(sp[1] + sin(a) * 11), P.gold if cur else Color(P.plum2, 0.45))
		if cur:
			var pulse := 0.5 + 0.5 * sin(t * 6.0)
			ell(sp[0], sp[1], 6 + pulse * 2, 5 + pulse * 2, Color(P.gold, 0.35))
			ell(sp[0], sp[1], 3, 3, P.gold)
			px(sp[0] - 1, sp[1] - 1, P.white)
	for i in placed.size():
		var q: Dictionary = placed[i]
		var x: float = q.x * 2.0
		var y: float = q.y * 2.0
		var k: float = clampf(_land[i] / 0.22, 0.0, 1.0) if i < _land.size() else 1.0
		var pop := 1.0 + (1.0 - k) * (1.0 - k) * 0.35   # dropped from the scoop: big, then settles
		if q.grade == "miss":
			ell(x + 3, y + 1, 17, 10, Color(P.ink, 0.25))
			ell(x - (x - SPOTS[i][0]) * 0.15, y, 16, 9, col(cookies[kind], 0.0).darkened(0.12))   # a lopsided blob
		cookie(cookies[kind], x, y, int(roundf((12.0 if q.grade == "perfect" else 11.0) * pop)), kind, 0.0, true, i)
	if live and not D.done:   # the scoop, swinging over the row you're filling
		var row: float = SPOTS[placed.size()][1]
		var x := hx * 2.0
		ell(x + 4, row + 6, 10, 4, Color(P.ink, 0.3))
		var lean := sin(t * 3.0) * 2.0
		line(x + 6, row - 18, x + 26 + lean, row - 40, P.ink, 6)   # its wooden handle
		line(x + 6, row - 18, x + 26 + lean, row - 40, P.wood2, 3)
		line(x + 7, row - 20, x + 24 + lean, row - 39, P.wood3)
		ell(x, row - 17, 12, 9, P.ink)
		dome(x, row - 17, 11, 8, [P.iron, P.iron2, P.iron3, P.iron4, P.white])
		var dc := col(cookies[kind], 0.0)
		ell(x, row - 21, 9, 6, dc.darkened(0.5))
		dome(x, row - 22, 8, 6, [dc.darkened(0.3), dc.darkened(0.1), dc, dc.lightened(0.2)])
		if kind == "choc":
			rect(int(x) - 3, int(row) - 24, 2, 1, Color("3e2416"))
			rect(int(x) + 2, int(row) - 21, 2, 1, Color("3e2416"))
	var perf := 0
	for q in placed:
		if q.grade == "perfect":
			perf += 1
	stars(8, 8, perf, 6)
	draw_fx(dt)


# ---------------------------------------------------------------- the oven

func draw_oven(dt: float, oven: String, b: float, k: String, n: int, cookies: Dictionary, t: float) -> void:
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
	for i in mini(n, 6):
		var sp: Array = OVEN_SPOTS[i]
		var rise := minf(b, 0.5) * 2.0   # they puff up a little as they bake
		cookie(cookies[k], sp[0], sp[1] - rise * 0.5, 12 + int(rise), k, b, false, i)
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
