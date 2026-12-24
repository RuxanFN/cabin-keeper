class_name TrailBtn
extends Button
## One board of the title's trail signpost: an arrow lettered like the logo, snow on top, nailed to the post that title.gd draws
## behind the boards, under the logo. All the boards are one length, so the menu reads as a list. Picked (focus or hover) it
## lights up, its word turns gold and it slides out a little; pressed it dips and sheds snow. No lantern, no swinging, and
## Continue is a board like the rest (Kevin, 2026-12-24). The art is `arrow_a/b/c` from tools/bake_ui_art.py.

const POST_X := 5           ## the post's left edge, art pixels from the boards'
const BOARD := 92           ## a board's length, tip included: room for the longest word (title.gd's check)
const WORD_X := 19          ## the word starts clear of the post and its nails
const SLIDE := 4.0          ## how far the picked board slides out: more would pull it off the post

var note := ""              ## Continue's run, floating beside the board while it is picked: NIGHT n, a coin, the coins
var coins := 0
var _i := 0
var _out := 0.0             ## how far the picked board has slid out, art pixels


func _init(word: String, i: int) -> void:
	_i = i
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	text = word   # for focus, accessibility and the checks; _draw letters it
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		add_theme_color_override(c, Color.TRANSPARENT)
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	add_theme_font_size_override("font_size", 1)   # the hidden word takes no room
	custom_minimum_size = Vector2(BOARD, 24) * k()
	PixelUi.wire(self)


## Screen pixels an art pixel: the main menu fills the same part of every screen, more than the panels' `px()` on a big one.
static func k() -> int:
	var win := (Engine.get_main_loop() as SceneTree).root.size
	return maxi(PixelUi.px(), mini(win.x / 640, win.y / 360))


func _process(dt: float) -> void:
	custom_minimum_size = Vector2(BOARD, 24) * k()   # a new window size
	var out := move_toward(_out, SLIDE if has_focus() else 0.0, dt * 40.0)
	if out != _out:
		_out = out
		queue_redraw()


func _draw() -> void:
	var p := k()
	var on := has_focus()
	var down := button_pressed
	var at := Vector2(roundf(_out), 0)
	var art: String = "arrow_" + ["a", "b", "c"][_i % 3] + ("_down" if down else ("_lit" if on else ""))
	PixelUi.box_at(art, 14, 21, 16, 1, p).draw(get_canvas_item(), Rect2(at * p, Vector2(BOARD, 22) * p))
	_put(PixelUi.letters(text, on), at + Vector2(WORD_X, 10 if down else 9))
	if note != "" and _out > 0.0:
		var a := _out / SLIDE
		var x := _say(note, BOARD + 10, a)
		var coin := PixelUi.icon("coin_small")
		_put(coin, Vector2(x + 7, 12 - coin.get_height() / PixelUi.px() / 2), a)
		_say(str(coins), x + 9 + coin.get_width() / PixelUi.px(), a)


## A few words over the scene in the HUD's way, cream with a dark outline, at `k()`. Returns where they end, in art pixels.
func _say(s: String, x: int, alpha: float) -> int:
	var f := PixelUi.pixel_font()
	var p := k()
	for d in [Vector2(0, 2), Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(0, 1), Vector2(1, 1), Vector2.ZERO]:
		var col := PixelUi.CREAM if d == Vector2.ZERO else PixelHud.DARK
		draw_string(f, (Vector2(x, 15) + d) * p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8 * p, Color(col, alpha))
	return x + roundi(f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8 * p).x / p)


## A picture made at `px()`, drawn at `k()`; unsmoothed, so its art pixels stay square.
func _put(t: Texture2D, at: Vector2, alpha := 1.0) -> void:
	draw_texture_rect(t, Rect2(at * k(), t.get_size() / PixelUi.px() * k()), false, Color(1, 1, 1, alpha))
