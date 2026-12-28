extends "res://tools/wake_shots.gd"
## Dev helper: the keeper's own body and hands, filmed: `godot --path godot --fixed-fps 60 --audio-driver Dummy -- --inn --keeper-film-shots <existing dir>
## [--of walk,hair,pat,log,match,broom,envelope,unpack,sweep,door,map,snow,bag] [--grandson]`. Every picture is <film>NNN.jpg, thirty a second (walk: twenty).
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


func _log_film() -> void:
	_job("fire")
	await stand(Vector3(0.75, 0.0, -0.75), Vector3(0.6, 0.35, -2.2), 0.5)
	_rec = "log"
	Wake.inst.take_log()
	await idle()
	_rec = ""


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


func _envelope_film() -> void:
	_job("envelope")
	await wait(2.5)
	await stand(Vector3(-2.5, 0.0, -1.75), Vector3(-3.7, 1.15, -2.15), 0.5)
	_rec = "env"
	Wake.inst.open_envelope()
	await idle()
	_rec = ""


func _unpack_film() -> void:
	_job("envelope")
	for v in [["at", Vector2.ZERO], ["down", Vector2(0.0, -0.5)], ["right", Vector2(-0.6, -0.2)], ["left", Vector2(0.5, 0.0)]]:
		GameState.g.shelves = []
		GameState.g.bag = []
		ShopBasket.give_all()
		await stand(Vector3(-2.7, 0.0, -1.75), Vector3(-3.7, 1.15, -2.15), 0.4)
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


## A later night's broom over wet boot marks by the door.
func _sweep_film() -> void:
	for j in Wake.JOBS:
		Wake.inst.do_for_you(j)
	GameState.g.tutDone = true
	await wait(4.0)
	var wet: WetPrints = NpcPrints._inst.wet
	for i in 24:
		wet.mark("boot", 1.75 + 0.3 * (i % 3), 1.5 + 0.12 * i / 2.0, 0.2)
	player.set_physics_process(true)
	await stand(Vector3(2.0, 0.05, 0.8), Vector3(2.0, 0.0, 2.2), 0.3)
	if not GameState.n.get("broom", false):
		Wake.inst.take_broom()
		await idle()
	print("SWEEP marks before ", wet._decals.filter(func(d): return d.visible).size())
	_rec = "sweep"
	press(true)
	await wait(4.0)
	press(false)
	await wait(0.6)
	_rec = ""
	print("SWEEP marks after ", wet._decals.filter(func(d): return d.visible).size())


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
	GameState.g.coins = maxi(int(GameState.g.coins), 60)   # the envelope's, if that film was left out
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
