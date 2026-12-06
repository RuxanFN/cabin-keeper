class_name Cheats
extends CanvasLayer
## The cheat screen (1.0's #adminScreen): F9 opens it anywhere. Only the cheats whose systems exist so far work (coins,
## jump to night); the rest are listed greyed out and later PRs switch them on (set `ENABLED[...]`/add a handler).
## Installed once under the root by `Cheats.install()` (the splash does it), so it survives scene changes.

## id -> [label, enabled], in 1.0's #adminScreen order. A disabled one waits for its system (guests and porch visitors).
const LIST := [
	["max", "Max coins", true],
	["add", "+500 coins", true],
	["all", "Unlock every upgrade", true],
	["none", "Remove upgrades", true],
	["gifts", "Get every gift", true],
	["wood", "Fill firewood", true],
	["warm", "Warm everything", true],
	["soup", "Pot of food, ready", true],
	["guests", "Guests knock now", false],   # needs the guests' knock time
	["frost", "Frost the windows", true],
	["spawn", "Spawn a visitor", false],     # porch visitors and the logbook roster
	["morning", "Skip to morning", true],
	["night", "Jump to night", true],
]
const GIFTS := ["bell", "lantern", "mittens", "record", "rug", "starter"]

var _panel: Control
var _coins: Label
var _night: LineEdit
var _prev_ui := false


static func install(tree: SceneTree) -> void:
	if not tree.root.has_node("Cheats"):
		var c := Cheats.new()
		c.name = "Cheats"
		tree.root.add_child.call_deferred(c)


func _ready() -> void:
	layer = 90
	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.visible = false
	add_child(_panel)
	_panel.add_child(UiStyle.wash(Vector2(0.5, 0.48), Vector2(0.6, 0.85), Color(0.055, 0.035, 0.027, 0.86), Color(0.055, 0.035, 0.027, 0.66), Color(0.055, 0.035, 0.027, 0.42), 0.55))   # `.gm`
	var u := UiStyle.u()
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(cc)
	var col := VBoxContainer.new()   # `.gcol`
	col.custom_minimum_size.x = 600
	col.add_theme_constant_override("separation", 0)
	cc.add_child(col)
	col.add_child(UiStyle.gkick("Admin panel · F9 to close"))
	col.add_child(_gap(u * 1.1))
	col.add_child(UiStyle.gtitle("Cheats"))
	col.add_child(_gap(u * 2.2))
	_coins = UiStyle.label(UiStyle.UI_800, roundi(clampf(u * 1.02, 14, 18)), Color("#F3E3CC"), 0.0)   # `.gcol p`
	col.add_child(_coins)
	col.add_child(_gap(u * 1.1))
	var grid := GridContainer.new()   # `.gm .admin`: two max-content columns, gap 0 3u
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", roundi(u * 3))
	grid.add_theme_constant_override("v_separation", 0)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(grid)
	var rest := {}
	for item in LIST:
		if item[0] in ["spawn", "morning", "night"]:
			rest[item[0]] = item
		else:
			grid.add_child(_button(item))
	col.add_child(_gap(u))   # `.admin-row` margin-top 1u
	var vrow := _row("Visitor")
	var who := OptionButton.new()   # the browser's own select
	who.add_item("A regular traveler (random)")
	who.add_theme_font_size_override("font_size", 12)
	who.custom_minimum_size = Vector2(348, 0)
	vrow.add_child(who)
	vrow.add_child(_button(["spawn", "Spawn", false]))
	col.add_child(vrow)
	var mrow := HBoxContainer.new()   # "Skip to morning" sits in the left column
	mrow.alignment = BoxContainer.ALIGNMENT_BEGIN
	var mb := _button(rest["morning"])
	_morning_btn = mb
	mrow.add_child(mb)
	var spacer := Control.new()
	mrow.add_child(spacer)
	col.add_child(mrow)
	col.add_child(_gap(u))
	var nrow := _row("Night")
	_night = LineEdit.new()   # `.admin-row input`: 72 wide, Silkscreen 12, rgba(255,246,232,.08) with a .35 hairline
	_night.custom_minimum_size = Vector2(72, 0)
	_night.text = "1"
	_night.add_theme_font_override("font", UiStyle.font(UiStyle.PIXEL, 12))
	_night.add_theme_font_size_override("font_size", 12)
	_night.add_theme_color_override("font_color", UiStyle.CREAM)
	var ib := StyleBoxFlat.new()
	ib.bg_color = Color(1, 0.965, 0.91, 0.08)
	ib.set_border_width_all(2)
	ib.border_color = Color(1, 0.965, 0.91, 0.35)
	ib.set_corner_radius_all(6)
	ib.content_margin_left = 8
	ib.content_margin_right = 8
	ib.content_margin_top = 8
	ib.content_margin_bottom = 8
	for st in ["normal", "focus", "read_only"]:
		_night.add_theme_stylebox_override(st, ib)
	nrow.add_child(_night)
	nrow.add_child(_button(rest["night"]))
	col.add_child(nrow)
	col.add_child(_gap(u * 2.2))
	var back := MenuBtn.main("Back to the cabin")
	back.gm = true
	back.alignment = HORIZONTAL_ALIGNMENT_CENTER
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_close)
	col.add_child(back)
	_grid = grid
	_morning_spacer = spacer


var _grid: GridContainer
var _morning_spacer: Control
var _morning_btn: Control


func _gap(h: float) -> Control:
	var g := Control.new()
	g.custom_minimum_size = Vector2(0, h)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g


## `.admin-row`: Silkscreen 11 label in #E6D6C2, centred, gap 8.
func _row(label: String) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("separation", 8)
	var l := UiStyle.label(UiStyle.PIXEL, 11, Color("#E6D6C2"), 0.0)
	l.text = label.to_upper()
	r.add_child(l)
	return r


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F9:
		if _panel.visible:
			_close()
		else:
			_open()
		get_viewport().set_input_as_handled()


func _open() -> void:
	_prev_ui = GameState.ui_open
	GameState.ui_open = true
	_night.text = str(GameState.g.get("night", 1))
	_refresh()
	_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await get_tree().process_frame   # "Skip to morning" takes the left column's width, so it lines up with the grid
	var cells := _grid.get_children()
	if cells.size() >= 2 and _morning_spacer:
		_morning_spacer.custom_minimum_size.x = cells[1].size.x + UiStyle.u() * 3
		_morning_btn.custom_minimum_size.x = cells[0].size.x


func _close() -> void:
	_panel.visible = false
	GameState.ui_open = _prev_ui
	if not _prev_ui and get_tree().get_first_node_in_group("player") != null:   # back in the game: take the mouse again (1.0 lock()); on the title there is no player
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _refresh() -> void:
	_coins.text = "For testing. Saves like normal. Coins: %d" % int(GameState.g.get("coins", 0))


func _press(id: String) -> void:
	var g: Dictionary = GameState.g
	var n: Dictionary = GameState.n
	match id:
		"max":
			g.coins = 999999
		"add":
			g.coins = int(g.coins) + 500
		"all":
			for u in UpgradesData.UPGRADES:
				g.up[u.id] = 1
		"none":
			g.up = {}
		"gifts":
			for k in GIFTS:
				g.gifts[k] = true
		"wood":
			n.wood = Chopping.wood_cap()
		"warm":
			n.fire = 100.0
			n.cabin = 90.0
			n.body = 100.0
		"soup":
			n.potDish = g.recipe
			n.potCount = 3
			n.pot = "ready"
			n.cook = 1.0
			n.bowls = 4 if GameState.has_up("bigpot") else 2
		"frost":
			var d := _dress(get_tree().current_scene)
			if d:
				d.set_frost(1.0)
		"morning":
			GameState.save_game()
			_close()
			get_tree().call_group("night_flow", "end_night", true)
			return
		"night":
			g.night = clampi(int(_night.text), 1, 99)
			g.tutDone = true
			GameState.n = GameState.fresh_night()
			GameState.save_game()
			_close()
			get_tree().change_scene_to_file("res://scenes/mountain_inn.tscn")
			return
	GameState.save_game()
	_refresh()


## The inn's InnDress, wherever the scene keeps it (a node with a `dress` field).
func _dress(n: Node) -> InnDress:
	if n == null:
		return null
	var d = n.get("dress")
	if d is InnDress:
		return d
	for c in n.get_children():
		var r := _dress(c)
		if r:
			return r
	return null


func _button(item: Array) -> Button:
	var b := MenuBtn.quiet(item[1])
	b.disabled = not item[2]
	b.gm = true
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(_press.bind(item[0]))
	return b
