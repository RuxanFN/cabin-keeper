class_name CozySeason
extends CozyStir
## The seasoning pad, repainted (art revamp): the same soup pot as the stir pad, a flavour scale across the top (bland,
## just right, too salty) with the green and gold windows, and a knitted mitten sliding along it with a pinch of salt or
## herbs. The pinch falls into the soup with a splash, salt melts away and herb flecks stay and ride the swirl. Two little
## badges on the right fill in as the salt and herbs go in. Same game state as PadArt.draw_season (stir_game.gd owns it).

const BX := 28.0    ## the flavour scale
const BW := 144.0
const BY := 10

var _flecks: Array = []   ## {a, r, c, t} what landed in the soup, riding the swirl
var _fell := false
var _rings: Array = []
var _n := -1
var _pop := 9.0
var _last_sx := -1.0
var _lean := 0.0


static func drop_x(v: float) -> float:
	return BX + v * BW


func draw_season(dt: float, S: Dictionary, col: Color, season_n: int, pos: float, t: float, ings: Array = []) -> void:
	if not ensure_base("season%s%d" % [col.to_html(), rich]):
		_paint_base(col, false)
		rect(int(BX) - 4, BY - 3, int(BW) + 8, 15, P.ink)   # the scale: a wooden bar, bland grey-blue, green, salty red
		rect(int(BX) - 3, BY - 2, int(BW) + 6, 13, P.wood)
		rect(int(BX) - 3, BY - 2, int(BW) + 6, 1, P.wood3)
		for i in int(BW):
			var v := i / BW
			for y in range(BY, BY + 8):
				var x := int(BX) + i
				var d := dith(x, y)   # bland melts into fine, fine into salty, dithered as pixel art blends
				var c: Color = Color("8a96a8") if v < 0.24 + d * 0.12 else (P.red if v > 0.8 + d * 0.1 else P.moss)
				var s := 0.18 if y <= BY + 1 else (-0.22 if y >= BY + 6 else (0.06 - (y - BY) * 0.03))   # a rounded, lit bar
				px(x, y, c.lightened(s) if s > 0.0 else c.darkened(-s))
		for k in range(1, 8):   # notches, like a ruler
			var tx := int(BX + k * BW / 8.0)
			rect(tx, BY + 5, 1, 3 if k % 2 else 2, Color(P.ink, 0.55))
		for k in 2:   # the badges' wooden coins
			ell(206, 60 + k * 30, 12, 12, P.ink)
			dome(206, 59 + k * 30, 10.5, 10.5, [P.bark, P.wood, P.wood2, P.wood3])
			ell(206, 60 + k * 30, 7, 7, P.bark)
		store_base()
	begin()
	splash = col
	if season_n == 0 and (S.is_empty() or S.fall == null) and not _fell:
		_flecks.clear()
	var sw := t * 0.5
	var lite := Color(col.lightened(0.45), 0.6)
	for i in 3:   # the soup turning slowly
		for k in 9:
			var ang := sw * (1.4 - i * 0.3) + i * 2.1 + k * 0.16
			var rr := 12.0 + i * 15.0 + k * 0.6
			px(int(CX + cos(ang) * rr * 1.45), int(CY + 2 + sin(ang) * rr), lite)
	_eyes(sw, t)
	var solid := []   # the dish's pieces, floating as on the stir pad
	for k in (ings if not ings.is_empty() else DEFAULT_INGS):
		if FOOD.has(k):
			solid.append(k)
	if solid.is_empty():
		solid = ["oats"]
	for i in 6:
		var rk := (i + i / 3) % 3
		var ang := sw * (1.2 - rk * 0.25) + i * 1.05
		var rr := 12.0 + rk * 14.0
		_food(solid[i % solid.size()], int(CX + cos(ang) * rr * 1.45), int(CY + 2 + sin(ang) * rr + sin(t * 2.2 + i) * 0.8), col)
	var keep := []
	for f in _flecks:   # what landed, riding the swirl (salt melts away)
		f.t += dt
		f.a += dt * (0.6 - f.r * 0.004)
		var x: float = CX + cos(f.a) * f.r * 1.45
		var y: float = CY + 2 + sin(f.a) * f.r
		var a: float = 1.0 if not f.salt else clampf(1.0 - f.t / 1.6, 0.0, 1.0)
		if a > 0.0:
			keep.append(f)
			px(int(x), int(y), Color(f.c, a))
			if not f.salt:
				px(int(x) + 1, int(y), Color(Color(f.c).darkened(0.3), a))
	_flecks = keep
	for i in 4:   # steam
		var ph := fposmod(t * 0.2 + i * 0.25, 1.0)
		var y := CY - 14 - ph * 70.0
		var r := 2.5 + ph * 5.0
		ell(CX - 36 + i * 24 + sin(ph * 7.0 + i * 1.7 + t * 0.5) * (3.0 + ph * 12.0), y, r, r * 0.8, Color(P.cream, sin(ph * PI) * 0.2))
	if not S.is_empty():
		var c: float = S.c
		rect(int(drop_x(c - 0.13)), BY, int(0.26 * BW), 8, Color(P.sage, 0.85))   # fine, and the gold sweet spot
		var g0 := int(drop_x(c - 0.045))
		rect(g0, BY - 1, int(0.09 * BW) + 1, 10, P.ink)
		rect(g0 + 1, BY, int(0.09 * BW) - 1, 8, P.gold)
		var sh := int(fposmod(t * 20.0, 0.09 * BW + 6.0)) - 3
		rect(g0 + sh, BY, 2, 8, Color(P.white, 0.8))
		var v: float = S.fall.v if S.fall != null else pos
		var sx := drop_x(v)
		if _last_sx >= 0.0 and dt > 0.0:   # the mitten leans into its slide
			_lean = lerpf(_lean, clampf((sx - _last_sx) / dt * 0.02, -3.0, 3.0), 1.0 - exp(-dt * 10.0))
		_last_sx = sx
		sprite(int(sx) - 3, BY + 8, ["ooooooo", ".oaaao.", "..oao..", "...o..."], {"o": P.ink, "a": P.white})
		var salt: bool = S.kind == "salt"
		var pc: Array = [P.white, P.snow, P.ice] if salt else [P.leaf, P.moss, P.sage]
		if S.fall == null:
			_fell = false
			for i in 5:   # the pinch, peeking out under the mitten
				px(int(sx + _lean * 0.5) - 3 + i * 1 + (i % 2), 44 + (i % 3), pc[i % 3])
		elif not _fell:   # it falls: a little shower into the soup
			_fell = true
			for i in 16:
				emit(sx + randf_range(-3, 3), 44, randf_range(-14, 14), randf_range(0, 30), pc[i % 3], 0.6, 380.0, 2 if i % 3 == 0 else 1, CY + randf_range(-6, 14))
		if S.fall != null and S.fall.t > 0.38 and S.fall.t - dt <= 0.38:   # it lands: rings, a splash, flecks left in the soup
			var ly := CY + 4.0
			for i in 6:
				emit(sx, ly, randf_range(-30, 30), randf_range(-60, -25), col.lightened(0.35), 0.4, 260.0, 1, ly + 3)
			for i in 9:
				var dx := sx - CX
				_flecks.append({"a": atan2(randf_range(-8, 8), dx / 1.45), "r": clampf(absf(dx) / 1.45 + randf_range(-6, 6), 6.0, 44.0), "c": pc[i % 3], "t": 0.0, "salt": salt})
			_rings.append({"x": sx, "y": ly, "t": 0.0})
		_mitten_pinch(sx + _lean, 32, t)
	for f in _rings:
		f.t += dt
		ripple(f.x, f.y, f.t, 20.0, col)
	_rings = _rings.filter(func(f): return f.t < 0.95)
	if _n >= 0 and season_n > _n:
		_pop = 0.0
		sparks(206, 60 + (season_n - 1) * 30, 10, 50.0, [P.gold, P.white])
	_n = season_n
	_pop += dt
	for k in 2:   # the badges: a salt crystal and a sprig of herbs, glowing once they're in
		var y := 59 + k * 30
		var on := k < season_n
		var sc := 1.0 + (0.4 * (1.0 - _pop / 0.3) if k == season_n - 1 and _pop < 0.3 else 0.0)
		if on:
			ring(206, y + 1, 11 * sc, 11 * sc, 1.5, P.gold)
		var a := 1.0 if on else 0.35
		if k == 0:
			sprite(202, y - 4, ["..oo..", ".oaao.", "oaabao", "oabaao", ".oaao.", "..oo.."], {"o": Color(P.ink, a), "a": Color(P.white, a), "b": Color(P.ice, a)})
		else:
			sprite(201, y - 5, ["...oo.", "..oaao", ".oaao.", "oaao..", "obo...", ".o...."], {"o": Color(P.ink, a), "a": Color(P.sage, a), "b": Color(P.leaf, a)})
	draw_fx(dt)


func _mitten_pinch(x: float, y: float, t: float) -> void:
	var bob := sin(t * 4.0) * 0.8
	ell(x, y + bob, 10, 9, P.ink)
	dome(x, y - 1 + bob, 8.5, 7.5, [P.plum, P.dteal, P.ice, P.snow])
	ell(x + 8, y + 2 + bob, 4, 3.5, P.ink)
	dome(x + 8, y + 1.5 + bob, 3, 2.5, [P.plum, P.dteal, P.ice])
	for j in 3:
		for i in 4:
			px(int(x) - 5 + i * 3 + (j % 2), int(y + bob) - 5 + j * 3, Color(P.teal, 0.5))
	rect(int(x) - 7, int(y + bob) - 13, 14, 5, P.ink)
	rect(int(x) - 6, int(y + bob) - 12, 12, 3, P.cream)
	px(int(x) - 3, int(y + bob) - 2, P.white)
