class_name CozySkillet
extends CozyTreat
## The skillet, seen from above and in front, its handle toward you. First a pat of butter: the mouse tips the pan and it slides,
## melting a shine onto the iron. Then each pancake (or piece of fish): it browns underneath, a flick of the mouse up throws it, it
## turns over in the air and drifts, and you bring the pan under it. Brown the other side, flick again, and it lands on the plate.

const C := Vector2(100, 84)       ## the pan at rest
const RX := 58.0
const RY := 36.0
const GOLD := Vector2(0.40, 0.62)
const FINE := Vector2(0.27, 0.76)
const TOP := 1.3                  ## doneness at the top of the gauge
const G := 330.0
const REACH := 34.0               ## how far the pan goes to either side
const PLATE := Vector2(28, 136)

var kind := "pancakes"
var total := 3
var phase := "butter"
var pan := Vector2.ZERO           ## the pan's offset from C
var pan_v := Vector2.ZERO
var tip := Vector2.ZERO           ## how the mouse holds it
var pat := Vector2(0.1, -0.2)     ## the butter, in the pan's own circle
var pat_v := Vector2.ZERO
var melt := 0.0
var wet := PackedByteArray()      ## the pan's circle as 16 x 16 cells, 1 where butter ran
var film: Image
var cake := {}                    ## {side: [a, b], down, z, vz, x, vx, ang, spin, pour, air, fate}
var grades: Array = []            ## each finished one's share, 0..1; -1 dropped
var _flick := 0.0
var _side := 0.0
var _wait := 0.0
var _pan_im: Image
var _slide := {}
var _shine := 0.0


func _init(k := "pancakes") -> void:
	kind = k
	total = 3 if k == "pancakes" else 2
	wet.resize(256)
	film = Image.create(W, H, false, Image.FORMAT_RGBA8)


func buttered() -> float:
	var n := 0
	var of := 0
	for i in 256:
		if Vector2(i % 16 - 7.5, i / 16 - 7.5).length() < 7.6:
			of += 1
			n += wet[i]
	return n / float(of)


func move(rel: Vector2) -> void:
	if phase == "butter":
		tip = (tip + rel * 0.035).limit_length(1.0)
		return
	tip.x = clampf(tip.x + rel.x * 0.012, -1.0, 1.0)
	if rel.y < 0.0:
		_flick -= rel.y
		_side += rel.x
	else:
		_flick = maxf(0.0, _flick - rel.y * 2.0)


func press(down: bool) -> void:
	if down and phase == "cook" and can_flick():
		toss(0.55, 0.0)   # a click is a plain flick, for anyone whose mouse has no room


func can_flick() -> bool:
	return not cake.is_empty() and cake.air == 0 and cake.pour >= 1.0


## How brown the side in the pan is.
func under() -> float:
	return cake.side[cake.down] if not cake.is_empty() else 0.0


static func brown_grade(b: float) -> String:
	return "perfect" if b >= GOLD.x and b <= GOLD.y else ("good" if b >= FINE.x and b <= FINE.y else "miss")


func toss(power: float, side: float) -> void:
	var K := cake
	K.got.append(brown_grade(under()))
	pan_v.y = -170.0
	_flick = 0.0
	_side = 0.0
	snd("flip_air" if K.got.size() < 2 else "pan_scrape")
	if K.got.size() == 2:   # both sides done: off to the plate
		K.air = 2
		_slide = {"t": 0.0, "from": C + pan}
		return
	K.air = 1
	K.vz = 165.0 + 95.0 * clampf(power, 0.0, 1.0)
	K.spin = (3.0 if power > 0.85 else 1.0) * PI / (2.0 * K.vz / G)   # a big throw turns over three times
	K.vx = clampf(side * 0.5, -22.0, 22.0) + rng.randf_range(12.0, 24.0) * (1.0 if rng.randf() < 0.5 else -1.0)
	K.x = pan.x
	sparks(C.x + pan.x, C.y, 6, 50.0, [P.butter, P.cream], 0.4)


func _new_cake() -> void:
	cake = {"side": [0.0, 0.0], "down": 0, "z": 0.0, "vz": 0.0, "x": 0.0, "vx": 0.0, "ang": 0.0, "spin": 0.0, "pour": 0.0, "air": 0, "got": [], "sq": 9.0, "off": 0.0}
	if kind == "pancakes":
		snd("batter")


func step(dt: float) -> void:
	t += dt
	_shine = maxf(0.0, _shine - dt)
	var want := Vector2(tip.x * (10.0 if phase == "butter" else REACH), tip.y * 6.0 if phase == "butter" else 0.0)
	pan_v += ((want - pan) * 190.0 - pan_v * 19.0) * minf(dt, 0.033)
	pan += pan_v * minf(dt, 0.033)
	_flick = maxf(0.0, _flick - dt * 420.0)
	_side = move_toward(_side, 0.0, dt * 300.0)
	match phase:
		"butter":
			_step_butter(dt)
		"cook":
			_step_cook(dt)
		"end":
			_wait -= dt
			if _wait <= 0.0:
				done = true


func _step_butter(dt: float) -> void:
	pat_v += (tip * 7.5 - pat_v * 2.4) * dt
	pat += pat_v * dt
	if pat.length() > 0.84:   # it runs round the wall
		var n := pat.normalized()
		pat = n * 0.84
		pat_v -= n * maxf(0.0, pat_v.dot(n)) * 1.3
	melt = minf(1.0, melt + dt * (0.035 + pat_v.length() * 0.045) * heat)
	hum("butter", 0.3 + pat_v.length() * 0.18, 1.1)
	var r := lerpf(3.4, 2.3, melt)
	for i in 256:
		if not wet[i] and Vector2(i % 16 - 7.5 - pat.x * 8.0, i / 16 - 7.5 - pat.y * 8.0).length() < r:
			wet[i] = 1
			_paint_film(i)
	var cov := buttered()
	if cov >= 0.9 or melt >= 1.0:
		hit(C.x + pan.x, C.y - 8, "perfect" if cov >= 0.85 else ("good" if cov >= 0.55 else "miss"), 1)
		_shine = 0.8
		phase = "cook"
		tip = Vector2.ZERO
		_new_cake()


func _step_cook(dt: float) -> void:
	var K := cake
	if K.is_empty():
		_wait -= dt
		if _wait <= 0.0:
			if grades.size() >= total:
				phase = "end"
				_wait = 0.5
			else:
				_new_cake()
		return
	K.sq += dt
	if K.pour < 1.0:
		K.pour = minf(1.0, K.pour + dt * (1.3 if kind == "pancakes" else 3.0))
		if K.pour >= 1.0:
			if kind != "pancakes":
				snd("fish_on_pan")
			K.sq = 0.0
		return
	match K.air:
		0:
			K.side[K.down] = minf(1.3, K.side[K.down] + dt * heat / 8.5)
			var b := under()
			hum("sizzle", 0.35 + 0.3 * minf(1.0, b), 0.95 + b * 0.25)
			if _flick > 55.0:
				toss(clampf((_flick - 55.0) / 90.0 + 0.25, 0.0, 1.0), _side)
		1:
			K.vz -= G * dt
			K.z += K.vz * dt
			K.x += K.vx * dt
			K.ang += K.spin * dt
			if K.z <= 0.0 and K.vz < 0.0:
				_land()
		2:
			_slide.t += dt * 2.4
			if _slide.t >= 1.0:
				_plate()
		3:   # over the side
			K.vz -= G * dt
			K.z += K.vz * dt
			K.x += K.vx * dt
			K.ang += K.spin * dt
			if K.z < -100.0:
				grades.append(-1.0)
				cake = {}
				_wait = 0.5


func _land() -> void:
	var K := cake
	var off: float = K.x - pan.x
	K.z = 0.0
	K.ang = 0.0
	K.down = 1 - K.down
	if absf(off) > 46.0:
		K.air = 3
		K.vz = 40.0
		K.vx = signf(off) * 40.0
		K.spin = signf(off) * 4.0
		hit(C.x + K.x, C.y + 10, "miss")
		snd("flip_flop")
		return
	K.air = 0
	K.sq = 0.0
	K.off = clampf(off, -15.0, 15.0)   # it lies where it fell, then settles to the middle
	var g := "perfect" if absf(off) <= 13.0 else "good"
	K.got.append(g)
	K["catch"] = g
	var brown: String = K.got[0]
	hit(C.x + pan.x + K.off, C.y - 8, g if brown != "miss" else "good", grades.size() + 1)
	K.got = [brown]
	snd("flip_land")


func _plate() -> void:
	var K := cake
	var s := (points(K.got[0]) + points(K.got[1]) + points(K.get("catch", "good"))) / 3.0
	grades.append(s)
	hit(PLATE.x + 8, PLATE.y - 12 - grades.size() * 4, "perfect" if s >= 0.8 else ("good" if s >= 0.4 else "miss"), grades.size() + 2)
	snd("plate_serve")
	cake = {}
	_wait = 0.45


func made() -> int:
	return grades.filter(func(g): return g >= 0.0).size()


func result() -> Dictionary:
	var sum := 0.0
	for g in grades:
		sum += maxf(0.0, g)
	return {"q": word_of(sum / total * 0.9 + 0.1 * buttered()), "n": maxi(1, made()), "lost": total - made()}


func label() -> String:
	if phase == "butter":
		return "Tip the pan with the mouse · run the butter all over it"
	if cake.is_empty() or phase == "end":
		return ""
	if cake.air == 1:
		return "Catch it! Bring the pan under it"
	if cake.air > 1 or cake.pour < 1.0:
		return ""
	var b := under()
	var what := "flip it" if cake.got.is_empty() else "slide it onto the plate"
	return ("Flick the mouse up now to %s!" if b >= GOLD.x else "Wait for gold, then flick the mouse up to %s") % what if b <= GOLD.y else "It's getting dark! Flick the mouse up"


# ---------------------------------------------------------------- the picture

func _paint_film(i: int) -> void:   # a soft irregular pool for each cell the butter ran over
	var c := C + Vector2((i % 16 - 7.5) / 8.0 * (RX - 9.0) + (hash1(i) - 0.5) * 5.0, (i / 16 - 7.5) / 8.0 * (RY - 8.0) + (hash1(i + 50) - 0.5) * 3.0)
	for y in range(int(c.y) - 4, int(c.y) + 5):
		for x in range(int(c.x) - 6, int(c.x) + 7):
			var q := Vector2((x + 0.5 - C.x) / (RX - 8.0), (y + 0.5 - C.y - 1.0) / (RY - 7.0))
			if q.length() > 1.0 or Vector2((x + 0.5 - c.x) / 6.5, (y + 0.5 - c.y) / 4.5).length() > 0.8 + hash1(x * 3 + y * 7) * 0.3:
				continue
			var s := 0.42 - q.x * 0.24 - q.y * 0.3 + noise2(x * 0.11, y * 0.17) * 0.4
			film.set_pixel(x, y, tone([Color("4a3630"), Color("6b4a34"), Color("93683c"), Color("c99a4e"), Color("f2c46d")], s, x, y))


func _paint_base() -> void:
	paint_card()
	for y in range(26, H - 3):   # a bed of coals in an iron tray
		for x in range(14, 188):
			var q := Vector2((x - 100.0) / 86.0, (y - 92.0) / 62.0)
			var r := pow(absf(q.x), 3.0) + pow(absf(q.y), 3.0)
			if r > 1.0:
				continue
			if r > 0.86:
				px(x, y, P.ink if r > 0.96 else tone([P.soot, P.iron, P.iron2, P.iron3], 0.5 - q.x * 0.25 - q.y * 0.35, x, y))
			else:
				px(x, y, tone([P.ink, Color("2c1a22"), Color("4a2222"), Color("7a2f22")], 0.75 - r * 0.6 + noise2(x * 0.16, y * 0.2) * 0.4 - 0.2, x, y))
	for i in 78:
		var a := hash1(i) * TAU
		var r := sqrt(hash1(i + 90)) * 0.86
		var p := Vector2(100 + cos(a) * r * 82.0, 92 + sin(a) * r * 58.0)
		var s := 3.0 + hash1(i + 7) * 4.0
		ell(p.x, p.y + 1, s + 1.0, s * 0.75 + 1.0, P.ink)
		dome(p.x, p.y, s, s * 0.75, [Color("251a20"), P.soot, Color("5a3030"), Color("8a3f2c"), Color("c25a2c")], -0.12 + hash1(i + 31) * 0.3)
	paint_gauge(func(v: float) -> Color: return browned(v * TOP), GOLD / TOP, FINE / TOP)
	_paint_plate()
	store_base()


func _paint_plate() -> void:
	ell(PLATE.x + 3, PLATE.y + 6, 25, 11, Color(P.ink, 0.5))
	ell(PLATE.x, PLATE.y, 25, 12, P.ink)
	ell(PLATE.x, PLATE.y - 1, 24, 11, P.iron4)
	ell(PLATE.x, PLATE.y - 1, 22, 9.5, P.white)
	ell(PLATE.x, PLATE.y, 17, 7, P.snow)
	ring(PLATE.x, PLATE.y - 1, 23, 10, 1, P.dteal)


func _paint_pan() -> Image:
	return layer(func() -> void:
		var iron := [P.ink, P.soot, P.iron, P.iron2, P.iron3, P.iron4]
		for y in range(int(C.y + RY) - 5, H):   # the handle: out toward you, narrow at the neck, a teardrop hole near its end
			var f := (y - C.y - RY + 5.0) / (H - C.y - RY + 5.0)
			var hw := 6.0 + 5.0 * smoothstep(0.1, 0.9, f) + 5.0 * maxf(0.0, 0.16 - f) / 0.16
			for x in range(int(C.x - hw) - 1, int(C.x + hw) + 2):
				var u := (x + 0.5 - C.x) / hw
				if absf(u) > 1.0:
					px(x, y, P.ink)
				else:
					var s := 0.5 - u * 0.3 + (0.25 if absf(u + 0.55) < 0.12 else 0.0) - (0.25 if absf(u) < 0.42 and f > 0.2 else 0.0)
					px(x, y, tone(iron, s, x, y))
		for sx in [-1, 1]:   # a pouring lip on each side
			ell(C.x + sx * (RX - 1), C.y - 1, 7, 7, P.ink)
			ell(C.x + sx * (RX - 1), C.y - 1, 5.5, 5.5, P.iron2 if sx < 0 else P.iron)
		ell(C.x, C.y + 5, RX + 1.5, RY + 1.5, P.ink)   # its side, below the rim
		ell(C.x, C.y + 4, RX, RY, P.soot)
		ell(C.x, C.y, RX + 1.5, RY + 1.5, P.ink)
		for y in range(int(C.y - RY) - 1, int(C.y + RY) + 2):
			for x in range(int(C.x - RX) - 1, int(C.x + RX) + 2):
				var n := Vector2((x + 0.5 - C.x) / RX, (y + 0.5 - C.y) / RY)
				var ro := n.length()
				if ro > 1.0:
					continue
				var facing := (-n.x * 0.62 - n.y * 0.78) / maxf(ro, 0.01)
				var inner := Vector2((x + 0.5 - C.x) / (RX - 4.0), (y + 0.5 - C.y - 0.5) / (RY - 3.5)).length()
				var floor_ := Vector2((x + 0.5 - C.x) / (RX - 8.0), (y + 0.5 - C.y - 2.0) / (RY - 7.0)).length()
				var s := 0.0
				if inner > 1.0:
					s = 0.62 + facing * 0.32   # the lip
				elif floor_ > 1.0:
					s = 0.26 - facing * 0.22   # the wall, lit on the far side from the light
				else:
					s = 0.34 - n.x * 0.1 - n.y * 0.12 + (noise2(x * 0.5, y * 0.5) - 0.5) * 0.14   # seasoned iron
				px(x, y, tone(iron, s, x, y))
		for i in 34:
			var a := -2.75 + i * 0.035
			if i % 8 != 3:
				px(int(C.x + cos(a) * (RX - 2.0)), int(C.y + sin(a) * (RY - 2.0)), P.white if i % 4 == 0 else P.iron4))


## Is (u, w) on the thing being cooked: a slightly wavy round, or a fillet with its narrow tail to the right.
func _on(u: float, w: float) -> bool:
	if kind == "pancakes":
		return u * u + w * w <= 0.94 + 0.05 * sin(atan2(w, u) * 5.0 + grades.size())
	if u < 0.35:
		return pow((u - 0.35) / 1.3, 2.0) + pow(w / (0.66 + 0.06 * sin(u * 9.0)), 2.0) <= 1.0
	return absf(w) < lerpf(0.66, 0.30, clampf((u - 0.35) / 0.6, 0.0, 1.0)) and u < 0.98


## One, `r` across, lying at `p`, its face `b` brown; `tilt` 1 flat .. 0 on edge, `thick` its edge in pixels.
func _cake(p: Vector2, r: float, tilt: float, b: float, edge_b: float, thick: float, top_raw: bool, bub := 0.0) -> void:
	tilt = snappedf(maxf(tilt, 0.05), 0.05)
	b = snappedf(b, 0.03)
	edge_b = snappedf(edge_b, 0.05)
	r = roundf(r)
	lay(kept("%d|%.2f|%.2f|%.2f|%.1f|%s|%d" % [r, tilt, b, edge_b, thick, top_raw, grades.size() % 3], 96, 72, _paint_cake.bind(Vector2(48, 32), r, tilt, b, edge_b, thick, top_raw)),
		Vector2i(p.round()) - Vector2i(48, 32))
	var ry := r * 0.62 * tilt
	if bub > 0.0 and tilt > 0.8 and kind == "pancakes":   # bubbles come up as it cooks, and leave little holes once it is ready
		for i in int(bub * 26.0):
			var a := i * 2.4
			var q := sqrt((i + 0.5) / 26.0) * 0.8
			var bx := int(p.x + cos(a) * q * r)
			var by := int(p.y + sin(a) * q * ry)
			var ph := fposmod(t * 1.1 + hash1(i), 1.0)
			if ph < 0.55:
				px(bx, by, P.white)
				px(bx + 1, by, Color("e6c68c"))
				px(bx, by + 1, Color("c99a5a"))
			else:
				px(bx, by, Color("b98446"))
				px(bx + 1, by, Color("d9ab68"))


func _paint_cake(p: Vector2, r: float, tilt: float, b: float, edge_b: float, thick: float, top_raw: bool) -> void:
	var ry := r * 0.62 * tilt
	var fish := kind != "pancakes"
	var raw := Color("f3b8a6") if fish else Color("f8e6b8")
	var face := ramp_of(browned(b, raw))
	var rim := ramp_of(browned(maxf(b, edge_b) * 0.55, raw))
	var side := ramp_of(browned(edge_b * 0.75, raw).lerp(raw, 0.25))
	for pass_ in 2:
		for y in range(int(p.y - ry) - 2, int(p.y + ry + thick) + 3):
			for x in range(int(p.x - r) - 2, int(p.x + r) + 3):
				var u := (x + 0.5 - p.x) / r
				var w := (y + 0.5 - p.y) / ry
				var top := _on(u, w)
				var low := top or _on(u, (y + 0.5 - p.y - thick) / ry) or (absf(y + 0.5 - p.y - thick * 0.5) < thick * 0.5 and _on(u, 0.0))
				if pass_ == 0:
					if not low and (_on((x + 1.5 - p.x) / r, w) or _on((x - 0.5 - p.x) / r, w) or _on(u, (y - 0.5 - p.y - thick) / ry) or _on(u, (y + 1.5 - p.y) / ry) \
							or _on((x + 1.5 - p.x) / r, (y + 0.5 - p.y - thick) / ry) or _on((x - 0.5 - p.x) / r, (y + 0.5 - p.y - thick) / ry)):
						px(x, y, P.ink)
					continue
				if not low:
					continue
				if not top:
					px(x, y, tone(side, 0.42 - u * 0.22, x, y))
					continue
				var d := sqrt(u * u + w * w)
				var s := 0.58 - u * 0.14 - w * 0.16
				if fish:
					var flake := absf(fposmod(u * 4.2 + absf(w) * 1.5, 1.0) - 0.5)   # the flakes, chevrons along it
					px(x, y, tone(face, s + (0.12 if flake > 0.40 else 0.0) - (0.34 if flake < 0.07 else 0.0) + (noise2(x * 0.3, y * 0.3) - 0.5) * 0.3 * minf(1.0, b * 2.0), x, y))
				elif top_raw:
					px(x, y, tone(face if d < 0.86 else rim, s + (0.1 if d < 0.8 else -0.05), x, y))   # wet batter, its edge setting
				else:   # the golden face: a pale ring at the edge, mottled brown inside
					var m := noise2((u + 2.0) * 5.0 + grades.size() * 3.0, (w + 2.0) * 5.0)
					px(x, y, tone(rim if d > 0.88 else face, s + (0.12 if d > 0.88 else (m - 0.5) * 0.55), x, y))
	if fish and tilt > 0.4:   # a sprig of dill
		for i in 5:
			px(int(p.x - 8 + i * 2), int(p.y - 1 + (i % 2)), P.moss)
			px(int(p.x - 7 + i * 2), int(p.y - 2 - (i % 2)), P.sage)


func draw(dt: float) -> void:
	if not ensure_base("skillet"):
		_paint_base()
		_pan_im = _paint_pan()
	begin()
	for i in 20:   # the coals breathe
		var a := i * 2.39996
		var q := 0.45 + 0.42 * hash1(i + 3)
		var f := 0.5 + 0.5 * sin(t * (1.6 + hash1(i) * 2.0) + i * 1.7)
		var x := int(100 + cos(a) * q * 84.0)
		var y := int(92 + sin(a) * q * 60.0)
		px(x, y, P.orange if f > 0.35 else P.red)
		px(x + 1, y, P.red if f > 0.2 else Color("7a2f22"))
		if f > 0.75:
			px(x, y - 1, P.gold)
	var off := Vector2i(pan.round())
	lay(kept("shade", W, H, func() -> void: ell(C.x + 3, C.y + 11, RX, RY, Color(P.ink, 0.45))), off)
	lay(_pan_im, off)
	lay(film, off)
	var at := C + Vector2(off)
	if _shine > 0.0:
		for i in 5:
			var a := i * 1.3 + 0.4
			twinkle(int(at.x + cos(a) * 34), int(at.y + sin(a) * 18), 2 if int(t * 10.0 + i) % 2 else 1, P.white)
	if phase == "butter":
		_draw_butter(at)
	for i in made_list().size():
		_on_plate(i, made_list()[i])
	if not cake.is_empty():
		_draw_cake(at)
	needle(under() / TOP if not cake.is_empty() and cake.air == 0 else 0.0, dt, under() > FINE.y)
	stars(8, 8, 3 if grades.size() >= total and result().q == "perfect" else mini(2, grades.filter(func(g): return g >= 0.6).size()), 3)
	draw_fx(dt)


func made_list() -> Array:
	return grades.filter(func(g): return g >= 0.0)


func _on_plate(i: int, s: float) -> void:
	var b := 0.5 if s >= 0.6 else 0.72
	_cake(PLATE + Vector2([0, 2, -1][i], -4 - i * 5), 18.0, 0.62, b, 0.4, 3.0, false)


func _draw_butter(at: Vector2) -> void:
	var p := at + Vector2(pat.x * (RX - 12.0), pat.y * (RY - 11.0))
	var r := lerpf(8.0, 3.0, melt)
	ell(p.x, p.y + 1, r + 5.0, r * 0.7 + 3.0, Color("e0a848"))   # its own melting pool
	ell(p.x, p.y + 0.5, r + 3.5, r * 0.7 + 2.0, Color("f6cf74"))
	var h := int(lerpf(6.0, 2.0, melt))
	rect(int(p.x - r) - 1, int(p.y - r * 0.6) - h - 1, int(r * 2) + 2, int(r * 1.2) + h + 2, P.ink)
	rect(int(p.x - r), int(p.y - r * 0.6) - h, int(r * 2), int(r * 1.2), P.cream)
	rect(int(p.x - r), int(p.y - r * 0.6) - h, int(r * 2), 1, P.white)
	rect(int(p.x - r), int(p.y + r * 0.6) - h, int(r * 2), h, P.butter)
	for i in 6:   # foam round it
		var a := t * 1.5 + i * TAU / 6.0
		px(int(p.x + cos(a) * (r + 4)), int(p.y + sin(a) * (r * 0.7 + 2.5)), P.white if int(t * 9.0 + i) % 3 else P.butter)


func _draw_cake(at: Vector2) -> void:
	var K := cake
	var r := 34.0 if kind == "pancakes" else 37.0
	var p := at + Vector2(0, 1)
	if K.pour < 1.0:
		if kind == "pancakes":   # batter running off a spoon and spreading
			var k: float = K.pour
			if k > 0.12:
				_cake(p, maxf(6.0, r * ease((k - 0.12) / 0.88, 0.5)), 1.0, 0.0, 0.0, 2.0, true)
			if k < 0.8:
				var w := 3 if k < 0.6 else 2
				rect(int(p.x) - w / 2 - 1, 22, w + 2, int(p.y) - 22, P.ink)
				rect(int(p.x) - w / 2, 22, w, int(p.y) - 22, Color("f8e6b8"))
				rect(int(p.x) - w / 2, 22, 1, int(p.y) - 22, P.white)
			var up := maxf(0.0, k - 0.75) * 90.0
			ell(p.x + 2, 17 - up, 13, 8, P.ink)   # the batter spoon
			dome(p.x + 2, 17 - up, 11.5, 6.5, [P.iron, P.iron2, P.iron3, P.iron4, P.white])
			ell(p.x + 1, 16 - up, 8, 4, Color("f8e6b8"))
			line(p.x + 12, 13 - up, p.x + 40, 1 - up, P.ink, 5)
			line(p.x + 12, 13 - up, p.x + 40, 1 - up, P.iron3, 3)
		else:
			_cake(p - Vector2(0, (1.0 - K.pour) * 46.0), r, 1.0, 0.0, 0.0, 3.0, false)
		return
	match int(K.air):
		0:
			K.off = lerpf(K.off, 0.0, 0.08)
			var sq: float = sin(minf(1.0, K.sq / 0.28) * PI) * 0.10
			var top: float = K.side[1 - K.down]
			var b := under()
			for i in 7:   # butter foaming round its edge
				var a := t * 0.7 + i * TAU / 7.0
				ell(p.x + K.off + cos(a) * (r + 2.0), p.y + 2 + sin(a) * (r * 0.62 + 2.0), 1.6 + sin(t * 9.0 + i) * 0.6, 1.2, Color(P.butter, 0.9))
			_cake(p + Vector2(K.off, -2.0), r * (1.0 + sq), 1.0 - sq, top, b, 3.0, K.got.is_empty(), clampf((b - 0.08) / 0.32, 0.0, 1.0) if K.got.is_empty() else 0.0)
			if b > 0.3:
				wisp(p.x + 8, p.y - 14, 3, Color(P.white, 0.28) if b < FINE.y else Color(P.iron, 0.6))
			if b >= GOLD.x and b <= GOLD.y:   # ready: its rim glints
				var a := t * 5.0
				twinkle(int(p.x + cos(a) * r), int(p.y + sin(a) * r * 0.6), 2, P.gold)
		1:
			var x: float = C.x + K.x
			var s := clampf(1.0 - K.z / 90.0, 0.35, 1.0)
			ell(x, C.y + 2, r * s, r * 0.55 * s, Color(P.ink, 0.42))   # its shadow says where it will land
			var c := cos(K.ang)
			var face: int = 1 - K.down if c >= 0.0 else K.down
			_cake(Vector2(x, C.y - K.z * 0.72), r, absf(c), K.side[face], under(), 3.0 + 1.5 * (1.0 - absf(c)), face == 1 and K.side[1] == 0.0)
		2:
			var k: float = _slide.t
			var q: Vector2 = (_slide.from as Vector2).lerp(PLATE + Vector2(0, -4 - made() * 5), k) - Vector2(0, sin(k * PI) * 34.0)
			_cake(q, lerpf(r, 18.0, k), lerpf(1.0, 0.62, k), K.side[1 - K.down], 0.4, 3.0, false)
		3:
			_cake(Vector2(C.x + K.x, C.y - K.z * 0.72), r * 0.9, absf(cos(K.ang)), K.side[1 - K.down], 0.4, 3.5, false)
