class_name Taxi
extends TownTraffic
## The taxi at Maplewood Falls Station that takes a new keeper up to Ada's inn (Christian, 2026-12-25). Its door opens, the view goes up to the sky and to black
## (taxi_view.gd), and it noses into the inn's lay-by like any guest's car: the ride itself is skipped (Christian, 2026-12-28). It lets the keeper out, waits until
## they are clear of it, backs onto the lane and goes home to town.
## arrival.gd adds it to the World at a new game's start. Its node is the town's space, though it is no part of the town: that hides once it is up the road.
## Where it waits is on `taxi` in data/town_lanes.json (blender/town_lanes.py); the rest is laid here. The car is npc_taxi.glb (build_npc_cars.py),
## its inside clay_taxi_inside.glb (build_taxi_inside.py).

const INSIDE := "res://assets/models/clay_taxi_inside.glb"
const WAITS := 7.0            ## m along its way it stands at the station: all four corners on the turnaround's asphalt
const ROAD_TOP := 14.5        ## m/s at which its motor is all road (_motor_mix)
const LANE_TOP := 5.5         ## m/s up the inn's lane
const SIDE := 2.4             ## m/s2 sideways round a bend, and SLOW braking for it (town_lanes.py)
const SLOW := 2.6
const COMES := 20.0           ## m from the lay-by's end it is when we see it again
const BLACK_S := 1.6          ## s of black: the hill and the inn come in
const SPARE := 3.0            ## m each way out carries on past where it starts and ends, so the car has a heading there
const SLOT := 0               ## the lay-by's nearest the inn
const HOME := 130.0           ## m down the road it fades out, on its way back
const SEAT := Vector3(0.235, 0.12, 1.33)  ## car space: the keeper's feet, by the right-hand back seat
const CUSHION := 0.455        ## and how far over them its top is
const EYE := 1.14
const SMALL := 0.79          ## and how much smaller they are drawn there, or the hat goes through the roof (as CarRider.seat)
const DOOR := Vector3(1.55, 0.0, 1.45)     ## where you get in and out
const CLEAR := 12.0            ## m from its middle the keeper must be before it backs out: it backs toward the inn, the way they walk
const BESIDE := 3.8           ## and nearer than this it stands still on its way out
const NAME := "Taxi driver"
const CPS := 28.0
const HELLO := "Evening! You'll be Ada's family. Hop in, I'll run you up to the cabin."
const BYE := "Here we are, straight up the lane. No charge, not tonight. Go and get that fire lit!"

var world: World
var keeper: CharacterBody3D
var car := {}
var state := "wait"           ## wait, board, black, in, drop, back, home
var use: Usable
var sub: Subtitle
var _t := 0.0                 ## s in this state
var _hush := 0.0              ## s until the line on screen fades
var _yaw := 0.0
var _sitter: KeeperBody
var _door: Node3D
var _snd: AudioStreamPlayer3D   ## the door
var _cruise := AudioStreamPlayer3D.new()
var view: TaxiView


func _init(world_: World) -> void:
	super(["taxi"], "taxi")
	name = "Taxi"
	accel = 2.6
	world = world_
	keeper = world_.player


func _ready() -> void:
	super()
	add_to_group("taxi")
	global_transform = world.road.town_at
	car = pool[0]
	car.merge({"out": true, "way": "taxi", "s": WAITS, "fade": 1.0, "fare": true}, true)
	_settle(ways.taxi, ways.taxi.pts, ways.taxi.v, 0, ways.taxi.pts.size())
	_lay_inn()
	car["lay"] = ways.taxi
	var n: Node3D = car.node
	add_child(n)
	_furnish(n)
	_door = n.find_child("DoorBR", true, false)
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):   # you look out through it, at night
		for i in m.mesh.get_surface_count():
			var g := m.get_active_material(i) as BaseMaterial3D
			if g and g.resource_name in ["NpcGlass", "TaxiLamp"]:
				g = g.duplicate()
				if g.resource_name == "NpcGlass":
					g.albedo_color.a = 0.12
				else:
					g.emission_enabled = true
					g.emission = Color("FFC873")
					g.emission_energy_multiplier = 0.6
				m.set_surface_override_material(i, g)
	var dome := OmniLight3D.new()   # the little light in its roof, or the driver is a voice in the dark
	dome.light_color = Color(1, 0.8, 0.55)
	dome.light_energy = 0.32
	dome.omni_range = 2.2
	dome.position = Vector3(0, 1.12, 0.35)
	n.add_child(dome)
	for l in car.lights:
		l.visible = true
	_snd = AudioStreamPlayer3D.new()
	_snd.bus = "SFX"
	_snd.unit_size = 5.0
	_snd.volume_db = -12.0
	_snd.max_db = -8.0
	_door.add_child(_snd)
	var hull := n.get_node("Hull") as CollisionShape3D   # 40 cm longer behind than the other cars
	hull.shape = hull.shape.duplicate()
	(hull.shape as BoxShape3D).size.z += 0.4
	hull.position.z += 0.2
	_place(car)
	n.reset_physics_interpolation()
	car.look.head.emission_energy_multiplier = 2.5
	car.look.tail.emission_energy_multiplier = 1.0
	n.add_child(_cruise)
	_cab_loop(car.engine, "idle")
	_cab_loop(_cruise, "road")
	_motor_mix(car)
	use = Usable.new()
	use.radius = 2.2
	use.pick_radius = 1.1
	use.label = func(): return "E: take the taxi to the inn" if state == "wait" else ""
	use.used.connect(func(_p): _go("board"))
	use.position = Vector3(0.9, 0.9, 1.08)
	n.add_child(use)
	var layer := CanvasLayer.new()
	layer.layer = 45
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = PixelUi.theme()
	layer.add_child(root)
	sub = Subtitle.new()
	sub.modulate.a = 0.0
	root.add_child(sub)
	view = TaxiView.new(self)
	add_child(view)


## Its inside, the doors' linings on the doors.
func _furnish(n: Node3D) -> void:
	var inside := (load(INSIDE) as PackedScene).instantiate() as Node3D
	inside.name = "Inside"
	n.get_node("Model").add_child(inside)
	for k in ["L", "R", "BL", "BR"]:
		var card := inside.get_node("Card" + k) as Node3D
		card.reparent(n.find_child("Door" + k, true, false), false)
		card.position = Vector3.ZERO
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED


# Keep both recordings running through stops. A short pitch range avoids the rising traffic whine.
func _cab_loop(p: AudioStreamPlayer3D, kind: String) -> void:
	var clip := (load("res://assets/sfx/car/cab_" + kind + ".wav") as AudioStreamWAV).duplicate() as AudioStreamWAV
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_end = roundi(clip.get_length() * clip.mix_rate)
	p.stream = clip
	p.bus = "SFX"
	p.unit_size = 2.0
	p.max_distance = 55.0
	p.max_db = -6.0
	p.panning_strength = 0.45
	p.volume_db = -80.0
	p.play()


func _motor_mix(c: Dictionary) -> void:
	var speed := clampf(c.v / ROAD_TOP, 0.0, 1.0)
	var blend := smoothstep(0.04, 0.82, speed)
	var gain := float(c.fade) * lerpf(0.18, 0.23, speed)
	c.engine.volume_db = linear_to_db(maxf(0.0001, gain * sqrt(1.0 - blend)))
	_cruise.volume_db = linear_to_db(maxf(0.0001, gain * sqrt(blend)))
	c.engine.pitch_scale = 0.98 + speed * 0.15
	_cruise.pitch_scale = 0.89 + speed * 0.21



func _exit_tree() -> void:
	Snowfall.dry.erase(self)


# ---------------------------------------------------------------- the ways

## The way up the inn's lane into the slot, and the ways out of it again.
func _lay_inn() -> void:
	var drive := world.get_parent().find_child("Driveway", true, false) as Driveway
	var road := world.road
	var up := _even(PackedVector3Array(GuestCar.way_in(drive, SLOT, road, COMES * 2.0).map(func(p): return to_local(road.to_global(p)))))
	for _k in 6:
		for i in range(1, up.size() - 1):
			up[i] = (up[i - 1] + up[i] * 2.0 + up[i + 1]) / 4.0
	var nose := (up[-1] - up[-4]).normalized()
	var stop := (up.size() - 1) * step_m + NOSE
	for k in 30:   # on past the slot, so it does not come to the end of its way there
		up.append(up[-1] + nose * step_m)
	var slow := PackedFloat32Array()
	slow.resize(up.size())
	slow.fill(LANE_TOP)
	ways["in"] = {"stops": [{"s": stop, "light": -1}]}
	_settle(ways["in"], up, _speeds(up, slow), 0, up.size())
	# out: backwards onto the lane, tail toward the inn, then forward down it and up the road
	var xf := drive.slot(SLOT)
	var c := xf.origin
	var n := -xf.basis.z
	var t := Vector3(-n.z, 0, n.x)
	var side := func(z: float) -> Vector3: return Vector3(Driveway.cx(z) - 1.0, 0, z)
	var p1: Vector3 = c - n * (c - side.call(c.z)).dot(n)
	var p0: Vector3 = side.call(p1.z - 6.5)
	var back: Array[Vector3] = [c + n * SPARE]
	for i in 15:
		var u := i / 14.0
		back.append(c * (1.0 - u) * (1.0 - u) + p1 * 2.0 * (1.0 - u) * u + p0 * u * u)
	back.append(p0 - t * SPARE)
	var home: Array[Vector3] = [p0 - t * SPARE]
	var z := p0.z
	while z < Driveway.Z1 + 2.0:
		home.append(side.call(z))
		z += 1.0
	for i in road.path.size():
		var p: Vector3 = road.path[i] + road.path_r(i) * GuestCar.KEEP_RIGHT
		if p.z > Driveway.Z1 + 3.0 or absf(p.x - Driveway.DX) > 6.0:
			home.append(Vector3(p.x, 0, p.z))
		if road.path_s[i] > HOME:
			break
	var y := to_local(road.to_global(c)).y
	for k in [["back", back, 1.6], ["home", home, 6.0]]:
		var pts := _even(PackedVector3Array(k[1].map(func(p): return to_local(road.to_global(p)))))
		pts[0].y = y
		var top := PackedFloat32Array()
		top.resize(pts.size())
		top.fill(k[2])
		ways[k[0]] = {"stops": [{"s": (pts.size() - 1) * step_m - SPARE + NOSE, "light": -1}] if k[0] == "back" else []}
		_settle(ways[k[0]], pts, _speeds(pts, top), 0, pts.size() - 1)


## `a` in steps of step_m.
func _even(a: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array([a[0]])
	for p in a:
		p.y = out[0].y
		while _flat(out[-1], p) > step_m:
			out.append(out[-1] + (p - out[-1]).normalized() * step_m)
	return out


## How fast to go at each point: `top`, slower round bends, braking in time for them (town_lanes.py does the town's).
func _speeds(pts: PackedVector3Array, top: PackedFloat32Array) -> PackedFloat32Array:
	var v := top.duplicate()
	for i in range(4, pts.size() - 4):
		var a := pts[i] - pts[i - 4]
		var b := pts[i + 4] - pts[i]
		var turn := absf(Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z))) / (4.0 * step_m)
		v[i] = clampf(sqrt(SIDE / maxf(turn, 0.0001)), 1.5, top[i])
	for i in range(v.size() - 2, -1, -1):
		v[i] = minf(v[i], sqrt(v[i + 1] * v[i + 1] + 2.0 * SLOW * step_m))
	return v


# ---------------------------------------------------------------- the ride

func _go(to: String) -> void:
	state = to
	_t = 0.0
	match to:
		"board":
			keeper.process_mode = Node.PROCESS_MODE_DISABLED   # they stand where they are
			_swing(1.0)
			_say(HELLO)
			view.start()
		"black":
			_swing(0.0)
			keeper.process_mode = Node.PROCESS_MODE_INHERIT
			_start("in", float(ways["in"].stops[-1].s) - NOSE - COMES)
			_place(car)
			car.node.reset_physics_interpolation()
			_sit()
			view.arrive()
		"in":
			view.open()
		"drop":
			_say(BYE)
		"back":
			_start("back")
		"home":
			_start("home")
			car.fare = false


func _start(way: String, from := SPARE) -> void:
	car.merge({"way": way, "lay": ways[way], "s": from, "v": 0.0, "stop": 0, "held": 0.0, "see": 0.0, "wait": 0.0, "tooted": false}, true)


func step(dt: float) -> void:
	_t += dt
	_talk(dt)
	match state:
		"wait":
			if keeper.global_position.distance_to(world.road.to_global(Vector3.ZERO)) < 60.0:   # they walked
				queue_free()
		"board":
			if _t > TaxiView.DARK.y + 0.1:
				_go("black")
		"black":
			if _t > BLACK_S:
				_go("in")
		"in":
			_drive(car, dt)
			if _there():
				_go("drop")
		"drop":
			if _t > 0.9 and _t - dt <= 0.9:
				_swing(1.0)
				view.stop()
			if _t > 1.5 and _sitter:
				_stand()
			if _t > 3.2 and _t - dt <= 3.2:
				_swing(0.0)
			if _t > 4.2 and _from_keeper() > CLEAR:
				_go("back")
		"back":
			if _from_keeper() < BESIDE:   # its nose swings out as it backs: not into them
				car.v = 0.0
			else:
				_drive(car, dt)
			if _there():
				_go("home")
		"home":
			_drive(car, dt)
	if _sitter:
		_carry()


func _from_keeper() -> float:
	return _flat(car.node.position, to_local(keeper.global_position))


## Where it stands at the inn, in the world.
func slot_at() -> Transform3D:
	var end: float = float(ways["in"].stops[-1].s) - NOSE
	var p := at(ways["in"], end)
	return global_transform * Transform3D(Basis.looking_at((p - at(ways["in"], end - 1.0)) * Vector3(1, 0, 1)), p)


## Standing where the way it is on ends.
func _there() -> bool:
	return car.v < 0.1 and float(car.lay.stops[-1].s) - NOSE - car.s < 0.4


func _put_away(_c: Dictionary) -> void:   # faded out down the road
	queue_free()


func _place(c: Dictionary) -> void:
	super(c)
	if c.way == "back":
		var n: TownCar = c.node
		n.transform = n.transform.rotated_local(Vector3.UP, PI)
		for w: Node3D in c.wheels:
			w.rotation = Vector3(c.roll, 0, 0)


func _swing(open: float) -> void:
	var tw := create_tween().set_trans(Tween.TRANS_SINE)
	if open:
		_sound("door_open")
	tw.tween_property(_door, "rotation:y", GuestCar.DOOR_OPEN * open, GuestCar.DOOR_S)
	if not open:
		tw.tween_callback(_sound.bind("door_close"))


func _sound(n: String) -> void:
	_snd.stream = load(GuestCar.SND + n + ".wav")
	_snd.pitch_scale = car.engine.tone
	_snd.play()


## The keeper in the back seat, until it stops.
func _sit() -> void:
	var n: Node3D = car.node
	_yaw = n.global_rotation.y
	keeper.sit(n.global_transform * SEAT, _yaw, EYE)
	keeper.cam.rotation.x = -0.04
	_sitter = KeeperBody.new(keeper)
	n.add_child(_sitter)
	_sitter.transform = Transform3D(Basis.from_scale(Vector3.ONE * SMALL), SEAT + Vector3(0, CUSHION - 0.64 * SMALL, 0))
	LookoutBench.pose_seated(_sitter, CUSHION, -0.35)


func _carry() -> void:
	var n: Node3D = car.node
	var yaw := n.global_rotation.y
	keeper.global_position = n.global_transform * SEAT
	keeper.rotation.y += wrapf(yaw - _yaw, -PI, PI)
	_yaw = yaw
	keeper.hands.stow = 1.0   # nothing passing by the window can be used...
	keeper.hands.set_shown(GameState.n.get("nbOpen", false))   # ...or held up to it, but the map and the notebook
	Snowfall.dry[self] = [n.global_transform.translated_local(Vector3(0, 1.0, 0.3)).affine_inverse(), Vector3(0.8, 0.5, 1.35)]


func _stand() -> void:
	_sitter.queue_free()
	_sitter = null
	Snowfall.dry.erase(self)
	keeper.hands.stow = 0.0
	keeper.hands.set_shown(true)
	var at: Vector3 = car.node.global_transform * DOOR
	var hit := _ground(to_local(at) + Vector3.UP * 0.3)
	keeper.stand((hit.position if hit else at) + Vector3.UP * 0.05)
	var to := world.road.to_global(Vector3(Driveway.cx(44.0), 0, 44.0)) - at   # to the lane, clear of the car
	keeper.rotation.y = atan2(-to.x, -to.z)
	keeper.reset_physics_interpolation()


## Somebody else has the bottom of the screen (tutorial.gd puts its card away).
func talking() -> bool:
	return _hush > 0.0 or not sub.typed() or view.rolling()   # nor over the film


func _talk(dt: float) -> void:
	sub.type(dt, CPS, TalkType.voice(NAME))
	if sub.typed():
		_hush -= dt
	sub.modulate.a = move_toward(sub.modulate.a, 1.0 if _hush > 0.0 else 0.0, dt * 3.0)


func _say(words: String) -> void:
	sub.say(NAME, words)
	_hush = 2.8


# ---------------------------------------------------------------- the check

## All of it, stepped as fast as it goes: parked on the asphalt, up to the sky and black, into the lay-by without a jolt, where it waits until the keeper is clear;
## then on the ground, and gone.
func check_ride() -> String:
	if not car.engine.playing or not _cruise.playing or car.engine.stream == _cruise.stream:
		return "the taxi needs both engine recordings"
	if car.engine.volume_db < -20.0 or _cruise.volume_db > -70.0:
		return "the taxi is not idling at the station"
	manual = true
	clock = 0.0
	for x in [-0.9, 0.9]:   # no wheel, bumper or corner on the pavement
		for z in [-NOSE, 2.55]:
			var under := _ground(car.node.transform * Vector3(x, 0, z))
			if under.is_empty() or absf(to_local(under.position).y - car.node.position.y) > 0.05 or _flat(car.node.transform * Vector3(x, 0, z), Vector3(191, 0, -46)) > 7.7:   # the round is 7.8 m out (town_map.py BULB_M)
				return "parked at the station, its corner (%.1f, %.1f) is not on the asphalt" % [x, z]
	use.interact(keeper)
	var road := world.road
	var secs := 0.0
	var was := Basis()
	var turned := 0.0
	var jolt := 0.0
	while state in ["board", "black", "in"]:
		step(1.0 / 60.0)
		view._process(1.0 / 60.0)
		secs += 1.0 / 60.0
		if state in ["board", "black", "in"] and (not view.rolling() or not view.cam.current):
			return "nothing films it %.1f s in, '%s'" % [secs, state]
		if state == "black" and view.black.color.a < 1.0:
			return "it is not black while the taxi is put down at the inn"
		if secs > 30.0:
			return "after 30 s it is still '%s', %.0f m along (waiting for '%s')" % [state, car.s, car.why]
		if state != "in":
			was = car.node.global_basis
			continue
		var turn: float = car.node.global_basis.get_rotation_quaternion().angle_to(was.get_rotation_quaternion())
		jolt = maxf(jolt, absf(turn - turned))
		turned = turn
		was = car.node.global_basis
		var under := _ground(car.node.position)
		if under.is_empty() or absf(to_local(under.position).y - car.node.position.y) > 0.15:
			return "coming in, it is not on the ground, at %s" % road.to_local(car.node.global_position)
		if keeper.global_position.distance_to(car.node.global_transform * SEAT) > 0.3:
			return "the keeper fell out %.0f m along" % car.s
	if view.cam.global_basis.z.y > 0.6 or not view.there:
		return "it is not the inn that is filmed at the end"
	if jolt > 0.01:
		return "it jolts by %.3f radians from one step to the next as it comes in" % jolt
	print("taxi: at the inn after %.1f s, its worst jolt %.4f radians" % [secs, jolt])
	for _k in 20 * 12:
		step(0.05)
	if state != "drop" or not keeper.cam.current or not keeper.can_process():
		return "it did not wait for the keeper to get clear of it (%s), or they do not see with their own eyes" % state
	var off := road.to_local(keeper.global_position)
	if keeper.seated or absf(off.y) > 1.5 or off.distance_to(Vector3(Driveway.cx(44.0), off.y, 44.0)) > 12.0:
		return "it left the keeper at %s" % off
	keeper.global_position = road.to_global(Vector3(Driveway.cx(38.0) - 6.0, off.y + 0.1, 30.0))   # on toward the cabin
	for _k in 20 * 90:
		if is_queued_for_deletion():
			return ""
		step(0.05)
		var under := _ground(car.node.position)
		if under and absf(to_local(under.position).y - car.node.position.y) > 0.3:
			return "on its way %s it is %.1f m off the ground" % [state, car.node.position.y - to_local(under.position).y]
		if under.is_empty() and car.fade > 0.1:
			return "on its way %s there is no ground under it, at %s" % [state, road.to_local(car.node.global_position)]
	return "it never went home (%s, %.0f m along, waiting for '%s')" % [state, car.s, car.why]
