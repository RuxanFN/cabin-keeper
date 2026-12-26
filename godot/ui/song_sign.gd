class_name SongSign
extends Control
## "Now playing": a small record turning beside the song's name, floating over the scene at the top right of the screen like the
## HUD, no board behind it (Kevin, 2026-12-25). On the title it slides in, stays a few seconds, slides out again and frees itself;
## with `stay` (the pause menu) it is there until its owner frees it. On the art grid of the screen it is on (`k()`), and moves by
## whole art pixels. The art is `song_record` from tools/bake_ui_art.py.

const RECORD := 17       ## the record's art, square: TURNS of them side by side
const TURNS := 8
const RPM := 33.3
const WORDS_X := RECORD + 6
const TOP := 12          ## from the top of the screen, art pixels
const RIGHT := 24        ## clear of the screen's edge, and of the FPS counter in the corner
const SLIDE := 14.0      ## how far it comes in from the right
const HOLD := 6.0        ## s it stays

var text := ""
var _stay := false
var _in := 0.0           ## 0 gone, 1 in place
var _t := 0.0


func _init(song: String, stay := false) -> void:
	text = song
	_stay = stay
	accessibility_name = "Now playing: " + song
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_place()
	var tw := create_tween()
	if not _stay:
		tw.tween_interval(0.8)   # the title is still fading in
	tw.tween_property(self, "_in", 1.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _stay:
		return
	tw.tween_interval(HOLD)
	tw.tween_property(self, "_in", 0.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)


## Screen pixels an art pixel: the panels' on the pause menu; on the title, seen for a moment beside a big logo, a step more at 1080p.
func k() -> int:
	var win := get_tree().root.size
	return PixelUi.px() if _stay else maxi(PixelUi.px(), mini(win.x / 640, win.y / 360))


func _process(dt: float) -> void:
	_t += dt
	_place()
	queue_redraw()


func _place() -> void:
	var p := k()
	var words := PixelUi.pixel_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8 * p).x
	size = Vector2(WORDS_X + ceilf(words / p) + 1, RECORD) * p
	position = Vector2(floorf(get_tree().root.size.x / float(p)) - RIGHT - size.x / p + roundf((1.0 - _in) * SLIDE), TOP) * p
	modulate.a = _in


func _draw() -> void:
	var p := k()
	var side := RECORD * PixelUi.px()
	draw_texture_rect_region(PixelUi.icon("song_record"), Rect2(Vector2.ZERO, Vector2(RECORD, RECORD) * p), Rect2(int(_t * RPM / 60.0 * TURNS) % TURNS * side, 0, side, side))
	for d in [Vector2(0, 2), Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(0, 1), Vector2(1, 1), Vector2.ZERO]:   # a dark edge, as the HUD's words have
		draw_string(PixelUi.pixel_font(), (Vector2(WORDS_X, 11) + d) * p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8 * p, PixelUi.CREAM if d == Vector2.ZERO else PixelUi.OUTLINE)
