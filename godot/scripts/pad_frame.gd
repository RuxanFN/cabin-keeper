class_name PadFrame
extends RefCounted
## Where a mini-game's 112x80 pixel pad goes: clamp(240px, 25vw, 380px) wide, its left edge at the screen's middle + 64px, the
## pad and the line under it centred vertically as a pair with a 6px gap.
## `layout` gives the origin and pixels-per-pad-pixel; `label` draws the line under it.

const W := 112.0
const H := 80.0


static func layout(vp: Vector2, label_h: float) -> Dictionary:
	var cw := clampf(vp.x * 0.25, 240.0, 380.0)
	return {"o": Vector2(vp.x * 0.5 + 64.0, vp.y * 0.5 - (cw * H / W + 6.0 + label_h) * 0.5), "k": cw / W, "cw": cw}


## The big pad, in the middle of the view: whole screen pixels per pad pixel (`art_w` across), so the art stays even.
static func big(vp: Vector2, label_h: float, art_w: float) -> Dictionary:
	var k := maxf(2.0, floorf(minf(roundf(vp.x * 0.42 / art_w), vp.y * 0.62 / (art_w * H / W))))
	var cw := art_w * k
	return {"o": ((vp - Vector2(cw, cw * H / W + 6.0 + label_h)) * 0.5).round(), "k": cw / W, "cw": cw}


## Draws the label under the pad (screen space) and returns its height, for the next frame's `layout`: cream Nunito with the
## HUD's dark outline, centred and wrapped, the word "E" on a key cap.
static func label(ci: CanvasItem, lay: Dictionary, text: String) -> float:
	var p := float(PixelUi.px())
	var tp := float(PixelUi.text_px())
	var f: Font = load(PixelUi.UI_800)
	var fs := PixelUi.theme().get_font_size("font_size", "PxReply")
	var pix := PixelUi.pixel_font()
	var cap := Vector2(ceilf((pix.get_string_size("E", HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(8 * tp)).x + 7 * p) / p), ceilf(5 * tp / p) + 8)   # art pixels
	var gap := f.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var room := maxf(lay.cw, 210.0 * p)
	var lines := [[]]   # each word [text, x]
	var widths := [0.0]
	for word in text.split(" ", false):
		var w := cap.x * p if word == "E" else f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if widths[-1] > 0.0 and widths[-1] + gap + w > room:
			lines.append([])
			widths.append(0.0)
			if word == "·":   # the break does its job
				continue
		var x: float = widths[-1] + gap if widths[-1] > 0.0 else 0.0
		lines[-1].append([word, x])
		widths[-1] = x + w
	var line_h := maxf(f.get_height(fs), (cap.y + 1.0) * p)
	var top: float = lay.o.y + lay.cw * H / W + 6.0
	for inked in [false, true]:   # every outline first, so none lies on a neighbour's letters
		for i in lines.size():
			var x0: float = lay.o.x + (lay.cw - widths[i]) * 0.5
			var y := top + i * line_h
			for word in lines[i]:
				var at := Vector2(x0 + word[1], y + (line_h - f.get_height(fs)) * 0.5 + f.get_ascent(fs))
				if word[0] == "E":
					if inked:
						var c := Vector2(roundf((x0 + word[1]) / p), roundf((y + (line_h - cap.y * p) * 0.5) / p))
						PixelUi.draw_art(ci, "key", Rect2(c, cap), 3, 2, 3, 5)
						ci.draw_string(pix, Vector2(c.x * p + 4 * p, (c.y + 3.0) * p + 5 * tp), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(8 * tp), PixelUi.INK)
				elif inked:
					ci.draw_string(f, at, word[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, PixelUi.CREAM)
				else:
					ci.draw_string_outline(f, at + Vector2(0, p * 0.5), word[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, roundi(p * 2.0), PixelUi.SHADOW)
					ci.draw_string_outline(f, at, word[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, roundi(p * 1.6), PixelUi.OUTLINE)
	return lines.size() * line_h
