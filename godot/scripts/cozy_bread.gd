class_name CozyBread
extends CozyTreat
## Bread. Kneading: a ring closes on the dough's mark, and as it touches you push the mouse up, pull it down to fold, or sweep it
## sideways to turn. The dough starts torn and lumpy and gets smoother and springier with every good one.
## Scoring (`scoring`): the risen loaf from above. Draw the mouse down three slanting lines; the blade follows and the crust opens.

const MOVES := ["push", "fold", "turn", "push", "fold", "turn", "push", "fold", "turn"]
const C := Vector2(108, 92)
const BEAT := 1.35               ## seconds from one touch to the next, a little less as you go
const SLASH := [[Vector2(84, 60), Vector2(66, 104)], [Vector2(120, 56), Vector2(102, 108)], [Vector2(156, 60), Vector2(138, 104)]]

var scoring := false
var i := 0                       ## the move we are on
var beat := 0.0                  ## 0..1 round the ring, 1 when it touches
var got: Array = []              ## each move's points
var smooth := 0.0
var mv := Vector2.ZERO           ## what the mouse did just now
var act := ""                    ## the move being played out, and how far
var act_t := 9.0
var yaw := 0.0
var _sq := 0.0                   ## the dough's spring: + tall, - flat
var _sqv := 0.0
var _hit := false
var _end := 0.0
var cut: Array = []              ## scoring: {f: how far down, off: how far astray, n}
var tip := Vector2(100, 30)
var _dust: Image


func _init(score := false) -> void:
	scoring = score


static func timing(off: float) -> String:
	return "perfect" if off <= 0.13 else ("good" if off <= 0.30 else "miss")


func period() -> float:
	return BEAT * lerpf(1.0, 0.8, i / float(MOVES.size()))


func want() -> String:
	return MOVES[mini(i, MOVES.size() - 1)]


func move(rel: Vector2) -> void:
	if scoring:
		tip += rel * 0.34
		tip = tip.clamp(Vector2(30, 24), Vector2(200, 134))
		return
	mv = mv * 0.8 + rel
	if mv.length() < 26.0 or act_t < 0.28 or i >= MOVES.size():
		return
	var did := "turn" if absf(mv.x) > absf(mv.y) * 1.2 else ("push" if mv.y < 0.0 else "fold")
	mv = Vector2.ZERO
	knead(did)


## One stroke. Counts against the ring; the right stroke at the wrong time still works the dough a little.
func knead(did: String) -> void:
	if _hit or i >= MOVES.size():
		return
	var off := (1.0 - beat) * period()
	if beat < 0.45:   # far too early: the dough gives, nothing is lost
		act = did
		act_t = 0.1
		return
	_do(did, timing(off) if did == want() else "miss")


func _do(did: String, grade: String) -> void:
	_hit = true
	act = did
	act_t = 0.0
	got.append(points(grade))
	smooth = minf(1.0, smooth + (0.16 if grade == "perfect" else (0.11 if grade == "good" else 0.04)))
	hit(C.x, 40, grade, got.size())
	snd("dough_" + did)
	for k in 7:   # flour jumps off the board
		emit(C.x + rng.randf_range(-44, 44), C.y + 30, rng.randf_range(-22, 22), rng.randf_range(-34, -12), Color(P.white, 0.8), 0.5, 60.0)


func step(dt: float) -> void:
	if t == 0.0:
		snd("flour_puff")
	t += dt
	if scoring:
		_step_score(dt)
		return
	mv *= pow(0.02, dt)
	act_t += dt
	var goal := 0.0
	if act_t < 0.3 and act != "turn":
		goal = (-0.42 if act == "push" else 0.30) * sin(clampf(act_t / 0.3, 0.0, 1.0) * PI)
	var s := spring(_sq, _sqv, goal, dt, 330.0, lerpf(26.0, 9.0, smooth))   # smoother dough bounces back
	_sq = s[0]
	_sqv = s[1]
	if act == "turn" and act_t < 0.34:
		yaw += dt / 0.34 * PI * 0.5
	if i >= MOVES.size():
		_end += dt
		done = _end > 1.0
		return
	beat += dt / period()
	if beat > 1.0 + 0.30 / period() and not _hit:   # the ring went by
		_hit = true
		got.append(0.0)
		smooth = minf(1.0, smooth + 0.03)
		hit(C.x, 40, "miss")
	if _hit and beat >= 1.0 and act_t > 0.32:
		i += 1
		beat = 0.0
		_hit = false
		mv = Vector2.ZERO


func _step_score(dt: float) -> void:
	if cut.size() < 3 and (cut.is_empty() or cut[-1].f >= 1.0):
		if _end > 0.0 or cut.is_empty():
			_end -= dt
		if _end <= 0.0:
			cut.append({"f": 0.0, "off": 0.0, "n": 0})
			tip = SLASH[cut.size() - 1][0] + Vector2(0, -8)
		return
	var k: Dictionary = cut[-1]
	if k.f < 1.0:
		var a: Vector2 = SLASH[cut.size() - 1][0]
		var d: Vector2 = SLASH[cut.size() - 1][1] - a
		var f := (tip - a).dot(d) / d.length_squared()
		var side := absf((tip - a).cross(d.normalized()))
		if f > k.f and f < k.f + 0.35 and side < 20.0:   # it cuts only downward and near the line
			if k.n == 0:
				snd("bread_score")
			k.off += side
			k.n += 1
			k.f = minf(1.0, f)
		if k.f >= 0.97:
			k.f = 1.0
			var mean: float = k.off / maxf(1.0, k.n)
			var g := "perfect" if mean < 4.0 else ("good" if mean < 9.0 else "miss")
			got.append(maxf(0.25, points(g)))
			hit((a.x + tip.x) * 0.5, 46, g, got.size())
			_end = 0.4
	elif _end > -0.6:
		_end -= dt
	else:
		done = true


func result() -> Dictionary:
	var sum := 0.0
	for g in got:
		sum += g
	return {"q": word_of(sum / (3.0 if scoring else float(MOVES.size()))), "n": 5}


func label() -> String:
	if scoring:
		return "Draw the blade down the floury line" if not done and cut.size() > 0 and cut[-1].f < 1.0 else ""
	if i >= MOVES.size():
		return "Smooth as anything" if smooth > 0.85 else "That will do nicely"
	return {"push": "Push the mouse up as the ring closes", "fold": "Pull the mouse down as the ring closes", "turn": "Sweep the mouse sideways as the ring closes"}[want()]


# ---------------------------------------------------------------- the picture

const DOUGH := [Color("7c5540"), Color("a97a54"), Color("d0a273"), Color("e8c795"), Color("f6e0b6"), Color("fff3d6")]


func _board() -> void:
	paint_card()
	ell(C.x + 4, C.y + 8, 92, 54, Color(P.ink, 0.5))
	for y in range(int(C.y) - 52, int(C.y) + 60):   # a round board with a floury middle
		for x in range(int(C.x) - 92, int(C.x) + 93):
			var q := Vector2((x + 0.5 - C.x) / 90.0, (y + 0.5 - C.y - 2.0) / 51.0)
			var low := Vector2(q.x, (y + 0.5 - C.y - 7.0) / 51.0)
			if q.length() > 1.0:
				if low.length() <= 1.0:
					px(x, y, P.ink if low.length() > 0.975 else tone([P.bark, P.wood, P.wood2], 0.5 - q.x * 0.3, x, y))
				elif q.length() < 1.03:
					px(x, y, P.ink)
				continue
			var grain := sin(y * 0.9 + noise2(x * 0.03, y * 0.35) * 7.0) * 0.12
			var c := tone([P.wood, P.wood2, P.wood3, P.caramel], 0.62 - q.x * 0.16 - q.y * 0.2 + grain + (0.3 if q.length() > 0.965 else 0.0), x, y)
			var fl := smoothstep(0.95, 0.35, q.length()) * (0.35 + 0.65 * noise2(x * 0.09, y * 0.14))
			if fl > 0.42 and dither(fl, x, y):
				c = c.lerp(P.cream, 0.72)
			px(x, y, c)


static func dither(v: float, x: int, y: int) -> bool:
	return v > [0.45, 0.65, 0.75, 0.55][(x & 1) + 2 * (y & 1)]


## The dough: `sq` its spring, `sm` 0 torn .. 1 smooth, `fold` 0..1 its far edge coming over toward you, `press_` how deep the dent is.
## In small steps, so a dough that sits still is painted once.
func _dough(p: Vector2, sq: float, sm: float, fold: float, press_: float) -> void:
	sq = snappedf(sq, 0.03)
	sm = snappedf(sm, 0.02)
	fold = snappedf(fold, 0.08)
	press_ = snappedf(press_, 0.12)
	var y_ := snappedf(yaw, 0.08)
	lay(kept("%.2f|%.2f|%.2f|%.2f|%.2f" % [sq, sm, fold, press_, y_], 150, 120, _paint_dough.bind(Vector2(75, 72), sq, sm, fold, press_, y_)),
		Vector2i(p.round()) - Vector2i(75, 72))


func _paint_dough(p: Vector2, sq: float, sm: float, fold: float, press_: float, yaw_: float) -> void:
	var rx := 47.0 * (1.0 - sq * 0.42)
	var ry := 27.0 * (1.0 - sq * 0.24)
	var hh := 23.0 * (1.0 + sq * 1.15)
	var rad := PackedFloat32Array()   # the outline by angle: torn dough bulges and pulls in, smooth dough is round
	rad.resize(96)
	for k in 96:
		var a := k / 96.0 * TAU
		rad[k] = 1.0 / (1.0 + (1.0 - sm) * (0.05 * sin(a * 3.0 + yaw_) + 0.045 * sin(a * 7.0 - yaw_ * 2.0 + 1.0) + 0.03 * sin(a * 12.0 + yaw_ * 3.0)))
	ell(p.x + 5, p.y + ry * 0.75, rx + 3, ry * 0.55, Color(P.ink, 0.38))
	var ca := cos(yaw_)
	var sa := sin(yaw_)
	for y in range(int(p.y - hh - ry * 0.4) - 4, int(p.y + ry) + 5):
		for x in range(int(p.x - rx) - 6, int(p.x + rx) + 7):
			var u := (x + 0.5 - p.x) / rx
			var w := (y + 0.5 - p.y) / (ry if y > p.y else hh + ry * 0.35)
			var r := sqrt(u * u + w * w) / rad[int(fposmod(atan2(w, u) / TAU, 1.0) * 95.99)]
			if r > 1.0:
				if r < 1.0 + 1.0 / minf(rx, ry):
					px(x, y, P.ink)
				continue
			var v := (y + 0.5 - p.y + hh * 0.4) / (ry + hh * 0.6)
			var s := 0.60 - u * 0.30 - v * 0.42
			var n := noise2((u * ca + v * 0.7) * 5.0 + yaw_ * 1.6 + 9.0, (v - u * sa * 0.4) * 6.0 + 9.0)
			s += (n - 0.5) * lerpf(0.75, 0.06, sm)   # rough dough is all pits and tears
			if sm < 0.75 and n < lerpf(0.24, 0.05, sm / 0.75):
				s -= 0.25
			if press_ > 0.0:   # the heel of a hand leaves one wide hollow, the dough rolling up ahead of it
				var d := Vector2(u / 0.56, (v + 0.02 + u * u * 0.35) / 0.30).length()
				if d < 1.0:
					s += press_ * (-0.34 + 0.34 * clampf((v + 0.16) / 0.4, 0.0, 1.0))
				elif d < 1.35:
					s += press_ * (0.24 if v < 0.0 else 0.10) * (1.35 - d) / 0.35
			px(x, y, tone(DOUGH, s, x, y))
	if fold > 0.0:   # the far side lifts, comes over and lies on the near half
		var lip := lerpf(-hh * 0.9, ry * 0.42, fold)
		var top := -hh * 0.72
		var lift := sin(fold * PI) * 17.0
		for x in range(int(p.x - rx * 0.86), int(p.x + rx * 0.86) + 1):
			var u := (x + 0.5 - p.x) / (rx * 0.86)
			var curve := sqrt(maxf(0.0, 1.0 - u * u))
			var y1 := p.y + lip * curve - lift * curve - (1.0 - curve) * hh * 0.3
			var y0 := p.y + top * curve - lift * curve * 0.7 - (1.0 - curve) * hh * 0.3
			if y1 < y0:
				var sw := y0
				y0 = y1
				y1 = sw
			for y in range(int(y0), int(y1) + 1):
				var v := (y - y0) / maxf(1.0, y1 - y0)
				px(x, y, tone(DOUGH, 0.80 - u * 0.24 - v * 0.30 + (0.2 if v > 0.78 and v < 0.93 else 0.0), x, y))
			px(x, int(y1) + 1, DOUGH[0])
			px(x, int(y1) + 2, Color(DOUGH[1], 0.7))
			px(x, int(y0) - 1, P.ink if fold > 0.1 and fold < 0.95 else DOUGH[4])
	elif sm > 0.55:   # a sheen once it is smooth
		var a := (sm - 0.55) / 0.45
		ell(p.x - rx * 0.36, p.y - hh * 0.72, 9, 4, Color(P.white, 0.5 * a))
		ell(p.x - rx * 0.12, p.y - hh * 0.92, 3, 2, Color(P.white, 0.55 * a))


func _arrow(kind: String, c: Vector2, lit: bool) -> void:
	var o := P.ink
	var a: Color = P.gold if lit else P.cream
	match kind:
		"push":
			sprite(int(c.x) - 6, int(c.y) - 7, ["......o......", ".....oao.....", "....oaaao....", "...oaaaaao...", "..oaaaaaaao..", ".oooooaooooo.", ".....oao.....", ".....oao.....", ".....oao.....", ".....oao.....", ".....ooo....."], {"o": o, "a": a})
		"fold":
			sprite(int(c.x) - 6, int(c.y) - 5, [".....ooo.....", ".....oao.....", ".....oao.....", ".....oao.....", ".....oao.....", ".oooooaooooo.", "..oaaaaaaao..", "...oaaaaao...", "....oaaao....", ".....oao.....", "......o......"], {"o": o, "a": a})
		"turn":
			sprite(int(c.x) - 9, int(c.y) - 5, ["....oo.......oo....", "...oao.......oao...", "..oaao.......oaao..", ".oaaaoooooooooaaao.", "oaaaaaaaaaaaaaaaaao", ".oaaaoooooooooaaao.", "..oaao.......oaao..", "...oao.......oao...", "....oo.......oo...."], {"o": o, "a": a})


func draw(dt: float) -> void:
	if scoring:
		_draw_score(dt)
		return
	if not ensure_base("bread"):
		_board()
		store_base()
	begin()
	var k := clampf(act_t / 0.34, 0.0, 1.0)
	var p := C + Vector2(0, 10)
	if act == "push" and k < 1.0:
		p.y -= sin(k * PI) * 5.0   # it slides a little way up the board
	_dough(p, _sq, smooth, smoothstep(0.0, 1.0, minf(1.0, act_t / 0.45)) if act == "fold" and act_t < 0.75 else 0.0,
		1.0 - smoothstep(0.25, lerpf(1.6, 0.6, smooth), act_t) if act == "push" else 0.0)
	if act == "turn" and k < 1.0:   # flour streaks round with it
		for n in 14:
			var a := n * TAU / 14.0 + k * 1.6
			px(int(p.x + cos(a) * 58), int(p.y + 6 + sin(a) * 28), Color(P.white, 0.8 * sin(k * PI)))
			px(int(p.x + cos(a - 0.06) * 58), int(p.y + 6 + sin(a - 0.06) * 28), Color(P.white, 0.5 * sin(k * PI)))
	if i < MOVES.size():
		var m := Vector2(30, 40)   # the beat: a ring closing on the move's mark
		var near_ := absf(1.0 - beat) * period() < 0.13
		ell(m.x, m.y, 17, 17, P.ink)
		ell(m.x, m.y, 15.5, 15.5, P.plum if not near_ else P.wood2)
		ring(m.x, m.y, 15.5, 15.5, 1, P.gold if near_ else P.rose)
		_arrow(want(), m, near_)
		if not _hit:
			var r := 15.5 + maxf(0.0, 1.0 - beat) * 20.0
			ring(m.x, m.y, r + 1, r + 1, 3, P.ink)
			ring(m.x, m.y, r, r, 1.5, P.white if near_ else P.gold)
		for n in 2:   # what comes after, small and dim
			if i + 1 + n < MOVES.size():
				var q := Vector2(30, 82 + n * 24)
				ell(q.x, q.y, 11, 10, Color(P.ink, 0.55))
				_arrow(MOVES[i + 1 + n], q, false)
				ell(q.x, q.y, 11, 10, Color(P.ink, 0.35 + n * 0.2))
	for n in MOVES.size():   # one crumb per move along the bottom
		var x := 72 + n * 9
		rect(x - 1, 150, 6, 5, P.ink)
		rect(x, 151, 4, 3, P.wood if n >= got.size() else (P.gold if got[n] >= 1.0 else (P.sage if got[n] > 0.0 else P.rose)))
	draw_fx(dt)


# ---------------------------------------------------------------- scoring the loaf

const L := Vector2(111, 82)


func _loaf(crumb: bool) -> void:
	for y in range(int(L.y) - 40, int(L.y) + 47):
		for x in range(int(L.x) - 77, int(L.x) + 78):
			var q := Vector2((x + 0.5 - L.x) / 74.0, (y + 0.5 - L.y) / 38.0)
			var r := pow(absf(q.x), 2.5) + pow(absf(q.y), 2.2)
			var low := pow(absf(q.x), 2.5) + pow(absf((y + 0.5 - L.y - 5.0) / 38.0), 2.2)
			if minf(r, low) > 1.0:
				if minf(r, low) < 1.07:
					px(x, y, P.ink)
				continue
			if r > 1.0:
				px(x, y, DOUGH[1])
				continue
			var s := 0.80 - q.x * 0.18 - q.y * 0.30 - r * 0.26
			var c := tone(DOUGH, s, x, y)
			if crumb and noise2(x * 0.16, y * 0.2) > 0.42 and dither(0.8 - r * 0.45, x, y):   # dusted with flour
				c = c.lerp(P.white, 0.75)
			px(x, y, c)


func _draw_score(dt: float) -> void:
	if not ensure_base("score"):
		paint_card()
		for y in range(20, 146):   # a peel under it
			for x in range(12, 212):
				if x in [12, 211] or y in [20, 145]:
					px(x, y, P.ink)
				else:
					px(x, y, tone([P.wood, P.wood2, P.wood3, P.caramel], 0.52 + sin(y * 0.8 + noise2(x * 0.03, y * 0.3) * 6.0) * 0.12 + (0.25 if y == 21 else 0.0), x, y))
		for n in 260:
			var a := hash1(n) * TAU
			var r := 0.75 + hash1(n + 300) * 0.45
			px(int(L.x + cos(a) * r * 82), int(L.y + 4 + sin(a) * r * 48), Color(P.cream, 0.8))
		ell(L.x + 4, L.y + 11, 76, 38, Color(P.ink, 0.4))
		_loaf(true)
		store_base()
	begin()
	for n in 3:
		var a: Vector2 = SLASH[n][0]
		var b: Vector2 = SLASH[n][1]
		var f: float = cut[n].f if n < cut.size() else 0.0
		var here := n == cut.size() - 1
		var len_ := a.distance_to(b)
		var d := (b - a) / len_
		for m in int(len_):
			var q := a + d * m
			if m > f * len_:
				if (m / 3) % 2 == 0:   # the line to follow, scratched in the flour
					rect(int(q.x), int(q.y), 2, 1, P.wood2 if not here else (P.orange if int(t * 4.0) % 2 else P.rose))
				continue
			var open := 5.0 * sin(clampf(m / len_, 0.03, 0.97) * PI) * minf(1.0, 0.35 + (f * len_ - m) / 16.0)   # it opens behind the blade
			for w in range(-int(open) - 2, int(open) + 3):
				var x := int(q.x) + w
				var e := absf(w) / maxf(open, 0.5)
				px(x, int(q.y), DOUGH[1] if e > 1.0 and w < 0 else (P.white if e > 1.0 else tone([DOUGH[3], DOUGH[4], DOUGH[5]], 0.75 - w / maxf(open, 1.0) * 0.4 + (noise2(x * 0.7, q.y * 0.7) - 0.5) * 0.9, x, int(q.y))))
	if cut.size() > 0 and cut[-1].f < 1.0:   # the lame: a razor on a wooden stick, its corner in the crust
		var q := tip
		var o := q + Vector2(3, 3)
		line(o.x, o.y, o.x + 34, o.y - 26, Color(P.ink, 0.3), 4)
		line(q.x + 11, q.y - 11, q.x + 46, q.y - 42, P.ink, 7)
		line(q.x + 11, q.y - 11, q.x + 46, q.y - 42, P.wood2, 5)
		line(q.x + 11, q.y - 12, q.x + 45, q.y - 43, P.caramel, 1)
		for m in 15:
			for w in 6:
				var z := q + Vector2(m * 0.75 - w * 0.6, -m * 0.72 - w * 0.68)
				rect(int(z.x), int(z.y), 2, 2, P.ink if m in [0, 14] and w > 3 else (P.white if w == 0 else (P.iron4 if w < 4 else P.iron3)))
	stars(8, 8, got.filter(func(g): return g >= 1.0).size(), 3)
	draw_fx(dt)
