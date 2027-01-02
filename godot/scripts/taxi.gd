class_name Taxi
extends TownTraffic
## The taxi at Maplewood Falls Station that takes a new keeper up to Ada's inn (Christian, 2026-12-25). You get in by its right back door and it
## drives off; a short film of it going through the town (taxi_view.gd; Christian, 2027-01-01), and it pulls into the inn's lay-by, its tyres marking the snow. The keeper climbs out; it waits until
## they are clear of it, backs onto the lane and goes home to town.
## arrival.gd adds it to the World at a new game's start. Its node is the town's space, though it is no part of the town: that hides once it is up the road.
## Where it waits is on `taxi` in data/town_lanes.json (blender/town_lanes.py), the film's way round the town is `tour` there; the rest is laid here. The car is npc_taxi.glb (build_npc_cars.py),
## its inside clay_taxi_inside.glb (build_taxi_inside.py).

const INSIDE := "res://assets/models/clay_taxi_inside.glb"
const WAITS := 7.0            ## m along its way it stands at the station: all four corners on the turnaround's asphalt
const ROAD_TOP := 14.5        ## m/s at which its motor is all road (_motor_mix)
const LANE_TOP := 5.5         ## m/s up the inn's lane
const SIDE := 2.4             ## m/s2 sideways round a bend, and SLOW braking for it (town_lanes.py)
const SLOW := 2.6
const COMES := 17.0           ## m from the lay-by's end it is when we see it again
const TRAIL := 15.0           ## m it has driven up by then, its marks in the snow behind it: pressed while the film's last shot runs (_tread)
const TYRES := [Vector3(-0.8, 0, -AXLE), Vector3(0.8, 0, -AXLE), Vector3(-0.8, 0, 1.7), Vector3(0.8, 0, 1.7)]   ## where they touch the ground (npc_taxi.glb's wheels)
const SPARE := 3.0            ## m each way out carries on past where it starts and ends, so the car has a heading there
const SLOT := 0               ## the lay-by's nearest the inn
const ASKEW := 0.24          ## rad it stands turned from a guest's car there, its nose toward the inn, and ASIDE m nearer the road
const ASIDE := 0.5
const TURN_TOP := 2.2         ## m/s over the last TURN_M m in
const TURN_M := 9.0
const BACK_R := 4.2           ## m: the bend it backs out in, as tight as its wheels go
const FAR_SIDE := -1.35       ## m from the lane's middle its rear axle stops turning, backing; it rolls LAST m on, its wheels straight again
const LAST := 0.6
const STRAIGHT := 1.6
const SHIFT_S := 0.9          ## s it stands while the driver finds first gear and turns the wheel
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
var state := "wait"           ## wait, board, off, tour, in, drop, back, home
var use: Usable
var sub: Subtitle
var _t := 0.0                 ## s in this state
var _hush := 0.0              ## s until the line on screen fades
var _yaw := 0.0
var _sitter: KeeperBody
var _door: Node3D
var _snd: AudioStreamPlayer3D   ## the door
var _cruise := AudioStreamPlayer3D.new()
var _marks := TyreTracks.new()
var _trod := -1.0             ## how far along the way in its marks are pressed already
var view: TaxiView
var hello := HELLO
var bye := BYE
var first := 0                ## the film's shot it starts with (taxi_home.gd)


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
	for w: Dictionary in ways.values():
		_settle(w, w.pts, w.v, 0, w.pts.size())
	_lay_inn()
	car["lay"] = ways.taxi
	var n: Node3D = car.node
	add_child(n)
	_furnish(n)
	_door = n.find_child("DoorBR", true, false)
	_door.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # swung every frame, with the hand on it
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
	use.label = func(): return "E: ride to the cabin" if state == "wait" else ""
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
	view.make_arms()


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
	_soon(-1)


# ---------------------------------------------------------------- the ways

## The way up the inn's lane into the lay-by, its rear axle's (`pull` 0), as are the two out again: a turn in three, as a cab does.
## Those two are laid when it sets off, from just where it stands, and go STRAIGHT at first: `even` rounds a bend off from 1.5 m before it.
func _lay_inn() -> void:
	var drive := world.get_parent().find_child("Driveway", true, false) as Driveway
	var road := world.road
	var stop := drive.slot(SLOT)   # the lay-by's nearest the inn, not square to the lane: it only stops to let someone out
	stop = Transform3D(stop.basis.rotated(Vector3.UP, ASKEW), stop.origin + stop.basis.x * ASIDE)
	var n := -stop.basis.z
	var up := GuestCar.way_in(stop, road, car.rear, COMES * 2.0)
	up[-1] = stop.origin + n * 15.0   # on past where it stops, so it does not come to the end of its way there
	up = CarSteer.even(up)
	_way("in", up, LANE_TOP, stop.origin, NOSE)


## Its rear axle in the road's space, flat, and which way its nose points there.
func _stands() -> Array[Vector3]:
	var here: Transform3D = world.road.global_transform.affine_inverse() * car.node.global_transform
	var n: Vector3 = -(here.basis.z * Vector3(1, 0, 1)).normalized()
	return [here.origin * Vector3(1, 0, 1) - n * car.rear, n]


## Tail first to the lane's far side, its nose swinging toward the road.
func _lay_back() -> void:
	var at_ := _stands()
	var n := at_[1]
	var e := at_[0] - n * STRAIGHT
	var c := e - Vector3(-n.z, 0, n.x) * BACK_R
	var back := PackedVector3Array([at_[0] + n * (SPARE + car.rear), e])
	var nose := n
	var turned := 0.0
	while turned < 1.2 and back[-1].x - Driveway.cx(back[-1].z) > FAR_SIDE:
		turned += 0.03
		nose = n.rotated(Vector3.UP, -turned)
		back.append(c + (e - c).rotated(Vector3.UP, -turned))
	var b := back[-1] - nose * LAST
	back.append(b - nose * (SPARE + car.rear))
	_way("back", CarSteer.even(back), 1.3, b, NOSE - car.rear, true)


## And forward, round into the lane and down the road, on its right.
func _lay_home() -> void:
	var road := world.road
	var at_ := _stands()
	var n := at_[1]
	var line := PackedVector3Array()
	var z := 36.0
	while z < Driveway.Z1 + 3.0:
		line.append(Vector3(Driveway.cx(z) + lerpf(1.5, -1.0, smoothstep(52.0, 66.0, z)), 0, z))
		z += 0.25
	for i in road.path.size():
		var p: Vector3 = road.path[i]
		if p.z > Driveway.Z1 + 3.0 or absf(p.x - Driveway.DX) > 6.0:
			p += road.path_r(i) * (lerpf(-1.5, GuestCar.KEEP_RIGHT, smoothstep(52.0, 68.0, p.z)) if road.path_s[i] < 40.0 else GuestCar.KEEP_RIGHT)
			line.append(Vector3(p.x, 0, p.z))
		if road.path_s[i] > HOME:
			break
	var bend := CarSteer.swing(line, at_[0] + n * STRAIGHT, Vector3(-n.z, 0, n.x))
	var home := PackedVector3Array([at_[0] - n * SPARE])
	var round_: PackedVector3Array = bend[0]
	round_.reverse()
	home.append_array(round_)
	home.append_array(line.slice(bend[1] + 1))
	_way("home", CarSteer.even(home), 6.0, Vector3.INF, 0.0)


## `pts` (the road's space) as the way `k`, driven at `top` or less; its stop line is where the car stands with its rear axle, or its middle, at `stop`.
func _way(k: String, pts: PackedVector3Array, top: float, stop: Vector3, on: float, back := false) -> void:
	var i := 0
	for j in pts.size():
		if stop != Vector3.INF and pts[j].distance_to(stop) < pts[i].distance_to(stop):
			i = j
	var s := i * step_m + (stop - pts[i]).dot((pts[i + 1] - pts[i]).normalized()) if stop != Vector3.INF else 0.0
	var y: float = to_local(world.road.to_global(pts[0])).y if k == "in" else ways["in"].pts[-1].y
	var here := PackedVector3Array()
	for p in pts:
		var q := to_local(world.road.to_global(p))
		here.append(Vector3(q.x, y, q.z))
	var v := PackedFloat32Array()
	v.resize(here.size())
	v.fill(top)
	if k == "in":
		for j in range(maxi(0, i - int(TURN_M / step_m)), v.size()):
			v[j] = TURN_TOP
	ways[k] = {"stops": [{"s": s + on, "light": -1}] if stop != Vector3.INF else [], "pull": 0.0, "back": back}
	_settle(ways[k], here, _speeds(here, v), 0, here.size())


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
			keeper.process_mode = Node.PROCESS_MODE_DISABLED   # the view climbs in, they follow once it sits
			_say(hello)
			view.start()
		"off":
			car.stop = 99   # no red light holds up the film
			view.drive_off()
			_soon(first)
		"tour":
			_sitter.own_eyes(false)
			_cut(first)
		"in":
			_door.rotation.y = 0.0
			if _sitter == null:
				_sit()
			_sitter.own_eyes(false)
			accel = 1.4
			_start("in")
			_tread(1.0)   # what is left of it, if Esc came before the last shot's end
			car.s = _seen_at()
			car.v = ways["in"].v[int(car.s / step_m)]
			_place(car)
			car.node.reset_physics_interpolation()
			_yaw = car.node.global_rotation.y
			_carry()
			keeper.reset_physics_interpolation()
			view.arrive()
			_soon(-1)
		"drop":
			_say(bye)
			_sitter.own_eyes(true)   # before the cut: a step later you looked at your own face from inside
			view.climb_out()
		"back":
			_lay_back()
			_start("back", SPARE)
		"home":
			_lay_home()
			_start("home", SPARE + car.rear)
			car.fare = false


func _start(way: String, from := SPARE) -> void:
	car.merge({"way": way, "lay": ways[way], "s": from, "v": 0.0, "stop": 0, "held": 0.0, "see": 0.0, "wait": 0.0, "tooted": false}, true)


## How far along the way in it is when we see it at the inn.
func _seen_at() -> float:
	return float(ways["in"].stops[-1].s) - NOSE - COMES


## Its marks up the lane to there, all of them at `k` 1, though it is still being filmed in town: all at once at the cut they would be a hitch.
func _tread(k: float) -> void:
	var to := _seen_at()
	var from := maxf(SPARE, to - TRAIL)
	if _trod < 0.0:
		_trod = from
	while SnowTrails.inst and _trod < lerpf(from, to, k):
		var s := _trod - float(car.rear)   # its rear axle: that is what follows the way in
		var xf := global_transform * Transform3D(Basis(Vector3.UP, _yaw_at(ways["in"], s)), at(ways["in"], s)).translated_local(Vector3(0, 0, -car.rear))
		for i in 4:
			_marks.roll(i, xf * (TYRES[i] as Vector3))
		_trod += TyreTracks.STEP


func _mark() -> void:
	if SnowTrails.inst:
		for i in 4:
			_marks.roll(i, car.node.global_transform * (TYRES[i] as Vector3))


## The taxi put down where shot `i` of the film starts, already under way, and the town's other cars out of its way.
func _cut(i: int) -> void:
	_start("tour", TaxiView.SHOTS[i].s)
	car.stop = 99
	car.v = ways.tour.v[int(car.s / step_m)]
	for _k in 30:   # its wheels as the bend it is in has them
		car.steer.aim(_bend(car, ways.tour), AXLE + car.rear, 1.0 / 30.0)
	_place(car)
	car.node.reset_physics_interpolation()
	for t in get_tree().get_nodes_in_group("road_traffic"):
		if t is TownTraffic and t != self:
			for o in t.live():
				if _flat(o.node.position, car.node.position) < 45.0:
					t._put_away(o)
	_yaw = car.node.global_rotation.y
	_carry()
	keeper.reset_physics_interpolation()
	view.film(i)
	_soon(i + 1)


## The ground round shot `i`, or the inn's after the last, is made while the one before it runs: at the cut it was a stutter. -1: no more of them.
func _soon(i: int) -> void:
	if SnowTrails.inst:
		SnowTrails.inst.soon = Vector3.INF if i < 0 else slot_at() * TaxiView.INN_EYE if i >= TaxiView.SHOTS.size() else global_transform * (TaxiView.SHOTS[i].eye[0] as Vector3)


## Esc: straight to the inn.
func skip() -> void:
	if state in ["board", "off", "tour"]:
		_go("in")


func step(dt: float) -> void:
	_t += dt
	_talk(dt)
	match state:
		"wait":
			if keeper.global_position.distance_to(world.road.to_global(Vector3.ZERO)) < 60.0:   # they walked
				queue_free()
		"board":
			for k in [["door_open", 0.5], ["door_close", 2.48]]:
				if view.passed(k[1], _t, dt):
					_sound(k[0])
			if view.passed(1.7, _t, dt):
				Sfx.play("seat_sink")
			if view.passed(2.3, _t, dt):
				_sit()
			if _t > view.climb_s():
				_go("off")
		"off":
			_drive(car, dt)
			if _t > TaxiView.OFF_S:
				_go("tour")
		"tour":
			_drive(car, dt)
			if view.shot == TaxiView.SHOTS.size() - 1:
				_tread(_t / float(TaxiView.SHOTS[-1].secs))
			if _t > TaxiView.SHOTS[view.shot].secs:
				_t = 0.0
				if view.shot + 1 < TaxiView.SHOTS.size():
					_cut(view.shot + 1)
				else:
					_go("in")
		"in":
			_drive(car, dt)
			if _there():
				_go("drop")
		"drop":
			if view.shown == "out":
				_climb_out(dt)
			elif _from_keeper() > CLEAR:
				_go("back")
		"back":
			if _t < SHIFT_S or _from_keeper() < BESIDE:   # its nose swings out as it backs: not into them
				_stand_still(dt)
			else:
				_drive(car, dt)
			if _there():
				_go("home")
		"home":
			if _t < SHIFT_S:
				_stand_still(dt)
			else:
				_drive(car, dt)
	if state in ["in", "back", "home"]:
		_mark()
	if _sitter:
		_carry()


## The beats of getting out, as the view has them (TaxiView.OUT_AT).
func _climb_out(dt: float) -> void:
	for k in [["door_open", 0.56], ["door_close", 2.6]]:
		if view.passed(k[1], _t, dt):
			_sound(k[0])
	if view.passed(1.2, _t, dt):
		_stand()
		view.to_own_eyes()
	for s in [1.45, 1.85]:
		if view.passed(s, _t, dt):
			Sfx.step(keeper.global_position)
	if _t > view.out_s():
		view.stop()
		_door.rotation.y = 0.0
		keeper.body.own_eyes(false)
		keeper.process_mode = Node.PROCESS_MODE_INHERIT
		keeper.hands.stow = 0.0
		keeper.hands.set_shown(true)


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


## Standing, its front wheels turning to where it sets off.
func _stand_still(dt: float) -> void:
	car.v = move_toward(car.v, 0.0, BRAKE * dt)
	car.steer.aim(_bend(car, ways[car.way]), AXLE + car.rear, dt)
	_place(car)


func _sound(n: String) -> void:
	_snd.stream = load(GuestCar.SND + n + ".wav")
	_snd.pitch_scale = car.engine.tone
	_snd.play()


## The keeper in the back seat, until it stops.
func _sit() -> void:
	var n: Node3D = car.node
	_yaw = n.global_rotation.y
	keeper.process_mode = Node.PROCESS_MODE_INHERIT
	keeper.body.own_eyes(false)
	keeper.sit(n.global_transform * SEAT, _yaw, EYE)
	keeper.cam.rotation.x = -0.04
	_sitter = KeeperBody.new(keeper)
	n.add_child(_sitter)
	_sitter.transform = Transform3D(Basis.from_scale(Vector3.ONE * SMALL), SEAT + Vector3(0, CUSHION - 0.64 * SMALL, 0))
	LookoutBench.pose_seated(_sitter, CUSHION, -0.35)
	_sitter.own_eyes(true)


func _carry() -> void:
	var n: Node3D = car.node
	var yaw := n.global_rotation.y
	keeper.global_position = n.global_transform * SEAT
	keeper.rotation.y += wrapf(yaw - _yaw, -PI, PI)
	_yaw = yaw
	keeper.hands.stow = 1.0   # nothing passing by the window can be used...
	keeper.hands.set_shown(GameState.n.get("nbOpen", false))   # ...or held up to it, but the map and the notebook
	Snowfall.dry[self] = [n.global_transform.translated_local(Vector3(0, 1.0, 0.3)).affine_inverse(), Vector3(0.8, 0.5, 1.35)]


## On their feet beside the car, but not the player's yet: the view is still climbing out (_climb_out).
func _stand() -> void:
	_sitter.queue_free()
	_sitter = null
	Snowfall.dry.erase(self)
	var at: Vector3 = car.node.global_transform * DOOR
	var hit := _ground(to_local(at) + Vector3.UP * 0.3)
	keeper.stand((hit.position if hit else at) + Vector3.UP * 0.05)
	var to := world.road.to_global(Vector3(Driveway.cx(44.0), 0, 44.0)) - at   # to the lane, clear of the car
	keeper.rotation.y = atan2(-to.x, -to.z)
	keeper.cam.rotation = Vector3.ZERO
	keeper._blend = {}   # the view climbs out itself
	keeper.reset_physics_interpolation()
	keeper.body.own_eyes(true)
	keeper.process_mode = Node.PROCESS_MODE_DISABLED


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

## All of it, stepped as fast as it goes: parked on the asphalt, in by the back door, the film with the taxi in every shot of it, into the lay-by without a jolt or
## a slide, its front wheels turning and its tyres marking the snow; the keeper climbs out, no arm cut off on the way in or out, and it waits until they are clear;
## then out backwards and gone.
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
	var film := 0.0
	var wide := 0.0      # the door
	var seen := {}       # the shots with the taxi in them half way through
	var lock := 0.0
	var was := Transform3D()
	var turned := 0.0
	var jolt := 0.0
	var there := false   # its first step at the inn is the cut, not a jolt
	while state in ["board", "off", "tour", "in"]:
		step(1.0 / 60.0)
		view._process(1.0 / 60.0)
		secs += 1.0 / 60.0
		wide = maxf(wide, _door.rotation.y)
		if state in ["board", "off", "tour", "in"] and (not view.rolling() or not view.cam.current):
			return "nothing films it %.1f s in, '%s'" % [secs, state]
		if view.find_children("*", "ColorRect", true, false).any(func(r): return r.is_visible_in_tree() and r.color.a > 0.0):
			return "something darkens the picture in '%s': the views are cut, never faded" % state
		for a in view._arms:
			if FpArm.wrong(a) != "":
				return "getting in, %.2f s: %s" % [_t, FpArm.wrong(a)]
		if secs > 65.0:
			return "after 65 s it is still '%s', %.0f m along (waiting for '%s')" % [state, car.s, car.why]
		if state == "off" and (_sitter == null or _door.rotation.y != 0.0):
			return "it drives off with the door open or nobody in it"
		if state == "tour":
			film += 1.0 / 60.0
			if absf(_t - TaxiView.SHOTS[view.shot].secs / 2.0) < 0.1 and view.cam.is_position_in_frustum(car.node.global_transform * Vector3(0, 0.8, 0)):
				seen[view.shot] = true
		if not there:
			there = state == "in"
			was = car.node.global_transform
			continue
		lock = maxf(lock, absf(car.steer.wheel))
		if CarSteer.slid(was, car.node.global_transform, car.rear):
			return "coming in, it slides sideways at %s" % road.to_local(car.node.global_position)
		var turn: float = car.node.global_basis.get_rotation_quaternion().angle_to(was.basis.get_rotation_quaternion())
		jolt = maxf(jolt, absf(turn - turned))
		turned = turn
		was = car.node.global_transform
		var under := _ground(car.node.position)
		if under.is_empty() or absf(to_local(under.position).y - car.node.position.y) > 0.15:
			return "coming in, it is not on the ground, at %s" % road.to_local(car.node.global_position)
		if keeper.global_position.distance_to(car.node.global_transform * SEAT) > 0.3:
			return "the keeper fell out %.0f m along" % car.s
	if wide < 0.9:
		return "its back door only opened %.2f radians" % wide
	if seen.size() < TaxiView.SHOTS.size() or film < 20.0 or film > 30.0:
		return "the film is %.1f s long, with the taxi in shots %s of %d" % [film, seen.keys(), TaxiView.SHOTS.size()]
	if lock < 0.4 or absf(car.steer.wheel) > 0.2:
		return "turning in, its front wheels went to %.2f of their lock, and it stands with them at %.2f" % [lock, car.steer.wheel]
	if view.cam.global_basis.z.y > 0.6 or view.shown != "out":   # it stands, and the climb out has begun, the inn still in the picture
		return "it is not the inn that is filmed at the end"
	if jolt > 0.01:
		return "it jolts by %.3f radians from one step to the next as it comes in" % jolt
	print("taxi: at the inn after %.1f s, its worst jolt %.4f radians" % [secs, jolt])
	if _marks._s.min() < COMES * 0.6:
		return "its tyres only marked %.1f m of snow on the way up" % _marks._s.min()
	wide = 0.0
	var reached := [0.0, 0.0]   # s each hand is on the door
	if not _sitter._eyes:
		return "back in the seat, the picture is taken from inside the keeper's own head"
	while view.rolling():
		step(1.0 / 60.0)
		view._process(1.0 / 60.0)
		secs += 1.0 / 60.0
		wide = maxf(wide, _door.rotation.y)
		for i in 2:
			reached[i] += 1.0 / 60.0 if view._arms[i].visible else 0.0
			if FpArm.wrong(view._arms[i]) != "":
				return "getting out, %.2f s: %s" % [_t, FpArm.wrong(view._arms[i])]
		if secs > 75.0:
			return "the keeper never gets out"
	if wide < 0.9 or reached.min() < 0.5 or _door.rotation.y != 0.0:
		return "getting out, the door opened %.2f radians, the hands were on it for %s s and it was left at %.2f" % [wide, reached, _door.rotation.y]
	for _k in 20 * 8:
		step(0.05)
	if state != "drop" or not keeper.cam.current or not keeper.can_process():
		return "it did not wait for the keeper to get clear of it (%s), or they do not see with their own eyes" % state
	var off := road.to_local(keeper.global_position)
	if keeper.seated or absf(off.y) > 1.5 or off.distance_to(Vector3(Driveway.cx(44.0), off.y, 44.0)) > 12.0:
		return "it left the keeper at %s" % off
	keeper.global_position = road.to_global(Vector3(Driveway.cx(38.0) - 6.0, off.y + 0.1, 30.0))   # on toward the cabin
	var left := 0.0
	var right := 0.0
	for _k in 60 * 90:
		if is_queued_for_deletion():
			return "" if left > 0.4 and right < -0.4 else "on its way out its front wheels only turned from %.2f to %.2f" % [right, left]
		was = car.node.global_transform
		var on := state
		step(1.0 / 60.0)
		left = maxf(left, car.steer.wheel)
		right = minf(right, car.steer.wheel)
		if state in ["back", "home"] and car.v == 0.0:
			if was.origin.distance_to(car.node.global_position) > 0.03:
				return "standing, it jumps %.3f m onto its way %s (%s)" % [was.origin.distance_to(car.node.global_position), state, was.affine_inverse() * car.node.global_position]
		elif state in ["back", "home"] and CarSteer.slid(was, car.node.global_transform, car.rear):
			return "on its way %s (from %s) it slides sideways at %s" % [state, on, road.to_local(car.node.global_position)]
		var under := _ground(car.node.position)
		if under and absf(to_local(under.position).y - car.node.position.y) > 0.3:
			return "on its way %s it is %.1f m off the ground" % [state, car.node.position.y - to_local(under.position).y]
		if under.is_empty() and car.fade > 0.1:
			return "on its way %s there is no ground under it, at %s" % [state, road.to_local(car.node.global_position)]
	return "it never went home (%s, %.0f m along, waiting for '%s')" % [state, car.s, car.why]
