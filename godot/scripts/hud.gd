extends CanvasLayer
## The on-screen text, in the 1.0 look: cream pixel font with a soft dark glow, floating over the scene (no boxes).
## Shows the E prompt, the clock, the coin purse, what is in your hands (hotbar), short notes, the shop panel and the
## pause menu. The look (cream pixel font, soft dark glow, no boxes) is `ui/theme.tres`.

var _prompt: HBoxContainer
var _prompt_text := ""
var _note: Label
var _note_t := 0.0
var _parts: Control   ## everything H hides: 1.0 `body.hud-off .hud > :not(.cross):not(.prompt)`
var _keys: HudKeys
var _car_keys: HudKeys   ## the car's keys, shown instead of everything else while driving in first person
var ui_off := false
var drive_fp := false   ## driving in first person: no HUD but the car's key buttons, and a prompt the keeper must act on
var drive_chase := false   ## driving in the chase view: the car's HUD (fuel, speed, its keys) instead of the keeper's
var _car_bars: HudBars
var _chase_keys: HudKeys
var _foot: Array[Control] = []   ## the keeper's own parts the car HUD replaces: meters, hands, guest card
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
	_foot = [HudBars.new(), HudGuestCard.new(), HudHotbar.new()]   # Fire / Cabin / You (`.hud .meters`), the looked-at guest's wishes (`#gcard`), what is in your hands (`.hands`)
	for c in _foot:
		_parts.add_child(c)
	_car_bars = HudBars.new(true)   # in the car's chase view: fuel and speed where the meters were
	_car_bars.modulate.a = 0.0
	_parts.add_child(_car_bars)
	_keys = HudKeys.new()
	root.add_child(_keys)
	_car_keys = HudKeys.new(HudKeys.CAR)
	_car_keys.visible = false
	root.add_child(_car_keys)
	_chase_keys = HudKeys.new(HudKeys.CAR_CHASE)
	_chase_keys.visible = false
	root.add_child(_chase_keys)
	var args := OS.get_cmdline_user_args()
	if "--hud-shots" in args:   # dev helper: normal, low and hidden
		var shots: Node = load("res://tools/hud_shots.gd").new()
		shots.dir = args[args.find("--hud-shots") + 1]
		add_child(shots)
	_prompt = HBoxContainer.new()   # `.hud .prompt`: just under the crosshair (24px; 20 with the mouse icon), centred
	_prompt.anchor_left = 0.5
	_prompt.anchor_right = 0.5
	_prompt.anchor_top = 0.5
	_prompt.anchor_bottom = 0.5
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_prompt)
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


## 1.0 `#prompt`: something you can use shows a little mouse with the left button lit, the action in pixel caps and a small line
## under it; something you cannot use yet is one dim line saying why. Usables hand over "E: verb (detail)" or a plain reason.
func show_prompt(text: String) -> void:
	var bar := get_tree().get_first_node_in_group("shovel_bar") as ShovelBar
	if text == "" and bar and bar.want and not GameState.ui_open:
		text = "E: Hold"   # 1.0: shovelling shows HOLD with the clearing bar when nothing usable is under the crosshair
	if text == _prompt_text:
		return
	_prompt_text = text
	if bar and _prompt.is_ancestor_of(bar):   # the bar goes home before the prompt is torn down
		bar.reparent(bar.get_meta("home"), false)
	for c in _prompt.get_children():
		_prompt.remove_child(c)
		c.queue_free()
	if text == "":
		return
	if not text.begins_with("E: "):   # `.prompt.dim`: Nunito 800 13.5, #E6D6C2
		_prompt.offset_top = 24
		var l := UiStyle.label(UiStyle.UI_800, 14, UiStyle.CREAM_DIM, 0.0, HORIZONTAL_ALIGNMENT_LEFT)
		l.text = text
		_prompt.add_child(l)
		return
	var verb := text.substr(3)
	var sub := ""
	var i := verb.find("  (")
	if i < 0:
		i = verb.find(" (")
	if i >= 0 and verb.ends_with(")"):
		sub = verb.substr(i).strip_edges().trim_prefix("(").trim_suffix(")")
		verb = verb.substr(0, i)
	_prompt.offset_top = 20
	_prompt.add_theme_constant_override("separation", 9)
	var ic := TextureRect.new()
	ic.texture = load("res://assets/ui/mouse.svg")
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.custom_minimum_size = Vector2(18, 25)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_prompt.add_child(ic)
	var act := VBoxContainer.new()
	act.add_theme_constant_override("separation", 2)
	act.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var b := UiStyle.label(UiStyle.PIXEL, 12, UiStyle.CREAM, 0.06, HORIZONTAL_ALIGNMENT_LEFT)
	b.text = verb.to_upper()
	act.add_child(b)
	if sub != "":
		var sm := UiStyle.label(UiStyle.UI_700, 12, UiStyle.CREAM_2, 0.0, HORIZONTAL_ALIGNMENT_LEFT)
		sm.text = sub
		sm.modulate.a = 0.85
		act.add_child(sm)
	if text == "E: Hold" and bar:   # `.sprog`, margin-top 3 under the HOLD line
		var gap := Control.new()
		gap.custom_minimum_size.y = 1
		act.add_child(gap)
		bar.reparent(act, false)
	_prompt.add_child(act)


## 1.0 coinFly's picture: "+n" and a coin at 46% down the screen, popping up and floating away (`.coinfly`: Silkscreen 18
## in 2.0 gold with the house glow; 1.1s: in at .6 scale, 1.15 and up 14px at 20%, gone 70px up).
## Only the picture: the caller pays the coins.
func coin_fly(n: int) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 5)
	var l := Label.new()
	l.text = "+%d" % n
	l.add_theme_font_override("font", UiStyle.font(UiStyle.PIXEL, 18))
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", UiStyle.GOLD)
	UiStyle.glow(l)
	row.add_child(l)
	var ic := TextureRect.new()
	ic.texture = load("res://assets/px/coin.png")
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.custom_minimum_size = Vector2(20, 20)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)
	_parts.get_parent().add_child(row)
	row.reset_size()
	var vp := row.get_viewport_rect().size
	var base := Vector2((vp.x - row.size.x) / 2.0, vp.y * 0.46)
	row.pivot_offset = row.size / 2.0
	row.position = base
	row.scale = Vector2.ONE * 0.6
	row.modulate.a = 0.0
	var tw := row.create_tween()
	tw.set_parallel(true)
	tw.tween_property(row, "modulate:a", 1.0, 0.22).set_ease(Tween.EASE_OUT)
	tw.tween_property(row, "scale", Vector2.ONE * 1.15, 0.22).set_ease(Tween.EASE_OUT)
	tw.tween_property(row, "position:y", base.y - 14.0, 0.22).set_ease(Tween.EASE_OUT)
	tw.chain().set_parallel(true)
	tw.tween_property(row, "modulate:a", 0.0, 0.88).set_ease(Tween.EASE_OUT)
	tw.tween_property(row, "scale", Vector2.ONE, 0.88).set_ease(Tween.EASE_OUT)
	tw.tween_property(row, "position:y", base.y - 70.0, 0.88).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(row.queue_free)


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
	_parts.modulate.a = move_toward(_parts.modulate.a, 0.0 if ui_off or drive_fp else 1.0, dt / 0.35)   # `.hud` fades over .35s
	var k := dt / 0.35
	for c in _foot:
		c.modulate.a = move_toward(c.modulate.a, 0.0 if drive_chase else 1.0, k)
	_car_bars.modulate.a = move_toward(_car_bars.modulate.a, 1.0 if drive_chase else 0.0, k)
	_keys.visible = not (drive_fp or drive_chase)
	_car_keys.visible = drive_fp and not GameState.ui_open
	_chase_keys.visible = drive_chase and not drive_fp and not GameState.ui_open


## Called every frame while driving (drive_car.gd), and with `false, false` on the way out.
func set_drive_ui(fp: bool, chase := false) -> void:
	drive_fp = fp
	drive_chase = chase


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
		var tix: bool = it.has("tickets")   # the arcade's prizes: paid in tickets, kept in g.prizes
		var owned := int((GameState.g.get("prizes", {}) as Dictionary).get(it.id, 0) if tix else GameState.g.up.get(it.id, 0))
		b.text = "%s   %d %s%s" % [it.name, it.tickets if tix else it.price, "tickets" if tix else "coins", ("   (have %d)" % owned) if owned else ""]
		if not tix and it.price == 0 and it.has("does"):   # a door to another panel, not a sale
			b.text = it.name
		b.pressed.connect(_buy.bind(title, it))
		_shop.add_child(b)
	var bye := MenuBtn.main("Leave")
	bye.alignment = HORIZONTAL_ALIGNMENT_CENTER
	bye.pressed.connect(close_shop)
	_shop.add_child(bye)
	if note == "" and _items.any(func(i): return i.has("tickets")):
		note = "You have %d tickets" % int(GameState.g.get("tickets", 0))
	if note != "":
		var n := UiStyle.label(UiStyle.PIXEL, 13, UiStyle.CREAM_2)
		n.text = note
		_shop.add_child(n)
	_shop.visible = true
	_shop.get_child(1).call_deferred("grab_focus")


func _buy(title: String, it: Dictionary) -> void:
	if it.has("tickets"):   # the arcade's prize counter (arcade.gd)
		var have := int(GameState.g.get("tickets", 0))
		if have < int(it.tickets):
			_build_shop(title, "Not enough tickets (you have %d)" % have)
			return
		GameState.g.tickets = have - int(it.tickets)
		var pz: Dictionary = GameState.g.get("prizes", {})
		pz[it.id] = int(pz.get(it.id, 0)) + 1
		GameState.g.prizes = pz
		GameState.save_game()
		Sfx.play("gift")
		_build_shop(title, "Won: %s. %d tickets left" % [it.name, GameState.g.tickets])
		return
	if GameState.g.coins < it.price:
		_build_shop(title, "Not enough coins")
		return
	var g := GameState.g
	if it.has("gift") and g.gifts.get(it.gift, false):
		_build_shop(title, "You have that already")
		return
	g.coins -= it.price
	if it.has("does"):   # the mechanic's work (garage.gd)
		close_shop()
		it.does.call()
		return
	if it.has("drink"):   # the diner's and the coffee shop's cups: drunk on the spot, and the keeper says so in the dialog box
		GameState.save_game()
		close_shop()
		Sfx.play("pickup")
		var mgr := get_tree().get_first_node_in_group("guests_mgr") as Guests
		var line: String = it.get("line", "This is a damn fine cup of coffee.")
		if mgr == null or mgr.convo == null or not mgr.convo.start_voice("You", "", [{"you": line}]):
			if mgr:
				mgr.toast(line)
		return
	if it.has("stock"):   # the grocery: pantry baskets
		g.stock = int(g.get("stock", 0)) + int(it.stock)
	elif it.has("gift"):   # the record shop: records for Teodor's player (InnUse.has_record)
		g.gifts[it.gift] = true
	else:
		g.up[it.id] = int(g.up.get(it.id, 0)) + 1   # 1.0 keeps upgrades as `up[id] = 1`; a count still reads as owned
	GameState.save_game()
	_build_shop(title, "Bought: %s" % it.name)


func close_shop() -> void:
	_shop.visible = false
	GameState.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_H and not GameState.ui_open 			and not get_tree().get_nodes_in_group("player_car").any(func(c): return c.driving):   # in the car, H is the horn
		toggle_ui()
		return
	if _shop.visible and e.is_action_pressed("ui_cancel"):
		close_shop()
		get_viewport().set_input_as_handled()
