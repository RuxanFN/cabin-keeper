class_name TrailBtn
extends Button
## One board of the title's trail signpost (Kevin's pick, 2026-12-20): an arrow cut to its word, lettered like the logo, snow on
## top, nailed to a post that `post` draws behind the boards. Picked (focus or hover) it lights up, its word turns gold, it slides out and a lantern glows on a hook at its tip;
## pressed it dips and sheds snow. The art is `arrow_a/b/c`, `post` and `lantern` from tools/bake_ui_art.py.

const POST_X := 13          ## art pixels from the list's left edge
const SLIDE := 6.0          ## how far the picked board slides out: more would pull it off the post
const OFF := [4, 0, 6, 2, 5, 1]   ## how far each board sticks out to the left of the next, so they look nailed up by hand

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
	custom_minimum_size = _size()
	PixelUi.wire(self)


## Screen pixels an art pixel: more than the panels' `px()` on a big window, so the boards keep up with the logo and its sign.
static func k() -> int:
	return maxi(PixelUi.px(), mini((Engine.get_main_loop() as SceneTree).root.size.y / 360, 5))


func _size() -> Vector2:
	return Vector2(OFF[_i % 6] + _board(), 20) * k()


func _board() -> int:
	return PixelUi.width(text) + 24


func _process(dt: float) -> void:
	custom_minimum_size = _size()   # a new window size
	z_index = 1 if has_focus() else 0   # the lantern's light falls over the next board
	var out := move_toward(_out, SLIDE if has_focus() else 0.0, dt * 45.0)
	if out != _out:
		_out = out
		queue_redraw()


func _draw() -> void:
	var p := k()
	var on := has_focus()
	var down := button_pressed
	var at := Vector2(OFF[_i % 6] + roundf(_out), 0)
	var art: String = "arrow_" + ["a", "b", "c"][_i % 3] + ("_down" if down else ("_lit" if on else ""))
	PixelUi.box_at(art, 8, 19, 16, 1, p).draw(get_canvas_item(), Rect2(at * p, Vector2(_board(), 20) * p))
	_put(PixelUi.letters(text, on), at + Vector2(8, 10 if down else 9))
	if on:
		_put(PixelUi.icon("lantern"), at + Vector2(_board() - 14, -10))   # its hook on the tip


## A picture made at `px()`, drawn at `k()`; unsmoothed, so its art pixels stay square.
func _put(t: Texture2D, at: Vector2) -> void:
	draw_texture_rect(t, Rect2(at * k(), t.get_size() / PixelUi.px() * k()), false)


## Draws the post behind the boards in `list`, from just above the first down past the bottom of the screen.
static func post(list: Container) -> void:
	list.draw.connect(func():
		var rows := list.get_children().filter(func(c): return c is TrailBtn and c.visible)
		if rows.is_empty():
			return
		var p := k()
		var top: float = floorf(rows[0].position.y / p) - 3.0
		var foot: float = ceilf((rows[-1].position.y + list.get_viewport_rect().size.y) / p)
		PixelUi.box_at("post", 1, 6, 1, 2, p).draw(list.get_canvas_item(), Rect2(Vector2(POST_X, top) * p, Vector2(10, foot - top) * p)))
	list.sort_children.connect(list.queue_redraw)
