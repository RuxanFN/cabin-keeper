class_name GuideScreen
extends Control
## The pause menu's Guide page (1.0 `#btnGuide`, `GUIDE`, `.gm .journal.guide`, `.jcard`, `.jremind`): everything the tutorial
## taught, one card per job, with "Show me again" on the cards that have lessons and "Replay the tutorial". Opened from the
## pause menu (a child of it, so Esc closes this first).
## On paper: eight picture cards a page, each a picture, a name and a line or two with keys on caps; planks turn the page, replay or go back.

const D := preload("res://data/tutorial_data.gd")
const CARD := Vector2(104, 114)   ## art pixels: four across, two down

var _grid: GridContainer
var _pages: Label
var _turn: Array[Button] = []
var page := 0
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
	_grid = GridContainer.new()
	_grid.columns = 4
	col.add_child(_grid)
	var foot := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 8) as HBoxContainer
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(foot)
	for d in [-1, 1]:
		var b := BuyBtn.new("Previous" if d < 0 else "Next")
		b.name = "Previous" if d < 0 else "Next"
		b.pressed.connect(func(): show_page(page + d))
		_turn.append(b)
	_pages = PixelUi.label("", "PxBody", HORIZONTAL_ALIGNMENT_CENTER)
	foot.add_child(_turn[0])
	foot.add_child(PixelUi.fit(_pages, Vector2(30, 0)))
	foot.add_child(_turn[1])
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


## Eight; four with larger text, which needs the room.
static func per_page() -> int:
	return 8 if PixelUi.text_px() == PixelUi.px() else 4


static func pages() -> int:
	return ceili(D.GUIDE.size() / float(per_page()))


func show_page(i: int) -> void:
	page = posmod(i, pages())
	PixelUi.fit(_grid, Vector2(CARD.x * 4 + 12, CARD.y * (per_page() / 4) + per_page() / 2 - 4), 4)   # as tall on every page
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	for c in D.GUIDE.slice(page * per_page(), (page + 1) * per_page()):
		_grid.add_child(_card(c[0], c[1], c[2], c[3] if c.size() > 3 else null))
	_pages.text = "%d / %d" % [page + 1, pages()]
	await get_tree().process_frame
	for b in find_children("*", "Button", true, false):   # a taller page moved them without telling them
		PixelUi._snap(b)


## One job on a pinned note: its picture, its name, what to do with the keys on caps, and "Show me again" when it has lessons.
func _card(pic: String, head: String, text: String, keys) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "PxNote"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PixelUi.fit(p, CARD)
	var v := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 2) as VBoxContainer
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	var r0 := PixelUi.fit(PixelUi.icon_rect(pic), Vector2(20, 20)) as TextureRect
	r0.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(r0)
	v.add_child(PixelUi.label(head, "PxName", HORIZONTAL_ALIGNMENT_CENTER))
	for part in (text.split(" · ") if " · " in text else PackedStringArray([text])):   # a list of keys: one to a line
		var r := KbdLine.new("PxBody")
		r.set_text(part)
		v.add_child(r)
	if keys:
		var room := Control.new()
		room.size_flags_vertical = Control.SIZE_EXPAND_FILL
		room.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(room)
		var rb := BuyBtn.new("Show me again")
		rb.name = "Remind_" + "_".join(keys)
		rb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		rb.pressed.connect(_remind.bind(rb, keys))
		v.add_child(rb)
	return p


func _remind(b: Button, keys: Array) -> void:
	var t := get_tree().get_first_node_in_group("tutorial") as Tutorial
	if t:
		t.remind(keys)
	b.text = "Will do!"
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
	show_page(0)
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
	elif is_open and (e.is_action_pressed("ui_page_down") or e.is_action_pressed("ui_page_up")):
		show_page(page + (1 if e.is_action_pressed("ui_page_down") else -1))
		get_viewport().set_input_as_handled()
