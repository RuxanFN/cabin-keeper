class_name FairPeople
extends RoadPeople
## The people of the carnival and of the balloon field: whoever works there, at their post with a line or two; visitors walking from stall to
## ride; and those who sit still, on a ride or at a table. They are built on a worker thread long before you come near (built as the car drove up, they
## slowed every frame of that stretch to half), come one a frame, go again when it is far, and are home from midnight to nine. `place` is where they are: every `at` is in its space.

const COME := 120.0
const GO := 150.0
const REST := 40          ## ms the builder waits after each of them, for the game
const TALK_R := 2.6
const SEEN := 12.0       ## m a rider's blink can be seen from

var place: Node3D
var staff: Array = []      ## {who, name, role, at: Vector3, yaw, say: [scripts], lean} -> rig, use
var walkers: Array = []    ## {look, name, role, say, kid, path: [Vector2...], stops: {index: [yaw, secs]}} -> rig, i, wait
var sitters: Array = []    ## {look, on: Node3D, astride} -> rig: on a seat that faces +Z
var _warm := -1            ## the worker task building them
var _made: Array = []      ## what it hands over: a whole Guest for each of all(), null once taken
var _built := false              ## asked for since the last _drop
var _near := false         ## you are, or were and have not gone far enough yet
var _t := 0.0


static func look(who: String) -> Dictionary:
	return {"tripo": "carnival_" + who}


func all() -> Array:
	return staff + walkers + sitters


func _looks() -> Array:
	return all().map(func(e): return e.look)


func _exit_tree() -> void:
	if _warm >= 0:
		Job.finish(_warm)
		_warm = -1
	_drop()


## Those built but never come.
func _drop() -> void:
	for g in _made:
		if g:
			g.free()
	_made = []
	_built = false


func far_from(eye: Vector3) -> float:   ## Paced
	return eye.distance_to(place.global_position) if is_instance_valid(place) and place.is_inside_tree() else INF


func _process(dt: float) -> void:
	var p := Fair.player(self)
	if p == null or not Guest.warmed:   # the town's crowd first: they share its bodies
		return
	crowd(minf(dt, 0.1), p.global_position)


func crowd(dt: float, at: Vector3) -> void:
	_t += dt
	_car_pos = at
	_near = _dist(at) < (GO if _near else COME) and _open()
	if not _near and _any():
		for e in all():
			_leave(e)
		_drop()
		return
	if _warm < 0 and not _built and _open():   # once: someone may not want to come yet (ski_people.gd)
		_drop()
		_built = true
		var looks := _looks()
		var made := _made
		var whole := DisplayServer.get_name() != "headless"   # its renderer has only the one thread
		_warm = Job.start(func():
			for l in looks:
				if not whole:
					Guest.warm(l)
					continue
				var g := Guest.new()
				g.data = {"look": l}
				g.build(true)
				made.append(g)
				if not _near and not LoadingScreen.covering:
					OS.delay_msec(REST))
		return
	if _warm >= 0:
		if not Job.done(_warm):
			return
		Job.finish(_warm)
		_warm = -1
	if not _near:
		return
	var them := all()
	for i in them.size():
		if them[i].get("rig") == null and _want(them[i]):
			if not Paced.turn(0.0):
				break
			var g: Guest = _made[i] if i < _made.size() else null
			if g:
				_made[i] = null
			_come(them[i], g)
			break
	for e in staff + walkers:
		if e.get("rig") == null:
			continue
		e["since"] = e.get("since", 0.0) + dt
		if e.since < TripoSkin.rest(e.rig.root):   # out of view or far off: moved no oftener than their body is posed
			continue
		_tick(e, e.since)
		e.since = 0.0
	for e in sitters:   # a rider's joints never move: from afar only the seat does
		if e.get("rig") != null:
			e["sat"] = e.get("sat", 0.0) + dt
			(e.rig.root as Guest).skin.set_process(e.sat < 2.0 or e.rig.root.global_position.distance_to(at) < SEEN)


## How far off you are, whether anyone is about now, whether this one may come: a place of its own asks these its own way (ski_people.gd).
func _dist(at: Vector3) -> float:
	return _flat(place.global_position - at)


func _open() -> bool:
	return Fair.hours()


func _want(_e: Dictionary) -> bool:
	return true


func _tick(e: Dictionary, dt: float) -> void:
	if e.has("path"):
		_tick_walker(e, dt)
	else:
		_tick_staff(e, dt)


func _any() -> bool:
	return all().any(func(e): return e.get("rig") != null)


## Everyone is there (the check and the pictures wait for it).
func here() -> bool:
	return all().all(func(e): return e.get("rig") != null)


func _come(e: Dictionary, g: Guest = null) -> void:
	var r := _person(e.look, false, g)
	e.rig = r
	var root: Guest = r.root
	if e.get("kid", false):
		root.scale *= 0.74
		r.gaiter.st = Gait.style("pip", e.look)
	if e.has("on"):
		_sit(e)
		return
	if e.has("path"):
		var a: Vector2 = e.path[0]
		root.global_position = place.global_transform * Vector3(a.x, 0, a.y)
		e["i"] = 0
		e["wait"] = randf_range(0.5, 3.0)
	else:
		root.global_position = place.global_transform * (e.at as Vector3)
		root.global_rotation = Vector3(0, place.global_rotation.y + e.yaw, 0)
		r.gaiter.ground = func(_x: float, _z: float) -> float: return (place.global_transform * (e.at as Vector3)).y
	if e.has("say"):
		var u := Usable.new()
		u.radius = TALK_R
		u.pick_radius = 0.45
		u.pick_height = 1.15
		u.label = func(): return "" if e.get("away", false) else "E: talk to %s" % String(e.name).get_slice(" ", 0)
		u.used.connect(func(_p): talk(e))
		root.add_child(u)
		e["use"] = u


func _leave(e: Dictionary) -> void:
	if e.get("rig") != null and is_instance_valid(e.rig.root):
		e.rig.root.queue_free()
	e["rig"] = null
	e["use"] = null
	e["sat"] = 0.0


func talk(e: Dictionary) -> void:
	e["said"] = int(e.get("said", -1)) + 1
	var line = e.say[e.said % e.say.size()]
	e["hello"] = 0.0
	var script: Array = line.duplicate() if line is Array else [line]
	said_line = str(script[0])
	var mgr = get_tree().get_first_node_in_group("guests_mgr")
	if mgr and mgr.convo:
		mgr.convo.start_voice(e.name, e.role, script)


## On a seat: hips on the cushion, feet down; or astride a horse, a hand up at the pole.
func _sit(e: Dictionary) -> void:
	var g: Guest = e.rig.root
	g.reparent(e.on, false)
	g.transform = Transform3D(Basis().scaled(g.scale), Vector3(0, -0.50, 0.02))
	g.pose_sit(true, 0.44)
	(g.find_child("Eyes", true, false) as Node3D).physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT   # TripoSkin's own mode is for walkers: on a moving seat the eyes ran ahead of the face
	if e.get("astride", false):
		for i in 2:
			var s := -1.0 if i == 1 else 1.0
			g.legs[i].rotation = Vector3(-0.8, 0, 0.42 * s)
			g.knees[i].rotation = Vector3(1.05, 0, 0)
			g.arms[i].rotation = Vector3(-1.0, 0, -0.10 * s)
			g.elbows[i].rotation = Vector3(-0.75, 0, 0)


func _tick_staff(e: Dictionary, dt: float) -> void:
	if e.get("away", false):
		return
	var r: Dictionary = e.rig
	var root: Node3D = r.root
	var to: Vector3 = _car_pos - root.global_position
	var near: float = _flat(to)
	var home: float = place.global_rotation.y + e.yaw
	var turn := 0.3 * sin(_t * 0.27 + e.yaw)
	if near < 6.0:
		turn = clampf(wrapf(atan2(to.x, to.z) - home, -PI, PI), -1.1, 1.1)
	e["turn"] = lerpf(e.get("turn", 0.0), turn, 1.0 - exp(-dt * 4.0))
	root.global_rotation.y = home + e.turn * 0.55
	_pose(r, [0.0, 0.0], [0.0, 0.0], [0.05 + 0.03 * sin(_t * 1.1), -0.03 * sin(_t * 1.1)], [-0.3, -0.3])
	if e.get("lean", false):   # at a counter: forearms up over it
		_pose(r, [0.0, 0.0], [0.0, 0.0], [-0.45, -0.45 + 0.03 * sin(_t * 1.1)], [-1.15, -1.15])
	(r.head as Node3D).rotation.y = e.turn * 0.45
	e["hello"] = e.get("hello", 0.0) + dt if near < 7.0 else 0.0
	if e.hello > 0.3 and e.hello < 2.2:
		_wave(r, 1, _t)


func _tick_walker(e: Dictionary, dt: float) -> void:
	var r: Dictionary = e.rig
	var root: Node3D = r.root
	var path: Array = e.path
	var sp := 0.0
	var face := root.global_rotation.y
	var me := place.global_transform.affine_inverse() * root.global_position
	var near: float = _flat(_car_pos - root.global_position)
	if e.wait > 0.0:
		e.wait -= dt
		if e.stops.has(e.i):
			face = place.global_rotation.y + e.stops[e.i][0]
		if near < 2.4 and e.has("say"):   # they stay to talk
			var to: Vector3 = _car_pos - root.global_position
			face = atan2(to.x, to.z)
			e.wait = maxf(e.wait, 0.5)
	else:
		var goal: Vector2 = path[(e.i + 1) % path.size()]
		var way := goal - Vector2(me.x, me.z)
		if way.length() < 0.12:
			e.i = (e.i + 1) % path.size()
			e.wait = e.stops[e.i][1] * randf_range(0.7, 1.3) if e.stops.has(e.i) else 0.0
		else:
			var dir := place.global_transform.basis * Vector3(way.x, 0, way.y).normalized()
			face = atan2(dir.x, dir.z)
			var off := wrapf(face - root.global_rotation.y, -PI, PI)
			var ahead: Vector3 = _car_pos - root.global_position
			var blocked := near < 1.1 and Vector2(ahead.x, ahead.z).dot(Vector2(dir.x, dir.z)) > 0.0
			if absf(off) < 0.9 and not blocked:
				sp = e.get("speed", 0.95)
				root.global_position += dir * minf(sp * dt, way.length())
	root.global_rotation.y = lerp_angle(root.global_rotation.y, face, 1.0 - exp(-dt * 5.0))
	var g := _ground(root.global_position.x, root.global_position.z)
	if not is_nan(g):
		root.global_position.y = g
	r.gaiter.walk(dt, sp)
	r.gaiter.plant()
