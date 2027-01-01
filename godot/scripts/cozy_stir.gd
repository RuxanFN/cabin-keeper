class_name CozyStir
extends CozyPad
## The stirring gauge: a brass tube with a heart needle, right of the real pot (Christian, 2027-01-01: no more pixel pot beside the one you stir in,
## but the slider stays). Under it in this file: the pixel pot itself, which the seasoning pad (cozy_season.gd) still pinches over.
## stir_game.gd owns the state.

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
var _nw := 0.0            ## the needle, on a spring
var _nv := 0.0
var _leap := 9.0           ## seconds since a perfect turn: the gold band flashes and the heart leaps at it


func _soup_ramp(col: Color) -> Array:
	var k := rich / float(RICH)
	var c := Color.from_hsv(col.h, minf(1.0, col.s * (1.0 + 0.22 * k)), col.v * (1.0 - 0.1 * k))   # cooked down: deeper, not darker all over
	return [c.darkened(0.55), c.darkened(0.32), c.darkened(0.12), c, c.lightened(0.12).lerp(P.butter, 0.3 * k)]


func _paint_base(col: Color) -> void:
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


## How a turn went, by the needle: sparks for a good one, a shake for a bad one, and no words.
func grade(g: String) -> void:
	if g == "miss":
		_shake = 0.0
		return
	var perfect := g == "perfect"
	pivot = Vector2((GX + 7.0) / W, (GY + GH * 0.5) / H)   # the tube swells where it stands: it freezes for a blink, squashes and springs back
	_punch = 0.0
	_punch_amp = 0.24 if perfect else 0.08
	_stop_next = 0.07 if perfect else 0.03
	if perfect:
		_leap = 0.0
		for i in 7:
			var a := PI + (i - 3) * 0.42 + randf_range(-0.12, 0.12)
			var sp := randf_range(95.0, 130.0)
			emit(GX - 10, _needle(_nw), cos(a) * sp, sin(a) * sp, P.rose if i % 2 else P.gold, randf_range(0.8, 1.0), 140.0, 1, INF, "heart" if i % 2 else "star", 3.2)
	for i in (9 if perfect else 4):
		var a := PI + randf_range(-1.1, 1.1)
		emit(GX - 8, _needle(_nw), cos(a) * randf_range(25, 60), sin(a) * 45.0, [P.gold, P.white, P.butter][i % 3] if perfect else P.sage, 0.6, 40.0, 1, INF, "tw")


func _needle(v: float) -> float:
	return GY + GH - 1 - clampf(v / 3.0, 0.0, 1.0) * (GH - 2)


func draw(dt: float, S: Dictionary, band: Vector2, boil: bool, t: float) -> void:
	if not ensure_base("gauge"):
		_paint_gauge()
		store_base()
	begin()
	_leap += dt
	var m := (band.y - band.x) * 0.22
	var g0 := _needle(band.y - m)
	var g1 := _needle(band.x + m)
	for y in range(int(_needle(band.y)), int(_needle(band.x))):   # the good range in sage, the sweet middle in gold with a moving shimmer
		for x in range(GX + 3, GX + 12):
			var c: Color = P.moss if (x + y) % 4 == 0 else P.sage
			if y >= int(g0) and y < int(g1):
				c = P.gold if x > GX + 3 else P.white
				if _leap < 0.18 or int(y + t * 30.0) % 14 == 0:
					c = P.white
			px(x, y, c)
	var sp := spring(_nw, _nv, float(S.get("w", 0.0)), dt)   # the needle swings to the reading and settles with a wobble
	_nw = sp[0]
	_nv = sp[1]
	if boil and randf() < dt * 30.0:   # boiling: steam off the top of it
		emit(GX + randf_range(0, 14), GY - 5, randf_range(-6, 6), randf_range(-26, -14), Color(P.cream, 0.7), 0.5, -10.0, 1, INF, "puff")
	var ny := int(_needle(_nw))   # the needle: a little heart pointing in from the left
	sprite(GX - 13 - int(7.0 * absf(sin(_leap * 9.0)) * exp(-_leap * 5.0)), ny - 4, [".ooo.ooo.", "oaabobaao", "oabaaaaao", "oaaaaaaco", ".oaaaaco.", "..oaaco..", "...oco...", "....o...."], {"o": P.ink, "a": P.rose, "b": P.blush, "c": P.red})
	px(GX - 11, ny - 2, P.white)
	rect(GX + 2, ny, 11, 1, P.white)
	rect(GX + 2, ny + 1, 11, 1, P.ink)
	draw_fx(dt)
