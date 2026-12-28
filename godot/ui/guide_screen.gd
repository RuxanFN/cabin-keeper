class_name GuideScreen
extends Control
## The pause menu's Guide page (1.0 `#btnGuide`, `GUIDE`, `.gm .journal.guide`, `.jcard`, `.jremind`): everything the tutorial
## taught, one card per job, with "Show me again" on the cards that have lessons and "Replay the tutorial". Opened from the
## pause menu (a child of it, so Esc closes this first).
## On paper (pixel UI PR 3): the panel in its log frame, one pinned note per job, keys on caps, planks to replay or go back.

const D := preload("res://data/tutorial_data.gd")
const CARD_W := 118   ## art pixels: three notes across

var _grid: GridContainer
var _scroll: ScrollContainer
var is_open := false
var _covered: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = PixelUi.theme()
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.055, 0.035, 0.028, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PixelUi.on_grid(cc)
	add_child(cc)
	var sheet := PixelUi.panel("Guide")
	cc.add_child(sheet)
	var col := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 3) as VBoxContainer
	sheet.add_child(col)
	col.add_child(PixelUi.label("HOW TO KEEP THE INN", "PxHead", HORIZONTAL_ALIGNMENT_CENTER))
	_scroll = PixelUi.fit(ScrollContainer.new(), Vector2(0, 200)) as ScrollContainer
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	col.add_child(PixelUi.faded(_scroll))
	var pad := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 0)   # clear of the scrollbar
	_scroll.add_child(pad)
	_grid = GridContainer.new()
	_grid.columns = 3
	PixelUi.fit(_grid, Vector2.ZERO, 4)
	pad.add_child(_grid)
	pad.add_child(PixelUi.fit(Control.new(), Vector2(6, 0)))
	col.add_child(PixelUi.gap(2))
	var btns := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 6) as HBoxContainer
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(btns)
	var replay := MenuBtn.quiet("Replay the tutorial")
	replay.pressed.connect(_replay)
	btns.add_child(replay)
	var back := MenuBtn.main("Back")
	back.pressed.connect(close)
	btns.add_child(back)
	back.name = "Back"
	_back = back


var _back: Button


## One job on a pinned note: its name, what to do with the keys on caps, and "Show me again" when it has lessons.
func _card(head: String, text: String, keys) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "PxNote"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PixelUi.fit(p, Vector2(CARD_W, 0))
	var v := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 2) as VBoxContainer
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	var b := PixelUi.label(head, "PxName")
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)
	var body := text.replace("{cat}", str(GameState.g.get("catName", "Biscuit")))
	for part in (body.split(" · ") if body.begins_with("{") else PackedStringArray([body])):   # a list of keys: one to a line
		var r := KbdLine.new("PxBody")
		r.alignment = FlowContainer.ALIGNMENT_BEGIN
		r.set_text(part)
		v.add_child(r)
	if keys:
		var rb := BuyBtn.new("Show me again")
		rb.name = "Remind_" + "_".join(keys)
		rb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		rb.pressed.connect(_remind.bind(rb, keys))
		v.add_child(PixelUi.gap(1))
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
	Sfx.play("ui_book")
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	for c in D.GUIDE:
		_grid.add_child(_card(c[0], c[1], c[2] if c.size() > 2 else null))
	_scroll.scroll_vertical = 0
	is_open = true
	visible = true
	_back.call_deferred("grab_focus")
	_covered = []
	for c in get_parent().get_children():   # the page replaces the pause menu's own (1.0 swaps `#journalView` in)
		if c != self and c is Control and c.visible:
			c.visible = false
			_covered.append(c)


func close() -> void:
	Sfx.play("ui_card", null, 1.0, 0.88)
	is_open = false
	visible = false
	for c in _covered:
		if is_instance_valid(c):   # the pause menu's song sign goes while this is open
			c.visible = true
	_covered = []


func _unhandled_input(e: InputEvent) -> void:
	if is_open and e.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
