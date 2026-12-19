extends Node
## `--check` for felling (2.0): blows carve the trunk and fell it, it falls clear of the cabin and the keeper, lies, is cut into
## three logs that can be picked up, comes back as it was when the yard is rebuilt, and stands whole again on a new night.
## Called by check_fire.gd on a yard of its own, off to the side; run() returns "" or why it failed.


func run(host: Node, player: Node3D) -> String:
	host.add_child(self)
	var n: Dictionary = GameState.n
	for k in ["treeHp", "pines", "gLogs"]:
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
	again = Chopping.new()
	far.add_child(again)
	if again.felling._trees[0].state != "lie" or not again.felling._trees[0].top.transform.is_equal_approx(T.top.transform):
		return "a lying pine did not come back when the yard was rebuilt"
	again.free()
	f.cut_up(0)
	if (n.gLogs as Array).size() != 1 or T.held.size() != 2:
		return "the first chop freed %d logs" % (n.gLogs as Array).size()
	f.cut_up(0)
	f.cut_up(0)
	if (n.gLogs as Array).size() != 3 or T.state != "gone":
		return "cutting it up left %d logs, state %s" % [(n.gLogs as Array).size(), T.state]
	var rec: Array = n.gLogs[0]
	player.global_position = f.to_global(Vector3(rec[0], 0.1, rec[1]))
	var picked := false
	for u in get_tree().get_nodes_in_group("interactables"):
		if f.is_ancestor_of(u) and u.prompt_for(player) == "E: pick up the log":
			u.interact(player)
			picked = true
			break
	if not picked or not n.log or (n.gLogs as Array).size() != 2:
		return "picking up a yard log left log %s, %d lying" % [n.log, (n.gLogs as Array).size()]
	n["log"] = false
	# a new night in the middle of a fall
	for k in hp:
		f.hit_tree(1)
	for k in ["treeHp", "pines", "gLogs"]:
		n.erase(k)
	await get_tree().process_frame
	await get_tree().process_frame
	if f._trees[0].state != "up" or f._trees[1].state != "up" or not f._trees[1].top.transform.is_equal_approx(f._trees[1].home) or f._glogs.size() != 0:
		return "a new night left pines %s and %s, %d logs" % [f._trees[0].state, f._trees[1].state, f._glogs.size()]
	far.queue_free()
	for k in ["treeHp", "pines", "gLogs"]:
		n.erase(k)
	print("felling check ok")
	return ""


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
