extends Node
## Dev helper: `godot --path godot -- --inn --qa-trunk [--shot <dir>]` plays the trunk and the snow brush through real keys
## and mouse presses: open the trunk, put the axe in, take it out, take the brush, sweep the roof and the windscreen, clip
## the brush back, shut the trunk, then the hood, the door and the horn. Prints each step ("QA ...") and a FAIL line for anything that did not happen. It runs on
## the scratch save (--qa args), and saves trunk_*.png when --shot is given (add `--hour 13` to see them by day).

var car: VehicleBody3D
var pl: Node3D
var fails := 0


func _ready() -> void:
	await get_tree().create_timer(3.0).timeout
	car = get_tree().get_first_node_in_group("player_car")
	pl = get_tree().get_first_node_in_group("player")
	await _run()
	print("QA trunk done, %d failed" % fails)
	get_tree().quit(1 if fails else 0)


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
	await get_tree().create_timer(0.25).timeout


func _mouse(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	Input.parse_input_event(e)


func _ok(c: bool, s: String) -> void:
	print("QA %s %s" % ["ok  " if c else "FAIL", s])
	fails += 0 if c else 1


func _shot(n: String) -> void:
	if not "--shot" in OS.get_cmdline_user_args():
		return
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
	await get_tree().create_timer(0.35).timeout


func _run() -> void:
	GameState.g["hasAxe"] = true
	GameState.g["carTrunk"] = []
	GameState.n["sel"] = "axe"
	GameState.n["handsFree"] = false
	await _stand(Vector3(-0.3, 0.1, 3.7), Vector3(-0.3, 0.95, 2.45))
	await _shot("trunk_0_shut.png")
	await _tap(KEY_E)
	await get_tree().create_timer(1.0).timeout
	_ok(car.trunk.open, "the tailgate opens with E")
	await _stand(Vector3(0.05, 0.15, 3.6), Vector3(0.05, 0.75, 1.9))
	await _shot("trunk_1_open.png")
	await _tap(KEY_E)
	_ok(CarTrunk.away("axe") and not GameState.g.hasAxe, "the axe goes in")
	await get_tree().create_timer(0.3).timeout
	await _shot("trunk_2_axe_in.png")
	await _stand(Vector3(-1.3, 0.35, 2.6), Vector3(0.05, 0.75, 1.9))
	await _shot("trunk_2b_bay_close.png")
	await _stand(Vector3(0.05, 0.15, 3.6), Vector3(0.05, 0.75, 1.9))
	await _tap(KEY_E)
	_ok(not CarTrunk.away("axe") and GameState.g.hasAxe, "the axe comes out")
	GameState.n["sel"] = null
	GameState.n["handsFree"] = true
	var b: Node3D = car.get_node("Model").find_child("SnowBrush")
	pl.global_position = car.to_global(Vector3(0.6, 0.1, 3.6))
	pl.look_at(Vector3(b.global_position.x, pl.global_position.y, b.global_position.z))
	pl.cam.look_at(b.global_position)
	await get_tree().create_timer(0.35).timeout
	await _shot("trunk_3_brush_on_door.png")
	await _tap(KEY_E)
	_ok(GameState.n.get("brush", false), "the brush comes off the door")
	await get_tree().create_timer(0.3).timeout
	_ok(GameState.n.get("sel") == "brush", "the brush is in hand")
	await _stand(Vector3(-2.2, 0.1, 0.0), Vector3(0, 1.0, 0.0))
	await get_tree().create_timer(0.4).timeout
	await _shot("trunk_3b_brush_held.png")
	# sweep the roof, then the hood and the windscreen, as a player would: hold left click and move the view
	var left0: float = car.brush.left()
	await _stand(Vector3(-1.5, 0.1, 0.3), Vector3(0, 1.8, 0.4))
	await _shot("trunk_4_roof_before.png")
	_mouse(true)
	for i in 50:
		var t := car.to_global(Vector3(0.0, 1.82, 0.75 - i * 0.015))
		pl.cam.look_at(t)
		await get_tree().process_frame
	_mouse(false)
	await _stand(Vector3(-1.4, 0.1, -1.5), Vector3(0, 1.0, -1.5))
	_mouse(true)
	for i in 60:
		var t := car.to_global(Vector3(-0.4 + (i % 20) * 0.04, 1.14 + (i / 20) * 0.03, -1.6 + (i / 20) * 0.25))
		pl.cam.look_at(t)
		await get_tree().process_frame
	_mouse(false)
	_ok(car.brush.left() < left0 - 0.02, "the brush sweeps snow off (%.3f -> %.3f)" % [left0, car.brush.left()])
	await _stand(Vector3(-2.4, 0.1, -0.6), Vector3(0, 1.1, -0.4))
	await _shot("trunk_5_swept.png")
	await _stand(Vector3(0.6, 0.1, 3.6), car.to_local(b.global_position))
	await _tap(KEY_E)
	_ok(not GameState.n.get("brush", false), "the brush clips back")
	await _stand(Vector3(-0.3, 0.1, 3.7), Vector3(-0.3, 0.95, 2.45))
	await _tap(KEY_E)
	await get_tree().create_timer(1.0).timeout
	_ok(not car.trunk.open, "the trunk shuts")
	await _car_by_looking()


## The hood from its middle and from the wing, the door from either half, then the horn held down from the seat.
func _car_by_looking() -> void:
	await _stand(Vector3(0.3, 0.1, -3.0), Vector3(0.2, 1.15, -1.2))
	await _shot("car_1_hood.png")
	await _tap(KEY_E)
	await get_tree().create_timer(1.0).timeout
	_ok(car.parts.hood_open, "the hood opens looking at its middle")
	await _stand(Vector3(0.3, 0.1, -3.0), Vector3(0, 1.7, -0.9))
	await _shot("car_2_hood_up.png")
	await _tap(KEY_E)
	await get_tree().create_timer(1.0).timeout
	_ok(not car.parts.hood_open, "the hood shuts looking at it raised")
	await _stand(Vector3(-2.1, 0.1, 0.0), Vector3(-0.92, 0.8, 0.6))
	await _shot("car_3_door.png")
	_ok(pl._target == car.seat, "the back of the door offers the drive")
	await _stand(Vector3(-2.1, 0.1, 0.0), Vector3(-0.8, 0.9, 0.0))
	GameState.n["carDoor"] = "fine"
	GameState.g.erase("wake")   # a new save's keys still hang by the door
	await _tap(KEY_E)
	await get_tree().create_timer(3.0).timeout
	_ok(car.driving, "E at the door gets in")
	_key(KEY_H, true)
	await get_tree().create_timer(4.0).timeout
	_ok(car.trip.horn.playing, "the horn sounds on while H is held")
	_key(KEY_H, false)
	await get_tree().create_timer(0.3).timeout
	_ok(not car.trip.horn.playing, "and stops when it comes up")
