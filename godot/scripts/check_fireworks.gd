extends Node
## `-- --check --only fireworks`: rockets (fireworks.gd). Buying counts them, the box on the porch hands them out and takes them back, one is planted in the
## snow and nowhere else, each is used up once and only when lit, no kind of burst comes twice running, and a guest comes out, sees it, sits down again
## and tips. Called by main.gd; run() returns "" or why.

var _through := false


func run(host: Node, p: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	var g := GameState.g
	var n := GameState.n
	GameState.g = GameState.fresh_game()
	GameState.n = GameState.fresh_night()
	var f: Fireworks = Fireworks.inst
	var own := f == null   # the yard is mountain_inn.gd's: this scene has only the cabin
	if own:
		f = Fireworks.new()
		inn.add_child(f)
	var booths: Node3D = null
	if Potties.inst == null:   # their way out of the door and back is the guests'
		booths = Potties.new()
		inn.add_child(booths)
	var why := await _run(f, p, inn)
	Engine.time_scale = 1.0
	if booths:
		booths.queue_free()
	if own:
		f.queue_free()
	GameState.g = g
	GameState.n = n
	queue_free()
	return "the fireworks check broke off halfway" if why == "" and not _through else why


func _run(f: Fireworks, p: Node3D, inn: Node3D) -> String:
	for it: Dictionary in load("res://scripts/shop.gd").EAST.fire:
		if it.has("rockets") and int(it.price) > 8 * int(it.rockets):
			return "a box of rockets costs more than its rockets"
	await get_tree().process_frame
	if f._box_label() != "":
		return "an empty rocket box says '%s'" % f._box_label()
	GameState.g.rockets = 4
	p.global_position = inn.to_global(Vector3(0.9, 0.1, 4.6))
	await get_tree().process_frame
	f._use_box(p)
	if not await _until(func(): return f.held() == 3 and not f._moving and p.hands.held_key_now() == "rocket", 5.0):
		return "the box gave %d rockets, in hand '%s'" % [f.held(), p.hands.held_key_now()]
	if f.in_box() != 1:
		return "%d rockets left in the box, not 1" % f.in_box()
	# into the snow where you look (here: where the check says)
	var at := inn.to_global(Vector3(2.0, 0.0, 9.5))
	p.global_position = at + Vector3(0, 0.1, -1.6)
	GameState.n.event = "blizzard"
	f._aim = at
	f.plant()
	if f._moving:
		return "a rocket can be planted in a blizzard"
	GameState.n.event = ""
	f._aim = at
	f.plant()
	if not await _until(func(): return f.planted.size() == 1, 5.0):
		return "no rocket stands in the snow"
	if Fireworks.have() != 4 or f.held() != 2 or f.in_box() != 1:
		return "one planted: %d owned, %d in hand, %d in the box" % [Fireworks.have(), f.held(), f.in_box()]
	GameState.n.rocketHand = 0
	# a guest comes out for it
	var gs := Guests.new(inn, false)
	inn.get_parent().add_child(gs)
	var g := gs.add_guest(gs.generic_guest(), 0)
	g.needs = {"food": g.needs.food}
	g.visible = true
	g.state = "sitting"
	g.position = gs.seat(0).p
	g.pose_sit(true, gs.seat(0).h)
	var why := await _show(f, gs, g, p)
	gs.clear_guests()
	gs.queue_free()
	return why


func _show(f: Fireworks, gs: Guests, g: Guest, p: Node3D) -> String:
	f.call_out()
	if g.loo == null:
		return "nobody came out to see"
	Engine.time_scale = 4.0
	if not await _until(func(): return g.loo.ph == "watch", 12.0):
		return "the guest got stuck on the way out at %s (%s)" % [g.position, g.loo.ph]
	Engine.time_scale = 4.0
	var left: float = g.needs.food.t
	f.light(f.planted[0])
	f.light(f.planted[0])
	if Fireworks.have() != 3:
		return "lighting one rocket left %d of 4" % Fireworks.have()
	if not await _until(func(): return f.bursts.size() == 1, 8.0):
		return "the rocket never burst"
	var b: Dictionary = f.bursts[0]
	if b.node.global_position.y - p.global_position.y < 20.0:
		return "it burst only %.0f m up" % (b.node.global_position.y - p.global_position.y)
	var kinds := [f.last]
	for i in 12:
		f.burst(b.node.global_position)
		if f.last == kinds.back():
			return "two %s bursts running" % f.last
		kinds.append(f.last)
	if f._lights.filter(func(l): return l.visible).size() > Fireworks.LIGHTS:
		return "too many lights in the sky"
	if not await _until(func(): return f.bursts.is_empty() and f.sky.is_empty(), 8.0):
		return "the bursts never went out"
	if absf(g.needs.food.t - left) > 0.01:
		return "the guest lost patience while watching"
	GameState.g.rockets = 0
	GameState.g.night = 3
	if not await _until(func(): return g.loo == null, 20.0):
		return "the guest never sat down again (%s at %s)" % [g.loo.ph, g.position]
	if TipJar._in() != 2:
		return "the show put %d coins in the tip jar, not 2" % TipJar._in()
	_through = true
	return ""


func _until(done: Callable, secs: float) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000)
	while not done.call():
		if Time.get_ticks_msec() > end:
			return false
		await get_tree().process_frame
	return true
