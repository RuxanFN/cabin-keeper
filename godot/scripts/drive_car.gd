extends VehicleBody3D
## The keeper's own car: a slow, forgiving drive that still feels physical. W/S throttle and brake (S reverses from a stop),
## A/D steer, E gets in and out. Model: `keeper_car.glb` from `cabin-keeper/blender/build_car.py`.
## Soft springs (about 1.2 Hz) and a roll influence of .35 let the body lean in turns and dip under the brakes; the rear
## tyres grip a little less than the front, so the tail steps out on a hard turn, and `_catch_slide` stops it short of a spin.
## A three-speed box with a torque curve sets the pull; `rpm` (0 idle to 1 redline) and `gear` are there for an engine sound.

const TOP_SPEED := 14.0        ## m/s, 50 km/h
const REVERSE_SPEED := 4.0
const ENGINE := 2000.0          ## N per wheel at peak torque in first gear
const GEAR_TOP := [5.2, 9.8, 14.6]   ## m/s at redline in each gear
const GEAR_PULL := [1.0, 0.74, 0.56]
const SHIFT_TIME := 0.28        ## s with no drive while the gear changes (the nose lifts and settles)
const DRIVE_SPLIT := [0.44, 0.44, 0.56, 0.56]   ## per wheel FL FR BL BR: a rear-biased 4x4, x2 = the per-wheel share
const BRAKE := 22.0
const BRAKE_SPLIT := [1.2, 1.2, 0.8, 0.8]
const STEER_MAX := 0.52        ## rad at a crawl
const STEER_RATE := 2.0        ## rad/s the wheel turns
const WHEELBASE := 2.4
const SLIP_SOFT := 0.12        ## rad of body slip before the slide catch starts helping
const ANTI_ROLL := [9000.0, 11000.0]   ## N/m per axle (front, rear): keeps the lean to a few degrees; the stiffer rear lets the tail go first
const EXIT_SPEED := 2.0        ## m/s: slower than this and E gets you out
const DOOR_OPEN := -1.0        ## rad, DoorL swings out (rotation.y < 0)
const SND := "res://assets/sfx/car/"   ## tools/bake_car_sfx.py: engine loop, ignition, brake, door open and close

var driving := false
var player: Node3D = null
var gear := 1
var rpm := 0.0                 ## 0 idle .. 1 redline, for an engine sound
var braking := false
var _shift := 0.0
var _heading := 0.0
var _look := Vector2.ZERO   ## mouse look while driving: yaw, pitch around the car
var _look_idle := 0.0
var _cam_pos := Vector3.ZERO
@onready var cam: Camera3D = $ChaseCam
@onready var _wheels: Array = [$FL, $FR, $BL, $BR]
@onready var _pivots: Array = ["WheelFL", "WheelFR", "WheelBL", "WheelBR"].map(func(n): return $Model.find_child(n))
@onready var _lights: Array = [$HeadlightL, $HeadlightR]
@onready var _door: Node3D = $Model.find_child("DoorL")
var _engine: AudioStreamPlayer3D   ## the putter, pitched with the revs
var _one: AudioStreamPlayer3D      ## doors, ignition and brake squeaks
var _engine_on := 0.0              ## 0 off .. 1 running (fades in after the ignition)
var _squeak_t := 0.0
var _lens := {}
var _mounts: Array[Vector3] = []   ## each wheel's suspension mount, car-local   ## material name -> the duplicated lens materials that glow


func _ready() -> void:
	add_to_group("interactables")
	add_to_group("player_car")
	cam.add_to_group("chase_cam")
	for w in _wheels:
		_mounts.append(w.position)
	cam.top_level = true
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved every frame in _process already
	for mi in $Model.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # the low moon stretched its shadow into a black trail behind the car; SSAO still sets it on the road
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED   # imported meshes default to static GI: SDFGI baked the moving car in as a dark blot that trailed it at night
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if m and m.resource_name in ["Headlight", "Taillight"]:
				m = m.duplicate()
				mi.set_surface_override_material(s, m)
				_lens.get_or_add(m.resource_name, []).append(m)
	_set_lights(false)
	_engine = AudioStreamPlayer3D.new()
	var st := load(SND + "engine.wav") as AudioStreamWAV
	if st:
		st = st.duplicate()
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_end = roundi(st.get_length() * st.mix_rate)
	_engine.stream = st
	_one = AudioStreamPlayer3D.new()
	for p in [_engine, _one]:
		p.bus = "SFX"
		p.unit_size = 6.0
		add_child(p)


func _sound(n: String, db := 0.0) -> void:
	_one.stream = load(SND + n + ".wav")
	_one.volume_db = db
	_one.play()


## The engine bed: quiet at idle, louder and higher with the revs and the throttle, fading out when switched off.
func _engine_sound(dt: float) -> void:
	var want := 1.0 if driving and _engine_on > 0.0 else 0.0
	_engine_on = move_toward(_engine_on, want, dt * (1.5 if want > 0.0 else 2.5)) if _engine_on > 0.0 or want > 0.0 else 0.0
	if _engine_on <= 0.001:
		if _engine.playing:
			_engine.stop()
		return
	if not _engine.playing:
		_engine.play()
	var thr := Input.get_action_strength("forward") if driving else 0.0
	_engine.pitch_scale = 0.85 + rpm * 0.95
	_engine.volume_db = linear_to_db(_engine_on * (0.45 + 0.35 * rpm + 0.2 * thr))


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
	_cam_pos = global_position + _cam_offset() + Vector3.UP * 1.2
	cam.global_position = _cam_pos
	cam.make_current()
	gear = 1
	_set_lights(true)
	_swing_door()
	_engine_on = 0.0
	get_tree().create_timer(0.9).timeout.connect(func():
		if driving:
			_sound("ignition")
			get_tree().create_timer(0.85).timeout.connect(func(): if driving: _engine_on = 0.01))


func get_out() -> void:
	driving = false
	braking = false
	_set_engine(0.0)
	_set_brake(BRAKE)
	_set_lights(false)
	_swing_door()   # the engine fades out in _engine_sound
	var p := player
	p.global_position = to_global(Vector3(-1.6, 0.15, 0.55))   # beside the driver's door, behind its open edge
	p.rotation.y = global_rotation.y
	p.velocity = Vector3.ZERO
	p.get_node("Shape").set_deferred("disabled", false)
	p.process_mode = Node.PROCESS_MODE_INHERIT
	if "hands" in p and p.hands:
		p.hands.set_shown(true)
	p.cam.make_current()
	player = null
	get_tree().call_group("hud", "show_prompt", "")


## The driver's door swings open and shuts again behind the keeper.
func _swing_door() -> void:
	if not _door:
		return
	_sound("door_open", -4.0)
	var tw := create_tween()
	tw.tween_property(_door, "rotation:y", DOOR_OPEN, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.45)
	tw.tween_property(_door, "rotation:y", 0.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): _sound("door_close", -2.0))


func _unhandled_input(e: InputEvent) -> void:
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
	for m in _lens.get("Headlight", []):
		m.emission_enabled = on
		m.emission = Color(1, 0.93, 0.75)
		m.emission_energy_multiplier = 2.5
	_tail_glow()


func _tail_glow() -> void:
	var e := 3.0 if braking else (0.8 if driving else 0.0)
	for m in _lens.get("Taillight", []):
		m.emission_enabled = e > 0.0
		m.emission = Color(1, 0.15, 0.1)
		m.emission_energy_multiplier = e
	$TailGlow.light_energy = 0.6 if braking else 0.0   # only the brake lights throw a glow on the snow


func _set_engine(f: float) -> void:
	for i in 4:   # VehicleBody3D pushes toward +Z for a positive force; this car (like the model) faces -Z
		_wheels[i].engine_force = -f * DRIVE_SPLIT[i] * 2.0


func _set_brake(b: float) -> void:
	for i in 4:
		_wheels[i].brake = b * BRAKE_SPLIT[i]


func _cam_offset() -> Vector3:
	var a := _heading + _look.x
	return Vector3(sin(a), 0, cos(a)) * 6.5 * cos(_look.y) + Vector3.UP * (2.6 + 6.5 * sin(_look.y))   # behind (+Z of the heading) and a little above


## 0.72 at idle, a peak near half revs, tailing off to the redline.
static func torque(r: float) -> float:
	return 0.72 + 0.9 * r - 0.85 * r * r


func _gearbox(v: float, thr: float, dt: float) -> float:
	_shift = maxf(0.0, _shift - dt)
	var r := clampf(v / GEAR_TOP[gear - 1], 0.0, 1.0)
	if gear < 3 and r > 0.93 and thr > 0.0:
		gear += 1
		_shift = SHIFT_TIME
	elif gear > 1 and v < GEAR_TOP[gear - 2] * 0.62:
		gear -= 1
	r = clampf(v / GEAR_TOP[gear - 1], 0.0, 1.0)
	rpm = lerpf(rpm, maxf(0.12, r if thr > 0.0 or v > 0.5 else 0.12), 1.0 - exp(-8.0 * dt))
	if _shift > 0.0 or thr <= 0.0:
		return 0.0
	var top := 1.0 - smoothstep(TOP_SPEED - 1.5, TOP_SPEED, v)
	return thr * ENGINE * GEAR_PULL[gear - 1] * torque(r) * top


## Anti-roll bars: the more compressed wheel of an axle lifts its side and the other side is pulled down.
func _anti_roll() -> void:
	for a in 2:
		var l: VehicleWheel3D = _wheels[a * 2]
		var r: VehicleWheel3D = _wheels[a * 2 + 1]
		if not (l.is_in_contact() or r.is_in_contact()):
			continue
		var f: float = (l.position.y - r.position.y) * ANTI_ROLL[a]   # a wheel rides higher on the car when its spring is squeezed
		var up := global_basis.y
		apply_force(up * f, global_basis * _mounts[a * 2])
		apply_force(-up * f, global_basis * _mounts[a * 2 + 1])


## Snow tyres let the tail step out on a hard turn; past SLIP_SOFT this eases the yaw back toward what the front wheels
## ask for and pulls the travel toward the nose, so a slide is a little drift, never a spin.
func _catch_slide(v: float) -> void:
	if absf(v) < 2.5:
		return
	var lat := global_basis.x.dot(linear_velocity)
	var slip := atan2(lat, absf(v))
	var over := absf(slip) - SLIP_SOFT
	if over <= 0.0:
		return
	var want := v * tan(steering) / WHEELBASE
	var excess := angular_velocity.y - want
	var k := clampf(over / 0.15, 0.0, 1.0)
	apply_torque(Vector3.UP * -excess * 1600.0 * 5.0 * k)
	apply_central_force(-global_basis.x * lat * mass * 0.9 * k)


func _physics_process(dt: float) -> void:
	var v := forward_speed()
	if driving:
		var thr := Input.get_action_strength("forward")
		var back := Input.get_action_strength("back")
		var force := 0.0
		var b := 0.0
		if thr > 0.0 and v > -0.5:
			force = _gearbox(v, thr, dt)
		else:
			_gearbox(maxf(v, 0.0), 0.0, dt)
		if thr > 0.0 and v < -0.5:
			b = thr * BRAKE   # W while rolling back brakes first
		if back > 0.0:
			if v > 0.6:
				b = back * BRAKE
			elif v > -REVERSE_SPEED:
				force = -back * ENGINE * 0.6
		if thr == 0.0 and back == 0.0 and absf(v) < 0.8:
			b = BRAKE * 0.5   # hold still on the slope
		_set_engine(force)
		_set_brake(b)
		var was := braking
		braking = b > BRAKE * 0.6 and absf(v) > 0.3
		if braking != was:
			_tail_glow()
		_squeak_t = maxf(0.0, _squeak_t - dt)
		if braking and not was and absf(v) > 3.0 and _squeak_t <= 0.0:
			_sound("brake", -6.0 + 4.0 * clampf(absf(v) / TOP_SPEED, 0.0, 1.0))   # a soft squeak, louder from speed
			_squeak_t = 1.2
		var target := Input.get_axis("right", "left") * STEER_MAX / (1.0 + absf(v) / 8.0)
		steering = move_toward(steering, target, STEER_RATE * dt)
		_catch_slide(v)
		player.global_position = global_position   # the keeper rides along (the falling snow follows)
		get_tree().call_group("hud", "show_prompt", "E: get out" if absf(v) < EXIT_SPEED else "")
	else:
		_set_engine(0.0)
		_set_brake(BRAKE)   # parked
		rpm = 0.0
		steering = move_toward(steering, 0.0, STEER_RATE * dt)
	_anti_roll()
	_engine_sound(dt)
	for i in 4:   # the model's wheel pivots follow each wheel's suspension, steering and spin
		_pivots[i].transform = _wheels[i].transform


## The camera runs every rendered frame off the car's interpolated transform (the physics ticks alone made it stutter).
## It trails on a soft spring and stays level, so the body's lean and dive show against the horizon.
func _process(dt: float) -> void:
	if not driving:
		return
	var xf := get_global_transform_interpolated()
	_look_idle += dt   # let go of the mouse for a moment and the view swings back behind the car
	if _look_idle > 1.5:
		_look = _look.lerp(Vector2.ZERO, 1.0 - exp(-3.0 * dt))
	var fwd := -xf.basis.z
	_heading = lerp_angle(_heading, atan2(-fwd.x, -fwd.z), 1.0 - exp(-2.5 * dt))
	_cam_pos = _cam_pos.lerp(xf.origin + _cam_offset(), 1.0 - exp(-6.0 * dt))
	cam.global_position = _cam_pos
	var vel := Vector3(linear_velocity.x, 0, linear_velocity.z)
	cam.look_at(xf.origin + Vector3(0, 1.1, 0) + vel * 0.12)
	cam.fov = lerpf(cam.fov, 65.0 + 6.0 * clampf(vel.length() / TOP_SPEED, 0.0, 1.0), 1.0 - exp(-2.0 * dt))
