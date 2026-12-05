extends VehicleBody3D
## The keeper's own car: a slow, forgiving drive. W/S throttle and brake (S reverses from a stop), A/D steer, E gets in and out.
## Soft suspension, grippy snow tyres, a low centre of mass and a speed-scaled steering angle keep it from spinning or tipping.

const TOP_SPEED := 14.0        ## m/s, 50 km/h
const REVERSE_SPEED := 4.0
const ENGINE := 1900.0          ## N per wheel at a standstill; fades to nothing at top speed
const BRAKE := 14.0
const STEER_MAX := 0.5         ## rad at a crawl
const STEER_RATE := 2.2        ## rad/s the wheel turns
const EXIT_SPEED := 2.0        ## m/s: slower than this and E gets you out

signal trip(dest: String)

var driving := false
var trips: Array = []       ## set by a scene: [{"to": "town", "at": Vector3}, ...]: F within 7 m of "at" drives on to "to"
var player: Node3D = null
var steer_in := 0.0
var _heading := 0.0
var _look := Vector2.ZERO   ## mouse look while driving: yaw, pitch around the car
var _look_idle := 0.0
var _base_y := 0.0
@onready var cam: Camera3D = $ChaseCam
@onready var _wheels: Array = [$FL, $FR, $BL, $BR]
@onready var _pivots: Array = ["WheelFL", "WheelFR", "WheelBL", "WheelBR"].map(func(n): return $Model.find_child(n))
@onready var _lights: Array = [$HeadlightL, $HeadlightR]


func _ready() -> void:
	add_to_group("interactables")
	add_to_group("player_car")
	cam.add_to_group("chase_cam")
	cam.top_level = true
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved every frame in _process already
	_set_lights(false)


func forward_speed() -> float:
	return -global_basis.z.dot(linear_velocity)


func prompt_for(p: Node3D) -> String:
	if driving or GameState.ui_open:
		return ""
	return "E: drive" if p.global_position.distance_to(global_position) < 3.4 else ""


func interact(p: Node3D) -> void:
	player = p
	driving = true
	p.process_mode = Node.PROCESS_MODE_DISABLED
	if "hands" in p and p.hands:
		p.hands.set_shown(false)   # the mittens would hang in the windscreen
	p.get_node("Shape").set_deferred("disabled", true)
	_heading = global_rotation.y
	cam.global_position = global_position + _cam_offset()
	_base_y = global_position.y
	cam.reset_physics_interpolation()
	cam.make_current()
	_set_lights(true)


func get_out() -> void:
	driving = false
	engine_force = 0.0
	brake = BRAKE
	_set_lights(false)
	var p := player
	p.global_position = to_global(Vector3(-1.5, 0.15, 0.2))   # the left door faces the road
	p.rotation.y = global_rotation.y
	p.velocity = Vector3.ZERO
	p.get_node("Shape").set_deferred("disabled", false)
	p.process_mode = Node.PROCESS_MODE_INHERIT
	if "hands" in p and p.hands:
		p.hands.set_shown(true)
	p.cam.make_current()
	player = null
	get_tree().call_group("hud", "show_prompt", "")


## where F would take you from here ("" if nowhere, or still moving)
func trip_dest() -> String:
	if driving and absf(forward_speed()) < EXIT_SPEED:
		for t in trips:
			if global_position.distance_to(t.at) < 7.0:
				return t.to
	return ""


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("trip") and trip_dest() != "":
		get_viewport().set_input_as_handled()
		trip.emit(trip_dest())
		return
	if driving and e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look.x = wrapf(_look.x - e.relative.x * 0.003, -PI, PI)
		_look.y = clampf(_look.y + e.relative.y * 0.003, -0.3, 0.9)
		_look_idle = 0.0
	if driving and e.is_action_pressed("interact") and absf(forward_speed()) < EXIT_SPEED:
		get_viewport().set_input_as_handled()
		get_out()


func _set_lights(on: bool) -> void:
	for l in _lights:
		l.visible = on


func _cam_offset() -> Vector3:
	var a := _heading + _look.x
	return Vector3(sin(a), 0, cos(a)) * 6.5 * cos(_look.y) + Vector3.UP * (2.6 + 6.5 * sin(_look.y))   # behind (+Z of the heading) and a little above


func _physics_process(dt: float) -> void:
	var v := forward_speed()
	if driving:
		var thr := Input.get_action_strength("forward")
		var back := Input.get_action_strength("back")
		var force := 0.0
		brake = 0.0
		if thr > 0.0 and v < TOP_SPEED:
			force = thr * ENGINE * clampf((1.0 - v / TOP_SPEED) * 2.5, 0.0, 1.0)   # full pull until about 60% of top speed
		if back > 0.0:
			if v > 0.6:
				brake = back * BRAKE
			elif v > -REVERSE_SPEED:
				force = -back * ENGINE * 0.6
		if thr == 0.0 and back == 0.0 and absf(v) < 0.8:
			brake = BRAKE * 0.5   # hold still on the slope
		engine_force = -force   # VehicleBody3D pushes toward +Z for a positive force; this car (like the model) faces -Z
		var target := Input.get_axis("right", "left") * STEER_MAX / (1.0 + absf(v) / 7.0)
		steering = move_toward(steering, target, STEER_RATE * dt)
		player.global_position = global_position   # the keeper rides along (the falling snow follows)
		get_tree().call_group("hud", "show_prompt", ("E: get out" + ("     F: drive to " + trip_dest() if trip_dest() != "" else "")) if absf(v) < EXIT_SPEED else "")
	else:
		engine_force = 0.0
		brake = BRAKE   # parked
		steering = move_toward(steering, 0.0, STEER_RATE * dt)
	for i in 4:   # the model's wheel pivots follow each wheel's suspension, steering and spin
		_pivots[i].transform = _wheels[i].transform


## The camera runs every rendered frame off the car's interpolated transform (the physics ticks alone made it stutter).
func _process(dt: float) -> void:
	if not driving:
		return
	var xf := get_global_transform_interpolated()
	_look_idle += dt   # let go of the mouse for a moment and the view swings back behind the car
	if _look_idle > 1.5:
		_look = _look.lerp(Vector2.ZERO, 1.0 - exp(-3.0 * dt))
	_heading = lerp_angle(_heading, xf.basis.get_euler().y, 1.0 - exp(-2.5 * dt))
	_base_y = lerpf(_base_y, xf.origin.y, 1.0 - exp(-6.0 * dt))   # only the car's own bumps and slopes are eased; mouse look is instant
	var focus := Vector3(xf.origin.x, _base_y, xf.origin.z)
	cam.global_position = focus + _cam_offset()
	cam.look_at(focus + Vector3(0, 1.2, 0))
