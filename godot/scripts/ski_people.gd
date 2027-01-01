class_name SkiPeople
extends FairPeople
## Who is at the old ski hill once it runs: Sverre Lund in the ticket booth, who also sells the slope lamps, and, once you have skied it, a few
## skiers going round: queue, chair, down the run, skis off, a while at the fire. The lift shutting does not take them away: each finishes, then
## walks out by the road. ski_hill.gd builds and owns it. World space. FairPeople gives the bodies, their coming and going, and the talk.

const DAY := 5
const NIGHT := 3
const CELL := 0.5                ## m of the lot's walking grid
const LOT := Rect2(-142, 122, 72, 62)
const R := 0.42                  ## m a walker keeps from things
const DOWN := Vector3(0, -0.52, 0.02)   ## a sitter from the seat's middle, as KeeperBody rides
const OFF_TOP := [Vector2(158.6, 3.0), Vector2(159.6, -1.0), Vector2(156.4, -5.2), Vector2(150.5, -6.4), Vector2(146.0, -6.5)]   ## from the getting-off mark round the wheel to the gate, as SkiLine.put
const STOP := 5.0                ## m before the run's end they stand still
const KEEPER := {"look": {"tripo": "liftkeeper"}, "name": "Sverre Lund", "role": "Lift keeper", "lean": true, "say": [
	["I ran this lift for thirty winters. Then I sat at home and missed the noise.", "Hearing her cough again! I came straight down."],
	["You ride free. You fixed her. Everyone else pays, and I send you your share each morning."],
	["Lean back when the chair takes you. Lean forward when the hill does."],
	["Mind the jumps. Or don't. Nobody ever does."]]}
const OFFER := ["There were lamps all down the run once. Folk skied till midnight.", "I can have them standing again for eighty coins. What do you say?"]
const FOLK := [
	["skier", "Tove", "Skier", [["Nine runs today. My knees have stopped speaking to me."], ["Keep your weight on the outside ski. That's the whole secret."]]],
	["crowd4", "Kaspar", "Skier", [["I learned here when I was six. That fence and I go way back."], ["Is there a cabin nearby? I could sleep standing up."]]],
	["crowd10", "Runa", "Skier", [["Take the second jump slowly. Or very fast. Not in between."], ["The view from the top is worth the cold ears."]]],
	["crowd9", "Matti", "Skier", [["I'm only here for the fire. Don't tell the others."], ["Bend your knees and look where you want to go."]]],
	["crowd6", "Ylva", "Skier", [["I came for one run. That was this morning."], ["When the lamps are on, the snow turns gold. You should see it."]]]]

var ski: SkiHill
var keeper: Dictionary
var _grid: AStarGrid2D
var _cells := 0                  ## of the grid asked about so far
var _slots: Array[Vector3] = []  ## where each leaves the skis
var _warmth: Array[Vector3] = [] ## and stands at the fire
var _marks := {}


## How many skiers there should be.
static func wanted(hour: float, event: String) -> int:
	if not SkiHill.opened() or not SkiHill.open_at(hour, event):
		return 0
	hour = fmod(hour, 24.0)
	return NIGHT if hour >= 18.0 else DAY


func build(the_hill: SkiHill, booth: Transform3D) -> void:
	name = "SkiPeople"
	ski = the_hill
	place = self
	keeper = KEEPER.duplicate(true)
	keeper["at"] = booth * Vector3(0, 0.08, 0.40)
	keeper["yaw"] = booth.basis.get_euler().y
	staff = [keeper]
	for f in FOLK:
		walkers.append({"look": {"tripo": f[0]}, "name": f[1], "role": f[2], "say": f[3], "state": "gone", "n": walkers.size(), "away": true, "gear": []})


## Everyone away at once: a loaded save, a new winter.
func reset() -> void:
	for e in all():
		_leave(e)
	if _warm < 0:
		_drop()


# ---------------------------------------------------------------- FairPeople's questions

func _dist(at: Vector3) -> float:
	return SkiLine.near(at.x, at.z)


func _open() -> bool:
	return SkiHill.book().runs


func _want(e: Dictionary) -> bool:
	if e == keeper:
		return _unseen(e.at)
	if e.n == 0 and SkiHill.opened():   # one asks for all of them
		_mapped()
	return SkiHill.opened() and not _slots.is_empty()


func _tick(e: Dictionary, dt: float) -> void:
	if e == keeper:
		var there := SkiHill.open_at(NightClock.sky_hour(), "")
		if e.rig.root.visible != there and _unseen(e.at):   # he comes and goes while you look away
			e.rig.root.visible = there
		e["away"] = not e.rig.root.visible
		if _flat(_car_pos - e.at) > 6.0:
			e["asked"] = false
		_tick_staff(e, dt)
	else:
		_tick_skier(e, dt)


func _unseen(p: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam == null or cam.global_position.distance_to(p) > 45.0 or not cam.is_position_in_frustum(p + Vector3.UP)


func _come(e: Dictionary, g: Guest = null) -> void:
	e.merge({"at": Vector3.ZERO, "yaw": 0.0})
	super._come(e, g)
	if e == keeper:
		(e.use as Usable).label = _keeper_says
		return
	var r: Dictionary = e.rig
	r.gaiter.ground = _ground
	for i in 2:
		e.gear.append(ski.run.pair("Ski", self))
	for i in 2:
		e.gear.append(ski.run.pair("Pole", self))
	e["spray"] = SledRun.snow_spray()
	r.root.add_child(e.spray)
	_start(e)


func _leave(e: Dictionary) -> void:
	if e.has("chair"):
		ski.lift.take(e.chair, false)
		e.erase("chair")
	for n in e.get("gear", []):
		n.queue_free()
	if e != keeper:
		e.gear = []
		e.state = "gone"
	super._leave(e)


func _ground(x: float, z: float) -> float:
	var h := super._ground(x, z)
	for d in [Vector2(0.013, 0.017), Vector2(-0.021, 0.011)]:   # a ray straight down a seam between two triangles can slip through
		if is_nan(h):
			h = super._ground(x + d.x, z + d.y)
	return h


# ---------------------------------------------------------------- Sverre

func _offers() -> bool:
	return SkiHill.opened() and not SkiHill.lit()


func _keeper_says() -> String:
	if keeper.get("away", false):
		return ""
	if _offers() and keeper.get("asked", false):
		return "E: slope lamps, %d coins" % SkiHill.LAMPS if int(GameState.g.coins) >= SkiHill.LAMPS else "Slope lamps cost %d coins" % SkiHill.LAMPS
	return "E: talk to Sverre"


func talk(e: Dictionary) -> void:
	if e != keeper or not _offers():
		super.talk(e)
		return
	if not e.get("asked", false):
		e["asked"] = true
		_tell(OFFER)
	elif SkiHill.buy_lamps():
		GameState.save_game()
		ski.raise_lamps()
		_tell(["Done! Listen to them go up. We're open till midnight from now on."])
	else:
		super.talk(e)


func _tell(lines: Array) -> void:
	said_line = lines[0]
	var mgr = get_tree().get_first_node_in_group("guests_mgr")
	if mgr and mgr.convo:
		mgr.convo.start_voice(keeper.name, keeper.role, lines.duplicate())


# ---------------------------------------------------------------- finding their way about the lot

## The lot's grid is asked for a few hundred cells a frame, the first time you come near.
func _mapped() -> bool:
	if _grid == null:
		_grid = AStarGrid2D.new()
		_grid.region = Rect2i(0, 0, int(LOT.size.x / CELL), int(LOT.size.y / CELL))
		_grid.cell_size = Vector2.ONE * CELL
		_grid.offset = LOT.position
		_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_grid.update()
		_cells = 0
	var w := _grid.region.size.x
	var all_of := w * _grid.region.size.y
	for k in 500:
		if _cells >= all_of:
			break
		var c := Vector2i(_cells % w, _cells / w)
		_grid.set_point_solid(c, _blocked(_grid.get_point_position(c)))
		_cells += 1
	if _cells < all_of:
		return false
	if _slots.is_empty():
		_spots()
	return true


func _blocked(p: Vector2) -> bool:
	var h := _ground(p.x, p.y)
	if is_nan(h):
		return true
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CapsuleShape3D.new()
	s.radius = R
	s.height = 1.3
	q.shape = s
	q.transform = Transform3D(Basis(), Vector3(p.x, h + 1.0, p.y))
	q.collision_mask = 1
	q.exclude = get_tree().get_nodes_in_group("player").map(func(n): return (n as CollisionObject3D).get_rid())
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _cell(p: Vector2) -> Vector2i:
	return Vector2i(((p - LOT.position) / CELL).round()).clamp(Vector2i.ZERO, _grid.region.size - Vector2i.ONE)


## The free spot nearest to `p`, `room` cells free all round it, `apart` m from those in `had`.
func _free(p: Vector2, room := 1, had: Array[Vector3] = [], apart := 1.3) -> Vector3:
	var c := _cell(p)
	var best := Vector2.INF
	var b := Rect2i(Vector2i.ZERO, _grid.region.size)
	for x in range(-14, 15):
		for y in range(-14, 15):
			var q := c + Vector2i(x, y)
			var at := _grid.get_point_position(q) if b.has_point(q) else Vector2.INF
			if at.distance_squared_to(p) >= best.distance_squared_to(p) or had.any(func(v): return Vector2(v.x, v.z).distance_to(at) < apart):
				continue
			var ok := true
			for u in range(-room, room + 1):
				for v in range(-room, room + 1):
					ok = ok and b.has_point(q + Vector2i(u, v)) and not _grid.is_point_solid(q + Vector2i(u, v))
			if ok:
				best = at
	return Vector3(best.x, _ground(best.x, best.y), best.y)


func _spots() -> void:
	var fire := Vector2(SkiHill.FIRE_PIT.x, SkiHill.FIRE_PIT.y)
	var end := SkiRun.along(SkiRun.length() - STOP)
	var by := end + (fire - end).normalized() * 6.0
	var row := (fire - end).normalized().orthogonal()
	for i in FOLK.size():
		_slots.append(_free(by + row * (i - 2) * 1.5, 1, _slots, 1.4))
		_warmth.append(_free(fire + Vector2.from_angle(i * TAU / FOLK.size() + 0.4) * 2.3, 0, _warmth, 1.1))


## The way there round what stands in it, and round what has been put there since (a parked wagon).
func _way(from: Vector2, to: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for _k in 8:
		out = _grid.get_point_path(_cell(from), _cell(to), true)
		var new := false
		for p in out:
			if _blocked(p) and p.distance_to(from) > 1.0:
				_grid.set_point_solid(_cell(p))
				new = true
		if not new:
			break
	var straight := PackedVector2Array([from])   # no zigzags: on to the last point that can be seen
	var i := 0
	while i < out.size() - 1:
		var j := out.size() - 1
		while j > i + 1 and not _sees(out[i], out[j]):
			j -= 1
		straight.append(out[j])
		i = j
	straight.append(to)
	return straight


func _sees(a: Vector2, b: Vector2) -> bool:
	var n := int(a.distance_to(b) / (CELL * 0.4)) + 1
	for k in n + 1:
		if _grid.is_point_solid(_cell(a.lerp(b, float(k) / n))):
			return false
	return true


# ---------------------------------------------------------------- the round

func _out(e: Dictionary) -> bool:
	return e.n < wanted(NightClock.sky_hour(), String(GameState.n.get("event", "")))


func _flat2(e: Dictionary) -> Vector2:
	var p: Vector3 = e.rig.root.global_position
	return Vector2(p.x, p.z)


func _mark(key: String) -> Vector3:
	if not _marks.has(key):
		_marks[key] = ski.lift._mark(0.0 if key == "up" else ski.lift.line.top_s()).origin
	return _marks[key]


## You have just come near: they are at it already, each somewhere else on the round.
func _start(e: Dictionary) -> void:
	e["ph"] = randf() * TAU
	e["amp"] = 0.0
	e["turn"] = 0.0
	e["dodge"] = 0.0
	e["pace"] = randf_range(5.4, 7.2)
	if not _out(e) or not _unseen(_begins(e)):   # in view: they come up the road instead of out of the air
		_hide(e)
		return
	match int(e.n):
		0, 4:
			_to_warm(e, true)
		1:
			_put_at(e, _queue(0))
			e.state = "queue"
		2:
			_put_at(e, _mark("up"))
			var lift := ski.lift
			var best := -1
			for i in lift.chairs.size():
				if lift.vacant(i) and _unseen(lift.chairs[i].node.global_position) and lift.chairs[i].last < lift.line.top_s() * 0.6 and (best < 0 or lift.chairs[i].last > lift.chairs[best].last):
					best = i
			if best < 0:
				e.state = "queue"
			else:
				_board(e, best)
				e["t"] = 1.0
		_:
			_set_off(e)
			e.l = SkiRun.length() * 0.35
	_tick_skier(e, 0.0)


func _begins(e: Dictionary) -> Vector3:
	match int(e.n):
		0, 4:
			return _warmth[e.n]
		1, 2:
			return _mark("up")
	return _on(SkiRun.along(SkiRun.length() * 0.35))


func skiing() -> bool:
	return walkers.any(func(e): return e.state in ["ski", "gate"])


func _hide(e: Dictionary) -> void:
	e.state = "gone"
	e.rig.root.visible = false
	for n in e.gear:
		n.visible = false


func _put_at(e: Dictionary, p: Vector3) -> void:
	e.rig.root.global_position = p
	e.rig.root.reset_physics_interpolation()


func _follow(e: Dictionary, path: PackedVector2Array, on_skis: bool, then: String) -> void:
	e["path_on"] = path
	e["k"] = 1
	e["then"] = then
	e.state = "glide" if on_skis else "walk"


func _queue(k: int) -> Vector3:
	var f := ski.lift.line.frame
	var p := _mark("up") + f.z * (1.5 + 1.5 * k)
	return Vector3(p.x, _ground(p.x, p.z), p.z)


## Those before `e` in the queue.
func _before(e: Dictionary) -> int:
	return walkers.filter(func(o): return o != e and o.state in ["queue", "sit"] and (o.state == "sit" or o.get("since_q", 0.0) > e.get("since_q", 0.0))).size()


func _tick_skier(e: Dictionary, dt: float) -> void:
	e["away"] = e.state not in ["warm", "queue"]
	match String(e.state):
		"gone":
			var road := SkiHill.WAY[0] as Vector2
			if _out(e) and _unseen(_on(road)):
				_put_at(e, _on(road))
				e.rig.root.visible = true
				for n in e.gear:
					n.visible = true
				_plant_gear(e, 1.0)
				_follow(e, _way(road, _by_slot(e)), false, "don")
		"walk", "glide":
			_tick_way(e, dt)
		"don", "doff":
			e["t"] = e.get("t", 0.0) + dt / 1.1
			_stand(e, dt, _slots[e.n] - e.rig.root.global_position)
			var k: float = clampf(e.t, 0.0, 1.0)
			_plant_gear(e, 1.0 - k if e.state == "don" else k)
			if e.t >= 1.0:
				e["t"] = 0.0
				if e.state == "doff":
					_to_warm(e)
				else:
					e["since_q"] = 0.0
					_follow(e, _way(_flat2(e), _xz(_queue(_before(e)))), true, "queue")
		"warm":
			e["t"] = e.get("t", 0.0) + dt
			e.rig.gaiter.walk(dt, 0.0, false)   # out of the last step
			_tick_staff(e, dt)
			e.rig.gaiter.plant()
			if e.t > e.stay:
				e["t"] = 0.0
				_follow(e, _way(_flat2(e), _by_slot(e)), false, "don") if _out(e) else _follow(e, _way(_flat2(e), SkiHill.WAY[0]), false, "gone")
		"queue":
			_tick_queue(e, dt)
		"sit":
			e.t = minf(e.t + dt / 0.5, 1.0)
			_seat(e)
			if e.t >= 1.0:
				e.state = "ride"
		"ride":
			if ski.lift.chairs[e.chair].last >= ski.lift.line.top_s() - 0.3 and ski.lift.chairs[e.chair].last < ski.lift.line.down_s() + 4.0:
				_get_off(e)
		"gate":
			_stand(e, dt, _on(SkiRun.along(8.0)) - e.rig.root.global_position)
			_on_feet(e, 0.0, 0.0)
			var me: Dictionary = e
			var busy := walkers.any(func(o): return o != me and o.state == "ski" and o.l < 16.0)
			var you := _you()
			if not busy and (you.x > 16.0 or you.x < -1.0):
				_set_off(e)
		"ski":
			_tick_ski(e, dt)
	e.rig.root.skin.posed = e.state not in ["warm", "walk", "gone"]   # poles in hand: the guests' own arm care would pull the hands off them


func _xz(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func _on(p: Vector2) -> Vector3:
	return Vector3(p.x, _ground(p.x, p.y), p.y)


func _by_slot(e: Dictionary) -> Vector2:
	return _xz(_slots[e.n])


func _to_warm(e: Dictionary, now := false) -> void:
	e["stay"] = randf_range(16.0, 38.0)
	var to := _warmth[e.n]
	var fire := Vector2(SkiHill.FIRE_PIT.x, SkiHill.FIRE_PIT.y) - _xz(to)
	e["at"] = to
	e["yaw"] = atan2(fire.x, fire.y)
	e["lean"] = true
	e["t"] = 0.0
	if now:
		_put_at(e, to)
		_plant_gear(e, 1.0)
		e.state = "warm"
	elif _out(e):
		_follow(e, _way(_flat2(e), _xz(to)), false, "warm")
	else:
		_follow(e, _way(_flat2(e), SkiHill.WAY[0]), false, "gone")


## On foot or on skis along `path_on`; waits rather than walk into you.
func _tick_way(e: Dictionary, dt: float) -> void:
	var root: Node3D = e.rig.root
	var on_skis: bool = e.state == "glide"
	var path: PackedVector2Array = e.path_on
	var me := _flat2(e)
	var sp := 0.0
	var face := root.global_rotation.y
	var to: Vector2 = path[e.k] - me
	if to.length() < 0.15:
		e.k += 1
		if e.k >= path.size():
			_arrive(e)
			return
		to = path[e.k] - me
	var dir := to.normalized()
	face = atan2(dir.x, dir.y)
	var off := absf(wrapf(face - root.global_rotation.y, -PI, PI))
	if off < 0.9 and not _in_way(e, me, dir):
		sp = (1.7 + 0.35 * sin(e.ph * 2.0)) if on_skis else 1.15
		me += dir * minf(sp * dt, to.length())
	me = _shy(e, me, dt)
	e.amp = move_toward(e.amp, 1.0 if sp > 0.0 else 0.0, dt * 2.5)
	root.global_rotation = Vector3(0, lerp_angle(root.global_rotation.y, face, 1.0 - exp(-dt * 5.0)), 0)
	root.global_position = Vector3(me.x, _ground(me.x, me.y), me.y)
	if on_skis:
		e.ph += sp * dt / STRIDE * TAU
		_on_feet(e, e.amp, dt)
	else:
		(e.rig.torso as Node3D).transform = Transform3D.IDENTITY
		e.rig.gaiter.walk(dt, sp)
		e.rig.gaiter.plant()


## A step aside, to the right, from whoever is close.
func _shy(e: Dictionary, me: Vector2, dt: float) -> Vector2:
	for o in walkers:
		if o == e or o.get("rig") == null or o.state in ["gone", "sit", "ride", "ski"]:
			continue
		var d := me - _flat2(o)
		if d.length() < 1.15 and d.length() > 0.01:
			var n := d.normalized()
			var to := me + (n * 0.7 + n.orthogonal() * 0.7) * (1.15 - d.length()) * 3.0 * dt
			if _grid == null or not LOT.has_point(to) or not _grid.is_point_solid(_cell(to)):
				me = to
	return me


func _in_way(e: Dictionary, me: Vector2, dir: Vector2) -> bool:
	var you := _xz(_car_pos) - me
	if you.length() < 1.2 and you.dot(dir) > 0.0:
		return true
	for o in walkers:   # the lower number goes first
		if o != e and o.n < e.n and o.get("rig") != null and o.state in ["walk", "glide", "queue", "warm", "don", "doff", "gate"]:
			var d := _flat2(o) - me
			if d.length() < 1.0 and d.dot(dir) > 0.35 * d.length() and not (o.state in ["walk", "glide"] and randf() < 0.004):
				return true
	return false


func _arrive(e: Dictionary) -> void:
	e["t"] = 0.0
	match String(e.then):
		"gone":
			_hide(e)
		"queue":
			e.state = "queue"
		_:
			e.state = e.then


## On the spot, turned the way `to` lies.
func _stand(e: Dictionary, dt: float, to: Vector3) -> void:
	var root: Node3D = e.rig.root
	if _flat(to) > 0.3:
		root.global_rotation = Vector3(0, lerp_angle(root.global_rotation.y, atan2(to.x, to.z), 1.0 - exp(-dt * 4.0)), 0)
	e.amp = move_toward(e.amp, 0.0, dt * 2.5)
	if e.state in ["don", "doff"]:
		(e.rig.torso as Node3D).transform = Transform3D.IDENTITY
		var was := _arm_pose(e.rig)
		_pose(e.rig, [0.0, 0.0], [0.0, 0.0], [-0.25, -0.25], [-0.5, -0.5])
		_ease_arms(e.rig, was, dt)
		_ground_feet(e.rig, 0.0)


func _tick_queue(e: Dictionary, dt: float) -> void:
	e["since_q"] = e.get("since_q", 0.0) + dt
	var n := _before(e)
	var first := n == 0 and _out(e) and ski.lift.going
	var spot := _mark("up") if first and not _you_wait() else _queue(n)
	var to := _xz(spot) - _flat2(e)
	var root: Node3D = e.rig.root
	if to.length() > 0.12:
		var d := to.normalized()
		var me := _flat2(e)
		if not _in_way(e, me, d):
			me += d * minf(1.0 * dt, to.length())
			e.ph += dt / STRIDE * TAU
		root.global_position = Vector3(me.x, _ground(me.x, me.y) if not first else lerpf(root.global_position.y, spot.y, 1.0 - exp(-dt * 6.0)), me.y)
	var up := -ski.lift.line.frame.z
	root.global_rotation = Vector3(0, lerp_angle(root.global_rotation.y, atan2(up.x, up.z), 1.0 - exp(-dt * 4.0)), 0)
	e.amp = move_toward(e.amp, 0.35 if to.length() > 0.12 else 0.0, dt * 2.0)
	_on_feet(e, e.amp, dt)
	if not _out(e):   # shut before their turn
		_follow(e, _way(_flat2(e), _by_slot(e)), true, "doff")
	elif first and to.length() < 0.2 and not _you_wait():
		var i := ski.lift.at_mark()
		if i >= 0:
			_board(e, i)


## You are waiting for a chair, or standing where one would.
func _you_wait() -> bool:
	return ski.lift.waiting() or _flat(_car_pos - _mark("up")) < 1.0 and not ski.lift.riding()


func _board(e: Dictionary, i: int) -> void:
	ski.lift.take(i, true)
	e["chair"] = i
	e["t"] = 0.0
	e.state = "sit"
	var g: Guest = e.rig.root
	var eyes := g.find_child("Eyes", true, false) as Node3D
	e["eyes"] = eyes.physics_interpolation_mode
	eyes.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT   # as FairPeople._sit
	(e.rig.torso as Node3D).transform = Transform3D.IDENTITY
	g.reparent(ski.lift.chairs[i].node)
	e["from"] = g.transform
	for n in e.gear:
		n.reparent(ski.lift.chairs[i].node)
	_seat(e)


## Down on to the seat, the skis hanging from the boots and the poles across the lap.
func _seat(e: Dictionary) -> void:
	var g: Guest = e.rig.root
	var k := smoothstep(0.0, 1.0, e.t)
	var sat := Transform3D(Basis().scaled(g.scale), Vector3(0, SkiLift.SEAT.y, SkiLift.SEAT.z) + DOWN)
	g.transform = (e.from as Transform3D).interpolate_with(sat, k)
	g.pose_sit_blend(k, 0.46)
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		g.knees[i].rotation.x = lerpf(0.0, 1.15, k)
		g.arms[i].rotation = Vector3(lerpf(-0.42, -0.55, k), 0, lerpf(e.rig.hang, 0.06, k) * s)
		g.elbows[i].rotation = Vector3(lerpf(-0.85, -0.95, k), 0, 0)
		(e.rig.foot.nodes[i] as Node3D).rotation.x = -0.05 * k
	var chair: Node3D = ski.lift.chairs[e.chair].node
	for i in 2:
		var foot := chair.global_transform.affine_inverse() * (e.rig.foot.nodes[i] as Node3D).global_transform.orthonormalized()
		e.gear[i].transform = foot * Transform3D(Basis(), Vector3(0, -e.rig.foot.ankle - 0.01, e.rig.foot.toe - 0.10))
		var hand := chair.to_local(_hand(e.rig, i))
		var out := Vector3(0.95 if i == 0 else -0.95, -0.25, 0.25).normalized() * (-1.0 if i == 0 else 1.0)
		e.gear[2 + i].transform = _pole(hand + Vector3(0, 0.03, 0.03 * i), Vector3(out.x, -0.25, 0.25).normalized())


func _get_off(e: Dictionary) -> void:
	var g: Guest = e.rig.root
	g.reparent(self)
	g.pose_sit_blend(0.0, 0.46)
	(g.torso as Node3D).transform = Transform3D.IDENTITY
	for i in 2:
		g.legs[i].position = e.rig.hip[i]
	(g.find_child("Eyes", true, false) as Node3D).physics_interpolation_mode = e.eyes
	for n in e.gear:
		n.reparent(self)
	ski.lift.take(e.chair, false)
	e.erase("chair")
	var up := -ski.lift.line.frame.z
	g.global_rotation = Vector3(0, atan2(up.x, up.z), 0)
	_put_at(e, _mark("top"))
	Sfx.play("creak_small", g.global_position, 0.4)
	var path := PackedVector2Array([_flat2(e)])
	for p: Vector2 in OFF_TOP:
		path.append(SkiLine.put(p))
	_follow(e, path, true, "gate")
	e["rise"] = 1.0
	_on_feet(e, 0.0, 0.0)


# ---------------------------------------------------------------- down the run

## A new way down: through most gates, outside some, and round every jump.
func _set_off(e: Dictionary) -> void:
	var knots := [[0.0, 0.0]]
	var marks := SkiRun.GATES.map(func(q): return [q[0], q[1], false]) + SkiRun.JUMPS.map(func(q): return [q[0], q[1], true])
	marks.sort_custom(func(a, b): return a[0] < b[0])
	for m in marks:
		var side := signf(knots[-1][1]) if m[2] and absf(knots[-1][1]) > 0.3 else signf(m[1]) if m[1] != 0.0 else 1.0
		var x: float = side * randf_range(3.5, 4.0) if m[2] else m[1] + randf_range(-0.6, 0.6)
		if not m[2] and randf() < 0.3:
			x = m[1] + side * (SkiRun.WIDE + randf_range(1.1, 1.5))
		knots.append([m[0], clampf(x, 1.3 - SkiRun.reach(m[0]), SkiRun.reach(m[0]) - 1.3)])
	knots.append([SkiRun.length(), clampf((e.n - 2) * 1.1, -2.2, 2.2)])
	e["knots"] = knots
	e.erase("off_was")
	e["l"] = 1.0
	e["v"] = 0.4
	e["dodge"] = 0.0
	e["turn"] = 0.0
	e["yaw_was"] = SkiRun._face(SkiRun.way(1.0)) + PI
	e.state = "ski"


static func _lane(knots: Array, l: float) -> float:
	for i in knots.size() - 1:
		if l <= knots[i + 1][0]:
			return lerpf(knots[i][1], knots[i + 1][1], smoothstep(knots[i][0], knots[i + 1][0], l))
	return knots[-1][1]


## Where you are on the run: m along it (past everyone, if you are not on it) and m right of its middle.
func _you() -> Vector2:
	if ski.run.riding:
		return Vector2(ski.run.s, ski.run.x)
	var p := _xz(_car_pos)
	if SkiLine.off_run(p.x, p.y) > 8.0:
		return Vector2(INF, 0)
	var best := 0
	for i in SkiLine.run.size():
		if SkiLine.run[i].distance_squared_to(p) < SkiLine.run[best].distance_squared_to(p):
			best = i
	var l := SkiRun._far[best]
	var w := SkiRun.way(l)
	var d := p - SkiLine.run[best]
	return Vector2(l + d.dot(w), d.dot(Vector2(-w.y, w.x)))


func _tick_ski(e: Dictionary, dt: float) -> void:
	var end := SkiRun.length() - STOP
	var off := _lane(e.knots, e.l)
	var want: float = minf(e.pace - 1.6 * minf(absf(e.turn), 1.6), sqrt(2.0 * 1.5 * maxf(end - e.l, 0.0)) + 0.35)
	var aside := 0.0
	var you := _you()
	var ahead: float = you.x - e.l
	if ahead > -9.0 and ahead < 15.0:   # you: they go round, and stop if they cannot
		var room := SkiRun.reach(e.l) - 0.9
		var meet: bool = absf(off - you.y) < 2.4 or (off + e.dodge - you.y) * (off - you.y) < 0.0   # now, or their own way lies on your other side, or it crosses you further on
		for k in 6:
			meet = meet or absf(_lane(e.knots, lerpf(e.l, maxf(you.x, e.l) + 2.0, k / 5.0)) - you.y) < 2.4
		if meet:
			var side := 1.0 if off + e.dodge >= you.y else -1.0
			if absf(you.y + side * 2.6) > room:
				side = -side
			aside = you.y + side * maxf(side * (off - you.y), 2.6) - off
		if ahead > 0.0 and ahead < 3.0 + e.v * e.v / 8.0 and absf(off + e.dodge - you.y) < 1.8:   # room to stop from this speed
			want = 0.0
	for o in walkers:
		if o != e and o.state == "ski" and o.l > e.l and o.l - e.l < 6.0:
			want = minf(want, o.v * (0.7 if o.l - e.l < 3.5 else 0.95))
	var step: float = dt * lerpf(0.7, 3.4, clampf(e.v / 4.0, 0.0, 1.0))   # standing, only a sidestep
	if aside != 0.0:   # by you: a line held from you, whatever their own way does meanwhile
		e.dodge = move_toward(e.get("off_was", off) + e.dodge, off + aside, step) - off
	else:
		e.dodge = move_toward(e.dodge, 0.0, step)
	e["off_was"] = off
	var brake: float = e.v - want
	e.v = move_toward(e.v, want, dt * (4.5 if want < e.v else 1.7))
	e.l += e.v * dt
	var reach := SkiRun.reach(e.l) - 0.7
	var at := func(l: float) -> Vector2: return SkiRun.along(l, clampf(_lane(e.knots, l) + e.dodge, -reach, reach))
	var p: Vector2 = at.call(e.l)
	var d: Vector2 = at.call(e.l + 0.5) - at.call(e.l - 0.5)
	var yaw := atan2(d.x, d.y)
	var root: Node3D = e.rig.root
	if dt > 0.0:
		var rate := clampf(wrapf(yaw - e.yaw_was, -PI, PI) / dt, -2.2, 2.2)
		e.turn = lerpf(e.turn, rate, 1.0 - exp(-dt * 6.0))
	e.yaw_was = yaw
	root.global_position = _on(p)
	root.global_rotation = Vector3(0, yaw, -0.17 * e.turn * clampf(e.v / 5.0, 0.0, 1.0))
	var wedge := clampf(brake * 0.5, 0.0, 1.0) if e.v > 0.4 else 0.0
	e["wedge"] = lerpf(e.get("wedge", 0.0), wedge, 1.0 - exp(-dt * 5.0))
	_down_pose(e, dt)
	e.spray.emitting = e.v > 2.0 and (absf(e.turn) > 0.55 or e.wedge > 0.3)
	if e.l >= end - 0.15:
		e.spray.emitting = false
		root.global_rotation.z = 0.0
		_follow(e, _way(p, _by_slot(e)), true, "doff")


# ---------------------------------------------------------------- poses, skis and poles

## How steep the snow is along `fwd` there, as the pitch of what lies on it.
func _slope(p: Vector3, fwd: Vector3) -> float:
	var a := _ground(p.x + fwd.x * 0.7, p.z + fwd.z * 0.7)
	var b := _ground(p.x - fwd.x * 0.7, p.z - fwd.z * 0.7)
	return 0.0 if is_nan(a) or is_nan(b) else -atan2(a - b, 1.4)


## Skiing: knees bent, the inner leg more, weight forward, hands out before them, poles trailing.
func _down_pose(e: Dictionary, dt: float) -> void:
	var r: Dictionary = e.rig
	var root: Node3D = r.root
	var fwd := root.global_basis.z.normalized()
	var lean := root.global_rotation.z
	var bob := 0.05 * sin(e.l * 0.9)
	var k := smoothstep(0.2, 3.2, e.v)   # down into it as the speed comes, up again as it goes
	var base := lerpf(0.10, 0.62 + bob, k)
	var was := _arm_pose(r)
	var bend := [base + 0.9 * maxf(-lean, 0.0), base + 0.9 * maxf(lean, 0.0)]   # the left leg is at +x
	_pose(r, [-bend[0] * 0.92, -bend[1] * 0.92], [bend[0] * 1.75, bend[1] * 1.75], [-0.62, -0.62], [-0.75, -0.75])
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		(r.arms[i] as Node3D).rotation.z += 0.34 * s
	_ease_arms(r, was, dt)
	_torso(r, Vector3(lerpf(0.05, 0.42, k), -0.10 * e.turn, -lean * 0.55))
	(r.head as Node3D).rotation = Vector3(-0.30 * k, 0.12 * e.turn, -lean * 0.4)
	var pitch := _slope(root.global_position, fwd)
	for i in 2:
		(r.foot.nodes[i] as Node3D).rotation.x = pitch - (r.legs[i].rotation.x + r.knees[i].rotation.x)
	_ground_feet(r, SKI_UP)
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		_ski(e, i, fwd.rotated(Vector3.UP, -0.24 * s * e.wedge), lean * 1.4)
		var hand := _hand(r, i)
		_pole_to(e, i, hand, hand - fwd * 0.92 + Vector3.DOWN * 0.62 + root.global_basis.x * 0.16 * s)


## Standing or gliding on the flat, `a` how much of a stride: RoadPeople's cross-country kick, shorter.
func _on_feet(e: Dictionary, a: float, dt: float) -> void:
	var r: Dictionary = e.rig
	var root: Node3D = r.root
	var was := _arm_pose(r)
	var sw := sin(e.ph) * a
	e["rise"] = move_toward(e.get("rise", 0.0), 0.0, dt / 0.6)   # just out of the chair: up from a crouch
	var low := smoothstep(0.0, 1.0, e.rise)
	_pose(r, [sw * 0.30 - low, -sw * 0.30 - low], [0.12 + 0.28 * maxf(0.0, -cos(e.ph)) * a + 1.7 * low, 0.12 + 0.28 * maxf(0.0, cos(e.ph)) * a + 1.7 * low],
		[lerpf(-0.42, -sw * 0.6 - 0.1, a), lerpf(-0.42, sw * 0.6 - 0.1, a)], [-0.85, -0.85])
	_torso(r, Vector3(0.05 + 0.12 * a + 0.45 * low, sw * 0.10, 0.0))
	(r.head as Node3D).rotation = Vector3(-0.08 * a, -sw * 0.08, 0.0)
	_ease_arms(r, was, dt)
	_ground_feet(r, SKI_UP)
	var fwd := root.global_basis.z.normalized()
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		_ski(e, i, fwd, 0.0)
		var hand := _hand(r, i)
		var swing := sin(e.ph) * s
		_pole_to(e, i, hand, hand - fwd * (0.25 + 0.5 * a) + Vector3.DOWN * (1.0 - 0.15 * maxf(swing, 0.0) * a) + root.global_basis.x * 0.14 * s)


## A ski flat on the snow under boot `i`, rolled on its edge.
func _ski(e: Dictionary, i: int, fwd: Vector3, roll: float) -> void:
	e.gear[i].global_transform = _ski_at(e, i, fwd, roll)


func _ski_at(e: Dictionary, i: int, fwd: Vector3, roll: float) -> Transform3D:
	var f: Dictionary = e.rig.foot
	var boot: Vector3 = (f.nodes[i] as Node3D).global_transform * Vector3(0, -f.ankle, (f.toe + f.heel) / 2.0)
	var h := _ground(boot.x, boot.z)
	boot.y = boot.y - SKI_UP if is_nan(h) else maxf(h, boot.y - SKI_UP)
	return Transform3D(Basis(Vector3.UP, atan2(fwd.x, fwd.z)) * Basis(Vector3.RIGHT, _slope(boot, fwd)) * Basis(Vector3.BACK, roll), boot)


## A pole held at `hand`, its tip toward `to`, never under the snow.
func _pole_to(e: Dictionary, i: int, hand: Vector3, to: Vector3) -> void:
	var d := (to - hand).normalized()
	for _k in 4:
		var tip := hand + d * SkiRun.POLE
		var under := _ground(tip.x, tip.z) + 0.02 - tip.y
		if is_nan(under) or under <= 0.0:
			break
		d = (d * SkiRun.POLE + Vector3.UP * under).normalized()
	e.gear[2 + i].global_transform = _pole(hand, d)


func _pole(hand: Vector3, d: Vector3) -> Transform3D:
	var x := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.BACK).normalized()
	return Transform3D(Basis(x, -d, x.cross(-d)), hand - d * 0.05)


## Skis and poles from the feet and hands (0) to standing in the snow beside their slot (1).
func _plant_gear(e: Dictionary, k: float) -> void:
	var slot := _slots[e.n]
	var fire := Vector3(SkiHill.FIRE_PIT.x, slot.y, SkiHill.FIRE_PIT.y) - slot
	var turn := Basis(Vector3.UP, atan2(fire.x, fire.z))
	var by := slot + turn * Vector3(0.62, 0, 0)
	k = smoothstep(0.0, 1.0, k)
	var fwd: Vector3 = e.rig.root.global_basis.z.normalized()
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var up := by + turn * Vector3(0.07 * s, 0, 0)
		var stood := Transform3D(turn * Basis(Vector3.RIGHT, -PI / 2) * Basis(Vector3.UP, 0.03 * s), Vector3(up.x, _ground(up.x, up.z) + 0.52, up.z))
		var stick := by + turn * Vector3(0.20 * s, 0, 0.16)
		var pole := Transform3D(turn * Basis(Vector3.BACK, 0.05 * s), Vector3(stick.x, _ground(stick.x, stick.z) + 1.08, stick.z))
		e.gear[i].global_transform = stood if k >= 1.0 else _ski_at(e, i, fwd, 0.0).interpolate_with(stood, k).translated(Vector3.UP * 0.25 * sin(k * PI))
		var held := _pole(_hand(e.rig, i), (Vector3.DOWN - fwd * 0.25).normalized())
		e.gear[2 + i].global_transform = pole if k >= 1.0 else held.interpolate_with(pole, k)
