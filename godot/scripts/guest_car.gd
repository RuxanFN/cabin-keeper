class_name GuestCar
extends AnimatableBody3D
## 2.0 (Kevin, 2026-12-12: "guests drive up, park, get out of their car, and then knock"): one guest's car. It fades in
## round the mountain road's first bend, keeps right down to the inn's lane, comes up its left side and swings right,
## nose first, into its slot in the lay-by (Driveway.slot), stops, idles a moment, switches off (lights out), opens the driver's door
## (and the passenger's, a beat later, for a pair) and lets its people out. Each stands up out of the seat, steps out behind
## the open door, walks round the back of the car and up the lane (guest.gd `approach_door`); the door is pushed shut
## behind them. On the way it slows for the bends and the turn, stops short of anyone in its way (the keeper on foot, the
## wagon, a guest walking, another car still moving), toots once if kept waiting, and if kept waiting too long it parks
## where it stands. The car stays in its slot all night; the next night's guests clear it away (Driveway.clear_cars).
## Model: one of the four other-people's cars (scenes/car.tscn, npc_car_model.gd, build_npc_cars.py): DoorL / DoorR hinge on their front edge.
## Its own car.gd street drive is replaced by this script.

signal parked(car: GuestCar)

const CarModel := preload("res://scripts/npc_car_model.gd")
const SPEED := 7.0           ## m/s on the road
const LANE_SPEED := 3.6      ## m/s up the lane
const TURN_SPEED := 1.8      ## m/s swinging into the slot
const ACCEL := 1.8
const BRAKE := 3.5
const STOP_EASE := 0.9       ## m/s² it eases to a stop with at the slot
const STRAIGHT := 0.8        ## m it rolls straight on at the end, its wheels straight again
const WHEEL_R := 0.34
const AXLE := 1.3            ## m from the middle to each axle
const NOSE := 2.05           ## m from the middle to the front bumper
const FADE := 1.2            ## s to fade in where it appears
const LOOK := 12.0           ## m ahead of its nose it watches for anyone in the way
const STAND_OFF := 1.6       ## m short of them it stands
const WAIT_TOOT := 3.0       ## s kept waiting before a polite toot
const GIVE_UP := 25.0        ## s kept waiting before it parks where it is and they walk the rest
const IDLE := 1.1            ## s it idles in the slot before switching off
const DOOR_OPEN := 1.0       ## rad a door swings out
const DOOR_S := 0.55         ## s a door takes to swing
const SPAWN_S := 70.0        ## m down the road it appears (round the bend, behind the trees)
const ROAD_LEAD := 50.0      ## s before the knock below which it starts at the lane's mouth instead
const KEEP_RIGHT := 1.5      ## m right of the road's centre it drives
const LANE_OFF := -1.4       ## m left of the lane's centre it comes up, to swing wide into the slot
const LIGHT_E := 4.0
const SND := "res://assets/sfx/car/"

var drive: Driveway
var slot := 0
var riders: Array = []        ## the Guests in it: [0] drives (DoorL), [1] rides beside them (DoorR)
var seated: Array = []        ## each rider's still body in the seat (CarRider), gone once they climb out
var out: Array = [false, false]   ## each rider has climbed out
var state := "drive"          ## drive, idle, doors, parked
var d := 0.0                  ## m along the path
var v := 0.0
var wait := 0.0
var waited := 0.0             ## s the longest it stood waiting (--check)
var tooted := false
var manual := false           ## the check steps it itself (step)
var order := 0               ## when it set off: an earlier car has the right of way (no two ever wait on each other)
static var _orders := 0
var ignore: Array = []        ## the check: the autopilot's wagon is not in this test
var path: PackedVector3Array = []   ## flat (y 0) points every metre or so; the ground gives the height
var cum: PackedFloat32Array = []
var total := 0.0
var _fade := 0.0
var _t := 0.0
var _door := [0.0, 0.0]       ## 0 shut .. 1 open
var _door_want := [0, 0]
var _doors: Array = []        ## DoorL, DoorR
var _wheels: Array = []
var _steer := CarSteer.new()
var _rolled := 0.0            ## rad its wheels have turned
var _lights: Array = []
var _tail: StandardMaterial3D = null
var _head: StandardMaterial3D = null
var _engine: TrafficMotor
var _roll: AudioStreamPlayer3D
var _one: AudioStreamPlayer3D
var _ray := PhysicsRayQueryParameters3D.new()
var _meshes: Array = []


func _ready() -> void:
	add_to_group("guest_cars")
	_orders += 1
	order = _orders
	var m := $Model as Node3D
	_doors = [m.find_child("DoorL"), m.find_child("DoorR")]
	_wheels = ["WheelFL", "WheelFR", "WheelBL", "WheelBR"].map(func(n): return m.find_child(n))
	_lights = [$HeadlightL, $HeadlightR]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7307 + int(GameState.g.get("night", 1)) * 31 + slot * 5
	var paint := RoadTraffic.PAINTS[rng.randi() % RoadTraffic.PAINTS.size()] as Color
	var look := CarModel.paint(self, paint)
	_meshes = look.meshes
	_head = look.head
	_tail = look.tail
	_engine = TrafficMotor.new($Model.kind)
	_roll = _looped("roll_snow")
	_one = AudioStreamPlayer3D.new()
	for p in [_engine, _roll, _one]:
		p.bus = "SFX"
		p.unit_size = 5.0
		p.volume_db = -80.0
		add_child(p)
	_one.volume_db = -4.0
	_ray.exclude = [get_rid()]


static func _looped(n: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	var st := load(SND + n + ".wav") as AudioStreamWAV
	if st:
		st = st.duplicate()
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_end = roundi(st.get_length() * st.mix_rate)
	p.stream = st
	return p


# ---------------------------------------------------------------- the way in

## Lay the way from down the road to the slot, and put the car at its start (faded out). `road` null: from the lane's
## mouth (no time to come the whole way, or the road zone not streamed in yet), fading in behind the sign's pines.
func setup(drive_: Driveway, slot_: int, road: Node3D) -> void:
	drive = drive_
	slot = slot_
	path = way_in(drive.slot(slot), road)
	cum = PackedFloat32Array([0.0])
	for i in range(1, path.size()):
		cum.append(cum[i - 1] + path[i].distance_to(path[i - 1]))
	total = cum[cum.size() - 1]
	d = 0.0
	_place(0.0)


## The way of its rear axle (`rear` m behind its middle): flat points from `from_s` m down the road (or the lane's mouth without one) until its middle would
## stand at `stop`, nose first. It swings wide to the left of the lane first, then goes round in one bend its front wheels can take.
static func way_in(stop: Transform3D, road: Node3D, rear := AXLE, from_s := SPAWN_S) -> PackedVector3Array:
	var pts := PackedVector3Array()
	if road and road.path.size() > 4:
		var k := clampi(road.path_s.bsearch(from_s), 2, road.path.size() - 2)
		for i in range(k, 0, -1):
			var wide := 1.0 - smoothstep(54.0, 68.0, road.path[i].z) if absf(road.path[i].x - Driveway.DX) < 6.0 else 0.0
			var p: Vector3 = road.path[i] - road.path_r(i) * lerpf(KEEP_RIGHT, LANE_OFF, wide)   # right of the way down to the inn
			if p.z < Driveway.Z1 + 3.0 and absf(p.x - Driveway.DX) < 6.0:
				break   # at the lane's mouth: the lane takes over
			pts.append(Vector3(p.x, 0, p.z))
	else:
		pts.append(Vector3(Driveway.DX + LANE_OFF, 0, Driveway.Z1 + 7.0))
	var z := Driveway.Z1 + 2.0
	while z > 34.0:
		pts.append(Vector3(Driveway.cx(z) + LANE_OFF, 0, z))
		z -= 0.25
	var n := -stop.basis.z
	var bend := CarSteer.swing(pts, stop.origin - n * (rear + STRAIGHT), Vector3(-n.z, 0, n.x))
	pts = pts.slice(0, bend[1])
	pts.append_array(bend[0])
	pts.append(stop.origin)
	pts = CarSteer.even(pts)
	pts.append(stop.origin)
	return pts


func at(s: float) -> Vector3:
	if s >= total:   # past the end: on along the slot's axis (the front axle's sample when parked)
		return path[path.size() - 1] + (path[path.size() - 1] - path[path.size() - 2]).normalized() * (s - total)
	if s <= 0.0:
		return path[0] + (path[0] - path[1]).normalized() * -s
	var i := clampi(cum.bsearch(s), 1, path.size() - 1)
	return path[i - 1].lerp(path[i], (s - cum[i - 1]) / maxf(0.001, cum[i] - cum[i - 1]))


## The way's direction at `s`.
func _along(s: float) -> Vector3:
	return (at(s + 0.5) - at(s - 0.5)).normalized()


func ground(p: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	_ray.from = Vector3(p.x, global_position.y + 2.5 if is_inside_tree() else 4.0, p.z)
	_ray.to = Vector3(p.x, -6.0, p.z)
	var skip: Array[RID] = [get_rid()]
	for i in 6:
		_ray.exclude = skip
		var hit := space.intersect_ray(_ray)
		if hit.is_empty():
			return Vector3(p.x, 0.0, p.z)
		if hit.collider is StaticBody3D:
			return hit.position
		skip.append(hit.rid)
	return Vector3(p.x, 0.0, p.z)


## Wheels on the ground, its rear axle going only where it points.
func _place(dt: float) -> void:
	var b := at(d - AXLE)
	var f := ground(b + _along(d - AXLE) * AXLE * 2.0)
	b = ground(b)
	global_transform = Transform3D(Basis.looking_at((f - b).normalized(), Vector3.UP), (f + b) * 0.5)
	if _fade < 1.0 and (d > 0.0 or dt == 0.0 or blocked() > LOOK * 0.5):   # a car behind another stays unseen till its way is clear
		_fade = minf(1.0, _fade + dt / FADE)
		for mi in _meshes:
			mi.transparency = 1.0 - _fade


# ---------------------------------------------------------------- every frame

func _physics_process(dt: float) -> void:
	if not manual:
		step(dt)


func step(dt: float) -> void:
	_t += dt
	if seated.size() < riders.size() and not manual:   # a partner may still join on the way
		_seat(seated.size())
	match state:
		"drive":
			_drive(dt)
		"idle":
			_t_idle(dt)
		"doors":
			_let_out()
		"settle":   # the ground under it may be a moment later than the car
			_place(dt)
			if _t > 1.0:
				state = "parked"
	_swing(dt)
	_sound(dt)


## Rider `i` in their seat, seen through the glass. (No skeletons to bake in a headless check.)
func _seat(i: int) -> void:
	seated.append(null)
	if DisplayServer.get_name() == "headless" or not is_instance_valid(riders[i]):
		return
	seated[i] = CarRider.of(riders[i], i == 0)
	CarRider.seat(seated[i], $Model, i)
	for m in seated[i].get_children():
		if m is MeshInstance3D:
			m.transparency = 1.0 - _fade
			_meshes.append(m)


func _drive(dt: float) -> void:
	var left := total - d
	var want := SPEED
	var p := at(d)
	if p.z < Driveway.Z1 + 4.0:
		want = LANE_SPEED
	if left < 9.0:
		want = TURN_SPEED
	want = minf(want, maxf(0.06, CarSteer.stop_speed(left, STOP_EASE)))   # eases into the slot
	var block := blocked()
	if block < LOOK:
		want = minf(want, maxf(0.0, (block - STAND_OFF) * 0.7))
	if want < 0.05 and v < 0.1 and left > 0.05:
		wait += dt
		waited = maxf(waited, wait)
		if wait > WAIT_TOOT and not tooted:
			tooted = true
			Sfx.play("honk", global_position, 0.5, _engine.tone, "SFX", 14.0)
		if wait > GIVE_UP:   # the keeper's left the wagon in the way: they walk from here
			_stop()
			return
	else:
		wait = 0.0
	var braking := want < v - 0.1
	v = move_toward(v, want, (ACCEL if want > v else BRAKE) * dt)
	d = minf(total, d + v * dt)
	_rolled = fposmod(_rolled + v * dt / WHEEL_R, TAU)
	var on := d - AXLE + maxf(0.3, v * CarSteer.AHEAD)
	_steer.aim(_along(on - 0.5).signed_angle_to(_along(on + 0.5), Vector3.UP), AXLE * 2.0, dt)
	_steer.turn(_wheels, _rolled)
	_place(dt)
	var dark := CarParts.want_lights()
	for l in _lights:
		l.visible = dark
		l.light_energy = LIGHT_E * _fade
	if _head:
		_head.emission_energy_multiplier = 2.5 if dark else 0.0
	if _tail:
		_tail.emission_energy_multiplier = (3.0 if braking or v < 0.3 else (1.0 if dark else 0.0))
	if left <= 0.02:
		_stop()


func _stop() -> void:
	v = 0.0
	state = "idle"
	_t = 0.0


## Here since before the game was loaded: in its slot, empty and dark.
func arrive_parked() -> void:
	d = total
	_fade = 1.0
	for mi in _meshes:
		mi.transparency = 0.0
	out = [true, true]
	seated = [null, null]
	_dark()
	state = "settle"
	_t = 0.0


func _dark() -> void:
	for l in _lights:
		l.visible = false
	for m in [_head, _tail]:
		if m:
			m.emission_energy_multiplier = 0.0


func _t_idle(_dt: float) -> void:
	if _tail:
		_tail.emission_energy_multiplier = 3.0 if _t < 0.5 else (0.0 if _t > IDLE * 0.7 else 1.0)
	if _t < IDLE:
		return
	_dark()
	state = "doors"
	_t = 0.0
	parked.emit(self)


## Open each rider's door in turn; once they are out and clear of it, shut it behind them.
func _let_out() -> void:
	var done := true
	for i in riders.size():
		var g: Node3D = riders[i]
		if not is_instance_valid(g):
			_door_want[i] = 0
			continue
		if not out[i]:
			done = false
			if _t > 0.15 + i * 0.5 and _door_want[i] == 0:
				_door_want[i] = 1
				_play("door_open", i)
		elif _door_want[i] == 1 and _clear_of_door(i, g):
			_door_want[i] = 0
		if _door[i] > 0.0:
			done = false
	if done:
		state = "parked"


## May rider `i` step out yet (their door is open)?
func door_open(i: int) -> bool:
	return state == "doors" and _door[i] > 0.85


## Out of the car: guest.gd calls this once they start to stand.
func climbed_out(g: Node3D) -> void:
	var i := riders.find(g)
	if i >= 0:
		out[i] = true
		if i < seated.size() and seated[i]:
			for m in seated[i].get_children():
				_meshes.erase(m)
			seated[i].queue_free()
			seated[i] = null


func _clear_of_door(i: int, g: Node3D) -> bool:
	var loc := to_local(g.global_position)
	return loc.z > 1.1 or absf(loc.x) > 2.4


func _swing(dt: float) -> void:
	for i in 2:
		var was: float = _door[i]
		_door[i] = move_toward(_door[i], float(_door_want[i]), dt / DOOR_S)
		if _doors[i]:
			var k: float = _door[i]
			var e := k * k * (3.0 - 2.0 * k) if _door_want[i] == 1 else 1.0 - pow(1.0 - k, 2.0)   # shut with a swing at the end
			(_doors[i] as Node3D).rotation.y = (-1.0 if i == 0 else 1.0) * DOOR_OPEN * e
		if was > 0.0 and _door[i] == 0.0:
			_play("door_close", i)


func _sound(dt: float) -> void:
	var run := state == "drive" or (state == "idle" and _t < IDLE)
	var vol := 0.0 if not run else (0.45 + 0.55 * clampf(v / SPEED, 0.0, 1.0)) * _fade
	if run and not _engine.playing:
		_engine.play()
	_engine.volume_db = lerpf(_engine.volume_db, linear_to_db(maxf(vol, 0.0001)) - 6.0, 1.0 - exp(-dt * 4.0))
	_engine.rev(v, SPEED)
	if not run and _engine.playing and _engine.volume_db < -50.0:
		_engine.stop()
	var roll := clampf(v / LANE_SPEED, 0.0, 1.0) * _fade if Driveway.on_lane(global_position.x, global_position.z, 4.0) or Driveway.in_layby(global_position.x, global_position.z) else 0.0
	if roll > 0.01 and not _roll.playing:
		_roll.play()
	_roll.volume_db = linear_to_db(maxf(roll, 0.0001)) - 4.0
	if roll <= 0.01 and _roll.playing:
		_roll.stop()


func _play(n: String, i: int) -> void:
	_one.stream = load(SND + n + ".wav")
	_one.pitch_scale = _engine.tone
	if _doors[i]:
		_one.global_position = (_doors[i] as Node3D).global_position
	_one.play()


# ---------------------------------------------------------------- anyone in the way

## Metres from its nose to the nearest person or car on its way ahead (INF when clear).
func blocked() -> float:
	var who: Array = []   # [position, radius]
	var keeper_car := get_tree().get_first_node_in_group("player_car") as Node3D
	if keeper_car and not ignore.has(keeper_car):
		who.append([keeper_car.global_position, 1.1])
	for p in get_tree().get_nodes_in_group("player"):
		if (p as Node3D).is_visible_in_tree() and not (keeper_car and keeper_car.get("driving")):
			who.append([(p as Node3D).global_position, 0.45])
	for g in get_tree().get_nodes_in_group("guests"):
		if (g as Node3D).is_visible_in_tree() and not riders.has(g) and (g as Node3D).global_position.z > 6.0:
			who.append([(g as Node3D).global_position, 0.4])
	for c in get_tree().get_nodes_in_group("guest_cars"):
		if c != self and c.state == "drive" and c.order < order and not c.is_queued_for_deletion():
			who.append([(c as Node3D).global_position, 1.2])
	var best := INF
	for w in who:
		var s := 0.0
		while s < LOOK:
			var q := at(d + NOSE + s)
			if d + NOSE + s > total + NOSE:
				break
			if Vector2(q.x - w[0].x, q.z - w[0].z).length() < 1.05 + w[1]:
				best = minf(best, s)
				break
			s += 0.7
	return best


## Where rider `i` steps out and walks round the back of the car to the lane: from in the seat (inside the body, hidden),
## out behind the open door, back along the car and round its tail. World points, flat.
func exit_path(i: int) -> Array:
	var s := -1.0 if i == 0 else 1.0   # the driver's door is on the left
	var pts := []
	for l in [Vector3(s * 0.42, 0, 0.32), Vector3(s * 1.4, 0, 0.5), Vector3(s * 1.45, 0, 1.9), Vector3(s * 0.9, 0, 3.0)]:
		var w := to_global(l)
		pts.append(Vector3(w.x, 0, w.z))
	return pts
