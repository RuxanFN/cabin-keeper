class_name MenuWord
extends Button
## One line of the title's menu, under the logo and centred on it: a word in the logo's lettering at double height, over the scene.
## Only the picked one (focus or hover) has wood behind it, a lit snowy plank, and turns gold (Kevin, 2026-12-25). Pressed, it dips
## and sheds snow. Everything is on the logo's art grid, `PixelUi.px()`.

const PLANK := 180          ## the plank's length: room for the longest word (title.gd's check)
const LETTERS := 17         ## double height with its dark edge
const NOTE := 14            ## the line under Continue

var note := ""              ## Continue's run, always under it: NIGHT n, a coin, the coins
var coins := 0
var _words := {}            ## the lettering, plain and gold: kept, for a drawn texture let go of turns white
var _of := ""               ## what `_words` spells, at which size


func _init(word: String) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	text = word   # for focus, accessibility and the checks; _draw letters it
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		add_theme_color_override(c, Color.TRANSPARENT)
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	add_theme_font_size_override("font_size", 1)   # the hidden word takes no room
	fit()
	PixelUi.wire(self)


## Art pixels from one word to the next on a screen `h` art pixels high: the whole menu fits in 360, and opens up on a taller one.
static func step(h: int) -> int:
	return clampi(21 + (h - 360) / 20, 21, 26)


## The break between Continue's run and the rest of the menu.
static func rest(h: int) -> int:
	return clampi(6 + (h - 360) / 15, 6, 14)


static func screen() -> Vector2i:
	return (Engine.get_main_loop() as SceneTree).root.size / PixelUi.px()


func fit() -> void:
	var h := screen().y
	custom_minimum_size = Vector2(BiscuitLogo.SIZE.x, step(h) + (NOTE + rest(h) if note != "" else 0)) * PixelUi.px()


func _draw() -> void:
	var p := PixelUi.px()
	var on := has_focus()
	var down := button_pressed
	var row := step(screen().y)
	var mid := Vector2(floorf(BiscuitLogo.SIZE.x / 2.0), floorf(row / 2.0) + (1 if down else 0))
	if on:
		var wood := clampi(row - 2, 19, 23)   # under 4 of snow
		PixelUi.box_at("plank_snow_down" if down else "plank_snow_lit", 14, 13, 14, 6, p).draw(get_canvas_item(),
				Rect2(Vector2(mid.x - PLANK / 2.0, mid.y - floorf(wood / 2.0) - 4) * p, Vector2(PLANK, wood + 5) * p))
	if _of != "%s@%d" % [text, p]:
		_of = "%s@%d" % [text, p]
		_words = {false: PixelUi.big_letters(text, PixelUi.CREAM, PixelUi.CREAM_HI, PixelUi.OUTLINE), true: PixelUi.big_letters(text, PixelUi.GOLD, PixelUi.GOLD_HI, PixelUi.OUTLINE)}
	var tex: Texture2D = _words[on]
	draw_texture(tex, (mid - Vector2(floorf(tex.get_width() / p / 2.0), LETTERS / 2)) * p)
	if note != "":
		_run(Vector2(mid.x, row + NOTE - 4))


## "NIGHT n", a coin, the coins: centred on `at.x`, standing on `at.y`.
func _run(at: Vector2) -> void:
	var p := PixelUi.px()
	var coin := PixelUi.icon("coin_small")
	var cw := coin.get_width() / p
	var a := _wide(note)
	var x := floorf(at.x - (a + 8 + cw + 3 + _wide(str(coins))) / 2.0)
	_say(note, Vector2(x, at.y))
	draw_texture(coin, Vector2(x + a + 8, at.y - 3 - coin.get_height() / p / 2) * p)
	_say(str(coins), Vector2(x + a + 8 + cw + 3, at.y))


static func _wide(s: String) -> int:
	var p := PixelUi.px()
	return ceili(PixelUi.pixel_font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8 * p).x / p)


## A few words over the scene in the HUD's way, cream with a dark edge.
func _say(s: String, at: Vector2) -> void:
	var p := PixelUi.px()
	for d in [Vector2(0, 2), Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(0, 1), Vector2(1, 1), Vector2.ZERO]:
		draw_string(PixelUi.pixel_font(), (at + d) * p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8 * p, PixelUi.CREAM if d == Vector2.ZERO else PixelUi.OUTLINE)
