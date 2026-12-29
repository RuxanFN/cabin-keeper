class_name HelperList
extends CanvasLayer
## The first night's checklist and its helper: a small see-through slip at the top right (no paper: Christian, 2026-12-28), and a little pixel Biscuit on a snowy plank beside the job in hand
## (docs/superpowers/specs/2026-12-26-first-night-design.md; art tools/bake_helper.py). `show_view` gets the list every frame. When a job in it
## turns done, Biscuit leans over and stamps a paw print in its box, a line is drawn through the words, and the plank slides down to the next one.
## Jobs done close together queue up and go at double speed. The slip folds to the job in hand after FOLD seconds, unfolds for each stamp, and Tab opens it.
## Also the arrow at the screen's edge, for when you have been looking a long time (`view.lost`).
## Everything is drawn in art pixels, two thirds of the HUD's own size and Biscuit smaller still (`_k`, `_ck`); the sheet's frames are listed in bake_helper.py `frames()`.

const FOLD := 6.0
const PERK := 0.35      ## s: a hop of joy, ...
const DAB := 0.7        ## ... the paw down in the middle of this, ...
const LINE := 0.35      ## ... the words crossed out, ...
const SLIDE := 0.55     ## ... and down a row
const HIT := 0.45       ## how far into the DAB the paw meets the paper
const NAP := 45.0       ## s without any progress before Biscuit nods off
const SAY := 3.2
const ROW := 18
const FRAME := Vector2(64, 54)
const RIGHT := 8        ## off the screen's right edge
static var bottom := 0.0   ## px down the screen the slip reaches, 0 while it is not there (hud_guest_card.gd keeps below it)
const Y := 10
const ARROW := 24
const SMOKE := Color(0.05, 0.05, 0.10, 0.34)   ## what the slip is made of
const TICKED := Color(1.0, 0.95, 0.85, 0.55)
const BOX_EDGE := Color(1.0, 0.93, 0.80, 0.75)

var folded := false
var _root: Control
var _slip: Control      ## clips the rows while the slip folds
var _over: Control      ## the plank, Biscuit, the bubble and the specks, over the slip's edge
var _arrow: Control
var _turn := 0
var _v = null           ## the list on screen: {key, title, rows, cur, say, cat}
var _next = null        ## the newest one handed over
var _done: Array[float] = []   ## each row's stamp, 0 none .. 1 done and crossed out
var _queue: Array[int] = []
var _st := -1.0         ## s into the stamp being made, -1 for none
var _at := 0.0          ## the row the plank stands at
var _from := 0.0
var _f := 0.0           ## 0 open .. 1 folded
var _in := 0.0          ## 0 off the screen .. 1 here
var _cat_in := 0.0      ## Biscuit hops up onto the plank
var _still := 0.0       ## s since anything happened
var _open_t := 0.0      ## s Tab holds it open
var _t := 0.0
var _say := ""
var _say_t := 99.0
var _tex := {}
var _tex_px := 0


func _ready() -> void:
	name = "HelperList"
	layer = 2
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_slip = Control.new()
	_slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slip.clip_contents = true
	_slip.draw.connect(_draw_slip)
	_root.add_child(_slip)
	_over = Control.new()
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	_root.add_child(_over)
	_arrow = Control.new()
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.draw.connect(_draw_arrow)
	_arrow.visible = false
	_root.add_child(_arrow)


func stamping() -> bool:
	return _st >= 0.0 or not _queue.is_empty()


func row_shown() -> float:
	return _at


func shown() -> bool:
	return _in > 0.0 and _root.visible


## Is this list the one on the screen, all the way in?
func showing(key: String) -> bool:
	return _v != null and _v.key == key and _in >= 1.0 and _root.visible


## Biscuit says a few words in a bubble.
func say(text: String) -> void:
	if text == "" or text == _say and _say_t < SAY:
		return
	_say = text
	_say_t = 0.0
	_still = 0.0
	if _v and _v.get("cat", false):
		Sfx.play("helper_meow", null, 0.35)


## `view`: null for no list, or {key, title, rows: [{icon, text, done}], cur, say, cat, lost}. A new `key` is a new list: the old one finishes its
## stamps and leaves first. `hide` puts it away at once (a menu, a conversation) without forgetting where it was.
func show_view(view, marker: Node3D, cam: Camera3D, dt: float, hide := false) -> void:
	_next = view
	_t += dt
	_root.visible = not hide
	if hide:
		_arrow.visible = false
		return
	PixelHud.fill(_root)
	_step(dt)
	_place()
	_point(marker if view != null else null, cam, view != null and view.get("lost", false))


func _step(dt: float) -> void:
	var same: bool = _v != null and _next != null and _v.key == _next.key and _v.rows.size() == _next.rows.size()   # replayed, the guest list has the soup in it too
	if same:
		for i in _next.rows.size():
			if _next.rows[i].done and _done[i] == 0.0 and not i in _queue and not (_st >= 0.0 and i == _now):
				_queue.append(i)
				_queue.sort()
			elif not _next.rows[i].done and _done[i] > 0.0 and _st < 0.0:   # put back on its shelf
				_done[i] = 0.0
		_v = _next
	if _st >= 0.0:
		_rush = _rush or not _queue.is_empty()
		_stamp(dt * (2.0 if _rush else 1.0))
	elif not _queue.is_empty() and _in >= 1.0 and _f <= 0.05:
		_now = _queue.pop_front()
		_say_t = 99.0   # what Biscuit said was about this job
		_rush = _still < 0.1 and _rush   # the last of a few done together is as quick as the others
		_st = 0.0
		_from = _at
		_still = 0.0
		_hit = false
	elif _v != null and not same and (_in <= 0.0 or _queue.is_empty()):   # stamped out: away with it, then the next
		_in = move_toward(_in, 0.0, dt / 0.3)
		if _in <= 0.0:
			_v = null
	if _v == null and _next != null:
		_v = _next
		_done.assign(_v.rows.map(func(r): return 1.0 if r.done else 0.0))   # done before it was unrolled
		_queue.clear()
		_at = _v.cur
		_f = 0.0
		_cat_in = 0.0
		_still = 0.0
		_say_t = 99.0
		if _v.get("say", "") != "":
			say.call_deferred(_v.say)
	if _v != null and (same or stamping()):   # all the way in for its last stamp, also when the next list is already there
		_in = move_toward(_in, 1.0, dt / 0.45)
		if _in >= 1.0 and _v.get("cat", false):
			_cat_in = move_toward(_cat_in, 1.0, dt / 0.5)
	if not stamping() and _v != null and same and absf(_at - _v.cur) > 0.001:   # skipped, or another job came first
		_at = move_toward(_at, _v.cur, dt / SLIDE)
	_still += dt
	_say_t += dt
	_open_t = maxf(0.0, _open_t - dt)
	folded = _v != null and _v.rows.size() > 1 and _still > FOLD and not stamping() and _open_t <= 0.0
	_f = move_toward(_f, 1.0 if folded else 0.0, dt / 0.3)


var _now := 0        ## the row being stamped
var _hit := false
var _rush := false

func _stamp(dt: float) -> void:
	_st += dt
	_still = 0.0
	if _st >= PERK + DAB * HIT and not _hit:
		_hit = true
		Sfx.play("paw_stamp", null, 0.6)
	_done[_now] = clampf((_st - PERK - DAB * HIT) / (DAB * (1.0 - HIT) + LINE), 0.0, 1.0)
	var slide := clampf((_st - PERK - DAB - LINE) / SLIDE, 0.0, 1.0)
	_at = lerpf(_from, _next_row(), slide * slide * (3.0 - 2.0 * slide))
	if slide >= 1.0:
		_st = -1.0
		_done[_now] = 1.0
		if _queue.is_empty() and _v.get("say", "") != "":
			say(_v.say)


## Where the plank goes from here: the next job waiting for its stamp, else the one in hand.
func _next_row() -> float:
	return _queue[0] if not _queue.is_empty() else (_v.cur if _next != null and _next.key == _v.key else _now)


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_TAB and not GameState.ui_open and _v != null:
		_open_t = 0.0 if _open_t > 0.0 else 6.0


# ---------------------------------------------------------------- the drawing, all in art pixels

func _k() -> int:
	return maxi(1, roundi(PixelUi.px() * 2.0 / 3.0))


## Biscuit's own, and the plank's.
func _ck() -> int:
	return maxi(1, roundi(PixelUi.px() * 0.4))


## Art made for the HUD's pixels, at `k` a pixel.
func _sz(t: Texture2D, k: int) -> Vector2:
	return (t.get_size() * k / PixelUi.px()).round()


func _tpx() -> int:
	return maxi(1, roundi(PixelUi.text_px() * 2.0 / 3.0))


## Text size against the art: 1, or a little more with larger text.
func _tk() -> float:
	return float(_tpx()) / _k()


func _row_h() -> float:
	return ceilf(maxf(ROW, 10.0 * _tk() + 8.0))


## Art pixels above the first row: the edge, the title and its line.
func _top() -> float:
	return 15.0 + ceilf(10.0 * _tk())


func _words_w(s: String) -> float:
	return PixelUi.pixel_font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8 * _tpx()).x / _k()


func _width() -> float:
	var w := _words_w(_v.title) + 22.0
	for r in _v.rows:
		w = maxf(w, 43.0 + _words_w(r.text) + 14.0)
	return ceilf(w)


func _ease_out(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)


func _size_now() -> Vector2:
	var full: float = _top() + _v.rows.size() * _row_h() + 8.0
	return Vector2(_width(), roundf(lerpf(full * minf(1.0, 0.35 + 0.65 * _ease_out(_in)), _row_h() + 13.0, _f)))


## How far the rows are pulled up so the job in hand is the one left showing.
func _scroll() -> float:
	return roundf((_top() - 6.0 + _at * _row_h()) * _f)


func _place() -> void:
	if _v == null:
		_slip.visible = false
		bottom = 0.0
		_over.visible = false
		return
	var k := _k()
	var sz := _size_now()
	var x := floorf(_root.size.x / k) - RIGHT - sz.x + roundf((1.0 - _ease_out(_in)) * (sz.x + 60.0))
	_slip.visible = true
	_over.visible = true
	_slip.position = Vector2(x, Y + (1 if _st >= 0.0 and _hit and _st < PERK + DAB * (HIT + 0.09) else 0)) * k   # the paper gives under the paw
	_slip.size = sz * k
	_over.position = _slip.position
	bottom = _slip.global_position.y + _slip.size.y
	_slip.queue_redraw()
	_over.queue_redraw()


func _pic(name: String) -> Texture2D:
	if _tex_px != PixelUi.px():
		_tex.clear()
		_tex_px = PixelUi.px()
	if not _tex.has(name):
		_tex[name] = PixelUi.whole(name)
	return _tex[name]


func _rect(c: Control, x: float, y: float, w: float, h: float, col: Color) -> void:
	c.draw_rect(Rect2(Vector2(x, y).round() * _k(), Vector2(w, h) * _k()), col)


func _text(c: Control, s: String, x: float, y: float, col: Color, edge := false) -> void:
	var f := PixelUi.pixel_font()
	var size := 8 * _tpx()
	var at := Vector2(roundf(x) * _k(), roundf(y) * _k() + f.get_ascent(size))
	if edge:   # readable over snow and over the dark
		for o: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 1)]:
			c.draw_string(f, at + o * _tpx(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0.08, 0.05, 0.08, 0.85 * col.a))
	c.draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _draw_slip() -> void:
	if _v == null:
		return
	var k := _k()
	var sz := _size_now()
	_rect(_slip, 1, 0, sz.x - 2, 1, SMOKE)   # its corners cut, pixel fashion
	_rect(_slip, 0, 1, sz.x, sz.y - 2, SMOKE)
	_rect(_slip, 1, sz.y - 1, sz.x - 2, 1, SMOKE)
	var rh := _row_h()
	var up := _scroll()
	var ty := 7.0 - up
	if _f < 1.0:
		_text(_slip, _v.title, (sz.x - _words_w(_v.title)) * 0.5, ty, PixelUi.CREAM, true)
		_rect(_slip, 9, _top() - 5.0 - up, sz.x - 18, 1, Color(PixelUi.CREAM, 0.3))
	var lit: float = _top() + _at * rh - up
	_rect(_slip, 5, lit, sz.x - 10, rh - 2, Color(PixelUi.GOLD, 0.26))
	_rect(_slip, 5, lit + rh - 2, sz.x - 10, 1, Color(PixelUi.GOLD, 0.8))
	for i in _v.rows.size():
		var y: float = _top() + i * rh - up
		if _f > 0.0 and absf(i - _at) > 0.5 and _f >= 1.0 or y < 2.0 - rh or y > sz.y:
			continue
		var r: Dictionary = _v.rows[i]
		var mid: float = y + floorf((rh - 2.0) * 0.5)
		for b in [[9, -5, 11, 1], [9, 5, 11, 1], [9, -4, 1, 9], [19, -4, 1, 9]]:
			_rect(_slip, b[0], mid + b[1], b[2], b[3], BOX_EDGE)
		var pic := PixelUi.icon(r.icon)
		var ds := _sz(pic, k)
		_slip.draw_texture_rect(pic, Rect2((Vector2(32, mid) * k - ds * 0.5).round(), ds), false)
		var d := _done[i]
		var words: float = y + floorf((rh - 2.0 - 10.0 * _tk()) * 0.5)
		_text(_slip, r.text, 43, words, TICKED if d >= 1.0 else PixelUi.CREAM_HI, true)
		if d > 0.0:
			var paw := _pic("helper_paw")
			var big := 1.0 + 1.3 * maxf(0.0, 1.0 - d * 5.0)   # pressed on from above, big then its own size
			var ps := (Vector2(9, 9) * big).round() * k
			_slip.draw_texture_rect(paw, Rect2(Vector2(14.5, mid + 0.5) * k - ps * 0.5, ps), false)
		if d > 0.25:
			_rect(_slip, 42, mid, roundf((_words_w(r.text) + 2.0) * minf(1.0, (d - 0.25) / 0.6)), 1, Color(PixelUi.CREAM_HI, 0.8))


func _draw_over() -> void:
	if _v == null:
		return
	var k := _k()
	var rh := _row_h()
	var y: float = _top() + _at * rh - _scroll()
	var d := _done[_now] if _st >= 0.0 else 0.0
	if d > 0.0 and d < 0.8:   # gold specks off the paper
		for a in 8:
			var an := a * PI / 4.0 + 0.3
			var r := 5.0 + 13.0 * d
			var s := 2.0 if d < 0.45 else 1.0
			_rect(_over, 14.0 + cos(an) * r, _top() + _now * rh - _scroll() + rh * 0.45 + sin(an) * r * 0.8, s, s, PixelUi.GOLD if a % 2 else PixelUi.CREAM_HI)
	if not _v.get("cat", false):
		return
	var foot := y + rh - 3.0
	var c := _ck()
	var plank := _pic("helper_plank")
	_over.draw_texture_rect(plank, Rect2(Vector2(-39 * c, foot * k - 2 * c).round(), _sz(plank, c)), false)
	if _cat_in <= 0.0:
		return
	var pose := _pose()
	var hop: float = pose[1] - (1.0 - _cat_in) * 40.0 + sin(_cat_in * PI) * 14.0 * float(_cat_in < 1.0)   # up from under the screen's paper edge
	var at := (Vector2(-39.0 + pose[2] * 2.0 - (1.0 - _cat_in) * 26.0, -47.0 - hop) * c + Vector2(0, foot * k)).round()
	var i: int = pose[0]
	var fr := FRAME * PixelUi.px()
	_over.draw_texture_rect_region(_pic("helper_cat"), Rect2(at, FRAME * c), Rect2(Vector2(i % 10, i / 10) * fr, fr), Color(1, 1, 1, minf(1.0, _cat_in * 3.0)))
	if _say_t < SAY and _cat_in >= 1.0:
		_bubble(-37.0 * c / k, maxf(3.0 - Y, foot - (40.0 + pose[1]) * c / k))


## [frame, art pixels off the plank, art pixels toward the paper]
func _pose() -> Array:
	var tail := [0, 1, 2, 1, 0, 3, 4, 3][int(_t * 3.0) % 8] as int
	var quick := [0, 1, 2, 1, 0, 3, 4, 3][int(_t * 8.0) % 8] as int
	if _st >= 0.0:
		if _st < PERK:
			return [30 + quick, 3.0 * sin(_st / PERK * PI), 0.0]
		if _st < PERK + DAB:
			var q := (_st - PERK) / DAB
			var e := smoothstep(0.25, 0.45, q) * (1.0 - smoothstep(0.62, 1.0, q))
			return [35 + mini(9, int(q * 10.0)), 0.0, roundf(5.0 * e)]
		if _st < PERK + DAB + LINE:
			return [25 + quick, 0.0, 0.0]
		var s := (_st - PERK - DAB - LINE) / SLIDE
		return [20 + tail, 7.0 * sin(minf(1.0, s) * PI) if not is_equal_approx(_from, _next_row()) else 0.0, 0.0]
	if _say_t < 1.2 and int(_t * 9.0) % 2:
		return [20 + tail, 0.0, 0.0]
	if _still > NAP:
		return [45 + int(_t * 1.6) % 4, 0.0, 0.0]
	if fmod(_t, 2.6) < 0.12:
		return [10 + tail, 0.0, 0.0]
	if fmod(_t, 9.0) > 7.2:
		return [49 + tail, 0.0, 0.0]
	return [tail + (5 if sin(_t * 3.0) > 0.3 else 0), 0.0, 0.0]


## A paper bubble whose tail comes down to Biscuit's ear; the words are typed out.
func _bubble(x: float, y: float) -> void:
	var w := _words_w(_say) + 14.0
	var h := ceilf(10.0 * _tk()) + 8.0
	x -= w
	for b in [[2, 0, w - 4, h], [0, 2, w, h - 4], [1, 1, w - 2, h - 2]]:
		_rect(_over, x + b[0], y + b[1], b[2], b[3], PixelUi.OUTLINE)
	_rect(_over, x + 2, y + 1, w - 4, h - 2, PixelUi.PAPER)
	_rect(_over, x + 1, y + 2, w - 2, h - 4, PixelUi.PAPER)
	_rect(_over, x + 2, y + h - 2, w - 4, 1, PixelUi.PAPER_LINE)
	for i in 4:
		_rect(_over, x + w - 1 + i - 1, y + h * 0.5 + i, 1, 4 - i, PixelUi.OUTLINE)
	for i in 3:
		_rect(_over, x + w - 2 + i, y + h * 0.5 + i, 1, 3 - i, PixelUi.PAPER)
	_text(_over, _say.left(maxi(2, int(_say.length() * minf(1.0, _say_t / 0.7)))), x + 7, y + 4, PixelUi.INK)


## The arrow's art turned a whole number of quarter turns: diagonal art for the odd eighths.
func _draw_arrow() -> void:
	if _turn == 2:   # over the thing itself: the little snowy pointer
		var here := _pic("helper_here")
		_arrow.draw_texture(here, ((_arrow.size - here.get_size()) * 0.5).round())
		return
	var t := PixelUi.icon("point_se" if _turn % 2 else "point_e")
	_arrow.draw_set_transform(_arrow.size * 0.5, (_turn / 2) * PI / 2.0, Vector2.ONE)
	_arrow.draw_texture(t, -t.get_size() * 0.5)


## A small arrow bobs over the thing to use; right in front of you its own prompt is enough. Off the screen (or behind you) it waits at the edge once
## you are `lost`.
func _point(marker: Node3D, cam: Camera3D, lost: bool) -> void:
	_arrow.visible = false
	if marker == null or not marker.visible or cam == null:
		return
	var k := float(PixelUi.px())
	var view := _root.size
	var l := cam.global_transform.affine_inverse() * marker.global_position
	var th := tan(deg_to_rad(cam.fov) * .5)
	var dz := maxf(absf(l.z), 0.001)
	var x := l.x / (dz * th * view.x / view.y)
	var y := l.y / (dz * th)
	var at := Vector2((x + 1.0) * 0.5 * view.x, (1.0 - y) * 0.5 * view.y)
	var turn := 2
	_arrow.modulate.a = 1.0
	if l.z < 0.0 and absf(x) < .95 and absf(y) < .9:
		if l.length() < 2.6 and absf(x) < 0.45:
			return
		at.y -= (12.0 + roundf(2.0 * sin(_t * 4.0))) * k
		at.y = maxf(at.y, 14.0 * k)
	else:
		if not lost:
			return
		var a := atan2(-y * view.y, x * view.x)
		turn = posmod(roundi(a / (PI / 4.0)), 8)
		turn = 3 if turn == 2 else turn   # straight down is the other picture
		var m := 32.0 * k
		var r := minf((view.x / 2 - m) / maxf(absf(cos(a)), 1e-6), (view.y / 2 - m) / maxf(absf(sin(a)), 1e-6))
		at = Vector2(clampf(view.x / 2 + cos(a) * r, m, view.x - m), clampf(view.y / 2 + sin(a) * r, view.y * .24, view.y * .7))   # kept off the corners, where the clock and meters sit
		if _v != null and at.x > _over.position.x - 24.0 * k and at.y < _over.position.y + _size_now().y * _k() + 20.0 * k:   # below the slip, not on it
			at.y = _over.position.y + _size_now().y * _k() + 20.0 * k
		_arrow.modulate.a = .75 + .25 * (.5 + .5 * cos(_t * TAU))
	if turn != _turn:
		_turn = turn
		_arrow.queue_redraw()
	_arrow.size = Vector2(ARROW, ARROW) * k
	_arrow.position = ((at - _arrow.size * 0.5) / k).floor() * k
	_arrow.visible = true
