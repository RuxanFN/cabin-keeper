class_name UiStyle
extends RefCounted
## 1.0's UI look, in one place, so every ported panel matches it (see PORT.md "UI parity").
## 1.0 CSS: --f-pixel is Silkscreen (titles, names, keys, hints), --f-ui is Nunito (body text, mostly weight 800), and
## --glow is `0 1px 0 rgba(46,30,26,.95), 0 0 2px rgba(46,30,26,.9), 0 2px 10px rgba(20,10,6,.65)`. Godot has no blurred
## text shadow: glow() gives a 2px dark outline (the first two layers) and a soft dropped halo (the third).

const PIXEL := "res://assets/fonts/silkscreen-latin-400-normal.woff2"
const UI_800 := "res://assets/fonts/nunito-latin-800-normal.woff2"
const UI_800_I := "res://assets/fonts/nunito-latin-800-italic.woff2"
const UI_700 := "res://assets/fonts/nunito-latin-700-normal.woff2"

const CREAM := Color("#FFF6E8")
const CREAM_2 := Color("#F3E3CC")
const GOLD := Color("#FFD27A")
const BAR := Color("#2E1E1A")

static var _cache := {}


## A font, with 1.0's letter-spacing in em (CSS letter-spacing) applied at `size` px.
static func font(path: String, size := 16, spacing_em := 0.0) -> Font:
	var k := "%s|%d|%.3f" % [path, size, spacing_em]
	if not _cache.has(k):
		var f: Font = load(path)
		if spacing_em != 0.0:
			var v := FontVariation.new()
			v.base_font = f
			v.spacing_glyph = roundi(spacing_em * size)
			f = v
		_cache[k] = f
	return _cache[k]


## 1.0 `text-shadow: var(--glow)` on a Label or Button.
static func glow(c: Control) -> void:
	c.add_theme_color_override("font_outline_color", Color(0.18, 0.12, 0.1, 0.7))
	c.add_theme_constant_override("outline_size", 3)
	c.add_theme_color_override("font_shadow_color", Color(0.08, 0.04, 0.02, 0.3))
	c.add_theme_constant_override("shadow_offset_x", 0)
	c.add_theme_constant_override("shadow_offset_y", 2)
	c.add_theme_constant_override("shadow_outline_size", 12)


## A Label in 1.0's style: font path, px size, colour, CSS letter-spacing, glow on.
static func label(path: String, size: int, col: Color, spacing_em := 0.0, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.horizontal_alignment = align
	l.add_theme_font_override("font", font(path, size, spacing_em))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	glow(l)
	return l


## 1.0's soft dark pool behind floating text (`.convo::before`: a radial gradient, .55 in the middle to 0 at 72%).
static func backdrop() -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 0.72])
	g.colors = PackedColorArray([Color(0.055, 0.035, 0.024, 0.55), Color(0.055, 0.035, 0.024, 0.28), Color(0.055, 0.035, 0.024, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.6)
	t.fill_to = Vector2(1.4, 0.6)   # CSS farthest-corner: rx .9 of the box from (.5, .6)
	t.width = 256
	t.height = 128
	var r := TextureRect.new()
	r.texture = t
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
