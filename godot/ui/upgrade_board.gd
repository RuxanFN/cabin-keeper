class_name UpgradeBoard
extends CanvasLayer
## The shop ("Fix up the inn", B in the inn): a frosted panel in the middle of the screen, the cabin in sight round it (Kevin, 2026-12-29).
## A tab for each kind of thing with a picture of what it sells, and a row for each upgrade (ui/shop_row.gd): name, what you get, price;
## "Owned" once bought, "Locked" while its `need` is missing, the peddler's marked-down price over the full one. Buying takes the coins,
## sets `g.up[id] = 1` (1.0's `G.up`), makes a recipe upgrade the current recipe, saves and re-dresses the inn (`InnDress.refresh`).
## Supplies sells the crate (Visitors), and Decor opens with the Decorate row (ui/decor_screen.gd).
## The page is laid out in art pixels, one unit each, and scaled up whole (`PixelUi.whole_px`), so every pixel on it is the same size.

signal bought(id: String)

const SUPPLIES := "Supplies"
const TABS := {"Supplies": "up_crate", "Comfort": "tab_comfort", "Kitchen": "up_bigpot", "Rooms": "up_cot", "Outdoors": "tab_outdoors", "Decor": "tab_decor"}
const SIZE := Vector2(274, 332)
const EDGE := 14.0          ## above and below the panel together, and between the panel's side and its words
const LIST_Y := 91.0
const FOOT := 24.0
const ROUND := 12           ## the panel's corners

var inn: Node3D                 ## whose `dress` shows the props
var is_open := false
var tab := "Comfort"
var _list: VBoxContainer
var _scroll: ScrollContainer
var _coins: Label
var _root: Control
var _page: Control              ## in art pixels
var _glass: ColorRect
var _faded: Control
var _keys: Array[Control] = []  ## the two key hints at the foot
var _picked := {}               ## tab -> the id last picked there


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
	var back := BackBufferCopy.new()
	back.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_root.add_child(back)
	_page = Control.new()
	_page.draw.connect(_draw_page)
	_glass = ColorRect.new()
	_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glass.material = ShaderMaterial.new()
	_glass.material.shader = load("res://shaders/ui_frost.gdshader")
	_root.add_child(_glass)
	_root.add_child(_page)
	_coins = Label.new()
	_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_coins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coins.add_theme_font_override("font", PixelUi.keeper_font())
	_coins.add_theme_font_size_override("font_size", 9)
	_coins.add_theme_color_override("font_color", PixelUi.GOLD_HI)
	_coins.add_theme_color_override("font_shadow_color", PixelUi.PAGE_EDGE)
	_coins.add_theme_constant_override("shadow_offset_x", 0)
	_coins.add_theme_constant_override("shadow_offset_y", 1)
	_coins.position = Vector2(SIZE.x - EDGE - 60.0, 13)
	_coins.size = Vector2(61, 12)
	_coins.resized.connect(_page.queue_redraw)
	_page.add_child(_coins)
	var i := 0
	for t in TABS:
		_page.add_child(_tab_button(t, Vector2(EDGE + i * 42.0, 32)))
		i += 1
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	var bar := _scroll.get_v_scroll_bar()
	var track := PixelUi.box_at("glass_slot", 0, 3, 0, 3, 1).duplicate() as StyleBoxTexture
	track.content_margin_left = 2
	track.content_margin_right = 2
	bar.add_theme_stylebox_override("scroll", track)
	for s in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(s, PixelUi.box_at("glass_grip", 1, 4, 1, 4, 1))
	_faded = PixelUi.faded(_scroll, 1)
	_page.add_child(_faded)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 5)
	_list.custom_minimum_size = Vector2(SIZE.x - 2.0 * EDGE + 12.0, 0)   # the same with and without a scrollbar
	_list.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_scroll.add_child(_list)
	_keys = [_key_hint("E", func(): return _verb(), _press_picked), _key_hint("Esc", func(): return "Back", close)]
	for k in _keys:
		_page.add_child(k)
	get_viewport().size_changed.connect(_place)
	_place()


## The panel in the middle of the window, as tall as fits, in whole screen pixels.
func _place() -> void:
	var k := float(PixelUi.whole_px())
	var win := get_viewport().get_visible_rect().size
	k = maxf(1.0, minf(k, floorf(win.x / (SIZE.x + 8.0))))
	var tall := minf(SIZE.y, floorf(win.y / k) - EDGE)
	_page.scale = Vector2(k, k)
	_page.size = Vector2(SIZE.x, tall)
	_page.position = Vector2(floorf((win.x - SIZE.x * k) / 2.0), floorf((win.y - tall * k) / 2.0))
	_glass.position = _page.position
	_glass.size = _page.size * k
	_glass.material.set_shader_parameter("reach", 26.0 * k)
	_glass.material.set_shader_parameter("size", _page.size)
	_glass.material.set_shader_parameter("corner", float(ROUND))
	_faded.position = Vector2(EDGE - 6.0, LIST_Y)
	_faded.size = Vector2(SIZE.x - 2.0 * EDGE + 18.0, tall - LIST_Y - FOOT - 9.0)
	_keys[0].position = Vector2(EDGE, tall - FOOT)
	_keys[1].position = Vector2(SIZE.x - EDGE - _keys[1].size.x, tall - FOOT)
	_page.queue_redraw()


func _draw_page() -> void:
	var sz := _page.size
	var line := Color(1.0, 0.886, 0.745, 0.27)
	ShopRow.edge(_page, Rect2(Vector2.ZERO, sz), line, ROUND)
	_page.draw_texture(PixelUi.letters("Fix up the cabin", false, false, 1), Vector2(EDGE, 14))
	_page.draw_texture(PixelUi.plain("coin"), Vector2(SIZE.x - EDGE - 24.0 - ShopRow.wide(_coins.text), 8))
	ShopRow.words(_page, Vector2(EDGE, 76), tab, PixelUi.GOLD)
	var x := EDGE + ShopRow.wide(tab) + 7.0
	_page.draw_rect(Rect2(x, 80, SIZE.x - EDGE - x, 1), Color(PixelUi.CREAM, 0.2))
	_page.draw_rect(Rect2(EDGE, sz.y - FOOT - 6.0, SIZE.x - 2.0 * EDGE, 1), Color(PixelUi.CREAM, 0.2))


func _tab_button(t: String, at: Vector2) -> Button:
	var b := _bare()
	b.position = at
	b.size = Vector2(36, 34)
	b.tooltip_text = ""
	b.accessibility_name = t
	b.set_meta("tab", t)
	b.pressed.connect(show_tab.bind(t))
	b.draw.connect(func():
		var on := tab == t
		var over := b.is_hovered()
		ShopRow.pane(b, Rect2(Vector2.ZERO, b.size), Color(PixelUi.GOLD, 0.28) if on else Color(PixelUi.CREAM, 0.13 if over else 0.06),
			PixelUi.GOLD if on else Color(PixelUi.CREAM, 0.4 if over else 0.16))
		b.draw_texture(PixelUi.plain(TABS[t]), Vector2(4, 2)))
	return b


## A button that is only drawn on, and leaves the keyboard's pick on the rows.
func _bare() -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for s in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	return b


## A key cap and what it does, or the controller's button while one is in hand. It can be clicked too.
func _key_hint(cap: String, does: Callable, act: Callable) -> Button:
	var b := _bare()
	b.size = Vector2(60 if cap == "E" else 45, 14)
	b.pressed.connect(act)
	Keys.changed.connect(b.queue_redraw)
	b.draw.connect(func():
		var key: int = Keys.from_cap(cap)
		var n: int = Keys.button(key, "menu") if Keys.pad else -1
		var art: String = Keys.button_art(n) if n >= 0 else ""
		var word: String = Keys.button_name(n) if n >= 0 else (Keys.key_name(key) if Keys.real(key) != key else cap)
		var says: String = does.call()
		var w := 13.0 if art != "" else ShopRow.wide(word) + 8.0
		var x := 0.0 if cap == "E" else b.size.x - ShopRow.wide(says) - 5.0 - w
		if says == "":
			return
		if art != "":
			b.draw_texture(PixelUi.plain(art), Vector2(x, 0))
		else:
			PixelUi.box_at("key", 3, 2, 3, 5, 1).draw(b.get_canvas_item(), Rect2(x, 0, w, 14))
			b.draw_string(PixelUi.keeper_font(), Vector2(x + 4, 9), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, PixelUi.INK)
		ShopRow.words(b, Vector2(x + w + 5, 2), says, PixelUi.CREAM))
	return b


## A category heading, with a line of stitches either side.
static func h4(text: String, first := false) -> Control:
	var box := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 2) as VBoxContainer
	if not first:
		box.add_child(PixelUi.gap(3))
	var h := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 5) as HBoxContainer
	h.add_child(PixelUi.stitches())
	h.add_child(PixelUi.label(text, "PxHead"))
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
		n.add_theme_color_override("font_color", PixelUi.DONE)
	text.add_child(n)
	if desc != "":
		var d := PixelUi.label(desc, "PxBody")
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	_place()
	_coins.text = ""   # a fresh purse: only what is spent in here rolls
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


func show_tab(t: String) -> void:
	if t == tab:
		return
	tab = t
	Sfx.play("ui_hover", null, 1.0, 1.0, "UI" if AudioServer.get_bus_index("UI") >= 0 else "SFX")
	_build()
	_scroll.set_deferred("scroll_vertical", 0)
	for b in _page.get_children():
		b.queue_redraw()


func _turn(by: int) -> void:
	var all := TABS.keys()
	show_tab(all[posmod(all.find(tab) + by, all.size())])


func _picked_row() -> ShopRow:
	var f := get_viewport().gui_get_focus_owner()
	return f as ShopRow if f and _list.is_ancestor_of(f) else null


## What E does to the picked row, "" when there is nothing to do.
func _verb() -> String:
	var r := _picked_row()
	return r.verb if r and not r.disabled else ""


func _press_picked() -> void:
	var r := _picked_row()
	if r and not r.disabled:
		r.pressed.emit()


## Left and right (LB and RB) turn the tabs; up and down walk the rows by themselves. Before the rows see the key.
func _input(e: InputEvent) -> void:
	if not is_open or not visible or not is_processing_unhandled_input() or not (e is InputEventKey and e.pressed):
		return
	match e.physical_keycode:
		KEY_LEFT, KEY_PAGEUP, KEY_A: _turn(-1)
		KEY_RIGHT, KEY_PAGEDOWN, KEY_D: _turn(1)
		KEY_E:
			if not e.echo:
				_press_picked()
		_: return
	get_viewport().set_input_as_handled()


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
	Sfx.play("ledger_sign" if Recipes.RECIPES.has(id) else "upgrade_fit")
	if Recipes.RECIPES.has(id):
		GameState.g["recipe"] = id
		var short := Pantry.missing(id).filter(func(k): return k != "fish")
		if not short.is_empty():
			get_tree().call_group("hud", "note", "You need %s for it. Walt sells that in town." % " and ".join(short))
	GameState.save_game()
	if inn and inn.get("dress"):
		inn.dress.refresh()
	bought.emit(id)
	if is_open:
		_build()
	return true


func _build() -> void:
	var at := _scroll.scroll_vertical
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	PixelUi.count(_coins, int(_coins.text) if _coins.text != "" else int(GameState.g.coins), int(GameState.g.coins))
	if tab == SUPPLIES:
		_add(Visitors.supply_row(self))   # a crate of pantry baskets, Hob brings it (port PR 14)
	elif tab == "Decor":
		_add(DecorScreen.shop_row(self))
	for u in UpgradesData.UPGRADES:
		if u.cat == tab:
			_add(_row(u))
	var rows := _list.get_children()
	if rows.is_empty():
		return
	# the cursor stays on what was picked here last, or goes to the next thing the keeper can buy
	var target: ShopRow = null
	for r: ShopRow in rows:
		if not r.disabled and (target == null or r.id == _picked.get(tab, "-")):
			target = r
	(target if target else rows[0]).call_deferred("grab_focus")
	_scroll.set_deferred("scroll_vertical", at)
	_page.queue_redraw()


func _row(u: Dictionary) -> ShopRow:
	var own := GameState.has_up(u.id)
	var locked := UpgradesData.locked(u)
	var cost := UpgradesData.cost(u)
	var r := ShopRow.new(u.id, icon_of(u.id), u.name, u.desc if own or not locked else "Needs %s first." % String(UpgradesData.find(u.need).name).to_lower(),
		"Owned" if own else "Locked" if locked else str(cost), own or locked or int(GameState.g.coins) < cost)
	r.owned = own
	if not own and not locked and cost != u.cost:
		r.was = u.cost
	r.pressed.connect(buy.bind(u.id))
	return r


func _add(r: ShopRow) -> void:
	if r == null:
		return
	_list.add_child(r)
	r.focus_entered.connect(func():
		_picked[tab] = r.id
		_keys[0].queue_redraw())


static func icon_of(id: String) -> String:
	return "up_" + id
