class_name TownTraffic
extends Node3D
## Other people driving round Maplewood Falls (2.0, Kevin 2026-12-23; docs/superpowers/specs/2026-12-23-town-cars-design.md): three
## cars about in the afternoon, one of an evening, none late or in a blizzard. Each comes in off the mountain road, takes one of the ways
## in data/town_lanes.json (blender/town_lanes.py lays them along the town's own streets) and goes out the way it came. It stops at red
## lights and stop signs, for the keeper, the keeper's car, anyone on the road and the car ahead, toots if kept waiting, and toots back
## at a horn; people at a kerb wait for it (TownReact.others). There are only four, one of each kind, made with the town and used again.

const LANES := "res://data/town_lanes.json"
const CarModel := preload("res://scripts/npc_car_model.gd")
const PAINT := {"wagon": Color("2F5E4E"), "sedan": Color("7FA3A8"), "pickup": Color("9B3A2E"), "hatch": Color("C9A24A"), "taxi": Color("F0B02C")}
const NOSE := 2.15         ## m from its middle to the front bumper
const AXLE := 1.3
const WHEEL_R := 0.34
const BRAKE := 4.0
const STAND_OFF := 1.8     ## m short of anyone it stands
const HALF := 1.0          ## half its width, and a little air
const WAIT_TOOT := 4.0     ## s kept waiting by the keeper before a polite toot
const SIGN_S := 1.3        ## s it stands at a stop sign
const LEAD := 110.0        ## m out along the mountain road it appears
const FAR := 260.0         ## m from the middle of town past which nobody sees any of it
const LANE := 1.55         ## town_lanes.py's
const LIGHT_E := 4.0
const PULL := 1.8          ## m ahead of the rear axle a car follows its lane: the back cuts a bend as much as the front swings out of it

var pool: Array = []       ## the four: {node, model, look, wheels, lights, engine, react, out, way, s, v, ...}
var step_m := 0.5
var accel := 1.6
var watch := 14.0          ## m ahead of its nose it watches
var ways := {}             ## name -> {pts, v, stops} in town space; `flat` until _lay has found the ground
var next := 4.0            ## s to the next one setting off
var clock := -1.0          ## the check's own seconds for the traffic lights (-1: the real ones)
var manual := false        ## the check steps it itself
var stand_in: Node3D       ## the check's own somebody: the townsfolk stand still while it plays minutes, some of them mid-crossing
var _far := true           ## the keeper is out of its range
var _rng := RandomNumberGenerator.new()
var _order := 0


## `set_`: which of the lanes in LANES (taxi.gd has its own).
func _init(kinds := CarModel.SCENES.keys(), set_ := "routes") -> void:   # on the town's worker thread, so nothing hitches when the first one drives in
	name = "Traffic"
	_rng.seed = 41 + int(GameState.g.get("night", 1)) * 17
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LANES))
	step_m = d.step
	for k in d[set_]:
		var r: Dictionary = d[set_][k]
		var pts := PackedVector3Array()
		for p in r.pts:
			pts.append(Vector3(p[0], 0, p[1]))
		ways[k] = {"pts": pts, "v": PackedFloat32Array(r.v), "stops": r.stops.map(func(q): return {"s": q.i * step_m, "light": int(q.get("light", -1))}), "laid": false}
	for kind in kinds:
		pool.append(_make(kind))


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:   # those never driven are in no tree to be freed with
		for c in pool:
			if is_instance_valid(c.node) and c.node.get_parent() == null:
				c.node.free()


func _ready() -> void:
	add_to_group("road_traffic")   # car_trip.gd honk: scare()


func _make(kind: String) -> Dictionary:
	var n := RoadTraffic.CAR.instantiate() as Node3D
	n.set_script(TownCar)
	n.name = "Town_" + kind
	var m := n.get_node("Model")
	m.kind = kind
	m.build()
	CarRider.seat((load(CarRider.CABBIE) if kind == "taxi" else CarRider.made_up(_rng)).instantiate(), m)
	var look := CarModel.paint(n, PAINT[kind])
	var snd := TrafficMotor.new(kind)
	n.add_child(snd)
	return {"node": n, "look": look, "wheels": ["WheelFL", "WheelFR", "WheelBL", "WheelBR"].map(func(w): return m.find_child(w, true, false)),
		"lights": [n.get_node("HeadlightL"), n.get_node("HeadlightR")], "engine": snd, "react": null, "out": false,
		"way": "", "s": 0.0, "v": 0.0, "roll": 0.0, "steer": CarSteer.new(), "rear": 1.7 if kind == "taxi" else AXLE, "fade": 0.0, "wait": 0.0, "waited": 0.0, "tooted": false, "held": 0.0, "stop": 0,
		"see": 0.0, "gap": INF, "why": "", "order": 0}


## How many are about at hour `h` (14 to 30).
static func about(h: float) -> int:
	if GameState.n.get("event", "") == "blizzard" or h >= 22.0 or h < 7.0:
		return 0
	return 3 if h < 18.0 else 1


func live() -> Array:
	return pool.filter(func(c): return c.out)


## Those and the taxi, or the taxi's town's cars.
func _about() -> Array:
	var out := []
	for t in get_tree().get_nodes_in_group("road_traffic"):
		if t == self or t is TownTraffic and t.is_visible_in_tree():
			out += t.live()
	return out


func _life() -> TownLife:
	return get_parent().get_node_or_null("Life") as TownLife


func _physics_process(dt: float) -> void:
	if not manual:
		step(dt)


var _awake := 0.0   ## s since the town came on, the keeper still a way off
var _owed := 0   ## cars still to put on the streets

func step(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if not manual and (cam == null or to_local(cam.global_position).distance_to(Vector3(90, 0, 10)) > FAR):
		_far = true
		_owed = 0
		_awake += dt
		if _awake > 3.0:   # the town is all awake, its ground too (world.gd _wake)
			for w in ways.values():
				if not w.laid:
					_lay(w, 1000 if DisplayServer.get_name() == "headless" else 250)
					break
		for c in live():
			_put_away(c)
		return
	if _far and not manual:   # the keeper is on the way in: some are already about, so none has to come in under their nose
		_far = false
		_owed = about(NightClock.sky_hour())
	if _owed > 0:   # one a tick
		_owed -= 1
		_already(ways.keys()[_rng.randi() % ways.size()])
	next -= dt
	if next <= 0.0 and _edge_clear():
		next = _rng.randf_range(5.0, 16.0)
		if live().size() < about(NightClock.sky_hour()):
			send(ways.keys()[_rng.randi() % ways.size()])
	for c in live():
		_drive(c, dt)


## Nobody to run into at the edge: the keeper is in town, not out on the road the cars come in by, and has not left the car there.
func _edge_clear() -> bool:
	if manual:
		return true
	for g in ["player", "player_car"]:
		var n := get_tree().get_first_node_in_group(g) as Node3D
		if n and to_local(n.global_position).x < 0.0:
			return false
	return true


## One that set off a while ago, somewhere on its way through the streets, clear of the others.
func _already(way: String) -> void:
	var c := send(way)
	if c.is_empty():
		return
	var w: Dictionary = ways[way]
	for _k in 20:
		var s: float = _rng.randf_range(0.2, 0.8) * w.pts.size() * step_m
		var p := at(w, s)
		if p.x > 8.0 and live().all(func(o): return o == c or _flat(o.node.position, p) > 15.0):
			c.s = s
			c.fade = 1.0
			while c.stop < w.stops.size() and w.stops[c.stop].s < s + NOSE:
				c.stop += 1
			_place(c)
			c.node.reset_physics_interpolation()
			return
	_put_away(c)


## The next car not out sets off along `way`, unless one is still by the start. Returns it, or {}.
func send(way: String) -> Dictionary:
	var free := pool.filter(func(c): return not c.out)
	if free.is_empty() or live().any(func(c): return c.s < 22.0):
		return {}
	if not ways[way].laid:
		_lay(ways[way])
	var c: Dictionary = free[_rng.randi() % free.size()]
	var n: Node3D = c.node
	if n.get_parent() == null:
		add_child(n)
	_order += 1
	c.merge({"out": true, "way": way, "s": 0.0, "v": 5.0, "fade": 0.0, "wait": 0.0, "waited": 0.0, "tooted": false, "held": 0.0, "stop": 0, "see": 0.0, "gap": INF, "why": "", "order": _order, "lay": ways[way]}, true)
	_shows.append(n)
	(n.get_node("Hull") as CollisionShape3D).disabled = false
	n.add_to_group("town_cars")
	_react(c)
	c.engine.play()
	_place(c)
	n.reset_physics_interpolation()
	return c


## People at a kerb wait for it.
func _react(c: Dictionary) -> void:
	var life := _life()
	if life:
		c.react = TownReact.new(life)
		c.react.car = c.node
		life.react.others.append(c.react)


## At the very end of a frame, one a frame: a car has its exhaust, and particles that come into view wait for the render thread to be
## done with the frame before. Anywhere else that is up to 10 ms of a frame.
func _process(_dt: float) -> void:
	if not _shows.is_empty():
		(_shows.pop_front() as Node3D).set_deferred("visible", true)


var _shows: Array = []


func _put_away(c: Dictionary) -> void:
	c.out = false
	_shows.erase(c.node)
	c.node.visible = false
	c.node.linear_velocity = Vector3.ZERO
	(c.node.get_node("Hull") as CollisionShape3D).set_deferred("disabled", true)
	c.node.remove_from_group("town_cars")
	c.engine.stop()
	if c.react:
		c.react.life.react.others.erase(c.react)
		c.react = null


## The way in and out along the mountain road put on the ends of `w`, and the ground's height under every point.
## `us`: for that long at a time, call it again until `laid` (all three in one go were a 10 ms step).
func _lay(w: Dictionary, us := 0) -> void:
	if w.has("going"):
		_settle.callv([w] + w.going + [us])
		return
	var road: Node3D = null
	for t in get_tree().get_nodes_in_group("road_traffic"):
		if t is RoadTraffic:
			road = t.road
	var pts: PackedVector3Array = w.pts
	var v: PackedFloat32Array = w.v
	var lead := 0
	var in_town := pts.size()
	if road and road.path.size() > 40:
		var a := PackedVector3Array()   # toward the town, right of the middle
		var b := PackedVector3Array()   # and away from it
		var s: float = road.path_s[-1] - LEAD
		while s < road.path_s[-1]:
			var i := clampi(road.path_s.bsearch(s), 1, road.path.size() - 1)
			var p: Vector3 = road.path[i - 1].lerp(road.path[i], (s - road.path_s[i - 1]) / maxf(0.01, road.path_s[i] - road.path_s[i - 1]))
			var r: Vector3 = road.tangent(s).cross(Vector3.UP) * LANE
			var q := to_local(road.to_global(p + r))
			if q.x > pts[0].x - 3.0:
				break
			a.append(q)
			b.insert(0, to_local(road.to_global(p - r)))
			s += step_m
		a = _gap(a, pts[0])
		b = PackedVector3Array(Array(_gap(PackedVector3Array([pts[-1]]), b[0]))) + b
		lead = a.size()
		var fast := PackedFloat32Array()
		fast.resize(lead)
		fast.fill(7.0)
		pts = a + pts + b.slice(1)
		var out := PackedFloat32Array()
		out.resize(b.size() - 1)
		out.fill(7.0)
		v = fast + v + out
	for q in w.stops:
		q.s += lead * step_m
	_settle(w, pts, v, lead, in_town, 0, pts[0].y, us)


## `w` is `pts` and `v` from now on, on the ground: `in_town` of them after `lead` are flat, the rest know about how high they are.
func _settle(w: Dictionary, pts: PackedVector3Array, v: PackedFloat32Array, lead: int, in_town: int, from := 0, y := NAN, us := 0) -> void:
	var t0 := Time.get_ticks_usec()
	if is_nan(y):
		y = pts[0].y   # the taxi's ways out of the inn start far below the town
	for i in range(from, pts.size()):
		if us and Time.get_ticks_usec() - t0 > us:
			w.going = [pts, v, lead, in_town, i, y]
			return
		if i < lead or i >= lead + in_town:   # out on the mountain road, which knows its own height
			y = pts[i].y
		var hit := _ground(Vector3(pts[i].x, y, pts[i].z))
		if hit:
			y = to_local(hit.position).y
		pts[i].y = y
	for _k in 4:   # the ground's small bumps, which shook the car
		for i in range(1, pts.size() - 1):
			pts[i].y = (pts[i - 1].y + pts[i].y * 2.0 + pts[i + 1].y) / 4.0
	w.pts = pts
	w.yaw = CarSteer.yaws(pts, w.get("pull", PULL))
	w.v = v
	w.erase("going")
	w.laid = true


## What lies under `p` (town space), cars and people aside: a ray from under the covered bridge's roof.
func _ground(p: Vector3) -> Dictionary:
	var g := to_global(p)
	var q := PhysicsRayQueryParameters3D.create(g + Vector3.UP * 1.6, g + Vector3.DOWN * 3.0)
	var skip: Array[RID] = []
	for i in 8:
		q.exclude = skip
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty() or hit.collider is StaticBody3D and not hit.collider is AnimatableBody3D:
			return hit
		skip.append(hit.rid)
	return {}


## `a` carried on to `to` in even steps.
func _gap(a: PackedVector3Array, to: Vector3) -> PackedVector3Array:
	var from: Vector3 = a[-1]
	var n := int(Vector2(from.x - to.x, from.z - to.z).length() / step_m)
	for k in range(1, n):
		a.append(from.lerp(to, float(k) / n))
	return a


func at(w: Dictionary, s: float) -> Vector3:
	var f := clampf(s / step_m, 0.0, w.pts.size() - 1.001)
	return w.pts[int(f)].lerp(w.pts[int(f) + 1], f - int(f))


# ---------------------------------------------------------------- driving

## Radians a metre the car turns (+ left) where it is about to be.
func _bend(c: Dictionary, w: Dictionary) -> float:
	var go := -1.0 if w.get("back", false) else 1.0
	var s: float = c.s + (float(w.get("pull", PULL)) - c.rear) * go + maxf(0.3, c.v * CarSteer.AHEAD)
	return wrapf(_yaw_at(w, s + 0.5) - _yaw_at(w, s - 0.5), -PI, PI) * go


func _drive(c: Dictionary, dt: float) -> void:
	var w: Dictionary = ways[c.way]
	var want: float = w.v[clampi(int(c.s / step_m), 0, w.v.size() - 1)]
	want = minf(want, CarSteer.stop_speed(_stop_ahead(c, w, dt), 1.7))
	c.see -= dt
	if c.see <= 0.0:   # ten looks a second
		c.see = 0.1
		c.gap = _look(c, w)
	else:
		c.gap -= c.v * dt
	want = minf(want, CarSteer.stop_speed(c.gap - STAND_OFF, 2.6))
	if c.v < 0.1 and want < 0.1 and c.gap < watch:
		c.wait += dt
		c.waited = maxf(c.waited, c.wait)
		if c.wait > WAIT_TOOT and not c.tooted and c.why == "keeper":
			c.tooted = true
			_toot(c)
	elif want > 0.5:
		c.wait = 0.0
		c.tooted = false
	var braking: bool = want < c.v - 0.1
	c.v = move_toward(c.v, want, (accel if want > c.v else BRAKE) * dt)
	c.s += c.v * dt
	# out at the far end; or behind one of the mountain road's cars, which stand still while the keeper is out of the car
	if not c.get("fare", false):   # never with the keeper in it (taxi.gd)
		c.fade = clampf(minf(c.fade + dt / (1.2 if c.why != "road" or c.wait < 2.0 else -1.2), (w.pts.size() * step_m - 3.0 - c.s) / 6.0), 0.0, 1.0)
	if c.fade <= 0.0 and c.s > 5.0:
		_put_away(c)
		return
	c.roll = fposmod(c.roll + c.v * dt / WHEEL_R, TAU)
	c.steer.aim(_bend(c, w), AXLE + c.rear, dt)
	_place(c)
	if c.react:
		c.react.look()
	var dark := CarParts.want_lights()
	for l in c.lights:
		l.visible = dark
		l.light_energy = LIGHT_E * c.fade
	c.look.head.emission_energy_multiplier = 2.5 if dark else 0.0
	c.look.tail.emission_energy_multiplier = 3.0 if braking or c.v < 0.2 else (1.0 if dark else 0.0)
	_motor_mix(c)


func _motor_mix(c: Dictionary) -> void:
	c.engine.volume_db = linear_to_db(maxf(0.0001, (0.35 + 0.4 * c.v / 7.0) * c.fade)) - 6.0
	c.engine.rev(c.v, 7.0)


## Metres from its nose to a light that is not green, or to a stop sign it has not stood at yet.
func _stop_ahead(c: Dictionary, w: Dictionary, dt: float) -> float:
	if c.stop >= w.stops.size():
		return INF
	var st: Dictionary = w.stops[c.stop]
	var d: float = st.s - NOSE - c.s
	if d < -0.6:   # past the line
		c.stop += 1
		return INF
	if d > 25.0:
		return INF
	if st.light >= 0:
		var p := TrafficSignal.phase(st.light, clock if clock >= 0.0 else Time.get_ticks_msec() / 1000.0)
		return INF if p == "Green" or p == "Amber" and d < c.v * c.v / 5.0 else d
	if d < 0.6 and c.v < 0.1:
		c.held += dt
		if c.held > SIGN_S and (_clear(c, at(w, st.s + 6.0)) or c.held > 12.0):
			c.held = 0.0
			c.stop += 1
			return INF
	return d


## Nobody driving within 14 m of `p`.
func _clear(c: Dictionary, p: Vector3) -> bool:
	for o in _about():
		if o != c and o.v > 0.3 and _flat(o.node.position, p) < 14.0:
			return false
	var k := get_tree().get_first_node_in_group("player_car") as Node3D
	return k == null or (k.get("linear_velocity") as Vector3).length() < 1.0 or _flat(to_local(k.global_position), p) > 14.0


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Metres from its nose to the first person or car on its way ahead (INF when clear); `why` says who.
func _look(c: Dictionary, w: Dictionary) -> float:
	var who := []   # [place, how near is too near, who]
	var here: Vector3 = c.node.position
	var keeper_car := get_tree().get_first_node_in_group("player_car") as Node3D
	if keeper_car and not manual:   # the check's keeper is on foot, the car wherever it was left
		var p := to_local(keeper_car.global_position)
		var f := (global_transform.basis.inverse() * keeper_car.global_basis.z).normalized() * AXLE
		var v: Vector3 = global_transform.basis.inverse() * keeper_car.get("linear_velocity")
		for q in [p + f, p - f, p + v * 0.7, p + v * 1.4]:   # where it is, and where it is about to be
			who.append([q, HALF + 0.95, "keeper"])
	for p: Node3D in get_tree().get_nodes_in_group("player"):
		if p.is_visible_in_tree() and (manual or not (keeper_car and keeper_car.get("driving"))):
			who.append([to_local(p.global_position), HALF + 0.5, "keeper"])
	var life := _life()
	for g: Node3D in get_tree().get_nodes_in_group("townfolk"):
		if not g.is_visible_in_tree() or manual and g != stand_in:
			continue
		var p := to_local(g.global_position)
		if _flat(p, here) < watch + 5.0:   # someone out on the road may be about to cross its lane
			who.append([p, HALF + (1.6 if life and life.react._on_road(g.global_position) else 0.35), "someone"])
	for o in _about():
		if o == c:
			continue
		var f: Vector3 = o.node.basis.z * AXLE
		for q in [o.node.position + f, o.node.position - f]:
			who.append([q, HALF + 0.95, "car"])
		if o.order < c.order and o.v > 0.3:   # the one that set off first goes first
			for k in 3:
				who.append([at(o.lay, o.s + NOSE + o.v * 0.5 * (k + 1)), HALF + 0.95, "car"])
	for t in get_tree().get_nodes_in_group("road_traffic"):   # somebody on their way up the mountain road
		if t is RoadTraffic:
			for o in t.cars:
				if is_instance_valid(o.node):
					who.append([to_local(o.node.global_position), HALF + 1.6, "road"])
	who = who.filter(func(q): return _flat(q[0], here) < watch + 6.0)
	c.why = ""
	if who.is_empty():
		return INF
	var k := 0.0
	while k < watch:
		var p := at(w, c.s + NOSE + k)
		for q in who:
			if _flat(p, q[0]) < q[1] and absf(p.y - q[0].y) < 2.5:
				c.why = q[2]
				return k
		k += 0.5
	return INF


## The way the car points with its guide `s` m along `w`.
func _yaw_at(w: Dictionary, s: float) -> float:
	var f := clampf(s / step_m, 0.0, w.yaw.size() - 1.001)
	return lerp_angle(w.yaw[int(f)], w.yaw[int(f) + 1], f - int(f))


## Its rear axle rolls where it points and nowhere else. A way that is `back` is driven tail first, the rear axle leading.
func _place(c: Dictionary) -> void:
	var w: Dictionary = ways[c.way]
	var go := -1.0 if w.get("back", false) else 1.0
	var pull: float = w.get("pull", PULL)
	var s: float = c.s + (pull - c.rear) * go
	var fwd := Vector3.FORWARD.rotated(Vector3.UP, _yaw_at(w, s)) * go
	var b := at(w, s) - fwd * pull
	var f: Vector3 = b + fwd * (AXLE + c.rear)
	b.y = at(w, c.s - c.rear * go).y
	f.y = at(w, c.s + AXLE * go).y
	fwd = (f - b).normalized()
	var n: TownCar = c.node
	n.transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), b + fwd * c.rear)
	n.linear_velocity = global_basis * fwd * c.v * go
	c.steer.turn(c.wheels, c.roll * go)
	if c.fade < 1.0 or c.get("shown", 0.0) < 1.0:
		c.shown = c.fade
		for m in c.look.meshes:
			m.transparency = 1.0 - c.fade


func _toot(c: Dictionary) -> void:
	Sfx.play("honk", c.node.global_position, 0.5, c.engine.tone, "SFX", 14.0)


## The keeper's horn (car_trip.honk): the nearest within earshot toots back.
func scare(from: Vector3) -> void:
	var near := live().filter(func(c): return c.node.global_position.distance_to(from) < 45.0)
	if not near.is_empty():
		get_tree().create_timer(0.6).timeout.connect(_toot.bind(near[0]))


# ---------------------------------------------------------------- the check

## `--inn --check --only traffic`: every way driven on the asphalt, three at once for five minutes without touching or getting stuck,
## stopping at a red light, for somebody in the road and for the keeper; none about late or in a blizzard.
func check(keeper: Node3D) -> String:
	manual = true
	var was := [NightClock.hold, GameState.n.get("event", ""), keeper.global_transform]
	keeper.global_position = to_global(Vector3(-14, 0.3, 12))
	var bad := _check(keeper)
	for c in live():
		_put_away(c)
	NightClock.hold = was[0]
	GameState.n["event"] = was[1]
	keeper.global_transform = was[2]
	clock = -1.0
	manual = false
	return bad


func _check(keeper: Node3D) -> String:
	GameState.n["event"] = ""
	for q in [[15.0, 3], [20.0, 1], [25.0, 0]]:
		if about(q[0]) != q[1]:
			return "traffic: %d cars at %.0f h" % [about(q[0]), q[0]]
	GameState.n["event"] = "blizzard"
	if about(15.0) != 0:
		return "traffic: cars out in a blizzard"
	GameState.n["event"] = ""
	var off: Array[String] = []
	for k in ways:
		if not ways[k].laid:
			_lay(ways[k])
		var w: Dictionary = ways[k]
		for i in range(1, w.pts.size() - 1):
			var p: Vector3 = w.pts[i]
			var r: Vector3 = (w.pts[i + 1] - w.pts[i - 1]).normalized().cross(Vector3.UP)
			for side in [-0.88, 0.88]:   # each wheel on the asphalt, never the kerb
				var hit := _ground(p + r * side)
				if hit.is_empty() or absf(to_local(hit.position).y - p.y) > 0.12:
					off.append("%s (%.1f, %.1f) %s" % [k, p.x + r.x * side, p.z + r.z * side, "nothing" if hit.is_empty() else "%s %.2f m up" % [hit.collider.get_parent().name, to_local(hit.position).y - p.y]])
	if not off.is_empty():
		return "traffic: %d wheels off the road, at town %s" % [off.size(), ", ".join(off.slice(0, 30))]
	NightClock.hold = 15.0
	clock = 0.0
	next = 0.0
	var trips := 0
	var before := 0
	var close := INF
	var most := 0.0   # of full lock, either way
	for i in 300 * 20:   # five minutes
		var were := {}
		for c in live():
			were[c.node] = c.node.transform
		step(0.05)
		clock += 0.05
		var cars := live()
		if cars.size() < before:
			trips += before - cars.size()
		before = cars.size()
		for c in cars:
			most = maxf(most, absf(c.steer.wheel))
			if were.has(c.node) and CarSteer.slid(were[c.node], c.node.transform, c.rear):
				return "traffic: a car slid sideways at town %v (%s, %.0f m along)" % [c.node.position, c.way, c.s]
			if i % 10 == 0:
				for w: Node3D in c.wheels:   # on the asphalt, where its bend really takes each of them
					var at_w: Vector3 = to_local(w.global_position)
					var hit := _ground(at_w)
					if hit.is_empty() or absf(to_local(hit.position).y + WHEEL_R - at_w.y) > 0.13:
						return "traffic: %s is off the road at town %v (%s, %.0f m along)" % [w.name, at_w, c.way, c.s]
		for a in cars.size():
			if cars[a].wait > 60.0:
				return "traffic: a car stood %.0f s at town %v for a %s" % [cars[a].wait, cars[a].node.position, cars[a].why]
			for b in a:
				for f in [-AXLE, AXLE]:
					for g in [-AXLE, AXLE]:
						close = minf(close, _flat(cars[a].node.position + cars[a].node.basis.z * f, cars[b].node.position + cars[b].node.basis.z * g))
	print("traffic: %d trips in 5 minutes, nearest two cars' middles %.1f m" % [trips, close])
	if most < 0.5:
		return "traffic: no front wheel turned more than %.2f of its lock in all those bends" % most
	if trips < 4:
		return "traffic: only %d cars came through in five minutes" % trips
	if close < 1.9:
		return "traffic: two cars came within %.1f m" % close
	for c in live():
		_put_away(c)
	var c := send("square")
	var line: float = ways.square.stops[0].s
	clock = 15.0   # Main Street's light, red
	for i in 1200:
		_drive(c, 0.05)
	if c.v > 0.05 or absf(c.s + NOSE - line) > 1.0:
		return "traffic: at a red light the car stands %.1f m from the line at %.1f m/s" % [line - c.s - NOSE, c.v]
	clock = 2.0
	keeper.global_position = to_global(at(ways.square, c.s + 12.0) + Vector3.UP * 0.1)
	for i in 400:
		_drive(c, 0.05)
	var gap: float = _flat(c.node.position, to_local(keeper.global_position)) - NOSE
	if c.v > 0.05 or gap < 0.8 or not c.tooted:
		return "traffic: with the keeper in the road the car stands %.1f m off at %.1f m/s, toot %s" % [gap, c.v, c.tooted]
	keeper.global_position = to_global(Vector3(-14, 0.3, 12))
	for i in 100:
		_drive(c, 0.05)
	if c.v <= 1.0:
		return "traffic: the car did not go on once the road was clear"
	stand_in = Node3D.new()
	stand_in.add_to_group("townfolk")
	add_child(stand_in)
	stand_in.position = at(ways.square, c.s + 12.0)
	for i in 400:
		_drive(c, 0.05)
	gap = _flat(c.node.position, stand_in.position) - NOSE
	stand_in.free()
	if c.v > 0.05 or gap < 0.8:
		return "traffic: with somebody in the road the car stands %.1f m off at %.1f m/s" % [gap, c.v]
	for i in 100:
		_drive(c, 0.05)
	return "" if c.v > 1.0 else "traffic: the car did not go on once they were off the road"
