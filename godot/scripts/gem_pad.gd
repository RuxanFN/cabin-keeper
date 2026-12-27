class_name GemPad
extends CozyTreat
## The workbench at Glimmer Hollow (crystal_mine.gd), two games on one bench. `crack`: a geode in the vise, hold to squeeze, let go in the
## gold band before it bursts, three turns. `cut`: a rough stone on the wheel, five facets, press as each one comes round square to the stone.
## Rules and picture both, like the other CozyTreat pads; crystal_mine.gd reads `result()`.

const TURNS := 3
const FACETS := 5
const CX := 112.0

var mode := "cut"
var col := Color("9a62d8")
var n := 0                     ## turns or facets done
var got := 0.0                 ## points so far
var stars_ := 0
var _press := 0.0              ## crack: how hard the jaws squeeze, 0..1
var _down := false
var _band := Vector2(0.55, 0.72)
var _ang := 0.0                ## cut: the needle on its arc, -1..1
var _way := 1.0
var _want := 0.3               ## where the facet sits square
var _wait := 0.0               ## the breath after a hit
var _open := 0.0               ## crack: the halves coming apart
var _facets: Array = []        ## each facet's grade
var _spin := 0.0


func _init(m := "cut", c := Color("9a62d8")) -> void:
	mode = m
	col = c
	rng.randomize()
	_next()


func _next() -> void:
	if mode == "crack":
		var a := rng.randf_range(0.50, 0.70)
		_band = Vector2(a, a + 0.17 - n * 0.03)
		_press = 0.0
	else:
		_want = rng.randf_range(-0.75, 0.75)


func step(dt: float) -> void:
	t += dt
	_spin += dt * 9.0
	if n >= (TURNS if mode == "crack" else FACETS):
		_open = minf(1.0, _open + dt * 1.8)
		done = _open >= 1.0
		return
	_wait = maxf(0.0, _wait - dt)
	if _wait > 0.0:
		return
	if mode == "crack":
		if _down:
			_press += dt * (0.42 + _press * 0.5)
			hum("grind", 0.25 + _press * 0.4, 0.6 + _press * 0.5)
			jitter = _press * 1.2
			if _press >= 1.0:
				_let_go()
		else:
			_press = maxf(0.0, _press - dt * 1.5)
			jitter = 0.0
	else:
		_ang += _way * dt * (0.95 + n * 0.16)
		if absf(_ang) >= 1.0:
			_ang = signf(_ang)
			_way = -_way


func press(down: bool) -> void:
	if done or _wait > 0.0 or n >= (TURNS if mode == "crack" else FACETS):
		return
	if mode == "crack":
		if down:
			_down = true
		elif _down:
			_let_go()
	elif down:
		var off := absf(_ang - _want)
		_grade("perfect" if off < 0.07 else ("good" if off < 0.2 else "miss"), CX, 74.0)
		snd("nail", 0.6)
		_next()


func _let_go() -> void:
	_down = false
	jitter = 0.0
	if _press < 0.25:
		return   # a tap: nothing given yet
	var mid := (_band.x + _band.y) * 0.5
	var g := "miss"
	if _press >= _band.x and _press <= _band.y:
		g = "perfect" if absf(_press - mid) < 0.045 else "good"
	_grade(g, CX, 70.0)
	snd("rattle" if g == "miss" else "thock", 0.8)
	_next()


func _grade(g: String, x: float, y: float) -> void:
	hit(x, y, g, n)
	_facets.append(g)
	got += points(g)
	stars_ = roundi(got)
	n += 1
	_wait = 0.35
	if g != "miss":
		snd("combo%d" % mini(14, n * 2 + (2 if g == "perfect" else 0)), 0.7)
	if n >= (TURNS if mode == "crack" else FACETS):
		snd("chime", 0.9)


func result() -> Dictionary:
	return {"q": word_of(got / float(TURNS if mode == "crack" else FACETS)), "n": n}


func label() -> String:
	if mode == "crack":
		return "Hold to squeeze, let go in the gold"
	return "Press when the needle meets the gold"


# ---------------------------------------------------------------- the picture

func draw(dt: float) -> void:
	if not ensure_base("gem_" + mode):
		paint_card()
		rect(18, 116, 188, 26, P.bark)   # the bench's edge
		rect(18, 116, 188, 2, P.wood3)
		rect(18, 118, 188, 3, P.wood2)
		if mode == "crack":
			_vise_base()
		store_base()
	begin()
	if mode == "crack":
		_draw_crack()
	else:
		_draw_cut()
	stars(CX - 23 if mode == "crack" else CX - 38, 8, stars_, TURNS if mode == "crack" else FACETS)
	draw_fx(dt)


func poly(pts: Array, c: Color) -> void:
	var y0 := INF
	var y1 := -INF
	for p: Vector2 in pts:
		y0 = minf(y0, p.y)
		y1 = maxf(y1, p.y)
	for y in range(int(y0), int(y1) + 1):
		var xs: Array = []
		for i in pts.size():
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % pts.size()]
			if (a.y <= y + 0.5) != (b.y <= y + 0.5):
				xs.append(a.x + (y + 0.5 - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		for i in range(0, xs.size() - 1, 2):
			rect(roundi(xs[i]), y, roundi(xs[i + 1]) - roundi(xs[i]), 1, c)


func _vise_base() -> void:
	rect(86, 104, 52, 14, P.iron)
	rect(86, 104, 52, 2, P.iron3)
	rect(100, 96, 24, 9, P.iron2)


func _draw_crack() -> void:
	var sq := _press * 3.0
	for s in [-1, 1]:   # the jaws, the screw on the right one
		var x: float = CX + s * (30.0 - sq + _open * 14.0)
		rect(int(x) - 6, 54, 12, 48, P.ink)
		rect(int(x) - 5, 55, 10, 46, P.iron2)
		rect(int(x) - 5, 55, 3, 46, P.iron3)
		for k in 6:
			rect(int(x) - s * 5 - 1, 58 + k * 7, 2, 3, P.iron4)
	rect(CX + 36 - int(sq), 74, 34, 6, P.iron)
	rect(CX + 36 - int(sq), 74, 34, 2, P.iron4)
	var tw := _press * 5.0 + n * 1.7
	line(CX + 70 - sq, 77 - cos(tw) * 14, CX + 70 - sq, 77 + cos(tw) * 14, P.iron3, 3)
	var stone := [P.ink, P.bark, Color("6a5e58"), Color("8e8078"), Color("b4a698")]
	if _open <= 0.0:
		dome(CX, 77, 23, 21, stone)
		for k in n:   # a crack longer with each turn, light in it
			var a := 0.9 + k * 2.1
			var p := Vector2(CX, 77)
			for j in 5:
				var q := p + Vector2(cos(a + sin(j * 2.3 + k) * 0.8), sin(a + sin(j * 1.7 + k) * 0.8)) * 4.6
				line(p.x, p.y, q.x, q.y, P.ink, 2)
				line(p.x, p.y, q.x, q.y, col.lightened(0.4))
				p = q
	else:
		var o := ease(_open, 0.4) * 20.0
		for s in [-1, 1]:
			dome(CX + s * o, 77, 21, 20, stone)
			ell(CX + s * o, 77, 16, 15, col.darkened(0.45))
			for k in 11:
				var a := k * TAU / 11.0
				var e := Vector2(CX + s * o, 77) + Vector2(cos(a) * 14.0, sin(a) * 13.0)
				poly([e + Vector2(-sin(a), cos(a)) * 3.5, e - Vector2(-sin(a), cos(a)) * 3.5, Vector2(CX + s * o, 77) + Vector2(cos(a), sin(a)) * 4.0], col.lightened(0.15 + 0.25 * (k % 3)))
			if int(t * 6.0) % 3 == (s + 1) / 2:
				twinkle(int(CX + s * o) - 4, 72, 3, P.white)
	# how hard, up the left side
	rect(24, 40, 14, 72, P.ink)
	rect(26, 42, 10, 68, P.plum)
	rect(26, 42 + int(68 * (1.0 - _band.y)), 10, int(68 * (_band.y - _band.x)), P.gold)
	var m := (_band.x + _band.y) * 0.5
	rect(26, 42 + int(68 * (1.0 - m - 0.045)), 10, int(68 * 0.09), P.white)
	var h := int(68 * _press)
	rect(28, 110 - h, 6, h, P.rose if _press > _band.y else P.sage)
	rect(22, 109 - h, 18, 2, P.cream)


func _draw_cut() -> void:
	ell(CX, 112, 44, 11, P.ink)   # the wheel, turning
	ell(CX, 111, 42, 9.5, P.iron2)
	ell(CX, 110, 38, 8, P.iron3)
	for k in 8:
		var a := _spin + k * TAU / 8.0
		px(int(CX + cos(a) * 30.0), int(110 + sin(a) * 6.0), P.iron4)
		px(int(CX + cos(a + 0.3) * 20.0), int(110 + sin(a + 0.3) * 4.0), P.iron)
	ell(CX, 110, 5, 2, P.iron)
	# the stone on its stick: each finished facet bright and flat, the rest rough
	var c := Vector2(CX, 78)
	var pts: Array = []
	for k in FACETS:
		var a := -PI / 2.0 + (k + 0.5) * TAU / FACETS + sin(t * 1.3) * 0.03
		pts.append(c + Vector2(cos(a) * 24.0, sin(a) * 21.0))
	line(CX, 50, CX + 26, 26, P.ink, 6)
	line(CX, 50, CX + 26, 26, P.wood3, 3)
	for k in FACETS:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[(k + 1) % FACETS]
		if k < _facets.size() and _facets[k] != "miss":
			var bright := 0.55 if _facets[k] == "perfect" else 0.3
			poly([a, b, c], col.lightened(bright * (0.5 + 0.5 * absf(sin(k * 1.9 + t * 0.7)))))
			line(a.x, a.y, b.x, b.y, P.white)
		else:
			var mid := (a + b) * 0.5 + (a + b - c * 2.0) * (0.10 if k >= _facets.size() else -0.06)
			poly([a, mid, b, c], col.darkened(0.25 + 0.12 * (k % 3)))
			line(a.x, a.y, mid.x, mid.y, col.darkened(0.6))
			line(mid.x, mid.y, b.x, b.y, col.darkened(0.6))
		line(a.x, a.y, c.x, c.y, col.lightened(0.2) if k < _facets.size() else col.darkened(0.45))
	poly(range(FACETS).map(func(k): return c + (pts[k] - c) * 0.42), col.lightened(0.5 if n >= FACETS else 0.1))
	if n >= FACETS:
		twinkle(int(CX) - 9, 70, 4, P.white)
	# the angle gauge under the stars: gold where the facet sits square
	for i in range(-60, 61):
		var u := i / 60.0
		var y := 44.0 + 9.0 * u * u
		var off := absf(u - _want)
		var k: Color = P.white if off < 0.07 else (P.gold if off < 0.2 else P.plum2)
		if n >= FACETS:
			k = P.plum2
		rect(int(CX) + i, int(y) - 1, 1, 6, P.ink)
		rect(int(CX) + i, int(y), 1, 4, k)
	var nx := CX + _ang * 60.0
	var ny := 44.0 + 9.0 * _ang * _ang
	line(nx, ny - 5, nx, ny + 8, P.ink, 3)
	line(nx, ny - 4, nx, ny + 7, P.rose)
	if _wait > 0.0:
		for i in 3:
			emit(CX + rng.randf_range(-6, 6), 102, rng.randf_range(-60, 60), rng.randf_range(-70, -20), P.butter, 0.3, 200.0)
