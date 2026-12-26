class_name CozyToast
extends CozyTreat
## Toasting over the hearth on a long fork. The mouse up and down holds it higher or lower, left and right rolls the fork.
## Whatever faces the flames browns, so it wants turning all the time. Held in the flames it catches: shake the mouse to put it out.
## Two of them, one after the other. `kind` is cheesetoast, sausage or mallow.

const SEG := 12                  ## the food's browning, in strips round the fork
const GOLD := Vector2(0.38, 0.64)
const FINE := Vector2(0.24, 0.80)
const TOP := 1.3
const FX := 92.0                 ## where the food is, across
const Y0 := 34.0                 ## highest and lowest it can be held
const Y1 := 108.0
const LENGTH := {"mallow": 4.5, "sausage": 7.0, "cheesetoast": 6.0}   ## seconds for an even gold, at the best height

var kind := "mallow"
var n := 0
var made_: Array = []            ## each one's share
var skin := PackedFloat32Array()
var ang := 0.0                   ## how far the fork is rolled
var ang_v := 0.0
var hold_ := 0.35                ## 0 high .. 1 in the flames
var y := 60.0
var yv := 0.0
var droop := 0.0          ## how far a melting marshmallow hangs off the fork, 0..1.5, and which way
var droop_v := 0.0
var sway := 0.0
var sway_v := 0.0
var burn := 0.0                  ## >0 on fire
var singe := 0.0                 ## how long it has been too close
var shook := 0.0
var _mx := 0.0
var out_ := 0.0                  ## coming off the fork: 0 on it, then up to 1
var in_ := 0.0                   ## coming in from the right
var _lit := 0.0
var _flames := PackedFloat32Array()
var _back: Image
var _front: Image
var _seen: Image
var _frame := 0


func _init(k := "mallow") -> void:
	kind = k
	skin.resize(SEG)
	_flames.resize(W)


func move(rel: Vector2) -> void:
	if burn > 0.0:   # shaking it out: quick changes of direction
		if signf(rel.x) != signf(_mx) and absf(rel.x) > 3.0:
			shook += 1.0
			ang_v += rel.x * 0.05
		_mx = rel.x if absf(rel.x) > 3.0 else _mx
		return
	ang_v += rel.x * 0.055
	hold_ = clampf(hold_ + rel.y * 0.0042, 0.0, 1.0)


## A click takes it off the fire.
func press(down: bool) -> void:
	if down and can_take():
		_take()


func can_take() -> bool:
	return out_ == 0.0 and in_ >= 1.0 and burn <= 0.0 and mean() > 0.2


func mean() -> float:
	var s := 0.0
	for v in skin:
		s += v
	return s / SEG


## How evenly gold it is, 0..1: the share of the skin in the gold window, half for the fine one.
func share() -> float:
	var s := 0.0
	for v in skin:
		s += 1.0 if v >= GOLD.x and v <= GOLD.y else (0.55 if v >= FINE.x and v <= FINE.y else 0.0)
	return s / SEG


## How fast it browns at this height: slow up high, best just above the tips.
func glow() -> float:
	return lerpf(0.25, 1.5, pow(hold_, 1.3))


func _take() -> void:
	out_ = 0.001
	var s := share()
	made_.append(s)
	hit(FX, y - 26, "perfect" if s >= 0.8 else ("good" if s >= 0.45 else "miss"), n + 1)
	snd("pick_take")


func step(dt: float) -> void:
	t += dt
	for x in W:   # the tips of the flames
		var a := noise2(x * 0.055 + 3.0, t * 2.6) * 0.62 + noise2(x * 0.15 + 40.0, t * 4.6 + 9.0) * 0.38
		_flames[x] = (12.0 + a * 38.0 * lerpf(0.75, 1.1, clampf(heat - 0.3, 0.0, 1.0))) * (0.45 + 0.55 * sin(clampf((x - 14) / 168.0, 0.0, 1.0) * PI))
	if in_ == 0.0:
		snd("fork_on")
	in_ = minf(1.0, in_ + dt * 2.2)
	if out_ > 0.0:
		out_ += dt * 1.5
		if out_ >= 1.0:
			n += 1
			if n >= 2:
				done = true
				return
			out_ = 0.0
			in_ = 0.0
			skin.fill(0.0)
			hold_ = 0.35
			singe = 0.0
			droop = 0.0
			droop_v = 0.0
		return
	ang_v *= pow(0.004, dt)
	ang += ang_v * dt * 3.0
	var s := spring(y, yv, lerpf(Y0, Y1, hold_), dt, 120.0, 17.0)
	y = s[0]
	yv = s[1]
	var soft := smoothstep(0.18, 0.75, mean()) if kind == "mallow" else 0.0   # it sags off the fork as it melts, and swings with the fork and the roll
	droop_v += ((soft - droop) * 60.0 - droop_v * 4.5 - yv * 0.05 * soft) * dt
	droop = clampf(droop + droop_v * dt, 0.0, 1.5)
	sway_v += (-sway * 70.0 - sway_v * 3.6 + ang_v * 7.0 * soft) * dt
	sway = clampf(sway + sway_v * dt, -1.0, 1.0)
	if in_ < 1.0:
		return
	if burn > 0.0:
		burn += dt
		for i in SEG:
			skin[i] = minf(TOP, skin[i] + dt * 0.10)
		hum("toast", 0.9, 1.3)
		if int(burn * 20.0) != int((burn - dt) * 20.0):
			emit(FX + rng.randf_range(-16, 16), y - 12, rng.randf_range(-8, 8), rng.randf_range(-55, -20), P.orange, 0.5, -20.0)
		if shook >= 5.0 or burn > 6.0:   # shaken out, or nothing left to burn
			burn = 0.0
			singe = 0.0
			hold_ = 0.1
			splash = P.iron3
			for i in 9:
				emit(FX + rng.randf_range(-16, 16), y - 8, rng.randf_range(-22, 22), rng.randf_range(-34, -14), P.iron3, 0.9, -8.0, 3.0, 999.0, "puff")
			snd("toast_blowout")
		return
	var rate := heat / float(LENGTH[kind])
	for i in SEG:
		var face := maxf(0.0, cos(ang + i * TAU / SEG))   # strip 0 faces the fire when ang is 0
		skin[i] = minf(TOP, skin[i] + dt * rate * glow() * (0.10 + 1.55 * face * face))
	hum("toast", 0.25 + 0.35 * hold_, 0.9 + 0.3 * mean())
	singe = maxf(0.0, singe + dt * (1.0 if hold_ > 0.86 else -1.4))
	if singe > 1.1 or (skin[_hot()] >= 1.12 and hold_ > 0.5):   # held up high a black one does not light again
		burn = 0.001
		shook = 0.0
		snd("toast_catch")
	if _lit <= 0.0 and share() >= 0.8:
		_lit = 1.0
		snd("toast_done")
	elif share() < 0.6:
		_lit = 0.0


func _hot() -> int:
	return int(fposmod(roundf(-ang / TAU * SEG), SEG))


func result() -> Dictionary:
	var sum := 0.0
	for s in made_:
		sum += s
	return {"q": word_of(sum / 2.0), "n": 2}


func label() -> String:
	if burn > 0.0:
		return "It's on fire! Shake the mouse to put it out"
	if out_ > 0.0 or in_ < 1.0:
		return ""
	if hold_ > 0.86:
		return "Too close! Lift it a little"
	if share() >= 0.8:
		return "Golden all over · E or click to take it off"
	if mean() > 0.2:
		return "Roll it with the mouse · E or click when it's gold all round"
	return "Mouse down: closer to the fire · side to side: roll the fork"


# ---------------------------------------------------------------- the picture

const FIRE := [Color("5a2028"), Color("a8322a"), Color("e0632a"), Color("f7a23b"), Color("ffd968"), Color("fff6c8")]


func _hearth() -> void:
	paint_card()
	for y_ in range(4, H - 4):   # the back of the fireplace: soot-black stones, warm low down
		for x in range(6, 192):
			var row := y_ / 17
			var gx := (x + (11 if row % 2 else 0) + int(hash1(row) * 9)) % 27
			var gy := y_ % 17
			if x in [6, 191] or y_ in [4, H - 5]:
				px(x, y_, P.ink)
				continue
			var warm := clampf((y_ - 30) / 120.0, 0.0, 1.0) * (1.0 - absf(x - 98) / 120.0)
			var s := 0.18 + warm * 0.5 + (hash1(row * 31 + (x + (11 if row % 2 else 0) + int(hash1(row) * 9)) / 27) - 0.5) * 0.16 + (0.13 if gy == 1 or gx == 1 else 0.0)
			if gx == 0 or gy == 0:
				s = 0.0
			px(x, y_, tone([Color("1a1218"), Color("2c1d24"), Color("43282a"), Color("643630"), Color("8a4a34")], s, x, y_))
	for k in [[36, 142, 160, 133, 9], [30, 133, 150, 146, 8]]:   # two logs, charred, embers in the cracks
		var a := Vector2(k[0], k[1])
		var b := Vector2(k[2], k[3])
		line(a.x, a.y, b.x, b.y, P.ink, k[4] * 2 + 2)
		for m in 130:
			var q := a.lerp(b, m / 129.0)
			for w in range(-int(k[4]), int(k[4]) + 1):
				var u := w / float(k[4])
				var nn := noise2(m * 0.16 + k[0], w * 0.45 + 30.0)
				px(int(q.x), int(q.y) + w, tone([P.ink, P.soot, P.bark, P.wood, P.wood2], 0.62 - u * 0.30 - (0.45 if nn < 0.30 else 0.0) + nn * 0.2, int(q.x), int(q.y) + w))


func draw(dt: float) -> void:
	if not ensure_base("toast"):
		_hearth()
		paint_gauge(func(v: float) -> Color: return browned(v * TOP), GOLD / TOP, FINE / TOP)
		store_base()
	begin()
	# Fire and food are the dear ones: each is painted anew every third frame, in turn, and laid down at its place every frame.
	_frame += 1
	if _back == null or _frame % 3 == 0:
		_back = layer(_fire.bind(0.0))
	if _front == null or _frame % 3 == 1:
		_front = layer(_fire.bind(1.0))
	if _seen == null or _frame % 3 == 2:
		_seen = layer(_food.bind(Vector2(FX, 80)))
	lay(_back)
	var slide := (1.0 - smoothstep(0.0, 1.0, in_)) * 130.0
	var off := smoothstep(0.0, 1.0, out_)
	var shake_ := sin(t * 46.0) * (2.5 if burn > 0.0 and shook > 0.0 else clampf(singe, 0.0, 1.0))   # it trembles just before it catches
	var p := Vector2(FX + slide + off * 150.0 + shake_, y - off * 34.0)
	_fork(p)
	lay(_seen, Vector2i((p - Vector2(FX, 80)).round()))
	if burn > 0.0:
		_on_fire(p)
	lay(_front)
	for i in 9:   # sparks go up the chimney
		var ph := fposmod(t * (0.24 + hash1(i) * 0.2) + hash1(i + 20), 1.0)
		var sx := 40.0 + hash1(i + 40) * 120.0 + sin(ph * 7.0 + i) * 6.0
		if ph < 0.9:
			px(int(sx), int(140.0 - ph * 130.0), P.gold if ph < 0.5 else P.orange)
	if burn <= 0.0 and in_ >= 1.0 and out_ == 0.0:
		if mean() > 0.3 or hold_ > 0.86:
			wisp(p.x, p.y - 14, 5 if hold_ > 0.86 else 3, Color(P.white, 0.22) if mean() < GOLD.y and hold_ <= 0.86 else Color(P.iron2, 0.7), 32.0)
		if share() >= 0.8:
			for i in 3:
				var a := t * 2.4 + i * TAU / 3.0
				twinkle(int(p.x + cos(a) * 27), int(p.y + sin(a) * 18), 2, P.gold)
	needle(mean() / TOP if out_ == 0.0 else 0.0, dt, mean() > FINE.y)
	stars(8, 8, 0 if made_.is_empty() else (3 if result().q == "perfect" else (2 if made_.size() == 2 or made_[0] >= 0.8 else 1)), 3)
	draw_fx(dt)


## The flames: `part` 0 the tall ones behind the food, 1 low ones licking in front.
func _fire(part: float) -> void:
	for x in range(14, 184):
		var h := _flames[x] if part == 0.0 else _flames[(x * 7 + 31) % 170 + 14] * 0.42
		var top := int(138.0 - h)
		var low := 147 if part == 0.0 else 154
		var core := absf(x - 98) / 98.0
		for y_ in range(maxi(top, 6), low):
			var v := (y_ - top) / maxf(1.0, low - top)
			var s := pow(v, 0.8) * 1.05 - core * 0.35 - (0.12 if part > 0.0 else 0.0)
			if v < 0.12 and (x + y_) % 2:
				continue
			px(x, y_, tone(FIRE, s, x, y_))


func _fork(p: Vector2) -> void:
	var h := Vector2(W + 12, p.y - 34.0)   # it comes in over the right edge, tilted down
	var d := (p - h).normalized()
	var neck := p - d * 36.0
	line(neck.x, neck.y, h.x, h.y, P.ink, 7)
	line(neck.x, neck.y, h.x, h.y, P.iron2, 5)
	line(neck.x, neck.y - 1, h.x, h.y - 1, P.iron3, 2)
	var twist := int(fposmod(ang * 5.0, 9.0))   # the twist in the iron runs along it as you roll
	for m in range(4, int(neck.distance_to(h)), 9):
		var q := neck - d * float(m + twist)
		line(q.x - 1, q.y - 2, q.x + 1, q.y + 2, P.iron, 1)
	for s in [-1.0, 1.0]:   # two tines; seen from the side they close up as it rolls
		var o := Vector2(0, s * 7.0 * cos(ang) * 0.9)
		for pass_ in [[P.ink, 5], [P.iron3, 3], [P.iron4, 1]]:
			line(neck.x, neck.y, neck.x - 5, neck.y + o.y + 1, pass_[0], pass_[1])
			line(neck.x - 5, neck.y + o.y + 1, p.x - 27, p.y + o.y, pass_[0], pass_[1])


## The food: a round thing on the fork, drawn strip by strip so its browning rolls with it.
func _food(p: Vector2) -> void:
	match kind:
		"cheesetoast":
			_toast(p)
		"sausage":
			_roll(p, 31.0, 10.5, 0.55, Color("dc9a86"), 0.10)
		_:
			_roll(p, 17.0, 15.0, 3.2, Color("fffaf2"), 0.0)


## The browning at the angle `a` round the food, seen on screen (0 = facing the fire below).
func _at(a: float) -> float:
	var f := fposmod((a - ang) / TAU * SEG, SEG)
	var i := int(f)
	return lerpf(skin[i], skin[(i + 1) % SEG], f - i)


func _roll(p: Vector2, hl: float, r: float, boxy: float, raw: Color, bend: float) -> void:
	var mal := kind == "mallow"
	var puff := 1.0 + 0.16 * smoothstep(0.2, 0.7, mean()) if mal else 1.0   # it swells as it warms
	hl *= puff
	r *= puff
	for x in range(int(-hl) - 1, int(hl) + 2):
		var u := (x + 0.5) / hl
		var e := pow(maxf(0.0, 1.0 - pow(absf(u), boxy * 2.0 if mal else 5.0)), 0.5 if not mal else 0.28)
		var cy := p.y + bend * x * x * 0.10 + (0.0 if not mal else sin(u * 2.0 + t) * 0.6 * smoothstep(0.4, 0.8, mean()))
		var rr := r * e
		if rr < 0.6:
			continue
		var hang := 0.0
		if droop > 0.01:
			var off := (u - sway * 0.35) / 0.42
			hang = droop * r * (0.10 * e + 0.62 * exp(-off * off))   # heaviest in the middle, a drip about to go
			cy += droop * 1.5 * (1.0 - 2.0 * (1.0 - u * u) * 0.5)   # its ends sink off the tines
		for y_ in range(int(cy - rr) - 1, int(cy + rr + hang) + 2):
			var w := (y_ + 0.5 - cy) / (rr if y_ + 0.5 < cy else rr + hang)
			if absf(w) > 1.0:
				px(int(p.x) + x, y_, P.ink)
				continue
			var b := _at(PI * 0.5 - asin(clampf(w, -1.0, 1.0)))   # w 1 is the underside
			b *= 0.82 + 0.36 * noise2((x + 60) * 0.21, (asin(w) - ang) * 3.4 + 40.0)   # it never browns in one flat colour
			var c := browned(b, raw)
			if kind == "sausage":
				c = raw.lerp(Color("a04a30"), clampf(b / 0.5, 0.0, 1.0)) if b < 0.5 else Color("a04a30").lerp(P.ink, clampf((b - 0.5) / 0.7, 0.0, 1.0))
			var s := 0.62 - w * 0.42 - u * 0.12 + (0.2 if absf(w + 0.55) < 0.1 and absf(u) < 0.7 else 0.0)
			px(int(p.x) + x, y_, tone([c.darkened(0.42), c.darkened(0.18), c, c.lightened(0.22), c.lightened(0.5)], s, x + 60, y_))
			if w > 0.72:   # firelight from below
				px(int(p.x) + x, y_, Color(P.orange, 0.35 * (0.4 + hold_)))
	for s in [-1, 1]:
		line(p.x + s * hl, p.y - r * 0.4, p.x + s * hl, p.y + r * 0.4, P.ink, 1)
	if kind == "sausage":   # the tied ends, and slits that open as it cooks
		for s in [-1, 1]:
			ell(p.x + s * (hl + 1), p.y + bend * hl * hl * 0.10, 2.5, 3, P.ink)
			ell(p.x + s * (hl + 1), p.y + bend * hl * hl * 0.10, 1.4, 1.8, Color("a04a30"))
		var open := smoothstep(0.15, 0.5, mean()) * 2.0
		for k in 4:
			var w := sin(ang + k * 0.2)
			if cos(ang) < 0.1:
				break
			var q := Vector2(p.x - 19 + k * 12, p.y + w * r * 0.6)
			line(q.x, q.y - 3, q.x + 4, q.y + 3, Color("5a2620"), 1 + int(open))
			line(q.x + 1, q.y - 2, q.x + 4, q.y + 2, Color("f0c090"), int(open))


## Bread with cheese on it. Rolling the fork turns it over: the cheese side, its edge, the bread's back.
func _toast(p: Vector2) -> void:
	var c := cos(ang)
	var hw := 25.0
	var hh := maxf(4.0, 21.0 * absf(c))
	var front := c >= 0.0   # the cheese looks at us
	var b := mean() * 0.5 + 0.5 * _at(0.0 if front else PI)
	var crust := ramp_of(Color("a8672f").lerp(Color("5a3020"), clampf(b - 0.3, 0.0, 1.0)))
	var gone := smoothstep(0.12, 0.45, mean())   # the cheese melts
	for y_ in range(int(p.y - hh) - 5, int(p.y + hh) + 6):
		for x in range(int(p.x - hw) - 2, int(p.x + hw) + 3):
			var u := (x + 0.5 - p.x) / hw
			var w := (y_ + 0.5 - p.y) / hh
			var r := pow(absf(u), 5.0) + pow(absf(w), 5.0) + (0.25 if absf(u) > 0.72 and w < -0.35 and w > -0.62 else 0.0)   # a loaf's waist under its crown
			var edge := pow(absf(u), 5.0) + pow(absf((y_ + 0.5 - p.y - 3.5) / hh), 5.0)
			if r > 1.0:
				if edge <= 1.0:
					px(x, y_, tone(crust, 0.35 - u * 0.2, x, y_))
				elif minf(r, edge) < 1.0 + 7.0 / hh:
					px(x, y_, P.ink)
				continue
			var side := sqrt(r)
			if side > 0.80:
				px(x, y_, tone(crust, 0.72 - u * 0.2 - w * 0.25, x, y_))
				continue
			var nn := noise2((u + 2.0) * 5.0, (w + 2.0) * 4.0)
			if front:
				var q := pow(absf(u) / lerpf(0.72, 0.90, gone), 4.0) + pow(absf(w) / lerpf(0.68, 0.88, gone), 4.0)
				if q < 1.0:   # the slice of cheese, blistering gold
					var ch := Color("ffc94a").lerp(Color("d98a2c"), clampf((b - 0.35) * 1.3 + (nn - 0.5) * 0.8 * gone, 0.0, 1.0)).lerp(P.soot, clampf((b - 0.8) * 2.0, 0.0, 1.0))
					px(x, y_, tone(ramp_of(ch), 0.62 - u * 0.15 - w * 0.2 + (0.25 if q > 0.80 and w < 0.0 else 0.0) + (0.22 if gone > 0.5 and nn > 0.74 else 0.0), x, y_))
					continue
			px(x, y_, tone(ramp_of(browned(b * (0.7 + nn * 0.6), Color("f6e2b8"))), 0.58 - u * 0.12 - w * 0.12 + (nn - 0.5) * 0.35, x, y_))
	if front and gone > 0.35 and hh > 9.0:   # strings of cheese over the edge
		for k in 4:
			var x := int(p.x - 15 + k * 10)
			var l := gone * (3.0 + hash1(k) * 6.0) * (0.85 + 0.15 * sin(t * 2.0 + k))
			rect(x - 1, int(p.y + hh * 0.72), 5, int(l) + 5, P.ink)
			rect(x, int(p.y + hh * 0.72), 3, int(l) + 4, Color("f3b13e"))
			rect(x, int(p.y + hh * 0.72), 1, int(l) + 3, Color("ffe08a"))


func _on_fire(p: Vector2) -> void:
	for x in range(-24, 25):
		var h := (8.0 + 20.0 * noise2(x * 0.2 + 7.0, t * 6.0)) * (1.0 - pow(absf(x) / 25.0, 2.0)) * (1.0 - shook * 0.14)
		var low := int(p.y) + int(noise2(x * 0.3, t * 5.0 + 20.0) * 9.0) - 4
		for k in int(h) + 6:
			var s := 1.0 - k / (h + 6.0)
			if (s > 0.15 and k > 3) or (x + k) % 2:   # ragged at both ends
				px(int(p.x) + x, low - k, tone(FIRE, s * 0.95, x + 50, k))
