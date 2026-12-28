class_name CozySyrup
extends CozyTreat
## A batch of maple syrup at Birch Hill (syrup_mill.gd). The fire first: every click puts a split log on, and the needle has to stay in the gold while the
## sap boils down. Then the colour: it darkens from gold to nearly black, and a click draws it off, best at amber. Then three bottles: hold to
## pour, let go at the line on the neck.

const HOT := Vector2(0.50, 0.74)      ## the gold band of the fire
const AMBER := Vector2(0.46, 0.64)    ## the grade to draw it off at
const LINE := 0.80                    ## how full a bottle should be
const SECS := 13.0                    ## of good boiling
const SAP := [[0.0, Color("ece2b4")], [0.25, Color("f0c864")], [0.5, Color("dc8c2c")], [0.7, Color("a84e1a")], [1.0, Color("4a1e12")]]
const PAN := Rect2i(24, 62, 152, 32)  ## the pan, cut open along its front
const NECK := Vector2(104, 62)        ## the tap's mouth, over the bottle

var phase := "fire"
var hot := 0.30
var boiled := 0.0       ## 0..1
var shade := 0.0        ## 0 sap .. 1 burnt
var logs := 0
var fill := PackedFloat32Array([0.0, 0.0, 0.0])
var at := 0             ## the bottle under the tap
var _push := 0.0        ## heat a log has still to give
var _good := 0.0
var _all := 0.0
var _wait := 0.0
var _flow := 0.0
var _down := false
var _slide := 0.0


func press(down: bool) -> void:
	_down = down
	if not down or _wait > 0.0:
		return
	if phase == "fire":
		logs += 1
		_push += 0.17
		jitter = 0.6
		snd("log_set")
		for i in 9:
			emit(100 + rng.randf_range(-16, 16), 128, rng.randf_range(-30, 30), rng.randf_range(-60, -25), P.gold if i % 2 else P.orange, 0.6, 120.0)
	elif phase == "color":
		_draw_off()


func step(dt: float) -> void:
	if t == 0.0:
		snd("log_crack")
	t += dt
	match phase:
		"fire":
			_boil(dt)
		"color":
			_colour(dt)
		"pour":
			_fill(dt)
		"end":
			_wait -= dt
			done = _wait <= 0.0


func _boil(dt: float) -> void:
	var give := minf(_push, dt * 0.45)
	_push -= give
	hot = clampf(hot + give - dt * (0.055 + hot * 0.075), 0.0, 1.0)
	_all += dt
	if hot >= HOT.x and hot <= HOT.y:
		_good += dt
	boiled = minf(1.0, boiled + dt / SECS * clampf(hot / HOT.x, 0.25, 1.0))
	shade = boiled * 0.22
	hum("cocoa", 0.25 + hot * 0.6, 0.8 + hot * 0.4)
	if hot > 0.92 and int(t * 10.0) != int((t - dt) * 10.0):   # it foams over the side
		emit(PAN.position.x + (0 if int(t * 10.0) % 2 else PAN.size.x), PAN.position.y, 0, -10, P.cream, 0.7, 160.0, 2)
	if boiled >= 1.0:
		hit(100, 50, word_of(tended()).replace("plain", "miss"), 3)
		phase = "color"


## How much of the boil the fire was right.
func tended() -> float:
	return minf(1.0, _good / maxf(0.1, _all) * 1.35)


func _colour(dt: float) -> void:
	if _wait > 0.0:
		_wait -= dt
		if _wait <= 0.0:
			phase = "pour"
		return
	hot = lerpf(hot, 0.6, minf(1.0, dt))
	shade = minf(1.0, shade + dt * 0.105)
	hum("cocoa", 0.6, 0.75)
	if shade >= 1.0:
		_draw_off()


func _draw_off() -> void:
	hit(100, 50, word_of(coloured()).replace("plain", "miss"), 5)
	snd("pour_drips")
	_wait = 1.1


func coloured() -> float:
	var off := maxf(AMBER.x - shade, shade - AMBER.y)
	return clampf(1.0 - maxf(0.0, off) * 5.0, 0.0, 1.0)


func _fill(dt: float) -> void:
	if _wait > 0.0:
		_wait -= dt
		_slide = clampf(1.0 - _wait / 0.5, 0.0, 1.0)
		_flow = 0.0
		if _wait <= 0.0:
			at += 1
			_slide = 0.0
			if at == 3:
				var q: String = result().q
				if Sfx.is_node_ready() and q == "perfect":
					Sfx.play("perfect_run")
				phase = "end"
				_wait = 1.2
		return
	var was := _flow
	_flow = move_toward(_flow, 1.0 if _down else 0.0, dt * 7.0)
	fill[at] += dt * _flow * (0.42 + 0.10 * at)   # each a little quicker than the last
	if _flow > 0.1:
		hum("pour", 0.6 * _flow, 0.8 + fill[at] * 0.7)
	if fill[at] >= 1.0:
		fill[at] = 1.0
		for i in 10:
			emit(NECK.x + rng.randf_range(-8, 8), 78, rng.randf_range(-40, 40), rng.randf_range(-30, 0), sap(shade), 0.6, 220.0, 2)
		_next()
	elif was > 0.0 and _flow == 0.0 and fill[at] > 0.25:
		_next()


func _next() -> void:
	hit(NECK.x, 70, word_of(poured(at)).replace("plain", "miss"), 6 + at)
	_flow = 0.0
	_wait = 0.8


func poured(i: int) -> float:
	return 0.0 if fill[i] >= 1.0 else clampf(1.12 - absf(fill[i] - LINE) * 5.0, 0.0, 1.0)


func result() -> Dictionary:
	var q := word_of(0.25 * tended() + 0.40 * coloured() + 0.35 * (poured(0) + poured(1) + poured(2)) / 3.0)
	return {"q": q, "n": {"perfect": 3, "good": 2}.get(q, 1)}


func label() -> String:
	match phase:
		"fire":
			if hot > HOT.y:
				return "Too hot: let it settle"
			return "Boiling down nicely" if hot >= HOT.x else "Click to put a log on"
		"color":
			return "" if _wait > 0.0 else "Click when it turns amber"
		"pour":
			return "Hold click to pour, let go at the line" if _wait <= 0.0 else ""
	return ""


# ---------------------------------------------------------------- the picture

static func sap(v: float) -> Color:
	for i in range(1, SAP.size()):
		if v <= SAP[i][0]:
			return (SAP[i - 1][1] as Color).lerp(SAP[i][1], (v - SAP[i - 1][0]) / (SAP[i][0] - SAP[i - 1][0]))
	return SAP[-1][1]


const TIN := [Color("4a5560"), Color("76848e"), Color("a3b0b6"), Color("cdd8da"), Color("f0f6f4")]
const IRON := [Color("1c181c"), Color("2e2a2e"), Color("443e44"), Color("5e5660"), Color("80767e")]
const BRICK := [Color("5a2a22"), Color("84402e"), Color("a8583c"), Color("c47850")]


func _wall() -> void:   # the sugarhouse's boards
	paint_card()
	for y in range(3, H - 3):
		for x in range(4, W - 4):
			var b := x / 22
			px(x, y, P.bark if x % 22 == 0 else tone([P.bark, P.wood, P.wood2, P.wood3], 0.40 + hash1(b * 7) * 0.22 + sin(x * 0.9 + noise2(x * 0.25, y * 0.03 + b * 9.0) * 6.0) * 0.10 - y * 0.0012, x, y))


func _stove() -> void:
	_wall()
	for y in range(128, H - 3):   # brick feet
		for x in range(22, 179):
			var row := (y - 128) / 7
			var u := x + row % 2 * 9
			px(x, y, P.plum if (y - 128) % 7 == 0 or u % 18 == 0 else tone(BRICK, 0.35 + hash1(row * 31 + u / 18) * 0.5, x, y))
	rect(20, 94, 160, 52, P.ink)
	for y in range(95, 145):
		for x in range(21, 179):
			px(x, y, tone(IRON, 0.62 - (x - 21) / 260.0 - (y - 95) / 120.0 + (0.3 if y < 97 else 0.0), x, y))
	for x in [27, 172]:
		for y in [100, 118, 137]:
			ell(x, y, 2.5, 2.5, P.ink)
			ell(x - 0.5, y - 0.5, 1.5, 1.5, IRON[4])
	rect(56, 100, 88, 42, P.ink)   # its mouth, both doors folded back
	for s in [-1, 1]:
		var x0: int = 40 if s < 0 else 145
		rect(x0, 99, 15, 44, P.ink)
		for y in range(100, 142):
			for x in range(x0 + 1, x0 + 14):
				px(x, y, tone(IRON, 0.75 - absf(x - x0 - 7) * 0.05, x, y))
		ell(x0 + 7, 121, 3, 3, CozyStir.BRASS[1])
		ell(x0 + 6.5, 120, 2, 2, CozyStir.BRASS[3])
	for y in range(PAN.position.y - 4, PAN.end.y + 3):   # the pan
		for x in range(PAN.position.x - 5, PAN.end.x + 5):
			var edge := x < PAN.position.x - 3 or x >= PAN.end.x + 3 or y >= PAN.end.y + 1 or y == PAN.position.y - 4
			px(x, y, P.ink if edge else tone(TIN, 0.72 - (x - 20) / 320.0 + (0.3 if y < PAN.position.y - 1 else 0.0), x, y))
	rect(PAN.position.x, PAN.position.y, PAN.size.x, PAN.size.y, Color("3a3438"))
	if phase == "fire":
		paint_gauge(func(v: float) -> Color: return Color("3a2430").lerp(P.orange, v), HOT, HOT + Vector2(-0.10, 0.10))
	else:
		paint_gauge(func(v: float) -> Color: return sap(v), AMBER, AMBER + Vector2(-0.10, 0.10))


func _flames() -> void:
	for y in range(101, 141):   # the glow at the back of the firebox
		for x in range(57, 143):
			var d := Vector2((x - 100) / 46.0, (y - 142) / 44.0).length()
			px(x, y, tone([Color("1c0f12"), Color("4a1a18"), Color("8a2e1c"), Color("d0541e"), P.orange], (1.05 - d) * (0.35 + hot * 0.8), x, y))
	for k in 5:
		var n := mini(5, 3 + logs / 3)
		if k < n:
			var lx := 100.0 + (k - (n - 1) * 0.5) * 17.0
			ell(lx, 136, 9, 5.5, P.ink)
			dome(lx, 136, 8, 4.5, [Color("3a1c16"), Color("6a3420"), Color("a85a2c"), P.caramel], hot * 0.2)
			ell(lx, 136, 3.5, 2, P.wood3)
	for i in 11:
		var x := 63.0 + i * 7.4
		var tall := (8.0 + 24.0 * hot) * (0.6 + 0.4 * sin(t * (6.0 + i % 3) + i * 1.9)) * (1.0 - absf(i - 5) * 0.07)
		for s in [[P.red, 4.6, 1.0], [P.orange, 3.4, 0.78], [P.gold, 2.0, 0.50]]:
			for h in int(tall * s[2]):
				var f: float = h / maxf(1.0, tall * s[2])
				var w: float = s[1] * (1.0 - f * f)
				var yy := 138 - h
				if yy > 101:
					rect(int(x - w + sin(t * 9.0 + h * 0.3 + i) * f * 3.0), yy, maxi(1, int(w * 2.0)), 1, s[0])


func _sap() -> void:
	var top := PAN.position.y + lerpf(7.0, 13.0, boiled) - (5.0 * smoothstep(0.75, 1.0, hot) if phase == "fire" else 0.0)
	if phase == "color" and _wait > 0.0:   # it runs out through the tap
		top = lerpf(top, PAN.end.y, clampf((1.1 - _wait) / 1.0, 0.0, 1.0))
	var c := sap(shade)
	var ramp := ramp_of(c)
	var rough := hot if phase == "fire" else 0.5
	for x in range(PAN.position.x, PAN.end.x):
		var y0 := int(top + sin(x * 0.16 + t * 3.0) * rough * 1.4 + sin(x * 0.37 - t * 5.0) * rough * 0.9)
		for y in range(maxi(y0, PAN.position.y), PAN.end.y):
			var d := y - y0
			px(x, y, ramp[5] if d == 0 else tone(ramp, 0.74 - d * 0.018 + (noise2(x * 0.07 + t * 0.5, y * 0.12 + t * rough * 2.0) - 0.5) * 0.35, x, y))
	for i in 26:   # bubbles rise, faster over a bigger fire
		var ph := fposmod(t * (0.5 + rough * 0.9) + hash1(i), 1.0)
		var x := PAN.position.x + 5 + hash1(i + 40) * (PAN.size.x - 10)
		var y := lerpf(PAN.end.y - 3, top + 1, ph)
		if y > top and hash1(i + 90) < 0.25 + rough:
			ring(x, y, 1.2 + ph * 2.2, 1.2 + ph * 2.0, 1, ramp[5])
	for i in 14:   # a skin of foam
		var x := PAN.position.x + 6 + i * 10.6 + sin(t * 1.3 + i) * 3.0
		if phase == "fire" and hash1(i + 7) < rough + 0.15:
			ell(x, top, 3.0 + rough * 3.5, 1.4 + rough * 2.0, ramp[5].lerp(P.white, 0.45))
	wisp(60, top - 4, 5, Color(P.white, 0.10 + rough * 0.22), 48.0)
	wisp(100, top - 4, 5, Color(P.white, 0.10 + rough * 0.22), 52.0, 0.3)
	wisp(144, top - 4, 5, Color(P.white, 0.10 + rough * 0.22), 48.0, 0.6)


# ---- the bottling bench: a flask 62 px high whose foot stands at y 142

static func _half(y: float) -> float:   # half its width at `y`, 0 the foot
	if y > 46.0:
		return 6.5
	return maxf(6.5, 27.0 * pow(maxf(0.0, sin(clampf((y + 7.0) / 60.0, 0.0, 1.0) * PI)), 0.62))


func _bench() -> void:
	_wall()
	for y in range(143, H - 3):
		for x in range(4, W - 4):
			px(x, y, P.ink if y == 143 else tone([P.wood, P.wood2, P.wood3, P.caramel], (1.0 if y < 146 else 0.55) + sin(y * 0.9 + noise2(x * 0.03, y * 0.4) * 6.0) * 0.12, x, y))
	for y in range(4, 38):   # the canner's copper belly, its tap underneath
		var hw := 50.0 - maxf(0.0, y - 30.0) * 1.1
		for x in range(int(NECK.x - hw), int(NECK.x + hw)):
			var u := (x - NECK.x) / hw
			px(x, y, P.ink if absf(u) > 0.97 or y == 37 else tone(CozyCocoa.COPPER, 0.72 - absf(u + 0.35) * 0.6 - (0.25 if y in [28, 29] else 0.0) + (0.25 if absf(u + 0.55) < 0.05 else 0.0), x, y))
	rect(int(NECK.x) - 6, 37, 13, 17, P.ink)
	for y in range(37, 53):
		for x in range(int(NECK.x) - 5, int(NECK.x) + 6):
			px(x, y, tone(CozyStir.BRASS, 0.95 - absf(x - NECK.x + 2.0) * 0.14, x, y))
	paint_gauge(func(v: float) -> Color: return sap(shade).lerp(P.plum, 0.35 if v > LINE else 0.0), Vector2(LINE - 0.065, LINE + 0.065), Vector2(LINE - 0.13, LINE + 0.13))


func _bottle(cx: float, f: float, corked: bool) -> void:
	var ramp := ramp_of(sap(shade))
	ell(cx + 4, 143, 24, 2.5, Color(P.ink, 0.4))
	for k in 20:   # the loop at its neck
		var a := -1.7 + k * 0.17
		ell(cx + 9 + cos(a) * 7, 88 + sin(a) * 7, 2.2, 2.2, P.ink)
		ell(cx + 9 + cos(a) * 7, 88 + sin(a) * 7, 1.2, 1.2, P.ice)
	for h in 63:
		var y := 142 - h
		var hw := _half(h)
		rect(int(cx - hw) - 1, y, int(hw * 2.0) + 3, 1, P.ink)
		var full := h < f * 62.0
		for x in range(int(cx - hw), int(cx + hw) + 1):
			var u := (x + 0.5 - cx) / hw
			px(x, y, tone(ramp, 0.62 - u * 0.22 + (0.35 if h > f * 62.0 - 2.0 else 0.0) - absf(u) * 0.15, x, y) if full else tone([Color("4d5a68"), Color("63788a"), Color("8fb0bc")], 0.35 + pow(absf(u), 3.0) * 0.5, x, y))
		if h > 8 and h < 42:
			rect(int(cx - hw * 0.74), y, 3, 1, Color(P.white, 0.5))
	var ly := 142 - int(LINE * 62.0)   # the line to fill to
	for s in [-1, 1]:
		rect(int(cx) + (7 if s > 0 else -13), ly, 6, 1, P.white)
	if corked:
		rect(int(cx) - 8, 73, 17, 9, P.ink)
		for x in range(int(cx) - 7, int(cx) + 8):
			rect(x, 74, 1, 7, tone([Color("7a2a28"), P.red, P.rose], 0.8 - absf(x - cx + 3) * 0.08, x, 0))


const LEAF := [".......w.......", "......www......", "...w..www..w...", "...wwwwwwwww...", "....wwwwwww....", "w...wwwwwww...w", "wwwwwwwwwwwwwww", ".wwwwwwwwwwwww.",
	"..wwwwwwwwwww..", "....wwwwwww....", "...wwwwwwwww...", "...ww..w..ww...", ".......w.......", ".......w......."]


func draw(dt: float) -> void:
	if phase in ["fire", "color"]:
		if not ensure_base(phase):
			_stove()
			store_base()
		begin()
		_sap()
		_flames()
		if phase == "fire":
			needle(hot, dt, hot > HOT.y + 0.1)
			rect(24, 52, 152, 5, P.ink)   # how far it has boiled down
			rect(25, 53, int(150 * boiled), 3, P.gold)
		else:
			needle(shade, dt, shade > AMBER.y + 0.08)
	else:
		if not ensure_base("bench"):
			_bench()
			store_base()
		begin()
		var ease_ := smoothstep(0.0, 1.0, _slide)
		for i in 3:
			var x := NECK.x + (i - at - ease_) * 64.0
			if x > 34.0 and x < 168.0:
				_bottle(x, fill[i], i < at)
		if _flow > 0.05 and at < 3:
			var y1 := 142 - fill[at] * 62.0
			var c := sap(shade)
			rect(int(NECK.x) - 2, 53, 4, int(y1) - 53, c)
			rect(int(NECK.x) - 2, 53, 1, int(y1) - 53, c.lightened(0.4))
			ell(NECK.x, y1, 6, 2, c.lightened(0.25))
		for i in 3:   # their maple leaves, over the pour
			var x := NECK.x + (i - at - ease_) * 64.0
			if x > 34.0 and x < 168.0:
				sprite(int(x) - 7, 110, LEAF, {"w": P.cream})
		needle(fill[mini(at, 2)], dt, fill[mini(at, 2)] > LINE + 0.1)
	stars(8, 8, 3 if phase == "end" and result().q == "perfect" else (1 if boiled >= 1.0 else 0) + (1 if phase in ["pour", "end"] else 0), 3)
	draw_fx(dt)
