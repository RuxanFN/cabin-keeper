class_name MorningScreen
extends CanvasLayer
## The ledger after a night, over the dawn from the porch: an open book (Kevin's pick, 2027-01-01). At the left the night and a row for each
## guest: their portrait, stars and tip, with what they wrote or, in red, the one thing they missed. At the right what it all came to, with
## what else paid, then what tonight brings, how the cabin is getting known, and any news. The tips and the lines under the sum add up to it.
## Every line has to mean something to someone on their first night. The pages scroll when the night is long.
## `show_tally(MorningTally.run(...))` fills it; the buttons under the book emit `next_night` and `shop` (the shop PR sets `has_shop`).
## `show_ending` is the morning after the solstice.

signal next_night
signal shop
signal restart

const PAGE := 206      ## art pixels: the words on a page of the book
const SPINE := 44      ## and between the two
const MARGIN := 3      ## art pixels kept clear round the page; more, and the largest text scrolls at 720p
const LEAD := {"Cat": "paw", "Passed by": "house", "Milestone": "star_big", "Gift": "basket", "Parcel": "basket", "Painting": "paint"}   ## a picture before a news line

var has_shop := false
var _root: Control
var _center: CenterContainer
var _col: VBoxContainer     ## the page's column: the two columns, then the buttons
var _both: HBoxContainer   ## the two columns, what scrolls
var _left: VBoxContainer
var _right: VBoxContainer
var _to: VBoxContainer   ## the column `_section` and `_entry` add to
var _scroll: ScrollContainer
var buttons: Array[Button] = []
var _stars: Array[Control] = []   ## tonight's, stamped in one by one
var _faces: NbPortraits   ## the guests' portraits, as in the notebook


func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = PixelUi.theme()
	add_child(_root)
	_root.add_child(UiStyle.veil())
	_center = CenterContainer.new()
	_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_center)
	PixelUi.on_grid(_center)
	_root.resized.connect(_fit_columns)
	_faces = NbPortraits.new()
	add_child(_faces)


## The book opened at a new page, `title` at the head of the left one.
func _page(title: String) -> void:
	for c in _center.get_children():
		_center.remove_child(c)
		c.queue_free()
	buttons.clear()
	_stars.clear()
	_col = PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 0) as VBoxContainer
	_col.accessibility_name = title
	_center.add_child(_col)
	var sheet := PanelContainer.new()
	sheet.theme_type_variation = "PxBook"
	sheet.draw.connect(func():   # a ribbon out of the pages' foot
		var k := PixelUi.px()
		var at := Vector2(308 * k, sheet.size.y)
		for x in 9:   # its end is cut to a notch
			var tall := 7 + absi(x - 4) / 2 * 2
			sheet.draw_rect(Rect2(at + Vector2(x - 1, 0) * k, Vector2(3, tall + 1) * k), PixelUi.OUTLINE)
		for x in 9:
			sheet.draw_rect(Rect2(at + Vector2(x, 0) * k, Vector2(1, 7 + absi(x - 4) / 2 * 2) * k), PixelUi.INK_BAD if x < 7 else PixelUi.INK_BAD.darkened(0.25)))
	_col.add_child(sheet)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.get_v_scroll_bar().self_modulate = Color("#8A5A3A")   # brown: the light one is lost on the page
	PixelUi.fit(_scroll, Vector2(2 * PAGE + SPINE, 0))
	sheet.add_child(PixelUi.faded(_scroll))
	_both = PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 0) as HBoxContainer
	_both.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_both)
	_left = PixelUi.fit(VBoxContainer.new(), Vector2(PAGE, 0), 8) as VBoxContainer
	_right = PixelUi.fit(VBoxContainer.new(), Vector2(PAGE - 10, 0), 4) as VBoxContainer   # a long night's scroll bar takes the rest
	_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_to = _right
	_both.add_child(_left)
	_both.add_child(PixelUi.fit(Control.new(), Vector2(SPINE, 0)))
	_both.add_child(_right)
	_both.minimum_size_changed.connect(_fit_columns)
	_col.minimum_size_changed.connect(_fit_columns.call_deferred)
	_left.add_child(Ink.new(title, PAGE, true))
	_left.add_child(_line())


## Words in the logo's letters in ink: `big` twice as tall, else their own size; the plain font cut short if they are wider than `room`.
class Ink extends Control:
	var big := false
	var room := 0
	var _tex: Texture2D   # kept: a texture let go before the frame is drawn comes out white
	var text := "":
		set(v):
			text = v
			_size()

	func _init(t: String, most: int, twice := false) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		room = most
		big = twice
		text = t

	func _size() -> void:
		var twice := big and PixelUi.width(text) * 2 <= room
		PixelUi.fit(self, Vector2(PixelUi.width(text) * 2 if twice else mini(PixelUi.width(text), room), 14 if twice else 7))
		queue_redraw()

	func _draw() -> void:
		var k := PixelUi.px()
		if big and PixelUi.width(text) * 2 <= room:
			_tex = PixelUi.big_letters(text, PixelUi.INK, PixelUi.INK, Color.TRANSPARENT)
			draw_texture(_tex, Vector2(-k, -k))
		elif PixelUi.width(text) <= room:
			draw_texture(PixelUi.ink_letters(text, PixelUi.INK), Vector2.ZERO)
		else:   # a very long name
			draw_string(PixelUi.pixel_font(), Vector2(0, 8 * k), text, HORIZONTAL_ALIGNMENT_LEFT, size.x, 8 * k, PixelUi.INK)


## A guest's portrait in a cream frame, on warm brown; their supper instead where nobody knows their looks.
class Face extends Control:
	var tex: Texture2D
	var dish := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		PixelUi.fit(self, Vector2(48, 56))

	func _draw() -> void:
		var k := PixelUi.px()
		var box := func(x: int, y: int, w: int, h: int, c: Color): draw_rect(Rect2(x * k, y * k, w * k, h * k), c)
		box.call(0, 0, 48, 56, PixelUi.WOOD)
		box.call(1, 1, 46, 54, Color("#FFF8E6"))
		box.call(3, 3, 42, 50, Color("#5B3A33"))
		box.call(3, 3, 42, 34, Color("#6E483C"))   # the wall behind them, lit from above
		box.call(3, 3, 42, 16, Color("#7F5646"))
		if tex:   # the middle of the picture, head to chest
			var src := Vector2(0.74, 0.74 * tex.get_width() / 42.0 * 48.0 / tex.get_height()) * tex.get_size()
			draw_texture_rect_region(tex, Rect2(3 * k, 5 * k, 42 * k, 48 * k), Rect2(Vector2(0.13 * tex.get_width(), 0), src))
		elif dish != "":
			var art := PixelUi.icon(dish)
			draw_texture(art, (Vector2(24, 28) - (art.get_size() / k / 2.0).floor()) * k)


func _line() -> Control:
	var line := PixelUi.fit(Control.new(), Vector2(0, 1)) as Control
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.draw.connect(func(): line.draw_rect(Rect2(0, 0, line.size.x, PixelUi.px()), Color("#C9A97E")))
	return line


## As tall as the columns, as far as the window lets the page grow: a short night has no empty page, a long one scrolls.
func _fit_columns() -> void:
	if not is_instance_valid(_both):
		return
	var rest := _col.get_combined_minimum_size().y - _scroll.custom_minimum_size.y   # all but the columns
	var room := _root.size.y - rest - 2 * MARGIN * PixelUi.px()
	_scroll.custom_minimum_size.y = maxf(0.0, minf(_both.get_combined_minimum_size().y, room))


func _text(text: String, variation := "PxInkSoft", align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := PixelUi.label(text, variation, align)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _icon(name: String, art: int) -> TextureRect:
	var r := PixelUi.icon_rect(name)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return PixelUi.fit(r, Vector2(art, art)) as TextureRect


## A heading, under a line.
func _section(text: String) -> void:
	_to.add_child(_line())
	_to.add_child(Ink.new(text, PAGE - 10))
	_to.add_child(PixelUi.gap(0))   # a little more air under a heading than between its lines


## A coin and its number at the end of a row: big by a guest's name, small in a line of words.
func _coins(to: Control, n: int, big := false) -> void:
	var pay := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 5 if big else 3) as HBoxContainer
	pay.size_flags_horizontal = Control.SIZE_SHRINK_END
	to.add_child(pay)
	pay.add_child(_icon("coin", 16) if big else _icon("coin_small", 7))
	pay.add_child(Ink.new(str(n), 60) if big else PixelUi.label("+%d" % n, "PxInk"))


## A guest: their portrait, and beside it their name with the tip across from it, the stars, then what they wrote or what they missed.
func _ledger_row(r: Dictionary) -> void:
	var row := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 8) as HBoxContainer
	_left.add_child(row)
	var face := Face.new()
	var art := "it_" + String(r.get("dish", ""))
	row.add_child(face)
	var look: Dictionary = r.get("look", {})
	if look.is_empty():
		face.dish = art if ResourceLoader.exists("res://assets/px/%s.png" % art) else "it_bowl"
	else:
		_show_face(face, _sitter(r.who, look))
	var words := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 4) as VBoxContainer
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	var top := PixelUi.fit(HBoxContainer.new(), Vector2(0, 16), 4) as HBoxContainer
	words.add_child(top)
	var who := Ink.new(r.who, 108 if r.stars != "" else 150)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(who)
	if r.stars != "":
		_coins(top, r.tip, true)
		_star_row(words, r.stars)
	if r.bad != "":
		words.add_child(_text(r.bad, "PxInkBad"))
	elif r.quote != "":
		words.add_child(_text(r.quote))


func _sitter(who: String, look: Dictionary) -> Dictionary:
	return {"key": "look%d" % look.hash(), "name": who, "look": look}


## Makes the guests' portraits ahead, while the picture is black on the way to the morning: each one takes a few frames.
func prepare(guests: Array) -> void:
	var r := int(GameState.g.get("rank", 0))
	RankPic.ahead([r, r + 1, r + 2])
	for g in guests:
		var look: Dictionary = g.data.get("look", {})
		if not look.is_empty():
			var who := _sitter(g.data.name, look)
			_faces.get_tex(who.key, "person", who)


func _show_face(face: Face, who: Dictionary) -> void:
	var tex := _faces.get_tex(who.key, "person", who)
	if tex == null and not _faces.ready_one.is_connected(_show_face.bind(face, who)):
		_faces.ready_one.connect(_show_face.bind(face, who))
		face.tree_exiting.connect(func():
			if _faces.ready_one.is_connected(_show_face.bind(face, who)):
				_faces.ready_one.disconnect(_show_face.bind(face, who)))
	face.tex = tex
	face.queue_redraw()


func _star_row(to: Control, given: String) -> void:
	var stars := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 2) as HBoxContainer
	to.add_child(stars)
	for i in 5:
		var on: bool = i < given.length()
		var s := _icon("star" if not on or given[i] == "*" else "star_half", 9)
		stars.add_child(s)
		if on:
			s.modulate.a = 0.0
			_stars.append(s)
		else:
			s.modulate = Color(1, 1, 1, 0.28)   # one they did not give


## The cabin with everything its name has brought, the name, and how far off the next one is (Rank.progress).
func _rank(k: Dictionary) -> void:
	_right.add_child(RankPic.new(k.rank))
	var top := PixelUi.fit(HBoxContainer.new(), Vector2(0, 10), 4) as HBoxContainer
	_right.add_child(top)
	var name_ := Ink.new(k.name, 150)
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_)
	if k.served > 0 and k.next != "":
		top.add_child(PixelUi.label("+%d tonight" % k.served, "PxInk"))
	if k.next == "":
		_right.add_child(_text("The best known cabin in the mountains."))
		return
	var bar := PixelUi.fit(Control.new(), Vector2(196, 14)) as Control
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(func(): RankPic.bar(bar, Vector2.ZERO, 196, k.was, k.share))
	_right.add_child(bar)
	_right.add_child(_text("%d more guest%s to %s" % [k.more, "" if k.more == 1 else "s", k.next]))


## Tonight's weather with what to do about it, and the bonus with its coins.
func _tonight(plan: Dictionary) -> void:
	var ev: Dictionary = NightEvents.EVENTS[plan.event] if plan.event else {"art": "w_snow", "name": "Steady snow", "tip": "A normal night."}
	_entry(ev.art, ev.tip, ev.name)
	if plan.challenge:
		var ch: Dictionary = NightEvents.CHALLENGES[plan.challenge]
		var words := _entry(ch.art, String(ch.text).replace("the cat", GameState.g.catName), "Bonus")
		_coins(words.get_child(0), ch.bonus)


## A line: a picture, then the sentence under its `title` if it has one, every sentence starting at the same place.
## Returns the box of words; a title is in a row of its own, so something can stand at its end.
func _entry(art: String, text: String, title := "") -> VBoxContainer:
	var h := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 8) as HBoxContainer
	var lead := PixelUi.fit(PixelUi.icon_rect(art), Vector2(24, 20)) as TextureRect
	lead.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(lead)
	var words := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 2) as VBoxContainer
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(words)
	if title != "":
		var top := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 6) as HBoxContainer
		words.add_child(top)
		var name_ := PixelUi.label(title, "PxInk")
		name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(name_)
	words.add_child(_text(text))
	_to.add_child(h)
	return words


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


## What the winter came to: a label and its number on each line.
func _sums(items: Array) -> void:
	for it in items:
		var h := PixelUi.fit(HBoxContainer.new(), Vector2(0, 16), 4) as HBoxContainer
		var a := PixelUi.label(it[0], "PxInkSoft")
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(a)
		if it.size() > 2:
			h.add_child(_icon(it[2], 9 if it[2] == "star" else 16))
		var b := PixelUi.label(it[1], "PxInk")
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
		_right.add_child(h)


func _button(text: String, handler: Callable, pic := "") -> Button:
	var b: MenuBtn = MenuBtn.main(text) if buttons.is_empty() else MenuBtn.quiet(text)
	b.pic = pic
	b.pressed.connect(handler)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if buttons.is_empty():
		_col.add_child(PixelUi.gap(12))
		var row := PixelUi.fit(HBoxContainer.new(), Vector2(340, 0), 6) as HBoxContainer
		row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		row.sort_children.connect(func():   # sharing an odd width puts an edge between art pixels
			var k := PixelUi.px()
			for c: Control in row.get_children():
				var end := floorf((c.position.x + c.size.x) / k) * k
				c.position.x = floorf(c.position.x / k) * k
				c.size.x = end - c.position.x)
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
	_page("A quiet night" if t.empty else "Night %d" % t.night)
	if t.empty:
		_left.add_child(_text("Just you and %s." % g.catName))
	for r in t.rows:
		_ledger_row(r)
	var sum := PixelUi.fit(HBoxContainer.new(), Vector2(0, 16), 6) as HBoxContainer
	_right.add_child(sum)
	var made := _text("You made")
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sum.add_child(made)
	sum.add_child(_icon("coin", 16))
	var earned := Ink.new("0", PAGE, true)
	sum.add_child(earned)
	for e in t.extras:
		var h := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 6) as HBoxContainer
		h.add_child(_text(e.sub))
		_coins(h, e.tip)
		_right.add_child(h)
	_right.add_child(_line())
	_rank(t.rank)
	if not t.plan.is_empty():
		_section("Tonight")
		_tonight(t.plan)
	var mail: bool = t.letter == "" and Driveway.mail_on(int(t.night) + 1)
	if not t.story.is_empty() or t.letter != "" or mail or not t.news.is_empty():
		_to = _left if t.rows.size() <= 2 else _right   # where there is room
		_section("News")
		if not t.story.is_empty():
			_entry("book", t.story.note)
			if t.story.gift != "":
				_entry("basket", "%s: %s" % [t.story.gift, t.story.effect])
		if t.letter != "":
			_entry("letter", "Letter from %s in the mailbox by the gate." % t.letter)
		elif mail:
			_entry("letter", "You have mail in the box by the gate.")
		for n in t.news:
			_entry(LEAD.get(n[0], "book"), n[1])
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
	PixelUi.count(earned, 0, int(t.earned), "%d", delay)
	_button("Start night %d" % (t.night + 1), func(): next_night.emit(), "btn_moon")
	if has_shop:
		_button("Visit the shop", func(): shop.emit(), "basket")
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
	_page("The storm broke.")
	for s in ["" + ("The pass is open. Pip waved goodbye." if g.gifts.get("drawing", false) else "The pass is open again."),
			"Your cabin is the talk of the valley."
			+ (" Linnea says you beat Ada's record." if g.gifts.get("chart", false) else "")
			+ (" Mags and Tobin booked next winter." if g.gifts.get("starter", false) else "")]:
		_left.add_child(_text(s))
		_left.add_child(PixelUi.gap(2))
	_right.add_child(Ink.new("Your winter", PAGE - 10))
	_sums([["Guests fed", str(g.guestsServed)], ["Average rating", avg, "star"], ["Coins earned", str(g.earned), "coin"]])
	_section("Gifts")
	_entry("basket", ", ".join(gifts) if gifts else "No gifts this winter.")
	_section("From the cabin")
	_entry("house", "Ada would be proud.")
	_button("Keep the cabin open", func(): next_night.emit())
	_button("Start a new winter", func(): restart.emit())
	buttons[0].call_deferred("grab_focus")
