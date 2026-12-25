class_name CozyPie
extends CozyTreat
## A berry pie from above. Weaving: five strips lie across already; each of the five others runs from left to right as you move the
## mouse, over a strip with the mouse up, under it with the mouse down, the other way round on the next one. What you weave is what
## you get. Then the edge: a fork goes round the rim by itself, click as it comes to each mark to press the crust shut.

const C := Vector2(108, 82)
const RX := 66.0
const RY := 54.0
const N := 5
const GX_ := 22.0                ## the lattice's spacing
const GY_ := 17.5
const HW := 4                    ## half a strip's width
const MARKS := 12
const LAP := 9.0                 ## seconds for the fork to go round

var phase := "weave"
var row := 0
var head := 0.0                  ## how far the strip's end is, 0..1 along the row
var h := 0.0                     ## 1 lifted, -1 pushed under
var _hv := 0.0
var _want := 0.0                 ## where the mouse holds it
var over: Array = []             ## [row][column] true where the strip went over
var right_ := 0                  ## crossings woven right
var a := 0.0                     ## the fork, round the rim from the top
var crimp: Array = []            ## [angle, points]
var hitm := PackedByteArray()
var _press := 9.0
var _wait := 0.0
var _woven: Image


func _init() -> void:
	hitm.resize(MARKS)


static func should(r: int, c: int) -> bool:
	return (r + c) % 2 == 0


func row_y(r: int) -> float:
	return C.y + (r - 2) * GY_


func col_x(c: int) -> float:
	return C.x + (c - 2) * GX_


func half(off: float, across: float, along: float) -> float:   # half the length of a strip that lies `off` from the middle
	return along * sqrt(maxf(0.0, 1.0 - pow(off / across, 2.0)))


func ends(r: int) -> Vector2:
	var l := half((r - 2) * GY_, RY - 6.0, RX - 6.0)
	return Vector2(C.x - l, C.x + l)


func move(rel: Vector2) -> void:
	if phase != "weave" or _wait > 0.0:
		return
	_want = clampf(_want - rel.y * 0.030, -1.0, 1.0)
	if rel.x > 0.0:
		_run(minf(rel.x * 0.0032, 0.05))


func _run(d: float) -> void:
	var e := ends(row)
	var x0 := lerpf(e.x, e.y, head)
	head = minf(1.0, head + d)
	var x1 := lerpf(e.x, e.y, head)
	for c in N:
		if col_x(c) > x0 and col_x(c) <= x1 and absf(col_x(c) - C.x) < (e.y - e.x) * 0.5:
			_cross(c)
	if head >= 1.0:
		var ok := true
		for c in over[row]:
			ok = ok and (over[row][c] == should(row, c))
		hit(C.x, row_y(row) - 12, "perfect" if ok else "good", row + 1)
		_wait = 0.4


func _cross(c: int) -> void:
	while over.size() <= row:
		over.append({})
	var o := _want >= 0.0
	over[row][c] = o
	var ok := o == should(row, c)
	right_ += 1 if ok else 0
	snd("pie_strip" if ok else "pie_slip")
	if ok:
		sparks(col_x(c), row_y(row), 3, 34.0, [P.butter, P.cream], 0.35)


func press(down: bool) -> void:
	if not down or phase != "crimp" or _press < 0.16:
		return
	_press = 0.0
	snd("pie_crimp")
	var near := fposmod(roundf(a / TAU * MARKS), MARKS)
	var off := absf(angle_difference(a, near / MARKS * TAU)) / (TAU / MARKS)
	var g := "perfect" if off < 0.17 else ("good" if off < 0.34 else "miss")
	if hitm[int(near)]:
		g = "miss"
	crimp.append([a, points(g)])
	var p := rim(a, 1.0)
	if g != "miss":
		hitm[int(near)] = 1
		sparks(p.x, p.y, 6, 44.0, [P.gold, P.butter, P.white] if g == "perfect" else [P.sage, P.cream], 0.4)
		if Sfx.is_node_ready():
			Sfx.combo(mini(crimp.size(), 12), g == "perfect")


func rim(ang: float, k: float) -> Vector2:
	return C + Vector2(sin(ang) * (RX + 5.0) * k, -cos(ang) * (RY + 5.0) * k)


func step(dt: float) -> void:
	if t == 0.0:
		snd("pie_berry")
	t += dt
	_press += dt
	var s := spring(h, _hv, _want, dt, 260.0, 20.0)
	h = s[0]
	_hv = s[1]
	match phase:
		"weave":
			if _wait > 0.0:
				_wait -= dt
				if _wait <= 0.0:
					row += 1
					head = 0.0
					_woven = null
					if row >= N:
						phase = "crimp"
						a = -0.35
		"crimp":
			a += dt * TAU / LAP
			if a >= TAU - TAU / MARKS * 0.4:
				var tot := 0.0
				for k in crimp:
					tot += k[1]
				hit(C.x, C.y, "perfect" if tot >= MARKS * 0.8 else ("good" if tot > MARKS * 0.4 else "miss"), 7)
				phase = "end"
				_wait = 1.1
		"end":
			_wait -= dt
			done = _wait <= 0.0


func crossings() -> int:
	var n := 0
	for r in N:
		var e := ends(r)
		for c in N:
			n += 1 if absf(col_x(c) - C.x) < (e.y - e.x) * 0.5 else 0
	return n


func result() -> Dictionary:
	var tot := 0.0
	for k in crimp:
		tot += k[1]
	return {"q": word_of(0.6 * pow(right_ / float(crossings()), 1.6) + 0.4 * minf(1.0, tot / MARKS)), "n": 4}


func next_col() -> int:
	var e := ends(row)
	for c in N:
		if col_x(c) > lerpf(e.x, e.y, head) and absf(col_x(c) - C.x) < (e.y - e.x) * 0.5:
			return c
	return -1


func label() -> String:
	match phase:
		"weave":
			if _wait > 0.0:
				return ""
			var c := next_col()
			if c < 0:
				return "And off the edge"
			return "Move right · mouse up to go OVER" if should(row, c) else "Move right · mouse down to go UNDER"
		"crimp":
			return "Click as the fork reaches each mark"
	return ""


# ---------------------------------------------------------------- the picture

const CRUST := [Color("7a4e34"), Color("a87448"), Color("d2a066"), Color("eac48a"), Color("f8e2b4"), Color("fff4d8")]
const JAM := [Color("2a1020"), Color("4a1630"), Color("74203c"), Color("a23048"), Color("d2586a")]


func _paint_base() -> void:
	paint_card()
	for y in range(8, 156):   # a tea towel under the dish, checked
		for x in range(20, 197):
			if x in [20, 196] or y in [8, 155]:
				px(x, y, P.ink)
				continue
			var k := (1 if (x / 9) % 3 == 0 else 0) + (1 if (y / 9) % 3 == 0 else 0)
			px(x, y, [P.cream, Color("b8cfc6"), P.dteal][k] if (x + y) % 2 or k != 1 else [P.cream, Color("a9c3b9"), P.dteal][k])
	ell(C.x + 4, C.y + 9, RX + 15, RY + 14, Color(P.ink, 0.42))
	_paint_pie()
	store_base()


## The dish, its filling and the strips that run down.
func _paint_pie() -> void:
	ell(C.x, C.y + 4, RX + 14, RY + 13, P.ink)
	ell(C.x, C.y + 3, RX + 13, RY + 12, Color("7f3f34"))   # a red clay dish
	for y in range(int(C.y - RY) - 14, int(C.y + RY) + 15):
		for x in range(int(C.x - RX) - 15, int(C.x + RX) + 16):
			var d := Vector2(x + 0.5 - C.x, y + 0.5 - C.y)
			var r := Vector2(d.x / (RX + 13.0), d.y / (RY + 12.0)).length()
			var dish := Vector2(d.x / (RX + 9.0), d.y / (RY + 8.5)).length()
			var fill := Vector2(d.x / (RX - 2.0), d.y / (RY - 2.0)).length()
			var facing := (-d.x * 0.6 - d.y * 0.8) / maxf(1.0, d.length())
			if r > 1.0:
				if r < 1.02:
					px(x, y, P.ink)
			elif dish > 1.0:
				px(x, y, tone([Color("5c2a2a"), Color("8a4336"), Color("b5634a"), Color("dd9070"), Color("f7c3a0")], 0.55 + facing * 0.4, x, y))
			elif fill > 1.0:
				px(x, y, P.ink if dish > 0.985 else tone(CRUST, 0.66 + facing * 0.24 - absf(fill - 1.07) * 2.2, x, y))
			else:
				px(x, y, tone(JAM, 0.22 + noise2(x * 0.12, y * 0.14) * 0.3 - (0.2 if fill > 0.94 and facing > 0.0 else 0.0), x, y))
	for i in 120:   # berries, thick as they come
		var q := sqrt((i + 0.5) / 120.0) * 0.91
		var b := C + Vector2(cos(i * 2.39996) * q * (RX - 4.0), sin(i * 2.39996) * q * (RY - 4.0)) + Vector2(hash1(i) * 3.0, hash1(i + 9) * 3.0) - Vector2(1.5, 1.5)
		var blue := hash1(i + 60) < 0.38
		var r := 3.6 + hash1(i + 30) * 1.8
		ell(b.x, b.y + 0.8, r + 0.8, r + 0.6, JAM[0])
		dome(b.x, b.y, r, r * 0.92, [Color("231a38"), Color("34284f"), Color("4a3c70"), Color("7466a4")] if blue else [Color("5a1830"), Color("8c2440"), Color("bf3b4e"), Color("ee8a88")], 0.02)
		px(int(b.x - r * 0.35), int(b.y - r * 0.4), P.white if i % 2 else P.blush)
	for c in N:
		_strip_v(c, -99.0, 999.0)


## A finished one, neatly woven and crimped, for the oven (cozy_bake.gd).
func whole() -> void:
	_paint_pie()
	over = []
	for r in N:
		over.append({})
		for c in N:
			over[r][c] = should(r, c)
		_laid(r, 999.0)
	for i in 48:
		var q := rim(i * TAU / 48.0, 1.0)
		ell(q.x, q.y, 1.6, 1.6, CRUST[1 if i % 2 else 4])


## One strip across the pie, from y0 to y1 of it.
func _strip_v(c: int, y0: float, y1: float) -> void:
	var x := col_x(c)
	var l := half((c - 2) * GX_, RX - 6.0, RY - 6.0) + 5.0
	for y in range(maxi(int(C.y - l), int(y0)), mini(int(C.y + l), int(y1)) + 1):
		px(int(x) + HW + 1, y + 1, Color(P.ink, 0.45))
		px(int(x) + HW + 2, y + 1, Color(P.ink, 0.25))
		for w in range(-HW - 1, HW + 2):
			var u := w / float(HW)
			px(int(x) + w, y, CRUST[0] if absi(w) > HW else tone(CRUST, 0.76 - u * 0.2 - u * u * 0.18 + (noise2(x + w * 0.5, y * 0.35) - 0.5) * 0.22, int(x) + w, y))


## A column of the running strip: `lift` pixels off the pie, its shadow falling that far away.
func _strip_h(x: int, y: float, lift: float, u0: float) -> void:
	var dy := int(roundf(y - lift))
	for k in 2:
		px(x + int(lift * 0.6), int(y) + HW + 1 + k + int(lift * 0.4), Color(P.ink, 0.4 - k * 0.15))
	for w in range(-HW - 1, HW + 2):
		var u := w / float(HW)
		px(x, dy + w, CRUST[0] if absi(w) > HW else tone(CRUST, 0.76 - u * 0.24 - u * u * 0.14 + (noise2(x * 0.35 + u0, w * 0.5 + y) - 0.5) * 0.22 + lift * 0.012, x, dy + w))


## Row `r`, laid as far as `to`: over the strips it went over, the others go back on top.
func _laid(r: int, to: float) -> void:
	var e := ends(r)
	var y := row_y(r)
	for x in range(int(e.x) - 5, int(minf(to, e.y + 5.0)) + 1):
		var lift := 0.0
		for c in N:
			if over.size() > r and over[r].get(c, false):
				lift = maxf(lift, 2.0 * (1.0 - smoothstep(4.0, 9.0, absf(x - col_x(c)))))   # it rides up over the strip below
		_strip_h(x, y, lift, r * 17.0)
	for c in N:
		if over.size() > r and over[r].has(c) and not over[r][c]:
			_strip_v(c, y - HW - 3, y + HW + 3)


func draw(dt: float) -> void:
	if not ensure_base("pie"):
		_paint_base()
	begin()
	if _woven == null:
		_woven = layer(func() -> void:
			for r in mini(row, N):
				_laid(r, 999.0))
	lay(_woven)
	if phase == "weave":
		_weaving()
	else:
		_crimping()
	stars(8, 8, 3 if phase == "end" and result().q == "perfect" else mini(2, row / 2), 3)
	draw_fx(dt)


func _weaving() -> void:
	var e := ends(row)
	var y := row_y(row)
	var x1 := lerpf(e.x - 4.0, e.y + 5.0, head)
	_laid(row, x1 - 10.0)
	var up := 7.0 * maxf(0.0, h)
	var tail := 0
	for x in range(int(x1) - 10, int(x1) + 17):   # the loose end: up in the air, or nosing in under the next one
		var k := (x - x1 + 10.0) / 27.0
		var l := up * smoothstep(0.0, 0.7, k) - 3.0 * maxf(0.0, -h) * smoothstep(0.0, 0.6, k)
		if x > 14 and _wait <= 0.0:
			_strip_h(x, y, l, row * 17.0)
			tail = int(roundf(y - l))
	if _wait <= 0.0:
		rect(int(x1) + 17, tail - HW, 1, HW * 2 + 1, CRUST[0])
	if h < 0.0 and _wait <= 0.0:   # the strips it goes under lie over its nose, lifted a little to let it by
		for c in N:
			if absf(col_x(c) - x1) < 24.0 and not (over.size() > row and over[row].get(c, false)):
				_strip_v(c, y - HW - 4, y + HW + 4)
	var c := next_col()
	if c >= 0 and _wait <= 0.0:   # which way the next one wants
		var up_ := should(row, c)
		var q := Vector2(col_x(c), y + (-19.0 if up_ else 19.0) + sin(t * 6.0) * 1.5)
		var rows := ["......o......", ".....oao.....", "....oaaao....", "...oaaaaao...", "..oaaaaaaao..", ".oooooaooooo.", ".....oao.....", ".....oao.....", ".....ooo....."]
		if not up_:
			rows.reverse()
		sprite(int(q.x) - 6, int(q.y) - 4, rows, {"o": P.ink, "a": P.gold if (h > 0.2) == up_ and absf(h) > 0.2 else P.white})


func _crimping() -> void:
	for m in MARKS:   # where to press
		var p := rim(m / float(MARKS) * TAU, 1.0)
		if not hitm[m] and phase == "crimp":
			var close := absf(angle_difference(a, m / float(MARKS) * TAU)) < 0.17 * TAU / MARKS
			ell(p.x, p.y, 3.4, 3.4, P.ink)
			ell(p.x, p.y, 2.4, 2.4, P.gold if close else P.rose)
	for k in crimp:   # four grooves each
		for j in 4:
			var g: float = k[0] + (j - 1.5) * 0.062
			var p := rim(g, 0.955)
			var q := rim(g, 1.055)
			line(p.x, p.y, q.x, q.y, CRUST[0], 1)
			line(p.x + 1, p.y, q.x + 1, q.y, CRUST[5], 1)
	if phase != "crimp":
		return
	var push := 7.0 * sin(clampf(_press / 0.16, 0.0, 1.0) * PI)
	var tip := rim(a, 1.0)
	var d := (tip - C).normalized()
	var n := Vector2(-d.y, d.x)
	var o := tip + d * (9.0 - push)   # the tines' ends
	line(o.x + 4, o.y + 6, o.x + d.x * 40 + 4, o.y + d.y * 40 + 6, Color(P.ink, 0.25), 7)
	for pass_ in [[P.ink, 3], [P.iron4, 1]]:
		for j in 4:
			var s := n * (j - 1.5) * 4.0
			line(o.x + s.x, o.y + s.y, o.x + s.x + d.x * 12, o.y + s.y + d.y * 12, pass_[0], pass_[1])
	var b := o + d * 13.0
	line(b.x - n.x * 7, b.y - n.y * 7, b.x + n.x * 7, b.y + n.y * 7, P.ink, 6)
	line(b.x - n.x * 6, b.y - n.y * 6, b.x + n.x * 6, b.y + n.y * 6, P.iron4, 4)
	line(b.x, b.y, b.x + d.x * 60, b.y + d.y * 60, P.ink, 7)
	line(b.x, b.y, b.x + d.x * 60, b.y + d.y * 60, P.iron3, 5)
	line(b.x - 1, b.y - 1, b.x + d.x * 60 - 1, b.y + d.y * 60 - 1, P.white, 1)
