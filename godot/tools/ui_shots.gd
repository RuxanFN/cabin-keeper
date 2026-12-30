extends Node
## Dev helper for the UI parity pass: `godot_console --path godot --resolution 1280x720 -- --inn --ui-shots <dir> [names...]`.
## Saves one PNG per screen, named like tools/ui_ref.mjs (1.0), from the same hearth view, then quits. Compare with tools/ui_pair.py.

var dir := ""
var only: Array = []
var _hud: Node
var _cam: Camera3D


func _want(n: String) -> bool:
	return only.is_empty() or only.has(n) or only.has(n.get_slice("_", 0) + "_*")


func _snap(n: String, wait := 0.5) -> void:
	if not _want(n):
		return
	await get_tree().create_timer(wait, true, false, true).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(n + ".png"))
	print("saved ", n)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	if "--text" in args:   # 0 Normal, 1 Large, 2 Largest
		GameState.settings["text"] = int(args[args.find("--text") + 1])
		PixelUi.refresh()
	DirAccess.make_dir_recursive_absolute(dir)
	run.call_deferred()


func run() -> void:
	_cam = Camera3D.new()
	_cam.fov = 68.0
	get_parent().add_child(_cam)
	NightSky.cloud_hold = 0.3
	await get_tree().create_timer(1.5).timeout
	await _snap("tutorial", 3.0)   # the fresh game's first card, before the free camera
	GameState.g["tutDone"] = true
	GameState.g["coins"] = 120
	GameState.g["night"] = 1
	_cam.make_current()
	_cam.look_at_from_position(Vector3(0.4, 1.6, 0.6), Vector3(0.4, 1.0, -2.5))
	var pl := get_tree().get_first_node_in_group("player")
	if pl and pl.get("hands"):
		for c in pl.hands.get_children():
			if c is CanvasLayer:
				c.visible = false
	NightClock.hold = 22.0
	GameState.n["handsFree"] = true
	for t in get_tree().get_nodes_in_group("tutorial"):
		t.set_process(false)
		if t.get("helper"):
			t.helper.visible = false
	if pl:
		pl.set_physics_process(false)
		pl.global_position = (get_tree().get_first_node_in_group("fire") as Node3D).to_global(Vector3(0.6, 0.1, 1.4))   # in the cabin, or the HUD has no meters
		pl.set_process(false)
	_hud = get_tree().get_first_node_in_group("hud")
	_hud.show_prompt("")
	GameState.n["fire"] = 70.0
	GameState.n["cabin"] = 70.0
	GameState.n["body"] = 80.0
	await _snap("hud_normal", 1.5)
	GameState.n["fire"] = 12.0
	GameState.n["cabin"] = 20.0
	GameState.n["body"] = 15.0
	await _snap("hud_low", 1.2)
	GameState.n["fire"] = 70.0
	GameState.n["cabin"] = 70.0
	GameState.n["body"] = 80.0
	var pm = _hud.pause_menu
	pm.open()
	await _snap("motion_pause", 0.5)   # snow slipping off the panel
	await _snap("pause", 0.9)
	pm.call("show_tab", "audio")
	get_viewport().gui_release_focus()   # 1.0's shot has no row focused
	await _snap("pause_settings_audio", 0.9)
	for t in ["display", "graphics", "controls", "keys"]:
		pm.call("show_tab", t)
		get_viewport().gui_release_focus()
		await _snap("pause_settings_" + t, 0.4)
	if _want("res_list"):
		pm.call("show_tab", "display")
		var pick_res := pm.find_children("*", "OptionButton", true, false)[0] as OptionButton
		pick_res.show_popup()
		await _snap("res_list", 0.4)
		pick_res.get_popup().hide()
		pm.call("show_tab", "keys")
	Keys.bind(KEY_E, KEY_R)   # a changed key, and one waiting for its new one
	var pick := pm.find_children("*", "PanelContainer", true, false).filter(func(c): return c is SettingsPanel.KeyPick and c.cap == "Q")[0] as Control
	pick.grab_focus()
	pick._wait = true
	pick.paint()
	await _snap("pad_keys_change", 0.4)
	pick._wait = false
	Keys.reset_binds()
	Keys.qa_axis = {0: 0.0}
	Keys._use(true)
	await _snap("pad_keys", 0.4)
	pm.call("show_tab", "controls")
	await _snap("pad_controls", 0.4)
	Keys._use(false)
	pm.call("show_main")
	pm._main.find_children("*", "BaseButton", true, false).filter(func(b): return b.text == "Quit game")[0].pressed.emit()
	await _snap("pause_quit", 0.9)
	pm.call("show_main")
	pm.guide.open()
	await _snap("guide", 0.9)
	pm.close()
	var inn := get_tree().get_first_node_in_group("night_flow")
	var nf = inn
	# the E prompt
	Keys._use(true)
	Keys.place = "foot"
	Keys.set_process(false)
	_hud.show_prompt("Hold E: brush the snow off (it is deep)")
	await _snap("pad_prompt", 0.4)
	Keys.set_process(true)
	Keys._use(false)
	_hud.show_prompt("E  Add firewood")
	await _snap("prompt", 0.4)
	_hud.show_prompt("")
	if _want("day"):   # the hardest place to read see-through pages: a bright snowy yard at one in the afternoon
		var was := [_cam.global_transform, NightClock.hold]
		_cam.look_at_from_position(Vector3(2.0, 1.7, 9.0), Vector3(8.0, 0.4, 22.0))
		NightClock.hold = 13.0
		await _snap("day_hud", 2.0)
		pm.open()
		await _snap("day_pause", 0.6)
		pm.call("show_tab", "graphics")
		await _snap("day_settings", 0.6)
		pm.close()
		for b in get_tree().root.find_children("*", "UpgradeBoard", true, false):
			b.open()
			await _snap("day_shop", 0.8)
			b.close()
		_cam.global_transform = was[0]
		NightClock.hold = was[1]
	if _want("bed") and nf:   # the bed asks first
		nf.guests.guests.map(func(g): g.state = "fed")
		for t in get_tree().get_nodes_in_group("tutorial"):
			t.main_left = false
		nf.ask_sleep()
		await _snap("bed", 0.9)
		nf._answer_sleep(false)
	# morning ledger
	if _want("morning") and nf:
		nf.morning.show_tally(MorningTally.run(nf.guests))
		await _snap("morning", 3.0)
		nf.morning.close()
	if _want("morning_full") and nf:   # a full night: every kind of row, long enough to scroll
		nf.morning.has_shop = true
		var rows := [{"who": "Bram Holloway", "quote": "They remembered I love hearty stew. Nobody remembers.", "bad": "", "stars": "****+", "tip": 9, "dish": "stew"},
			{"who": "Hazel Moss", "quote": "Not bad. A few rough edges.", "bad": "Waited too long for supper", "stars": "***", "tip": 4, "dish": "chowder"},
			{"who": "Dot Haverly", "quote": "Cocoa with marshmallows, poured just so.", "bad": "", "stars": "*****", "tip": 12, "dish": "porridge"}]
		var t := {"night": 4, "empty": false, "earned": 35, "coins": 162, "rows": rows, "story": {}, "letter": "Wren", "news": [],
			"extras": [{"art": "flame", "who": "Bonus", "sub": "The fire never burned low", "tip": 10}],
			"rank": {"name": "The talk of the valley", "share": 0.6, "left": "Feed 4 more guests to get there"}, "plan": {"event": "blizzard", "challenge": "pets"}}
		nf.morning.show_tally(t)
		await _snap("morning_three", 3.0)
		rows.append({"who": "Gus Brennan", "quote": "", "bad": "Never made it to the door", "stars": "", "tip": 0})
		t.extras.append({"art": "w_clear", "who": "Ski hill", "sub": "Lift tickets", "tip": 6})
		t.earned = 41
		t.rank = {"name": "Famous on the mountain", "share": 0.9, "left": "Your guests give 3.9 stars. Reach 4.2 to get there"}
		t.plan = {"event": "clear", "challenge": "quick"}
		t.story = {"note": "Bram left a folded page of music on the mantel: a waltz called \"The Cabin on the Mountain\".", "gift": "Bram's accordion", "effect": "guests linger warmer by the fire"}
		t.news = [["Cat", "Mittens left a pinecone by your boots. A gift. She trusts you."], ["Passed by", "One traveler left because every seat was taken. A guest cot would make room."]]
		nf.morning.show_tally(t)
		for i in 6:   # the stars landing, the coins counting
			await _snap("motion_%d" % i, 0.3)
		await _snap("morning_full", 3.0)
		nf.morning.close()
	if _want("ending") and nf:
		nf.morning.show_ending()
		await _snap("ending", 1.0)
		nf.morning.close()
	# shop
	for b in get_tree().root.find_children("*", "UpgradeBoard", true, false):
		if _want("shop"):
			b.open()
			await _snap("shop", 1.0)
			for t in b.TABS:
				b.show_tab(t)
				await _snap("shop_" + t.to_lower(), 0.4)
			b.show_tab("Comfort")
			b.close()
		if _want("shop_states"):   # owned, locked, too dear and on sale, further down the list
			GameState.g["up"] = {"stew": 1, "bigpot": 1}
			GameState.g["coins"] = 42
			GameState.g["sale"] = "spices"
			b.show_tab("Kitchen")
			b.open()
			await get_tree().create_timer(0.3).timeout
			b._scroll.scroll_vertical = 0
			await _snap("shop_states", 0.6)
			b._scroll.scroll_vertical = roundi(b._scroll.get_v_scroll_bar().max_value * 0.45)
			await _snap("shop_locked", 0.4)
			b.close()
	# admin / cheats
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if c.get_script() and str(c.get_script().resource_path).ends_with("cheats.gd") and _want("admin"):
			c.call("_open")
			await _snap("admin", 1.0)
			GameState.n["open"] = false   # the line that says the clock stands still
			c._hour.value = 21.0 + 5.0 / 6.0
			c._press("time")
			await _snap("admin_time", 0.3)
			c.call("_close")
	# decorate
	if _want("decor"):
		var d := DecorScreen.new(get_parent().get_node("Inn") if get_parent().has_node("Inn") else get_parent())
		get_parent().add_child(d)
		d.open(Callable())
		await _snap("decor", 1.5)
		d.close()
	# notebook (needs the player camera)
	if _want("notebook"):
		GameState.ui_open = false
		get_tree().call_group("hud", "show")
		if pl:
			pl.look_at_from_position(Vector3(0.4, 0.3, 0.6), Vector3(0.4, 0.3, -2.5), Vector3.UP)
			pl.cam.make_current()
		get_tree().call_group("notebook", "open_book")
		await _snap("notebook", 2.0)
		get_tree().call_group("notebook", "close")
	await _play()
	await _town()
	if _want("convo") or _want("convo_ask"):
		await _convo()
	elif _want("bubble"):
		await _convo()
	get_tree().quit()


## The panels of things you do: the wardrobe, the guitar, and the sled run's clock and its card at the finish.
func _play() -> void:
	if _want("wardrobe"):
		var ws := WardrobeScreen.new()
		ws.shop = true
		add_child(ws)
		await _snap("wardrobe", 1.0)
		ws.close()
	var pl := get_tree().get_first_node_in_group("player")
	if _want("guitar") and pl:   # it stays in hand: ask for its pictures on their own
		GameState.g.gifts["guitar"] = true
		pl.hands.select_slot("guitar")
		var guitar := get_tree().get_first_node_in_group("guitar") as Guitar
		guitar.start()
		guitar.finger("G")
		await _snap("guitar", 1.0)
		guitar._songbook()
		await _snap("guitar_songs", 0.4)
		guitar.leave()
	if (_want("sled") or _want("sled_card")) and pl:
		var run: SledRun = get_tree().root.find_children("*", "SledRun", true, false)[0]
		run.sit(pl)
		await _snap("sled", 1.5)
		run._hud.finish()
		await _snap("sled_card", 2.0)


## The panels met away from the inn: a shop's counter, the prize counter, the arcade's games, the radio's slip, the car's name.
func _town() -> void:
	GameState.ui_open = false
	GameState.g["coins"] = 7
	GameState.g["tickets"] = 40
	_hud.set_process(true)
	var stock: Dictionary = (load("res://scripts/shop.gd") as GDScript).get_script_constant_map().STOCK
	for e in [["store", "Library", stock.library], ["prizes", "Pixel Pines Arcade", stock.arcade]]:
		if _want(e[0]):
			_hud.open_shop(e[1], e[2])
			await _snap(e[0], 0.3)
			_hud._buy(e[1], e[2][1])
			await _snap(e[0] + "_bought", 1.0)
			_hud.close_shop()
	if _want("arcade_cocoa") or _want("arcade_claw"):
		var hall: Node3D = load("res://scenes/shop_arcade.tscn").instantiate()
		hall.position = Vector3(0, -200, 0)
		GameState.g["coins"] = 7
		get_parent().add_child(hall)
		for id in ["cocoa", "claw"]:
			hall.play(id)
			await _snap("arcade_" + id, 1.0)
			hall.leave()
		hall.queue_free()
	for car in get_tree().get_nodes_in_group("player_car"):
		if _want("radio"):
			var radio: CarRadio = car.find_children("*", "CarRadio", true, false)[0]
			radio.tune(1)
			await _snap("radio", 1.0)
			radio.tune(0)
			await get_tree().create_timer(3.5).timeout
		if _want("carname"):
			car.parts.ask_name()
			await _snap("carname", 1.0)
			car.parts._close_name(null)


func _wait_for(cond: Callable, limit := 40.0) -> void:
	var t := 0.0
	while not cond.call() and t < limit:
		await get_tree().create_timer(0.2).timeout
		t += 0.2


## A real guest (the first unique resident) seated by the fire, then his greeting conversation: the line, then the reply choice.
func _convo() -> void:
	GameState.g = GameState.fresh_game()
	GameState.g.night = 5
	GameState.g["tutDone"] = true
	GameState.n = GameState.fresh_night()
	var gs: Guests = get_tree().root.find_children("*", "Guests", true, false)[0]
	_hud.show_prompt("")
	var g := gs.add_guest(gs.unique_guest(gs.QD.UNIQUES[0]), 0)
	g.avoid = null
	g.knock_at = 0.0
	Engine.time_scale = 3.0
	await _wait_for(func(): return g.state == "knocking")
	gs.act(g)
	await _wait_for(func(): return g.state == "sitting")
	Engine.time_scale = 1.0
	await get_tree().create_timer(1.0).timeout
	if _want("bubble"):   # the wish bubble over a seated guest, then one of their lines
		var face: Vector3 = g.head.global_position + Vector3(0, 0.35, 0)
		var front := -g.global_transform.basis.z
		_cam.look_at_from_position(face + Vector3(front.x, 0, front.z).normalized() * 2.4 + Vector3(0, 0.25, 0), face)
		_cam.make_current()
		var was: String = g.state
		if was != "sitting":   # the shot's guest may still be at the door: the wish bubble only shows on a seated one
			g.state = "sitting"
		await _snap("bubble", 0.6)
		g.state = was
		g.say("A waltz needs a room full of fed, happy people.", 6.0)
		await _snap("bubble_say", 2.5)
	gs.talk(g)
	await get_tree().create_timer(4.0).timeout
	await _snap("convo", 0.2)
	var guard := 0
	while gs.convo.opts == null and gs.convo.on and guard < 30:
		gs.convo.advance()
		guard += 1
		await get_tree().create_timer(0.3).timeout
	await _snap("convo_ask", 0.5)
