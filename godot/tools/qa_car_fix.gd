extends Node
## Dev helper: `godot --path godot -- --inn --car-trouble stall --qa-car-fix` plays a night stall through the real keys: get in,
## crank, get out, open the hood, fix it, shut the hood, get back in and drive off. Prints each step and a SOFTLOCK line
## when something leaves you stuck. It runs on your save: use a copy.

var car: VehicleBody3D
var pl: Node3D


func _ready() -> void:
	NightClock.hold = 22.0
	await get_tree().create_timer(3.0).timeout
	car = get_tree().get_first_node_in_group("player_car")
	pl = get_tree().get_first_node_in_group("player")
	await _run()
	get_tree().quit()


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _tap(code: Key) -> void:
	_key(code, true)
	await get_tree().create_timer(0.08).timeout
	_key(code, false)
	await get_tree().create_timer(0.1).timeout


func _say(s: String) -> void:
	print("QA %s | driving %s stalled %s engine %.2f hood %s ui_open %s mouse %d bar %s" % [s, car.driving, car.trip.stalled, car._engine_on,
		car.parts.hood_open, GameState.ui_open, Input.mouse_mode, car.trip.repair != null])


func _shot(n: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var d: String = OS.get_cmdline_user_args()[OS.get_cmdline_user_args().find("--shot") + 1]
	get_viewport().get_texture().get_image().save_png(d.path_join(n))


func _stand(at: Vector3, look: Vector3) -> void:
	pl.global_position = car.to_global(at)
	var t := car.to_global(look)
	pl.look_at(Vector3(t.x, pl.global_position.y, t.z))
	pl.cam.look_at(t)
	await get_tree().create_timer(0.3).timeout


func _run() -> void:
	await _stand(Vector3(-1.6, 0.15, 0.55), Vector3(0, 1, 0.55))
	await _tap(KEY_E)
	await get_tree().create_timer(3.0).timeout
	_say("in")
	_key(KEY_W, true)
	await get_tree().create_timer(4.0).timeout
	_key(KEY_W, false)
	_say("cranked")
	await _tap(KEY_E)
	await get_tree().create_timer(1.5).timeout
	_say("out")
	if car.driving:
		print("SOFTLOCK: E did not get you out of the stalled car")
		return
	await _stand(Vector3(0, 0.15, -3.2), Vector3(0, 0.85, -1.9))
	await _tap(KEY_E)
	await get_tree().create_timer(1.2).timeout
	_say("fix started")
	if car.trip.repair == null:
		print("SOFTLOCK: E on the hood did not open the repair")
		return
	if "--shot" in OS.get_cmdline_user_args():   # the repair panel as it first opens, mid-way, then near the end
		await _shot("repair_0.png")
		var r: CarRepair = car.trip.repair
		r._m = Vector2(30, 16)
		await _shot("repair_1.png")
		r._fix(r.state.jobs[0])
		r._m = Vector2(120, 118)
		await _shot("repair_2.png")
	await _solve()
	_say("fixed?")
	if car.trip.stalled:
		print("SOFTLOCK: the fix did not start the engine")
	await get_tree().create_timer(1.0).timeout
	_say("after the fix")
	if car.parts.hood_open:
		print("SOFTLOCK: the hood stayed up (you can't drive with it open)")
	await _stand(Vector3(-1.6, 0.15, 0.55), Vector3(0, 1, 0.55))
	await _tap(KEY_E)
	await get_tree().create_timer(3.5).timeout
	_say("back in")
	_key(KEY_W, true)
	await get_tree().create_timer(2.0).timeout
	_key(KEY_W, false)
	print("QA speed after W: %.2f m/s" % car.forward_speed())
	if absf(car.forward_speed()) < 0.5:
		print("SOFTLOCK: the car does not drive after the fix")


## The repair panel worked with real mouse events (motion and left button, through Input like a player's mouse), so
## a job that only qa_solve could finish shows up as STUCK. `--qa-solve` keeps the old shortcut.
func _solve() -> void:
	var r: CarRepair = car.trip.repair
	if r == null:
		return
	if "--qa-solve" in OS.get_cmdline_user_args():
		r.qa_solve()
	else:
		await _mouse_solve(r)
	for i in 400:
		if car.trip.repair == null:
			return
		await get_tree().process_frame
	print("SOFTLOCK: the fix never finished (left: %s)" % [r._left()])


func _scr(r: CarRepair, p: Vector2) -> Vector2:
	return r._o + p * r._s


func _move(r: CarRepair, p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = _scr(r, p)
	e.global_position = e.position
	Input.warp_mouse(e.position)
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame


func _btn(r: CarRepair, p: Vector2, down: bool) -> void:
	await _move(r, p)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = _scr(r, p)
	e.global_position = e.position
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame
	if "--qa-dbg" in OS.get_cmdline_user_args():
		print("QA dbg want %s m %s down %s hover %s rect %s vp %s %s" % [p, r._m, r._down, r.get_viewport().gui_get_hovered_control(), r.get_global_rect(), r.get_viewport(), get_viewport()])


func _mouse_solve(r: CarRepair) -> void:
	for tries in 8:
		var j := r._current()
		if j == "":
			return
		print("QA mouse job ", j)
		match j:
			"leads":
				for i in r.state.loose.keys():
					await _btn(r, r.state.loose[i], true)
					for k in 10:
						await _move(r, r.state.loose[i].lerp(CarRepair.PLUGS[i] + Vector2(1, 0), (k + 1) / 10.0))
					await _btn(r, CarRepair.PLUGS[i] + Vector2(1, 0), false)
			"battery":
				var t := r._term()
				await _btn(r, t, true)
				for k in 400:
					if "battery" in r.state.fixed:
						break
					await _move(r, t + Vector2(4.0 * sin(k * 0.9), 2.0 * cos(k * 1.3)))
				await _btn(r, t, false)
			"fuel":
				var f: Vector2 = CarRepair.FUEL[1]
				await _btn(r, f, true)
				for k in 600:
					if "fuel" in r.state.fixed:
						break
					await get_tree().process_frame
				await _btn(r, f, false)
			"belt":
				await _btn(r, r._alt(), true)
				var a := CarRepair.ALT0 + Vector2(0.76 * CarRepair.ALT_RUN, 0)
				for k in 10:
					await _move(r, CarRepair.ALT0.lerp(a, (k + 1) / 10.0))
				await _btn(r, a, false)
			"key":
				await _btn(r, r._key_at(), true)
				for k in 600:
					if r._crank >= 0.72:
						break
					await get_tree().process_frame
				await _btn(r, r._key_at(), false)
			_:
				print("QA mouse: no solver for ", j)
				return
		if j not in r.state.fixed:
			print("STUCK: job %s not fixed by the mouse" % j)
		await get_tree().create_timer(0.2).timeout
