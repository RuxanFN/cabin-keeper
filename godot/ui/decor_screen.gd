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
	# `.gcol` in `.gm.side`: 460 wide, `padding-right: max(28px, u*4)`, centred down the screen
	var u := _u()
	_panel = VBoxContainer.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.offset_right = -maxf(28.0, u * 4.0)
	_panel.offset_left = _panel.offset_right - 460.0
	_panel.add_theme_constant_override("separation", 0)
	_root.add_child(_panel)


## `--u: min(1vw, 1.72vh)`, the unit 1.0's menus scale by.
func _u() -> float:
	var v := get_viewport().get_visible_rect().size
	return minf(v.x * 0.01, v.y * 0.0172)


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


const GOLD_ORANGE := Color("#FFC98A")   ## `.gkick`, `.ttab` underline, `.gm .shop-item .dtry` text
const DIM := Color("#E6D6C2")
const GREEN := Color("#BFE3A8")


func _build() -> void:
	var had_focus := get_viewport().gui_get_focus_owner()
	var focus_id: String = had_focus.get_meta("id", "") if had_focus else ""
	for c in _panel.get_children():
		_panel.remove_child(c)
		c.queue_free()
	_rows.clear()
	_tabs.clear()
	var u := _u()
	var C := decor.category(cat)
	var sel := decor.selected(cat)
	# `.gkick`: Silkscreen clamp(11, u*.9, 15), .2em, #FFC98A, a 26x2 bar either side, 12 gap, margin-bottom u*1.1
	var kick := HBoxContainer.new()
	kick.alignment = BoxContainer.ALIGNMENT_CENTER
	kick.add_theme_constant_override("separation", 12)
	kick.add_child(_bar(26, 2, 0.8))
	kick.add_child(UiStyle.label(UiStyle.PIXEL, int(clampf(u * 0.9, 11.0, 15.0)), GOLD_ORANGE, 0.2))
	(kick.get_child(1) as Label).text = "DECORATE THE CABIN"
	kick.add_child(_bar(26, 2, 0.8))
	_panel.add_child(kick)
	_gap(u * 1.1)
	# `.gtitle`: Silkscreen clamp(26, u*3.1, 54), .06em, cream, lh 1.1, shadow 0 3px 0 bar; side: margin-bottom u*1.2
	var title := UiStyle.label(UiStyle.PIXEL, int(clampf(u * 3.1, 26.0, 54.0)), UiStyle.CREAM, 0.06)
	title.text = String(C.name).to_upper()
	title.add_theme_color_override("font_outline_color", UiStyle.BAR)
	title.add_theme_constant_override("outline_size", 4)
	title.add_theme_color_override("font_shadow_color", UiStyle.BAR)
	title.add_theme_constant_override("shadow_offset_y", 3)
	title.add_theme_constant_override("shadow_outline_size", 0)
	_panel.add_child(title)
	_gap(u * 1.2)
	# `.ttabs.dtabs`: wrap, gap u*.5 / u*1.3, centred; `.ttab`: Silkscreen clamp(9.5, u*.78, 13), .1em, #E9DAC6 at .58
	var tabs := HFlowContainer.new()
	tabs.alignment = FlowContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("h_separation", roundi(u * 1.3))
	tabs.add_theme_constant_override("v_separation", roundi(u * 0.5))
	for c in DecorData.DECOR:
		tabs.add_child(_tab(c, u))
	_panel.add_child(tabs)
	_gap(1.0)
	_panel.add_child(_bar(0, 1.5, 0.16, true))   # the tab row's `border-bottom: 1.5px solid rgba(255,246,232,.16)`
	_gap(u * 1.5)
	# `.gm .purse`: border-top 1px at .14, padding-top u*.9, margin-top u*1.2 (collapses into the gap above), Nunito 700 13.5
	_panel.add_child(_bar(0, 1, 0.14, true))
	_gap(u * 0.9)
	var purse := HBoxContainer.new()
	var n := UiStyle.label(UiStyle.UI_700, 13, DIM, 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	n.text = note if note != "" else "Point at a finish to try it on the cabin."
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	purse.add_child(n)
	var cl := UiStyle.label(UiStyle.UI_700, 13, DIM, 0.0, HORIZONTAL_ALIGNMENT_RIGHT)
	cl.text = "Coins"
	purse.add_child(cl)
	purse.add_child(_gapc(8))
	var cb := UiStyle.label(UiStyle.PIXEL, 13, Color("#FFE3A3"), 0.0, HORIZONTAL_ALIGNMENT_RIGHT)
	cb.text = str(int(GameState.g.coins))
	purse.add_child(cb)
	_panel.add_child(purse)
	# `.shop.dshop`: max-height min(48vh, 500), padding-right 12
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 0)
	_scroll.add_child(_list)
	var focus_btn: Button
	for o in C.opts:
		var b := _row(o, sel, u)
		if o.id == focus_id:
			focus_btn = b
	_scroll.custom_minimum_size.y = 0
	_fit_scroll.call_deferred(minf(get_viewport().get_visible_rect().size.y * 0.48, 500.0))
	# `.gbtns` margin-top u*2.2, then `.tbtn.primary`: Silkscreen clamp(15, u*1.12, 21), .08em, an orange lozenge
	_gap(u * 2.2)
	var done := Button.new()
	done.text = "DONE"
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_orange(done, 10, 15, int(clampf(u * 1.12, 15.0, 21.0)), 0.08)
	var sb := done.get_theme_stylebox("normal") as StyleBoxFlat
	sb.content_margin_left = clampf(u * 3.5, 50.0, 68.0)
	sb.content_margin_right = clampf(u * 2.1, 28.0, 42.0)
	sb.content_margin_top = clampf(u * 1.15, 15.0, 22.0)
	sb.content_margin_bottom = clampf(u * 1.1, 14.0, 21.0)
	done.pressed.connect(close)
	_panel.add_child(done)
	var target: Control = focus_btn if focus_btn and not focus_btn.disabled else _tabs[cat]   # the tab, so nothing is previewed until you point at it
	if target:
		target.call_deferred("grab_focus")


func _fit_scroll(max_h: float) -> void:
	if is_instance_valid(_scroll) and is_instance_valid(_list):
		_scroll.custom_minimum_size.y = minf(_list.get_combined_minimum_size().y, max_h)


func _gap(h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h
	_panel.add_child(c)


func _gapc(w: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.x = w
	return c


## A thin cream-gold or cream rule: `w` 0 stretches.
func _bar(w: float, h: float, alpha: float, cream := false) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(1.0, 0.965, 0.91, alpha) if cream else Color(GOLD_ORANGE, alpha)
	r.custom_minimum_size = Vector2(w, h)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## `.ttab`: opacity .58 (1 when selected) and a 2px #FFC98A underline 10px under the text.
func _tab(c: Dictionary, u: float) -> Button:
	var on: bool = c.key == cat
	var sz := int(clampf(u * 0.78, 9.5, 13.0))
	var t := Button.new()
	t.flat = true
	t.text = String(c.name).split(" ")[0].to_upper()
	t.set_meta("id", "tab:" + c.key)
	t.add_theme_font_override("font", UiStyle.font(UiStyle.PIXEL, sz, 0.1))
	t.add_theme_font_size_override("font_size", sz)
	var col := UiStyle.CREAM if on else Color("#E9DAC6")
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.add_theme_color_override(k, col)
	UiStyle.glow(t)
	t.modulate.a = 1.0 if on else 0.58
	var e := StyleBoxEmpty.new()
	e.content_margin_top = 2
	e.content_margin_bottom = u * 0.85
	e.content_margin_left = 0
	e.content_margin_right = 0
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		t.add_theme_stylebox_override(k, e)
	if on:
		var line := _bar(0, 2, 1.0)
		line.color = GOLD_ORANGE
		line.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		line.offset_top = -4.5
		line.offset_bottom = -2.5
		t.add_child(line)
	t.pressed.connect(set_tab.bind(c.key))
	_tabs[c.key] = t
	return t


## `.shop-item`: chip, name over description, the buy button; padding u*.65, a 1px rule at .1 below.
func _row(o: Dictionary, sel: String, u: float) -> Button:
	var own := decor.owned(cat, o.id)
	var used: bool = sel == o.id
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 0)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", roundi(u * 0.65))
	pad.add_theme_constant_override("margin_bottom", roundi(u * 0.65))
	pad.add_theme_constant_override("margin_right", 4)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(_chip(decor.chip(cat, o)))
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 0)
	var nm := HBoxContainer.new()
	nm.add_theme_constant_override("separation", 0)
	var n := UiStyle.label(UiStyle.UI_800, 14, GREEN if used else UiStyle.CREAM, 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	n.text = o.name
	nm.add_child(n)
	var tr := UiStyle.label(UiStyle.UI_700, 14, GOLD_ORANGE, 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	tr.text = " · trying it"
	tr.visible = false
	tr.name = "Trying"
	nm.add_child(tr)
	text.add_child(nm)
	var ds := UiStyle.label(UiStyle.UI_700, 12, DIM, 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	ds.text = o.desc
	ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(ds)
	row.add_child(text)
	var b := Button.new()
	b.set_meta("id", o.id)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = used
	if used:   # `.shop-item.owned .buy`: no lozenge, green text
		b.text = "IN USE"
		_orange(b, 9, 8, 11, 0.06)
		b.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		b.add_theme_color_override("font_disabled_color", GREEN)
	else:
		b.text = "USE" if own else "%d COINS" % int(o.cost)
		_orange(b, 9, 8, 11, 0.06)
		if not own and int(GameState.g.coins) < int(o.cost):   # `.dshop .buy[aria-disabled]`
			b.modulate = Color(0.8, 0.8, 0.8, 0.9)
	b.custom_minimum_size.x = 104
	b.pressed.connect(choose.bind(o.id))
	b.focus_entered.connect(try_finish.bind(o.id))
	row.add_child(b)
	pad.add_child(row)
	wrap.add_child(pad)
	wrap.add_child(_bar(0, 1, 0.1, true))
	_list.add_child(wrap)
	_rows[o.id] = wrap
	return b


## 1.0's `.buy` / `.tbtn.primary` lozenge: the orange gradient (its middle colour here), a 3px #8E4424 lip, cream text with a brown 1px drop.
func _orange(b: Button, top: float, bottom: float, size: int, spacing: float) -> void:
	b.flat = false
	b.add_theme_font_override("font", UiStyle.font(UiStyle.PIXEL, size, spacing))
	b.add_theme_font_size_override("font_size", size)
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, UiStyle.CREAM)
	b.add_theme_color_override("font_disabled_color", Color(1, 0.965, 0.91, 0.45))
	b.add_theme_color_override("font_outline_color", Color(0.27, 0.12, 0.05, 0.0))
	b.add_theme_color_override("font_shadow_color", Color(0.27, 0.12, 0.05, 0.8))
	b.add_theme_constant_override("shadow_offset_y", 1)
	b.add_theme_constant_override("shadow_offset_x", 0)
	b.add_theme_constant_override("outline_size", 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#D88049")
	sb.set_corner_radius_all(7 if top == 9 else 10)
	sb.border_width_bottom = 3
	sb.border_color = Color("#8E4424")
	sb.content_margin_top = top
	sb.content_margin_bottom = bottom
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	for k in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, sb)
	var dis := sb.duplicate() as StyleBoxFlat
	dis.bg_color = Color(1, 0.965, 0.91, 0.07)
	dis.border_width_bottom = 0
	b.add_theme_stylebox_override("disabled", dis)


## `.dchip`: 34x34, radius 7, the finish's colours in hard diagonal bands, a 1.5px cream ring at .28.
func _chip(cols: Array) -> Control:
	var img := Image.create(34, 34, false, Image.FORMAT_RGBA8)
	for y in 34:
		for x in 34:
			img.set_pixel(x, y, cols[mini(int((x + y) / 68.0 * cols.size()), cols.size() - 1)])
	var box := Panel.new()
	box.custom_minimum_size = Vector2(34, 34)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var round := StyleBoxFlat.new()
	round.bg_color = Color.WHITE
	round.set_corner_radius_all(7)
	box.add_theme_stylebox_override("panel", round)
	box.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	var tex := TextureRect.new()
	tex.texture = ImageTexture.create_from_image(img)
	tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_child(tex)
	var ring := Panel.new()
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color(0, 0, 0, 0)
	rs.set_border_width_all(2)
	rs.border_color = Color(1, 0.965, 0.91, 0.28)
	rs.set_corner_radius_all(7)
	ring.add_theme_stylebox_override("panel", rs)
	ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(34, 34)
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	holder.add_child(box)
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(ring)
	return holder


func _label(text: String, size: int, color: Color, align: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
