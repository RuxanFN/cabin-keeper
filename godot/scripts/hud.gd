extends CanvasLayer
## The on-screen text, in the 1.0 look: cream pixel font with a soft dark glow, floating over the scene (no boxes).
## Shows the E prompt, the clock, the coin purse, what is in your hands (hotbar), short notes, the shop panel and the
## pause menu. The look (cream pixel font, soft dark glow, no boxes) is `ui/theme.tres`.

const AMBER := Color("#F2C14E")

var _prompt: Label
var _coins: Label
var _clock: Label
var _note: Label
var _note_t := 0.0
var _hotbar: HBoxContainer
var _hotbar_key := ""
var pause_menu: PauseMenu
var _shop: VBoxContainer
var _items: Array = []


func _ready() -> void:
	add_to_group("hud")
	layer = 2   # over the hands (layer 1)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = load("res://ui/theme.tres")
	add_child(root)
	_coins = _label(root, Control.PRESET_TOP_RIGHT, Vector2(-24, 20), HORIZONTAL_ALIGNMENT_RIGHT)
	_label(root, Control.PRESET_TOP_LEFT, Vector2(24, 20), HORIZONTAL_ALIGNMENT_LEFT).text = \
		"Click to look   WASD walk   Shift run   C crouch   E use   X hands   Esc menu"
	_prompt = _label(root, Control.PRESET_CENTER_BOTTOM, Vector2(0, -90), HORIZONTAL_ALIGNMENT_CENTER)
	_clock = _label(root, Control.PRESET_TOP_RIGHT, Vector2(-24, 48), HORIZONTAL_ALIGNMENT_RIGHT)
	_note = _label(root, Control.PRESET_CENTER_TOP, Vector2(0, 60), HORIZONTAL_ALIGNMENT_CENTER)
	_hotbar = HBoxContainer.new()
	_hotbar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_hotbar.position += Vector2(24, -50)
	_hotbar.add_theme_constant_override("separation", 22)
	_hotbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hotbar)
	pause_menu = PauseMenu.new()
	pause_menu.theme = root.theme
	root.add_child(pause_menu)
	_shop = VBoxContainer.new()
	_shop.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_shop.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_shop.grow_vertical = Control.GROW_DIRECTION_BOTH
	_shop.alignment = BoxContainer.ALIGNMENT_CENTER
	_shop.add_theme_constant_override("separation", 14)
	_shop.visible = false
	root.add_child(_shop)
	_refresh_coins()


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


## A short line at the top (1.0's toast, until the notebook takes them).
func note(text: String) -> void:
	_note.text = text
	_note_t = 4.0


func _process(dt: float) -> void:
	_note_t -= dt
	if _note_t <= 0.0:
		_note.text = ""
	_clock.text = _clock_text()
	_refresh_hotbar()


## 1.0 skyHour(): the afternoon's hour until dusk (20), then 8 PM to 6 AM over the night.
func _clock_text() -> String:
	var n: Dictionary = GameState.n
	var day := float(n.get("day", 20.0))
	var h := day if day < 20.0 else 20.0 + float(n.get("time", 0.0)) / GameState.NIGHT_LEN * 10.0
	var h24 := int(floor(h)) % 24
	return "%d:%02d %s" % [(h24 + 11) % 12 + 1, int((h - floor(h)) * 60.0), "AM" if h24 < 12 else "PM"]


## The slots you carry, the held one lit: "1 Axe   2 Shovel".
func _refresh_hotbar() -> void:
	var player := get_tree().get_first_node_in_group("player")
	var hands: Hands = player.hands if player and "hands" in player else null
	if hands == null:
		return
	var items: Array = hands.inv_items()
	var key: String = ",".join(items) + "|" + hands.held_key
	if key == _hotbar_key:
		return
	_hotbar_key = key
	for c in _hotbar.get_children():
		c.queue_free()
	for i in items.size():
		var l := Label.new()
		l.text = "%d %s" % [i + 1, Hands.NAMES.get(items[i], items[i])]
		if items[i] == hands.held_key:
			l.add_theme_color_override("font_color", AMBER)
		_hotbar.add_child(l)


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
