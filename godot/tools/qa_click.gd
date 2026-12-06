extends "res://tools/qa_pick.gd"
## Dev helper: `godot_console --path godot -- --inn --qa-click`. Aims at each Usable like qa_pick, then sends a real left press and release
## through the input pipeline with the mouse captured and reports whether the Usable's state or the game state changed (`QA CLICK`).

func _ready() -> void:
	if Engine.has_meta("qa_click"):
		queue_free()
		return
	Engine.set_meta("qa_click", true)
	go.call_deferred()


func _btn(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = get_viewport().get_visible_rect().size / 2.0
	Input.parse_input_event(e)


func go() -> void:
	await get_tree().create_timer(6.0).timeout
	player = get_tree().get_first_node_in_group("player")
	GameState.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if OS.get_environment("QA_SEL") != "":   # click while holding a tool (shovel, axe): 1.0 still uses what you look at
		GameState.g["hasShovel"] = true
		GameState.g["hasAxe"] = true
		GameState.n["sel"] = OS.get_environment("QA_SEL")
		GameState.n["handsFree"] = false
	var tried := 0
	var changed := 0
	for n in get_tree().get_nodes_in_group("interactables"):
		if tried >= 25:
			break
		if not (n is Usable and n.is_inside_tree() and n.label.is_valid()):
			continue
		player.global_position = n.global_position + Vector3(0, 0.1, 1.2)
		await get_tree().physics_frame
		if n.label.call() == "" and not n.prompt_for(player, 1.5):
			continue
		if await _try(n) != "ok":
			continue
		tried += 1
		var before: int = player.qa_clicks
		if "--qa-click-ctl" not in OS.get_cmdline_user_args():
			_btn(true)
		await get_tree().physics_frame
		if "--qa-click-ctl" not in OS.get_cmdline_user_args():
			_btn(false)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var after: int = player.qa_clicks
		if after != before:
			changed += 1
		print("QA CLICK %s %s" % ["changed" if after != before else "same", n.get_path()])
		GameState.ui_open = false
	print("QA CLICK DONE: %d clicked, %d changed something" % [tried, changed])
	get_tree().quit()
