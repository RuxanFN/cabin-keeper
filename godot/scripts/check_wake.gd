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
	(inn.get_node("PorchSnow") as PorchSnow).reset_snow()   # an earlier part may have shovelled it
	var why := await _run(tree, inn, player)
	Engine.time_scale = keep_speed
	if Wake.inst and Wake.inst != keep_w:
		Wake.inst.free()
	Wake.inst = keep_w
	GameState.g = keep_g
	GameState.n = keep_n
	(inn.get_node("PorchSnow") as PorchSnow).reset_snow()
	player.global_position = keep_at
	tree.call_group("cooking", "show_shelves")
	tree.call_group("night_flow", "_apply_power")
	return why


static func _frames(tree: SceneTree, k := 3) -> void:
	for i in k:
		await tree.process_frame


## Nothing in Pruitt's paper bag goes through a neighbour, the walls or the floor. `half`: half the floor inside, `lean`: how much wider a metre up.
static func fits(what: String, at: Callable, half: Vector2, lean: float, floor_y: float, wall: float) -> String:
	var B := {}
	var why := ""
	for k in ShopBasket.LIST:
		var o := ShopBasket.thing(k)
		var box := AABB()
		var first := true
		for m: MeshInstance3D in o.find_children("*", "MeshInstance3D", true, false):
			var x: Transform3D = (at.call(k) as Transform3D) * Hands._rel(m, o)
			for s in m.mesh.get_surface_count():
				for v: Vector3 in m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
					var p := x * v
					box = AABB(p, Vector3.ZERO) if first else box.expand(p)
					first = false
					if p.y < floor_y - 0.002 or p.y < wall and (absf(p.x) > half.x + lean * p.y or absf(p.z) > half.y + lean * p.y):
						why = "%s: %s goes through it at %s" % [what, k, p]
		o.free()
		B[k] = box
	for a in B:
		for b in B:
			if a < b:
				var c: AABB = B[a].intersection(B[b])
				if c.size.x > 0.002 and c.size.y > 0.002 and c.size.z > 0.002:
					why = "%s: the %s and the %s are %s in each other" % [what, a, b, c.size]
	if why != "":
		print("FITS ", what, " ", B)
	return why


## How far the broom by the door goes into the front wall, m (it stood 10 cm in it for weeks).
static func broom_in_wall() -> float:
	var out := -INF
	for m: MeshInstance3D in Wake.inst._broom.find_children("*", "MeshInstance3D", true, false):
		var x: Transform3D = Wake.inst._broom.transform * Hands._rel(m, Wake.inst._broom)
		for s in m.mesh.get_surface_count():
			for v: Vector3 in m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				out = maxf(out, (x * v).z - Wake.WALL_Z)
	return out


static func _reload(tree: SceneTree, inn: Node3D) -> void:
	if Wake.inst and Wake.inst.has_meta("check"):
		Wake.inst.free()
	GameState.g = GameState.fresh_game().merged(JSON.parse_string(JSON.stringify(GameState.g)), true)
	for k in GameState.g.pantry:   # as load_game does
		GameState.g.pantry[k] = int(GameState.g.pantry[k])
	GameState.n = GameState.fresh_night()
	var w := Wake.new(inn)
	w.set_meta("check", true)
	inn.add_child(w)
	w.begin()
	await _frames(tree, 2)


## `secs` of the frames' own time, not the clock's: a frame that hangs for 10 s moves the game on by 0.13 s.
static func _until(tree: SceneTree, secs: float, ok: Callable) -> bool:
	while secs > 0.0:
		if ok.call():
			return true
		await tree.process_frame
		secs -= tree.root.get_process_delta_time() / Engine.time_scale
	return ok.call()


## The dust: a push carries it ahead and makes none, every drift can be finished, what is left never goes up again, and the way to the next spot is always
## to one still dirty.
static func _dust(tree: SceneTree, inn: Node3D) -> String:
	var d := FloorDust.new()
	inn.add_child(d)
	var all := func() -> float:
		var s := 0.0
		for i in FloorDust.RES.x * FloorDust.RES.y:
			s += d._d[i * 2]
		return s
	var at := Vector3(0.2, 0.0, 0.8)
	var front := func() -> float: return d._amount(at + Vector3(0, 0, -0.36))
	var was: float = all.call()
	var ahead: float = front.call()
	var boot := Vector2(at.x, at.z - 0.1)
	d._stamp(boot, Vector2(0, -1), false)
	var pressed := func() -> int:   # how much of a footprint there is
		var c := 0
		for y in range(-12, 13):
			for x in range(-8, 9):
				var q := Vector2i((boot + Vector2(x, y) * 0.02 - FloorDust.FLOOR.position) / FloorDust.FLOOR.size.x * FloorDust.PRINT.x)
				c += int(d._prints.get_pixel(q.x, q.y).r > 0.0)
		return c
	var trod: int = pressed.call()
	for i in 6:
		d.sweep(at + Vector3(0, 0, -0.04 * i), Vector2(0, -1), 0.04, 0.02)
	var why := ""
	if trod < 20 or pressed.call() > trod / 4:
		why = "the broom went over a footprint and left %d of %d of it" % [pressed.call(), trod]
	elif all.call() > was or all.call() < was * 0.97:
		why = "a push turned %.0f of dust into %.0f" % [was, all.call()]
	elif front.call() <= ahead or d._amount(at + Vector3(0, 0, -0.1)) > 0.15:
		why = "a push left %.2f behind it and %.2f ahead (was %.2f)" % [d._amount(at + Vector3(0, 0, -0.1)), front.call(), ahead]
	elif not d._bits.any(func(b): return b.on):
		why = "a push sent nothing flying"
	var pushes := 0
	var left := d.left()
	while why == "" and d.done() < FloorDust.DRIFTS.size():
		var to = d.nearest(Vector3.ZERO)
		if to == null or d._of[d._next] == 0:
			why = "%d drifts done and nowhere to go on" % d.done()
			break
		for i in 12:
			d.sweep(Vector3(to.x, 0.0, to.z + 0.25 - 0.04 * i), Vector2(0, -1), 0.04, 0.02)
		pushes += 1
		if d.left() > left:
			why = "what is left went up"
		elif pushes > 120:
			why = "after 120 pushes only %d drifts are done" % d.done()
		left = d.left()
	print("wake: the floor swept in %d pushes" % pushes)
	if why == "" and d.nearest(Vector3.ZERO) != null:
		why = "all done and still somewhere to sweep"
	d.queue_free()
	# the cobwebs: each clear of the floor space, down once and for good, and the gust takes them all
	var c := Cobwebs.new()
	inn.add_child(c)
	for w in c.webs:
		if w.mid.y < 1.9 or absf(w.mid.x) > 3.9 or absf(w.mid.z) > 2.9:
			why = "a cobweb hangs at %s" % w.mid
	c.tear(0, Vector3.UP)
	c.tear(0, Vector3.UP)
	if c.left() != c.webs.size() - 1:
		why = "one swipe left %d of %d cobwebs" % [c.left(), c.webs.size()]
	c.away()
	if not await _until(tree, 8.0, func(): return not is_instance_valid(c)):
		why = "the gust left the cobwebs"
	await _frames(tree, 1)
	return "" if why == "" else "wake: the dust: " + why


static func _run(tree: SceneTree, inn: Node3D, player: Node3D) -> String:
	var dirt := await _dust(tree, inn)
	if dirt != "":
		return dirt
	var fit := await _rolls(tree, inn)
	if fit == "":
		fit = fits("the paper bag", ShopBasket.in_bag, Vector2(0.131, 0.086), 0.02, 0.007, 0.26)
	if fit != "":
		return "wake: " + fit
	var tut := tree.get_first_node_in_group("tutorial") as Tutorial
	await _reload(tree, inn)
	var g := GameState.g
	if not Wake.asleep() or Wake.power() != 0.0 or not Pantry.bare() or g.shelves != [] or GameState.n.fire != 0.0 or GameState.n.open:
		return "wake: a new game's inn is not cold, dark, empty and closed (power %s, stock %s, shelves %s, fire %s)" % [Wake.power(), g.pantry, g.shelves, GameState.n.fire]
	var nf := tree.get_first_node_in_group("night_flow") as NightFlow
	nf.open_for_the_night()
	if GameState.n.open or Wake.did("open"):
		return "wake: the sign can be turned on a cold, empty inn"
	if tut:
		tut.replay()
		if g.tutReplay:
			return "wake: the tutorial can be replayed in the middle of the first night"
	g.tutStep = 1
	for i in Wake.JOBS.size():
		var job: String = Wake.JOBS[i]
		if job == "bought":   # the real thing: a basket, the shelves, Walt
			var bad := await _shop(tree, inn, player, tut)
			if bad != "":
				return bad
		elif job == "fire":
			var bad := await _fire(tree)
			if bad != "":
				return bad
		elif job == "shoveled":
			var bad := await _shovel(tree, inn, tut)
			if bad != "":
				return bad
		elif job == "envelope":
			var bad := await _money(tree, inn, tut)
			if bad != "":
				return bad
		elif job == "keys":
			var bad := await _keys(tree, tut)
			if bad != "":
				return bad
		elif job == "engine":
			var bad := await _engine(tree, tut)
			if bad != "":
				return bad
		else:
			if job == "hello":   # your hand comes over to pat her, and goes
				var cat: Cat = tree.get_first_node_in_group("cat")
				cat.pet()
				await _frames(tree)
				if not is_instance_valid(PatHand.one):
					return "wake: no hand pats Biscuit"
				if not await _until(tree, 6.0, func(): return not is_instance_valid(PatHand.one)):
					return "wake: the hand stays on Biscuit"
			if job == "swept":   # T with the thing on its way to your hand
				var deep := broom_in_wall()
				if deep > 0.0:
					return "wake: the broom is %.3f m into the logs" % deep
				Wake.inst.take_broom()
				await tree.create_timer(0.4).timeout
			var prep := (tree.get_first_node_in_group("cooking") as Cooking).prep
			if job == "cooked":   # T with the knife in your hand
				GameState.n.basket = ["potato", "carrot"]
				GameState.n.veg = "soup"
				prep.start_chop()
			Wake.inst.do_for_you(job)
			if not prep.chop.is_empty():
				return "wake: the soup was cooked for you and the chopping goes on"
			await tree.create_timer(1.6 if job == "swept" else 0.0).timeout
			if job == "swept":   # the gust: the door opens for it, and shuts again
				var door: DoorSwing = inn.get_children().filter(func(c): return c is DoorSwing)[0]
				if not door.keeper_open or GameState.n.get("doorOpen", false):
					return "wake: the door did not open for the dust"
				if not await _until(tree, 4.0, func(): return not door.keeper_open) or not await _until(tree, 3.0, func(): return Wake.inst.find_children("*", "FloorDust", true, false).is_empty() and Wake.inst.find_children("*", "Cobwebs", true, false).is_empty()):
					return "wake: the door stands open, or there is still dust, after the gust"
			if GameState.n.get("broom", false) or HandMove.running != 0 or Wake.inst.busy or int(g.coins) not in [0, Wake.COINS]:
				return "wake: T in the middle of '%s' left broom %s, %d moves, busy %s, %s coins" % [job, GameState.n.get("broom"), HandMove.running, Wake.inst.busy, g.coins]
		await _frames(tree)
		if not Wake.did(job):
			return "wake: '%s' was done for you and is not done" % job
		await _reload(tree, inn)
		g = GameState.g
		var w: Wake = Wake.inst
		for j in Wake.JOBS.size():
			if Wake.did(Wake.JOBS[j]) != (j <= i):
				return "wake: after '%s', a save and a load, '%s' is %s" % [job, Wake.JOBS[j], Wake.did(Wake.JOBS[j])]
		if (w.log_ == null) != Wake.did("fire") or (w.dust == null) != Wake.did("swept") or (w.money == null) != Wake.did("envelope") or (w.keys == null) != Wake.did("keys"):
			return "wake: the inn loaded after '%s' does not look it" % job
		if Wake.did("fire") and (Wake.power() != 1.0 or GameState.n.fire <= 0.0):
			return "wake: loaded after '%s' with power %s and fire %s" % [job, Wake.power(), GameState.n.fire]
	var kept := await _broom(tree, inn)
	if kept != "":
		return "wake: " + kept
	if int(g.coins) != 0 or g.pantry != {"potato": 3, "carrot": 4, "oats": 1} or g.shelves.size() != 4 or not g.bag.is_empty() or "groceries" in g.togo:
		return "wake: the shopping ended with %s coins, stock %s, shelves %s, bag %s, carried %s" % [g.coins, g.pantry, g.shelves, g.bag, g.togo]
	# an old save halfway the old tutorial: its inn is warm and stocked, the rest is still to do
	GameState.g = GameState.fresh_game()
	GameState.g.tutStep = 5
	await _reload(tree, inn)
	if Wake.asleep() or not Wake.did("stocked") or Wake.did("open") or GameState.g.pantry != Pantry.FULL or GameState.g.shelves != null:
		return "wake: an old save halfway its tutorial woke to %s" % [GameState.g.wake]
	# saves from before the money came first (the keys were), at each step of it: what is left is still on the slip, in the new order, and can be done
	for was in [["keys"], ["keys", "envelope"], ["keys", "bought"], []]:
		GameState.g = GameState.fresh_game()
		GameState.g.tutStep = 1
		GameState.g.wake = {"begun": true, "hello": true, "fire": true, "swept": true, "shoveled": true}
		for j in was:
			GameState.g.wake[j] = true
		await _reload(tree, inn)
		if (Wake.inst.money == null) != ("envelope" in was) or (Wake.inst.keys == null) != ("keys" in was):
			return "wake: an old save with %s done has money %s, keys %s" % [was, Wake.inst.money, Wake.inst.keys]
		if tut:
			var left: Array = TutorialSteps.ada(tut).filter(func(r): return not r.done.call()).map(func(r): return r.key)
			var want: Array = ["envelope", "keys", "engine", "bought", "stocked", "soup", "open"].filter(func(k): return k not in was and not (k == "engine" and "bought" in was))
			if left != want:
				return "wake: an old save with %s done has %s left on the slip" % [was, left]
		if not "envelope" in was:
			Wake.inst.take_money()
			if not await _until(tree, 8.0, func(): return Wake.did("envelope") and not Wake.inst.busy and HandMove.running == 0) or int(GameState.g.coins) != Wake.COINS:
				return "wake: with %s done the money could not be taken (%s coins)" % [was, GameState.g.coins]
	# any later night: nothing of it
	for later in [{"night": 2}, {"tutDone": true}, {"tutDone": false, "tutReplay": true, "night": 6}]:
		GameState.g = GameState.fresh_game().merged(later, true)
		await _reload(tree, inn)
		if Wake.on() or Wake.power() != 1.0 or Wake.inst.dust or GameState.g.pantry != Pantry.FULL:
			return "wake: %s sees the first night" % [later]
	# a first night that ended with bare shelves does not leave them bare
	GameState.g = GameState.fresh_game().merged({"night": 2, "tutDone": true, "shelves": ["oats"]}, true)
	await _reload(tree, inn)
	if GameState.g.shelves != null:
		return "wake: on night 2 the pantry still holds only %s" % [GameState.g.shelves]
	# replaying on a later night: nothing in the shop is free
	GameState.g = GameState.fresh_game().merged({"night": 6, "tutReplay": true, "tutStep": 2, "coins": 0, "wake": {"begun": true, "bought": true, "stocked": true, "open": true}}, true)
	var c := tree.get_first_node_in_group("shop_basket") as ShopBasket
	c.taken = ["oats"]
	var free := c.can_pay()
	c.taken = []
	if free:
		return "wake: with no coins you can shop on night 6 while the tutorial is replayed"
	# holding T at the start
	GameState.g = GameState.fresh_game()
	await _reload(tree, inn)
	Wake.inst.all_for_you()
	await _frames(tree)
	if not Wake.JOBS.all(func(j): return Wake.did(j)) or GameState.g.pantry != Pantry.FULL or GameState.g.shelves != null or not GameState.n.open:
		return "wake: skipping the night left %s, stock %s, open %s" % [GameState.g.wake, GameState.g.pantry, GameState.n.open]
	return ""


## The log: nothing happens at the hearth without it; into your hand, onto the hearth, and only then the match.
static func _fire(tree: SceneTree) -> String:
	var w: Wake = Wake.inst
	var idle := func(): return not w.busy and HandMove.running == 0
	w.use_hearth()
	await _frames(tree, 5)
	if w.busy or w.log_in():
		return "wake: the hearth could be used with no log in hand"
	w.take_log()
	if not await _until(tree, 6.0, idle) or w._hands().held_key_now() != "wood" or w.log_.visible or int(GameState.n.wood) != 1:
		return "wake: the log is not in your hand (%s, %s logs)" % [w._hands().held_key_now(), GameState.n.wood]
	w.use_hearth()
	await _frames(tree, 2)
	if w.log_in():
		return "wake: the log was on the hearth before you threw it"
	if not await _until(tree, 6.0, func(): return w.log_in() and idle.call()) or int(GameState.n.wood) != 0 or Wake.did("fire"):
		return "wake: the log thrown in: on the hearth %s, %s in hand, lit %s" % [w.log_in(), GameState.n.wood, Wake.did("fire")]
	w.use_hearth()
	if not await _until(tree, 12.0, func(): return Wake.did("fire") and idle.call()):
		return "wake: the match lit nothing"
	return ""


## The snow: a few bites do not do it, the slip goes from the porch to the path, and with enough of both dug it is done, and stays known.
static func _shovel(tree: SceneTree, inn: Node3D, tut: Tutorial) -> String:
	var ps := inn.get_node("PorchSnow") as PorchSnow
	var said := []
	for i in 400:
		var area: String = Wake.inst.snow_left()
		if area == "":
			break
		if area not in said:
			said.append(area)
			if tut and not TutorialSteps.ada(tut).any(func(r): return r.key == "shoveled" and String(r.text.call()).contains(area) and not r.done.call()):
				return "wake: with the %s to shovel the slip says %s" % [area, TutorialSteps.ada(tut).filter(func(r): return r.key == "shoveled")]
		if Wake.did("shoveled"):
			return "wake: the shovelling was done with the %s still under snow" % area
		var at := ps.deepest(area)
		ps.shovel_at(at, i * 0.7)
		if i % 10 == 0:
			await _frames(tree, 1)
	await _frames(tree)
	print("wake: shovelled in %d bites, porch %.2f, path %.2f" % [int(GameState.n.get("scoops", 0)), ps.clear_area.porch, ps.clear_area.path])
	if said != ["porch", "path"] or not Wake.did("shoveled") or not GameState.g.learned.get("snow", false):
		return "wake: shovelled %s, done %s, known %s" % [said, Wake.did("shoveled"), GameState.g.learned.get("snow")]
	return ""


## The broom, once all is swept: it comes into your hands without a jump, its sleeves end outside the picture, it stays there, and it rubs out wet prints.
static func _broom(tree: SceneTree, inn: Node3D) -> String:
	var w: Wake = Wake.inst
	var h := w._hands()
	var was := Transform3D(Basis.from_euler(Vector3(0.3, 0.5, 0.2)).scaled(Vector3.ONE * Hands.ARM_SCALE), Vector3(0.1, -0.1, -0.5))
	GameState.n["broom"] = true
	h.hand_over("broom", was)
	var arm := w._arm_r
	if arm.global_position.distance_to(was.origin) > 0.01 or arm.global_basis.orthonormalized().get_rotation_quaternion().angle_to(was.basis.orthonormalized().get_rotation_quaternion()) > 0.05:
		return "the hand jumped from %s to %s as it took the broom" % [was.origin, arm.global_position]
	if not await _until(tree, 2.0, func(): return arm.find_children("*", "HandEase", false, false).is_empty()):
		return "the hand never settles on the broom"
	await _frames(tree)
	for a: Node3D in [w._arm_r, w._arm_l]:
		var joints := a.get_node(^"Joints") as FpArm
		var end := joints.global_transform * joints.get_bone_global_pose(FpArm.AT.size() - 1) * Vector3(0, 0, FpArm.END - FpArm.ELBOW)
		var tall := tan(deg_to_rad(h._cam.fov) * 0.5) * absf(end.z)
		if end.z < 0.0 and absf(end.y) < tall and absf(end.x) < tall * h._cam.get_viewport().get_visible_rect().size.aspect():
			return "the sleeve on the broom ends in the picture at %s" % end
		var sh := h._look * (Hands.SHOULDER * Vector3(-1.0 if a == w._arm_l else 1.0, 1, 1))   # and every arm runs straight to its shoulder
		if a.global_basis.z.angle_to(sh - a.global_position) > 0.12 or joints.get_bone_global_pose(FpArm.AT.size() - 1).basis.z.angle_to(Vector3.BACK) > 0.01:
			return "an arm on the broom is %.2f rad off its shoulder, or bent" % a.global_basis.z.angle_to(sh - a.global_position)
	var wet: WetPrints = NpcPrints._inst.wet
	for i in 40:
		wet.mark("boot", WetPrints.DOOR.x, WetPrints.DOOR.z - 0.4, 0.0)
	var count := func() -> int: return wet._decals.filter(func(d): return d.visible).size()
	var before: int = count.call()
	for i in 12:   # one push over them
		wet.wipe(Vector3(WetPrints.DOOR.x, 0, WetPrints.DOOR.z - 0.6 + 0.04 * i), Vector2(0, 1), 0.04)
	if before == 0 or count.call() > before / 4:
		return "the broom went over %d wet prints and left %d" % [before, count.call()]
	if w.dust != null or h.held_key_now() != "broom" or not GameState.n.broom:
		return "the broom did not stay in hand (%s, dust %s)" % [h.held_key_now(), w.dust]
	w.put_back()
	if not await _until(tree, 4.0, func(): return HandMove.running == 0) or not w._broom.visible or GameState.n.broom:
		return "the broom did not go back to its corner"
	return ""


## Ada's money: first on the slip, before the keys. T with it on its way to your hand gives it once; then taken by hand, which gives it once too.
static func _money(tree: SceneTree, inn: Node3D, tut: Tutorial) -> String:
	if tut:
		var left: Array = TutorialSteps.ada(tut).filter(func(r): return not r.done.call()).map(func(r): return r.key)
		if left.slice(0, 4) != ["envelope", "keys", "engine", "bought"]:
			return "wake: after the snow the slip goes on with %s" % [left]
	if Wake.pantry_label() != "E: take money":
		return "wake: the pantry with Ada's money in it says '%s'" % Wake.pantry_label()
	var had := int(GameState.g.coins)
	Wake.inst.take_money()
	await tree.create_timer(0.4).timeout
	Wake.inst.do_for_you("envelope")
	await tree.create_timer(1.6).timeout
	if int(GameState.g.coins) != had + Wake.COINS or HandMove.running != 0 or Wake.inst.busy or Wake.inst.money:
		return "wake: T while taking the money left %s coins, %d moves, busy %s" % [GameState.g.coins, HandMove.running, Wake.inst.busy]
	GameState.g.coins = had
	GameState.g.wake.erase("envelope")
	await _reload(tree, inn)
	Wake.inst.take_money()
	if not await _until(tree, 8.0, func(): return Wake.did("envelope") and not Wake.inst.busy and HandMove.running == 0):
		return "wake: the money never reached your pocket"
	if int(GameState.g.coins) != had + Wake.COINS or Wake.inst.money or Wake.pantry_label() != "The pantry is empty":
		return "wake: with the money taken you have %s coins and the pantry says '%s'" % [GameState.g.coins, Wake.pantry_label()]
	return ""


## The dead engine: trying her is what shows it, every time until she is put right, she does not pull, and the fix (or T) ticks it off.
static func _engine(tree: SceneTree, tut: Tutorial) -> String:
	var old := {"wake": {"begun": true, "keys": true}}
	GameState.MIGRATIONS[-1].call(old)
	if not old.wake.get("engine", false):
		return "wake: an old save with the keys in its pocket is sent back to a dead engine"
	var car = tree.get_first_node_in_group("player_car")
	if car == null:
		Wake.inst.do_for_you("engine")
		return ""
	car.trip.on_get_in()
	if not car.trip.stalled or car.drive_k != 0.0:
		return "wake: the first night the truck starts at once"
	if tut and tut.hood_at() == null:
		return "wake: the slip does not point at the hood"
	car.trip._stall_over()
	if not Wake.did("engine") or car.trip.stalled or car.drive_k != 1.0:
		return "wake: with the engine put right the job is %s, stalled %s" % [Wake.did("engine"), car.trip.stalled]
	car.trip.on_get_in()
	if car.trip.stalled:
		return "wake: she stalls again right after"
	GameState.g.wake.erase("engine")
	car.trip.on_get_in()
	Wake.inst.do_for_you("engine")   # T
	if car.trip.stalled:
		return "wake: T on the engine leaves her stalled"
	return ""


## The car keys: on the slip, and no driving off without them.
static func _keys(tree: SceneTree, tut: Tutorial) -> String:
	var car = tree.get_first_node_in_group("player_car")
	if tut and not TutorialSteps.ada(tut).any(func(r): return r.key == "keys" and not r.done.call()):
		return "wake: the car keys are not on the slip"
	if car:
		if not car.seat.label.call().contains("keys"):
			return "wake: without the keys the car says '%s'" % car.seat.label.call()
		car.seat.used.emit(tree.get_first_node_in_group("player"))
		if car.driving:
			return "wake: you drove off without the keys"
	Wake.inst.take_keys()
	if not await _until(tree, 8.0, func(): return Wake.did("keys") and not Wake.inst.busy and HandMove.running == 0):
		return "wake: the keys never reached your pocket"
	if car and car.seat.label.call() != "E: drive":
		return "wake: with the keys in your pocket the car says '%s'" % [car.seat.label.call() if car else ""]
	return ""


## What lies in the basket really rolls when it is pushed about, and nothing leaves it.
static func _rolls(tree: SceneTree, inn: Node3D) -> String:
	var pace := Engine.time_scale
	Engine.time_scale = 1.0   # the game's own physics step: at the checks' 4x a thing sinks up to 9 cm into the sides, in play it never stays in
	var b := BasketBox.new()
	inn.add_child(b)
	b.push = Vector3.DOWN * 9.8
	for k in ShopBasket.LIST:
		b.add(k, ShopBasket.over(k))
		for i in 36:   # steps, not seconds: a headless run is slow
			await tree.physics_frame
	var out := 0.0   # m through the floor or a side
	var far := 0.0
	for g in [Vector3(7, -9.8, 0), Vector3(-7, -9.8, 0), Vector3(0, -9.8, 7), Vector3(0, -9.8, -7), Vector3.DOWN * 9.8]:
		var was: Array = b.where("potatoes")
		b.push = g
		for i in 60:
			await tree.physics_frame
		for i in was.size():
			far = maxf(far, was[i].origin.distance_to(b.where("potatoes")[i].origin))
		for k in ShopBasket.LIST:
			for piece in b._of[k]:
				for c: CollisionShape3D in piece.body.find_children("*", "CollisionShape3D", false, false):
					for v in (c.shape as ConvexPolygonShape3D).points:
						var p: Vector3 = piece.body.transform * v / BasketBox.BIG
						out = maxf(out, maxf(BasketBox.FLOOR - p.y, maxf(absf(p.x) - BasketBox.HALF.x, absf(p.z) - BasketBox.HALF.y) - BasketBox.LEAN * p.y))
	print("wake: a potato rolled %.0f cm in the basket, nothing more than %.1f mm into its sides" % [far * 100.0, out * 1000.0])
	b.queue_free()
	Engine.time_scale = pace
	if out > 0.004:   # Jolt lets bodies sink in a little
		return "something in the basket went %.3f m through its sides" % out
	return "" if far > 0.04 else "a hard push moved a potato in the basket %.3f m" % far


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
	var door: DoorSwing = c.get_parent().door
	door.keeper_open = true
	if not await _until(tree, 4.0, func(): return door.hinge.rotation.y >= door.wide - 0.01):
		return "wake: the grocery's door did not open"
	for way in [-1.0, 1.0]:   # just in at the door, with nothing but left or right held, you get past its open leaf and the baskets
		player.global_position = c.to_global(Vector3(0.0, 0.4, -0.75))
		for i in 120:
			await tree.physics_frame
			var step: Vector3 = c.global_basis * Vector3(way * 0.03, 0.0, 0.0)
			var hit := (player as CharacterBody3D).move_and_collide(step)
			if hit:
				player.move_and_collide(hit.get_remainder().slide(hit.get_normal()))
		var got: float = c.to_local(player.global_position).x * way
		if got < 1.6:
			return "wake: in at the grocery's door and %s, you get %.2f m" % ["left" if way < 0.0 else "right", got]
	door.keeper_open = false
	player.global_position = c.to_global(Vector3(0.4, 0.4, -4.2))
	for round_ in 4:   # you walk off before paying; T while Walt rings you up; you walk off with your coins on the counter; and all the way
		if round_ >= 2:   # as before the shopping
			GameState.g.wake.erase("bought")
			GameState.g.coins = Wake.COINS
			GameState.g.bag = []
			GameState.g.togo = []
		c.take_basket()
		if not await _until(tree, 8.0, func(): return not c.busy and c.have):
			return "wake: no basket in hand"
		await tree.create_timer(HandEase.SECS * 2.0).timeout   # the hand has slid into its grip
		var h: Hands = player.hands
		var arm := h.held.find_child("armL", true, false) as Node3D
		var off := ((c._held.global_transform * ShopBasket._handle(c._held)) - arm.global_transform * (arm.get_meta("cup") as Vector3)).length() if arm else INF
		if off > 0.025:
			return "wake: the hand is %.3f m off the basket's handle" % off
		for k in ShopBasket.LIST:
			c.take(k)
			if not await _until(tree, 8.0, func(): return not c.busy and k in c.taken):
				return "wake: %s did not land in the basket (%s)" % [k, c.taken]
			if k != ShopBasket.LIST[-1]:   # Walt waits for the whole list
				c.pay()
				if c.busy or c.paying() or not c.counter_prompt().begins_with("Still need"):
					return "wake: with only %s in the basket the counter says '%s', paying %s" % [c.taken, c.counter_prompt(), c.paying()]
			await _frames(tree, 2)
			if tut and not tut.view.rows[1 + ShopBasket.LIST.find(k)].done:
				return "wake: %s in the basket is not ticked off (%s)" % [k, tut.view]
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
		if round_ == 1:
			Wake.inst.do_for_you("bought")
			await tree.create_timer(6.0).timeout
			if GameState.g.bag.size() != 4 or int(GameState.g.coins) != 0 or c.paying() or c.busy or c.have or HandMove.running != 0:
				return "wake: T while Walt rang you up left bag %s, %s coins, at the counter %s, busy %s, basket %s" % [GameState.g.bag, GameState.g.coins, c.paying(), c.busy, c.have]
			continue
		if not await _until(tree, 25.0, func(): return c.till.state == "pay"):
			return "wake: Walt never asked for the money (%s)" % c.till.state
		if c._sub == null or not c._sub.text.contains("20 coins"):
			return "wake: Walt says %s when it is time to pay" % [c._sub.text if c._sub else "nothing"]
		if c.till.total != 20 or int(GameState.g.coins) != Wake.COINS:
			return "wake: the till says %s, you have %s coins" % [c.till.total, GameState.g.coins]
		c.pay()
		if round_ == 2:
			await _until(tree, 8.0, func(): return c.till.state == "coins")
			player.global_position = c.to_global(Vector3(0.0, 0.4, 14.0))
			await _until(tree, 8.0, func(): return not is_instance_valid(c.till))
			await _frames(tree, 5)
			if GameState.g.bag.size() != 4 or int(GameState.g.coins) != 0 or c.paying():
				return "wake: paid and walked off with bag %s and %s coins" % [GameState.g.bag, GameState.g.coins]
			player.global_position = c.to_global(Vector3(0.4, 0.4, -4.2))
			await _frames(tree, 10)
			continue
		if not await _until(tree, 15.0, func(): return c.till.state == "take"):
			return "wake: Walt kept the bag (%s)" % c.till.state
		c.pay()
		if not await _until(tree, 10.0, func(): return not c.busy and not is_instance_valid(c.till)):
			return "wake: the bag never reached your hand"
	Engine.time_scale = 1.0
	if GameState.g.bag.size() != 4 or not "groceries" in GameState.g.togo:
		return "wake: the bag holds %s, you carry %s" % [GameState.g.bag, GameState.g.togo]
	var s = c.get_parent().get("_clerk")
	if s and not await _until(tree, 5.0, func(): return not is_instance_valid(s.job)):
		return "wake: Walt is still busy with you"
	player.global_position = inn.to_global(Vector3(0, 0.1, 0.5))
	return ""
