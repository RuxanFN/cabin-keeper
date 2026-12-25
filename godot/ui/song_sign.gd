class_name SongSign
extends Control
## The title's "now playing": a small snowy board let down on two ropes from the top right of the screen, three notes hopping
## beside the song's name. On the title it hangs a few seconds, is drawn up again and frees itself; with `stay` (the pause menu)
## it hangs until its owner frees it. On the art grid of the screen it is on (`k()`), and moves by whole art pixels. The art is `song_board`, `song_note`, `rope` from tools/bake_ui_art.py.

const TALL := 22         ## the board's art: 4 rows of snow, 17 of wood, its shadow
const HANG := 13.0       ## how far down it hangs, art pixels
const RIGHT := 24        ## clear of the screen's edge, and of the FPS counter in the corner
const NOTES_X := 12
const WORDS_X := 42
const HOLD := 6.0        ## s it stays down

var text := ""
var _stay := false
var _down := -float(TALL)   ## the board's top edge, art pixels below the screen's
var _t := 0.0


func _init(song: String, stay := false) -> void:
	text = song
	_stay = stay
	accessibility_name = "Now playing: " + song
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED   # the rope's twist
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_place()
	var tw := create_tween()
	if not _stay:
		tw.tween_interval(0.8)   # the title is still fading in
	tw.tween_property(self, "_down", HANG, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_callback(PixelUi._shed.bind(self)).set_delay(0.45)   # the ropes pull tight
	if _stay:
		return
	tw.tween_interval(HOLD)
	tw.tween_property(self, "_down", -float(TALL), 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)


## Screen pixels an art pixel: the signpost's on the title, the panels' on the pause menu.
func k() -> int:
	return PixelUi.px() if _stay else TrailBtn.k()


func _process(dt: float) -> void:
	_t += dt
	_place()
	queue_redraw()


func _place() -> void:
	var p := k()
	var words := PixelUi.pixel_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8 * p).x
	size = Vector2(WORDS_X + ceilf(words / p) + 13, TALL) * p
	position = Vector2(floorf(get_tree().root.size.x / float(p)) - RIGHT - size.x / p, roundf(_down)) * p


func _draw() -> void:
	var p := k()
	var wide := size.x / p
	PixelUi.box_at("song_board", 8, 21, 9, 1, p).draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
	var up := position.y / p + 10.0   # from the iron eyes to the top of the screen
	if up > 0.0:
		var rope := PixelUi.icon("rope")
		for x in [3.0, wide - 8.0]:
			draw_texture_rect_region(rope, Rect2(x * p, (10.0 - up) * p, 4 * p, up * p), Rect2(0, 0, rope.get_width(), up * PixelUi.px()))
	var note := PixelUi.icon("song_note")
	for i in 3:
		var hop := roundf(sin(_t * 5.0 - i * 1.1))
		draw_texture_rect(note, Rect2(Vector2(NOTES_X + i * 9, 8 + hop) * p, Vector2(8, 9) * p), false)
	for d in [[1, PixelUi.WOOD_LO], [0, PixelUi.CREAM]]:
		draw_string(PixelUi.pixel_font(), Vector2(WORDS_X, 15 + d[0]) * p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8 * p, d[1])
