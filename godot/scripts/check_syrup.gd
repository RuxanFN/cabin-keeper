class_name CheckSyrup
## Birch Hill Syrup (syrup_mill.gd), part of `-- --road --check` (alone: `--only syrup`): it stands on its lot, the door opens and lets you in out of
## the snow, both people are there and talk, a batch pays out twice a night and no more, walking off costs nothing, the counter sells a bottle.

const DT := 1.0 / 60.0


static func run(road: Node3D, player: CharacterBody3D) -> String:
	var at := player.global_position
	var yaw := player.rotation.y
	var keep := GameState.g.duplicate(true)
	var why = await _run(road, player)   # untyped: a script error inside returns null
	Input.action_release("forward")
	GameState.g = keep
	player.global_position = at
	player.rotation.y = yaw
	player.velocity = Vector3.ZERO
	if why == null:
		return "the check stopped on a script error"
	return why


static func _run(road: Node3D, player: CharacterBody3D) -> String:
	var m: SyrupMill = road.syrup
	var tree := m.get_tree()
	var space := m.get_world_3d().direct_space_state
	for q in [Vector3(0, 0, 4), Vector3(-7.4, 0, 9), Vector3(8, 0, 9), Vector3(0, 0, 13)]:   # the lot is where the mill stands
		var w := m.to_global(q)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(w + Vector3.UP * 3.0, w + Vector3.DOWN * 3.0, 1))
		if hit.is_empty() or absf(hit.position.y - m.global_position.y) > 0.25:
			return "the ground by the mill at %s is %s, the mill stands at %.2f" % [q, "missing" if hit.is_empty() else "%.2f" % hit.position.y, m.global_position.y]
	var lot := MapSites.at("syrup")
	for n in m.get_children():
		if n is Node3D and Vector2(n.global_position.x, n.global_position.z).distance_to(lot) > MapSites.radius("syrup"):
			return "%s is off the mill's lot" % n.name
	player.global_position = m.to_global(Vector3(0, 0.5, 3.0))
	player.velocity = Vector3.ZERO
	player.rotation.y = m.global_rotation.y
	for _k in 90:   # the door shuts as the place loads, and stays shut for the keeper
		await tree.physics_frame
	if absf(m.door.hinge.rotation.y) > 0.05:
		return "the mill's door is open and nobody opened it"
	m.door.swing()
	Input.action_press("forward")
	for _k in 170:
		await tree.physics_frame
		if m.to_local(player.global_position).z < -1.5:
			break
	Input.action_release("forward")
	var p := m.to_local(player.global_position)
	if p.z > -1.4:
		return "walking in at the mill's door stopped at %.2v" % p
	if absf(p.y - SyrupMill.FL) > 0.12:
		return "the keeper stands at %.2f in the mill, its floor is %.2f" % [p.y, SyrupMill.FL]
	if not m.inside(player.global_position) or not NpcPrints.under_ceiling(m.get_world_3d(), player.global_position + Vector3.UP, [player.get_rid()]):
		return "it snows inside the mill"
	for _k in 10:
		await tree.process_frame
	if m.folk.size() != 2:
		return "%d people at work in the mill, want 2" % m.folk.size()
	for who in [SyrupFolk.ODILE, SyrupFolk.PERCY]:
		if not TalkType.voice(who.name).known:
			return "%s has no voice" % who.name
	var convo: Conversations = (tree.get_first_node_in_group("guests_mgr") as Guests).convo
	convo.end()
	m._talk()
	if not convo.on or convo.voice.name != "Odile Marchand":
		return "E at Odile started no talk"
	convo.end()
	var hud := tree.get_first_node_in_group("hud")
	m._counter()
	if not convo.on:
		return "Percy has no hello"
	convo.end()
	hud.close_shop()
	# ---- the counter
	var g := GameState.g
	g["coins"] = 10
	g["syrupBottles"] = 0
	m.shop()
	if not hud._shop.visible:
		return "Percy's counter opened no panel"
	hud._buy("Birch Hill Syrup", m.items()[0])
	if g.coins != 10 - SyrupMill.PRICE or SyrupMill.bottles() != 1:
		return "a bottle for %d coins left %d coins and %d bottles" % [SyrupMill.PRICE, g.coins, SyrupMill.bottles()]
	hud.close_shop()
	# ---- the pan
	g["syrupBatches"] = 0
	player.global_position = m.to_global(SyrupMill.PAN + Vector3.UP * 0.1)
	await tree.physics_frame
	if not (m.uses.pan as Usable).prompt_for(player).begins_with("E: boil"):
		return "the pan's prompt is '%s'" % (m.uses.pan as Usable).prompt_for(player)
	m._pan()
	player.global_position = m.to_global(Vector3(2.0, 0.3, -1.0))
	for _k in 5:
		await tree.process_frame
	if m.pads.active() or SyrupMill.made() != 0:
		return "walking off from the pan: pad %s, %d batches used" % [m.pads.active(), SyrupMill.made()]
	player.global_position = m.to_global(SyrupMill.PAN + Vector3.UP * 0.1)
	for n in 2:
		var pad := CozySyrup.new()
		pad.rng.seed = 3
		var t := 0.0
		while not pad.done and t < 90.0:   # one good batch, one with nobody at it but the pouring hand
			if n == 0:
				preload("res://scripts/check_treats.gd").hand(pad, t)
			elif pad.phase == "pour" and pad.at < 3:
				pad.press(true)
			pad.step(DT)
			t += DT
		if not pad.done:
			return "batch %d of syrup never finished (%s)" % [n, pad.phase]
		var r := pad.result()
		if r.q != ["perfect", "plain"][n] or r.n != [3, 1][n]:
			return "%s batch came out %s" % [["a well made", "a neglected"][n], r]
		var had := SyrupMill.bottles()
		m._boiled(pad)
		convo.end()
		if SyrupMill.bottles() != had + r.n or SyrupMill.made() != n + 1:
			return "a batch of %d left %d bottles from %d, %d made tonight" % [r.n, SyrupMill.bottles(), had, SyrupMill.made()]
	m._pan()
	if m.pads.active() or m._pan_prompt().begins_with("E:"):
		return "a third batch on one night"
	g["night"] = int(g.get("night", 1)) + 1
	if SyrupMill.made() != 0:
		return "the tanks are still empty the next night"
	return ""
