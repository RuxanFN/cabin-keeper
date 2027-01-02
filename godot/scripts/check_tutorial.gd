extends Node
## `--check`: Biscuit's slip (check_helper.gd), the first night's lists by the flags the real systems set (the inn's own jobs are check_wake.gd's), the pointer
## and the arrow at the screen's edge, T for one job and held for all; a guest wish is walked through once; a lesson that times out comes back and is
## dropped after three tries, "Show me again" resets it; the Guide lists every card. Called by main.gd after the guests check.


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	var keep_g: Dictionary = GameState.g
	var keep_n: Dictionary = GameState.n
	GameState.g = GameState.fresh_game()
	GameState.n = GameState.fresh_night()
	var gs := Guests.new(inn, false)
	inn.get_parent().add_child(gs)
	var tut := Tutorial.new(inn)
	inn.get_parent().add_child(tut)
	var why := await _run(host, player, inn, gs, tut) if HowTo.check() else "how_to: a minigame's instructions come at the wrong time"
	tut.queue_free()
	gs.clear_guests()
	gs.queue_free()
	GameState.g = keep_g
	GameState.n = keep_n
	GameState.ui_open = false
	queue_free()
	return why


func _frames(k := 3) -> void:
	for i in k:
		await get_tree().process_frame


## The slip is looked at only on frames with time to spare (Paced.spare), so a count of frames is not enough on a fast PC.
func _until(ok: Callable) -> void:
	for i in 120:
		if ok.call():
			return
		await _frames(1)


## Press and release T `hold` seconds apart (the tap/hold test).
## The last list is stamped and away, and this one is in, its own stamps made.
func _settled(tut: Tutorial, key: String) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 12000 and not (tut.view != null and tut.helper.showing(key) and not tut.helper.stamping() and is_equal_approx(tut.helper.row_shown(), tut.view.cur)):
		await _frames(1)
	await _frames(2)


func _tap_t(hold: float) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_T
	e.pressed = true
	Input.parse_input_event(e)
	await get_tree().create_timer(hold).timeout
	var u := InputEventKey.new()
	u.physical_keycode = KEY_T
	u.pressed = false
	Input.parse_input_event(u)
	await _frames()


func _run(host: Node, player: Node3D, inn: Node3D, gs: Guests, tut: Tutorial) -> String:
	var g := GameState.g
	var n := GameState.n
	var bad: String = await load("res://scripts/check_helper.gd").new().run(host)
	if bad != "":
		return bad
	var guest := gs.add_guest(gs.generic_guest(), 0)
	guest.state = "none"
	guest.knock_at = INF
	# outside with the door behind you, then in
	player.global_position = inn.to_global(Vector3(2, 0.1, 5))
	player.global_rotation.y = inn.global_rotation.y + PI   # the core scene has the inn turned round
	n.doorOpen = true
	await _frames(4)
	if tut.view == null or tut.view.key != "arrive" or tut.view.cur != 2 or not tut.marker.visible:
		return "tutorial: at the door the slip shows %s" % [tut.view]
	if tut.helper._arrow.visible:
		return "tutorial: an arrow at the edge before you are lost"
	tut._since -= Tutorial.HELP_T + 1.0
	await _frames(2)
	if not tut.helper._arrow.visible:
		return "tutorial: no arrow at the edge with the door behind you for a while"
	player.global_position = inn.to_global(Vector3(0, 0.1, 0))
	await _frames(4)
	await _until(func(): return tut.view != null)
	if tut.view == null:
		return "tutorial: indoors no slip came"
	if int(g.tutStep) != 2 or tut.view.key != "guest":   # no first night in this inn (check_wake.gd has one): on to the guest
		return "tutorial: indoors at list %s, %s" % [g.tutStep, tut.view]
	if guest.knock_at == INF:
		return "tutorial: the first traveler was never told to knock"
	if tut.view.rows[0].text != "Wait for a knock":
		return "tutorial: with nobody at the door yet the slip says %s" % [tut.view.rows[0]]
	guest.state = "knocking"
	guest.next_knock = INF
	await _until(func(): return tut.view.rows[0].text == "Let them in")
	if tut.view.rows[0].text != "Let them in":
		return "tutorial: somebody knocks and the slip says %s" % [tut.view.rows[0]]
	if guest.state == "knocking":
		gs.let_in()
	await _frames(2)
	if not tut.view.rows[0].done or tut.view.cur != 1:
		return "tutorial: a guest came in and the slip shows %s" % [tut.view]
	await _settled(tut, "guest")
	await _tap_t(0.1)
	if not tut.view.rows[1].done or tut.view.rows[2].done:
		return "tutorial: a T tap left %s" % [tut.view]
	guest.state = "fed"
	await _until(func(): return g.tutDone)
	if not g.tutDone or GameState.tut_active():
		return "tutorial: the soup is out and it is not over (list %s)" % g.tutStep
	# replayed on a later night: soup and a guest, nothing of the inn undone; a held T ends it
	g.night = 4
	tut.replay()
	guest.state = "none"
	await _frames(3)
	if tut.view == null or tut.view.rows.size() != 4 or tut.view.cur != 0 or g.pantry != Pantry.FULL:
		return "tutorial: replayed it shows %s" % [tut.view]
	await _tap_t(1.0)
	if not g.tutDone or GameState.tut_active() or tut.view != null:
		return "tutorial: a held T did not end it (done %s)" % g.tutDone
	for L in tut.lessons:
		if not g.learned.get(L.key, false):
			return "tutorial: skip left lesson %s unlearned" % L.key
	if gs.guests[0].knock_at == INF:
		return "tutorial: skip left the first guest waiting forever"
	# the ice-fishing list: only while Halvard's pick is out, resting when it is all that is left and he is not here
	g.learned = {"bed": true, "warm": true, "wood": true}
	var pond := Pond.new()   # this test's inn has none of its own
	inn.add_child(pond)
	g.icePick = "lent"
	await _frames(3)
	if tut.view == null or tut.view.key != "ice" or tut.view.rows.size() != 8 or tut.view.cur != 0 or tut.view.rows[0].text != "Break the ice 0/3":
		return "tutorial: with the ice pick lent it shows %s" % [tut.view]
	g.ice = 3
	g.hasRod = true
	await _frames(3)
	if tut.view.cur != 2:
		return "tutorial: ice open and rod in hand, the list is at %s" % [tut.view]
	g.fish.total = 1
	await _frames(3)
	if tut.view != null and tut.view.key == "ice":
		return "tutorial: the ice list stays up with Halvard gone (%s)" % [tut.view]
	g.icePick = "back"
	await _frames(4)
	if not g.learned.get("ice", false):
		return "tutorial: the pick given back does not end the ice list"
	pond.queue_free()
	# a guest wish is walked through once
	g.night = 2
	g.learned = {}
	g.learnTries = {}
	g.wishTaught = {}
	g.wishTutDone = false
	n.time = 0.0
	guest.state = "sitting"
	guest.needs = {"cold": {"t": 60.0, "max": 60.0, "done": false, "failed": false}}
	await _frames(4)
	if tut.wish == null or tut.view == null or not String(tut.view.key).begins_with("wish_"):
		return "tutorial: no wish walk-through (view %s)" % [tut.view]
	await _settled(tut, tut.view.key)
	if tut.view.cur != 0 or not String(tut.view.say).contains("freezing"):
		return "tutorial: wish step is %s" % [tut.view]
	n.blanket = true
	await _frames(2)
	if tut.view.cur != 1:
		return "tutorial: with the quilt in hand the wish is at %s" % [tut.view]
	guest.needs.cold.done = true
	await _frames(4)
	if tut.wish != null or not g.wishTaught.get("cold", false) or not g.wishTutDone:
		return "tutorial: wish was not ticked off (taught %s)" % [g.wishTaught]
	# a lesson that times out comes back, and is dropped after three tries; unported systems are skipped
	g.wishTaught = {"cold": true, "cocoa": true, "cat": true, "sweet": true, "music": true}
	# keep the shop as the one lesson under test: every other lesson counts as learned, and one picked up during the waits above is dropped
	g.learned = {}
	for L in tut.lessons:
		if L.key != "shop":
			g.learned[L.key] = true
	tut.lesson = null
	g.coins = 5
	n.time = 30.0
	for tries in 3:
		tut.lesson_next = 0.0
		tut.snooze.clear()
		await _frames(3)
		if tut.lesson == null or tut.lesson.L.key != "shop":
			return "tutorial: expected the shop lesson, got %s" % [tut.lesson.L.key if tut.lesson else "none"]
		if tut.view.key != "new_shop":
			return "tutorial: lesson card head %s" % tut.view.key
		tut.lesson.t0 -= 1000.0
		await _frames(2)
	if not g.learned.get("shop", false) or int(g.learnTries.shop) != 3 or tut.lesson != null:
		return "tutorial: shop lesson not dropped after three tries (%s, %s)" % [g.learned, g.learnTries]
	await _frames(3)
	if tut.lesson != null and tut.lesson.L.key in ["notebook", "fishpage", "logbook"] and not tut.have("notebook"):
		return "tutorial: a lesson for an unported system ran"
	tut.remind(["shop"])
	if g.learned.has("shop") or g.learnTries.has("shop"):
		return "tutorial: Show me again left the lesson learned"
	# the Guide: every card on some page, and the ones with lessons have the button
	var guide := GuideScreen.new()
	host.add_child(guide)
	guide.open()
	var cards := 0
	var reminds := 0
	for i in GuideScreen.pages():
		guide.show_page(i)
		await _frames(2)
		cards += guide._grid.get_child_count()
		reminds += guide._grid.find_children("Remind_*", "Button", true, false).size()
	if cards != tut.D.GUIDE.size() or reminds != tut.D.GUIDE.filter(func(d): return d.size() > 3).size():
		return "tutorial: guide has %d cards (want %d), %d remind buttons" % [cards, tut.D.GUIDE.size(), reminds]
	for d in tut.D.GUIDE:
		if not ResourceLoader.exists("res://assets/px/%s.png" % d[0]):
			return "tutorial: guide card '%s' has no picture %s" % [d[1], d[0]]
	guide.queue_free()
	return ""
