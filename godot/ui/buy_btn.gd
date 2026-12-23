class_name BuyBtn
extends Button
## The small plank on a shop or decorate row (ui/pixel_ui.gd). `price` puts a coin before the words.

var price := false:
	set(v):
		price = v
		if v:
			set_meta("px_icon", "coin_small")
			icon = PixelUi.icon("coin_small")   # this only keeps its room: _draw puts it beside the number, so the pair is centred
		else:
			remove_meta("px_icon")
			icon = null
		queue_redraw()

var dim := false:   ## too dear, but still pressable (it says why): pale wood, dark ink
	set(v):
		dim = v
		theme_type_variation = "PlankDim" if v else "PlankSmall"
		queue_redraw()


func _init(label := "") -> void:
	text = label
	theme = PixelUi.theme()
	theme_type_variation = "PlankSmall"
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	PixelUi.fit(self, Vector2(52, 0))
	PixelUi.wire(self)
	for c in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_color_override("icon_%s_color" % c, Color.TRANSPARENT)


func _draw() -> void:
	if not price:
		return
	var p := PixelUi.px()
	var box := get_theme_stylebox("disabled" if disabled else ("pressed" if button_pressed else "normal"))
	var gap := get_theme_constant("h_separation")
	var words := get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size("font_size")).x
	var room := size.x - box.get_margin(SIDE_LEFT) - box.get_margin(SIDE_RIGHT)
	var at := Vector2(box.get_margin(SIDE_LEFT) + (room - icon.get_width() - gap - words) * 0.5, (size.y - p - icon.get_height()) * 0.5 + (p if button_pressed else 0))
	draw_texture(icon, (at / p).round() * p, Color(1, 1, 1, 0.6) if disabled or dim else Color.WHITE)
