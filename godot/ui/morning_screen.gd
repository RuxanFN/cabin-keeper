class_name MorningScreen
extends CanvasLayer
## 1.0's #morningScreen: the inn ledger after a night, over the dawn from the porch. A paper page in a log frame
## (ui/pixel_ui.gd), its heading on the board, in two columns. Left: the night's date, a ruled row per guest (the bowl they
## had, their name, pixel stars and the tip, what happened in a tooltip) and the purse at its foot. Right: notes, news and
## tomorrow's weather. The columns scroll when the night is long. `show_tally(MorningTally.run(...))` fills it; the buttons
## emit `next_night` and `shop` (the shop PR sets `has_shop`). `show_ending` is 1.0's showEnding for the morning after the
## solstice.

signal next_night
signal shop
signal restart

const LEFT := 212      ## art pixels: the guests' column
const RIGHT := 196     ## art pixels: the notes' column
const MARGIN := 3      ## art pixels kept clear round the page, above its heading board too; more, and the largest text scrolls at 720p
const STAR_W := 49     ## art pixels: five stars, so the column lines up
const TIP_W := 28
const LEAD := {"Guest book": "slip", "Cat": "paw", "Bonus": "coin_small", "Passed by": "house"}   ## a picture before a news line

var has_shop := false
var _root: Control
var _center: CenterContainer
var _col: VBoxContainer     ## the page's column: the two columns, then the buttons
var _both: HBoxContainer   ## the two columns, what scrolls
var _left: VBoxContainer
var _right: VBoxContainer
var _scroll: ScrollContainer
var buttons: Array[Button] = []
var _stars: Array[Control] = []   ## tonight's, stamped in one by one


func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = PixelUi.theme()
	add_child(_root)
	_root.add_child(UiStyle.wash(Vector2(0.5, 0.48), Vector2(0.6, 0.85), Color(0.055, 0.035, 0.027, 0.86), Color(0.055, 0.035, 0.027, 0.66), Color(0.055, 0.035, 0.027, 0.42), 0.55))   # `.gm`
	_center = CenterContainer.new()
	_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_center)
	PixelUi.on_grid(_center)
	_root.resized.connect(_fit_columns)


## A new page titled `title`; `date` heads its left column.
func _page(title: String, date: String) -> void:
	for c in _center.get_children():
		_center.remove_child(c)
		c.queue_free()
	buttons.clear()
	_stars.clear()
	var sheet := PixelUi.panel(title)
	_center.add_child(sheet)
	_col = PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 4) as VBoxContainer
	sheet.add_child(_col)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_col.add_child(PixelUi.faded(_scroll))
	_both = PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 0) as HBoxContainer
	_both.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_both)
	_left = PixelUi.fit(VBoxContainer.new(), Vector2(LEFT, 0), 0) as VBoxContainer
	_right = PixelUi.fit(VBoxContainer.new(), Vector2(RIGHT, 0), 0) as VBoxContainer
	_both.add_child(_left)
	_both.add_child(_gutter())
	_both.add_child(_right)
	_both.add_child(PixelUi.fit(Control.new(), Vector2(6, 0)))   # clear of the scrollbar
	_left.add_child(PixelUi.label(date.to_upper(), "PxHead", HORIZONTAL_ALIGNMENT_RIGHT))
	_both.minimum_size_changed.connect(_fit_columns)
	_col.minimum_size_changed.connect(_fit_columns.call_deferred)


## A fold in the paper between the two columns.
func _gutter() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var k := PixelUi.px()
		var x := floorf(c.size.x * 0.5 / k) * k
		c.draw_rect(Rect2(x - k, 0, k, c.size.y), PixelUi.PAPER_LINE)
		c.draw_rect(Rect2(x, 0, k, c.size.y), Color(PixelUi.INK_SOFT, 0.35)))
	c.resized.connect(c.queue_redraw)
	return PixelUi.fit(c, Vector2(15, 0))


## As tall as the columns, as far as the window lets the page grow: a short night has no empty paper, a long one scrolls.
func _fit_columns() -> void:
	if not is_instance_valid(_both):
		return
	var rest := (_col.get_parent() as Control).get_combined_minimum_size().y - _scroll.custom_minimum_size.y   # all but the columns
	var room := _root.size.y - rest - (2 * MARGIN + PixelUi.SIGN_UP) * PixelUi.px()
	_scroll.custom_minimum_size.y = maxf(0.0, minf(_both.get_combined_minimum_size().y, room))


func _text(text: String, variation := "PxBody", align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := PixelUi.label(text, variation, align)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _icon(name: String, art: int) -> TextureRect:
	var r := PixelUi.icon_rect(name)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return PixelUi.fit(r, Vector2(art, art)) as TextureRect


## A ruled line across a column in the paper's line colour; `double` for the rule under the column heads and over the purse.
func _rule(double := false) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var k := PixelUi.px()
		c.draw_rect(Rect2(0, 0, c.size.x, k), PixelUi.PAPER_LINE.darkened(0.08))
		if double:
			c.draw_rect(Rect2(0, 2 * k, c.size.x, k), PixelUi.PAPER_LINE.darkened(0.08)))
	return PixelUi.fit(c, Vector2(0, 3 if double else 1))


func _cols(a: Control, b: Control, c: Control) -> HBoxContainer:
	var h := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 4) as HBoxContainer
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	h.add_child(PixelUi.fit(b, Vector2(STAR_W, 0)))
	h.add_child(PixelUi.fit(c, Vector2(TIP_W, 0), -1, true))
	return h


## GUEST / STARS / TIP over the ruled columns.
func _heads() -> void:
	_left.add_child(PixelUi.gap(2))
	_left.add_child(_cols(PixelUi.label("GUEST", "PxHead"), PixelUi.label("STARS", "PxHead", HORIZONTAL_ALIGNMENT_CENTER), PixelUi.label("TIP", "PxHead", HORIZONTAL_ALIGNMENT_RIGHT)))
	_left.add_child(_rule(true))


## A guest: the bowl they had (an empty one if they went hungry, the door if they never came in), their name, stars and tip.
func _ledger_row(r: Dictionary) -> void:
	var none: bool = r.stars == "" and r.tip == 0 and r.sub == "never made it to the door"
	var who := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 4) as HBoxContainer
	who.mouse_filter = Control.MOUSE_FILTER_PASS
	who.tooltip_text = r.sub
	var dish := String(r.get("dish", ""))
	who.add_child(_icon("hz_door" if none else (Recipes.DISH_PX.get(dish, "bowl") if dish != "" else "bowl"), 16))
	var n := PixelUi.label(r.who, "PxName")
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.clip_text = true
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_child(n)
	var stars := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 1) as HBoxContainer
	stars.alignment = BoxContainer.ALIGNMENT_CENTER
	stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for ch in String(r.stars):
		var s := _icon("star" if ch == "*" else "star_half", 9)
		s.modulate.a = 0.0
		stars.add_child(s)
		_stars.append(s)
	var tip := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 2) as HBoxContainer
	tip.alignment = BoxContainer.ALIGNMENT_END
	tip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not none:
		tip.add_child(_icon("coin_small", 7))
	var t := PixelUi.label("0" if none else "+%d" % r.tip, "PxText", HORIZONTAL_ALIGNMENT_RIGHT)
	PixelUi.fit(t, Vector2(20, 0))   # room for "+99": every coin stands in one column
	t.add_theme_color_override("font_color", PixelUi.INK_SOFT if none else PixelUi.LEAF)
	tip.add_child(t)
	_left.add_child(PixelUi.gap(2))
	_left.add_child(_cols(who, stars, tip))
	_left.add_child(PixelUi.gap(1))
	_left.add_child(_rule())


## A heading in the right column, with stitches either side (the shop's).
func _section(text: String) -> void:
	_right.add_child(UpgradeBoard.h4(text, _right.get_child_count() == 0))
	_right.add_child(PixelUi.gap(2))


## A line in the right column: a small picture or word, then the sentence.
func _entry(lead: Control, text: String, variation := "PxBody") -> void:
	var h := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 4) as HBoxContainer
	lead.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(lead)
	h.add_child(_text(text, variation))
	_right.add_child(h)
	_right.add_child(PixelUi.gap(3))


## The rest of a column, so what follows sits at its foot.
func _fill(page: VBoxContainer) -> void:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(c)


## Stamps the stars in, each landing from twice its size with a rising tick. Returns the seconds it takes.
func _stamp() -> float:
	if _stars.is_empty():
		return 0.0
	var step := minf(0.09, 2.0 / _stars.size())   # a full inn takes no longer than two seconds
	var tw := _col.create_tween()
	tw.tween_interval(0.35)
	for i in _stars.size():
		var s := _stars[i]
		tw.tween_callback(func():
			s.modulate.a = 1.0
			s.pivot_offset = s.size * 0.5
			s.scale = Vector2(2, 2))
		tw.tween_interval(step)
		tw.tween_callback(func(): s.scale = Vector2.ONE)
	return 0.35 + step * _stars.size()


## What the night came to, ruled off at the foot of the left column: a label and its number on each line.
## A fourth entry, [from, to, format], rolls the number after `wait` seconds.
func _purse(items: Array, wait := 0.0) -> void:
	_fill(_left)
	_left.add_child(PixelUi.gap(4))
	_left.add_child(_rule(true))
	for it in items:
		var h := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 3) as HBoxContainer
		var a := PixelUi.label(it[0], "PxBody")
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(a)
		if it.size() > 2 and it[2] != "":
			h.add_child(_icon(it[2], 9 if it[2] == "star" else 16))
		var b := PixelUi.label(it[1], "PxText")
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
		_left.add_child(PixelUi.gap(2))
		_left.add_child(h)
		if it.size() > 3:
			PixelUi.count(b, it[3][0], it[3][1], it[3][2], wait)


func _button(text: String, handler: Callable) -> Button:
	var b: MenuBtn = MenuBtn.main(text) if buttons.is_empty() else MenuBtn.quiet(text)
	b.pressed.connect(handler)
	b.size_flags_vertical = Control.SIZE_SHRINK_END   # the snowy plank is taller: both boards stand on one line
	if buttons.is_empty():
		_col.add_child(PixelUi.gap(1))
		var row := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 6) as HBoxContainer
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.sort_children.connect(func():   # centred boards land between art pixels when the row's spare room is odd
			var k := PixelUi.px()
			for c in row.get_children():
				c.position.x = floorf(c.position.x / k) * k)
		_col.add_child(row)
	_col.get_child(-1).add_child(b)
	buttons.append(b)
	return b


func _open() -> void:
	visible = true
	GameState.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	visible = false
	GameState.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func show_tally(t: Dictionary) -> void:
	_open()
	var g: Dictionary = GameState.g
	_page("A quiet night" if t.empty else "The inn ledger",
		"Night %d%s · %s" % [t.night, "" if t.night > GameState.FINAL_NIGHT else " of %d" % GameState.FINAL_NIGHT, t.tier])
	_heads()
	if t.empty:
		_left.add_child(PixelUi.gap(4))
		_left.add_child(_text("Just you, %s, and the fire." % g.catName, "PxName", HORIZONTAL_ALIGNMENT_CENTER))
	for r in t.rows:
		_ledger_row(r)
	if not t.story.is_empty() or t.letter != "":
		_section("Notes")
		if not t.story.is_empty():
			_entry(_icon("slip", 12), t.story.note)
			if t.story.gift != "":
				_entry(_icon("slip", 12), "%s: %s" % [t.story.gift, t.story.effect])
		if t.letter != "":
			_entry(_icon("letter", 11), "A letter from %s is waiting by the road." % t.letter)
	if not t.news.is_empty():
		_section("News")
		for n in t.news:
			var lead: Control = _icon(LEAD[n[0]], 12) if LEAD.has(n[0]) else PixelUi.label(String(n[0]).to_upper(), "PxText")
			lead.tooltip_text = n[0]
			_entry(lead, n[1])
	if t.forecast != "":
		_section("Tomorrow night")
		_entry(_icon("w_snow", 16), t.forecast)
	var delay := _stamp()
	if t.earned > 0:
		var pay := _col.create_tween()
		pay.tween_interval(delay)
		pay.tween_callback(func():
			if visible:
				Sfx.play("ledger_pay"))
		if GameState.n.get("bonusWon", 0) > 0 or t.rows.any(func(r): return r.tip >= 25):
			pay.tween_interval(0.56)
			pay.tween_callback(func():
				if visible:
					Sfx.play("extra_tip"))
	_purse([["Earned last night", "", "", [0, int(t.earned), "+%d"]], ["Coins", "", "coin", [maxi(0, int(t.coins) - int(t.earned)), int(t.coins), "%d"]]], delay)
	_button("Light the fire for night %d" % (t.night + 1), func(): next_night.emit())
	if has_shop:
		_button("Visit the shop", func(): shop.emit())
	buttons[0].call_deferred("grab_focus")


func show_ending() -> void:
	Sfx.play("friend_bell")
	_open()
	var g: Dictionary = GameState.g
	var avg := "%.1f" % (float(g.starSum) / g.ratings) if g.ratings else "0"
	var D := preload("res://data/guests_data.gd")
	var gifts: Array = []
	for t in D.TRAVELERS:
		if g.gifts.get(t.gift.id, false):
			gifts.append(t.gift.name)
	_page("The storm broke.", "The morning after the solstice")
	for s in ["Sunlight came through every window at once. " + ("Pip's papa got the cart out by noon, and Pip waved from the road until the trees hid her." if g.gifts.get("drawing", false) else "The pass opened by noon, and the first cart in weeks rolled down to the valley."),
			"Word got around about the inn at the top of the pass. Hollis came back for the thaw. Wren delivered a letter addressed to you. Opal sent more mittens. Teodor dedicated a song to \"the cabin on the mountain\" at a wedding in the valley."
			+ (" Linnea wrote that you beat Ada's shooting-star record. You did not, but it was kind of her." if g.gifts.get("chart", false) else "")
			+ (" Mags and Tobin booked the same chairs for next winter." if g.gifts.get("starter", false) else "")]:
		_left.add_child(PixelUi.gap(4))
		_left.add_child(_text(s, "PxBody"))
	_purse([["Guests fed", str(g.guestsServed)], ["Average rating", avg, "star"], ["Coins earned", str(g.earned), "coin"]])
	_section("Gifts")
	_entry(_icon("slip", 12), ", ".join(gifts) if gifts else "No story guests this winter. Next time.")
	_section("From the inn")
	_entry(_icon("holly", 11), "Thank you for keeping the fire. Ada would have liked you.", "PxBody")
	_button("Keep the inn open", func(): next_night.emit())
	_button("Start a new winter", func(): restart.emit())
	buttons[0].call_deferred("grab_focus")
