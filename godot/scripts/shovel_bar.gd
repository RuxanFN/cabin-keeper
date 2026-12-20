class_name ShovelBar
extends HBoxContainer
## The row under "HOLD" in the shovel prompt (the HUD puts it there, `hud.gd show_prompt`): a pixel bar, how much is
## clear, and the last bite's gain floating up. porch_snow.gd sets `want`, `area` and `frac` every frame and calls `bump`
## when a bite clears ground or a quarter falls; the bar swells a pixel then.

const NAME := {"porch": "Porch", "path": "Path"}   ## 1.0 AREA_NAME

var want := false         ## porch_snow: the prompt should show (shovel, outside, over snow or just dug)
var area := "porch"
var frac := 0.0
var gain := 0.0
var word := ""
var _from := 0.0          ## the width transition: from, to, start time
var _to := 0.0
var _w0 := -10.0
var _bump_t := -10.0
var _t := 0.0
var _track: Control
var _em: PixelHud.Words
var _gain: PixelHud.Words
var _k := Vector2i.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()


func _build() -> void:
	_k = PixelHud.sizes()
	var p := PixelUi.px()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	add_theme_constant_override("separation", 3 * p)
	_track = Control.new()
	_track.custom_minimum_size = Vector2(44, 8) * p
	_track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track.draw.connect(_draw_track)
	add_child(_track)
	_em = PixelHud.text("")
	add_child(_em)
	_gain = PixelHud.text("", PixelUi.GOLD_HI)
	_gain.custom_minimum_size.x = 20 * p
	_gain.modulate.a = 0.0
	add_child(_gain)


## 1.0 snowBarBump: this bite's gain (0 for a milestone word only); a word lingers 1.4 s.
func bump(g: float, w := "") -> void:
	var recent := _t - _bump_t < 1.4
	gain = g if g > 0.0 else (gain if recent and _t - _bump_t < 0.2 else 0.0)
	word = w if w != "" else (word if recent else "")
	_bump_t = _t
	var pct := roundi(gain * 100.0)
	_gain.text = "+%d%%" % pct if pct >= 1 else ""


## porch_snow, every frame.
func set_state(a: String, f: float, on: bool) -> void:
	area = a
	if not is_equal_approx(f, _to):
		_from = _width()
		_to = f
		_w0 = _t
	want = on
	frac = f


## `transition: width .45s cubic-bezier(.2,.8,.3,1)`.
func _width() -> float:
	var k := clampf((_t - _w0) / 0.45, 0.0, 1.0)
	return lerpf(_from, _to, _bezier(k))


static func _bezier(x: float) -> float:   # cubic-bezier(.2,.8,.3,1): solve for t on x, return y
	var lo := 0.0
	var hi := 1.0
	var t := x
	for i in 14:
		t = (lo + hi) / 2.0
		var bx := 3.0 * (1.0 - t) * (1.0 - t) * t * 0.2 + 3.0 * (1.0 - t) * t * t * 0.3 + t * t * t
		if bx < x:
			lo = t
		else:
			hi = t
	return 3.0 * (1.0 - t) * (1.0 - t) * t * 0.8 + 3.0 * (1.0 - t) * t * t * 1.0 + t * t * t


func _process(dt: float) -> void:
	_t += dt
	if _k != PixelHud.sizes():
		_build()
	var age := _t - _bump_t
	var pct := roundi(clampf(frac, 0.0, 1.0) * 100.0)
	_em.text = word if word != "" and age < 1.4 else "%s %d%% clear" % [NAME.get(area, area.capitalize()), pct]
	# sgain .9s: in over the first 20% (up from 3px), held to 70%, out and up 5px
	var k := age / 0.9
	var a := 0.0
	var y := 0.0
	if k < 0.2:
		a = k / 0.2
		y = 3.0 * (1.0 - a)
	elif k < 0.7:
		a = 1.0
	elif k < 1.0:
		a = 1.0 - (k - 0.7) / 0.3
		y = -5.0 * (k - 0.7) / 0.3
	_gain.modulate.a = a
	_gain.position.y = roundf(y) * PixelUi.px() + (size.y - _gain.size.y) / 2.0
	if is_visible_in_tree():
		_track.queue_redraw()


func _draw_track() -> void:
	var p := PixelUi.px()
	var swell := p if _t - _bump_t < 0.2 else 0
	var full := roundi(clampf(frac, 0.0, 1.0) * 100.0) >= 95
	PixelHud.bar(_track, Rect2(0, p - swell, _track.size.x, 5 * p + 2 * swell), clampf(_width(), 0.0, 1.0), Color("#FFD074") if full else Color("#EFE0C4"))
