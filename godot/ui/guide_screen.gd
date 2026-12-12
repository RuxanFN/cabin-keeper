class_name GuideScreen
extends Control
## The pause menu's Guide page (1.0 `#btnGuide`, `GUIDE`, `.gm .journal.guide`, `.jcard`, `.jremind`): everything the tutorial
## taught, one card per job, with "Show me again" on the cards that have lessons and "Replay the tutorial". Opened from the
## pause menu (a child of it, so Esc closes this first).
## 1.0 CSS at 1280x720 (--u = 12.4): .gcol 600 wide; .gkick Silkscreen 11px .2em #FFC98A between 26x2 rules; .gtitle Silkscreen
## 38px .06em; .journal grid minmax(170px,1fr) gap 8, max-height 52vh; .jcard rgba(255,246,232,.06), 1px rgba(255,236,206,.14),
## radius 8, padding 8px 10px, 13px; .jremind 11px, 1px rgba(255,236,206,.3), radius 5, padding 2px 8px; .tbtn Silkscreen 13px
## .14em uppercase #E9DAC6.

const D := preload("res://data/tutorial_data.gd")
const BODY := Color("#F3E3CC")

var _grid: GridContainer
var _scroll: ScrollContainer
var is_open := false
var _covered: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.055, 0.035, 0.028, 0.94)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.custom_minimum_size = Vector2(600, 0)
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	var kick := HBoxContainer.new()
	kick.alignment = BoxContainer.ALIGNMENT_CENTER
	kick.add_theme_constant_override("separation", 12)
	kick.add_child(_rule())
	kick.add_child(UiStyle.label(UiStyle.PIXEL, 11, UiStyle.AMBER, 0.2))
	(kick.get_child(1) as Label).text = "HOW TO KEEP THE INN"
	kick.add_child(_rule())
	col.add_child(kick)
	col.add_child(_gap(14))
	var title := UiStyle.label(UiStyle.PIXEL, 38, UiStyle.CREAM, 0.06)
	title.text = "GUIDE"
	col.add_child(title)
	col.add_child(_gap(27))
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(600, 374)   # max-height 52vh
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_grid)
	col.add_child(_gap(27))
	var btns := VBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 4)
	col.add_child(btns)
	var replay := _tbtn("Replay the tutorial")
	replay.pressed.connect(_replay)
	btns.add_child(replay)
	var back := _tbtn("Back   Esc")
	back.pressed.connect(close)
	btns.add_child(back)
	back.name = "Back"


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


func _rule() -> ColorRect:   # .gkick::before: 26x2 #FFC98A at .8
	var r := ColorRect.new()
	r.color = UiStyle.AMBER
	r.modulate.a = .8
	r.custom_minimum_size = Vector2(26, 2)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return r


## A quiet menu option (.tbtn): pixel caps, no box.
func _tbtn(text: String) -> Button:
	var b := Button.new()
	b.text = text.to_upper()
	b.flat = true
	b.add_theme_font_override("font", UiStyle.font(UiStyle.PIXEL, 13, 0.14))
	b.add_theme_font_size_override("font_size", 13)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, UiStyle.CREAM_DIM if c == "font_color" else UiStyle.CREAM)
	UiStyle.glow(b)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b


func _card(head: String, text: String, keys) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(190, 0)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, .965, .91, .06)
	sb.border_color = Color(1, .925, .81, .14)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	var b := UiStyle.label(UiStyle.UI_800, 13, UiStyle.CREAM, 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	b.text = head
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.custom_minimum_size = Vector2(170, 0)
	r.add_theme_font_override("normal_font", UiStyle.font(UiStyle.UI_800, 13))
	r.add_theme_font_size_override("normal_font_size", 13)
	r.add_theme_constant_override("line_separation", 2)
	r.add_theme_constant_override("text_highlight_v_padding", -2)   # the key boxes of two lines do not collide
	r.add_theme_color_override("default_color", BODY)
	r.add_theme_color_override("font_outline_color", Color(0.18, 0.12, 0.1, 0.7))
	r.add_theme_constant_override("outline_size", 3)
	r.text = Tutorial.rich(text.replace("{cat}", str(GameState.g.get("catName", "Biscuit"))), 9)
	v.add_child(r)
	if keys:
		var rb := Button.new()
		rb.text = "Show me again"
		rb.name = "Remind_" + "_".join(keys)
		rb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		rb.add_theme_font_override("font", UiStyle.font(UiStyle.UI_800, 11))
		rb.add_theme_font_size_override("font_size", 11)
		rb.add_theme_color_override("font_color", BODY)
		rb.add_theme_color_override("font_disabled_color", Color(BODY, .55))
		UiStyle.glow(rb)
		var n := StyleBoxFlat.new()   # .jremind: 1px rgba(255,236,206,.3), radius 5, padding 2px 8px
		n.bg_color = Color(0, 0, 0, 0)
		n.border_color = Color(1, .925, .81, .3)
		n.set_border_width_all(1)
		n.set_corner_radius_all(5)
		n.content_margin_left = 8
		n.content_margin_right = 8
		n.content_margin_top = 2
		n.content_margin_bottom = 2
		var h: StyleBoxFlat = n.duplicate()
		h.bg_color = Color(1, .965, .91, .1)
		for s in ["normal", "disabled", "focus"]:
			rb.add_theme_stylebox_override(s, n if s != "focus" else StyleBoxEmpty.new())
		rb.add_theme_stylebox_override("hover", h)
		rb.add_theme_stylebox_override("pressed", h)
		rb.pressed.connect(_remind.bind(rb, keys))
		v.add_child(rb)
	return p


func _remind(b: Button, keys: Array) -> void:
	var t := get_tree().get_first_node_in_group("tutorial") as Tutorial
	if t:
		t.remind(keys)
	b.text = "Next time it comes up"
	b.disabled = true


func _replay() -> void:
	var t := get_tree().get_first_node_in_group("tutorial") as Tutorial
	if t == null:
		return
	t.replay()
	var pm := get_parent() as PauseMenu
	close()
	if pm:
		pm.close()
	get_tree().call_group("hud", "note", "The tutorial is back on.")


func open() -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	for c in D.GUIDE:
		_grid.add_child(_card(c[0], c[1], c[2] if c.size() > 2 else null))
	_scroll.scroll_vertical = 0
	is_open = true
	visible = true
	_covered = []
	for c in get_parent().get_children():   # the page replaces the pause menu's own (1.0 swaps `#journalView` in)
		if c != self and c is Control and c.visible:
			c.visible = false
			_covered.append(c)


func close() -> void:
	is_open = false
	visible = false
	for c in _covered:
		c.visible = true
	_covered = []


func _unhandled_input(e: InputEvent) -> void:
	if is_open and e.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
