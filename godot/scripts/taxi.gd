class_name Taxi
extends TownTraffic
## The taxi at Maplewood Falls Station that takes a new keeper up to Ada's inn (Christian, 2026-12-25). Get in the back, on the right, and it drives itself while you
## watch it from all round (taxi_view.gd): round the
## turnaround, down the right-hand lane through town and up the mountain road, on TownTraffic's own rules (red lights, stop signs, people, other cars, slow round bends).
## Other cars come down the mountain road past it (taxi_meets.gd). It noses into the inn's lay-by like any guest's car, lets the keeper out, waits until they are
## clear of it, backs onto the lane and goes home to town.
## arrival.gd adds it to the World at a new game's start. Its node is the town's space, though it is no part of the town: that hides once it is up the road.
## The way through town is `taxi` in data/town_lanes.json (blender/town_lanes.py); the rest is laid here. The car is npc_taxi.glb (build_npc_cars.py),
## its inside clay_taxi_inside.glb (build_taxi_inside.py).

const INSIDE := "res://assets/models/clay_taxi_inside.glb"
const WAITS := 7.0            ## m along its way it stands at the station: all four corners on the turnaround's asphalt
const ROAD_TOP := 14.5        ## m/s on the mountain road: he knows every bend of it
const LANE_TOP := 5.5         ## m/s up the inn's lane
const SIDE := 2.4             ## m/s2 sideways round a bend, and SLOW braking for it (town_lanes.py)
const SLOW := 2.6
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
const LINES := [[0.0, "Evening! You'll be Ada's family. Hop in, I'll run you up to the cabin."],
	[0.09, "It's a fair way up. Sit back, have a look around."],
	[0.40, "Ada always sat right there too. Never once let me take that last bend in peace."],
	[0.74, "Nearly there. She'd be glad the lights are going back on."]]   ## [how much of the ride is done, words]
const BYE := "Here we are, straight up the lane. No charge, not tonight. Go and get that fire lit!"

var world: World
var keeper: CharacterBody3D
var car := {}
var state := "wait"           ## wait, board, ride, drop, back, home
var use: Usable
var sub: Subtitle
var _t := 0.0                 ## s in this state
var _said := -1
var _hush := 0.0              ## s until the line on screen fades
var _yaw := 0.0
var _sitter: KeeperBody
var _door: Node3D
var _snd: AudioStreamPlayer3D   ## the door
var _cruise := AudioStreamPlayer3D.new()
var view: TaxiView
var meets := TaxiMeets.new()
var _radio: CarRadio          ## on the jazz station while the keeper is in


func _init(world_: World) -> void:
	super(["taxi"], "taxi")
	name = "Taxi"
	accel = 2.6
	watch = 34.0   # far enough ahead to stop from ROAD_TOP
	world = world_
	keeper = world_.player


func _ready() -> void:
	super()
	add_to_group("taxi")
	global_transform = world.road.town_at
	car = pool[0]
	car.merge({"out": true, "way": "taxi", "s": WAITS, "fade": 1.0, "fare": true}, true)
	_lay(ways.taxi)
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
	_radio = CarRadio.new()
	n.add_child(_radio)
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
	add_child(meets)
	meets.lay(world.road)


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


# Inside, keep the motor centred even when the passenger looks out a side window.
func _cab_inside(inside: bool) -> void:
	for p: AudioStreamPlayer3D in [car.engine, _cruise]:
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED if inside else AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.panning_strength = 0.0 if inside else 0.45
		p.max_db = 0.0 if inside else -6.0
	_motor_mix(car)


func _motor_mix(c: Dictionary) -> void:
	var speed := clampf(c.v / ROAD_TOP, 0.0, 1.0)
	var blend := smoothstep(0.04, 0.82, speed)
	var gain := float(c.fade) * (lerpf(0.56, 0.68, speed) if _sitter else lerpf(0.18, 0.23, speed))
	c.engine.volume_db = linear_to_db(maxf(0.0001, gain * sqrt(1.0 - blend)))
	_cruise.volume_db = linear_to_db(maxf(0.0001, gain * sqrt(blend)))
	c.engine.pitch_scale = 0.98 + speed * 0.15
	_cruise.pitch_scale = 0.89 + speed * 0.21



func _exit_tree() -> void:
	Snowfall.dry.erase(self)
	if _sitter:
		Sfx.radio_off = false
	if car.react:
		_forget()


func _life() -> TownLife:
	return world.town.get_node("Life") if world.town else null


# ---------------------------------------------------------------- the ways

## The mountain road and the inn's lane put on the end of the way through town, up to the slot; and the ways out of it again.
func _lay(w: Dictionary) -> void:
	var drive := world.get_parent().find_child("Driveway", true, false) as Driveway
	var road := world.road
	var town: PackedVector3Array = w.pts
	var up := PackedVector3Array(GuestCar.way_in(drive, SLOT, road, road.path_s[-1] - 1.0).map(func(p): return to_local(road.to_global(p))))
	up = _even(up, town[-1])
	for _k in 6:
		for i in range(1, up.size() - 1):
			up[i] = (up[i - 1] + up[i] * 2.0 + up[i + 1]) / 4.0
	var nose := (up[-1] - up[-4]).normalized()
	var there := town.size() + up.size() - 1
	var lane := up.size() - int(48.0 / step_m)
	var v: PackedFloat32Array = w.v.duplicate()
	var fast := PackedFloat32Array()
	for i in up.size():
		fast.append(ROAD_TOP if i < lane else LANE_TOP)
	v.append_array(_speeds(up, fast))
	for k in 30:   # on past the slot, so it does not come to the end of its way there
		up.append(up[-1] + nose * step_m)
		v.append(LANE_TOP)
	w.stops.append({"s": there * step_m + NOSE, "light": -1})
	_settle(w, town + up, v, 0, town.size() + up.size())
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


## `a` in steps of step_m, after `from` when given.
func _even(a: PackedVector3Array, from := Vector3.INF) -> PackedVector3Array:
	var out := PackedVector3Array([a[0] if from == Vector3.INF else from])
	for p in a:
		p.y = out[0].y
		while _flat(out[-1], p) > step_m:
			out.append(out[-1] + (p - out[-1]).normalized() * step_m)
	return out if from == Vector3.INF else out.slice(1)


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
			_swing(1.0)
			_say(LINES[0][1])
			_said = 0
			view.start()
		"ride":
			_swing(0.0)
			_react(car)
		"drop":
			_say(BYE)
			_forget()
		"back":
			_start("back")
			meets.clear()
		"home":
			_start("home")
			car.fare = false


func _start(way: String) -> void:
	car.merge({"way": way, "lay": ways[way], "s": SPARE, "v": 0.0, "stop": 0, "held": 0.0, "see": 0.0, "wait": 0.0, "tooted": false}, true)


func step(dt: float) -> void:
	_t += dt
	_talk(dt)
	match state:
		"wait":
			if keeper.global_position.distance_to(world.road.to_global(Vector3.ZERO)) < 60.0:   # they walked
				queue_free()
		"board":
			if _t > 0.6 and _sitter == null:
				_sit()
			if _t > 1.5:
				_go("ride")
		"ride":
			_drive(car, dt)
			meets.go(dt, car.node, world.road.progress(car.node.global_position) * world.road.path_s[-1])
			if car.react and world.town == null:   # out of town, and that is put away
				_forget()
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


## m to the end of the ride.
func to_go() -> float:
	return float(ways.taxi.stops[-1].s) - NOSE - car.s if state in ["wait", "board", "ride"] else 0.0


## The way it is on `ahead` m further, in the world (taxi_view.gd): behind it when negative.
func way_at(ahead: float) -> Vector3:
	return to_global(at(ways.taxi, clampf(car.s + ahead, 0.0, float(ways.taxi.stops[-1].s) - NOSE)))


## Where it stands at the inn, in the world.
func slot_at() -> Transform3D:
	var end: float = float(ways.taxi.stops[-1].s) - NOSE
	var p := at(ways.taxi, end)
	return global_transform * Transform3D(Basis.looking_at((p - at(ways.taxi, end - 1.0)) * Vector3(1, 0, 1)), p)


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


func _forget() -> void:
	if car.react:
		car.react.life.react.others.erase(car.react)
		car.react = null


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


## The keeper in the back seat: free to look round, and theirs again when it stops.
func _sit() -> void:
	var n: Node3D = car.node
	_yaw = n.global_rotation.y
	keeper.sit(n.global_transform * SEAT, _yaw, EYE)
	keeper.cam.rotation.x = -0.04
	Sfx.play("seat_sink", null, 0.88)
	_sitter = KeeperBody.new(keeper)
	_cab_inside(true)
	n.add_child(_sitter)
	_sitter.transform = Transform3D(Basis.from_scale(Vector3.ONE * SMALL), SEAT + Vector3(0, CUSHION - 0.64 * SMALL, 0))
	LookoutBench.pose_seated(_sitter, CUSHION, -0.35)
	Sfx.radio(-1)
	_radio.tune(CarRadio.STATIONS.find_custom(func(s): return s.genre == "Jazz") + 1)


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
	_cab_inside(false)
	_radio.off()
	Sfx.radio_off = false   # the night's music comes back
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
	if state == "ride" and _said + 1 < LINES.size() and car.s / float(ways.taxi.stops[-1].s) > LINES[_said + 1][0]:
		_said += 1
		_say(LINES[_said][1])
	sub.type(dt, CPS, TalkType.voice(NAME))
	if sub.typed():
		_hush -= dt
	sub.modulate.a = move_toward(sub.modulate.a, 1.0 if _hush > 0.0 else 0.0, dt * 3.0)


func _say(words: String) -> void:
	sub.say(NAME, words)
	_hush = 2.8


# ---------------------------------------------------------------- the check

## The whole ride, stepped as fast as it goes: parked on the asphalt, on the right, no faster than it may, standing at every red light and stop sign, filmed from every side,
## past the cars coming down, to the lay-by, where it waits until the keeper is clear; then on the ground, and gone.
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
	if ways.taxi.stops.filter(func(q): return q.light < 0).size() != 3:   # and the lay-by, the last
		return "its way through town should have two stop signs"
	use.interact(keeper)
	for q in ways.taxi.stops:   # stopped at its line, there is a light of its own to see beyond the junction
		if q.light >= 0:
			var here := at(ways.taxi, q.s)
			var on := (global_basis * (here - at(ways.taxi, q.s - 1.0))).normalized()
			if not get_tree().get_nodes_in_group("traffic_signal").any(func(l):
					return l.group == q.light and l.global_basis.z.dot(on) < -0.6 and l._halos.any(func(lamp):
							var to: Vector3 = (lamp.global_position - to_global(here)) * Vector3(1, 0, 1)
							return to.length() > 6.0 and to.length() < 40.0 and on.angle_to(to) < deg_to_rad(20.0))):
				return "from the stop line %.0f m along no light of its own is in sight" % q.s
	var road := world.road
	var stood := {}
	var secs := 0.0
	var i := 0
	while state in ["board", "ride"]:
		step(0.05)
		view.tell(0.05)
		clock += 0.05
		secs += 0.05
		i += 1
		if state in ["board", "ride"] and (not view.rolling() or not view.cam.current):
			return "nothing films the ride %.0f m along" % car.s
		if secs > 600.0:
			return "after 10 minutes it is only %.0f m along (waiting for '%s')" % [car.s, car.why]
		if state != "ride":
			continue
		if not _radio.playing or not Sfx.radio_off or _radio.stream.resource_path not in CarRadio.STATIONS[-1].tracks:
			return "its radio is not on the jazz station"
		var w: Dictionary = car.lay
		for q in w.stops.slice(0, -1):
			var d: float = q.s - NOSE - car.s
			if absf(d) < 1.2 and car.v < 0.1:
				stood[q.s] = true
			if d < -0.1 and d > -0.5:   # over the line
				if q.light < 0 and not stood.has(q.s):
					return "it ran the stop sign %.0f m along" % q.s
				if q.light >= 0 and TrafficSignal.phase(q.light, clock) == "Red":
					return "it ran a red light %.0f m along" % q.s
		if _cruise.attenuation_model != AudioStreamPlayer3D.ATTENUATION_DISABLED or maxf(_cruise.volume_db, car.engine.volume_db) < -9.0:
			return "the motor is too quiet from the back seat"
		if car.v >= ROAD_TOP * 0.82 and (_cruise.volume_db < -5.0 or car.engine.volume_db > -65.0):
			return "the taxi is not cruising on the open road"
		if car.v > ROAD_TOP + 0.1:
			return "it goes %.1f m/s" % car.v
		if i % 10:
			continue
		var at := road.to_local(car.node.global_position)
		var f: float = road.progress(car.node.global_position)
		if f < 0.97 and at.z > Driveway.Z1 + 12.0:   # on the mountain road: its own side of the middle, its height, upright
			var s: float = f * road.path_s[-1]
			var k: int = clampi(road.path_s.bsearch(s), 1, road.path.size() - 2)
			var lat: float = (at - road.path[k]).dot(road.tangent(s).cross(Vector3.UP))
			if lat > -0.4 or lat < -2.6 or absf(at.y - road.path[k].y) > 0.6 or car.node.global_basis.y.y < 0.85:
				return "at %.0f m of the road it is %.1f m off the middle, %.1f m over it" % [s, lat, at.y - road.path[k].y]
		if keeper.global_position.distance_to(car.node.global_transform * SEAT) > 0.3:
			return "the keeper fell out %.0f m along" % car.s
	if stood.is_empty():
		return "it stopped nowhere on the way"
	print("taxi: %.0f m in %.0f s, stood at %d of %d signs and lights" % [car.s, secs, stood.size(), ways.taxi.stops.size() - 1])
	if view.seen.size() != TaxiView.SHOTS.size() + TaxiView.LAST.size():
		return "the ride showed %d of its %d shots" % [view.seen.size(), TaxiView.SHOTS.size() + TaxiView.LAST.size()]
	if meets.is_in_group("road_traffic"):
		return "it looks out for the cars that only pass it by, and they could hold it up"
	if meets.passed < 3 or meets.closest < 2.1:
		return "%d cars came the other way, the nearest %.1f m from its middle (the road is %.0f m; %s)" % [meets.passed, meets.closest, road.path_s[-1], meets.pool.map(func(c): return [c.get("sent"), c.out, c.s])]
	print("taxi: %d cars came the other way, the nearest %.1f m from its middle" % [meets.passed, meets.closest])
	for _k in 20 * 12:
		step(0.05)
	if state != "drop" or not keeper.cam.current:
		return "it did not wait for the keeper to get clear of it (%s), or they do not see with their own eyes" % state
	if _cruise.attenuation_model != AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE:
		return "the taxi still sounds close after getting out"
	if _radio.playing or Sfx.radio_off:
		return "its radio did not hand the music back to the night"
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
