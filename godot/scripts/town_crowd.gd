class_name TownCrowd
extends Node3D
## The background crowd (town life PR 5): nameless walkers on short errands. town_life.gd adds it as `Crowd`. A walker
## appears at a doorstep 25-70 m from the keeper, out of view, walks to an errand spot (a shop window, inside an open shop,
## a free bench, the square, the bridge rail), lingers, walks to a house door and goes in. E gets a wave and a word.
## After midnight one person is out, walking a dog (road_people.glb's husky). Walkers count toward TownLife.CAP and give
## way first when it is full.

const NEAR := 25.0
const FAR := 70.0
const TICK := 0.25
const HELLOS := ["Evening.", "Hi.", "Howdy.", "Brr.", "Hello."]
const WAVE := 1.6          ## s
const DOG_AHEAD := 1.2     ## m along the walk, the dog trots in front

var live: Array[Guest] = []
var events: Array = []     ## the last spawns and frees: {what, dist, seen} (for debugging)
var _on := true
var _st := {}              ## walker -> {phase, spot, t, side, wave, label, sit_k, seat, sit_from, seat_h, leave, dog}
var _t := 0.0
var _n := 0


func _init() -> void:
	name = "Crowd"


## How many are out at sky hour `hour`.
static func target(hour: float) -> int:
	if hour < 20.0:
		return 8
	if hour < 22.0:
		return 5
	return 2 if hour < 24.0 else 1


func enable(on: bool) -> void:
	_on = on
	if not on:
		for w in live.duplicate():
			_free(w, "switched off")


func errand(w: Guest) -> Dictionary:
	var out: Dictionary = _st[w].spot.duplicate()
	if _st[w].has("dog"):
		out.dog = true
	return out


func _life() -> TownLife:
	return get_parent() as TownLife


## Where walkers run errands at `hour`: {name, pos (town space), yaw, pose, shop}. Shops only while open.
func spots(hour: float) -> Array:
	var out := []
	for n in TownPlaces.PLACES:
		var P: Dictionary = TownPlaces.PLACES[n]
		var s := {"name": n, "pos": P.pos, "yaw": P.yaw, "pose": "sit" if P.pose == "sit" else "stand", "shop": P.shop}
		if n.begins_with("bench_") or n == "square" or n == "bridge_rail" or n.ends_with("_door_in"):
			pass
		elif n.ends_with("_door_out") and P.shop != "gas":   # a window to browse, beside the door, not in it
			s.pos = _on_mesh(P.pos + Vector3(cos(P.yaw), 0, -sin(P.yaw)) * 1.2)
		else:
			continue
		if P.shop != "" and not TownPlaces.is_open(P.shop, hour):
			continue
		out.append(s)
	return out


func _on_mesh(p: Vector3) -> Vector3:
	var life := _life()
	return life.to_local(NavigationServer3D.map_get_closest_point(life.get_world_3d().navigation_map, life.to_global(p)))


## Someone else is there, headed there, or due there within the next game hour.
func _claimed(spot: Dictionary, me: Guest) -> bool:
	for w in live:
		if w != me and _st[w].spot.name == spot.name:
			return true
	var life := _life()
	var h := NightClock.sky_hour()
	for f in TownFolk.everyone():
		for ahead in [0.0, 0.5, 1.0]:
			if TownFolk.where(f, minf(h + ahead, 30.0), life.walk_hours).place == spot.name:
				return true
	return false


func _crowded(at: Vector3, me: Guest, r := 1.0) -> bool:
	for n in get_tree().get_nodes_in_group("townfolk"):
		if n != me and not n.is_queued_for_deletion() and (n as Node3D).global_position.distance_to(at) < r:
			return true
	return false


func _count() -> int:
	return get_tree().get_nodes_in_group("townfolk").filter(func(n): return not n.is_queued_for_deletion()).size()


## Make room under the cap: the farthest walker the keeper can't see goes. False if there is none.
func give_way() -> bool:
	var life := _life()
	var keeper := life._keeper()
	var best: Guest = null
	var far := -1.0
	for w in live:
		var d := keeper.global_position.distance_to(w.global_position)
		if d > far and life._hidden(w.global_position, keeper):
			best = w
			far = d
	if best == null:
		return false
	_free(best, "gave way")
	return true


func _process(dt: float) -> void:
	_t += dt
	if _t < TICK or not _on:
		return
	_t = 0.0
	var life := _life()
	var keeper := life._keeper()
	if keeper == null or NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) == 0:
		return
	var h := NightClock.sky_hour()
	for w in live.duplicate():
		var st: Dictionary = _st[w]
		var d := keeper.global_position.distance_to(w.global_position)
		if d > TownLife.FREE or (st.phase == "gone" and life._hidden(w.global_position, keeper)):
			_free(w, "went in" if st.phase == "gone" else "freed far")
		elif st.phase != "home" and st.phase != "gone":
			var shut: bool = st.spot.shop != "" and not TownPlaces.is_open(st.spot.shop, minf(h + 0.25, 30.0))
			if shut or (h >= TownPlaces.SHOPS_CLOSE and not st.has("dog")) or _claimed_by_folk(st.spot.name, h):
				_go_home(w)
	if _count() > TownLife.CAP:
		give_way()
		return
	var dogs := live.filter(func(w): return _st[w].has("dog")).size()
	if h >= TownPlaces.SHOPS_CLOSE:
		if dogs == 0 and _count() < TownLife.CAP:
			_spawn(keeper, true)
		return
	var walking := live.filter(func(w): return _st[w].phase != "home" and _st[w].phase != "gone")
	if live.size() < target(h) and _count() < TownLife.CAP:
		_spawn(keeper, false)
	elif walking.size() > target(h):
		_go_home(walking[0])


## A regular (or a clerk heading home) is on their way to this spot: it's theirs.
func _claimed_by_folk(spot: String, h: float) -> bool:
	var life := _life()
	for f in TownFolk.everyone():
		if TownFolk.where(f, h, life.walk_hours).place == spot:
			return true
	return false


func _spawn(keeper: Node3D, dog: bool) -> void:
	var life := _life()
	var h := NightClock.sky_hour()
	var from: Array = TownPlaces.PLACES.keys().filter(func(n: String):
		if not (n.begins_with("home_") or (n.ends_with("_door_out") and not n.begins_with("gas"))):
			return false
		var at := life.to_world(n)
		var d := keeper.global_position.distance_to(at)
		return d > NEAR and d < FAR and not life._seen(at) and not _crowded(at, null))
	if from.is_empty():
		return
	var start: String = from.pick_random()
	var spot := _pick_spot(null, life.to_world(start), h, dog)
	if spot.is_empty():
		return
	var w := Guest.new()
	_n += 1
	w.data = {"look": TownFolk.OUTFITS.pick_random(), "key": "crowd_%d" % _n, "name": "", "role": ""}
	add_child(w)
	w.build()
	w.prune()
	w.remove_from_group("guests")
	w.add_to_group("townfolk")
	w.add_to_group("walkers")
	w.stand_still()
	var use := Usable.new()
	use.label = func(): return "E: say hi"
	use.pick_height = 1.2
	use.used.connect(func(_p): greet(w))
	w.add_child(use)
	w.position = TownPlaces.PLACES[start].pos
	live.append(w)
	_st[w] = {"phase": "walk", "spot": spot, "t": 0.0, "wave": 0.0, "sit_k": -1.0}
	_walk(w, spot.pos)
	var n: Vector3 = w.path[1] - w.path[0] if w.path.size() > 1 else Vector3.FORWARD
	w.rotation.y = atan2(n.x, n.z)
	w.position.y = life._ground(w)
	if dog:
		_st[w].dog = _dog_for(w)
	_log("spawned", w.global_position)


func _pick_spot(me: Guest, at: Vector3, h: float, dog: bool) -> Dictionary:
	var life := _life()
	var ok := spots(h).filter(func(s):
		if dog and (s.pose == "sit" or String(s.name).ends_with("_door_in")):
			return false
		var d := at.distance_to(life.to_global(s.pos))
		return d > 4.0 and d < 60.0 and not _claimed(s, me) and not _crowded(life.to_global(s.pos), me))
	return {} if ok.is_empty() else ok.pick_random()


func _walk(w: Guest, to: Vector3) -> void:
	var life := _life()
	var st: Dictionary = _st[w]
	var p := [w.position]
	for q in life.path(w.global_position, life.to_global(to)):
		p.append(life.to_local(q))
	if p.size() < 2:
		p.append(to)
	w.path = p
	w.walk = null
	w.rise = st.sit_k >= 0.0
	w.rise_h = st.get("seat_h", 0.5)
	if w.rise:   # off the seat: keep this height until clear of the bench (the ground ray would find it)
		st.leave = w.position
	st.sit_k = -1.0


## To a house door within reach, and in.
func _go_home(w: Guest) -> void:
	var life := _life()
	var homes: Array = TownPlaces.PLACES.keys().filter(func(n: String): return n.begins_with("home_"))
	homes.sort_custom(func(a, b): return w.global_position.distance_to(life.to_world(a)) < w.global_position.distance_to(life.to_world(b)))
	var n: String = homes[randi() % 3]
	var P: Dictionary = TownPlaces.PLACES[n]
	_st[w].phase = "home"
	_st[w].spot = {"name": n, "pos": P.pos, "yaw": P.yaw, "pose": "stand", "shop": ""}
	_walk(w, P.pos)


func greet(w: Guest) -> void:
	if not _st.has(w) or _st[w].wave > 0.0:
		return
	_st[w].wave = WAVE
	var l := Label3D.new()
	l.text = HELLOS.pick_random()
	l.font = load(UiStyle.PIXEL)
	l.font_size = 40
	l.pixel_size = 0.004
	l.modulate = UiStyle.CREAM
	l.outline_size = 10
	l.outline_modulate = Color(0.1, 0.06, 0.04, 0.7)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 2.0
	w.add_child(l)
	_st[w].label = l


func _physics_process(dt: float) -> void:
	var life := _life()
	var keeper := life._keeper()
	for w in live.duplicate():
		var st: Dictionary = _st[w]
		if st.wave > 0.0:
			_wave(w, st, dt, keeper)
		elif st.phase == "walk" or st.phase == "home":
			_step(w, st, dt, keeper)
		elif st.phase == "linger":
			st.t -= dt
			if st.sit_k >= 0.0 and st.sit_k < 1.0:
				st.sit_k = minf(1.0, st.sit_k + dt / 0.8)
				var k: float = st.sit_k * st.sit_k * (3.0 - 2.0 * st.sit_k)
				w.position = st.sit_from.lerp(st.seat, k)
				w.pose_sit_blend(k, st.seat_h)
			elif st.sit_k < 0.0:
				w.rotation.y += w._ang_diff(st.spot.yaw, w.rotation.y) * minf(1.0, dt * 3.0)
				w.torso.rotation.z = sin(Time.get_ticks_msec() * 0.0009 + w.get_instance_id() % 100) * 0.025
			if st.t <= 0.0:
				if st.has("dog"):
					var next := _pick_spot(w, w.global_position, NightClock.sky_hour(), true)
					if not next.is_empty():
						st.spot = next
						st.phase = "walk"
						_walk(w, next.pos)
				else:
					_go_home(w)
		elif st.phase == "gone":   # at the door but in view: after a while, on to another door
			st.t -= dt
			if st.t <= 0.0:
				_go_home(w)
		if st.has("dog"):
			_tick_dog(w, st.dog, dt)


func _step(w: Guest, st: Dictionary, dt: float, keeper: Node3D) -> void:
	if keeper and keeper.global_position.distance_to(w.global_position) < 0.7:
		return   # the keeper is in the way: wait
	# keep right of anyone close in front, so two walkers on one line pass instead of through each other
	var side := 0.0
	for n in get_tree().get_nodes_in_group("townfolk"):
		var to := w.to_local((n as Node3D).global_position)
		if n != w and to.z > -0.2 and to.z < 1.4 and absf(to.x) < 0.6:
			side = -0.3
	w.person.position.x = move_toward(w.person.position.x, side, dt * 0.6)
	var done := w.path_walk(dt)
	if st.has("leave") and Vector2(w.position.x - st.leave.x, w.position.z - st.leave.z).length() < 0.6:
		w.position.y = st.leave.y
	else:
		st.erase("leave")
		w.position.y = _life()._ground(w)
	if done:
		w.rise = false
		w.person.position.x = 0.0
		_arrive(w, st)


func _arrive(w: Guest, st: Dictionary) -> void:
	if st.phase == "home":
		st.phase = "gone"
		st.t = 8.0
		return
	st.phase = "linger"
	st.t = randf_range(20.0, 60.0)
	if st.spot.pose != "sit":
		return
	var life := _life()
	var seat := life._find_seat(st.spot.name)
	if seat[1] > 0.0:
		w.rotation.y = st.spot.yaw
		st.merge({"sit_k": 0.0, "seat_h": seat[1], "sit_from": w.position,
			"seat": seat[0] + Vector3(0, w.position.y - TownPlaces.PLACES[st.spot.name].pos.y, 0)}, true)


## Stop, turn to the keeper and wave (road_people.gd's wave).
func _wave(w: Guest, st: Dictionary, dt: float, keeper: Node3D) -> void:
	st.wave -= dt
	var t := Time.get_ticks_msec() * 0.001
	if st.sit_k < 0.0 and keeper:
		var to := to_local(keeper.global_position) - w.position
		w.rotation.y += w._ang_diff(atan2(to.x, to.z), w.rotation.y) * minf(1.0, dt * 4.0)
		for l in w.legs:
			l.rotation.x = move_toward(l.rotation.x, 0.0, dt * 2.0)
		for k in w.knees:
			k.rotation.x = move_toward(k.rotation.x, 0.03, dt * 2.0)
	w.arms[1].rotation = Vector3(-0.2, 0.0, -(2.55 + 0.25 * sin(t * 9.0)))
	w.elbows[1].rotation = Vector3(-0.35, 0.0, -0.25 * sin(t * 9.0 + 0.6))
	if st.wave <= 0.0:
		st.label.queue_free()
		w.arms[1].rotation = Vector3(0, 0, -0.07)
		w.elbows[1].rotation = Vector3(-0.15, 0, 0)
		if st.sit_k >= 1.0:
			w.pose_sit_blend(1.0, st.seat_h)


func _dog_for(w: Guest) -> Dictionary:
	var g: Node = RoadPeople.GEAR.instantiate()
	var d: Node3D = g.get_node("Animal_dog")
	g.remove_child(d)
	g.free()
	d.transform = Transform3D.IDENTITY
	add_child(d)
	var u := {"legs": [], "ph": 0.0, "body": d.get_node("Body"), "head": d.get_node("Body/Head")}
	for k in ["LegFL", "LegFR", "LegBL", "LegBR"]:
		u.legs.append(d.get_node("Body/" + k))
	for n in [u.body, u.head] + u.legs:
		(n as Node3D).rotation_order = EULER_ORDER_XYZ
	u["leg"] = (u.legs[0].position.y + u.legs[2].position.y) / 2.0
	var rope := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.007
	cyl.bottom_radius = 0.007
	cyl.height = 1.0
	cyl.radial_segments = 5
	cyl.rings = 1
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#8E2B24")
	cyl.material = m
	rope.mesh = cyl
	rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rope)
	d.position = w.position + w.basis.x.normalized() * 0.55
	d.rotation.y = w.rotation.y
	return {"node": d, "u": u, "rope": rope, "collar": d.get_node("Body/Head/Collar"), "y": w.position.y}


## The dog trots ahead along the walk, or waits at the walker's side; the leash from the mitten to its collar.
func _tick_dog(w: Guest, dog: Dictionary, dt: float) -> void:
	var st: Dictionary = _st[w]
	var d: Node3D = dog.node
	var want := w.position + w.basis.x.normalized() * 0.55
	if (st.phase == "walk" or st.phase == "home") and w.walk and w.walk.total - w.walk.s > DOG_AHEAD:
		want = w._along(w.walk, w.walk.s + DOG_AHEAD)
	var to := Vector3(want.x - d.position.x, 0, want.z - d.position.z)
	var vel := minf(to.length() * 2.0, 2.0) if to.length() > 0.08 else 0.0
	if vel > 0.0:
		d.position += to.normalized() * minf(vel * dt, to.length())
		d.rotation.y = lerp_angle(d.rotation.y, atan2(to.x, to.z), 1.0 - pow(0.02, dt))
	var p := to_global(Vector3(d.position.x, w.position.y, d.position.z))
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.6, p - Vector3.UP))
	d.position.y = to_local(hit.position).y if hit else w.position.y
	RoadWildlife._gait(dog.u, dt, vel)
	var a: Vector3 = (w.elbows[1] as Node3D).global_transform * RoadPeople.HAND
	var b: Vector3 = (dog.collar as Node3D).global_position
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	(dog.rope as MeshInstance3D).global_transform = Transform3D(Basis(x, y * maxf(a.distance_to(b), 0.001), x.cross(y)), (a + b) / 2.0)


func _free(w: Guest, what: String) -> void:
	_log(what, w.global_position)
	var st: Dictionary = _st[w]
	if st.has("dog"):
		st.dog.node.queue_free()
		st.dog.rope.queue_free()
	_st.erase(w)
	live.erase(w)
	w.queue_free()


func _log(what: String, at: Vector3) -> void:
	var keeper := _life()._keeper()
	events.append({"what": what, "dist": keeper.global_position.distance_to(at) if keeper else 0.0, "seen": _life()._seen(at)})
	if events.size() > 64:
		events.pop_front()
