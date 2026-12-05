class_name HudKeys
extends HBoxContainer
## 1.0's `.ui-hint`, top right: three small key buttons, "J notebook", "B shop", "H hide UI". CSS: right/top 16/14, Silkscreen 8 here (the font is drawn on an 8px grid, so 10 blurs), cream,
## gap 6, opacity .75 (.45 once the HUD is hidden); `kbd` paper face, 1.5px #6E5D55 border (3px at the bottom), radius 5, padding 3 5 2, ink text.

var _h_text: Label


func _init() -> void:
	anchor_left = 1.0
	anchor_right = 1.0
	offset_right = -16
	offset_left = -16
	offset_top = 14
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.75
	_pair("J", "notebook")
	_pair("B", "shop")
	_h_text = _pair("H", "hide UI")


func _pair(key: String, text: String) -> Label:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#F6F0E4")
	sb.border_color = Color("#6E5D55")
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 3
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 3
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var k := Label.new()
	k.text = key
	k.add_theme_font_override("font", UiStyle.font(UiStyle.PIXEL, 8))
	k.add_theme_font_size_override("font_size", 8)
	k.add_theme_color_override("font_color", Color("#33241F"))
	k.add_theme_constant_override("outline_size", 0)   # the theme's cream glow would smear dark ink on the paper face
	k.add_theme_constant_override("shadow_outline_size", 0)
	k.add_theme_constant_override("shadow_offset_y", 0)
	p.add_child(k)
	add_child(p)
	var l := UiStyle.label(UiStyle.PIXEL, 8, Color("#FFF6E8"), 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	l.text = text
	add_child(l)
	return l


func set_hidden_ui(off: bool) -> void:
	_h_text.text = "show UI" if off else "hide UI"
	modulate.a = 0.45 if off else 0.75
