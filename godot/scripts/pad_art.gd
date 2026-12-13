class_name PadArt
extends RefCounted
## 1.0's mini-game pad, ported line by line ("The mini-game pad" ... "Marshmallows" in cabin-keeper.html): a 112x80 pixel canvas
## with 1.0's brushes (pRect, pEll, pRing, pLine, pERing, pStar), globalAlpha and translate, the dark card (`padOpen`), bursts
## (`padBurst`/`padFx`), the shake on a miss and the `padin` slide. Every pad picture (axe, split log, stir, seasoning, pour,
## marshmallows, dough, oven) is the same drawing code as 1.0, with the same numbers and colours, so the pads look the same.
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
var _dst := img        ## the image the brushes paint into (the split paints its layers into mid and top)
var gpu: PadSplitGpu   ## set by an owner in the scene tree: the split log is drawn on the GPU (otherwise in GDScript, as the shot tool does)
var mid := Image.create(W, H, false, Image.FORMAT_RGBA8)   ## between the two half-logs: the axe
var top := Image.create(W, H, false, Image.FORMAT_RGBA8)   ## over the front half: chips, spark, bursts
var _gpu_on := false
var _bg: Image
var _bg_key := ""
var _mid_tex: ImageTexture
var _top_tex: ImageTexture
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
		_dst.fill_rect(Rect2i(x0, y0, x1 - x0, y1 - y0), Color(col.r, col.g, col.b, 1.0))
		return
	var r := Rect2i(0, 0, x1 - x0, y1 - y0)
	_scr.fill_rect(r, Color(col.r, col.g, col.b, a))
	_dst.blend_rect(_scr, r, Vector2i(x0, y0))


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
	_dst = img
	_gpu_on = false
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
		_tex.update(img)
	var sz := Vector2(W, H) * float(lay.k)
	ci.draw_texture_rect(_tex, Rect2(o + Vector2(0, 4), sz), false, Color(0, 0, 0, 0.25 * a))   # drop-shadow(0 4px 14px), roughly
	var it := _cozy_item(ci)   # the pad itself goes through the cozy shader, layer by layer
	var rr := Rect2(o, sz)
	var m := Color(1, 1, 1, a)
	RenderingServer.canvas_item_add_texture_rect(it, rr, _tex.get_rid(), false, m)
	if _gpu_on:   # the split: back half, the axe, front half, then chips and bursts
		_mid_tex = _layer(_mid_tex, mid)
		_top_tex = _layer(_top_tex, top)
		RenderingServer.canvas_item_add_texture_rect(it, rr, gpu.tex(false).get_rid(), false, m)
		RenderingServer.canvas_item_add_texture_rect(it, rr, _mid_tex.get_rid(), false, m)
		RenderingServer.canvas_item_add_texture_rect(it, rr, gpu.tex(true).get_rid(), false, m)
		RenderingServer.canvas_item_add_texture_rect(it, rr, _top_tex.get_rid(), false, m)
	if label == "":
		return lh
	return PadFrame.label(ci, {"o": o, "k": lay.k, "cw": lay.cw}, label)


## The split's layers over the board, in order (back half, the axe, front half, chips and bursts), for a pad that draws
## its own board (CozyAxe). Empty without the GPU split.
func split_layers() -> Array:
	if not _gpu_on:
		return []
	_mid_tex = _layer(_mid_tex, mid)
	_top_tex = _layer(_top_tex, top)
	return [gpu.tex(false), _mid_tex, gpu.tex(true), _top_tex]


static func _layer(t: ImageTexture, im: Image) -> ImageTexture:
	if t == null:
		return ImageTexture.create_from_image(im)
	t.update(im)
	return t


# ---------------------------------------------------------------- chopping (1.0 "Chopping: read the grain")

const AX_CX := 56.0
const AX_TOP := 24.0
const AX_BOT := 44.0
const AX_RX := 31.0
const AX_RY := 17.0
const AX_K := 31.0 / 33.0
const AX_KY := 17.0 / 29.0
const AX_EDGE := 10.0
const AX_DROP := 5


static func axp(x: float, y: float) -> Vector2:
	return Vector2(AX_CX + (x - 56.0) * AX_K, AX_TOP + (y - 40.0) * AX_KY)


static func ax_hash(n: float) -> float:
	var v := sin(n * 127.1 + 311.7) * 43758.5453
	return v - floorf(v)


func ax_cyl(cx: float, top: float, bot: float, rx: float, ry: float, pal: Array, sd: float, fleck) -> void:
	for px in range(floori(cx - rx), floori(cx + rx) + 1):
		var u := (px + 0.5 - cx) / rx
		if absf(u) > 1.0:
			continue
		var h := sqrt(1.0 - u * u)
		var lit := 0.55 - u * 0.45 + h * 0.25
		var band := maxi(0, mini(pal.size() - 1, floori(lit * pal.size())))
		var y0 := jr(top + ry * h * 0.5)
		var y1 := jr(bot + ry * h)
		fill(px, y0, 1, y1 - y0, c(pal[band]))
		if ax_hash(px * 3.1 + sd) < 0.22:
			fill(px, y0, 1, y1 - y0, c(pal[maxi(0, band - 1)]))
		if fleck != null and ax_hash(px * 7.7 + sd) < 0.3:
			rect(px, y0 + 2 + ax_hash(px + sd) * (y1 - y0 - 4), 2, 1, fleck)


func ax_log(birch: bool, knot, T: Dictionary, plain := false) -> void:
	var bark := ["#9E978C", "#BDB6AA", "#D6D0C4", "#ECE6DB"] if birch else ["#2E1A0F", "#432716", "#5A361F", "#73472A"]
	ax_cyl(AX_CX, AX_TOP, AX_BOT, AX_RX, AX_RY, bark, 4.2, "#3A3230" if birch else null)
	ell(AX_CX, AX_TOP, AX_RX, AX_RY, "#D9D2C6" if birch else "#5A361F")   # the end grain on top
	ell(AX_CX, AX_TOP + 0.5, AX_RX - 2, AX_RY - 1.6, "#F6E6C6" if birch else "#E7B774")
	var fs := [0.8, 0.63, 0.46, 0.29, 0.12]
	for i in fs.size():
		ell(AX_CX, AX_TOP + 0.5, (AX_RX - 2) * fs[i], (AX_RY - 1.6) * fs[i], (("#F6E6C6" if birch else "#E7B774") if i % 2 else ("#E8D2A8" if birch else "#D69C5A")))
	rect(AX_CX - 1, AX_TOP, 2, 1, "#C9A878" if birch else "#A8693A")
	for i in 12:   # light on the far rim
		var a := -2.7 + i * 0.12
		rect(AX_CX + cos(a) * (AX_RX - 2.4), AX_TOP + sin(a) * (AX_RY - 2), 1, 1, "rgba(255,248,230,.6)")
	if plain:
		return
	var g0 := axp(56.0 - cos(T.a) * 27.0, 40.0 - sin(T.a) * 23.0)   # the grain the split will follow, and any knot
	var g1 := axp(56.0 + cos(T.a) * 27.0, 40.0 + sin(T.a) * 23.0)
	line(g0.x, g0.y, g1.x, g1.y, "#B8986A" if birch else "#9A6235")
	if knot != null:
		var kp := axp(knot.x, knot.y)
		ell(kp.x, kp.y, 4.4, 2.6, "#3A2012")
		ell(kp.x - 0.4, kp.y - 0.4, 2.4, 1.3, "#6B3E20")


func ax_stump() -> void:
	ell(56, 74, 54, 6, "rgba(214,224,240,.22)")   # trodden snow round the block
	ax_cyl(56, 50, 62, 43, 13, ["#2A1A11", "#3A2619", "#4A3222", "#5A3E2A"], 9.3, null)
	ell(56, 50, 43, 13, "#3A2619")
	ell(56, 50.5, 41, 11.6, "#9C7550")
	var fs := [0.75, 0.5, 0.25]
	for i in 3:
		ering(56, 50.5, 41 * fs[i], 11.6 * fs[i], 1, "#8A6443" if i % 2 else "#86603F")
	for i in 6:   # old axe marks
		var a := ax_hash(i + 2) * 6.28
		var r := 0.4 + ax_hash(i + 9) * 0.5
		line(56 + cos(a) * 41 * r - 3, 50.5 + sin(a) * 11.6 * r, 56 + cos(a) * 41 * r + 3, 50.5 + sin(a) * 11.6 * r + 1, "#6E4E33")


static func ax_frame(ca: float, sa: float) -> Array:
	var hx := ca * AX_K
	var hy := sa * AX_KY
	var n := Vector2(hx, hy).length()
	if n == 0.0:
		n = 1.0
	hx /= n
	hy /= n
	if hy > 0.02 or (absf(hy) <= 0.02 and hx < 0.0):   # the handle always rises away from the log
		hx = -hx
		hy = -hy
	var bx := -hy
	var by := hx
	if by < 0.0 or (by == 0.0 and bx < 0.0):   # the bit faces down
		bx = -bx
		by = -by
	return [hx, hy, bx, by]


static func ax_head(u: float, v: float) -> bool:   # a narrow poll round the eye, flaring into a wide bearded bit
	if v < -2.5 or u < -6.0 or u > 7.0:
		return false
	if v < 2.5:
		return absf(u) <= 2.6
	var k := (v - 2.5) / (AX_EDGE - 3.0)
	var front := 2.4 + k * 4.2
	var back := 2.4 + k * k * 3.6
	if u > front or u < -back:
		return false
	var w := front if u > 0.0 else back
	return v <= AX_EDGE - 2.0 + 2.0 * (1.0 - pow(u / (w + 0.6), 2.0))


static func ax_bit(u: float, v: float) -> bool:
	var w := 6.6 if u > 0.0 else 6.0
	return v > AX_EDGE - 3.6 + 2.0 * (1.0 - pow(u / (w + 0.6), 2.0))


## lift: how far the bit hangs above the wood (pixels); below zero it is buried. A ghost is a faint smear of the head.
func ax_axe(bx: float, by: float, ca: float, sa: float, lift: float, alpha: float, ghost := false) -> void:
	var f := ax_frame(ca, sa)
	var h0: float = f[0]
	var h1: float = f[1]
	var b0: float = f[2]
	var b1: float = f[3]
	if lift > 0.0 and not ghost:   # its shadow on the end grain shows where it will land
		line(bx - h0 * 8 + 1, by - h1 * 8 + 1, bx + h0 * 8 + 1, by + h1 * 8 + 1, "rgba(20,10,6,.42)", 2)
	var keep := ga
	ga = alpha
	bx = jr(bx)
	var S := 1.2
	var edge_y := float(jr(by - lift))
	var ox := bx - b0 * AX_EDGE * S
	var oy := edge_y - b1 * AX_EDGE * S
	var cut := AX_EDGE + lift / S + 0.3 if lift < 0.0 else 99.0
	if not ghost:   # the hickory handle, with a leather grip and a swelled knob
		for py in range(floori(oy - 40), floori(oy + 40) + 1):
			for px in range(floori(ox - 40), floori(ox + 40) + 1):
				var dx := (px + 0.5 - ox) / S
				var dy := (py + 0.5 - oy) / S
				var u := dx * h0 + dy * h1
				var v := dx * b0 + dy * b1
				var half := 2.1 if u > 28.5 else 1.6
				if u < -3.5 or u > 30.5 or absf(v) > half:
					continue
				var ed := absf(v) > half - 0.75 or u > 29.8 or u < -2.8
				fill(px, py, 1, 1, c("#2B1D1A" if ed else (("#7A5236" if v < 0.0 else "#5A3A26") if u > 20.0 and u < 26.0 else ("#D2A472" if v < -0.2 else "#A9784A"))))
	for py in range(floori(oy - 18), floori(oy + 18) + 1):   # the steel head over it
		for px in range(floori(ox - 18), floori(ox + 18) + 1):
			var dx := (px + 0.5 - ox) / S
			var dy := (py + 0.5 - oy) / S
			var u := dx * h0 + dy * h1
			var v := dx * b0 + dy * b1
			if not ax_head(u, v) or v > cut:
				continue
			var e := 0.75
			var rim := not ax_head(u + e, v) or not ax_head(u - e, v) or not ax_head(u, v + e) or not ax_head(u, v - e)
			var s := "#22262B" if rim else (("#C9D0D6" if u < -1.0 else "#F2F5F8") if ax_bit(u, v) else ("#3E4349" if v < 2.5 else ("#6C747C" if u > 1.5 else ("#9CA4AC" if u < -1.5 else "#868E96"))))
			if not rim and absf(u + 0.5) < 0.8 and v > -1.2 and v < 1.4:
				s = "#5A3A26"   # the handle end showing through the eye
			fill(px, py, 1, 1, c(s))
	ga = keep


func ax_chips_add(list: Array, cx: float, cy: float, n: int, birch: bool, power: float) -> void:
	for i in n:
		var bark := i % 4 == 3
		var side := 1.0 if i % 2 else -1.0
		list.append({"x": cx + side * (1 + randf() * 2), "y": cy - 1, "vx": side * (8 + randf() * power), "vy": -(28 + randf() * power * 1.3),
			"s": 2 if randf() < 0.25 else 1, "rest": false,
			"c": (("#D6D0C4" if birch else "#4E2E1B") if bark else ("#FFF1D2" if i % 3 == 0 else ("#F1DDB6" if birch else "#E7B774")))})


func ax_chips_draw(dt: float, list: Array) -> void:
	for ch in list:
		if not ch.rest:
			ch.vy += 260 * dt
			ch.x += ch.vx * dt
			ch.y += ch.vy * dt
			var d := absf(ch.x - 56)
			var f := 63.0 if d < 30 else (59.0 if d < 42 else 71.0)
			if ch.vy > 0 and ch.y >= f:
				ch.y = f
				if ch.vy > 45:
					ch.vy *= -0.3
					ch.vx *= 0.5
				else:
					ch.rest = true
		rect(ch.x, ch.y, ch.s, ch.s, ch.c)


func ax_spark(cx: float, cy: float, r: float, f: float) -> void:   # a small pixel star right at the bite
	if f <= 0.0:
		return
	ga = minf(1.0, f * 1.4)
	var L := maxi(1, jr(r * f))
	var D := maxi(1, jr(r * 0.55 * f))
	for ray in [[-1, 0, L, "#FFD86B"], [1, 0, L, "#FFD86B"], [0, -1, maxi(1, D), "#FFD86B"], [-1, -1, maxi(1, D - 1), "#FFE9B0"], [1, -1, maxi(1, D - 1), "#FFE9B0"],
			[-1, 0, ceili(L / 2.0), "#FFF9EE"], [1, 0, ceili(L / 2.0), "#FFF9EE"]]:
		for i in range(1, int(ray[2]) + 1):
			rect(cx + ray[0] * i, cy + ray[1] * i, 1, 1, ray[3])
	rect(cx - 1, cy - 1, 3, 2, "#FFF9EE")
	ga = 1.0


## axSwingLift: the blade's lift in step with the arms' swing (`sw` is chopping's swing dict, empty once it has played out).
static func ax_swing_lift(Wd: Dictionary, sw: Dictionary) -> Dictionary:
	var live: bool = not sw.is_empty() and sw.get("target") is String and sw.target == "block" and sw.has("hit_at")
	var h: float = sw.hit_at if live else 0.19
	var u: float = sw.up if live else 0.08
	var s: float = sw.t if live else Wd.t
	if Wd.hitT == null:
		if s < u:
			var x := clampf(s / u, 0.0, 1.0)
			return {"lift": 3.0 + 6.0 * x * x * x * (x * (x * 6.0 - 15.0) + 10.0), "k": 0.0}
		var k := clampf((s - u) / maxf(0.01, h - u), 0.0, 1.0)
		return {"lift": 9.0 * (1.0 - k * k), "k": k}
	var f: float = Wd.hitT
	if Wd.grade == "miss":   # it glances off and drops back
		return {"lift": 4.0 * sin(f / 0.28 * PI) * (1.0 - f / 0.28 * 0.5) if f < 0.28 else 0.0, "k": 0.0}
	return {"lift": -3.0, "k": 0.0}


## The whole axe pad (1.0 drawAxePad). `A` is the raised axe {t, x, y, by_key} or empty; `S` is the pad's own state (axeSw, padSplit,
## padHold, draw), `T` the log's target, `st` the streak, `sway` the blade's drift for A, `t` the night clock.
func draw_axe(dt: float, S: Dictionary, A: Dictionary, T: Dictionary, sway: Vector2, sw: Dictionary, log_kind, streak: int, radii: Array, t: float) -> void:
	var birch: bool = log_kind == "birch"
	if S.split != null and not (S.hold > 0.0):
		S.split = null
	var SP = S.split
	var Wd = S.sw
	if Wd != null:
		Wd.t += dt
		if Wd.hitT != null:
			Wd.hitT += dt
		elif (sw.hit if not sw.is_empty() and sw.get("target") is String and sw.target == "block" else Wd.t >= 0.19):
			Wd.hitT = 0.0
			var bp := axp(Wd.x, Wd.y)
			burst(bp.x, bp.y + AX_DROP, Wd.grade)
		if not (S.hold > 0.0):
			S.sw = null
			Wd = null
	if Wd != null:
		T = Wd.T
	open("axe")
	opacity = clampf(S.hold / 0.22, 0.0, 1.0) if SP != null else 1.0   # the split eases away at the end
	ty = AX_DROP   # the scene sits a little low, so a raised axe over the far rim stays in the picture
	if SP != null:
		ax_stump()
	if SP != null:
		draw_split(dt, SP, Wd)
		draw_fx_shifted(dt)
		ty = 0
		_dst = img
		return
	var hit_t = Wd.hitT if Wd != null else null
	var bg_key := "%s|%s|%s|%s|%s" % [T.a, T.x, T.y, T.knot, birch]
	if bg_key == _bg_key:   # the block and the log only change with a new log: drawn once, then copied
		img.blit_rect(_bg, Rect2i(0, 0, W, H), Vector2i.ZERO)
	else:
		ax_stump()
		ax_log(birch, T.knot, T)
		_bg = img.duplicate()
		_bg_key = bg_key
	var ca := cos(T.a)
	var sa := sin(T.a)
	var rp: float = radii[0]
	var rg: float = radii[1]
	var pulse := 0.5 + 0.5 * sin(t * 6.0)
	var tp := axp(T.x, T.y)
	ga = 1.0 if hit_t == null else clampf(1.0 - hit_t / 0.12, 0.0, 1.0)
	if ga > 0.0:   # a green ring for a clean split, a pulsing gold heart for a perfect one
		ering(tp.x, tp.y, rg * AX_K + 0.6, rg * AX_KY + 0.6, 1.2, "rgba(191,227,168,.85)")
		ell(tp.x, tp.y, (rp + 1 + pulse) * AX_K, (rp + 1 + pulse) * AX_KY, "rgba(255,216,107,.45)")
		ell(tp.x, tp.y, rp * AX_K, rp * AX_KY, "#FFD86B")
		rect(tp.x - 1, tp.y - 1, 1, 1, "#FFF9EE")
	ga = 1.0
	var b: Vector2
	var lift := 0.0
	var alpha := 1.0
	var k := 0.0
	var glide := 0.0
	if not A.is_empty():
		b = axp(A.x + sway.x, A.y + sway.y)
		lift = 3.0
		glide = 22.0 if A.t < 0.18 else 0.0
	elif Wd != null:
		b = axp(Wd.x, Wd.y)
		var L := ax_swing_lift(Wd, sw)
		lift = L.lift
		k = L.k
	else:
		b = axp(56 + sin(t * 1.3) * 3, 40 + sin(t * 1.9) * 2)
		lift = 3 + sin(t * 2.0)
		alpha = 0.55
		glide = 9.0
	if S.draw == null:
		S.draw = {"x": b.x, "y": b.y, "l": lift, "a": alpha}
	var D: Dictionary = S.draw
	if glide > 0.0:
		var g := 1.0 - exp(-dt * glide)
		D.x += (b.x - D.x) * g
		D.y += (b.y - D.y) * g
		D.l += (lift - D.l) * g
		D.a += (alpha - D.a) * g
	else:
		D.x = b.x
		D.y = b.y
		D.l = lift
		D.a = alpha
	if k > 0.3:   # a smear on the fast part of the fall
		ax_axe(D.x, D.y, ca, sa, D.l + 5, 0.14, true)
		ax_axe(D.x, D.y, ca, sa, D.l + 2.5, 0.28, true)
	ax_axe(D.x, D.y, ca, sa, D.l, D.a)
	if hit_t != null and hit_t < 0.07:
		ax_spark(b.x, b.y - 1, 2, 1.0 - hit_t / 0.07)   # a glint where it skidded
	draw_fx_shifted(dt)
	ty = 0
	if not A.is_empty() and A.t > 3.0:
		rect(6, H - 6, jr((A.t - 3.0) / 1.5 * 30.0), 2, "#F2A7A2")   # your arms are getting tired
	for i in mini(10, streak):
		star(5 + i * 7, 4, true)


## padFx inside the translated axe scene: the bursts were placed in pad space, so draw them untranslated.
func draw_fx_shifted(dt: float) -> void:
	var keep := ty
	ty = 0
	draw_fx(dt)
	ty = keep


# ---- the split log as two real half-logs (1.0 axHalfModel / axHalfDraw / drawPadSplit)

const AXV_Q := AX_RY / AX_RX
static var AXV_C := sqrt(1.0 - pow(AX_RY / AX_RX, 2.0))
static var _halves := {}
const HALF_STEP := 0.45   ## as 1.0 (coarser sampling leaves ~250 px different); ~25 ms a frame while the halves move, cached once they rest


## 1.0 readies the halves in an idle callback before the blow lands; this builds them on a worker thread at log setup.
static func half_model_soon(T: Dictionary, birch: bool) -> void:
	var key := str(T.a) + ("b" if birch else "")
	if not _halves.has(key) and not _pending.has(key):
		_pending[key] = WorkerThreadPool.add_task(_build_model.bind(T, birch, key))


static var _pending := {}


static func half_model(T: Dictionary, birch: bool) -> Dictionary:
	var key := str(T.a) + ("b" if birch else "")
	if _pending.has(key):   # still building on the worker: wait for the rest of it rather than build it twice
		WorkerThreadPool.wait_for_task_completion(_pending[key])
		_pending.erase(key)
	if _halves.has(key):
		return _halves[key]
	return _build_model(T, birch, key)


static func _build_model(T: Dictionary, birch: bool, key: String) -> Dictionary:
	var R := AX_RX
	var Hh := (AX_BOT - AX_TOP) / AXV_C
	var st := HALF_STEP
	var ca := cos(T.a)
	var sa := sin(T.a)
	var gx := ca * 31.0 / 33.0
	var gy := sa * 31.0 / 29.0
	var gn := Vector2(gx, gy).length()
	gx /= gn
	gy /= gn
	if gx < 0.0:
		gx = -gx
		gy = -gy
	var nx := -gy
	var ny := gx
	var bark := ["#9E978C", "#BDB6AA", "#D6D0C4", "#ECE6DB"] if birch else ["#2E1A0F", "#432716", "#5A361F", "#73472A"]
	var light := "#F6E6C6" if birch else "#E7B774"
	var dark := "#E8D2A8" if birch else "#D69C5A"
	var rimc := "#D9D2C6" if birch else "#5A361F"
	var ringc := ["#F6E6C6", "#EFDBB4"] if birch else ["#E7B774", "#DCAA68"]
	var sap := "#F8EDD6" if birch else "#EFC68A"
	var pith := "#C9A878" if birch else "#A8693A"
	var fibre := "#DCC59E" if birch else "#C98E52"
	var pal: Array = []
	var pi := {}
	var idx := func(s: String) -> int:
		if not pi.has(s):
			pi[s] = pal.size()
			pal.append(s)
		return pi[s]
	var halves := []
	var gpu_arrays := []
	for sgv in [1.0, -1.0]:
		var sg: float = sgv
		var pts := []   # an Array, so the lambda below appends to this one (built once per grain)
		var add := func(a: float, s: float, z: float, col: String, alt := "") -> void:   # alt: the colour once the halves have parted
			pts.append(a)
			pts.append(s)
			pts.append(z)
			pts.append(idx.call(col))
			pts.append(idx.call(alt if alt != "" else col))
		var a := -R
		while a <= R:
			var s := 0.0
			while s <= R:
				var r := Vector2(a, s).length() / R
				if r <= 1.0:
					var X := a * gx + s * sg * nx
					var Y := a * gy + s * sg * ny
					var ang := atan2(Y * AXV_Q, X)
					var col := rimc if r > 29.0 / 31.0 else (pith if r < 0.04 else (dark if r < 0.935 * 0.12 else (light if r < 0.935 * 0.29 else (dark if r < 0.935 * 0.46 else (light if r < 0.935 * 0.63 else (dark if r < 0.935 * 0.8 else light))))))
					if r > 0.9 and r < 0.95 and ang > -2.7 and ang < -1.38:
						col = "#FBF3E4" if birch else "#F5DEB8"   # light on the far rim
					add.call(a, s, Hh, "#2A160C" if s < 0.9 else col, col)   # the crack is a dark seam until the halves part
					add.call(a, s, 0.0, "#4A3222")
				s += st
			a += st
		var th := -PI / 2.0
		while th <= PI / 2.0 + 1e-6:
			var aa := R * sin(th)
			var ss := R * cos(th)
			var X := aa * gx + ss * sg * nx
			var Y := aa * gy + ss * sg * ny
			var u := X / R
			var h := sqrt(maxf(0.0, 1.0 - u * u))
			var px := floorf(56.0 + X)
			var lit := 0.55 - u * 0.45 + h * 0.25
			var b := maxi(0, mini(3, floori(lit * 4.0)))
			if ax_hash(px * 3.1 + 4.2) < 0.22:
				b = maxi(0, b - 1)
			var fz := 2.0 + ax_hash(px + 4.2) * (Hh * AXV_C - 4.0)
			var fleck: bool = birch and ax_hash(px * 7.7 + 4.2) < 0.3
			var z := 0.0
			while z <= Hh:
				add.call(aa, ss, z, "#3A3230" if fleck and absf((Hh - z) * AXV_C - fz) < 0.6 else (bark[maxi(0, b - 1)] if Y < 0.0 else bark[b]))
				z += st
			th += st / R
		a = -R
		while a <= R:
			var z := 0.0
			while z <= Hh:
				var u := absf(a) / R
				var row := (Hh - z) * AXV_C
				var col: String = (bark[0] if u > 0.97 else bark[1]) if u > 0.94 else (sap if u > 0.86 else (pith if absf(a) < 0.9 else ringc[floori(u * 4.5) % 2]))
				if u <= 0.86 and u > 0.04 and ax_hash(floorf(a) * 13.7 + floorf((row + floorf(a) * 3.0) / 6.0) * 3.1) < 0.05:
					col = fibre   # short fibres running down the log
				if row < 1.4 and u <= 0.94:
					col = "#FFFDF6" if birch else "#FFF1D2"   # the fresh top edge catches the light
				elif row > Hh * AXV_C - 3.0 and u <= 0.94:
					col = "#D9C49C" if birch else "#B98249"   # and it is darker low down
				add.call(a, 0.0, z, col)
				z += st
			a += st
		halves.append(PackedFloat32Array(pts))
		gpu_arrays.append(pts)
	var rgb := PackedByteArray()
	for s in pal:
		var cc := Color(s)
		rgb.append(cc.r8)
		rgb.append(cc.g8)
		rgb.append(cc.b8)
	var gp := []   # the same points as a point mesh for PadSplitGpu: (a, s - R, z), colour, the parted colour in UV/UV2.x, seam flag UV2.y
	var pc: Array = []
	for s in pal:
		pc.append(Color(s))
	for pts in gpu_arrays:
		var n: int = pts.size() / 5
		var v := PackedVector3Array()
		var co := PackedColorArray()
		var u1 := PackedVector2Array()
		var u2 := PackedVector2Array()
		v.resize(n)
		co.resize(n)
		u1.resize(n)
		u2.resize(n)
		var seam: int = pi["#2A160C"]
		for k in n:
			var o := k * 5
			v[k] = Vector3(pts[o], pts[o + 1] - R, pts[o + 2])
			var c0: Color = pc[int(pts[o + 3])]
			var c1: Color = pc[int(pts[o + 4])]
			co[k] = c0
			u1[k] = Vector2(c1.r, c1.g)
			u2[k] = Vector2(c1.b, 1.0 if int(pts[o + 3]) == seam else 0.0)
		gp.append([v, co, u1, u2])
	var M := {"key": key, "R": R, "H": Hh, "gx": gx, "gy": gy, "nx": nx, "ny": ny, "rgb": rgb, "seam": pi["#2A160C"], "front": halves[0], "back": halves[1],
		"gpu_front": gp[0], "gpu_back": gp[1]}
	_halves[key] = M
	return M


var _hbuf := PackedByteArray()
var _hz := PackedFloat32Array()
var _hcache := {}   ## per half: [params, Image], reused once the half has come to rest


## Paint one half: tipped by phi about its outer bottom edge, slid out by d, nudged by dx and dropped by dz (pad pixels).
func half_draw(M: Dictionary, front: bool, ps: Dictionary, parted: bool, oy: int, crack: Vector2) -> void:
	var sig := [M.key, ps.phi, ps.d, ps.dx, ps.dz, parted, crack]
	if _hcache.has(front) and _hcache[front][0] == sig:
		_blend_half(_hcache[front][1], oy)
		return
	_hbuf.resize(W * H * 4)
	_hbuf.fill(0)
	_hz.resize(W * H)
	_hz.fill(-1e9)
	var R: float = M.R
	var Hh: float = M.H
	var P: PackedFloat32Array = M.front if front else M.back
	var sg := 1.0 if front else -1.0
	var cf := cos(ps.phi)
	var sf := sin(ps.phi)
	var d: float = ps.d
	var pdx: float = ps.dx
	var pdz: float = ps.dz
	var gx: float = M.gx
	var gy: float = M.gy
	var nx: float = M.nx
	var ny: float = M.ny
	var rgb: PackedByteArray = M.rgb
	var seam: int = M.seam
	var q := AXV_Q
	var cc := AXV_C
	var i := 0
	var n := P.size()
	while i < n:
		var a := P[i]
		var s0 := P[i + 1] - R
		var z0 := P[i + 2]
		var s := R + s0 * cf + z0 * sf + d
		var z := -s0 * sf + z0 * cf
		var X := a * gx + s * sg * nx
		var Y := a * gy + s * sg * ny
		var px := floori(56.0 + X + pdx - 0.5 + 0.5)
		var py := floori(AX_TOP + Y * q - (z - Hh) * cc + pdz - 0.5 + 0.5)
		if px >= 0 and py >= 0 and px < W and py < H:
			var depth := Y * cc + z * q
			var k := py * W + px
			if depth > _hz[k]:
				_hz[k] = depth
				var ci := int(P[i + 4]) if parted or (int(P[i + 3]) == seam and absf(a - crack.x) > crack.y) else int(P[i + 3])
				var o := k * 4
				_hbuf[o] = rgb[ci * 3]
				_hbuf[o + 1] = rgb[ci * 3 + 1]
				_hbuf[o + 2] = rgb[ci * 3 + 2]
				_hbuf[o + 3] = 255
		i += 5
	var hi := Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, _hbuf)
	_hcache[front] = [sig, hi]
	_blend_half(hi, oy)


func _blend_half(hi: Image, oy: int) -> void:
	var y0 := oy + ty
	img.blend_rect(hi, Rect2i(0, maxi(0, -y0), W, H - absi(y0)), Vector2i(0, maxi(0, y0)))


## drawPadSplit: the log splits down the grain at the bite, the axe drives on into the gap, the front half tips toward you and
## drops off the block while the back half rocks back on its heel, and a few chips fly.
func draw_split(dt: float, SP: Dictionary, Wd) -> void:
	SP.t += dt
	var t: float = SP.t
	var T: Dictionary = SP.T
	var birch: bool = SP.birch
	var ca := cos(T.a)
	var sa := sin(T.a)
	if SP.model == null:
		SP.model = half_model(T, birch)
	var M: Dictionary = SP.model
	var hx: float = Wd.x if Wd != null else T.x
	var hy: float = Wd.y if Wd != null else T.y
	var along := (hx - 56) * ca + (hy - 40) * sa
	var bp := axp(56 + ca * along, 40 + sa * along)
	var TC := 0.05
	var p := clampf((t - TC) / 0.45, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - p, 3.0)
	var e2 := 4.0 * p * p * p if p < 0.5 else 1.0 - pow(-2.0 * p + 2.0, 3.0) / 2.0
	if SP.fall == null:
		SP.fall = {"y": 0.0, "v": 0.0}
	var F: Dictionary = SP.fall
	if t > TC + 0.14:
		F.v += 230 * dt
		F.y += F.v * dt
		if F.y >= 5:
			F.y = 5.0
			F.v = -F.v * 0.3 if F.v > 28 else 0.0
	var squash := 1 if t < 0.05 else 0
	var lean := (1.0 if sa < -0.06 else -1.0) * 2.0 * e
	var parted := p > 0.12
	var crack := Vector2(ca * along * 31.0 / 33.0 * M.gx + sa * along * 31.0 / 29.0 * M.gy, 3.0 + 60.0 * clampf(t / 0.06, 0.0, 1.0))
	var back := {"phi": 0.38 * e2, "d": 3 * e, "dz": 0.0, "dx": lean}
	var front := {"phi": 0.45 * e2, "d": 5 * e, "dz": F.y, "dx": -lean}
	var ey := bp.y + 9 * e + (jr(sin(t * 95) * (1 - t / 0.08)) if t < 0.08 else 0)
	if gpu != null:
		_gpu_on = true
		mid.fill(Color(0, 0, 0, 0))
		top.fill(Color(0, 0, 0, 0))
		gpu.half(M, false, back, parted, squash + ty, crack)
		gpu.half(M, true, front, parted, squash + ty, crack)
		_dst = mid
		ax_axe(bp.x, ey + squash, ca, sa, -3, 1)
		_dst = top
	else:
		half_draw(M, false, back, parted, squash, crack)
		ax_axe(bp.x, ey + squash, ca, sa, -3, 1)
		half_draw(M, true, front, parted, squash, crack)
	if SP.chips == null:
		SP.chips = []
		ax_chips_add(SP.chips, bp.x, bp.y, 9, birch, 40)
	ax_chips_draw(dt, SP.chips)
	ax_spark(bp.x, bp.y - 1 + squash, 6, 1.0 - t / 0.1)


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


# ---------------------------------------------------------------- cocoa: pour and marshmallows

func draw_pour(dt: float, P: Dictionary, pouring: bool, t: float) -> void:
	open("pour")
	var mx := 62.0
	var top := 30.0
	var bot := 73.0
	var in_top := 33.0
	var in_bot := 70.0
	var lvl := func(f: float) -> float: return in_bot - clampf(f, 0.0, 1.06) * (in_bot - in_top)
	ring(mx - 17, 51, 4, 8, "#2B1D1A")   # the mug: handle on the left, glaze with a lit edge and a shaded one
	ring(mx - 17, 51, 5, 7, "#D24E3C")
	rect(mx - 15, top - 1, 30, bot - top + 2, "#2B1D1A")
	rect(mx - 14, top, 28, bot - top, "#D24E3C")
	rect(mx - 14, top, 3, bot - top, "#F48A6A")
	rect(mx + 10, top, 4, bot - top, "#962F2A")
	rect(mx - 12, top + 18, 24, 3, "#FFF2DA")
	rect(mx - 11, in_top, 22, in_bot - in_top, "#3A1E14")
	var gy0: float = lvl.call(P.g.y)   # the marks: green for a fine pour, gold for a perfect one
	var gy1: float = lvl.call(P.g.x)
	var py0: float = lvl.call(P.p.y)
	var py1: float = lvl.call(P.p.x)
	rect(mx + 16, gy0, 3, gy1 - gy0, "rgba(150,200,130,.85)")
	rect(mx + 16, py0, 4, maxf(1, py1 - py0), "#FFD86B")
	var i := mx - 11
	while i < mx + 11:
		rect(i, jr((py0 + py1) / 2), 1, 1, "rgba(255,216,107,.8)")
		i += 2
	var fy: float = lvl.call(minf(1.0, P.fill))   # cocoa rising, a foam line on top
	if P.fill > 0:
		rect(mx - 11, fy, 22, in_bot - fy, "#7A4A2A")
		rect(mx - 11, fy, 22, 1, "#B98058")
		for xx in range(int(mx - 11), int(mx + 11)):
			if (xx * 7 + floori(t * 8)) % 5 == 0:
				rect(xx, fy - 1, 1, 1, "#E8CBA8")
	if P.fill > 1:
		for k in 4:   # over the rim
			rect(mx - 15 + (k % 2) * 29, top + fposmod(t * 30 + k * 9, 30.0), 1, 3, "#7A4A2A")
	var tilt: float = P.tilt   # the kettle, tipping with the mouse
	var kx := 26.0
	var ky := 15 + tilt * 2
	var ang := -0.75 + tilt * 1.25
	var tip_x := kx + 14 + cos(ang) * 9
	var tip_y := ky + 1 + sin(ang) * 9
	line(kx + 9, ky + 2, tip_x, tip_y, "#2B1D1A", 4)
	line(kx + 9, ky + 2, tip_x, tip_y, "#C97A3A", 2)
	ell(kx, ky + 1, 13, 10, "#2B1D1A")
	ell(kx, ky, 12, 9, "#C97A3A")
	ell(kx - 3, ky - 3, 6, 4, "#E8A060")
	rect(kx - 7, ky - 5, 3, 1, "#FFE0B0")
	var kn := -PI / 2 + tilt * 0.6
	rect(kx + cos(kn) * 9 - 2, ky + sin(kn) * 8 - 2, 4, 3, "#2B1D1A")
	line(kx - 10, ky - 4, kx - 2 + tilt * 3, ky - 13, "#2B1D1A", 2)   # the handle
	if pouring and tilt > 0.03 and P.fill < 1.06:   # the stream: thicker the further you tip
		var w := 3 if tilt > 0.6 else (2 if tilt > 0.25 else 1)
		var wob := sin(t * 30) * 0.4
		for y in range(jr(tip_y), int(ceilf(fy))):
			rect(tip_x - floori(w / 2.0) + wob * (y - tip_y) / 40, y, w, 1, "#7A4A2A")
		rect(tip_x - floori(w / 2.0), tip_y, 1, maxf(0, fy - tip_y), "rgba(200,140,100,.6)")
		for k in w + 1:
			rect(tip_x - 2 + k * 2 + jr(sin(t * 25 + k)), fy - 1 - (k % 2), 1, 1, "#B98058")
	elif pouring and tilt <= 0.03 and floori(t * 3) % 2:
		rect(tip_x, tip_y + 2 + fposmod(t * 20, 8.0), 1, 2, "#7A4A2A")   # a drip
	if P.fill > 0.2:
		for k in 3:   # steam once it's in
			var ph := fposmod(t * 0.6 + k * 0.33, 1.0)
			rect(mx - 5 + k * 5 + sin(t * 2 + k) * 2, top - 3 - ph * 14, 1, 2, Color(1, 248 / 255.0, 240 / 255.0, snappedf(0.5 - ph * 0.5, 0.01)))
	draw_fx(dt)


func mallow(cx: float, cy: float, gold: bool) -> void:
	rect(cx - 3, cy - 3, 7, 7, "#2B1D1A")
	rect(cx - 2, cy - 2, 5, 5, "#FFD86B" if gold else "#FFF9EE")
	rect(cx - 2, cy + 1, 5, 1, "#D9962A" if gold else "#E6D8CC")
	rect(cx - 2, cy - 2, 1, 1, "#FFFFFF")


func draw_drop(dt: float, D: Dictionary, live: bool, mx: float, t: float) -> void:
	open("drop")
	rect(4, 72, 104, 4, "#5E3720")   # the tray
	rect(4, 72, 104, 1, "#BC7F45")
	ring(mx + 13, 60, 3, 6, "#2B1D1A")   # the mug, with the ones you landed bobbing in the cocoa
	ring(mx + 13, 60, 4, 5, "#D24E3C")
	rect(mx - 11, 50, 22, 22, "#2B1D1A")
	rect(mx - 10, 51, 20, 21, "#D24E3C")
	rect(mx - 10, 51, 3, 21, "#F48A6A")
	rect(mx + 7, 51, 3, 21, "#962F2A")
	rect(mx - 9, 51, 18, 2, "#7A4A2A")
	rect(mx - 9, 63, 18, 2, "#FFF2DA")
	for i in D.in_mug.size():
		var m: Dictionary = D.in_mug[i]
		mallow(mx + m.off, 49 + sin(t * 3 + i) * 0.6, m.gold)
	for m in D.fall:
		if not m.get("in", false):
			mallow(m.x, m.y, m.gold)
	if live and D.left > 0:
		var g: bool = D.gold and D.left == 1
		var y := 18
		while y < 46:
			rect(D.hx, y, 1, 2, "rgba(255,246,232,.28)")
			y += 4
		mallow(D.hx, 10, g)
		rect(D.hx - 4, 5, 9, 2, "#E8B48A")   # two fingers pinching it
		rect(D.hx - 4, 4, 9, 1, "#2B1D1A")
	for i in int(D.left):
		mallow(W - 8 - i * 9, 7, false)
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
