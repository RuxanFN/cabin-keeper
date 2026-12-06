class_name BuyBtn
extends Button
## 1.0's `.gm .buy`: a small orange pixel button on the shop and decorate rows. Silkscreen 11, ls .06em, padding 9 12 8, radius 7, min 104 wide,
## gradient #E59658 to #C9693A, warm top edge and a 3px #8E4424 lip; selected it lifts 1px and glows; disabled it is a faint outlined slab.

var _bg: Control


func _init(label := "") -> void:
	text = label
	flat = true
	custom_minimum_size = Vector2(104, 0)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	focus_mode = Control.FOCUS_ALL
	add_theme_font_override("font", UiStyle.font(UiStyle.PIXEL, 11, 0.06))
	add_theme_font_size_override("font_size", 11)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		add_theme_color_override(k, Color("#FFF6E8"))
	add_theme_color_override("font_disabled_color", Color(1, 0.965, 0.91, 0.45))
	UiStyle.shadow_only(self, Color(70 / 255.0, 30 / 255.0, 12 / 255.0, 0.8))
	var sb := StyleBoxEmpty.new()
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 9
	sb.content_margin_bottom = 8
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(s, sb)
	_bg = Control.new()
	_bg.show_behind_parent = true
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.draw.connect(_draw_bg)
	add_child(_bg)
	mouse_entered.connect(func(): if not disabled: grab_focus())
	focus_entered.connect(_bg.queue_redraw)
	focus_exited.connect(_bg.queue_redraw)
	toggled.connect(func(_b): _bg.queue_redraw())


func _notification(what: int) -> void:
	if what == NOTIFICATION_DISABLED or what == NOTIFICATION_ENABLED:
		if _bg:
			_bg.queue_redraw()


func _draw_bg() -> void:
	var rect := Rect2(Vector2.ZERO, _bg.size)
	if disabled:
		var d := StyleBoxFlat.new()
		d.bg_color = Color(1, 0.965, 0.91, 0.07)
		d.set_corner_radius_all(7)
		d.draw(_bg.get_canvas_item(), rect)
		var o := StyleBoxFlat.new()
		o.draw_center = false
		o.set_border_width_all(2)
		o.border_color = Color(1, 0.965, 0.91, 0.18)
		o.set_corner_radius_all(7)
		o.draw(_bg.get_canvas_item(), rect)
		return
	var sel := has_focus()
	if sel:
		rect.position.y -= 1
		for i in range(1, 17):
			var g := StyleBoxFlat.new()
			g.draw_center = false
			g.set_border_width_all(1)
			g.set_corner_radius_all(7 + i)
			g.border_color = Color(1, 0.588, 0.275, 0.45 * pow(1.0 - i / 17.0, 2.0) * 0.6)
			g.draw(_bg.get_canvas_item(), rect.grow(i))
	var lip := StyleBoxFlat.new()
	lip.bg_color = Color("#8E4424")
	lip.set_corner_radius_all(7)
	lip.draw(_bg.get_canvas_item(), Rect2(rect.position + Vector2(0, 3), rect.size))
	var a := Color("#E59658")
	var b := Color("#C9693A")
	if sel:
		a = a.lightened(0.06)
		b = b.lightened(0.06)
	UiStyle.draw_round_gradient(_bg, rect, 7.0, a, b)
	_bg.draw_rect(Rect2(rect.position + Vector2(7, 0), Vector2(rect.size.x - 14, 1)), Color(1, 0.918, 0.8, 0.5))
