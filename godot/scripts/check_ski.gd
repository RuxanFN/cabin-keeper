class_name CheckSki
## The old ski hill west of Pine Hollow (docs/superpowers/specs/2026-12-28-ski-hill-design.md), part of `-- --road --check` (alone: `--only ski`).


const DT := 1.0 / 60.0

static func run(road: Node3D, player: CharacterBody3D) -> String:
	var at := player.global_position
	var yaw := player.rotation.y
	var keep := GameState.g.duplicate(true)
	var why = await _run(road, player)   # untyped: a script error inside returns null
	GameState.g = keep
	player.global_position = at
	player.rotation.y = yaw
	player.velocity = Vector3.ZERO
	if why == null:
		return "the ski hill's check stopped on a script error"
	return why


static func _run(road: Node3D, player: CharacterBody3D) -> String:
	var bad: Array[String] = []   # each is on its own: all that is wrong in one run
	for part: Callable in [_swing, _land.bind(road), _parts.bind(road), _quest.bind(road, player), _hours, _line.bind(road), _full.bind(road), _top.bind(road), _broken.bind(road, player), _ride.bind(road, player), _later.bind(road, player), _run_line.bind(road), _ski.bind(road, player), _pay, _life_rules, _lamps.bind(road), _people.bind(road, player), _pass.bind(road, player), _late.bind(road, player)]:
		if OS.get_environment("SKI_PART") not in ["", part.get_method()]:   # one by itself, while working on it
			continue
		var why = await part.call()
		if why == null:
			why = "%s stopped on a script error" % part.get_method()
		if why != "":
			bad.append(why)
	return "\n    ".join(bad)


## The ground's height at a world x, z; NAN where there is none.
static func _ground(road: Node3D, x: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 90, z), Vector3(x, -20, z), 1)
	var past: Array[RID] = []
	for _k in 12:   # through what stands there
		q.exclude = past
		var hit := road.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			return NAN
		if String(hit.collider.name).begins_with("Road_terrain") or String(hit.collider.name).begins_with("Road_surface"):
			return hit.position.y
		past.append(hit.rid)
	return NAN


## The lot is level and the Pine Hollow road runs on to it without a step.
static func _land(road: Node3D) -> String:
	if not MapSites._all.has("ski"):
		return "the ski hill has no lot in map_sites.json"
	var c := MapSites.at("ski")
	var mid := _ground(road, c.x, c.y)
	if is_nan(mid):
		return "no ground in the middle of the ski lot"
	for i in 12:
		var q := c + Vector2.from_angle(i * TAU / 12.0) * 30.0
		var h := _ground(road, q.x, q.y)
		if is_nan(h) or absf(h - mid) > 0.25:
			return "the ski lot at %.0v is at %.2f, its middle at %.2f" % [q, h, mid]
	var way := [Vector2(-33, 129), Vector2(-46, 120), Vector2(-60, 121), Vector2(-72, 128), c]   # up the road's middle, over its turnaround, onto the lot
	var last := _ground(road, way[0].x, way[0].y)
	for k in way.size() - 1:
		for i in range(1, int(way[k].distance_to(way[k + 1])) + 1):
			var q: Vector2 = way[k].move_toward(way[k + 1], i)
			var h := _ground(road, q.x, q.y)
			if is_nan(h) or absf(h - last) > 0.3:
				return "the way into the ski lot steps from %.2f to %.2f at %.0v" % [last, h, q]
			last = h
	return ""


## The motor's three parts, each its own errand (ski_hill.gd, garage.gd, fishing_village.gd, crystal_mine.gd), in any order.
static func _parts(road: Node3D) -> String:
	for order in [["belt", "gear", "key"], ["key", "gear", "belt"], ["gear", "belt", "key"]]:
		GameState.g.erase("ski")
		for p in order:
			SkiHill.give(p)
			SkiHill.give(p)   # twice is once
		if SkiHill.book().found != order:
			return "ski parts found in the order %s came out as %s" % [order, SkiHill.book().found]
	var kept = JSON.parse_string(JSON.stringify(SkiHill.book()))
	if kept != SkiHill.book():
		return "the ski hill's book comes back from a save as %s, not %s" % [kept, SkiHill.book()]
	# the belt, at the mechanic's, whether or not the wagon is in his bay
	var garage := road.get_tree().root.find_children("*", "Garage", true, false)[0] as Garage
	var car := garage._car()
	var car_at := car.global_transform
	for home: bool in [true, false]:
		GameState.g.erase("ski")
		GameState.g.coins = 20
		car.global_transform = garage._spot.global_transform if home else garage._spot.global_transform.translated(Vector3.UP * 60.0)   # an earlier part may have left it in his bay
		car.linear_velocity = Vector3.ZERO
		var bays: Array = garage.wares()
		if home != garage.parked():
			car.global_transform = car_at
			return "the garage has the wagon %s, the check wanted it %s" % [garage.parked(), home]
		var belt := _item(bays, "skibelt")
		if belt.is_empty() or belt.price != 15:
			car.global_transform = car_at
			return "with the wagon %s the garage does not sell the ski lift's belt for 15: %s" % ["in" if home else "away", bays]
		if not home and bays.size() > 1:
			car.global_transform = car_at
			return "the garage works on a wagon that is not there: %s" % [bays]
		_buy(road, belt)
		if not SkiHill.has("belt") or GameState.g.coins != 5:
			car.global_transform = car_at
			return "the belt bought: found %s, %d coins left of 20" % [SkiHill.book().found, GameState.g.coins]
		if not _item(garage.wares(), "skibelt").is_empty():
			car.global_transform = car_at
			return "the garage sells a second belt"
	car.global_transform = car_at
	# the key, for any fish
	var bait: FishingVillage = road.village
	GameState.g.erase("ski")
	Pond.bag().clear()
	_buy(road, _item(bait.wares(), "skikey"))
	if SkiHill.has("key") or not Pond.bag().is_empty():
		return "the bait shop gives its key away for an empty pail"
	var fish: Array = FishData.TYPES.keys().slice(0, 2)
	Pond.bag().append_array(fish)
	_buy(road, _item(bait.wares(), "skikey"))
	if not SkiHill.has("key") or Pond.bag().size() != 1:
		return "the bait shop's key for a fish: found %s, %d of 2 fish left" % [SkiHill.book().found, Pond.bag().size()]
	if not _item(bait.wares(), "skikey").is_empty():
		return "the bait shop still has the key it gave"
	Pond.bag().clear()
	# the gear, frozen into the mine's wall
	var mine: CrystalMine = road.mine
	var gear: SkiGear = mine.ski_gear
	GameState.g.erase("ski")
	GameState.g.hasPick = false
	if gear.global_position.distance_to(mine.cave.global_transform * Vector3(CrystalMine.CAGE.x, 0, CrystalMine.CAGE.y)) > 10.0:
		return "the old gear is over 10 m from the mine's cage"
	for V in mine.mining.veins:
		if gear.global_position.distance_to(V.node.global_position) < 1.5:
			return "the old gear crowds a vein"
	var was_down := mine._down
	mine._down = true
	gear.refresh()
	var bare := gear.prompt()
	GameState.g.hasPick = true
	GameState.n["sel"] = "pick"
	GameState.n["handsFree"] = false
	var ready := gear.prompt()
	for i in 3:
		if SkiHill.has("gear"):
			mine._down = was_down
			return "the old gear came free after %d blows" % i
		gear.blow()
	mine._down = was_down
	if bare != "An old gear, frozen in. You need a pick" or ready != "E: chip free":
		return "the old gear says '%s' without a pick and '%s' with one" % [bare, ready]
	if not SkiHill.has("gear") or gear.visible:
		return "after three blows the old gear is %s and %s" % ["found" if SkiHill.has("gear") else "not found", "still there" if gear.visible else "gone"]
	return ""


static func _item(items: Array, id: String) -> Dictionary:
	for it in items:
		if it.id == id:
			return it
	return {}


## Through the counter's own till.
static func _buy(road: Node3D, it: Dictionary) -> void:
	road.get_tree().get_first_node_in_group("hud")._buy("", it)


## One chair's physics (ski_chair.gd), numbers only.
static func _swing() -> String:
	var c := SkiChair.new()
	c.pitch = 0.3
	var up: Array[float] = []   # when it swings through the middle, forward
	var t := 0.0
	var last := c.pitch
	while t < 40.0:
		_push(c, 1)
		t += DT
		if last < 0.0 and c.pitch >= 0.0:
			up.append(t)
		last = c.pitch
	if up.size() < 3 or absf(up[1] - up[0] - 3.0) > 0.2:
		return "a ski chair let go swings through the middle at %s, want 3 s apart" % [up.slice(0, 3)]
	if absf(c.pitch) > 0.03:
		return "a ski chair still swings %.3f rad after 40 s" % c.pitch
	for pull in [1.0, -1.0]:   # the lift pulls away: it hangs back; it stops: it swings on
		c = SkiChair.new()
		var far := 0.0
		for _k in 90:
			_push(c, 1, pull)
			far = maxf(far, -c.pitch * pull)
		if far < 0.05 or far > 0.3:
			return "a ski chair pulled at %.0f m/s2 swung %.3f rad against it" % [pull, far]
	c = SkiChair.new()
	_push(c, 3600, 0.0, Vector2(0, 8))
	var lee := c.roll
	_push(c, 60, 0.0, Vector2(0, 8))
	if lee < 0.05 or absf(c.roll - lee) > 0.005:
		return "in a steady cross wind a ski chair hangs at %.3f, then %.3f rad" % [lee, c.roll]
	c = SkiChair.new()
	var most := Vector2.ZERO
	for _k in 3600:   # rocked in time with itself, in a gale that helps
		var with := Vector2(1.0 if c.roll_speed >= 0.0 else -1.0, 1.0 if c.pitch_speed >= 0.0 else -1.0)
		_push(c, 1, 0.0, Vector2(with.y, with.x) * 14.0, 1.0, with)
		most = most.max(Vector2(absf(c.pitch), absf(c.roll)))
	if most.x > 0.5 or most.y > 0.35 or most.x < 0.2:
		return "rocked in a gale a ski chair swings %.2v rad (pitch, roll), its stops are 0.5 and 0.35" % most
	c = SkiChair.new()
	var deep := 0.0
	for _k in 900:
		_push(c, 1, 0.0, Vector2.ZERO, 1.0)
		deep = maxf(deep, c.drop)
	if deep < 0.27 or absf(c.drop - 0.25) > 0.02:
		return "sat on, a ski chair dips to %.2f m and settles at %.2f" % [deep, c.drop]
	var ends: Array[float] = []
	for step in [1.0 / 144.0, 1.0 / 60.0, 1.0 / 15.0, 2.0]:   # fast, usual, slow, a freeze
		c = SkiChair.new()
		c.pitch = 0.3
		for _k in maxi(5, roundi(10.0 / step)):
			c.step(step, 0.0, Vector2.ZERO, 0.0, Vector2.ZERO)
			if not is_finite(c.pitch) or absf(c.pitch) > 0.5:
				return "stepped by %.3f s a ski chair swings to %f" % [step, c.pitch]
		ends.append(c.pitch)
	if absf(ends[0] - ends[1]) > 0.02:
		return "after 10 s a ski chair is at %.3f rad at 144 steps a second and %.3f at 60" % [ends[0], ends[1]]
	return ""


static func _push(c: SkiChair, n: int, pull := 0.0, wind := Vector2.ZERO, load := 0.0, lean := Vector2.ZERO) -> void:
	for _k in n:
		c.step(DT, pull, wind, load, lean)


static func _hours() -> String:
	for w in [[6.9, "", false], [7.0, "", true], [19.9, "", true], [20.0, "", false], [29.0, "", false], [12.0, "blizzard", false], [12.0, "fog", true]]:
		if SkiHill.open_at(w[0], w[1]) != w[2]:
			return "at %.1f in '%s' the lift's hours say %s" % [w[0], w[1], not w[2]]
	return ""


## The cable: over the snow by a chair and 2.4 m, no jumps in it, its towers clear of the roads, the sled run, the ski run and the pass hut.
static func _line(road: Node3D) -> String:
	var L: SkiLine = road.ski.lift.line
	var feet := [Vector2(L.foot.x, L.foot.z), Vector2(L.top.x, L.top.z)]
	var last := L.at(0.0).origin
	for i in range(1, int(L.length() * 2.0)):
		var at := L.at(i * 0.5).origin
		if at.distance_to(last) > 0.6:
			return "the lift's cable jumps %.2f m at %.0f m" % [at.distance_to(last), i * 0.5]
		last = at
		var p := Vector2(at.x, at.z)
		if minf(p.distance_to(feet[0]), p.distance_to(feet[1])) < 12.0:
			continue
		var over := at.y - _ground(road, at.x, at.z)
		if is_nan(over) or over < 4.6:
			return "the lift's cable is %.2f m over the snow at %.0f m, %.0v" % [over, i * 0.5, p]
	if L.at(L.length()).origin.distance_to(L.at(0.0).origin) > 0.1 or L.at(20).basis.z.dot(L.top - L.foot) < 0.0:
		return "the lift's cable does not close, or its uphill side is not first"
	for t in L.towers():
		var o := t.origin
		if SledRun.on_run(o.x, o.z, 1.0) or road._dist_to_path(o) < 8.0 or SkiLine.off_run(o.x, o.z) < 8.5:
			return "a lift tower stands in the way at %.0v" % o
		if absf(o.y - _ground(road, o.x, o.z)) > SkiLine.RAISE + 0.05:
			return "a lift tower's foot is %.2f m off the snow at %.0v" % [o.y - _ground(road, o.x, o.z), o]
	for hut: Transform3D in road.props_at["passhut"]:
		if Vector2(hut.origin.x, hut.origin.z).distance_to(feet[1]) < 8.0:
			return "the lift's top crowds the pass hut"
	return ""


## Bodies the ground is made of, for the shape tests to look past.
static func _land_bodies(road: Node3D) -> Array[RID]:
	var out: Array[RID] = []
	for b in road.find_children("Road_terrain*_col", "StaticBody3D", true, false) + road.find_children("Road_surface*_col", "StaticBody3D", true, false):
		out.append(b.get_rid())
	return out


## The lot is never bare: something stands within 6 m of anywhere on it, but the run's end and the wagon's way in, which is open.
static func _full(road: Node3D) -> String:
	var space := road.get_world_3d().direct_space_state
	var c := MapSites.at("ski")
	var y := _ground(road, SkiHill.WAY[-1].x, SkiHill.WAY[-1].y)
	var q := PhysicsShapeQueryParameters3D.new()
	var near := CylinderShape3D.new()
	near.radius = 6.0
	near.height = 0.8
	q.shape = near
	q.exclude = _land_bodies(road)
	var bare := 0
	var at := Vector2.ZERO
	for i in range(-17, 18):
		for j in range(-17, 18):
			var p := c + Vector2(i, j) * 2.0
			if p.distance_to(c) > 34.0 or SkiHill.off_way(p) < 7.0 or SkiLine.off_run(p.x, p.y) < 7.0:
				continue
			q.transform = Transform3D(Basis(), Vector3(p.x, y + 0.9, p.y))
			if space.intersect_shape(q, 1).is_empty():
				bare += 1
				at = p
	if bare > 0:
		return "the ski lot is bare in %d places, one at %.0v" % [bare, at]
	var car := CylinderShape3D.new()
	car.radius = 1.6
	car.height = 1.0
	q.shape = car
	for k in SkiHill.WAY.size() - 1:
		for t in 8:
			var p: Vector2 = SkiHill.WAY[k].lerp(SkiHill.WAY[k + 1], t / 7.0)
			q.transform = Transform3D(Basis(), Vector3(p.x, _ground(road, p.x, p.y) + 1.0, p.y))
			for hit in space.intersect_shape(q, 4):
				return "%s stands on the wagon's way into the ski lot at %.0v" % [hit.collider.get_path(), p]
	var man := CapsuleShape3D.new()
	man.radius = 0.35
	man.height = 1.6
	q.shape = man
	for spot in road.ski.doors():
		q.transform = Transform3D(Basis(), spot + Vector3.UP * 1.05)
		for hit in space.intersect_shape(q, 4):
			return "%s stands in a doorway of the ski lot at %.1v" % [hit.collider.get_path(), spot]
	return ""


## From where you get off, every place the keeper can reach on foot, jumping too: the deck, the gate and the way down the run, and nowhere else.
static func _top(road: Node3D) -> String:
	var space := road.get_world_3d().direct_space_state
	var L: SkiLine = road.ski.lift.line
	var off := L.at(L.top_s()).origin
	var man := CapsuleShape3D.new()
	man.radius = 0.28
	man.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = man
	var up := (Gait.JUMP * Gait.JUMP) / (2.0 * 9.8) + 0.1
	var c0 := Vector2i(roundi(off.x * 2.0), roundi(off.z * 2.0))
	var y0 := _stand(space, off.x, off.z, off.y)
	var seen := {c0: y0}
	var todo: Array[Vector2i] = [c0]
	var far := 0.0
	var deck := false
	var gate := false
	var down := false
	var g: Vector3 = road.ski.gate.origin
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if seen.has(n):
				continue
			var x := n.x * 0.5
			var z := n.y * 0.5
			var y := _stand(space, x, z, seen[c] + up + 1.0)
			if is_nan(y) or y > seen[c] + up:   # too high to jump on to
				continue
			var free := false
			for lift in [0.12, up]:   # walking, or over it in a jump
				q.transform = Transform3D(Basis(), Vector3(x, maxf(y, seen[c]) + lift + 0.75, z))
				free = free or space.intersect_shape(q, 1).is_empty()
			if not free:
				continue
			seen[n] = y
			if SkiHill.off_lot(x, z) < 5.0:   # past the fences' ends
				down = true
				continue
			var run := SkiLine.off_run(x, z)
			var at_deck: Vector3 = road.ski.deck.affine_inverse() * Vector3(x, y, z)
			var top := 0.0 if absf(at_deck.x) < 2.3 and absf(at_deck.z) < 1.6 else SkiLine.off_top(x, z)   # the deck stands out over the drop
			if minf(run - 11.0, top) > 1.0:
				return "from the top of the lift the keeper gets away at (%.0f, %.1f, %.0f): %.0f m off the run, %.0f m past the top's fence" % [x, y, z, run, top]
			far = maxf(far, run if top > 1.0 else 0.0)
			gate = gate or Vector2(x - g.x, z - g.z).length() < 0.6
			deck = deck or Vector3(x, y, z).distance_to(road.ski.deck.origin) < 0.8
			todo.append(n)
			if seen.size() > 40000:
				return "from the top of the lift the keeper can walk on and on"
	if not (deck and gate and down):
		return "from the top of the lift: the lookout %s, the gate %s, the lot at the bottom %s" % [deck, gate, down]
	if SkiLine.off_run(road.ski.deck.origin.x, road.ski.deck.origin.z) < 6.0:
		return "the lookout deck stands on the ski run"
	for u: Vector3 in [road.ski.bench.origin, road.ski.viewer()]:
		var found := false
		for n in road.get_tree().get_nodes_in_group("interactables"):
			if n is Usable and n.global_position.distance_to(u) < 1.8 and n.label.is_valid() and String(n.label.call()).begins_with("E: "):
				found = true
		if not found:
			return "nothing to use on the lookout deck at %.1v" % u
	return ""


## The highest thing to stand on at x, z under `from`; NAN where there is none.
static func _stand(space: PhysicsDirectSpaceState3D, x: float, z: float, from: float) -> float:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, from, z), Vector3(x, from - 40.0, z), 1))
	return NAN if hit.is_empty() else hit.position.y


## In the notebook's Quests from your first visit, or your first part: every part with a way there, and the motor and lever open it at that page.
static func _quest(road: Node3D, player: CharacterBody3D) -> String:
	var tree := road.get_tree()
	var hill: SkiHill = road.ski
	var paged := func() -> int: return NbContent.quest_pages().filter(func(p): return p.kind == "ski").size()
	player.global_position = hill.to_global(Vector3(300, 60, 0))
	GameState.g.erase("ski")
	hill._physics_process(0.0)
	if paged.call() != 0:
		return "the ski lift is in the notebook before you have been there"
	SkiHill.give("gear")
	if paged.call() != 1 or NbContent.quest_pages().size() % 2 != 0:
		return "with a part found the notebook has %d ski lift pages" % paged.call()
	GameState.g.erase("ski")
	player.global_position = hill.lever.global_position + Vector3(0, 0.3, 0)
	hill._physics_process(0.0)
	if paged.call() != 1:
		return "a visit to the ski hill does not put the lift in the notebook"
	var map := DriveMap.of(tree)
	for place in SkiHill.ERRANDS.values().map(func(E): return E[2]) + [SkiHill.PLACE]:
		if map.named(place).is_empty():
			return "the notebook sends you to %s, which is not on the map" % place
	var nb := tree.get_first_node_in_group("notebook") as Notebook
	if nb == null:
		return "no notebook to read about the ski lift in"
	var was: Dictionary = GameState.g.get("route", {})
	GameState.g.route = {}
	nb.lead_to("Crystal Mine")
	var led: String = GameState.g.route.get("name", "")
	nb.lead_to("Crystal Mine")
	var cleared: bool = GameState.g.route.is_empty()
	GameState.g.route = was
	if led != "Crystal Mine" or not cleared:
		return "the notebook's way to the mine: flag at '%s', cleared by a second click: %s" % [led, cleared]
	for act: Callable in [hill._at_motor, hill._at_lever, hill.read]:
		act.call()
		var kind: String = NbContent.book_pages()[nb.spread * 2].kind
		var up := nb.open
		nb.close()
		if not up or kind != "ski":
			return "%s opens the notebook: %s, at its %s page" % [act.get_method(), up, kind]
	return ""


## Broken until it is mended by hand, then running for good.
static func _broken(road: Node3D, player: CharacterBody3D) -> String:
	var hill: SkiHill = road.ski
	var tree := road.get_tree()
	player.global_position = hill.lever.global_position + Vector3(0, 0.3, 0)
	for miss in ["", "belt", "gear", "key", "chair"]:   # "": everything
		GameState.g.erase("ski")
		for p in SkiHill.PARTS:
			if miss != "" and p != miss:
				SkiHill.give(p)
		hill.reset()
		hill.fit()
		for p in SkiHill.PARTS:
			if hill.fits[p].visible != (miss != "" and p != miss):
				return "with the %s missing the lift's motor shows its %s %s" % [miss, p, hill.fits[p].visible]
		if miss != "" and miss != "chair":
			hill.hang(true)
		if hill.lift.whole() != (miss != "" and miss != "chair"):
			return "with the %s missing every chair on the cable is %s" % [miss, hill.lift.whole()]
		hill.pull()
		if miss == "":   # the chair that fell lies on the snow, not in it
			var body := hill.lift.chairs[0].node as MeshInstance3D
			var low := INF
			var high := -INF
			for v: Vector3 in body.mesh.get_faces():
				var q := body.global_transform * v
				var over := q.y - _ground(road, q.x, q.z) if int(v.x * 1000.0) % 40 == 0 else NAN   # a few of them will do
				if not is_nan(over):
					low = minf(low, over)
					high = maxf(high, over)
			if low < -0.3 or low > 0.02 or high < 0.5:
				return "the fallen chair lies from %.2f to %.2f m over the snow" % [low, high]
		if SkiHill.book().runs or hill.lift.speed != 0.0:
			return "the lift starts with the %s missing" % (miss if miss != "" else "belt, gear, key and a chair")
		var says := hill.wrong()
		if says.is_empty() or miss != "" and says != [SkiHill.NAMES[miss]]:
			return "with the %s missing the lever says %s" % [miss, says]
	hill.hang(true)   # the last thing wrong was the chair
	if hill.lift.board(player, false):
		return "a chair can be boarded before the lift runs"
	var fired := [0]
	hill.started.connect(func(): fired[0] += 1, CONNECT_ONE_SHOT)
	hill.pull()
	var t := 0.0
	while t < 15.0 and not (hill.lift.speed >= SkiLift.SPEED and hill.lift.lit() == hill.lift.line.towers().size()):
		await tree.physics_frame
		t += tree.root.get_physics_process_delta_time()
	if not SkiHill.book().runs or fired[0] != 1 or t >= 15.0:
		return "15 s after the lever the lift runs %s at %.1f m/s with %d lamps lit" % [SkiHill.book().runs, hill.lift.speed, hill.lift.lit()]
	if not Sfx._holds.has("bed_lift") or Sfx._holds["bed_lift"].vol < 0.2:
		return "the lift's motor makes no sound"
	hill.reset()   # as a loaded save comes back
	if not hill.lift.whole() or not hill.wrong().is_empty() or not SkiHill.book().runs:
		return "a mended lift comes back broken from a save: %s" % [hill.wrong()]
	return ""


## A ride up and one down, ticked by hand so a minute takes a moment: on time, never into the snow or a tower however hard you rock, put
## down on your feet; closing time, a blizzard or something else standing you up never strands you.
static func _ride(road: Node3D, player: CharacterBody3D) -> String:
	var hill: SkiHill = road.ski
	var lift := hill.lift
	var event := String(GameState.n.get("event", ""))
	var hold := NightClock.hold
	SkiHill.book().merge({"fitted": SkiHill.PARTS.duplicate(), "chair": true, "runs": true}, true)
	hill.reset()
	hill._fresh = false
	for n: Node in [hill, lift]:
		n.set_physics_process(false)
	var why := ""
	for way in [[false, "", ""], [true, "", ""], [false, "late", ""], [false, "blizzard", ""], [true, "", "rock"], [false, "", "rock"], [false, "stood", ""]]:
		GameState.n.event = ""
		NightClock.hold = 12.0
		for i in 60 * 5:
			_tick(hill)
		why = await _one_ride(road, player, way[0], way[1], way[2])
		if why != "":
			why = "riding %s%s%s: %s" % ["down" if way[0] else "up", " " + way[1] if way[1] else "", " rocking" if way[2] else "", why]
			break
	for key in ["forward", "back", "left", "right"]:
		Input.action_release(key)
	lift.get_off()
	for n: Node in [hill, lift]:
		n.set_physics_process(true)
	GameState.n.event = event
	NightClock.hold = hold
	return why


static func _tick(hill: SkiHill) -> void:
	hill._physics_process(1.0 / 60.0)
	hill.lift._physics_process(1.0 / 60.0)


static func _one_ride(road: Node3D, player: CharacterBody3D, down: bool, turn: String, rock: String) -> String:
	var hill: SkiHill = road.ski
	var lift := hill.lift
	var L := lift.line
	var tree := road.get_tree()
	if not lift.board(player, down):
		return "the running lift takes nobody"
	var t := 0.0
	while not lift.riding() and t < 20.0:
		_tick(hill)
		t += 1.0 / 60.0
	if not lift.riding() or not player.seated:
		return "no chair came in 20 s"
	if player.hands._layer.visible:
		return "the hands show in the seat"
	t = 0.0
	var ends := [L.foot, L.top]
	var most := 0.0
	while lift.riding() and t < 100.0:
		if t > 30.0 and turn == "late":
			NightClock.hold = 20.5
		if t > 30.0 and turn == "blizzard":
			GameState.n.event = "blizzard"
		if t > 30.0 and turn == "stood":
			player.stand(_at_ground(road, player.global_position))
			_tick(hill)
			break
		if rock != "":
			Snowfall.wind = Vector2(5, 0)   # as hard as it ever blows; it sets itself again next frame. Rocked in time with its swing, as hard as it goes
			var sw: SkiChair = lift.chairs[lift._seat].swing
			for k in [["forward", sw.pitch_speed >= 0.0], ["back", sw.pitch_speed < 0.0], ["left", sw.roll_speed >= 0.0], ["right", sw.roll_speed < 0.0]]:
				if k[1]:
					Input.action_press(k[0])
				else:
					Input.action_release(k[0])
			most = maxf(most, absf(sw.pitch) + absf(sw.roll))
		_tick(hill)
		t += 1.0 / 60.0
		if not lift.riding() or int(t * 60.0) % 6 != 0:
			continue
		var n: Node3D = lift.chairs[lift._seat].node
		for x in [-0.62, 0.62]:
			var q := n.global_transform * Vector3(x, -2.3, 0.0)
			if minf(Vector2(q.x - ends[0].x, q.z - ends[0].z).length(), Vector2(q.x - ends[1].x, q.z - ends[1].z).length()) > 14.0 and q.y - _ground(road, q.x, q.z) < 1.2:
				return "the seat is %.2f m over the snow at %.0v" % [q.y - _ground(road, q.x, q.z), q]
			for w in L.towers():
				if Vector2(q.x - w.origin.x, q.z - w.origin.z).length() < 0.36 + 0.3:
					return "the seat swings into a tower at %.0v" % w.origin
		var box := PhysicsShapeQueryParameters3D.new()
		box.shape = BoxShape3D.new()
		box.shape.size = Vector3(1.3, 0.9, 0.5)
		box.transform = n.global_transform * Transform3D(Basis(), Vector3(0, -1.85, 0.05))
		box.collision_mask = 1
		box.exclude = _land_bodies(road) + [player.get_rid()]
		for hit in road.get_world_3d().direct_space_state.intersect_shape(box, 4):
			if String(hit.collider.name).begins_with("FenceWall"):   # its rails end a metre lower
				continue
			return "the chair runs into %s at %.0v" % [hit.collider.get_path(), n.global_position]
		if player.global_position.distance_to(n.global_position) > 3.5:
			return "the keeper is %.1f m from the chair" % player.global_position.distance_to(n.global_position)
	for key in ["forward", "back", "left", "right"]:
		Input.action_release(key)
	if rock != "" and most < 0.35:
		return "rocking swings it only %.2f rad" % most
	if turn != "stood" and (t < 50.0 or t > 90.0):
		return "it takes %.0f s" % t
	if lift.riding() or lift.rider != null or player.seated or not player.hands._layer.visible or absf(player.cam.rotation.z) > 0.001:
		return "after %.0f s the keeper is still riding %s, seated %s, hands %s, camera tilted %.3f" % [t, lift.riding(), player.seated, player.hands._layer.visible, player.cam.rotation.z]
	if turn != "stood":
		for i in 40:
			await tree.physics_frame
		var end: Vector3 = ends[0] if down else ends[1]
		if not player.is_on_floor() or player.global_position.distance_to(end) > 5.0:
			return "the keeper stands %.1f m from the end, on the ground %s" % [player.global_position.distance_to(end), player.is_on_floor()]
	if turn in ["late", "blizzard"]:
		for i in 60 * 5:
			_tick(hill)
		if lift.speed != 0.0 or lift.board(player, true):
			return "closed, the lift still runs at %.1f m/s" % lift.speed
	return ""


static func _at_ground(road: Node3D, at: Vector3) -> Vector3:
	return Vector3(at.x, _ground(road, at.x, at.z) + 0.05, at.z)


## A new winter from the ending breaks it all again; a first start after hours still runs when you get off at the top; boarding from right on
## the mark leaves you on the snow; and in a blizzard the prompt blames the blizzard.
static func _later(road: Node3D, player: CharacterBody3D) -> String:
	var hill: SkiHill = road.ski
	var lift := hill.lift
	var tree := road.get_tree()
	var event := String(GameState.n.get("event", ""))
	var hold := NightClock.hold
	var g := GameState.g
	var bad: Array[String] = []
	SkiHill.book().merge({"fitted": SkiHill.PARTS.duplicate(), "chair": true, "runs": true}, true)
	hill.reset()
	GameState.g = GameState.fresh_game()   # night_flow.gd's restart
	_tick(hill)
	if lift.whole() or hill.fits.gear.visible or hill._flames.visible or lift.speed > 0.0:
		bad.append("after a new winter the lift is still mended to look at: chairs %s, gear %s, fire %s, %.1f m/s" % [lift.whole(), hill.fits.gear.visible, hill._flames.visible, lift.speed])
	for p in SkiHill.PARTS:
		SkiHill.give(p)
	hill.fit()
	hill.hang(true)
	hill.pull()
	if not SkiHill.book().runs:
		bad.append("in a new winter the lift cannot be mended: %s" % [hill.wrong()])
	GameState.g = g
	hill.reset()

	NightClock.hold = 22.0
	hill._fresh = true
	player.global_position = lift._mark(lift.line.top_s()).origin + Vector3.UP * 0.05
	for i in 60 * 6:
		_tick(hill)
	if lift.speed < SkiLift.SPEED:
		bad.append("first started at 10 PM, the lift stops as you get off at the top")
	player.global_position = lift.line.foot + Vector3(90, 5, -60)
	_tick(hill)
	if hill._fresh:
		bad.append("first started at 10 PM, the lift never stops")

	NightClock.hold = 12.0
	for i in 60 * 5:
		_tick(hill)
	player.global_position = Vector3(400, 60, 400)
	await tree.physics_frame
	await tree.physics_frame
	var mark := lift._mark(0.0).origin
	player.global_position = mark + Vector3.UP * 0.02
	await tree.physics_frame
	await tree.physics_frame
	lift.board(player, false)
	if player.global_position.distance_to(mark) > 0.2:
		bad.append("boarding from on the mark lifts the keeper %.2f m" % player.global_position.distance_to(mark))
	lift.get_off()
	GameState.n.event = "blizzard"
	for i in 60 * 5:
		_tick(hill)
	if not hill._board_says().contains("blizzard"):
		bad.append("in a blizzard at noon the lift says '%s'" % hill._board_says())
	GameState.n.event = event
	NightClock.hold = hold
	hill.reset()
	return "; ".join(bad)


## Where the ski run lies: downhill all the way, its gates and jumps in order and apart, nothing standing in it.
static func _run_line(road: Node3D) -> String:
	var run: SkiRun = road.ski.run
	var L := SkiRun.length()
	if L < 165.0 or L > 195.0:
		return "the ski run is %.0f m long" % L
	var last := INF
	for i in int((L - 25.0) / 5.0):
		var p := SkiRun.along(i * 5.0)
		var y := _ground(road, p.x, p.y)
		if is_nan(y) or y > last + 0.05:
			return "the ski run climbs from %.2f to %.2f %d m along" % [last, y, i * 5]
		last = y
	var on: Array = SkiRun.GATES + SkiRun.JUMPS
	on.sort_custom(func(a, b): return a[0] < b[0])
	if SkiRun.GATES.size() != 8 or SkiRun.JUMPS.size() != 3:
		return "the ski run has %d gates and %d jumps" % [SkiRun.GATES.size(), SkiRun.JUMPS.size()]
	for i in on.size():
		if i > 0 and on[i][0] - on[i - 1][0] < 6.0 or on[i][0] < 10.0 or on[i][0] > L - SkiRun.RUNOUT - 5.0 or absf(on[i][1]) + 1.9 > SkiRun.LANE:
			return "something on the ski run stands badly at %s" % [on[i]]
	for j in SkiRun.JUMPS:   # nor do you fly up into a chair
		for far in range(0, 11, 2):
			var p := SkiRun.along(j[0] + far, j[1])
			if SkiLine.near(p.x, p.y) < SkiLine.HALF + 1.2:
				return "the jump %.0f m along flies you under the lift" % j[0]
	for g in SkiRun.GATES:
		for side in [-SkiRun.WIDE, SkiRun.WIDE]:
			var p := SkiRun.along(g[0], g[1] + side)
			if SkiLine.near(p.x, p.y) < SkiLine.HALF + 1.0:
				return "a chair passes over a pole of the gate %.0f m along" % g[0]
	var stand := []
	var lamps: Array = (road.ski as SkiHill).slope_lamps.map(func(l): return Vector2(l.node.global_position.x, l.node.global_position.z))   # outside the fence, at 9 m
	for cell in road.scatter._taken.values():   # every tree and piece of clutter: x, z, radius
		for q in cell:
			if lamps.any(func(l): return l.distance_to(Vector2(q[0], q[1])) < 0.1):
				continue
			if SkiLine.off_run(q[0], q[1]) < 9.0 and SkiHill.off_lot(q[0], q[1]) > 0.0:
				stand.append(Vector3(q[0], SkiLine.off_run(q[0], q[1]), q[1]).snapped(Vector3.ONE * 0.1))
	if not stand.is_empty():
		return "%d trees or clutter stand on the ski run: %s" % [stand.size(), stand]
	for q in [["Kicker", Vector2(2.5, 2.3), 0.16], ["SkiRack", Vector2(1.8, 1.1), 0.05]]:   # their own snow runs out under the hill's, all round
		for n: Node3D in road.ski.run.find_children(q[0] + "*", "Node3D", false, false):
			for i in 24:
				var a := i * TAU / 24.0
				var k := 1.0 / maxf(absf(cos(a)), absf(sin(a)))
				var rim := n.global_transform * Vector3(cos(a) * k * q[1].x, -q[2], minf(sin(a) * k * q[1].y, q[1].y))
				if rim.y > _ground(road, rim.x, rim.z) + 0.02:
					return "%s's snow stands %.2f m off the hill at %.1v" % [n.name, rim.y - _ground(road, rim.x, rim.z), rim]
	var man := CapsuleShape3D.new()
	man.radius = 0.35
	man.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = man
	q.collision_mask = 1
	q.exclude = _land_bodies(road)
	for i in range(3, int(L) - 1):
		for x in [-0.9, -0.6, -0.3, 0.0, 0.3, 0.6, 0.9]:
			var off: float = x * SkiRun.reach(float(i))
			var p := SkiRun.along(float(i), off)
			q.transform = Transform3D(Basis(), Vector3(p.x, run.top(p) + 1.1, p.y))
			for hit in road.get_world_3d().direct_space_state.intersect_shape(q, 2):
				if hit.collider is CharacterBody3D:
					continue
				return "%s stands on the ski run %d m along, %.1f m off its middle" % [hit.collider.get_path(), i, off]
	return ""


## One way down: `how` is "steer" (through every gate), "tuck" (that, and low for speed), "" (nobody steers), "left" and "right" (hard over).
static func _down(road: Node3D, player: CharacterBody3D, how: String) -> String:
	var run: SkiRun = road.ski.run
	run.begin(player)
	if not run.riding or not player.seated:
		return "the skis do not go on"
	var t := 0.0
	var trace := ""
	while t < 90.0 and not (run.done and run.v < 0.01):
		if int(t / DT) % 60 == 0:
			trace += "%.0f:%.1f/%.1f " % [run.s, run.v, run.x]
		run.auto = run.steer(how == "tuck") if how in ["steer", "tuck"] else {"": 0.0, "left": -1.0, "right": 1.0}[how]
		run.tuck = how == "tuck" and absf(run.auto) < 0.55   # up again to turn
		run._physics_process(DT)
		t += DT
		var p := Vector2(run.at.x, run.at.z)
		if absf(run.x) > SkiRun.reach(run.s) + 0.05 or SkiLine.off_run(p.x, p.y) > 7.6:
			return "the skier is %.1f m off the run's middle, %.0f m along" % [run.x, run.s]
		var over := run.at.y - run.top(p)
		if over < -0.02 or over > 2.2:
			return "the skis are %.2f m over the snow %.0f m along" % [over, run.s]
		if int(t / DT) % 10 == 0 and absf(run.top(p) - _ground(road, p.x, p.y)) > SkiRun.KH + 0.06:
			return "the run's snow is %.2f off the ground %.0f m along" % [run.top(p) - _ground(road, p.x, p.y), run.s]
	run.auto = INF
	run.tuck = false
	print("ski run, %s: %.1f s, %d gates, %d jumps, %d stars" % [how if how else "hands off", run.time, run.passed.size(), run.hops, run.stars])
	if OS.has_environment("SKI_TRACE"):   # metres along : speed / metres off the middle, each second
		print("    %s gates %s" % [trace, run.passed.keys()])
	if not run.done:
		return "after %.0f s the skier is %.0f m along" % [t, run.s]
	return ""


static func _ski(road: Node3D, player: CharacterBody3D) -> String:
	var hill: SkiHill = road.ski
	var run := hill.run
	var tree := road.get_tree()
	var event := String(GameState.n.get("event", ""))
	var hold := NightClock.hold
	GameState.n.event = ""
	NightClock.hold = 12.0
	GameState.g.erase("ski")
	hill.reset()
	for n: Node in [hill, hill.lift, run]:
		n.set_physics_process(false)
	var why := await _ski_all(road, player, hill, run, tree)
	run.auto = INF
	run.tuck = false
	for key in ["forward", "back"]:
		Input.action_release(key)
	run.get_off()
	for n: Node in [hill, hill.lift, run]:
		n.set_physics_process(true)
	GameState.n.event = event
	NightClock.hold = hold
	return why


static func _ski_all(road: Node3D, player: CharacterBody3D, hill: SkiHill, run: SkiRun, tree: SceneTree) -> String:
	run.begin(player)
	if run.riding or run._says() != "":
		return "you can ski before the lift runs: '%s'" % run._says()
	SkiHill.book().merge({"fitted": SkiHill.PARTS.duplicate(), "chair": true, "runs": true}, true)
	hill.reset()
	hill._fresh = false
	if not run._says().begins_with("E: "):
		return "with the lift running the gate says '%s'" % run._says()
	GameState.n.event = "blizzard"
	run.begin(player)
	if run.riding:
		return "you can ski in a blizzard"
	GameState.n.event = ""
	for how in ["", "left", "right", "steer", "tuck"]:
		var why := _down(road, player, how)
		if why != "":
			return "skiing %s: %s" % [how if how else "hands off", why]
		if how == "steer":
			if run.passed.size() != 8 or run.hops < 3 or run.stars != 3:
				return "skiing %s: %d gates, %d jumps, %.1f s, %d stars" % [how, run.passed.size(), run.hops, run.time, run.stars]
			if run.time < 18.0 or run.time > 40.0:
				return "skiing %s takes %.1f s" % [how, run.time]
		if how == "tuck" and run.time > SkiRun.PAR - SkiRun.HAT:
			return "even in a tuck the hat's time is out of reach: %.1f s" % run.time
		if not run._hud.shown():
			return "no card at the finish"
		run.get_off()
		if player.seated or run._hud.shown() or not player.hands._layer.visible:
			return "after the run: seated %s, card up %s, hands %s" % [player.seated, run._hud.shown(), player.hands._layer.visible]
	# the tuck still held over the finish leaves the card up; let go, E puts you back at the gate, and W then takes the skis off
	run.begin(player)
	while not run.done:
		run.auto = run.steer()
		run._physics_process(DT)
	run.auto = INF
	Input.action_press("forward")
	for i in 60 * 6:
		run._physics_process(DT)
	if not run.riding or not run._hud.shown():
		return "W held over the finish takes the skis and the card away"
	Input.action_release("forward")
	run._physics_process(DT)
	Input.action_press("interact")
	hill.lift.speed = maxf(hill.lift.speed, 1.0)
	run._physics_process(DT)
	Input.action_release("interact")
	Input.action_press("forward")   # already pushing off while the screen goes black
	for i in 40:
		await tree.physics_frame
		run._physics_process(DT)
	Input.action_release("forward")
	if not run.riding or run.done or run.s > 20.0:
		return "E at the finish does not start another run: on skis %s, %.0f m along" % [run.riding, run.s]
	run.get_off()
	run.begin(player)
	while not (run.done and run.v < 0.01):
		run.auto = run.steer()
		run._physics_process(DT)
	run.auto = INF
	run._physics_process(DT)
	Input.action_press("forward")
	run._physics_process(DT)
	Input.action_release("forward")
	if run.riding:
		return "W at the finish does not take the skis off"
	var book := str(SkiHill.book(), GameState.g.coins)
	# stopped halfway, and off
	run.begin(player)
	run.auto = 0.0
	while run.s < 60.0:
		run._physics_process(DT)
	run.auto = INF
	Input.action_press("back")
	for i in 60 * 6:
		run._physics_process(DT)
	Input.action_release("back")
	if run.v > 0.01:
		return "braking leaves the skier going %.1f m/s" % run.v
	run.get_off()
	for i in 40:
		await tree.physics_frame
	if not player.is_on_floor() or SkiLine.off_run(player.global_position.x, player.global_position.z) > 7.6:
		return "off the skis halfway the keeper is at %.1v, on the ground %s" % [player.global_position, player.is_on_floor()]
	if str(SkiHill.book(), GameState.g.coins) != book:
		return "a run left halfway changes the book: %s, was %s" % [str(SkiHill.book(), GameState.g.coins), book]
	# something else stands you up
	run.begin(player)
	player.stand(player.global_position + Vector3.UP * 0.1)
	run._physics_process(DT)
	if run.riding or not player.hands._layer.visible or tree.get_first_node_in_group("hud").sledding:
		return "stood up by something else, the keeper still skis: %s, hands %s" % [run.riding, player.hands._layer.visible]
	# another game
	run.begin(player)
	var g := GameState.g
	GameState.g = GameState.fresh_game()
	hill._physics_process(DT)
	GameState.g = g
	if run.riding or player.seated:
		return "a new winter starts with the skis on"
	hill.reset()
	return ""


## Coins for a star once a day each, and the prizes once each.
static func _pay() -> String:
	var g := GameState.g
	g.erase("ski")
	g["wardrobe"] = []
	var night: int = g.night
	var got := []
	for run in [[1, 0], [3, 0], [3, 0], [3, 1], [2, 1]]:
		g.night = night + run[1]
		var had := int(g.coins)
		got.append(SkiRun.pay(run[0]))
		if int(g.coins) - had != got[-1]:
			g.night = night
			return "skiing says it pays %d and pays %d" % [got[-1], int(g.coins) - had]
	g.night = night
	if got != [3, 6, 0, 9, 0]:
		return "three runs in a day and two the next pay %s" % [got]
	g.erase("ski")
	var won := [SkiRun.win(1, SkiRun.PAR + 9.0), SkiRun.win(3, SkiRun.PAR - 0.5), SkiRun.win(3, SkiRun.PAR - SkiRun.HAT - 0.1), SkiRun.win(3, SkiRun.PAR - SkiRun.HAT - 0.1)]
	if won != [["poster"], ["skis"], ["hat"], []]:
		return "the ski prizes came as %s" % [won]
	if not Wardrobe.owned("hat", "ski") or Wardrobe.cost({"hat": "ski"}) != 0:
		return "the ski hat won is not in the wardrobe: %s" % [g.wardrobe]
	var kept = JSON.parse_string(JSON.stringify(SkiHill.book()))
	if kept.won != SkiHill.book().won:
		return "the ski prizes come back from a save as %s" % [kept.won]
	return ""

## One skier past you standing on the run, 300 ways down.
static func _pass(road: Node3D, player: CharacterBody3D) -> String:
	var hill: SkiHill = road.ski
	var who := hill.people
	var hold := NightClock.hold
	GameState.g.erase("ski")
	SkiHill.book().merge({"fitted": SkiHill.PARTS.duplicate(), "chair": true, "runs": true, "down": 1}, true)
	NightClock.hold = 12.0
	hill.reset()
	who.set_process(false)
	player.global_position = Vector3(-70, player.global_position.y, 128)
	for i in 900:
		who.crowd(1.0 / 30.0, player.global_position)
		if who.walkers.all(func(e): return e.rig != null):
			break
		await road.get_tree().process_frame
	var e: Dictionary = who.walkers[0]
	for o in who.walkers:
		if o != e:
			who._hide(o)
	var bad := []
	var stuck := 0
	for n in 300:
		var l: float = [70.0, 35.0, 100.0, 130.0, 90.0][n % 5]
		var mid := SkiRun.along(l, [0.0, 1.5, -1.5][n % 3])
		who._car_pos = Vector3(mid.x, who._ground(mid.x, mid.y), mid.y)
		who._set_off(e)
		e.l = l - 24.0
		e.v = e.pace
		var trace := []
		for i in 30 * 20:
			who._tick_ski(e, 1.0 / 30.0)
			var d: float = e.rig.root.global_position.distance_to(who._car_pos)
			if d < 7.0:
				trace.append("l %.1f lane %.1f dodge %.1f v %.1f d %.2f" % [e.l - l, SkiPeople._lane(e.knots, e.l), e.dodge, e.v, d])
			if d < 1.2 and e.v > 0.3:
				bad.append("%s at %.0f" % [trace.slice(-24), l])
				break
			if e.l > l + 5.0:
				break
		stuck += int(e.l < l)
	NightClock.hold = hold
	hill.reset()
	who.set_process(true)
	if not bad.is_empty():
		return "%d of 300 skiers run into you: %s" % [bad.size(), bad[0]]
	return "%d of 300 skiers never get past you" % stuck if stuck > 0 else ""


## The edges: nobody to come yet, the closed sign once the lamps are up, dusk while you wait at the gate, midnight while you are on the run.
static func _late(road: Node3D, player: CharacterBody3D) -> String:
	var hill: SkiHill = road.ski
	var hold := NightClock.hold
	GameState.g.erase("ski")
	SkiHill.book().merge({"fitted": SkiHill.PARTS.duplicate(), "chair": true, "runs": true, "lamps": true}, true)
	GameState.n.event = ""
	NightClock.hold = 12.0
	hill.reset()
	hill._fresh = false
	var why: String = await _late_all(player, hill, hill.people, road.get_tree())
	NightClock.hold = hold
	hill.reset()
	return why


static func _late_all(player: CharacterBody3D, hill: SkiHill, who: SkiPeople, tree: SceneTree) -> String:
	who.set_process(false)
	var booth: Vector3 = who.keeper.at
	var cam := Camera3D.new()   # looking at the booth: he comes only while you look away
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	hill.add_child(cam)
	cam.global_position = booth + Vector3(-9, 2, -9)
	cam.look_at(booth + Vector3.UP)
	var was := tree.root.get_camera_3d()
	cam.current = true
	var jobs := 0
	var busy := false
	for i in 200:
		cam.make_current()   # the keeper's own takes it back
		who.crowd(1.0 / 30.0, booth + Vector3(-9, 0, -9))
		if who._warm >= 0 and not busy:
			jobs += 1
		busy = who._warm >= 0
		await tree.process_frame
	var came := who._any()
	was.current = true
	cam.free()
	if came:
		return "someone came while the booth was in view"
	if jobs > 1:
		return "with nobody to come yet the bodies were made %d times over" % jobs
	who.set_process(true)
	NightClock.hold = 2.0
	hill.lift.going = false
	hill.lift.speed = 0.0
	if not "midnight" in hill._board_says():
		return "with the lamps up the closed sign says '%s'" % hill._board_says()
	var run := hill.run
	NightClock.hold = 17.9
	player.global_position = hill.gate.origin + Vector3.UP
	run.set_physics_process(false)
	run.begin(player)
	NightClock.hold = 18.1
	for i in 60 * 20:
		if run.time >= 0.0:
			break
		run.auto = run.steer()
		run._physics_process(1.0 / 60.0)
	var dark := run.dark
	NightClock.hold = 0.1
	hill._process(0.0)
	var on: bool = hill.slope_lamps[0].light.visible
	run.auto = INF
	run.get_off()
	run.set_physics_process(true)
	if not dark:
		return "a run begun after 18:00 does not count as a night run"
	if not on:
		return "the lamps go out at midnight with you on the run"
	return ""


## Skiers go round: six minutes of the hill at work, then you in their way, then closing time with someone on a chair.
static func _people(road: Node3D, player: CharacterBody3D) -> String:
	var hill: SkiHill = road.ski
	var who := hill.people
	var tree := road.get_tree()
	var hold := NightClock.hold
	GameState.g.erase("ski")
	SkiHill.book().merge({"fitted": SkiHill.PARTS.duplicate(), "chair": true, "runs": true}, true)
	GameState.n.event = ""
	for w in [[12.0, "", 0, 0], [12.0, "", 1, 5], [19.0, "", 1, 3], [21.0, "", 1, 0], [12.0, "blizzard", 1, 0]]:
		SkiHill.book()["down"] = w[2]
		if SkiPeople.wanted(w[0], w[1]) != w[3]:
			return "at %.0f in '%s' with %d runs skied, %d skiers" % [w[0], w[1], w[2], SkiPeople.wanted(w[0], w[1])]
	NightClock.hold = 12.0
	hill.reset()
	hill._fresh = false
	var why: String = await _people_all(road, player, hill, who, tree)
	NightClock.hold = hold
	hill.reset()
	return why


static func _people_all(_road: Node3D, player: CharacterBody3D, hill: SkiHill, who: SkiPeople, tree: SceneTree) -> String:
	var away := Vector3(-70, player.global_position.y, 128)
	player.global_position = away
	who.set_process(false)
	for i in 900:
		who.crowd(1.0 / 30.0, away)
		if who.walkers.all(func(e): return e.rig != null):
			break
		await tree.process_frame
	if not who.walkers.all(func(e): return e.rig != null):
		return "the skiers never came"
	var seen := {}
	var step := func(at: Vector3) -> String:
		hill._physics_process(1.0 / 30.0)
		hill.lift._physics_process(1.0 / 30.0)
		who.crowd(1.0 / 30.0, at)
		var out: Array = who.walkers.filter(func(e): return e.state != "gone")
		for e in out:
			seen[str(e.n, e.state)] = true
			if not e.rig.root.skin.posed and e.state not in ["walk", "warm"]:
				return "%s (%s) holds poles with the guests' arm care on" % [e.name, e.state]
			if e.state in ["sit", "ride"]:
				continue
			var p: Vector3 = e.rig.root.global_position
			var gap: float = who._sole_gap(e.rig, SkiPeople.SKI_UP if e.state in ["ski", "glide", "queue", "gate"] else 0.0)
			if absf(gap) > (0.12 if e.state == "walk" else 0.05):   # a walker's toe-off reads as a gap
				return "%s (%s) has their feet %.2f m off the snow at %.1v" % [e.name, e.state, gap, p]
			if e.state in ["ski", "glide", "queue", "gate"]:
				for h in 2:   # the poles stay in the hands
					var grip: float = (e.gear[2 + h] as Node3D).global_position.distance_to(who._hand(e.rig, h))
					if grip > 0.08:
						return "%s (%s) has a pole %.2f m from the hand" % [e.name, e.state, grip]
			if e.state == "ski" and SkiLine.off_run(p.x, p.z) > SkiRun.SIDE:
				return "%s skis %.1f m off the run's middle" % [e.name, SkiLine.off_run(p.x, p.z)]
			for o in out:
				if o.n > e.n and not o.state in ["sit", "ride"] and p.distance_to(o.rig.root.global_position) < 0.6:
					return "%s (%s) and %s (%s) stand in each other at %.1v" % [e.name, e.state, o.name, o.state, p]
		return ""
	for i in 30 * 360:
		var bad: String = step.call(away)
		if bad != "":
			return "%s, %.0f s in" % [bad, i / 30.0]
	for e in who.walkers:
		for s in ["queue", "ride", "ski", "warm"]:
			if not seen.has(str(e.n, s)):
				return "in six minutes %s was never at '%s' (now %s)" % [e.name, s, e.state]
	# you, standing in the middle of the run
	var mid := SkiRun.along(70.0)
	var here := Vector3(mid.x, who._ground(mid.x, mid.y), mid.y)
	var past := 0
	var close := who.walkers.filter(func(e): return e.state == "ski" and e.l < 72.0 and e.l > 58.0)   # no room to stop: you were put there in front of them
	for i in 30 * 150:
		var bad: String = step.call(here)
		if bad != "":
			return bad + ", with you on the run"
		for e in who.walkers:
			if e.state == "ski":
				past += int(absf(e.l - 70.0) < 0.2)
				if i > 150:
					close.clear()
				if not e in close and e.v > 0.3 and e.rig.root.global_position.distance_to(here) < 1.2:
					return "%s skis into you: %.2f m" % [e.name, e.rig.root.global_position.distance_to(here)]
	if past == 0:
		return "nobody gets past you standing on the run"
	# closing time while someone is on a chair
	for i in 30 * 200:
		if not hill.lift.taken.is_empty():
			break
		step.call(away)
	NightClock.hold = 20.5
	for i in 30 * 300:
		var bad: String = step.call(away)
		if bad != "":
			return bad + ", after closing"
		if who.walkers.all(func(e): return e.state == "gone"):
			break
	if not who.walkers.all(func(e): return e.state == "gone") or not hill.lift.taken.is_empty():
		return "after closing they are %s, %d chairs taken" % [who.walkers.map(func(e): return e.state), hill.lift.taken.size()]
	for i in 200:
		step.call(away)
	if hill.lift.speed > 0.0:
		return "the lift runs on after the last skier"
	# a loaded save with someone on a chair
	NightClock.hold = 12.0
	hill.reset()
	for i in 30 * 60:
		step.call(away)
	hill.reset()
	if not hill.lift.taken.is_empty() or who.walkers.any(func(e): return e.rig != null or not e.gear.is_empty()):
		return "a loaded save leaves skiers behind"
	return ""


## The slope lamps: not there until bought, then along the whole run, off it, on the snow, and lit only after dark while the hill is open.
static func _lamps(road: Node3D) -> String:
	var hill: SkiHill = road.ski
	GameState.g.erase("ski")
	SkiHill.book().merge({"fitted": SkiHill.PARTS.duplicate(), "chair": true, "runs": true, "down": 1}, true)
	hill.reset()
	hill._fresh = false
	if hill.slope_lamps.any(func(l): return l.node.visible):
		return "the slope lamps stand there before they are bought"
	SkiHill.book()["lamps"] = true
	hill.reset()
	var ls: Array = hill.slope_lamps
	if ls.size() < 7:
		return "only %d slope lamps" % ls.size()
	var hold := NightClock.hold
	var why := ""
	for w in [[12.0, "", false], [21.0, "", true], [0.5, "", false], [21.0, "blizzard", false]]:
		NightClock.hold = w[0]
		GameState.n.event = w[1]
		hill.lift.speed = 0.0   # run down after closing
		hill._process(0.0)
		for l in ls:
			if not l.node.visible or l.light.visible != w[2]:
				why = "a slope lamp at %.1f in '%s' is lit: %s" % [w[0], w[1], l.light.visible]
	NightClock.hold = hold
	GameState.n.event = ""
	var last := -4.0
	for l in ls:
		var p: Vector3 = l.node.position
		var h := _ground(road, p.x, p.z)
		var off := SkiLine.off_run(p.x, p.z)
		if absf(p.y - h) > 0.12:
			return "the slope lamp at %.0v stands %.2f m off the snow" % [p, p.y - h]
		if off < SkiRun.SIDE + 1.2 or off > 11.0 or SkiLine.near(p.x, p.z) < 4.0:
			return "the slope lamp at %.0v is %.1f m from the run's middle, %.1f from the cable" % [p, off, SkiLine.near(p.x, p.z)]
		if l.l - last > 30.0:
			return "no slope lamp between %.0f and %.0f m along" % [last, l.l]
		last = l.l
	if SkiRun.length() - SkiRun.RUNOUT - last > 26.0:
		return "the run's last %.0f m have no lamp" % (SkiRun.length() - last)
	return why


## Part 3's money and hours: tickets each morning, the slope lamps, the night trophy, and skiers at the inn.
static func _life_rules() -> String:
	var g := GameState.g
	g.erase("ski")
	var b := SkiHill.book()
	b.runs = true
	if SkiHill.opened() or SkiHill.lit():
		return "the hill is open or lit before anyone has skied it"
	for i in 50:
		if SkiHill.tickets("") != 0 or SkiHill.guest_tonight(""):
			return "tickets or a skier guest before the hill is open"
	b["down"] = 1
	for lit in [false, true]:
		if lit:
			b["lamps"] = true
		for w in [[6.9, "", false], [12.0, "", true], [19.9, "", true], [21.0, "", lit], [23.9, "", lit], [24.5, "", false], [12.0, "blizzard", false], [21.0, "blizzard", false]]:
			if SkiHill.open_at(w[0], w[1]) != w[2]:
				return "with lamps %s, at %.1f in '%s' the lift's hours say %s" % [lit, w[0], w[1], not w[2]]
		var seen := {}
		for i in 200:
			var had := int(g.coins)
			var c := SkiHill.tickets("")
			seen[c] = true
			if int(g.coins) - had != c:
				return "tickets say %d and pay %d" % [c, int(g.coins) - had]
		var paid := seen.keys()
		paid.sort()
		if paid != ([6, 7, 8] if lit else [4, 5, 6]):
			return "with lamps %s, a morning's tickets come to %s" % [lit, paid]
		if SkiHill.tickets("blizzard") != 0:
			return "tickets are paid after a blizzard"
	b.erase("lamps")
	for t in [[SkiHill.LAMPS - 1, false, SkiHill.LAMPS - 1], [SkiHill.LAMPS + 5, true, 5], [SkiHill.LAMPS + 5, false, SkiHill.LAMPS + 5]]:   # too few coins, enough, a second time
		g.coins = t[0]
		if SkiHill.buy_lamps() != t[1] or int(g.coins) != t[2]:
			return "buying the lamps with %d coins leaves %d" % [t[0], int(g.coins)]
	b["won"] = ["poster", "skis", "hat"]
	var won := [SkiRun.win(3, 30.0), SkiRun.win(2, 30.0, true), SkiRun.win(3, 30.0, true), SkiRun.win(3, 30.0, true)]
	if won != [[], [], ["trophy"], []]:
		return "the night trophy came as %s" % [won]
	var came := 0
	for i in 3000:
		came += int(SkiHill.guest_tonight(""))
	if came < 1000 or came > 1400 or SkiHill.guest_tonight("blizzard"):
		return "a skier may come on %d of 3000 evenings" % came
	for t in [[true, 3, 0, 1.2], [true, 2, 0, 1.0], [true, 3, 1, 1.0], [false, 3, 0, 1.0]]:   # a skier?, stars, days since, the tip's share
		b["paid"] = [int(g.night) - t[2], t[1]]
		if not is_equal_approx(SkiHill.tip_share({"skier": true} if t[0] else {}), t[3]):
			return "a guest's tip after %s is times %.2f" % [t, SkiHill.tip_share({"skier": true} if t[0] else {})]
	return ""
