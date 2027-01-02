extends "res://tools/keeper_films.gd"
## Dev helper: small things about the cabin, filmed: `godot --path godot --fixed-fps 60 --audio-driver Dummy -- --inn --home-film-shots <existing dir>
## --of wipe,lapse,ajar,lamp,mail,shops`. Every picture is <film>NNN.jpg, thirty a second unless a film says otherwise.


## Every window wiped from edge to edge and let go of; the front one from the porch too.
func _wipe_film() -> void:
	await _night(2)
	var frost: Frost = get_tree().get_first_node_in_group("frost")
	for run in 4:
		var F: Dictionary = frost.panes[run % 3]
		var m: MeshInstance3D = F.m
		var out := m.global_basis.z * signf((inn.global_position - m.global_position).dot(m.global_basis.z)) * (-1.0 if run == 3 else 1.0)
		frost.cheat()
		player.global_position = m.global_position + out * 1.3 + Vector3.DOWN * 1.5
		player.rotation.y = atan2(out.x, out.z)
		player.cam.rotation.x = 0.0
		await wait(0.6)
		_n = 0
		_rec = "wipe%d_" % run
		await wait(0.1)
		_every = 0.032
		frost.qa_hold = true
		print("WIPE %d began %s" % [run, frost._begin()])
		await wait(1.3)
		for to: Vector2 in [Vector2(-1, -1), Vector2(1, 0), Vector2(0, 0.25), Vector2(-1, 0), Vector2(0, 0.25), Vector2(1, 0), Vector2(0, 0.25), Vector2(-1, 0), Vector2(0, 0.3), Vector2(1, 0)]:
			for i in 30:
				if not frost._wipe.is_empty():
					frost._move(to * Vector2(F.w, F.h) / Frost.WIPE_K / 30.0)
				await get_tree().process_frame
		print("WIPE %d left %.3f" % [run, F.level])
		frost.qa_hold = false
		await wait(2.2)
		_rec = ""


## The sign turned to Open in the morning, and what you come back to.
func _lapse_film() -> void:
	var a := await _night(2)
	var nf: NightFlow = a[0]
	GameState.n.open = false
	GameState.n.day = 9.0
	GameState.n.time = 0.0
	await stand(Vector3(2.0, 0.1, 4.7), Vector3(2.0, 1.2, 3.1), 2.0)
	_every = 0.24
	_rec = "lapse"
	nf.open_for_the_night()
	await wait(10.0)
	await stand(Vector3(2.0, 0.1, 5.2), Vector3(2.0, 2.0, 12.0), 2.0)
	print("LAPSE hour %.2f open %s ui %s" % [NightClock.sky_hour(), GameState.n.open, GameState.ui_open])


## The door left open, and you by the far window.
func _ajar_film() -> void:
	await _night(2)
	await stand(Vector3(2.0, 0.05, 1.4), Vector3(2.0, 1.2, 3.1), 0.5)
	inn.get_node("Fire").toggle_door()
	await wait(1.5)
	await stand(Vector3(-1.2, 0.05, -0.6), Vector3(2.0, 1.2, 3.1), 0.5)
	_every = 0.95
	_rec = "ajar"
	for i in 26:
		await wait(1.0)
		print("AJAR %d s: open %s, %.2f rad" % [i, GameState.n.doorOpen, inn.get_node("Fire")._door_swing.hinge.rotation.y])


## The lantern set down and taken up again, in the cabin and out in the snow.
func _lamp_film() -> void:
	await _night(2)
	player.set_physics_process(true)
	GameState.n["lantern"] = true
	_every = 0.032
	for v: Array in [[Vector3(0.3, 0.05, 1.2), Vector3(0.6, 0.0, -0.2)], [Vector3(2.3, 0.1, 9.0), Vector3(2.4, 0.0, 10.6)]]:
		await stand(v[0], v[1], 1.0)
		_rec = "lamp"
		await wait(0.3)
		print("LAMP spot %s" % [LanternDown.spot()])
		var g := InputEventKey.new()   # by the key itself: called from here it is a frame late
		g.physical_keycode = KEY_G
		g.keycode = KEY_G
		g.pressed = true
		Input.parse_input_event(g)
		await wait(1.6)
		print("LAMP prompt '%s'" % [player._target.label.call() if player._target is Usable else player._target])
		LanternDown.inst.take()
		await wait(1.6)
		_rec = ""
		print("LAMP held %s" % player.hands.held_key)


## Mail: on the HUD indoors and by the box, and gone once it is read.
func _mail_film() -> void:
	await _night(4)
	GameState.n.event = ""
	_every = 0.45
	_rec = "mail"
	await stand(Vector3(0.3, 0.05, 1.2), Vector3(2.0, 1.2, 3.1), 1.0)
	await stand(Vector3(3.0, 0.1, 10.6), Vector3(4.2, 1.1, 12.1), 1.0)
	get_tree().get_first_node_in_group("driveway").take_mail()
	await wait(1.0)
	_rec = ""   # and the ledger the morning after
	GameState.g.night = 5
	get_tree().get_first_node_in_group("night_flow").end_night(true)
	while not GameState.n.get("morningDone", false):
		await get_tree().process_frame
	await wait(6.0)
	_rec = "ledger"
	await wait(1.0)


## The mechanic's door and a shop's left open, and you over the road: both shut by themselves.
func _shops_film() -> void:
	await _night(2)
	NightClock.hold = 14.0   # the shops are open
	player.set_physics_process(false)
	while get_tree().root.find_children("*", "Garage", true, false).is_empty():
		await wait(1.0)
	await wait(20.0)
	var garage := get_tree().root.find_children("*", "Garage", true, false)[0] as Garage
	var swings := get_tree().root.find_children("*", "DoorSwing", true, false).filter(func(s): return not s.manual and s.is_inside_tree() and s.hinge != null)
	swings.sort_custom(func(a, b): return a.hinge.global_position.distance_to(garage.global_position) < b.hinge.global_position.distance_to(garage.global_position))
	var shop: DoorSwing = swings[0]
	var door := garage.to_global(garage._door)
	var out := (door - garage._spot.global_position) * Vector3(1, 0, 1)
	var from := door + out.normalized() * 9.0
	player.global_position = Vector3(from.x, door.y + 0.3, from.z)
	player.rotation.y = atan2(out.x, out.z)
	player.cam.rotation.x = 0.0
	await wait(6.0)
	garage.keeper_open = true
	shop.keeper_open = true
	_every = 0.95
	_rec = "shops"
	for i in 28:
		await wait(1.0)
		print("SHOPS %d s: garage %.2f m up, shop door %.2f rad (%s, you %.1f m off)" % [i, garage.lift, shop.hinge.rotation.y, shop.get_path(), player.global_position.distance_to(shop.hinge.global_position)])
