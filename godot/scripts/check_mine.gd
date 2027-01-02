extends RefCounted
## `--road --mine --check` (world.gd _to_mine): the pick, the lift both ways, a vein to its last chunk, a geode, a cut, the trader, a crystal
## lamp, and the yeti's den full and empty.

var _tree: SceneTree


func run(p: CharacterBody3D, m: CrystalMine) -> String:
	_tree = p.get_tree()
	var was: Dictionary = GameState.g.duplicate(true)
	Engine.time_scale = 1.0
	var bad := await _all(p, m)
	GameState.g = was
	return bad


func _wait(s: float) -> void:
	var until := Time.get_ticks_msec() + s * 1000.0
	while Time.get_ticks_msec() < until:
		await _tree.physics_frame


func _put(p: CharacterBody3D, at: Vector3) -> void:
	p.global_position = at + Vector3.UP * 0.15
	p.velocity = Vector3.ZERO


## Ride to the end: on a busy PC that takes longer than the lift's own seconds.
func _lift(p: CharacterBody3D, m: CrystalMine) -> void:
	m.ride(p)
	for i in 80:
		await _wait(0.5)
		if m._ride.is_empty():
			break
	await _wait(0.5)


func _all(p: CharacterBody3D, m: CrystalMine) -> String:
	var g := GameState.g
	for k in ["gemBag", "geodes", "gems", "crystalDecor", "mineDay", "hasPick"]:
		g.erase(k)
	g.coins = 100
	# the yard is solid
	for at: Vector2 in [Vector2(0, 0), Vector2(26, -2), Vector2(-20, 4), Vector2(9, -11)]:
		_put(p, m.to_global(Vector3(at.x, 0.3, at.y)))
		await _wait(0.7)
		if absf(m.to_local(p.global_position).y) > 0.7:
			return "the mine: the keeper stands %.2f m off the yard at %s" % [m.to_local(p.global_position).y, at]
		# nothing of the mountains over it: the pass's snow once lay across the lot like a dome, and you could walk in under it
		var top := m.to_global(Vector3(at.x, 40.0, at.y))
		var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 60.0, 0xFFFFFFFF, [p.get_rid()]))
		if hit.is_empty() or m.to_local(hit.position).y > 0.7:
			return "the mine: %s lies over the yard at %s" % [hit.collider.get_parent().name if hit else "nothing", at]
	m._rack()
	if not Mining.holding():
		return "the mine: no pick in hand off the rack"
	for who: Dictionary in MinePeople.FOLK.values():
		if not TalkType.voice(who.name).known:
			return "the mine: %s has no voice (tools/pad_sounds/cast.py)" % who.name
	# down
	_put(p, m.cage.global_position)
	await _wait(0.6)
	if CrystalMine.deep(p.global_position):
		return "the mine: the keeper fell down the shaft past the cage"
	await _lift(p, m)
	var heard: String = load("res://scripts/check_ambient.gd").mine()
	if heard != "":
		return heard
	if not m.is_down() or not CrystalMine.deep(p.global_position) or p.seated:
		return "the mine: the lift did not take the keeper down (y %.1f)" % m.to_local(p.global_position).y
	if p.cam.environment == null:
		return "the mine: the cavern has the sky's light"
	for i in m.mining.veins.size():   # a floor to stand on before every vein
		var n: Node3D = m.mining.veins[i].node
		_put(p, n.global_transform * Vector3(0, 0.3, 1.3))
		await _wait(0.5)
		if absf(p.global_position.y - n.global_position.y) > 0.8:
			return "the mine: no floor before vein %d (%.1f m off)" % [i, p.global_position.y - n.global_position.y]
	var blows := 0
	while not m.mining.veins[0].left.is_empty() and blows < 9:
		m.mining.strike(0, true, true)
		blows += 1
	if blows != 2 or GemData.bag().is_empty():
		return "the mine: a vein took %d clean blows and gave %d stones" % [blows, GemData.bag().size()]
	m.mining.refresh()
	if not m.mining.veins[0].left.is_empty():
		return "the mine: a mined vein grew back the same day"
	# carried off home from down there: the inn lies 30 m lower than the lot, and has its sky (it once was black there, all winter)
	var inn: Node3D = _tree.get_first_node_in_group("night_sky").inn
	_put(p, inn.to_global(Vector3(3, 0.4, 9)))
	await _wait(0.3)
	if m._down or p.cam.environment != null or p.cam.far < 1000.0:
		return "the mine: at the inn the keeper still has the cave's dark (down %s, sees %d m)" % [m._down, p.cam.far]
	_put(p, m.cage.global_position)
	await _wait(0.5)
	await _lift(p, m)
	# up again
	_put(p, m.cage.global_position)
	await _wait(0.5)
	await _lift(p, m)
	if m._down or CrystalMine.deep(p.global_position) or p.cam.environment != null:
		return "the mine: the lift did not bring the keeper up into daylight (y %.1f, down %s, cave air %s)" % [m.to_local(p.global_position).y, m._down, p.cam.environment != null]
	# the bench: both games open, step and end
	g["geodes"] = 1
	for what in ["crack", "cut"]:
		_put(p, m.pads.where + Vector3(0, 0.2, 1.0))
		m._bench()
		if not m.pads.active():
			return "the mine: the bench opened nothing to %s" % what
		await _wait(0.5)
		var pad: GemPad = m.pads.pad
		m.pads.close()
		if what == "crack":
			m._cracked(pad, "garnet")
			if int(g.geodes) != 0:
				return "the mine: a cracked geode is still whole"
		else:
			var k: String = GemData.bag()[GemData.next_rough()].k
			m._cut(pad, k)
			if GemData.bag().filter(func(s): return s.q != "").size() != 1:
				return "the mine: nothing was cut"
	# the trader
	GemData.bag().append_array([{"k": "quartz", "q": "good"}, {"k": "quartz", "q": "good"}])
	if GemData.short_of("Crystal_lamp") != "":
		return "the mine: three cut gems are not enough for a lamp"
	m._set_stones("Crystal_lamp")
	if not g.get("crystalDecor", {}).get("Crystal_lamp", false):
		return "the mine: no crystal lamp came of three cut gems"
	var coins: int = g.coins
	var worth := GemData.worth()
	m.sell()
	if g.coins != coins + worth or not GemData.bag().is_empty():
		return "the mine: selling paid %d for %d" % [g.coins - coins, worth]
	# the den
	var pv := _tree.get_first_node_in_group("porch_visitors")
	if m.people._yeti == null:
		return "the mine: nobody built the yeti"
	if pv:
		var due = pv.due
		pv.due = null
		await _wait(0.1)
		if not m.people._yeti.visible and pv.v == null:
			return "the mine: the den is empty on a night he stays in"
		pv.due = {"kind": "yeti", "at": INF}
		await _wait(0.1)
		if m.people._yeti.visible:
			return "the mine: the yeti sleeps in his den and calls at the inn on one night"
		pv.due = due
	_put(p, m.to_global(Vector3(110, 3, 0)))
	await _wait(0.3)
	if g.get("hasPick", false):
		return "the mine: the borrowed pick left with the keeper"
	return ""
