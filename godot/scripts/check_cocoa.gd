extends Node
## `--check` for port PR 8: heat the kettle on the fire and pour a perfect mug, drop three marshmallows in (deluxe cocoa), give
## it to a guest; roll the dough, cut six star cookies, bake them in the Dutch oven, take them out golden and give one to a guest;
## fetch the quilt from the chest and tuck it round a real guest (the draped cloth appears on the torso). Each is held in the
## mittens and named on the hotbar. Called by main.gd after the cooking check; run() returns "" or why it failed.

const GUEST_SRC := "extends Node3D\nvar state := \"sitting\"\nvar seat := -1\nvar pet_near := false\nvar data := {\"name\": \"Stub\", \"key\": \"stub\"}\nvar cocoa := false\nvar cookie := false\nvar shawl := false\nvar got := []\nfunc pending() -> Array:\n\treturn [\"cocoa\", \"sweet\"]\nfunc say(_t, _d = 3.4) -> void:\n\tpass\nfunc receive(kind, dish = null) -> bool:\n\tgot.append([kind, dish])\n\tif kind == \"cocoa\":\n\t\tcocoa = true\n\tif kind == \"cookie\":\n\t\tcookie = true\n\treturn true\n"

var _player: Node3D
var _inn: Node3D
var _c: Cocoa
var _hands: Hands
var _guest: Node3D


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	_player = player
	_inn = inn
	_hands = player.hands
	_c = inn.get_node_or_null("Cocoa")
	if _c == null:
		return "no Cocoa under the inn"
	var keep_g: Dictionary = GameState.g
	var keep_n: Dictionary = GameState.n
	GameState.g = GameState.fresh_game()
	GameState.g.up = {"cookies": 1}
	GameState.n = GameState.fresh_night()
	var why := await _run(host)
	GameState.g = keep_g
	GameState.n = keep_n
	queue_free()
	return why


func _frames(k: int) -> void:
	for i in k:
		await get_tree().process_frame


func _stand(at: Vector3) -> void:
	_player.global_position = _inn.to_global(at)
	_player.rotation.y = 0.0


func _hold(key: String) -> void:
	GameState.n["sel"] = key
	GameState.n["handsFree"] = false


func _in_hands(key: String) -> String:
	if _hands.held_key != key or _hands.held == null or _hands.held.find_children("*Mitt", "MeshInstance3D", true, false).is_empty():
		return "'%s' is not in the mittens (holding '%s')" % [key, _hands.held_key]
	return ""


func _use(u: Usable, want_prefix: String) -> String:
	var p := u.prompt_for(_player)
	if not p.begins_with(want_prefix):
		return "prompt was '%s', wanted '%s...'" % [p, want_prefix]
	u.interact(_player)
	return ""


## Plays the pour at a steady 60 fps, without waiting for frames: a slip of the finger first, then hold until what is in the
## mug and in the air makes the middle of the gold. None of the cocoa may go missing, and too much goes over the rim.
func _pour_right(P: Dictionary) -> String:
	var mug := _c.mug
	var sim: CocoaPour = P.sim
	P.hold = false
	for i in 90:
		mug.update_pour(1.0 / 60.0)
	if mug.pour.is_empty():
		return "the pour ended before anything was poured"
	var goal: float = (P.p.x + P.p.y) / 2.0 - 0.02   # the kettle's last drops as it rights itself
	var run := 0.0   # all that left the spout
	var was := 0.0
	for i in 900:
		if mug.pour.is_empty():
			break
		var up := 0.0
		for b in sim.air:
			up += b.v
		run = maxf(run, sim.landed + up)
		if sim.landed + up < was - 0.0001:
			return "cocoa went missing in the air: %.3f, then %.3f" % [was, sim.landed + up]
		was = sim.landed + up
		P.hold = P.hold != false and sim.landed + up < goal if i else true
		mug.update_pour(1.0 / 60.0)
	if not mug.pour.is_empty():
		return "letting go did not end the pour (%.2f full)" % P.fill
	if absf(run - sim.landed) > 0.01:
		return "cocoa went missing: poured %.2f, in the mug %.2f" % [run, sim.landed]
	var over := CocoaPour.new()
	for i in 480:
		over.step(1.0 / 60.0, over.fill() < 1.06)
	if over.fill() <= 1.0 or over.spilled() <= 0.0:
		return "a mug poured too full (%.2f) did not run over" % over.fill()
	for lean in [CocoaPour.REST, CocoaPour.FLOWS, CocoaPour.LEAN]:   # nothing of the kettle in the mug or the hearth, and its spout over the mug
		var x := CocoaPour.kettle(lean)
		var lip := x * CocoaPour.SPOUT
		if absf(lip.x) > 0.09 or lip.y < CocoaPour.RIM + 0.04:
			return "leaning %.2f the spout is at %s from the mug" % [lean, lip]
		for a in 24:
			for y in [0.0, 0.185]:
				var q := x * Vector3(cos(TAU * a / 24.0) * 0.134, y, sin(TAU * a / 24.0) * 0.134)
				if q.y < 0.0 or q.y < CocoaPour.RIM and Vector2(q.x, q.z).length() < 0.05:
					return "leaning %.2f the kettle is in the mug or the hearth (%s)" % [lean, q]
	return ""


## Walking off before anything is poured: the kettle goes home still full, and your eyes and feet are your own.
func _leave() -> String:
	var kettle: Node3D = _inn.dress.model.get_node("Item_kettle")
	var home := kettle.global_transform
	_c.mug.start_pour(false)
	_c.mug.pour.hold = false
	await get_tree().create_timer(0.7).timeout
	if not _c.mug.view.current or not _player.still or not _c.busy():
		return "starting to pour did not lean in over the mug"
	await get_tree().create_timer(0.5).timeout
	if kettle.global_position.distance_to(home.origin) < 0.1:
		return "the kettle was not lifted"
	if not _c.mug._right.is_visible_in_tree():
		return "nobody holds the kettle"
	var grip := kettle.global_transform * CocoaMug.GRIP
	if (_c.mug._right.global_transform * (_c.mug._right.get_meta("cup") as Vector3)).distance_to(grip) > 0.02:
		return "the mitten is not round the kettle's grip"
	load("res://scripts/check_player.gd").step(true)
	await get_tree().create_timer(0.1).timeout
	load("res://scripts/check_player.gd").step(false)
	await get_tree().create_timer(1.8).timeout
	if _c.busy() or GameState.n.kettle != "ready" or GameState.n.cup:
		return "stepping back from the full kettle: busy %s, kettle %s, cup %s" % [_c.busy(), GameState.n.kettle, GameState.n.cup]
	if not _player.cam.current or _player.still or _hands.stow > 0.0 or not kettle.global_transform.is_equal_approx(home):
		return "stepping back from the kettle did not put everything back"
	# the controller: A pours, and the left stick back ends it halfway; the mug counts as it stands and comes to your hand
	Keys.qa_free = true
	_c.mug.start_pour(false)
	Keys._use(true)
	await get_tree().create_timer(1.1).timeout
	Keys.press(Keys.A, true)
	await get_tree().create_timer(1.1).timeout
	var fill: float = _c.mug.pour.get("fill", 0.0)
	Keys.press(Keys.A, false)
	Keys.qa_axis = {JOY_AXIS_LEFT_Y: 1.0}
	await get_tree().create_timer(0.1).timeout
	Keys.qa_axis = {99: 0.0}
	await get_tree().create_timer(5.0).timeout
	Keys.qa_axis = {}
	Keys._use(false)
	Keys.qa_free = false
	if fill < CocoaMug.POUR_MIN or not GameState.n.cup or _c.busy() or _c.mug.giving() or _hands.held_key != "cup":
		return "a mug poured halfway with the controller: %.2f full, cup %s, busy %s, holding '%s'" % [fill, GameState.n.cup, _c.busy(), _hands.held_key]
	GameState.n["cup"] = false
	GameState.n["kettle"] = "ready"
	return ""


func _run(host: Node) -> String:
	var n: Dictionary = GameState.n
	n["fire"] = 70.0
	n["handsFree"] = true
	var s := GDScript.new()
	s.source_code = GUEST_SRC
	s.reload()
	_guest = Node3D.new()
	_guest.set_script(s)
	_guest.add_to_group("guests")
	host.add_child(_guest)
	_guest.global_position = _inn.to_global(Vector3(-0.4, 0, -1.2))
	await _frames(3)
	# ---- the kettle: on, heats on the fire, pours, marshmallows
	_stand(Cocoa.KETTLE_AT + Vector3(0, -0.04, 1.0))
	var bad := _use(_c.kettle_use, "E: heat kettle")
	if bad != "":
		return bad
	n["fire"] = 10.0
	_c._tick(100.0)
	if n.kettle != "heating":
		return "the kettle boiled on a dead fire (%s)" % n.kettle
	n["fire"] = 70.0
	_c._tick(20.0)
	if n.kettle != "ready":
		return "the kettle is '%s' after 20 s on a fire" % n.kettle
	bad = await _leave()
	if bad != "":
		return bad
	_stand(Cocoa.KETTLE_AT + Vector3(0, -0.04, 1.0))
	bad = _use(_c.kettle_use, "Hold E: pour")
	if bad != "":
		return bad
	var P: Dictionary = _c.mug.pour
	if P.is_empty():
		return "pouring did not start"
	bad = _pour_right(P)
	if bad != "":
		return bad
	await _frames(3)
	if not n.cup or n.cupQ != "perfect" or n.kettle != "empty":
		return "a perfect pour gave cup=%s q=%s kettle=%s" % [n.cup, n.get("cupQ"), n.kettle]
	var D: Dictionary = _c.mug.drop
	if D.is_empty():
		return "a perfect pour did not start the marshmallows"
	if _c.mug.pour_hold <= 0.0:
		return "the full mug does not stay up to wobble before the marshmallows"
	D.wob = false
	var t0_ := 0
	for i in 3:
		D.t = -D.sd / 1.25   # the fingers are over the middle
		D.aim = 0.0
		_c.mug.drop_one()
		var t0 := Time.get_ticks_msec()
		while not D.fall.all(func(m): return m.done) and Time.get_ticks_msec() - t0 < 5000:
			await get_tree().process_frame
	await _frames(5)
	if not _c.mug.drop.is_empty() or n.cupQ != "deluxe" or n.mallows != 3:
		return "three marshmallows gave cup quality '%s'" % n.cupQ
	t0_ = Time.get_ticks_msec()
	while (_c.busy() or HandMove.running > 0) and Time.get_ticks_msec() - t0_ < 6000:
		await get_tree().process_frame
	if _c.busy() or HandMove.running > 0 or not _player.cam.current or _player.still:
		return "the poured mug never came to your hand"
	await _frames(2)
	bad = _in_hands("cup")
	if bad != "":
		return bad
	var tops := _hands.held.find_children("Mallow?", "MeshInstance3D", true, false)
	if tops.filter(func(m): return m.visible).size() != 3:
		return "the mug in your hand does not show its three marshmallows"
	if Hands.item_name("cup") != "Cocoa · F":
		return "the hotbar calls the mug '%s'" % Hands.item_name("cup")
	_hold("cup")
	await _frames(3)
	if not _guest.has_meta("cocoa_use"):
		return "the guest has no gift Usable"
	var gu: Usable = _guest.get_meta("cocoa_use")
	_stand(Vector3(-0.4, 0, -0.2))
	bad = _use(gu, "E: give cocoa")
	if bad != "":
		return bad
	if _guest.got.is_empty() or _guest.got[0][0] != "cocoa" or _guest.got[0][1].tier != "deluxe" or n.cup:
		return "the cocoa was not handed over (%s, cup=%s)" % [_guest.got, n.cup]
	# F sips cocoa: a fresh mug
	n["cup"] = true
	n["cupQ"] = "perfect"
	var b0 := float(n.get("body", 75.0))
	n["body"] = 20.0
	await _frames(2)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_F
	ev.pressed = true
	_c._unhandled_input(ev)
	if n.cup or absf(float(n.body) - 70.0) > 1.0 or n.cozy != 90.0:
		return "F did not drink the cocoa (cup=%s body=%s)" % [n.cup, n.body]
	n["body"] = b0
	# ---- the cookies: roll the dough out, cut six (one a star), bake, take them out golden, ice them
	_stand(Cocoa.KIT_AT + Vector3(0.3, -0.76, 1.1))
	_player.rotation.y = PI / 2
	bad = _use(_c.dough_use, "E: make dough")
	if bad != "":
		return bad
	var dd: Dictionary = _c.pads.dough
	if dd.is_empty() or dd.phase != "roll":
		return "the dough pad did not start on the roll (%s)" % dd
	var m0 := 0.0
	for v in dd.grid:
		m0 += v
	for st in 8:   # strokes out from the middle each way, as a player would
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var p: Vector2 = Vector2(112, 88) + Vector2(d.y, d.x) * (st % 3 - 1) * 16.0
			for k in 30:
				DoughSheet.roll(dd.grid, p, p + d * 3.0)
				p += d * 3.0
	var m1 := 0.0
	for v in dd.grid:
		m1 += v
	if absf(m1 - m0) > 0.01 or DoughSheet.evenness(dd.grid) < 0.8:
		return "rolling lost dough or left it lumpy (%.2f to %.2f, even %.2f)" % [m0, m1, DoughSheet.evenness(dd.grid)]
	dd.grid.fill(1.0)   # an even sheet, so every cut below is a clean one
	dd.t = 1.0
	var rolled := int(Sfx.played.get("hold_roll", 0))
	dd.cur += Vector2(40, 0)   # the pin moves: it should rumble, then go quiet once it rests
	await _frames(3)
	if int(Sfx.played.get("hold_roll", 0)) <= rolled:
		return "rolling the pin makes no sound"
	var r0 := Time.get_ticks_msec()
	while Sfx._holds.roll.vol > 0.0 and Time.get_ticks_msec() - r0 < 5000:
		await get_tree().process_frame
	if Sfx._holds.roll.vol > 0.0:
		return "the rolling pin still rumbles at rest"
	_c.pads.dough_click()
	if dd.phase != "cut":
		return "a click did not end the roll (%s)" % dd.phase
	_c.pads.dough_swap(1)
	if Cocoa.SHAPES[dd.shape] != "star":
		return "the wheel did not swap to the star cutter"
	if DoughSheet.cut_grade(dd.grid, Vector2(4, 4)) != "miss":
		return "a cut off the dough was not a miss"
	for i in 6:
		_c.pads.dough_cut(Vector2(60 + (i % 3) * 52, 64 + (i / 3) * 44))
		if i == 0 and DoughSheet.cut_grade(dd.grid, Vector2(60, 64)) != "miss":
			return "cutting the same spot twice was not a miss"
	var t1 := Time.get_ticks_msec()
	while not _c.pads.dough.is_empty() and Time.get_ticks_msec() - t1 < 3000:
		await get_tree().process_frame
	if not n.dough or n.doughMade != 6 or n.doughPerf != 6 or n.doughShapes.count("star") != 6:
		return "six clean star cuts gave dough=%s made=%s perf=%s shapes=%s" % [n.dough, n.get("doughMade"), n.get("doughPerf"), n.get("doughShapes")]
	await _frames(2)
	bad = _in_hands("dough")
	if bad != "":
		return bad
	_stand(Cocoa.OVEN_AT + Vector3(0, -0.04, 1.0))
	bad = _use(_c.oven_use, "E: bake")
	if bad != "":
		return bad
	if n.oven != "baking" or n.dough:
		return "the tray did not go in the oven (%s)" % n.oven
	n["fire"] = 10.0
	_c._tick(100.0)
	if n.oven != "baking":
		return "the cookies baked on a dead fire"
	n["fire"] = 70.0
	_c._tick(19.0)
	if n.oven != "ready":
		return "the oven is '%s' after the bake" % n.oven
	n["ovenB"] = 0.5
	bad = _use(_c.oven_use, "E: take out the cookies")
	if bad != "":
		return bad
	if n.cookies != 6 or n.cookieQ != "perfect" or n.oven != "empty" or not n.chores.cookies:
		return "golden cookies: %s %s oven=%s" % [n.cookies, n.get("cookieQ"), n.oven]
	await _frames(2)
	bad = _in_hands("cookies")
	if bad != "":
		return bad
	if n.get("cookieShapes", []).count("star") != 6:
		return "the stars did not come out of the oven as stars (%s)" % n.get("cookieShapes")
	_hold("cookies")
	n.cookieShapes[2] = Cocoa.cookie_shape(_guest)   # the one the stub guest loves, to be iced
	_stand(Cocoa.KIT_AT + Vector3(0.3, -0.76, 1.1))
	_player.rotation.y = PI / 2
	bad = _use(_c.dough_use, "E: ice cookies")
	if bad != "":
		return bad
	var ds: Dictionary = _c.pads.deco_state
	if ds.is_empty() or ds.todo != [0, 1, 2]:
		return "the icing pad did not start on three cookies (%s)" % ds
	for k in 3:   # pipe every dot of each line, let go, and wait for the next cookie
		for q in ds.line:
			_c.pads._pipe(q)
		ds.t = 1.0
		await _frames(2)
	t1 = Time.get_ticks_msec()
	while not _c.pads.deco_state.is_empty() and Time.get_ticks_msec() - t1 < 3000:
		await get_tree().process_frame
	if n.get("cookieDeco", []).count(true) != 3:
		return "three neatly iced cookies gave %s" % n.get("cookieDeco")
	_guest.cookie = false
	_stand(Vector3(-0.4, 0, -0.2))
	_guest.got.clear()
	bad = _use(gu, "E: give Stub ")
	if bad != "":
		return bad
	if _guest.got.is_empty() or _guest.got[0][0] != "cookie" or _guest.got[0][1].tip < 3 or n.cookies != 5:
		return "the iced cookie of their shape was not handed over with its tip (%s, %s left)" % [_guest.got, n.cookies]
	if n.cookieShapes.size() != 5 or n.cookieDeco.count(true) != 2:
		return "handing one over did not take that cookie (%s %s)" % [n.cookieShapes, n.cookieDeco]
	# ---- the quilt, on a real guest
	n["cookies"] = 0   # one thing in the hands at a time
	_guest.queue_free()
	var gs := Guests.new(_inn, false)
	_inn.get_parent().add_child(gs)
	var g := gs.add_guest(gs.generic_guest(), 1)
	g.state = "sitting"
	g.pose_sit(true)
	g.needs = {"cold": {"t": 150.0, "max": 150.0, "done": false, "failed": false}}
	_stand(Cocoa.CHEST_AT + Vector3(0, 0, -1.0))
	bad = _use(_c.chest_use, "E: take quilt")
	if bad != "":
		return bad
	if not n.blanket:
		return "the chest gave no quilt"
	await _frames(2)
	bad = _in_hands("blanket")
	if bad != "":
		return bad
	if Hands.item_name("blanket") != "Quilt & scarf":
		return "the hotbar calls the quilt '%s'" % Hands.item_name("blanket")
	_hold("blanket")
	await _frames(3)
	if not g.has_meta("cocoa_use"):
		return "the real guest has no gift Usable"
	var qu: Usable = g.get_meta("cocoa_use")
	g.global_position = _inn.to_global(Vector3(-0.4, 0, -0.2))
	_stand(Vector3(-0.4, 0, 0.8))
	bad = _use(qu, "E: give quilt")
	if bad != "":
		return bad
	await _frames(2)
	var sh = g.get_meta("lap_quilt") if g.has_meta("lap_quilt") else null
	if not g.shawl or n.blanket or sh == null or not sh.visible or not g.torso.find_children("GuestQuilt*", "MeshInstance3D", true, false).is_empty():
		return "the quilt is not over the guest's knees, and only there (shawl=%s, blanket=%s, mesh=%s)" % [g.shawl, n.blanket, sh]
	var bb: AABB = sh.mesh.get_aabb()
	if bb.size.y < 0.1 or bb.size.y > 0.6 or bb.size.x < 0.2 or bb.size.x > 1.6 or not bb.size.is_finite():
		return "the draped quilt is %s big" % bb.size
	g.lying = true
	g.state = "asleep"
	await _frames(2)
	if sh.visible:
		return "the guest carries the quilt on their lap to bed"
	g.lying = false
	g.state = "sitting"
	if g.pending().has("cold"):
		return "the guest is still cold after the quilt"
	n["blanket"] = true
	await _frames(3)
	if _c.gift_prompt(g)[0] != "%s is warm enough" % g.data.name:
		return "a warm guest was still offered a quilt"
	gs.clear_guests()
	gs.queue_free()
	return ""
