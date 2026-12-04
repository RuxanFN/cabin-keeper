class_name Cheats
extends CanvasLayer
## The cheat screen (1.0's #adminScreen): F9 opens it anywhere. Only the cheats whose systems exist so far work (coins,
## jump to night); the rest are listed greyed out and later PRs switch them on (set `ENABLED[...]`/add a handler).
## Installed once under the root by `Cheats.install()` (the splash does it), so it survives scene changes.

## id -> [label, enabled]. Later PRs: wire a handler in `_press` and flip the flag.
const LIST := [
	["max", "Max coins", true],
	["add", "+500 coins", true],
	["frost", "Frost the windows", false],   # PR 2 (windows with frost)
	["spawn", "Spawn a visitor", false],     # PR 5 (guests) and PR 18 (porch visitors)
	["night", "Jump to night", true],
]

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
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.05, 0.09, 0.78)
	_panel.add_child(dim)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.add_theme_constant_override("separation", 10)
	_panel.add_child(col)
	col.add_child(_label("Admin panel · F9 to close", Color("#F2C14E"), 12))
	col.add_child(_label("Cheats", Color("#FFF6E8"), 28))
	_coins = _label("", Color("#FFF6E8"), 14)
	col.add_child(_coins)
	for item in LIST:
		if item[0] == "night":
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			row.add_child(_label("Night", Color("#FFF6E8"), 14))
			_night = SpinBox.new()
			_night.min_value = 1
			_night.max_value = 99
			_night.value = 1
			row.add_child(_night)
			row.add_child(_button(item))
			col.add_child(row)
		else:
			col.add_child(_button(item))
	var back := Button.new()
	back.text = "Back"
	back.flat = true
	back.pressed.connect(_close)
	col.add_child(back)
	_panel.theme = _theme()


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
	match id:
		"max":
			GameState.g.coins = 999999
		"add":
			GameState.g.coins = int(GameState.g.coins) + 500
		"night":
			GameState.g.night = clampi(int(_night.value), 1, 99)
			GameState.g.tutDone = true
			GameState.n = GameState.fresh_night()
			GameState.save_game()
			_close()
			get_tree().change_scene_to_file("res://scenes/mountain_inn.tscn")
			return
	GameState.save_game()
	_refresh()


func _button(item: Array) -> Button:
	var b := Button.new()
	b.text = item[1]
	b.disabled = not item[2]
	b.flat = true
	b.pressed.connect(_press.bind(item[0]))
	return b


func _label(text: String, color: Color, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 16
	for type in ["Label", "Button"]:
		t.set_color("font_color", type, Color("#FFF6E8"))
		t.set_color("font_outline_color", type, Color(0.18, 0.12, 0.1, 0.95))
		t.set_constant("outline_size", type, 6)
	for state in ["hover", "focus", "pressed", "hover_pressed"]:
		t.set_color("font_%s_color" % state, "Button", Color("#F2C14E"))
	t.set_color("font_disabled_color", "Button", Color(1, 0.96, 0.9, 0.35))
	for box in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		t.set_stylebox(box, "Button", StyleBoxEmpty.new())
	return t
