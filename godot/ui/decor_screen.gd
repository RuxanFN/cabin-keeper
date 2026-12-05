class_name DecorScreen
extends CanvasLayer
## 1.0's decorating screen (`openDecor`, `renderDecor`, `decorCam`): a side panel on the right, the cabin framed on the left.
## Eight tabs, one finish per row with a paint chip; pointing at a row (or focusing its button) puts that finish on the
## cabin straight away, the cursor leaving the list takes it off again, the button buys or uses it. The camera glides to a
## view of whatever category is open and sits left of the panel. Opened from the upgrade board's "Decorate" row.

var decor: Decor
var inn: Node3D
var is_open := false
var cat := "walls"
var note := ""
var _back := Callable()
var _cam: Camera3D
var _prev_cam: Camera3D
var _look := Vector3.ZERO
var _tried := ""
var _root: Control
var _panel: VBoxContainer
var _list: VBoxContainer
var _scroll: ScrollContainer
var _rows := {}          ## finish id -> row Control
var _tabs := {}


## One line for the upgrade board: the "Make it yours" row with its Decorate button, at the top of `list`.
static func add_button(list: VBoxContainer, board: UpgradeBoard) -> void:
	var d: Decor = board.inn.get_node_or_null("Decor")
	if d == null:
		return
	list.add_child(board._label("Make it yours", 22, Color("#F2C14E"), HORIZONTAL_ALIGNMENT_LEFT))
	var row := HBoxContainer.new()
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(board._label("Decorate the cabin", 18, Color("#FFF6E8"), HORIZONTAL_ALIGNMENT_LEFT))
	var ds := board._label("Walls, floors, furniture, fabrics, cabinets, shelf and table wood, rugs and curtains. Try any finish on the cabin before you buy it.", 13, Color("#D9CDB8"), HORIZONTAL_ALIGNMENT_LEFT)
	ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(ds)
	row.add_child(text)
	var b := Button.new()
	b.flat = true
	b.text = "Decorate"
	b.custom_minimum_size.x = 200
	b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.pressed.connect(func():
		var s := DecorScreen.new(board.inn)
		board.get_parent().add_child(s)
		board.visible = false
		board.set_process_unhandled_input(false)
		s.open(func():
			board.set_process_unhandled_input(true)
			board.visible = true
			board._build()))
	row.add_child(b)
	list.add_child(row)


func _init(p_inn: Node3D = null) -> void:
	inn = p_inn


func _ready() -> void:
	layer = 4
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	decor = inn.get_node("Decor")
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = load("res://ui/theme.tres")
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.03, 0.05, 0.62)
	dim.set_anchor(SIDE_LEFT, 1.0)
	dim.set_anchor(SIDE_RIGHT, 1.0)
	dim.set_anchor(SIDE_BOTTOM, 1.0)
	dim.offset_left = -560
	_root.add_child(dim)
	_panel = VBoxContainer.new()
	_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_panel.offset_left = -540
	_panel.offset_right = -20
	_panel.offset_top = 24
	_panel.offset_bottom = -24
	_panel.add_theme_constant_override("separation", 8)
	_root.add_child(_panel)


func open(back: Callable) -> void:
	_back = back
	is_open = true
	GameState.ui_open = true
	GameState.g.learned["decorated"] = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_prev_cam = get_viewport().get_camera_3d()
	_cam = Camera3D.new()
	_cam.fov = _prev_cam.fov
	inn.add_child(_cam)
	_cam.global_transform = _prev_cam.global_transform
	_look = _cam.global_position - _cam.global_basis.z * 2.0
	_cam.make_current()
	visible = true
	_build()


func close() -> void:
	if not is_open:
		return
	is_open = false
	decor.apply()
	if _prev_cam and is_instance_valid(_prev_cam):
		_prev_cam.make_current()
	_cam.free()
	visible = false
	if _back.is_valid():
		_back.call()
	queue_free()


func _unhandled_input(e: InputEvent) -> void:
	if is_open and e.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	if not is_open:
		return
	# the camera glides to a view of what you are choosing, which sits left of the panel
	var v: Array = decor.category(cat).view
	var k := 1.0 - pow(0.03, minf(dt, 0.05))
	var to := inn.to_global(Vector3(v[0][0], v[0][1], v[0][2]))
	var at := inn.to_global(Vector3(v[1][0], v[1][1], v[1][2]))
	_cam.global_position = _cam.global_position.lerp(to, k)
	_look = _look.lerp(at, k)
	_cam.look_at(_look)
	var hf := 2.0 * atan(tan(deg_to_rad(_cam.fov) / 2.0) * get_viewport().get_visible_rect().size.aspect())
	_cam.rotate_object_local(Vector3.UP, -hf * 0.2)
	_hover()


## Pointing at a row tries its finish; the cursor off the list takes it off again.
func _hover() -> void:
	var m := get_viewport().get_mouse_position()
	var over := ""
	if _scroll and _scroll.get_global_rect().has_point(m):
		for id in _rows:
			if _rows[id].get_global_rect().has_point(m):
				over = id
	if over != "" and over != _tried:
		try_finish(over)


func try_finish(id: String) -> void:
	if id == _tried or not is_open:
		return
	_tried = id
	decor.apply({"cat": cat, "id": id})
	for k in _rows:
		_rows[k].modulate = Color(1.0, 0.95, 0.75) if k == id else Color.WHITE


func choose(id: String) -> void:
	note = decor.pick(cat, id)
	_tried = ""
	_build()


func set_tab(key: String) -> void:
	if key == cat and _list:
		return
	cat = key
	note = ""
	_tried = ""
	decor.apply()
	_build()


func _build() -> void:
	var had_focus := get_viewport().gui_get_focus_owner()
	var focus_id: String = had_focus.get_meta("id", "") if had_focus else ""
	for c in _panel.get_children():
		_panel.remove_child(c)
		c.queue_free()
	_rows.clear()
	_tabs.clear()
	var C := decor.category(cat)
	var sel := decor.selected(cat)
	_panel.add_child(_label("Decorate the cabin", 14, Color("#F2C14E"), HORIZONTAL_ALIGNMENT_CENTER))
	_panel.add_child(_label(C.name, 32, Color("#FFF6E8"), HORIZONTAL_ALIGNMENT_CENTER))
	var tabs := HFlowContainer.new()
	tabs.alignment = FlowContainer.ALIGNMENT_CENTER
	for c in DecorData.DECOR:
		var t := Button.new()
		t.flat = true
		t.text = String(c.name).split(" ")[0]
		t.add_theme_font_size_override("font_size", 14)
		t.set_meta("id", "tab:" + c.key)
		if c.key == cat:
			t.add_theme_color_override("font_color", Color("#F2C14E"))
		t.pressed.connect(set_tab.bind(c.key))
		tabs.add_child(t)
		_tabs[c.key] = t
	_panel.add_child(tabs)
	var purse := HBoxContainer.new()
	var n := _label(note if note != "" else "Point at a finish to try it on the cabin.", 14, Color("#D9CDB8"), HORIZONTAL_ALIGNMENT_LEFT)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	purse.add_child(n)
	purse.add_child(_label("Coins %d" % int(GameState.g.coins), 16, Color("#FFF6E8"), HORIZONTAL_ALIGNMENT_RIGHT))
	_panel.add_child(purse)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	_scroll.add_child(_list)
	var focus_btn: Button
	for o in C.opts:
		var own := decor.owned(cat, o.id)
		var used: bool = sel == o.id
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.add_child(_chip(decor.chip(cat, o)))
		var text := VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_child(_label(o.name, 17, Color("#F2C14E") if used else Color("#FFF6E8"), HORIZONTAL_ALIGNMENT_LEFT))
		var ds := _label(o.desc, 12, Color("#D9CDB8"), HORIZONTAL_ALIGNMENT_LEFT)
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(ds)
		row.add_child(text)
		var b := Button.new()
		b.flat = true
		b.custom_minimum_size.x = 110
		b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.set_meta("id", o.id)
		b.text = "In use" if used else ("Use" if own else "%d coins" % int(o.cost))
		b.disabled = used
		b.pressed.connect(choose.bind(o.id))
		b.focus_entered.connect(try_finish.bind(o.id))
		row.add_child(b)
		_list.add_child(row)
		_rows[o.id] = row
		if o.id == focus_id:
			focus_btn = b
	var done := Button.new()
	done.flat = true
	done.text = "Done"
	done.pressed.connect(close)
	_panel.add_child(done)
	var target: Control = focus_btn if focus_btn and not focus_btn.disabled else _tabs[cat]   # the tab, so nothing is previewed until you point at it
	if target:
		target.call_deferred("grab_focus")


func _chip(cols: Array) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	h.custom_minimum_size = Vector2(40, 34)
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for c in cols:
		var r := ColorRect.new()
		r.color = c
		r.custom_minimum_size = Vector2(40.0 / cols.size(), 34)
		h.add_child(r)
	return h


func _label(text: String, size: int, color: Color, align: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
