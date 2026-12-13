class_name CheckTownLife
## `--inn --check` (world.gd, after the gas station): the town's life base. Every named place (data/town_places.gd) sits
## on the baked town navmesh and can be walked to from the square, and the opening hours hold (shops to midnight, the
## diner to 2 AM, the gas station all night). `clerks` then walks the keeper round the shops with the clock held: a clerk
## behind every counter while open, the greeting before the shop panel, the met count saved, and at closing the sign,
## the lock, the prompt, and the keeper still able to walk out of a locked shop. Returns "" or why it failed. A place off the mesh usually means a stale
## bake: `godot_console --headless --path godot -- --inn --bake-town-nav`.


static func run(life: TownLife) -> String:
	if TownPlaces.PLACES.is_empty():
		return "town life: no places"
	var map := life.get_world_3d().navigation_map
	var sq := life.to_world("square")
	var bad: Array[String] = []   # every bad place at once, with the nearest mesh point in town space: one fix pass after a rebake
	for name in TownPlaces.PLACES:
		var at := life.to_world(name)
		var near := NavigationServer3D.map_get_closest_point(map, at)
		if near.distance_to(at) > 0.3:
			bad.append("%s is %.2f m off the navmesh (nearest %s)" % [name, near.distance_to(at), life.to_local(near)])
			continue
		if TownPlaces.PLACES[name].get("island", false):
			continue   # on the mesh but walled off on purpose (town_places.gd: the post office's and gas station's clerks)
		var p := life.path(sq, at)
		if p.is_empty() or p[p.size() - 1].distance_to(at) > 0.5:
			bad.append("no path from the square to %s (%s)" % [name, "none" if p.is_empty() else "ends %.1f m short" % p[p.size() - 1].distance_to(at)])
	if not bad.is_empty():
		return "town life (rebake: --inn --bake-town-nav, or move the place): " + "; ".join(bad)
	for c in [["bakery", 23.5, true], ["bakery", 24.5, false], ["diner", 25.5, true], ["diner", 26.5, false], ["gas", 29.0, true]]:
		if TownPlaces.is_open(c[0], c[1]) != c[2]:
			return "town life: is_open(%s, %.1f) should be %s" % c
	return ""


## Town life PR 2: the clerks and the opening hours. Moves the keeper (the drive-to-town check is over by now) and holds the
## clock; puts both back.
static func clerks(life: TownLife, player: Node3D) -> String:
	var town := life.get_parent()
	var shops := {}
	for n in town.get_children():
		if n.get("kind") != null and TownFolk.CLERKS.has(String(n.kind)):
			shops[String(n.kind)] = n
	if town.get_node_or_null("Gas"):
		shops["gas"] = town.get_node("Gas")
	if shops.size() != TownFolk.CLERKS.size():
		return "town life: shops with a clerk %s, want %s" % [shops.keys(), TownFolk.CLERKS.keys()]
	var at := player.global_position
	var why = await _clerks(life, player, shops)   # untyped: a script error inside returns null, which `:=` would make ""
	if not why is String:
		why = "town life: the clerks check stopped on a script error"
	NightClock.hold = -1.0
	player.global_position = at
	Input.action_release("forward")
	return why


static func _clerks(life: TownLife, player: Node3D, shops: Dictionary):   # untyped: see clerks()
	var tree := life.get_tree()
	NightClock.hold = 16.0
	for kind in shops:
		player.global_position = life.to_world(kind + "_door_out") + Vector3(0, 0.3, 0)
		for _k in 6:
			await tree.physics_frame
		var c: Guest = shops[kind].clerk
		if c == null:
			return "town life: no %s clerk at 4 PM with the keeper at the door" % kind
		var d := c.global_position.distance_to(life.to_world(kind + "_clerk"))
		if d > 0.4:
			return "town life: the %s clerk stands %.2f m from %s_clerk" % [kind, d, kind]
		var dr = shops[kind].get("door")
		if dr and (not dr.inside(life.to_world(kind + "_clerk")) or dr.inside(life.to_world(kind + "_door_out"))):
			return "town life: the %s door's inside is the wrong way round (DoorSwing.inside)" % kind
	var bakery: Node3D = shops.bakery
	var hud := tree.get_first_node_in_group("hud")
	var mgr := tree.get_first_node_in_group("guests_mgr") as Guests
	GameState.g.townMet = {}
	GameState.g.townMetDay = {}
	player.global_position = life.to_world("bakery_counter") + Vector3(0, 0.3, 0)
	await tree.physics_frame
	bakery.interact(player)
	if mgr == null or not mgr.convo.on:
		return "town life: E at the open bakery's counter started no greeting"
	mgr.convo.end()
	if not hud._shop.visible:
		return "town life: the bakery's panel did not open after the greeting"
	hud.close_shop()
	var m1 := life.meet("bakery_clerk")
	var m2 := life.meet("bakery_clerk")
	if m1 != 1 or m2 != 1:
		return "town life: meeting the baker again the same night counted %d, %d (want 1, 1)" % [m1, m2]
	GameState.save_game()
	GameState.g.townMet = {}
	GameState.load_game()
	if int(GameState.g.townMet.get("bakery_clerk", 0)) != 1:
		return "town life: townMet did not survive a save and load (%s)" % GameState.g.townMet
	NightClock.hold = 24.5
	player.global_position = life.to_world("bakery_door_out") + Vector3(0, 0.3, 0)
	var swung := 0.0   # the door must open for the baker walking out, though it's locked to the keeper outside
	for _k in 600:
		await tree.physics_frame
		var b: Guest = bakery.clerk
		if b and b.global_position.distance_to(bakery.door.hinge.global_position) < DoorSwing.REACH:
			swung = maxf(swung, bakery.door.hinge.rotation.y)
	if swung < 1.0:
		return "town life: the bakery door did not open for the baker walking out at closing (swung %.2f)" % swung
	if bakery.open_now():
		return "town life: the bakery is open at 12:30 AM"
	var bc: Guest = bakery.clerk
	if bc != null and not bakery.closing:
		return "town life: the baker is still at the counter after midnight"
	if not bakery.door.locked:
		return "town life: the bakery's door is not locked after midnight"
	if bakery.prompt_for(player) != "Closed, opens in the afternoon":
		return "town life: the closed bakery's prompt is \"%s\"" % bakery.prompt_for(player)
	if bakery.sign == null or absf(wrapf(bakery.sign.rotation.y, 0.0, TAU) - PI) > 0.1:
		return "town life: the bakery's sign does not show Closed"
	if not shops.diner.open_now() or shops.diner.door.locked:
		return "town life: the diner is closed at 12:30 AM (it stays open to 2)"
	# the keeper inside the locked bakery walks out (Review Focus 3)
	var out := life.to_world("bakery_door_out")
	player.global_position = life.to_world("bakery_counter") + Vector3(0, 0.3, 0)
	await tree.physics_frame
	var p := life.path(player.global_position, out)
	var i := 1
	Input.action_press("forward")
	for _k in 900:
		var flat := Vector2(player.global_position.x - out.x, player.global_position.z - out.z)
		if flat.length() < 0.6:
			break
		while i < p.size() - 1 and Vector2(player.global_position.x - p[i].x, player.global_position.z - p[i].z).length() < 0.4:
			i += 1
		var to: Vector3 = p[mini(i, p.size() - 1)] - player.global_position
		player.rotation.y = atan2(-to.x, -to.z)   # the keeper walks along -Z
		await tree.physics_frame
	Input.action_release("forward")
	var left := Vector2(player.global_position.x - out.x, player.global_position.z - out.z).length()
	if left > 0.6:
		return "town life: the keeper could not walk out of the locked bakery (stuck %.1f m from the door, at %s)" % [left, life.to_local(player.global_position)]
	return ""
