extends Node
## `--check` for port PR 5: the fire dies without wood, a chopped log feeds it, the pile and block work with E, the pines
## (check_felling.gd), the door changes the warmth. Called by main.gd; run() returns "" or why it failed.


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	var fire: Fire = inn.get_node("Fire")
	var chop: Chopping = inn.get_node("Chopping")
	var n: Dictionary = GameState.n
	GameState.g["tutDone"] = true   # the tutorial night keeps the fire from dying
	GameState.g["hasAxe"] = true
	n["sel"] = "axe"
	n["handsFree"] = false
	var hearth := inn.to_global(Vector3(0.4, 0.1, -1.3))
	# no wood: the fire burns down and the hearth only says so
	n["wood"] = 0
	fire.set_fire(30.0)
	var o := _offer(player, hearth)
	if o[0] != "Needs firewood":
		return "hearth prompt without wood was '%s'" % o[0]
	o[1].interact(player)
	if float(n.fire) != 30.0:
		return "feeding with no wood changed the fire to %.1f" % n.fire
	for i in 200:
		fire.simulate(1.0)
	if float(n.fire) > 0.0:
		return "the fire did not die without wood (%.1f)" % n.fire
	if fire._light.light_energy > Fire.OUT_MAX:
		await get_tree().process_frame
		await get_tree().process_frame
		if fire._light.light_energy > Fire.OUT_MAX:
			return "the hearth light stayed up with the fire out (%.2f)" % fire._light.light_energy
	# the woodpile: take a log, carry it to the block, set it down
	n["pile"] = 2
	n["log"] = false
	var pile := inn.to_global(Chopping.PILE_AT + Vector3(1.5, 0.1, 0))
	o = _offer(player, pile)
	if not o[0].begins_with("E: take log"):
		return "woodpile prompt was '%s'" % o[0]
	o[1].interact(player)
	if not n.log or int(n.pile) != 1:
		return "taking a log left log %s, pile %s" % [n.log, n.pile]
	var shown: int = inn.dress._pile.filter(func(l): return l.visible).size()
	if shown != 1:
		return "the woodpile shows %d logs with 1 in it" % shown
	var block := inn.to_global(Chopping.BLOCK + Vector3(0, 0.1, 1.2))
	o = _offer(player, block)
	if o[0] != "E: place log":
		return "block prompt with a log was '%s'" % o[0]
	o[1].interact(player)
	if n.log or not n.blockLog:
		return "setting the log down left log %s, blockLog %s" % [n.log, n.blockLog]
	var top := inn.find_child("StumpTop", true, false) as MeshInstance3D
	await get_tree().process_frame
	await get_tree().process_frame
	var foot := INF
	for mi in chop._log_mats:
		foot = minf(foot, (mi.global_transform * mi.get_aabb()).position.y)
	if top and absf(foot - (top.global_transform * top.get_aabb()).end.y) > 0.015:
		return "the log stands %.3f m off the stump" % (foot - (top.global_transform * top.get_aabb()).end.y)
	# raise the axe and split it cleanly
	n["logKind"] = null
	n["wood"] = 0
	o = _offer(player, block)
	o[1].interact(player)   # raises the axe
	if chop._raise.is_empty():
		return "E at the block with a log did not raise the axe"
	chop.chop_now("perfect")
	var flew := 0
	for i in 90:
		await get_tree().physics_frame
		flew = maxi(flew, chop._pieces.size())
	if flew != 3:
		return "the log split into %d pieces" % flew
	if n.blockLog or int(n.wood) < 4 or int(n.axeStreak) != 1:
		return "a perfect swing left blockLog %s, wood %s, streak %s" % [n.blockLog, n.wood, n.get("axeStreak")]
	# a miss does not split in one blow
	n["blockLog"] = true
	n["chops"] = 0
	n["wood"] = 0
	chop.raise_axe(false)
	chop.chop_now("miss")
	for i in 90:
		await get_tree().physics_frame
	if not chop._view.guide.visible or float(chop._view.mat.get_shader_parameter("crack")) < 0.2:
		return "a missed blow left no crack in the log"
	if not n.blockLog or int(n.chops) != 1 or int(n.axeStreak) != 0:
		return "a miss left blockLog %s, chops %s, streak %s" % [n.blockLog, n.chops, n.axeStreak]
	n["blockLog"] = false
	n["wood"] = 4
	# the chopped wood feeds the fire
	o = _offer(player, hearth)
	if o[0] != "Hold firewood first":
		return "hearth prompt with wood in the pile but not in hand was '%s'" % o[0]
	o[1].interact(player)
	if int(n.wood) != 4:
		return "the hearth took firewood that was not in the mittens"
	n["sel"] = "wood"
	n["handsFree"] = false
	await get_tree().process_frame
	o = _offer(player, hearth)
	if o[0] != "E: add log":
		return "hearth prompt holding wood was '%s'" % o[0]
	o[1].interact(player)
	var until := Time.get_ticks_msec() + 8000
	var toss := get_tree().root.find_children("*", "LogToss", true, false)[0] as LogToss
	while HandMove.running > 0 and Time.get_ticks_msec() < until:   # it flies there first (log_toss.gd)
		for m: Node3D in [toss._model, toss._log]:
			if is_instance_valid(m) and m.is_inside_tree() and not m.global_basis.get_scale().is_equal_approx(Vector3.ONE):
				return "the firewood changes size on its way to the fire (%s)" % m.global_basis.get_scale()
		await get_tree().process_frame
	if int(n.wood) != 3 or absf(float(n.fire) - 22.0) > 0.01:
		return "feeding left wood %s, fire %.1f" % [n.wood, n.fire]
	await get_tree().physics_frame   # _show runs in _physics_process
	await get_tree().physics_frame
	if not fire._flames.visible or fire._light.light_energy <= Fire.OUT_MAX * 0.6:
		return "the flames did not light (emitting %s, energy %.2f)" % [fire._flames.visible, fire._light.light_energy]
	# held down, the logs keep coming until the wood is gone
	_offer(player, hearth)
	player._target = fire._hearth
	fire._feeding = true
	Input.action_press("interact")
	until = Time.get_ticks_msec() + 15000
	while int(n.wood) > 0 and Time.get_ticks_msec() < until:
		player._target = fire._hearth
		await get_tree().process_frame
	Input.action_release("interact")
	while HandMove.running > 0:
		await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	if int(n.wood) != 0 or float(n.fire) < 80.0 or fire._feeding:
		return "holding E at the hearth left wood %s, fire %.1f" % [n.wood, n.fire]
	n["fire"] = 22.0
	# the door lets the warmth out
	fire.set_door(false)
	n["cabin"] = 62.0
	for i in 20:
		fire.simulate(1.0)
	var shut := float(n.cabin)
	fire.set_door(true)
	n["cabin"] = 62.0
	for i in 20:
		fire.simulate(1.0)
	var open := float(n.cabin)
	fire.set_door(false)
	if open >= shut - 1.0:
		return "an open door should cool the cabin (shut %.1f, open %.1f)" % [shut, open]
	var fell: String = await load("res://scripts/check_felling.gd").new().run(host, player)
	if fell != "":
		return fell
	print("fire check ok")
	return ""


func _offer(player: Node3D, at: Vector3, want := "") -> Array:
	player.global_position = at
	for u in get_tree().get_nodes_in_group("interactables"):
		var t: String = u.prompt_for(player)
		if t != "" and (want == "" or t == want):
			return [t, u]
	return ["", null]
