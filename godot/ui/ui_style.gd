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
const GOLD_PALE := Color("#FFE3A3")
const AMBER := Color("#FFC98A")
const CREAM_DIM := Color("#E9DAC6")
const BAR := Color("#2E1E1A")

const PIXEL_EMBOLDEN := 0.4
static var _cache := {}


## A font, with 1.0's letter-spacing in em (CSS letter-spacing) applied at `size` px.
static func font(path: String, size := 16, spacing_em := 0.0) -> Font:
	var k := "%s|%d|%.3f" % [path, size, spacing_em]
	if not _cache.has(k):
		var f: Font = load(path)
		if spacing_em != 0.0 or path == PIXEL:
			var v := FontVariation.new()
			v.base_font = f
			v.spacing_glyph = roundi(spacing_em * size)
			if path == PIXEL:
				v.variation_embolden = PIXEL_EMBOLDEN   # Chrome's grey antialiasing and gamma make Silkscreen read heavier than Godot's
			f = v
		_cache[k] = f
	return _cache[k]


## For key caps: Godot's Silkscreen sits low in its line, so this draws it higher without changing the line's height.
static func lifted(f: Font, size: int) -> Font:
	var v := FontVariation.new()
	if f is FontVariation:
		v = f.duplicate()
	else:
		v.base_font = f
	v.spacing_top = -roundi(size * 0.25)
	v.spacing_bottom = roundi(size * 0.25)
	return v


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


## CSS `--u` at the current window: min(1vw, 1.72vh). 12.384 at 1280x720. Every `.title`/`.gm` size is a multiple of it.
static func u() -> float:
	var sz := DisplayServer.window_get_size()
	return minf(sz.x * 0.01, sz.y * 0.0172)


## A text shadow that is one hard offset copy only (`text-shadow: 0 1px 0 col`): no outline, no halo.
static func shadow_only(c: Control, col: Color, dy := 1) -> void:
	c.add_theme_constant_override("outline_size", 0)
	c.add_theme_color_override("font_shadow_color", col)
	c.add_theme_constant_override("shadow_offset_x", 0)
	c.add_theme_constant_override("shadow_offset_y", dy)
	c.add_theme_constant_override("shadow_outline_size", 0)


## A rounded rect filled with a top-to-bottom gradient (CSS `linear-gradient(180deg, a, b)` with `border-radius: r`).
static func draw_round_gradient(ci: CanvasItem, rect: Rect2, r: float, a: Color, b: Color) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var corners := [[Vector2(rect.end.x - r, rect.position.y + r), -PI / 2], [Vector2(rect.end.x - r, rect.end.y - r), 0.0],
		[Vector2(rect.position.x + r, rect.end.y - r), PI / 2], [Vector2(rect.position.x + r, rect.position.y + r), PI]]
	for c in corners:
		for i in 7:
			var an: float = c[1] + (PI / 2) * i / 6.0
			var p: Vector2 = c[0] + Vector2(cos(an), sin(an)) * r
			pts.append(p)
			cols.append(a.lerp(b, clampf((p.y - rect.position.y) / maxf(rect.size.y, 1.0), 0.0, 1.0)))
	ci.draw_polygon(pts, cols)


## A radial wash over the whole parent (see shaders/ui_wash.gdshader). Returns the ColorRect so the caller can set uniforms.
static func wash(center: Vector2, radii: Vector2, c0: Color, c1: Color, c2: Color, s1: float, s2 := 1.0) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ui_wash.gdshader")
	m.set_shader_parameter("center", center)
	m.set_shader_parameter("radii", radii)
	m.set_shader_parameter("c0", c0)
	m.set_shader_parameter("c1", c1)
	m.set_shader_parameter("c2", c2)
	m.set_shader_parameter("s1", s1)
	m.set_shader_parameter("s2", s2)
	r.material = m
	return r


## Puts a label in a box of exactly the CSS line height, so Godot's taller font metrics do not push the layout down.
static func fit_line(l: Label, h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(l)
	return c


## `scrollbar-width: thin; scrollbar-color: rgba(255,201,138,.35) transparent` on a ScrollContainer.
static func amber_scroll(sc: ScrollContainer) -> void:
	var bar := sc.get_v_scroll_bar()
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(1, 0.788, 0.541, 0.35)
	grab.set_corner_radius_all(3)
	for k in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(k, grab)
	bar.add_theme_stylebox_override("scroll", StyleBoxEmpty.new())
	bar.custom_minimum_size.x = 8


## `.gkick`: the small amber pixel line with a 26x2 rule either side. `clamp(11, .9u, 15)`, ls .2em, caps.
static func gkick(text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label(PIXEL, roundi(clampf(u() * 0.9, 11, 15)), AMBER, 0.2)
	l.text = text.to_upper()
	h.add_child(rule())
	var ksz := roundi(clampf(u() * 0.9, 11, 15))
	var f := font(PIXEL, ksz, 0.2)
	l.add_theme_constant_override("line_spacing", roundi(ksz * 1.35 - f.get_height(ksz)))   # line-height 1.35, not the font's own
	h.add_child(l)
	h.add_child(rule())
	h.set_meta("label", l)
	return h


static func rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(AMBER, 0.8)
	r.custom_minimum_size = Vector2(26, 2)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## `.gtitle`: Silkscreen clamp(26, 3.1u, 54), ls .06em, cream with a hard #2E1E1A drop and a dark halo.
static func gtitle(text: String) -> Control:
	var l := label(PIXEL, roundi(clampf(u() * 3.1, 26, 54)), CREAM, 0.06)
	l.text = text.to_upper()
	l.add_theme_color_override("font_outline_color", BAR)
	l.add_theme_constant_override("outline_size", 3)
	l.add_theme_color_override("font_shadow_color", Color(0.04, 0.02, 0.012, 0.6))
	l.add_theme_constant_override("shadow_offset_y", 6)
	l.add_theme_constant_override("shadow_outline_size", 10)
	return fit_line(l, roundi(clampf(u() * 3.1, 26, 54)) * 1.1)   # line-height 1.1


## `kbd` in a menu (`.tkeylist kbd`): Silkscreen 11, cream on rgba(255,246,232,.1), 1.5px rgba(255,246,232,.55) border (3px at the
## bottom), radius 5, padding 3 5 2.
static func kbd(text: String, size := 11, pad := Vector4(5, 3, 5, 2)) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 0.965, 0.91, 0.1)
	sb.border_color = Color(1, 0.965, 0.91, 0.55)
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 3
	sb.set_corner_radius_all(5)
	sb.content_margin_left = pad.x - 0.5
	sb.content_margin_top = pad.y - 0.5
	sb.content_margin_right = pad.z - 0.5
	sb.content_margin_bottom = pad.w - 1.5
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", lifted(font(PIXEL, size), size))
	l.add_theme_font_size_override("font_size", size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", CREAM)
	l.add_theme_constant_override("line_spacing", roundi(size - font(PIXEL, size).get_height(size)))   # `font: 11px/1`
	p.add_child(l)
	return p
