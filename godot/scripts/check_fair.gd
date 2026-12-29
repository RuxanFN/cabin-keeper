class_name CheckFair
## `--check` part "fair": the carnival (carnival.gd) and the balloon field (balloon_field.gd). Every ride paid for, ridden to its end
## and got off early; everything on both menus eaten; a round of Splash Alley; the people at their posts, their walks clear of the stalls;
## the balloons' rounds clear of the ground, the wheel, the viaduct and each other, one always left standing, none up in a storm, and a whole flight.

const DT := 1.0 / 30.0

class Stall extends Node3D:   ## what CheckTownFood asks of a shop
	var food: FoodCounter
	var counter: Vector3


static func run(road: Node3D, player: CharacterBody3D) -> String:
	var g: Dictionary = GameState.g
	var n: Dictionary = GameState.n
	var keep := {}
	for k in ["coins", "tickets", "prizes", "carnBest", "carnRides", "ballRides", "food", "togo"]:
		if g.has(k):
			keep[k] = g[k].duplicate(true) if g[k] is Dictionary or g[k] is Array else g[k]
	var at := player.global_position
	var event = n.get("event", "")
	var pace := Engine.time_scale
	Engine.time_scale = 1.0
	NightClock.hold = 14.0
	n["event"] = ""
	var why := ""
	for test: Callable in [_rides, _food, _water, _people, _balloons]:
		why = await test.call(road, player)
		if why != "":
			break
	NightClock.hold = -1.0
	Engine.time_scale = pace
	n["event"] = event
	for k in ["coins", "tickets", "prizes", "carnBest", "carnRides", "ballRides", "food", "togo"]:
		if keep.has(k):
			g[k] = keep[k]
		else:
			g.erase(k)
	if player.seated:
		player.stand(at)
	player.global_position = at
	return why if why == "" else "fair: " + why


static func _blinked(hud: FairHud) -> void:
	while hud.blinking():
		await hud.get_tree().process_frame


static func _rides(road: Node3D, p: CharacterBody3D) -> String:
	var c: Carnival = road.get_node("Carnival")
	for k in c.rides:
		var r: FairRide = c.rides[k]
		p.global_position = c.to_global(c.at(Carnival.PLACES[k][2], Carnival.PLACES[k][3]) + Vector3(-1.0, 0.2, 0))
		GameState.g.coins = 0
		if r.board(p) or p.seated:
			return "the %s took a keeper without a coin" % k
		GameState.g.coins = r.spec.price
		if not r.board(p) or int(GameState.g.coins) != 0:
			return "the %s would not take %d coins" % [k, r.spec.price]
		await _blinked(c.hud)
		if not p.seated or r.rider != p:
			return "the keeper did not sit down on the %s" % k
		var home := r.mine().global_transform
		var top := -INF
		var low := INF
		var fast := 0.0
		var was := p.global_position
		for i in int((r.run_time() + 6.0) / DT):
			r.step(DT)
			if r.rider == null:
				break
			var eye := p.global_position.y + FairRide.EYE - c.global_position.y
			top = maxf(top, eye)
			low = minf(low, eye)
			fast = maxf(fast, p.global_position.distance_to(was) / DT)
			was = p.global_position
			for s in r.seats:
				if s != r.mine() and s.global_position.distance_to(r.mine().global_position) < 1.0:
					return "two seats of the %s come within a metre of each other" % k
		if r.rider or p.seated:
			return "the %s never let the keeper off" % k
		if r.mine().global_position.distance_to(home.origin) > 0.05:
			return "the %s stopped %.2f m from where the keeper got on" % [k, r.mine().global_position.distance_to(home.origin)]
		var want: Array = {"wheel": [17.0, 21.0, 0.6, 3.5], "carousel": [1.9, 3.2, 1.0, 4.0], "swing": [3.5, 6.0, 4.5, 9.5]}[k]
		if top < want[0] or top > want[1] or fast < want[2] or fast > want[3] or low < 1.0:
			return "the %s went from %.1f to %.1f m up at %.1f m/s at most" % [k, low, top, fast]
		for i in 40:
			await p.get_tree().physics_frame
		if not p.is_on_floor() or p.global_position.distance_to(r.to_global(r.spec.out)) > 1.0:
			return "getting off the %s left the keeper at %s, not at the way out" % [k, c.to_local(p.global_position)]
		GameState.g.coins = 9
		r.board(p)
		await _blinked(c.hud)
		for i in 300:
			r.step(DT)
		r.get_off()   # early
		if p.seated or r.rider or not p.hands._layer.visible:
			return "getting off the %s early went wrong" % k
	return ""


static func _food(road: Node3D, p: CharacterBody3D) -> String:
	var c: Carnival = road.get_node("Carnival")
	var was := [TownFood.pile("food"), TownFood.pile("togo")]
	GameState.g.food = []
	GameState.g.togo = []
	for k in c.counters:
		var counter: FoodCounter = c.counters[k]
		var stand := counter.get_parent() as Node3D
		var shop := Stall.new()
		shop.food = counter
		shop.counter = Vector3(0.0, 0.1, 2.2)
		c.add_child(shop)
		shop.global_transform = stand.global_transform
		for mi: MeshInstance3D in ([stand] if stand is MeshInstance3D else []) + stand.find_children("*", "MeshInstance3D", true, false):   # what the menu lies on
			if not counter.is_ancestor_of(mi):
				var m := MeshInstance3D.new()
				m.mesh = mi.mesh
				m.visible = false
				shop.add_child(m)
				m.global_transform = mi.global_transform
		var why: String = await CheckTownFood._place(shop, k, p)
		shop.queue_free()
		if why != "":
			return "%s: %s" % [k, why]
	GameState.g.food = was[0]
	GameState.g.togo = was[1]
	return ""


static func _water(road: Node3D, p: CharacterBody3D) -> String:
	var c: Carnival = road.get_node("Carnival")
	var w := c.water
	p.global_position = c._booth.to_global(Vector3(0.7, 0.2, 2.6))
	GameState.g.coins = 1
	GameState.g["tickets"] = 0
	if not w.play(p) or not p.seated:
		return "Splash Alley did not take a coin"
	for i in int((FairWater.ROUND + 1.0) / DT):
		var best = null
		for d in w.ducks:
			if d.up > 0.75 and d.flop == 0.0 and (best == null or d.wet > best.wet or d.wet == best.wet and d.pts > best.pts):
				best = d
		w.auto = Vector3(best.x, FairWater.ROWS[best.row][0] + 0.2, FairWater.ROWS[best.row][1]) if best else Vector3(0, 1, -0.8)
		w.step(DT)
		if c.hud.has_card():
			break
	w.auto = null
	if not c.hud.has_card() or w.score < 20:
		return "a round of Splash Alley ended with %d points and %s" % [w.score, "a card" if c.hud.has_card() else "no card"]
	if int(GameState.g.tickets) != w.score / 2 or int(GameState.g.carnBest) < w.score:
		return "%d points at Splash Alley paid %d tickets" % [w.score, GameState.g.tickets]
	w.leave()
	if p.seated or w.player:
		return "the keeper could not leave Splash Alley"
	return ""


static func _people(road: Node3D, p: CharacterBody3D) -> String:
	var tree := road.get_tree()
	var convo: Conversations = tree.get_first_node_in_group("guests_mgr").convo
	var c: Carnival = road.get_node("Carnival")
	var f: BalloonField = road.get_node("BalloonField")
	var space := c.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.22
	q.shape = s
	for i in c.walks.size():
		var path: Array = c.walks[i]
		for k in path.size():
			var a: Vector2 = path[k]
			var b: Vector2 = path[(k + 1) % path.size()]
			for u in int(a.distance_to(b) / 0.2) + 1:
				var m := a.move_toward(b, u * 0.2)
				q.transform = Transform3D(Basis(), c.to_global(c.at(m.x, m.y) + Vector3.UP * 0.8))
				var hit := space.intersect_shape(q, 1)
				if hit and hit[0].collider != p:
					return "visitor %d walks into something at %.1f, %.1f (%s)" % [i, m.x, m.y, hit[0].collider.get_path()]
	for place: Node3D in [c, f]:
		p.global_position = place.to_global(place._at(-9.0, 0.5) if place == f else place.at(-6.0, 0.0)) + Vector3.UP * 0.3
		var until := Time.get_ticks_msec() + 90000
		while not place.people.here() and Time.get_ticks_msec() < until:
			await tree.process_frame
		if not place.people.here():
			return "not everyone came to the %s (the crowd's bodies ready: %s)" % [place.name, Guest.warmed]
		for e in place.people.staff + place.people.walkers.filter(func(x): return x.has("say")):
			if not (e.rig.root as Guest).has_node("Usable") and e.use == null:
				return "%s can't be talked to" % e.name
			if not TalkType.voice(e.name).known:
				return "%s has no voice (tools/pad_sounds/cast.py)" % e.name
			for i in e.say.size():
				place.people.talk(e)
				if not convo.on:
					return "%s had nothing to say" % e.name
				CheckTownFood._talk(convo)
	NightClock.hold = 26.0   # home at midnight
	for i in 5:
		await tree.process_frame
	if c.people._any():
		return "the carnival's people are still out at two in the morning"
	NightClock.hold = 14.0
	return ""


static func _balloons(road: Node3D, p: CharacterBody3D) -> String:
	var f: BalloonField = road.get_node("BalloonField")
	var c: Carnival = road.get_node("Carnival")
	f.set_physics_process(false)   # stepped by hand
	var why: String = await _flights(f, c, p)
	for b in f.balloons:
		b.t = -1.0
		b.who = ""
	f._next = 20.0
	f.set_physics_process(true)
	return why


static func _flights(f: BalloonField, c: Carnival, p: CharacterBody3D) -> String:
	for b in f.balloons:
		b.t = -1.0
		b.who = ""
	var track: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/valley_track.json")).pts
	var hub: Vector3 = f.to_local(c.to_global((c.rides.wheel as Node3D).position + Vector3.UP * FairRide.HUB))
	var secs := BalloonField.whole()
	for b in f.balloons:
		for i in int(secs):
			var q := f.at(b, i)
			var up := q.y - f.ground_at(Vector2(q.x, q.z))
			if is_nan(f._ground.call(f.position.x + q.x, f.position.z + q.z)):
				return "the %s flies over nothing at all at %s" % [b.name, f.to_global(q)]
			if Vector2(q.x - b.home.x, q.z - b.home.z).length() > 12.0 and up < 18.0:
				return "the %s is only %.0f m over the woods at %s" % [b.name, up, f.to_global(q)]
			if q.distance_to(hub) < FairRide.RIM + 12.0:
				return "the %s flies into the big wheel" % b.name
			for t in track:
				if Vector2(t[0], t[2]).distance_to(Vector2(f.global_position.x + q.x, f.global_position.z + q.z)) < 22.0:
					return "the %s flies at the viaduct" % b.name
			for o in f.balloons:
				if o == b:
					continue
				for j in range(0, int(secs), 3):
					var d := q - f.at(o, j)
					if Vector2(d.x, d.z).length() < 12.0 and absf(d.y) < BalloonField.TALL + 2.0:
						return "the %s and the %s could meet (%.0f and %.0f s up)" % [b.name, o.name, i, j]
	f._next = secs * 10.0   # no fresh pilot goes up by itself while the keeper flies
	for i in 12:
		f.send()
	if f.up("npc").size() != 2 or f.balloons.filter(func(b): return b.t < 0.0).size() != 2:
		return "%d balloons went up at once" % f.up().size()
	f.step(DT)
	if BalloonField.aloft < f.global_position.y + 40.0:
		return "the planes are not told how high the balloons fly"
	var mine: Dictionary = f.balloons.filter(func(b): return b.t < 0.0)[0]
	GameState.n["event"] = "blizzard"
	if f._label(mine).begins_with("E:") or f.board(mine, p):
		return "a balloon would go up in a storm"
	GameState.n["event"] = ""
	p.global_position = f.to_global(mine.home) + Vector3(-mine.way.x, 0.2, -mine.way.y) * 2.0
	GameState.g.coins = BalloonField.PRICE
	if not f._label(mine).begins_with("E:") or not f.board(mine, p) or int(GameState.g.coins) != 0:
		return "a balloon would not take the keeper up for %d coins" % BalloonField.PRICE
	await _blinked(f.hud)
	if not p.seated or f.player != p:
		return "the keeper did not get into the basket"
	if f.send() != {}:
		return "a third pilot went up"
	var top := 0.0
	var fast := 0.0
	var was := p.global_position
	var most := 0
	for i in int((secs + 6.0) / DT):
		f.step(DT)
		most = maxi(most, f.up("npc").size())
		if f.player == null:
			break
		top = maxf(top, p.global_position.y - f.global_position.y)
		fast = maxf(fast, p.global_position.distance_to(was) / DT)
		was = p.global_position
		var in_it: Vector3 = mine.craft.to_local(p.global_position)
		if absf(in_it.x) > 0.6 or absf(in_it.z) > 0.6 or absf(in_it.y) > 0.3:
			return "the keeper is not in the basket any more (%s)" % in_it
	if p.seated or f.player or mine.t >= 0.0 or mine.craft.position.distance_to(mine.home) > 0.02:
		return "the flight did not end on its mat"
	if top < 30.0 or fast > 9.0 or most > 2:
		return "the flight went %.0f m up, at %.1f m/s, with %d others" % [top, fast, most]
	for i in 40:
		await p.get_tree().physics_frame
	if not p.is_on_floor():
		return "getting out of the balloon left the keeper in the air"
	for b in f.balloons:   # the pilots come home too
		if b.t >= 0.0 and b.t < secs * 0.5:
			return "a pilot has been up for only %.0f s of the keeper's whole flight" % b.t
	f._next = BalloonField.EVERY.x
	return ""
