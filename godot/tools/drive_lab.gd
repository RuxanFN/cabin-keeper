extends Node
## Dev: `godot_console --headless --path godot -- --drive-lab` runs the keeper's car (drive_car.tscn) through set manoeuvres on
## a flat pad far below the world and prints how smooth it is: launch (time to 10 m/s, the jerk at gear changes), a step of full
## lock at speed (how fast the turn builds, overshoot, tail slip, lean, how it settles when let go), a slalom, a coast to a stop
## (the jolt when the parking hold catches) and a hard stop (distance, dive, the bounce after). Numbers only, no pass or fail:
## it is for tuning. Lower jerk and fewer bounces read as smoother.

const CAR := preload("res://scenes/drive_car.tscn")
const PAD := Vector3(0, -600, 0)

var car: VehicleBody3D
var _v_prev := Vector3.ZERO
var _a_prev := 0.0
var rec := {}


func run(host: Node) -> void:
	host.add_child(self)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(2000, 2, 2000)
	ground.add_child(shape)
	ground.position = PAD + Vector3.DOWN
	add_child(ground)
	car = CAR.instantiate()
	add_child(car)
	car.global_position = PAD + Vector3.UP * 0.3
	var rider := Node3D.new()
	add_child(rider)
	car.player = rider
	car.driving = true
	car._engine_on = 1.0
	Engine.time_scale = 4.0
	_reset()
	await _secs(1.0)
	# launch
	_reset()
	Input.action_press("forward")
	var t10 := -1.0
	var t := 0.0
	while t < 8.0:
		await _tick()
		t += get_physics_process_delta_time()
		if t10 < 0.0 and car.forward_speed() >= 10.0:
			t10 = t
	_say("launch", "t10 %.2fs v8 %.1f peak jerk %.1f m/s3 (at %.1f m/s) pitch swing %.2f deg" % [t10, car.forward_speed(), rec.jerk, rec.jerk_v, rec.pitch_sw])
	# hold 12 m/s, then full lock
	await _hold_speed(12.0, 2.0)
	_reset()
	Input.action_press("left")
	var yaw: Array = []
	t = 0.0
	while t < 3.0:
		await _tick()
		t += get_physics_process_delta_time()
		yaw.append(car.angular_velocity.y)
	var ymax: float = yaw.max()
	var yend: float = yaw.slice(-20).reduce(func(a, b): return a + b) / 20.0
	var t90 := 0.0
	for i in yaw.size():
		if yaw[i] >= 0.9 * yend:
			t90 = i * get_physics_process_delta_time()
			break
	_say("step steer", "yaw %.2f rad/s (peak %.2f, overshoot %.0f%%) t90 %.2fs slip %.1f deg roll %.1f deg lat %.1f m/s2 v %.1f" % [yend, ymax, (ymax / maxf(yend, 0.01) - 1.0) * 100.0, t90, rec.slip, rec.roll, rec.lat, car.forward_speed()])
	Input.action_release("left")
	_reset()
	var settle := -1.0
	var flips := 0
	var last := signf(car.angular_velocity.y)
	t = 0.0
	while t < 3.0:
		await _tick()
		t += get_physics_process_delta_time()
		var y := car.angular_velocity.y
		if signf(y) != last and absf(y) > 0.03:
			flips += 1
			last = signf(y)
		if settle < 0.0 and absf(y) < 0.04:
			settle = t
	_say("let go", "straight after %.2fs, yaw sign flips %d, roll swing %.2f deg" % [settle, flips, rec.roll_sw])
	# slalom
	await _hold_speed(11.0, 2.0)
	_reset()
	for k in 6:
		Input.action_release("left" if k % 2 else "right")
		Input.action_press("right" if k % 2 else "left")
		await _secs(1.1, true)
	Input.action_release("left")
	Input.action_release("right")
	_say("slalom", "slip %.1f deg roll %.1f deg lat %.1f m/s2 jerk %.1f v %.1f" % [rec.slip, rec.roll, rec.lat, rec.jerk, car.forward_speed()])
	await _secs(2.0)
	# coast
	await _hold_speed(10.0, 2.0)
	Input.action_release("forward")
	_reset()
	var c0: float = car.forward_speed()
	await _secs(2.0, true)
	var c2: float = car.forward_speed()
	var stop_t := 2.0
	while car.forward_speed() > 0.05 and stop_t < 40.0:
		await _tick()
		stop_t += get_physics_process_delta_time()
	_say("coast", "%.1f -> %.1f m/s in 2 s, stopped after %.1fs, peak jerk %.1f m/s3" % [c0, c2, stop_t, rec.jerk])
	# hard stop
	await _hold_speed(14.0, 3.0)
	Input.action_release("forward")
	_reset()
	var p0 := car.global_position
	Input.action_press("back")
	t = 0.0
	while car.forward_speed() > 0.1 and t < 8.0:
		await _tick()
		t += get_physics_process_delta_time()
	var dist := p0.distance_to(car.global_position)
	var dive: float = rec.pitch
	Input.action_release("back")
	_reset()
	await _secs(2.0, true)
	_say("brake", "from 14 m/s: %.1f m in %.2fs, dive %.1f deg, then pitch swing %.2f deg, rolled %.2f m after" % [dist, t, dive, rec.pitch_sw, p0.distance_to(car.global_position) - dist])
	Engine.time_scale = 1.0
	get_tree().quit()


func _say(what: String, s: String) -> void:
	print("LAB %-11s %s" % [what, s])


func _reset() -> void:
	rec = {"jerk": 0.0, "jerk_v": 0.0, "slip": 0.0, "roll": 0.0, "lat": 0.0, "pitch": 0.0, "pitch_lo": 99.0, "pitch_hi": -99.0, "roll_lo": 99.0, "roll_hi": -99.0, "pitch_sw": 0.0, "roll_sw": 0.0}
	_a_prev = INF


func _tick() -> void:
	await get_tree().physics_frame
	var dt := get_physics_process_delta_time()
	var b := car.global_basis
	var v := car.linear_velocity
	var a := (v - _v_prev) / dt
	_v_prev = v
	var along := -b.z.dot(a)
	if _a_prev != INF:
		var j := absf(along - _a_prev) / dt * 0.25   # smoothed over ~4 ticks below
		if j > rec.jerk:
			rec.jerk = j
			rec.jerk_v = car.forward_speed()
	_a_prev = lerpf(along, _a_prev, 0.75) if _a_prev != INF else along
	rec.lat = maxf(rec.lat, absf(b.x.dot(a)))
	if v.length() > 3.0:
		rec.slip = maxf(rec.slip, rad_to_deg(absf(atan2(b.x.dot(v), -b.z.dot(v)))))
	var roll := rad_to_deg(asin(b.x.y))
	var pitch := rad_to_deg(asin(b.z.y))
	rec.roll = maxf(rec.roll, absf(roll))
	rec.pitch = maxf(rec.pitch, pitch)
	rec.pitch_lo = minf(rec.pitch_lo, pitch)
	rec.pitch_hi = maxf(rec.pitch_hi, pitch)
	rec.roll_lo = minf(rec.roll_lo, roll)
	rec.roll_hi = maxf(rec.roll_hi, roll)
	rec.pitch_sw = rec.pitch_hi - rec.pitch_lo
	rec.roll_sw = rec.roll_hi - rec.roll_lo


func _secs(s: float, track := false) -> void:
	var t := 0.0
	while t < s:
		await _tick()
		t += get_physics_process_delta_time()


## Throttle on and off to sit near a speed, steering straight, then a moment to settle.
func _hold_speed(v: float, settle: float) -> void:
	var t := 0.0
	while t < 12.0:
		await _tick()
		t += get_physics_process_delta_time()
		if car.forward_speed() < v - 0.3:
			Input.action_press("forward")
		else:
			Input.action_release("forward")
		if absf(car.forward_speed() - v) < 0.4 and t > settle:
			break
	Input.action_press("forward", clampf(0.5, 0.0, 1.0))
	await _secs(0.5)
