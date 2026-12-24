class_name LoadingRail
extends Control
## The loading screen's progress (loading_screen.gd): a little engine steams along a railway to a halt, as far as the load has got. The
## line behind it is lit gold, the line ahead a dull blue; the halt's signal turns green when the game is ready. Drawn in art pixels
## (tools/bake_ui_art.py `rail_*`).

const LINE := 104             ## art pixels, from the end of the line to the halt
const ENGINE := Vector2i(28, 16)
const HALT := Vector2i(21, 14)
const WHEELS := [2, 8, 14]    ## where the drivers stand under the engine
const TURN := 3.0             ## art pixels a driver rolls per quarter of its picture
const AHEAD := Color(0.38, 0.45, 0.58)
const AHEAD_LO := Color(0.22, 0.27, 0.38)
const BEHIND := PixelUi.GOLD
const BEHIND_LO := Color("#A8703F")
const RED := Color("#E8705E")
const GREEN := Color("#8FE07A")
const PUFF := Color(0.80, 0.84, 0.92)

var at := 0.0                 ## 0..1, how far the engine is
var ready_ := false           ## the game is ready: the signal is green
var _puffs: Array = []        ## [place in art pixels, age, drift]
var _next := 0.0
var _glow: GradientTexture2D


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.0)])
	_glow = GradientTexture2D.new()
	_glow.gradient = g
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)


static func art_size() -> Vector2:
	return Vector2(LINE + HALT.x, 24)


## The engine's nose along the line, in art pixels.
func _nose() -> float:
	return lerpf(ENGINE.x, LINE - 2.0, at)


func tick(dt: float, speed: float) -> void:   # speed: of `at`, per second
	_next -= dt * (1.2 + minf(speed * 30.0, 5.0))   # harder work, more smoke
	if _next <= 0.0 and _puffs.size() < 14:
		_next = 1.0
		_puffs.append([Vector2(_nose() - 6.0, 6.0), 0.0, randf_range(-1.5, 1.5)])
	for p in _puffs:
		p[1] += dt
		p[0] += Vector2(-3.0 + p[2], -4.5 + p[1] * 1.5) * dt
	_puffs = _puffs.filter(func(p): return p[1] < 1.8)
	queue_redraw()


func _draw() -> void:
	var k := float(PixelUi.px())
	var o := (size - art_size() * k)   # bottom right
	var base := art_size().y           # the foot of the line
	var box := func(x: float, y: float, w: float, h: float, c: Color) -> void:
		draw_rect(Rect2(o + Vector2(roundf(x * k), y * k), Vector2(w, h) * k), c)
	var lit := _nose() - 4.0
	box.call(-1, base - 3, LINE + 1, 3, Color(PixelUi.OUTLINE, 0.75))   # the bed: a dark edge, so it reads on snow
	for x in range(0, LINE, 4):
		box.call(x, base - 2, 2, 1, BEHIND_LO if x < lit else AHEAD_LO)
	box.call(0, base - 3, LINE, 1, AHEAD)
	box.call(0, base - 3, roundf(lit), 1, BEHIND)
	var signal_at := Vector2(LINE + 16.5, base - HALT.y + 5.5)
	var lamp := GREEN if ready_ else RED
	_halo(o + Vector2(_nose() - 1.0, base - 12.5) * k, 15.0 * k, Color(PixelUi.GOLD, 0.55))
	_halo(o + signal_at * k, 12.0 * k, Color(lamp, 0.75))
	draw_texture(PixelUi.icon("rail_halt"), o + Vector2(LINE, base - HALT.y) * k)
	box.call(signal_at.x - 1.5, signal_at.y - 1.5, 3, 3, lamp)
	box.call(signal_at.x - 1.5, signal_at.y - 1.5, 1, 1, lamp.lightened(0.5))
	for p in _puffs:
		var s := 1.0 + floorf(p[1] * 1.7)   # one pixel, then two, then three
		box.call(roundf(p[0].x), roundf(p[0].y), s, s, Color(PUFF, 0.8 * (1.0 - p[1] / 1.8)))
	var e := o + Vector2(roundf((_nose() - ENGINE.x) * k), (base - 3 - ENGINE.y) * k)
	draw_texture(PixelUi.icon("rail_engine"), e)
	var turn := posmod(int(_nose() / TURN * 2.0), 4)
	for x: int in WHEELS:
		draw_texture(PixelUi.icon("rail_driver_%d" % turn), e + Vector2(x, 11) * k)


func _halo(mid: Vector2, r: float, c: Color) -> void:
	draw_texture_rect(_glow, Rect2(mid - Vector2(r, r), Vector2(r, r) * 2.0), false, c)
