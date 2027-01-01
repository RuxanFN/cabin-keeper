extends Node
## `--inn --check`: getting in and out of the keeper's car with the real keeper never flings it. The keeper rides at the
## car's centre with its capsule off; getting out used to switch the capsule back on while the physics server still had it
## there, and the solver threw the car tens of metres (worst when you got out still rolling, inside a physics tick).
## Gets in, rolls off, gets out from inside a physics tick, watches the car, checks they collide again once clear,
## then puts the car and the keeper back. run() returns "" or why it failed.

var _car: VehicleBody3D
var _peak := Vector2.ZERO   ## max m/s, max rad/s
var _palm := ""            ## a hand seen turned palm up, and when


func _process(_dt: float) -> void:
	if _car == null or _car.climb == null:
		return
	for a in _car.climb._outer + _car.cockpit.arms:
		if _palm == "" and FpArm.palm_up(a):
			_palm = "%.2f, %s at %s in the car, " % [a.global_basis.orthonormalized().y.y, a.get_path(), _car.to_local(a.global_position)] + ("at %.2f s of getting %s" % [_car.climb.t, "out" if _car.climb.out else "in"] if _car._blend else "in the seat") + ", the eye at %s, its keys from %s %s, shift %.2f, the car's up %s, a %.2f s frame" % [_car.to_local(_car.cockpit.cam.global_position), _car.climb._at.slice(0, 1), _car.climb._look.slice(0, 1), _car.climb._shift, _car.global_basis.y, _dt]


func _physics_process(_dt: float) -> void:
	if _car:
		_peak = Vector2(maxf(_peak.x, _car.linear_velocity.length()), maxf(_peak.y, _car.angular_velocity.length()))


func run(host: Node, player: CharacterBody3D) -> String:
	_car = host.get_tree().get_first_node_in_group("player_car")
	if _car == null:
		return ""
	host.add_child(self)
	var why := await _run(player)
	queue_free()
	return why


func _run(pl: CharacterBody3D) -> String:
	var car_at := _car.global_transform
	var pl_at := pl.global_transform
	var worst := Vector2.ZERO
	for roll in [false, true]:
		pl.global_position = _car.to_global(Vector3(-1.25, 0.15, 0.5))
		await get_tree().create_timer(0.3).timeout
		_car.interact(pl)
		_peak = Vector2.ZERO
		await _until(func(): return not _car._blend)
		if _car._blend:
			return "after 12 s the keeper is still not in the seat"
		worst = worst.max(_peak)
		if not roll:
			var bad := await _window()
			if bad != "":
				return bad
		_car._engine_on = 1.0
		if roll:
			Input.action_press("forward")
			await get_tree().create_timer(0.8).timeout
			Input.action_release("forward")
		while _car._blend or absf(_car.forward_speed()) >= _car.EXIT_SPEED:
			await get_tree().physics_frame
		await get_tree().physics_frame   # get out from inside a physics tick: the case that flung it
		_peak = Vector2.ZERO
		_car.get_out()
		await _until(func(): return not _car._blend)
		await get_tree().create_timer(0.5).timeout
		worst = worst.max(_peak)
		if _car._blend or pl.process_mode == Node.PROCESS_MODE_DISABLED or absf(_car._door.rotation.y) > 0.01:
			return "getting out did not end with the keeper beside a shut door (%s, door %.2f)" % [_car._blend, _car._door.rotation.y]
		if _car.get_collision_exceptions().has(pl):
			return "the car still ignores the keeper 0.5 s after they got out and walked clear"
	_car.linear_velocity = Vector3.ZERO
	_car.angular_velocity = Vector3.ZERO
	_car.global_transform = car_at
	pl.global_transform = pl_at
	if worst.x > _car.EXIT_SPEED + 0.6 or worst.y > 1.0:
		return "getting in or out flung the car: %.1f m/s, %.1f rad/s" % [worst.x, worst.y]
	if _palm != "":
		return "a hand turned palm up, " + _palm
	print("car door check ok: worst %.2f m/s, %.2f rad/s getting in and out" % [worst.x, worst.y])
	return ""


func _until(ok: Callable, most := 12.0) -> void:
	var t := 0.0
	while not ok.call() and t < most:
		await get_tree().process_frame
		t += get_process_delta_time()


## The driver's window: wound down with the mitten on the crank's knob, you lean out of it and back in, and up again.
func _window() -> String:
	var w: CarWindow = _car.window
	if w._pane == null or w._crank.get_child_count() != 2:
		return "the window or its crank was not found in the door"
	w.toggle()
	await _until(func(): return w.down > 0.4)
	var knob: Vector3 = _car.climb._outer[0].global_position if _car.climb.ready_left() else Vector3.ZERO
	if knob.distance_to(w._crank.to_global(CarWindow.KNOB - CarWindow.HUB)) > 0.2:
		return "the mitten is %.2f m from the window's crank" % knob.distance_to(w._crank.to_global(CarWindow.KNOB - CarWindow.HUB))
	await _until(func(): return w.down >= 1.0 and w.lean >= 1.0)   # and your eyes go out by themselves, parked
	if w.down < 1.0 or w.lean < 1.0 or w._pane.position.y > -0.3:
		return "the window did not go down, or you did not lean out (down %.2f, lean %.2f)" % [w.down, w.lean]
	w.toggle()
	await _until(func(): return w.down <= 0.0 and w.lean <= 0.0)
	if w.down > 0.0 or w.lean > 0.0 or w._pane.position.length() > 0.001:
		return "the window did not go up again (down %.2f, lean %.2f)" % [w.down, w.lean]
	return ""
