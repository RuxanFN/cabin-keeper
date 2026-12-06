class_name CatMeter
extends Control
## The pick-up bar, copied from 1.0's `#mgMeter` (CSS `.mg`, kind `cat`): 240 px wide, centred, 66 px under the middle of the
## screen. A row of the cat icon (`MG_ICONS.cat`, 22 px) and the track (`.track`: 14 px + 2 px border, pill, cream border at .85,
## dark fill at .4; `.fill`: brown gradient), then the label (`.mlabel`: Silkscreen 11 px, .05em, cream, glow, 6 px gap, the E as `kbd`).
## Built from Controls; Silkscreen is right here (it is a hint with a key), Nunito is for body text.

const W := 240.0
var _fill: Control
var _track_w := 210.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_CENTER)   # .mg: left 50%, top calc(50% + 66px), translateX(-50%)
	position = Vector2(-W / 2.0, 66.0)
	size = Vector2(W, 40)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var track := Panel.new()   # .track
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(.18, .12, .102, .4)
	sb.border_color = Color(1, .965, .91, .85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(99)
	sb.shadow_color = Color(0, 0, 0, .5)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0, 1)
	track.add_theme_stylebox_override("panel", sb)
	track.position = Vector2(30, 2)   # icon 22 + gap 8; the row is 22 tall, the track 18
	track.size = Vector2(_track_w, 18)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(track)
	var clip := Control.new()
	clip.clip_contents = true
	clip.position = Vector2(2, 2)
	clip.size = Vector2(_track_w - 4, 14)
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(clip)
	var g := Gradient.new()   # .fill: linear-gradient(#9A5A36, #6E3A22)
	g.set_color(0, Color("#9A5A36"))
	g.set_color(1, Color("#6E3A22"))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 14
	_fill = TextureRect.new()
	_fill.texture = gt
	_fill.stretch_mode = TextureRect.STRETCH_SCALE
	_fill.size = Vector2(0, 14)
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(_fill)
	var row := HBoxContainer.new()   # .mlabel: "Keep holding [E] to pick her up"
	row.add_theme_constant_override("separation", 0)
	row.position = Vector2(0, 26)
	row.size = Vector2(W, 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	row.add_child(_text("Keep holding "))
	var kbd := PanelContainer.new()   # kbd: paper, 1.5 px ink-2 border (3 px under), radius 5; .mg .mlabel kbd: 9 px, 0 4px, margin 0 2px
	var ks := StyleBoxFlat.new()
	ks.bg_color = Color("#F6F0E4")
	ks.border_color = Color("#6E5D55")
	ks.border_width_left = 2
	ks.border_width_right = 2
	ks.border_width_top = 2
	ks.border_width_bottom = 3
	ks.set_corner_radius_all(5)
	ks.content_margin_left = 4
	ks.content_margin_right = 4
	ks.content_margin_top = 1
	ks.content_margin_bottom = 0
	kbd.add_theme_stylebox_override("panel", ks)
	kbd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var e := Label.new()
	e.text = "E"
	e.add_theme_font_override("font", UiStyle.font(UiStyle.PIXEL, 9))
	e.add_theme_font_size_override("font_size", 9)
	e.add_theme_color_override("font_color", Color("#33241F"))
	kbd.add_child(e)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 2)
	m.add_theme_constant_override("margin_right", 2)
	m.add_child(kbd)
	row.add_child(m)
	row.add_child(_text(" to pick her up"))


func _text(t: String) -> Label:
	var l := UiStyle.label(UiStyle.PIXEL, 11, Color("#FFF6E8"), .05)
	l.text = t
	return l


## 0..1 of the hold.
func set_fill(f: float) -> void:
	_fill.size.x = (_track_w - 4) * clampf(f, 0.0, 1.0)


func _draw() -> void:   # MG_ICONS.cat: an orange cat, 24-unit viewBox scaled to 22 px, ink outline 1.4
	var k := 22.0 / 24.0
	var fur := Color("#E08A3C")
	var ink := Color("#33241F")
	var body := PackedVector2Array([Vector2(5, 20), Vector2(5.4, 15.5), Vector2(7.2, 11.6), Vector2(12, 10), Vector2(16.8, 11.6), Vector2(18.6, 15.5), Vector2(19, 20)])
	var ears := [PackedVector2Array([Vector2(7, 11), Vector2(6, 5), Vector2(10, 9)]), PackedVector2Array([Vector2(17, 11), Vector2(18, 5), Vector2(14, 9)])]
	for poly in [body] + ears:
		var p := PackedVector2Array()
		for v in poly:
			p.append(v * k)
		draw_colored_polygon(p, fur)
		p.append(p[0])
		draw_polyline(p, ink, 1.4 * k, true)
