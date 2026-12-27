class_name CozyCoffee
extends CozyTreat
## Coffee by hand. Grinding: steady circles with the mouse turn the crank; the beans sink and the drawer fills. Then the pour: hold
## the button and move the kettle's spout round over the grounds, wetting all of them, and keep the water between the marks in the cone.

const GLASS := Color("3d3a52")      ## the empty inside of the glass, over the dark board
const SLOW := 5.0                ## the gold band, radians a second
const FAST := 9.0
const TOPW := 14.0               ## top of the speed gauge
const TURNS := 13.0
const LOW := 0.42
const HIGH := 0.72
const M := Vector2(92, 46)       ## the mill's hub
const F := Vector2(116, 66)       ## the filter's mouth
const FR := Vector2(54, 25)

var phase := "grind"
var hand := Vector2(20, 0)
var ang := 0.0
var _last := 0.0
var _acc := 0.0
var w := 0.0                     ## how fast it goes, smoothed
var ground := 0.0                ## 0..1
var _good := 0.0
var _all := 0.0
var spout := Vector2(100, 60)
var pouring := false
var lvl := 0.0                   ## water standing in the cone
var brewed := 0.0                ## 0..1 in the glass
var wet := PackedFloat32Array()
var _pgood := 0.0
var _pall := 0.0
var spilt := 0.0
var _wait := 0.0
var _flow := 0.0
var _slid := 0.0
var _bloomed := false
var _drip := 0.0


func _init() -> void:
	wet.resize(144)


func move(rel: Vector2) -> void:
	if phase == "grind":
		hand += rel
		if hand.length() > 26.0:
			hand = hand.normalized() * 26.0
	elif phase == "pour":
		spout = (spout + rel * 0.32).clamp(F - Vector2(48, 20), F + Vector2(48, 20))


func press(down: bool) -> void:
	pouring = down and phase == "pour"


func step(dt: float) -> void:
	if t == 0.0:
		snd("beans_in")
	t += dt
	match phase:
		"grind":
			_grind(dt)
		"swap":
			_slid = minf(1.0, _slid + dt * 1.1)
			if _slid >= 1.0:
				phase = "pour"
		"pour":
			_pour(dt)
		"end":
			_wait -= dt
			done = _wait <= 0.0


func _grind(dt: float) -> void:
	if _wait > 0.0:
		_wait -= dt
		w = lerpf(w, 0.0, minf(1.0, dt * 6.0))
		ang += w * dt
		if _wait <= 0.0:
			phase = "swap"
			snd("coffee_drawer")
		return
	var goal := hand.angle() if hand.length() > 8.0 else _last
	var d := angle_difference(_last, goal)
	_last = goal
	_acc = absf(d) / maxf(dt, 0.001)
	w = lerpf(w, minf(_acc, 20.0), minf(1.0, dt * 5.0))
	ang += d
	ground = minf(1.0, ground + absf(d) / (TURNS * TAU))
	if w > 1.0:
		hum("grind", clampf(w / 12.0, 0.15, 0.8), 0.7 + w * 0.045)
		_all += dt
		if w >= SLOW and w <= FAST:
			_good += dt
		if int(ang * 2.0) != int((ang - d) * 2.0):
			jitter = 0.4
			if ground < 0.8 and rng.randf() < 0.3:
				snd("bean_crack")
	if ground >= 1.0:
		hit(M.x, M.y - 18, word_of(steady()).replace("plain", "miss"), 3)
		_wait = 0.7


func steady() -> float:
	return minf(1.0, _good / maxf(0.1, _all) * 1.15)


func evenly() -> float:
	var n := 0
	var of := 0
	for i in 144:
		if Vector2(i % 12 - 5.5, i / 12 - 5.5).length() < 5.6:
			of += 1
			n += 1 if wet[i] > 0.3 else 0
	return n / float(of)


func _pour(dt: float) -> void:
	_flow = move_toward(_flow, 1.0 if pouring else 0.0, dt * 6.0)
	if _flow > 0.1:
		lvl += dt * 0.40 * _flow
		hum("coffee", 0.6 * _flow, 1.0)
		if brewed == 0.0 and not _bloomed:
			_bloomed = true
			snd("coffee_bloom")
		var c := Vector2((spout.x - F.x) / FR.x, (spout.y - F.y) / FR.y) * 6.0
		for i in 144:
			var q := Vector2(i % 12 - 5.5, i / 12 - 5.5) - c
			if q.length() < 2.4:
				wet[i] = minf(1.0, wet[i] + dt * 3.0)
	var run := minf(lvl, dt * lerpf(0.05, 0.19, minf(1.0, lvl * 2.0)))
	lvl -= run
	_drip -= dt
	if run > 0.0 and _flow < 0.1 and _drip <= 0.0:   # heard once the kettle is up
		_drip = rng.randf_range(0.35, 0.7)
		snd("coffee_drip")
	brewed = minf(1.0, brewed + run / 1.55)
	if brewed > 0.04:
		_pall += dt
		if lvl >= LOW and lvl <= HIGH:
			_pgood += dt
	if lvl > 1.0:   # over the paper's edge
		lvl = 1.0
		spilt += dt
		if int(spilt * 12.0) != int((spilt - dt) * 12.0):
			emit(F.x + (50.0 if int(spilt * 12.0) % 2 else -50.0), F.y + 8, 0, 20, Color("8a5a34"), 0.6, 220.0, 2.0)
	if brewed >= 1.0:
		var q := cup()
		hit(F.x, 130, word_of(q).replace("plain", "miss"), 5)
		if Sfx.is_node_ready() and q >= 0.8:
			Sfx.jackpot()
		pouring = false
		phase = "end"
		_wait = 1.2


func cup() -> float:
	return clampf(0.65 * minf(1.0, _pgood / maxf(0.1, _pall) * 1.3) + 0.35 * evenly() - spilt * 0.4, 0.0, 1.0)


func result() -> Dictionary:
	return {"q": word_of(0.45 * steady() + 0.55 * cup()), "n": 2}


func label() -> String:
	match phase:
		"grind":
			if _wait > 0.0:
				return "Smells wonderful"
			if w > FAST:
				return "Slower: steady circles"
			return "Steady circles with the mouse" if w >= SLOW else "Circle the mouse to turn the crank"
		"pour":
			if lvl > HIGH:
				return "Let it drip through a moment"
			return "Hold E or click to pour · move round over the grounds"
	return ""


# ---------------------------------------------------------------- the picture

const BEAN := [Color("1c1014"), Color("38201c"), Color("553022"), Color("7a4a30"), Color("a87048")]
const CHINA := [Color("8b8790"), Color("b6b4bb"), Color("d8d8dc"), Color("f0efee"), Color("ffffff")]


func _table() -> void:
	paint_card()
	for y in range(118, H - 3):   # a pale counter
		for x in range(4, W - 4):
			px(x, y, P.ink if y == 118 else tone([P.wood, P.wood2, P.wood3, P.caramel], (0.95 if y == 119 else 0.55) + sin(y * 0.8 + noise2(x * 0.03, y * 0.4) * 6.0) * 0.12, x, y))


func _mill() -> void:
	_table()
	paint_gauge(func(v: float) -> Color: return BEAN[1].lerp(P.caramel, v), Vector2(SLOW, FAST) / TOPW, Vector2(SLOW - 1.4, FAST + 1.6) / TOPW)
	ell(M.x + 6, 146, 56, 7, Color(P.ink, 0.45))
	rect(44, 82, 97, 63, P.ink)   # a wooden box, dovetailed at the corners
	for y in range(83, 144):
		for x in range(45, 140):
			px(x, y, tone([P.bark, P.wood, P.wood2, P.wood3], 0.62 - (x - 45) / 95.0 * 0.3 + sin(y * 0.55 + noise2(x * 0.04, y * 0.25) * 7.0) * 0.13, x, y))
	for y in range(84, 142, 10):
		for x in [45, 133]:
			rect(x, y, 6, 5, P.bark if x > 100 else P.wood)
			rect(x, y, 6, 1, P.wood3)
	rect(38, 76, 109, 8, P.ink)   # top and bottom boards
	rect(38, 141, 109, 7, P.ink)
	for x in range(39, 146):
		for y in range(77, 83):
			px(x, y, tone([P.wood, P.wood2, P.wood3, P.caramel], 0.95 - (y - 77) * 0.13 - (x - 39) * 0.002, x, y))
		for y in range(142, 147):
			px(x, y, tone([P.bark, P.wood, P.wood2, P.wood3], 0.8 - (y - 142) * 0.16, x, y))
	ell(M.x, 76, 38, 6, P.ink)   # the brass bowl's foot
	for y in range(46, 77):   # and its flank
		var f := (y - 46) / 30.0
		var hw := lerpf(43.0, 17.0, pow(f, 1.4)) + 8.0 * smoothstep(0.8, 1.0, f)
		for x in range(int(M.x - hw) - 1, int(M.x + hw) + 2):
			var u := (x + 0.5 - M.x) / hw
			px(x, y, P.ink if absf(u) > 1.0 else tone(CozyStir.BRASS, 0.85 - absf(u + 0.35) * 0.85 - f * 0.12 + (0.3 if absf(u + 0.62) < 0.05 else 0.0), x, y))
	ell(M.x, M.y, 45, 17, P.ink)
	for y in range(28, 65):
		for x in range(46, 139):
			var q := Vector2((x + 0.5 - M.x) / 44.0, (y + 0.5 - M.y) / 16.0)
			if q.length() <= 1.0:
				px(x, y, tone(CozyStir.BRASS, (0.75 - q.x * 0.35 - q.y * 0.1) if q.length() > 0.92 else (0.30 + q.y * 0.25 + q.x * 0.12), x, y))


## Where the beans' top is.
func _beans() -> void:
	var y := M.y + 1.0 + ground * 9.0
	var rx := lerpf(39.0, 22.0, ground)
	var ry := lerpf(13.0, 5.0, ground)
	if ground >= 1.0:
		return
	ell(M.x, y, rx, ry, BEAN[0])
	for i in 70:
		var q := sqrt((i + 0.5) / 70.0) * 0.93
		var a := i * 2.39996 + ang * 0.22 * (1.0 - q)   # the crank stirs the middle round
		var p := Vector2(M.x + cos(a) * q * rx, y + sin(a) * q * ry - (1.0 - q) * 2.0 + (sin(t * 40.0 + i) * 0.6 if w > 2.0 and q < 0.6 else 0.0))
		dome(p.x, p.y, 3.4, 2.3, BEAN, -0.05 + hash1(i) * 0.25)
		var s := 1 if hash1(i + 5) < 0.5 else -1
		px(int(p.x) - 1, int(p.y) - s, BEAN[0])
		px(int(p.x), int(p.y), BEAN[0])
		px(int(p.x) + 1, int(p.y) + s, BEAN[0])


func _drawer() -> void:
	var open := 15.0 * smoothstep(0.0, 1.0, clampf((0.6 - _wait) / 0.5, 0.0, 1.0)) if ground >= 1.0 else 0.0
	var y := 102 + int(open * 0.5)
	if open > 0.0:   # pulled out: a drawer full of grounds
		rect(63, 100, 60, 8 + int(open), P.ink)
		for yy in range(101, 106 + int(open)):
			for x in range(66, 120):
				px(x, yy, tone(BEAN, 0.55 + (noise2(x * 0.7, yy * 0.8) - 0.5) * 0.9, x, yy))
		y = 104 + int(open)
	rect(62, y, 62, 30, P.ink)
	for yy in range(y + 1, y + 29):
		for x in range(63, 123):
			var e := x < 65 or x > 120 or yy < y + 3 or yy > y + 26
			px(x, yy, tone([P.bark, P.wood, P.wood2, P.wood3, P.caramel], (0.85 if yy < y + 3 or x < 65 else 0.25) if e else 0.62 - (x - 63) / 150.0 + sin(yy * 0.6 + noise2(x * 0.05, yy * 0.3 + 50.0) * 6.0) * 0.1, x, yy))
	rect(78, y + 8, 31, 9, P.ink)   # a little window: how much is ground
	rect(79, y + 9, 29, 7, P.plum)
	var fill := int(29 * ground)
	for x in range(79, 79 + fill):
		for yy in range(y + 9, y + 16):
			px(x, yy, tone(BEAN, 0.65 + (noise2(x * 0.8, yy * 0.8) - 0.5) * 0.8, x, yy))
	ell(93, y + 22, 4.5, 4.5, P.ink)
	dome(93, y + 22, 3.5, 3.5, CozyStir.BRASS, 0.1)


func _crank() -> void:
	var k := Vector2(M.x + cos(ang) * 50.0, 33.0 + sin(ang) * 12.0)
	var hub := Vector2(M.x, 33)
	var sh := Vector2(k.x + 4, k.y + 18)
	if Vector2((sh.x - M.x) / 42.0, (sh.y - M.y) / 15.0).length() < 1.0:
		ell(sh.x, sh.y, 6, 3, Color(P.ink, 0.35))
	line(hub.x, hub.y + 14 + ground * 6.0, hub.x, hub.y, P.ink, 7)   # the shaft
	line(hub.x, hub.y + 14 + ground * 6.0, hub.x, hub.y, P.iron2, 5)
	line(hub.x - 1, hub.y + 14, hub.x - 1, hub.y, P.iron4, 1)
	var arm := func() -> void:
		line(hub.x, hub.y, k.x, k.y, P.ink, 8)
		line(hub.x, hub.y, k.x, k.y, P.iron2, 6)
		line(hub.x, hub.y - 2, k.x, k.y - 2, P.iron4, 2)
	var knob := func() -> void:
		line(k.x, k.y, k.x, k.y - 6, P.ink, 5)
		ell(k.x, k.y - 11, 8, 8.5, P.ink)
		dome(k.x, k.y - 11, 6.8, 7.2, [P.bark, P.wood, P.wood2, P.wood3, P.caramel], 0.05)
	if sin(ang) < 0.0:
		knob.call()
		arm.call()
	else:
		arm.call()
		knob.call()
	ell(hub.x, hub.y, 7, 5.5, P.ink)
	dome(hub.x, hub.y, 5.6, 4.2, CozyStir.BRASS, 0.12)


func draw(dt: float) -> void:
	if phase == "grind" or (phase == "swap" and _slid < 0.5):
		if not ensure_base("mill"):
			_mill()
			store_base()
		begin()
		_beans()
		_drawer()
		_crank()
		needle(w / TOPW, dt, w > FAST + 1.6)
		if w > 3.0 and _wait <= 0.0 and rng.randf() < dt * 14.0:
			emit(M.x + rng.randf_range(-20, 20), M.y, rng.randf_range(-26, 26), rng.randf_range(-46, -22), BEAN[3], 0.5, 190.0)
	else:
		if not ensure_base("drip"):
			_table()
			_glass_back()
			paint_gauge(func(v: float) -> Color: return Color("4a2c22").lerp(Color("bfe0e6"), v * 0.8), Vector2(LOW, HIGH), Vector2(LOW - 0.14, HIGH + 0.12))
			store_base()
		begin()
		_coffee()
		_cone()
		_kettle()
		needle(lvl, dt, lvl > HIGH + 0.12)
	stars(8, 8, 3 if phase == "end" and result().q == "perfect" else (1 if ground >= 1.0 else 0) + (1 if brewed >= 1.0 else 0), 3)
	draw_fx(dt)


# The glass jug: a round belly, y 104 to 150.
func _belly(y: float) -> float:
	var f := clampf((y - 104.0) / 46.0, 0.0, 1.0)
	return lerpf(17.0, 37.0, sin(minf(1.0, f * 1.25) * PI * 0.5)) - 7.0 * pow(maxf(0.0, f - 0.8) / 0.2, 2.0)


func _glass_back() -> void:
	ell(F.x + 6, 151, 44, 5, Color(P.ink, 0.4))
	for pass_ in [[P.ink, 6.5], [Color("6f8fa0"), 4.0], [P.ice, 1.5]]:   # its handle
		for k in 26:
			var a := -1.2 + k * 0.096
			ell(F.x + 33 + cos(a) * 15, 127 + sin(a) * 14, pass_[1] * 0.5, pass_[1] * 0.5, pass_[0])
	for y in range(103, 151):
		var hw := _belly(y)
		rect(int(F.x - hw) - 1, y, int(hw * 2) + 3, 1, P.ink)
		if y > 103 and y < 150:
			rect(int(F.x - hw), y, int(hw * 2) + 1, 1, GLASS)


func _coffee() -> void:
	var top := lerpf(148.0, 113.0, brewed)
	for y in range(int(top), 149):
		var hw := _belly(y) - 2.0
		for x in range(int(F.x - hw), int(F.x + hw) + 1):
			var u := (x - F.x) / hw
			px(x, y, tone([Color("1c1014"), Color("381c18"), Color("5a2e1e"), Color("8a4c28"), Color("c07c3c")], 0.30 + (0.30 if y < top + 2 else 0.0) + 0.35 * pow(absf(u), 6.0) - u * 0.08, x, y))
	if lvl > 0.02 and phase == "pour":   # it drips, faster when the cone is full
		for k in 3:
			var ph := fposmod(t * lerpf(1.6, 3.4, lvl) + k / 3.0, 1.0)
			var y := lerpf(106.0, top, ph * ph)
			if y < top:
				rect(int(F.x) - 1, int(y), 2, 3, Color("8a4c28"))
		var rr := fposmod(t * 2.2, 1.0) * 14.0
		for s in [-1, 1]:
			px(int(F.x + s * rr), int(top), Color("d79a58"))
	for y in range(106, 148):   # the glass in front: a long shine down its shoulder
		var hw := _belly(y)
		px(int(F.x - hw) + 1, y, Color(P.ice, 0.7))
		px(int(F.x + hw) - 1, y, Color("6f8fa0", 0.8))
		if y > 112 and y < 140:
			rect(int(F.x - hw * 0.72), y, 3 if y < 130 else 2, 1, Color(P.white, 0.42))
	rect(int(F.x) - 18, 103, 37, 2, Color(P.white, 0.6))


func _cone() -> void:
	lay(kept("cone", W, H, func() -> void:
		for y in range(int(F.y), 105):   # a white china dripper, ribbed, on its own saucer
			var f := (y - F.y) / (104.0 - F.y)
			var hw := lerpf(FR.x + 4.0, 13.0, f)
			for x in range(int(F.x - hw) - 1, int(F.x + hw) + 2):
				var u := (x + 0.5 - F.x) / hw
				px(x, y, P.ink if absf(u) > 1.0 else tone(CHINA, 0.78 - absf(u + 0.3) * 0.55 - f * 0.12 + sin(asin(clampf(u, -1, 1)) * 11.0) * 0.07, x, y))
		ell(F.x, 103, 29, 5, P.ink)
		ell(F.x, 102, 28, 4, CHINA[2])
		ell(F.x - 4, 101, 20, 2.2, CHINA[4])
		ell(F.x, F.y, FR.x + 5.0, FR.y + 3.0, P.ink)
		ell(F.x, F.y, FR.x + 4.0, FR.y + 2.0, CHINA[4])
		ell(F.x, F.y + 0.5, FR.x + 1.5, FR.y, CHINA[1])
		for y in range(int(F.y - FR.y), int(F.y + FR.y) + 1):   # the paper, folded into it
			for x in range(int(F.x - FR.x), int(F.x + FR.x) + 1):
				var q := Vector2((x + 0.5 - F.x) / FR.x, (y + 0.5 - F.y) / FR.y)
				if q.length() <= 1.0:
					px(x, y, tone([Color("a88660"), Color("cfae84"), Color("ead2ac"), Color("f8ead0")], 0.6 + q.y * 0.35 + q.x * 0.12 + sin(q.angle() * 16.0) * 0.10, x, y))))
	var k := lerpf(0.74, 0.96, lvl)   # the water's edge climbs the paper as it fills
	var c := F + Vector2(0, lerpf(6.0, 1.0, lvl))
	var r := FR * k
	var paint := func() -> void:
		for y in range(int(c.y - r.y), int(c.y + r.y) + 1):
			for x in range(int(c.x - r.x), int(c.x + r.x) + 1):
				var q := Vector2((x + 0.5 - c.x) / r.x, (y + 0.5 - c.y) / r.y)
				if q.length() > 1.0:
					continue
				var u := clampf(q.x * 6.0 + 5.5, 0.0, 10.99)
				var v := clampf(q.y * 6.0 + 5.5, 0.0, 10.99)
				var i := int(v) * 12 + int(u)
				var we := lerpf(lerpf(wet[i], wet[i + 1], u - int(u)), lerpf(wet[i + 12], wet[i + 13], u - int(u)), v - int(v))
				var nn := noise2(x * 0.55, y * 0.75)
				var dry := 0.52 + (nn - 0.5) * 0.9 - q.y * 0.1
				if we < 0.25 + (nn - 0.5) * 0.3:
					px(x, y, tone(BEAN, dry, x, y))
				elif lvl > 0.14:   # under water: dark, with a tan foam that swirls
					var foam := noise2(x * 0.11 + cos(q.length() * 5.0 + t * 0.5) * 1.6, y * 0.2 + sin(q.length() * 5.0 + t * 0.5) * 1.6)
					var s := 0.24 + foam * 0.62 + (0.28 if q.length() > 0.9 else 0.0)
					px(x, y, tone([Color("28140f"), Color("4a281a"), Color("7a4a2a"), Color("b27c48"), Color("e0b47c")], s, x, y))
				else:
					px(x, y, tone([BEAN[0], BEAN[1], BEAN[2]], dry * 0.7, x, y))
	_frame += 1
	if _brew == null or _frame % 3 == 0:   # it moves slowly: three frames to a picture
		_brew = layer(paint)
	lay(_brew)
	for i in 16:   # bubbles where it blooms
		var ph := fposmod(t * 0.8 + hash1(i), 1.0)
		var a := i * 2.4
		var q := 0.2 + 0.7 * hash1(i + 11)
		var ci := clampi(int(sin(a) * q * 6.0 + 5.5), 0, 11) * 12 + clampi(int(cos(a) * q * 6.0 + 5.5), 0, 11)
		if wet[ci] > 0.4 and ph < 0.7:
			ring(c.x + cos(a) * q * r.x, c.y + sin(a) * q * r.y, 1.0 + ph * 2.4, 0.8 + ph * 1.6, 1, Color("f0cf9c"))
	if brewed > 0.05 and phase != "end":
		wisp(F.x - 10, F.y - 14, 4, Color(P.white, 0.2), 40.0)


var _brew: Image
var _frame := 0


func _kettle() -> void:
	if phase == "end":
		return
	var into := 1.0 - smoothstep(0.5, 1.0, _slid)
	var q := spout + Vector2(into * -120.0, -20.0 - into * 30.0)   # the spout's lip, above the water
	var tilt := _flow * 3.0
	if _flow > 0.1:
		var y1 := spout.y + lerpf(6.0, 1.0, lvl)
		var sway := sin(t * 23.0) * 0.6
		rect(int(q.x) - 2 + int(sway), int(q.y) + 1, 4, int(y1 - q.y), Color("7fb2c4"))
		rect(int(q.x) - 1 + int(sway), int(q.y) + 1, 2, int(y1 - q.y), P.white)
		for k in 3:
			var rr := fposmod(t * 2.0 + k / 3.0, 1.0)
			ring(spout.x, y1, 3.0 + rr * 9.0, 1.5 + rr * 4.0, 1, Color(P.white, 0.7 * (1.0 - rr)))
	# the pot at the left, a thin goose neck up out of it, over and down to the lip
	var a0 := Vector2(q.x - 50, q.y + 12 - tilt)
	var pts: Array[Vector2] = []
	for k in 25:
		pts.append(q.bezier_interpolate(q + Vector2(-3, -20), q + Vector2(-24, -20), a0, k / 24.0))
	for pass_ in [[P.ink, 1.6, 1.0], [CozyCocoa.COPPER[1], 0.0, 1.0], [CozyCocoa.COPPER[3], -1.0, 0.6]]:
		for k in 25:
			var rad: float = maxf(0.8, (lerpf(2.4, 5.6, k / 24.0) + pass_[1]) * pass_[2])
			var up := 1.0 if pass_[1] < 0.0 else 0.0
			ell(pts[k].x - up, pts[k].y - up, rad, rad, pass_[0])
	lay(kept("kettle", 100, 100, _paint_kettle), Vector2i((a0 - Vector2(82, 54)).round()))


func _paint_kettle() -> void:   # its neck joins at (82, 54)
	var c := Vector2(48, 58)
	var cop := CozyCocoa.COPPER
	for k in 40:   # the handle, over the top
		var a := PI + 0.35 + k / 39.0 * (PI - 0.7)
		ell(c.x + cos(a) * 30, c.y - 14 + sin(a) * 30, 3.8, 3.8, P.ink)
	for k in 40:
		var a := PI + 0.35 + k / 39.0 * (PI - 0.7)
		var wood := k > 9 and k < 30
		ell(c.x + cos(a) * 30, c.y - 14 + sin(a) * 30, 2.6, 2.6, P.wood if wood else cop[1])
		px(int(c.x + cos(a) * 31 - 1), int(c.y - 15 + sin(a) * 31), P.wood3 if wood else cop[3])
	for y in range(int(c.y) - 22, int(c.y) + 28):   # a squat body: round shoulders, a rolled foot
		var f := (y - c.y + 22.0) / 49.0
		var hw := 39.0 * pow(sin(clampf(0.16 + f * 0.62, 0.0, 1.0) * PI), 0.55) + (1.5 if f > 0.93 else 0.0)
		for x in range(int(c.x - hw) - 1, int(c.x + hw) + 2):
			var u := (x + 0.5 - c.x) / hw
			if absf(u) > 1.0 or y in [int(c.y) - 22, int(c.y) + 27]:
				px(x, y, P.ink)
				continue
			var s := 0.62 - absf(u + 0.32) * 0.62 - f * 0.20
			if absf(u + 0.5) < 0.07 and f > 0.2 and f < 0.75:
				s += 0.38   # the window in it
			if absf(f - 0.34) < 0.02 or f > 0.93:
				s -= 0.28
			px(x, y, tone(cop, s + (noise2(x * 0.12, y * 0.12) - 0.5) * 0.12, x, y))
	ell(c.x, c.y - 21, 20, 6, P.ink)
	dome(c.x, c.y - 22, 18.5, 5, cop, 0.05)
	ell(c.x, c.y - 29, 4.5, 4, P.ink)
	dome(c.x, c.y - 29.5, 3.4, 3, [P.bark, P.wood, P.wood2, P.wood3], 0.1)
