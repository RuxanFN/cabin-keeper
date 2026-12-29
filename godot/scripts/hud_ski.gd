class_name HudSki
extends HudSled
## The ski run's own HUD (ski_run.gd), its parts and places not the sled's: a cotton racing bib at the bottom right with the clock, how
## many gates you are through and your best; the course down the left side (the to-do card has the top right) on a strip of paper between two rods, each gate ticked
## as you pass it and you on your way down; and at the finish a lift ticket on its string, a star stamped on it for each you earned.
## Art: `ski_*`, `strip_*`, `stamp_star*`, `gate_*` (tools/bake_ski_hud.py).

const BIB := Vector2i(104, 62)      ## art pixels
const STRIP := Vector2i(66, 236)
const TOP := 26.0                   ## the start's row on the strip, and rows a metre
const PER_M := 1.11
const OFF_M := 1.7                  ## and columns a metre off the run's middle

var _stamp := 0.0                   ## the ticket's jolt under a stamp


func _many() -> int:
	return SkiRun.GATES.size()


func _got() -> Dictionary:
	return _run.passed


func _icon(i: int) -> String:
	return "gate_off" if not i in _got() else "gate_red" if i % 2 == 0 else "gate_blue"


func _all() -> String:
	return "All gates!"


func _missed() -> String:
	return "ski through every gate"


func _par() -> float:
	return SkiRun.PAR


func _best() -> float:
	return float(SkiHill.book().get("best", 0.0))


func _extra() -> Array:
	var out := ["+%d coins" % _run.coins if _run.coins > 0 else "Coins for these stars again tomorrow."]
	for p in _run.prizes:
		out.append(SkiRun.TAKES[p])
	return out


func _after() -> Array:
	return ([["E", "Ski again"]] if _run.hill.running() else []) + [["W", "Skis off"]]


func _ways(at_top: bool) -> Array:
	return [["W", "push off"], ["E", "skis off"]] if at_top else [["A D", "turn"], ["W", "tuck"], ["S", "brake"]]


# ---------------------------------------------------------------- where it all goes

func _lay(vp: Vector2, e: float, hop: float) -> void:
	_put(_board, Vector2(vp.x - BIB.x - 8, vp.y - BIB.y * e - 6.0 * e + hop), Vector2(BIB))
	_put(_map, Vector2((STRIP.x + 8.0) * (1.0 if _on else e) - STRIP.x, roundf((vp.y - STRIP.y) / 2.0)).round(), Vector2(STRIP))
	_map.visible = _card == null
	_bells.visible = false   # the strip and the bib count the gates
	_stamp = move_toward(_stamp, 0.0, get_process_delta_time() / 0.16)


func _word_y() -> float:
	return 26.0


func _keys_y(vp: Vector2) -> float:
	return vp.y - 26.0


# ---------------------------------------------------------------- the pieces

func _draw_board() -> void:
	var p := PixelUi.px()
	_board.draw_texture(PixelUi.icon("ski_bib"), Vector2.ZERO)
	_print("PINE HOLLOW", Vector2(BIB.x / 2.0, 17), PixelUi.CREAM_HI, 0.5)
	var tex := _digits("%.1f" % maxf(float(_run.time), 0.0), Color("#23486E"), Color("#2F6C9C"), PixelUi.PAPER_LINE)
	_board.draw_texture(tex, Vector2(roundf((BIB.x - tex.get_width() / float(p)) / 2.0), 24) * p)
	var n := _got().size()
	_board.draw_texture(PixelUi.icon("gate_red" if n else "gate_off"), Vector2(14, 43 - roundf(_ring * 3.0)) * p)
	_print("%d/%d" % [n, _many()], Vector2(25, 51), PixelUi.INK, 0.0)
	_print("BEST %.1f" % _best() if _best() > 0.0 else "1ST RUN", Vector2(BIB.x - 14, 51), PixelUi.BERRY.darkened(0.15), 1.0)


## `what` on the bib, its foot at `at`, `align` 0 from there on, 1 up to there.
func _print(what: String, at: Vector2, color: Color, align: float) -> void:
	var p := PixelUi.px()
	var f := PixelUi.pixel_font()
	var s := 8 * p   # not larger with the text setting: the bib is one size
	var w := f.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	_board.draw_string(f, Vector2(roundf(at.x - w * align / p), at.y) * p, what, HORIZONTAL_ALIGNMENT_LEFT, -1, s, color)


func _on_strip(l: float, off: float) -> Vector2:
	return Vector2(STRIP.x / 2.0 + clampf(off, -7.5, 7.5) * OFF_M, TOP + l * PER_M).round()


func _draw_map() -> void:
	var p := PixelUi.px()
	_map.draw_texture(PixelUi.icon("ski_strip"), Vector2.ZERO)
	var was := Vector2(-9, -9)
	for w: Vector2 in _run.line:   # the way you have come
		var q := _on_strip(w.x, w.y)
		if q.distance_to(was) >= 3.0:
			_map.draw_rect(Rect2(q * p, Vector2(1, 2) * p), PixelUi.SNOW_LO.darkened(0.35))
			was = q
	for i in _many():
		var gate: Array = SkiRun.GATES[i]
		var on: bool = i in _got()
		var flag := "strip_off" if not on and _run.s > gate[0] + 1.0 else "strip_red" if i % 2 == 0 else "strip_blue"   # grey: missed
		for g in [-1.0, 1.0]:
			_map.draw_texture(PixelUi.icon(flag), (_on_strip(gate[0], gate[1] + g * SkiRun.WIDE * 1.4) - Vector2(1, 5)) * p)
		if on:
			_map.draw_texture(PixelUi.icon("strip_tick"), (_on_strip(gate[0], gate[1]) - Vector2(4, 6 + (roundf(_ring * 3.0) if i == _got().keys()[-1] else 0.0))) * p)
	_map.draw_texture(PixelUi.icon("map_skier"), (_on_strip(_run.s, _run.x) - Vector2(4, 4)) * p)


# ---------------------------------------------------------------- the ticket

func _sheet(title: String) -> PanelContainer:
	var t := PanelContainer.new()
	t.theme = PixelUi.theme()
	t.accessibility_name = title
	t.add_theme_stylebox_override("panel", PixelUi._box("ski_ticket", 12, 24, 12, 12, Vector4(22, 34, 22, 14)))
	t.draw.connect(func():
		var p := PixelUi.px()
		var tex := PixelUi.letters(title)
		t.draw_texture(tex, (Vector2((t.size.x - tex.get_width()) / 2.0 / p, 3)).round() * p)
		for g in [0.0, 1.0]:
			t.draw_texture(PixelUi.icon("ski_hole"), Vector2(roundf(lerpf(18.0, t.size.x / p - 31.0, g)), -1) * p))
	return t


## The ticket is paper, not a see-through page: its words are in ink.
func finish() -> void:
	super()
	for l: Label in _card.find_children("*", "Label", true, false):
		l.add_theme_color_override("font_color", PixelUi.INK)
		l.add_theme_constant_override("outline_size", 0)


func _star_art() -> Array:
	return ["stamp_star_off", "stamp_star", 23]


func _give() -> float:
	return roundf(_stamp * 3.0)


## The stamp comes down: the ticket gives under it.
func _won(star: TextureRect) -> void:
	star.pivot_offset = star.size / 2.0
	star.scale = Vector2.ONE * 1.5
	star.create_tween().tween_property(star, "scale", Vector2.ONE, 0.09)
	_stamp = 1.0
