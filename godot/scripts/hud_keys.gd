class_name HudKeys
extends HBoxContainer
## 1.0's `.ui-hint`, top right: three small key buttons, "J notebook", "B shop", "H hide UI". CSS: right/top 16/14, Silkscreen 10, cream,
## gap 6, opacity .75 (.45 once the HUD is hidden); `kbd` paper face, 1.5px #6E5D55 border (3px at the bottom), radius 5, padding 3 5 2, ink text.

var _h_text: Label
var _sz := 10   ## px; the car's set is 16, Silkscreen's crisp size: at 10 over a bright windscreen it was unreadable


const CAR := [["E", "get out"], ["V", "view"], ["Q", "wipers"], ["F", "headlights"], ["Z C", "signal"], ["RMB", "wipe glass"], ["H", "horn"], ["R", "radio"], ["L", "cabin lamp"]]   ## in the car, first person: the only UI
const CAR_CHASE := [["E", "get out"], ["V", "view"], ["Q", "wipers"], ["F", "headlights"], ["H", "horn"], ["R", "radio"]]   ## the chase view: shorter, so it clears the clock at the top left


func _init(pairs: Array = []) -> void:
	anchor_left = 1.0
	anchor_right = 1.0
	offset_right = -16
	offset_left = -16
	offset_top = 14
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.75
	if not pairs.is_empty():
		_sz = 16
		modulate.a = 1.0
		add_theme_constant_override("separation", 9)
		for pr in pairs:
			_pair(pr[0], pr[1])
		return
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
	var m := _sz / 10.0
	sb.content_margin_left = 5 * m
	sb.content_margin_right = 5 * m
	sb.content_margin_top = 3 * m
	sb.content_margin_bottom = 2 * m
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var k := Label.new()
	k.text = key
	k.add_theme_font_override("font", UiStyle.lifted(load(UiStyle.PIXEL), _sz))   # dark on paper: no embolden, or it clots
	k.add_theme_font_size_override("font_size", _sz)
	k.add_theme_color_override("font_color", Color("#33241F"))
	k.add_theme_constant_override("outline_size", 0)   # the theme's dark outline filled the letters into blocks
	k.add_theme_constant_override("shadow_outline_size", 0)
	k.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	p.add_child(k)
	add_child(p)
	var l := UiStyle.label(UiStyle.PIXEL, _sz, UiStyle.CREAM, 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	l.text = text
	add_child(l)
	return l


func set_hidden_ui(off: bool) -> void:
	_h_text.text = "show UI" if off else "hide UI"
	modulate.a = 0.45 if off else 0.75
