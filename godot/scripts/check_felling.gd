extends Node
## `--check` for felling (2.0): blows carve the trunk and fell it, it falls clear of the cabin and the keeper, lies, is cut into
## logs that can be picked up, comes back as it was when the yard is rebuilt, and stands whole again on a new night.
## Aiming: a blow let go at the peak does double work, one outside the cut half and spoils the clean fell; clean fells in a row pay;
## a drawn axe comes down when you walk off; what falls out of a crown can be picked up.
## Called by check_fire.gd on a yard of its own, off to the side; run() returns "" or why it failed.


func run(host: Node, player: Node3D) -> String:
	host.add_child(self)
	var n: Dictionary = GameState.n
	for k in ["treeHp", "pines", "gLogs", "finds", "fellStreak"]:
		n.erase(k)
	n["log"] = false
	n["wood"] = 0
	n["sel"] = "axe"
	n["handsFree"] = false
	GameState.g["hasAxe"] = true
	var far := Node3D.new()
	far.position = Vector3(500, 0, 500)
	host.add_child(far)
	var yc := Chopping.new()
	far.add_child(yc)
	var f := yc.felling
	var hp := Felling.tree_hp()
	if float(n.treeHp[0]) != hp or f._trees[0].state != "up":
		return "a new yard's pine has %s work, state %s" % [n.treeHp[0], f._trees[0].state]
	# which way they fall: never into the cabin or onto the keeper, whichever side they are cut from
	for i in f._trees.size():
		for k in 8:
			var d := f.fall_dir(i, Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 8.0))
			if f.fall_cost(i, d) >= 50.0:
				return "pine %d cut from side %d falls onto something (cost %.0f)" % [i, k, f.fall_cost(i, d)]
			var end: Vector3 = f._trees[i].at + d * float(f._trees[i].tall)
			if absf(end.x) > YardFence.FX or end.z > YardFence.FZ1 or end.z < YardFence.FZ0:
				return "pine %d cut from side %d falls over the fence, to %s" % [i, k, end]
	# the swing lands a blow; a second press in mid-swing does nothing; the axe put away in mid-swing strikes nothing
	var at := f.to_global(f._trees[0].at + Vector3(1.4, 0, 0.5))
	player.global_position = at
	f.start_swing(0)
	f.start_swing(1)
	if f._swing.get("i") != 0:
		return "a second press took over the swing"
	await _wait(func(): return not f.busy(), 3.0)
	if float(n.treeHp[0]) != hp - 1 or f._trees[0].state != "up" or (n.pines[0].w as Array).size() != 1:
		return "one swing left %s work and %s" % [n.treeHp[0], n.pines[0]]
	f.start_swing(0)
	n["sel"] = "shovel"
	await _wait(func(): return not f.busy(), 3.0)
	n["sel"] = "axe"
	if float(n.treeHp[0]) != hp - 1:
		return "a swing with the axe put away still cut the pine"
	if f._chips.count() < 8:
		return "a blow threw %d chips" % f._chips.count()
	# the cut is in the wood: deeper after another blow
	var one := _deepest(f._trees[0])
	f.hit_tree(0)
	if _deepest(f._trees[0]) < one + 0.02 or (n.pines[0].w as Array).size() != 1:
		return "a second blow in the cut did not deepen it (%.3f, then %.3f)" % [one, _deepest(f._trees[0])]
	# the yard rebuilt on the same night: half cut, as it was
	var again := Chopping.new()
	far.add_child(again)
	if absf(_deepest(again.felling._trees[0]) - _deepest(f._trees[0])) > 0.001:
		return "the cut was lost when the yard was rebuilt"
	again.free()
	for k in hp - 2:
		f.hit_tree(0)
	f.hit_tree(0)   # one too many: it is already going
	if float(n.treeHp[0]) != 0.0 or f._trees[0].state != "creak":
		return "felled pine: %s work, state %s" % [n.treeHp[0], f._trees[0].state]
	if not await _wait(func(): return f._trees[0].state == "lie", 8.0):
		return "the pine never came to rest (%s)" % f._trees[0].state
	var T: Dictionary = f._trees[0]
	var tip: Vector3 = T.top.transform * Vector3(0, T.tall / T.s, 0)
	if absf(tip.y) > 0.5 or (tip - T.at).normalized().dot(T.dir) < 0.9:
		return "the fallen pine's tip is at %s" % tip
	if absf(tip.x) > YardFence.FX or tip.z > YardFence.FZ1:
		return "the fallen pine lies over the fence, its tip at %s" % tip
	again = Chopping.new()
	far.add_child(again)
	if again.felling._trees[0].state != "lie" or not again.felling._trees[0].top.transform.is_equal_approx(T.top.transform):
		return "a lying pine did not come back when the yard was rebuilt"
	again.free()
	f.cut_up(0)
	if (n.gLogs as Array).size() != 1 or T.held.size() != 3:
		return "the first chop freed %d logs" % (n.gLogs as Array).size()
	f.cut_up(0)
	f.cut_up(0)
	if (n.gLogs as Array).size() != 4 or T.state != "gone":   # every blow was in the cut: one log more
		return "cutting it up left %d logs, state %s" % [(n.gLogs as Array).size(), T.state]
	var rec: Array = n.gLogs[0]
	player.global_position = f.to_global(Vector3(rec[0], 0.1, rec[1]))
	var picked := false
	for u in get_tree().get_nodes_in_group("interactables"):
		if f.is_ancestor_of(u) and u.prompt_for(player) == "E: take log":
			u.interact(player)
			picked = true
			break
	if not picked or not n.log or (n.gLogs as Array).size() != 3:
		return "picking up a yard log left log %s, %d lying" % [n.log, (n.gLogs as Array).size()]
	n["log"] = false
	var why := await _aiming(f, n, player)
	if why != "":
		return why
	# a new night in the middle of a fall
	for k in hp:
		f.hit_tree(1)
	for k in ["treeHp", "pines", "gLogs", "finds", "fellStreak"]:
		n.erase(k)
	await get_tree().process_frame
	await get_tree().process_frame
	if f._chips.count() != 0:
		return "%d chips still lie about on a new night" % f._chips.count()
	if f._trees[0].state != "up" or f._trees[1].state != "up" or not f._trees[1].top.transform.is_equal_approx(f._trees[1].home) or f._glogs.size() != 0:
		return "a new night left pines %s and %s, %d logs" % [f._trees[0].state, f._trees[1].state, f._glogs.size()]
	far.queue_free()
	for k in ["treeHp", "pines", "gLogs", "finds", "fellStreak"]:
		n.erase(k)
	print("felling check ok")
	return ""


func _aiming(f: Felling, n: Dictionary, player: Node3D) -> String:
	var hp := Felling.tree_hp()
	var T: Dictionary = f._trees[2]
	player.global_position = f.to_global(T.at + Vector3(1.4, 0, 0.5))
	n["sel"] = "axe"
	n["handsFree"] = false
	# drawn back and held, then walked off: no blow
	f.wind_up(2, false)
	await get_tree().process_frame
	await get_tree().process_frame
	if f._wind.is_empty():
		return "the axe did not stay drawn back (axe in hand %s, ui %s, pine %s, keeper %s off)" % [Chopping.holding_axe(), GameState.ui_open, T.state, f.to_local(player.global_position) - T.at]
	player.global_position += Vector3(6, 0, 0)
	await get_tree().process_frame
	await get_tree().process_frame
	if f.busy() or float(n.treeHp[2]) != hp:
		return "walking off with the axe drawn left it up, or struck (%s work)" % n.treeHp[2]
	player.global_position -= Vector3(6, 0, 0)
	# let go at the peak: double work, at once; too late: plain
	for late in [false, true]:
		var was := float(n.treeHp[2])
		f.wind_up(2, false)
		f._wind.t = Felling.PEAK.y + 0.4 if late else (Felling.PEAK.x + Felling.PEAK.y) / 2.0
		f.let_go()
		await _wait(func(): return not f.busy(), 3.0)
		if was - float(n.treeHp[2]) != (1.0 if late else 2.0):
			return "a blow let go %s did %s work" % ["late" if late else "at the peak", was - float(n.treeHp[2])]
	# beside the cut: half, the peak or not, and no longer a clean fell
	var w: Array = n.pines[2].w[0]
	var was := float(n.treeHp[2])
	f.hit_tree(2, [w[0], w[1] + 0.35], true)
	if was - float(n.treeHp[2]) != 0.5 or n.pines[2].clean or (n.pines[2].w as Array).size() != 2:
		return "a blow beside the cut did %s work, %s" % [was - float(n.treeHp[2]), n.pines[2]]
	n["fellStreak"] = 1
	while float(n.treeHp[2]) > 0.0:
		f.hit_tree(2, [w[0], w[1]])
	if int(n.fellStreak) != 0 or f._logs(2) != 3:
		return "an untidy fell kept the streak at %s and gives %d logs" % [n.fellStreak, f._logs(2)]
	# two clean ones in a row pay; peaks fell a pine in three blows, two with the sharp axe
	var coins := int(GameState.g.coins)
	for i in [3, 4]:
		var blows := 0
		while float(n.treeHp[i]) > 0.0:
			f.hit_tree(i, [0.0, 0.8], true)
			blows += 1
		if blows != ceili(hp / 2.0):
			return "pine %d took %d blows at the peak" % [i, blows]
	if int(n.fellStreak) != 2 or int(GameState.g.coins) - coins != Felling.STREAK[2]:
		return "two clean fells: streak %s, %d coins" % [n.fellStreak, int(GameState.g.coins) - coins]
	# something falls out of a crown, is still there when the yard is rebuilt, and is picked up for coins
	for i in [3, 4]:
		if not await _wait(func(): return f._trees[i].state == "lie", 8.0):
			return "pine %d never came to rest" % i
	for s in ["fell_hit", "fell_deep", "fell_creak", "fell_crack", "fell_fall", "fell_crash", "fell_limbs"]:
		for v in maxi(1, int(Sfx.index.get(s, 0))):
			if not ResourceLoader.exists(Sfx.file(s, v)):
				return "no sound %s_%d" % [s, v]
	if f.CREAK + f.fall_time() < f.FALL_SOUND:
		return "the pine lands before its falling sound does"
	if f._trees[3].top.is_physics_interpolated():
		return "the falling pine is smoothed between physics steps: it stutters"
	for rec in (n.finds as Array).duplicate():   # these two may have dropped one of their own
		n.finds.erase(rec)
	f._refind()
	for kind in Felling.FINDS:
		f._shake_loose(3, kind)
	f._sync()
	if f._finds.size() != 2:
		return "%d finds after the yard was rebuilt" % f._finds.size()
	coins = int(GameState.g.coins)
	for h in f._finds.duplicate():
		_use_in(h).interact(player)
	if int(GameState.g.coins) - coins != 8 or not (n.finds as Array).is_empty() or not f._finds.is_empty():
		return "the finds gave %d coins, %s left" % [int(GameState.g.coins) - coins, n.finds]
	return ""


func _use_in(h: Node) -> Usable:
	for c in h.get_children():
		if c is Usable:
			return c
	return null


## How far the axe has moved the wood in at its deepest (UV.x; 1 marks slivers and torn ends).
func _deepest(T: Dictionary) -> float:
	var most := 0.0
	for uv in T.bole.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]:
		if uv.x < 0.99:
			most = maxf(most, uv.x)
	return most


func _wait(done: Callable, secs: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		await get_tree().process_frame
		if done.call():
			return true
	return false
