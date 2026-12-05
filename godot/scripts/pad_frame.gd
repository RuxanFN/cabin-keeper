class_name PadFrame
extends RefCounted
## 1.0's `.mgpad`: a 112x80 pixel pad drawn at clamp(240px, 25vw, 380px) wide, its left edge at the screen's middle + 64px, the
## pad and its label (`.plabel`: Nunito 800 13.5px, cream, glow, line-height 1.4, same width) centred vertically as a pair with a 6px gap.
## `layout` gives the origin and pixels-per-pad-pixel; `card` draws `padOpen`'s nipped dark panel; `label` the line under it.

const W := 112.0
const H := 80.0


static func layout(vp: Vector2, label_h: float) -> Dictionary:
	var cw := clampf(vp.x * 0.25, 240.0, 380.0)
	return {"o": Vector2(vp.x * 0.5 + 64.0, vp.y * 0.5 - (cw * H / W + 6.0 + label_h) * 0.5), "k": cw / W, "cw": cw}


## Call with the canvas transform already set to the pad (origin, k).
static func card(ci: CanvasItem) -> void:
	var dark := Color(0.102, 0.067, 0.051, 0.8)
	ci.draw_rect(Rect2(1, 0, W - 2, H), dark)
	ci.draw_rect(Rect2(0, 1, W, H - 2), dark)
	var rim := Color(1, 0.941, 0.847, 0.3)
	for r in [Rect2(2, 0, W - 4, 1), Rect2(2, H - 1, W - 4, 1), Rect2(0, 2, 1, H - 4), Rect2(W - 1, 2, 1, H - 4),
			Rect2(1, 1, 1, 1), Rect2(W - 2, 1, 1, 1), Rect2(1, H - 2, 1, 1), Rect2(W - 2, H - 2, 1, 1)]:
		ci.draw_rect(r, rim)


## Draws the label under the pad (screen space) and returns its height, for the next frame's `layout`.
static func label(ci: CanvasItem, lay: Dictionary, text: String) -> float:
	var f := UiStyle.font(UiStyle.UI_800, 14)
	var cw: float = lay.cw
	var h := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, cw, 14).y * 1.4
	var at: Vector2 = lay.o + Vector2(0, cw * H / W + 6.0 + 14.0 * 1.1)
	ci.draw_multiline_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_CENTER, cw, 14, -1, 5, Color(0.18, 0.12, 0.1, 0.8))
	ci.draw_multiline_string(f, at, text, HORIZONTAL_ALIGNMENT_CENTER, cw, 14, -1, UiStyle.CREAM)
	return h
