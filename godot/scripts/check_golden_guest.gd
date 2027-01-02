extends Node
## `-- --check --only golden_guest`: the golden guest (golden_guest.gd). When one may come, that all three come before any comes twice, each one's wish
## granted and missed, and the purse paid once. Called by main.gd; run() returns "" or why.

var _through := false


func run(host: Node, p: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	var g := GameState.g
	var n := GameState.n
	GameState.g = GameState.fresh_game()
	GameState.n = GameState.fresh_night()
	var why := _when()
	_through = false
	if why == "":
		var gs := Guests.new(inn, false)
		inn.get_parent().add_child(gs)
		why = await _wishes(gs, p, inn)
		gs.clear_guests()
		gs.queue_free()
	if p.seated:
		p.stand(p.global_position)
	GameState.g = g
	GameState.n = n
	queue_free()
	return "the golden guest's check broke off halfway" if why == "" and not _through else why


func _when() -> String:
	if GoldenGuest.due(4, 0.0) or not GoldenGuest.due(5, 0.1) or GoldenGuest.due(5, 0.9) or not GoldenGuest.due(12, 0.99):
		return "the golden guest comes on the wrong nights"
	var came := []
	for i in 6:
		var night := 12 + i * 6
		came.append(GoldenGuest.come(night).key)
		if GoldenGuest.due(night + 5, 0.0) or not GoldenGuest.due(night + 6, 0.0):
			return "golden guests come too close together, or too far apart"
		if i > 0 and came[i] == came[i - 1]:
			return "the same golden guest came twice running"
	for w in GoldenGuest.WHO:
		if not w.key in came.slice(0, 3):
			return "%s was passed over" % w.name
		if not Guest.has_body(w.look):
			return "%s has no body" % w.name
		for d in [Guests.D.NEEDS, Guests.D.NEED_PX, Guests.D.NEED_FAIL]:
			if not d.has(w.wish):
				return "the wish '%s' is missing from the guests' tables" % w.wish
	return ""


func _wishes(gs: Guests, p: Node3D, inn: Node3D) -> String:
	GameState.g.night = 9
	for w: Dictionary in GoldenGuest.WHO:
		for grant in [true, false]:
			gs.clear_guests()
			await get_tree().process_frame
			var d := w.duplicate(true)
			d.gold = true
			var g := gs.add_guest(d, 0)
			if g.needs.keys() != ["food", w.wish]:
				return "%s wants %s" % [w.name, g.needs.keys()]
			g.visible = true
			g.state = "sitting"
			g.position = gs.seat(0).p
			g.pose_sit(true, gs.seat(0).h)
			g.talked = true
			g.seated_at = gs.now
			p.global_position = gs.to_global(g.position + Vector3(1.3, 0.1, 1.0))
			var had := int(GameState.g.coins)
			match w.wish:
				"snowball":
					if grant:
						(get_tree().get_first_node_in_group("snowballs") as Snowballs)._hit_person(g, g.global_position + Vector3.UP, Vector3(0, 0, -5))
				"hush":
					if grant:
						p.sit(p.global_position, 0.0, 1.1)
						Engine.time_scale = 8.0
						await _until(func(): return g.needs.hush.done, 9.0)
						Engine.time_scale = 1.0
						p.stand(p.global_position)
				"plain":
					g.receive("soup", {"dish": "soup", "tier": "plain" if grant else "perfect"})
			if g.needs[w.wish].done != grant:
				return "%s: wish %s, granted %s" % [w.name, "met" if g.needs[w.wish].done else "not met", grant]
			if w.wish == "plain" and not grant and not g.needs.plain.failed:
				return "a fine bowl did not fail the plain one"
			if not grant:
				continue
			Engine.time_scale = 3.0
			await _until(func(): return int(GameState.g.coins) > had, 12.0)
			await get_tree().create_timer(2.5).timeout
			Engine.time_scale = 1.0
			if int(GameState.g.coins) != had + GoldenGuest.PRIZE:
				return "%s paid %d coins" % [w.name, int(GameState.g.coins) - had]
	_through = true
	return ""


func _until(done: Callable, secs: float) -> void:
	var end := Time.get_ticks_msec() + int(secs * 1000)
	while not done.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame
