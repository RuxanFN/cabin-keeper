class_name MorningScreen
extends CanvasLayer
## 1.0's #morningScreen: the inn ledger after a night, over the dawn from the porch. Cream pixel type on a dark wash, no
## boxes. `show_tally(MorningTally.run(...))` fills it; the buttons emit `next_night` and `shop` (the shop PR sets
## `has_shop`). `show_ending` is 1.0's showEnding for the morning after the solstice.

signal next_night
signal shop
signal restart

const AMBER := Color("#F2C14E")
const DIM := Color("#B9AE9A")
const WIDTH := 600.0   # `.gcol`

var has_shop := false
var _col: VBoxContainer
var buttons: Array[Button] = []


func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = load("res://ui/theme.tres")
	add_child(root)
	root.add_child(UiStyle.wash(Vector2(0.5, 0.48), Vector2(0.6, 0.85), Color(0.055, 0.035, 0.027, 0.86), Color(0.055, 0.035, 0.027, 0.66), Color(0.055, 0.035, 0.027, 0.42), 0.55))   # `.gm`
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var center := CenterContainer.new()
	center.custom_minimum_size = Vector2(1280, 0)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	_col = VBoxContainer.new()
	_col.custom_minimum_size = Vector2(WIDTH, 0)
	_col.add_theme_constant_override("separation", 0)
	center.add_child(_col)


## Fixed-height spacer (CSS margins).
func _gap(h: float) -> void:
	var g := Control.new()
	g.custom_minimum_size = Vector2(0, h)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.add_child(g)


## `.gm .ledger li`: name over a small line, stars, tip; a 1px rule under each row.
func _ledger_row(r: Dictionary) -> void:
	var u := UiStyle.u()
	var row := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_width_bottom = 1
	sb.border_color = Color(1, 0.965, 0.91, 0.12)
	sb.content_margin_top = u * 0.7
	sb.content_margin_bottom = u * 0.7
	row.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	var who := VBoxContainer.new()
	who.add_theme_constant_override("separation", 0)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var a := UiStyle.label(UiStyle.UI_800, roundi(clampf(u * 1.05, 14, 18)), UiStyle.CREAM, 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	a.text = r.who
	var b := UiStyle.label(UiStyle.UI_700, roundi(clampf(u * 0.88, 12, 15)), Color("#E6D6C2"), 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	b.text = r.sub
	b.modulate.a = 0.9
	who.add_child(a)
	who.add_child(b)
	var st := UiStyle.label(UiStyle.UI_800, 15, Color("#F2C46B"), 0.05, HORIZONTAL_ALIGNMENT_RIGHT)
	st.text = r.stars
	var tip := UiStyle.label(UiStyle.PIXEL, roundi(clampf(u * 0.9, 12, 15)), Color("#BFE3A8"), 0.0, HORIZONTAL_ALIGNMENT_RIGHT)
	tip.text = "0" if r.stars == "" and r.tip == 0 and r.sub == "never made it to the door" else "+%d" % r.tip
	tip.custom_minimum_size = Vector2(34, 0)
	tip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	st.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(who)
	h.add_child(st)
	h.add_child(tip)
	row.add_child(h)
	_col.add_child(row)


## `.gm .forecast`: a blue-edged note with the weather icon.
func _forecast(text: String) -> void:
	var u := UiStyle.u()
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(143 / 255.0, 176 / 255.0, 203 / 255.0, 0.08)
	sb.border_width_left = 3
	sb.border_color = Color("#8FB0CB")
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_right = 8
	sb.content_margin_left = 14 + 3
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	box.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var ic := TextureRect.new()
	ic.texture = load("res://assets/px/w_snow.png")
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.custom_minimum_size = Vector2(44, 44)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var b := UiStyle.label(UiStyle.UI_800, 12, Color("#BFD6EA"), 0.06, HORIZONTAL_ALIGNMENT_LEFT)
	b.text = "TOMORROW NIGHT"
	var t := UiStyle.label(UiStyle.UI_800, 14, Color("#F3E3CC"), 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	t.text = text
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)
	v.add_child(t)
	h.add_child(v)
	box.add_child(h)
	_col.add_child(box)


func _label(text: String, size := 18, color := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var title := size >= 30   # `.gtitle`; the small amber line is `.gkick`; the rest is Nunito, glowing
	var kick := color == AMBER and size <= 14
	var l := UiStyle.label(UiStyle.PIXEL if (title or kick) else UiStyle.UI_800, 36 if title else (12 if kick else size),
			UiStyle.CREAM if color == Color.WHITE else (Color("#FFC98A") if kick else color), 0.06 if title else (0.2 if kick else 0.0), align)
	l.text = text.to_upper() if (title or kick) else text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(WIDTH, 0)
	_col.add_child(l)
	return l


func _button(text: String, handler: Callable) -> Button:
	var b: MenuBtn = MenuBtn.main(text) if buttons.is_empty() else MenuBtn.quiet(text)   # `.tbtn.primary` then `.tbtn`
	b.gm = true
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(handler)
	if not buttons.is_empty():
		_col.add_child(Control.new())
		_col.get_child(-1).custom_minimum_size = Vector2(0, UiStyle.u() * 0.35)
	_col.add_child(b)
	if buttons.is_empty():
		_gap(UiStyle.u() * 0.9)
	buttons.append(b)
	return b


## `.gm .purse`: a hairline over two lines, label left and a pixel number right (`b` #FFE3A3, margin-left 8).
func _purse(items: Array) -> void:
	var u := UiStyle.u()
	_gap(u * 1.2)
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_width_top = 1
	sb.border_color = Color(1, 0.965, 0.91, 0.14)
	sb.content_margin_top = u * 0.9
	box.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	for i in items.size():
		var it: Array = items[i]
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 8)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var a := UiStyle.label(UiStyle.UI_700, 14, Color("#E6D6C2"), 0.0, HORIZONTAL_ALIGNMENT_LEFT)
		a.text = it[0]
		var b := UiStyle.label(UiStyle.PIXEL, 13, Color("#FFE3A3"), 0.0, HORIZONTAL_ALIGNMENT_LEFT)
		b.text = it[1]
		cell.add_child(a)
		cell.add_child(b)
		if i == items.size() - 1 and i > 0:
			cell.alignment = BoxContainer.ALIGNMENT_END
		h.add_child(cell)
	box.add_child(h)
	_col.add_child(box)


func _open() -> void:
	for c in _col.get_children():
		_col.remove_child(c)
		c.queue_free()
	buttons.clear()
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
	var u := UiStyle.u()
	_col.add_child(UiStyle.gkick("Morning after night %d%s · %s" % [t.night, "" if t.night > GameState.FINAL_NIGHT else " of %d" % GameState.FINAL_NIGHT, t.tier]))
	_gap(u * 1.1)
	_col.add_child(UiStyle.gtitle("A quiet night" if t.empty else "The inn ledger"))
	_gap(u * 2.2)
	if t.empty:
		var p := UiStyle.label(UiStyle.UI_800, roundi(clampf(u * 1.02, 14, 18)), Color("#F3E3CC"), 0.0)
		p.text = "Just you, %s, and the fire." % g.catName
		_col.add_child(p)
		_gap(u * 1.1)
	for r in t.rows:
		_ledger_row(r)
	if t.rows.size() > 0:
		_gap(u * 1.4)
	if not t.story.is_empty():
		_note(t.story.note)
		if t.story.gift != "":
			_note("%s: %s" % [t.story.gift, t.story.effect])
	if t.letter != "":
		_note("A letter from %s is waiting by the road." % t.letter)
	for n in t.news:
		var l := UiStyle.label(UiStyle.UI_800, roundi(clampf(u * 0.92, 12.5, 15)), Color("#F3E3CC"), 0.0, HORIZONTAL_ALIGNMENT_LEFT)
		l.text = "%s  %s" % [n[0], n[1]]
		_col.add_child(l)
		_gap(6)
	if t.forecast != "":
		_gap(10)
		_forecast(t.forecast)
		_gap(6)
	_purse([["Earned last night", "+%d" % t.earned], ["Coins", str(t.coins)]])
	_gap(u * 2.2)
	_button("Light the fire for night %d" % (t.night + 1), func(): next_night.emit())
	if has_shop:
		_button("Visit the shop", func(): shop.emit())
	buttons[0].call_deferred("grab_focus")


## `.gm .note`: an italic quote with an amber edge.
func _note(text: String) -> void:
	var u := UiStyle.u()
	_gap(u * 0.6)
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 0.965, 0.91, 0.06)
	sb.border_width_left = 3
	sb.border_color = Color("#FFC98A")
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_right = 8
	sb.content_margin_left = 16 + 3
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	box.add_theme_stylebox_override("panel", sb)
	var l := UiStyle.label(UiStyle.UI_700, 15, Color("#FFF1DC"), 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(l)
	_col.add_child(box)
	_gap(u * 1.2)


func show_ending() -> void:
	_open()
	var g: Dictionary = GameState.g
	var avg := "%.1f" % (float(g.starSum) / g.ratings) if g.ratings else "0"
	var D := preload("res://data/guests_data.gd")
	var gifts: Array = []
	for t in D.TRAVELERS:
		if g.gifts.get(t.gift.id, false):
			gifts.append(t.gift.name)
	_label("The morning after the solstice", 14, AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	_label("The storm broke.", 36, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_label("Sunlight came through every window at once. " + ("Pip's papa got the cart out by noon, and Pip waved from the road until the trees hid her." if g.gifts.get("drawing", false) else "The pass opened by noon, and the first cart in weeks rolled down to the valley."))
	_label("Word got around about the inn at the top of the pass. Hollis came back for the thaw. Wren delivered a letter addressed to you. Opal sent more mittens. Teodor dedicated a song to \"the cabin on the mountain\" at a wedding in the valley."
		+ (" Linnea wrote that you beat Ada's shooting-star record. You did not, but it was kind of her." if g.gifts.get("chart", false) else "")
		+ (" Mags and Tobin booked the same chairs for next winter." if g.gifts.get("starter", false) else ""))
	_purse([["Guests fed", str(g.guestsServed)], ["Average rating", avg + " *"], ["Coins earned", str(g.earned)]])
	_label(", ".join(gifts) if gifts else "No story guests this winter. Next time.", 14, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	_label("Thank you for keeping the fire. Ada would have liked you.", 16, AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	_button("Keep the inn open", func(): next_night.emit())
	_button("Start a new winter", func(): restart.emit())
	buttons[0].call_deferred("grab_focus")
