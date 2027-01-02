class_name PadArt
extends RefCounted
## 1.0's mini-game pad, ported line by line ("The mini-game pad" ... "Marshmallows" in cabin-keeper.html): a 112x80 pixel canvas
## with 1.0's brushes (pRect, pEll, pRing, pLine, pERing, pStar), globalAlpha and translate, the dark card (`padOpen`), bursts
## (`padBurst`/`padFx`), the shake on a miss and the `padin` slide. Every pad picture (stir, seasoning,
## dough, oven) is the same drawing code as 1.0, with the same numbers and colours, so the pads look the same.
## Owners keep their own game state and call `draw_*` from `_draw`, then `present` puts the pad and its label on screen.

const W := 112
const H := 80

var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
var _scr := Image.create(W, H, false, Image.FORMAT_RGBA8)
var _tex: ImageTexture
var ga := 1.0          ## canvas globalAlpha
var ty := 0            ## canvas translate (y only; 1.0 only ever shifts the axe scene down)
var kind := ""         ## PAD.kind
var fx: Array = []     ## PAD.fx
var opacity := 1.0     ## el.style.opacity (the split eases away)
var _shake := 9.0      ## seconds since the last miss shake
var _in := 9.0         ## seconds since the pad appeared (padin)
var _cols := {}
var _bg: Image
var _bg_key := ""
var _item := RID()     ## a child canvas item of the owner that draws the pad through the cozy shader
static var _cozy: ShaderMaterial


# ---------------------------------------------------------------- canvas

## CSS colour strings as 1.0 writes them: '#RRGGBB' or 'rgba(r,g,b,a)'.
func c(s: String) -> Color:
	if _cols.has(s):
		return _cols[s]
	var col: Color
	if s.begins_with("rgba("):
		var p := s.substr(5, s.length() - 6).split(",")
		col = Color(float(p[0]) / 255.0, float(p[1]) / 255.0, float(p[2]) / 255.0, float(p[3]))
	else:
		col = Color(s)
	_cols[s] = col
	return col


static func jr(v: float) -> int:   # JS Math.round
	return floori(v + 0.5)


## fillRect on whole pixels (already rounded), with globalAlpha and the translate.
func fill(x: int, y: int, w: int, h: int, col: Color) -> void:
	if w < 0:
		x += w
		w = -w
	if h < 0:
		y += h
		h = -h
	y += ty
	var x0 := maxi(x, 0)
	var y0 := maxi(y, 0)
	var x1 := mini(x + w, W)
	var y1 := mini(y + h, H)
	if x1 <= x0 or y1 <= y0:
		return
	var a := col.a * ga
	if a <= 0.0:
		return
	if a >= 1.0:
		img.fill_rect(Rect2i(x0, y0, x1 - x0, y1 - y0), Color(col.r, col.g, col.b, 1.0))
		return
	var r := Rect2i(0, 0, x1 - x0, y1 - y0)
	_scr.fill_rect(r, Color(col.r, col.g, col.b, a))
	img.blend_rect(_scr, r, Vector2i(x0, y0))


func rect(a: float, b: float, w: float, h: float, s) -> void:   # pRect
	fill(jr(a), jr(b), jr(w), jr(h), s if s is Color else c(s))


func ell(cx: float, cy: float, rx: float, ry: float, s) -> void:   # pEll
	var col: Color = s if s is Color else c(s)
	for y in range(floori(cy - ry), floori(cy + ry) + 1):
		var k := 1.0 - pow((y + 0.5 - cy) / ry, 2.0)
		if k <= 0.0:
			continue
		var hw := rx * sqrt(k)
		var a := jr(cx - hw)
		var b := jr(cx + hw)
		if b > a:
			fill(a, y, b - a, 1, col)


func ring(cx: float, cy: float, r0: float, r1: float, s) -> void:   # pRing
	var col: Color = s if s is Color else c(s)
	for y in range(floori(cy - r1), floori(cy + r1) + 1):
		for i in range(floori(cx - r1), floori(cx + r1) + 1):
			var d := Vector2(i + 0.5 - cx, y + 0.5 - cy).length()
			if d >= r0 and d <= r1:
				fill(i, y, 1, 1, col)


func line(x0: float, y0: float, x1: float, y1: float, s, w := 1) -> void:   # pLine
	var col: Color = s if s is Color else c(s)
	var n := maxf(maxf(absf(x1 - x0), absf(y1 - y0)), 1.0)
	var i := 0.0
	while i <= n:
		fill(jr(x0 + (x1 - x0) * i / n - (w - 1) / 2.0), jr(y0 + (y1 - y0) * i / n - (w - 1) / 2.0), w, w, col)
		i += 1.0


func ering(cx: float, cy: float, rx: float, ry: float, w: float, s) -> void:   # pERing
	var col: Color = s if s is Color else c(s)
	var ri := maxf(0.0, rx - w) / rx
	for y in range(floori(cy - ry), floori(cy + ry) + 1):
		for i in range(floori(cx - rx), floori(cx + rx) + 1):
			var d := Vector2((i + 0.5 - cx) / rx, (y + 0.5 - cy) / ry).length()
			if d <= 1.0 and d >= ri:
				fill(i, y, 1, 1, col)


const STAR5 := ["..a..", ".aaa.", "aaaaa", ".a.a.", "a...a"]


func star(x0: float, y0: float, on: bool) -> void:   # pStar
	for j in 5:
		for i in 5:
			if STAR5[j][i] == "a":
				rect(x0 + i, y0 + j, 1, 1, "#FFD86B" if on else "rgba(255,240,216,.25)")


static func hex(n: int) -> String:
	return "#%06X" % n


static func hex_mix(a: int, b: int, t: float) -> String:
	t = clampf(t, 0.0, 1.0)
	var r := ((a >> 16) & 255) + (((b >> 16) & 255) - ((a >> 16) & 255)) * t
	var g := ((a >> 8) & 255) + (((b >> 8) & 255) - ((a >> 8) & 255)) * t
	var bl := (a & 255) + ((b & 255) - (a & 255)) * t
	return "#%02X%02X%02X" % [jr(r), jr(g), jr(bl)]


static func col_hex(col: Color) -> String:
	return "#" + col.to_html(false)


# ---------------------------------------------------------------- the pad itself

## padOpen: a fresh canvas with the card. A different kind starts a new pad (bursts cleared, slides in).
func open(k: String) -> void:
	if kind != k:
		if kind == "":
			_in = 0.0
		kind = k
		fx.clear()
		opacity = 1.0
	ga = 1.0
	ty = 0
	img.fill(Color(0, 0, 0, 0))
	var dark := "rgba(26,17,13,.8)"
	rect(1, 0, W - 2, H, dark)
	rect(0, 1, W, H - 2, dark)
	var rim := "rgba(255,240,216,.3)"
	for r in [[2, 0, W - 4, 1], [2, H - 1, W - 4, 1], [0, 2, 1, H - 4], [W - 1, 2, 1, H - 4], [1, 1, 1, 1], [W - 2, 1, 1, 1], [1, H - 2, 1, 1], [W - 2, H - 2, 1, 1]]:
		rect(r[0], r[1], r[2], r[3], rim)


func hide() -> void:
	kind = ""
	opacity = 1.0
	if _item.is_valid():
		RenderingServer.canvas_item_clear(_item)


static func _card_img() -> Image:
	var a := PadArt.new()
	a.open("card")
	return a.img


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _item.is_valid():
		RenderingServer.free_rid(_item)


## The owner's child canvas item with the cozy shader (pad_cozy.gdshader), cleared for this frame's pad.
func _cozy_item(ci: CanvasItem) -> RID:
	if _cozy == null:
		_cozy = ShaderMaterial.new()
		_cozy.shader = load("res://scripts/pad_cozy.gdshader")
		_cozy.set_shader_parameter("card", _card_img().get_pixel(W / 2, H / 2))   # the card as open() leaves it, for the shader to spot
	if not _item.is_valid():
		_item = RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_material(_item, _cozy.get_rid())
	RenderingServer.canvas_item_set_parent(_item, ci.get_canvas_item())
	RenderingServer.canvas_item_clear(_item)
	return _item


func burst(x: float, y: float, grade: String) -> void:   # padBurst
	fx.append({"x": x, "y": y, "t": 0.0, "c": "#FFD86B" if grade == "perfect" else ("#BFE3A8" if grade == "good" else "#F2A7A2")})
	if grade == "perfect":
		fx.append({"x": x, "y": y, "t": -0.08, "c": "#FFF9EE"})
	if grade == "miss":
		_shake = 0.0


func draw_fx(dt: float) -> void:   # padFx
	var keep := []
	for f in fx:
		f.t += dt
		if f.t < 0.5:
			keep.append(f)
	fx = keep
	for f in fx:
		if f.t < 0.0:
			continue
		var r: float = 2.0 + f.t * 30.0
		ga = 1.0 - f.t / 0.5
		ring(f.x, f.y, r, r + 1.3, f.c)
		ga = 1.0


## Puts the pad on screen at `.mgpad`'s size and place with its label; returns the label height for the next layout.
func present(ci: CanvasItem, dt: float, label: String, lh: float) -> float:
	_shake += dt
	_in += dt
	var lay := PadFrame.layout(ci.get_viewport_rect().size, lh)
	var o: Vector2 = lay.o
	if _shake < 0.32:   # @keyframes mgshake, ease
		var f := _shake / 0.32
		var keys := [0.0, -5.0, 4.0, -3.0, 2.0, 0.0]
		var i := mini(int(f * 5.0), 4)
		o.x += lerpf(keys[i], keys[i + 1], f * 5.0 - i)
	var a := opacity
	if _in < 0.2:   # @keyframes padin
		var e := ease(_in / 0.2, 0.5)
		a *= e
		o.y += 8.0 * (1.0 - e)
	if _tex == null:
		_tex = ImageTexture.create_from_image(img)
	else:
		_tex.update(img.duplicate())   # a copy: the render thread reads it while this one is painted on
	var sz := Vector2(W, H) * float(lay.k)
	ci.draw_texture_rect(_tex, Rect2(o + Vector2(0, 4), sz), false, Color(0, 0, 0, 0.25 * a))   # drop-shadow(0 4px 14px), roughly
	var it := _cozy_item(ci)   # the pad itself goes through the cozy shader, layer by layer
	var rr := Rect2(o, sz)
	var m := Color(1, 1, 1, a)
	RenderingServer.canvas_item_add_texture_rect(it, rr, _tex.get_rid(), false, m)
	if label == "":
		return lh
	return PadFrame.label(ci, {"o": o, "k": lay.k, "cw": lay.cw}, label)


# ---------------------------------------------------------------- stirring and seasoning

func draw_stir(dt: float, S: Dictionary, band: Vector2, boil: bool, col: Color, q: int, t: float) -> void:
	open("stir")
	var sw: float = -S.spin if not S.is_empty() else t * 0.5
	ell(50, 46, 40, 29, "#141210")   # the pot from above: iron rim with a lit edge, the soup, chunks riding the swirl
	ell(50, 44, 40, 29, "#4A4644")
	ell(50, 44, 37.5, 26.5, "#24211F")
	for i in 16:
		var a := -2.9 + i * 0.1
		rect(50 + cos(a) * 39, 44 + sin(a) * 28, 1, 1, "#9A928C")
	ell(50, 45, 35, 24, col)
	for i in 3:
		for k in 14:
			var ang := sw * (1.4 - i * 0.3) + i * 2.1 + k * 0.1
			var rr := 7 + i * 8 + k * 0.35
			rect(50 + cos(ang) * rr * 1.45, 45 + sin(ang) * rr, 1, 1, "rgba(255,244,220,.33)")
	var chunk := ["#F07A2E", "#EED8A0", "#78AC52", "#F07A2E", "#EED8A0", "#C9A06A"]
	for i in chunk.size():
		var ang := sw * (1.2 - (i % 3) * 0.25) + i * 1.05
		var rr := 8 + (i % 3) * 8
		var cx := 50 + cos(ang) * rr * 1.45
		var cy := 45 + sin(ang) * rr
		rect(cx - 1, cy, 3, 2, "rgba(0,0,0,.25)")
		rect(cx - 1, cy - 1, 3, 2, chunk[i])
	for i in (6 if boil else 2):
		var ph := fposmod(t * (1.6 if boil else 0.7) + i * 0.37, 1.0)
		var a := i * 2.4 + floorf(t * 0.7 + i * 0.37) * 1.7
		ring(50 + cos(a) * 18, 45 + sin(a) * 11, ph * 2.2, ph * 2.2 + 1, Color(1, 248 / 255.0, 230 / 255.0, snappedf(0.7 - ph * 0.6, 0.01)))
	var la: float = atan2(S.cy, S.cx) if not S.is_empty() else -0.7 + sin(t * 0.8) * 0.25   # the ladle follows your circle
	var lr: float = minf(1.0, Vector2(S.cx, S.cy).length() / 26.0) if not S.is_empty() else 0.55
	var lx := 50 + cos(la) * lr * 28
	var ly := 45 + sin(la) * lr * 18
	line(lx, ly, 92, 4, "#2B1D1A", 3)
	line(lx, ly, 92, 4, "#B0834F")
	line(lx - 1, ly, 91, 4, "#D9AD74")
	ell(lx, ly + 1, 4.5, 3.2, "#2B1D1A")
	ell(lx, ly, 3.5, 2.4, "#8E8884")
	rect(lx - 2, ly - 1, 2, 1, "#E6E2DE")
	var gx := 101.0   # how fast you're stirring: a little gauge, gold in the middle of the sweet range
	var gy0 := 9.0
	var gh := 62.0
	var toY := func(v: float) -> float: return gy0 + gh - clampf(v / 3.0, 0.0, 1.0) * gh
	var m := (band.y - band.x) * 0.22
	rect(gx - 1, gy0 - 1, 7, gh + 2, "#2B1D1A")
	rect(gx, gy0, 5, gh, "#3A302C")
	rect(gx, toY.call(band.y), 5, toY.call(band.x) - toY.call(band.y), "rgba(150,200,130,.75)")
	rect(gx, toY.call(band.y - m), 5, toY.call(band.x + m) - toY.call(band.y - m), "#FFD86B")
	if not S.is_empty():
		var nyy: float = toY.call(S.w)
		rect(gx - 2, nyy - 1, 9, 3, "#2B1D1A")
		rect(gx - 1, nyy, 7, 1, "#FFF9EE")
	if boil:
		for i in 3:
			rect(gx + 1 + i * 2 - 1, gy0 + gh + 3 - fposmod(t * 6 + i, 2.0), 1, 2, "#FFB45C")
	for i in 3:
		star(4 + i * 7, 4, i < q)
	draw_fx(dt)


func draw_season(dt: float, S: Dictionary, col: Color, season_n: int, pos: float, t: float) -> void:
	open("season")
	ell(56, 30, 34, 20, "#141210")   # the pot from above, then the flavour scale: bland on the left, too salty on the right
	ell(56, 28, 34, 20, "#4A4644")
	ell(56, 28, 30, 17, col)
	for i in 5:
		var a := t * 0.6 + i * 1.3
		rect(56 + cos(a) * 16, 28 + sin(a) * 8, 2, 1, "rgba(255,244,220,.35)")
	var bx := 8.0
	var bw := 96.0
	var by := 60.0
	var cc: float = S.c if not S.is_empty() else 0.6
	for i in int(bw):
		var v := i / bw
		rect(bx + i, by, 1, 6, "#9AA3AA" if v < 0.3 else ("#C0523F" if v > 0.85 else "#7D9466"))
	rect(bx + (cc - 0.13) * bw, by, 0.26 * bw, 6, "rgba(150,200,130,.85)")
	rect(bx + (cc - 0.045) * bw, by - 1, 0.09 * bw, 8, "#FFD86B")
	rect(bx - 1, by - 1, 1, 8, "#2B1D1A")
	rect(bx + bw, by - 1, 1, 8, "#2B1D1A")
	if not S.is_empty():
		var v: float = S.fall.v if S.fall != null else pos
		var nx0 := bx + v * bw
		rect(nx0 - 1, by - 4, 3, 14, "#2B1D1A")
		rect(nx0, by - 3, 1, 12, "#FFF9EE")
		var fxx := 56 + (v - 0.5) * 40   # the pinch: salt crystals or green flecks, falling into the pot
		var fy: float = 6 + S.fall.t * 46 if S.fall != null else 6 + sin(t * 4)
		for i in 6:
			rect(fxx - 3 + (i * 5) % 7, fy + (i * 3) % 5, 1, 1, "#FFFFFF" if S.kind == "salt" else ("#6E8B5B" if i % 2 else "#8FA88A"))
	for i in 2:
		ell(100, 8 + i * 9, 3, 2, (("#6E8B5B" if i else "#FFFFFF") if i < season_n else "rgba(255,240,216,.25)"))
	draw_fx(dt)


# ---------------------------------------------------------------- cookies: dough and the oven

const COOKIE_DOT := {"choc": "#3E2416", "sugar": "", "snick": "#8E5228", "ginger": "#FFF8EE"}


static func cookie_col(C: Dictionary, b: float) -> String:
	return hex_mix(C.dough, C.gold, b / 0.5) if b <= 0.5 else hex_mix(C.gold, C.burnt, (b - 0.5) / 0.7)


func ginger(C: Dictionary, cx: float, cy: float, r: float, b: float, raw: bool) -> void:
	var col := cookie_col(C, b)
	var parts := [[0, -0.55, 0.36, 0.34], [0, 0.05, 0.42, 0.46], [-0.55, -0.08, 0.34, 0.17], [0.55, -0.08, 0.34, 0.17], [-0.25, 0.62, 0.18, 0.34], [0.25, 0.62, 0.18, 0.34]]
	for p in parts:
		ell(cx + p[0] * r + 0.5, cy + p[1] * r + 1, p[2] * r, p[3] * r, "rgba(20,10,6,.35)")
	for p in parts:
		ell(cx + p[0] * r, cy + p[1] * r, p[2] * r, p[3] * r, col)
	if raw:
		return
	var ic: String = COOKIE_DOT.ginger
	rect(cx - r * 0.15, cy - r * 0.62, 1, 1, ic)   # icing eyes
	rect(cx + r * 0.1, cy - r * 0.62, 1, 1, ic)
	var dys := [-0.1, 0.15, 0.4]
	for i in 3:
		rect(cx, cy + dys[i] * r, 1, 1, "#4E9A4E" if i == 1 else "#D23A3A")   # candy buttons
	rect(cx - r * 0.85, cy - r * 0.12, 1, 2, ic)   # icing cuffs
	rect(cx + r * 0.8, cy - r * 0.12, 1, 2, ic)


func cookie(cookies: Dictionary, cx: float, cy: float, r: float, k: String, b: float, raw: bool) -> void:
	var C: Dictionary = cookies[k]
	if k == "ginger":
		ginger(C, cx, cy, r, b, raw)
		return
	var col := cookie_col(C, b)
	var sd := jr(cx * 7 + cy * 3)
	ell(cx + 0.5, cy + 1, r, r * 0.8, "rgba(20,10,6,.35)")
	ell(cx, cy, r, r * (0.85 if raw else 0.8), col)
	if not raw and b > 0.25:
		ell(cx, cy, r * 0.7, r * 0.55, hex_mix(C.dough, C.gold, minf(1.0, b / 0.5) * 0.6))   # a paler middle, darker rim
	if k == "choc":
		for i in (2 if raw else 4):
			var a := sd + i * 2.1
			var q := r * (0.25 + (i % 2) * 0.3)
			rect(cx + cos(a) * q, cy + sin(a) * q * 0.8, 2, 1, COOKIE_DOT.choc)
	if k == "snick":
		for i in 6:
			var a := sd + i * 1.3
			var q := r * (0.2 + (i % 3) * 0.22)
			rect(cx + cos(a) * q, cy + sin(a) * q * 0.8, 1, 1, COOKIE_DOT.snick)
	if k == "sugar" and not raw:
		var sp := ["#F2A0B6", "#95C4E8", "#F5D677", "#FFF8EE"]
		for i in 6:
			var a := sd + i * 1.1
			var q := r * (0.2 + (i % 3) * 0.2)
			rect(cx + cos(a) * q, cy + sin(a) * q * 0.8, 1, 1, sp[i % 4])
	rect(cx - r * 0.45, cy - r * 0.5, 2, 1, "rgba(255,248,230,.5)")   # a little shine top-left


const DOUGH_SPOTS := [[30, 34], [56, 34], [82, 34], [30, 56], [56, 56], [82, 56]]


func draw_dough_pick(dt: float, D: Dictionary, cookies: Dictionary, t: float) -> void:
	open("dough-pick")
	var n: int = D.kinds.size()
	for i in n:
		var cx := 34.0 + i * 44 if n == 2 else 14.0 + i * (W - 28) / float(n - 1)
		var on: bool = i == D.sel
		var bob := sin(t * 5) * 1.2 if on else 0.0
		if on:
			ell(cx, 40, 14, 13, "rgba(255,216,107,.25)")
			ring(cx, 40, 12.6, 13.8, "#FFD86B")
		ga = 1.0 if on else 0.55
		cookie(cookies, cx, 40 + bob, 10, D.kinds[i], 0.5, false)
		ga = 1.0
	draw_fx(dt)


func draw_dough(dt: float, D: Dictionary, live: bool, kind: String, cookies: Dictionary, hx: float, t: float) -> void:
	open("dough")
	var placed: Array = D.get("placed", [])
	rect(9, 19, 94, 54, "#2B1D1A")   # the baking sheet from above: steel with a rolled, lit rim
	rect(10, 20, 92, 52, "#8E979E")
	rect(11, 21, 90, 50, "#B4BCC2")
	rect(11, 21, 90, 1, "#E6EBEE")
	rect(11, 21, 1, 50, "#D3D9DD")
	for i in DOUGH_SPOTS.size():
		if i < placed.size():
			continue
		var sp: Array = DOUGH_SPOTS[i]
		var cur: bool = i == placed.size() and live and not D.done
		var pulse := 0.5 + 0.5 * sin(t * 6)
		ring(sp[0], sp[1], 6, 7, "rgba(191,227,168,.85)" if cur else "rgba(255,255,255,.28)")
		if cur:
			ell(sp[0], sp[1], 3.4 + pulse * 0.6, 3.4 + pulse * 0.6, "rgba(255,216,107,.5)")
			ell(sp[0], sp[1], 2, 2, "#FFD86B")
	for i in placed.size():
		var q: Dictionary = placed[i]
		var off: float = (q.x - DOUGH_SPOTS[i][0]) * 0.5 if q.grade == "miss" else 0.0
		if q.grade == "miss":
			ell(q.x - off * 0.3, q.y, 8.5, 5, cookie_col(cookies[kind], 0))   # a lopsided blob
		cookie(cookies, q.x, q.y, 6.0 if q.grade == "perfect" else 5.5, kind, 0, true)
	if live and not D.done:   # the scoop of dough, swinging over the row you're filling
		var row: float = DOUGH_SPOTS[placed.size()][1]
		ell(hx + 2, row + 3, 5, 3, "rgba(20,10,6,.3)")
		line(hx + 3, row - 10, hx + 14, row - 20, "#2B1D1A", 3)
		line(hx + 3, row - 10, hx + 14, row - 20, "#B0834F")
		ell(hx, row - 9, 5.5, 4.5, "#2B1D1A")
		ell(hx, row - 9.5, 4.5, 3.6, cookie_col(cookies[kind], 0))
		rect(hx - 2, row - 12, 2, 1, "#FFF8EE")
	var perf := 0
	for q in placed:
		if q.grade == "perfect":
			perf += 1
	for i in 6:
		star(4 + i * 7, 4, i < perf)
	draw_fx(dt)


func draw_oven(dt: float, oven: String, b: float, k: String, n: int, cookies: Dictionary, t: float) -> void:
	open("oven")
	ell(50, 44, 42, 31, "#141210")   # the Dutch oven with its lid off: iron rim, the tray inside, the cookies browning
	ell(50, 42, 42, 31, "#3A3634")
	ell(50, 42, 38, 27, "#1E1B1A")
	for i in 14:
		var a := -2.9 + i * 0.11
		rect(50 + cos(a) * 41, 42 + sin(a) * 30, 1, 1, "#8A827C")
	rect(22, 26, 56, 33, "#8E979E")
	rect(23, 27, 54, 31, "#A9B1B7")
	var spots := [[32, 35], [50, 35], [68, 35], [32, 50], [50, 50], [68, 50]]
	for i in mini(n, 6):
		cookie(cookies, spots[i][0], spots[i][1], 6.5, k, b, false)
	if b > 0.9:
		for i in 4:   # smoke
			var ph := fposmod(t * 0.7 + i * 0.25, 1.0)
			rect(32 + i * 12 + sin(t * 2 + i) * 2, 26 - ph * 20, 2, 2, Color(90 / 255.0, 80 / 255.0, 76 / 255.0, snappedf(0.6 - ph * 0.6, 0.01)))
	var gx := 101.0   # doneness gauge: pale at the bottom, the golden window, dark, then burnt
	var gy0 := 8.0
	var gh := 64
	var toY := func(v: float) -> float: return gy0 + gh - clampf(v / 1.3, 0.0, 1.0) * gh
	rect(gx - 1, gy0 - 1, 7, gh + 2, "#2B1D1A")
	for y in gh:
		rect(gx, gy0 + y, 5, 1, cookie_col(cookies[k], float(gh - y) / gh * 1.3))
	rect(gx, toY.call(0.8), 5, toY.call(0.2) - toY.call(0.8), "rgba(150,200,130,.55)")
	rect(gx, toY.call(0.63), 5, toY.call(0.37) - toY.call(0.63), "rgba(255,216,107,.85)")
	if oven == "ready":
		var nyy: float = toY.call(b)
		rect(gx - 2, nyy - 1, 9, 3, "#2B1D1A")
		rect(gx - 1, nyy, 7, 1, "#FFF9EE")
	draw_fx(dt)
