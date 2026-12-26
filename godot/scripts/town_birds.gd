class_name TownBirds
extends Node3D
## The town's birds (2.0, Kevin 2026-12-23). A flock of pigeons walks and pecks about the square; come close on foot or in the car
## and they go up together to the roofs round it, and drift back one by one once it is quiet (a passer-by only makes the nearest
## step aside or hop up). Crows sit along the church's ridge and take off when the bell strikes, wheel round the tower and settle
## again. None at night or in a blizzard. Flights are Birds' Catmull-Rom paths; the models are Prop_pigeon and Prop_crow
## (tools/tripo/animals.py). town.gd adds it as `Birds`, in town space.

const PIGEONS := 9
const CROWS := 5
const SQUARE := Vector3(65.0, 0.15, -19.0)    ## where the pigeons feed, between the bandstand and the big pine
const PATCH := Vector2(4.0, 9.0)              ## m from there
const SCARE := 3.2                            ## m, the keeper on foot (crouched they let you closer)
const CAR_SCARE := 9.0
const STREET := 4.0                           ## m, one of the town's cars going by
const PASSER := 0.9                           ## m, a passer-by
const CALM := 10.0                            ## m the keeper must be from a landing spot
const DAY := Vector2(5.5, 21.0)               ## sky hours they are about
const SEEN := 130.0                           ## m from the camera: past this nothing moves
## [shop node, a point on its roof ridge, the way the ridge runs, how far each way], measured on the clay models
const PIGEON_ROOFS := [["Records", Vector3(0, 4.85, -3.0), Vector3(0, 0, 1), 1.8], ["Library", Vector3(0, 7.79, -4.5), Vector3(1, 0, 0), 4.5]]
const CROW_ROOF := ["Church", Vector3(0, 12.06, -13.5), Vector3(0, 0, 1), 3.4]

class Bird:
	var g: Node3D
	var wl: Node3D
	var wr: Node3D
	var head: Node3D
	var tail: Node3D
	var crow := false
	var st := "away"            ## ground, perch, fly, away
	var then := "ground"        ## what a flight ends in
	var path: PackedVector3Array
	var len := 0.0
	var ft := 0.0
	var dur := 1.0
	var beat := 0.0
	var wait := 0.0             ## s to the next thing it does
	var alarm := -1.0           ## s until it flies up (< 0: at ease)
	var quiet := 0.0            ## s it has sat on the roof undisturbed
	var to := Vector3.ZERO      ## where it walks
	var peck := 1.0
	var pecks := 0
	var look := 0.0
	var hy := 0.0
	var steps := 0.0

var birds: Array[Bird] = []
var flushes := 0                ## times the flock went up (the check)
var _slots: Array[Vector3] = []     ## the pigeons' roof spots, one each
var _crow_slots: Array[Vector3] = []
var _tower := Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _look_t := 0.0
var _circling := 0.0


func _ready() -> void:
	name = "Birds"
	_rng.randomize()
	var town := get_parent()
	for r in PIGEON_ROOFS:
		_slots.append_array(_ridge(town, r, ceili(PIGEONS / 2.0)))
	_crow_slots = _ridge(town, CROW_ROOF, CROWS)
	_tower = (town.get_node("Church") as Node3D).transform * Vector3(0, 24.0, -1.7)
	for i in PIGEONS + CROWS:
		var b := Bird.new()
		b.crow = i >= PIGEONS
		b.g = Node3D.new()
		b.g.set_meta("moves", true)   # StaticBatch leaves it alone
		b.g.scale = Vector3.ONE * (1.25 if b.crow else 1.15)
		var m := Hands.clone_item("Prop_crow" if b.crow else "Prop_pigeon")
		b.g.add_child(m)
		add_child(b.g)
		for mi: GeometryInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			mi.visibility_range_end = SEEN
		b.wl = m.find_child("WingL", true, false)
		b.wr = m.find_child("WingR", true, false)
		b.head = m.find_child("Head", true, false)
		b.tail = m.find_child("Tail", true, false)
		b.g.visible = false
		birds.append(b)
	GameState.hour_struck.connect(_bell)


## `n` places along a roof ridge, not quite evenly spaced.
func _ridge(town: Node, r: Array, n: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var xf := (town.get_node(r[0]) as Node3D).transform
	for i in n:
		var k := (i + 0.5) / n * 2.0 - 1.0 + _rng.randf_range(-0.3, 0.3) / n
		out.append(xf * ((r[1] as Vector3) + (r[2] as Vector3) * float(r[3]) * k))
	return out


static func about(h: float) -> bool:
	return h >= DAY.x and h < DAY.y and GameState.n.get("event", "") != "blizzard"


func _slot(b: Bird) -> Vector3:
	var i := birds.find(b)
	return _crow_slots[i - PIGEONS] if b.crow else _slots[i]


## Open, level ground in the square with nobody near it, or INF.
func _ground_spot(near := Vector3.INF) -> Vector3:
	var space := get_world_3d().direct_space_state
	for i in 12:
		var a := _rng.randf() * TAU
		var p := SQUARE + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(PATCH.x, PATCH.y)
		if near.is_finite():   # a few steps on
			p = near + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.4, 1.4)
			if Vector2(p.x - SQUARE.x, p.z - SQUARE.z).length() > PATCH.y:
				continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(to_global(p + Vector3.UP * 9.0), to_global(p + Vector3.DOWN * 2.0)))
		if not hit or hit.normal.y < 0.97 or absf(to_local(hit.position).y - SQUARE.y) > 0.04:   # the paving, not the road round it
			continue
		var q := PhysicsShapeQueryParameters3D.new()   # room round it: not against a bench or a wall
		var ball := SphereShape3D.new()
		ball.radius = 0.35
		q.shape = ball
		q.transform.origin = hit.position + Vector3.UP * 0.45
		if space.intersect_shape(q, 1).is_empty():
			return to_local(hit.position)
	return Vector3.INF


var _coo := 4.0   ## s to the next coo


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	_t += dt
	var cam := get_viewport().get_camera_3d()
	if cam == null or to_local(cam.global_position).distance_to(SQUARE) > SEEN:
		return
	_circling -= dt
	_look_t -= dt
	if _look_t <= 0.0:
		_look_t = 0.15
		_watch()
	var here := about(NightClock.sky_hour())
	for b in birds:
		_step(b, dt, here)
	_coo -= dt
	if _coo <= 0.0:
		_coo = _rng.randf_range(5.0, 14.0)
		var down := birds.filter(func(b): return not b.crow and b.st in ["ground", "perch"])
		if not down.is_empty():
			Sfx.play("pigeon_coo", (down[_rng.randi() % down.size()].g as Node3D).global_position, 1.0, 1.0, "SFX", 4.0)


## The keeper, on foot or driving, and the passers-by.
func _watch() -> void:
	var keeper := get_tree().get_first_node_in_group("player") as Node3D
	var car := get_tree().get_first_node_in_group("player_car") as Node3D
	var from := Vector3.INF
	var reach := SCARE
	if car != null and car.get("driving") == true:
		if (car as VehicleBody3D).linear_velocity.length() > 1.0:
			from = to_local(car.global_position)
			reach = CAR_SCARE
	elif keeper != null:
		from = to_local(keeper.global_position)
		reach *= 0.55 if float(keeper.get("crouch")) > 0.5 else 1.0
	var folk := get_tree().get_nodes_in_group("townfolk").filter(func(n): return n is Node3D and n.is_visible_in_tree())
	var cars := get_tree().get_nodes_in_group("town_cars")
	for b in birds:
		if b.crow or b.st != "ground" or b.alarm >= 0.0:
			continue
		if from.is_finite() and _flat(b.g.position, from) < reach:
			scatter()
			return
		for f: Node3D in folk:
			if _flat(b.g.position, to_local(f.global_position)) < PASSER:
				b.alarm = 0.0
				break
		if cars.any(func(c): return _flat(b.g.position, to_local(c.global_position)) < STREET):
			b.alarm = 0.0


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## The whole flock goes up, one just after another.
func scatter() -> void:
	flushes += 1
	Sfx.play("pigeon_burst", to_global(SQUARE), 1.0, 1.0, "SFX", 8.0)
	for b in birds:
		if not b.crow and b.st == "ground" and b.alarm < 0.0:
			b.alarm = _rng.randf() * 0.35


func _bell(_count: int) -> void:
	if can_process():
		_circling = 14.0
		for b in birds:
			if b.crow and b.st == "perch":
				b.alarm = _rng.randf_range(0.3, 1.4)


## Off along `via` to `to`, there to do `then`.
func _fly(b: Bird, to: Vector3, then: String, speed: float, via: Array = []) -> void:
	var p := b.g.position
	var pts: Array = [p]
	if via.is_empty():
		var d := _flat(p, to)
		pts.append(p.lerp(to, 0.12) + Vector3.UP * minf(1.4, d * 0.15))
		pts.append(Vector3(lerpf(p.x, to.x, 0.55), maxf(p.y, to.y) + minf(2.5, d * 0.14), lerpf(p.z, to.z, 0.55)))
		pts.append(to + (p - to) * Vector3(1, 0, 1) * minf(0.15, 1.2 / maxf(d, 0.1)) + Vector3.UP * 0.7)
	else:
		pts.append_array(via)
		pts.append(to + (via[-1] - to) * Vector3(1, 0, 1) * 0.12 + Vector3.UP * 1.2)
	pts.append(to)
	b.path = Birds.bake(pts)
	b.len = Birds.path_len(b.path)
	b.dur = maxf(0.6, b.len / speed)
	b.ft = 0.0
	b.beat = _rng.randf()
	b.st = "fly"
	b.then = then
	b.alarm = -1.0
	b.g.visible = true


## A crow's turn or two round the tower and home.
func _wheel(b: Bird) -> void:
	var a0 := atan2(b.g.position.x - _tower.x, b.g.position.z - _tower.z) + _rng.randf_range(-0.4, 0.4)
	var r := _rng.randf_range(8.0, 13.0)
	var y := _tower.y - _rng.randf_range(1.0, 6.0)
	var dir := -1.0 if birds.find(b) % 2 else 1.0
	var via := []
	for i in _rng.randi_range(9, 14):
		var a := a0 + dir * (i + 1) * TAU / 7.0
		via.append(Vector3(_tower.x + sin(a) * r, lerpf(b.g.position.y + 3.0, y, minf(1.0, i / 3.0)) + sin(i * 1.7) * 0.6, _tower.z + cos(a) * r))
	_fly(b, _slot(b), "perch", 7.5, via)


## Somewhere past the edge of town, up in the trees.
func _off(b: Bird) -> void:
	var a := atan2(b.g.position.x - 45.0, b.g.position.z + 27.0) + _rng.randf_range(-0.5, 0.5)
	_fly(b, b.g.position + Vector3(sin(a) * 45.0, 14.0, cos(a) * 45.0), "away", 8.0)


func _step(b: Bird, dt: float, here: bool) -> void:
	match b.st:
		"away":
			b.wait -= dt
			if here and b.wait <= 0.0:   # there already when you come to town
				b.st = "perch"
				b.g.position = _slot(b)
				b.quiet = 99.0
				b.g.rotation = Vector3(0, _rng.randf() * TAU, 0)
				var g := Vector3.INF if b.crow or _keeper_near(SQUARE, 25.0) else _ground_spot()
				if g.is_finite():
					b.st = "ground"
					b.g.position = g
				b.to = b.g.position
				b.g.visible = true
				_wings(b, 0.0, 0.0)
		"fly":
			_flight(b, dt)
		_:
			if b.alarm >= 0.0:
				b.alarm -= dt
				if b.alarm < 0.0:
					if b.crow:
						_wheel(b)
					else:
						_fly(b, _slot(b), "perch", 6.5)
					return
			b.wait -= dt
			if not here:
				if b.wait <= 0.0:
					_off(b)
				return
			_idle(b, dt)
			if b.st == "ground":
				_walk(b, dt)
			elif not b.crow:
				b.quiet += dt
				if b.quiet > 9.0 and b.wait <= 0.0:   # down again, one at a time, once nobody is by
					b.wait = _rng.randf_range(1.0, 7.0)
					var g := _ground_spot()
					if g.is_finite() and not _keeper_near(g, CALM):
						_fly(b, g, "ground", 4.6)


func _keeper_near(p: Vector3, d: float) -> bool:
	var keeper := get_tree().get_first_node_in_group("player") as Node3D
	return keeper != null and _flat(to_local(keeper.global_position), p) < d


func _flight(b: Bird, dt: float) -> void:
	b.ft = minf(1.0, b.ft + dt / b.dur)
	var at := Birds.path_at(b.path, lerpf(b.ft, b.ft * b.ft * (3.0 - 2.0 * b.ft), 0.3))
	var d: Vector3 = at[1]
	b.g.position = at[0]
	var landing := (1.0 - b.ft) * b.dur < 0.45 and b.then != "away"
	b.beat += dt
	if b.crow and not landing and b.ft * b.dur > 1.5 and fposmod(b.beat, 4.0) > 2.4:
		_wings(b, 1.0, 0.12 + sin(_t * 2.0) * 0.04)   # a glide
	else:
		_wings(b, 1.0, 0.25 + sin(b.beat * (22.0 if b.crow else 42.0)) * 0.85)
	if Vector2(d.x, d.z).length() > 0.05:
		var turn := wrapf(atan2(d.x, d.z) - b.g.rotation.y, -PI, PI) * minf(1.0, dt * 10.0)
		b.g.rotation.y += turn
		b.g.rotation.z = lerpf(b.g.rotation.z, clampf(-turn / maxf(dt, 0.001) * 0.35, -0.6, 0.6), minf(1.0, dt * 6.0))
	b.g.rotation.x = lerpf(b.g.rotation.x, -0.5 if landing else clampf(-d.y * 0.6, -0.5, 0.5), minf(1.0, dt * 8.0))
	if b.head:
		b.head.rotation = b.head.rotation.lerp(Vector3.ZERO, minf(1.0, dt * 10.0))
	if b.ft >= 1.0:
		b.st = b.then
		b.g.rotation = Vector3(0, b.g.rotation.y, 0)
		b.to = b.g.position
		b.quiet = 0.0
		b.pecks = 0
		b.wait = _rng.randf_range(1.0, 4.0)
		if b.st == "away":
			b.g.visible = false
		else:
			_wings(b, 0.0, 0.0)
			if b.crow and _circling > 6.0:   # the bell is still going: round again
				b.alarm = _rng.randf_range(0.2, 1.0)


func _idle(b: Bird, dt: float) -> void:
	b.look -= dt
	if b.look <= 0.0:
		b.look = _rng.randf_range(0.4, 2.0)
		b.hy = _rng.randf_range(-1.0, 1.0)
	if b.head and b.peck >= 1.0:
		b.head.rotation.y = lerpf(b.head.rotation.y, b.hy, minf(1.0, dt * 18.0))
	if b.tail:
		b.tail.rotation.x = sin(_t * 1.7 + b.hy * 9.0) * 0.06


## A few steps with a bobbing head, a few pecks, on again.
func _walk(b: Bird, dt: float) -> void:
	if b.peck < 1.0:
		b.peck = minf(1.0, b.peck + dt / 0.28)
		var k := sin(b.peck * PI)
		b.g.rotation.x = k * 0.55
		if b.head:
			b.head.rotation = Vector3(k * 0.9, 0, 0)
		return
	var off := (b.to - b.g.position) * Vector3(1, 0, 1)
	if off.length() > 0.05:
		var turn := wrapf(atan2(off.x, off.z) - b.g.rotation.y, -PI, PI)
		b.g.rotation.y += turn * minf(1.0, dt * 7.0)
		if absf(turn) < 0.8:
			var st := minf(off.length(), dt * 0.38)
			b.g.position += off.normalized() * st
			b.g.position.y = lerpf(b.g.position.y, b.to.y, minf(1.0, dt * 8.0))
			b.steps += st
			if b.head:   # the pigeon's walk: the head goes in jerks
				b.head.rotation = Vector3(0.25 * sin(b.steps * 38.0), 0, 0)
		return
	if b.wait > 0.0:
		return
	if b.pecks > 0:
		b.pecks -= 1
		b.peck = 0.0
		b.wait = _rng.randf_range(0.3, 0.6)
		return
	b.pecks = _rng.randi_range(1, 4)
	b.wait = _rng.randf_range(0.2, 1.6)
	var g := _ground_spot(b.g.position)
	if g.is_finite() and birds.all(func(o): return o == b or o.st != "ground" or _flat(o.to, g) > 0.45):
		b.to = g


## open 0..1 swings the folded wing out, flap > 0 lifts it (Birds.wings, for these joints).
func _wings(b: Bird, open: float, flap: float) -> void:
	for pair in [[b.wl, 1.0], [b.wr, -1.0]]:
		var sd: float = pair[1]
		if pair[0]:
			pair[0].basis = Basis(Quaternion(Vector3.BACK, -sd * flap) * Quaternion(Vector3.UP, sd * open * 1.3) * Quaternion(Vector3.BACK, sd * open * PI / 2.0))


## --inn --check (--only air): the pigeons are on the square, go up when the keeper walks in and come down again; the crows leave
## the ridge when the bell strikes and come back; nobody is about at night or in a blizzard.
func check(keeper: Node3D) -> String:
	var was := keeper.global_position
	var hour := NightClock.hold
	var ev = GameState.n.get("event", "")
	GameState.n["event"] = "calm"
	NightClock.hold = 12.0
	var bad := _check(keeper)
	keeper.global_position = was
	NightClock.hold = hour
	GameState.n["event"] = ev
	return bad


func _run(secs: float) -> void:
	for i in int(secs / 0.05):
		_circling -= 0.05
		_t += 0.05
		if i % 3 == 0:
			_watch()
		for b in birds:
			_step(b, 0.05, about(NightClock.sky_hour()))


func _count(crow: bool, st: String) -> int:
	return birds.filter(func(b): return b.crow == crow and b.st == st).size()


func _check(keeper: Node3D) -> String:
	keeper.global_position = to_global(SQUARE + Vector3(-30, 0.1, 0))
	for b in birds:
		b.st = "away"
		b.wait = 0.0
		b.alarm = -1.0   # and that bell may still have a crow about to take off
	_circling = 0.0   # the church's check may just have rung the bell
	_run(3.0)
	if _count(false, "ground") < PIGEONS / 2 or _count(true, "perch") != CROWS:
		return "birds: %d pigeons on the square and %d crows on the ridge at noon" % [_count(false, "ground"), _count(true, "perch")]
	for b in birds:
		if b.st == "ground" and absf(b.g.position.y - SQUARE.y) > 0.04:
			return "birds: a pigeon stands at %.2f" % b.g.position.y
	var n := flushes
	keeper.global_position = to_global(birds.filter(func(b): return b.st == "ground")[0].g.position + Vector3(1.0, 0.1, 0))
	_run(1.0)
	if flushes == n or _count(false, "ground") > 0:
		return "birds: %d pigeons stayed as the keeper walked in" % _count(false, "ground")
	keeper.global_position = to_global(SQUARE + Vector3(-30, 0.1, 0))
	_run(60.0)
	if _count(false, "ground") < PIGEONS / 2:
		return "birds: only %d pigeons came down again" % _count(false, "ground")
	_bell(1)
	_run(2.0)
	if _count(true, "fly") != CROWS:
		return "birds: %d crows took off at the bell" % _count(true, "fly")
	_run(45.0)
	if _count(true, "perch") != CROWS:
		return "birds: %d crows came back to the ridge" % _count(true, "perch")
	NightClock.hold = 26.0
	_run(30.0)
	if _count(false, "away") + _count(true, "away") != birds.size():
		return "birds: some are about at 2 AM"
	NightClock.hold = 12.0
	GameState.n["event"] = "blizzard"
	_run(2.0)
	if birds.any(func(b): return b.st != "away"):
		return "birds: some are about in a blizzard"
	return ""
