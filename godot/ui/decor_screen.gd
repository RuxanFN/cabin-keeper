class_name DecorScreen
extends CanvasLayer
## 1.0's decorating screen (`openDecor`, `renderDecor`, `decorCam`): a side panel on the right, the cabin framed on the left.
## Eight tabs, one finish per row with a paint chip; pointing at a row (or focusing its button) puts that finish on the
## cabin straight away, the cursor leaving the list takes it off again, the button buys or uses it. The camera glides to a
## view of whatever category is open and sits left of the panel. Opened from the upgrade board's "Decorate" row, and with
## `garage` set, from the mechanic (garage.gd), showing only the car's categories.

var decor: Decor
var inn: Node3D
var is_open := false
var cat := "walls"
var garage := false
var note := ""
var _back := Callable()
var _cam: Camera3D
var _prev_cam: Camera3D
var _look := Vector3.ZERO
var _tried := ""
var _root: Control
var _sheet: PanelContainer   ## the paper page on the right, its board naming the category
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
	list.add_child(UpgradeBoard.h4("Make it yours", true))
	var b := BuyBtn.new("Decorate")
	b.pressed.connect(func():
		var s := DecorScreen.new(board.inn)
		board.get_parent().add_child(s)
		board.visible = false
		board.set_process_unhandled_input(false)
		s.open(func():
			board.set_process_unhandled_input(true)
			board.visible = true
			board._build()))
	list.add_child(UpgradeBoard.item("Decorate the cabin", "Walls, floors, furniture, fabrics, cabinets, shelf and table wood, and rugs. Try any finish on the cabin before you buy it.", b, false, "up_decorate"))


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
	_root.theme = PixelUi.theme()
	add_child(_root)
	# `.gm.side`: a dark wash from the right, transparent to 38%, .6 at 56%, .86 at the edge
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.38, 0.56, 1.0])
	g.colors = PackedColorArray([Color(0.055, 0.035, 0.027, 0.0), Color(0.055, 0.035, 0.027, 0.0), Color(0.055, 0.035, 0.027, 0.6), Color(0.055, 0.035, 0.027, 0.86)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	var wash := TextureRect.new()
	wash.texture = gt
	wash.stretch_mode = TextureRect.STRETCH_SCALE
	wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(wash)
	_sheet = PixelUi.panel(" ")
	_root.add_child(_sheet)
	_panel = PixelUi.fit(VBoxContainer.new(), Vector2(WIDTH, 0), 3) as VBoxContainer
	_sheet.add_child(_panel)
	_sheet.minimum_size_changed.connect(_place)
	_root.resized.connect(_place)


const WIDTH := 214   ## art pixels: the page's column
const RIGHT := 12    ## art pixels from the window's right edge


## Down the right side, centred top to bottom, on the art grid.
func _place() -> void:
	var k := PixelUi.px()
	var view := _root.size
	_sheet.size = (_sheet.get_combined_minimum_size() / k).ceil() * k
	_sheet.position = Vector2(view.x - _sheet.size.x - RIGHT * k, floorf((view.y - _sheet.size.y + PixelUi.SIGN_UP * k) * 0.5 / k) * k)


func open(back: Callable) -> void:
	_back = back
	is_open = true
	GameState.ui_open = true
	if garage:
		cat = "car"
	else:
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
	get_tree().call_group("hud", "hide")   # a `.gm` screen: no HUD under it
	_build()


func close() -> void:
	if not is_open:
		return
	is_open = false
	get_tree().call_group("hud", "show")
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
	var v: Array = decor.view_of(cat)
	var k := 1.0 - pow(0.03, minf(dt, 0.05))
	var to: Vector3 = v[0]
	var at: Vector3 = v[1]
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
	for k in _rows:   # `.dshop .shop-item.dtry:not(.owned) b::after`: " · trying it"
		var tr: Node = _rows[k].find_child("Trying", true, false)
		if tr:
			tr.visible = k == id and decor.selected(cat) != id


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
	_sheet.set_meta("title", String(C.name))
	_sheet.accessibility_name = String(C.name)
	_sheet.queue_redraw()
	_panel.add_child(PixelUi.label("HOLLIS GARAGE" if garage else "DECORATE THE CABIN", "PxHead", HORIZONTAL_ALIGNMENT_CENTER))
	var tabs := PixelUi.fit(HFlowContainer.new(), Vector2.ZERO, 2) as HFlowContainer
	tabs.alignment = FlowContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("v_separation", 2 * PixelUi.px())
	for c in (Decor.PAINT_CATS if garage else DecorData.DECOR):
		tabs.add_child(_tab(c))
	_panel.add_child(tabs)
	var purse := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 3) as HBoxContainer
	var n := PixelUi.label(note if note != "" else "Point at a finish to try it on %s." % ("the car" if garage else "the cabin"), "PxBody")
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	purse.add_child(n)
	var coin := PixelUi.icon_rect("coin")
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	purse.add_child(coin)
	var cb := PixelUi.label(str(int(GameState.g.coins)), "PxText")
	cb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	purse.add_child(cb)
	_panel.add_child(purse)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_panel.add_child(PixelUi.faded(_scroll))
	var pad := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 0)   # clear of the scrollbar
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(pad)
	_list = PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 1) as VBoxContainer
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(_list)
	pad.add_child(PixelUi.fit(Control.new(), Vector2(6, 0)))
	var focus_btn: Button
	for o in C.opts:
		var b := _row(o, sel)
		if o.id == focus_id:
			focus_btn = b
	_scroll.custom_minimum_size.y = 0
	_fit_scroll.call_deferred()
	_panel.add_child(PixelUi.gap(2))
	var done := MenuBtn.main("Done")
	done.pressed.connect(close)
	_panel.add_child(done)
	var target: Control = focus_btn if focus_btn and not focus_btn.disabled else _tabs[cat]   # the tab, so nothing is previewed until you point at it
	if target:
		target.call_deferred("grab_focus")


## The list as tall as its rows, up to what the window leaves round the rest of the page.
func _fit_scroll() -> void:
	if not is_instance_valid(_scroll) or not is_instance_valid(_list):
		return
	var k := PixelUi.px()
	var rest := _sheet.get_combined_minimum_size().y - _scroll.custom_minimum_size.y
	var room := _root.size.y - rest - (12 + PixelUi.SIGN_UP) * k
	_scroll.custom_minimum_size.y = floorf(maxf(0.0, minf(_list.get_combined_minimum_size().y, room)) / k) * k


## A category's tab: lit wood with gold letters when it is the one open.
func _tab(c: Dictionary) -> Button:
	var t := Button.new()
	t.text = String(c.name).split(" ")[0].to_upper()
	t.set_meta("id", "tab:" + c.key)
	t.theme_type_variation = "PxTabOn" if c.key == cat else "PxTab"
	PixelUi.fit(t, Vector2.ZERO)   # on the art grid where the flow sets it down
	PixelUi.wire(t)
	t.pressed.connect(set_tab.bind(c.key))
	_tabs[c.key] = t
	return t


## A finish: its paint chip, the name over a line about it ("trying it" while it is on the cabin), and the plank to buy or use it.
func _row(o: Dictionary, sel: String) -> Button:
	var own := decor.owned(cat, o.id)
	var used: bool = sel == o.id
	var row := PixelUi.fit(HBoxContainer.new(), Vector2(0, 26), 5) as HBoxContainer
	row.add_child(_chip(decor.chip(cat, o)))
	var text := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 0) as VBoxContainer
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var nm := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 0) as HBoxContainer
	var n := PixelUi.label(o.name, "PxName")
	if used:
		n.add_theme_color_override("font_color", PixelUi.LEAF)
	nm.add_child(n)
	var tr := PixelUi.label(" · trying it", "PxName")
	tr.add_theme_color_override("font_color", PixelUi.BERRY)
	tr.visible = false
	tr.name = "Trying"
	nm.add_child(tr)
	text.add_child(nm)
	var ds := PixelUi.label(o.desc, "PxBody")
	ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(ds)
	row.add_child(text)
	var b := BuyBtn.new()
	b.set_meta("id", o.id)
	b.disabled = used
	if used:
		b.text = "In use"
	elif own:
		b.text = "Use"
	else:
		b.text = str(int(o.cost))
		b.price = true
		if int(GameState.g.coins) < int(o.cost):   # `.dshop .buy[aria-disabled]`: still pressable, it says why
			b.modulate = Color(1, 1, 1, 0.6)
	b.pressed.connect(choose.bind(o.id))
	b.focus_entered.connect(try_finish.bind(o.id))
	row.add_child(b)
	_list.add_child(row)
	_rows[o.id] = row
	return b


## The finish's colours in hard diagonal bands, on a pixel tile with a dark edge and cut corners (art pixels, drawn big).
func _chip(cols: Array) -> TextureRect:
	const N := 16
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var edge := x == 0 or y == 0 or x == N - 1 or y == N - 1
			var corner := (x == 0 or x == N - 1) and (y == 0 or y == N - 1)
			if corner:
				continue
			var c: Color = cols[mini(int(float(x + y) / (2 * N - 1) * cols.size()), cols.size() - 1)]
			if edge:
				c = PixelUi.OUTLINE
			elif x == 1 or y == 1:
				c = c.lightened(0.18)   # lit from the top left, like the other tiles
			img.set_pixel(x, y, c)
	var r := TextureRect.new()
	r.texture = PixelUi._scaled(img)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return PixelUi.fit(r, Vector2(N, N)) as TextureRect
