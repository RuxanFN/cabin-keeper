class_name BiscuitLogo
extends Control
## The logo on the title: the cabin, Biscuit asleep, CABIN KEEPER (Kevin, 2026-12-25). Smoke climbs from the chimney, her back rises
## and falls, Z's drift up from her head, and now and then an ear or the tip of her tail flicks. Her eyes stay shut, and the Z's fade in
## and out: nothing blinks. All in whole art pixels, at `PixelUi.px()`. Art and the numbers below: tools/bake_logo_biscuit.py.

const LOGO := preload("res://assets/ui/logo/logo.png")        ## all but Biscuit
const BISCUIT := preload("res://assets/ui/logo/biscuit.png")  ## a column per breath; rows: still, ear 1, ear 2, tail 1, tail 2
const SMOKE := preload("res://assets/ui/logo/smoke.png")
const SIZE := Vector2(225, 193)
const BOX := Rect2(101, 14, 124, 98)     ## where Biscuit goes on the logo
const PUFF := Vector2(40, 52)            ## a frame of smoke
const PUFFS := 24
const PUFF_FPS := 7.0
const SMOKE_AT := Vector2(43, -45)       ## its foot is behind the chimney's cap
const BREATH := 4.4                      ## s, in and out
const EAR := [1, 2, 1, 0, 1, 2, 1]       ## the rows of a flick
const TAIL := [3, 3, 4, 4, 4, 3, 3]
const Z := [["######", "....##", "...##.", ".##...", "##....", "######"], ["########", "########", ".....##.", "...##...", ".##.....", "########", "########"],
		["##########", "##########", "......###.", "....###...", "..###.....", ".###......", "##########", "##########"]]   ## small near her, bigger as they go
const Z_FROM := Vector2(146, 13)         ## between her ears
const Z_LIFE := 6.0                      ## s from her head to gone
const Z_RISE := 38.0

var _t := 0.0
var _flick: Array = []
var _next := 5.0         ## when the next flick starts
var _began := 0.0


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	accessibility_name = "Cabin Keeper"


## The logo and the menu's words under it, at the left of a window of size `vp`. `col` holds the logo, `gap` and a box with the `words`.
static func place(col: Control, logo: Control, gap: Control, words: Array, vp: Vector2) -> void:
	var k := PixelUi.px()
	var zoom := PixelUi.title_zoom()
	var t := k * zoom   # screen pixels per art pixel
	col.scale = Vector2(zoom, zoom)
	logo.custom_minimum_size = SIZE * k
	for b in words:
		b.fit()
	gap.custom_minimum_size.y = roundf(MenuWord.step(MenuWord.screen().y) / 2.0 - 5.0) * k
	var spare := vp.y - col.get_combined_minimum_size().y * zoom
	var at := Vector2(maxf(vp.x * 0.058, 24.0 * t), clampf(spare * 0.5, minf(46.0 * t, spare * 0.6), spare))   # 46: room for the chimney's smoke
	col.position = (at / t).floor() * t
	col.size = Vector2.ZERO   # shrink to what shows


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_t += dt
	if _t >= _next:
		_flick = [EAR, EAR, TAIL].pick_random()
		_began = _t
		_next = _t + randf_range(7.0, 14.0)
	queue_redraw()


func _draw() -> void:
	var p := PixelUi.px()
	_piece(SMOKE, Rect2(int(_t * PUFF_FPS) % PUFFS * PUFF.x, 0, PUFF.x, PUFF.y), SMOKE_AT, p)
	_piece(LOGO, Rect2(Vector2.ZERO, SIZE), Vector2.ZERO, p)
	var i := int((_t - _began) / 0.08)
	var row: int = _flick[i] if i < _flick.size() else 0
	_piece(BISCUIT, Rect2(Vector2(roundi(1.0 - cos(_t * TAU / BREATH)), row) * BOX.size, BOX.size), BOX.position, p)
	for n in 3:
		_z(fmod(_t / Z_LIFE + n / 3.0, 1.0), p)


func _piece(tex: Texture2D, from: Rect2, at: Vector2, p: int) -> void:
	draw_texture_rect_region(tex, Rect2(at * p, from.size * p), from)


## One Z, `u` of its way from her head to gone.
func _z(u: float, p: int) -> void:
	var a := smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.7, 1.0, u))
	var g: Array = Z[0 if u < 0.3 else 1 if u < 0.62 else 2]
	var at := (Z_FROM + Vector2(u * 22.0 + sin(u * TAU * 1.2) * 2.5 - g[0].length() / 2.0, -u * Z_RISE - g.size() / 2.0)).round()
	for pass_ in 2:   # the dark edge, then the letter: no pixel is laid twice, or it shows through while fading
		for y in range(-1, g.size() + 1):
			for x in range(-1, g[0].length() + 1):
				var on := _on(g, x, y)
				if on if pass_ else (not on and (_on(g, x - 1, y) or _on(g, x + 1, y) or _on(g, x, y - 1) or _on(g, x, y + 1))):
					draw_rect(Rect2((at + Vector2(x, y)) * p, Vector2(p, p)), Color(PixelUi.CREAM if pass_ else PixelUi.OUTLINE, a))


static func _on(g: Array, x: int, y: int) -> bool:
	return y >= 0 and y < g.size() and x >= 0 and x < g[0].length() and g[y][x] == "#"
