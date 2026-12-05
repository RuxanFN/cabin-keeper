extends CanvasLayer
## The on-screen text, in the 1.0 look: cream pixel font with a soft dark glow, floating over the scene (no boxes).
## Shows the E prompt, the clock, the coin purse, what is in your hands (hotbar), short notes, the shop panel and the
## pause menu. The look (cream pixel font, soft dark glow, no boxes) is `ui/theme.tres`.

var _prompt: Label
var _note: Label
var _note_t := 0.0
var _parts: Control   ## everything H hides: 1.0 `body.hud-off .hud > :not(.cross):not(.prompt)`
var _keys: HudKeys
var ui_off := false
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
	_parts = Control.new()
	_parts.set_anchors_preset(Control.PRESET_FULL_RECT)
	_parts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_parts)
	_parts.add_child(HudTop.new())   # night, weather, coins, survival warnings (`.hud .clock`)
	_parts.add_child(HudBars.new())   # Fire / Cabin / You (`.hud .meters`)
	var hotbar := HudHotbar.new()   # what is in your hands (`.hands`)
	_parts.add_child(hotbar)
	_keys = HudKeys.new()
	root.add_child(_keys)
	var args := OS.get_cmdline_user_args()
	if "--hud-shots" in args:   # dev helper: normal, low and hidden
		var shots: Node = load("res://tools/hud_shots.gd").new()
		shots.dir = args[args.find("--hud-shots") + 1]
		add_child(shots)
	_prompt = _label(root, Control.PRESET_CENTER, Vector2(0, 24), HORIZONTAL_ALIGNMENT_CENTER)   # `.prompt`: just under the crosshair, clear of the tutorial card
	_prompt.add_theme_font_override("font", UiStyle.font(UiStyle.UI_800, 14))
	_prompt.add_theme_font_size_override("font_size", 14)
	UiStyle.glow(_prompt)
	_note = _label(root, Control.PRESET_CENTER_TOP, Vector2(0, 60), HORIZONTAL_ALIGNMENT_CENTER)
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
	if get_tree().has_group("notebook"):   # port PR 18: the little messages are written into the notebook's Notes pages
		get_tree().call_group("notebook", "add_note", text)
		return
	_note.text = text
	_note_t = 4.0


func _process(dt: float) -> void:
	_note_t -= dt
	_prompt.visible = not GameState.ui_open   # the E prompt does not show through a menu's wash
	if _note_t <= 0.0:
		_note.text = ""
	_parts.modulate.a = move_toward(_parts.modulate.a, 0.0 if ui_off else 1.0, dt / 0.35)   # `.hud` fades over .35s


## H (1.0 `toggleHud`): hide or show the whole HUD but the prompt and the key buttons.
func toggle_ui(force = null) -> void:
	ui_off = (not ui_off) if force == null else bool(force)
	_keys.set_hidden_ui(ui_off)


func open_shop(title: String, items: Array) -> void:
	_items = items
	GameState.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_shop(title, "")


func _build_shop(title: String, note: String) -> void:
	for c in _shop.get_children():
		_shop.remove_child(c)   # out now, so get_child(1) below is the new first item, not a button about to go
		c.queue_free()
	var head := UiStyle.label(UiStyle.PIXEL, 34, UiStyle.CREAM, 0.06)   # `.gtitle`
	head.text = title.to_upper()
	_shop.add_child(head)
	for it in _items:
		var b := MenuBtn.quiet("", 15)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		var owned := int(GameState.g.up.get(it.id, 0))
		b.text = "%s   %d coins%s" % [it.name, it.price, ("   (have %d)" % owned) if owned else ""]
		b.pressed.connect(_buy.bind(title, it))
		_shop.add_child(b)
	var bye := MenuBtn.main("Leave")
	bye.alignment = HORIZONTAL_ALIGNMENT_CENTER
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
	_build_shop(title, "Bought: %s" % it.name)


func close_shop() -> void:
	_shop.visible = false
	GameState.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_H and not GameState.ui_open:
		toggle_ui()
		return
	if _shop.visible and e.is_action_pressed("ui_cancel"):
		close_shop()
		get_viewport().set_input_as_handled()
