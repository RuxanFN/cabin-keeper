class_name MenuBtn
extends Button
## A page's own button (ui/pixel_ui.gd `_thick_type`): solid, with a front edge it sinks into when pressed. `main` is gold, for what comes
## next, one to a page; `quiet` is dark. Picked (focus or hover) either one lights up inside a bright rim. `pic` is a picture before the word.

const MIN_W := 104   ## art pixels, so a column of them lines up
const PIC := 20      ## art pixels a picture and its gap take before the word: both are centred together

var pic := "":
	set(v):
		pic = v
		theme_type_variation = String(theme_type_variation).trim_suffix("Pic") + ("Pic" if v != "" else "")
		queue_redraw()


static func quiet(p_text: String, _legacy_size := 0) -> MenuBtn:
	return _make(p_text, "Plank")


static func main(p_text: String) -> MenuBtn:
	return _make(p_text, "PlankGold")


static func _make(p_text: String, kind: String) -> MenuBtn:
	var b := MenuBtn.new()
	b.text = p_text
	b.theme = PixelUi.theme()
	b.theme_type_variation = kind
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	PixelUi.fit(b, Vector2(MIN_W, 23))
	PixelUi.wire(b)
	return b


func _draw() -> void:
	if pic == "":
		return
	var p := PixelUi.px()
	var art := PixelUi.icon(pic)
	var word := get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size("font_size")).x
	var left := (size.x - PIC * p - word) / 2.0 + (PIC - 6) * p / 2.0   # the middle of the picture's place
	var mid := Vector2(left, (12.0 if button_pressed or is_pressed() else 10.0) * p + (size.y - 23 * p) / 2.0)
	draw_texture(art, ((mid - art.get_size() / 2.0) / p).round() * p)
