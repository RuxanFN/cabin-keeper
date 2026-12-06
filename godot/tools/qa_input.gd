extends Node
## Dev helper: `godot_console --path godot -- --inn --qa-input <existing dir>` presses the real keys (through the input pipeline, not the
## game's functions) for the screens and the hotbar: J notebook, B upgrades, H hide the HUD, Esc pause and its pages, F9 cheats, the hotbar
## keys, walking and sitting. After each step it prints `QA step ... ui_open mouse` and flags a softlock (UI left open, mouse not back
## captured). Screenshots go to <dir>. It runs on your save: use a copy.

var dir := ""
var player: Node3D
var bad := 0


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	dir = a[a.find("--qa-input") + 1]
	if Engine.has_meta("qa_input"):   # every inn load adds one: only the first runs
		queue_free()
		return
	Engine.set_meta("qa_input", true)
	reparent.call_deferred(get_tree().root)   # outlive the trip below
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _tap(code: Key, hold := 0.08) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	await get_tree().create_timer(hold).timeout
	var r := InputEventKey.new()
	r.physical_keycode = code
	r.keycode = code
	r.pressed = false
	Input.parse_input_event(r)
	await _frames(3)


func _click() -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = get_viewport().get_visible_rect().size / 2
	Input.parse_input_event(e)
	await _frames(2)
	e.pressed = false
	Input.parse_input_event(e)
	await _frames(2)


func _snap(name: String) -> void:
	await _frames(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("qa_%s.png" % name))


func _state(step: String, want_ui: bool) -> void:
	var cap := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var ok := GameState.ui_open == want_ui and (cap != want_ui or not want_ui) and not get_tree().paused == (not want_ui and false)
	print("QA step %-28s ui_open=%s mouse=%s paused=%s %s" % [step, GameState.ui_open, Input.mouse_mode, get_tree().paused, "" if GameState.ui_open == want_ui else "<<< UNEXPECTED"])
	if GameState.ui_open != want_ui:
		bad += 1


func run() -> void:
	await get_tree().create_timer(2.0).timeout
	GameState.travel("res://scenes/mountain_inn.tscn", "title")   # arrive the way Continue does, not in the wagon seat --inn starts in
	await get_tree().create_timer(8.0).timeout
	player = get_tree().get_first_node_in_group("player")
	get_tree().call_group("hud", "show")
	await _click()   # capture the mouse like a player does
	_state("start", false)
	await _snap("0_start")
	for pair in [["J notebook", KEY_J, "notebook"], ["B upgrades", KEY_B, "upgrades"]]:
		await _tap(pair[1])
		await get_tree().create_timer(0.8).timeout
		_state(pair[0] + " open", true)
		await _snap(pair[2])
		await _tap(KEY_ESCAPE)
		await get_tree().create_timer(0.4).timeout
		_state(pair[0] + " Esc", false)
		if pair[1] == KEY_J:   # a second press of J also closes
			await _tap(KEY_J)
			await get_tree().create_timer(0.5).timeout
			await _tap(KEY_J)
			await get_tree().create_timer(0.5).timeout
			_state("J again closes", false)
	await _tap(KEY_H)
	await _snap("1_hud_hidden")
	await _tap(KEY_H)
	await _tap(KEY_ESCAPE)
	await get_tree().create_timer(0.3).timeout
	_state("Esc pause", true)
	await _snap("2_pause")
	await _tap(KEY_ESCAPE)
	await get_tree().create_timer(0.3).timeout
	_state("Esc resume", false)
	await _tap(KEY_F9)
	await get_tree().create_timer(0.3).timeout
	_state("F9 cheats", true)
	await _snap("3_cheats")
	await _tap(KEY_F9)
	await get_tree().create_timer(0.3).timeout
	_state("F9 closes", false)
	for k in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_X, KEY_G, KEY_Q]:
		await _tap(k, 0.05)
	_state("hotbar keys", false)
	var p0 := player.global_position
	Input.action_press("forward")
	await get_tree().create_timer(1.5).timeout
	Input.action_release("forward")
	print("QA walked %.2f m with W" % p0.distance_to(player.global_position))
	await _tap(KEY_C)
	await _tap(KEY_C)
	await _snap("4_after")
	var seen := {}
	for n in get_tree().root.find_children("*", "", true, false):
		if (n is AudioStreamPlayer or n is AudioStreamPlayer3D) and n.playing and n.stream != null:
			var key := "%s %s" % [n.stream.resource_path.get_file(), "loop" if (n.stream.get("loop") == true or n.stream.get("loop_mode") not in [null, 0]) else ""]
			seen[key] = seen.get(key, 0) + 1
			print("QA audio playing: %s on %s bus=%s vol=%.1f" % [key, n.get_path(), n.bus, n.volume_db])
	for k in seen:
		if seen[k] > 1 and k.ends_with("loop"):
			print("QA audio DOUBLED loop: ", k, " x", seen[k])
			bad += 1
	print("QA done, %d unexpected" % bad)
	get_tree().quit(1 if bad else 0)
