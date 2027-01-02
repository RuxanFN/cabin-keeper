extends CanvasLayer
## The HUD: pixel lettering and pictures floating over the scene, no boxes (ui/pixel_hud.gd).
## Shows the E prompt, the clock, the coin purse, what is in your hands (hotbar), short notes, the shop panel and the
## pause menu.

var _prompt: HBoxContainer
var _prompt_text := ""
var _note: PixelHud.Words
var _note_t := 0.0
var _saved: PixelHud.Words   ## "Saved", a moment after each autosave
var _board: Control   ## all of the HUD, at the size the settings say (PixelHud.fill); the menus are beside it
var _dusk: Array[ColorRect] = []
var _parts: Control   ## everything H hides: 1.0 `body.hud-off .hud > :not(.cross):not(.prompt)`
var ui_off := false
var drive_fp := false   ## driving in first person: no HUD but a prompt the keeper must act on
var drive_chase := false   ## driving in the chase view: the car's HUD (fuel, speed) instead of the keeper's
var sledding := false      ## on the sled run: its own HUD instead (hud_sled.gd)
var _car_dials: HudDials
var _minimap: HudMinimap   ## so does this
var _car_keys: HudCarKeys   ## beside `_parts`: it shows in first person too
var _foot: Array[Control] = []   ## the keeper's own parts the car HUD replaces: meters, hands, guest card
var pause_menu: PauseMenu
var _shop: Control          ## a town shop's counter: a paper panel over the wash
var _shop_page: CenterContainer
var _shop_title := ""
var _shop_had := 0          ## the purse as last shown, to roll from
var _items: Array = []


func _ready() -> void:
	add_to_group("hud")
	layer = 2   # over the hands (layer 1)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = load("res://ui/theme.tres")
	add_child(root)
	for foot in [false, true]:   # a little dusk behind the corners when the scene is bright
		var dusk := ColorRect.new()
		dusk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dusk.anchor_right = 1.0
		dusk.anchor_top = 0.74 if foot else 0.0
		dusk.anchor_bottom = 1.0 if foot else 0.26
		dusk.material = ShaderMaterial.new()
		dusk.material.shader = preload("res://shaders/hud_dusk.gdshader")
		dusk.material.set_shader_parameter("foot", foot)
		root.add_child(dusk)
		_dusk.append(dusk)
	_board = Control.new()
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.theme = root.theme   # the group between them hands no theme down
	PixelHud.rimmed(root).add_child(_board)
	_parts = Control.new()
	_parts.set_anchors_preset(Control.PRESET_FULL_RECT)
	_parts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(_parts)
	_parts.add_child(HudTop.new())   # time, night, weather (`.hud .clock`)
	_parts.add_child(HudPurse.new())   # coins, guests
	_parts.add_child(HudShopping.new())   # in the grocery: what the pantry is short of
	_foot = [HudBars.new(), HudGuestCard.new(), HudHotbar.new()]   # Fire / Cabin (`.hud .meters`), the looked-at guest's wishes (`#gcard`), what is in your hands (`.hands`)
	for c in _foot:
		_parts.add_child(c)
	_car_dials = HudDials.new()   # in the car's chase view: speedometer and fuel gauge where the meters were
	_car_dials.modulate.a = 0.0
	_parts.add_child(_car_dials)
	var args := OS.get_cmdline_user_args()
	if "--hud-shots" in args:   # dev helper: normal, low and hidden
		var shots: Node = load("res://tools/hud_shots.gd").new()
		shots.dir = args[args.find("--hud-shots") + 1]
		add_child(shots)
	_car_keys = HudCarKeys.new()
	_board.add_child(_car_keys)
	_minimap = HudMinimap.new()
	_minimap.add_to_group("hud_minimap")
	_board.add_child(_minimap)
	_prompt = HBoxContainer.new()   # just under the crosshair, centred (placed in _process)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(_prompt)
	_note = PixelHud.text("")
	_board.add_child(_note)
	_saved = PixelHud.text("Saved")
	_saved.modulate.a = 0.0
	_parts.add_child(_saved)
	pause_menu = PauseMenu.new()
	pause_menu.theme = root.theme
	root.add_child(pause_menu)
	get_parent().add_child.call_deferred(PhotoMode.new())   # P: beside the HUD, which it hides
	pause_menu.visibility_changed.connect(_cover)   # the tree is paused under it: _process will not run
	_shop = Control.new()
	_shop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shop.theme = PixelUi.theme()
	_shop.visible = false
	root.add_child(_shop)
	_shop.add_child(UiStyle.veil())
	_shop_page = PixelUi.on_grid(CenterContainer.new())
	_shop_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shop_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shop.add_child(_shop_page)


## The HUD steps aside for a menu. It stays for a conversation, the notebook and the map: the night goes on behind them.
func _cover() -> void:
	var menu: bool = pause_menu.visible or GameState.ui_open and not GameState.n.get("convoOn", false) and not GameState.n.get("nbOpen", false)
	_parts.visible = not menu
	for d in _dusk:
		d.visible = _parts.visible and _parts.modulate.a > 0.0
		d.modulate.a = _parts.modulate.a


## 1.0 `#prompt`: something you can use shows its key and the action, with a small line
## under it; something you cannot use yet is one dim line saying why. Usables hand over "E: verb (detail)" or a plain reason.
## "Hold E: verb" is a job you hold the button for. `click`: the left button does it too (not in the driver's seat). The cap is `Usable.cap`'s.
func show_prompt(text: String, click := true) -> void:
	var bar := get_tree().get_first_node_in_group("shovel_bar") as ShovelBar
	if text == "" and bar and bar.want and not GameState.ui_open:
		text = "Hold E: dig"   # 1.0: shovelling shows HOLD with the clearing bar when nothing usable is under the crosshair
	if text.begins_with("Hold ") and Engine.get_process_frames() - CozyPad.drawn <= 2:
		text = ""   # the pad beside it says the same
	var key := "%s|%s|%s|%s" % [text, PixelHud.sizes(), click, Keys.pad] if text != "" else ""
	if key == _prompt_text:
		return
	_prompt_text = key
	if bar and _prompt.is_ancestor_of(bar):   # the bar goes home before the prompt is torn down
		bar.reparent(bar.get_meta("home"), false)
	for c in _prompt.get_children():
		_prompt.remove_child(c)
		c.queue_free()
	if text == "":
		return
	var p := PixelUi.px()
	_prompt.add_theme_constant_override("separation", 4 * p)
	var say := text.trim_prefix("Hold ")
	if say.substr(1, 2) != ": ":
		_prompt.add_child(PixelHud.text(text, Color("#E9DAC6")))
		return
	var verb := say.substr(3)
	var sub := ""
	var i := verb.find("  (")
	if i < 0:
		i = verb.find(" (")
	if i >= 0 and verb.ends_with(")"):
		sub = verb.substr(i).strip_edges().trim_prefix("(").trim_suffix(")")
		verb = verb.substr(0, i)
	_prompt.add_child(PixelHud.key(Usable.cap(text, click)))
	var act := PixelHud.column(4)
	act.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	act.add_child(PixelHud.text(verb.left(1).to_upper() + verb.substr(1)))
	if sub != "":
		act.add_child(PixelHud.text(sub, Color("#F3E3CC")))
	if text == "Hold E: dig" and bar:
		bar.reparent(act, false)
	_prompt.add_child(act)


## "+n" and a coin just above the middle of the screen, rising and fading, an art pixel at a time.
## Only the picture: the caller pays the coins.
func coin_fly(n: int) -> void:
	var p := PixelUi.px()
	var row := PixelHud.row(2)
	row.add_child(PixelHud.text("+%d" % n, PixelUi.GOLD_HI))
	row.add_child(PixelHud.picture("coin"))
	_board.add_child(row)
	row.reset_size()
	var vp := PixelHud.area(row)
	var y := roundf(vp.y * 0.46 / p)
	row.position = Vector2(roundf((vp.x - row.size.x) / 2.0 / p), y) * p
	row.modulate.a = 0.0
	var rise := func(t: float): row.position.y = (y - roundf(t)) * p
	var tw := row.create_tween()
	tw.tween_property(row, "modulate:a", 1.0, 0.2)
	tw.parallel().tween_method(rise, 0.0, 14.0, 0.2).set_ease(Tween.EASE_OUT)
	tw.tween_property(row, "modulate:a", 0.0, 0.9).set_ease(Tween.EASE_IN)
	tw.parallel().tween_method(rise, 14.0, 40.0, 0.9).set_ease(Tween.EASE_OUT)
	tw.tween_callback(row.queue_free)


## A short line at the top (1.0's toast, until the notebook takes them).
func note(text: String) -> void:
	if get_tree().has_group("notebook"):   # port PR 18: the little messages are written into the notebook's Notes pages
		get_tree().call_group("notebook", "add_note", text)
		return
	_note.text = Keys.say(text)
	_note_t = 4.0


func saved() -> void:
	var tw := _saved.create_tween()
	tw.tween_property(_saved, "modulate:a", 1.0, 0.3)
	tw.tween_interval(1.6)
	tw.tween_property(_saved, "modulate:a", 0.0, 0.8)


## Both hands busy close up (Hands.job): what to do is told at the top, off the work and your hands.
func _at_work() -> bool:
	var pl := get_tree().get_first_node_in_group("player")
	return pl != null and pl.hands != null and pl.hands.job != ""


func _process(dt: float) -> void:
	_note_t -= dt
	_prompt.visible = not GameState.ui_open   # the E prompt does not show through a menu's wash
	if _note_t <= 0.0:
		_note.text = ""
	var p := PixelUi.px()
	PixelHud.fill(_board)
	var vp := _board.size
	_prompt.reset_size()
	_prompt.position = Vector2(roundf((vp.x - _prompt.size.x) / 2.0 / p), roundf(vp.y * 0.09 / p) if _at_work() else roundf(vp.y / 2.0 / p) + 14) * p
	_note.reset_size()
	_note.position = Vector2(roundf((vp.x - _note.size.x) / 2.0 / p), 40) * p
	_saved.reset_size()
	_saved.position = Vector2(roundf((vp.x - _saved.size.x) / 2.0 / p), 8) * p
	_parts.modulate.a = move_toward(_parts.modulate.a, 0.0 if ui_off or drive_fp or sledding else 1.0, dt / 0.35)   # `.hud` fades over .35s
	var k := dt / 0.35
	var fire := get_tree().get_first_node_in_group("fire") as Fire   # none on the road or in town
	var away := fire == null or fire.keeper_outside()   # the meters are the cabin's: only while you are in it
	for c in _foot:
		c.modulate.a = move_toward(c.modulate.a, 0.0 if drive_chase or away and c is HudBars else 1.0, k)
	_car_dials.modulate.a = move_toward(_car_dials.modulate.a, 1.0 if drive_chase else 0.0, k)
	_cover()
	var car := get_tree().get_first_node_in_group("player_car")
	_car_keys.show_when(car != null and car.driving, _parts.visible and not ui_off, dt)
	var map := get_tree().get_first_node_in_group("tourist_map") as TouristMap
	_minimap.show_when(car != null and car.driving and _parts.visible and not ui_off and (map == null or map.card == null), dt)
	var sky := get_tree().get_first_node_in_group("night_sky") as NightSky
	var day := smoothstep(0.0, 0.18, sky.sun_dir.y) * sky._yard if sky else 0.0   # daylight out of doors, the clouds left out: their white sky is as bright behind the words
	for d in _dusk:
		d.material.set_shader_parameter("day", day)


## Called every frame while driving (drive_car.gd), and with `false, false` on the way out.
func set_drive_ui(fp: bool, chase := false) -> void:
	drive_fp = fp
	drive_chase = chase


## H (1.0 `toggleHud`): hide or show the whole HUD but the prompt.
func toggle_ui(force = null) -> void:
	ui_off = (not ui_off) if force == null else bool(force)


func open_shop(title: String, items: Array) -> void:
	_items = items
	GameState.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_shop_title = title
	_shop_had = _shop_purse()
	for c in _shop_page.get_children():
		_shop_page.remove_child(c)
		c.queue_free()
	_shop_page.add_child(PixelUi.panel(title))
	_build_shop(title, "")


## Tickets at the arcade's prize counter, coins everywhere else.
func _shop_purse() -> int:
	return int(GameState.g.get("tickets" if _items.any(func(i): return i.has("tickets")) else "coins", 0))


## Fills the counter's page: what just happened and the purse, a row for each thing sold, Leave.
func _build_shop(_title: String, note: String) -> void:
	var sheet := _shop_page.get_child(0)
	var at := -1   # the row the keeper was on keeps the cursor
	var focus := get_viewport().gui_get_focus_owner()
	if focus and sheet.is_ancestor_of(focus):
		at = focus.get_meta("row", -1)
	for c in sheet.get_children():
		sheet.remove_child(c)
		c.queue_free()
	var col := PixelUi.fit(VBoxContainer.new(), Vector2(230, 0), 1, true) as VBoxContainer
	sheet.add_child(col)
	var prizes: bool = _items.any(func(i): return i.has("tickets"))
	var purse := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 3) as HBoxContainer
	var said := PixelUi.label(note if note != "" else ("Trade your tickets for a prize." if prizes else "What will it be?"), "PxBody")
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	purse.add_child(said)
	if not prizes:
		purse.add_child(PixelUi.icon_rect("coin"))
	var have := PixelUi.label("", "PxText")
	have.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	purse.add_child(have)
	col.add_child(purse)
	col.add_child(PixelUi.stitches(false, true))
	col.add_child(PixelUi.gap(2))
	var now := _shop_purse()
	PixelUi.count(have, _shop_had, now, "%d tickets" if prizes else "%d")
	_shop_had = now
	var rows: Array[BuyBtn] = []
	for it in _items:
		var tix: bool = it.has("tickets")   # the arcade's prizes: paid in tickets, kept in g.prizes
		var owned := int((GameState.g.get("prizes" if tix else "bait", {}) as Dictionary).get(it.id, 0) if tix or it.has("bait") else GameState.g.up.get(it.id, 0))
		var kept: bool = it.has("gift") and GameState.g.gifts.get(it.gift, false)
		var cost := int(it.tickets if tix else it.price)
		var b := BuyBtn.new("Owned" if kept else ("Choose" if cost == 0 else (("%d tickets" if tix else "%d") % cost)))
		b.price = not tix and cost > 0 and not kept
		b.disabled = kept
		b.dim = not kept and cost > now   # still pressable: it says why
		b.set_meta("row", rows.size())
		b.pressed.connect(_buy.bind(_shop_title, it))
		var desc := "You have %d." % owned if owned else ""
		if it.has("stock"):
			desc = "%d more of each thing you cook with." % it.stock
		if it.has("rockets"):
			desc = "Light it in the snow by the cabin." if it.rockets == 1 else "Cheaper by the box. You have %d." % int(GameState.g.get("rockets", 0))
		var row := UpgradeBoard.item(it.name, desc, b, kept)
		col.add_child(PixelUi.fit(row, Vector2(0, 23), 6))
		rows.append(b)
	col.add_child(PixelUi.gap(4))
	var bye := MenuBtn.main("Leave")
	bye.pressed.connect(close_shop)
	col.add_child(bye)
	_shop.visible = true
	var pick: Button = rows[clampi(at, 0, rows.size() - 1)] if not rows.is_empty() else bye
	(bye if pick.disabled else pick).call_deferred("grab_focus")


func _buy(title: String, it: Dictionary) -> void:
	if it.has("tickets"):   # the arcade's prize counter (arcade.gd)
		var have := int(GameState.g.get("tickets", 0))
		if have < int(it.tickets):
			Sfx.play("ui_no")
			_build_shop(title, "Not enough tickets (you have %d)" % have)
			return
		GameState.g.tickets = have - int(it.tickets)
		var pz: Dictionary = GameState.g.get("prizes", {})
		pz[it.id] = int(pz.get(it.id, 0)) + 1
		GameState.g.prizes = pz
		GameState.save_game()
		_build_shop(title, "Won: %s. %d tickets left" % [it.name, GameState.g.tickets])
		return
	if GameState.g.coins < it.price:
		Sfx.play("ui_no")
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
	if it.has("food"):   # the firehouse chili, the station's donuts: into the keeper's hands
		close_shop()
		TownFood.give(it)
		return
	if it.has("drink"):   # done on the spot (a chapter read, a candle lit), and the keeper says so in the dialog box
		GameState.save_game()
		close_shop()
		Sfx.play("book_page" if it.drink in ["read", "maps"] else "pickup")
		var mgr := get_tree().get_first_node_in_group("guests_mgr") as Guests
		var line: String = it.line
		if mgr == null or mgr.convo == null or not mgr.convo.start_voice("You", "", [{"you": line}]):
			if mgr:
				mgr.toast(line)
		return
	if it.has("bait"):   # the fishing village's bait shop (fishing_village.gd)
		FishData.add_bait(g, it.bait)
	elif it.has("rockets"):   # the firehouse: they wait in the red box on the cabin's porch (fireworks.gd)
		g.rockets = int(g.get("rockets", 0)) + int(it.rockets)
	elif it.has("stock"):   # the grocery: pantry baskets
		Pantry.add(int(it.stock))
		GameState.n["shopped"] = true   # the map shows the way home (DriveMap.errand)
	elif it.has("gift"):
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
