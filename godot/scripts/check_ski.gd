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


static func _run(road: Node3D, _player: CharacterBody3D) -> String:
	var why := _swing()
	if why == "":
		why = _land(road)
	if why == "":
		why = _parts(road)
	return why


## The ground's height at a world x, z; NAN where there is none.
static func _ground(road: Node3D, x: float, z: float) -> float:
	var hit := road.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 90, z), Vector3(x, -20, z), 1))
	return NAN if hit.is_empty() else hit.position.y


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
		car.global_transform = garage._spot.global_transform if home else car_at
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
	if bare != "An old gear, frozen in. You need a pick" or ready != "E: chip it free":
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
