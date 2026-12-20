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
	PixelUi.fit(b, Vector2(MIN_W, 0), -1, true)
	PixelUi.wire(b)
	b.set_process(p_primary)
	return b


func _process(_dt: float) -> void:
	var beat := Time.get_ticks_msec() / 220
	if beat != _beat:
		_beat = beat
		queue_redraw()


func _draw() -> void:
	if not primary:
		return
	var flame := PixelUi.icon("flame_%d" % [0, 1, 0, 2][posmod(_beat, 4)])
	var p := PixelUi.px()
	var dip := p if get_draw_mode() in [DRAW_PRESSED, DRAW_HOVER_PRESSED] else 0
	draw_texture(flame, Vector2(10 * p, floorf((size.y + 3 * p - flame.get_height()) / 2.0 / p) * p + dip))   # centred on the board, under its snow
