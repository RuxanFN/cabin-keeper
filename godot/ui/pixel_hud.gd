class_name PixelHud
extends RefCounted
## The pieces of the 2.0 HUD (hud.gd and friends): outlined lettering, pictures, chunky bars and the soft dark pool that
## comes up behind them over bright snow. No boards: everything floats. One art pixel is `PixelUi.px()` screen pixels;
## Silkscreen's own pixel is `PixelUi.text_px()`. Each HUD block rebuilds when `sizes()` changes (window or text size).

const DARK := PixelUi.OUTLINE
const FROST := Color("#8FB0CB")
static var _dot: ImageTexture
static var _sil := {}
static var _full := {}


static func sizes() -> Vector2i:
	return Vector2i(PixelUi.px(), PixelUi.text_px())


## How much larger than its art at `px()` the HUD is drawn: "HUD size" in the settings, where 100% is about as much of the
## picture on every screen as at 1440p (`px()` rounds down, so at 1080p and 4K it came out smaller), and never too big for its blocks to fit.
static func zoom() -> float:
	var win := Vector2((PixelUi.window if PixelUi.window else (Engine.get_main_loop() as SceneTree).root).size)
	var p := float(PixelUi.px())
	var normal := maxf(2.0, snappedf(minf(win.x / 800.0, win.y / 450.0), 0.5)) / p
	var fits := maxf(1.0, minf(win.x / 512.0, win.y / 288.0) / p)
	return minf(normal * float(GameState.settings.get("hud", 1.0)), fits)


## The screen as the HUD's blocks see it: they are laid out in this and drawn `zoom()` times as large (`fill`).
static func area(c: CanvasItem) -> Vector2:
	return c.get_viewport_rect().size / zoom()


## Every frame: `c` covers the screen at the HUD's size. Between whole sizes the art is smoothed, or its pixels come out uneven.
static func fill(c: Control) -> void:
	c.scale = Vector2.ONE * zoom()
	c.size = area(c)
	c.texture_filter = filter()


static func filter() -> CanvasItem.TextureFilter:
	return CanvasItem.TEXTURE_FILTER_NEAREST if is_equal_approx(zoom(), 1.0) else CanvasItem.TEXTURE_FILTER_LINEAR


## Silkscreen in `color` with a dark pixel outline.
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


## A big meter, 13 art pixels high: a hollowed log with snow lying on it (`hud_bar`, tools/bake_ui_art.py) and the fill inside.
static func log_bar(ci: CanvasItem, width: float, f: float, color: Color) -> void:
	var p := float(PixelUi.px())
	var w := floorf(width / p) * p
	PixelUi.draw_art(ci, "hud_bar", Rect2(0, 0, w / p, 13), 16, 12, 16, 1)
	var inner := Rect2(5 * p, 5 * p, w - 10 * p, 5 * p)
	for q in [0.25, 0.5, 0.75]:   # quarter marks cut in the hollow
		ci.draw_rect(Rect2(inner.position + Vector2(roundf(inner.size.x * q / p) * p, 3 * p), Vector2(p, 2 * p)), Color("#744A31"))
	_fill(ci, inner, f, color)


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


## The dark pool behind `c`, drawn by `c` itself (a child would be laid out by a container): its shader reads how bright
## the scene is there and stays clear over a dim one. `c` must draw nothing else.
static func backing(c: Control, spread := 18) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/hud_backing.gdshader")
	c.material = m
	c.draw.connect(func():
		if c.size.x <= 0.0 or c.size.y <= 0.0:
			return
		var p := PixelUi.px()
		var r := Rect2(Vector2.ZERO, c.size).grow(spread * p)
		var z := c.get_global_transform().get_scale().x
		m.set_shader_parameter("size", r.size * z)
		m.set_shader_parameter("art", p * z)
		c.draw_texture_rect(_white(), r, false))
	c.queue_redraw()


## The dark pixel outline and shadow under Silkscreen words at `at` (their first baseline), `tp` screen pixels thick.
static func rim(ci: CanvasItem, at: Vector2, s: String, size: int, tp: float, wide := -1) -> void:
	var f := PixelUi.pixel_font()
	ci.draw_multiline_string(f, at + Vector2(0, 2 * tp), s, HORIZONTAL_ALIGNMENT_LEFT, wide, size, -1, PixelUi.SHADOW)
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			if x != 0 or y != 0:
				ci.draw_multiline_string(f, at + Vector2(x, y) * tp, s, HORIZONTAL_ALIGNMENT_LEFT, wide, size, -1, DARK)


static func _white() -> Texture2D:
	if _dot == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_dot = ImageTexture.create_from_image(img)
	return _dot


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

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _ready() -> void:
		_measure()

	func _measure() -> void:
		_k = PixelHud.sizes()
		var tp := PixelUi.text_px()
		var f := PixelUi.pixel_font()
		var m := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, _wide(), 8 * tp)
		m.y += 5.0 * tp - f.get_height(8 * tp)   # the last line only as tall as its capitals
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
		var tp := float(PixelUi.text_px())
		var at := Vector2(tp, 6.0 * tp)   # the baseline: one pixel of outline, five of capital
		PixelHud.rim(self, at, text, int(8 * tp), tp, _wide())
		draw_multiline_string(PixelUi.pixel_font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, _wide(), int(8 * tp), -1, color)
