class_name CheckTownLife
## `--inn --check` (world.gd, after the gas station): the town's life base. Every named place (data/town_places.gd) sits
## on the baked town navmesh and can be walked to from the square, and the opening hours hold (shops to midnight, the
## diner to 2 AM, the gas station all night). `clerks` then walks the keeper round the shops with the clock held: a clerk
## behind every counter while open, the greeting before the shop panel, the met count saved, and at closing the sign,
## the lock, the prompt, and the keeper still able to walk out of a locked shop. Returns "" or why it failed. A place off the mesh usually means a stale
## bake: `godot_console --headless --path godot -- --inn --bake-town-nav`.


static func run(life: TownLife) -> String:
	if TownPlaces.PLACES.is_empty():
		return "town life: no places"
	var map := life.get_world_3d().navigation_map
	var sq := life.to_world("square")
	var bad: Array[String] = []   # every bad place at once, with the nearest mesh point in town space: one fix pass after a rebake
	for name in TownPlaces.PLACES:
		var at := life.to_world(name)
		var near := NavigationServer3D.map_get_closest_point(map, at)
		if near.distance_to(at) > 0.3:
			bad.append("%s is %.2f m off the navmesh (nearest %s)" % [name, near.distance_to(at), life.to_local(near)])
			continue
		if TownPlaces.PLACES[name].get("island", false):
			continue   # on the mesh but walled off on purpose (town_places.gd: the post office's and gas station's clerks)
		var p := life.path(sq, at)
		if p.is_empty() or p[p.size() - 1].distance_to(at) > 0.5:
			bad.append("no path from the square to %s (%s)" % [name, "none" if p.is_empty() else "ends %.1f m short" % p[p.size() - 1].distance_to(at)])
	if not bad.is_empty():
		return "town life (rebake: --inn --bake-town-nav, or move the place): " + "; ".join(bad)
	var nav := life._nav()   # walk_point's grid answers as the navigation server does
	var vs := nav.navigation_mesh.get_vertices()
	for i in range(0, vs.size(), maxi(1, vs.size() / 300)):
		var p := nav.to_global(vs[i] + Vector3(sin(i), 0.1 * cos(i * 2.0), cos(i)) * 0.5)
		var off := absf(nav.walk_point(p).distance_to(p) - NavigationServer3D.region_get_closest_point(nav.get_rid(), p).distance_to(p))
		if off > 0.01:
			return "town nav: walk_point is %.2f m further off than the server's closest point at %s" % [off, p]
	for c in [["bakery", 6.0, true], ["bakery", 23.5, true], ["bakery", 24.5, false], ["diner", 25.5, true], ["diner", 26.5, false], ["gas", 29.0, true], ["fire", 29.0, true], ["cinema", 24.5, false]]:
		if TownPlaces.is_open(c[0], c[1]) != c[2]:
			return "town life: is_open(%s, %.1f) should be %s" % c
	var why := homes()
	if why != "":
		return why
	var t := Time.get_ticks_msec()
	why = sidewalks(life)
	print("TMP sidewalks %d ms" % (Time.get_ticks_msec() - t))
	t = Time.get_ticks_msec()
	if why != "":
		return why
	why = timetables(life)
	print("TMP timetables %d ms" % (Time.get_ticks_msec() - t))
	return why


## Town homes PR 2: everyone has a home and a whole day, 5 AM (5) to 5 AM (29): up, breakfast and bed (the sleep), one
## meal break for a shop's clerk, a household and hours for every crowd look, and Dell at the garage while the keeper's car
## is damaged. Walks, hours and shared spots are `timetables`'.
static func homes() -> String:
	var bad: Array[String] = []
	for f in TownFolk.everyone():
		if not String(f.home).begins_with("home_") or not TownPlaces.PLACES.has(f.home):
			bad.append("%s has no home" % f.key)
			continue
		var day: Array = f.day
		if float(day[0][0]) != TownPlaces.OPENS or float(day[-1][0]) >= 29.0 or day[0][1] != f.home:
			bad.append("%s's day doesn't start at home at 5 AM and end before the next" % f.key)
		var acts := day.map(func(e): return e[2])
		for a in ["up", "breakfast", "bed"]:
			if not acts.has(a):
				bad.append("%s has no \"%s\"" % [f.key, a])
		for e in day:
			if e[2] in ["up", "breakfast", "bed"] and e[1] != f.home:
				bad.append("%s's \"%s\" isn't at home" % [f.key, e[2]])
			if not TownFolk.DOING.has(e[2]):
				bad.append("no words for what %s does (%s)" % [f.key, e[2]])
		if f.has("kind") and not f.kind in ["gas", "garage"]:
			var spells := day.filter(func(e): return e[1] == f.kind + "_clerk").size()
			if spells != 2 or acts.count("lunch") != 1:
				bad.append("%s wants one meal break (%d spells at work)" % [f.key, spells])
	if TownFolk.CAST.size() != TownFolk.OUTFITS.size():
		bad.append("%d crowd households for %d looks" % [TownFolk.CAST.size(), TownFolk.OUTFITS.size()])
	var mgr := (Engine.get_main_loop() as SceneTree).get_first_node_in_group("guests_mgr") as Guests   # Dr. Brandt at the inn tonight isn't at her practice too
	var doc: Dictionary = TownFolk.everyone().filter(func(f): return f.key == "doctor_clerk")[0]
	var wh := func(_a, _b, _c := 0.0): return 0.0
	if not TownFolk.staying("ilse") and TownFolk.where(doc, 16.0, wh).place != "doctor_clerk":
		bad.append("Dr. Brandt isn't at her practice at 4 PM")
	var ilse := Guest.new()
	ilse.data = {"key": "ilse"}
	mgr.guests.append(ilse)
	if TownFolk.where(doc, 16.0, wh).place != doc.home:
		bad.append("Dr. Brandt is at her practice and at the inn at once")
	mgr.guests.erase(ilse)
	ilse.free()
	var late := false
	for c in TownFolk.CAST:
		if not String(c.home).begins_with("home_house") or not TownPlaces.PLACES.has(c.home) or not (c.up >= 5.0 and c.up < c.bed and c.bed <= 29.0):
			bad.append("a crowd household is wrong: %s" % c)
		late = late or c.bed > 28.0
	if not late:
		bad.append("nobody in the crowd is up late enough to walk the dog")
	var dell: Array = TownFolk.everyone().filter(func(f): return f.key == "garage_clerk")
	var saved = GameState.g.get("dents", {})
	GameState.g["dents"] = {"front": 1}
	var h := 5.0
	while h <= 29.0:
		var w := TownFolk.where(dell[0], h, func(_a, _b, _c := 0.0): return 1.0)
		if w.walking or w.place != "garage_clerk":
			bad.append("Dell is away from the garage at %.1f with the car damaged" % h)
			break
		h += 0.5
	GameState.g["dents"] = saved
	return "" if bad.is_empty() else "town homes: " + "; ".join(bad.slice(0, 8)) + (" (and %d more)" % (bad.size() - 8) if bad.size() > 8 else "")


## Townsfolk keep to the sidewalks (town_nav.gd's costly Road region): over every walk between two outdoor places, at
## most ROAD_SHARE of the metres are on asphalt, and no walk has a stretch of more than ROAD_RUN m of it at once (a
## crossing, not a stroll down the middle of the street). The gas station is out on the mountain road, which has no
## sidewalk: its walks only count toward the share. The morning's strips (TownChores) only count toward the stretch: they are
## walked to from one home and left for one stop, and paired with every place they would outweigh the walks people take.
const ROAD_SHARE := 0.16   ## 15.05% since the bake sees the river banks' snow and rocks (2026-12-24): they narrow the walks round x 40, z -30
const ROAD_RUN := 25.0   ## Main Street's stone bridge has no sidewalk: about 23 m of road over it
static func sidewalks(life: TownLife) -> String:
	var nav := life.get_parent().get_node_or_null("Nav")
	if nav == null or nav.get_node_or_null("Road") == null or (nav.get_node("Road") as NavigationRegion3D).navigation_mesh == null:
		return "town life: no Road nav region (rebake: --inn --bake-town-nav)"
	var road := (nav.get_node("Road") as NavigationRegion3D).get_rid()
	var map := life.get_world_3d().navigation_map
	var names: Array = TownPlaces.PLACES.keys().filter(func(n: String): return not n.ends_with("_door_in") and not n.ends_with("_counter") and not n.ends_with("_clerk") and not TownPlaces.PLACES[n].get("island", false))
	# is a point on the road? Asked every 0.5 m of every walk: the server looks through all the polygons each time (minutes in
	# all), so the two meshes' grids answer, and the server only when neither has ground within reach
	var walk_cells: Dictionary = (nav as TownNav)._cells
	var road_cells := TownNav.cells_of((nav.get_node("Road") as NavigationRegion3D).navigation_mesh)
	var to_nav := (nav as Node3D).global_transform.affine_inverse()
	var total := 0.0
	var on_road := 0.0
	var worst := [0.0, ""]
	for i in names.size():
		for j in range(i + 1, names.size()):
			var p := life.path(life.to_world(names[i]), life.to_world(names[j]))
			var run := 0.0
			var shares: bool = not [names[i], names[j]].any(func(n: String): return n.begins_with("path_") or n.begins_with("sweep_"))
			for k in range(1, p.size()):
				var seg := p[k].distance_to(p[k - 1])
				for s in maxi(1, ceili(seg / 0.5)):
					var q := p[k - 1].lerp(p[k], (s + 0.5) / maxi(1, ceili(seg / 0.5)))
					var l := seg / maxi(1, ceili(seg / 0.5))
					if shares:
						total += l
					var at := to_nav * q
					var dr := TownNav.near_sq(road_cells, at)
					var dw := TownNav.near_sq(walk_cells, at)
					if dr < dw if minf(dr, dw) < TownNav.REACH * TownNav.REACH else NavigationServer3D.map_get_closest_point_owner(map, q) == road:
						if shares:
							on_road += l
						run += l
						if run > worst[0] and not (TownPlaces.PLACES[names[i]].shop == "gas" or TownPlaces.PLACES[names[j]].shop == "gas"):
							worst = [run, "%s to %s" % [names[i], names[j]]]
					else:
						run = 0.0
	print("town life: %.0f%% of %.0f m of walks on the road, longest stretch %.1f m (%s)" % [100.0 * on_road / maxf(total, 1.0), total, worst[0], worst[1]])
	if on_road > total * ROAD_SHARE:
		return "town life: %.0f%% of the walks are on the road (want %d%% or less)" % [100.0 * on_road / total, int(ROAD_SHARE * 100)]
	if worst[0] > ROAD_RUN:
		return "town life: %.1f m on the road at once, %s (want %.0f or less)" % (worst + [ROAD_RUN])
	return ""


## Town life PR 3: every timetable (TownFolk.everyone(): the regulars and the clerks) at every quarter hour from 14 to 30
## resolves to a place; every entry leaves time to walk there; every hop stays in one neighbourhood (or is to or from
## home); nobody is sent into a shop after its hours; and no two people stand on the same spot at once. All at once.
static func timetables(life: TownLife) -> String:
	for k: String in life._paths:   # a walk kept from before the whole map was in
		var ends := k.split("|")
		var kept := TownLife._length(life._paths[k])
		var now := TownLife._length(life.path(life.to_world(TownFolk.walk_from(ends[0])), life.to_world(TownFolk.walk_from(ends[1]))))
		if absf(kept - now) > 0.5:
			return "town life: the walk %s is kept at %.1f m, the map says %.1f m" % [k, kept, now]
	if TownFolk.REGULARS.size() != 7:
		return "town life: %d regulars, want 7" % TownFolk.REGULARS.size()
	var bad: Array[String] = []
	var wh := life.walk_hours
	var folk := TownFolk.everyone()
	for f in folk:
		var day: Array = f.day
		for i in day.size():
			var e: Array = day[i]
			var to: String = e[1]
			var from: String = f.home if i == 0 else day[i - 1][1]
			if not TownPlaces.PLACES.has(to):
				bad.append("%s goes to %s, which isn't a place" % [f.key, to])
				continue
			if i > 0 and e[0] <= day[i - 1][0]:
				bad.append("%s's entries are out of order at %.2f" % [f.key, e[0]])
			var arrive := float(e[0]) + (0.0 if float(e[0]) <= TownPlaces.OPENS else float(wh.call(from, to, e[0])))   # at the start of the afternoon they're already there
			var leave: float = day[i + 1][0] if i + 1 < day.size() else 30.0
			if arrive > leave + 0.001:
				bad.append("%s leaves for %s at %.2f and gets there at %.2f, after the next entry (%.2f)" % [f.key, to, e[0], arrive, leave])
			if from != f.home and to != f.home and TownPlaces.PLACES[from].hood != TownPlaces.PLACES[to].hood:
				bad.append("%s walks from %s (%s) to %s (%s): another neighbourhood" % [f.key, from, TownPlaces.PLACES[from].hood, to, TownPlaces.PLACES[to].hood])
			var shop: String = TownPlaces.PLACES[to].shop
			if shop != "" and not to.ends_with("_clerk"):
				var until: float = day[i + 1][0] if i + 1 < day.size() else 30.0
				var h: float = e[0]
				while h < until:
					if not TownPlaces.is_open(shop, h):
						bad.append("%s is in the %s at %.2f, after its hours" % [f.key, shop, h])
						break
					h += 0.25
	var h := TownPlaces.OPENS
	while h <= 30.0:
		var taken := {}
		for f in folk:
			var w := TownFolk.where(f, h, wh)
			if not TownPlaces.PLACES.has(w.place):
				bad.append("%s at %.2f is at %s, not a place" % [f.key, h, w.place])
			elif not w.walking and not String(w.place).begins_with("home_"):
				if taken.has(w.place):
					bad.append("%s and %s both stand at %s at %.2f" % [taken[w.place], f.key, w.place, h])
				taken[w.place] = f.key
		h += 0.25
	if not bad.is_empty():
		return "town life timetables: " + "; ".join(bad.slice(0, 8)) + (" (and %d more)" % (bad.size() - 8) if bad.size() > 8 else "")
	return ""


## Town life PR 3, after the clerks: the regulars' bodies near and far, the cap, overlaps, a clock jump (Review Focus 1) and
## the town dropped and streamed back (Review Focus 2). Holds the clock and moves the keeper; puts both back.
static func regulars(world: Node, player: Node3D) -> String:
	var at := player.global_position
	var was := player.get_viewport().get_camera_3d()
	player.cam.make_current()   # the frustum rule goes by the current camera: the keeper's own, which _stand_off turns
	var why = await _regulars(world, player)   # untyped: see clerks()
	if not why is String:
		why = "town life: the regulars check stopped on a script error"
	if why == "":
		var cr = world.town.get_node("Life").get_node_or_null("Crowd")   # the town streamed back with a fresh crowd: off for the talk, as for the regulars
		if cr:
			cr.enable(false)
		why = await _talk(world.town.get_node("Life"), player)
		if not why is String:
			why = "town life: the talk check stopped on a script error"
		if is_instance_valid(cr):
			cr.enable(true)
	NightClock.hold = -1.0
	player.global_position = at
	if is_instance_valid(was):
		was.make_current()
	return why


## Nobody has a body, in the street or at home: each part starts from this, whatever ran before it (or nothing: `--only`).
static func clear(life: TownLife) -> void:
	for k in life.bodies.keys():
		life._free(k, "checked")
	for k in life.homes.inside.keys():   # and whoever an earlier check left indoors: they would still be walking out
		life.homes.inside[k].body.queue_free()
		life.homes.inside.erase(k)
	life.events.clear()


## The keeper stands `off` m from `p` (world) along `away` (town space: the town is turned in the world), looking further
## that way, so what the check watches stays out of view.
static func _stand_off(player: Node3D, p: Vector3, off: float, away: Vector3) -> void:
	var town := player.get_tree().get_first_node_in_group("townfolk_life") as Node3D
	away = (town.global_transform.basis * away).normalized() if town else away.normalized()
	player.global_position = p + away * off + Vector3(0, 0.3, 0)
	player.rotation.y = atan2(-away.x, -away.z)


static func _regulars(world: Node, player: Node3D):   # untyped: see clerks()
	var tree := player.get_tree()
	var life: TownLife = world.town.get_node("Life")
	var cr = life.get_node_or_null("Crowd")
	if cr:
		cr.enable(false)
	var hz: Dictionary = TownFolk.REGULARS.filter(func(f): return f.key == "hazel")[0]
	# near: Hazel on her square bench at 5 PM spawns where her timetable says
	NightClock.hold = 17.0
	if TownFolk.where(hz, 17.0, life.walk_hours).place != "bench_square_1" or TownFolk.where(hz, 17.0, life.walk_hours).walking:
		return "town life: the check expects Hazel on bench_square_1 at 5 PM"
	clear(life)
	_stand_off(player, life.to_world("bench_square_1"), 10.0, Vector3(1, 0, 0))
	var b: Guest = null
	for _k in 40:
		await tree.physics_frame
		b = life.bodies.get("hazel")
		if b:
			break
	if b == null:
		return "town life: no body for Hazel with the keeper 10 m from her bench"
	var d := b.global_position.distance_to(life.spot("hazel"))
	if d > 0.5:
		return "town life: Hazel spawned %.2f m from where her timetable puts her" % d
	# in view, at 7 PM she gets up from the bench she spawned on and walks: up off the seat, never onto it
	var look := b.global_position - player.global_position
	player.rotation.y = atan2(-look.x, -look.z)
	var floor_y := life.to_world("bench_square_1").y
	NightClock.hold = 19.0
	var rose := 0.0
	for _k in 240:
		await tree.physics_frame
		if not is_instance_valid(b) or life.bodies.get("hazel") != b:
			return "town life: Hazel's body went while the keeper watched her get up"
		rose = maxf(rose, b.global_position.y - floor_y)
	if rose > 0.2:
		return "town life: Hazel's body rose %.2f m getting up from the bench (onto the seat)" % rose
	print("town life: Hazel got up from the bench: rose %.2f m, legs at %.2f, %.1f m along" % [rose, b.legs[0].position.y, b.walk.s if b.walk else -1.0])
	if absf(b.legs[0].position.y - b.hip_y) > 0.07 or b.path.size() < 2:   # a walk dips the hips a few cm (Gait); the bench holds them 0.14 lower
		return "town life: Hazel walked off the bench still posed sitting (legs at %.2f, standing %.2f)" % [b.legs[0].position.y, b.hip_y]
	# walking: Mara between the bakery and the bridge rail at 4:15 PM spawns on the path
	var mr: Dictionary = TownFolk.REGULARS.filter(func(f): return f.key == "mara")[0]
	NightClock.hold = 16.25
	var mw := TownFolk.where(mr, 16.25, life.walk_hours)
	if not mw.walking:
		return "town life: the check expects Mara walking at 4:15 PM (she is at %s)" % mw.place
	var ms := life.spot("mara")
	_stand_off(player, life.to_world("bench_overlook_1"), 3.0, Vector3(0, 0, -1))   # far from everyone first: a fresh body, not one left from 5 PM
	for _k in 30:
		await tree.physics_frame
	if life.bodies.has("mara"):
		return "town life: Mara's body stayed with the keeper %.0f m off" % life.bodies.mara.global_position.distance_to(player.global_position)
	ms = life.spot("mara")
	_stand_off(player, ms, 10.0, Vector3(0, 0, 1))
	b = null
	for _k in 40:
		await tree.physics_frame
		b = life.bodies.get("mara")
		if b:
			break
	if b == null:
		return "town life: no body for Mara walking, with the keeper 10 m off"
	d = b.global_position.distance_to(life.spot("mara"))
	if d > 0.5 or b.path.size() < 2:
		return "town life: walking Mara spawned %.2f m from her spot on the path (path %d points)" % [d, b.path.size()]
	# far: 80 m off, she goes
	_stand_off(player, ms, 80.0, Vector3(0, 0, 1))
	for _k in 40:
		await tree.physics_frame
	if is_instance_valid(b) and not b.is_queued_for_deletion() and life.bodies.has("mara"):
		return "town life: Mara's body is still there with the keeper 80 m off"
	for e in life.events:
		if e.seen and e.dist < 40.0:
			return "town life: %s %s %.0f m off in the keeper's view" % [e.key, e.what, e.dist]
	# the cap, overlaps and a clock jump (Review Focus 1), by the square, looking east (the bench and the record shop behind)
	NightClock.hold = 17.0
	_stand_off(player, life.to_world("square"), 12.0, Vector3(1, 0, 0))
	for _k in 40:
		await tree.physics_frame
	var why := _crowding(life)
	if why != "":
		return why
	var near := life.bodies.keys()
	if not near.has("hazel"):
		return "town life: Hazel isn't there with the keeper by the square at 5 PM (bodies %s)" % [near]
	var last := {}
	var top := 0.0
	var who := ""
	NightClock.hold = 20.0
	var settled := false
	for _k in 120:
		await tree.physics_frame
		for n in tree.get_nodes_in_group("townfolk"):
			var g := n as Node3D
			var id := g.get_instance_id()
			if last.has(id):
				var v := Vector2(g.global_position.x - last[id].x, g.global_position.z - last[id].z).length() / player.get_physics_process_delta_time()   # game seconds: --check runs at time_scale 4
				if v > top:
					top = v
					who = String(g.data.key)
			last[id] = g.global_position
		settled = true
		for k in life.bodies:
			if life.bodies[k].global_position.distance_to(life.spot(k)) > 1.0:
				settled = false
		if settled and _k > 16:   # past the 0.25 s between two looks at who is home (TownHome._at)
			break
	if not settled:
		var off := []
		for k in life.bodies:
			var bp: Vector3 = life.bodies[k].global_position
			off.append("%s %.1f m (%s, %.0f m off the keeper, its spot %s, %.0f m off; %s)" % [k, bp.distance_to(life.spot(k)), "seen" if life._seen(bp) else "unseen",
					bp.distance_to(player.global_position), "seen" if life._seen(life.spot(k)) else "unseen", life.spot(k).distance_to(player.global_position), life._st[k]])
		return "town life: 2 s after the clock jumped 3 h the bodies aren't where their timetables say (%s)" % ", ".join(off)
	if top > 3.0:
		return "town life: %s moved %.1f m/s on a frame after the clock jumped" % [who, top]
	why = _crowding(life)
	if why != "":
		return why
	# at 8 PM Otto is home: his house looks lived in
	if not life.homes.warm("house08"):
		return "town life: Otto is home at 8 PM but house08 is dark"
	# the town hid and showed again mid-routine (Review Focus 2; world.gd keeps it loaded)
	world._drop_zone(World.TOWN)   # the car stands in town: it shows again on the next frame, so look now
	for n in tree.get_nodes_in_group("townfolk"):
		if n.is_visible_in_tree() or n.can_process():
			return "town life: %s still showed or moved with the town hidden" % n.name
	for _k in 2400:
		await tree.process_frame
		if world.town and world.town.get_node_or_null("Life") and not world.town.get_node("Life").bodies.is_empty():
			break
	if world.town == null or world.town.get_node_or_null("Life") == null or world.town.get_node("Life").bodies.is_empty():
		return "town life: nobody came back after the town showed again"
	return ""


## Town life PR 5: the background crowd (town_crowd.gd). Its size by the hour; walkers around the keeper on Main Street,
## never spawned or freed in their view (Review Focus 5); no errand into a shut shop; the dog walker after midnight; the
## wave; and the cap, where the crowd gives way first. Holds the clock and moves the keeper; puts both back.
static func crowd(world: Node, player: Node3D):
	var at := player.global_position
	var was := player.get_viewport().get_camera_3d()
	player.cam.make_current()
	Engine.physics_ticks_per_second *= CheckTownHome.HURRY   # most of it is watching the street: as check_town_home.gd
	Engine.time_scale *= CheckTownHome.HURRY
	var why = await _crowd(world, player)   # untyped: see clerks()
	Engine.time_scale /= CheckTownHome.HURRY
	Engine.physics_ticks_per_second /= CheckTownHome.HURRY
	if not why is String:
		why = "town life: the crowd check stopped on a script error"
	NightClock.hold = -1.0
	player.global_position = at
	if is_instance_valid(was):
		was.make_current()
	return why


static func _crowd(world: Node, player: Node3D):   # untyped: see clerks()
	var tree := player.get_tree()
	var life: TownLife = world.town.get_node("Life")
	var c = life.get_node_or_null("Crowd")
	if c == null:
		return "town life: no Crowd under Life"
	if TownFolk.OUTFITS.size() < 12:
		return "town life: %d crowd outfits, want at least 12" % TownFolk.OUTFITS.size()
	for t in [[14.0, 12], [19.9, 12], [20.0, 8], [21.9, 8], [22.0, 3], [23.9, 3], [24.0, 1], [29.0, 1]]:
		if c.target(t[0]) != t[1]:
			return "town life: target(%.1f) is %d, want %d" % [t[0], c.target(t[0]), t[1]]
	var cam: Camera3D = player.cam
	var rate := int(Engine.physics_ticks_per_second / CheckTownHome.HURRY)   # physics frames, so as many steps as unhurried
	NightClock.hold = 16.0
	_stand_off(player, life.to_world("grocery_door_out") + Vector3(0, -0.12, 0), 11.0, Vector3(0, 0, -1))   # on Main Street
	var east := life.global_transform.basis * Vector3(1, 0, 0)
	player.rotation.y = atan2(-east.x, -east.z)
	# 60 s watching the street: nobody appears or goes in view within 40 m
	var last := {}   # instance id -> [position]
	var born := 0
	var at30 := -1
	var road: RID = (life.get_parent().get_node("Nav/Road") as NavigationRegion3D).get_rid()
	var map := life.get_world_3d().navigation_map
	var samples := 0
	var on_road := 0
	var overlaps := 0
	var runs := {}   # walker -> samples on the road in a row
	var worst_run := [0, Vector3.ZERO, "", ""]
	for k in rate * 60:
		await tree.physics_frame
		if k % 15 == 0:   # where the walkers are: on the road (crossing it is fine, walking along it isn't), inside each other
			for w in c.live:
				if not is_instance_valid(w) or w.is_queued_for_deletion():
					continue
				samples += 1
				if NavigationServer3D.map_get_closest_point_owner(map, w.global_position) == road:
					on_road += 1
					runs[w] = runs.get(w, 0) + 1
					if runs[w] > worst_run[0]:
						worst_run = [runs[w], life.to_local(w.global_position), c._st[w].phase, c._st[w].spot.name]
				else:
					runs[w] = 0
				for o in c.live:
					if o != w and is_instance_valid(o) and o.global_position.distance_to(w.global_position) < 0.4:
						overlaps += 1
						break
		var now := {}
		var cast := {}
		for w in c.live:
			now[w.get_instance_id()] = w.global_position
			if w.is_queued_for_deletion():
				continue
			if cast.has(w.data.cast):
				return "town homes: cast member %d is out twice at once" % w.data.cast
			cast[w.data.cast] = true
			if c._st[w].phase == "home" and c._st[w].spot.name != TownFolk.CAST[w.data.cast].home:
				return "town homes: a walker is heading home to %s, not their own" % c._st[w].spot.name
		for id in now:
			if not last.has(id):
				born += 1
				var d: float = player.global_position.distance_to(now[id])
				if k > 0 and d < 40.0 and cam.is_position_in_frustum(now[id] + Vector3(0, 1, 0)):
					return "town life: a walker appeared %.0f m off in the keeper's view" % d
		for id in last:
			if not now.has(id):
				var d: float = player.global_position.distance_to(last[id])
				if d < 40.0 and cam.is_position_in_frustum(last[id] + Vector3(0, 1, 0)):
					return "town life: a walker vanished %.0f m off in the keeper's view" % d
		last = now
		if k >= rate * 30 and at30 < 0:   # within a few seconds of 30 s: one may just have gone in
			var others: int = _folk_count(tree) - c.live.size()
			if c.live.size() == mini(c.target(16.0), TownLife.CAP - others):
				at30 = k
			elif k > rate * 36:
				return "town life: %d walkers after 30 s at 4 PM, want %d (%s)" % [c.live.size(), mini(c.target(16.0), TownLife.CAP - others), c.live.map(func(w): return "%d %s %s" % [w.data.cast, c._st[w].phase, c._st[w].spot.name])]
	print("town life: walkers on the road %d of %d samples, inside someone %d, longest on the road %s" % [on_road, samples, overlaps, worst_run])
	if on_road > samples * 0.15:   # `sidewalks`' own limit: the stone bridge has no sidewalk, so this runs 9 to 12% with the crowd's luck
		return "town life: walkers were on the road %d of %d times (want 15%% or less: crossings and the bridge)" % [on_road, samples]
	if overlaps > samples * 0.01:
		return "town life: walkers were inside each other %d of %d times" % [overlaps, samples]
	if born == 0:
		return "town life: no walker ever appeared"
	var room := _room(c)
	if room != "":
		return room
	# the wave
	var w0: Guest = c.live[0]
	var parts := w0.person.find_children("*", "Node3D", true, false).size()
	if parts > 400:   # Guest.prune: unpruned, a person is ~1,280 nodes and the crowd costs ~4 ms a frame (docs/PERF.md)
		return "town life: a walker has %d nodes, its hidden outfit parts kept (Guest.prune)" % parts
	if not w0.is_in_group("interactables") and w0.find_children("*", "Node3D", false, false).filter(func(n): return n is Usable).is_empty():
		return "town life: E can't reach a walker"
	c.greet(w0)
	for _k in 20:
		await tree.physics_frame
	if w0.arms[1].rotation.z < 1.0 and w0.arms[1].rotation.z > -1.0:
		return "town life: a greeted walker did not wave (arm %.2f)" % w0.arms[1].rotation.z
	# every errand spot is clear of walls and furniture
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.15
	q.shape = ball
	for s in c.spots(16.0):
		if s.pose == "sit":
			continue
		q.transform = Transform3D(Basis(), life.to_global(s.pos) + Vector3(0, 1.0, 0))
		var hit := life.get_world_3d().direct_space_state.intersect_shape(q, 1)
		for _k in 60:   # a shop door swinging open crosses the spot behind it for a moment
			if hit.is_empty():
				break
			await tree.physics_frame
			hit = life.get_world_3d().direct_space_state.intersect_shape(q, 1)
		if not hit.is_empty():
			return "town life: errand spot %s overlaps %s" % [s.name, (hit[0].collider as Node).name]
	# the cap: the crowd gives way first
	var dummies: Array = []
	while _folk_count(tree) <= TownLife.CAP:
		var n := Node3D.new()
		n.add_to_group("townfolk")
		life.add_child(n)
		dummies.append(n)
	var before: int = c.live.size()
	for _k in rate * 3:
		await tree.physics_frame
		if c.live.size() < before:
			break
	var gave: bool = c.live.size() < before
	for n in dummies:
		n.free()
	if not gave:
		return "town life: over the cap, no walker gave way"
	# after midnight: no errand into a shut shop, and someone out with a dog
	NightClock.hold = 24.5
	var dog := false
	for k in rate * 30:
		await tree.physics_frame
		if k < rate:
			continue
		for w in c.live:
			var shop: String = c.errand(w).shop
			if shop != "" and not TownPlaces.is_open(shop, 24.5):
				return "town life: a walker is off to the shut %s at 12:30 AM" % shop
			dog = dog or c.errand(w).has("dog")
		if dog and k > rate * 5:
			break
	if not dog:
		return "town life: no dog walker after midnight"
	return ""


static func _folk_count(tree: SceneTree) -> int:
	return tree.get_nodes_in_group("townfolk").filter(func(n): return not n.is_queued_for_deletion()).size()


## Town life PR 4: talking to a regular. The prompt within 1.8 m, the tiers by nights met, the body stopping and facing
## the keeper, and a talk held past the next entry ending in a faster walk, never a teleport (Review Focus 4).
static func _talk(life: TownLife, player: Node3D):   # untyped: see clerks()
	var tree := life.get_tree()
	var mgr := tree.get_first_node_in_group("guests_mgr") as Guests
	var hz: Dictionary = TownFolk.REGULARS.filter(func(f): return f.key == "hazel")[0]
	for c in [[0, "stranger"], [1, "hello"], [2, "hello"], [3, "known"], [9, "known"]]:
		if TownFolk.tier(c[0]) != c[1]:
			return "town life: met %d times should be %s, not %s" % [c[0], c[1], TownFolk.tier(c[0])]
	for f in TownFolk.REGULARS:
		for t in ["stranger", "hello", "known"]:
			if not TownFolk.LINES.has(f.trait) or TownFolk.LINES[f.trait].get(t, []).is_empty():
				return "town life: no %s lines for the %s trait" % [t, f.trait]
		for e in f.day:
			if not TownFolk.DOING.has(e[2]):
				return "town life: no words for what %s does (%s)" % [f.key, e[2]]
	NightClock.hold = 17.0
	var bench := life.to_world("bench_square_1")
	_stand_off(player, bench, 10.0, Vector3(1, 0, 0))
	for _k in 90:
		await tree.physics_frame
	var b: Guest = life.bodies.get("hazel")
	if b == null or life._st.hazel.sit_k < 1.0:
		return "town life: the talk check wants Hazel sitting on her bench at 5 PM"
	var front := Vector3(sin(TownPlaces.PLACES.bench_square_1.yaw + 0.6), 0, cos(TownPlaces.PLACES.bench_square_1.yaw + 0.6))
	_face(player, b, front, 2.1)
	for _k in 30:
		await tree.physics_frame
	var talk := b.get_node_or_null("Talk") as Usable
	if talk == null or not talk.is_in_group("interactables"):
		return "town life: a regular's body can't be talked to"
	if talk.prompt_for(player, Usable.REACH) != "":
		return "town life: a talk prompt %.1f m off (1.8 m is the reach)" % talk.global_position.distance_to(player.global_position)
	_face(player, b, front, 1.4)
	for _k in 30:
		await tree.physics_frame
	if talk.prompt_for(player, Usable.REACH) != "E: talk to Hazel" or player._target != talk:
		return "town life: no \"E: talk to Hazel\" looking at her from %.1f m (got \"%s\", target %s)" % [talk.global_position.distance_to(player.global_position), talk.prompt_for(player, Usable.REACH), player._target]
	for c in [[0, "stranger"], [1, "hello"], [3, "known"]]:
		GameState.g.townMet = {"hazel": c[0]}
		GameState.g.townMetDay = {}
		talk.interact(player)
		if not mgr.convo.on:
			return "town life: E on Hazel started no conversation"
		var want: Array = TownFolk.talk_lines(hz, c[0], "knitting")
		if mgr.convo.cur == null or mgr.convo.cur.text != want[0] or "{" in "".join(want):
			return "town life: met %d, Hazel opened with %s, want the %s line \"%s\"" % [c[0], mgr.convo.cur, c[1], want[0]]
		if int(GameState.g.townMet.hazel) != c[0] + 1:
			return "town life: talking to Hazel did not count the night (%s)" % GameState.g.townMet
		mgr.convo.end()
		await tree.physics_frame
	# held past her 7 PM entry (Review Focus 4): she stays put, head to the keeper, then walks late, faster
	talk.interact(player)
	var seat := b.global_position
	NightClock.hold = 19.5
	for _k in 90:
		await tree.physics_frame
	if life.bodies.get("hazel") != b or b.global_position.distance_to(seat) > 0.05:
		return "town life: Hazel left in the middle of a talk"
	if absf(b.head.rotation.y) < 0.2:
		return "town life: seated Hazel did not turn her head to the keeper (%.2f)" % b.head.rotation.y
	mgr.convo.end()
	player.rotation.y += PI   # looking away: she must not be put back where the timetable says
	var last := b.global_position
	var top := 0.0
	var pace := 0.0   # along the walk; `top` has the sidestep in it too, partly forward round a corner
	for _k in 150:   # about 10 s of game time (--check runs at time_scale 4)
		await tree.physics_frame
		if not is_instance_valid(b) or life.bodies.get("hazel") != b:
			return "town life: a late Hazel was taken away and put back instead of walking"
		var v: float = Vector2(b.global_position.x - last.x, b.global_position.z - last.z).length() / player.get_physics_process_delta_time()
		top = maxf(top, v)
		pace = maxf(pace, b.walk.v if b.walk else 0.0)
		last = b.global_position
	if top < TownLife.SPEED * 1.15 or top > TownLife.SPEED * 1.3 + TownLife.SIDESTEP or pace < TownLife.SPEED * 1.15 or pace > TownLife.SPEED * 1.4:
		return "town life: a late Hazel walked at %.2f m/s at most, want %.2f" % [top, TownLife.SPEED * 1.3]
	# mid-walk: she stops and faces the keeper
	var ahead := b.global_transform.basis.z * Vector3(1, 0, 1)
	_face(player, b, ahead.normalized().rotated(Vector3.UP, 1.2), 1.4)
	b.get_node("Talk").interact(player)
	if not mgr.convo.on:
		return "town life: no talk with a walking Hazel"
	var stop := b.global_position
	for _k in 90:
		await tree.physics_frame
	if b.global_position.distance_to(stop) > 0.05:
		return "town life: Hazel walked on %.2f m while talking" % b.global_position.distance_to(stop)
	var to := player.global_position - b.global_position
	var off := absf(angle_difference(b.global_rotation.y, atan2(to.x, to.z)))
	if off > 0.2:
		return "town life: Hazel does not face the keeper while talking (%.2f rad off)" % off
	mgr.convo.end()
	for _k in 60:
		await tree.physics_frame
	if b.global_position.distance_to(stop) < 0.3:
		return "town life: Hazel did not walk on after the talk"
	return ""


## The keeper `off` m from the body along `dir` (world, flat), looking at it.
static func _face(player: Node3D, b: Node3D, dir: Vector3, off: float) -> void:
	player.global_position = b.global_position + dir.normalized() * off + Vector3(0, 0.1, 0)
	player.rotation.y = atan2(dir.x, dir.z)   # the camera looks along -Z


## One walker right behind another going the same way: only the one behind drops back (TownCrowd._room_ahead). Both are put
## well away from everyone for this, and back again in the same frame.
static func _room(c: TownCrowd) -> String:
	var two := c.live.filter(func(w): return is_instance_valid(w) and not w.is_queued_for_deletion() and not c._st[w].has("lead"))
	if two.size() < 2:
		return "town life: fewer than two walkers to try one behind the other"
	var front: Guest = two[0]
	var back: Guest = two[1]
	var was := [front.transform, front.walk, back.transform, back.walk]
	front.transform = Transform3D(Basis(), Vector3(500, 0, 0.3))
	back.transform = Transform3D(Basis(), Vector3(500, 0, 0))
	front.walk = {"v": 0.9}
	back.walk = {"v": 0.9}
	var got := [c._room_ahead(back, null), c._room_ahead(front, null)]
	front.position.z = 2.0
	got.append(c._room_ahead(back, null))
	front.transform = was[0]
	front.walk = was[1]
	back.transform = was[2]
	back.walk = was[3]
	return "" if got == [0.0, 1.0, 1.0] else "town life: a walker 0.3 m behind another, that other, and one 2 m behind keep %s of their pace, want 0, 1, 1" % [got]


## The live-body cap and nobody inside anyone or anything (a sphere at chest height).
static func _crowding(life: TownLife) -> String:
	var folk := life.get_tree().get_nodes_in_group("townfolk").filter(func(n): return not n.is_queued_for_deletion())
	if folk.size() > TownLife.CAP:
		return "town life: %d bodies live in town, cap %d" % [folk.size(), TownLife.CAP]
	var space := life.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.15
	q.shape = ball
	for i in folk.size():
		var a := folk[i] as Node3D
		for j in range(i + 1, folk.size()):
			var b := folk[j] as Node3D
			if a.global_position.distance_to(b.global_position) < 0.35:
				return "town life: %s and %s stand inside each other" % [a.data.key, b.data.key]
		if life.homes.inside.has(String(a.data.key)):
			continue   # indoors: the house's collider is one box
		q.transform = Transform3D(Basis(), a.global_position + Vector3(0, 1.0 * a.scale.y, 0))
		var hit := space.intersect_shape(q, 1)
		if not hit.is_empty():
			return "town life: %s overlaps %s" % [a.data.key, (hit[0].collider as Node).name]
	return ""


## Town life PR 2: the clerks and the opening hours. Moves the keeper (the drive-to-town check is over by now) and holds the
## clock; puts both back.
static func clerks(life: TownLife, player: Node3D) -> String:
	var town := life.get_parent()
	var shops := {}
	for n in town.get_children():
		if n.get("kind") != null and TownFolk.CLERKS.has(String(n.kind)):
			shops[String(n.kind)] = n
	if town.get_node_or_null("Gas"):
		shops["gas"] = town.get_node("Gas")
		shops["garage"] = town.get_node("Gas").garage
	if shops.size() != TownFolk.CLERKS.size():
		return "town life: shops with a clerk %s, want %s" % [shops.keys(), TownFolk.CLERKS.keys()]
	var at := player.global_position
	var why = await _clerks(life, player, shops)   # untyped: a script error inside returns null, which `:=` would make ""
	if not why is String:
		why = "town life: the clerks check stopped on a script error"
	NightClock.hold = -1.0
	player.global_position = at
	Input.action_release("forward")
	return why


static func _clerks(life: TownLife, player: Node3D, shops: Dictionary):   # untyped: see clerks()
	var tree := life.get_tree()
	NightClock.hold = 16.0
	for kind in shops:
		if TownFolk.staying(TownFolk.CLERKS[kind].get("guest", "")):
			continue   # at the inn tonight
		player.global_position = life.to_world(kind + "_door_out") + Vector3(0, 0.3, 0)
		for _k in 6:
			await tree.physics_frame
		var c: Guest = shops[kind].clerk
		if c == null:
			return "town life: no %s clerk at 4 PM with the keeper at the door" % kind
		var d := c.global_position.distance_to(life.to_world(kind + "_clerk"))
		if d > 0.4:
			return "town life: the %s clerk stands %.2f m from %s_clerk" % [kind, d, kind]
		var dr = shops[kind].get("door")
		if dr and (not dr.inside(life.to_world(kind + "_clerk")) or dr.inside(life.to_world(kind + "_door_out"))):
			return "town life: the %s door's inside is the wrong way round (DoorSwing.inside)" % kind
	var bakery: Node3D = shops.bakery
	var mgr := tree.get_first_node_in_group("guests_mgr") as Guests
	GameState.g.townMet = {}
	GameState.g.townMetDay = {}
	player.global_position = life.to_world("bakery_counter") + Vector3(0, 0.3, 0)
	await tree.physics_frame
	bakery.interact(player)
	if mgr == null or not mgr.convo.on:
		return "town life: E at the open bakery's counter started no greeting"
	mgr.convo.end()
	if not bakery.food.asked:
		return "town life: the baker's greeting did not ask for an order"
	bakery.food.asked = false
	var m1 := life.meet("bakery_clerk")
	var m2 := life.meet("bakery_clerk")
	if m1 != 1 or m2 != 1:
		return "town life: meeting the baker again the same night counted %d, %d (want 1, 1)" % [m1, m2]
	GameState.save_game()
	GameState.g.townMet = {}
	GameState.load_game()
	if int(GameState.g.townMet.get("bakery_clerk", 0)) != 1:
		return "town life: townMet did not survive a save and load (%s)" % GameState.g.townMet
	NightClock.hold = 12.5   # the baker's meal break: the shop stays open and still sells
	var aside := life.to_world("bakery_door_out") + life.global_transform.basis * Vector3(3, 0.3, 0)   # out of the baker's way
	player.global_position = aside
	for _k in 600:
		await tree.physics_frame
		if bakery.clerk == null:
			break
	if bakery.clerk != null:
		return "town homes: the baker never left for the meal break"
	player.global_position = life.to_world("bakery_counter") + Vector3(0, 0.3, 0)
	await tree.physics_frame
	bakery.interact(player)
	if not bakery.open_now() or not mgr.convo.on:
		return "town homes: nobody at the bakery took an order with its clerk on a break"
	mgr.convo.end()
	bakery.food.asked = false
	NightClock.hold = 16.0
	player.global_position = aside
	for _k in 600:
		await tree.physics_frame
		if bakery.clerk != null:
			break
	if bakery.clerk == null:
		return "town homes: the baker didn't come back from the break"
	NightClock.hold = 24.5
	player.global_position = life.to_world("bakery_door_out") + Vector3(0, 0.3, 0)
	var swung := 0.0   # the door must open for the baker walking out, though it's locked to the keeper outside
	for _k in 600:
		await tree.physics_frame
		var b: Guest = bakery.clerk
		if b and b.global_position.distance_to(bakery.door.hinge.global_position) < DoorSwing.REACH:
			swung = maxf(swung, bakery.door.hinge.rotation.y)
	if swung < 1.0:
		return "town life: the bakery door did not open for the baker walking out at closing (swung %.2f)" % swung
	if bakery.open_now():
		return "town life: the bakery is open at 12:30 AM"
	var bc: Guest = bakery.clerk
	if bc != null and not bakery.closing:
		return "town life: the baker is still at the counter after midnight"
	if not bakery.door.locked:
		return "town life: the bakery's door is not locked after midnight"
	if bakery.prompt_for(player) != "Closed, opens in the morning":
		return "town life: the closed bakery's prompt is \"%s\"" % bakery.prompt_for(player)
	if bakery.sign == null or absf(wrapf(bakery.sign.rotation.y, 0.0, TAU) - PI) > 0.1:
		return "town life: the bakery's sign does not show Closed"
	if not shops.diner.open_now() or shops.diner.door.locked:
		return "town life: the diner is closed at 12:30 AM (it stays open to 2)"
	# the keeper inside the locked bakery walks out (Review Focus 3)
	var out := life.to_world("bakery_door_out")
	player.global_position = life.to_world("bakery_counter") + Vector3(0, 0.3, 0)
	await tree.physics_frame
	var p := life.path(player.global_position, out)
	var i := 1
	Input.action_press("forward")
	for _k in 900:
		var flat := Vector2(player.global_position.x - out.x, player.global_position.z - out.z)
		if flat.length() < 0.6:
			break
		while i < p.size() - 1 and Vector2(player.global_position.x - p[i].x, player.global_position.z - p[i].z).length() < 0.4:
			i += 1
		var to: Vector3 = p[mini(i, p.size() - 1)] - player.global_position
		player.rotation.y = atan2(-to.x, -to.z)   # the keeper walks along -Z
		await tree.physics_frame
	Input.action_release("forward")
	var left := Vector2(player.global_position.x - out.x, player.global_position.z - out.z).length()
	if left > 0.6:
		return "town life: the keeper could not walk out of the locked bakery (stuck %.1f m from the door, at %s)" % [left, life.to_local(player.global_position)]
	return ""
