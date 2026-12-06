class_name NbInk
extends RefCounted
## Pen and paper for the notebook's pages (1.0 "The keeper's notebook": the canvas helpers nbRule, nbWrap, nbBox, nbTick,
## nbSprite, nbTitle, nbHead...). One NbInk wraps the CanvasItem a page is drawn on; all numbers are 1.0's, in page
## pixels (768 x 1076, rendered at RES x). Text is written from its baseline, like canvas fillText.

const W := 768
const H := 1076
const RES := 2
const TOP := 158
const LH := 62
const ROWS := 13
const FS := {"title": 54, "head": 42, "body": 37, "small": 28}   ## NB_FS
const INK := Color("1F2642")
const BROWN := Color("4A2C1C")
const PENCIL := Color(56.0 / 255.0, 50.0 / 255.0, 46.0 / 255.0, 0.95)
const RED := Color("A23A30")
## NB_FONT: 1.0 asks for a handwriting face. SystemFont takes the first of these the machine has, else Godot's default.
const FACES := ["Segoe Print", "Ink Free", "Bradley Hand", "Comic Sans MS"]

static var _fonts := {}

var c: CanvasItem
var alpha := 1.0   ## a line being written in fades up (1.0 clips it left to right)


func _init(canvas_item: CanvasItem) -> void:
	c = canvas_item


static func font(bold := false) -> Font:
	if not _fonts.has(bold):
		var f := SystemFont.new()
		f.font_names = PackedStringArray(FACES)
		f.font_weight = 600 if bold else 400
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_fonts[bold] = f
	return _fonts[bold]


## nbRule(k): the baseline for writing on row k (row 0 is the second ruled line: the first is left clear under the title).
static func rule(k: int) -> float:
	return TOP + (k + 1) * LH - 10


## nbWob(key): a stable little wobble per line, 0..1, so the writing is not machine-straight.
static func wob(key: String) -> float:
	var h := 0
	for i in key.length():
		h = (h * 31 + key.unicode_at(i)) & 0xFFFFFFFF
	return float(h % 1000) / 1000.0


static func margins(side: int) -> Vector2:   ## nbMargins: a wide outer margin, where the thumbs rest
	return Vector2(114, W - 80) if side == 0 else Vector2(124, W - 96)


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


## The page's title above the first ruled line, underlined once by hand; an aside in pencil on the right (nbTitle).
func title(s: String, side: int, sub := "") -> void:
	var m := margins(side)
	var w := wob(s)
	text(s, m.x, 120, FS.title, BROWN, true)
	var t := tw(s, FS.title, true)
	poly(quad(Vector2(m.x, 134), Vector2(m.x + t / 2, 140 + w * 4), Vector2(m.x + t + 10, 131)), Color(0.29, 0.17, 0.11, 0.6), 3)
	if sub != "":
		text(sub, m.y, 120, FS.small, PENCIL, false, 2)


func head(s: String, left: float, y: float, w: float) -> void:   ## nbHead
	text(s, left, y, FS.head, BROWN, true)
	var t := tw(s, FS.head, true)
	line(Vector2(left - 2, y + 7), Vector2(left + t + 6, y + 5 + w * 3), Color(0.29, 0.17, 0.11, 0.45), 2.5)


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


func arrow(cx: float, cy: float) -> void:   ## nbArrow
	poly(quad(Vector2(cx - 14, cy + 1), Vector2(cx - 4, cy - 2), Vector2(cx + 10, cy), 8), RED, 3)
	poly(PackedVector2Array([Vector2(cx + 2, cy - 7), Vector2(cx + 11, cy), Vector2(cx + 2, cy + 7)]), RED, 3)


func snowflake(cx: float, cy: float, r: float) -> void:   ## nbSnowflake
	var k := Color(80 / 255.0, 110 / 255.0, 150 / 255.0, 0.55)
	for i in 6:
		var a := i * PI / 3.0
		var e := Vector2(cx, cy) + Vector2(cos(a), sin(a)) * r
		line(Vector2(cx, cy), e, k, 2.5)
		var m := Vector2(cx, cy) + Vector2(cos(a), sin(a)) * r * 0.6
		line(m, m + Vector2(cos(a + 0.7), sin(a + 0.7)) * r * 0.3, k, 2.5)
		line(m, m + Vector2(cos(a - 0.7), sin(a - 0.7)) * r * 0.3, k, 2.5)


func pine(cx: float, cy: float, h: float) -> void:   ## nbPine
	var k := Color(70 / 255.0, 110 / 255.0, 70 / 255.0, 0.55)
	var p := PackedVector2Array([
		Vector2(cx, cy - h), Vector2(cx - h * .32, cy - h * .45), Vector2(cx - h * .12, cy - h * .48), Vector2(cx - h * .45, cy),
		Vector2(cx + h * .45, cy), Vector2(cx + h * .12, cy - h * .48), Vector2(cx + h * .32, cy - h * .45), Vector2(cx, cy - h)])
	poly(p, k, 2.5)
	line(Vector2(cx, cy), Vector2(cx, cy + h * .22), k, 2.5)


## nbSprite: a pixel sprite from the game's own set (assets/px), a whole number of paper pixels per sprite pixel so it stays crisp.
## A sprite as a texture made in code: the page canvases are drawn once inside a SubViewport, where an imported texture that has
## not been on screen yet can draw as a blank white square (the carrot, turnip and barley on the Recipes page).
static var _sprites := {}


static func _sprite_tex(path: String) -> Texture2D:
	if not _sprites.has(path):
		_sprites[path] = ImageTexture.create_from_image((load(path) as Texture2D).get_image())
	return _sprites[path]


func sprite(name: String, cx: float, cy: float, size: float, faded := false) -> void:
	var path := "res://assets/px/%s.png" % name
	if not ResourceLoader.exists(path):
		return
	var t := _sprite_tex(path)
	var s: float = maxf(1.0, roundf(size / t.get_width())) * t.get_width()
	var tint := Color(0.78, 0.74, 0.7, 0.5) if faded else Color.WHITE   # 1.0: .5 alpha, grayscale + sepia
	tint.a *= alpha
	c.draw_texture_rect(t, Rect2(roundf(cx - s / 2), roundf(cy - s / 2), s, s), false, tint)


## nbSteps: numbered steps, one ruled line each (a long one runs on); smaller writing if they would run off the page.
func steps(list: Array, left: float, right: float, row: int) -> int:
	var fs: float = FS.body * 0.86
	while fs > 22 and row + list.reduce(func(n, st): return n + wraps(st, right - left - 44, fs, true).size(), 0) > ROWS:
		fs -= 1
	for i in list.size():
		var lines: Array = wraps(list[i], right - left - 44, fs, true)
		text("%d." % (i + 1), left, rule(row), fs, BROWN, true)
		for j in lines.size():
			text(lines[j], left + 40, rule(row + j), fs, INK, true)
		row += lines.size()
	return row


func red_note(s: String, left: float, right: float, row: int) -> int:   ## nbRedNote
	var l: Array = wraps(s, right - left, FS.small)
	for i in l.size():
		text(l[i], left, rule(row + i), FS.small, RED)
	return row + l.size()


func pencil(s: String, left: float, right: float, row: int, maxl := 3) -> int:   ## nbPencil
	var l: Array = wraps(s, right - left, FS.small).slice(0, maxl)
	for i in l.size():
		text(l[i], left, rule(row + i), FS.small, PENCIL)
	return row + l.size()


func locked(s: String, left: float, right: float, row: int) -> int:   ## nbLocked: "not learned yet" in a dashed box
	var l: Array = wraps(s, right - left - 30, FS.small)
	var top := rule(row) - 34
	var h: float = l.size() * LH - 4.0
	var r := Rect2(left - 6, top, right - left + 6, h)
	var k := Color(0.29, 0.17, 0.11, 0.55)
	c.draw_dashed_line(r.position, Vector2(r.end.x, r.position.y), col(k), 2.5, 9.0)
	c.draw_dashed_line(Vector2(r.end.x, r.position.y), r.end, col(k), 2.5, 9.0)
	c.draw_dashed_line(r.end, Vector2(r.position.x, r.end.y), col(k), 2.5, 9.0)
	c.draw_dashed_line(Vector2(r.position.x, r.end.y), r.position, col(k), 2.5, 9.0)
	for i in l.size():
		text(l[i], left + 12, rule(row + i), FS.small, BROWN)
	return row + l.size()


## A button: an inked box with a label, right edge at `cx`. Returns its rect (page pixels) for the click map.
func button(label: String, cx: float, cy: float, armed: bool) -> Rect2:
	var w := tw(label, FS.small, true) + 30
	var r := Rect2(cx - w, cy - 32, w, 44)
	c.draw_rect(r, col(Color(0.635, 0.227, 0.188, 0.12) if armed else Color(0.47, 0.35, 0.2, 0.08)))
	var k := RED if armed else INK
	poly(PackedVector2Array([r.position + Vector2(2, 0), Vector2(r.end.x, r.position.y + 1), Vector2(r.end.x - 1, r.end.y),
		Vector2(r.position.x, r.end.y - 1), r.position + Vector2(2, 0)]), k, 2.5)
	text(label, r.position.x + 15, r.position.y + 31, FS.small, k, true)
	return r
