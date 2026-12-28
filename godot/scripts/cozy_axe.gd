class_name CozyAxe
extends CozyPad
## The axe pad, repainted (art revamp): PadArt.draw_axe still runs the pad (the swing's timing, grades, bursts and the split on
## the GPU) and leaves its numbers in `S`; this paints what you see at twice the resolution from them. A plank board with trodden
## snow, a wide old stump (bark grooves, growth rings, old axe marks), the log on it (bark or birch with its black marks, end
## grain rings and cracks, the grain line the split will follow, a knot), the green ring and the glowing gold sweet spot, and
## the axe: a steel head with a bright bearded bit, a hickory handle with a leather grip. When the log gives way its two halves
## (PadSplitGpu) wear this same painting, with a fresh split face inside.

const K := 2.0   ## PadArt pad pixels to these
const BARK := [Color("1e120b"), Color("2e1a0f"), Color("432716"), Color("5a361f"), Color("73472a")]
const BIRCH := [Color("8a8478"), Color("b4ada0"), Color("d6d0c4"), Color("ece6db"), Color("fbf8f2")]
const GRAIN := [Color("a8693a"), Color("c98a4e"), Color("dba366"), Color("e7b774"), Color("f2cc90")]
const BGRAIN := [Color("c4a878"), Color("dcc8a0"), Color("e8d6b0"), Color("f6e6c6"), Color("fff4de")]
const STUMP := [Color("1e130c"), Color("2a1a11"), Color("3a2619"), Color("4a3222"), Color("5a3e2a")]
const STEEL := [Color("22262b"), Color("3e4349"), Color("6c747c"), Color("868e96"), Color("9ca4ac"), Color("c9d0d6"), Color("f2f5f8")]


## A PadArt pad point (with the axe scene's drop) on this canvas.
static func p(x: float, y: float) -> Vector2:
	return Vector2(x * K, (y + PadArt.AX_DROP) * K)


## Bark down the side of a round: long uneven plates with dark furrows between, each plate lit on its left edge, broken across
## here and there; birch is smooth, with thin black dashes and a few peeling curls.
func _cyl(cx: float, top: float, bot: float, rx: float, ry: float, ramp: Array, sd: float, birch: bool) -> void:
	for x in range(int(cx - rx), int(cx + rx) + 1):
		var u := (x + 0.5 - cx) / rx
		if absf(u) > 1.0:
			continue
		var h := sqrt(1.0 - u * u)
		var y0 := int(top + ry * h)
		var y1 := int(bot + ry * h)
		var ang := asin(clampf(u, -1.0, 1.0)) * rx / 7.0   # even round the trunk, so plates narrow toward the sides
		for y in range(y0 - 2, y1 + 1):
			var d := y - y0   # down from the rim
			var s := 0.6 - u * 0.36 + h * 0.12
			if d < 3:
				s -= 0.22   # under the lip of the end grain
			elif y1 - y < 4:
				s -= 0.18   # and dark where it meets the block
			if birch:
				var row := floorf((d + floorf(ang * 0.5) * 3.0) / 8.0)
				var k := PadArt.ax_hash(floorf(ang * 1.2) * 5.3 + row * 1.7 + sd)
				var in_row := posmod(d + int(floorf(ang * 0.5)) * 3, 8)
				var c := tone(ramp, s + 0.08 + sin(d * 0.35 + ang) * 0.04, x, y)
				if k < 0.24 and in_row < 2:
					c = Color("3a3230") if in_row == 0 else Color("7c7268")   # a dash and its shade
				elif k > 0.93 and in_row < 3:
					c = Color("e0b48a") if in_row < 2 else Color("9a7a60")   # a curl peeling, pink beneath
				px(x, y, c)
				continue
			var wob := sin(d * 0.21 + sd) * 0.16 + sin(d * 0.53 + floorf(ang)) * 0.08
			var plate := floorf(ang + wob)
			var f := ang + wob - plate
			s += (PadArt.ax_hash(plate * 3.1 + sd) - 0.5) * 0.2
			var brk := int(PadArt.ax_hash(plate * 7.7 + sd) * 17.0)
			if f < 0.16:
				s -= 0.42   # the furrow
			elif f < 0.34:
				s += 0.16   # the plate's lit edge
			elif posmod(d + brk, 17) == 0:
				s -= 0.3    # a crack across
			elif posmod(d + brk, 17) == 1:
				s += 0.12
			px(x, y, tone(ramp, s, x, y))
		px(x, y1 + 1, P.ink)


func _ends(cx: float, cy: float, rx: float, ry: float, ramp: Array, rings: int) -> void:
	ell(cx, cy, rx + 1, ry + 1, P.ink)
	for y in range(int(cy - ry), int(cy + ry) + 1):   # end grain: growth rings, darker heart, lit far rim
		for x in range(int(cx - rx), int(cx + rx) + 1):
			var nx := (x + 0.5 - cx) / rx
			var ny := (y + 0.5 - cy) / ry
			var r := sqrt(nx * nx + ny * ny)
			if r > 1.0:
				continue
			var ringv := sin(r * rings * PI + sin(atan2(ny, nx) * 3.0) * 0.4) * 0.5 + 0.5
			var s := 0.55 + ringv * 0.3 - (0.25 if r < 0.12 else 0.0) + (-nx - ny) * 0.12
			if r > 0.93:
				s = 0.25 + (-nx - ny) * 0.4   # the bark lip
			px(x, y, tone(ramp, s, x, y))


## The board, the trodden snow and the chopping block, with the soft shade of whatever stands on it.
func _paint_block() -> void:
	paint_card()
	var sc := p(56, 74)
	ell(sc.x, sc.y - 4, 108, 14, Color(P.snow, 0.35))   # trodden snow round the block
	for i in 18:
		var a := i * 0.37 + 0.4
		px(int(sc.x + cos(a) * 100 * (0.5 + PadArt.ax_hash(i) * 0.5)), int(sc.y - 4 + sin(a) * 12), P.white)
	var st := p(56, 50)
	_cyl(st.x, st.y, p(56, 62).y, 86, 26, STUMP, 9.3, false)   # the chopping block
	_ends(st.x, st.y + 1, 84, 24, [Color("6e4e33"), Color("86603f"), Color("9c7550"), Color("b08a62"), Color("c4a078")], 5)
	for i in 8:   # old axe marks
		var a := PadArt.ax_hash(i + 2) * TAU
		var r := 0.35 + PadArt.ax_hash(i + 9) * 0.5
		var m := Vector2(st.x + cos(a) * 82 * r, st.y + 1 + sin(a) * 23 * r)
		line(m.x - 6, m.y, m.x + 6, m.y + 2, Color("5a3e28"))
		line(m.x - 5, m.y - 1, m.x + 5, m.y + 1, Color("c4a078"))
	for y in range(int(st.y) - 24, int(st.y) + 26):   # shade on the block, dithered out from the log's foot
		for x in range(int(st.x) - 84, int(st.x) + 85):
			if Vector2((x + 0.5 - st.x) / 83.0, (y + 0.5 - st.y - 1) / 23.0).length() > 1.0:
				continue
			var r := Vector2((x + 0.5 - st.x - 5) / 62.0, (y + 0.5 - p(0, PadArt.AX_BOT).y - 3) / 34.0).length()
			if (1.28 - r) / 0.28 > dith(x, y):
				px(x, y, Color(P.ink, 0.38))


func _paint_base(T: Dictionary, birch: bool) -> void:
	_paint_block()
	var lt := p(PadArt.AX_CX, PadArt.AX_TOP)
	var lb := p(PadArt.AX_CX, PadArt.AX_BOT)
	_cyl(lt.x, lt.y, lb.y, PadArt.AX_RX * K, PadArt.AX_RY * K, BIRCH if birch else BARK, 4.2, birch)
	_ends(lt.x, lt.y, PadArt.AX_RX * K - 1, PadArt.AX_RY * K - 1, BGRAIN if birch else GRAIN, 6)
	for i in 5:   # drying cracks from the heart
		var a := PadArt.ax_hash(i * 3 + 1) * TAU
		var r := 0.3 + PadArt.ax_hash(i + 4) * 0.35
		line(lt.x + cos(a) * 4, lt.y + sin(a) * 2, lt.x + cos(a) * 60 * r, lt.y + sin(a) * 32 * r, Color(GRAIN[0] if not birch else BGRAIN[0], 0.7))
	var g0 := PadArt.axp(56.0 - cos(T.a) * 27.0, 40.0 - sin(T.a) * 23.0)   # the grain the split will follow
	var g1 := PadArt.axp(56.0 + cos(T.a) * 27.0, 40.0 + sin(T.a) * 23.0)
	var a0 := p(g0.x, g0.y)
	var a1 := p(g1.x, g1.y)
	line(a0.x, a0.y, a1.x, a1.y, Color("8a5228") if not birch else Color("a88858"))
	line(a0.x, a0.y + 1, a1.x, a1.y + 1, Color(P.cream, 0.25))
	if T.knot != null:
		var kp0 := PadArt.axp(T.knot.x, T.knot.y)
		var kp := p(kp0.x, kp0.y)
		ell(kp.x, kp.y, 10, 6, P.ink)
		ell(kp.x, kp.y, 9, 5.2, Color("3a2012"))
		ring(kp.x, kp.y, 7, 3.8, 1.2, Color("6b3e20"))
		ell(kp.x - 1, kp.y - 1, 3, 1.6, Color("8a5230"))
	store_base()


## The axe at a PadArt point (bx, by), the handle along the log's grain, `lift` pad pixels above the wood, faded by alpha.
func _axe(bx: float, by: float, ca: float, sa: float, lift: float, alpha: float, ghost := false, shadow := true) -> void:
	var f := PadArt.ax_frame(ca, sa)
	var h := Vector2(f[0], f[1])
	var b := Vector2(f[2], f[3])
	var S := 1.2 * K
	var c0 := p(bx, by)
	if lift > 0.0 and not ghost and shadow:   # its shadow on the end grain shows where it will land
		line(c0.x - h.x * 16 + 2, c0.y - h.y * 16 + 2, c0.x + h.x * 16 + 2, c0.y + h.y * 16 + 2, Color(P.ink, 0.4), 4)
	var edge := c0 - Vector2(0, lift * K)
	var o := edge - b * PadArt.AX_EDGE * S
	var cut := PadArt.AX_EDGE + lift / 1.2 + 0.3 if lift < 0.0 else 99.0
	var st := 0.28
	if not ghost:   # the hickory handle: lit along one side, a leather grip with stitches, a swelled knob
		var u := -3.5
		while u <= 30.5:
			var half := 2.1 if u > 28.5 else 1.6
			var v := -half
			while v <= half:
				var q := o + (h * u + b * v) * S
				var ed := absf(v) > half - 0.45 or u > 30.1 or u < -3.2
				var c: Color
				if ed:
					c = P.ink
				elif u > 20.0 and u < 26.0:
					c = Color("7a3a26") if v < 0.0 else Color("5a2a1c")
					if int(u * 3.0) % 3 == 0 and absf(v) < 0.4:
						c = Color("c48a5a")   # stitches
				else:
					c = tone([Color("6a4428"), Color("8a5a36"), Color("a9784a"), Color("c89262"), Color("e0b27e")], 0.55 - v * 0.28 + sin(u * 2.3) * 0.05, int(q.x), int(q.y))
				px(int(q.x), int(q.y), Color(c, alpha))
				v += st
			u += st
	var u2 := -6.0   # the steel head over it
	while u2 <= 7.0:
		var v2 := -2.5
		while v2 <= PadArt.AX_EDGE:
			if PadArt.ax_head(u2, v2) and v2 <= cut:
				var q := o + (h * u2 + b * v2) * S
				var e := 0.42
				var rim := not PadArt.ax_head(u2 + e, v2) or not PadArt.ax_head(u2 - e, v2) or not PadArt.ax_head(u2, v2 + e) or not PadArt.ax_head(u2, v2 - e)
				var c: Color
				if rim:
					c = P.ink
				elif PadArt.ax_bit(u2, v2):
					c = STEEL[6] if (u2 < -1.0 or int((u2 + v2) * 2.0) % 5 == 0) else STEEL[5]   # the honed bit, with a glint
				elif v2 < 2.5:
					c = STEEL[1]   # the poll round the eye
				else:
					c = tone(STEEL, 0.62 - u2 * 0.06, int(q.x), int(q.y))
				if not rim and absf(u2 + 0.5) < 0.8 and v2 > -1.2 and v2 < 1.4:
					c = Color("5a3a26")   # the handle end showing through the eye
				px(int(q.x), int(q.y), Color(c, alpha * (0.5 if ghost else 1.0)))
			v2 += st
		u2 += st


var _axe_cache := {}   ## fade step -> the axe painted once at the pad's middle, for this log's angle
var _axe_ang := INF


## The axe as `_axe` paints it, but copied from a cache: it only changes with the log's angle and the fade (in 0.1 steps).
## A blade buried in the wood (`lift` below zero, always the same depth) is cached too.
func _axe_fast(bx: float, by: float, ca: float, sa: float, lift: float, alpha: float) -> void:
	var c0 := p(bx, by)
	if lift > 0.0:
		var f := PadArt.ax_frame(ca, sa)
		var h := Vector2(f[0], f[1])
		line(c0.x - h.x * 16 + 2, c0.y - h.y * 16 + 2, c0.x + h.x * 16 + 2, c0.y + h.y * 16 + 2, Color(P.ink, 0.4), 4)
	var ang := atan2(sa, ca)
	if ang != _axe_ang:
		_axe_ang = ang
		_axe_cache.clear()
	var q := snappedf(clampf(alpha, 0.0, 1.0), 0.1) if lift >= 0.0 else lift
	if not _axe_cache.has(q):
		var keep := img
		img = Image.create(W, H, false, Image.FORMAT_RGBA8)
		_axe(56.0, 80.0 / K - PadArt.AX_DROP, ca, sa, minf(lift, 0.0), q if lift >= 0.0 else 1.0, false, false)   # its edge at the pad's middle (112, 80)
		_axe_cache[q] = img
		img = keep
	var off := c0 - Vector2(0, maxf(lift, 0.0) * K) - Vector2(112, 80)
	img.blend_rect(_axe_cache[q], Rect2i(0, 0, W, H), Vector2i(roundi(off.x), roundi(off.y)))


## The blade lands: the burst, then wood chips and bark flying off and bouncing on the end grain, sawdust drifting up,
## a knock through the pad, and on a perfect a puff of snow off the block.
func _hit(x: float, y: float, g: String, birch: bool) -> void:
	burst(x, y, g)
	if g == "miss":   # it glances: a few sparks off the steel
		for i in 4:
			emit(x, y - 4, randf_range(-50, 50), randf_range(-70, -30), P.gold, 0.3, 200.0, 1)
		bump = 1.0
		return
	var wood := BGRAIN if birch else GRAIN
	var bark := BIRCH if birch else BARK
	for i in (16 if g == "perfect" else 10):
		var side := -1.0 if i % 2 else 1.0
		var c: Color = bark[2 + i % 2] if i % 5 == 4 else wood[2 + i % 3]
		emit(x + side * randf_range(1, 4), y - 2, side * randf_range(25, 85), randf_range(-150, -70), c, randf_range(0.7, 1.1), 420.0, 2 if randf() < 0.4 else 1, y + randf_range(6, 22))
	for i in 4:
		emit(x + randf_range(-8, 8), y - 4, randf_range(-10, 10), randf_range(-22, -10), Color(wood[4], 0.6), 0.8, -6.0, 1, INF, "puff")
	bump = 3.0 if g == "perfect" else 2.0
	if g == "perfect":
		var sb := p(56, 62)
		for i in 5:
			var sx := sb.x + randf_range(-70, 70)
			emit(sx, sb.y + 20, randf_range(-14, 14), randf_range(-26, -10), Color(P.snow, 0.45), 0.5, 20.0, 1, INF, "puff")


static func _key(T: Dictionary, birch: bool) -> String:
	return "%s|%s|%s|%s|%s" % [T.a, T.x, T.y, T.knot, birch]


func paint(dt: float, art: PadArt, S: Dictionary, A: Dictionary, T: Dictionary, log_kind, radii: Array, streak: int, t: float) -> void:
	var birch: bool = log_kind == "birch"
	var Wd = S.sw
	if Wd != null:
		T = Wd.T
	if not ensure_base(_key(T, birch)):
		_paint_base(T, birch)
	begin()
	var hit_t = Wd.hitT if Wd != null else null
	var tp0 := PadArt.axp(T.x, T.y)
	var tp := p(tp0.x, tp0.y)
	var rp: float = radii[0]
	var rg: float = radii[1]
	var pulse := 0.5 + 0.5 * sin(t * 6.0)
	var fade := 1.0 if hit_t == null else clampf(1.0 - hit_t / 0.12, 0.0, 1.0)
	if fade > 0.0:   # a green ring for a clean split, a glowing gold spot for a perfect one
		ring(tp.x, tp.y, rg * PadArt.AX_K * K + 1.5, rg * PadArt.AX_KY * K + 1.5, 2.0, Color(P.sage, 0.85 * fade))
		ell(tp.x, tp.y, (rp + 1 + pulse) * PadArt.AX_K * K, (rp + 1 + pulse) * PadArt.AX_KY * K, Color(P.gold, 0.35 * fade))
		ell(tp.x, tp.y, rp * PadArt.AX_K * K + 1, rp * PadArt.AX_KY * K + 1, Color(Color("c8901e"), fade))
		ell(tp.x, tp.y, rp * PadArt.AX_K * K, rp * PadArt.AX_KY * K, Color(P.gold, fade))
		ell(tp.x - 2, tp.y - 1, rp * PadArt.AX_K * K * 0.4, rp * PadArt.AX_KY * K * 0.4, Color(P.cream, fade))
		for i in 2:   # two sparkles circling the sweet spot
			var oa := t * 2.2 + i * PI
			twinkle(int(tp.x + cos(oa) * (rp * 2.6 + 4)), int(tp.y + sin(oa) * (rp * 1.5 + 3)), 2 if int(t * 5.0 + i) % 2 else 1, Color(P.white if i else P.gold, fade))
	var D = S.draw
	if D != null:
		var ca := cos(T.a)
		var sa := sin(T.a)
		if Wd != null and hit_t == null and D.l < 7.0:   # a smear trailing the fast part of the fall
			for i in 4:
				_axe(D.x, D.y, ca, sa, D.l + 2.0 + i * 2.6, 0.34 - i * 0.07, true)
		var shake := Vector2.ZERO
		if not A.is_empty() and A.t > 2.5:   # tired arms: the blade trembles more the longer you hold it up
			var a := minf(1.2, (A.t - 2.5) * 0.6)
			shake = Vector2(randf_range(-a, a), randf_range(-a, a) * 0.5)
		_axe_fast(D.x + shake.x, D.y + shake.y, ca, sa, D.l, D.a)
		if hit_t != null and hit_t < 0.07:
			var q := p(D.x, D.y)
			twinkle(int(q.x), int(q.y) - 2, 4, P.gold)
			twinkle(int(q.x), int(q.y) - 2, 2, P.white)
	_take_hits(art, birch)
	if not A.is_empty() and A.t > 3.0:   # your arms are getting tired
		rect(12, H - 12, int((A.t - 3.0) / 1.5 * 60.0), 4, P.rose)
	_overlay(streak, t)
	draw_fx(dt)


## PadArt's new bursts, thrown again in this style.
func _take_hits(art: PadArt, birch: bool) -> void:
	for f in art.fx:
		if f.t < 0.0:
			continue
		var g := "perfect" if f.c == "#FFD86B" else ("good" if f.c == "#BFE3A8" else ("miss" if f.c == "#F2A7A2" else ""))
		if g != "" and not f.get("cozy", false):
			f["cozy"] = true
			_hit(f.x * K, f.y * K, g, birch)


func _overlay(streak: int, t: float) -> void:
	if streak > 0:
		stars(8, 7, mini(10, streak), mini(10, streak))
	for i in 7:   # snow drifting down past the block
		var sx := fposmod(i * 53.0 + t * 8.0 + sin(t * 0.8 + i * 1.3) * 7.0, W)
		var sy := fposmod(i * 41.0 + t * (18.0 if i % 3 == 0 else 10.0), H)
		if i % 3 == 0:
			twinkle(int(sx), int(sy), 1, Color(P.white, 0.75))
		else:
			px(int(sx), int(sy), Color(P.white, 0.55))


# ---------------------------------------------------------------- the split

const CUT := Vector2i(126, 50)   ## the face inside, two pixels to a PadArt one: along the grain, down the log
var _split_base: Image
var _cut := {}                   ## birch or not -> the face inside, as a texture
var _mid := Image.create(W, H, false, Image.FORMAT_RGBA8)   ## the axe, between the halves
var _top := Image.create(W, H, false, Image.FORMAT_RGBA8)   ## chips, bursts, stars and snow, over them
var _mid_tex := ImageTexture.create_from_image(_mid)
var _top_tex := ImageTexture.create_from_image(_top)
var _log_tex: ImageTexture


## The fresh face inside a log: long fibres running down it, a pale sapwood band inside the bark at each side, the darker
## heart up the middle, torn splinters along the top where the blade went in, shade gathering low down.
func _paint_cut(birch: bool) -> Image:
	var im := Image.create(CUT.x, CUT.y, false, Image.FORMAT_RGBA8)
	var ramp := BGRAIN if birch else GRAIN
	var bark := BIRCH if birch else BARK
	for x in CUT.x:
		for y in CUT.y:
			var u := (x + 0.5) / CUT.x * 2.0 - 1.0
			var wav := x + sin(y * 0.11 + x * 0.05) * 1.6 + sin(y * 0.31) * 0.5   # the fibres waver on the way down
			var col := floorf(wav)
			var s := 0.62 - u * 0.1 + (PadArt.ax_hash(col * 2.3) - 0.5) * 0.26 + sin(absf(wav - 63.0) * 0.62) * 0.1
			s -= maxf(0.0, y / float(CUT.y) - 0.55) * 0.55
			if absf(u) > 0.84:
				s += 0.16   # sapwood
			if absf(wav - 63.0) < 2.5:
				s -= 0.3   # the heart
			var run := PadArt.ax_hash(col * 13.7 + floorf((y + PadArt.ax_hash(col) * 20.0) / 13.0) * 3.1)
			if run < 0.07:
				s -= 0.34   # a long dark fibre
			elif run > 0.94:
				s += 0.28   # a lifted one, catching the light
			var torn := 2.0 + PadArt.ax_hash(floorf(x / 2.0) * 4.1) * 4.0
			if y < torn:
				s = 0.95 if y < torn - 1.0 else 0.4
			var c := tone(ramp, s, x, y)
			if absf(u) > 0.955:
				c = tone(bark, 0.3, x, y)
			im.set_pixel(x, y, c)
	return im


## Paints what the split needs ahead of time, so it never hitches: the block with no log on it, and the faces inside.
func warm() -> void:
	if _split_base != null:
		return
	var keep := img.duplicate()
	_paint_block()
	_split_base = img.duplicate()
	img.copy_from(keep)
	for b in [false, true]:
		_cut[b] = ImageTexture.create_from_image(_paint_cut(b))


## The split: the block, the back half, the axe driving into the gap, the front half, then splinters and bursts over it all.
func present_split(ci: CanvasItem, dt: float, art: PadArt, SP: Dictionary, streak: int, t: float, label: String, lh: float) -> float:
	warm()
	var birch: bool = SP.kind == "birch"
	var T: Dictionary = SP.T
	if not SP.has("dressed"):   # the halves wear the log that stood here
		SP.dressed = true
		if not ensure_base(_key(T, birch)):
			_paint_base(T, birch)
		_log_tex = ImageTexture.create_from_image(base)
		art.gpu.dress(_log_tex, _cut[birch])
		_splinters(p(SP.axe.x, SP.axe.y), birch)
	shown = true
	_take_hits(art, birch)
	var pad := img
	img = _mid
	img.fill(Color(0, 0, 0, 0))
	_axe_fast(SP.axe.x, SP.axe.y, cos(T.a), sin(T.a), -3.0, 1.0)
	_mid_tex.update(_mid.duplicate())   # a copy: the render thread reads it while this one is painted on
	img = _top
	img.fill(Color(0, 0, 0, 0))
	_overlay(streak, t)
	draw_fx(dt)
	_top_tex.update(_top.duplicate())
	img = pad
	img.copy_from(_split_base)
	layers = [art.gpu.tex(false), _mid_tex, art.gpu.tex(true), _top_tex]
	var out := present(ci, dt, label, lh)
	layers = []
	return out


## The log gives way: long pale splinters and flakes of bark thrown to both sides, landing on the block and the snow.
func _splinters(c: Vector2, birch: bool) -> void:
	var wood := BGRAIN if birch else GRAIN
	var bark := BIRCH if birch else BARK
	for i in 14:
		var side := -1.0 if i % 2 else 1.0
		var col: Color = bark[3] if i % 4 == 3 else wood[2 + i % 3]
		emit(c.x + side * randf_range(2, 40), c.y + randf_range(-4, 6), side * randf_range(40, 120), randf_range(-170, -80), col,
			randf_range(0.8, 1.3), 430.0, 3 if i % 3 == 0 else 2, randf_range(122, 148))
