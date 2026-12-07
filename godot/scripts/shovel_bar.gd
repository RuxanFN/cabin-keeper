class_name ShovelBar
extends HBoxContainer
## 1.0's `.hud .prompt .sprog`: the row under "HOLD" in the shovel prompt (the HUD puts it there, `hud.gd show_prompt`).
## porch_snow.gd sets `want`, `area` and `frac` every frame and calls `bump` when a bite clears ground or a quarter falls.
## CSS: gap 6, margin-top 3; `.track` 62x4, radius 3, rgba(30,20,16,.55), ring 1px rgba(255,236,210,.18); `i` gradient
## #F3D9B8 -> #FFF6E8 with a soft glow, width eased .45s cubic-bezier(.2,.8,.3,1); `.full` (95%+) #FFD27A -> #FFE9A8;
## `em` Silkscreen 9, #F3D9B8 at .8; `.gain` Silkscreen 9 #FFE3A0, min-width 2.5em. A bump: the track jumps to 1.9x tall
## with a glow (sbump .42s ease-out) and the gain rises in and fades (sgain .9s).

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
var _em: Label
var _gain: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)
	_track = Control.new()
	_track.custom_minimum_size = Vector2(62, 4)
	_track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track.draw.connect(_draw_track)
	add_child(_track)
	_em = UiStyle.label(UiStyle.PIXEL, 9, Color("#F3D9B8"), 0.06, HORIZONTAL_ALIGNMENT_LEFT)
	_em.modulate.a = 0.8
	add_child(_em)
	_gain = UiStyle.label(UiStyle.PIXEL, 9, Color("#FFE3A0"), 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	_gain.custom_minimum_size.x = 23   # min-width 2.5em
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
	_gain.position.y = y + (size.y - _gain.size.y) / 2.0
	if is_visible_in_tree():
		_track.queue_redraw()


func _draw_track() -> void:
	var sz := _track.size
	var age := _t - _bump_t
	var b := clampf(age / 0.42, 0.0, 1.0)
	var e := 1.0 - (1.0 - b) * (1.0 - b)          # ease-out
	var sy := lerpf(1.9, 1.0, e)                    # sbump: scaleY 1.9 -> 1
	var h := sz.y * sy
	var r := Rect2(0, (sz.y - h) / 2.0, sz.x, h)
	var glow := 1.0 - e                             # the bump's ring brightens and glows, then settles
	for i in range(4, 0, -1):                       # box-shadow 0 1px 4px rgba(20,10,6,.5), and the bump's 0 0 10px warm glow
		var sh := StyleBoxFlat.new()
		sh.bg_color = Color(0.08, 0.04, 0.02, 0.5 * 0.18 * (5 - i) / 4.0)
		sh.set_corner_radius_all(3 + i)
		sh.draw(_track.get_canvas_item(), r.grow(i).grow_side(SIDE_BOTTOM, 1))
		if glow > 0.0:
			var gl := StyleBoxFlat.new()
			gl.bg_color = Color(1, 0.88, 0.67, 0.75 * glow * 0.22 * (5 - i) / 4.0)
			gl.set_corner_radius_all(3 + i * 2)
			gl.draw(_track.get_canvas_item(), r.grow(i * 2.5))
	var full := roundi(clampf(frac, 0.0, 1.0) * 100.0) >= 95
	draw_bar(_track, r, clampf(_width(), 0.0, 1.0), Color("#FFD27A") if full else Color("#F3D9B8"), Color("#FFE9A8") if full else Color("#FFF6E8"), glow)


## The track and its glowing gradient fill, shared with the guest card's patience bars (hud_guest_card.gd).
static func draw_bar(ctl: Control, r: Rect2, f: float, c0: Color, c1: Color, glow := 0.0) -> void:
	var ring := StyleBoxFlat.new()                  # 0 0 0 1px rgba(255,236,210,.18), .5 at the bump
	ring.bg_color = Color(1, 0.925, 0.82, lerpf(0.18, 0.5, glow))
	ring.set_corner_radius_all(4)
	ring.draw(ctl.get_canvas_item(), r.grow(1))
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.118, 0.078, 0.063, 0.55)
	bg.set_corner_radius_all(3)
	bg.draw(ctl.get_canvas_item(), r)
	var w := f * r.size.x
	if w < 0.5:
		return
	var fr := Rect2(r.position, Vector2(w, r.size.y))
	for i in range(3, 0, -1):                       # box-shadow 0 0 6px, in the fill's own colour
		var gs := StyleBoxFlat.new()
		gs.bg_color = Color(c1, 0.6 * 0.2 * (4 - i) / 3.0)
		gs.set_corner_radius_all(3 + i)
		gs.draw(ctl.get_canvas_item(), fr.grow(i * 2))
	var rad := minf(2.0, fr.size.y / 2.0)           # radius 3 on a 4px bar: round ends
	var steps := maxi(1, int(w))                    # linear-gradient(90deg, c0, c1) across the bar's own width, a pixel at a time
	for i in steps:
		var x0 := fr.position.x + w * i / steps
		var x1 := fr.position.x + w * (i + 1) / steps
		var inset := rad * (1.0 - clampf(minf(x0 - fr.position.x, fr.end.x - x1) / rad, 0.0, 1.0))   # taper toward the ends
		ctl.draw_rect(Rect2(x0, fr.position.y + inset * 0.5, x1 - x0 + 0.3, fr.size.y - inset), c0.lerp(c1, (i + 0.5) / steps))
