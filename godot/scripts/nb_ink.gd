class_name NbInk
extends RefCounted
## Pen and paper for the notebook's pages (1.0 "The keeper's notebook": the canvas helpers nbRule, nbWrap, nbBox, nbTick,
## nbTitle, nbHead...). One NbInk wraps the CanvasItem a page is drawn on; all numbers are 1.0's, in page
## pixels (768 x 1076, rendered at RES x). Text is written from its baseline, like canvas fillText.

const W := 768
const H := 1076
const RES := 2
const TOP := 158
const LH := 62
const ROWS := 13
const FS := {"title": 68, "head": 50, "body": 44, "small": 36}
const INK := Color("2B2925")       ## graphite, pressed hard
const BROWN := Color("1F1D1A")     ## titles and names
const PENCIL := Color("57534A")    ## the lighter hand: asides and counts
const FAINT := Color("57534A", 0.4)
const RED := Color("9C3A26")       ## only for what needs you now
## Kalam (OFL). Preloaded, not load()ed per call: a font nobody holds is freed with its glyphs, and pages drawn once show blocks.
const FACE := preload("res://assets/fonts/kalam-latin-400-normal.woff2")
const FACE_BOLD := preload("res://assets/fonts/kalam-latin-700-normal.woff2")

var c: CanvasItem
var alpha := 1.0   ## a line being written in fades up (1.0 clips it left to right)


func _init(canvas_item: CanvasItem) -> void:
	c = canvas_item


static func font(bold := false) -> Font:
	return FACE_BOLD if bold else FACE


## nbRule(k): the baseline for writing on row k (row 0 is clear of the title).
static func rule(k: int) -> float:
	return TOP + (k + 1) * LH - 10


## nbWob(key): a stable little wobble per line, 0..1, so the writing is not machine-straight.
static func wob(key: String) -> float:
	var h := 0
	for i in key.length():
		h = (h * 31 + key.unicode_at(i)) & 0xFFFFFFFF
	return float(h % 1000) / 1000.0


static func margins(side: int) -> Vector2:   ## nbMargins: a wider outer margin, where the thumbs rest
	return Vector2(96, W - 70) if side == 0 else Vector2(74, W - 92)


static func tw(s: String, size: float, bold := false) -> float:
	return font(bold).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(size))).x


func col(k: Color) -> Color:
	return Color(k.r, k.g, k.b, k.a * alpha)


## fillText at a baseline. align: 0 left, 1 centre, 2 right (canvas textAlign).
func text(s: String, x: float, y: float, size: float, k: Color, bold := false, align := 0) -> void:
	var w := tw(s, size, bold)
	var px := x - (w * 0.5 if align == 1 else w if align == 2 else 0.0)
	c.draw_string(font(bold), Vector2(px, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(size)), col(k))


## nbWrap: break `s` into lines no wider than `w` at `size`.
func wraps(s: String, w: float, size: float, bold := false) -> Array:
	var out := []
	var line := ""
	for wd in s.split(" "):
		var t: String = (line + " " + wd) if line != "" else wd
		if tw(t, size, bold) > w and line != "":
			out.append(line)
			line = wd
		else:
			line = t
	if line != "":
		out.append(line)
	return out


func line(a: Vector2, b: Vector2, k: Color, w: float) -> void:
	c.draw_line(a, b, col(k), w, true)


func poly(pts: PackedVector2Array, k: Color, w: float) -> void:
	c.draw_polyline(pts, col(k), w, true)


## A quadratic curve a -> b through control point `m`, as a polyline.
static func quad(a: Vector2, m: Vector2, b: Vector2, n := 14) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n + 1:
		var t := float(i) / n
		p.append(a * (1 - t) * (1 - t) + m * 2 * t * (1 - t) + b * t * t)
	return p


## The page's title, underlined once by hand; an aside in pencil on the right (nbTitle).
func title(s: String, side: int, sub := "") -> void:
	var m := margins(side)
	var w := wob(s)
	text(s, m.x, 116, FS.title, BROWN, true)
	var t := tw(s, FS.title, true)
	poly(quad(Vector2(m.x, 134), Vector2(m.x + t / 2, 141 + w * 4), Vector2(m.x + t + 10, 131)), PENCIL, 3)
	if sub != "":
		text(sub, m.y, 116, FS.small, PENCIL, false, 2)


## nbBox: a hand-drawn square, never quite square.
func box(cx: float, cy: float, s: float, key: String) -> void:
	var j := func(k: String) -> float: return (wob(key + k) - 0.5) * 3.0
	var p := PackedVector2Array([
		Vector2(cx - s + j.call("a"), cy - s + j.call("b")), Vector2(cx + s + j.call("c"), cy - s + j.call("d")),
		Vector2(cx + s + j.call("e"), cy + s + j.call("f")), Vector2(cx - s + j.call("g"), cy + s + j.call("h"))])
	p.append(p[0])
	poly(p, INK, 3)


## nbTick: the tick, drawn as far as k (0..1) along its two strokes.
func tick(cx: float, cy: float, k: float, sc := 1.0) -> void:
	var a := Vector2(cx - 13 * sc, cy - 2 * sc)
	var b := Vector2(cx - 3 * sc, cy + 11 * sc)
	var d := Vector2(cx + 20 * sc, cy - 24 * sc)
	var k1 := minf(1.0, k / 0.35)
	var k2 := clampf((k - 0.35) / 0.65, 0.0, 1.0)
	var p := PackedVector2Array([a, a.lerp(b, k1)])
	if k2 > 0.0:
		p.append(b.lerp(d, k2))
	poly(p, INK, 5 * maxf(sc, 0.6))


func pine(cx: float, cy: float, h: float) -> void:   ## nbPine
	var k := FAINT
	var p := PackedVector2Array([
		Vector2(cx, cy - h), Vector2(cx - h * .32, cy - h * .45), Vector2(cx - h * .12, cy - h * .48), Vector2(cx - h * .45, cy),
		Vector2(cx + h * .45, cy), Vector2(cx + h * .12, cy - h * .48), Vector2(cx + h * .32, cy - h * .45), Vector2(cx, cy - h)])
	poly(p, k, 2.5)
	line(Vector2(cx, cy), Vector2(cx, cy + h * .22), k, 2.5)


## A pixel icon from the game's own set (assets/px), a whole number of paper pixels per sprite pixel. Drawn from a texture made
## in code, enlarged there so it stays crisp: an imported one that has not been on screen yet can draw as a blank square here.
static var _icons := {}


func icon(name: String, cx: float, cy: float, size: float, faded := false) -> void:
	var img := (load("res://assets/px/%s.png" % name) as Texture2D).get_image()
	var s := int(maxf(1.0, roundf(size / img.get_width()))) * img.get_width()
	var key := "%s %d" % [name, s]
	if not _icons.has(key):
		img = img.duplicate()   # headless, get_image() is the texture's own image, not a copy
		if img.is_compressed():
			img.decompress()
		img.resize(s * RES, s * RES * img.get_height() / img.get_width(), Image.INTERPOLATE_NEAREST)
		_icons[key] = ImageTexture.create_from_image(img)
	var sz := Vector2(_icons[key].get_size()) / RES
	c.draw_texture_rect(_icons[key], Rect2((Vector2(cx, cy) - sz / 2).round(), sz), false, Color(0.78, 0.74, 0.7, 0.5) if faded else Color.WHITE)


## A line or more of writing from baseline `y`, wrapped to `w`, at most `maxl` lines. Returns the baseline after it.
func para(s: String, x: float, y: float, w: float, size: float, k: Color, maxl := 3, bold := false) -> float:
	for l in wraps(s, w, size, bold).slice(0, maxl):
		text(l, x, y, size, k, bold)
		y += size * 1.25
	return y


## Numbered steps (nbSteps), a clear gap between them.
func steps(list: Array, left: float, y: float, right: float) -> float:
	for i in list.size():
		text("%d" % (i + 1), left, y, FS.head, PENCIL, true)
		y = para(list[i], left + 52, y, right - left - 52, FS.body, INK) + 24
	return y


## A button: an inked box with a label, right edge at `cx`. Returns its rect (page pixels) for the click map.
func button(label: String, cx: float, cy: float, armed: bool) -> Rect2:
	var w := tw(label, FS.small, true) + 30
	var r := Rect2(cx - w, cy - 38, w, 54)
	c.draw_rect(r, col(Color(RED, 0.12) if armed else Color(INK, 0.06)))
	var k := RED if armed else INK
	poly(PackedVector2Array([r.position + Vector2(2, 0), Vector2(r.end.x, r.position.y + 1), Vector2(r.end.x - 1, r.end.y),
		Vector2(r.position.x, r.end.y - 1), r.position + Vector2(2, 0)]), k, 2.5)
	text(label, r.position.x + 15, r.position.y + 39, FS.small, k, true)
	return r
