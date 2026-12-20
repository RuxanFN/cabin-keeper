class_name MenuBtn
extends Button
## A plank from the Continue sign's wood (ui/pixel_ui.gd): `main` is the snowy one with the flickering flame, `quiet` a plain one.
## Picked (focus or hover) the wood lights up and its word turns gold; pressed it dips and sheds snow.

const MIN_W := 116   ## art pixels, so a column of them lines up

var primary := false
var _beat := -1
static var _made := 0   ## quiet planks so far: each takes the next of the three grains


## `_legacy_size` is kept for old callers: the size comes from the screen (`PixelUi.px()`).
static func quiet(p_text: String, _legacy_size := 0) -> MenuBtn:
	return _make(p_text, false)


static func main(p_text: String) -> MenuBtn:
	return _make(p_text, true)


static func _make(p_text: String, p_primary: bool) -> MenuBtn:
	var b := MenuBtn.new()
	b.primary = p_primary
	b.text = p_text
	b.theme = PixelUi.theme()
	b.theme_type_variation = "PlankSnow" if p_primary else ["Plank", "PlankB", "PlankC"][_made % 3]
	_made += int(not p_primary)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	PixelUi.fit(b, Vector2(MIN_W, 0))
	PixelUi.wire(b)
	b.set_process(p_primary)
	return b


func _process(_dt: float) -> void:
	var beat := Time.get_ticks_msec() / 220
	if beat != _beat:
		_beat = beat
		queue_redraw()


## The word in the logo's lettering, gold when picked. One the alphabet can't spell, or on a disabled plank, stays in Silkscreen.
func _draw() -> void:
	var p := PixelUi.px()
	var mode := get_draw_mode()
	var dip := 1 if mode in [DRAW_PRESSED, DRAW_HOVER_PRESSED] else 0
	var top := 4 if primary else 0   # snow
	var board := roundi(size.y / p) - 1 - top
	var big := PixelUi.spells(text) and not disabled
	if big != has_theme_color_override("font_color"):
		for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			if big:
				add_theme_color_override(c, Color.TRANSPARENT)
			else:
				remove_theme_color_override(c)
	if big:
		var w := PixelUi.width(text)
		var room := maxi(MIN_W, w + (52 if primary else 30))
		if get_meta("px_fit")[0].x != room:
			PixelUi.fit.call_deferred(self, Vector2(room, 0))
		draw_texture(PixelUi.letters(text, has_focus() or mode != DRAW_NORMAL), Vector2(roundi((size.x / p - 1 - w) * 0.5), top + (board - 7) / 2 + dip) * p)
	if primary:
		draw_texture(PixelUi.icon("flame_%d" % [0, 1, 0, 2][posmod(_beat, 4)]), Vector2(10, top + (board - 11) / 2 + dip) * p)
