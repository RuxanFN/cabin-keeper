extends Node
## `--road --check`: the lookout bench (lookout_bench.gd). Walk up to a bench, E (through the player's own look-ray pick)
## sits you down facing the valley with the thermos cup in your mittens and the HUD hidden; sitting long enough writes the
## once-a-night note with its sketch; E again gets you up where you stood, with what you held back in your hands.
## run() returns "" or why it failed, and puts the keeper back where they were.

func run(host: Node, pl: CharacterBody3D) -> String:
	host.add_child(self)
	var why := await _run(pl)
	queue_free()
	return why


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _run(pl: CharacterBody3D) -> String:
	var lb := get_tree().root.find_child("LookoutBenches", true, false) as LookoutBench
	if lb == null or lb.benches.is_empty():
		return "the lookout has no benches to sit on"
	var was := pl.global_transform
	var n: Dictionary = GameState.n
	var xf: Transform3D = lb.global_transform * lb.benches[0]
	var stand := xf * Vector3(0, 0, 1.3)
	pl.global_position = stand + Vector3.UP * 0.3
	await _wait(0.4)
	var aim := xf * Vector3(0, 0.5, 0.1)   # look at the seat, as a player walking up would
	var cam: Camera3D = pl.cam
	var to: Vector3 = aim - cam.global_position
	pl.rotation.y = atan2(-to.x, -to.z)
	pl.cam.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await _wait(0.2)
	var u = pl._target
	if u == null or not (u is Usable) or u.get_parent() != lb:
		return "aimed at the lookout bench, E is offered for %s, not the bench" % [u]
	var at := pl.global_position
	var sel0 = n.get("sel")   # what the mittens hold now, to be back after getting up
	u.interact(pl)
	await _wait(1.0)
	var hud := get_tree().get_first_node_in_group("hud")
	if not pl.seated or not LookoutBench.seated:
		return "E at the lookout bench did not sit the keeper down"
	if pl.hands.held_key != "thermos" or pl.hands.held == null or pl.hands.held.find_child("CupHandle", true, false) == null:
		return "seated at the lookout, the mittens hold '%s', not the thermos cup" % pl.hands.held_key
	if pl.hands.held.find_child("armR", true, false) == null:
		return "seated at the lookout, no mitten holds the thermos cup"
	if hud and not hud.ui_off:
		return "seated at the lookout, the HUD still shows"
	var fwd: Vector3 = -cam.global_basis.z
	if fwd.dot((LookoutBench.VIEW - pl.cam.global_position).normalized()) < 0.9:
		return "seated at the lookout, the view is not on the valley (%.2f)" % fwd.dot((LookoutBench.VIEW - pl.cam.global_position).normalized())
	if absf(pl.global_position.y - xf.origin.y) > 0.05:
		return "seated at the lookout, the keeper's feet are %.2f m off the bench's ground" % (pl.global_position.y - xf.origin.y)
	n.erase("lookoutSketch")
	lb.sat_for = LookoutBench.SKETCH_AFTER - 0.2
	await _wait(0.5)
	var L: Array = n.get("nbNotes", [])
	if get_tree().has_group("notebook") and (L.is_empty() or not L[0].get("sketch", false)):
		return "sat at the lookout past %.0f s and no sketch went into the notebook" % LookoutBench.SKETCH_AFTER
	var u2 = pl._target
	if u2 != u:
		return "seated at the lookout, E does not offer to get up (target %s)" % [u2]
	if u2.prompt_for(pl, Usable.REACH) != "E: get up":
		return "seated at the lookout, the prompt reads '%s'" % u2.prompt_for(pl, Usable.REACH)
	u2.interact(pl)
	await _wait(0.8)
	if pl.seated or LookoutBench.seated:
		return "E on the lookout bench did not get the keeper up"
	if pl.global_position.distance_to(at) > 0.3:
		return "getting up from the lookout bench put the keeper %.1f m from where they sat down from" % pl.global_position.distance_to(at)
	if n.get("sel") != sel0 or pl.hands.held_key == "thermos":
		return "after getting up the mittens hold '%s', not what they held before (%s)" % [pl.hands.held_key, sel0]
	if hud and hud.ui_off:
		return "after getting up from the lookout bench the HUD stays hidden"
	if lb.get_children().any(func(c): return c is KeeperBody):
		return "after getting up the keeper's body stays on the bench"
	# the tower: walk up its stair with the real controls, the town streams in up there, the binoculars narrow the view
	var lt := get_tree().root.find_child("LookoutTowers", true, false) as LookoutTower
	if lt == null or lt.towers.is_empty():
		return "the lookout has no tower"
	var why: String = await lt.walk_up(pl)
	if why != "":
		return why
	var w := get_parent() as World
	var t := 0.0
	while w.town == null and t < 30.0:
		await _wait(0.5)
		t += 0.5
	if w.town == null:
		return "up the lookout tower, the town never streamed in"
	lt._use(pl, 0)
	await _wait(1.2)
	if not (lt.seated and pl.seated) or absf(pl.cam.fov - LookoutTower.FOV) > 1.0:   # (no wheel turned yet: the starting zoom)
		return "at the tower's binoculars: seated %s, field of view %.1f (want %.0f)" % [lt.seated, pl.cam.fov, LookoutTower.FOV]
	lt._use(pl, 0)
	await _wait(1.2)
	if lt.seated or pl.seated or pl.cam.fov < 40.0:
		return "E at the tower's binoculars did not stand the keeper up (fov %.1f)" % pl.cam.fov
	pl.global_transform = was
	await _wait(0.3)
	print("lookout check ok: sat with the thermos, the note and sketch went in, got up; climbed the tower, the town in the binoculars")
	return ""
