extends Node
## `--check` for port PR 14: two crates are ordered in the shop and Hob walks them up the road on his sled, unloads both by
## carrying them to the pile by the steps, takes a bowl of soup for a tip and goes home; the keeper picks a crate up and
## unpacks it in the pantry (+4 baskets); a polar bear, a reindeer, Rudolph and the Yeti each come up the road, wait,
## are fed what they want, pay and leave; the snowman hops and leaves a round dent. Boots, paws, hooves, bare feet and
## dents are left in the snow (on a scratch floor the check lays under the path). Called by main.gd after the guests check.

var _fail := ""
var _floor: StaticBody3D


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	var keep_g: Dictionary = GameState.g
	var keep_n: Dictionary = GameState.n
	GameState.g = GameState.fresh_game()
	GameState.g.night = 5
	GameState.n = GameState.fresh_night()
	var keep_pos := player.global_position
	_floor = StaticBody3D.new()   # the yard under the path (the street scene has none): its top is the inn's y 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(14, 1, 14)
	cs.shape = box
	_floor.add_child(cs)
	inn.add_child(_floor)
	_floor.position = Vector3(3, -0.5, 13)
	player.global_position = inn.to_global(Vector3(-1.5, 0.1, 9.5))
	Engine.time_scale = 4.0
	var vs := Visitors.new(inn, false)
	inn.get_parent().add_child(vs)
	var why := await _run(vs, player, inn)
	Engine.time_scale = 1.0
	vs.mail.clear()
	vs.porch.clear()
	vs.queue_free()
	_floor.queue_free()
	player.global_position = keep_pos
	GameState.g = keep_g
	GameState.n = keep_n
	queue_free()
	return why


## Wait (in game seconds) until cond is true.
func _until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while not cond.call():
		t += get_process_delta_time()
		if t > secs:
			return false
		await get_tree().process_frame
	return true


func _run(vs: Visitors, player: Node3D, inn: Node3D) -> String:
	var g := GameState.g
	var n := GameState.n
	# ---- ordering
	g.coins = 100
	if not vs.buy_crate() or not vs.buy_crate():
		return "buying two crates failed"
	if int(g.coins) != 76 or int(g.crateOrder) != 2 or vs.mail.ph != "due":
		return "after two orders: %d coins, %d on order, Hob %s (wanted 76, 2, due)" % [g.coins, g.crateOrder, vs.mail.ph]
	if not vs.buy_crate() or vs.buy_crate():
		return "the porch should hold three crates: the third order goes through, the fourth does not"
	g.coins = 100
	g.crateOrder = 2
	n["time"] = vs.mail.at + 1.0
	# ---- Hob unloads
	if not await _until(func(): return vs.mail.ph == "unload", 40.0):
		return "Hob never reached the steps (phase %s at %s)" % [vs.mail.ph, vs.mail.p.position if vs.mail.p else "nowhere"]
	if not await _until(func(): return vs.mail.ph == "linger", 60.0):
		return "Hob did not finish unloading (phase %s, %d crates down)" % [vs.mail.ph, vs.mail.delivered]
	if int(g.crates) != 2 or vs.crates.size() != 2 or int(g.crateOrder) != 0:
		return "after unloading: %d crates by the steps (%d nodes), %d still on order; wanted 2, 2, 0" % [g.crates, vs.crates.size(), g.crateOrder]
	for i in 2:
		var spot: Array = vs.crate_spot(i)
		var c: Node3D = vs.crates[i]
		if absf(c.position.x - spot[0]) > 0.01 or absf(c.position.y - spot[1]) > 0.01:
			return "crate %d lies at %s, not its spot %s" % [i, c.position, spot]
	if not g.logbook.has("mailman") or not g.visitGifts.has("mailman") or int(g.mailVisits) != 1:
		return "Hob's first visit was not written down (logbook %s, gifts %s)" % [g.logbook, g.visitGifts]
	print("mail check: both crates by the steps, order cleared")
	# ---- the keeper carries one in
	if vs._crate_label(0) == "":
		return "no prompt on the crate by the steps"
	if not vs.take_crate() or not n.get("crate") or int(g.crates) != 1 or vs.crates.size() != 1:
		return "taking a crate: n.crate %s, %d left by the steps" % [n.get("crate"), g.crates]
	if not Hands.carried["crate"].has.call():
		return "a crate in your arms is not in Hands.carried"
	if vs.take_crate():
		return "a second crate was picked up with both arms full"
	var stock := Pantry.of("potato")
	if not vs.unpack_crate() or Pantry.of("potato") != stock + Visitors.CRATE_BASKETS or n.get("crate"):
		return "unpacking: stock %d -> %d, n.crate %s" % [stock, g.pantry, n.get("crate")]
	print("crate check: picked up, carried, unpacked +%d baskets" % Visitors.CRATE_BASKETS)
	# ---- Hob takes a bowl of soup
	n["bowl"] = true
	n["sel"] = "bowl"
	n["bowlDish"] = "soup"
	var coins := int(g.coins)
	vs.mail.talk()
	if not vs.mail.fed or n.get("bowl"):
		return "Hob did not take the bowl"
	if not await _until(func(): return vs.mail.ph == "off", 40.0):
		return "Hob did not leave after his soup (phase %s)" % vs.mail.ph
	if int(g.coins) != coins + 5:
		return "Hob's tip: coins %d -> %d, wanted +5" % [coins, g.coins]
	if vs.prints.count_of("boot") < 6:
		return "Hob left %d boot prints in the snow, wanted a trail of them" % vs.prints.count_of("boot")
	if vs.prints.steps < 3:
		return "only %d footsteps were heard near the keeper" % vs.prints.steps
	print("mail check: soup taken, tip paid, he went home; %d boot prints, %d footsteps" % [vs.prints.count_of("boot"), vs.prints.steps])
	# ---- porch visitors
	for kind in ["polarbear", "reindeer", "rudolph", "yeti"]:
		var bad := await _porch(vs, kind)
		if bad != "":
			return bad
	if int(g.porchFed) != 4 or not g.logbook.has("yeti") or not g.logbook.has("polarbear"):
		return "porchFed %s, logbook %s" % [g.porchFed, g.logbook]
	# ---- the snowman
	var bad := _snowman(vs, inn)
	if bad != "":
		return bad
	print("visitors check ok")
	return ""


func _porch(vs: Visitors, kind: String) -> String:
	var g := GameState.g
	var n := GameState.n
	var K: Dictionary = PorchVisitors.KINDS[kind]
	var feet := [0]
	var heard := func(_at, _loud): feet[0] += 1
	vs.prints.stepped.connect(heard)
	vs.porch.spawn(kind)
	var p: Node3D = vs.porch.v.p
	if not await _until(func(): return vs.porch.v != null and vs.porch.v.ph == "wait", 40.0):
		return "%s never reached the steps (%s)" % [kind, p.position]
	if p.position.distance_to(Vector3(K.stop.x, 0, K.stop.y)) > 0.1:
		return "%s stopped at %s, not %s" % [kind, p.position, K.stop]
	if vs.porch._label().find("wants") < 0:
		return "%s shows '%s' with nothing in your hands" % [kind, vs.porch._label()]
	if vs.porch.feed():
		return "%s was fed with empty hands" % kind
	match K.wants:
		"fish":
			n["basket"] = ["fish"]
		"carrot":
			n["basket"] = ["carrot"]
		_:
			n["bowl"] = true
			n["sel"] = "bowl"
			n["bowlDish"] = "stew"
	if vs.porch._label().find("E: give") != 0:
		return "%s shows '%s' with its food in your hands" % [kind, vs.porch._label()]
	var coins := int(g.coins)
	var fed := vs.porch.fed_count
	if not vs.porch.feed():
		return "feeding %s was refused" % kind
	if n.get("bowl") or not (n.get("basket", []) as Array).is_empty():
		return "%s took the food but it is still in your hands" % kind
	if not await _until(func(): return vs.porch.fed_count > fed, 30.0):
		return "%s never finished eating" % kind
	if int(g.coins) != coins + int(K.pay):
		return "%s paid %d, wanted %d" % [kind, int(g.coins) - coins, K.pay]
	if not await _until(func(): return vs.porch.v == null, 40.0):
		return "%s never left" % kind
	vs.prints.stepped.disconnect(heard)
	if feet[0] < 3 or kind == "yeti" and vs.prints.count_of("yeti") < 2:   # the animals' prints need the yard's snow, which is not here: AnimalTracks.check
		return "%s put its feet down %d times and left %d prints" % [kind, feet[0], vs.prints.count_of("yeti")]
	print("porch check: %s waited, ate and paid %d (%d steps)" % [kind, K.pay, feet[0]])
	return ""


## The snowman hops: forward only in the air (W.pace), one dent per landing.
func _snowman(vs: Visitors, inn: Node3D) -> String:
	var look := {"scarf": 0xC0392B, "hairStyle": "bald", "scale": 1.0}
	var s := vs.make_person(look, "snowman", "snowman")
	s.visible = true
	s.position = Vector3(2.5, 0, 12.0)
	var W := {"ph": 0.0}
	var airborne := 0
	var grounded := 0
	for i in 300:
		s.gait(W, 0.02, 0.45)
		if float(W.pace) > 0.0:
			airborne += 1
		else:
			grounded += 1
		if s.torso.position.y > 0.2:
			s.queue_free()
			return "the snowman hopped %.2f m up" % s.torso.position.y
	s.queue_free()
	if airborne == 0 or grounded == 0:
		return "the snowman never left the ground or never landed (%d air, %d ground frames)" % [airborne, grounded]
	var dents := vs.prints.count_of("hop")
	if dents < 3:
		return "the snowman left %d dents in 6 s of hopping" % dents
	print("snowman check: %d air / %d ground frames, %d dents" % [airborne, grounded, dents])
	return ""
