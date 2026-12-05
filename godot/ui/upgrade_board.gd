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
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.03, 0.05, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.custom_minimum_size = Vector2(760, 620)
	col.position = -col.custom_minimum_size / 2.0
	col.add_theme_constant_override("separation", 8)
	_root.add_child(col)
	col.add_child(_label("The general store   B to close", 14, Color("#F2C14E"), HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(_label("Fix up the inn", 34, Color("#FFF6E8"), HORIZONTAL_ALIGNMENT_CENTER))
	_coins = _label("", 16, Color("#FFF6E8"), HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(_coins)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	_scroll.add_child(_list)
	var back := Button.new()
	back.text = "Back to the cabin"
	back.flat = true
	back.pressed.connect(close)
	col.add_child(back)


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
	_coins.text = "Upgrades stay for good.   Coins %d" % int(GameState.g.coins)
	var first: Button
	var focus_btn: Button
	DecorScreen.add_button(_list, self)   # port PR 19: the Decorate row
	for cat in UpgradesData.cats():
		_list.add_child(_label(cat, 22, Color("#F2C14E"), HORIZONTAL_ALIGNMENT_LEFT))
		for u in UpgradesData.UPGRADES:
			if u.cat != cat:
				continue
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 16)
			var text := VBoxContainer.new()
			text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var nm := _label(u.name, 18, Color("#FFF6E8"), HORIZONTAL_ALIGNMENT_LEFT)
			var ds := _label(u.desc, 13, Color("#D9CDB8"), HORIZONTAL_ALIGNMENT_LEFT)
			ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			text.add_child(nm)
			text.add_child(ds)
			row.add_child(text)
			var b := Button.new()
			b.flat = true
			b.custom_minimum_size.x = 200
			b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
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
			row.add_child(b)
			_list.add_child(row)
			if not b.disabled and first == null:
				first = b
			if u.id == focus_id:
				focus_btn = b
	_list.add_child(Visitors.supply_row(self))   # the Supplies row: a crate of pantry baskets, Hob brings it (port PR 14)
	# 1.0 keeps the cursor on the next buyable row after a purchase
	var target := focus_btn if focus_btn and not focus_btn.disabled else first
	if target:
		target.call_deferred("grab_focus")
	_scroll.set_deferred("scroll_vertical", at)


func _label(text: String, size: int, color: Color, align: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
