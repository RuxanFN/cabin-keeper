extends Node
## `-- --check --only tip_jar`: the tip jar (tip_jar.gd). Not there on the first night; a fed guest's change goes in; full, it breaks, every coin is paid once
## and the next jar is bigger; what was left on the counter is paid on loading; nothing falls through the counter. Called by main.gd; run() returns "" or why.


func run(host: Node, p: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	var g := GameState.g
	var n := GameState.n
	GameState.g = GameState.fresh_game()
	GameState.n = GameState.fresh_night()
	var why := await _run(p, inn)
	GameState.g = g
	GameState.n = n
	queue_free()
	return why


func _run(p: Node3D, inn: Node3D) -> String:
	var j := TipJar.inst
	if j == null:
		return "no tip jar in the cabin"
	p.global_position = inn.to_global(Vector3(-2.75, 0.05, -0.95))
	if j._label() != "":
		return "the tip jar is there on the first night"
	GameState.g.night = 4
	GameState.g.coins = 10
	await get_tree().process_frame
	if not j._label().begins_with("Tip jar: 0 of 25"):
		return "an empty tip jar says '%s'" % j._label()
	j.begin(p)
	if j.state != "":
		return "an empty tip jar can be smashed"
	j.toss(7, j.global_position + Vector3(2, 0.3, 1))
	await _until(func(): return j._flights.is_empty(), 6.0)
	if TipJar._in() != 7 or j.shown != 7.0:
		return "seven coins tossed: %d in the jar, %.0f to be seen" % [TipJar._in(), j.shown]
	var total := 0
	for i in TipJar.JARS.size():
		GameState.g.tipJar = {"n": int(TipJar.JARS[i][0]) + 3, "size": i, "due": 0}
		j._stand_jar()
		total += int(TipJar.JARS[i][0]) + 3
		j.begin(p)
		if j.state != "ready":
			return "a full jar (%d) cannot be smashed" % i
		for k in 1 + TipJar.SWEEPS:
			if not await _until(func(): return j.state == "wait" or j.state == "ready" and j._t >= TipJar.RAISE, 6.0):
				return "jar %d got stuck in '%s'" % [i, j.state]
			for c in j.loose:
				if c.p.y < -0.001 or c.p.y > 0.25 or not TipJar.ROOM.grow(0.002).has_point(Vector2(c.p.x, c.p.z)):
					return "a coin of jar %d came to lie at %s" % [i, c.p]
			j.press()
			await get_tree().process_frame
		if not await _until(func(): return j.state == "" and j.view.k == 0.0, 8.0):
			return "jar %d never ended ('%s')" % [i, j.state]
		if int(GameState.g.coins) != 10 + total:
			return "after jar %d: %d coins, not %d" % [i, GameState.g.coins, 10 + total]
		if int(GameState.g.tipJar.size) != mini(i + 1, 3) or TipJar._in() != 0 or int(GameState.g.tipJar.due) != 0:
			return "after jar %d the save says %s" % [i, GameState.g.tipJar]
		if p.still or p.hands.job != "":
			return "you are still held at the tip jar"
	GameState.g.tipJar.due = 11
	j._settle_up()
	j._settle_up()
	if int(GameState.g.coins) != 10 + total + 11:
		return "what was left on the counter was paid wrong"
	return ""


func _until(done: Callable, secs: float) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000)
	while not done.call():
		if Time.get_ticks_msec() > end:
			return false
		await get_tree().process_frame
	return true
