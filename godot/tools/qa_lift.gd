extends Node
## Dev check: `godot --path godot -- --road --qa-lift [--shot <dir>] [--hour 13]` plays the hitchhiker (road_lift.gd) through
## real keys: a resident is forced to wait today, the car pulls up beside them, E takes them aboard, they ride in the passenger
## seat and talk (the reply picked with 2), the car stops at the road's end by the town, they pay and get out; then a second one
## is driven past and shrugs. Prints each step ("QA ...") and a FAIL line for anything that did not happen; exits 1 on a fail.
## With --shot it saves lift_*.png: the hitchhiker and the sign, and close-ups of the passenger in the seat for clipping.
## Runs on the scratch save (--qa args).

var lift: RoadLift
var car: VehicleBody3D
var pl: Node3D
var fails := 0
var _dir := ""


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	_dir = a[a.find("--shot") + 1] if "--shot" in a else ""
	await get_tree().create_timer(2.5).timeout
	lift = get_parent()
	car = get_tree().get_first_node_in_group("player_car")
	pl = get_tree().get_first_node_in_group("player")
	await _run()
	print("QA lift done, %d failed" % fails)
	get_tree().quit(1 if fails else 0)


func _ok(c: bool, s: String) -> void:
	print("QA %s %s" % ["ok  " if c else "FAIL", s])
	fails += 0 if c else 1


func _wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout


func _tap(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(0.08)


## The car on the road at `at`, `lat` right of the centreline, facing the town, rolling at `speed`.
func _place(at: float, lat: float, speed := 0.0) -> void:
	var t: Vector3 = lift.road.tangent(at)
	car.global_transform = Transform3D(Basis.looking_at(t), lift._at(at, 0.0) + t.cross(Vector3.UP) * lat + Vector3.UP * 0.4)
	car.linear_velocity = t * speed
	car.angular_velocity = Vector3.ZERO


func _snap(n: String) -> void:
	if _dir == "":
		return
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir.path_join(n))


## A shot from the driver's seat, the head turned `look` (yaw, pitch: negative yaw looks right).
func _fp(n: String, look: Vector2) -> void:
	car._look = look
	car._look_idle = -100.0
	await _wait(0.4)
	await _snap(n)
	car._look_idle = 0.0


## A shot from a camera of its own at car-local `from` (or world, `world`), looking at `at`.
func _ext(n: String, from: Vector3, at: Vector3, world := false, fov := 50.0) -> void:
	if _dir == "":
		return
	var prev := get_viewport().get_camera_3d()
	var c := Camera3D.new()
	c.fov = fov
	c.near = 0.02
	lift.add_child(c)
	c.global_position = from if world else car.to_global(from)
	c.look_at(at if world else car.to_global(at))
	c.current = true
	await _snap(n)
	c.queue_free()
	if prev:
		prev.current = true


func _run() -> void:
	_ok(lift.s > 0.0 and not lift.who.is_empty(), "somebody waits today (forced): %s at %d m" % [lift.who.get("name", "?"), int(lift.s)])
	if lift.s <= 0.0:
		return
	car.interact(pl)   # in the game, E by the car
	await _wait(3.5)
	_place(lift.s - 6.0, 1.3)
	await _wait(1.5)
	_ok(lift.state == "wait" and lift.person != null, "they stand at the verge with the sign (%s)" % lift.state)
	var say := RoadLift.prompt(car, "")
	_ok(say.begins_with("E: give"), "stopped beside them, the prompt offers the lift (%s)" % say)
	await _fp("lift_1_wait_fp.png", Vector2(-0.45, 0.05))
	var p: Vector3 = lift.person.global_position
	var fwd: Vector3 = lift.person.global_basis.z.normalized()
	await _ext("lift_2_wait_close.png", p + fwd * 2.6 + Vector3.UP * 1.5, p + Vector3.UP * 1.2, true)
	var grip: Vector3 = lift.sign.global_position
	await _ext("lift_3_sign_close.png", grip + fwd * 0.9 + Vector3.UP * 0.25, grip + Vector3.UP * 0.22, true)
	await _tap(KEY_E)
	_ok(lift.state == "board", "E takes them aboard (%s)" % lift.state)
	await _wait(5.0)
	_ok(lift.state == "ride" and lift.person.get_parent() == car and lift.sign.get_parent() == car, "they sit in the passenger seat, the sign on the back seat (%s)" % lift.state)
	_ok(car.driving, "the keeper is still at the wheel")
	# close-ups of the seat for clipping: the driver's view, through the windscreen and the side window, the footwell, the back seat
	await _fp("lift_4_seat_fp.png", Vector2(-1.15, 0.2))
	await _fp("lift_5_seat_fp_ahead.png", Vector2(-0.35, 0.05))
	await _wait(2.0)   # the door shut behind them
	await _ext("lift_6_windscreen.png", Vector3(0.5, 1.5, -2.5), Vector3(0.36, 1.0, 0.35))
	await _ext("lift_7_side.png", Vector3(2.4, 1.5, 1.6), Vector3(0.36, 1.0, 0.3))
	await _ext("lift_8_legs.png", Vector3(-0.05, 0.95, 0.15), Vector3(0.38, 0.5, -0.12))
	await _ext("lift_9_back_seat.png", Vector3(0.1, 1.3, 0.75), Vector3(-0.3, 0.64, 1.05))
	await _ext("lift_10_close_head.png", Vector3(0.0, 1.15, 0.0), Vector3(0.36, 1.12, 0.45))
	# the conversation: lines go on by themselves; pick the second reply
	Engine.time_scale = 3.0
	var t := 0.0
	while not lift.convo.on and t < 10.0:
		await _wait(0.1)
		t += 0.1
	_ok(lift.convo.on, "they start talking")
	while lift.convo.opts == null and lift.convo.on and t < 60.0:
		await _wait(0.1)
		t += 0.1
	_ok(lift.convo.opts != null, "a reply is offered")
	Engine.time_scale = 1.0
	await _snap("lift_11_reply.png")
	await _tap(KEY_2)
	Engine.time_scale = 3.0
	while lift.convo.on and t < 120.0:
		await _wait(0.1)
		t += 0.1
	_ok(not lift.convo.on and not GameState.ui_open, "the talk ends by itself")
	# arriving: stopped at the road's end by the town
	var coins := int(GameState.g.coins)
	_place(lift.road.path_s[-1] - 3.0, 1.3)
	t = 0.0
	while lift.state != "out" and t < 40.0:
		await _wait(0.1)
		t += 0.1
	Engine.time_scale = 1.0
	_ok(lift.state == "out" and lift.person.get_parent() == lift, "in town they say goodbye and get out (%s)" % lift.state)
	_ok(lift.paid >= RoadLift.PAY.x and int(GameState.g.coins) == coins + lift.paid, "they pay %d coins (%d -> %d)" % [lift.paid, coins, int(GameState.g.coins)])
	_ok(int(GameState.g.get("liftDay", -1)) == DriveSeed.day(), "one lift a day: liftDay is today")
	await _wait(1.0)
	await _ext("lift_12_out.png", Vector3(2.6, 1.6, -3.5), Vector3(1.4, 1.0, 0.3))
	# another day, driven past: they shrug
	lift.plan(true)
	_place(lift.s - 60.0, 1.3)
	await _wait(1.0)
	_ok(lift.state == "wait", "a second one waits (%s)" % lift.state)
	_place(lift.s + 14.0, 1.3, 9.0)
	await _wait(0.4)
	_ok(lift.state == "shrug", "driven past, they shrug (%s)" % lift.state)
	await _ext("lift_13_shrug.png", lift.person.global_position + lift.person.global_basis.z.normalized() * 2.6 + Vector3.UP * 1.5, lift.person.global_position + Vector3.UP * 1.1, true)
	await _wait(2.5)
	_ok(lift.state == "left", "then they stand and watch the car go (%s)" % lift.state)
