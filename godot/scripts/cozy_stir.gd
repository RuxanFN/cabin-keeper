class_name CozyStir
extends CozyPad
## The stir pad, repainted (art revamp pilot): the soup pot from above on the plank board. A cast-iron pot with ears and a lit
## rim, the soup shaded deep under the rim and bright in the middle, carrots, potatoes and herb leaves riding the swirl and
## bobbing, bubbles that pop, steam curling up, a wooden ladle that follows your circle and throws its shadow on the soup, a
## brass gauge with a heart needle, and the star row. Same game state and numbers as PadArt.draw_stir (stir_game.gd owns it).

const CX := 100.0   ## the pot (1.0's 50, 44 doubled, a touch lower for the ears)
const CY := 90.0
const RX := 80.0
const RY := 58.0
const SRX := 68.0   ## the soup
const SRY := 47.0
const GX := 199     ## the gauge
const GY := 16
const GH := 128
const BRASS := [Color("4a3020"), Color("8a6232"), Color("c9984f"), Color("f6d98f")]
const RICH := 8           ## good circles until the broth is as rich as it gets
const DEFAULT_INGS := ["potato", "carrot", "onion"]
const RIBBONS := {"honey": Color("f2b33d"), "milk": Color("fff9ee"), "cream": Color("fff1d6")}   ## stirred in, not floating
## Each ingredient as it floats in the broth, seen from above (o its outline, a lit, b mid, c shade, d and e details).
## A chunk of root vegetable: rounded, cut flesh lit on top, the peel (d) down its right side with an eye or two.
const CHUNK := ["....oooooo....", "..ooaaaaaboo..", ".oaaaaabbbbbo.", "oaaaabbbbbbbco", "oaabbbbbdbbbco", "obbbbbbbbbbcdo",
	"obbbdbbbbbccdo", ".obbbbbbbccddo", "..occcccccddo.", "...ooooooooo.."]
const FOOD := {
	"potato": {"rows": CHUNK, "o": Color("6a4a26"), "a": Color("fff4d0"), "b": Color("f2d99a"), "c": Color("d1ae68"), "d": Color("9a6a34")},
	"turnip": {"rows": ["....oooooo....", "..ooaaaaaboo..", ".oaaaaabbbbbo.", "oaaaabbbbbbbco", "oaabbbbbbbbbco", "obbbbbbbbbbcdo", "obbbbbbbbbccdo", ".obbbbbbbccddo", "..occcccccbdo.", "...ooooooooo.."],
		"o": Color("5a2f4c"), "a": Color("fffaf2"), "b": Color("efe8ee"), "c": Color("c9b4c4"), "d": Color("b06aa0")},
	## a carrot coin: the orange rim, a pale ring, the lighter core with its heart, its cut side showing below
	"carrot": {"rows": ["....ooooo....", "..oobbbbboo..", ".obbbaaabbbo.", ".obaadddaabo.", "obbadddddabbo", "obbaddeddabbo",
		"obbadddddabbo", ".obaadddaabo.", ".ocbbaaabbco.", ".occbbbbbcco.", "..oocccccoo..", "....ooooo...."],
		"o": Color("8a3418"), "a": Color("ff9a48"), "b": Color("f07a2e"), "c": Color("b8481a"), "d": Color("ffb866"), "e": Color("ffd9a0")},
	## a curved piece of onion ring: cream layers with a lilac line between them
	"onion": {"rows": [".....oooooo.....", "...ooaaaaaaoo...", "..oaabbbbbbaao..", ".oabccooooccbao.", "oabco......ocbao", "oabo........obao",
		"obo..........obo", ".o............o."], "o": Color("8e7a92"), "a": Color("fffdf4"), "b": Color("efe4d4"), "c": Color("d4b8e2")},
	"mushroom": {"rows": ["....ooooo....", "..ooaaaaaoo..", ".oaaaeaaaaao.", ".oaaeaaaaaao.", "oaaaaaaaaaaao", "obbbbbbbbbbbo",
		"obcbcbcbcbcbo", ".oooobbbcooo.", "....obbbo....", "....obbco....", "....obbco....", ".....ooo....."],
		"o": Color("4a2e20"), "a": Color("a8744a"), "b": Color("f4e8d0"), "c": Color("d4c0a0"), "e": Color("d6a576")},
	"fish": {"rows": ["...ooooo....", "..oaaaaado..", ".oaaddaaaao.", "oaaaaaddaabo", "obaaaaaaabbo", "obbdbbbbbbo.",
		".obbbbbbco..", "..oooooo...."], "o": Color("a07a66"), "a": Color("fffaf2"), "b": Color("f4e6d4"), "c": Color("f4b3a8"), "d": Color("e6d2c0")},
	"corn": {"rows": [".oo..oo.....", "oabooabo....", "obcoobco....", ".oo..oo.oo..", "..oo...oabo.", ".oabo..obco.",
		".obco...oo..", "..oo........"], "o": Color("9a6a14"), "a": Color("fff2a8"), "b": Color("ffd23c"), "c": Color("e0a020")},
	"barley": {"rows": [".ooo.......", "oabdo..ooo.", "obbbo.oabdo", ".ooo..obbbo", "...ooo.ooo.", "..oabdo....", "..obbbo....",
		"...ooo....."], "o": Color("94764a"), "a": Color("fff6e0"), "b": Color("e8d6a8"), "d": Color("c4a874")},
	"oats": {"rows": ["..oooo......", ".oaaabo.....", "oaabbbbo....", ".obbbbo.ooo.", "..oooo.oaabo", "......obbbbo",
		".......oooo."], "o": Color("9a7c50"), "a": Color("fbf2da"), "b": Color("e4cf9e")},
}


var rich := 0             ## good circles so far (0..RICH): a deeper, glossier broth with more golden eyes of fat on it
var _rich_was := -1
var _gloss := 0.0         ## the shine that runs over the broth as it thickens, 1 fading to 0
var _gold_t := 9.0        ## seconds since the golden swirl began
var _ang: Array = []      ## each piece's angle round the pot, easing after the stir (inner ones keep up, outer ones lag)
var _bph: Array = []      ## each bubble's phase last frame, to catch the pop
var _wake: Array = []     ## ripples the spoon leaves: {x, y, t}
var _wake_t := 0.0
var _nw := 0.0            ## the needle, on a spring
var _nv := 0.0
var _last := Vector2.ZERO ## the spoon last frame


func _soup_ramp(col: Color) -> Array:
	var k := rich / float(RICH)
	var c := Color.from_hsv(col.h, minf(1.0, col.s * (1.0 + 0.22 * k)), col.v * (1.0 - 0.1 * k))   # cooked down: deeper, not darker all over
	return [c.darkened(0.55), c.darkened(0.32), c.darkened(0.12), c, c.lightened(0.12).lerp(P.butter, 0.3 * k)]


## Five perfect circles in a row: gold ribbons spiral in from the rim and the broth glitters (`_draw_gold`).
func golden() -> void:
	_gold_t = 0.0


func _paint_base(col: Color, gauge := true) -> void:
	paint_card()
	ell(CX + 4, CY + 8, RX + 6, RY + 4, Color(P.ink, 0.45))   # the pot's shadow on the board
	ell(CX + 2, CY + 5, RX + 3, RY + 2, Color(P.ink, 0.35))
	for sx in [-1, 1]:   # the ears
		var ex: float = CX + sx * (RX + 5)
		ell(ex, CY + 1, 11, 8, P.ink)
		dome(ex, CY, 9.5, 6.5, [P.soot, P.iron, P.iron2, P.iron3])
		ell(ex - sx * 1, CY + 1, 5, 3, P.ink)
	ell(CX, CY, RX + 1.5, RY + 1.5, P.ink)
	var iron := [P.ink, P.soot, P.iron, P.iron2, P.iron3, P.iron4]
	for y in range(int(CY - RY - 1), int(CY + RY + 1)):   # the rim: a rounded band, lit along the top left, dark at the bottom right
		for x in range(int(CX - RX - 1), int(CX + RX + 1)):
			var nx := (x + 0.5 - CX) / RX
			var ny := (y + 0.5 - CY + 1) / RY
			var ro := sqrt(nx * nx + ny * ny)
			var ri := Vector2((x + 0.5 - CX) / (SRX + 5), (y + 0.5 - CY - 1) / (SRY + 4)).length()
			if ro > 1.0 or ri <= 1.0:
				continue
			var across := clampf((1.0 - ro) / (1.0 - (SRX + 5) / RX), 0.0, 1.0)   # 0 at the outer edge, 1 at the lip
			var facing := (-nx * 0.62 - ny * 0.78) / maxf(ro, 0.01)              # toward the light
			var s := 0.42 + sin(across * PI) * 0.22 + facing * 0.3 * sin(across * PI * 0.9 + 0.2)
			px(x, y, tone(iron, s, x, y))
	for i in 46:   # the shine along the lip, broken like hammered iron
		var a := -2.85 + i * 0.03
		if i % 9 != 4:
			px(int(CX + cos(a) * (RX - 5)), int(CY - 1 + sin(a) * (RY - 4)), P.white if i % 4 == 0 else P.iron4)
	ell(CX, CY + 1, SRX + 5, SRY + 4, P.ink)   # the inner wall, in shadow
	ring(CX, CY + 1, SRX + 4, SRY + 3, 3, P.soot)
	_paint_soup(col)
	if gauge:
		_paint_gauge()
	store_base()


func _paint_soup(col: Color) -> void:
	var ramp := _soup_ramp(col)
	var cy := CY + 2
	for y in range(int(cy - SRY), int(cy + SRY) + 1):   # the soup: deep under the rim, a warm pool of light to the lower right
		for x in range(int(CX - SRX), int(CX + SRX) + 1):
			var nx := (x + 0.5 - CX) / SRX
			var ny := (y + 0.5 - cy) / SRY
			var r2 := nx * nx + ny * ny
			if r2 > 1.0:
				continue
			var sh := Vector2((x + 0.5 - CX - 7) / SRX, (y + 0.5 - cy - 6) / SRY).length_squared()   # the rim's shadow
			var s := 0.78 - smoothstep(0.55, 1.0, r2) * 0.45
			if sh > 1.0:
				s -= 0.38
			s += (nx * 0.12 + ny * 0.1)
			px(x, y, tone(ramp, s, x, y))
	var k := rich / float(RICH)
	for i in 26:   # the window's reflection on the broth: two soft curved glints, top left, wider and brighter on a rich broth
		var a := -2.55 + i * 0.045
		px(int(CX + cos(a) * SRX * 0.8), int(cy + sin(a) * SRY * 0.78), Color(P.cream, 0.55 + 0.4 * k))
		if rich >= 3 and i > 2 and i < 23:
			px(int(CX + cos(a) * SRX * 0.8), int(cy + sin(a) * SRY * 0.78) + 1, Color(P.cream, 0.6 * k))
		if i > 6 and i < 20:
			px(int(CX + cos(a) * SRX * 0.7), int(cy + sin(a) * SRY * 0.68), Color(P.white, 0.35 + 0.4 * k))


func _paint_gauge() -> void:
	rect(GX - 3, GY - 5, 21, GH + 10, P.ink)   # the gauge: a brass tube with rivets, ticks and a glass front
	for y in range(GY - 4, GY + GH + 4):
		for x in range(GX - 2, GX + 17):
			var u := (x - (GX - 2)) / 18.0
			px(x, y, tone(BRASS, 0.9 - absf(u - 0.3) * 1.5, x, y))
	rect(GX + 2, GY, 11, GH, P.ink)
	rect(GX + 3, GY + 1, 9, GH - 2, P.plum)
	rect(GX + 3, GY + 1, 1, GH - 2, P.plum2)   # the glass catching the light
	for k in 9:
		rect(GX - 1, GY + 4 + k * 15, 2, 1, BRASS[0])
	for y in [GY - 2, GY + GH + 1]:
		for x in [GX + 1, GX + 13]:
			rect(x - 1, y - 1, 3, 3, P.ink)
			px(x, y, BRASS[3])


func _food(kind: String, x: int, y: int, col: Color) -> void:
	var f: Dictionary = FOOD[kind]
	var rows: Array = f.rows
	var w: int = (rows[0] as String).length()
	ell(x + 2, y + rows.size() * 0.5, w * 0.5, 2.5, Color(col.darkened(0.5), 0.45))   # its shadow in the broth
	sprite(x - w / 2, y - rows.size() / 2, rows, f)


## A carved wooden stirring spoon: an oval bowl in the soup (the tip wet and darker, a little broth in it), a slim neck, and a
## handle that widens toward the end, out over the rim, with a hanging hole. Shaded across its round as one wood piece.
func _spoon(b: Vector2, e: Vector2, col: Color, t: float) -> void:
	var d := (e - b).normalized()
	var nrm := Vector2(-d.y, d.x)
	var lit := -nrm.dot(Vector2(-0.6, -0.8))   # which side of the handle faces the light
	var wood := [P.bark, P.wood, P.wood2, P.wood3, Color("e2b07a")]
	var length := (e - b).length()
	for pass_ in 2:   # outline first, then the wood
		var k := 0.0
		while k <= length:
			var hw := 1.4 if k < 16.0 else lerpf(1.8, 3.2, (k - 16.0) / (length - 16.0))
			if k > length - 6.0:   # a rounded end
				hw *= sqrt(maxf(0.0, 1.0 - pow((k - (length - 6.0)) / 6.0, 2.0))) * 0.4 + 0.6
			if pass_ == 0:   # the outline: one filled square per step, quick
				var c := b + d * k
				var o := int(ceilf(hw + 1.0))
				rect(int(c.x) - o + 1, int(c.y) - o + 1, o * 2 - 1, o * 2 - 1, P.ink)
				k += 1.0
				continue
			var v := -hw
			while v <= hw:
				var at := b + d * k + nrm * v
				var sh := 0.55 + (v / hw) * lit * 0.4 - (0.2 if k < 22.0 else 0.0)   # the dipped end is wet and darker
				sh += sin(k * 0.9 + v * 2.0) * 0.06   # grain
				px(int(at.x), int(at.y), tone(wood, sh, int(at.x), int(at.y)))
				v += 0.7   # under 1/sqrt(2): no holes on a diagonal
			k += 0.7
	var hole := b + d * (length - 7.0)   # the hanging hole
	ell(hole.x, hole.y, 1.2, 1.2, P.ink)
	for y in range(int(b.y) - 12, int(b.y) + 13):   # the bowl: an oval scoop, hollow, so lit on its far inside edge
		for x in range(int(b.x) - 12, int(b.x) + 13):
			var r := Vector2(x + 0.5, y + 0.5) - b
			var u := r.dot(d) / 9.0
			var w := r.dot(nrm) / 6.5
			var e2 := u * u + w * w
			if e2 > 1.45:
				continue
			if e2 > 1.0:
				px(x, y, P.ink)
				continue
			var dirv := (d * u + nrm * w)
			var sh := 0.38 + dirv.dot(Vector2(0.6, 0.8)) * 0.3 * e2   # concave: the lower right inside catches the light
			if e2 > 0.72:
				sh = 0.62 + dirv.dot(Vector2(-0.6, -0.8)) * 0.3   # the lip, lit along the top left
			px(x, y, tone(wood, sh - 0.12, x, y))
			if e2 < 0.32:
				px(x, y, Color(col.darkened(0.1), 0.85))   # a little broth in the bowl
	var gl := b - d * 3.0 - nrm * 2.0   # a wet glint
	px(int(gl.x), int(gl.y), P.white)
	px(int(gl.x) + 1, int(gl.y), Color(P.white, 0.6))


## Golden eyes of fat riding the swirl: none on a thin broth, a dozen on a rich one, each lit at its top left.
func _eyes(sw: float, t: float) -> void:
	for i in int(roundf(rich * 1.5)):
		var a := sw * (0.8 + (i % 3) * 0.15) + i * 2.4
		var rr := 13.0 + fposmod(i * 9.7, 29.0)
		var x := CX + cos(a) * rr * 1.45
		var y := CY + 2 + sin(a) * rr
		var r := 1.6 + (i % 3) * 0.7 + sin(t * 1.7 + i) * 0.2
		ell(x, y, r + 0.8, r * 0.75 + 0.6, Color(P.caramel, 0.55))
		ell(x, y, r, r * 0.75, Color(P.butter, 0.75))
		px(int(x - r * 0.4), int(y - r * 0.4), P.white)


## The golden swirl, 2.6 s: three ribbons wind in from the rim, thinning to their tails, twinkles flung off them.
func _draw_gold(dt: float, sw: float) -> void:
	_gold_t += dt
	if _gold_t >= 2.6:
		return
	var grow := ease(minf(1.0, _gold_t / 0.7), 0.4)
	var a0 := minf(1.0, (2.6 - _gold_t) / 0.7)
	for arm in 3:
		var n := int(100 * grow)
		for m in n:
			var f := m / 100.0   # 0 at the rim, 1 in the middle
			var ang := sw * 1.2 + _gold_t * 3.0 + arm * TAU / 3.0 + f * 4.2
			var rr := lerpf(43.0, 5.0, f)
			var x := int(CX + cos(ang) * rr * 1.45)
			var y := int(CY + 2 + sin(ang) * rr)
			var w := 3 if f > 0.12 and f < 0.75 else 2
			rect(x, y + 1, w + 1, w, Color(P.caramel, 0.5 * a0))
			rect(x, y, w + 1, w - 1, Color(P.gold, 0.95 * a0))
			if (m + int(_gold_t * 44.0)) % 17 < 4:   # light running along it
				rect(x, y, 2, 1, Color(P.white, a0))
	if _gold_t < 1.8 and randf() < dt * 16.0:
		var a := randf() * TAU
		var r := randf_range(10, 40)
		emit(CX + cos(a) * r * 1.45, CY + sin(a) * r, randf_range(-12, 12), randf_range(-34, -14), P.gold if randf() < 0.6 else P.white, 0.8, 10.0, 1, INF, "tw")


func draw(dt: float, S: Dictionary, band: Vector2, boil: bool, col: Color, q: int, t: float, ings: Array = []) -> void:
	if not ensure_base("stir" + col.to_html()):
		_paint_base(col)
		_rich_was = rich
	elif rich != _rich_was:   # only the soup is painted again, so a good circle costs no hitch
		_gloss = 1.0 if rich > _rich_was else 0.0
		_rich_was = rich
		img.copy_from(base)
		_paint_soup(col)
		store_base()
	begin()
	splash = col   # a hit in the pot splashes the broth
	var sw: float = -S.spin if not S.is_empty() else t * 0.5
	var lite := Color(col.lightened(0.45), 0.6)
	for i in 3:   # the swirl: short bright streaks going round
		for k in 9:
			var ang := sw * (1.4 - i * 0.3) + i * 2.1 + k * 0.16
			var rr := 12.0 + i * 15.0 + k * 0.6
			var x := CX + cos(ang) * rr * 1.45
			var y := CY + 2 + sin(ang) * rr
			px(int(x), int(y), lite)
			if k % 3 != 2:
				px(int(x) + 1, int(y), Color(lite, 0.35))
	_eyes(sw, t)
	_draw_gold(dt, sw)
	if _gloss > 0.0:   # it thickened: a band of shine sweeps across the broth
		_gloss = maxf(0.0, _gloss - dt * 1.8)
		var bx := CX + lerpf(SRX, -SRX, _gloss)
		for y in range(int(CY - SRY + 4), int(CY + SRY)):
			var hw := SRX * 0.95 * sqrt(maxf(0.0, 1.0 - pow((y - CY - 2) / (SRY * 0.95), 2.0)))
			var x := bx - (y - CY) * 0.4
			if absf(x - CX) < hw - 5:
				rect(int(x), y, 5, 1, Color(P.white, 0.3 * sin(_gloss * PI)))
	var nr := 0
	var solid := []   # what's in the pot (n.potIngs): the pieces float, honey and milk swirl in as ribbons
	for k in (ings if not ings.is_empty() else DEFAULT_INGS):
		if FOOD.has(k):
			solid.append(k)
		elif RIBBONS.has(k):
			nr += 1
			for j in 2:
				for m in 22:
					var ang := sw * 1.1 + j * PI + m * 0.09 + nr * 1.6
					var rr := 18.0 + j * 10.0 + m * 0.5
					var c: Color = RIBBONS[k]
					var rx := int(CX + cos(ang) * rr * 1.45)
					var ry := int(CY + 2 + sin(ang) * rr)
					rect(rx, ry + 1, 3, 2, Color(c.darkened(0.25), 0.5))
					rect(rx, ry, 3, 2 if m < 18 else 1, Color(c, 0.95 - m * 0.03))
	if solid.is_empty():
		solid = ["oats"]
	var speed: float = float(S.w) if not S.is_empty() else 0.0
	if _ang.size() != 8:
		_ang.resize(8)
		for i in 8:
			_ang[i] = sw * (1.2 - ((i + i / 3) % 3) * 0.25) + i * 0.8
	for i in 8:   # the pieces ride the swirl, lagging behind it, flung a little outward by a fast stir, bobbing
		var rk := (i + i / 3) % 3   # which ring it rides, mixed so each kind turns up near and far
		var want := sw * (1.2 - rk * 0.25) + i * 0.8
		_ang[i] = lerp_angle(_ang[i], want, 1.0 - exp(-dt * (7.0 - rk * 2.2)))
		var rr := 12.0 + rk * 14.0 + minf(speed, 2.5) * 2.2
		var bob := sin(t * 2.2 + i * 1.3) + sin(t * 5.1 + i) * 0.4 * minf(speed, 1.0)
		_food(solid[i % solid.size()], int(CX + cos(_ang[i]) * rr * 1.45), int(CY + 2 + sin(_ang[i]) * rr + bob * 0.9), col)
	if _bph.size() != 7:
		_bph.resize(7)
		_bph.fill(0.0)
	for i in (7 if boil else 3):   # bubbles: grow, wobble, then pop with a splash of droplets
		var ph := fposmod(t * (1.6 if boil else 0.7) + i * 0.37, 1.0)
		var a := i * 2.4 + floorf(t * 0.7 + i * 0.37) * 1.7
		var bx := CX + cos(a) * 34
		var by := CY + 2 + sin(a) * 21
		if _bph[i] < 0.8 and ph >= 0.8:
			for d in 4:
				emit(bx, by - 2, randf_range(-26, 26), randf_range(-46, -22), col.lightened(0.35), 0.45, 220.0, 1, by + 2)
		_bph[i] = ph
		if ph < 0.8:
			var br := 1.0 + ph * 4.0
			var wob := sin(t * 18.0 + i) * 0.4 * ph
			ring(bx, by, br + 1 + wob, br + 1 - wob, 1.1, Color(col.lightened(0.5), 0.85))
			px(int(bx - br * 0.5), int(by - br * 0.5), P.white)
		else:
			var k := (ph - 0.8) / 0.2
			for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				px(int(bx + d.x * (3 + k * 4)), int(by + d.y * (2 + k * 3)), Color(P.white, 1.0 - k))
	var la: float = atan2(S.cy, S.cx) if not S.is_empty() else -0.7 + sin(t * 0.8) * 0.25   # the ladle follows your circle
	var lr: float = minf(1.0, Vector2(S.cx, S.cy).length() / 26.0) if not S.is_empty() else 0.55
	var lx := CX + cos(la) * lr * 52
	var ly := CY + 2 + sin(la) * lr * 34
	var here := Vector2(lx, ly)
	var mv := (here - _last).length()
	_wake_t += dt
	if mv > 0.6 and _wake_t > 0.07:   # the spoon leaves ripples behind it
		_wake_t = 0.0
		_wake.append({"x": lx, "y": ly + 2, "t": 0.0})
	if mv > 2.5 and randf() < 0.25:   # and flicks a drop now and then on a fast stir
		emit(lx, ly - 2, randf_range(-30, 30), randf_range(-60, -30), col.lightened(0.3), 0.5, 240.0, 1, ly + 4)
	_last = here
	var keep := []
	for w in _wake:
		w.t += dt
		if w.t < 0.8:
			keep.append(w)
			ripple(w.x, w.y, w.t, 9.0, col)
	_wake = keep
	if speed > 0.2:   # the broth sloshes up the far side of a fast stir
		for i in 20:
			var a := la + PI - 0.5 + i * 0.05
			px(int(CX + cos(a) * SRX * 0.93), int(CY + 2 + sin(a) * SRY * 0.9), Color(col.lightened(0.5), minf(1.0, speed / 2.0) * 0.7))
			if i % 2 == 0:
				px(int(CX + cos(a) * SRX * 0.88), int(CY + 2 + sin(a) * SRY * 0.85), Color(P.white, minf(1.0, speed / 2.0) * 0.4))
	line(lx + 3, ly + 4, 186, 12, Color(P.ink, 0.22), 5)   # its shadow on the soup and rim
	ell(lx + 3, ly + 4, 9, 6, Color(P.ink, 0.25))
	_spoon(Vector2(lx, ly), Vector2(188, 8), col, t)
	for i in 4:   # steam: soft round puffs curling up out of the pot, growing and fading
		var ph := fposmod(t * 0.2 + i * 0.25, 1.0)
		var sx0 := CX - 36 + i * 24
		for k in 3:
			var p := ph - k * 0.09
			if p <= 0.0:
				continue
			var y := CY - 14 - p * 90.0
			var x := sx0 + sin(p * 7.0 + i * 1.7 + t * 0.5) * (3.0 + p * 12.0)
			var a := sin(p * PI) * 0.34 * (1.5 if boil else 1.0)
			var r := 2.5 + p * 5.0
			ell(x, y, r, r * 0.8, Color(P.cream, a * 0.6))
			ell(x - r * 0.3, y - r * 0.3, r * 0.55, r * 0.45, Color(P.white, a * 0.5))
	var toY := func(v: float) -> float: return GY + GH - 1 - clampf(v / 3.0, 0.0, 1.0) * (GH - 2)
	var m := (band.y - band.x) * 0.22
	var y0: float = toY.call(band.y)
	var y1: float = toY.call(band.x)
	for y in range(int(y0), int(y1)):   # the good range in sage, the sweet middle in gold with a moving shimmer
		for x in range(GX + 3, GX + 12):
			var c: Color = P.moss if (x + y) % 4 == 0 else P.sage
			var g0: float = toY.call(band.y - m)
			var g1: float = toY.call(band.x + m)
			if y >= int(g0) and y < int(g1):
				c = P.gold if x > GX + 3 else P.white
				if int(y + t * 30.0) % 14 == 0:
					c = P.white
			px(x, y, c)
	var sp := spring(_nw, _nv, speed, dt)   # the needle swings to the reading and settles with a wobble
	_nw = sp[0]
	_nv = sp[1]
	if not S.is_empty():   # the needle: a little heart pointing in from the left
		var ny := int(toY.call(_nw))
		sprite(GX - 13, ny - 4, [".ooo.ooo.", "oaabobaao", "oabaaaaao", "oaaaaaaco", ".oaaaaco.", "..oaaco..", "...oco...", "....o...."], {"o": P.ink, "a": P.rose, "b": P.blush, "c": P.red})
		px(GX - 11, ny - 2, P.white)
		rect(GX + 2, ny, 11, 1, P.white)
		rect(GX + 2, ny + 1, 11, 1, P.ink)
	if boil:   # little flames under the gauge
		for i in 3:
			var fl := int(fposmod(t * 8.0 + i * 1.3, 3.0))
			var fx0 := GX + 2 + i * 5
			sprite(fx0, GY + GH + 4 - fl, [".o.", "oao", "oao", "obo", ".o."], {"o": P.red, "a": P.orange, "b": P.gold})
	jitter = 0.6 if boil else 0.0   # a boiling pot rattles
	stars(9, 8, q, 3)
	draw_fx(dt)
