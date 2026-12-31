class_name TownCrowd
extends Node3D
## The background crowd (town life PR 5): nameless walkers on short errands. town_life.gd adds it as `Crowd`. They are a
## fixed cast (TownFolk.CAST, one per look), each with a house and hours; nobody is out twice. One leaves home (or, with
## their door too near, far or in view, is met on the way) 25-70 m from the keeper, out of view, walks to an errand spot (a shop window, inside an open shop,
## a free bench, the square, the bridge rail), lingers, walks home and goes in. E gets a wave and a word.
## After midnight one person is out, walking a dog (road_people.glb's husky). Walkers count toward TownLife.CAP and give
## way first when it is full.
## Life (2026-12-13): each walks at their own pace; some go out in pairs, side by side, and chat when they stop; a walker
## passing someone stood about may stop for a chat; at a spot they keep a small routine (TownIdle); they glance at the
## keeper, sometimes say hello unasked, and step round him instead of stopping dead.

const NEAR := 25.0
const FAR := 70.0
const TICK := 0.25
var _halfway := false   ## those out have been looked at, whoever comes out next has not
const HELLOS := ["Evening.", "Hi.", "Howdy.", "Brr.", "Hello."]
const WAVE := 1.6          ## s
const DOG_AHEAD := 1.2     ## m along the walk, the dog trots in front
const PAIRS := 0.35        ## of the walkers who set out, this share bring someone along
const CHAT := 0.5          ## a walker passing someone stood about (once each) stops for a chat this often
const SIDE := 0.62         ## m between a pair walking side by side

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
		return 12
	if hour < 22.0:
		return 8
	return 3 if hour < 24.0 else 1


## `target`, thinned by a storm and by the Crowds setting.
func wanted(hour: float) -> int:
	return ceili(target(hour) * Quality.crowd() * (0.5 if _life().stormy() else 1.0))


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
var _browse := {}   ## place -> where a window shopper stands, found once

func spots(hour: float) -> Array:
	var out := []
	var storm := _life().stormy()
	for n in TownPlaces.PLACES:
		var P: Dictionary = TownPlaces.PLACES[n]
		var s := {"name": n, "pos": P.pos, "yaw": P.yaw, "pose": "sit" if P.pose == "sit" else "stand", "shop": P.shop}
		if n.begins_with("bench_") or n == "square" or n == "bridge_rail":
			pass
		elif n.ends_with("_door_in"):   # at the shelves to one side, their back to the way in: they stood in the doorway and stared at the till (Christian, 2026-12-27)
			if browse(n).is_empty():
				continue
			s.pos = _browse[n].pos
			s.yaw = _browse[n].yaw
		elif n.begins_with("listen_"):   # round the bandstand, while there is something to hear
			if not _life().busker.playing():
				continue
		elif n.ends_with("_door_out") and P.shop != "gas":   # a window to browse, beside the door, not in it
			s.pos = browse(n).pos
		else:
			continue
		if P.shop != "" and not TownPlaces.is_open(P.shop, hour):
			continue
		if storm and (s.pose == "sit" or n == "bridge_rail"):
			continue
		out.append(s)
	return out


## Where one looks at the shelves behind the door `n`, or in at the window beside it; found once, {} where there is no room. Every
## door's in one go was a 16 ms frame: TownLife.routes_ahead asks for them one by one on the drive in.
func browse(n: String) -> Dictionary:
	if not _browse.has(n):
		var P: Dictionary = TownPlaces.PLACES[n]
		if n.ends_with("_door_in"):
			_browse[n] = _aside(P)
		elif n.ends_with("_door_out"):
			_browse[n] = {"pos": _on_mesh(P.pos + Vector3(cos(P.yaw), 0, -sin(P.yaw)) * 1.2)}
		else:
			return {}
	return _browse[n]


## A spot in the shop well off the line from its door to its counter, facing the side wall: {pos, yaw}, {} where there is no room for one.
func _aside(P: Dictionary) -> Dictionary:
	var ahead := Vector3(sin(P.yaw), 0, cos(P.yaw))
	for side in [1.0, -1.0]:
		var out: Vector3 = Vector3(ahead.z, 0, -ahead.x) * side
		for far in [2.0, 1.6, 1.3]:
			var p := _on_mesh(P.pos + out * far + ahead * 0.5)
			var d: Vector3 = p - P.pos
			if absf(d.y) < 0.3 and d.dot(out) > 1.0 and d.dot(ahead) > 0.1:
				return {"pos": p, "yaw": atan2(out.x, out.z)}
	return {}


func _on_mesh(p: Vector3) -> Vector3:
	return _life().on_walk(p)


## The spots someone else is at, headed to, or due at within the next game hour: name -> true.
func _claimed(me: Guest) -> Dictionary:
	var out := {}
	for w in live:
		if w != me:
			out[_st[w].spot.name] = true
	var life := _life()
	var h := NightClock.sky_hour()
	for f in TownFolk.everyone():
		for ahead in [0.0, 0.5, 1.0]:
			out[TownFolk.where(f, minf(h + ahead, 30.0), life.walk_hours).place] = true
	return out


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


func _ready() -> void:
	TownLife.drive(self)
	Hands.clone_item("Animal_dog").free()   # packed while the town loads: the first dog out was a 15 ms frame


func _process(dt: float) -> void:
	if not TownLife.by_tick:
		_people(minf(dt, 0.1))
	_t += dt
	if _t < TICK or not _on or not Paced.turn(_t - TICK):
		return
	_halfway = not _halfway and not TownLife.by_tick   # who comes out next is looked at on another frame
	_t = TICK if _halfway else 0.0
	var life := _life()
	var keeper := life._keeper()
	if keeper == null or NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) == 0:
		return
	var h := NightClock.sky_hour()
	for w in live.duplicate() if _halfway or TownLife.by_tick else []:
		if not _st.has(w):
			continue   # freed with the one they came out with
		var st: Dictionary = _st[w]
		if st.phase == "follow":
			continue   # the one they're with decides
		var d := keeper.global_position.distance_to(w.global_position)
		if d > TownLife.FREE or (st.phase == "gone" and life._hidden(w.global_position, keeper)):
			_free(w, "went in" if st.phase == "gone" else "freed far")
		elif st.phase != "home" and st.phase != "gone":
			var shut: bool = st.spot.shop != "" and not TownPlaces.is_open(st.spot.shop, minf(h + 0.25, 30.0))
			if shut or (h >= TownPlaces.SHOPS_CLOSE and not st.has("dog")) or h >= TownFolk.CAST[w.data.cast].bed or _claimed_by_folk(st.spot.name, h):
				_go_home(w)
	if _halfway:
		return
	if _count() > TownLife.CAP:
		give_way()
		return
	var dogs := live.filter(func(w): return _st[w].has("dog")).size()
	if h >= TownPlaces.SHOPS_CLOSE:
		if dogs == 0 and _count() < TownLife.CAP:
			_spawn(keeper, true)
		return
	var walking := live.filter(func(w): return not _st[w].phase in ["home", "gone", "follow"])
	if live.size() < wanted(h) and _count() < TownLife.CAP:
		_spawn(keeper, false)
	elif walking.size() > wanted(h):
		_go_home(walking[0])


## A regular (or a clerk heading home) is on their way to this spot: it's theirs.
func _claimed_by_folk(spot: String, h: float) -> bool:
	var life := _life()
	for f in TownFolk.everyone():
		if TownFolk.where(f, h, life.walk_hours).place == spot:
			return true
	return false


## Cast members not out and up at `h`, shuffled.
func _free_cast(h: float) -> Array:
	var out := live.map(func(w): return w.data.cast)
	var free := range(TownFolk.CAST.size()).filter(func(i): return not out.has(i) and h >= TownFolk.CAST[i].up and h < TownFolk.CAST[i].bed)
	free.shuffle()
	return free


## The cast not out are at home, for TownLife.at_home.
func add_home(homes: Dictionary, h: float) -> void:
	var out := live.map(func(w): return w.data.cast)
	for i in TownFolk.CAST.size():
		if out.has(i):
			continue
		var c: Dictionary = TownFolk.CAST[i]
		var a := "bed" if h < c.up or h >= c.bed else ("up" if h < c.up + 0.25 else ("breakfast" if h < c.up + 0.75 else "home"))
		homes.get_or_add(c.home, []).append({"key": "cast_%d" % i, "asleep": a == "bed", "doing": a})


## Somewhere a walker can turn up: in the keeper's band, out of view, on the walk and clear of others.
func _can_appear(at: Vector3, keeper: Node3D) -> bool:
	var d := keeper.global_position.distance_to(at)
	return d > NEAR and d < FAR and not _life()._seen(at) and not _crowded(at, null)


var _going := {}   ## the walk _on_the_way is part of the way along: {p, i, k}, 2 ms in one go

## The first point of the walk from `home` to `to` where a walker can turn up, or Vector3.INF.
func _on_the_way(home: Vector3, to: Vector3, keeper: Node3D) -> Vector3:
	var life := _life()
	var p: PackedVector3Array = life.path(home, to) if _going.is_empty() else _going.p
	var at := [_going.get("i", 1), _going.get("k", 0)]
	_going = {}
	_way = []
	var t0 := Time.get_ticks_usec()
	for i in range(at[0], p.size()):
		var n := ceili(p[i - 1].distance_to(p[i]))
		for k in range(at[1] if i == at[0] else 0, n):
			if not TownLife.by_tick and Time.get_ticks_usec() - t0 > 500:
				_going = {"p": p, "i": i, "k": k}
				return Vector3.INF
			var q := p[i - 1].lerp(p[i], float(k) / n)
			if _can_appear(q, keeper) and _on_mesh(life.to_local(q)).distance_to(life.to_local(q)) < 0.3:
				_way = Array(p.slice(i)).map(life.to_local)
				return q
	return Vector3.INF


var _try := 0
var _way := []       ## the rest of the walk from where _on_the_way found room, town space
var _plan := {}      ## who is to come out next and where to, while a thread looks for the route: {cast, home, door, to}

func _spawn(keeper: Node3D, dog: bool) -> void:
	var life := _life()
	var h := NightClock.sky_hour()
	var free := _free_cast(h)
	if free.is_empty():
		return
	# those whose own door will do first, then a few others, met on their way from home; one a look (TICK): four at once,
	# each with its routes, froze the drive into town for 30 ms a time
	_way = []
	var at_door := free.filter(func(i): return _can_appear(life.to_world(TownFolk.CAST[i].home), keeper))
	var cast := -1
	var start := Vector3.ZERO
	var spot := {}
	var order := (at_door + free.filter(func(i): return not at_door.has(i))).slice(0, 4)
	if not _plan.is_empty() and (_plan.dog != dog or not free.has(_plan.cast)):
		_plan = {}
		_going = {}
	if _plan.is_empty():
		_try += 1
	for i in [order[_try % order.size()] if _plan.is_empty() else _plan.cast]:
		if not Guest.ready(TownFolk.OUTFITS[i]):
			return
		var home := life.to_world(TownFolk.CAST[i].home)
		var door: bool = at_door.has(i)
		var to: Dictionary = _pick_spot(null, home if door else keeper.global_position, h, dog) if _plan.is_empty() else _plan.to
		if to.is_empty():
			continue
		var plan := _plan
		if not plan.has("other") and _going.is_empty() and not life.ask(home, life.to_global(to.pos)):   # come back next look, the route is on its way
			_plan = {"cast": i, "to": to, "dog": dog}
			return
		_plan = {}
		var from := home if door else (Vector3.INF if plan.has("other") else _on_the_way(home, life.to_global(to.pos), keeper))
		if not _going.is_empty():   # more of the way to look at, on the next frame
			_plan = {"cast": i, "to": to, "dog": dog}
			_t = TICK
			return
		if from == Vector3.INF:   # their way from home is all in view: met between two errands instead
			var other: Vector3 = plan.other if plan.has("other") else life.to_global(spots(h).pick_random().pos)
			if _going.is_empty() and not life.ask(other, life.to_global(to.pos)):
				_plan = {"cast": i, "to": to, "dog": dog, "other": other}
				return
			from = _on_the_way(other, life.to_global(to.pos), keeper)
			if not _going.is_empty():
				_plan = {"cast": i, "to": to, "dog": dog, "other": other}
				_t = TICK
				return
		if from == Vector3.INF:
			continue
		cast = i
		start = from
		spot = to
		break
	if cast < 0:
		return
	var w := _body(cast)
	w.position = life.to_local(start)
	live.append(w)
	_st[w] = {"phase": "walk", "spot": spot, "t": 0.0, "wave": 0.0, "sit_k": -1.0, "speed": randf_range(0.72, 1.12), "idle": TownIdle.fresh()}
	_walk(w, spot.pos, _way)
	var n: Vector3 = w.path[1] - w.path[0] if w.path.size() > 1 else Vector3.FORWARD
	w.rotation.y = atan2(n.x, n.z)
	w.position.y = life._ground(w)
	if dog:
		_st[w].dog = _dog_for(w)
	_log("spawned", w.global_position)
	if not dog and randf() < PAIRS and live.size() < wanted(h) and _count() < TownLife.CAP:
		_spawn_mate(w)


## A cast member's body: their outfit, the town groups, E to say hi.
func _body(cast := 0) -> Guest:
	_n += 1
	var w := Guest.come({"look": TownFolk.OUTFITS[cast], "key": "crowd_%d" % _n, "name": "", "role": "", "cast": cast}, self)
	w.remove_from_group("guests")
	w.add_to_group("townfolk")
	w.add_to_group("walkers")
	w.stand_still()
	var use := Usable.new()
	use.label = func(): return "E: say hi"
	use.pick_height = 1.2
	use.used.connect(func(_p): greet(w))
	w.add_child(use)
	return w


## Someone from `lead`'s house walking with them, at their side: they go where `lead` goes, and chat when `lead` stops.
func _spawn_mate(lead: Guest) -> void:
	var home: String = TownFolk.CAST[lead.data.cast].home
	var mates := _free_cast(NightClock.sky_hour()).filter(func(i): return TownFolk.CAST[i].home == home and Guest.ready(TownFolk.OUTFITS[i]))
	if mates.is_empty():
		return
	var m := _body(mates[0])
	var side := 1.0 if randf() < 0.5 and not String(_st[lead].spot.name).ends_with("_door_in") else -1.0   # a shopper's bag goes in the left hand
	m.position = _on_mesh(lead.position + lead.basis.x.normalized() * side * SIDE)
	m.rotation.y = lead.rotation.y
	m.position.y = _life()._ground(m)
	live.append(m)
	_st[m] = {"phase": "follow", "lead": lead, "side": side, "spot": {"name": "", "shop": ""}, "t": 0.0, "wave": 0.0,
		"sit_k": -1.0, "W": {"ph": randf() * TAU}, "idle": TownIdle.fresh()}
	_st[lead].mate = m
	_st[lead].speed = minf(_st[lead].speed, 0.85)   # two together stroll
	_log("spawned", m.global_position)


func _pick_spot(me: Guest, at: Vector3, h: float, dog: bool) -> Dictionary:
	var life := _life()
	var taken := _claimed(me)
	var ok := spots(h).filter(func(s):
		if dog and (s.pose == "sit" or String(s.name).ends_with("_door_in")):
			return false
		var d := at.distance_to(life.to_global(s.pos))
		return d > 4.0 and d < 60.0 and not taken.has(s.name) and not _crowded(life.to_global(s.pos), me))
	var hear := ok.filter(func(s): return String(s.name).begins_with("listen_"))
	return {} if ok.is_empty() else (hear if hear and randf() < 0.5 else ok).pick_random()


func _walk(w: Guest, to: Vector3, way := []) -> void:
	var life := _life()
	var st: Dictionary = _st[w]
	var p := [w.position]
	p.append_array(way if way else Array(life.path(w.global_position, life.to_global(to))).map(life.to_local))
	if p.size() < 2:
		p.append(to)
	w.path = p
	w.walk = null
	w.rise = st.sit_k >= 0.0
	w.rise_h = st.get("seat_h", 0.5)
	if w.rise:   # off the seat: keep this height until clear of the bench (the ground ray would find it)
		st.leave = w.position
	st.sit_k = -1.0


## Home, and in.
func _go_home(w: Guest) -> void:
	var n: String = TownFolk.CAST[w.data.cast].home
	var P: Dictionary = TownPlaces.PLACES[n]
	_unlink(w)
	if _st[w].phase == "linger" and String(_st[w].spot.name).ends_with("_door_in"):   # out of a shop with their shopping
		TownHold.give(w, _st[w].idle, "bag")
	_st[w].phase = "home"
	_st[w].spot = {"name": n, "pos": P.pos, "yaw": P.yaw, "pose": "stand", "shop": ""}
	_walk(w, P.pos)


func greet(w: Guest) -> void:
	if not _st.has(w) or _st[w].wave > 0.0:
		return
	_st[w].wave = WAVE
	_st[w].hi = true
	TownIdle.say(w, _st[w].idle, HELLOS.pick_random(), WAVE)


func _physics_process(dt: float) -> void:
	_people(dt)


func _people(tick: float) -> void:
	var life := _life()
	var keeper := life._keeper()
	var about := live.filter(func(w): return is_instance_valid(w) and w.global_position.distance_to(keeper.global_position) < 24.0).size() if keeper else 0
	if about > 1 and not Sfx._roofed:
		Sfx.hold("street", minf(about / 8.0, 1.0) * 0.7)
	for w in live.duplicate():
		if not _st.has(w):
			continue   # freed with the one they came out with
		var st: Dictionary = _st[w]
		var dt: float = st.get("since", randf() * 0.05) + tick   # out of view they move a few ticks at a time (TripoSkin.rest)
		st.since = dt
		if TripoSkin.waits(w, dt):
			continue
		st.since = 0.0
		var dodge := life.react.dodge(w, st, dt) if st.sit_k < 0.0 and not w.rise else 0
		if dodge == 2 and st.phase in ["walk", "home", "chat_go"] and not w.path.is_empty():
			_walk(w, w.path[-1])
		if dodge == 1:
			TownIdle.tick(w, st.idle, dt, "walk", keeper)
		elif st.wave > 0.0:
			_wave(w, st, dt, keeper)
		elif st.phase == "follow":
			_follow(w, st, dt, keeper)
		elif st.phase in ["walk", "home", "chat_go"] and life.react.kerb(w, st, dt):
			TownIdle.tick(w, st.idle, dt, "stand", keeper)
		elif st.phase == "walk" or st.phase == "home" or st.phase == "chat_go":
			_step(w, st, dt, keeper)
			if _st.has(w):
				TownIdle.tick(w, st.idle, dt, "walk", keeper)
		elif st.phase == "chat":
			st.t -= dt
			var o = st.get("with")
			if o == null or not is_instance_valid(o) or st.t <= 0.0:
				_end_chat(w)
			else:
				_face(w, (o as Node3D).position, dt)
				_life().steer(w, st, dt, keeper, false, o)
				w.torso.rotation.z = sin(Time.get_ticks_msec() * 0.0009 + w.get_instance_id() % 100) * 0.025
				TownIdle.tick(w, st.idle, dt, "chat", keeper, o)
		elif st.phase == "linger":
			if not st.has("with"):
				st.t -= dt   # nobody leaves mid-chat
			var mate = st.get("with", st.get("mate"))
			if mate == null and String(st.spot.name).begins_with("listen_"):
				mate = _life().busker.body
				st.idle.do = "listen"   # they came for the music, not to talk
				st.idle.left = 1.0
			if st.sit_k >= 0.0 and st.sit_k < 1.0:
				st.sit_k = minf(1.0, st.sit_k + dt / 0.8)
				var k: float = st.sit_k * st.sit_k * (3.0 - 2.0 * st.sit_k)
				w.position = st.sit_from.lerp(st.seat, k)
				w.pose_sit_blend(k, st.seat_h)
			elif st.sit_k < 0.0:
				w.rotation.y += w._ang_diff(st.spot.yaw, w.rotation.y) * minf(1.0, dt * 3.0)
				w.torso.rotation.z = sin(Time.get_ticks_msec() * 0.0009 + w.get_instance_id() % 100) * 0.025
				_life().steer(w, st, dt, keeper, false, mate if mate and is_instance_valid(mate) else null)
				var mode := "browse" if String(st.spot.name).ends_with("_door_out") else "stand"
				TownIdle.tick(w, st.idle, dt, "chat" if mate and is_instance_valid(mate) else mode, keeper, mate if mate and is_instance_valid(mate) else null)
			else:
				TownIdle.tick(w, st.idle, dt, "sit", keeper)
			if st.t <= 0.0:
				if st.has("dog"):
					var next := _pick_spot(w, w.global_position, NightClock.sky_hour(), true)
					if not next.is_empty():
						st.spot = next
						st.phase = "walk"
						_walk(w, next.pos)
				else:
					_go_home(w)
		if st.has("dog"):
			_tick_dog(w, st.dog, dt)


func _step(w: Guest, st: Dictionary, dt: float, keeper: Node3D) -> void:
	var speed: float = st.get("speed", 0.9) * (1.0 + 0.25 * TownIdle.wind)
	if keeper:
		var tk := w.to_local(keeper.global_position)
		var d := Vector2(tk.x, tk.z).length()
		if d < 0.7:   # the keeper is right in the way: wait, and after a while say so
			st.blocked = st.get("blocked", 0.0) + dt
			if st.blocked > 2.5 and not st.get("excused", false):
				st.excused = true
				TownIdle.say(w, st.idle, "Excuse me.", 1.8)
			w.pause(dt)
			return
		st.blocked = 0.0
		if tk.z > 0.0 and tk.z < 2.2 and absf(tk.x) < 0.8:   # the keeper ahead: slow (TownLife.steer steps round him)
			speed *= 0.7
		if d < 3.0 and tk.z > 0.3 and not st.get("hi", false):
			st.hi = true
			if randf() < 0.4:
				TownIdle.say(w, st.idle, HELLOS.pick_random(), 2.0)
	if st.phase == "chat_go":
		var o = st.get("with")
		if o == null or not is_instance_valid(o):
			_end_chat(w)
			return
	elif st.phase == "walk" and not st.has("dog") and not st.has("mate") and not st.has("chatted"):
		for o in live:
			var so: Dictionary = _st.get(o, {})
			if o != w and so.get("phase") == "linger" and so.sit_k < 0.0 and not (so.has("dog") or so.has("mate") or so.has("with")) \
					and o.position.distance_to(w.position) < 3.5:
				st.chatted = true
				if randf() < CHAT:
					_start_chat(w, o)
					return
				break
	var y := w.position.y
	var done := w.path_walk(dt, speed * _room_ahead(w, st.get("mate"), _life().around(w, st, 0.0)))
	if st.has("leave") and Vector2(w.position.x - st.leave.x, w.position.z - st.leave.z).length() < 0.6:
		w.position.y = st.leave.y
	else:
		st.erase("leave")
		w.position.y = y   # path_walk leaves them at 0: steer looks for walkable ground near their feet
		_life().steer(w, st, dt, keeper, true, st.get("mate"))
		w.position.y = _life()._ground(w)
	if done:
		w.rise = false
		_arrive(w, st)


## How much of their pace `w` can keep behind someone walking the same way, 0 to 1: they drop back instead of walking inside
## them. TownLife.steer only sidesteps, and never on a crossing, so two at nearly the same pace stayed merged for seconds.
func _room_ahead(w: Guest, mate: Node3D, near: Array) -> float:
	var fwd := Vector3(sin(w.rotation.y), 0, cos(w.rotation.y))
	var room := 1.0
	var here := w.global_position
	for o in near:
		if o == w or o == mate or not o is Guest or here.distance_squared_to(o.global_position) > 4.0 or o.is_queued_for_deletion():
			continue
		var mover = _st[o].lead if _st.has(o) and _st[o].has("lead") else o   # one of a pair goes at the other's pace
		if not is_instance_valid(mover) or mover.walk == null or mover.walk.v < 0.1:
			continue   # stood about: walk on round them
		var theirs := Vector3(sin(o.rotation.y), 0, cos(o.rotation.y))
		if fwd.dot(theirs) < 0.75:
			continue
		var way := (fwd + theirs).normalized()   # the same for both, so only one of them is behind
		var d: Vector3 = to_local(o.global_position) - w.position
		d.y = 0.0
		var ahead: float = d.dot(way)
		if ahead > 0.0 and ahead < 1.1 and (d - way * ahead).length() < 0.5:
			room = minf(room, clampf((ahead - 0.5) / 0.6, 0.0, 1.0))
	return room


func _arrive(w: Guest, st: Dictionary) -> void:
	if st.phase == "chat_go":
		st.phase = "chat"
		st.t = randf_range(10.0, 20.0)
		return
	if st.phase == "home":
		st.phase = "gone"   # at their own door: freed once out of view (they stand there while watched)
		return
	st.phase = "linger"
	st.t = randf_range(20.0, 60.0)
	if w.data.has("cast"):
		_life().ask(w.global_position, _life().to_world(TownFolk.CAST[w.data.cast].home))   # the way home, for when they go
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
		w.stand(dt)
	w.arms[1].rotation = Vector3(-0.2, 0.0, -(2.55 + 0.25 * sin(t * 9.0)))
	w.elbows[1].rotation = Vector3(-0.35, 0.0, -0.25 * sin(t * 9.0 + 0.6))
	if st.wave <= 0.0:
		w.arms[1].rotation = Vector3(0, 0, -0.07)
		w.elbows[1].rotation = Vector3(-0.15, 0, 0)
		if st.sit_k >= 1.0:
			w.pose_sit_blend(1.0, st.seat_h)


func _dog_for(w: Guest) -> Dictionary:
	var d := Hands.clone_item("Animal_dog")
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
	var a: Vector3 = (w.elbows[1] as Node3D).global_transform * w.hand_offs[1]
	var b: Vector3 = (dog.collar as Node3D).global_position
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	(dog.rope as MeshInstance3D).global_transform = Transform3D(Basis(x, y * maxf(a.distance_to(b), 0.001), x.cross(y)), (a + b) / 2.0)


func _free(w: Guest, what: String) -> void:
	if not _st.has(w):
		return
	_log(what, w.global_position)
	var st: Dictionary = _st[w]
	if st.has("dog"):
		st.dog.node.queue_free()
		st.dog.rope.queue_free()
	_unlink(w)
	_st.erase(w)
	live.erase(w)
	w.queue_free()
	var mate = st.get("mate")
	if mate and is_instance_valid(mate):
		_free(mate, what)   # they go together
	var lead = st.get("lead")
	if lead and is_instance_valid(lead) and _st.has(lead):
		_st[lead].erase("mate")


## Stop and chat with `o`, stood about: walk up to a step from them, and they turn to talk (and stay till it's done).
func _start_chat(w: Guest, o: Guest) -> void:
	var st: Dictionary = _st[w]
	st.phase = "chat_go"
	st.with = o
	_st[o].with = w
	var away := w.position - o.position
	away.y = 0.0
	_walk(w, _on_mesh(o.position + (away.normalized() if away.length() > 0.01 else Vector3.FORWARD) * 1.0))


func _end_chat(w: Guest) -> void:
	var st: Dictionary = _st[w]
	_unlink(w)
	st.phase = "walk"
	_walk(w, st.spot.pos)


## Out of a chat, on both sides: the one stood about stays on a little, then goes about their business.
func _unlink(w: Guest) -> void:
	var st: Dictionary = _st[w]
	var o = st.get("with")
	st.erase("with")
	if o and is_instance_valid(o) and _st.has(o) and _st[o].get("with") == w:
		_st[o].erase("with")
		_st[o].t = minf(_st[o].t, randf_range(3.0, 10.0))


func _face(w: Guest, p: Vector3, dt: float) -> void:
	var to := p - w.position
	if Vector2(to.x, to.z).length() > 0.05:
		w.rotation.y += w._ang_diff(atan2(to.x, to.z), w.rotation.y) * minf(1.0, dt * 3.0)


## A walker at `lead`'s side: beside them on the walk (kept on the navmesh), turned to them to chat when they stop.
func _follow(m: Guest, st: Dictionary, dt: float, keeper: Node3D) -> void:
	var L = st.lead
	if L == null or not is_instance_valid(L) or not _st.has(L):
		return
	var ls: Dictionary = _st[L]
	var x: Vector3 = L.basis.x.normalized()
	var want: Vector3 = L.position + x * st.side * SIDE
	if ls.phase == "linger" and ls.sit_k >= 0.0:   # on a bench: stand at its end, a step out in front
		want = L.position + x * st.side * 0.8 + L.basis.z.normalized() * 0.5
	var others := 0
	for n in get_tree().get_nodes_in_group("townfolk"):   # room for anyone else in the way, at the side
		if n != m and n != L and (n as Node3D).global_position.distance_to(to_global(want)) < TownLife.SPACE:
			others += 1
	if others > 0:
		want = L.position + x * st.side * SIDE - L.basis.z.normalized() * 0.7   # drop in behind
	var snap := _on_mesh(want)
	if Vector2(snap.x - want.x, snap.z - want.z).length() < 0.25:   # on a crossing or the bridge: alongside, unsnapped
		want = snap
	var before := m.position
	m.position = m.position.lerp(want, 1.0 - exp(-dt * 6.0))
	var v := Vector2(m.position.x - before.x, m.position.z - before.z).length() / maxf(dt, 0.0001)
	var lv: float = L.walk.v if L.walk and ls.phase in ["walk", "home", "chat_go"] else 0.0
	if lv > 0.08 or v > 0.15:
		m.rotation.y += m._ang_diff(L.rotation.y, m.rotation.y) * minf(1.0, dt * 6.0)
		m.gait(st.W, dt, maxf(v, lv))
		TownIdle.tick(m, st.idle, dt, "walk", keeper)
	else:
		_face(m, L.position, dt)
		m.torso.rotation.z = sin(Time.get_ticks_msec() * 0.0009 + m.get_instance_id() % 100) * 0.025
		TownIdle.tick(m, st.idle, dt, "chat", keeper, L)
	m.position.y = _life()._ground(m)


func _log(what: String, at: Vector3) -> void:
	var keeper := _life()._keeper()
	events.append({"what": what, "dist": keeper.global_position.distance_to(at) if keeper else 0.0, "seen": _life()._seen(at)})
	if events.size() > 64:
		events.pop_front()
