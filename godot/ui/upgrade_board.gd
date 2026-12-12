class_name UpgradeBoard
extends CanvasLayer
## 1.0's general store panel ("Fix up the inn", B in the inn): every upgrade in `UpgradesData.UPGRADES` under its category,
## name, wording and price, "Owned" once bought, "Needs ..." while its `need` is missing, the peddler's marked-down price
## struck through. Cream pixel font with the soft dark glow, no boxes (ui/theme.tres). Buying takes the coins, sets
## `g.up[id] = 1` (1.0's `G.up`), makes a recipe upgrade the current recipe, saves and re-dresses the inn (`InnDress.refresh`).
## The Decorate row opens ui/decor_screen.gd (port PR 19). Not here yet: the supply crate (mail PR).

signal bought(id: String)

var inn: Node3D                 ## whose `dress` shows the props
var is_open := false
var _list: VBoxContainer
var _scroll: ScrollContainer
var _coins: Label
var _root: Control


func _init(p_inn: Node3D = null) -> void:
	inn = p_inn


func _ready() -> void:
	layer = 3
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = load("res://ui/theme.tres")
	add_child(_root)
	_root.add_child(UiStyle.wash(Vector2(0.5, 0.48), Vector2(0.6, 0.85), Color(0.055, 0.035, 0.027, 0.86), Color(0.055, 0.035, 0.027, 0.66), Color(0.055, 0.035, 0.027, 0.42), 0.55))   # `.gm`
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(cc)
	var u := UiStyle.u()
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(720, 0)   # `.gcol.wide`
	col.add_theme_constant_override("separation", 0)
	cc.add_child(col)
	col.add_child(UiStyle.gkick("The general store · B to close"))
	col.add_child(_gap(u * 1.1))
	col.add_child(UiStyle.gtitle("Fix up the inn"))
	col.add_child(_gap(u * 2.2))
	var purse := HBoxContainer.new()   # `.gm .gtitle + .purse`
	var l1 := UiStyle.label(UiStyle.UI_700, 14, UiStyle.CREAM_DIM, 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	l1.text = "Upgrades stay for good."
	l1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	purse.add_child(l1)
	var l2 := UiStyle.label(UiStyle.UI_700, 14, UiStyle.CREAM_DIM, 0.0, HORIZONTAL_ALIGNMENT_RIGHT)
	l2.text = "Coins"
	purse.add_child(l2)
	purse.add_child(_gap(8, true))
	_coins = UiStyle.label(UiStyle.PIXEL, 13, UiStyle.GOLD_PALE, 0.0, HORIZONTAL_ALIGNMENT_RIGHT)
	purse.add_child(_coins)
	col.add_child(purse)
	col.add_child(_gap(u * 1.4))
	_scroll = ScrollContainer.new()   # `.gm .shop`: max-height min(46vh, 520), padding-right 12, a thin amber scrollbar
	_scroll.custom_minimum_size = Vector2(0, minf(get_viewport().get_visible_rect().size.y * 0.46, 520.0))
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var bar := _scroll.get_v_scroll_bar()
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(1, 0.788, 0.541, 0.35)
	grab.set_corner_radius_all(3)
	for k in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(k, grab)
	bar.add_theme_stylebox_override("scroll", StyleBoxEmpty.new())
	bar.custom_minimum_size.x = 8
	col.add_child(_scroll)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_right", 12)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(pad)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 0)
	pad.add_child(_list)
	col.add_child(_gap(u * 2.2))
	var back := MenuBtn.main("Back to the cabin")   # `.gbtns`
	back.gm = true
	back.alignment = HORIZONTAL_ALIGNMENT_CENTER
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(close)
	col.add_child(back)


static func _gap(h: float, wide := false) -> Control:
	var g := Control.new()
	g.custom_minimum_size = Vector2(h if wide else 0, 0 if wide else h)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g


## `.gm .shop h4`: a centred amber pixel heading with a hairline fading out each side.
static func h4(text: String, first := false) -> Control:
	var u := UiStyle.u()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	if not first:
		box.add_child(_gap(u * 1.4))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	for side in 3:
		if side == 1:
			var l := UiStyle.label(UiStyle.PIXEL, roundi(clampf(u * 0.82, 10.5, 14)), UiStyle.AMBER, 0.16)
			l.text = text.to_upper()
			h.add_child(l)
			continue
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1, 0.788, 0.541, 0.0), Color(1, 0.788, 0.541, 0.35)] if side == 0 else [Color(1, 0.788, 0.541, 0.35), Color(1, 0.788, 0.541, 0.0)])
		var t := GradientTexture1D.new()
		t.gradient = g
		var r := TextureRect.new()
		r.texture = t
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.custom_minimum_size = Vector2(0, 1)
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(r)
	box.add_child(h)
	box.add_child(_gap(u * 0.4))
	return box


## `.gm .shop-item`: name over a small description, the button on the right, a hairline under it.
static func item(nm: String, desc: String, btn: Button, owned := false) -> Control:
	var item := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_width_bottom = 1
	sb.border_color = Color(1, 0.965, 0.91, 0.1)
	sb.content_margin_top = UiStyle.u() * 0.65
	sb.content_margin_bottom = UiStyle.u() * 0.65
	item.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 0)
	var n := UiStyle.label(UiStyle.UI_800, 14, Color("#BFE3A8") if owned else UiStyle.CREAM, 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	n.text = nm
	var d := UiStyle.label(UiStyle.UI_700, 12, UiStyle.CREAM_DIM, 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	d.text = desc
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.add_theme_constant_override("line_spacing", 2)
	text.add_child(n)
	text.add_child(d)
	row.add_child(text)
	row.add_child(btn)
	item.add_child(row)
	return item


func toggle() -> void:
	if is_open:
		close()
	elif not GameState.ui_open:
		open()


func open() -> void:
	is_open = true
	GameState.ui_open = true
	GameState.g.learned["shopOpened"] = true   # 1.0 lesson flag
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	visible = true
	_build()


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	GameState.ui_open = false
	if not Recipes.unlocked_recipes().has(GameState.g.get("recipe", "soup")):
		GameState.g["recipe"] = "soup"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_B:
		toggle()
		get_viewport().set_input_as_handled()
	elif is_open and e.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


## 1.0's buy handler: refused when owned, too dear or its `need` is missing. True when bought.
func buy(id: String) -> bool:
	var u := UpgradesData.find(id)
	if u.is_empty() or GameState.has_up(id) or UpgradesData.locked(u):
		return false
	var cost := UpgradesData.cost(u)
	if int(GameState.g.coins) < cost:
		return false
	GameState.g.coins = int(GameState.g.coins) - cost
	GameState.g.up[id] = 1
	if Recipes.RECIPES.has(id):
		GameState.g["recipe"] = id
	GameState.save_game()
	if inn and inn.get("dress"):
		inn.dress.refresh()
	bought.emit(id)
	if is_open:
		_build()
	return true


func _build() -> void:
	var at := _scroll.scroll_vertical
	var had_focus := get_viewport().gui_get_focus_owner()
	var focus_id: String = had_focus.get_meta("id", "") if had_focus else ""
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_coins.text = str(int(GameState.g.coins))
	var first: Button
	var focus_btn: Button
	DecorScreen.add_button(_list, self)   # port PR 19: the Decorate row
	_list.add_child(Visitors.supply_row(self))   # the Supplies row: a crate of pantry baskets, Hob brings it (port PR 14)
	for cat in UpgradesData.cats():
		_list.add_child(h4(cat))
		for u in UpgradesData.UPGRADES:
			if u.cat != cat:
				continue
			var b := BuyBtn.new()
			b.set_meta("id", u.id)
			var own := GameState.has_up(u.id)
			var cost := UpgradesData.cost(u)
			if own:
				b.text = "Owned"
			elif UpgradesData.locked(u):
				b.text = "Needs " + UpgradesData.find(u.need).name
			else:
				b.text = ("%d  now %d coins" % [u.cost, cost]) if cost != u.cost else "%d coins" % cost
			b.disabled = own or UpgradesData.locked(u) or int(GameState.g.coins) < cost
			b.pressed.connect(buy.bind(u.id))
			_list.add_child(item(u.name, u.desc, b, own))
			if not b.disabled and first == null:
				first = b
			if u.id == focus_id:
				focus_btn = b
	# 1.0 keeps the cursor on the next buyable row after a purchase
	var target := focus_btn if focus_btn and not focus_btn.disabled else first
	if target:
		target.call_deferred("grab_focus")
	_scroll.set_deferred("scroll_vertical", at)


func _label(text: String, size: int, color: Color, align: int) -> Label:   # kept for older callers
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
