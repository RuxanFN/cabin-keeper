class_name KbdLine
extends HFlowContainer
## A centred line of text with 1.0's tutorial key caps in it (`.tc-hint kbd`, `.tc-skip kbd`): "{E} open the door" draws E as a cap with a
## cream hairline border, a thicker bottom edge and a faint cream fill. Words are separate labels so long lines wrap like the page.

var _font_path := UiStyle.UI_700
var _size := 17
var _col := Color.WHITE
var _ls := 0.0
var _kbd_size := 12
var _kbd_pad := Vector4(7, 5, 7, 3)


func _init(font_path := UiStyle.UI_700, size := 17, col := Color.WHITE, ls := 0.0, kbd_size := 12, kbd_pad := Vector4(7, 5, 7, 3)) -> void:
	_font_path = font_path
	_size = size
	_col = col
	_ls = ls
	_kbd_size = kbd_size
	_kbd_pad = kbd_pad
	alignment = FlowContainer.ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sp: float = UiStyle.font(font_path, size, ls).get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	add_theme_constant_override("h_separation", roundi(sp))
	add_theme_constant_override("v_separation", 0)


func set_color(c: Color) -> void:
	_col = c


## `text` uses {KEY} for caps. Plain stretches are split into words.
func set_text(text: String) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var rest := text
	while rest != "":
		var a := rest.find("{")
		var b := rest.find("}", a)
		var plain := rest if a < 0 or b < 0 else rest.substr(0, a)
		for w in plain.split(" ", false):
			var l := UiStyle.label(_font_path, _size, _col, _ls, HORIZONTAL_ALIGNMENT_LEFT)
			l.text = w
			add_child(l)
		if a < 0 or b < 0:
			break
		add_child(_cap(rest.substr(a + 1, b - a - 1)))
		rest = rest.substr(b + 1)


func _cap(key: String) -> Control:
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 3)
	m.add_theme_constant_override("margin_right", 3)
	m.add_theme_constant_override("margin_bottom", 2)
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 0.965, 0.91, 0.14)
	sb.border_color = Color(1, 0.965, 0.91, 0.75)
	sb.set_border_width_all(2)   # 1.5px
	sb.border_width_bottom = 4   # 3.5px
	sb.set_corner_radius_all(5)
	sb.content_margin_left = _kbd_pad.x - 1
	sb.content_margin_right = _kbd_pad.z - 1
	sb.content_margin_top = _kbd_pad.y
	sb.content_margin_bottom = _kbd_pad.w
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = key
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UiStyle.lifted(UiStyle.font(UiStyle.PIXEL, _kbd_size), _kbd_size))
	l.add_theme_font_size_override("font_size", _kbd_size)
	l.add_theme_constant_override("line_spacing", roundi(_kbd_size - UiStyle.font(UiStyle.PIXEL, _kbd_size, 0.0).get_height(_kbd_size)))   # `font: 12px/1`
	l.add_theme_color_override("font_color", UiStyle.CREAM)
	l.custom_minimum_size.x = roundf(_kbd_size * 1.6 - (_kbd_pad.x + _kbd_pad.z))   # min-width 1.6em
	p.add_child(l)
	m.add_child(p)
	return m
