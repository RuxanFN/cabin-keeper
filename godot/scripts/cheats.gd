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
var _night: SpinBox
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
	var dim := ColorRect.new()   # `.gm` wash
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.055, 0.035, 0.028, 0.86)
	_panel.add_child(dim)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.custom_minimum_size.x = 420
	col.add_theme_constant_override("separation", 2)
	_panel.add_child(col)
	var kick := UiStyle.label(UiStyle.PIXEL, 12, Color("#FFC98A"), 0.2)   # `.gkick`
	kick.text = "ADMIN PANEL · F9 TO CLOSE"
	col.add_child(kick)
	var title := UiStyle.label(UiStyle.PIXEL, 34, UiStyle.CREAM, 0.06)   # `.gtitle`
	title.text = "CHEATS"
	col.add_child(title)
	_coins = UiStyle.label(UiStyle.UI_700, 15, UiStyle.CREAM_2)
	col.add_child(_coins)
	for item in LIST:
		if item[0] == "night":
			var row := HBoxContainer.new()   # `.admin-row`
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			var l := UiStyle.label(UiStyle.PIXEL, 12, Color("#E9DAC6"), 0.1)
			l.text = "NIGHT"
			row.add_child(l)
			_night = SpinBox.new()
			_night.min_value = 1
			_night.max_value = 99
			_night.value = 1
			row.add_child(_night)
			row.add_child(_button(item))
			col.add_child(row)
		else:
			col.add_child(_button(item))
	var back := MenuBtn.main("Back to the cabin")
	back.pressed.connect(_close)
	col.add_child(back)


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
	_night.value = GameState.g.get("night", 1)
	_refresh()
	_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close() -> void:
	_panel.visible = false
	GameState.ui_open = _prev_ui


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
			g.night = clampi(int(_night.value), 1, 99)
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
	var b := MenuBtn.quiet(item[1], 17)
	b.disabled = not item[2]
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(_press.bind(item[0]))
	return b
