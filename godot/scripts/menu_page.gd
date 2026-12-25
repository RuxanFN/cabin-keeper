class_name MenuPage
extends Control
## The list on a food place's menu (data/menus.gd), drawn into a SubViewport that food_counter.gd lays over the clay board's
## blank page: what to have here, what to take home, each with its picture, price and a word about it. The picked row is
## filled in the menu's own colour. Silkscreen for names, numbers and keys, Nunito for sentences, as the rest of the UI.

const W := 392.0
const H := 472.0
const HEAD := 24.0
const TOP := 38.0
const FOOT := 30.0
const ART := 4   ## the pictures are drawn this many times their size, for the page's 3x texture

static var _art := {}
var place: Dictionary
var sel := -1            ## the row picked while the menu is in the keeper's hands; -1 lying on the counter
var said := ""           ## a line in the footer ("Not enough coins")
var _rows: Array[Rect2] = []


func _init(p: Dictionary) -> void:
	place = p
	size = Vector2(W, H)
	var row := minf(64.0, (H - TOP - FOOT - 2 * HEAD - 4) / p.items.size())   # a short menu is set wider
	var y := TOP
	var togo := false
	for i in p.items.size():
		if i == 0 or (p.items[i].has("stock") and not togo):
			togo = p.items[i].has("stock")
			y += HEAD
		_rows.append(Rect2(6, y, W - 12, row - 2))
		y += row


## The row under a point of the page, -1 for none.
func row_at(p: Vector2) -> int:
	return _rows.find_custom(func(r): return r.has_point(p))


func row_middle(i: int) -> Vector2:
	return _rows[i].get_center()


static func picture(name: String) -> Texture2D:
	if not _art.has(name):
		var img: Image = (load("res://assets/px/%s.png" % name) as Texture2D).get_image()
		img.resize(img.get_width() * ART, img.get_height() * ART, Image.INTERPOLATE_NEAREST)
		_art[name] = ImageTexture.create_from_image(img)
	return _art[name]


func _draw() -> void:
	var px: Font = load(PixelUi.PIXEL)
	var say: Font = load(PixelUi.UI_800)
	var ink := Color.hex(int(place.ink) << 8 | 255)
	var accent := Color.hex(int(place.accent) << 8 | 255)
	var paper := Color.hex(int(place.paper) << 8 | 255)
	var purse := int(GameState.g.get("coins", 0))
	draw_rect(Rect2(0, 0, W, H), paper)
	draw_string(load(PixelUi.UI_800_I), Vector2(0, 25), place.motto, HORIZONTAL_ALIGNMENT_CENTER, W, 18, accent)
	for i: int in place.items.size():
		var it: Dictionary = place.items[i]
		var r := _rows[i]
		if i == 0 or (it.has("stock") and not place.items[i - 1].has("stock")):
			_heading(px, "To take home" if it.has("stock") else "To have now", r.position.y - 7, accent)
		var on := i == sel
		var poor := sel >= 0 and int(it.price) > purse
		var col := paper if on else ink
		if poor and not on:
			col.a = 0.45
		if on:
			draw_style_box(_fill(accent), r)
		draw_texture_rect(picture("fd_" + it.id), Rect2(r.position + Vector2(24, r.size.y / 2 - 19), Vector2(37.33, 38.67)), false, Color(1, 1, 1, 0.55 if poor else 1.0))
		draw_string(px, r.position + Vector2(6, r.size.y / 2 + 6), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col if on else Color(accent, col.a))
		var at := r.position + Vector2(70, r.size.y / 2 - 3)
		draw_string(px, at, it.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
		var cost := str(int(it.price))
		var right := r.end.x - 8
		var cw := px.get_string_size(cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(px, Vector2(right - cw, at.y), cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
		_coin(Vector2(right - cw - 20, at.y - 14))
		var x := at.x + px.get_string_size(it.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 7
		while x < right - cw - 26:   # the dotted line across to the price
			draw_rect(Rect2(x, at.y - 2, 2, 2), Color(col, col.a * 0.5))
			x += 7
		draw_string(say, at + Vector2(0, 19), it.desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(col, col.a * 0.85))
	var y := H - 11
	draw_rect(Rect2(10, H - FOOT, W - 20, 2), Color(accent, 0.5))
	if sel < 0:
		draw_string(load(PixelUi.UI_800_I), Vector2(0, y), "Thank you, come again", HORIZONTAL_ALIGNMENT_CENTER, W, 14, ink)
		return
	draw_string(say, Vector2(12, y), said if said != "" else "E or click to order, Esc to put it back", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, accent if said != "" else ink)
	var pw := px.get_string_size(str(purse), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	draw_string(px, Vector2(W - 14 - pw, y), str(purse), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
	_coin(Vector2(W - 34 - pw, y - 14))


func _heading(px: Font, text: String, y: float, accent: Color) -> void:
	var w := px.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(px, Vector2((W - w) / 2, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, accent)
	for x in [10.0, (W + w) / 2 + 10]:
		draw_rect(Rect2(x, y - 5, (W - w) / 2 - 20, 2), Color(accent, 0.5))


func _coin(at: Vector2) -> void:
	draw_texture_rect(picture("coin_small"), Rect2(at, Vector2(16, 16)), false)


func _fill(c: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_corner_radius_all(6)
	return b
