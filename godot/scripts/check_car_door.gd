extends Node
## `--inn --check`: getting in and out of the keeper's car with the real keeper never flings it. The keeper rides at the
## car's centre with its capsule off; getting out used to switch the capsule back on while the physics server still had it
## there, and the solver threw the car tens of metres (worst when you got out still rolling, inside a physics tick).
## Gets in, rolls off, gets out from inside a physics tick, watches the car, checks they collide again once clear,
## then puts the car and the keeper back. run() returns "" or why it failed.

var _car: VehicleBody3D
var _peak := Vector2.ZERO   ## max m/s, max rad/s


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
		await get_tree().create_timer(1.4).timeout
		worst = worst.max(_peak)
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
		await get_tree().create_timer(1.2).timeout
		worst = worst.max(_peak)
		if _car.get_collision_exceptions().has(pl):
			return "the car still ignores the keeper 1.2 s after they got out and walked clear"
	_car.linear_velocity = Vector3.ZERO
	_car.angular_velocity = Vector3.ZERO
	_car.global_transform = car_at
	pl.global_transform = pl_at
	if worst.x > _car.EXIT_SPEED + 0.6 or worst.y > 1.0:
		return "getting in or out flung the car: %.1f m/s, %.1f rad/s" % [worst.x, worst.y]
	print("car door check ok: worst %.2f m/s, %.2f rad/s getting in and out" % [worst.x, worst.y])
	return ""
