class_name ShovelBar
extends Control
## 1.0's `.sprog`: while the shovel is held outside and the blade is over snow, a bar under the crosshair shows how clear
## the section (porch or path) is. It slides as you dig, kicks with the percentage each bite gained, and shows the
## quarter word for a moment. Fed by porch_snow.gd (`area`, `frac`, `bump`).

var area := "porch"
var frac := 0.0
var shown := 0.0            ## the bar's eased width
var gain := 0.0
var word := ""
var _bump_t := -10.0
var _t := 0.0
var _font: Font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = UiStyle.font(UiStyle.UI_800, 14)
	visible = false


## A bite that cleared `g` of the section (0 for a milestone word only); `w` lingers for 1.4 s like 1.0 snowBarBump.
func bump(g: float, w := "") -> void:
	var recent := _t - _bump_t < 1.4
	gain = g if g > 0.0 else (gain if recent and _t - _bump_t < 0.2 else 0.0)
	word = w if w != "" else (word if recent else "")
	_bump_t = _t


func show_for(a: String, f: float, on: bool) -> void:
	area = a
	frac = f
	visible = on
	if not on:
		shown = f


func _process(dt: float) -> void:
	_t += dt
	shown = lerpf(shown, frac, 1.0 - pow(0.001, dt))
	if visible:
		queue_redraw()


func _draw() -> void:
	var c := size / 2.0 + Vector2(0, 74)
	var w := 150.0
	var age := _t - _bump_t
	var kick := 1.0 + 0.12 * maxf(0.0, 1.0 - age * 4.0)
	var r := Rect2(c.x - w / 2.0, c.y, w, 8.0)
	draw_rect(r.grow(2.0), Color(0.17, 0.11, 0.1, 0.85))
	draw_rect(r, Color(0.23, 0.19, 0.17, 0.9))
	var v := clampf(shown, 0.0, 1.0)
	draw_rect(Rect2(r.position, Vector2(r.size.x * v, r.size.y * kick)), Color("ffd86b") if v >= 0.95 else Color("9ac882"))
	var pct := roundi(clampf(frac, 0.0, 1.0) * 100.0)
	var label := word if word != "" and age < 1.4 else "%s %d%% clear" % [area.capitalize(), pct]
	var f := _font
	var sz := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	var p := Vector2(c.x - sz.x / 2.0, c.y + 26.0)
	draw_string_outline(f, p, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0.1, 0.06, 0.05, 0.9))
	draw_string(f, p, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("fff4dc"))
	if gain >= 0.01 and age < 1.4:
		var g := "+%d%%" % roundi(gain * 100.0)
		draw_string_outline(f, Vector2(r.end.x + 8.0, c.y + 8.0), g, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0.1, 0.06, 0.05, 0.9))
		draw_string(f, Vector2(r.end.x + 8.0, c.y + 8.0), g, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("ffd86b"))
