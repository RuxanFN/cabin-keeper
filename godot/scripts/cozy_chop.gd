class_name CozyChop
extends CozyPad
## The chopping pad, seen from the front and a little from the left, like the axe's: the ingredient lies along the board, the
## knife hangs over it with its edge down. A click brings it down: the tip bites, the blade rocks through behind the near part,
## and the slice falls away with its cut face showing. Barley and oats are shaken out of their sack instead. Everything is
## really solid: x along the board, y up, z toward you, drawn at (x + z * DX, z * DY - y). prep_game.gd owns the state
## (`PrepGame.chop`).

const CX := 104
const CY := 98       ## the board under the ingredient's middle
const GY := 79       ## the sack's scene
const DX := 0.8
const DY := 0.4
const SW := 172      ## an ingredient's picture, its middle on the board at SW / 2, SH - 18
const SH := 84
const TOUCH := 0.06  ## seconds from the click: the edge meets the skin,
const THROUGH := 0.16   ## is through to the board,
const LIFT := 0.24   ## starts back up,
const UP := 0.42     ## and hangs ready again
const GAP := 14.0    ## how far a slice falls away
## half length, half height, the skin's ramp from shade to light, the cut face and its heart
const LOOK := {
	"carrot": [50, 15, [Color("7a2c16"), Color("b8481a"), Color("e86f28"), Color("f98f40"), Color("ffb866")], Color("ff9f4e"), Color("ffd9a0")],
	"potato": [40, 19, [Color("5c3f22"), Color("8d6233"), Color("b58348"), Color("d1a363"), Color("e9c78c")], Color("f6e3ae"), Color("fff4d0")],
	"onion": [29, 21, [Color("6b3426"), Color("a55c34"), Color("cf8a4c"), Color("e6b272"), Color("f8dcaa")], Color("fffaf0"), Color("dcc4e6")],
	"turnip": [30, 21, [Color("8e7a92"), Color("c9b4c4"), Color("e6dbe4"), Color("f6f0f0"), Color("fffdf8")], Color("fffaf2"), Color("efe8ee")],
	"mushroom": [36, 22, [Color("4a2e20"), Color("7c5236"), Color("a8744a"), Color("c8966a"), Color("e2b98e")], Color("f6ecd8"), Color("e0cda8")],
	"fish": [54, 19, [Color("46606e"), Color("6d8d98"), Color("9ab8bc"), Color("c6d8d6"), Color("eef4ee")], Color("f6b9a6"), Color("fbd8c8")],
	"corn": [48, 15, [Color("8a5e14"), Color("d69a1e"), Color("f2bd30"), Color("ffd64a"), Color("fff0a0")], Color("ffe680"), Color("f4ead0")],
}
const GRAIN := {"barley": [Color("94764a"), Color("d8c08c"), Color("f4e6bc")], "oats": [Color("9a7c50"), Color("e4cf9e"), Color("fbf2da")]}
const STEEL := [Color("6e6470"), Color("9a8f98"), Color("c4c4cf"), Color("e3eef0"), Color("fff9ee")]

var _strips := {}    ## kind -> {im, at: where along it each pixel is, a, b: half its depth and half its height, pixel by pixel along it}
var _cut := {}       ## "kind|from|to" -> that piece's picture
var _near: Array = []   ## [picture, corner] of the pieces in front of the blade


## Half the height of `k` at `u`, -1 its left end .. 1 its right.
static func half(k: String, u: float) -> float:
	var h: float = LOOK[k][1]
	var round_ := sqrt(maxf(0.0, 1.0 - u * u))
	match k:
		"carrot":
			return lerpf(h, 4.0, pow((u + 1.0) * 0.5, 1.3)) * minf(1.0, sqrt(maxf(0.0, (u + 1.0) * 9.0))) * minf(1.0, sqrt(maxf(0.0, (1.0 - u) * 9.0)))
		"corn":
			return h * minf(1.0, sqrt(maxf(0.0, (1.0 - u) * 2.6))) * minf(1.0, sqrt(maxf(0.0, (u + 1.0) * 8.0)))
		"mushroom":
			return h * pow(maxf(0.0, 1.0 - pow((0.02 - u) / 1.02, 2.4)), 0.62) if u < 0.02 else 7.5 + 4.0 * pow(maxf(0.0, u - 0.3), 1.6)
		"fish":
			return h * pow(maxf(0.0, 1.0 - pow((u + 0.24) / 0.77, 2.0)), 0.62) + 2.0 if u < 0.52 else lerpf(4.0, 14.0, (u - 0.52) / 0.48)
	return h * pow(round_, 0.85)


## Half its height: a fish lies flat, the rest are round.
static func thick(k: String, u: float) -> float:
	if k == "fish":
		return half(k, u) * 0.62 if u < 0.52 else 2.0
	return half(k, u)


func _strip(k: String) -> Dictionary:
	if _strips.has(k):
		return _strips[k]
	var L: float = LOOK[k][0]
	var ramp: Array = LOOK[k][2]
	var deep := PackedFloat32Array()   # by x, a pixel each
	var tall := PackedFloat32Array()
	var am := 0.0
	var bm := 0.0
	for i in int(L * 2.0) + 1:
		var u := clampf((i - L) / L, -0.995, 0.995)
		deep.append(half(k, u))
		tall.append(thick(k, u))
		am = maxf(am, deep[i])
		bm = maxf(bm, tall[i])
	var keep := img
	img = Image.create(SW, SH, false, Image.FORMAT_RGBA8)
	var along := PackedFloat32Array()
	along.resize(SW * SH)
	along.fill(INF)
	for y in SH:
		var sy := y + 0.5 - (SH - 18)
		var far := maxf(-am, sy / DY)
		var z0 := minf(am, (2.0 * bm + sy) / DY)
		for x in SW:
			var sx := x + 0.5 - SW / 2.0
			if absf(sx) > L + am * DX + 1.0:
				continue
			var z := z0   # in along the line of sight till it meets the skin
			var step := 1.6
			var hit := false
			while z >= far:
				var i := int(sx - z * DX + L)
				if i >= 0 and i < deep.size() and deep[i] > 0.6:
					var ny := (z * DY - sy) / tall[i] - 1.0
					var nz := z / deep[i]
					if ny * ny + nz * nz < 1.0:
						if step < 1.0:
							hit = true
							break
						z += step
						step = 0.4
				z -= step
			if not hit:
				continue
			var xx := sx - z * DX
			var at := clampi(int(xx + L), 1, deep.size() - 2)
			var u := xx / L
			var h := deep[at]
			var v := clampf(z / h, -1.0, 1.0)
			var up := clampf((z * DY - sy) / tall[at] - 1.0, -1.0, 1.0)
			var slope := clampf((deep[at + 1] - deep[at - 1]) * 0.5, -1.6, 1.6)   # facing left where it swells
			var s := 0.50 + up * 0.34 - v * 0.10 + slope * 0.10 - (0.16 if up < -0.55 else 0.0)
			along[y * SW + x] = xx
			var c := tone(ramp, s, x, y)
			match k:
				"carrot":
					if int(x * 7.3) % 11 == 0 and absf(v + 0.2) < 0.5 and int(x) % 3 == 0:
						c = ramp[1]
				"potato":
					for e in [Vector2(-0.45, 0.30), Vector2(0.2, 0.55), Vector2(0.55, 0.15), Vector2(-0.05, 0.05), Vector2(-0.7, 0.7)]:
						if absf(u - e.x) < 0.05 and absf(v - e.y) < 0.09:
							c = ramp[0] if v > e.y else ramp[1]
				"onion":
					if absf(fposmod(v / maxf(0.25, sqrt(maxf(0.0, 1.0 - u * u))) * 3.5 + 0.5, 1.0) - 0.5) < 0.09:   # its lines run from the tip to the root
						c = ramp[1]
				"turnip":
					if u + sin(v * 7.0) * 0.08 + (dith(x, y) - 0.5) * 0.35 < -0.18:
						c = tone([Color("5a2f4c"), Color("8a4a78"), Color("b06aa0"), Color("cf94bf")], s, x, y)
				"mushroom":
					if u >= 0.02:
						c = tone([Color("a08a6a"), Color("d4c0a0"), Color("f4e8d0"), Color("fffaf0")], s - (0.35 if u < 0.12 else 0.0), x, y)
					elif u > -0.09:   # the gills, seen past the cap's edge
						c = Color("e6d3b2") if y % 3 else Color("9c8060")
					elif u > -0.13:
						c = ramp[0]
					else:
						for e in [Vector3(-0.5, 0.05, 0.10), Vector3(-0.35, 0.55, 0.08), Vector3(-0.74, 0.40, 0.07), Vector3(-0.25, 0.12, 0.06)]:
							if Vector2((u - e.x) * L, (v - e.y) * h).length() < e.z * L:
								c = Color("f0dcbc")
				"fish":
					if u > 0.52:
						c = ramp[1] if y % 3 == 0 else ramp[2]
					elif u < -0.62:   # the head: a gill line, the eye, the mouth
						var eye := Vector2((u + 0.76) * L, (v - 0.22) * h * 0.8).length()
						if eye < 3.4:
							c = P.ink if eye < 2.0 else P.white
						elif absf(-u - 0.64 - (1.0 - v * v) * 0.03) < 0.018:
							c = ramp[0]
						elif u < -0.90 and absf(v - 0.6) < 0.12:
							c = ramp[0]
					elif v < 0.62 and v > 0.0 and (x + (y / 4 % 2) * 3) % 6 == 0 and y % 4 != 0:
						c = c.darkened(0.16)
					elif v > 0.62:
						c = c.lerp(Color("fbe6da"), 0.6)
					elif v < 0.15 and (x * 5 + y * 3) % 17 < 2:
						c = ramp[0]
				"corn":
					var row := int((v + 1.0) * 3.5)
					if (x + (row % 2) * 3) % 7 == 0 or absf(fposmod((v + 1.0) * 3.5, 1.0)) < 0.16:
						c = ramp[1] if s > 0.4 else ramp[0]
			_dot(x, y, c)
	var x0 := int(SW / 2.0 - L)
	var y0 := SH - 18 - int(tall[3])
	match k:   # what sticks out
		"carrot":
			for i in 7:   # feathery tops
				var tip := Vector2(x0 - 17 + absi(i - 3) * 2, y0 - 15 + i * 4)
				for t in 12:
					var f := t / 11.0
					var q := Vector2(x0 + 3, y0).lerp(tip, f) - Vector2(0, sin(f * PI) * 3.0)
					_dot(int(q.x), int(q.y), P.moss if i % 2 else P.leaf)
					_dot(int(q.x), int(q.y) + 1, P.leaf)
					if t > 3 and t % 2:
						_dot(int(q.x) - 1, int(q.y) - 1, P.sage)
						_dot(int(q.x), int(q.y) + 2, P.moss)
		"corn":
			for side in [-1, 1]:   # the husk, peeled back from the thick end
				for i in 26:
					var f := i / 25.0
					var yy: float = y0 + side * (3.0 + f * 10.0 + sin(f * PI) * 4.0)
					for q in int(5.0 * sin(f * PI * 0.9 + 0.2) + 1.5):
						_dot(x0 + 4 - i, int(yy) + q, P.sage if q == 0 else (P.moss if (i + q) % 5 else P.leaf))
		"onion", "turnip":
			for i in 5:
				line_on(x0 + 3, y0, x0 - 6 - i % 2 * 2, y0 - 5 + i * 3, P.caramel)
	for y in SH:   # those belong to the left end
		for x in SW:
			if along[y * SW + x] == INF and img.get_pixel(x, y).a > 0.0:
				along[y * SW + x] = -L
	_strips[k] = {"im": img, "at": along, "a": deep, "b": tall}
	img = keep
	return _strips[k]


## The part of it from `a` to `b` along it, with the cut face where its left end was cut, inked round.
func _piece(k: String, a: float, b: float) -> Image:
	var key := "%s|%.1f|%.1f" % [k, a, b]
	if _cut.has(key):
		return _cut[key]
	var st := _strip(k)
	var L: float = LOOK[k][0]
	var along: PackedFloat32Array = st.at
	var src: Image = st.im
	var out := Image.create(SW, SH, false, Image.FORMAT_RGBA8)
	var i := clampi(int(a + L), 0, st.a.size() - 1)
	var fa: float = st.a[i]
	var fb: float = st.b[i]
	var cutface := a > -L
	var x0 := maxi(1, int(SW / 2.0 + a - 24.0)) if cutface else 1
	var x1 := mini(SW - 2, int(SW / 2.0 + b + 24.0))
	for y in range(1, SH - 1):
		for x in range(x0, x1 + 1):
			var xx := along[y * SW + x]
			if xx >= a and xx < b:
				out.set_pixel(x, y, src.get_pixel(x, y))
			elif cutface and xx < a:
				var z := (x + 0.5 - SW / 2.0 - a) / DX
				var up := (z * DY - (y + 0.5 - (SH - 18))) / fb - 1.0
				var n := Vector2(z / fa, up)
				if n.length() < 1.0:
					out.set_pixel(x, y, _flesh(k, n, a / L, x, y))
	for y in range(1, SH - 1):
		for x in range(x0, x1 + 1):
			if out.get_pixel(x, y).a == 0.0 and (_solid(out, x - 1, y) or _solid(out, x + 1, y) or _solid(out, x, y - 1) or _solid(out, x, y + 1)):
				out.set_pixel(x, y, P.ink)
	_cut[key] = out
	return out


func _solid(im: Image, x: int, y: int) -> bool:
	var c := im.get_pixel(x, y)
	return c.a > 0.0 and c != P.ink


## A cut face, `n` from its middle (z, up), each edge at 1.
func _flesh(k: String, n: Vector2, u: float, x: int, y: int) -> Color:
	var r := n.length()
	var skin: Array = LOOK[k][2]
	if r > 0.90:
		return skin[2] if n.y > -0.2 else skin[1]
	var c: Color = LOOK[k][3]
	var a := atan2(n.y, n.x)
	match k:
		"carrot":
			if r < 0.42 + sin(a * 7.0) * 0.05:
				c = LOOK[k][4]
			elif r < 0.52:
				c = skin[3]
		"onion":
			if fposmod(r * 3.6, 1.0) < 0.28:
				c = Color("cdaed8")
		"turnip":
			if r > 0.74 and r < 0.82:
				c = LOOK[k][4].darkened(0.06)
		"corn":
			if r < 0.48:
				c = LOOK[k][4]
			elif absf(fposmod(a * 8.0 / PI, 1.0)) < 0.2:
				c = skin[1]
			else:
				c = skin[3]
		"fish":
			if n.length() < 0.16:
				c = P.white
			elif fposmod(absf(n.x) * 4.0 + absf(n.y) * 1.6, 1.0) < 0.2:
				c = LOOK[k][4]
		"mushroom":
			if u < -0.06 and n.y < -0.1 and r > 0.55:
				c = Color("b89c78")   # the gills
		"potato":
			if r > 0.76:
				c = c.darkened(0.05)
	return c.darkened(clampf(-n.y * 0.16, 0.0, 0.16) + (0.04 if dith(x, y) > 0.6 else 0.0))


func _dot(x: int, y: int, c: Color) -> void:   # `px` clips to the pad; the strip is smaller
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


func line_on(x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	var n := maxi(absi(x1 - x0), absi(y1 - y0))
	for i in n + 1:
		var x := int(roundf(lerpf(x0, x1, float(i) / n)))
		var y := int(roundf(lerpf(y0, y1, float(i) / n)))
		_dot(x, y, c)
		_dot(x, y + 1, c.darkened(0.3))


func _paint_board() -> void:
	paint_card()
	rect(17, 27, 198, 122, Color(P.ink, 0.5))   # its shadow on the block
	rect(12, 20, 200, 122, P.ink)
	for y in range(21, 141):
		var stave := int((y - 21) / 40.0)
		for x in range(13, 211):
			var g := sin(x * 0.05 + stave * 9.0 + sin(x * 0.021 + stave * 2.0) * 4.0 + y * 0.75) * 0.5 + 0.5
			var s: float = 0.60 + (g - 0.5) * 0.22 + [0.0, 0.14, -0.06][stave] - (x + y) * 0.0007
			var c := tone([P.wood, P.wood2, P.wood3, Color("e2b07a")], s, x, y)
			if (y - 21) % 40 == 0 and stave > 0:
				c = P.wood
			img.set_pixel(x, y, c)
	rect(13, 21, 198, 1, Color("f0cc9a"))
	for y in range(133, 141):   # its front edge
		for x in range(13, 211):
			img.set_pixel(x, y, tone([P.bark, P.wood, P.wood2], 0.55 - (y - 133) * 0.05 + sin(x * 0.09 + y * 1.3) * 0.12, x, y))
	rect(13, 132, 198, 1, Color("f0cc9a"))
	for e in [[20, 27, 184, 1], [20, 126, 184, 1], [20, 27, 1, 100], [203, 27, 1, 100]]:   # the juice groove
		rect(e[0], e[1], e[2], e[3], P.wood)
		rect(e[0] + (1 if e[2] == 1 else 0), e[1] + (1 if e[3] == 1 else 0), e[2], e[3], Color("e8bd88"))
	for i in 16:   # old knife marks
		var x := 34 + (i * 37) % 140
		var y := 40 + (i * 23) % 70
		line(x, y, x + 12 + i % 9, y + 6 + i % 4, Color(P.wood, 0.35))
	store_base()


const HEAP := [Vector2(-9, 0), Vector2(5, -1), Vector2(-18, 7), Vector2(-4, 8), Vector2(10, 8), Vector2(19, 6), Vector2(1, 2)]


## `C`: PrepGame.chop.
func draw(dt: float, C: Dictionary, live: bool) -> void:
	if not ensure_base("chop"):
		_paint_board()
	begin()
	for i in C.did.size():   # what is done, along the front
		ell(48 + i * 60, 122, 26, 5, Color(P.ink, 0.3))
		for j in HEAP.size():
			_bit(C.did[i], Vector2(48 + i * 60, 113) + HEAP[j])
	if C.kind != "":
		var slide: float = C.slide   # in from the right as the last one is done
		var ox := int(roundf(150.0 * slide * slide))
		var go: float = clampf(1.0 - C.wait / 0.42, 0.0, 1.0) if C.wait > 0.0 else 0.0   # done: it hops over to its heap
		if GRAIN.has(C.kind):
			_grain(C, ox, go)
		elif go <= 0.0:
			_food(C, ox, live)
		if go > 0.0:
			for j in HEAP.size():
				var t := clampf(go * 1.9 - j * 0.13, 0.0, 1.0)
				var from := Vector2(CX - 40 + j * 15, CY - 12) if not GRAIN.has(C.kind) else Vector2(CX - 48 + j * 6, GY + 8)
				var at := from.lerp(Vector2(48 + C.did.size() * 60, 113) + HEAP[j], t * t * (3.0 - 2.0 * t))
				_bit(C.kind, at - Vector2(0, sin(t * PI) * 20.0))
	stars(12, 4, C.get("stars", 0), 3)
	draw_fx(dt)


func _bit(k: String, at: Vector2) -> void:
	var f: Dictionary = CozyStir.FOOD[k]
	var rows: Array = f.rows
	sprite(int(at.x) - (rows[0] as String).length() / 2, int(at.y) + 4 - rows.size() / 2, rows, f)


## A point of the solid world on the pad.
static func _on(x: float, y: float, z: float) -> Vector2:
	return Vector2(x + z * DX, CY + z * DY - y)


func _food(C: Dictionary, ox: int, live: bool) -> void:
	var k: String = C.kind
	var L: float = LOOK[k][0]
	var st := _strip(k)
	var early = C.get("hit") if C.down < TOUCH else null   # not cut till the edge is on it
	var cuts: Array = C.cuts.filter(func(c): return c.done and c != early)
	cuts.sort_custom(func(a, b): return a.x < b.x)
	var total := 0.0
	for c in cuts:
		total += c.gap
	var hit = C.get("hit")   # the cut the blade is in
	var parts := []
	var from := -L
	var at := -total * 0.5
	for j in cuts.size() + 1:
		var to: float = cuts[j].x if j < cuts.size() else L + 1.0
		var hop := 0.0
		if j > 0:   # the slice hops as it falls away
			hop = sin(clampf((cuts[j - 1].gap - 2.5) / (GAP - 3.0), 0.0, 1.0) * PI) * 3.0
		parts.append([from, to, CX + ox + int(roundf(at)), int(hop), hit != null and to <= hit.x + 0.01])
		if j < cuts.size():
			at += cuts[j].gap
		from = to
	for q in parts:   # the shade each throws on the board
		for i in range(maxi(0, int(q[0] + L)), mini(st.a.size(), int(q[1] + L)), 2):
			var a: float = st.a[i]
			var foot := _on(q[2] + i - L, 0.0, a * 0.55)
			var back := _on(q[2] + i - L, 0.0, -a * 0.2)
			line(back.x + 3, back.y + 2, foot.x + 5, foot.y + 2, Color(P.ink, 0.22), 2)
	var ready: bool = live and C.slide < 0.05
	var kx: float = C.x
	if hit != null and C.down < LIFT:
		kx = CX + hit.x + _shift(cuts, hit.x, total) + hit.gap * 0.5
	if ready:   # and the knife's, where it will land
		var s0 := _on(kx, 0, -32)
		var s1 := _on(kx, 0, 66)
		line(s0.x + 2, s0.y, s1.x + 2, s1.y, Color(P.ink, 0.30), 3)
	_near = []
	for j in range(parts.size() - 1, -1, -1):   # the left ones stand in front
		var q: Array = parts[j]
		var im := _piece(k, q[0], q[1])
		var corner := Vector2i(q[2] - SW / 2, CY - (SH - 18) - q[3])
		img.blend_rect(im, Rect2i(0, 0, SW, SH), corner)
		if q[4]:
			_near.append([im, corner])
	if C.slide < 0.05:
		for c in C.cuts:   # where to cut: a dashed line over it, a gold arrow at its foot
			if not c.done or c == early:
				var x: float = CX + c.x + _shift(cuts, c.x, total)
				_band(st, c.x, x, Color(P.white, 0.9), true)
				var foot := _on(x, 0.0, st.a[int(c.x + L)] + 9.0)
				for r in 5:
					rect(int(foot.x) - r - 1, int(foot.y) + r - 1, r * 2 + 3, 2, P.ink)
				for r in 4:
					rect(int(foot.x) - r, int(foot.y) + r, r * 2 + 1, 1, P.gold if r < 3 else P.caramel)
	if ready:
		if hit == null:   # the blade's shadow over the skin
			for q in parts:
				var local: float = kx - q[2]
				if local > q[0] and local < q[1] and absf(local) < L - 1.0:
					_band(st, local, kx, Color(P.ink, 0.55), false)
		_knife(C, kx, _height(k))


## The round of its skin at `x` along it, as far as it can be seen.
func _band(st: Dictionary, x: float, at: float, c: Color, dashed: bool) -> void:
	var i := clampi(int(x + (st.a.size() - 1) * 0.5), 0, st.a.size() - 1)
	var a: float = st.a[i]
	var b: float = st.b[i]
	var last := Vector2i(-1, -1)
	var n := 0
	for j in 90:
		var t := -0.5 + j / 89.0 * 3.4
		var w := Vector2(cos(t), sin(t))
		if w.x / a + w.y / b * DY < 0.0:
			continue
		var q := Vector2i(_on(at, b + b * w.y, a * w.x))
		if q == last:
			continue
		last = q
		n += 1
		if not dashed or n % 5 < 3:
			px(q.x, q.y, c)
			if dashed:
				px(q.x + 1, q.y, Color(P.ink, 0.35))


static func _height(k: String) -> float:
	return LOOK[k][1] * (1.24 if k == "fish" else 2.0)


## How far what is at `x` has moved, for the gaps opened so far.
func _shift(cuts: Array, x: float, total: float) -> float:
	var at := -total * 0.5
	for c in cuts:
		if c.x < x:
			at += c.gap
	return at


## [the edge's height over the board, how much the heel is up] so long after the click, over something `top` high.
static func swing(t: float, top: float, stop: float) -> Array:
	var rest := top + 9.0
	if t < TOUCH:
		var f := t / TOUCH
		return [lerpf(rest, top, f * f), lerpf(0.10, 0.26, f)]
	if t < THROUGH:   # the tip bites first, then it rocks through
		var f := (t - TOUCH) / (THROUGH - TOUCH)
		return [lerpf(top, stop, f * f * (3.0 - 2.0 * f)), lerpf(0.26, 0.0, f)]
	if t < LIFT:
		return [stop, 0.0]
	var g := clampf((t - LIFT) / (UP - LIFT), 0.0, 1.0)
	g = 1.0 - pow(1.0 - g, 3.0)
	return [lerpf(stop, rest, g), 0.10 * g]


## The cook's knife, its edge down, the tip away from you: a deep blade ground bright along the edge, a steel bolster, a riveted walnut
## handle. What stands in front of it hides it as it goes through.
func _knife(C: Dictionary, x: float, top: float) -> void:
	var sw := swing(C.down, top, C.get("stop", 0.0))
	if C.down < THROUGH:   # a smear behind the fall
		for g in 3:
			_blade(x, sw[0] + 5.0 + g * 5.0, sw[1], 0.20 - g * 0.05)
	_blade(x, sw[0], sw[1], 1.0)


func _blade(x: float, e: float, tilt: float, alpha: float) -> void:
	for sx in range(int(x - 30), int(x + 70)):
		var z := (sx - x) / DX
		if z < -36.0 or z > 84.0:
			continue
		var base := CY + z * DY - e - (z + 32.0) * tilt
		if z < 38.0:
			var lo := 9.0 * pow(maxf(0.0, 1.0 - (z + 36.0) / 26.0), 2.0)   # the belly, up to the tip
			var hi := 24.0 - 13.0 * pow(maxf(0.0, 1.0 - (z + 36.0) / 44.0), 1.7)
			var n := int(roundf(hi - lo))
			for j in n + 1:
				var q := j + lo
				var c: Color
				if j == 0 or j == n or z > 36.6 or z < -35.0:
					c = P.ink
				elif j == 1:
					c = P.white   # the edge itself
				elif j == n - 1:
					c = STEEL[4]   # light along the spine
				else:
					var s := 0.90 if j < 7 else 0.42 + q * 0.008   # the ground bevel, then the flat
					var g := posmod(int(z + q * 0.7), 34)
					if j >= 7 and (g < 6 or g == 8):
						s += 0.34   # the window's light lying across it
					c = tone(STEEL, s, sx, int(base - q))
				_steel(sx, int(roundf(base - q)), c, alpha)
			continue
		if alpha < 1.0:
			continue
		var f := (z - 38.0) / 46.0
		if f < 0.11:   # the bolster
			for j in 12:
				_steel(sx, int(roundf(base - 13 - j)), P.ink if j == 0 or j == 11 else tone([P.iron, P.iron2, P.iron3, P.iron4, P.white], 0.35 + j * 0.055, sx, j), 1.0)
			continue
		var hw := 5.6 - sin(f * PI) * 1.1 + smoothstep(0.7, 0.95, f) * 1.4   # the handle, waisted, a rounded butt
		if f > 0.94:
			hw *= 0.7
		var mid := 19.0 - smoothstep(0.6, 1.0, f) * 2.5
		for j in range(int(mid - hw) - 1, int(mid + hw) + 2):
			var u := (j + 0.5 - mid) / hw
			var at := int(roundf(base - j))
			if absf(u) > 1.0 or f > 0.98:
				_steel(sx, at, P.ink, 1.0)
			else:
				_steel(sx, at, tone([P.ink, P.bark, P.wood, P.wood2, P.wood3], 0.50 + u * 0.32 + sin(z * 0.6 + j * 1.9) * 0.07, sx, at), 1.0)
	if alpha < 1.0:
		return
	for z in [50, 61, 72]:   # brass rivets
		var q := Vector2(x + z * DX, CY + z * DY - e - (z + 32.0) * tilt - 19.0)
		ell(q.x + 0.5, q.y + 0.5, 1.9, 1.9, P.ink)
		px(int(q.x), int(q.y), P.gold)
		px(int(q.x) + 1, int(q.y), P.caramel)
		px(int(q.x), int(q.y) + 1, P.caramel)


func _steel(x: int, y: int, c: Color, alpha: float) -> void:
	for q in _near:
		var at := Vector2i(x, y) - (q[1] as Vector2i)
		if at.x >= 0 and at.y >= 0 and at.x < SW and at.y < SH and (q[0] as Image).get_pixelv(at).a > 0.0:
			return
	px(x, y, c if alpha >= 1.0 else Color(c, alpha))


func _grain(C: Dictionary, ox: int, go: float) -> void:
	var g: Array = GRAIN[C.kind]
	var k := sin(minf(C.down, 0.32) / 0.32 * PI)   # the sack tips over the heap with every shake
	var full: float = C.shaken
	if full > 0.0 and go <= 0.0:   # the heap: a mound of grain, lit from the top left, stray ones round its foot
		var rx := 20.0 + full * 22.0
		var ry := 8.0 + full * 9.0
		var hx := CX - 22.0 + ox
		var hy := GY + 8.0
		ell(hx + 4, hy + ry * 0.55, rx + 2, ry * 0.7, Color(P.ink, 0.32))
		ell(hx, hy, rx * 0.95, ry * 0.92, (g[0] as Color).darkened(0.35))
		var n := int(rx * ry * 0.30)
		for i in n:   # every grain its own, the far ones first so the near ones lie on top
			var v := (i + 0.5) / n * 2.0 - 1.0
			var h1 := fposmod(sin(i * 12.9898) * 43758.5453, 1.0) * 2.0 - 1.0
			var h2 := fposmod(sin(i * 78.233) * 24634.6345, 1.0)
			var x := int(hx + h1 * rx * sqrt(maxf(0.0, 1.0 - v * v)))
			var y := int(hy + v * ry - (1.0 - h1 * h1) * ry * 0.20)
			var lit := 0.62 - v * 0.22 - h1 * 0.26 + (h2 - 0.5) * 0.30
			var body := tone([g[0], (g[1] as Color).darkened(0.14), g[1], g[2]], lit, x, y)
			if h2 < 0.5:   # lying flat, or on a slant
				rect(x - 1, y + 1, 5, 2, (g[0] as Color).darkened(0.25))
				rect(x, y, 4, 2, body)
				px(x + 1, y, body.lightened(0.35))
			else:
				var way := 1 if h2 < 0.75 else -1
				for q in 3:
					rect(x + q, y + 1 + q * way, 2, 2, (g[0] as Color).darkened(0.25))
				for q in 3:
					rect(x + q, y + q * way, 2, 1, body)
				px(x + 1, y + way, body.lightened(0.35))
		for i in 12:
			var a := i * 2.4
			var x := int(hx + cos(a) * (rx + 4 + i % 4 * 2))
			var y := int(hy + sin(a) * (ry + 3 + i % 3))
			rect(x - 1, y + 1, 5, 2, P.wood)
			rect(x, y, 3, 2, g[1])
			px(x, y, g[2])
	var c := Vector2(CX + 56 - k * 13 + ox + go * go * 140.0, GY - 22 + k * 7)
	var cloth := [P.wood, Color("a07a50"), Color("c9a071"), Color("dcbc8c"), Color("f0dab0")]
	ell(c.x + 9, c.y + 20, 34, 18, Color(P.ink, 0.3))
	for l in [[14.0, 5.0, 22.0, 20.0], [0.0, 0.0, 27.0, 23.0]]:   # two bulges of a soft, half-full sack
		ell(c.x + l[0], c.y + l[1], l[2] + 1.2, l[3] + 1.2, P.ink)
	for l in [[14.0, 5.0, 22.0, 20.0], [0.0, 0.0, 27.0, 23.0]]:
		dome(c.x + l[0], c.y + l[1], l[2], l[3], cloth)
	for i in 5:   # folds running from the neck
		var a := -0.55 + i * 0.27
		line(c.x - 21, c.y + 4 + i - 2, c.x - 21 + cos(a) * 17, c.y + 4 + sin(a) * 19, Color(P.wood, 0.55))
		line(c.x - 21, c.y + 5 + i - 2, c.x - 21 + cos(a) * 17, c.y + 5 + sin(a) * 19, Color(P.cream, 0.30))
	for y in range(-20, 24):   # the weave
		for x in range(-24, 34):
			if (x + y) % 6 == 0 and (x - y) % 4 == 0 and img.get_pixel(clampi(int(c.x) + x, 0, W - 1), clampi(int(c.y) + y, 0, H - 1)) != P.ink:
				px(int(c.x) + x, int(c.y) + y, Color(P.wood, 0.22))
	rect(int(c.x) - 2, int(c.y) - 9, 24, 19, P.bark)   # a sewn-on patch with an ear of grain
	rect(int(c.x) - 1, int(c.y) - 8, 22, 17, P.cream)
	rect(int(c.x) - 1, int(c.y) + 7, 22, 2, P.butter)
	for i in 6:
		rect(int(c.x) - 1 + i * 4, int(c.y) - 8, 2, 1, P.red)
		rect(int(c.x) - 1 + i * 4, int(c.y) + 8, 2, 1, P.red)
	line(c.x + 10, c.y + 6, c.x + 10, c.y - 5, P.caramel)
	for i in 4:
		rect(int(c.x) + 7, int(c.y) - 5 + i * 2, 3, 2, P.wood2 if i % 2 else P.caramel)
		rect(int(c.x) + 11, int(c.y) - 5 + i * 2, 3, 2, P.caramel if i % 2 else P.wood2)
	ell(c.x - 27, c.y + 6, 11, 14, P.ink)   # its rolled neck, open toward the heap
	dome(c.x - 27, c.y + 6, 10, 13, cloth, 0.12)
	ell(c.x - 30, c.y + 7, 6.5, 9.5, P.ink)
	ell(c.x - 30, c.y + 7, 5.5, 8.5, (g[0] as Color).darkened(0.35))
	ell(c.x - 30, c.y + 9, 5.0, 6.0, g[1])
	for i in 6:
		rect(int(c.x) - 33 + (i * 3) % 7, int(c.y) + 6 + i, 3, 1, g[2] if i % 2 else g[0])


## A handful runs out of the sack.
func spill(kind: String) -> void:
	for i in 26:
		emit(CX + 7 + randf_range(-3, 3), GY - 8 + randf_range(-5, 5), randf_range(-55, -4), randf_range(-20, 25), GRAIN[kind][1 + i % 2], randf_range(0.35, 0.6), 260.0, 2, GY + randf_range(12, 26))


## The knife is through: crumbs of it hop off the edge, a drop or two of juice, a knock through the pad.
func chips(x: float, kind: String) -> void:
	for i in 12:
		var side := -1.0 if i % 2 else 1.0
		emit(x + side * randf_range(1, 5), CY - randf_range(2, 16), side * randf_range(18, 62), randf_range(-95, -35),
			LOOK[kind][3] if i % 3 else LOOK[kind][2][3], randf_range(0.45, 0.7), 330.0, 2 if i % 4 == 0 else 1, CY + randf_range(2, 14))
	bump = 3.0
