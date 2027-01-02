extends Node
## Dev helper: the first night's jobs in the inn, done one after another and filmed ten pictures a second.
## `godot --path godot -- --inn --wake-shots <out dir>`; then `town` for the grocery, `town late` for home again to the first guest. With `keys` (or `keys town`)
## nothing is called by name: it looks at each thing and presses E or the left button, and prints `KEYS ok / FAIL` for each.
## `pet` films Biscuit petted instead. `paws` saves her prints in the dust. `hearth` stops after the fire and the car keys. `sweep` films the whole of the sweeping, walked and looked at like a player would. `money` films only Ada's money being taken. `unpack` films only the bag at the pantry; `big` keeps the pictures full size, to look for clipping.

var dir := ""
var _n := 0
var _rec := ""
var _a := 0.0
var _every := 0.095
var player: CharacterBody3D
var inn: Node3D


func _process(dt: float) -> void:
	_a += dt
	if _rec != "" and _a > _every:
		_a = 0.0
		var name_ := "%s%03d.jpg" % [_rec, _n]
		_n += 1
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		if "big" not in OS.get_cmdline_user_args():
			im.resize(960, 540, Image.INTERPOLATE_BILINEAR)
		im.save_jpg(dir.path_join(name_))


func stand(at: Vector3, look: Vector3, secs := 0.4) -> void:
	player.global_position = inn.to_global(at)
	var d := inn.to_global(look) - (player.global_position + Vector3.UP * 1.62)
	player.rotation.y = atan2(-d.x, -d.z)
	player.cam.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	await wait(secs)


func wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout


func idle() -> void:
	await get_tree().process_frame
	while Wake.inst.busy or HandMove.running > 0:
		await get_tree().process_frame
	await wait(0.3)


func press(down: bool) -> void:
	player.e_tool = down
	if down:
		Input.action_press("interact")
	else:
		Input.action_release("interact")


## Biscuit patted as she stands, sits, loafs and sleeps, twice in a row the last time.
func _pet() -> void:
	var c := get_tree().get_first_node_in_group("cat") as Cat
	Wake.inst.do_for_you("fire")
	await wait(3.0)
	for pose in ["stand", "sit", "loaf", "sleep"]:
		c.set_process(false)
		c.path = []
		c.position = Vector3(0.6, 0.0, 0.4)
		await stand(Vector3(0.75, 0.05, 1.5), Vector3(0.6, 0.35, 0.4))
		c.face = 0.6
		c.rotation.y = 0.6
		c.pose = pose
		c.timer = 30.0
		c.set_process(true)
		await wait(1.0)
		_rec = "p_" + pose
		c.pet()
		await wait(1.0)
		if pose == "sleep":
			c.pet()
			await wait(1.4)
		await wait(1.2)
		_rec = ""
	var car := get_tree().get_first_node_in_group("player_car")   # and on the seat beside you
	GameState.g.carCat = true
	NightClock.hold = 13.0
	GameState.g.wake.keys = true
	GameState.g.wake.engine = true
	player.set_physics_process(true)
	car.interact(player)
	await wait(2.0)
	_rec = "p_car"
	car.cat.pet()
	for i in 180:   # looking at her, as the mouse would
		car._look = Vector2(-1.3, 0.6)
		await get_tree().process_frame
	_rec = ""


func _ready() -> void:
	inn = get_parent().get_node("Inn")
	player = get_parent().get_node("Player")
	await wait(3.0)
	if "pet" in OS.get_cmdline_user_args():
		await _pet()
		get_tree().quit()
		return
	if "keys" in OS.get_cmdline_user_args():
		await _keys()
		return
	if "town" in OS.get_cmdline_user_args():
		await _town()
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_physics_process(false)
	var w: Wake = Wake.inst
	if "money" in OS.get_cmdline_user_args():   # with the broom in hand: it goes down out of the way
		w.do_for_you("fire")
		await wait(3.0)
		w.take_broom()
		await idle()
		await stand(Vector3(-2.21, 0.0, -1.45), Vector3(-2.21, 1.15, -2.5), 0.5)
		_rec = "e"
		w.take_money()
		await idle()
		await wait(0.8)
		get_tree().quit()
		return
	if "unpack" in OS.get_cmdline_user_args():
		await stand(Vector3(-2.21, 0.0, -1.45), Vector3(-2.21, 1.15, -2.5), 0.5)
		await _unpack()
		return
	if "paws" in OS.get_cmdline_user_args():
		var who := Node3D.new()
		w.dust.add_child(who)
		w.dust._feet.erase(true)
		for i in 160:
			var t := i / 159.0
			who.position = Vector3(-1.9 + 3.6 * t, 0.0, 0.9 + 0.45 * sin(t * 5.0))
			w.dust._step(who, 0.13, 0.035, 0.0, true)
		player.hands.set_shown(false)
		for v in [["eye", Vector3(0.0, 0.0, 2.3), Vector3(0.0, 0.0, 0.9)], ["near", Vector3(0.3, -0.85, 1.55), Vector3(0.0, 0.0, 1.0)]]:
			await stand(v[1], v[2], 1.0)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(dir.path_join("paws_%s.png" % v[0]))
		get_tree().quit()
		return
	if "sweep" in OS.get_cmdline_user_args():
		await _sweep_film()
		return
	_rec = "a"
	await stand(Vector3(2.0, 0.0, 4.4), Vector3(1.8, 1.0, 0.0), 0.3)
	inn.get_node("Fire").set_door(true)
	await wait(3.6)
	get_tree().get_first_node_in_group("cat").pet()
	inn.get_node("Fire").set_door(false)
	_rec = "b"
	await stand(Vector3(0.75, 0.0, -0.75), Vector3(0.6, 0.35, -2.2), 0.5)
	w.take_log()
	await idle()
	await wait(0.5)
	await stand(Vector3(0.45, 0.0, -0.45), Vector3(0.0, 0.5, -2.6), 0.5)
	w.use_hearth()
	await idle()
	w.use_hearth()
	await idle()
	await wait(1.2)
	_rec = "k"
	await stand(Vector3(2.4, 0.0, 1.75), Wake.HOOK_AT, 1.0)
	w.take_keys()
	await idle()
	if "hearth" in OS.get_cmdline_user_args():
		get_tree().quit()
		return
	_rec = "c"
	await stand(Vector3(0.2, 0.0, 2.2), Vector3(0.0, 0.7, -2.4), 1.5)
	_rec = "d"
	await stand(Vector3(2.0, 0.0, 1.9), Vector3(2.95, 0.7, 2.9), 0.5)
	w.take_broom()
	await idle()
	press(true)
	for q in FloorDust.DRIFTS:
		for s in [[0.25, 1.0], [-0.25, 0.75]]:
			if not Wake.did("swept"):
				await stand(Vector3(q[0] + s[0], 0.0, minf(q[1] + s[1], 2.6)), Vector3(q[0] + s[0], 0.0, q[1]), 0.9)
	print("WAKE: dirt left %.2f, swept %s" % [w.dirt_left(), Wake.did("swept")])
	if not Wake.did("swept"):
		w._clean_up()
	press(false)
	await idle()
	_rec = "e"
	await stand(Vector3(-2.21, 0.0, -1.45), Vector3(-2.21, 1.15, -2.5), 0.5)
	w.take_money()
	await idle()
	await _unpack()


func _sweep_film() -> void:
	var w: Wake = Wake.inst
	w.do_for_you("hello")
	w.do_for_you("fire")
	await wait(1.5)
	_rec = "s"
	await stand(Vector3(2.0, 0.0, 1.9), Vector3(2.95, 0.7, 2.9), 0.3)
	w.take_broom()
	await idle()
	for q in [[Vector3(2.75, 0.0, -1.75), 0], [Vector3(-2.7, 0.0, 1.6), 1], [Vector3(-2.4, 0.0, -1.7), 5]]:   # a look at a cobweb, then a swipe
		await stand(q[0], w.webs.webs[q[1]].mid, 0.8)
		if q[1] != 5:
			press(true)
			await wait(1.5)
			press(false)
			await wait(0.4)
		print("WAKE: webs left %d, frame %d" % [w.webs.left(), _n])
	# up to a wall, held and swept; then let go of at three moments of a stroke
	await stand(Vector3(-0.6, 0.0, 2.5), Vector3(-0.6, 0.9, 3.4), 0.8)
	print("WAKE: at the wall, held, frame %d, short %s" % [_n, w._short])
	press(true)
	await wait(1.6)
	print("WAKE: at the wall, swept, frame %d, short %s" % [_n, w._short])
	press(false)
	await wait(0.8)
	await stand(Vector3(0.6, 0.0, 2.2), Vector3(0.5, 0.0, 0.9), 0.5)
	_every = 0.03
	for secs in [0.75, 1.0, 1.2]:
		print("WAKE: let go after %.2f s, frame %d" % [secs, _n])
		press(true)
		await wait(secs)
		press(false)
		await wait(1.0)
	_every = 0.095
	press(true)
	var t0 := Time.get_ticks_msec()
	var at := Vector3(0.7, 0.0, 1.1)
	var look := Vector3(1.4, 0.0, 1.7)
	var last := 0
	while not Wake.did("swept") and Time.get_ticks_msec() - t0 < 60000:
		var dt := get_process_delta_time()
		var to = w.dusty()
		if to != null:
			look = look.move_toward(Vector3(to.x, 0.0, to.z), dt * 1.1)
			var back := at - look
			back.y = 0.0
			var want := look + back.normalized() * 1.15
			want = Vector3(clampf(want.x, -3.4, 3.4), 0.0, clampf(want.z, -1.9, 2.6))
			at = at.move_toward(want, dt * 1.6)
			player.global_position = inn.to_global(at)
			var d := look - at + Vector3.DOWN * 1.62
			player.rotation.y = atan2(-d.x, -d.z)
			player.cam.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
		if w.dust and w.dust.done() != last:
			last = w.dust.done()
			print("WAKE: drift %d done after %.1f s, frame %d" % [last, (Time.get_ticks_msec() - t0) / 1000.0, _n])
		await get_tree().process_frame
	print("WAKE: swept %s after %.1f s, frame %d, %d fps" % [Wake.did("swept"), (Time.get_ticks_msec() - t0) / 1000.0, _n, Engine.get_frames_per_second()])
	press(false)
	var up := create_tween()   # look up at the door, where it all goes
	up.tween_property(player.cam, "rotation:x", -0.35, 0.6)
	var d := FloorDust.DOOR - at
	up.parallel().tween_property(player, "rotation:y", player.rotation.y + angle_difference(player.rotation.y, atan2(-d.x, -d.z)), 0.6)
	await wait(5.0)
	print("WAKE: broom %s, dust %s" % [GameState.n.get("broom", false), w.dust])
	get_tree().quit()


func _unpack() -> void:
	ShopBasket.give_all()
	player.hands.select_slot("togo")
	_rec = "f"
	await wait(0.7)
	for i in 4:
		ShopBasket.unpack()
		await idle()
	await wait(0.3)
	_rec = ""
	print("WAKE: %s pantry %s coins %d shelves %s togo %s frames %d" % [GameState.g.wake, GameState.g.pantry, GameState.g.coins, GameState.g.shelves, GameState.g.togo, _n])
	get_tree().quit()


## The other half, from the money on: the grocery in the real town with the real Walt, home, the pot, the sign, the first guest.
func _town() -> void:
	var W: World = get_parent().get_node("World")
	while W.road == null:
		await get_tree().process_frame
	W.keep_town = true
	W._stream(World.TOWN)
	while W.town == null:
		await get_tree().process_frame
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_physics_process(false)
	for j in ["hello", "fire", "swept", "shoveled", "envelope", "keys", "engine"]:
		Wake.inst.do_for_you(j)
	GameState.g.tutStep = 1
	await wait(3.0)
	var c: ShopBasket = get_tree().get_first_node_in_group("shop_basket")
	var at := func(p: Vector3) -> Vector3: return inn.to_local(c.to_global(p))
	if "late" not in OS.get_cmdline_user_args():
		await _shop(c, at)
		print("WAKE: %s step %d pantry %s coins %d togo %s frames %d; list %s" % [GameState.g.wake, GameState.g.tutStep, GameState.g.pantry, GameState.g.coins, GameState.g.togo, _n, get_parent().get_node("Tutorial").view])
		get_tree().quit()
		return
	Wake.inst.do_for_you("bought")
	await _home()


func _shop(c: ShopBasket, at: Callable) -> void:
	_rec = "a"
	await stand(at.call(Vector3(-1.75, 0.35, -1.15)), at.call(Vector3(-2.1, 0.75, -0.52)), 1.5)
	c.take_basket()
	await done(c)
	for k in ShopBasket.LIST:
		await stand(at.call({"potatoes": Vector3(-2.7, 0.35, -1.45), "carrots": Vector3(2.6, 0.35, -1.45), "flour": Vector3(-0.35, 0.35, -2.5), "oats": Vector3(-0.35, 0.35, -3.2)}[k]), at.call(ShopBasket.GOODS[k].at))
		c.take(k)
		await done(c)
	_rec = "b"
	await stand(at.call(Vector3(0.5, 0.35, -4.05)), at.call(Vector3(0.55, 1.5, -5.2)), 1.0)
	print("WAKE: Walt %s, prompt '%s'" % [c._clerk(), c.counter_prompt()])
	c.pay()
	await done(c)
	while c.till and c.till.state == "ring":
		await get_tree().process_frame
	await wait(0.5)
	c.pay()
	while c.till and c.till.state != "take":
		await get_tree().process_frame
	c.pay()
	await done(c)
	_rec = "c"
	await stand(at.call(Vector3(0.0, 0.35, -3.0)), at.call(Vector3(0.0, 1.5, -0.2)), 1.0)


func _home() -> void:
	_rec = "c"
	await stand(Vector3(-2.2, 0.0, -1.5), Vector3(-2.24, 1.15, -2.56), 1.5)
	for i in 4:
		ShopBasket.unpack()
		await idle()
	await wait(1.0)
	Wake.inst.do_for_you("cooked")
	_rec = "d"
	await stand(Vector3(2.0, 0.0, 4.6), Vector3(2.0, 1.5, 3.0), 2.5)
	(get_tree().get_first_node_in_group("night_flow") as NightFlow).open_for_the_night()
	await wait(7.0)
	await stand(Vector3(0.6, 0.0, 0.8), Vector3(2.0, 1.4, 3.0), 0.5)
	inn.get_node("Fire").set_door(true)
	await wait(5.0)
	_rec = ""
	print("WAKE: %s step %d pantry %s coins %d togo %s frames %d; list %s" % [GameState.g.wake, GameState.g.tutStep, GameState.g.pantry, GameState.g.coins, GameState.g.togo, _n, get_parent().get_node("Tutorial").view])
	get_tree().quit()


func done(c: ShopBasket) -> void:
	await get_tree().process_frame
	while c.busy:
		await get_tree().process_frame
	await wait(0.25)


var _fails := 0
var _click := false


## A press of E and of the left button in turn, as the player's own.
func _tap(secs := 0.08) -> void:
	for down in [true, false]:
		var e: InputEvent
		if _click:
			e = InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		else:
			e = InputEventKey.new()
			e.physical_keycode = KEY_E
			e.keycode = KEY_E
		e.pressed = down
		Input.parse_input_event(e)
		await wait(secs if down else 0.05)
	_click = not _click


## Look at `look` from `at`, press, and wait for `ok`.
func _do(what: String, at: Vector3, look: Vector3, ok: Callable, secs := 12.0) -> void:
	await stand(at, look, 0.35)
	var by := "click" if _click else "E"
	var hud := player._target as Usable
	var says: String = hud.label.call() if hud else "nothing"
	await _tap()
	var t0 := Time.get_ticks_msec()
	while not ok.call() and Time.get_ticks_msec() - t0 < secs * 1000.0:
		await get_tree().process_frame
	if not ok.call():
		_fails += 1
	print("KEYS %s %s by %s: '%s'" % ["ok" if ok.call() else "FAIL", what, by, says])
	await idle()


func _keys() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	GameState.g.tutStep = 1
	GameState.g.hasMap = true
	var w: Wake = Wake.inst
	var shelf := Vector3(-2.21, 1.15, -2.5)
	if "town" not in OS.get_cmdline_user_args():
		await stand(Vector3(1.2, 0.05, -0.2), Vector3(0.7, 0.4, 0.5), 2.5)
		var cat: Node3D = get_tree().get_first_node_in_group("cat")
		var c0 := inn.to_local(cat.global_position)
		await _do("pet Biscuit", c0 + Vector3(0.9, 0.05 - c0.y, -0.3), c0 + Vector3.UP * 0.25, func(): return Wake.did("hello"))
		await _do("the log", Vector3(0.9, 0.05, -0.5), Wake.LOG_AT, func(): return int(GameState.n.wood) == 1 and not w.busy)
		await _do("the throw", Vector3(0.0, 0.05, -0.9), Vector3(0.0, 0.5, -2.6), func(): return w.log_in())
		await _do("the match", Vector3(0.0, 0.05, -1.1), Vector3(0.0, 0.5, -2.6), func(): return Wake.did("fire"))
		await _do("the broom", Vector3(2.2, 0.05, 1.9), Wake.BROOM_AT + Vector3.UP * 0.9, func(): return GameState.n.get("broom", false))
		var dirt := w.dirt_left()
		await stand(Vector3(0.45, 0.05, 1.5), Vector3(0.45, 0.0, 0.55), 0.3)
		await _tap(1.6)
		print("KEYS %s a stroke of the broom: %.2f of the dust to %.2f" % ["ok" if w.dirt_left() < dirt else "FAIL", dirt, w.dirt_left()])
		w._clean_up()
		w.do_for_you("shoveled")
		GameState.g["hasShovel"] = true   # in from shovelling: with the broom still in hand a click sweeps
		GameState.n["sel"] = "shovel"
		GameState.n["handsFree"] = false
		await idle()
		await wait(1.5)
		await _do("the money", Vector3(-2.2, 0.05, -1.5), shelf, func(): return Wake.did("envelope"))
		await _do("the car keys", Vector3(2.4, 0.05, 1.75), Wake.HOOK_AT, func(): return Wake.did("keys"))
		await _do("the envelope", Vector3(-2.21, 0.05, -1.45), shelf, func(): return Wake.did("envelope"))
		print("KEYS done, %d failed; %s" % [_fails, GameState.g.wake])
		get_tree().quit()
		return
	for j in ["hello", "fire", "swept", "shoveled", "envelope", "keys", "engine"]:
		w.do_for_you(j)
	var W: World = get_parent().get_node("World")
	while W.road == null:
		await get_tree().process_frame
	W.keep_town = true
	W._stream(World.TOWN)
	while W.town == null:
		await get_tree().process_frame
	player.set_physics_process(true)
	await wait(3.0)
	var c: ShopBasket = get_tree().get_first_node_in_group("shop_basket")
	var at := func(p: Vector3) -> Vector3: return inn.to_local(c.to_global(p))
	await _do("a basket", at.call(Vector3(0.5, 0.4, -1.3)), at.call(ShopBasket.STACK), func(): return c.have and not c.busy)
	for k in ShopBasket.LIST:
		await _do(k, at.call({"potatoes": Vector3(-2.7, 0.4, -1.45), "carrots": Vector3(3.0, 0.4, -1.45), "flour": Vector3(-0.35, 0.4, -2.5), "oats": Vector3(-0.35, 0.4, -3.2)}[k]), at.call(ShopBasket.GOODS[k].at), func(): return k in c.taken and not c.busy)
	var front: Vector3 = at.call(Vector3(0.5, 0.4, -4.05))
	var walt: Vector3 = at.call(Vector3(0.55, 1.5, -5.2))
	await _do("the basket on the counter", front, walt, func(): return c.till != null and c.till.state == "pay", 25.0)
	await _do("paying", front, walt, func(): return c.till.state == "take")
	await _do("the bag", front, walt, func(): return not c.busy and Wake.did("bought"))
	await wait(1.0)
	for i in 4:
		var had: int = GameState.g.bag.size()
		await _do("unpacking", Vector3(-2.21, 0.05, -1.45), shelf, func(): return GameState.g.bag.size() < had)
	await wait(0.6)
	print("KEYS %s the shelves: %s, pantry %s" % ["ok" if Wake.did("stocked") else "FAIL", GameState.g.shelves, GameState.g.pantry])
	w.do_for_you("cooked")
	await _do("the sign", Vector3(2.0, 0.25, 4.5), Vector3(2.0, 1.5, 3.2), func(): return Wake.did("open"))
	print("KEYS done, %d failed; %s" % [_fails, GameState.g.wake])
	get_tree().quit()
