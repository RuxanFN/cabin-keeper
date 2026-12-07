extends Node
## `--check` for the keeper's car (drive_car.gd) on a flat test pad far below the world: full throttle reaches a good pace
## with the wheels spinning at road speed; full lock at speed leans the body and lets the tail step out a little but never
## spins or tips it; a hard stop dips the nose. Called by main.gd after the sky check; run() returns "" or why it failed.

const CAR := preload("res://scenes/drive_car.tscn")
const PAD := Vector3(0, -600, 0)

var _car: VehicleBody3D
var _max_roll := 0.0
var _max_dive := 0.0
var _max_slip := 0.0
var _min_up := 1.0


func run(host: Node) -> String:
	host.add_child(self)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(600, 2, 600)
	ground.add_child(shape)
	ground.position = PAD + Vector3.DOWN
	add_child(ground)
	_car = CAR.instantiate()
	add_child(_car)
	_car.global_position = PAD + Vector3.UP * 0.3
	var rider := Node3D.new()   # stands in for the keeper: the car only moves it along
	add_child(rider)
	_car.player = rider
	_car.driving = true
	_car._engine_on = 1.0   # already started: the ignition wait is not what this checks
	Engine.time_scale = 4.0
	var why := await _drive()
	Engine.time_scale = 1.0
	for a in ["forward", "back", "left", "right"]:
		Input.action_release(a)
	queue_free()
	return why


func _secs(s: float, track := false) -> void:
	var t := 0.0
	while t < s:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if track:
			var b := _car.global_basis
			_max_roll = maxf(_max_roll, absf(rad_to_deg(asin(b.x.y))))
			_max_dive = maxf(_max_dive, rad_to_deg(asin(b.z.y)))   # the nose (-Z) going down lifts +Z
			_min_up = minf(_min_up, b.y.dot(Vector3.UP))
			var v := _car.linear_velocity
			if v.length() > 3.0:
				_max_slip = maxf(_max_slip, rad_to_deg(absf(atan2(b.x.dot(v), -b.z.dot(v)))))


func _drive() -> String:
	await _secs(1.0)   # settle on the springs
	Input.action_press("forward")
	await _secs(7.0)
	var v: float = _car.forward_speed()
	if v < 10.0:
		return "the car only reached %.1f m/s on the flat in 7 s" % v
	var w: VehicleWheel3D = _car.get_node("BL")
	var spin := absf(w.get_rpm()) * TAU / 60.0 * w.wheel_radius
	if absf(spin - v) > v * 0.2:
		return "the rear wheel turns at %.1f m/s of road speed, the car goes %.1f" % [spin, v]
	Input.action_press("left")
	await _secs(3.5, true)
	Input.action_release("left")
	if _max_roll < 2.0:
		return "the body leaned only %.1f degrees on full lock at speed" % _max_roll
	if _max_slip < 2.0 or _max_slip > 35.0:
		return "the tail slip on full lock was %.1f degrees (wanted a little, never a spin)" % _max_slip
	await _secs(3.0)
	Input.action_release("forward")
	_max_dive = 0.0
	Input.action_press("back")
	await _secs(2.5, true)
	Input.action_release("back")
	if _max_dive < 1.0:
		return "the nose dipped only %.1f degrees under hard braking" % _max_dive
	if _min_up < 0.85:
		return "the car tipped (up %.2f)" % _min_up
	print("car check ok: %.1f m/s, lean %.1f, tail slip %.1f, brake dive %.1f degrees" % [v, _max_roll, _max_slip, _max_dive])
	return ""
