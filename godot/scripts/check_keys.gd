class_name CheckKeys
extends Node
## `-- --check` part "keys": changed keys and the controller (Keys), with made-up events: nothing has to be plugged in.

var seen: Array[int] = []
var clicks := 0


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		seen.append(e.physical_keycode)


func _raw(key: int, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key as Key
	e.keycode = key as Key
	e.pressed = on
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _tap(key: int) -> int:
	seen.clear()
	_raw(key, true)
	_raw(key, false)
	return seen[0] if seen.size() == 1 else -seen.size()


func _pad(button: int) -> int:
	seen.clear()
	Keys.press(button, true)
	Keys.press(button, false)
	return seen[0] if seen.size() == 1 else -seen.size()


func base() -> String:
	var was_ui := GameState.ui_open
	var was_mouse := Input.mouse_mode
	GameState.ui_open = false
	var why := _base()
	Keys.qa_axis = {}
	Keys._use(false)
	Keys.reset_binds()
	GameState.save_settings()
	GameState.ui_open = was_ui
	Input.mouse_mode = was_mouse
	return why


func _base() -> String:
	Keys.reset_binds()
	if _tap(KEY_E) != KEY_E or _tap(KEY_R) != KEY_R:
		return "an unchanged key does not come through as itself"
	if not Keys.bind(KEY_E, KEY_R):
		return "E cannot be changed to R"
	Keys.place = "foot"
	if _tap(KEY_R) != KEY_E or _tap(KEY_E) != KEY_R:
		return "with E moved to R, R came in as %s and E as %s" % [_tap(KEY_R), _tap(KEY_E)]
	_raw(KEY_R, true)
	var on := Input.is_action_pressed("interact") and Keys.held(KEY_E) and not Keys.held(KEY_R)
	_raw(KEY_R, false)
	_raw(KEY_E, true)
	var off := Input.is_action_pressed("interact") or Keys.held(KEY_E)
	_raw(KEY_E, false)
	if not on or off:
		return "holding the changed key: use is down %s, with the old key %s" % [on, off]
	if Keys.key_name(KEY_E) != "R" or Keys.say("Press E to sit") != "Press R to sit" or Keys.say("Hold E or click") != "Hold click" or Keys.say("Add it · click or E") != "Add it · click":
		return "words still name the old key: " + Keys.say("Press E to sit")
	for c in [["Hold E: dig", "LMB"], ["Hold E: chop", "LMB"], ["E: cast (worm, 3 left)", "LMB"], ["E: cut", "LMB"], ["E: break ice", "LMB"], ["E: pet Biscuit (hold to pick up)", "E"], ["E: sit down", "E"],
			["E: talk to Hob", "E"], ["E: take axe", "LMB"], ["E: put shovel back", "LMB"], ["E: add log", "LMB"], ["E: stack log", "LMB"], ["E: light", "E"], ["E: open", "E"], ["Hold W: start", "W"]]:
		if Usable.cap(c[0]) != c[1]:
			return "the prompt \"%s\" shows %s" % [c[0], Usable.cap(c[0])]
	if Usable.cap("Hold E: repair", false) != "E":
		return "a prompt in the driver's seat shows the left button"
	var mouse := PixelUi.key("LMB")
	add_child(mouse)
	if not mouse.get_child(0) is TextureRect:
		return "the left button's cap is no picture of the mouse"
	var cap := PixelUi.key("E")
	add_child(cap)
	if (cap.get_child(0) as Label).text != "R":
		return "the E cap shows %s" % (cap.get_child(0) as Label).text
	GameState.save_settings()
	GameState.settings = {}
	GameState.load_settings()
	if Keys.real(KEY_E) != KEY_R:
		return "changed keys are not saved"
	Keys.bind(KEY_W, KEY_UP)
	GameState.ui_open = true
	if _tap(KEY_UP) != KEY_UP:
		return "an arrow used for walking no longer works in menus"
	GameState.ui_open = false
	for k in [KEY_E, KEY_F, KEY_Q, KEY_W, KEY_C, KEY_SPACE]:   # however often keys are moved, each still has exactly one
		Keys.bind(k, KEY_U)
		Keys.bind(KEY_J, k)
	var used := {}
	for k in range(KEY_A, KEY_Z + 1):
		used[Keys.real(k)] = true
	if used.size() != 26:
		return "after many changes two actions share a key"
	if Keys.bind(KEY_E, KEY_ESCAPE):
		return "Esc can be given away"
	Keys.reset_binds()
	if _tap(KEY_E) != KEY_E or (cap.get_child(0) as Label).text != "E":
		return "Reset keys does not bring E back"

	# the controller
	Keys._wake(0)
	for at in Keys.PAD:
		for b in Keys.PAD[at]:
			if Keys.NAMES.get(b, "") == "":
				return "a button at %s has no name" % at
	var where := Keys._where()   # headless has no captured mouse
	for t in [["foot", Keys.X, KEY_F], ["car", Keys.X, KEY_F], ["car", Keys.LB, KEY_Z], ["menu", Keys.A, KEY_ENTER], ["menu", Keys.B, KEY_ESCAPE], ["guitar", Keys.UP, KEY_1], ["arcade", Keys.A, KEY_SPACE]]:
		if Keys.PAD[t[0]][t[1]] != t[2] or Keys.button(t[2], t[0]) != t[1]:
			return "at %s button %s is not %s" % t
	GameState.ui_open = true
	if _pad(Keys.A) != KEY_ENTER or _pad(Keys.DOWN) != KEY_DOWN:
		return "A or the D-pad does not reach a menu (it is %s)" % where
	seen.clear()
	Keys.qa_axis = {JOY_AXIS_LEFT_Y: 1.0}
	Keys._process(0.016)
	Keys._process(0.016)
	if seen != [KEY_DOWN]:
		return "the stick in a menu pressed %s" % [seen]
	Keys.qa_axis = {}
	Keys._process(0.016)
	if Keys._down.size() != 0:
		return "the stick let go, and its arrow is still down"
	GameState.ui_open = false
	Keys._walk(Vector2(0.0, -0.5))
	var half := Input.get_action_strength("forward")
	Keys._walk(Vector2.ZERO)
	if absf(half - 0.5) > 0.01 or Input.is_action_pressed("forward"):
		return "half a stick walks at %.2f, and lets go: %s" % [half, not Input.is_action_pressed("forward")]
	Keys._send(KEY_E, true)
	var use := Input.is_action_pressed("interact")
	Keys._send(KEY_E, false)
	if not use or Input.is_action_pressed("interact"):
		return "A does not hold and let go of the use action"
	if cap.get_child(0) is Label:
		return "the E cap does not turn into a controller button"
	if not mouse.get_child(0) is Label or (mouse.get_child(0) as Label).text != Keys.button_name(Keys.RT) or Keys.PAD.foot[Keys.RT] != Keys.LMB:
		return "the left button's cap does not turn into the trigger that clicks"
	for s in [["Ring over fish · hold E or click", "Ring over fish · hold RT", true], ["Hold E or left click to fix it.", "Hold RT to fix it.", false], ["Bite! Left click!", "Bite! Press RT!", false]]:
		if Keys.say(s[0], s[2]) != s[1]:
			return "with a controller \"%s\" is said as \"%s\"" % [s[0], Keys.say(s[0], s[2])]
	Sfx.play("axe_good")
	if Keys.last_rumble != "axe_good":
		return "a good chop is not felt"
	Keys.last_rumble = ""
	GameState.settings["rumble"] = false
	Sfx.play("axe_good")
	GameState.settings["rumble"] = true
	if Keys.last_rumble != "":
		return "rumble switched off still shakes"
	for s in Keys.RUMBLE:
		if not Sfx.index.has(s):
			return "rumble is tied to %s, which is no sound" % s
	_tap(KEY_E)
	if Keys.pad or not cap.get_child(0) is Label:
		return "a key pressed does not bring the keyboard's caps back"
	cap.free()
	mouse.free()
	return ""


## In the inn with nothing but a controller: walk, run, jump, use a chair, the shop and back, the pause menu and its settings.
func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	var was: Vector3 = player.global_position
	Keys.qa_free = true
	Keys.qa_axis = {99: 0.0}
	GameState.ui_open = false
	Keys._wake(0)
	var why := await _play(player, inn)
	Keys.qa_free = false
	Keys.qa_axis = {}
	Keys._use(false)
	player.global_position = was
	queue_free()
	return why


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true).timeout


func _click(button: int) -> void:
	Keys.press(button, true)
	await _wait(0.1)
	Keys.press(button, false)
	await _wait(0.1)


func _play(player: Node3D, inn: Node3D) -> String:
	player.global_position = Vector3(-11, 0.4, 9.8)   # the pavement
	player.rotation.y = PI / 2.0
	await _wait(0.4)
	var gone := func(axis: Dictionary) -> float:
		var from := player.global_position
		Keys.qa_axis = axis
		await _wait(0.5)
		Keys.qa_axis = {99: 0.0}
		await _wait(0.15)
		return Vector2(player.global_position.x - from.x, player.global_position.z - from.z).length()
	var half: float = await gone.call({JOY_AXIS_LEFT_Y: -0.55})
	var full: float = await gone.call({JOY_AXIS_LEFT_Y: 1.0})
	await _click(Keys.L3)
	Keys._run = true   # the click let the stick rest
	var from := player.global_position
	Keys.qa_axis = {JOY_AXIS_LEFT_Y: -1.0}
	Keys._run = true
	await _wait(0.5)
	var ran := player.global_position.distance_to(from)
	Keys.qa_axis = {99: 0.0}
	await _wait(0.2)
	if not (half > 0.2 and full > half * 1.3 and ran > full * 1.15):
		return "the stick walked %.2f m half pushed, %.2f fully, %.2f running" % [half, full, ran]
	if Keys._run:
		return "still running after the stick was let go"
	var y := player.global_position.y
	Keys.press(Keys.Y, true)
	await _wait(0.15)
	Keys.press(Keys.Y, false)
	if player.global_position.y < y + 0.1:
		return "Y does not jump"
	await _wait(0.6)
	await _click(Keys.R3)
	if not player.crouching:
		return "the right stick pressed does not crouch"
	await _click(Keys.R3)

	var board := UpgradeBoard.new(inn)
	add_child(board)
	GameState.g.tutDone = true
	await _click(Keys.LEFT)
	if not board.is_open or Keys._where() != "menu":
		return "the D-pad does not open the shop (%s)" % Keys._where()
	await _click(Keys.DOWN)
	await _click(Keys.DOWN)
	if get_viewport().gui_get_focus_owner() == null:
		return "nothing in the shop can be picked with the D-pad"
	await _click(Keys.B)
	if board.is_open or GameState.ui_open:
		return "B does not close the shop"

	await _click(Keys.START)
	if not get_tree().paused:
		return "Start does not pause"
	var pm = get_tree().get_first_node_in_group("hud").pause_menu
	pm.show_tab("audio")
	var panel: SettingsPanel = pm.find_children("*", "VBoxContainer", true, false).filter(func(c): return c is SettingsPanel)[0]
	panel.focus_first()
	await _wait(0.1)
	var master: float = GameState.settings.master_vol
	await _click(Keys.LEFT)
	var lower: float = GameState.settings.master_vol
	await _click(Keys.RIGHT)
	await _click(Keys.RB)
	var tab := panel.tab
	if lower >= master or not is_equal_approx(GameState.settings.master_vol, master) or tab != "display":
		return "settings by controller: volume %.2f to %.2f, RB went to %s" % [master, lower, tab]
	for i in 3:
		if get_tree().paused:
			await _click(Keys.B)
	if get_tree().paused:
		return "B does not leave the pause menu"
	return await _away(pm)


## Another window in front: the pause menu comes up and stays; over a shop the game only stops, and goes on by itself.
func _away(pm: PauseMenu) -> String:
	pm.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _wait(0.1)
	if get_tree().paused:
		return "a check stops when its window is not in front"
	pm.qa_away = true
	await _wait(0.1)
	if not pm.is_open or not get_tree().paused:
		return "the game runs on behind another window"
	pm.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await _wait(0.1)
	if not pm.is_open:
		return "the pause menu closed by itself when the player came back"
	pm.close()
	GameState.ui_open = true
	pm.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _wait(0.1)
	var stopped := get_tree().paused and not pm.is_open
	pm.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await _wait(0.1)
	var on := not get_tree().paused and GameState.ui_open
	GameState.ui_open = false
	pm.qa_away = false
	return "" if stopped and on else "with a shop open: stopped %s, went on %s" % [stopped, on]
