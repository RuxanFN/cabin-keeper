class_name HangSign
extends CanvasLayer
## A snowy board that swings down on two chains for a big moment ("The fire is lit", "The inn is open"), a little inn on it whose windows light up,
## and up again after a few seconds. `HangSign.drop(node, text)`. In art pixels at the HUD's size, like helper_list.gd.

const H := 40.0
const CHAIN := 36.0
const STAY := 3.4

static var up: HangSign   ## the one on screen: Biscuit waits with a bubble until it is gone
var _text := ""
var _t := 0.0
var _root: Control


static func drop(from: Node, text: String) -> HangSign:
	var s := HangSign.new()
	s._text = text
	from.add_child(s)
	up = s
	return s


func _ready() -> void:
	layer = 2
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.accessibility_name = _text
	_root.draw.connect(_draw_sign)
	add_child(_root)
	Sfx.play("sign_drop", null, 0.7)


func _process(dt: float) -> void:
	_t += dt
	_root.visible = not GameState.ui_open and not bool(GameState.settings.get("hudOff", false))
	if _t > STAY + 1.0:
		queue_free()
		return
	PixelHud.fill(_root)
	_root.queue_redraw()


## 0 above the screen .. 1 in place, dropping past it and settling.
func _down() -> float:
	if _t > STAY:
		return 1.0 - smoothstep(0.0, 0.6, _t - STAY)
	return 1.0 - exp(-5.0 * _t) * cos(9.0 * _t)


func _draw_sign() -> void:
	var k := PixelUi.px()
	var f := PixelUi.pixel_font()
	var size := 16 * PixelUi.text_px()
	var words := f.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / k
	var w := ceilf(words) + 52.0
	var mid := floorf(_root.size.x / k * 0.5)
	var y := roundf(-H - CHAIN + _down() * (H + CHAIN) + 16.0)
	var sway := roundf(sin(_t * 3.2) * 3.0 * exp(-_t * 0.8))
	var x := mid - floorf(w * 0.5) + sway
	for cx in [x + 14.0, x + w - 16.0]:   # chains: links, long and short by turns
		var cy := y - 1.0
		var i := 0
		while cy > -4.0:
			var link := Rect2(cx, cy - 3.0, 3, 4) if i % 2 == 0 else Rect2(cx + 1, cy - 3.0, 1, 4)
			_root.draw_rect(Rect2(link.position * k, link.size * k), PixelUi.OUTLINE)
			if i % 2 == 0:
				_root.draw_rect(Rect2((link.position + Vector2(1, 1)) * k, Vector2(1, 2) * k), PixelUi.GOLD)
			cy -= 3.0
			i += 1
	PixelUi.draw_art(_root, "plank_snow", Rect2(x, y, w, H), 8, 9, 8, 7)
	var lit := clampf((_t - 0.8) / 0.5, 0.0, 1.0)
	var pic := PixelUi.icon("house")
	_root.draw_texture_rect(pic, Rect2((Vector2(x + 12, y + 12) * k).round(), pic.get_size()), false, Color(0.35, 0.36, 0.5).lerp(Color.WHITE, lit))
	var at := Vector2(x + 38, y + 13) * k + Vector2(0, f.get_ascent(size))
	_root.draw_string(f, at + Vector2(0, k), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, PixelUi.OUTLINE)
	_root.draw_string(f, at, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, PixelUi.CREAM_HI)
