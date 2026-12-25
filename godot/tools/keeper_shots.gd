extends Node
## Dev helper: `godot --path godot -- --inn --keeper-shots <dir> [--grandson]` saves the keeper's own legs from their eyes (standing, looking
## further and further down; walking; crouched), the whole keeper walking, running and blinking from outside, and sat in the car from
## the chase camera and close by. mountain_inn.gd adds it. Needs `dir` set before it enters the tree.

var dir := ""
var _cam: Camera3D
var _p: CharacterBody3D


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	get_tree().create_timer(4.0).timeout.connect(_go)


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _put() -> void:
	_p.global_position = (get_parent().get_node("Inn") as Node3D).to_global(Vector3(-2, 0.3, 14))
	_p.rotation.y = PI
	_p.cam.rotation.x = 0.0
	await _wait(1.0)


func _go() -> void:
	NightClock.hold = 13.0
	if "--grandson" in OS.get_cmdline_user_args():
		GameState.g["keeper"] = "m"
		get_tree().call_group("keeper_wear", "redress")
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if c.get_parent() is not Hands:
			c.visible = false
	_p = get_tree().get_first_node_in_group("player")
	_cam = Camera3D.new()
	_cam.fov = 40
	_cam.near = 0.02
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cam)
	if OS.get_environment("KEEPER_FOV"):
		GameState.settings.fov = float(OS.get_environment("KEEPER_FOV"))
		_p.cam.fov = GameState.settings.fov
	await _put()
	for pitch in [-0.4, -0.7, -1.0, -1.3]:
		_p.cam.rotation.x = pitch
		await _wait(0.4)
		await _snap("own_%d" % roundi(-pitch * 100))
	for way in [["walk", "forward"], ["back", "back"], ["side", "right"]]:   # every bit of a stride, looking down as far as you can
		Input.action_press(way[1])
		for i in 9:
			await _wait(0.23)
			await _snap("own_%s_%d" % [way[0], i])
		Input.action_release(way[1])
	for way in [["jump", ""], ["runjump", "forward"]]:   # from your own eyes, then the whole keeper from the side
		for whole in [false, true]:
			await _put()
			_p.cam.rotation.x = 0.0 if whole else -1.3
			if way[1]:
				_key(KEY_SHIFT, true)
				Input.action_press(way[1])
				await _wait(0.7)
			_key(KEY_SPACE, true)
			for i in 16:
				await get_tree().physics_frame
				if whole:
					await _outside("%s_%02d" % [way[0], i], Vector3(2.8, 0.9, 0), 0.75)
				else:
					await _snap("own_%s_%02d" % [way[0], i])
				await _wait(0.03)
			_key(KEY_SPACE, false)
			_key(KEY_SHIFT, false)
			if way[1]:
				Input.action_release(way[1])
	if OS.get_environment("KEEPER_ONLY") == "own":
		get_tree().quit()
		return
	_p.crouching = true
	await _wait(1.2)
	await _snap("own_crouch")
	_p.cam.rotation.x = 0.0
	await _outside("crouch", Vector3(2.6, 0.9, -0.6), 0.8)
	_p.crouching = false
	await _put()
	for way in [["walk", "forward"], ["back", "back"], ["side", "right"]]:
		await _put()
		Input.action_press(way[1])
		await _wait(0.8)
		for i in 6:
			await _outside("%s_%d" % [way[0], i], Vector3(3.2, 1.0, 0), 0.85)
			await _wait(0.03)
		Input.action_release(way[1])
	await _put()
	await _blink()
	var car: VehicleBody3D = get_tree().get_first_node_in_group("player_car")
	GameState.g["carView"] = "chase"
	car.interact(_p)
	await _wait(3.5)
	await _snap("car_chase")
	var seat := Vector3(-0.36, 1.05, 0.2)
	for v in [["side", Vector3(-2.3, 1.45, 0.2)], ["front", Vector3(-1.3, 1.6, -2.2)], ["window", Vector3(-1.15, 1.35, -0.15)], ["passenger", Vector3(0.5, 1.2, 0.0)]]:
		for st in [0.0, car.STEER_MAX, -car.STEER_MAX]:
			car.wheel = st / car.STEER_MAX
			_cam.look_at_from_position(car.to_global(v[1]), car.to_global(seat))
			_cam.make_current()
			await get_tree().process_frame
			await get_tree().process_frame
			await _snap("car_%s_%d" % [v[0], roundi(st * 100)])
			var ck: CarCockpit = car.cockpit
			print("keeper shots: %s, hands off the rim by %s m" % [v[0], range(2).map(func(i): return snappedf(ck.driver.elbows[i].to_global(ck.driver.person.hand_offs[i]).distance_to(ck.arms[i].global_transform * CarCockpit.FIST), 0.001))])
	var lids: Array = car.cockpit.driver.person.lids
	var t := 0.0
	while not lids[0].lash.visible and t < 12.0:
		t += get_process_delta_time()
		await get_tree().process_frame
	print("keeper shots: in the car the keeper %s" % ("blinked after %.1f s" % t if t < 12.0 else "never blinked"))
	car._set_view(true)
	await _wait(1.0)
	await _snap("car_own")
	get_tree().quit()


## One picture of the whole keeper from `off` (their own frame), then back to their eyes.
func _outside(name: String, off: Vector3, y: float) -> void:
	_p.hands.set_shown(false)
	_p.body.qa_whole = true
	var at := _p.get_global_transform_interpolated()
	_cam.look_at_from_position(at * off, at.origin + Vector3(0, y, 0))
	_cam.make_current()
	await get_tree().process_frame
	at = _p.get_global_transform_interpolated()
	_cam.look_at_from_position(at * off, at.origin + Vector3(0, y, 0))
	await _snap(name)
	_p.hands.set_shown(true)
	_p.body.qa_whole = false
	_p.cam.make_current()


func _blink() -> void:
	_p.body.qa_whole = true
	_cam.look_at_from_position(_p.to_global(Vector3(0.25, 1.6, -1.1)), _p.to_global(Vector3(0, 1.5, 0)))
	_cam.make_current()
	await _wait(0.3)
	await _snap("eyes_open")
	var lash: Decal = _p.body.person.lids[0].lash
	var t := 0.0
	while not lash.visible and t < 12.0:
		t += get_process_delta_time()
		await get_tree().process_frame
	await _snap("eyes_shut")
	print("keeper shots: on foot the keeper %s" % ("blinked after %.1f s" % t if t < 12.0 else "never blinked"))
	_p.body.qa_whole = false
	_p.cam.make_current()
