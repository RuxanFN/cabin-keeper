extends VehicleBody3D
## The keeper's own car: a slow, forgiving drive that still feels physical. W/S throttle and brake (S reverses from a stop),
## A/D steer, E gets in and out. Model: `keeper_car.glb` from `cabin-keeper/blender/build_car.py`.
## Soft springs (about 1.2 Hz) and a roll influence of .35 let the body lean in turns and dip under the brakes; the rear
## tyres grip a little less than the front. The drive is eased for keys: the pedals ramp (`THR_UP`), the wheel eases in and
## self-centres, the lock shrinks with speed to what snow tyres can carry (`steer_lock`, `A_LAT`), gear changes dip the pull
## instead of cutting it, and a stability assist (`_catch_slide`) holds the turn to what the wheels ask: no overshoot, no
## fishtail when the wheel comes back. `-- --drive-lab` prints the handling in numbers (tools/drive_lab.gd).
## The view: from the driver's seat (car_cockpit.gd, the default) or the chase camera behind; V swaps them (`g.carView`).
## Getting in, the camera goes from the keeper's eyes in past the open door to the seat; getting out, back again.
## A three-speed box with a torque curve sets the pull; `rpm` (0 idle to 1 redline) and `gear` pitch the engine sound.
## While the engine runs the tailpipe (`Exhaust`) breathes ChimneySmoke puffs in the cold; the tyres press tracks into
## any ground snow in the world: the yard, the road's banks and hillside, the village lane, the town (SnowTrails.is_snow).

const TOP_SPEED := 28.0        ## m/s where the pull is gone: it fades over the last 1.5, against the drag (linear_damp .06) the car settles at 60 mph (Kevin 2026-12-13: a gentler pull that keeps building, not a sprint into a wall at 50 km/h)
const REVERSE_SPEED := 4.0
const ENGINE := 1400.0          ## N per wheel at peak torque in first gear
const GEAR_TOP := [9.5, 18.0, 28.6]   ## m/s at redline in each gear
const GEAR_PULL := [1.0, 0.74, 0.56]
const SHIFT_TIME := 0.45        ## s the drive eases off and back while the gear changes (a dip, not a lurch)
const SHIFT_DIP := 0.55         ## share of the pull left at the bottom of a shift
const DRIVE_SPLIT := [0.44, 0.44, 0.56, 0.56]   ## per wheel FL FR BL BR: a rear-biased 4x4, x2 = the per-wheel share
const BRAKE := 64.0            ## (was 50 with the old, heavier drag): about 27 m to stop from 50 km/h
const ENGINE_BRAKE := 8.0      ## brake off the throttle: the drag is light enough for 60 mph, so this makes a coast slow her like before
const BRAKE_SPLIT := [1.2, 1.2, 0.8, 0.8]
const STEER_MAX := 0.64        ## rad at a crawl (Kevin: tighter than the old .52 for the village lane's hairpins, not as sharp as .72)
const STEER_RATE := 3.0        ## share of full lock per second the wheel turns, at most
const STEER_IN := 3.5          ## 1/s: A/D ramps in, so the wheel eases into a turn instead of jumping
const STEER_OUT := 5.0         ## 1/s: letting go, the wheel comes back a little quicker (self-centring)
const STEER_EASE := 7.0        ## 1/s: the wheel slows as it nears where it is going, instead of stopping dead
const A_LAT := 6.5             ## m/s2 the snow tyres hold in a bend: at speed the lock shrinks to what they can carry
const YAW_K := 3.5             ## 1/s how firmly the stability assist pulls the turn to what the front wheels ask
const I_YAW := 1900.0          ## kg m2, the body's turning inertia (1100 kg over 4.4 x 1.9 m)
const THR_UP := 1.8            ## 1/s the throttle opens (a key is all or nothing; the foot is not)
const THR_DOWN := 5.0
const BRAKE_UP := 4.0          ## 1/s the brake bites in
var steer_prev := 0.0          ## steering at the last physics tick
var wheel := 0.0               ## the steering wheel, -1..1 of full lock: what the driver asks (the cabin draws it)
var wheel_prev := 0.0          ## wheel at the last physics tick: the cabin draws the wheel between the two (car_cockpit._steer)
var _steer_in := 0.0
var _thr := 0.0                ## the pedals as the foot has them, eased from the keys
var _back := 0.0
const WHEELBASE := 2.9
const SLIP_SOFT := 0.12        ## rad of body slip before the slide catch starts helping
const ANTI_ROLL := [14000.0, 16000.0]   ## N/m per axle (front, rear): keeps the lean to a few degrees; the stiffer rear lets the tail go first
const EXIT_SPEED := 2.0        ## m/s: slower than this and E gets you out
const TRACK_STEP := 0.2         ## m a tyre rolls between presses into the snow (each presses the whole way from the last)
const FUEL_PER_M := 0.00004   ## share of the tank per metre: about 25 km on a full one, so a town trip shows on the gauge
const FUEL_LOW := 0.08        ## the gauge never drops below this: the keeper never runs dry (a forgiving drive)
const SND := "res://assets/sfx/car/"   ## tools/bake_recorded_sfx.py: engine and idle loops, ignition, brake, door and hood

var driving := false
var _stepped := false            ## out of the seat's view for a moment (step_back)
var held := false                ## the garage's list is up over the wheel: she stays put (garage.gd)
var player: Node3D = null
var _exempt: PhysicsBody3D = null   ## the keeper, ignored by the car's physics from getting in until clear of it after getting out
var _clear_t := 0.0                 ## s the keeper has stood clear of the car since getting out
var gear := 1
var rpm := 0.0                 ## 0 idle .. 1 redline, for an engine sound
var braking := false
var _shift := 0.0
var _heading := 0.0
var _look := Vector2.ZERO   ## mouse look while driving: yaw, pitch around the car
var _look_idle := 0.0
var _cam_pos := Vector3.ZERO
var _arm := 1.0               ## how far out along its arm the camera sits (pulled in by a bank between it and the car)
var _vel_s := Vector3.ZERO   ## the car's ground velocity, smoothed per frame for the camera
@onready var cam: Camera3D = $ChaseCam
@onready var _wheels: Array = [$FL, $FR, $BL, $BR]
@onready var _pivots: Array = ["WheelFL", "WheelFR", "WheelBL", "WheelBR"].map(func(n): return $Model.find_child(n))
@onready var _lights: Array = [$HeadlightL, $HeadlightR]
@onready var _door: Node3D = $Model.find_child("DoorL")
var seat: Usable               ## "E: drive", anywhere on the cabin
var parts: CarParts            ## hood, glass and wipers, cargo, plates, lights at dusk (car_parts.gd)
var dents: CarDents            ## crash damage and what a crash throws about (car_dents.gd, crash_fx.gd)
var trip: CarTrip              ## horn, radio, rattles, sticky door, breakdowns (car_trip.gd)
var cockpit: CarCockpit        ## the driver's seat: wheel, mittens, dials, the first-person head (car_cockpit.gd)
var lamps: CarLamps            ## F headlights, Z/C indicators (car_lamps.gd)
var trunk: CarTrunk            ## the tailgate and what is in the bed (car_trunk.gd)
var brush: CarBrush            ## the snow brush on the door, and the car's snow it sweeps (car_brush.gd)
var thermos: CarThermos        ## the cocoa thermos in the cup holders (car_thermos.gd)
var cat: CarCat                ## Biscuit when she rides along (car_cat.gd)
var trinkets: CarTrinkets      ## the dash trinket (car_trinkets.gd)
var view_fp := true            ## from the driver's seat (V swaps to the chase camera)
var _blend := {}               ## getting in or out ({out}: which), empty when neither: `climb` has the camera, the door and the arms
var window: CarWindow          ## the driver's, wound down with G (car_window.gd)
var climb: CarClimb            ## ... and how that goes (car_climb.gd)
var lights_on := false
var _shade_in := false         ## seen from inside: it shades its own cabin
var _casts := 0                ## its meshes throw shadows now: 1 all of them, 2 those seen from the seat
var _bulk: MeshInstance3D      ## the shadow of BULK
var drive_k := 1.0             ## a stall makes it 0, a flat tyre less than 1
var _engine: EngineSynth          ## the engine and the wind: rev loops blended by rpm (engine_synth.gd)
var _one: AudioStreamPlayer3D      ## the doors
var _key: AudioStreamPlayer3D      ## the ignition
var _brk: AudioStreamPlayer3D      ## the brakes, faded out when you let go
var _roll_snow: AudioStreamPlayer3D   ## the tyres crunching over packed snow (tools/bake_eleven_sfx.py)
var _roll_road: AudioStreamPlayer3D   ## ...and hissing on wet asphalt
var _on_snow := 0.0               ## eased share of the wheels on snow (0 all on asphalt or boards, 1 all on snow)
var _grounded := 0.0              ## eased share of the wheels touching anything
var _engine_on := 0.0              ## 0 off .. 1 running (fades in after the ignition)
var _lens := {}
var _puffs: ChimneySmoke   ## exhaust breath in the cold, lit by the tail lights
var _chug := 0.0
const WARM := 12   ## looks round the cabin while it is warmed
var _track_at: Array[Vector2] = [Vector2.INF, Vector2.INF, Vector2.INF, Vector2.INF]   ## each tyre's last press
var _track_s: Array[float] = [0.0, 0.0, 0.0, 0.0]   ## how far each tyre has rolled on snow (its tread bars run on from there)
var _mounts: Array[Vector3] = []   ## each wheel's suspension mount, car-local
var chassis: CarChassis            ## the axles, springs, dampers and shafts underneath (car_chassis.gd)
var tug := 0.0                     ## rad the road pulls the steering this tick (slush, puddles, ice): the wheel and the mittens show it
var surface: Array[String] = ["", "", "", ""]   ## the road patch under each wheel (road_patches.gd): "", ice, slush, puddle
var _tug_want := 0.0
var _slip0: Array[float] = []      ## each tyre's own grip (drive_car.tscn), before ice or a flat takes some off
var _patches: Node                 ## RoadPatches on the road, while it is streamed in
var _spray: Array[GPUParticles3D] = []   ## one per wheel: slush and water thrown up from the tyre   ## material name -> the duplicated lens materials that glow


## The first night they still hang by the door (wake.gd).
static func no_keys() -> bool:
	return Wake.on() and not Wake.did("keys")


func _ready() -> void:
	add_to_group("player_car")
	seat = Usable.new()
	seat.radius = 3.4
	seat.label = func(): return "" if driving or GameState.ui_open or parts.hood_open else (CarBrush.SWEEP if CarBrush.in_hand() else "Get the keys by the door" if no_keys() else "E: drive")   # you can't see the road past an open hood
	seat.used.connect(func(p): if not CarBrush.in_hand() and not no_keys(): interact(p))
	add_child(seat)
	seat.cover(self, AABB(Vector3(-1.0, 0.3, -0.58), Vector3(2.0, 1.5, 1.44)))   # the doors, windows and roof, either side
	cam.add_to_group("chase_cam")
	for w in _wheels:
		_mounts.append(w.position)
		_slip0.append(w.wheel_friction_slip)
	cam.top_level = true
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved every frame in _process already
	CarShine.dress(self, $Model, ["Cabin", "Lining", "DoorLCard", "DoorRCard", "SteerWheelMesh", "TurnStalkMesh"])   # before the lenses are copied below
	CarShine.shade(self)
	add_child(CarShine.new())
	_make_bulk()
	for mi in $Model.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # by day it throws one (_shadow_step)
		if _named(mi, UNDER):
			mi.layers = CarShine.UNDER
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED   # imported meshes default to static GI: SDFGI baked the moving car in as a dark blot that trailed it at night
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if m and m.resource_name in ["Headlight", "Taillight"]:
				m = m.duplicate()
				mi.set_surface_override_material(s, m)
				_lens.get_or_add(m.resource_name, []).append(m)
	_set_lights(false)
	chassis = CarChassis.new(self, $Model)
	parts = CarParts.new()
	add_child(parts)
	trip = CarTrip.new()
	add_child(trip)
	cockpit = CarCockpit.new()
	add_child(cockpit)
	if _door:
		_door.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # turned every frame, with a hand on it
	climb = CarClimb.new()
	add_child(climb)
	window = CarWindow.new()
	add_child(window)
	lamps = CarLamps.new()
	add_child(lamps)
	dents = CarDents.new()
	add_child(dents)
	trunk = CarTrunk.new()
	add_child(trunk)
	brush = CarBrush.new()
	add_child(brush)
	thermos = CarThermos.new()
	add_child(thermos)
	cat = CarCat.new()
	add_child(cat)
	trinkets = CarTrinkets.new()
	trinkets.name = "CarTrinkets"
	add_child(trinkets)
	var ex: Node3D = $Model.find_child("Exhaust")
	if ex:
		_puffs = ChimneySmoke.make_puffs(2.4, 20.0, 0.35, 0.27, 0.5)
		_puffs.name = "Exhaust"
		(_puffs.process_material as ParticleProcessMaterial).direction = Vector3(0, 0.45, 1).normalized()   # Exhaust's +Z is out the back
		_puffs.emitting = false
		_puffs.windy = true
		Fx.vapor_mat(_puffs).set_shader_parameter("warm", Color(1.0, 0.1, 0.05))   # the tail lights' red on the young puffs (_exhaust)
		Fx.vapor_mat(_puffs).set_shader_parameter("soft", 0.12)
		ex.add_child(_puffs)
	_engine = EngineSynth.new()
	_engine.wagon = true
	_one = AudioStreamPlayer3D.new()
	_key = AudioStreamPlayer3D.new()
	# The listener passes within a metre of these sources during the entry animation.
	_one.max_db = -8.0
	_key.max_db = -8.0
	_brk = AudioStreamPlayer3D.new()
	_brk.stream = load(SND + "brake.wav")
	_brk.max_db = 8.0   # room above the 3 dB default cap for the quiet recording
	_roll_snow = _looped("roll_snow")
	_roll_road = _looped("roll_road")
	add_child(_engine)
	for p in [_one, _key, _brk, _roll_snow, _roll_road]:
		p.bus = "SFX"
		p.unit_size = 6.0
		add_child(p)
	for p in [_roll_snow, _roll_road]:
		p.volume_db = -80.0


func _looped(n: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	var st := load(SND + n + ".wav") as AudioStreamWAV
	if st:
		st = st.duplicate()
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_end = roundi(st.get_length() * st.mix_rate)
	p.stream = st
	return p


func _sound(n: String, db := 0.0, p: AudioStreamPlayer3D = null) -> void:
	p = p if p else _one
	p.stream = load(SND + n + ".wav")
	p.volume_db = db
	p.play()


## The engine bed (EngineSynth: a four-cylinder's loops blended by rpm, louder on the throttle, and the wind),
## fading out when switched off. The brakes: the recorded soft stop plays while you brake from speed and fades when you let go.
func _engine_sound(dt: float) -> void:
	var want := 1.0 if driving and _engine_on > 0.0 else 0.0
	_engine_on = move_toward(_engine_on, want, dt * (1.5 if want > 0.0 else 2.5)) if _engine_on > 0.0 or want > 0.0 else 0.0
	if _brk.playing:
		var bv := (0.6 + 0.4 * clampf(absf(forward_speed()) / 6.0, 0.0, 1.0)) if braking else 0.0   # the recording is quiet: keep it up to the stop
		_brk.volume_db = move_toward(_brk.volume_db, linear_to_db(maxf(bv * 2.2, 0.001)), dt * (60.0 if bv > 0.0 else 25.0))
		if _brk.volume_db < -45.0:
			_brk.stop()
	_engine.on = _engine_on
	if _engine_on <= 0.001:
		if _puffs:
			_puffs.emitting = false
		return
	_engine.rpm = rpm
	_engine.thr = Input.get_action_strength("forward") if driving else 0.0
	_engine.speed = absf(forward_speed())
	_engine.inside = driving and view_fp
	if _puffs:
		_exhaust(dt)


## The tailpipe in the cold: a cough as she starts, lazy chugging puffs at idle, a thick push on the throttle, and at speed thin
## wisps the wind tears away. After dusk the tail lights redden it, more while braking.
func _exhaust(dt: float) -> void:
	_puffs.emitting = _engine_on > 0.3
	_chug += dt * 9.0
	var push := maxf(_engine.thr, 1.0 if _engine_on < 1.0 else 0.0)
	var fast := clampf(_engine.speed / 14.0, 0.0, 1.0)
	_puffs.amount_ratio = lerpf(0.5, 0.85, push)
	_puffs.speed_scale = 1.0 + fast * 1.2
	var pm := _puffs.process_material as ParticleProcessMaterial
	var v := lerpf(0.4, 1.3, push) * (1.0 + 0.45 * sin(_chug) * (1.0 - push))
	pm.initial_velocity_min = v * 0.7
	pm.initial_velocity_max = v * 1.2
	var m := Fx.vapor_mat(_puffs)
	m.set_shader_parameter("tint", Color(0.86, 0.87, 0.92, lerpf(0.5, 0.55, push) * (1.0 - 0.4 * fast)))
	m.set_shader_parameter("warmth", (0.3 if braking else 0.08) * (1.0 - fast) if lights_on else 0.0)   # none at speed: strung out behind her it was red specks on the snow


## How full the tank is, 0..1 (`g.carFuel`): only the town's gas station fills it (gas_station.gd); FUEL_LOW keeps a little.
static func fuel() -> float:
	return float(GameState.g.get("carFuel", 1.0))


func forward_speed() -> float:
	return -global_basis.z.dot(linear_velocity)


## The driver's view drawn all the way round, mirror and mittens and all, while the loading screen covers it (loading_screen.gd): the graphics
## driver builds what it needs for a new view the first time it is drawn, and that was a freeze of over a second on getting in.
func warm(p: Node3D) -> void:
	var was := get_viewport().get_camera_3d()
	if driving or was == null or DisplayServer.get_name() == "headless":   # nothing is drawn there, and the wait for it never ends
		return
	cockpit.build_arms(p)
	cockpit.set_shown(true)
	_shade_cabin(true)
	cockpit.cam.make_current()
	for i in WARM:
		cockpit.cam.global_transform = cockpit.head(global_transform, Vector2.ZERO).rotated_local(Vector3.UP, TAU * i / WARM)
		cockpit._mirror_t = 0.0
		await RenderingServer.frame_post_draw
		if not is_inside_tree() or not is_instance_valid(was):
			return
	_shade_cabin(false)
	cockpit.set_shown(false)
	was.make_current()


func interact(p: Node3D) -> void:
	if _blend:
		return
	if trip.door_stuck():
		return
	for c in get_tree().get_nodes_in_group("cat"):
		if c.carried:   # on your shoulder as you get in: she takes the seat beside you
			load("res://scripts/car_cat.gd").try_board(c)
	player = p
	driving = true
	_exempt_from(p)   # the keeper rides at the car's centre: their capsule must never meet the hull
	p.process_mode = Node.PROCESS_MODE_DISABLED
	if "hands" in p and p.hands:
		p.hands.set_shown(false, true)   # the mittens would hang in the windscreen
	if "body" in p and p.body:
		p.body.own_eyes(true)   # it keeps its shadow until you are in (CarClimb)
	p.get_node("Shape").set_deferred("disabled", true)
	_heading = global_rotation.y
	_cam_pos = global_position   # the smoothed point the camera orbits (the car, a moment behind)
	_look = Vector2.ZERO
	_vel_s = Vector3.ZERO
	cam.global_position = _cam_pos + _cam_offset()
	view_fp = GameState.g.get("carView", "fp") != "chase"
	cockpit.build_arms(p)
	cockpit.set_shown(true)
	gear = 1
	_engine_on = 0.0
	_blend = {"out": false}
	_shade_cabin(true)
	climb.start_in(p)   # through your own eyes whichever view you drive in; that one takes over once you sit (_process)


## In the seat with the door shut (CarClimb).
func seated() -> void:
	cockpit.fog_up()
	_set_lights(CarParts.want_lights())
	trip.on_get_in()
	thermos.on_get_in()


func get_out() -> void:
	if _engine_on > 0.5 and cockpit.heat > 0.3:   # the warm engine ticks as it cools, slower and slower
		var at := 1.5
		for i in 7:
			get_tree().create_timer(at).timeout.connect(func():
				if not driving:
					Sfx.play("engine_tick", to_global(Vector3(0, 0.9, -1.4)), 1.0 - i * 0.1, 1.0, "SFX", 1.5))
			at += 0.7 + i * 0.6
	driving = false
	braking = false
	_set_engine(0.0)
	_set_brake(BRAKE)
	var p := player
	_clear_t = 0.0
	_blend = {"out": true, "p": p}
	cockpit.wiping = false
	cockpit.set_shown(true)
	_shade_cabin(true)
	climb.start_out(p)   # it puts the keeper beside the door; they walk again once they have shut it (_landed)
	player = null
	parts.wipers_on = false
	get_tree().call_group("hud", "show_prompt", "")
	get_tree().call_group("hud", "set_drive_ui", false)


## The key is turned back (CarClimb): everything it runs goes off. The engine fades out in _engine_sound.
func engine_off() -> void:
	trip.on_get_out()
	_set_lights(false)
	lamps.off()


## The car and the keeper ignore each other. Getting out, the keeper's capsule came back on while the physics server still
## had it at the car's centre (where it rides along), and the solver flung the car out of it: an unmovable body inside the hull.
func _steer_to(target: float, dt: float, v := 0.0) -> void:
	steer_prev = steering
	wheel_prev = wheel
	wheel = move_toward(wheel, lerpf(wheel, target, 1.0 - exp(-STEER_EASE * dt)), STEER_RATE * dt)
	steering = wheel * steer_lock(v) + tug


## The lock the front wheels get at this speed: all of STEER_MAX at a crawl, then only what the tyres can carry round
## (A_LAT), so a full turn of the wheel at speed is a firm bend, not a skid. The wheel in the cabin still turns all the way.
static func steer_lock(v: float) -> float:
	var s := absf(v)
	return minf(STEER_MAX / (1.0 + s / 14.0), atan(WHEELBASE * A_LAT * 1.6 / maxf(s * s, 0.01)))


func _exempt_from(p: Node3D) -> void:
	if p is PhysicsBody3D and _exempt != p:
		_end_exempt()
		_exempt = p
		_clear_t = 0.0
		add_collision_exception_with(p)
		p.add_collision_exception_with(self)


func _end_exempt() -> void:
	if _exempt and is_instance_valid(_exempt):
		remove_collision_exception_with(_exempt)
		_exempt.remove_collision_exception_with(self)
	_exempt = null


## Once the keeper is out and clear of the car's footprint, they collide again (you can't walk through it).
func _check_exempt() -> void:
	if _exempt == null or driving or _blend:
		return
	if not is_instance_valid(_exempt):
		_exempt = null
		return
	var l := to_local(_exempt.global_position)
	var clear := absf(l.x) > 1.3 or absf(l.z) > 2.5 or absf(l.y) > 2.5   # half width .96 and half length 2.0 with the mirrors and bumpers, plus the capsule
	_clear_t = _clear_t + get_physics_process_delta_time() if clear else 0.0
	if _clear_t > 0.3:   # a few ticks, so the physics server has the keeper where the node is
		_end_exempt()


## The way out is done: the keeper's own legs, eyes and mittens again.
func _landed(p: Node3D) -> void:
	_blend = {}
	climb.stop()
	cockpit.set_shown(false)
	_shade_cabin(false)
	if not is_instance_valid(p):
		return
	p.get_node("Shape").set_deferred("disabled", false)
	p.process_mode = Node.PROCESS_MODE_INHERIT
	if "body" in p and p.body:
		p.body.own_eyes(false)
	if "hands" in p and p.hands:
		p.hands.set_shown(true, true)
	if cockpit.cam.current:   # unless something else is showing by now
		p.cam.make_current()


func _set_view(fp: bool) -> void:
	if fp != view_fp:
		_look = Vector2.ZERO   # each view starts looking ahead: the chase camera goes all the way round, a head does not
	view_fp = fp
	GameState.g["carView"] = "fp" if fp else "chase"
	if not fp:   # the chase camera picks up behind the car, wherever it was left
		_heading = global_rotation.y
		_cam_pos = global_position
		_arm = 1.0
	(cockpit.cam if fp else cam).make_current()
	_shade_cabin(fp)


## First person shows no UI (Kevin): while the map or the garage's list is up you see her from behind, then you are back in your seat.
func step_back(on: bool) -> void:
	if on and view_fp and driving and not _stepped:
		_set_view(false)
		GameState.g["carView"] = "fp"   # still the view you picked
		_stepped = true
	elif not on and _stepped and not held:
		_stepped = false
		if driving and not _blend:
			_set_view(true)


## From inside, the roof and doors shade the cabin.
func _shade_cabin(on: bool) -> void:
	_shade_in = on
	_shadow_step()


const BULK_OFF := 0.012   ## m the car's shadow may be off by
const BULK := ["Body", "Cabin", "Chassis", "Lining"]   ## never move and never come off: one shadow between them, not 81 (one a surface, twice a frame)
const SLIGHT := ["Brush", "Shock", "Spring", "Knuckle", "TieRod", "Shaft", "Speed", "Fuel", "Cassette", "Freshener", "TurnStalk", "HeadLens", "HeadRing", "TailLens", "GateClip", "WinSeal"]   ## small, or under it: inside its shadow anyway
## From the seat these throw no shadow you could see: each surface of them was drawn again in both the moon's maps, 60 draws.
const OUTSIDE := ["Axle", "Wheel", "Spare", "Bumper", "GateMesh", "TailLamp", "LampL", "LampR", "Grille", "HoodPanel", "Handle", "QuarterPost", "DoorLCard", "DoorRCard", "DoorLTrim", "DoorRTrim"]
const UNDER := ["Axle", "Knuckle", "Shaft", "Shock", "Spring", "TieRod", "Chassis"]   ## the driver can't see them (CarCockpit)


static func _named(mi: Node, names: Array) -> bool:
	return names.any(func(n: String) -> bool: return String(mi.name).begins_with(n))


## BULK's solid surfaces as one mesh that is only ever drawn into shadow maps.
func _make_bulk() -> void:
	var at := PackedVector3Array()
	for n: String in BULK:
		var mi := $Model.find_child(n) as MeshInstance3D
		var xf := global_transform.affine_inverse() * mi.global_transform
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if m == null or m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				var a := mi.mesh.surface_get_arrays(s)
				var v: PackedVector3Array = xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
				for i: int in a[Mesh.ARRAY_INDEX]:
					at.append(v[i])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = at
	var weld := SurfaceTool.new()
	weld.create_from_arrays(arrays)
	weld.index()
	arrays = weld.commit_to_arrays()
	var lods := TripoSkin.lods_of(arrays)
	for off: float in lods:   # a shadow map's dot is about as wide: whole, it was 353,000 triangles in every split
		if off <= BULK_OFF and lods[off].size() < arrays[Mesh.ARRAY_INDEX].size():
			arrays[Mesh.ARRAY_INDEX] = lods[off]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_bulk = MeshInstance3D.new()
	_bulk.name = "Bulk"
	_bulk.mesh = mesh
	_bulk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_bulk.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_bulk.visible = false
	add_child(_bulk)


## While the sun is up the car throws a shadow. By night only from inside: the low moon stretched it into a black trail behind the car.
func _shadow_step() -> void:
	var on := _shade_in or NightSky.sun_now.y > 0.04
	var now := 2 if _shade_in else 1 if on else 0
	if now == _casts:
		return
	_casts = now
	_bulk.visible = on
	for mi in $Model.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name) in BULK or _named(mi, SLIGHT):
			continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on and not (_shade_in and _named(mi, OUTSIDE)) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _turn_look(rel: Vector2) -> void:
	_look.x -= rel.x * 0.003
	if view_fp:   # past the neck's limit the mouse would have to come all the way back before the view moved
		_look.x = cockpit.turn(_look.x)
	_look.y = clampf(_look.y + rel.y * 0.003 * (-1.0 if GameState.settings.get("invY", false) else 1.0), -0.3, 0.9)
	_look_idle = 0.0


func _unhandled_input(e: InputEvent) -> void:
	if driving and e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_turn_look(e.relative)
	if driving and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_V and not _blend and not _stepped:
		_set_view(not view_fp)
	if driving and e.is_action_pressed("interact") and absf(forward_speed()) < EXIT_SPEED and not _blend and not held:
		get_viewport().set_input_as_handled()
		if not RoadLift.pick_up(self):   # a hitchhiker beside the car climbs in, or the passenger talks on (road_lift.gd)
			get_out()


func _set_lights(on: bool) -> void:
	lights_on = on
	if lamps:
		lamps.beam(on)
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
	$TailGlow.visible = braking


func _set_engine(f: float) -> void:
	for i in 4:   # VehicleBody3D pushes toward +Z for a positive force; this car (like the model) faces -Z
		_wheels[i].engine_force = -f * drive_k * DRIVE_SPLIT[i] * 2.0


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
		if driving:
			Sfx.play("gear_catch", null, 0.85 if view_fp else 0.38)
	elif gear > 1 and v < GEAR_TOP[gear - 2] * 0.62:
		gear -= 1
	r = clampf(v / GEAR_TOP[gear - 1], 0.0, 1.0)
	rpm = lerpf(rpm, maxf(0.12, r if thr > 0.0 or v > 0.5 else 0.12), 1.0 - exp(-8.0 * dt))
	if thr <= 0.0:
		return 0.0
	var top := 1.0 - smoothstep(TOP_SPEED - 1.5, TOP_SPEED, v)
	var dip := 1.0
	if _shift > 0.0:   # the pull eases off and back through the change
		dip = lerpf(1.0, SHIFT_DIP, sin(PI * (1.0 - _shift / SHIFT_TIME)))
	return thr * ENGINE * GEAR_PULL[gear - 1] * torque(r) * top * dip


## Anti-roll bars: the more compressed wheel of an axle lifts its side and the other side is pulled down. Only with both
## wheels down: a wheel in the air hangs at full droop, and the bar's push then flung the body over onto the other side,
## over and over (the car bucked and tipped on Main Street, even standing still).
func _anti_roll() -> void:
	for a in 2:
		var l: VehicleWheel3D = _wheels[a * 2]
		var r: VehicleWheel3D = _wheels[a * 2 + 1]
		if not (l.is_in_contact() and r.is_in_contact()):
			continue
		var f: float = (l.position.y - r.position.y) * ANTI_ROLL[a]   # a wheel rides higher on the car when its spring is squeezed
		var up := global_basis.y
		apply_force(up * f, global_basis * _mounts[a * 2])
		apply_force(-up * f, global_basis * _mounts[a * 2 + 1])


## The stability assist, always on above a walk: it pulls the turn rate toward what the front wheels ask (never more than the
## tyres can carry), so a bend builds smoothly without overshoot and the car runs straight again when the wheel comes back,
## instead of fishtailing. Snow tyres still let the tail step out a little; past SLIP_SOFT the sideways travel bleeds back
## toward the nose, so a slide is a little drift, never a spin. On ice (less grip under the wheels) it helps less.
func _catch_slide(v: float) -> void:
	var s := absf(v)
	if s < 1.5 or not _wheels.any(func(w): return w.is_in_contact()):
		return
	var grip := 0.0
	for i in 4:
		grip += _wheels[i].wheel_friction_slip / _slip0[i] / 4.0
	var cap := A_LAT * 1.35 / s
	var want := clampf(v * tan(steering) / WHEELBASE, -cap, cap)
	var k := clampf((s - 1.5) / 3.0, 0.0, 1.0) * grip
	apply_torque(Vector3.UP * (want - angular_velocity.y) * I_YAW * YAW_K * k)
	var lat := global_basis.x.dot(linear_velocity)
	var over := absf(atan2(lat, s)) - SLIP_SOFT
	if over > 0.0:
		apply_central_force(-global_basis.x * lat * mass * 0.9 * clampf(over / 0.15, 0.0, 1.0) * grip)


var _safe := Transform3D()   ## the last spot the car stood on all four wheels, upright (_net)
var _safe_t := 0.0
var _has_safe := false
var _net_at := Vector3.ZERO
var _trail: Array[Transform3D] = []   ## where it drove well, on all four wheels, the newest last (unstuck)
const FALL_M := 25.0   ## fallen this far below _safe: off the world's edge or through a hole, put back
## Off the edge of the world or through a hole: the car is put back where it last stood, stopped.
func _net(dt: float) -> void:
	if freeze:   # sinking in the lake (lake_sink.gd)
		return
	if global_position.distance_to(_net_at) > 5.0:   # put somewhere by a script: forget the old spot
		_has_safe = false
		_trail.clear()
	_net_at = global_position
	_safe_t -= dt
	if _safe_t <= 0.0 and _grounded > 0.9 and global_basis.y.y > 0.9:
		_safe_t = 0.5
		_safe = global_transform
		_has_safe = true
		if _trail.is_empty() or absf(forward_speed()) > 2.0 and _trail[-1].origin.distance_to(global_position) > 3.0:
			_trail.append(global_transform)
			if _trail.size() > 60:
				_trail.pop_front()
	if _has_safe and linear_velocity.y < -10.0 and global_position.y < _safe.origin.y - FALL_M:   # falling, not put somewhere lower by a script
		_put(_safe)


func _put(at: Transform3D) -> void:
	global_transform = at.translated(Vector3.UP * 0.6)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reset_physics_interpolation()
	_net_at = global_position


## The pause menu's Unstuck at the wheel: back along the way it came, to where it last drove well and nothing stands now. Again
## goes further back. The first spot stays, however near. False while the lake has it (lake_sink.gd puts it back itself).
func unstuck() -> bool:
	if freeze or _trail.is_empty():
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.95, 0.7, 4.6)
	q.shape = box
	q.collision_mask = collision_mask
	q.exclude = [get_rid(), player.get_rid()] if player else [get_rid()]
	var pick := 0
	for i in range(_trail.size() - 1, 0, -1):
		q.transform = _trail[i].translated_local(Vector3(0, 1.1, 0.25))
		if _trail[i].origin.distance_to(global_position) > 5.0 and get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			pick = i
			break
	_put(_trail[pick])
	_trail.resize(pick + 1)
	return true


func _physics_process(dt: float) -> void:
	var near := get_tree().get_first_node_in_group("player") as Node3D   # `player` is only whoever is driving
	if not driving and not freeze and near and near.global_position.distance_squared_to(global_position) > 3600.0 and linear_velocity.length_squared() < 0.09 and _grounded > 0.9:
		if not sleeping:
			sleeping = true   # parked and over 60 m off: no wheels to fit to the ground, nothing to hear. Setting the brake every tick kept her awake, creeping and simulated all day
		return
	_net(dt)
	var v := forward_speed()
	if driving and _engine_on > 0.0:
		GameState.g["carFuel"] = maxf(FUEL_LOW, fuel() - absf(v) * dt * FUEL_PER_M)
	if driving:
		var started := _engine_on > 0.0 and not held   # nothing moves until the ignition has caught (Christian)
		var thr_in := Input.get_action_strength("forward") if started else 0.0
		var back_in := Input.get_action_strength("back") if started else 0.0
		_thr = move_toward(_thr, thr_in, (THR_UP if thr_in > _thr else THR_DOWN) * dt)
		_back = move_toward(_back, back_in, (BRAKE_UP if back_in > _back else THR_DOWN) * dt)
		var thr := _thr if thr_in > 0.0 or _thr > 0.02 else 0.0
		var back := _back if back_in > 0.0 or _back > 0.02 else 0.0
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
			elif back_in > 0.0 and v > -REVERSE_SPEED:   # only while S is held: easing off after a stop never backs her up
				force = -back * ENGINE * 0.6
		if thr == 0.0 and back == 0.0 and v > 0.9:
			b = ENGINE_BRAKE
		if thr == 0.0 and back == 0.0 and absf(v) < 0.9:
			b = BRAKE * 0.5 * (1.0 - smoothstep(0.15, 0.9, absf(v)))   # hold still on the slope, caught gently as she rolls to a stop
		_set_engine(force)
		_set_brake(b)
		var was := braking
		braking = b > BRAKE * 0.6 and absf(v) > 0.3
		if braking != was:
			_tail_glow()
		if braking and not was and absf(v) > 2.0 and not _brk.playing:   # Christian's brake recording (lost in the first-person rework)
			_brk.volume_db = linear_to_db(0.5)
			_brk.play()
		var ax := Input.get_axis("right", "left")
		_steer_in = move_toward(_steer_in, ax, (STEER_IN if absf(ax) > absf(_steer_in) else STEER_OUT) * dt)
		_steer_to(_steer_in, dt, v)
		_catch_slide(v)
		player.global_position = global_position   # the keeper rides along (the falling snow follows)
		var say := "E: get out" if absf(v) < EXIT_SPEED and not view_fp else ""   # first person shows no UI
		say = RoadLift.prompt(self, say)   # stopped beside a hitchhiker (road_lift.gd)
		if trip.stalled:   # from the seat nothing else shows the engine is dead (car_trip.gd: a night stall)
			say = "Hold W: start" if trip._cranks < 3 else "E: get out"
		get_tree().call_group("hud", "show_prompt", "" if held else say, false)   # a click in the seat is a sip from the thermos
		get_tree().call_group("hud", "set_drive_ui", view_fp, not view_fp)
	else:
		_set_engine(0.0)
		_set_brake(BRAKE)   # parked
		rpm = 0.0
		_steer_in = 0.0
		_thr = 0.0
		_back = 0.0
		_steer_to(0.0, dt, v)
	_surfaces(dt, v)
	_anti_roll()
	_check_exempt()
	_engine_sound(dt)
	_tracks()
	_roll_sound(dt)
	_fit_wheels(dt)


## Godot's wheel ray starts a tyre radius above the mount but scales the hit by the shorter ray, so a VehicleWheel3D sits
## about 10 cm into the road; and its one ray under the hub misses a curb until the hub is over it. The model's wheel
## pivots keep each wheel's steering and spin, but their height comes from a fan of rays under the tyre's footprint: the
## hub rises to clear the highest of them, so the tyre rests on the road and rides up a curb's edge. Rays, not a shape
## sweep: the road trimeshes only collide from above with backface_collision, which shape casts ignore. The mounts sit
## at .38 (drive_car.tscn) so that with the ray's error the body rides at the model's height (hub .35 up, radius .38: the
## ground is 3 cm below the model's origin). The axles, springs and dampers then follow the hubs (car_chassis.gd).
const FIT_UP := 0.08   ## m above the mount the rays start: about as high as the tyre fits in its arch
const HUB_REST := 0.35 ## m up the hubs sit with the car standing on the flat (build_car.py HZ)
const DROOP := 0.10    ## m a hub may hang below where it rests: as far as the springs let an axle down
const FIT_ALONG := [-0.3, -0.15, 0.0, 0.15, 0.3]   ## m ahead of the hub each ray falls
const FIT_ACROSS := [-0.1, 0.1]                    ## m out along the axle
var _fit := PhysicsRayQueryParameters3D.new()


func _fit_wheels(dt: float) -> void:
	var hubs: Array[Transform3D] = []
	var space := get_world_3d().direct_space_state
	_fit.exclude = [get_rid()]
	_fit.collision_mask = collision_mask
	_fit.hit_back_faces = true
	var up := global_basis.y.normalized()
	for i in 4:
		var w: VehicleWheel3D = _wheels[i]
		var t := w.transform
		if t.basis.determinant() < 0.0:   # Godot hands out the wheel's basis mirrored: the letters on the tyres would read backwards
			t.basis.z = -t.basis.z
		var r := w.wheel_radius * 0.97   # the tread blocks may kiss the road
		var reach := w.wheel_rest_length + w.suspension_travel + FIT_UP + r
		var axle := w.global_basis.x.normalized()
		var ahead := axle.cross(up)
		var top: Vector3 = global_transform * (_mounts[i] + Vector3.UP * FIT_UP)
		var low := INF   # how far below the ray start the hub may go
		for f in FIT_ALONG:
			for s in FIT_ACROSS:
				_fit.from = top + ahead * f + axle * s
				_fit.to = _fit.from - up * reach
				var hit := space.intersect_ray(_fit)
				if hit:
					low = minf(low, up.dot(_fit.from - hit.position) - sqrt(r * r - f * f))
		if low < INF:
			t.origin = _mounts[i] + Vector3.UP * (FIT_UP - maxf(low, 0.0))
		t.origin.y = maxf(t.origin.y, HUB_REST - DROOP)
		hubs.append(t)
	chassis.fit(hubs, steering, (_wheels[2].get_rpm() + _wheels[3].get_rpm()) / 2.0 * TAU / 60.0, dt)
	for i in 4:
		_pivots[i].transform = hubs[i]


## Black ice, slush and puddles on the road (road_patches.gd), wheel by wheel: ice takes most of a tyre's grip, slush and
## water drag at the wheels in them (so a car with one side in it is pulled that way), and the steering is tugged with it.
## Going in, the tyre throws up spray and the mittens jolt on the rim (car_cockpit.jolt).
const ICE_GRIP := 0.3              ## share of a tyre's grip left on black ice
const DRAG := {"slush": 1.3, "puddle": 2.4}   ## m/s2 of drag per wheel in it, at speed
const GALE := 0.04                ## rad a blizzard's squall straight across the car turns the front wheels: you have to hold her on the road
const GALE_GRIP := 0.55            ## share of the tyres' grip left on a blizzard's fresh snow
const GALE_DRAG := 2.2             ## m/s2 its deepest snow holds her back at 8 m/s, and more the faster she goes; it comes and goes along the road
const GALE_SHOVE := 0.9            ## m/s2 a squall pushes the whole car sideways
const TUG := 0.07                  ## rad the steering is pulled at most

func _surfaces(dt: float, v: float) -> void:
	if _patches == null or not is_instance_valid(_patches):
		_patches = get_tree().get_first_node_in_group("road_patches")
	var pull := 0.0
	var spd := absf(v)
	var gale: bool = GameState.n.get("event", "") == "blizzard"
	for i in 4:
		var w: VehicleWheel3D = _wheels[i]
		var k := ""
		if _patches and w.is_in_contact():
			k = _patches.at(w.get_contact_point())
		w.wheel_friction_slip = _slip0[i] * (ICE_GRIP if k == "ice" else 1.0) * (GALE_GRIP if gale else 1.0) * (CarTrip.FLAT_SLIP if trip and trip.flat == i else 1.0)
		var left := i % 2 == 0   # FL, BL
		if k != surface[i] and k != "" and spd > 1.5:   # going in
			_enter_patch(i, k, spd, left)
		surface[i] = k
		if DRAG.has(k) and spd > 0.8:
			var f: float = DRAG[k] * clampf(spd / 8.0, 0.2, 1.4)
			apply_force(-linear_velocity.normalized() * mass * f * 0.25, global_basis * _mounts[i])
			pull += (1.0 if left else -1.0) * f / 2.6
	_tug_want = clampf(pull, -1.0, 1.0) * TUG * clampf(spd / 6.0, 0.0, 1.0)
	if gale and driving and spd > 0.8:
		var blow := Vector3(SkyLook.wind.x, 0.0, SkyLook.wind.y).normalized()
		_tug_want -= blow.dot(global_basis.x) * GALE * (0.45 + 0.55 * SkyLook.squall) * clampf(spd / 6.0, 0.0, 1.0)
		var deep := 0.5 + 0.5 * sin(global_position.x * 0.11) * cos(global_position.z * 0.09)
		apply_central_force(-linear_velocity.normalized() * mass * GALE_DRAG * deep * clampf(spd / 8.0, 0.2, 2.2))
		apply_central_force(global_basis.x * blow.dot(global_basis.x) * mass * GALE_SHOVE * SkyLook.squall * clampf(spd / 6.0, 0.0, 1.0))
		if view_fp and randf() < dt * (1.0 + 3.0 * SkyLook.squall):   # the wind buffets her
			cockpit.jolt(Vector3(randf_range(-0.008, 0.008), -0.003, 0.0) * clampf(spd / 6.0, 0.0, 1.0))
	tug = lerpf(tug, _tug_want, 1.0 - exp(-10.0 * dt))


func _enter_patch(i: int, k: String, spd: float, left: bool) -> void:
	var w: VehicleWheel3D = _wheels[i]
	var p := w.get_contact_point()
	var side := -1.0 if left else 1.0
	if k == "ice":
		Sfx.play("creak_small", p, 0.25, randf_range(1.3, 1.6))
		if driving and i < 2:
			cockpit.jolt(Vector3(-side * 0.004, 0.004, 0.0))   # the wheel goes light in your mittens
		return
	if _patches:
		_patches.splash(p)
	Sfx.play("lap" if k == "puddle" else "step_deep", p, clampf(spd / 10.0, 0.3, 1.0), randf_range(0.7, 0.85) if k == "slush" else randf_range(0.9, 1.1))
	if driving and i < 2:
		cockpit.jolt(Vector3(side * 0.012, -0.004, 0.008) * clampf(spd / 8.0, 0.4, 1.3))   # a sharp tug toward that side
	_throw(i, k, spd)


func _throw(i: int, k: String, spd: float) -> void:
	if _spray.is_empty():
		for j in 4:
			var pt := Fx.crumbs(36, 0.7, 0.022, Fx.water_drop(), 1.8)
			var pm := pt.process_material as ParticleProcessMaterial
			pm.direction = Vector3(0, 1, 0.6)
			pm.spread = 35.0
			pm.initial_velocity_min = 1.5
			add_child(pt)   # on the car, not the wheel: the wheel's node spins
			_spray.append(pt)
	var p := _spray[i]
	((p.draw_pass_1 as SphereMesh).material as StandardMaterial3D).albedo_color = Color(0.7, 0.76, 0.84) if k == "puddle" else Color(0.8, 0.8, 0.82)
	(p.process_material as ParticleProcessMaterial).initial_velocity_max = 2.0 + spd * 0.35
	p.position = _mounts[i] + Vector3(0, -0.32, 0.1)
	p.restart()
	p.emitting = true


## The tyres' roll under the engine: a crunch on snow, a hiss on asphalt, faded by what the wheels are on and raised and
## pitched with speed (silent at a standstill).
func _roll_sound(dt: float) -> void:
	var snow := 0
	var touch := 0
	for w in _wheels:
		if (w as VehicleWheel3D).is_in_contact():
			touch += 1
			if SnowTrails.inst and SnowTrails.inst.is_snow((w as VehicleWheel3D).get_contact_point()):
				snow += 1
	var k := minf(1.0, dt * 5.0)
	_grounded = lerpf(_grounded, touch / 4.0, k)
	_on_snow = lerpf(_on_snow, float(snow) / maxf(1.0, touch), k)
	var spd := Vector2(linear_velocity.x, linear_velocity.z).length()
	var loud := clampf(spd / 9.0, 0.0, 1.0) * _grounded
	for pair in [[_roll_snow, _on_snow, 0.85], [_roll_road, 1.0 - _on_snow, 1.0]]:
		var p: AudioStreamPlayer3D = pair[0]
		var g: float = loud * pair[1]
		p.volume_db = linear_to_db(maxf(g, 0.0001)) - 4.0
		p.unit_size = EngineSynth.CAB_NOISE if driving and view_fp else EngineSynth.FAR
		p.pitch_scale = pair[2] + spd * 0.025
		if g > 0.01 and not p.playing:
			p.play(randf() * 3.5)
		elif g <= 0.01 and p.playing:
			p.stop()


## Each tyre on ground snow anywhere presses a treaded groove from where it pressed last, every TRACK_STEP it rolls
## (SnowTrails.press_tyre; the snow fills it back in). On asphalt, boards or ice it presses nothing.
func _tracks() -> void:
	if SnowTrails.inst == null:
		return
	for i in 4:
		var w: VehicleWheel3D = _wheels[i]
		if not w.is_in_contact() or not SnowTrails.inst.is_snow(w.get_contact_point()):
			_track_at[i] = Vector2.INF
			continue
		var p := w.get_contact_point()
		var q := Vector2(p.x, p.z)
		if _track_at[i] == Vector2.INF:
			_track_at[i] = q
			continue
		var d := q.distance_to(_track_at[i])
		if d < TRACK_STEP:
			continue
		if d < 2.0:   # (a jump is a teleport, not a skid)
			SnowTrails.inst.press_tyre(_track_at[i], q, _track_s[i], SnowTrails.inst.over(p))
		_track_s[i] += d
		_track_at[i] = q


## Paused at speed, the drawn car goes on to its last physics tick (up to 40 cm) and the camera, no longer run, stayed behind: in the seat's back.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and driving and _blend.is_empty():
		reset_physics_interpolation()
		_process(0.0)


## The camera runs every rendered frame off the car's interpolated transform (the physics ticks alone made it stutter).
## Only the point it orbits is smoothed (a short lag across the ground, a softer one up and down so bumps don't shake it); the
## mouse turns it round that point 1:1, with no lag. Let go of the mouse and it eases back behind the car the short way round.
## It stays level, so the body's lean and dive show against the horizon, and it pulls in rather than go into a bank or a hill.
func _process(dt: float) -> void:
	_shadow_step()
	var want_dome: bool = cockpit.dome_on or (_blend and CarParts.want_lights())   # switched on (L), or while you climb in or out after dark
	cockpit.dome = move_toward(cockpit.dome, 1.0 if want_dome else 0.0, dt * 3.0)
	if _blend:
		if _blend.out and not is_instance_valid(_blend.p):
			_landed(null)
			return
		var done := climb.step(dt, cockpit.head(get_global_transform_interpolated(), _look))
		if done and _blend.out:
			_landed(_blend.p)
		elif done:
			_blend = {}
			climb.stop()
			_set_view(view_fp)
		return
	if not driving:
		return
	var xf := get_global_transform_interpolated()
	if view_fp:
		_look_idle += dt
		if window.holds_look():
			_look = window.lead(_look, _look_idle, dt)
		elif _look_idle > 1.2:
			_look = _look.lerp(Vector2.ZERO, 1.0 - exp(-4.0 * dt))
		var hx := cockpit.head(xf, _look)
		cockpit.cam.global_transform = dents.fx.kicked(hx)
		var spd0 := Vector2(linear_velocity.x, linear_velocity.z).length()
		cockpit.cam.fov = lerpf(cockpit.cam.fov, CarCockpit.FOV + 3.0 * GameState.sway() * clampf(spd0 / TOP_SPEED, 0.0, 1.0), 1.0 - exp(-4.0 * dt))
		return
	_look_idle += dt
	if _look_idle > 1.2:
		_look.x = lerp_angle(_look.x, 0.0, 1.0 - exp(-4.0 * dt))
		_look.y = lerpf(_look.y, 0.0, 1.0 - exp(-4.0 * dt))
	var fwd := -xf.basis.z
	# linear_velocity only changes on physics ticks: used raw in the aim it stepped the view every tick (jitter)
	_vel_s = _vel_s.lerp(Vector3(linear_velocity.x, 0, linear_velocity.z), 1.0 - exp(-9.0 * dt))
	var spd := _vel_s.length()
	# the heading follows tighter as the speed rises, so in a bend the car stays framed instead of sliding to the side
	_heading = lerp_angle(_heading, atan2(-fwd.x, -fwd.z), 1.0 - exp(-(7.0 + spd * 0.5) * dt))
	var flat := Vector2(_cam_pos.x, _cam_pos.z).lerp(Vector2(xf.origin.x, xf.origin.z), 1.0 - exp(-25.0 * dt))
	_cam_pos = Vector3(flat.x, lerpf(_cam_pos.y, xf.origin.y, 1.0 - exp(-10.0 * dt)), flat.y)
	var aim := _cam_pos + Vector3(0, 1.1, 0)
	var at := _cam_pos + _cam_offset()
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(aim, at, 1, [get_rid()]))
	var want := 1.0
	if hit:   # a bank, a cut or a fence between the car and the camera: come in in front of it at once, ease back out after
		want = maxf(0.15, (aim.distance_to(hit.position) - 0.3) / aim.distance_to(at))
	_arm = want if want < _arm else lerpf(_arm, want, 1.0 - exp(-3.0 * dt))
	cam.global_position = aim + (at - aim) * _arm
	cam.look_at(aim + _vel_s * 0.12)
	cam.global_transform = dents.fx.kicked(cam.global_transform)
	cam.fov = lerpf(cam.fov, 65.0 + 6.0 * GameState.sway() * clampf(spd / TOP_SPEED, 0.0, 1.0), 1.0 - exp(-4.0 * dt))
