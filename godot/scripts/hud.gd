extends CanvasLayer
## The on-screen text, in the 1.0 look: cream pixel font with a soft dark glow, floating over the scene (no boxes).
## Shows the E prompt, the coin purse and the shop panel.

const CREAM := Color("#FFF6E8")
const AMBER := Color("#F2C14E")
const INK := Color(0.18, 0.12, 0.1, 0.95)

var _prompt: Label
var _coins: Label
var _shop: VBoxContainer
var _items: Array = []


func _ready() -> void:
	add_to_group("hud")
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme()
	add_child(root)
	_coins = _label(root, Control.PRESET_TOP_RIGHT, Vector2(-24, 20), HORIZONTAL_ALIGNMENT_RIGHT)
	_label(root, Control.PRESET_TOP_LEFT, Vector2(24, 20), HORIZONTAL_ALIGNMENT_LEFT).text = \
		"Click to look around   WASD walk   E use   Esc frees the mouse"
	_prompt = _label(root, Control.PRESET_CENTER_BOTTOM, Vector2(0, -90), HORIZONTAL_ALIGNMENT_CENTER)
	_shop = VBoxContainer.new()
	_shop.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_shop.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_shop.grow_vertical = Control.GROW_DIRECTION_BOTH
	_shop.alignment = BoxContainer.ALIGNMENT_CENTER
	_shop.add_theme_constant_override("separation", 14)
	_shop.visible = false
	root.add_child(_shop)
	_refresh_coins()


func _theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 16
	for type in ["Label", "Button"]:
		t.set_color("font_color", type, CREAM)
		t.set_color("font_outline_color", type, INK)
		t.set_constant("outline_size", type, 6)
	t.set_color("font_shadow_color", "Label", Color(0.08, 0.04, 0.02, 0.65))
	t.set_constant("shadow_offset_y", "Label", 2)
	for state in ["hover", "focus", "pressed", "hover_pressed"]:
		t.set_color("font_%s_color" % state, "Button", AMBER)
	for box in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		t.set_stylebox(box, "Button", StyleBoxEmpty.new())
	return t


func _label(parent: Control, preset: int, offset: Vector2, align: int) -> Label:
	var l := Label.new()
	parent.add_child(l)
	l.set_anchors_and_offsets_preset(preset)
	l.position += offset
	l.horizontal_alignment = align
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH if align == HORIZONTAL_ALIGNMENT_CENTER else \
		(Control.GROW_DIRECTION_BEGIN if align == HORIZONTAL_ALIGNMENT_RIGHT else Control.GROW_DIRECTION_END)
	return l


func show_prompt(text: String) -> void:
	_prompt.text = text


func open_shop(title: String, items: Array) -> void:
	_items = items
	GameState.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_shop(title, "")


func _build_shop(title: String, note: String) -> void:
	for c in _shop.get_children():
		_shop.remove_child(c)   # out now, so get_child(1) below is the new first item, not a button about to go
		c.queue_free()
	var head := Label.new()
	head.text = title
	head.add_theme_font_size_override("font_size", 32)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shop.add_child(head)
	for it in _items:
		var b := Button.new()
		var owned := int(GameState.g.up.get(it.id, 0))
		b.text = "%s   %d coins%s" % [it.name, it.price, ("   (have %d)" % owned) if owned else ""]
		b.pressed.connect(_buy.bind(title, it))
		_shop.add_child(b)
	var bye := Button.new()
	bye.text = "Leave"
	bye.pressed.connect(close_shop)
	_shop.add_child(bye)
	if note != "":
		var n := Label.new()
		n.text = note
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_shop.add_child(n)
	_shop.visible = true
	_shop.get_child(1).call_deferred("grab_focus")


func _buy(title: String, it: Dictionary) -> void:
	if GameState.g.coins < it.price:
		_build_shop(title, "Not enough coins")
		return
	GameState.g.coins -= it.price
	GameState.g.up[it.id] = int(GameState.g.up.get(it.id, 0)) + 1   # 1.0 keeps upgrades as `up[id] = 1`; a count still reads as owned
	GameState.save_game()
	_refresh_coins()
	_build_shop(title, "Bought: %s" % it.name)


func close_shop() -> void:
	_shop.visible = false
	GameState.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(e: InputEvent) -> void:
	if _shop.visible and e.is_action_pressed("ui_cancel"):
		close_shop()
		get_viewport().set_input_as_handled()


func _refresh_coins() -> void:
	_coins.text = "%d coins" % GameState.g.coins
