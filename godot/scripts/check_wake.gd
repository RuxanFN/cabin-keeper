class_name CheckWake
## `--inn --check`, part "wake": the first night (wake.gd, shop_basket.gd, ring_up.gd, tutorial.gd's lists). A new game's cold inn, every job done for
## you in turn with a save and a load after each, the shopping with Walt at the till, walking off without paying, a guest, and the end; then the
## games that must see none of it: an old save halfway its tutorial, and any later night.


static func run(inn: Node3D, player: Node3D) -> String:
	var tree := inn.get_tree()
	var keep_g: Dictionary = GameState.g
	var keep_n: Dictionary = GameState.n
	var keep_at := player.global_position
	var keep_speed := Engine.time_scale
	var keep_w := Wake.inst
	GameState.g = GameState.fresh_game()
	GameState.n = GameState.fresh_night()
	var why := await _run(tree, inn, player)
	Engine.time_scale = keep_speed
	if Wake.inst and Wake.inst != keep_w:
		Wake.inst.free()
	Wake.inst = keep_w
	GameState.g = keep_g
	GameState.n = keep_n
	player.global_position = keep_at
	tree.call_group("cooking", "show_shelves")
	tree.call_group("night_flow", "_apply_power")
	return why


static func _frames(tree: SceneTree, k := 3) -> void:
	for i in k:
		await tree.process_frame


## Saved, loaded, and the inn built again from it.
static func _reload(tree: SceneTree, inn: Node3D) -> void:
	if Wake.inst and Wake.inst.has_meta("check"):
		Wake.inst.free()
	GameState.g = GameState.fresh_game().merged(JSON.parse_string(JSON.stringify(GameState.g)), true)
	GameState.n = GameState.fresh_night()
	var w := Wake.new(inn)
	w.set_meta("check", true)
	inn.add_child(w)
	w.begin()
	await _frames(tree, 2)


static func _until(tree: SceneTree, secs: float, ok: Callable) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		if ok.call():
			return true
		await tree.process_frame
	return ok.call()


static func _run(tree: SceneTree, inn: Node3D, player: Node3D) -> String:
	var tut := tree.get_first_node_in_group("tutorial") as Tutorial
	await _reload(tree, inn)
	var g := GameState.g
	if not Wake.asleep() or Wake.power() != 0.0 or int(g.stock) != 0 or g.shelves != [] or GameState.n.fire != 0.0 or GameState.n.open:
		return "wake: a new game's inn is not cold, dark, empty and closed (power %s, stock %s, shelves %s, fire %s)" % [Wake.power(), g.stock, g.shelves, GameState.n.fire]
	g.tutStep = 1
	for i in Wake.JOBS.size():
		var job: String = Wake.JOBS[i]
		if job == "bought":   # the real thing: a basket, the shelves, Walt
			var bad := await _shop(tree, inn, player, tut)
			if bad != "":
				return bad
		else:
			Wake.inst.do_for_you(job)
		await _frames(tree)
		if not Wake.did(job):
			return "wake: '%s' was done for you and is not done" % job
		await _reload(tree, inn)
		g = GameState.g
		var w := Wake.inst
		for j in Wake.JOBS.size():
			if Wake.did(Wake.JOBS[j]) != (j <= i):
				return "wake: after '%s', a save and a load, '%s' is %s" % [job, Wake.JOBS[j], Wake.did(Wake.JOBS[j])]
		if (w.log_ == null) != Wake.did("fire") or (w._floor == null) != Wake.did("swept") or (w.envelope == null) != Wake.did("envelope"):
			return "wake: the inn loaded after '%s' does not look it" % job
		if Wake.did("fire") and (Wake.power() != 1.0 or GameState.n.fire <= 0.0):
			return "wake: loaded after '%s' with power %s and fire %s" % [job, Wake.power(), GameState.n.fire]
	if int(g.coins) != 0 or int(g.stock) != 8 or g.shelves.size() != 4 or not g.bag.is_empty() or "groceries" in g.togo:
		return "wake: the shopping ended with %s coins, stock %s, shelves %s, bag %s, carried %s" % [g.coins, g.stock, g.shelves, g.bag, g.togo]
	# an old save halfway the old tutorial: its inn is warm and stocked, the rest is still to do
	GameState.g = GameState.fresh_game()
	GameState.g.tutStep = 5
	await _reload(tree, inn)
	if Wake.asleep() or not Wake.did("stocked") or Wake.did("open") or int(GameState.g.stock) != int(GameState.fresh_game().stock) or GameState.g.shelves != null:
		return "wake: an old save halfway its tutorial woke to %s" % [GameState.g.wake]
	# any later night: nothing of it
	for later in [{"night": 2}, {"tutDone": true}, {"tutDone": false, "tutReplay": true, "night": 6}]:
		GameState.g = GameState.fresh_game().merged(later, true)
		await _reload(tree, inn)
		if Wake.on() or Wake.power() != 1.0 or Wake.inst._floor or int(GameState.g.stock) != int(GameState.fresh_game().stock):
			return "wake: %s sees the first night" % [later]
	# holding T at the start
	GameState.g = GameState.fresh_game()
	await _reload(tree, inn)
	Wake.inst.all_for_you()
	await _frames(tree)
	if not Wake.JOBS.all(func(j): return Wake.did(j)) or int(GameState.g.stock) < 10 or GameState.g.shelves != null or not GameState.n.open:
		return "wake: skipping the night left %s, stock %s, open %s" % [GameState.g.wake, GameState.g.stock, GameState.n.open]
	return ""


static func _shop(tree: SceneTree, inn: Node3D, player: Node3D, tut: Tutorial) -> String:
	var c := tree.get_first_node_in_group("shop_basket") as ShopBasket
	if c == null:
		return "wake: no grocery in the town"
	Engine.time_scale = 4.0
	player.global_position = c.to_global(Vector3(0.4, 0.4, -4.2))
	await _frames(tree, 10)
	if tut and (tut.view == null or tut.view.key != "groceries"):
		return "wake: in the grocery the slip shows %s" % [tut.view]
	c.take("potatoes")
	if not c.taken.is_empty():
		return "wake: groceries without a basket"
	for round_ in 2:   # the first time you walk off before paying
		c.take_basket()
		if not await _until(tree, 8.0, func(): return not c.busy and c.have):
			return "wake: no basket in hand"
		for k in ShopBasket.LIST:
			c.take(k)
			if not await _until(tree, 8.0, func(): return not c.busy and k in c.taken):
				return "wake: %s did not land in the basket (%s)" % [k, c.taken]
		var walt := c._clerk() != null
		c.pay()
		if not walt:
			print("wake: no Walt at the counter, packed it yourself")
			return "" if await _until(tree, 15.0, func(): return not c.busy and ShopBasket.got("oats")) else "wake: you could not pack your own bag"
		if not await _until(tree, 15.0, func(): return c.till != null):
			return "wake: Walt did not start"
		if round_ == 0:
			await _frames(tree, 20)
			player.global_position = c.to_global(Vector3(0.0, 0.4, 14.0))
			if not await _until(tree, 8.0, func(): return not is_instance_valid(c.till)):
				return "wake: Walt went on ringing with nobody there"
			await _frames(tree, 5)
			if int(GameState.g.coins) != Wake.COINS or not GameState.g.bag.is_empty() or not c.taken.is_empty() or c.have:
				return "wake: walking off cost %s coins, bag %s, taken %s, basket %s" % [Wake.COINS - int(GameState.g.coins), GameState.g.bag, c.taken, c.have]
			player.global_position = c.to_global(Vector3(0.4, 0.4, -4.2))
			await _frames(tree, 10)
			continue
		if not await _until(tree, 25.0, func(): return c.till.state == "pay"):
			return "wake: Walt never asked for the money (%s)" % c.till.state
		if c.till.total != 20 or int(GameState.g.coins) != Wake.COINS:
			return "wake: the till says %s, you have %s coins" % [c.till.total, GameState.g.coins]
		c.pay()
		if not await _until(tree, 15.0, func(): return c.till.state == "take"):
			return "wake: Walt kept the bag (%s)" % c.till.state
		c.pay()
		if not await _until(tree, 10.0, func(): return not c.busy and not is_instance_valid(c.till)):
			return "wake: the bag never reached your hand"
	Engine.time_scale = 1.0
	if GameState.g.bag.size() != 4 or not "groceries" in GameState.g.togo:
		return "wake: the bag holds %s, you carry %s" % [GameState.g.bag, GameState.g.togo]
	var s = c.get_parent().get("_clerk")
	if s and is_instance_valid(s.job):
		return "wake: Walt is still busy with you"
	player.global_position = inn.to_global(Vector3(0, 0.1, 0.5))
	return ""
