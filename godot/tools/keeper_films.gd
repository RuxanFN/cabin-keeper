extends "res://tools/wake_shots.gd"
## Dev helper: the keeper's own body and hands, filmed: `godot --path godot --fixed-fps 60 --audio-driver Dummy -- --inn --keeper-film-shots <existing dir>
## [--of walk,hair,pat,log,match,broom,money,unpack,sweep,door,map,snow,clear,bag,lost,tuck,
## bed,car,toss,bench,about,patwalk,morning,away,both,cat,fence,case,lamp] [--grandson]`. Every picture is <film>NNN.jpg, thirty a second (walk: twenty).
## `bag` and `map` load the town. The first night's jobs before each film are done for you.



func _ready() -> void:
	inn = get_parent().get_node("Inn")
	player = get_parent().get_node("Player")
	var args := OS.get_cmdline_user_args()
	if "--grandson" in args:
		GameState.g["keeper"] = "m"
		get_tree().call_group("keeper_wear", "redress")
	await wait(3.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_every = 0.032
	for k in args[args.find("--of") + 1].split(","):
		_n = 0
		print("FILM ", k)
		await call("_" + k + "_film")
		_rec = ""
	print("FILMS done")
	get_tree().quit()


## A night with a story, open and under way.
func _night(k: int) -> Array:
	GameState.g.night = k
	GameState.g.plan = null
	GameState.g["tutDone"] = true
	for j in Wake.JOBS:
		Wake.inst.do_for_you(j)
	var nf := get_tree().get_first_node_in_group("night_flow") as NightFlow
	var gs := get_tree().get_first_node_in_group("guests_mgr") as Guests
	nf.start_night(true)
	GameState.n.open = true
	GameState.n.day = 20.0
	GameState.n.time = 60.0
	GameState.n.fire = 75.0
	await wait(1.0)
	return [nf, gs]


func _talk(gs: Guests) -> void:
	var t0 := Time.get_ticks_msec()
	while gs.convo.on and Time.get_ticks_msec() - t0 < 90000:
		await wait(1.3)
		gs.convo.advance()   # the letters, then the next line
		if gs.convo.opts != null:
			await wait(0.8)
			gs.convo.choose(0)


func _sit(g: Guest) -> void:
	var t0 := Time.get_ticks_msec()
	while g.state != "sitting" and Time.get_ticks_msec() - t0 < 60000:
		await get_tree().process_frame


## Night 3: Tilly, the recipe, the smell, and the one it brings in.
func _baking_film() -> void:
	_every = 0.24
	var a := await _night(3)
	var gs: Guests = a[1]
	var t: Guest = gs.guests[0]
	print("BAKE guests %s needs %s no recipe %s, counter %s" % [gs.guests.map(func(x): return x.data.key), t.needs.keys(), StoryNights.no_recipe(), inn.find_children("Cocoa", "", true, false).map(func(c): return c.dough_prompt())])
	t.state = "knocking"
	t.arrive_knocking(0)
	t.visible = true
	await _sit(t)
	var h := inn.to_local(t.head.global_position)
	await stand(Vector3(0.2, 0.05, 0.5), h, 1.5)
	_rec = "n3a"
	await wait(1.5)
	gs.act(t)
	await _talk(gs)
	await wait(2.5)
	print("BAKE tray %s held %s" % [GameState.n.get("tray"), player.hands.held_key])
	await stand(Vector3(-2.55, 0.05, -1.35), Cocoa.KIT_AT, 1.0)
	print("BAKE counter %s" % [inn.get_node("Cocoa").dough_prompt()])
	inn.get_node("Cocoa")._use_dough()
	await wait(2.5)
	print("BAKE tray %s counter %s" % [GameState.n.get("tray"), inn.get_node("Cocoa").dough_prompt()])
	GameState.n["tray"] = "used"
	print("BAKE no recipe %s, list %s" % [StoryNights.no_recipe(), get_tree().get_first_node_in_group("tutorial").list.map(func(r): return r.key)])
	GameState.n["cookies"] = 6
	GameState.n["cookieType"] = "choc"
	GameState.n["cookieDeco"] = []
	await stand(Vector3(0.2, 0.05, 0.5), h, 2.0)
	print("BAKE guests %s" % [gs.guests.map(func(x): return [x.data.name, x.knock_at - gs.now, x.needs.keys(), x.seat])])
	print("BAKE given %s" % t.receive("cookie", {"tip": 2}))
	await wait(14.0)
	print("BAKE sugar cookies %s sweet done %s" % [GameState.has_up("sugarcookie"), t.needs.sweet.done])
	var last: Guest = gs.guests[-1]
	await stand(Vector3(2.0, 0.25, 5.2), Vector3(2.3, 1.2, 11.0), 0.5)
	var t0 := Time.get_ticks_msec()
	while last.state != "knocking" and Time.get_ticks_msec() - t0 < 60000:
		await wait(0.5)
	print("BAKE the second is %s after %.0f s" % [last.state, (Time.get_ticks_msec() - t0) / 1000.0])
	await wait(2.0)


## Night 4 from dinner to Wren by the fire.
func _dark_film() -> void:
	_every = 0.16
	var a := await _night(4)
	var gs: Guests = a[1]
	var sn := StoryNights.inst
	print("DARK event %s, guests %s, seats %s" % [GameState.n.event, gs.guests.map(func(x): return [x.data.key, x.knock_at - gs.now]), gs.available_seats()])
	var o: Guest = gs.guests.filter(func(x): return x.data.key != "wren")[0]
	o.state = "knocking"
	o.arrive_knocking(0)
	o.visible = true
	await _sit(o)
	await stand(Vector3(0.9, 0.05, 1.3), Vector3(-1.6, 1.0, 1.0), 1.0)
	_rec = "n4a"
	o.receive("soup", {"dish": "soup", "tier": "good", "ings": []})
	await wait(3.0)
	print("DARK before the cookie: stage %d, wants %s, list %s" % [StoryNights.stage(), o.needs.keys(), get_tree().get_first_node_in_group("tutorial").list.map(func(r): return r.key)])
	o.receive("cookie", {"tip": 1})
	var t0 := Time.get_ticks_msec()
	while StoryNights.stage() == 0 and Time.get_ticks_msec() - t0 < 60000:
		await get_tree().process_frame
	print("DARK cut after %.1f s, frame %d" % [(Time.get_ticks_msec() - t0) / 1000.0, _n])
	await wait(4.0)
	GameState.n.wood = 2   # the first match with your arms full
	GameState.n.sel = "wood"
	for v in [[Vector3(-1.7, 0.05, 1.3), 0], [Vector3(-0.6, 0.05, 2.0), 1], [Vector3(0.85, 0.05, -1.3), 2]]:
		await stand(v[0], sn._candles[v[1]][0].position + Vector3(0, 0.15, 0), 0.6)
		print("DARK candle %d prompt '%s' frame %d" % [v[1], player._target.label.call() if player._target else "", _n])
		sn.light(v[1])
		await wait(4.0)
		GameState.n.wood = 0
	await stand(Vector3(0.4, 0.05, 1.6), Vector3(-0.6, 1.1, -1.6), 2.0)
	GameState.n.fire = 80.0
	t0 = Time.get_ticks_msec()
	while StoryNights.stage() < StoryNights.Dark.LOST and Time.get_ticks_msec() - t0 < 60000:
		await get_tree().process_frame
	print("DARK list %s" % [get_tree().get_first_node_in_group("tutorial").list.map(func(r): return r.key)])
	print("DARK scene over, frame %d, ui %s, camera %s" % [_n, GameState.ui_open, player.cam.current])
	await stand(Vector3(1.0, 0.05, 1.5), StoryNights.LAMP_AT + Vector3(0, 0.2, 0), 1.0)
	print("DARK lamp prompt '%s'" % [player._target.label.call() if player._target else ""])
	sn.take_lamp()
	await wait(5.0)
	inn.get_node("Fire").set_door(true)
	print("DARK lantern %s held %s" % [GameState.n.get("lantern"), player.hands.held_key])
	for p: Vector3 in [Vector3(2.2, 0.3, 9.0)] + StoryNights.TRAIL.slice(0, -1) + [StoryNights.WREN_AT + Vector3(0.9, 0, -1.6)]:
		var y: float = sn._ground(p)
		await stand(Vector3(p.x, y + 0.05, p.z), sn.wren.position + Vector3(0, 0.5, 0), 2.5)
	print("DARK wren label '%s', dist %.1f" % [gs._label(sn.wren), sn.wren.position.distance_to(inn.to_local(player.global_position))])
	gs.act(sn.wren)
	await _talk(gs)
	t0 = Time.get_ticks_msec()
	var at := inn.to_local(player.global_position)
	while sn.wren.state == "lost" and Time.get_ticks_msec() - t0 < 120000:   # lead the way, looking back
		var w: Vector3 = sn.wren.position
		var way: Array = StoryNights.TRAIL.slice(0, -1)
		way.reverse()
		way += [Vector3(2.4, 0, 10.4), Vector3(2.32, 0, 7.0), Vector3(3.0, 0, 4.4)]
		var to: Vector3 = way[0]
		for q in way:
			to = q
			if q.z < w.z - 1.6 and w.distance_to(q) > 2.2:
				break
		at = at.move_toward(Vector3(to.x, at.y, to.z), get_process_delta_time() * 1.6)
		at.y = Guest.porch_y(at.z, sn._ground(at)) + 0.05
		await stand(at, w + Vector3(0, 1.1, 0), 0.01)
	print("DARK wren %s after %.0f s, frame %d" % [sn.wren.state, (Time.get_ticks_msec() - t0) / 1000.0, _n])
	gs.let_in()
	await _sit(sn.wren)
	await stand(Vector3(0.4, 0.05, 0.6), inn.to_local(sn.wren.head.global_position), 4.0)
	print("DARK gets soup %s" % sn.wren.receive("soup", {"dish": "soup", "tier": "good", "ings": []}))
	await wait(3.0)
	sn.wren.go_to_sleep()
	await wait(8.0)
	print("DARK Wren asleep: power %s, bed '%s', left %s, list %s" % [NightEvents.power_on(), a[0]._bed_label(), a[0].still_to_do(), get_tree().get_first_node_in_group("tutorial").list.map(func(r): return [r.key, r.done.call() if r.done is Callable else r.done])])
	print("DARK stage %d held %s lantern %s clock held %s needs %s" % [StoryNights.stage(), player.hands.held_key, GameState.n.lantern, GameState.n.clockHeld, sn.wren.needs.keys()])


## The pines near the gate, for story_nights.gd's trail.
## Wren's lantern, seen from close by on every side: standing, then walking home.
func _wren_film() -> void:
	_every = 0.1
	var a := await _night(4)
	var gs: Guests = a[1]
	var sn := StoryNights.inst
	sn._cut()
	for i in 3:
		sn._lit(i)
	GameState.n.dark = StoryNights.Dark.LOST
	GameState.n["lantern"] = true
	sn._shine()
	await wait(1.0)
	_rec = "ws"
	for off: Vector3 in [Vector3(0, 0, -1.7), Vector3(1.5, 0, -0.9), Vector3(-1.5, 0, -0.9), Vector3(-1.2, 0, 1.2)]:
		var p := sn.wren.position + off
		await stand(p + Vector3(0, 0.05, 0), sn.wren.position + Vector3(0, 0.75, 0), 2.0)
	gs.act(sn.wren)
	await _talk(gs)
	_rec = "ww"
	var t0 := Time.get_ticks_msec()
	while sn.wren.state == "lost" and Time.get_ticks_msec() - t0 < 14000:
		var ahead := Basis(Vector3.UP, sn.wren.rotation.y) * Vector3(-0.9 if Time.get_ticks_msec() - t0 < 7000 else 1.2, 0, 1.7)
		var p := sn.wren.position + ahead
		await stand(Vector3(p.x, sn._ground(p) + 0.05, p.z), sn.wren.position + Vector3(0, 0.75, 0), 0.01)


## Night 5: a guest eats, the phone rings, you answer with wood in your arms and hang up; then the next morning's list.
func _phone_film() -> void:
	var a := await _night(5)
	var gs: Guests = a[1]
	var sp := StoryPhone.inst
	await stand(Vector3(-2.75, 0.05, 1.0), StoryPhone.AT, 1.0)
	_every = 0.2
	_rec = "pr"
	gs.guests[0].state = "knocking"
	gs.guests[0].arrive_knocking(0)
	gs.guests[0].visible = true
	await _sit(gs.guests[0])
	gs.guests[0].receive(gs.guests[0].needs.food.get("want", "soup"), {"dish": "soup", "tier": "good", "ings": []})
	gs.guests[0].state = "fed"
	GameState.n.wood = 2
	GameState.n.sel = "wood"
	var t0 := Time.get_ticks_msec()
	while not sp.ringing and Time.get_ticks_msec() - t0 < 30000:
		await get_tree().process_frame
	print("PHONE rings %s, list %s, prompt '%s'" % [sp.ringing, get_tree().get_first_node_in_group("tutorial").list.map(func(r): return r.key), player._target.label.call() if player._target else ""])
	await wait(1.0)
	_every = 0.032
	_rec = "pa"
	sp.answer()
	await wait(2.0)
	_every = 0.5
	_rec = "pt"
	await _talk(gs)
	_every = 0.032
	_rec = "ph"
	await wait(2.0)
	print("PHONE moss '%s', handset off %s, ui %s" % [StoryPhone.stage(), sp._off, GameState.ui_open])
	await stand(Vector3(-1.2, 0.05, 0.2), Vector3(-3.9, 1.3, 1.7), 0.5)
	a[0].start_night(true)
	GameState.n.day = 9.0
	_every = 0.5
	_rec = "pd"
	await wait(5.0)
	var tut := get_tree().get_first_node_in_group("tutorial")
	print("PHONE next day: list %s, marker %s at %s" % [tut.list.map(func(r): return r.key), tut.marker.visible, tut.marker.position])


## The next day at the police station, behind the real counter.
func _station_film() -> void:
	GameState.g["moss"] = "rang"
	await _road()
	var nf := get_tree().get_first_node_in_group("night_flow") as NightFlow
	GameState.g.night = 6
	GameState.g["tutDone"] = true
	for j in Wake.JOBS:
		Wake.inst.do_for_you(j)
	nf.start_night(true)
	GameState.n.day = 12.5
	var life := get_tree().get_first_node_in_group("townfolk_life") as TownLife
	var to := func(k: String, up: float) -> Vector3: return inn.to_local(life.to_world(k)) + Vector3(0, up, 0)
	_every = 0.5
	_rec = "st"
	var out: Vector3 = to.call("police_door_out", 0.1)
	await stand(out + (out - to.call("police_clerk", 0.1)) * 0.6, out + Vector3(0, 1.6, 0), 6.0)
	await stand(to.call("police_counter", 0.05), to.call("police_clerk", 1.4), 3.0)
	var tut := get_tree().get_first_node_in_group("tutorial")
	print("STATION list %s, prompt '%s'" % [tut.list.map(func(r): return [r.key, r.done.call()]), player._target.label.call() if player._target and player._target.get("label") is Callable else player._target])
	var s: Node = player._target
	print("STATION shop prompt '%s' clerk %s" % [s.prompt_for(player), s.clerk])
	s.interact(player)
	await _talk(get_tree().get_first_node_in_group("guests_mgr"))
	await wait(3.0)
	print("STATION moss '%s' list %s" % [StoryPhone.stage(), tut.list.map(func(r): return r.key)])


func _trees_film() -> void:
	for t in get_parent().find_children("*", "", true, false).filter(func(x): return x is Forest):
		for d in t.decor:
			if d.x > -32.0 and d.x < 4.0 and d.z > 10.0 and d.z < 45.0:
				print("TREE %.2f %.2f %.2f %s" % [d.x, d.z, d.s, d.kind])


## The real shop in town, by day and with the lamps on.
func _grocery_film() -> void:
	var W: World = get_parent().get_node("World")
	while W.road == null:
		await get_tree().process_frame
	W.keep_town = true
	W._stream(World.TOWN)
	while W.town == null:
		await get_tree().process_frame
	await wait(3.0)
	var c: ShopBasket = get_tree().get_first_node_in_group("shop_basket")
	_every = 0.3
	for h in [13.0, 21.0]:
		NightClock.hold = h
		for v in [[Vector3(0, 0.4, -0.7), Vector3(0, 1.3, -5.0)], [Vector3(-2.7, 0.4, -4.4), Vector3(-0.4, 1.0, -1.0)], [Vector3(2.7, 0.4, -4.4), Vector3(0.6, 1.0, -1.0)], [Vector3(0.0, 0.4, -4.3), Vector3(0.0, 1.1, -0.5)], [Vector3(-2.6, 0.4, -1.3), Vector3(-1.2, 1.0, -4.5)], [Vector3(2.6, 0.4, -1.3), Vector3(1.2, 1.0, -4.5)]]:
			await stand(inn.to_local(c.to_global(v[0])), inn.to_local(c.to_global(v[1])), 1.5)
			_rec = "g%d_" % h
			await wait(0.35)
			_rec = ""
	NightClock.hold = -1.0


func _job(j: String) -> void:
	for k in Wake.JOBS:
		if k == j:
			return
		if not Wake.did(k):
			Wake.inst.do_for_you(k)


## Looking down while you walk each way, on the snow in front of the inn.
func _walk_film() -> void:
	NightClock.hold = 13.0
	_every = 0.048
	player.set_physics_process(true)
	for pitch in [-1.0, -1.3]:
		for way in [["fwd", ["forward"]], ["right", ["right"]], ["left", ["left"]], ["back", ["back"]], ["diag", ["back", "right"]]]:
			player.global_position = inn.to_global(Vector3(-2, 0.3, 19.0 if way[0] == "back" else 14.0))
			player.rotation.y = PI
			player.cam.rotation.x = pitch
			player.body._back = 0.0
			await wait(1.0)
			for a in way[1]:
				Input.action_press(a)
			await wait(0.8)
			_n = 0
			_rec = "w%d_%s_" % [roundi(-pitch * 100), way[0]]
			await wait(1.1)
			_rec = ""
			print("WALK %s lean %.2f turn %.2f dir %s" % [way[0], player.body._back, player.body._yaw, player.body._dir])
			for a in way[1]:
				Input.action_release(a)
	NightClock.hold = -1.0
	_every = 0.032
	player.set_physics_process(false)


## The whole keeper turning their head as far as anything turns it, from the front, the sides and behind.
func _hair_film() -> void:
	NightClock.hold = 13.0
	player.global_position = inn.to_global(Vector3(-2, 0.3, 14))
	player.rotation.y = PI
	player.body.qa_whole = true
	player.set_physics_process(true)
	await wait(1.0)
	player.set_physics_process(false)
	player.hands.set_shown(false)
	var cam := Camera3D.new()
	cam.fov = 26
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	for v in [["front", Vector3(0.3, 1.45, -1.9)], ["side", Vector3(1.9, 1.5, -0.2)], ["behind", Vector3(0.5, 1.6, 1.9)], ["left", Vector3(-1.9, 1.5, -0.2)]]:
		cam.look_at_from_position(player.to_global(v[1]), player.to_global(Vector3(0, 1.32, 0)))
		for turn in [Vector2(0, 0), Vector2(0.75, 0), Vector2(-0.75, 0), Vector2(-0.9, -0.05), Vector2(0, 0.35), Vector2(0, -0.35)]:
			player.body.head.rotation = Vector3(turn.y, turn.x, 0)
			await wait(0.2)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(dir.path_join("hair_%s_%d_%d.png" % [v[0], roundi(turn.x * 100), roundi(turn.y * 100)]))
	for hat in Wardrobe.HATS[Wardrobe.who()]:   # each hat is a model of its own
		player.body.wear = {"hat": hat}
		player.body.redress()
		for v in [["left", Vector3(-1.9, 1.5, -0.2)], ["behind", Vector3(0.5, 1.6, 1.9)]]:
			cam.look_at_from_position(player.to_global(v[1]), player.to_global(Vector3(0, 1.32, 0)))
			await wait(0.3)
			player.body.head.rotation = Vector3(0, -0.75, 0)
			await wait(0.2)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(dir.path_join("hat_%s_%s.png" % [hat if hat != "" else "own", v[0]]))
	player.body.wear = null
	player.body.redress()
	player.body.head.rotation = Vector3.ZERO
	player.body.qa_whole = false
	player.hands.set_shown(true)
	player.cam.make_current()
	cam.queue_free()
	NightClock.hold = -1.0


## Biscuit patted while you look at her, and past her on every side.
func _pat_film() -> void:
	_job("swept")
	await wait(3.0)
	var c := get_tree().get_first_node_in_group("cat") as Cat
	c.set_process(false)
	c.path = []
	c.position = Vector3(0.6, 0.0, 0.4)
	c.pose = "sit"
	c.timer = 90.0
	c.set_process(true)
	for v in [["at", Vector2.ZERO], ["downright", Vector2(-0.45, -0.35)], ["right", Vector2(-0.7, 0.0)], ["left", Vector2(0.6, 0.0)], ["down", Vector2(0.0, -0.5)], ["up", Vector2(0.0, 0.45)]]:
		await stand(Vector3(0.75, 0.05, 1.35), Vector3(0.6, 0.35, 0.4), 0.5)
		player.rotation.y += v[1].x
		player.cam.rotation.x = clampf(player.cam.rotation.x + v[1].y, -1.3, 1.3)
		_n = 0
		_rec = "p_%s_" % v[0]
		c.pet()
		await wait(1.9)
		_rec = ""
	for k in ["wood", "lantern", "togo", "shovel"]:   # with something held already: the other hand does it
		GameState.n.wood = 2 if k == "wood" else 0
		if k == "togo":
			GameState.g.bag = []
			ShopBasket.give_all()
		player.hands.select_slot(k)
		await wait(0.8)
		await stand(Vector3(0.75, 0.05, 1.35), Vector3(0.6, 0.35, 0.4), 0.3)
		print("PET holding ", player.hands.held_key_now())
		_n = 0
		_rec = "p_%s_" % k
		c.pet()
		await wait(1.9)
		_rec = ""


func _log_film() -> void:
	_job("fire")
	await stand(Vector3(0.75, 0.0, -0.75), Vector3(0.6, 0.35, -2.2), 0.5)
	_rec = "log"
	Wake.inst.take_log()
	await idle()
	_rec = ""


## The log, its throw, the broom and the change taken while you look all about you, as you would with a mouse in your hand.
func _about_film() -> void:
	_job("fire")
	await stand(Vector3(0.75, 0.0, -0.75), Vector3(0.9, 0.35, -2.2), 0.5)
	await _about("log", Wake.inst.take_log)
	await stand(Vector3(0.45, 0.0, -0.3), Vector3(0.0, 0.6, -2.6), 0.5)
	await _about("throw", Wake.inst.use_hearth)
	_job("swept")
	await wait(3.0)
	await stand(Vector3(2.0, 0.0, 1.9), Vector3(2.95, 0.7, 2.9), 0.5)
	await _about("broom", Wake.inst.take_broom)
	await _about("back", Wake.inst.put_back)
	_job("envelope")
	await wait(2.0)
	await stand(Vector3(-2.2, 0.0, -1.5), Vector3(-2.24, 1.15, -2.56), 0.5)
	await _about("money", Wake.inst.take_money)


func _about(what: String, go: Callable) -> void:
	var at := Vector2(player.rotation.y, player.cam.rotation.x)
	_n = 0
	_rec = "about_%s_" % what
	go.call()
	var t := 0.0
	var still := 0.0
	while still < 0.5:
		await get_tree().process_frame
		t += get_process_delta_time()
		still = 0.0 if Wake.inst.busy or HandMove.running > 0 else still + get_process_delta_time()
		player.rotation.y = at.x + 0.9 * sin(t * 4.0)
		player.cam.rotation.x = at.y + 0.5 * sin(t * 5.3)
	_rec = ""


## Biscuit patted while you walk on past her, looking up, ahead and down.
func _patwalk_film() -> void:
	_job("swept")
	await wait(3.0)
	var c := get_tree().get_first_node_in_group("cat") as Cat
	for v in [["up", 0.9], ["ahead", 0.0], ["down", -1.1]]:
		c.set_process(false)
		c.path = []
		c.position = Vector3(0.6, 0.0, 0.4)
		c.pose = "sit"
		c.timer = 90.0
		c.set_process(true)
		await stand(Vector3(0.75, 0.05, 1.35), Vector3(0.6, 0.35, 0.4), 0.5)
		var pitch: float = player.cam.rotation.x
		_n = 0
		_rec = "pw_%s_" % v[0]
		c.pet()
		var t := 0.0
		while t < 2.2:
			await get_tree().process_frame
			t += get_process_delta_time()
			player.cam.rotation.x = lerpf(pitch, v[1], smoothstep(0.2, 0.7, t))
			player.global_position = inn.to_global(Vector3(0.75, 0.05, 1.35).lerp(Vector3(0.75, 0.05, -0.9), smoothstep(0.3, 2.0, t)))
		_rec = ""


## To bed with each of these in hand, and the morning after: what you hold as you wake.
func _morning_film() -> void:
	var a := await _night(2)
	GameState.g.hasAxe = true
	GameState.n.sel = "axe"
	GameState.n.handsFree = false
	await stand(Vector3(1.9, 0.05, 0.9), Vector3(3.3, 0.6, 0.3), 1.0)
	_every = 0.24
	_rec = "morning_"
	a[0].end_night(true)
	while not GameState.n.get("morningDone", false):
		await get_tree().process_frame
	await wait(1.0)
	_rec = ""
	a[0].next_night()
	await wait(0.5)
	_rec = "next_"
	await wait(2.0)
	_rec = ""
	print("MORNING held '%s' of %s" % [player.hands.held_key_now(), player.hands.inv_items()])


func _match_film() -> void:
	_job("fire")
	GameState.n.wood = 0
	Wake.inst._log_in = true
	Wake.inst.log_.visible = false
	await stand(Vector3(0.45, 0.0, -0.45), Vector3(0.0, 0.5, -2.6), 0.5)
	_rec = "match"
	Wake.inst.use_hearth()
	await idle()
	_rec = ""


func _broom_film() -> void:
	_job("swept")
	await wait(2.5)
	await stand(Vector3(2.0, 0.0, 1.9), Vector3(2.95, 0.7, 2.9), 0.5)
	_rec = "broom"
	Wake.inst.take_broom()
	await idle()
	await wait(0.5)
	Wake.inst.put_back()
	await idle()
	_rec = ""


func _money_film() -> void:
	_job("envelope")
	await wait(2.5)
	await stand(Vector3(-2.2, 0.0, -1.5), Vector3(-2.24, 1.15, -2.56), 0.5)
	_rec = "money"
	Wake.inst.take_money()
	await idle()
	_rec = ""


func _unpack_film() -> void:
	_job("envelope")
	for v in [["at", Vector2.ZERO], ["down", Vector2(0.0, -0.5)], ["right", Vector2(-0.6, -0.2)], ["left", Vector2(0.5, 0.0)]]:
		GameState.g.shelves = []
		GameState.g.bag = []
		ShopBasket.give_all()
		await stand(Vector3(-2.2, 0.0, -1.5), Vector3(-2.24, 1.15, -2.56), 0.4)
		player.rotation.y += v[1].x
		player.cam.rotation.x += v[1].y
		player.hands.select_slot("togo")
		await wait(0.6)
		_n = 0
		_rec = "u_%s_" % v[0]
		for i in 4:
			ShopBasket.unpack()
			await idle()
		_rec = ""


## A later night's broom by the door.
func _sweep_film() -> void:
	for j in Wake.JOBS:
		Wake.inst.do_for_you(j)
	GameState.g.tutDone = true
	await wait(4.0)
	player.set_physics_process(true)
	await stand(Vector3(2.0, 0.05, 0.8), Vector3(2.0, 0.0, 2.2), 0.3)
	if not GameState.n.get("broom", false):
		Wake.inst.take_broom()
		await idle()
	_rec = "sweep"
	press(true)
	await wait(4.0)
	press(false)
	await wait(0.6)
	_rec = ""


## What the crosshair offers all round the open and the shut door, inside and out.
func _door_film() -> void:
	for j in Wake.JOBS:
		Wake.inst.do_for_you(j)
	await wait(4.0)
	player.set_physics_process(true)
	for open in [true, false]:
		inn.get_node("Fire").set_door(open)
		await wait(1.5)
		for at: Vector3 in [Vector3(2.0, 0.05, 1.4), Vector3(2.7, 0.05, 1.9), Vector3(1.0, 0.05, 1.4), Vector3(2.0, 0.1, 4.4), Vector3(1.0, 0.1, 4.2)]:
			for look: Vector3 in [Vector3(1.55, 1.1, 2.5), Vector3(1.5, 1.6, 2.6), Vector3(2.0, 1.2, 3.1), Vector3(0.7, 1.6, 2.95), Vector3(1.1, 1.6, 2.95)]:
				await stand(at, look, 0.12)
				var t = player._target
				print("DOOR open %s from %s at %s: '%s'" % [open, at, look, t.label.call() if t is Usable else t])
		await stand(Vector3(2.55, 0.05, 1.5), Vector3(1.55, 1.3, 2.6), 0.3)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(dir.path_join("door_%s.jpg" % open))


## The shovelling job on the slip, dug by the player's own keys.
func _snow_film() -> void:
	_job("shoveled")
	player.set_physics_process(true)
	inn.get_node("Fire").set_door(true)
	_every = 0.24
	_rec = "snow"
	await stand(Vector3(2.0, 0.05, 1.6), Vector3(2.0, 1.4, 4.0), 2.5)
	await stand(Vector3(2.6, 0.15, 4.6), ToolSpots.SHOVEL_AT + Vector3.UP, 1.5)
	for u in inn.find_children("*", "Node3D", true, false):
		if u is Usable and u.get_parent() is ToolSpots and u.position == ToolSpots.SHOVEL_AT:
			u.interact(player)
	await wait(1.0)
	press(true)
	var ps: PorchSnow = inn.get_node("PorchSnow")
	for i in 90:
		var a: String = Wake.inst.snow_left()
		if a == "":
			break
		var to := ps.deepest(a)
		await stand(Vector3(to.x, 0.2 if a == "porch" else 0.05, to.z + (0.9 if a == "path" else 0.0)) + (Vector3(0.9 if to.x < 1.0 else -0.9, 0, 0) if a == "porch" else Vector3.ZERO), Vector3(to.x, 0.0, to.z), 0.75)
	press(false)
	print("SNOW porch %.2f path %.2f done %s learned %s" % [ps.clear_area.porch, ps.clear_area.path, Wake.did("shoveled"), GameState.g.learned.get("snow")])
	await wait(3.0)
	_rec = ""
	_every = 0.032


## The last shovelful of the porch and path, by day, at dusk and at night: seen from the path, and as the keeper stands there.
func _clear_film() -> void:
	_job("envelope")
	var ps: PorchSnow = inn.get_node("PorchSnow")
	for v in [["day", 13.0], ["dusk", 17.2], ["night", -1.0]]:
		NightClock.hold = v[1]
		GameState.n.snowClear = false
		GameState.n.snowMs = {}
		await stand(Vector3(2.35, 0.05, 9.3), Vector3(0.6, 1.5, 4.6), 3.0)
		_n = 0
		_every = 0.095
		_rec = "clear_%s_" % v[0]
		ps.shovel_at(Vector3(0.5, 0, 4.3), 0.0)
		ps.shovel_at(Vector3(2.35, 0, 8.0), 0.0)
		await wait(4.5)
		_rec = ""
		print("CLEAR %s slides %d path %.2f" % [v[0], ps.slides, ps.clear_area.path])
	NightClock.hold = -1.0


func _road() -> void:
	var W: World = get_parent().get_node("World")
	while W.road == null:
		await get_tree().process_frame
	W.keep_town = true
	W._stream(World.TOWN)
	while W.town == null:
		await get_tree().process_frame
	await wait(3.0)


## The map off its stand on the platform.
func _map_film() -> void:
	await _road()
	GameState.g.hasMap = false
	var st := get_tree().get_first_node_in_group("station") as Node3D
	var stand_ := st.get_node("MapStand") as Node3D
	player.global_position = stand_.to_global(Vector3(0, 0.05, 1.2))
	player.set_physics_process(false)
	_every = 0.095
	_rec = "map"
	(stand_.get_child(-1) as Usable).interact(player)
	await wait(6.0)
	_rec = ""
	_every = 0.032
	print("MAP open %s k %.2f ui %s" % [get_tree().get_first_node_in_group("tourist_map").open, get_tree().get_first_node_in_group("tourist_map").k, GameState.ui_open])


## The basket off the stack, and the full paper bag off Walt's counter.
func _bag_film() -> void:
	_job("bought")
	await _road()
	var c: ShopBasket = get_tree().get_first_node_in_group("shop_basket")
	var at := func(p: Vector3) -> Vector3: return inn.to_local(c.to_global(p))
	await stand(at.call(Vector3(-1.75, 0.35, -1.15)), at.call(Vector3(-2.1, 0.75, -0.52)), 1.5)
	GameState.g.coins = maxi(int(GameState.g.coins), 60)   # Ada's, if that film was left out
	_rec = "basket"
	c.take_basket()
	await done(c)
	_rec = ""
	for k in ShopBasket.LIST:
		c.taken.append(k)
		c.box.add(k, ShopBasket.over(k))
	await stand(at.call(Vector3(0.5, 0.35, -4.05)), at.call(Vector3(0.55, 1.5, -5.2)), 1.0)
	c.pay()
	await done(c)
	while c.till and c.till.state == "ring":
		await get_tree().process_frame
	await wait(0.5)
	c.pay()
	while c.till and c.till.state != "take":
		await get_tree().process_frame
	_n = 0
	_rec = "bag"
	c.pay()
	await done(c)
	await wait(0.3)
	_rec = ""


## Every body asleep in a chair, close up from the front: arms at rest. Four a night.
func _sleepers_film() -> void:
	var a := await _night(6)
	var gs: Guests = a[1]
	GameState.g.up = {"bench": 1}
	gs.inn.dress.refresh()
	var all: Array = Guests.TRIPO_MALE + Guests.TRIPO_FEMALE
	_every = 99.0
	for k in range(0, 18, 3):
		gs.clear_guests()
		for s in 3:
			var d := gs.generic_guest()
			d.look.tripo = all[(k + s) * 5 % all.size()]
			d.carry = null
			var seat: int = [0, 2, 3][s]
			var g := gs.add_guest(d, seat)
			g.position = gs.seat(seat).p
			g.rotation.y = gs.seat(seat).ry
			g.visible = true
			g.state = "fed"
			g.lap = null
			g.pose_sit(true, gs.seat(seat).h)
			g.needs = {"food": {"t": 1.0, "max": 1.0, "done": true, "failed": false}}
			g.go_to_sleep()
		Engine.time_scale = 3.0
		await wait(9.0)
		Engine.time_scale = 1.0
		for g: Guest in gs.guests:
			var f: Vector3 = g.position + Basis(Vector3.UP, g.rotation.y) * Vector3(0.35, 0, 1.5)
			f.x = clampf(f.x, -3.6, 3.6)
			f.z = clampf(f.z, -2.2, 2.7)
			await stand(Vector3(f.x, 0.05, f.z), g.position + Vector3(0, 0.75, 0), 0.4)
			get_viewport().get_texture().get_image().save_jpg(_dir().path_join("sleep_%02d_%s_%s.jpg" % [k + gs.guests.find(g), g.data.look.tripo, "x" if hash(String(g.data.name)) % 3 == 1 else "lap"]))


## The pantry with little, some and all of it, then wood in the hand and onto the fire.
func _pantry_film() -> void:
	await _night(5)
	_every = 99.0
	for p in [["full", Pantry.FULL.duplicate()], ["some", {"potato": 3, "carrot": 4, "oats": 1, "milk": 2, "onion": 7}], ["none", {}]]:
		GameState.g.pantry = p[1]
		await stand(InnDress.PANTRY_AT + Vector3(0.1, 0.05, 1.35), InnDress.PANTRY_AT + Vector3(0, 0.95, 0), 0.8)
		get_viewport().get_texture().get_image().save_jpg(_dir().path_join("pantry_%s.jpg" % p[0]))
	GameState.g.pantry = Pantry.FULL.duplicate()


func _wood_film() -> void:
	await _night(5)
	GameState.n.wood = 3
	GameState.n.sel = "wood"
	GameState.n.handsFree = false
	await stand(Vector3(0.0, 0.05, -0.9), Vector3(0, 0.45, -2.6), 1.5)
	_every = 0.06
	_rec = "wood"
	await wait(0.4)
	print("WOOD prompt %s" % [player._target.label.call() if player._target else ""])
	player._target.interact(player)
	await wait(2.6)
	print("WOOD left %d, held %s" % [GameState.n.wood, player.hands.held_key])


func _dir() -> String:
	var args := OS.get_cmdline_user_args()
	return args[args.find("--keeper-film-shots") + 1]


## Biscuit's window scene alone, with what stands between the camera and Wren's light.
func _scene_film() -> void:
	await _night(4)
	var sn := StoryNights.inst
	sn._cut()
	for i in 3:
		sn._lit(i)
	GameState.n.fire = 80.0
	_every = 0.4
	_rec = "sc"
	while StoryNights.stage() < StoryNights.Dark.WINDOW:
		await get_tree().process_frame
	if OS.get_environment("SPOTS") != "":   # which spots in the wood the window sees
		while sn._scene < 7.5:
			await get_tree().process_frame
		sn.set_process(false)
		sn._cat().visible = false
		for x in range(-14, 1):
			for z in range(14, 24, 2):
				var l := Label3D.new()
				l.text = "%d,%d" % [x, z]
				l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				l.shaded = false
				l.pixel_size = 0.0004 * z
				l.font_size = 40
				l.modulate = [Color.RED, Color.YELLOW, Color.GREEN, Color.CYAN, Color.MAGENTA, Color.WHITE, Color.ORANGE, Color.PINK][(z - 14) / 2]
				inn.add_child(l)
				l.position = Vector3(x, sn._ground(Vector3(x, 0, z)) + 1.0, z)
		await wait(1.0)
		for c in 3:
			sn._cam.position.x = [-2.47, -2.38, -2.3][c]
			sn._cam.fov = [28.0, 34.0, 40.0][c]
			sn._cam.position.z = [1.9, 1.6, 1.3][c]
			sn._cam.position.y = 1.52
			sn._cam.look_at(sn.to_global(Vector3(-2.62, 1.38, 4.0)))
			await wait(0.6)
			get_viewport().get_texture().get_image().save_png(_dir().path_join("spots%d.png" % c))
		return
	for t in [3.0, 5.5, 8.4]:
		while sn._scene < t and sn._scene >= 0.0:
			await get_tree().process_frame
		var cam := get_viewport().get_camera_3d()
		var to := sn._glow.global_position + Vector3(0, 0.25, 0)
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, to)
		var hits := []
		for k in 6:
			var h := cam.get_world_3d().direct_space_state.intersect_ray(q)
			if h.is_empty():
				break
			hits.append([h.collider.name, inn.to_local(h.position)])
			q.exclude = q.exclude + [h.rid]
		print("SCENE t %.1f cam %s glow %s on screen %s of %s, Wren %s, in the way %s" % [t, inn.to_local(cam.global_position), inn.to_local(to), cam.unproject_position(to), get_viewport().get_visible_rect().size, sn.wren.visible, hits])
	await wait(2.0)


## Night 7 in stills, as you would walk it: the trail from the porch to the shed, Biscuit and the kitten in the hay, both in your coat, and home (lost_cat.gd).
func _lost_film() -> void:
	GameState.g.learned.erase("kitten")
	GameState.g.up["catbed"] = 1
	inn.dress.refresh()
	var a := await _night(7)
	var gs: Guests = a[1]
	var lc := LostCat.inst
	var g: Guest = gs.guests[0]
	g.state = "knocking"
	g.arrive_knocking(0)
	g.visible = true
	await _sit(g)
	var t0 := Time.get_ticks_msec()
	while LostCat.stage() == LostCat.Lost.NO and Time.get_ticks_msec() - t0 < 40000:
		var c := inn.to_local(lc.cat().global_position)
		var p := Vector3(0.2, 0.05, 0.9)
		await stand(p, Vector3(2.0 * p.x - c.x, 1.0, 2.0 * p.z - c.z), 0.2)
	print("LOST stage %d after %.0f s, ground %s" % [LostCat.stage(), (Time.get_ticks_msec() - t0) / 1000.0, [Vector3(0.2, 0, -24.3), Vector3(2.8, 0, -24.3), Vector3(0.2, 0, -22.1), Vector3(2.8, 0, -22.1)].map(func(q): return StoryNights.inst._ground(q))])
	if OS.get_environment("GROUND") != "":   # how the snow lies where the shed is, 0.5 m apart
		for z in range(-52, -39):
			print("LOST z %.1f: %s" % [z / 2.0, range(-4, 12).map(func(x): return "%.2f" % StoryNights.inst._ground(Vector3(x / 2.0, 0, z / 2.0)))])
		return
	await stand(Vector3(0.6, 0.05, 1.0), inn.to_local(g.head.global_position), 4.0)
	await _snap("lost_01_told")
	lc.take_lamp()
	await wait(4.0)
	inn.get_node("Fire").set_door(true)
	var list := get_tree().get_first_node_in_group("tutorial").list as Array
	print("LOST list %s, lantern %s" % [list.map(func(r): return r.key), GameState.n.get("lantern")])
	await wait(4.0)   # the prints go down a few a frame
	for i in LostCat.TRAIL.size() - 1:
		var p: Vector3 = LostCat.TRAIL[i]
		var q: Vector3 = LostCat.TRAIL[i + 1]
		var back := (p - q).normalized() * 1.2
		var y: float = StoryNights.inst._ground(p + back)
		await stand(Vector3(p.x + back.x, y + 0.08, p.z + back.z), p.lerp(q, 0.45) + Vector3(0, StoryNights.inst._ground(p.lerp(q, 0.45)), 0), 1.2)
		await _snap("lost_02_trail%d" % i)
	var sh: Node3D = lc._shed
	for v in [["far", Vector3(1.2, 0.0, 9.0), Vector3(0, 1.2, 0)], ["front", Vector3(-0.4, 0.0, 4.2), Vector3(0, 1.1, 0)], ["side", Vector3(4.6, 0.0, 2.6), Vector3(0, 1.1, 0)], ["behind", Vector3(-3.6, 0.0, -3.4), Vector3(0, 1.1, 0)], ["left", Vector3(-4.4, 0.0, 1.6), Vector3(0, 1.0, 0)]]:
		var w := inn.to_local(sh.to_global(v[1]))
		await stand(Vector3(w.x, StoryNights.inst._ground(w) + 0.05, w.z), inn.to_local(sh.to_global(v[2])), 1.2)
		await _snap("lost_03_shed_" + v[0])
	var step := inn.to_local(sh.to_global(Vector3(-0.2, 0.1, 2.2)))
	await stand(step, inn.to_local(sh.to_global(Vector3(-0.14, 1.0, 1.2))), 1.0)
	print("LOST door prompt '%s'" % [player._target.label.call() if player._target else ""])
	lc.open_door()
	await wait(2.5)
	await _snap("lost_04_open")
	for v in [["in", Vector3(-0.1, 0.12, 0.75), Vector3(-0.55, 0.45, -0.45)], ["near", Vector3(-0.05, 0.12, 0.35), Vector3(-0.60, 0.40, -0.45)], ["junk", Vector3(-0.2, 0.12, 0.7), Vector3(1.0, 0.5, -0.5)]]:
		await stand(inn.to_local(sh.to_global(v[1])), inn.to_local(sh.to_global(v[2])), 2.0)
		await _snap("lost_05_" + v[0])
	await stand(inn.to_local(sh.to_global(Vector3(-0.05, 0.12, 0.35))), inn.to_local(sh.to_global(LostCat.NEST + Vector3(0, 0.15, 0))), 0.6)
	print("LOST nest prompt '%s'" % [player._target.label.call() if player._target else ""])
	lc.tuck()
	await wait(0.5)
	await _snap("lost_06_lifting")
	await wait(2.0)
	for v in [["level", 0.0], ["down", -0.45], ["look", -0.95]]:
		player.cam.rotation.x = v[1]
		await wait(1.0)
		await _snap("lost_07_coat_" + v[0])
	for i in [9, 7, 5, 3]:
		var p: Vector3 = LostCat.TRAIL[i]
		var q: Vector3 = LostCat.TRAIL[i - 1]
		await stand(Vector3(p.x, StoryNights.inst._ground(p) + 0.08, p.z), Vector3(q.x, 1.0, q.z), 1.5)
		await _snap("lost_08_home%d" % i)
	var bed: Vector3 = lc._bed().p
	await stand(Vector3(1.3, 0.05, -1.2), bed + Vector3(0, 0.15, 0), 1.0)
	print("LOST bed prompt '%s'" % [player._target.label.call() if player._target else ""])
	lc.set_down()
	await wait(2.5)
	await stand(Vector3(1.7, 0.05, -1.5), bed + Vector3(-0.2, 0.15, 0.2), 1.0)
	await _snap("lost_09_home")
	await wait(6.0)
	await _snap("lost_10_washed")
	print("LOST stage %d, kittens %s, clock held %s, lantern %s" % [LostCat.stage(), GameState.g.kittens, GameState.n.clockHeld, GameState.n.lantern])


## Into the coat and out of it, over and over, with the lantern lit: once a crash in the renderer (LostCat._layer).
func _tuck_film() -> void:
	GameState.g.learned.erase("kitten")
	await _night(7)
	var lc := LostCat.inst
	GameState.n["lost"] = LostCat.Lost.OUT
	GameState.n["lantern"] = true
	lc._curl_up()
	lc.open_door(true)
	await stand(inn.to_local(lc._shed.to_global(Vector3(-0.05, 0.12, 0.35))), inn.to_local(lc._shed.to_global(LostCat.NEST)), 1.0)
	await _snap("nest")
	for i in 15:
		lc.tuck()
		await wait(1.6)
		lc.set_down()
		await wait(1.6)
		print("TUCK %d, stage %d" % [i, LostCat.stage()])
		GameState.n["lost"] = LostCat.Lost.OUT
		lc._curl_up()
		await wait(0.3)


func _snap(nm: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir().path_join(nm + ".png"))
	print("saved ", nm)


## Into the car and out again from the driver's side, as a player would (E), then the same by night. `--from x,z` (car space) stands you somewhere else; `--open`: with the window left down.
func _car_film() -> void:
	var args := OS.get_cmdline_user_args()
	for j in Wake.JOBS:
		Wake.inst.do_for_you(j)
	var car := get_tree().get_first_node_in_group("player_car") as VehicleBody3D
	var from := Vector2(-1.7, 0.5)
	if "--from" in args:
		var s := args[args.find("--from") + 1].split(",")
		from = Vector2(float(s[0]), float(s[1]))
	for hour: float in ([float(args[args.find("--at") + 1])] if "--at" in args else [13.0, 22.0]):
		NightClock.hold = hour
		var at := inn.to_local(car.to_global(Vector3(from.x, 0.15, from.y)))
		await stand(at, inn.to_local(car.to_global(Vector3(-0.9, 1.3, 0.2))), 1.0)
		if "--open" in args:
			car.window.want = true
			car.window.down = 1.0
			await wait(0.2)
		_n = 0
		_rec = "" if "--window" in args else "car_%d_in_" % hour
		car.interact(player)
		await wait(0.1)
		await _lengths(func(): return car.climb._outer + car.cockpit.arms, func(): return car.climb.t - car.climb._shift, func(): return not car._blend)
		await wait(0.8)
		_rec = ""
		await wait(2.0)
		if "--window" in args:   # wound down, a look along the car both ways, and up again
			_n = 0
			_rec = "win_%d_" % hour
			car.window.toggle()
			await wait(4.2)
			for yaw: float in [2.5, 0.7, 0.0]:
				var t := 0.0
				var was: float = car._look.x
				while t < 0.8:
					await get_tree().process_frame
					t += get_process_delta_time()
					car._look = Vector2(lerpf(was, yaw, smoothstep(0.0, 0.8, t)), 0.04)
					car._look_idle = 0.0
				await wait(0.3)
			car.window.toggle()
			await wait(3.6)
			_rec = ""
			return
		_n = 0
		_rec = "car_%d_out_" % hour
		car.get_out()
		await _lengths(func(): return car.climb._outer + car.cockpit.arms, func(): return car.climb.t - car.climb._shift, func(): return not car._blend)
		await wait(0.5)
		_rec = ""
		await wait(1.0)


## Turning in for the night, up to the yard. `--with-cat`: Biscuit is asleep on the bed.
func _bed_film() -> void:
	var a := await _night(2)
	await stand(Vector3(1.9, 0.05, 0.9), Vector3(3.3, 0.6, 0.3), 1.0)
	if "--with-cat" in OS.get_cmdline_user_args():
		var c := get_tree().get_first_node_in_group("cat") as Cat
		var s: Dictionary = c.spots().bed
		c.place_cat()
		c.spot = "bed"
		c.position = s.p
		c.face = s.face
		c.rotation.y = c.face
		await wait(0.5)
	_rec = "bed_"
	a[0].end_night(true)
	await wait(0.2)
	await _lengths(func(): return a[0].bed._arms if a[0].bed else [], func(): return a[0].bed.t - a[0].bed._shift if a[0].bed else -1.0, func(): return not a[0].cine or a[0].cine.cut >= 1)
	await wait(0.8)
	_rec = ""


## How long each arm is drawn, ten times a second, until `over`.
func _lengths(arms: Callable, clock: Callable, over: Callable) -> void:
	var said := -1.0
	while not over.call():
		if absf(clock.call() - said) > 0.1:
			said = clock.call()
			print("ARMS %s %.2f: %s" % [_rec, said, arms.call().filter(func(a): return a and a.is_visible_in_tree() and a.has_node(^"Joints")).map(func(a): return "%s long %.2f, seen %.2f, drawn out %.2f" % [a.name, FpArm.long(a), FpArm.seen(a), (a.get_node(^"Joints") as FpArm).get_bone_pose_scale(4).z])])
		await get_tree().process_frame


## A piece of firewood thrown on the hearth.
func _toss_film() -> void:
	await _night(5)
	GameState.n.wood = 2
	GameState.n.sel = "wood"
	GameState.n.handsFree = false
	await stand(Vector3(0.45, 0.0, -0.3), Vector3(0.0, 0.6, -2.6), 1.2)
	_rec = "toss"
	var fire := get_tree().get_first_node_in_group("fire") as Node3D
	LogToss.throw(player.hands, func(): return fire.global_transform * Transform3D(Basis(Vector3.UP, 0.2), WakeState.FIREBOX), fire.feed)
	await idle()
	_rec = ""


## On the swinging bench in the yard, looking ahead and then down at your own legs.
func _bench_film() -> void:
	await _night(5)
	NightClock.hold = 13.0
	GameState.n.handsFree = true
	var props := inn.find_children("*", "OutsideProps", true, false)[0] as OutsideProps
	player.global_position = props.to_global(Vector3(-2.35, 0.1, 8.6))
	props._sit(player, OutsideProps.SEATS[0])
	await wait(1.0)
	for v in [["level", 0.0], ["low", -0.6], ["down", -1.0], ["feet", -1.3]]:
		player.cam.rotation.x = v[1]
		_n = 0
		_rec = "bench_%s_" % v[0]
		await wait(1.5)
	_rec = ""


const SNACKS := [["chef", "choc", 0, -0.55], ["girl", "sugar", 1, 0.5], ["santa", "snick", 2, 0.45], ["granddaughter", "ginger", 3, -0.5],
	["countrygirl", "cocoa", 1, 0.5], ["santa", "cocoa", 0, -0.55], ["theo", "coffee", 2, 0.2], ["chef", "cider", 3, 0.9]]

## A cookie of every kind and the drinks, close up, by several bodies in several seats (guest_snack.gd). `--snacks 0,3`: only those; `--near`: the hand up close.
func _snack_film() -> void:
	_every = 0.032
	var args := OS.get_cmdline_user_args()
	var a := await _night(7)
	var gs: Guests = a[1]
	gs.clear_guests()
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false):
		l.visible = false
	var cam := Camera3D.new()
	cam.fov = 44
	inn.add_child(cam)
	var pick: Array = Array(args[args.find("--snacks") + 1].split(",")) if "--snacks" in args else []
	for i in SNACKS.size():
		if not pick.is_empty() and not str(i) in pick:
			continue
		var s: Array = SNACKS[i]
		var d := gs.generic_guest()
		d.look = {"tripo": s[0]}
		d.carry = null
		d["trait"] = ""
		var g := gs.add_guest(d, s[2])
		g.needs = {"food": {"t": 999.0, "max": 999.0, "done": false, "failed": false}}
		g.visible = true
		var seat: Dictionary = gs.seat(s[2])
		g.position = Vector3(seat.p.x, 0.02, seat.p.z)
		g.rotation.y = seat.ry
		g.state = "sitting"
		g.pose_sit(true, seat.h)
		await wait(1.5)
		var face: Vector3 = inn.to_local((g.head as Node3D).to_global(g.mouth_off))
		var b := Basis(Vector3.UP, g.rotation.y)
		cam.position = face + b * Vector3(s[3], 0.02, 0.95)
		cam.look_at(inn.to_global(face + Vector3(0, -0.20, 0)))
		cam.make_current()
		await wait(0.3)
		_n = 0
		_rec = "k%d" % i
		if s[1] in ["coffee", "cider"]:
			g._serve({"k": "mug", "item": s[1]})
		elif s[1] == "cocoa":
			g._serve({"k": "mug", "item": "Item_mug", "mallows": 3})
		else:
			g._serve({"k": "cookie", "item": "Item_cookie_" + s[1]})
		var was := ""
		while g.having != null:
			if g.having.step_ != was:
				was = g.having.step_
				print("SNACK %d %s frame %d %s" % [i, s[0], _n, was])
			if "--near" in args:   # the hand from the side of its palm
				var at: Vector3 = inn.to_local((g.elbows[1] as Node3D).to_global(g.hand_offs[1]))
				cam.position = at + b * Vector3(-0.34 * g.hand_side, 0.24, 0.30)
				cam.look_at(inn.to_global(at + Vector3(0, 0.04, 0)))
			await get_tree().process_frame
		await wait(1.0)
		_rec = ""
		gs.clear_guests()
	player.cam.make_current()
	cam.queue_free()


## Night 7's scene, Biscuit running away: `away`. `SHOT=<n>` begins at that picture.
func _away_film() -> void:
	GameState.g.learned.erase("kitten")
	var gs: Guests = (await _night(7))[1]
	for g in gs.guests:
		g.state = "knocking"
		g.arrive_knocking(0)
		g.visible = true
		await _sit(g)
		g.state = "fed"
		for k in g.needs:
			g.needs[k].done = true
	await stand(Vector3(0.6, 0.05, 1.6), Vector3(0, 0.3, -1.2), 0.5)
	var lc := LostCat.inst
	lc._wait = 3.0
	lc._before(0.01)
	_every = 0.1
	_rec = "away"
	while is_instance_valid(lc._away):
		await get_tree().process_frame
	await wait(5.0)
	print("AWAY stage %d, %s" % [LostCat.stage(), gs.guests.map(func(g): return g.state)])


## Ada's lantern taken off the floor, both cats picked up in the shed and set down by the fire, seen through your eyes: `both`. `BED=1`: her basket is bought.
func _both_film() -> void:
	GameState.g.learned.erase("kitten")
	if OS.get_environment("BED") != "":
		GameState.g.up["catbed"] = 1
		inn.dress.refresh()
	await _night(7)
	var lc := LostCat.inst
	GameState.n["lost"] = LostCat.Lost.OUT
	lc._curl_up()
	_every = 0.06
	await stand(Vector3(1.0, 0.05, 1.5), StoryNights.LAMP_AT + Vector3(0, 0.2, 0), 1.0)
	_rec = "lamp"
	lc.take_lamp()
	await wait(6.0)
	_rec = ""
	lc.open_door(true)
	await stand(inn.to_local(lc._shed.to_global(Vector3(-0.05, 0.12, 0.45))), inn.to_local(lc._shed.to_global(LostCat.NEST + Vector3(0.05, 0.1, 0.1))), 2.0)
	_rec = "up"
	lc.tuck()
	await wait(2.5)
	for v in [["level", -0.12], ["down", -0.5], ["look", -0.95]]:
		_rec = v[0]
		await create_tween().tween_property(player.cam, "rotation:x", v[1], 0.5).finished
		await wait(0.3)
	_rec = ""
	var bed: Vector3 = lc._bed().p
	await stand(bed + Vector3(-0.35, 0.05, 1.15) if OS.get_environment("BED") != "" else bed + Vector3(0.5, 0.05, 1.1), bed + Vector3(0, 0.1, 0.1), 1.5)
	_rec = "set"
	lc.set_down()
	await wait(4.0)
	print("BOTH stage %d, kittens %s" % [LostCat.stage(), GameState.g.kittens])


## Biscuit picked up off the floor and set down again, any evening: `cat`.
func _cat_film() -> void:
	await _night(6)
	var c: Cat = inn.get_node("Cat")
	c.position = Vector3(0.3, 0, 0.3)
	c.pose = "sit"
	c.timer = 30.0
	c.path = []
	await stand(Vector3(0.7, 0.05, 1.3), Vector3(0.3, 0.2, 0.3), 0.6)
	_every = 0.06
	_rec = "cup"
	c.pick_up()
	await wait(2.0)
	_rec = "cdown"
	c.put_down()
	await wait(2.0)


## The morning after night 7: the back fence mended, four nails: `fence`.
func _fence_film() -> void:
	await _night(8)
	GameState.n.open = false
	GameState.n.day = 13.0
	GameState.g["fenceMended"] = false
	var f := FenceMend.inst
	await stand(Vector3(4.0, StoryNights.inst._ground(Vector3(4.0, 0, -11.2)) + 0.05, -11.2), f.use.position, 1.5)
	print("FENCE prompt '%s', list %s" % [f.use.label.call(), (get_tree().get_first_node_in_group("tutorial").list as Array).map(func(r): return r.key)])
	_every = 0.033
	_rec = "fence"
	await wait(0.6)
	f.begin()
	var n := 0
	while f.busy:
		await get_tree().process_frame
		if f._cam and f._blow.is_empty() and f.lift() > (0.97 if n % 5 != 3 else 0.7):
			f.strike()
			if not f._blow.is_empty():
				n += 1
	await wait(1.5)
	print("FENCE %s in %d blows, %s" % [f.log_, n, LostTrail.fence()])


## Night 10: Biscuit finds the bookcase: `case`.
func _case_film() -> void:
	var gs: Guests = (await _night(10))[1]
	for g in gs.guests:
		g.state = "knocking"
		g.arrive_knocking(0)
		g.visible = true
		await _sit(g)
		g.state = "fed"
		for k in g.needs:
			g.needs[k].done = true
	await stand(Vector3(-0.5, 0.05, 1.7), Vector3(-0.6, 1.4, 2.6), 0.5)
	var lc := LostCat.inst
	print("CASE before '%s'" % Cellar.inst._book_label())
	lc._wait = 3.0
	_every = 0.1
	while not is_instance_valid(lc._away):
		await get_tree().process_frame
	_rec = "case"
	while is_instance_valid(lc._away):
		await get_tree().process_frame
	await wait(2.5)
	print("CASE after '%s', cat %s at %s" % [Cellar.inst._book_label(), lc.cat().can_process(), lc.cat().position])


func _press(action: String) -> void:
	for down in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		Input.parse_input_event(e)
		await wait(0.05)


func _tap_key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		await wait(0.05)


## Ada's lantern off the floor as you play it: E, up it comes, a walk, put away and taken out again. Night 7, or `NIGHT=4`: `lamp`.
func _lamp_film() -> void:
	GameState.g.learned.erase("kitten")
	var k := int(OS.get_environment("NIGHT")) if OS.get_environment("NIGHT") != "" else 7
	await _night(k)
	if k == 4:
		GameState.n.dark = StoryNights.Dark.LOST
	else:
		GameState.n["lost"] = LostCat.Lost.OUT
		LostCat.inst._curl_up()
	await wait(1.0)
	await stand(Vector3(1.55, 0.05, 1.75), StoryNights.LAMP_AT + Vector3(0, 0.15, 0), 1.0)
	print("LAMP prompt '%s'" % [player._target.label.call() if player._target else ""])
	_every = 0.033
	_rec = "take"
	await _press("interact")
	while not GameState.n.get("lantern", false):
		await get_tree().process_frame
	await wait(1.2)
	_rec = "walk"
	var tw := create_tween()
	tw.tween_property(player.cam, "rotation:x", -0.15, 0.8)
	tw.parallel().tween_property(player, "rotation:y", player.rotation.y + 1.9, 1.0)
	await wait(1.0)
	Input.action_press("forward")
	await wait(1.2)
	Input.action_release("forward")
	_rec = "switch"
	await _tap_key(KEY_Q)
	await wait(1.0)
	await _tap_key(KEY_Q)
	await wait(0.6)
	if GameState.n.get("sel") != "lantern" or GameState.n.get("handsFree", false):
		await _tap_key(KEY_Q)
	await wait(1.0)
	_rec = "down"
	create_tween().tween_property(player.cam, "rotation:x", -0.8, 0.6)
	await wait(1.2)
	print("LAMP sel %s, held %s" % [GameState.n.get("sel"), player.hands.held_key])
