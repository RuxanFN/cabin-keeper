class_name CheckHands
## `--inn --check`, part "hands": whatever you take, throw or pat, and wherever you look meanwhile, no hand jumps, turns over or comes up out of nowhere, no
## sleeve is stretched or seen to end (arm_watch.gd does the looking); the paper bag is held from above all the way; you wake with empty hands.


static func run(inn: Node3D, player: Node3D) -> String:
	var tree := inn.get_tree()
	var keep_g: Dictionary = GameState.g
	var keep_n: Dictionary = GameState.n
	var keep_w := Wake.inst
	var keep_at := player.global_transform
	var pace := Engine.time_scale
	Engine.time_scale = 0.2   # the loaded game runs at ten frames a second here: as smooth as on a screen, or every move is a jump
	GameState.g = GameState.fresh_game()
	GameState.n = GameState.fresh_night()
	player.set_physics_process(false)
	var w := Wake.new(inn)
	inn.add_child(w)
	w.begin()
	ArmWatch.close = true
	var why := await _run(tree, inn, player, w)
	ArmWatch.close = false
	w.free()
	Wake.inst = keep_w
	GameState.g = keep_g
	GameState.n = keep_n
	player.global_transform = keep_at
	player.cam.rotation.x = 0.0
	player.set_physics_process(true)
	Engine.time_scale = pace
	tree.call_group("cooking", "show_shelves")
	tree.call_group("night_flow", "_apply_power")
	return why


static func _run(tree: SceneTree, inn: Node3D, player: Node3D, w: Wake) -> String:
	var h: Hands = player.hands
	h._process(0.0)
	var idle := func() -> bool: return HandMove.running == 0 and not w.busy
	for turn in [Vector2.ZERO, Vector2(0.9, 0.5), Vector2(-0.7, 0.9)]:   # rad to the side and up, back and forth: as you look about meanwhile
		w.log_.visible = true
		_stand(inn, player, Vector3(0.75, 0.0, -0.75), Vector3(0.9, 0.35, -2.2))
		await tree.process_frame
		w.take_log()
		await _look(tree, player, turn, idle)
		if h.held_key_now() != "wood":
			return "hands: looking about, the log did not get into your hand (%s)" % h.held_key_now()
		GameState.n.wood = 0
		await _look(tree, player, turn, func(): return h.held == null)
	# Ada's money off the shelf
	var shelf := inn.to_local(w.money.global_position)
	_stand(inn, player, Vector3(shelf.x, 0.0, shelf.z + 0.75), shelf)
	w.take_money()
	await _look(tree, player, Vector2(0.9, 0.7), idle)
	# Ada's bag off the counter
	var spot := inn.global_transform * Transform3D(Basis(), Vector3(0.9, 0.95, -1.6))
	var bag := ShopBasket.build_bag([])
	for turn in [Vector2.ZERO, Vector2(0.6, 0.4)]:
		_stand(inn, player, Vector3(0.75, 0.0, -0.75), Vector3(0.9, 1.0, -1.6))
		var under := [0.0]
		var m := HandMove.go(h, bag.duplicate(), HandMove.world(func(): return spot), ShopBasket.hold_at.bind(h, ShopBasket.BAG_HOLD, 1.0),
			{"left": true, "keep": true, "at": ShopBasket._handle(bag), "move_t": 0.6, "clear": true, "put": func(was: Transform3D):
				GameState.g.togo = ["groceries"]
				h._last_inv = h.inv_items()
				h.hand_over("togo", was, true)})
		var arm: WeakRef = weakref(m.arm)
		await _look(tree, player, turn, func():
			if arm.get_ref():
				under[0] = minf(under[0], arm.get_ref().global_basis.orthonormalized().y.y)
			return HandMove.running == 0)
		if under[0] < -0.1:
			bag.free()
			return "hands: the paper bag is taken underhand (%.2f)" % under[0]
		GameState.g.togo = []
		await _look(tree, player, turn, func(): return h.held == null)
	bag.free()
	# Biscuit, patted as you look up and walk on past her
	_stand(inn, player, Vector3(0.75, 0.0, 1.35), Vector3(0.6, 0.35, 0.4))
	var her := inn.global_transform * Transform3D(Basis(), Vector3(0.6, 0.3, 0.4))
	PatHand.pat(player, HandMove.world(func(): return her))
	var t := [0.0]
	while is_instance_valid(PatHand.one) and t[0] < 5.0:
		await tree.process_frame
		t[0] += player.get_process_delta_time()
		player.cam.rotation.x = lerpf(-0.9, 0.9, smoothstep(0.2, 0.8, t[0]))
		player.global_position = inn.to_global(Vector3(0.75, 0.0, lerpf(1.35, -0.9, smoothstep(0.3, 2.0, t[0]))))
	if t[0] > 1.6:
		return "hands: you walked on with your eyes up, and the hand went on patting for %.1f s" % t[0]
	# asleep with the wood in your hand, awake without
	GameState.n.wood = 2
	h.select_slot("wood")
	await tree.process_frame
	h.let_rest()
	await tree.process_frame
	await tree.process_frame
	return "" if h.held_key_now() == "" and int(GameState.n.wood) == 2 else "hands: you wake up holding '%s'" % h.held_key_now()


static func _stand(inn: Node3D, player: Node3D, at: Vector3, to: Vector3) -> void:
	player.global_position = inn.to_global(at)
	look(player, inn.to_global(to))


static func look(player: Node3D, to: Vector3) -> void:
	var d := to - (player.global_position + Vector3.UP * 1.62)
	player.rotation.y = atan2(-d.x, -d.z)
	player.cam.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


## You look about, `turn` to each side and up and down, until `over` and a moment longer (or 6 s).
static func _look(tree: SceneTree, player: Node3D, turn: Vector2, over: Callable) -> void:
	var from := Vector2(player.rotation.y, player.cam.rotation.x)
	var t := 0.0
	var more := 0.5
	while more > 0.0 and t < 8.0:
		await tree.process_frame
		var dt := minf(player.get_process_delta_time(), 0.05)
		t += dt
		if over.call():
			more -= dt
		player.rotation.y = from.x + turn.x * sin(t * 4.0)
		player.cam.rotation.x = clampf(from.y + turn.y * sin(t * 5.3), -1.4, 1.4)
	player.rotation.y = from.x
	player.cam.rotation.x = from.y
