class_name TownLife
extends Node3D
## The townsfolk of Maplewood Falls (docs/superpowers/specs/2026-12-12-town-life-design.md). town.gd adds it as `Life`.
## Named places (data/town_places.gd) turned into world positions, paths between them on the town navmesh (town_nav.gd),
## `meet` (g.townMet), and the regulars' bodies near the keeper (below). Clerks at work are the shops' (town_clerk.gd);
## the nameless crowd is `crowd` (town_crowd.gd).


func _init() -> void:
	name = "Life"


func check() -> String:
	return CheckTownLife.run(self)


## A place from TownPlaces.PLACES, in world space (it sits in town space, and this node at the town's origin).
func to_world(place: String) -> Vector3:
	return to_global(TownPlaces.PLACES[place].pos)


## A walk on the navmesh (world space), its corners pushed LANE m out from whatever they bend round, so people walk
## along the middle of a sidewalk instead of on the kerb or brushing walls. Crossing ends stay where they are.
const LANE := 0.55
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var r := _asked(from, to)
	if r == null:
		r = NavigationPathQueryResult3D.new()
		NavigationServer3D.query_path(_query(from, to), r)
	var raw := r.get_path()
	var types := r.get_path_types()
	var nav := _nav()
	if nav == null or raw.size() < 3:
		return raw
	# keep the corners: drop a point only while it and every point dropped since the last one kept lie within 5 cm of the
	# line on to the next (the funnel leaves one at every polygon edge it crosses where the ground changes height), never
	# a crossing's ends
	var p := PackedVector3Array([raw[0]])
	var link := [false]
	var dropped: Array[Vector2] = []
	for i in range(1, raw.size() - 1):
		var is_link: bool = types[i] == NavigationPathQueryResult3D.PATH_SEGMENT_TYPE_LINK or types[i - 1] == NavigationPathQueryResult3D.PATH_SEGMENT_TYPE_LINK
		var a := Vector2(p[p.size() - 1].x, p[p.size() - 1].z)
		var c := Vector2(raw[i + 1].x, raw[i + 1].z)
		var keep := is_link or a.distance_to(c) < 0.01
		if not keep:
			for m in dropped + [Vector2(raw[i].x, raw[i].z)]:
				if absf((c - a).normalized().cross(m - a)) > 0.05:
					keep = true
					break
		if keep:
			p.append(raw[i])
			link.append(is_link)
			dropped.clear()
		else:
			dropped.append(Vector2(raw[i].x, raw[i].z))
	p.append(raw[raw.size() - 1])
	link.append(false)
	var out := p.duplicate()
	for i in range(1, p.size() - 1):
		if link[i] or link[i - 1] or link[i + 1]:
			continue
		var d1 := Vector2(p[i].x - p[i - 1].x, p[i].z - p[i - 1].z).normalized()
		var d2 := Vector2(p[i + 1].x - p[i].x, p[i + 1].z - p[i].z).normalized()
		var turn := 1.0 - d1.dot(d2)   # 0 straight on, 1 a right angle
		if turn < 0.03:
			continue
		var away := p[i] - (p[i - 1] + p[i + 1]) / 2.0
		away.y = 0.0
		var want := LANE * minf(1.0, turn * 1.5)
		var dir := away.normalized()
		var q2 := nav.walk_point(p[i] + dir * want)
		var got := (q2 - p[i]).dot(dir)
		if got < want - 0.05:   # the edge of the walkable is that close (a doorway, a narrow gap): keep clear of it
			got = maxf(0.0, got - 0.35)
			q2 = nav.walk_point(p[i] + dir * got)
		if got > 0.0 and absf(q2.y - p[i].y) < 0.3:
			out[i] = q2
	return out


func _query(from: Vector3, to: Vector3) -> NavigationPathQueryParameters3D:
	var q := NavigationPathQueryParameters3D.new()
	q.map = get_world_3d().navigation_map
	q.start_position = from
	q.target_position = to
	q.metadata_flags = NavigationPathQueryParameters3D.PATH_METADATA_INCLUDE_TYPES
	q.path_search_max_polygons = 0   # no cap: round the costly road the search goes through far more than the default 4,096
	return q


## A route across town takes the navigation server 3 to 5 ms: `ask` has a thread look for it, and `path` from about there finds the answer
## waiting. True once it is in. Headless it is always in: `path` works it out itself.
const ASKS := 24
var _asks: Array = []      ## {from, to, r: the result, in}, the newest last
var _ask_job := -1

func ask(from: Vector3, to: Vector3) -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	for a in _asks:
		if a.to.distance_to(to) < 0.05 and a.from.distance_to(from) < 1.0:
			return a["in"]
	_asks.append({"from": from, "to": to, "r": NavigationPathQueryResult3D.new(), "in": false, "going": false})
	if _asks.size() > ASKS and not _asks[0].going:
		_asks.pop_front()
	return false


func _asked(from: Vector3, to: Vector3) -> NavigationPathQueryResult3D:
	for a in _asks:
		if a["in"] and a.to.distance_to(to) < 0.05 and a.from.distance_to(from) < 1.0:
			_asks.erase(a)
			return a.r
	return null


func _look_up() -> void:
	if _ask_job != -1:
		if not Job.done(_ask_job):
			return
		Job.finish(_ask_job)
		_ask_job = -1
		for a in _asks:
			if a.going:
				a.going = false
				a["in"] = true
	for a in _asks:
		if not a["in"]:
			a.going = true
			_ask_job = Job.start(NavigationServer3D.query_path.bind(_query(a.from, a.to), a.r))
			return


func _nav() -> TownNav:
	return get_parent().get_node_or_null("Nav") as TownNav


## A town-space point onto the walkable ground (never the road), in town space (`near`: TownNav.walk_point).
func on_walk(p: Vector3, near := false) -> Vector3:
	var nav := _nav()
	return to_local(nav.walk_point(to_global(p), near)) if nav else p


## Room between people (the crowd's and the regulars' bodies, the keeper): pushed apart within SPACE m, oncoming walkers
## each keep right, and anyone walking eases round the keeper. `st.off` is the body's sidestep (town space), eased
## toward what it wants; a walking body (on its path each frame) adds it to where the path puts it, a standing one
## drifts by it. Kept on the walkable ground.
const SPACE := 0.85
const SIDESTEP := 0.35   ## m/s sideways at most: a walker's pace stays their own (check_town_life's late Hazel)
## Who is within a few steps of `b`, worked out afresh five times a second: everyone against everyone was 800 looks at a time on Main Street.
func around(b: Node3D, st: Dictionary, dt: float) -> Array:
	st.look_t = st.get("look_t", 0.0) - dt
	if st.look_t <= 0.0:
		st.look_t = randf_range(0.15, 0.2)
		var here := b.global_position
		st.around = get_tree().get_nodes_in_group("townfolk").filter(func(n): return n != b and here.distance_squared_to(n.global_position) < 36.0)
	return st.around.filter(func(n): return is_instance_valid(n) and not n.is_queued_for_deletion()) if st.around else st.around


func steer(b: Guest, st: Dictionary, dt: float, keeper: Node3D, walking: bool, mate: Node3D = null) -> void:
	var want := Vector3.ZERO
	var fwd := Vector3(sin(b.rotation.y), 0, cos(b.rotation.y))
	var right := Vector3(-fwd.z, 0, fwd.x)
	var here := b.global_position
	for n in around(b, st, dt):
		if n == b or n == mate or here.distance_squared_to((n as Node3D).global_position) > 16.0 or (n as Node).is_queued_for_deletion():
			continue
		var d: Vector3 = to_local((n as Node3D).global_position) - b.position
		d.y = 0.0
		var l := d.length()
		if l < SPACE and l > 0.001:
			want -= d / l * (SPACE - l) * 1.6
		if walking and l < 3.5:
			var ahead := d.dot(fwd)
			var side := d.dot(right)
			if ahead > 0.2 and absf(side) < 0.75:   # someone in the way ahead: keep right of them
				want += right * (0.75 - absf(side)) * (1.0 if side <= 0.0 else -1.0) * minf(1.0, (3.5 - ahead) / 2.0)
	if keeper:
		var d := to_local(keeper.global_position) - b.position
		d.y = 0.0
		var l := d.length()
		if l < 1.1 and l > 0.001:
			want -= d / l * (1.1 - l) * 1.4
		if walking and l < 4.0 and d.dot(fwd) > 0.0 and absf(d.dot(right)) < 1.0:
			want -= right * signf(d.dot(right) + 0.001) * (1.0 - absf(d.dot(right))) * 0.9
	if walking:   # a walker only sidesteps: their pace along the walk stays their own
		want = right * want.dot(right)
	want = want.limit_length(0.9)
	var off: Vector3 = st.get("off", Vector3.ZERO)
	off = off.move_toward(want, dt * SIDESTEP)
	st.off = off
	if walking:   # the sidestep actually taken eases too, so snapping to the walkable or letting go of it never jumps
		var to := b.position + off
		var q := on_walk(to, true)
		var aim := right * right.dot(q - b.position) if Vector2(q.x - to.x, q.z - to.z).length() < 0.25 else Vector3.ZERO
		var ap: Vector3 = st.get("ap", Vector3.ZERO)
		ap = ap.move_toward(aim, dt * SIDESTEP)
		st.ap = ap
		b.position += ap
	elif off.length() > 0.01:
		var to := b.position + off * dt * 1.5
		var q := on_walk(to, true)
		if Vector2(q.x - to.x, q.z - to.z).length() < 0.25:   # off the walkable (a crossing, the bridge): stay put
			b.position = q


## The keeper met `key` (a TownFolk clerk, later a regular): g.townMet counts nights met, bumped at most once a night
## (g.townMetDay holds the night of the last meeting). Returns the count.
func meet(key: String) -> int:
	var g := GameState.g
	if int(g.townMetDay.get(key, -1)) != int(g.night):
		g.townMetDay[key] = int(g.night)
		g.townMet[key] = int(g.townMet.get(key, 0)) + 1
	return int(g.townMet[key])



# ------------------------------------------------------------------ the regulars (town life PR 3)
# Far from the keeper nobody has a body: TownFolk.where works out where they are from the clock. Within SPAWN m a Guest
# body appears there (mid-walk or already sitting), out of the keeper's view within HIDE m; past FREE m it goes. While near,
# the body walks its timetable on the navmesh. When the clock runs ahead of a body (dusk falling fast, the dawn
# time-lapse, `hold`), it is put back where the timetable says, out of view: freed and spawned again, never sprinting.
# Clerks join once their shop shuts: TownClerk walks them out and hands the body over (`adopt`), and they walk home.

const CAP := 26            ## live bodies in town: regulars, clerks, the crowd (which gives way first)
const SPAWN := 60.0
const FREE := 75.0
const HIDE := 40.0         ## nobody appears or goes in the keeper's view within this
const SPEED := 0.9         ## m/s, Guest.path_walk's
const SECS_PER_HOUR := 38.0
const REPLACE := 3.0       ## m behind or ahead of the timetable before an unseen body is put back
const SEAT_IN := 0.2       ## m from a seat's front edge back to the hips (the town bench's seat is 0.37 m deep, build_town.py bench)
const TICK := 0.25
var _due: Array = []   ## those still to be looked at in this round

var bodies := {}           ## key -> Guest, live only (regulars, and clerks once their shop has shut)
var crowd := TownCrowd.new()
var homes := TownHome.new()      ## who is indoors at home, seen through the windows (town_home.gd)
var chores := TownChores.new(self)   ## the morning's shovelling and sweeping
var react := TownReact.new(self)   ## the keeper's car: kerbs, stepping aside
var meets := TownMeet.new(self)    ## regulars stopping to talk
var busker := TownBusker.new(self)   ## the old man in the bandstand: his guitar, his songs
var held := {}             ## key -> true while a shop's TownClerk has that clerk's body
var talking := ""          ## the regular the keeper is talking to (PR 4): they stop, and the timetable waits
var events: Array = []     ## the last spawns and frees: {key, what, dist, seen} (check_town_life.gd)
var _folk := {}            ## key -> TownFolk.everyone() entry
var _st := {}              ## key -> {to, arrived, sit_k, seat, sit_from, seat_h, yaw}
var _paths := {}           ## "from|to" -> walk path in town space
var _looks: Array = []     ## everyone's, for Guest.make_ahead
var _lengths := {}         ## the same -> its length, m
var _seats := {}           ## sit place -> [hips (town space), seat height above the ground, 0 if no seat]
var _t := 0.0
static var _job := -1            ## the Job building them
static var _leaving := false
static var _warming := false
var warmed := false       ## every look's bare body is built (_warm; world.gd settled waits for it)


func _ready() -> void:
	add_to_group("townfolk_life")
	drive(self)
	if not by_tick:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # and so for everyone under it
	add_child(crowd)
	add_child(homes)
	add_child(chores)
	add_child(busker)
	for f in TownFolk.everyone():
		_folk[f.key] = f
		_looks.append(f.look)
	_looks.append_array(TownFolk.OUTFITS)
	NavigationServer3D.map_changed.connect(_map_changed)
	_warm.call_deferred()


## The town's ground, road and crossings join the map one after another: a walk worked out in between went the wrong way for good.
func _map_changed(map: RID) -> void:
	if is_inside_tree() and map == get_world_3d().navigation_map:
		_paths.clear()
		_lengths.clear()
		_asks = _asks.filter(func(a): return a.going)


## Every townsperson's and crowd outfit's body built once, while the town loads hidden (world.gd): spawning one on the street
## then only copies it (Guest.build). A clay body takes about a second, so they are built side by side on the worker threads;
## headless one a frame on this one (its renderer can't make meshes on two threads at once).
## The loading screen starts it (warm_ahead), beside the inn's own build.
func _warm() -> void:
	warm_ahead()
	while not Guest.warmed:
		await get_tree().process_frame
		if _leaving:
			return
	warmed = true


static var _run := 0   ## which warm_ahead is going: stopped and started again within a frame (leaving the title), the old one must end
static func warm_ahead() -> void:
	if _warming or Guest.warmed:
		return
	_warming = true
	_leaving = false
	_run += 1
	var run := _run
	var tree := Engine.get_main_loop() as SceneTree
	var looks: Array = TownFolk.everyone().map(func(f): return f.look) + TownFolk.OUTFITS
	if DisplayServer.get_name() == "headless":
		for look in looks:
			if _leaving or run != _run:
				return
			Guest.warm(look)
			await tree.process_frame
	else:
		for batch: Array in [[looks.pop_back()], looks]:   # the first alone: it makes the textures they all share
			_job = Job.start(func(i: int) -> void:
				if not _leaving:
					Guest.warm(batch[i]), batch.size(), maxi(1, OS.get_processor_count() / 2))   # not all: the inn and the road are built beside them, and the sound needs its turn (static_batch.gd _most)
			while not Job.done(_job):
				await tree.process_frame
				if _leaving or run != _run:
					return   # _exit_tree has ended the job
			Job.finish(_job)
			_job = -1
	if run != _run:
		return
	Guest.warmed = true
	_warming = false


func _exit_tree() -> void:
	stop()
	if _ask_job != -1:
		Job.finish(_ask_job)
		_ask_job = -1
	Guest.drop_bare()


static func stop() -> void:
	_leaving = true
	_warming = false
	if _job != -1:   # quitting while the bodies were still being built hung the game: they wait on the main thread's rendering queue (as in world.gd)
		Job.finish(_job)
		_job = -1


## The walk between two places, in town space (to or from a clerk's spot it's the shop door: TownFolk.walk_from).
func walk_path(from: String, to: String) -> PackedVector3Array:
	var k := from + "|" + to
	if _paths.has(k):
		return _paths[k]
	var a := to_world(TownFolk.walk_from(from))
	var b := to_world(TownFolk.walk_from(to))
	var out := PackedVector3Array()
	for p in path(a, b):
		out.append(to_local(p))
	if out.size() < 2:   # the map isn't synced yet: a straight line for now, not kept
		return PackedVector3Array([to_local(a), to_local(b)])
	_paths[k] = out
	return out


static func _length(p: PackedVector3Array) -> float:
	var s := 0.0
	for i in range(1, p.size()):
		s += Vector2(p[i].x - p[i - 1].x, p[i].z - p[i - 1].z).length()
	return s


## Game hours to walk from one place to another at SPEED (TownFolk.where's `walk_hours`), setting off at sky hour `at`: an
## hour is NightClock.DAY_HOUR s before the afternoon's open, SECS_PER_HOUR from then on.
func walk_hours(from: String, to: String, at := NightClock.OPEN_HOUR) -> float:
	var k := from + "|" + to
	var m: float = _lengths.get(k, -1.0)
	if m < 0.0:   # everyone's timetable asks for this many times a tick
		m = _length(walk_path(from, to))
		if _paths.has(k):   # the real walk, not a straight line until the map is in
			_lengths[k] = m
	return m / SPEED / (NightClock.DAY_HOUR if at < NightClock.OPEN_HOUR else SECS_PER_HOUR)


## One more person's walks looked up and kept (a frame each, on the drive in, by world.gd): everyone's in the town's first tick was 17 ms.
func routes_ahead() -> void:
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < 700:   # one is 1 us once kept, 2 ms the first time
		_whose += 1
		_route_ahead()


func _route_ahead() -> void:
	for ahead in [0.0, 0.5, 1.0]:   # what the crowd asks before it picks an errand (_claimed)
		TownFolk.where(_folk.values()[_whose % _folk.size()], minf(NightClock.sky_hour() + ahead, 30.0), walk_hours)
	crowd.browse(TownPlaces.PLACES.keys()[_whose % TownPlaces.PLACES.size()])
	var job: Dictionary = chores.jobs.values()[_whose % chores.jobs.size()]
	walk_hours(job.from, chores.jobs.keys()[_whose % chores.jobs.size()])   # to the snow they shovel: 2 to 4 ms each as you drove in


var _whose := 0


## Who is in each home at sky hour `hour`, for the windows and the rooms: house place -> [{key, asleep, doing}]. A house
## with nobody in isn't listed. The crowd's cast are `cast_<n>`.
func at_home(hour: float) -> Dictionary:
	var out := {}
	for f in _folk.values():
		var w := TownFolk.where(f, hour, walk_hours)
		if not w.walking and w.place == f.home:
			var a := TownFolk.activity(f, hour)
			out.get_or_add(f.home, []).append({"key": f.key, "asleep": a == "bed", "doing": a})
	crowd.add_home(out, hour)
	return out


## The point `d` m along a town-space path, and the index of the next corner.
static func _at(p: PackedVector3Array, d: float) -> Array:
	for i in range(1, p.size()):
		var l := Vector2(p[i].x - p[i - 1].x, p[i].z - p[i - 1].z).length()
		if d <= l:
			return [p[i - 1].lerp(p[i], d / l if l > 0.0 else 1.0), i]
		d -= l
	return [p[p.size() - 1], p.size()]


## Where `key`'s body belongs now (world space): their spot, the seat on a bench, or the point along their walk.
func spot(key: String) -> Vector3:
	var w := TownFolk.where(_folk[key], NightClock.sky_hour(), walk_hours)
	if w.walking:
		var p := walk_path(w.from, w.to)
		return to_global(_at(p, _length(p) * w.t)[0])
	if chores.jobs.has(w.place):
		return to_global(chores.at(w.place))
	return to_global(_seat(w.place) if TownPlaces.PLACES[w.place].pose == "sit" else TownPlaces.PLACES[w.place].pos)


func _seat(place: String) -> Vector3:
	return _find_seat(place)[0]


## The seat behind a sit place: rays stepping back from the place find the seat's front edge (a top 0.3 to 0.62 m up, so
## not the backrest), and the hips go SEAT_IN behind it. No seat found: the place itself, height 0 (they stand).
func _find_seat(place: String) -> Array:
	if _seats.has(place):
		return _seats[place]
	var P: Dictionary = TownPlaces.PLACES[place]
	var f := Vector3(sin(P.yaw), 0, cos(P.yaw))
	var space := get_world_3d().direct_space_state
	var g := to_global(P.pos)
	var hg := space.intersect_ray(PhysicsRayQueryParameters3D.create(g + Vector3.UP, g - Vector3.UP))
	if hg.is_empty():
		return [P.pos, 0.0]   # not kept: the colliders may still be coming in
	var out := [P.pos, 0.0]
	for i in range(1, 26):
		var q := to_global(P.pos - f * (i * 0.04))
		var hs := space.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3.UP * 1.2, q - Vector3.UP * 0.5))
		var h: float = hs.position.y - hg.position.y if hs else 0.0
		if h > 0.3 and h < 0.62:
			out = [P.pos - f * (i * 0.04 + SEAT_IN), h]
			break
	_seats[place] = out
	return out


func _keeper() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func _seen(p: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and cam.is_position_in_frustum(p + Vector3(0, 1.0, 0))


## Out of the keeper's sight: not in view, or far enough off that popping in or out doesn't show.
func _hidden(p: Vector3, keeper: Node3D) -> bool:
	return keeper.global_position.distance_to(p) > HIDE or not _seen(p)


func _process(dt: float) -> void:
	if not by_tick:
		_people(minf(dt, 0.1))
	_look_up()
	_t += dt
	if _t >= TICK and _due.is_empty() and Paced.turn(_t - TICK):
		_t = 0.0
		Guest.make_ahead(_looks)
		_due = _folk.keys()
		if not by_tick:
			return
	if _due.is_empty():
		return
	var keeper := _keeper()
	if keeper == null or NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) == 0:
		return
	var h := NightClock.sky_hour()
	var some := _due if by_tick else _due.slice(0, 2)   # a few a frame: all of them on one were 1 ms
	_due = _due.slice(some.size())
	for key in some:
		var f: Dictionary = _folk[key]
		var w := TownFolk.where(f, h, walk_hours)
		var home: bool = not w.walking and w.place == f.home
		if held.has(key) or key == talking or homes.runs(key, f, w):
			continue
		var away: bool = home or (f.has("kind") and not w.walking and w.place == f.kind + "_clerk")   # indoors, or the shop's clerk
		var want := spot(key)
		var b: Guest = bodies.get(key)
		if b != null and not is_instance_valid(b):
			bodies.erase(key)
			b = null
		if b:
			var d := keeper.global_position.distance_to(b.global_position)
			if d > FREE:
				_free(key, "freed far")
			elif away and _st[key].arrived and _st[key].to == w.place and _hidden(b.global_position, keeper):
				_free(key, "went in")
			elif b.global_position.distance_to(want) > REPLACE and (d > HIDE or not _st[key].get("late", false)) and _hidden(b.global_position, keeper) and _hidden(want, keeper):
				_free(key, "put back")   # the clock ran ahead of them: spawned again below where the timetable says
				b = null
			elif _st[key].to != w.place and ask(b.global_position, to_world(TownFolk.walk_from(w.place))):
				_go(key, w.place)
		if b == null and not away and not bodies.has(key):
			var d := keeper.global_position.distance_to(want)
			if d < SPAWN and (d > HIDE or not _seen(want)) and (get_tree().get_nodes_in_group("townfolk").size() < CAP or crowd.give_way()) and Guest.ready(_folk[key].look):
				_spawn(key, w)


func _log(key: String, what: String, at: Vector3) -> void:
	var keeper := _keeper()
	events.append({"key": key, "what": what, "dist": keeper.global_position.distance_to(at) if keeper else 0.0, "seen": _seen(at)})
	if events.size() > 64:
		events.pop_front()


func _spawn(key: String, w: Dictionary) -> void:
	var f: Dictionary = _folk[key]
	var b := Guest.come({"look": f.look, "key": key, "name": f.name, "role": f.role}, self)
	b.remove_from_group("guests")
	b.add_to_group("townfolk")
	b.add_to_group("walkers")   # shop doors open for them
	b.stand_still()
	bodies[key] = b
	if not f.has("kind"):   # E on them (PR 4); a clerk walking home has nothing more to say
		var u := Usable.new()
		u.name = "Talk"
		u.radius = 1.8 / Usable.REACH   # the keeper picks with REACH: 1.8 m
		u.pick_height = 1.3
		u.label = func() -> String: return "E: talk to %s" % String(f.name).get_slice(" ", 0)
		u.used.connect(func(_p): talk(key))
		b.add_child(u)
	var P: Dictionary = TownPlaces.PLACES[w.place]
	_st[key] = {"to": w.place, "arrived": true, "sit_k": -1.0, "yaw": P.yaw, "idle": TownIdle.fresh(),
		"act": TownFolk.activity(f, NightClock.sky_hour())}
	var last := TownFolk.left_off(f, NightClock.sky_hour())
	if w.walking and TownFolk.PROPS.get(last) == "mug":   # the coffee they left with
		_st[key].idle.cocoa = last == "cocoa"
		TownHold.give(b, _st[key].idle, "mug")
	if w.walking:
		var p := walk_path(w.from, w.to)
		var a: Array = _at(p, _length(p) * w.t)
		b.position = a[0]
		b.path = [a[0]] + Array(p.slice(a[1]))
		b.walk = null
		_st[key].arrived = false
		var n: Vector3 = b.path[1] - b.path[0] if b.path.size() > 1 else Vector3.FORWARD
		b.rotation.y = atan2(n.x, n.z)
	else:
		b.position = P.pos
		if chores.jobs.has(w.place):   # in the middle of it
			chores.jobs[w.place].t = chores.clock(w.place, NightClock.sky_hour())
			b.position = chores.at(w.place)
		b.rotation.y = P.yaw
	b.position.y = _ground(b)
	if not w.walking and P.pose == "sit":
		var h := _seat_h(w.place)
		if h > 0.0:   # onto the seat, at the height of the ground in front of it (a ray under the seat finds the bench)
			b.position = _seat(w.place) + Vector3(0, b.position.y - P.pos.y, 0)
			b.pose_sit(true, h)
			_st[key].merge({"sit_k": 1.0, "seat_h": h}, true)
	_log(key, "spawned", b.global_position)


func _free(key: String, what: String) -> void:
	var b: Guest = bodies[key]
	_log(key, what, b.global_position)
	b.queue_free()
	bodies.erase(key)
	_st.erase(key)


## E on a regular: lines by their trait and the nights met before this one. A talk that runs into their next entry, or
## stops them mid-walk, leaves them `late` (they hurry, and aren't put back).
func talk(key: String) -> void:
	var mgr := get_tree().get_first_node_in_group("guests_mgr") as Guests
	if mgr == null or mgr.convo == null or not bodies.has(key):
		return
	var f: Dictionary = _folk[key]
	var doing: String = TownFolk.DOING[TownFolk.activity(f, NightClock.sky_hour())][1 if _st[key].arrived else 0]
	var lines := TownFolk.talk_lines(f, int(GameState.g.townMet.get(key, 0)), doing)
	if _st[key].arrived and _st[key].get("act", "") == "shovel":
		lines = [lines[0], TownFolk.SHOVEL_LINES[f.trait][int(TownChores.deep())]]
	if mgr.convo.start_voice(f.name, f.role, lines, _talked):
		talking = key
		meets.stop(key)
		meet(key)


func _talked() -> void:
	var key := talking
	talking = ""
	if not bodies.has(key):
		return
	var st: Dictionary = _st[key]
	st.late = not (st.arrived and st.to == TownFolk.where(_folk[key], NightClock.sky_hour(), walk_hours).place)
	var b: Guest = bodies[key]
	b.create_tween().tween_property(b.head, "rotation:y", 0.0, 0.4)


## Stopped for a talk: turned to the keeper, or only the head from a seat.
func _attend(b: Guest, st: Dictionary, keeper: Node3D, dt: float) -> void:
	var to := to_local(keeper.global_position) - b.position
	var yaw := atan2(to.x, to.z)
	if st.sit_k >= 1.0:
		b.head.rotation.y = lerp_angle(b.head.rotation.y, clampf(angle_difference(b.rotation.y, yaw), -1.2, 1.2), minf(1.0, dt * 4.0))
		TownHold.pose(b, st.idle, dt, "sit")
		return
	b.rotation.y += b._ang_diff(yaw, b.rotation.y) * minf(1.0, dt * 4.0)
	b.rest(dt)
	TownHold.pose(b, st.idle, dt, "stand")


## Level with the timetable again: no more left to walk than it has.
func _caught_up(key: String) -> bool:
	var w := TownFolk.where(_folk[key], NightClock.sky_hour(), walk_hours)
	var b: Guest = bodies[key]
	if not w.walking or w.to != _st[key].to or b.walk == null:
		return false
	return b.walk.total - b.walk.s <= _length(walk_path(w.from, w.to)) * (1.0 - w.t) + 0.5


## A shut shop's clerk, walked out to its door by TownClerk: from here they walk home like anyone.
func adopt(key: String, b: Guest) -> void:
	held.erase(key)
	bodies[key] = b
	b.add_to_group("walkers")
	_st[key] = {"to": "", "arrived": true, "sit_k": -1.0, "yaw": b.rotation.y, "idle": TownIdle.fresh()}


## A clerk back at their shop door, handed to their TownClerk to walk in (the other way round from `adopt`); null until
## they're there.
func hand_in(key: String) -> Guest:
	var st: Dictionary = _st[key]
	if not st.arrived or not String(st.to).ends_with("_clerk"):
		return null
	var b: Guest = bodies[key]
	bodies.erase(key)
	_st.erase(key)
	held[key] = true
	return b


## Off to `place` on the navmesh, standing up first if sitting.
func _go(key: String, place: String) -> void:
	var b: Guest = bodies[key]
	var st: Dictionary = _st[key]
	var p := [b.position]
	for q in path(b.global_position, to_world(TownFolk.walk_from(place))):
		p.append(to_local(q))
	b.path = p
	b.walk = null
	b.rise = st.sit_k >= 0.0
	b.rise_h = st.get("seat_h", 0.5)
	if b.rise:   # off the seat: the ground ray would find the bench under the hips, so keep this height until clear of it
		st.leave = b.position
	st.merge({"to": place, "arrived": false, "sit_k": -1.0, "yaw": TownPlaces.PLACES[place].yaw,
		"act": TownFolk.activity(_folk[key], NightClock.sky_hour())}, true)


## The rod, the knitting or the cup of what they're doing, once they're there and settled. Put away before they get up and
## go, except a cup, which comes along to wherever is next.
func _hold(b: Guest, st: Dictionary) -> void:
	var there: bool = st.arrived and (st.sit_k < 0.0 or st.sit_k >= 1.0)
	if not there and st.idle.hold == "mug":
		return
	var kind: String = TownFolk.PROPS.get(st.get("act", ""), "") if there else ""
	if kind == "rod" and not st.idle.has("water"):
		st.idle.water = to_global(Vector3(0, TownPlaces.PLACES[st.to].water, 0)).y
		st.idle.out = st.yaw
	st.idle.cocoa = st.get("act", "") == "cocoa"
	TownHold.give(b, st.idle, kind)


## A night to hurry home in: people on foot lean into it, and fewer set out (TownCrowd.wanted).
const STORM := 0.65
func stormy() -> bool:
	return Fire.storm() >= STORM


## The keeper's horn at `at` (car_trip.gd honk): everyone near looks round, each in their own time; close by some jump and
## say a word, and those he has met wave. Held on or pressed again soon, it only gets looks.
const HEARD := 25.0
const CLOSE := 10.0
const AGAIN := 20.0
const HORN_WORDS := ["Oh!", "Goodness!", "Easy there.", "I heard you!", "All right, all right."]
func honked(at: Vector3) -> void:
	var now := Time.get_ticks_msec() * 0.001
	var first := now - react.honk_at > AGAIN
	react.honk_at = now
	for key in bodies:
		if is_instance_valid(bodies[key]) and key != talking:
			_hear(bodies[key], _st[key].idle, at, first, int(GameState.g.townMet.get(key, 0)) > 0)
	for w in crowd.live:
		if is_instance_valid(w) and crowd._st.has(w):
			_hear(w, crowd._st[w].idle, at, first, false)


## Hit by a snowball (Snowballs), or throwing one back: they turn to the keeper, start, and say `word`. False: not one of ours.
func snowballed(b: Guest, at: Vector3, word: String) -> bool:
	var key = bodies.find_key(b)
	var s: Dictionary = _st[key].idle if key != null else (crowd._st[b].idle if crowd._st.has(b) else {})
	if s.is_empty():
		return false
	s.eye = at + Vector3.UP * 1.4
	s.eye_d = 0.01
	s.eye_t = 3.0
	s.flinch = TownIdle.FLINCH
	s.word = word
	return true


func _hear(b: Guest, s: Dictionary, at: Vector3, first: bool, met: bool) -> void:
	var d := b.global_position.distance_to(at)
	if d > HEARD:
		return
	s.eye = at + Vector3.UP
	if s.eye_t <= 0.0:
		s.eye_d = randf_range(0.05, 0.6)
	s.eye_t = randf_range(2.0, 3.0)
	if not first:
		return
	if met:
		s.wave = TownIdle.WAVE
	elif d < CLOSE and randf() < 0.4:
		s.flinch = TownIdle.FLINCH
		s.word = HORN_WORDS.pick_random()


## The town's people move once a drawn frame, so nothing need be smoothed between two physics ticks: that was 1 ms a frame on Main Street, for some
## forty joints each, and all their walking fell on the frames with a tick. With no screen (the checks) they keep to the ticks, which count their steps.
static var by_tick := DisplayServer.get_name() == "headless"

## `n` (this node, the crowd, a clerk, the busker, the ones at home) runs its `_people(dt)` that way.
static func drive(n: Node) -> void:
	n.set_physics_process(by_tick)
	n.process_priority = -1   # before the bodies' own scripts: the skin follows the same frame


func _physics_process(dt: float) -> void:
	_people(dt)


func _people(tick: float) -> void:
	react.look()
	TownIdle.wind = move_toward(TownIdle.wind, 1.0 if stormy() else 0.0, tick)
	var keeper := _keeper()
	meets.tick(tick)
	for key in bodies:
		var b: Guest = bodies[key]
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			continue
		var st: Dictionary = _st[key]
		var dt: float = st.get("since", randf() * 0.05) + tick   # far off or out of view they move a few ticks at a time, as the crowd does
		st.since = dt
		if TripoSkin.waits(b, dt):
			continue
		st.since = 0.0
		_hold(b, st)
		var talk_to: bool = key == talking and keeper != null
		if not talk_to and st.sit_k < 0.0 and not b.rise:
			var dodge := react.dodge(b, st, dt)
			if dodge == 1:
				meets.stop(key)
				st.late = true
				TownIdle.tick(b, st.idle, dt, "walk", keeper)
				continue
			if dodge == 2 and st.to != "":
				_go(key, st.to)
			if not st.arrived and react.kerb(b, st, dt):
				meets.stop(key)
				st.late = true   # they make it up on the way (_caught_up)
				TownIdle.tick(b, st.idle, dt, "stand", keeper)
				continue
		if not talk_to and meets.hold(key, b, st, dt, keeper):
			continue
		if talk_to and not st.arrived and not (b.rise and (b.walk == null or b.walk.rise < 1.0)):   # getting up: they finish first
			_attend(b, st, keeper, dt)
		elif not st.arrived:
			if keeper and keeper.global_position.distance_to(b.global_position) < 0.7:
				b.pause(dt)   # the keeper is in the way: wait, never walk through them
				TownIdle.tick(b, st.idle, dt, "walk", keeper)
				continue
			var y := b.position.y   # path_walk leaves them at 0: steer looks for walkable ground near their feet
			if b.path.size() < 2 or b.path_walk(dt, SPEED * (1.3 if st.get("late", false) else 1.0)):
				b.rise = false
				_arrive(key)
			elif st.get("late", false) and _caught_up(key):
				st.late = false
			if st.has("leave") and Vector2(b.position.x - st.leave.x, b.position.z - st.leave.z).length() < 0.6:
				b.position.y = st.leave.y
			else:
				st.erase("leave")
				b.position.y = y
			if not st.has("leave"):
				steer(b, st, dt, keeper, true)
				b.position.y = _ground(b)
			_hello(key, b, st, keeper)
			TownIdle.tick(b, st.idle, dt, "walk", keeper)
		elif st.sit_k >= 0.0 and st.sit_k < 1.0:   # sitting down: back onto the seat as the knees bend
			st.sit_k = minf(1.0, st.sit_k + dt / 0.8)
			var k: float = st.sit_k * st.sit_k * (3.0 - 2.0 * st.sit_k)
			b.position = st.sit_from.lerp(st.seat, k)
			b.pose_sit_blend(k, st.seat_h)
		elif talk_to:
			_attend(b, st, keeper, dt)
		elif chores.jobs.has(st.to) and chores.work(b, st, dt, keeper):
			b.position.y = _ground(b)
			_hello(key, b, st, keeper)
			TownIdle.tick(b, st.idle, dt, "stand", keeper)
		elif st.sit_k < 0.0:   # standing: face the way the place faces, and sway a little from foot to foot
			b.rotation.y += b._ang_diff(st.yaw, b.rotation.y) * minf(1.0, dt * 3.0)
			var t := Time.get_ticks_msec() * 0.001 + float(key.hash() % 100)
			b.torso.rotation.z = sin(t * 0.9) * 0.025
			steer(b, st, dt, keeper, false)
			_hello(key, b, st, keeper)
			TownIdle.tick(b, st.idle, dt, TownIdle.standing(st.to), keeper)
		elif st.sit_k >= 1.0:
			_hello(key, b, st, keeper)
			TownIdle.tick(b, st.idle, dt, "sit", keeper)


## A regular the keeper has met says hello unasked as he comes close (once until he's gone off again).
const MORNINGS := ["Morning!", "Morning, neighbour.", "You're up early.", "Mind your step."]
const HELLOS := ["Evening!", "Hey there!", "Oh, hello again.", "Evening, neighbour.", "Nice to see you."]
func _hello(key: String, b: Guest, st: Dictionary, keeper: Node3D) -> void:
	if keeper == null or (int(GameState.g.townMet.get(key, 0)) == 0 and st.get("act", "") != "sweep"):   # a clerk with a broom greets anyone
		return
	var tk := b.to_local(keeper.global_position)
	if tk.length() > 15.0:
		st.hi = false
	elif tk.length() < 3.5 and tk.z > 0.3 and not st.get("hi", false):
		st.hi = true
		TownIdle.say(b, st.idle, (MORNINGS if NightClock.sky_hour() < 11.0 else HELLOS).pick_random(), 2.2)


func _arrive(key: String) -> void:
	var st: Dictionary = _st[key]
	st.arrived = true
	if st.to == TownFolk.where(_folk[key], NightClock.sky_hour(), walk_hours).place:
		st.late = false
	if st.to == "" or TownPlaces.PLACES[st.to].pose != "sit":
		return
	var h := _seat_h(st.to)
	if h > 0.0:
		var b: Guest = bodies[key]
		b.rotation.y = TownPlaces.PLACES[st.to].yaw
		st.merge({"sit_k": 0.0, "seat_h": h, "sit_from": b.position, "seat": _seat(st.to) + Vector3(0, b.position.y - TownPlaces.PLACES[st.to].pos.y, 0)}, true)


## The bench seat's height above the ground at a sit place, or 0 if there's no seat there to sit on (then they stand).
func _seat_h(place: String) -> float:
	return _find_seat(place)[1]


## The ground under a body (town space y): a ray, as road_lift.gd does; the path's own height if nothing is hit.
func _ground(b: Guest) -> float:
	var p := b.global_position
	var keeper := _keeper() as CollisionObject3D
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.6, p - Vector3.UP * 1.0, 0xFFFFFFFF, [keeper.get_rid()] if keeper else []))   # never onto the keeper's shoulders
	if hit:
		return to_local(hit.position).y
	return b._along(b.walk, b.walk.s).y if b.walk else b.position.y
