class_name CozyFish
extends CozyPad
## The reel pad, repainted (art revamp): the ice hole from above on a snowy, cracked ice board. A snow lip lit from the top
## left, a slushy rim with crumbs, deep water darkening to the middle with drifting glints, and the fish itself, drawn by
## species from the side (perch bars, trout spots and sunset belly, the grayling's sail, the pike's snout, the burbot's
## whiskers, Old Whiskers' bone plates, the golden trout's glow), its tail swishing faster when it bolts. Your rod ring, the
## line coloured by tension, a frosty tension gauge, and a catch bar with a little fish swimming toward the pail.
## Game state stays in fishing.gd (`fx`, `fy`, `cx`, `cy` in 1.0's 112 x 80 pad space; `to_pad` doubles them).

const HX := 104.0   ## the hole
const HY := 74.0
const WRX := 84.0   ## its water
const WRY := 56.0
const GX := 206     ## the tension gauge
const GY := 14
const GH := 112
const WATER := [Color("0b1c29"), Color("10303f"), Color("1a4558"), Color("276276"), Color("3f8399"), Color("6aaabb")]
const SNOW := [Color("7f9bb3"), Color("a9c3d6"), Color("cfe1ec"), Color("e8f1f6"), Color("fbfdff")]
## back, side, belly, fins, then the pattern, and the body's height to its length.
const LOOK := {
	"perch": {"back": Color("4f6a2a"), "side": Color("b8b04a"), "belly": Color("f2e6a8"), "fin": Color("f07a2e"), "pat": "bars", "h": 0.36},
	"smelt": {"back": Color("6f8a98"), "side": Color("c9d6dc"), "belly": Color("f4f7f8"), "fin": Color("b8c8d0"), "pat": "stripe", "h": 0.24},
	"whitefish": {"back": Color("7d8f9a"), "side": Color("d4dde2"), "belly": Color("f8fbfc"), "fin": Color("b0bec6"), "pat": "hump", "h": 0.42},
	"trout": {"back": Color("4e5e34"), "side": Color("8a9a54"), "belly": Color("f2945e"), "fin": Color("e86a4a"), "pat": "spots", "h": 0.34},
	"grayling": {"back": Color("4a5a6a"), "side": Color("a8b4c0"), "belly": Color("e6e8ec"), "fin": Color("8a4a9a"), "pat": "sail", "h": 0.32},
	"burbot": {"back": Color("4a3a24"), "side": Color("8a7048"), "belly": Color("d8c49a"), "fin": Color("6a5434"), "pat": "mottle", "h": 0.24},
	"char": {"back": Color("3a5068"), "side": Color("7890a8"), "belly": Color("e0503a"), "fin": Color("e0503a"), "pat": "pale", "h": 0.33},
	"pike": {"back": Color("2f4a2a"), "side": Color("5e7a3c"), "belly": Color("e8e4c0"), "fin": Color("7a8a3c"), "pat": "pike", "h": 0.22},
	"golden": {"back": Color("e8a020"), "side": Color("ffd23c"), "belly": Color("fff0a0"), "fin": Color("f07a2e"), "pat": "golden", "h": 0.34},
	"sturgeon": {"back": Color("4a4a52"), "side": Color("7a7a84"), "belly": Color("c8c8cc"), "fin": Color("5a5a64"), "pat": "plates", "h": 0.22},
}


var _dir := 1.0           ## which way the fish faces, eased through a turn (it narrows as it swings round)
var _prev := Vector2.INF  ## the fish last frame, for its climb or dive
var _vy := 0.0
const TUG := 13.0         ## how far a bolt pulls the pad, in screen pixels
var _vel := Vector2.ZERO  ## which way it swims, about 1 long at a bolt
var _tugv := Vector2.ZERO
var _tn := 0.5            ## the tension needle, on a spring
var _tv := 0.0
var _pg := 0.0            ## the catch bar, eased


static func to_pad(x: float, y: float) -> Vector2:
	return Vector2(x * 2.0 - 8.0, y * 2.0)


func _paint_base() -> void:
	for y in H:   # the ice: drifted snow over blue ice, lit from the top left, a few long cracks
		for x in W:
			var u := (x + 0.5) / W
			var v := (y + 0.5) / H
			var drift := sin(x * 0.045 + sin(y * 0.07) * 2.0) * 0.5 + sin(x * 0.11 - y * 0.05) * 0.25
			var s := 0.62 + drift * 0.12 - (u + v) * 0.18
			var e := maxf(absf(u - 0.5) * 2.0, absf(v - 0.5) * 2.0)
			s -= smoothstep(0.6, 1.0, e) * 0.3
			img.set_pixel(x, y, tone(SNOW, s, x, y))
	for c in [[Vector2(8, 120), Vector2(40, 132), Vector2(52, 154)], [Vector2(170, 6), Vector2(186, 30), Vector2(214, 40)], [Vector2(6, 30), Vector2(18, 26)]]:
		for i in c.size() - 1:
			line(c[i].x, c[i].y, c[i + 1].x, c[i + 1].y, Color(SNOW[0], 0.7))
			line(c[i].x + 1, c[i].y + 1, c[i + 1].x + 1, c[i + 1].y + 1, Color(SNOW[4], 0.6))
	for i in 26:   # sparkle in the snow
		var sx := int(fposmod(i * 83.7, W - 10)) + 5
		var sy := int(fposmod(i * 47.3 + 13, H - 10)) + 5
		if Vector2((sx - HX) / 104.0, (sy - HY) / 74.0).length() > 1.0:
			px(sx, sy, P.white)
	ell(HX + 4, HY + 6, WRX + 18, WRY + 16, Color(SNOW[0], 0.55))   # the hollow round the hole
	for y in range(int(HY - WRY - 14), int(HY + WRY + 14)):   # the snow lip: a soft rounded bank
		for x in range(int(HX - WRX - 16), int(HX + WRX + 16)):
			var nx := (x + 0.5 - HX) / (WRX + 14)
			var ny := (y + 0.5 - HY) / (WRY + 12)
			var ro := sqrt(nx * nx + ny * ny)
			if ro > 1.0 or ro < (WRX + 5) / (WRX + 14):
				continue
			var across := (1.0 - ro) / (1.0 - (WRX + 5) / (WRX + 14))
			var facing := (-nx * 0.6 - ny * 0.8) / ro
			px(x, y, tone(SNOW, 0.55 + sin(across * PI) * 0.25 + facing * 0.28, x, y))
	ring(HX, HY, WRX + 6, WRY + 6, 1.5, Color("5e7f98"))   # the slush: blue, grainy, with crumbs
	for y in range(int(HY - WRY - 6), int(HY + WRY + 6)):
		for x in range(int(HX - WRX - 6), int(HX + WRX + 6)):
			var r := Vector2((x + 0.5 - HX) / (WRX + 5), (y + 0.5 - HY) / (WRY + 5)).length()
			if r <= 1.0 and r > WRX / (WRX + 5):
				px(x, y, Color("a9cfe0") if dith(x * 3, y * 5) > 0.35 else Color("d6eaf2"))
	for y in range(int(HY - WRY), int(HY + WRY) + 1):   # the water: shallow at the edge, deep in the middle, the lip's shadow
		for x in range(int(HX - WRX), int(HX + WRX) + 1):
			var nx := (x + 0.5 - HX) / WRX
			var ny := (y + 0.5 - HY) / WRY
			var r2 := nx * nx + ny * ny
			if r2 > 1.0:
				continue
			var s := 0.12 + smoothstep(0.15, 1.0, r2) * 0.62
			if Vector2((x + 0.5 - HX - 6) / WRX, (y + 0.5 - HY - 6) / WRY).length_squared() > 1.0:
				s -= 0.28
			s += (-nx - ny) * 0.06
			px(x, y, tone(WATER, s, x, y))
	for i in 20:   # the sky's reflection on the water, top left
		var a := -2.5 + i * 0.05
		px(int(HX + cos(a) * WRX * 0.82), int(HY + sin(a) * WRY * 0.8), Color(P.white, 0.4))
	rect(GX - 3, GY - 3, 15, GH + 6, P.ink)   # the gauge: a little wooden post with a snow cap
	for y in range(GY - 2, GY + GH + 2):
		for x in range(GX - 2, GX + 11):
			px(x, y, tone([P.bark, P.wood, P.wood2, P.wood3], 0.85 - absf((x - GX + 2) / 13.0 - 0.3) * 1.4, x, y))
	rect(GX + 1, GY, 7, GH, P.ink)
	rect(GX + 2, GY + 1, 5, GH - 2, Color("1a2a38"))
	ell(GX + 4, GY - 4, 9, 4, P.ink)
	dome(GX + 4, GY - 4, 8, 3, SNOW, 0.15)
	rect(10, 145, 172, 10, P.ink)   # the catch bar: a rope-wrapped spar to the pail
	for x in range(11, 181):
		for y in range(146, 154):
			px(x, y, tone([P.bark, P.wood, P.wood2], 0.75 - absf(y - 148.0) * 0.12, x, y))
	rect(12, 148, 168, 4, Color("1a2a38"))
	sprite(184, 140, ["..oooooooo..", ".oaaaaaaaao.", "obbbbbbbbbbo", "oiiiiiiiiiio", ".obbbbbbbbo.", ".obbbbbbbbo.", ".obbbbbbbbo.",
		"..obbbbbbo..", "..oooooooo.."], {"o": P.ink, "a": P.iron4, "b": P.iron2, "i": P.iron3})   # the pail
	line(186, 141, 189, 134, P.ink)
	line(189, 134, 192, 134, P.ink)
	line(192, 134, 195, 141, P.ink)
	paint_rim()
	store_base()


## A fish from the side, facing `dir` (+1 right), `len` 0..1 of the biggest, its tail swishing.
func fish(kind: String, x: float, y: float, dir: float, length: float, t: float, bolt: bool, tilt := 0.0) -> void:
	var L: Dictionary = LOOK.get(kind, LOOK.perch)
	var bl := lerpf(30.0, 58.0, clampf(length / 0.72, 0.0, 1.0))
	var bh := bl * float(L.h)
	var sw := t * (22.0 if bolt else 9.0)
	var water: Color = WATER[2]
	ell(x + 3, y + bh * 0.5 + 4, bl * 0.5, 3, Color(WATER[0], 0.5))   # its shadow on the bottom
	if kind == "golden":   # a shimmer round the golden trout
		var gr := bl * 0.62 + sin(t * 4.0) * 2.0
		ring(x, y, gr, gr * 0.55, 1.2, Color(P.gold, 0.55))
	for pass_ in 2:   # outline, then the fish
		var grow := 1.0 if pass_ == 0 else 0.0
		for i in int(bl) + 2:
			var s := float(i) / bl                  # 0 at the tail, 1 at the nose
			var hx := x + dir * (s - 0.5) * bl
			var wig := sin(sw - s * 5.0) * (1.0 - s) * 2.2
			var prof := lerpf(0.3, 1.0, smoothstep(0.0, 0.6, s))   # a slim tail stem swelling to the body
			if s > 0.62:   # a blunt, rounded head
				prof = sqrt(maxf(0.0, 1.0 - pow((s - 0.62) / 0.4, 2.0)))
			if L.pat == "hump":
				prof *= 1.0 + 0.25 * sin(PI * clampf(s * 1.3 - 0.15, 0.0, 1.0))
			if L.pat == "pike" and s > 0.82:
				prof *= 0.75   # the duck bill
			var hh := bh * 0.5 * prof + grow
			if hh < 0.5:
				continue
			for j in range(int(-hh - 0.5), int(hh + 0.5) + 1):
				var px_ := int(hx)
				var py := int(y + wig + j + (s - 0.5) * bl * tilt)   # nose up as it climbs, down as it dives
				if pass_ == 0:
					px(px_, py, P.ink)
					continue
				var v := float(j) / maxf(hh, 1.0)   # -1 the back, 1 the belly
				var c: Color = L.side
				if v < -0.35:
					c = L.back
				elif v > 0.4:
					c = L.belly
				if v < -0.75:
					c = c.lightened(0.25)   # lit along the back
				match L.pat:
					"bars":
						if v < 0.4 and int(s * bl) % 6 < 2 and s > 0.2 and s < 0.85:
							c = L.back.darkened(0.2)
					"stripe":
						if absf(v + 0.05) < 0.18:
							c = P.white if int(s * 10.0 + t * 3.0) % 3 == 0 else Color("d8c8f0")
					"spots", "pale":
						if v < 0.35 and hash(Vector2i(int(s * bl), j)) % 9 == 0:
							c = P.cream if L.pat == "pale" else (P.butter if hash(int(s * bl)) % 3 else P.red)
					"pike":
						if v > -0.6 and v < 0.35 and (int(s * bl) + j * 3) % 5 == 0:
							c = Color("e8e4b0")
					"mottle":
						if dith(int(s * bl) * 3, j * 5 + 1) > 0.6:
							c = c.darkened(0.25)
					"plates":
						if v < -0.55 and int(s * bl) % 5 == 0:
							c = P.white
					"golden":
						if int(s * bl + j * 2 + t * 8.0) % 13 == 0 and v < 0.3:
							c = P.white
				px(px_, py, c.lerp(water, 0.18))
	var tail := x - dir * bl * 0.5 + dir * 1.0   # the tail fin: a big fork that swishes
	var tw := sin(sw) * 2.5
	var tl := int(bh * 0.55) + 3
	for pass_ in 2:
		for k in tl:
			var span := 1.5 + k * 0.85
			var notch := maxf(0.0, (k - tl * 0.45) * 0.9)   # the fork's cut
			var tx := int(tail - dir * k)
			var cy := y + tw * (0.3 + k * 0.1) + sin(sw - 1.0) * 1.5 - 0.5 * bl * tilt
			for j in range(int(-span - pass_ * -1.0) - (1 - pass_), int(span) + (1 - pass_) + 1):
				if absf(j) < notch:
					continue
				if pass_ == 0:
					px(tx, int(cy + j), P.ink)
					px(tx - int(dir), int(cy + j), P.ink)
				else:
					var c: Color = L.fin
					if absf(j) > span - 1.5 or k > tl - 2:
						c = c.lightened(0.2)
					px(tx, int(cy + j), c.lerp(water, 0.15))
	var df := 0.55   # the dorsal fin (a sail on the grayling) and a pectoral fin
	var sail := 2.4 if L.pat == "sail" else 1.0
	for k in int(bl * 0.22 * sail):
		var s := df - 0.12 + k / bl
		var hx := int(x + dir * (s - 0.5) * bl)
		var top := y - bh * 0.5 * pow(sin(PI * (s * 0.9 + 0.08)), 0.7) + (s - 0.5) * bl * tilt
		var fh := (bh * 0.35 * sail) * sin(PI * k / (bl * 0.22 * sail))
		for j in int(fh):
			var c: Color = L.fin
			if L.pat == "sail" and (j + k) % 4 == 0:
				c = P.red
			px(hx, int(top - j - 1), c.lerp(water, 0.2))
		px(hx, int(top - fh - 1), P.ink)
	var pf := Vector2(x + dir * bl * 0.18, y + bh * 0.15 + 0.18 * bl * tilt)   # the pectoral fin flutters
	var fl := sin(t * (24.0 if bolt else 10.0)) * 2.0
	line(pf.x, pf.y, pf.x - dir * 5, pf.y + 3 + fl, Color(L.fin).lerp(water, 0.2), 2)
	var gill := x + dir * bl * 0.24   # the gill line
	for j in range(int(-bh * 0.32), int(bh * 0.3)):
		px(int(gill + dir * absf(j) * 0.25), int(y + j + 0.24 * bl * tilt), Color(L.back.darkened(0.3), 0.7))
	var eye := Vector2(x + dir * bl * 0.38, y - bh * 0.1 + 0.38 * bl * tilt)   # the eye, with a shine, and the mouth
	rect(int(eye.x) - 1, int(eye.y) - 1, 4, 4, P.ink)
	rect(int(eye.x), int(eye.y), 2, 2, Color("1a1420"))
	px(int(eye.x) + (1 if dir > 0 else 0), int(eye.y), P.white)
	var nose := x + dir * (bl * 0.5 + 1.0)
	var my := int(y + bh * 0.08 + 0.48 * bl * tilt)
	px(int(nose - dir * 2.0), my, P.ink)
	px(int(nose - dir * 3.0), my, P.ink)
	if L.pat == "mottle" or L.pat == "plates":   # whiskers
		var m := Vector2(x + dir * bl * 0.5, y + bh * 0.1)
		line(m.x, m.y, m.x + dir * 3, m.y + 4, P.ink)
		line(m.x - dir * 2, m.y, m.x - dir * 1, m.y + 5, P.ink)
	if kind == "golden":
		for i in 4:
			var a := t * 1.5 + i * TAU / 4.0
			twinkle(int(x + cos(a) * bl * 0.6), int(y + sin(a) * bh * 1.1), 2 if int(t * 6.0 + i) % 2 else 1, P.gold)


## `f`: the Fishing node (or a Dictionary with the same fields, for the shot tool); `bnd` its safe tension band.
func draw(dt: float, f, bnd: Vector2, t: float) -> void:
	if not ensure_base("fish"):
		_paint_base()
	begin()
	var is_over: bool = f.tension > bnd.y
	var in_band: bool = f.tension >= bnd.x and f.tension <= bnd.y
	for i in 6:   # glints drifting on the water
		var gx := HX - 50 + fposmod(i * 37.0 + t * 4.0, 100.0)
		var gy := HY - 30 + fposmod(i * 23.0, 60.0) + sin(t + i) * 2.0
		if Vector2((gx - HX) / WRX, (gy - HY) / WRY).length() < 0.9:
			rect(int(gx), int(gy), 3, 1, Color(WATER[5], 0.6))
	for gy in range(int(HY - WRY + 6), int(HY + WRY - 4), 5):   # light wobbling on the water: a slow moving net
		for gx in range(int(HX - WRX + 6), int(HX + WRX - 4), 4):
			var w := sin(gx * 0.13 + t * 1.1 + sin(gy * 0.2 + t * 0.7)) * sin(gy * 0.17 - t * 0.9 + sin(gx * 0.09))
			if w > 0.82 and Vector2((gx - HX) / WRX, (gy - HY) / WRY).length_squared() < 0.8:
				rect(gx, gy, 2, 1, Color(WATER[5], (w - 0.82) * 3.0))
	for i in 4:   # ripples
		var q := fmod(t * 0.35 + i * 0.25, 1.0)
		var a := i * 1.7
		var r := 2.0 + q * 14.0
		ring(HX + cos(a) * 44, HY + sin(a) * 28, r, r * 0.7, 1.2, Color(WATER[5], 0.45 - q * 0.45))
	var vx: float = f.vx
	var fp := to_pad(f.fx, f.fy)
	_dir = move_toward(_dir, signf(vx) if vx != 0.0 else _dir, dt * 5.0)
	if absf(_dir) < 0.12:
		_dir = 0.12 * signf(vx)   # never edge-on: a turn shows as the fish narrowing
	if _prev != Vector2.INF and dt > 0.0:
		_vy = lerpf(_vy, (fp.y - _prev.y) / dt, 1.0 - exp(-dt * 6.0))
		_vel = _vel.lerp((fp - _prev) / dt / 60.0, 1.0 - exp(-dt * 14.0))
	_prev = fp
	var tilt := clampf(_vy * 0.004, -0.17, 0.17)
	var bolt: bool = f.run > 0.0
	if bolt:   # a wake of bubbles and streaks behind a bolting fish
		for i in range(1, 7):
			var bx := fp.x - vx * i * 6.0
			ring(bx, fp.y + sin(t * 10.0 + i) * 2.0, 2.2 - i * 0.2, 2.2 - i * 0.2, 1.0, Color(P.white, 0.7 - i * 0.1))
		for i in 3:
			var ly := fp.y - 6 + i * 6
			var off := fposmod(t * 90.0 + i * 13.0, 20.0)
			line(fp.x - vx * (26 + off), ly, fp.x - vx * (36 + off), ly, Color(WATER[5], 0.7))
	var pull := _vel.limit_length(1.0) * (TUG if bolt else 0.0)   # a bolting fish drags the whole pad after it, then lets it spring back
	var px_ := spring(tug.x, _tugv.x, pull.x, dt, 260.0, 13.0)
	var py_ := spring(tug.y, _tugv.y, pull.y, dt, 260.0, 13.0)
	tug = Vector2(px_[0], py_[0])
	_tugv = Vector2(px_[1], py_[1])
	var ph := fmod(t * 1.5, 1.0)
	ring(fp.x, fp.y, 10 + ph * 12, (10 + ph * 12) * 0.7, 1.2, Color(WATER[5], 0.5 - ph * 0.5))
	var kind: String = f.fish if f.fish != "" else "perch"
	var length := float(FishData.TYPES.get(kind, {"len": 0.3}).len)
	fish(kind, fp.x, fp.y, _dir, length, t, bolt, tilt)
	var cp := to_pad(f.cx, f.cy)
	for i in 14:   # the line from your hands at the bottom up to the rod tip, faint
		var k := i / 14.0
		px(int(lerpf(HX, cp.x, k)), int(lerpf(H - 4.0, cp.y, k)), Color(P.cream, 0.35))
	var lc: Color = P.rose if is_over else (P.white if in_band else Color("a8c4d2"))
	var mouth := fp + Vector2(_dir * lerpf(30.0, 58.0, clampf(length / 0.72, 0.0, 1.0)) * 0.5, (0.5 * tilt) * lerpf(30.0, 58.0, clampf(length / 0.72, 0.0, 1.0)))
	var tens := float(f.tension)
	var sag := (1.0 - clampf(tens / 0.7, 0.0, 1.0)) * 16.0   # a slack line hangs, a tight one goes straight and hums
	var hum := sin(t * 70.0) * 1.2 if is_over else 0.0
	var nrm := (mouth - cp).orthogonal().normalized()
	var prev := cp
	for i in range(1, 15):
		var k := i / 14.0
		var q := cp.lerp(mouth, k) + Vector2(0, sag * 4.0 * k * (1.0 - k)) + nrm * hum * sin(k * PI)
		line(prev.x + 1, prev.y + 1, q.x + 1, q.y + 1, Color(P.ink, 0.35))
		line(prev.x, prev.y, q.x, q.y, lc)
		prev = q
	if is_over:
		cp += Vector2(randf_range(-1, 1), randf_range(-1, 1)).round()   # the rod shakes in your hands
	var pr := 8.0 + sin(t * 8.0) * 0.6
	ring(cp.x, cp.y, pr + 1, pr + 1, 2.5, P.ink)   # your rod ring: gold, red when it's too tight
	ring(cp.x, cp.y, pr, pr, 1.6, P.red if is_over else P.gold)
	px(int(cp.x) - 5, int(cp.y) - 5, P.white)
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		rect(int(cp.x + d.x * 11) - (1 if d.y == 0 else 0), int(cp.y + d.y * 11) - (1 if d.x == 0 else 0), 2 if d.y == 0 else 1, 2 if d.x == 0 else 1, P.cream)
	var to_y := func(v: float) -> float: return GY + GH - 1 - clampf(v, 0.0, 1.0) * (GH - 2)
	var r0: float = to_y.call(1.0)
	var r1: float = to_y.call(bnd.y)
	for y in range(int(r0), int(r1)):   # red up top, dithered stripes; green safe band
		for x in range(GX + 2, GX + 7):
			var hot := is_over and int(t * 10.0) % 2 == 0   # the red flashes while you're in it
			px(x, y, (P.white if hot and (x + y) % 3 == 0 else Color("ff8a6a")) if hot else (P.red if (x + y) % 3 else Color("e8705a")))
	var g1: float = to_y.call(bnd.x)
	for y in range(int(r1), int(g1)):
		for x in range(GX + 2, GX + 7):
			px(x, y, P.sage if (x + y) % 4 else P.moss)
	var sp := spring(_tn, _tv, tens, dt, 260.0, 12.0)
	_tn = sp[0]
	_tv = sp[1]
	var ny := int(to_y.call(_tn))
	sprite(GX - 10, ny - 3, ["..oo...", ".oaao..", "oaaaoo.", "oaaaaao", "oaaaoo.", ".oaao..", "..oo..."], {"o": P.ink, "a": P.rose if is_over else P.cream})
	rect(GX + 1, ny, 7, 1, P.white)
	_pg = lerpf(_pg, clampf(float(f.prog), 0.0, 1.0), 1.0 - exp(-dt * 10.0))
	var prog := _pg   # how close: the bar fills, a little fish swims toward the pail
	rect(12, 148, int(168 * prog), 4, P.gold)
	rect(12, 148, int(168 * prog), 1, P.white)
	var fx0 := 12 + int(168 * prog)
	sprite(fx0 - 6, 145 + int(sin(t * 8.0) * 1.0), [".oo.oo.", "oaaoaao", "oaaaaa.", "oaaoaao", ".oo.oo."], {"o": P.ink, "a": P.gold if kind == "golden" else Color("9fc6d6")})
	for i in 10:   # snowflakes drifting past, near ones bigger and faster
		var near := i % 3 == 0
		var sx := fposmod(i * 61.0 + t * (14.0 if near else 7.0) + sin(t * 0.9 + i) * 8.0, W)
		var sy := fposmod(i * 37.0 + t * (26.0 if near else 12.0), H)
		if near:
			twinkle(int(sx), int(sy), 1, Color(P.white, 0.85))
		else:
			px(int(sx), int(sy), Color(P.white, 0.6))
	draw_fx(dt)
