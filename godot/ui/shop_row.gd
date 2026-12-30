class_name ShopRow
extends Button
## One thing for sale on the shop's panel (ui/upgrade_board.gd): its picture, its name over what you get, and the price on a pill.
## It draws itself in art pixels, one unit each, on a page scaled up as a whole. The whole row is the button; picked, it gets gold light.

const H := 44
const PILL := Vector2(42, 17)
const WORDS := 162          ## art pixels a line of words has beside the usual pill

var id := ""
var title := ""
var says := ""
var word := ""              ## on the pill: "Owned", "30"...
var was := 0                ## the full price, under a marked-down one
var price := false          ## a coin before the word
var owned := false
var verb := "Buy"           ## what E does, at the foot of the page
var art := ""


func _init(p_id: String, p_art: String, p_title: String, p_says: String, p_word: String, off := false) -> void:
	id = p_id
	art = p_art
	title = p_title
	says = p_says
	word = p_word
	disabled = off
	price = p_word.is_valid_int()
	if id != "":
		set_meta("id", id)
	custom_minimum_size = Vector2(0, H)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	accessibility_name = "%s. %s %s%s" % [title, says, word, " coins" if price else ""]
	for s in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	PixelUi.wire(self)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


static func words(ci: CanvasItem, at: Vector2, text: String, col: Color) -> void:
	var f := PixelUi.keeper_font()
	ci.draw_string(f, at + Vector2(0, 8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, PixelUi.PAGE_EDGE)
	ci.draw_string(f, at + Vector2(0, 7), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, col)


static func wide(text: String) -> float:
	return PixelUi.keeper_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x - 1.0


## How far row `y` from the end of a round corner `r` pixels big starts in from the side, in whole pixels.
static func inset(y: int, r: int) -> int:
	return 0 if y >= r else r - floori(sqrt(r * r - (r - y - 0.5) ** 2) + 0.5)


## A pane with round corners stepped in whole pixels, a line along its foot that follows them and, if `top` shows, one along its head.
static func pane(ci: CanvasItem, at: Rect2, fill: Color, foot: Color, top := Color.TRANSPARENT, r := 5) -> void:
	var w := int(at.size.x)
	var h := int(at.size.y)
	ci.draw_rect(Rect2(at.position + Vector2(0, r), Vector2(w, h - 2 * r)), fill)
	for y in r:
		var i := inset(y, r)
		ci.draw_rect(Rect2(at.position + Vector2(i, y), Vector2(w - 2 * i, 1)), top if y == 0 and top.a > 0.0 else fill)
		var low := at.position + Vector2(i, h - 1 - y)
		if y == 0:
			ci.draw_rect(Rect2(low, Vector2(w - 2 * i, 1)), foot)
			continue
		var n := maxi(0, inset(y - 1, r) - i)   # the pixels of the curve this row shows under itself
		if n:
			ci.draw_rect(Rect2(low, Vector2(n, 1)), foot)
			ci.draw_rect(Rect2(low + Vector2(w - 2 * i - n, 0), Vector2(n, 1)), foot)
		ci.draw_rect(Rect2(low + Vector2(n, 0), Vector2(w - 2 * (i + n), 1)), fill)


## The one-pixel edge of such a pane.
static func edge(ci: CanvasItem, at: Rect2, col: Color, r: int) -> void:
	var w := int(at.size.x)
	var h := int(at.size.y)
	for x in [0, w - 1]:
		ci.draw_rect(Rect2(at.position + Vector2(x, r), Vector2(1, h - 2 * r)), col)
	for y in r:
		var i := inset(y, r)
		var n := maxi(1, inset(y - 1, r) - i) if y else w - 2 * i
		for v in [y, h - 1 - y]:
			ci.draw_rect(Rect2(at.position + Vector2(i, v), Vector2(n, 1)), col)
			if y:
				ci.draw_rect(Rect2(at.position + Vector2(w - i - n, v), Vector2(n, 1)), col)


func _draw() -> void:
	var on := has_focus()
	var faint := disabled and not owned
	var down := 1.0 if button_pressed and not disabled else 0.0
	if on:
		pane(self, Rect2(Vector2.ZERO, size), Color(PixelUi.GOLD, 0.24), PixelUi.GOLD, Color.TRANSPARENT, 6)
	draw_texture(PixelUi.faint(art) if faint else PixelUi.plain(art), Vector2(8, 7))
	words(self, Vector2(46, 10), title, PixelUi.PAGE_OFF if faint else PixelUi.GOLD_HI if on else PixelUi.CREAM_HI)
	words(self, Vector2(46, 24), says, PixelUi.PAGE_OFF_SOFT if faint else PixelUi.PAGE_SOFT)
	var w := wide(word)
	var pill := Vector2(maxf(PILL.x, ceilf(w) + 14.0), PILL.y)
	var at := Vector2(size.x - 8.0 - pill.x, 13.0 - (5.0 if was else 0.0) + down)
	if owned:
		words(self, at + Vector2(floorf((pill.x - w) / 2.0), 5), word, PixelUi.DONE)
		return
	var lit := on and not disabled
	if lit:
		pane(self, Rect2(at, pill), PixelUi.GOLD, Color("#B98543"), PixelUi.GOLD_HI)
	else:
		pane(self, Rect2(at, pill), Color(PixelUi.CREAM, 0.05 if faint else 0.12), Color(PixelUi.CREAM, 0.05 if faint else 0.31))
	var x := at.x + floorf((pill.x - w - (9.0 if price else 0.0)) / 2.0)
	if price:
		draw_texture(PixelUi.plain("coin_on_gold" if lit else "coin_small"), Vector2(x, at.y + 5), Color(1, 1, 1, 0.5) if faint else Color.WHITE)
		x += 9.0
	if lit:
		draw_string(PixelUi.keeper_font(), Vector2(x, at.y + 12), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#3A2218"))
	else:
		words(self, Vector2(x, at.y + 5), word, PixelUi.PAGE_OFF if faint else PixelUi.CREAM_HI)
	if was:
		var t := "was %d" % was
		words(self, Vector2(at.x + floorf((pill.x - wide(t)) / 2.0), at.y + 21), t, PixelUi.PAGE_OFF_SOFT)
