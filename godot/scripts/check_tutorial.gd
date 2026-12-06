extends Node
## `--check` for port PR 20: the first night's tutorial completes by scripted game actions (each flag the real systems set),
## shows its card and the edge arrow, T taps skip one step and a held T skips the whole tutorial; a guest wish is walked through
## once; a lesson that times out comes back and is dropped after three tries, "Show me again" resets it, and a lesson whose
## system is not ported yet is skipped; the Guide page lists every card. Called by main.gd after the guests check.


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
	var why := await _run(host, player, inn, gs, tut)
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


## Press and release T `hold` seconds apart (the tap/hold test).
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


## Wait for step `i` to be the shown one.
func _at_step(tut: Tutorial, i: int) -> bool:
	for k in 30:
		await _frames(1)
		if int(GameState.g.tutStep) == i and tut.view != null and tut.praise == null:
			return true
	return false


func _run(host: Node, player: Node3D, inn: Node3D, gs: Guests, tut: Tutorial) -> String:
	var g := GameState.g
	var n := GameState.n
	if not GameState.tut_active() or tut.steps.size() != 10:
		return "tutorial: %d steps, active %s" % [tut.steps.size(), GameState.tut_active()]
	var guest := gs.add_guest(gs.generic_guest(), 0)
	guest.state = "none"
	guest.knock_at = INF
	# step 1: outside with the door open, then in with it shut
	player.global_position = inn.to_global(Vector3(2, 0.1, 5))
	player.rotation.y = 0.0   # looking away from the door: the marker is behind, so the edge arrow shows
	n.doorOpen = true
	if not await _at_step(tut, 0):
		return "tutorial: no first step shown"
	if tut.view.goal != "Go inside" or tut.view.head != "First night" or not tut.view.skip:
		return "tutorial: first card is %s" % [tut.view]
	if not tut.marker.visible or not tut._card._card.visible:
		return "tutorial: no marker or card on the first step"
	if not tut._card._arrow.visible:
		return "tutorial: no edge arrow with the door behind the keeper"
	player.global_position = inn.to_global(Vector3(0, 0.1, 0))
	n.doorOpen = false
	await _frames(2)
	if tut.praise == null or not tut.view.get("ok", false) or int(g.tutStep) != 1:
		return "tutorial: step 1 did not tick off (step %d)" % int(g.tutStep)
	# steps 2 to 7: the flags the real systems set
	var acts := [
		func(): n.readNote = true,
		func(): n.petted = true,
		func(): n.fedFire = true,
		func(): g.hasAxe = true; n.splits = 2,
		func(): n.pot = "cooking",
		func(): n.stirred = true,
	]
	for i in acts.size():
		tut.praise = null
		if not await _at_step(tut, i + 1):
			return "tutorial: step %d never shown (step %d)" % [i + 2, int(g.tutStep)]
		acts[i].call()
		await _frames(2)
		if int(g.tutStep) != i + 2:
			return "tutorial: step %d did not complete (step %d, hint %s)" % [i + 2, int(g.tutStep), tut.view]
	# T tap skips the waiting-for-a-traveler step; the knock was scheduled by its start()
	tut.praise = null
	if not await _at_step(tut, 7):
		return "tutorial: waiting step not shown"
	if guest.knock_at == INF:
		return "tutorial: the first traveler was never told to knock"
	await _tap_t(0.1)
	if int(g.tutStep) != 8:
		return "tutorial: a T tap left the step at %d" % int(g.tutStep)
	# a held T skips the rest
	guest.state = "sitting"
	tut.praise = null
	await _frames(3)
	await _tap_t(1.0)
	if not g.tutDone or GameState.tut_active() or tut.view != null:
		return "tutorial: a held T did not end it (done %s)" % g.tutDone
	for L in tut.lessons:
		if not g.learned.get(L.key, false):
			return "tutorial: skip left lesson %s unlearned" % L.key
	if gs.guests[0].knock_at == INF:
		return "tutorial: skip left the first guest waiting forever"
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
	if tut.wish == null or tut.view == null or tut.view.head != "Guest wishes":
		return "tutorial: no wish walk-through (view %s)" % [tut.view]
	tut.wish.i = 1   # the intro "look at them" step needs aim: skip it
	await _frames(2)
	if not String(tut.view.goal).contains("freezing"):
		return "tutorial: wish step is %s" % [tut.view]
	guest.needs.cold.done = true
	await _frames(4)
	if tut.wish != null or not g.wishTaught.get("cold", false) or not g.wishTutDone:
		return "tutorial: wish was not ticked off (taught %s)" % [g.wishTaught]
	# a lesson that times out comes back, and is dropped after three tries; unported systems are skipped
	g.wishTaught = {"cold": true, "cocoa": true, "company": true, "cat": true, "sweet": true, "music": true}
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
		if tut.view.head != "New":
			return "tutorial: lesson card head %s" % tut.view.head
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
	# the Guide page lists every card, and the cards with lessons have the button
	var guide := GuideScreen.new()
	host.add_child(guide)
	guide.open()
	await _frames(2)
	var cards: int = guide._grid.get_child_count()
	var reminds := 0
	for d in tut.D.GUIDE:
		reminds += 1 if d.size() > 2 else 0
	if cards != tut.D.GUIDE.size() or reminds < 5 or guide._grid.find_children("Remind_*", "Button", true, false).size() != reminds:
		return "tutorial: guide has %d cards (want %d), %d remind buttons" % [cards, tut.D.GUIDE.size(), reminds]
	guide.queue_free()
	return ""
