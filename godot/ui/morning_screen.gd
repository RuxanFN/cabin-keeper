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
const WIDTH := 640.0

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
	var wash := ColorRect.new()
	wash.color = Color(0.055, 0.035, 0.028, 0.78)   # `.gm` wash
	wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(wash)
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
	_col.add_theme_constant_override("separation", 10)
	center.add_child(_col)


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
	var b: MenuBtn = MenuBtn.main(text) if buttons.is_empty() else MenuBtn.quiet(text, 17)   # `.tbtn.primary` then `.tbtn`
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(handler)
	_col.add_child(b)
	buttons.append(b)
	return b


func _purse(items: Array) -> void:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 48)
	for it in items:
		var v := VBoxContainer.new()
		var a := Label.new()
		a.text = it[0]
		a.add_theme_font_size_override("font_size", 14)
		a.add_theme_color_override("font_color", DIM)
		a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var b := Label.new()
		b.text = it[1]
		b.add_theme_font_size_override("font_size", 28)
		b.add_theme_color_override("font_color", AMBER)
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(a)
		v.add_child(b)
		h.add_child(v)
	_col.add_child(h)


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
	_label("Morning after night %d%s · %s" % [t.night, "" if t.night > GameState.FINAL_NIGHT else " of %d" % GameState.FINAL_NIGHT, t.tier], 14, AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	_label("A quiet night" if t.empty else "The inn ledger", 36, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	if t.empty:
		_label("Just you, %s, and the fire." % g.catName, 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	for r in t.rows:
		var h := HBoxContainer.new()
		h.custom_minimum_size = Vector2(WIDTH, 0)
		var who := VBoxContainer.new()
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var a := Label.new()
		a.text = r.who
		a.add_theme_font_size_override("font_size", 20)
		var b := Label.new()
		b.text = r.sub
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(420, 0)
		b.add_theme_font_size_override("font_size", 13)
		b.add_theme_color_override("font_color", DIM)
		who.add_child(a)
		who.add_child(b)
		var s := Label.new()
		s.text = r.stars
		s.add_theme_color_override("font_color", AMBER)
		var tip := Label.new()
		tip.text = "+%d" % r.tip
		tip.add_theme_color_override("font_color", AMBER)
		tip.custom_minimum_size = Vector2(60, 0)
		tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(who)
		h.add_child(s)
		h.add_child(tip)
		_col.add_child(h)
	if not t.story.is_empty():
		_label(t.story.note, 16, DIM)
		if t.story.gift != "":
			_label("%s: %s" % [t.story.gift, t.story.effect], 16, AMBER)
	if t.letter != "":
		_label("The mailbox flag is up. A letter from %s is waiting by the road." % t.letter, 16, AMBER)
	for n in t.news:
		_label("%s: %s" % [n[0], n[1]], 14, DIM)
	if t.forecast != "":
		_label("Tomorrow night", 14, AMBER)
		_label(t.forecast, 16)
	_purse([["Earned last night", "+%d" % t.earned], ["Coins", str(t.coins)]])
	_button("Light the fire for night %d" % (t.night + 1), func(): next_night.emit())
	if has_shop:
		_button("Visit the shop", func(): shop.emit())
	buttons[0].call_deferred("grab_focus")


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
