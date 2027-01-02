class_name PixelHud
extends RefCounted
## The pieces of the 2.0 HUD (hud.gd and friends): lettering, pictures and bars straight on the scene, no boxes (Kevin, 2026-12-29).
## A block is laid out at `PixelUi.px()` screen pixels an art pixel, like a page, and drawn `zoom()` times as large, which makes its art
## pixel `pixel()`: smaller than a page's, and not always whole (the 75% size). `rimmed` gives everything under it one thin dark edge and a soft shade, so
## it reads over snow as well as over a dim room. Each block rebuilds when `sizes()` changes (window, text or HUD size).

const DARK := PixelUi.OUTLINE
const FROST := Color("#8FB0CB")
const TROUGH := Color("#3A2A2E")
const SHADE := Color("#5E3A27")          ## the line under big letters
const BASELINE := Color("#24150F")       ## the shadow the hands' pictures stand on, left out here
const MARGIN := 14                       ## art pixels between the HUD and the screen's edge
static var _glyphs := {}
static var _clean := {}
static var _sil := {}
static var _full := {}


## Changes when a block must be built again.
static func sizes() -> Vector2i:
	return Vector2i(PixelUi.px(), roundi(pixel() * 100.0))


## Screen pixels per art pixel of the HUD at 100%: 2 at 1080p, 3 at 1440p, 4 at 4K. "HUD size" in the settings is a true share of that below 100%
## (75%, the default: 1.5, 2.25, 3) and adds half a pixel a step above it.
static func pixel() -> float:
	var win := (PixelUi.window if PixelUi.window else (Engine.get_main_loop() as SceneTree).root).size
	var k := maxi(2, mini(win.x / 850, win.y / 480))
	var fits := maxi(k, mini(win.x / 420, win.y / 230))
	var size := float(GameState.settings.get("hud", 1.0))
	return clampf(roundi(k * PixelUi._text_k()) * minf(size, 1.0) + maxf(size - 1.0, 0.0) * 2.0, 1.0, fits)


static func zoom() -> float:
	return pixel() / PixelUi.px()


## The screen as the HUD's blocks see it: they are laid out in this and drawn `zoom()` times as large (`fill`).
static func area(c: CanvasItem) -> Vector2:
	return c.get_viewport_rect().size / zoom()


## Every frame: `c` covers the screen at the HUD's size.
static func fill(c: Control) -> void:
	c.scale = Vector2.ONE * zoom()
	c.size = area(c)
	c.texture_filter = filter()
	if c.get_parent() is CanvasGroup:
		c.get_parent().material.set_shader_parameter("art", pixel())


## Nearest on whole pixels; between them it would draw some art pixels wider than others, so those are smoothed.
static func filter() -> CanvasItem.TextureFilter:
	return CanvasItem.TEXTURE_FILTER_NEAREST if is_equal_approx(pixel(), roundf(pixel())) else CanvasItem.TEXTURE_FILTER_LINEAR


## Words in `color`, with a dark pixel outline where nothing round them is `rimmed`.
static func text(s: String, color := PixelUi.CREAM) -> Words:
	var w := Words.new()
	w.color = color
	w.text = s
	return w


## `assets/px/<name>.png` (or a ui/pixel one) at art size, its own empty border trimmed.
static func picture(name: String) -> TextureRect:
	var r := TextureRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	r.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	r.texture = PixelUi.icon(name)
	return r


## The whole `assets/px/<name>.png` at art size, its empty border kept, so a row of them stands on one line.
static func full(name: String) -> TextureRect:
	var id := "%s:%d" % [name, PixelUi.px()]
	if not _full.has(id):
		var img := (load("res://assets/px/%s.png" % name) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.resize(img.get_width() * PixelUi.px(), img.get_height() * PixelUi.px(), Image.INTERPOLATE_NEAREST)
		_full[id] = ImageTexture.create_from_image(img)
	var r := picture("coin")
	r.texture = _full[id]
	return r


static func picture_of(t: Texture2D) -> TextureRect:
	var r := picture("coin")
	r.texture = t
	return r


## The picture `name` filled in one colour, for an edge round it.
static func silhouette(name: String, color: Color, whole := false) -> Texture2D:
	var id := "%s:%s:%d:%s" % [name, color.to_html(), PixelUi.px(), whole]
	if not _sil.has(id):
		var img: Image
		if whole:
			var r := full(name)
			img = r.texture.get_image()
			r.free()
		else:
			img = PixelUi.icon(name).get_image()
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0.0:
					img.set_pixel(x, y, color)
		_sil[id] = ImageTexture.create_from_image(img)
	return _sil[id]


## A picture that stands in a square of `art` pixels, so a column of them lines up.
static func cell(name: String, art: int) -> TextureRect:
	var r := picture(name)
	r.custom_minimum_size = Vector2(art, art) * PixelUi.px()
	return r


static func row(sep: int) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", sep * PixelUi.px())
	return h


static func column(sep: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", sep * PixelUi.px())
	return v


## A key cap, as in the menus.
static func key(t: String) -> PanelContainer:
	var k := PixelUi.key(t)
	k.small = true
	k.paint()
	k.theme = PixelUi.theme()
	return k


## A chunky bar `r` (screen pixels, on the art grid) drawn on `ci`: dark trough, the fill lit along its top and shaded
## along its foot, outlined, a thin shadow under it.
static func bar(ci: CanvasItem, r: Rect2, f: float, color: Color) -> void:
	var p := float(PixelUi.px())
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	ci.draw_rect(Rect2(x + p, y + h, w - p, p), PixelUi.SHADOW)
	ci.draw_rect(Rect2(x + p, y, w - 2 * p, h), DARK)
	ci.draw_rect(Rect2(x, y + p, w, h - 2 * p), DARK)
	var inner := Rect2(x + p, y + p, w - 2 * p, h - 2 * p)
	ci.draw_rect(inner, Color("#5A4238"))
	ci.draw_rect(Rect2(inner.position, Vector2(inner.size.x, p)), Color("#3A2821"))
	_fill(ci, inner, f, color)


## A big meter, 13 art pixels high: a dark round-ended trough on rows 4 to 10 and the fill on rows 5 to 9.
static func log_bar(ci: CanvasItem, width: float, f: float, color: Color) -> void:
	var p := float(PixelUi.px())
	var w := floorf(width / p)
	for row in [[4, 6], [5, 5], [6, 4], [7, 4], [8, 4], [9, 5], [10, 6]]:
		ci.draw_rect(Rect2(row[1] * p, row[0] * p, (w - 2 * row[1]) * p, p), TROUGH)
	_fill(ci, Rect2(5 * p, 5 * p, (w - 10) * p, 5 * p), f, color)


## What is in a bar: warm light along the top, cooler shade at the foot, a gloss by its start and a bright end.
static func _fill(ci: CanvasItem, inner: Rect2, f: float, color: Color) -> void:
	var p := float(PixelUi.px())
	var fw := roundf(inner.size.x * clampf(f, 0.0, 1.0) / p) * p
	if fw <= 0.0:
		return
	var at := inner.position
	var rows := roundi(inner.size.y / p)
	var hi := color.lerp(Color("#FFF8E0"), 0.6)
	var lit := color.lerp(Color("#FFE7A8"), 0.3)
	ci.draw_rect(Rect2(at, Vector2(fw, inner.size.y)), color)
	ci.draw_rect(Rect2(at, Vector2(fw, p)), lit)
	if rows >= 3:
		ci.draw_rect(Rect2(at + Vector2(0, (rows - 1) * p), Vector2(fw, p)), color.lerp(Color("#5A1E2A"), 0.42))
	if rows >= 5:
		ci.draw_rect(Rect2(at + Vector2(0, (rows - 2) * p), Vector2(fw, p)), color.lerp(Color("#5A1E2A"), 0.18))
		if fw >= 12 * p:
			ci.draw_rect(Rect2(at + Vector2(2 * p, p), Vector2(5 * p, p)), hi)
			ci.draw_rect(Rect2(at + Vector2(8 * p, p), Vector2(p, p)), hi)
	ci.draw_rect(Rect2(at + Vector2(fw - p, 0), Vector2(p, (rows - 1) * p)), hi)


## The dark pixel outline and shadow under Silkscreen words at `at` (their first baseline), `tp` screen pixels thick.
static func rim(ci: CanvasItem, at: Vector2, s: String, size: int, tp: float, wide := -1) -> void:
	var f := PixelUi.pixel_font()
	ci.draw_multiline_string(f, at + Vector2(0, 2 * tp), s, HORIZONTAL_ALIGNMENT_LEFT, wide, size, -1, PixelUi.SHADOW)
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			if x != 0 or y != 0:
				ci.draw_multiline_string(f, at + Vector2(x, y) * tp, s, HORIZONTAL_ALIGNMENT_LEFT, wide, size, -1, DARK)


## Everything put under the group this adds to `parent` gets a thin dark edge and a soft shade behind it (shaders/hud_rim.gdshader).
## `margin`: screen pixels past the blocks' own rects that still show; what is drawn further out is cut off.
static func rimmed(parent: Node, margin := 48.0) -> CanvasGroup:
	var g := Rim.new()
	g.fit_margin = margin
	g.clear_margin = margin
	g.use_mipmaps = true
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/hud_rim.gdshader")
	g.material = m
	parent.add_child(g)
	return g


class Rim extends CanvasGroup:
	func _process(_dt: float) -> void:   # with nothing shown in it, it still copied and shaded its piece of the screen
		visible = get_children().any(func(c: Node) -> bool: return c is CanvasItem and c.visible)


# --- drawing by hand, in art pixels -----------------------------------------------------------------

static func wide(s: String) -> int:
	return roundi(PixelUi.pixel_font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x) - 1


## Small words with the top of their capitals at `at`. `align` -1 left, 0 middle, 1 right. Returns their width.
static func say(ci: CanvasItem, at: Vector2, s: String, color: Color, align := -1) -> int:
	var k := PixelUi.px()
	var w := wide(s)
	var x := at.x - (0 if align < 0 else w if align > 0 else w / 2)
	for d in [1, 0]:
		ci.draw_string(PixelUi.pixel_font(), Vector2(x, at.y + 7 + d) * k, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8 * k, Color(PixelUi.PAGE_EDGE, color.a) if d else color)
	return w


## The logo's letters twice as tall (14 rows), for a clock or a purse.
static func big(ci: CanvasItem, at: Vector2, s: String, gold := false, align := -1) -> int:
	var k := PixelUi.px()
	s = s.to_upper()
	var w := PixelUi.width(s) * 2
	var x := at.x - (0 if align < 0 else w if align > 0 else w / 2) - 1
	for pass_ in 2:
		var cx := x
		for ch in s:
			if not PixelUi.BIG.has(ch):
				continue
			if ch != " ":
				ci.draw_texture(_glyph(ch, gold, pass_ == 0), Vector2(cx, at.y - pass_) * k)
			cx += PixelUi.width(ch) * 2 + 2
	return w


static func _glyph(ch: String, gold: bool, shade: bool) -> Texture2D:
	var id := "%s%s%s%d" % [ch, gold, shade, PixelUi.px()]
	if not _glyphs.has(id):
		_glyphs[id] = PixelUi.big_letters(ch, SHADE if shade else PixelUi.GOLD if gold else PixelUi.CREAM, SHADE if shade else PixelUi.GOLD_HI if gold else PixelUi.CREAM_HI, Color.TRANSPARENT)
	return _glyphs[id]


## The picture `name` without the shadow it stands on, its empty border trimmed; `dim` for what is not in hand.
static func clean(name: String, dim := false) -> Texture2D:
	var id := "%s%s%d" % [name, dim, PixelUi.px()]
	if not _clean.has(id):
		var own := PixelUi.ART % name
		var img := PixelUi._image(own if ResourceLoader.exists(own) else "res://assets/px/%s.png" % name)
		img = img.duplicate()
		img.convert(Image.FORMAT_RGBA8)
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a < 0.98 or c.is_equal_approx(BASELINE):
					img.set_pixel(x, y, Color.TRANSPARENT)
				elif dim:
					img.set_pixel(x, y, c.lerp(Color("#3C2C32"), 0.16))
		_clean[id] = PixelUi._scaled(img.get_region(img.get_used_rect()))
	return _clean[id]


## It drawn with its middle at `at`.
static func put(ci: CanvasItem, name: String, at: Vector2, dim := false) -> void:
	var k := PixelUi.px()
	var t := clean(name, dim)
	ci.draw_texture(t, (at - (t.get_size() / k / 2.0).floor()) * k)


class Words extends Control:
	var text := "":
		set(v):
			if v != text:
				text = v
				_measure()
	var color := PixelUi.CREAM:
		set(v):
			color = v
			queue_redraw()
	var wrap := 0   ## art pixels; a line wider than this wraps
	var _k := Vector2i.ZERO
	var _bare := false   ## under a `rimmed`, which edges it

	func _enter_tree() -> void:
		var n := get_parent()
		while n and not n is CanvasGroup:
			n = n.get_parent()
		_bare = n != null

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _ready() -> void:
		_measure()

	func _measure() -> void:
		_k = PixelHud.sizes()
		var tp := PixelUi.px()
		var f := PixelUi.pixel_font()
		var m := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, _wide(), 8 * tp)
		m.y += 7.0 * tp - f.get_height(8 * tp)   # the last line only as tall as its capitals
		custom_minimum_size = Vector2(ceilf(m.x) + 2 * tp, ceilf(m.y) + 2 * tp) if text != "" else Vector2.ZERO
		update_minimum_size()
		queue_redraw()

	func _wide() -> int:
		return wrap * PixelUi.px() if wrap > 0 else -1

	func _process(_dt: float) -> void:
		if _k != PixelHud.sizes():
			_measure()

	func _draw() -> void:
		if text == "":
			return
		var tp := float(PixelUi.px())
		var at := Vector2(tp, 8.0 * tp)   # the baseline: one pixel of outline, seven of capital
		if _bare:
			draw_multiline_string(PixelUi.pixel_font(), at + Vector2(0, tp), text, HORIZONTAL_ALIGNMENT_LEFT, _wide(), int(8 * tp), -1, SHADE)
		else:
			PixelHud.rim(self, at, text, int(8 * tp), tp, _wide())
		draw_multiline_string(PixelUi.pixel_font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, _wide(), int(8 * tp), -1, color)
