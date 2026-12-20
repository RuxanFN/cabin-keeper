class_name UpgradeBoard
extends CanvasLayer
## 1.0's general store panel ("Fix up the inn", B in the inn): every upgrade in `UpgradesData.UPGRADES` under its category,
## name, wording and price, "Owned" once bought, "Needs ..." while its `need` is missing, the peddler's marked-down price
## first. A paper panel with an icon on every row (ui/pixel_ui.gd; icons from tools/bake_shop_icons.py). Buying takes the coins, sets
## `g.up[id] = 1` (1.0's `G.up`), makes a recipe upgrade the current recipe, saves and re-dresses the inn (`InnDress.refresh`).
## The Decorate row opens ui/decor_screen.gd (port PR 19). Not here yet: the supply crate (mail PR).

signal bought(id: String)

## Upgrades whose icon is one of the 1.0 sprites; the rest are `up_<id>.png`.
const ICON := {"stew": "d_stew", "porridge": "porridge", "chowder": "d_chowder", "cookies": "cookie", "fishstew": "d_fishstew",
	"quilts": "quilt", "axe": "axe", "path": "shovel", "rod": "rod"}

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
	_root.theme = PixelUi.theme()
	add_child(_root)
	_root.add_child(UiStyle.wash(Vector2(0.5, 0.48), Vector2(0.6, 0.85), Color(0.055, 0.035, 0.027, 0.86), Color(0.055, 0.035, 0.027, 0.66), Color(0.055, 0.035, 0.027, 0.42), 0.55))   # `.gm`
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(cc)
	var sheet := PixelUi.panel("Fix up the inn")
	cc.add_child(sheet)
	var col := PixelUi.fit(VBoxContainer.new(), Vector2(330, 0), 3) as VBoxContainer
	sheet.add_child(col)
	var purse := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 3) as HBoxContainer
	var l1 := PixelUi.label("Upgrades stay for good.", "PxBody")
	l1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	purse.add_child(l1)
	purse.add_child(PixelUi.icon_rect("coin"))
	_coins = PixelUi.label("", "PxText")
	purse.add_child(_coins)
	col.add_child(purse)
	_scroll = PixelUi.fit(ScrollContainer.new(), Vector2(0, 196)) as ScrollContainer
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	col.add_child(PixelUi.faded(_scroll))
	_list = PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 0) as VBoxContainer
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pad := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 0)   # clear of the scrollbar
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(_list)
	pad.add_child(PixelUi.fit(Control.new(), Vector2(6, 0)))
	_scroll.add_child(pad)
	col.add_child(PixelUi.gap(4))
	var back := MenuBtn.main("Back to the cabin")
	back.pressed.connect(close)
	col.add_child(back)


## A category heading, with a line of stitches either side.
static func h4(text: String, first := false) -> Control:
	var box := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 2) as VBoxContainer
	if not first:
		box.add_child(PixelUi.gap(3))
	var h := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 5) as HBoxContainer
	h.add_child(PixelUi.stitches())
	h.add_child(PixelUi.label(text.to_upper(), "PxHead"))
	h.add_child(PixelUi.stitches(true))
	box.add_child(h)
	return box


## A row: its icon, the name over a small description, the button on the right. Once owned, a green name.
static func item(nm: String, desc: String, btn: Button, owned := false, icon := "") -> Control:
	var row := PixelUi.fit(HBoxContainer.new(), Vector2(0, 30), 6) as HBoxContainer
	if icon != "":
		row.add_child(PixelUi.tile(icon))
	var text := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 0) as VBoxContainer
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var n := PixelUi.label(nm, "PxName")
	if owned:
		n.add_theme_color_override("font_color", PixelUi.LEAF)
	var d := PixelUi.label(desc, "PxBody")
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(n)
	text.add_child(d)
	row.add_child(text)
	row.add_child(btn)
	return row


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
				b.text = "Locked"
			else:
				b.text = ("now %d" % cost) if cost != u.cost else str(cost)
				b.price = true
			b.disabled = own or UpgradesData.locked(u) or int(GameState.g.coins) < cost
			b.pressed.connect(buy.bind(u.id))
			var desc: String = u.desc
			if b.text == "Locked":
				desc += " Needs %s first." % UpgradesData.find(u.need).name
			elif cost != u.cost:
				desc += " Was %d." % u.cost
			_list.add_child(item(u.name, desc, b, own, icon_of(u.id)))
			if not b.disabled and first == null:
				first = b
			if u.id == focus_id:
				focus_btn = b
	# 1.0 keeps the cursor on the next buyable row after a purchase
	var target := focus_btn if focus_btn and not focus_btn.disabled else first
	if target:
		target.call_deferred("grab_focus")
	_scroll.set_deferred("scroll_vertical", at)


static func icon_of(id: String) -> String:
	return ICON.get(id, "up_" + id)
