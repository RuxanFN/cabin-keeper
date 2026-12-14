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


func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(get_world_3d().navigation_map, from, to, true)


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

var bodies := {}           ## key -> Guest, live only (regulars, and clerks once their shop has shut)
var crowd := TownCrowd.new()
var held := {}             ## key -> true while a shop's TownClerk has that clerk's body
var talking := ""          ## the regular the keeper is talking to (PR 4): they stop, and the timetable waits
var events: Array = []     ## the last spawns and frees: {key, what, dist, seen} (check_town_life.gd)
var _folk := {}            ## key -> TownFolk.everyone() entry
var _st := {}              ## key -> {to, arrived, sit_k, seat, sit_from, seat_h, yaw}
var _paths := {}           ## "from|to" -> walk path in town space
var _lit := {}             ## house -> true while someone's home
var _glass := {}           ## house -> MeshInstance3D
var _seats := {}           ## sit place -> [hips (town space), seat height above the ground, 0 if no seat]
var _t := 0.0
var warmed := false       ## every look's bare body is built (_warm; world.gd settled waits for it)


func _ready() -> void:
	add_to_group("townfolk_life")
	add_child(crowd)
	for f in TownFolk.everyone():
		_folk[f.key] = f
	_warm.call_deferred()


## Every townsperson's and crowd outfit's body built once, about 12 ms of them a frame, while the town loads hidden (world.gd): spawning one
## on the street then only copies it (Guest.build).
func _warm() -> void:
	var t0 := Time.get_ticks_usec()
	for look in _folk.values().map(func(f): return f.look) + TownFolk.OUTFITS:
		if not is_inside_tree():
			return
		Guest.warm(look)
		if Time.get_ticks_usec() - t0 > 12000:
			await get_tree().process_frame
			t0 = Time.get_ticks_usec()
	warmed = true


func _exit_tree() -> void:
	Guest.drop_bare()


## The walk between two places, in town space (a clerk's starts at their shop door: TownFolk.walk_from).
func walk_path(from: String, to: String) -> PackedVector3Array:
	var k := from + "|" + to
	if _paths.has(k):
		return _paths[k]
	var a := to_world(TownFolk.walk_from(from))
	var b := to_world(to)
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


## Game hours to walk from one place to another at SPEED (TownFolk.where's `walk_hours`).
func walk_hours(from: String, to: String) -> float:
	return _length(walk_path(from, to)) / SPEED / SECS_PER_HOUR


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
	_t += dt
	if _t < TICK:
		return
	_t = 0.0
	var keeper := _keeper()
	if keeper == null or NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) == 0:
		return
	var h := NightClock.sky_hour()
	var lit := {}
	for key in _folk:
		var f: Dictionary = _folk[key]
		var w := TownFolk.where(f, h, walk_hours)
		var home: bool = not w.walking and w.place == f.home
		if home:
			lit[String(w.place).trim_prefix("home_")] = true
		if held.has(key) or key == talking:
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
			elif _st[key].to != w.place:
				_go(key, w.place)
		if b == null and not away and not bodies.has(key):
			var d := keeper.global_position.distance_to(want)
			if d < SPAWN and (d > HIDE or not _seen(want)) and (get_tree().get_nodes_in_group("townfolk").size() < CAP or crowd.give_way()):
				_spawn(key, w)
	for house in _lit.keys() + lit.keys():
		if _lit.has(house) != lit.has(house):
			_window(house, lit.has(house))
	_lit = lit


func _log(key: String, what: String, at: Vector3) -> void:
	var keeper := _keeper()
	events.append({"key": key, "what": what, "dist": keeper.global_position.distance_to(at) if keeper else 0.0, "seen": _seen(at)})
	if events.size() > 64:
		events.pop_front()


func _spawn(key: String, w: Dictionary) -> void:
	var f: Dictionary = _folk[key]
	var b := Guest.new()
	b.data = {"look": f.look, "key": key, "name": f.name, "role": f.role}
	add_child(b)
	b.build(true)
	b.remove_from_group("guests")
	b.add_to_group("townfolk")
	b.add_to_group("walkers")   # shop doors open for them, and their breath shows outdoors (Breath)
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
	_st[key] = {"to": w.place, "arrived": true, "sit_k": -1.0, "yaw": P.yaw, "idle": TownIdle.fresh()}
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
	if mgr.convo.start_voice(f.name, f.role, TownFolk.talk_lines(f, int(GameState.g.townMet.get(key, 0)), doing), _talked):
		talking = key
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
		return
	b.stand_still()
	b.rotation.y += b._ang_diff(yaw, b.rotation.y) * minf(1.0, dt * 4.0)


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


## Off to `place` on the navmesh, standing up first if sitting.
func _go(key: String, place: String) -> void:
	var b: Guest = bodies[key]
	var st: Dictionary = _st[key]
	var p := [b.position]
	for q in path(b.global_position, to_world(place)):
		p.append(to_local(q))
	b.path = p
	b.walk = null
	b.rise = st.sit_k >= 0.0
	b.rise_h = st.get("seat_h", 0.5)
	if b.rise:   # off the seat: the ground ray would find the bench under the hips, so keep this height until clear of it
		st.leave = b.position
	st.merge({"to": place, "arrived": false, "sit_k": -1.0, "yaw": TownPlaces.PLACES[place].yaw}, true)


func _physics_process(dt: float) -> void:
	var keeper := _keeper()
	for key in bodies:
		var b: Guest = bodies[key]
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			continue
		var st: Dictionary = _st[key]
		var talk_to: bool = key == talking and keeper != null
		if talk_to and not st.arrived and not (b.rise and (b.walk == null or b.walk.rise < 1.0)):   # getting up: they finish first
			_attend(b, st, keeper, dt)
		elif not st.arrived:
			if keeper and keeper.global_position.distance_to(b.global_position) < 0.7:
				continue   # the keeper is in the way: wait, never walk through them
			if b.path.size() < 2 or b.path_walk(dt, SPEED * (1.3 if st.get("late", false) else 1.0)):
				b.rise = false
				_arrive(key)
			elif st.get("late", false) and _caught_up(key):
				st.late = false
			if st.has("leave") and Vector2(b.position.x - st.leave.x, b.position.z - st.leave.z).length() < 0.6:
				b.position.y = st.leave.y
			else:
				st.erase("leave")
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
		elif st.sit_k < 0.0:   # standing: face the way the place faces, and sway a little from foot to foot
			b.rotation.y += b._ang_diff(st.yaw, b.rotation.y) * minf(1.0, dt * 3.0)
			var t := Time.get_ticks_msec() * 0.001 + float(key.hash() % 100)
			b.torso.rotation.z = sin(t * 0.9) * 0.025
			_hello(key, b, st, keeper)
			TownIdle.tick(b, st.idle, dt, "browse" if String(st.to).ends_with("_door_out") else "stand", keeper)
		elif st.sit_k >= 1.0:
			_hello(key, b, st, keeper)
			TownIdle.tick(b, st.idle, dt, "sit", keeper)


## A regular the keeper has met says hello unasked as he comes close (once until he's gone off again).
const HELLOS := ["Evening!", "Hey there!", "Oh, hello again.", "Evening, neighbour.", "Nice to see you."]
func _hello(key: String, b: Guest, st: Dictionary, keeper: Node3D) -> void:
	if keeper == null or int(GameState.g.townMet.get(key, 0)) == 0:
		return
	var tk := b.to_local(keeper.global_position)
	if tk.length() > 15.0:
		st.hi = false
	elif tk.length() < 3.5 and tk.z > 0.3 and not st.get("hi", false):
		st.hi = true
		TownIdle.say(b, st.idle, HELLOS.pick_random(), 2.2)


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


## A house's dark windows lit (someone's home) or dark again: its WinDark surfaces take its own lit glass.
func _window(house: String, on: bool) -> void:
	if not _glass.has(house):
		_glass[house] = get_parent().find_child("Bld_%sMesh" % house, true, false)
	var mi := _glass[house] as MeshInstance3D
	if mi == null or mi.mesh == null:
		return
	var lit: Material = null
	for s in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(s)
		if m and m.resource_name == "ShopGlass":
			lit = m
	for s in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(s)
		if m and m.resource_name == "WinDark":
			mi.set_surface_override_material(s, lit if on else null)
