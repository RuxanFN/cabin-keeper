extends "res://tools/qa_pick.gd"
## Dev helper: `QA_OUT=<existing dir> godot_console --path godot --audio-driver Dummy -- --inn --qa-keys` does every job you hold a button
## for with real key and mouse events, once by E and once by left click, prints `KEYS ok / FAIL` and saves each prompt's picture.
## It needs a window (the headless build has no captured mouse). `QA_ONLY=stir,frost` runs only those. Each prompt is saved three times:
## p_<job> on the keyboard, _pad with a controller in hand, _r with use moved to R.
var fails := 0


func _ready() -> void:
	if Engine.has_meta("qa_keys"):
		queue_free()
		return
	Engine.set_meta("qa_keys", true)
	go.call_deferred()


func _press(by: String, down: bool) -> void:
	if by == "E":
		var k := InputEventKey.new()
		k.physical_keycode = KEY_E
		k.keycode = KEY_E
		k.pressed = down
		Input.parse_input_event(k)
	else:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		e.pressed = down
		e.position = get_viewport().get_visible_rect().size / 2.0
		Input.parse_input_event(e)


func _w(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	if OS.get_environment("QA_OUT") != "":
		get_viewport().get_texture().get_image().save_png(OS.get_environment("QA_OUT").path_join(n + ".png"))


func _caps(n: String) -> void:
	await _snap("p_" + n)
	Keys._use(true)
	await _w(0.15)
	await _snap("p_%s_pad" % n)
	Keys._use(false)
	Keys.bind(KEY_E, KEY_R)
	await _w(0.15)
	await _snap("p_%s_r" % n)
	Keys.reset_binds()
	await _w(0.1)


func _t(name: String, u: Node, set_up: Callable, on: Callable, secs := 0.4, off := Callable()) -> void:
	if OS.get_environment("QA_ONLY") != "" and not name in OS.get_environment("QA_ONLY").split(","):
		return
	for by in ["E", "click"]:
		await set_up.call()
		await _w(0.3)
		var aim: String = await _try(u) if u is Usable else "ok"
		await _w(0.2)
		if by == "E":
			await _caps(name)
		_press(by, true)
		await _w(secs)
		var began: bool = on.call()
		_press(by, false)
		await _w(0.4)
		var ended: bool = not off.is_valid() or off.call()
		if not began or not ended:
			fails += 1
		print("KEYS %s %s by %s (aim %s, began %s, ended %s)" % ["ok" if began and ended else "FAIL", name, by, aim, began, ended])


func _find(root: Node, test: Callable) -> Node:
	for c in root.find_children("*", "", true, false):
		if test.call(c):
			return c
	return null


func go() -> void:
	await _w(4.0)
	player = get_tree().get_first_node_in_group("player")
	GameState.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var inn: Node = get_parent()
	for job in Wake.JOBS:   # a new game wakes up cold: no fire under the pot and no car keys until these are done
		Wake.finish(job)
	var n: Dictionary = GameState.n
	var g: Dictionary = GameState.g
	var root := get_tree().current_scene
	var cook = _find(root, func(c): return c is Cooking)
	var cocoa = _find(root, func(c): return c is Cocoa)
	var frost = _find(root, func(c): return c is Frost)
	var chop = _find(root, func(c): return c is Chopping)
	var cat = get_tree().get_first_node_in_group("cat")
	if cat == null:
		cat = _find(root, func(c): return c.has_method("pick_up") and c.has_method("arms_prompt"))
	var car = get_tree().get_first_node_in_group("player_car")
	n["fire"] = 100.0
	await _t("stir", cook.pot_use, func():
		n["fire"] = 100.0
		n["pot"] = "cooking"
		n["potDish"] = "soup"
		n["potIngs"] = ["potato", "carrot"]
		n["cook"] = 0.2
		n["seasonN"] = 3, func(): return not cook.stir.stir.is_empty(), 0.5, func(): return cook.stir.stir.is_empty())
	n["pot"] = "empty"
	await _t("kettle", cocoa.kettle_use, func():
		cocoa.mug._close()
		n["cup"] = false
		n["kettle"] = "ready", func():
		return cocoa.mug.pour.get("fill", 0.0) > 0.02, 2.6)
	cocoa.mug._close()
	player.cam.make_current()
	player.still = false
	n["cup"] = false
	await _w(1.5)
	await _t("cat", cat.usable, func():
		if cat.carried:
			cat.put_down(), func(): return cat.carried, 2.0, func(): return cat.carried)
	_press("click", true)
	await _w(0.1)
	_press("click", false)
	await _w(0.3)
	print("KEYS %s cat set down by click" % ("ok" if not cat.carried else "FAIL"))
	frost.cheat()
	await _w(0.3)
	var hint: Usable = null
	for c in frost.panes[0].m.get_children():
		if c is Usable:
			hint = c
	await _t("frost", null, func():
		player.global_position = Vector3(frost.panes[0].m.global_position.x, player.global_position.y, frost.panes[0].m.global_position.z + 1.2)
		player.global_position.y = frost.panes[0].m.global_position.y - 1.3
		player.rotation.y = 0.0
		player.cam.rotation.x = -0.15, func():
		return not frost._wipe.is_empty(), 0.4, func(): return frost._wipe.is_empty())
	g["hasAxe"] = true
	NightClock.set_hour(13.0)   # daylight, so the outdoor pictures can be read
	await _t("chop", chop._block_use, func():
		n["blockLog"] = true
		n["logKind"] = null
		n["sel"] = "axe"
		n["handsFree"] = false, func(): return not chop._raise.is_empty(), 0.6, func(): return chop._raise.is_empty())
	await _w(2.0)
	var fell = _find(root, func(c): return c is Felling)
	var pine: Dictionary = fell._trees.filter(func(T): return T.get("state", "") == "up")[0]
	await _t("fell", pine.use, func():
		n["sel"] = "axe"
		n["handsFree"] = false, func(): return not fell._wind.is_empty(), 0.5, func(): return fell._wind.is_empty())
	await _w(2.0)
	var pond = _find(root, func(c): return c is Pond and not c is LakePond)
	var lid = _find(pond, func(c): return c is PondIce)
	g["icePick"] = "lent"
	await _t("ice", lid.use, func():
		await _w(1.5)
		g["ice"] = 0
		n["sel"] = "icepick"
		n["handsFree"] = false, func(): return true, 0.1, func(): return lid._swing >= 0.0 or PondIce.hits() > 0)
	await _w(1.5)
	g["ice"] = PondIce.HITS
	g["icePick"] = "back"
	g["hasRod"] = true
	await _t("cast", pond.fishing._use, func():
		if pond.fishing.on:
			pond.fishing.stop()
			await _w(1.5), func(): return true, 0.1, func(): return pond.fishing.on)
	pond.fishing.stop()
	n["handsFree"] = true
	await _t("sit", _find(root, func(c): return c is Usable and c.label.is_valid() and c.get_parent().get_script() == load("res://scripts/inn_use.gd")), func():
		if player.seated:
			player.stand(player.global_position)
			await _w(1.0), func(): return true, 0.1, func(): return player.seated)
	player.stand(player.global_position)
	NightClock.set_hour(20.0)
	var mgr = get_tree().get_first_node_in_group("guests_mgr")
	var who = mgr.guests[0]
	who.state = "sitting"
	who.visible = true
	var ask: Usable = _find(who, func(c): return c is Usable)
	var heard := [false]   # not every guest opens a conversation: some answer in a bubble
	ask.used.connect(func(_p): heard[0] = true)
	await _t("talk", ask, func():
		heard[0] = false
		mgr.convo.end()
		GameState.ui_open = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		await _w(0.5), func(): return true, 0.1, func(): return heard[0])
	mgr.convo.end()
	GameState.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _w(0.5)
	var snow = get_tree().get_first_node_in_group("snow")
	g["hasShovel"] = true
	await _t("shovel", null, func():
		n["sel"] = "shovel"
		n["handsFree"] = false
		player.global_position = snow.to_global(Vector3(2.35, 0.1, 9.6 if n.get("shov") == null else 8.4))
		n["shov"] = true
		player.rotation.y = 0.0
		player.cam.rotation.x = -0.8, func():
		return not snow._scoop.is_empty())
	g["hasShovel"] = false
	await _w(1.5)
	await _t("brush", car.seat, func():
		n["brush"] = true
		n["sel"] = "brush"
		n["handsFree"] = false, func(): return car.brush.brushing if "brush" in car else false, 0.6, func(): return not car.driving)
	n["brush"] = false
	n["sel"] = null
	n["handsFree"] = true
	await _t("stall", null, func():
		if car.driving:
			car.get_out()
		car.parts.set_hood(false, true)
		car.trip.fix.stop()
		car.trip.start_stall()
		var at: Vector3 = car.to_global(Vector3(0, 0, -3.1))
		player.global_position = Vector3(at.x, car.global_position.y + 0.1, at.z)
		var to: Vector3 = car.to_global(Vector3(0, 0.9, -1.3)) - player.global_position
		player.rotation = Vector3(0, atan2(-to.x, -to.z), 0)
		player.cam.rotation = Vector3(-0.36, 0, 0), func():
		return car.trip.fix.on, 0.4)
	car.trip.fix.stop()
	car.trip._stall_over()
	await _w(1.0)
	await _t("drive", car.seat, func():
		if car.driving:
			car.get_out()
			await _w(4.0)
		n["carDoor"] = "fine", func(): return true, 0.3, func(): return car.driving)
	await _w(2.0)
	await _snap("p_getout")
	print("KEYS DONE, %d failed" % fails)
	get_tree().quit()
