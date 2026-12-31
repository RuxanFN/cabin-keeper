class_name CheckTownRoutines
## The town's mornings and evenings (town_chores.gd, lamp.gd, town_home.gd): the shovelling fits its day and its sidewalk, the
## snow goes with the shovel and waits through a talk, and lamps and windows come on one by one. "" = OK.


static func run(life: TownLife, player: CharacterBody3D) -> String:
	var at := player.global_position
	var met: Dictionary = GameState.g.townMet.duplicate()
	var days: Dictionary = GameState.g.townMetDay.duplicate()
	var why := _days(life)
	if why == "":
		why = await _shovel(life, player)
	if why == "":
		why = await _lights(life, player)
	GameState.g.townMet = met
	GameState.g.townMetDay = days
	NightClock.hold = -1.0
	player.global_position = at
	return why


static func _wait(player: CharacterBody3D, secs: float, done: Callable) -> bool:
	var t := 0.0
	while t < secs:
		if done.call():
			return true
		await player.get_tree().physics_frame
		t += player.get_physics_process_delta_time()
	return done.call()


static func _days(life: TownLife) -> String:
	var chores := life.chores
	if chores.jobs.size() != 10:
		return "routines: %d chores, want 4 walks and 6 shopfronts" % chores.jobs.size()
	var space := life.get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.25
	body.height = 1.3
	for place in chores.jobs:
		var j: Dictionary = chores.jobs[place]
		var day: Array = life._folk[j.key].day
		var next := 99.0
		for i in range(day.size() - 1, -1, -1):
			if float(day[i][0]) > j.h0:
				next = day[i][0]
		var end: float = j.h0 + life.walk_hours(j.from, place, j.h0) + TownChores.WORK
		if end > next:
			return "routines: %s is done at %s at %.2f but leaves at %.2f" % [j.key, place, end, next]
		for i in 9:
			var p := TownChores.stand(place, i / 8.0 * TownChores.LOADS * TownChores.LOAD)
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = body
			q.transform = Transform3D(Basis.IDENTITY, life.to_global(p + Vector3.UP * 1.0))
			q.exclude = [(life._keeper() as CollisionObject3D).get_rid()]
			var hit := space.intersect_shape(q, 1)
			if hit:
				return "routines: %s runs into %s %.1f m along" % [place, (hit[0].collider as Node).name, i * 0.5]
			var w := life.on_walk(p)
			if Vector2(w.x - p.x, w.z - p.z).length() > 0.3:
				return "routines: %s leaves the sidewalk %.1f m along" % [place, i * 0.5]
	return ""


static func _shovel(life: TownLife, player: CharacterBody3D) -> String:
	var place := "path_house14"
	var chores := life.chores
	var j: Dictionary = chores.jobs[place]
	var start: float = j.h0 + life.walk_hours(j.from, place, j.h0)
	NightClock.hold = 5.1
	player.global_position = life.to_world(place) + life.global_basis * Vector3(3, 0.3, -7)
	player.look_at(player.global_position + life.global_basis * Vector3(0, 0, -5))   # looking away
	if not await _wait(player, 3.0, func(): return j.mesh != null and j.done == 0):
		return "routines: no fresh snow on %s at 5 AM (%s)" % [place, j.done]
	var t0 := Time.get_ticks_usec()
	for i in range(1, 11):
		chores._work_out(j, i, TownChores.deep())
		chores._send(j)
	print("routines: a shovelful's new snow takes %.1f ms" % ((Time.get_ticks_usec() - t0) / 10000.0))
	chores._work_out(j, 0, TownChores.deep())
	chores._send(j)
	NightClock.hold = start + TownChores.WORK * 0.5
	if not await _wait(player, 4.0, func(): return life.bodies.has(j.key) and life._st[j.key].idle.hold == "shovel" and j.done > 8):
		return "routines: Mara isn't shovelling half way through (bodies %s, %d gone)" % [life.bodies.keys(), j.done]
	var b: Guest = life.bodies[j.key]
	var off: float = b.position.distance_to(TownChores.stand(place, j.t))
	if off > 0.5:
		return "routines: Mara stands %.1f m from her shovelling" % off
	var mgr := player.get_tree().get_first_node_in_group("guests_mgr") as Guests
	if mgr.convo.on:   # the arcade's check leaves its last thought up
		mgr.convo.end()
	life.talk(j.key)
	if life.talking != j.key:
		return "routines: no talk with Mara at her shovel (already in one: %s %s)" % [mgr.convo.on, mgr.convo.voice]
	NightClock.hold = start + TownChores.WORK * 0.62
	var before: int = j.done
	await _wait(player, 2.0, func(): return false)
	if j.done > before + 1:
		return "routines: the walk cleared itself through a talk (%d to %d)" % [before, j.done]
	mgr.convo.end()
	NightClock.hold = start + TownChores.WORK + 0.02
	player.global_position += life.global_basis * Vector3(0, 0, -200)
	await _wait(player, 1.0, func(): return false)
	player.global_position -= life.global_basis * Vector3(0, 0, -200)
	if not await _wait(player, 3.0, func(): return j.done == TownChores.LOADS):
		return "routines: %d of %d shovelfuls gone when the work is over" % [j.done, TownChores.LOADS]
	return ""


static func _lights(life: TownLife, player: CharacterBody3D) -> String:
	var lamps: Array = life.get_parent().get_children().filter(func(n): return n.get_script() == preload("res://scripts/lamp.gd"))
	var on := func() -> int: return lamps.filter(func(l): return l.lit()).size()
	var counts := []
	for h in [12.0, 17.35, 17.45, 17.55, 17.65, 20.0, 6.0, 9.0]:
		NightClock.hold = h
		counts.append(on.call())
	if counts[0] != 0 or counts[5] != lamps.size() or counts[7] != 0:
		return "routines: street lamps lit at noon, 8 PM and 9 AM: %d, %d, %d of %d" % [counts[0], counts[5], counts[7], lamps.size()]
	if not counts.slice(1, 5).any(func(c): return c > 0 and c < lamps.size()):
		return "routines: the street lamps all come on at once (%s of %d)" % [counts, lamps.size()]
	var fronts: Array = life.get_tree().get_nodes_in_group("wall_lights")   # the lights on the buildings' fronts (town.gd WALL_LIGHTS)
	var town = life.get_parent()   # untyped: town.gd
	var want: int = town.WALL_LIGHTS.values().reduce(func(a, v): return a + v.size(), town.get_node("Lots").homes.size())   # and a lantern on each lot's house
	var bright := []
	for h in [12.0, 20.0]:
		NightClock.hold = h
		bright.append(fronts.filter(func(l): return l.lit()).size())
	if fronts.size() != want or bright != [0, want]:
		return "routines: of %d lights on the fronts there are %d; lit at noon and 8 PM: %s" % [want, fronts.size(), bright]
	var homes := life.homes
	var dusk := homes.rooms.keys().map(func(k): return [16.5, 16.75, 17.0, 17.25, 17.5, 17.75].map(func(h): return int(homes.dusk(k, h))).count(1))
	if dusk.max() == dusk.min():
		return "routines: every house's windows light at once (%s)" % [dusk]
	NightClock.hold = 12.5
	player.global_position = life.to_world("bakery_door_out") + Vector3.UP * 0.3
	await _wait(player, 1.0, func(): return false)
	for house in homes.rooms:
		if homes.upstairs_lit(house) or homes.rooms[house].get("glow", false):
			return "routines: %s's windows glow at midday" % house
	return ""
