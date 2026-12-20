class_name TrailBtn
extends Button
## One board of the title's trail signpost (Kevin's pick, 2026-12-20): an arrow cut to its word, lettered like the logo, snow on
## top, nailed to a post that `post` draws behind the boards. Picked (focus or hover) it lights up, slides out and a flame burns at its
## tip; pressed it dips and sheds snow. The art is `arrow_a/b/c` and `post` from tools/bake_ui_art.py.

const POST_X := 13          ## art pixels from the list's left edge
const OFF := [4, 0, 6, 2, 5, 1]   ## how far each board sticks out to the left of the next, so they look nailed up by hand

var _i := 0
var _out := 0.0             ## how far the picked board has slid out, art pixels
var _beat := -1


func _init(word: String, i: int) -> void:
	_i = i
	text = word   # for focus, accessibility and the checks; _draw letters it
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		add_theme_color_override(c, Color.TRANSPARENT)
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	add_theme_font_size_override("font_size", 1)   # the hidden word takes no room
	PixelUi.fit(self, Vector2(OFF[_i % 6] + _board(), 20))
	PixelUi.wire(self)


func _board() -> int:
	return PixelUi.width(text) + 24


func _process(dt: float) -> void:
	var beat := Time.get_ticks_msec() / 220
	var out := move_toward(_out, 3.0 if has_focus() else 0.0, dt * 30.0)
	if out != _out or (has_focus() and beat != _beat):
		_out = out
		_beat = beat
		queue_redraw()


func _draw() -> void:
	var p := PixelUi.px()
	var on := has_focus()
	var down := button_pressed
	var at := Vector2(OFF[_i % 6] + roundf(_out), 0)
	var art: String = "arrow_" + ["a", "b", "c"][_i % 3] + ("_down" if down else ("_lit" if on else ""))
	PixelUi.draw_art(self, art, Rect2(at.x, 0, _board(), 20), 8, 19, 16, 1)
	draw_texture(PixelUi.letters(text, on), (at + Vector2(8, 10 if down else 9)) * p)
	if on:
		draw_texture(PixelUi.icon("flame_%d" % [0, 1, 0, 2][posmod(_beat, 4)]), Vector2(at.x + _board(), 5) * p)


## Draws the post behind the boards in `list`, from just above the first to a drift of snow below the last.
static func post(list: Container) -> void:
	list.draw.connect(func():
		var rows := list.get_children().filter(func(c): return c is TrailBtn and c.visible)
		if rows.is_empty():
			return
		var p := PixelUi.px()
		var top: float = floorf(rows[0].position.y / p) - 3.0
		var foot: float = ceilf(rows[-1].position.y / p) + 27.0
		PixelUi.draw_art(list, "post", Rect2(POST_X, top, 10, foot - top), 1, 6, 1, 2)
		list.draw_texture(PixelUi.icon("drift"), Vector2(POST_X - 8, foot - 4) * p))
	list.sort_children.connect(list.queue_redraw)
