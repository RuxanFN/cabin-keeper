extends Node
## `--check` for the harsh blizzard: squalls come and go and the car's grip follows the weather, the cold freezes and slows you only in a blizzard and lets go
## indoors, the storm throws the door open, and the lost traveler (storm_lost.gd) can be walked home by both ways or lost to the patrol. run() returns "" or why it failed.


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	var keep_g: Dictionary = GameState.g
	var keep_n: Dictionary = GameState.n
	var was := player.global_transform
	GameState.g = GameState.fresh_game()
	GameState.g.tutDone = true
	GameState.g.up = {"cot": 1, "loft": 1, "bench": 1}
	GameState.n = GameState.fresh_night()
	var gs := Guests.new(inn, false)
	host.add_child(gs)
	var nf := NightFlow.new()
	nf.inn = inn
	nf.player = player
	nf.guests = gs
	host.add_child(nf)
	var sn := StoryNights.new(inn)
	inn.add_child(sn)
	sn.mgr = gs   # these test ones are not in the groups they look in
	sn.flow = nf
	var sl := StormLost.new(inn)
	inn.add_child(sl)
	sl.mgr = gs
	for i in 3:   # NightFlow starts a night of its own, deferred
		await get_tree().process_frame
	var why := _squalls(inn)
	if why == "":
		why = await _cold(player, inn)
	Engine.time_scale = 4.0
	if why == "":
		why = await _door(nf, player, inn)
	for back in [false, true]:
		if why == "":
			why = await _rescue(gs, nf, sl, player, inn, back)
	if why == "":
		why = await _too_late(gs, nf, sl)
	Engine.time_scale = 1.0
	SkyLook.squall = 0.0
	sl.queue_free()
	sn.queue_free()
	gs.clear_guests()
	gs.queue_free()
	nf.queue_free()
	player.global_transform = was
	GameState.ui_open = false
	GameState.g = keep_g
	GameState.n = keep_n
	inn.get_node("Fire").set_door(false)
	inn.dress.refresh()
	queue_free()
	return why


func _until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while not cond.call():
		t += get_process_delta_time()
		if t > secs:
			return false
		await get_tree().process_frame
	return true


func _squalls(inn: Node3D) -> String:
	var snow := Snowfall.new()
	inn.add_child(snow)
	var span := func(ev: String) -> Array:
		GameState.n["event"] = ev
		var lo := 1.0
		var hi := 0.0
		var wind := 0.0
		for i in 900:   # 90 s: two squalls at least
			snow._process(0.1)
			if i > 100:
				lo = minf(lo, SkyLook.squall)
				hi = maxf(hi, SkyLook.squall)
				wind = maxf(wind, Snowfall.wind.length())
		return [lo, hi, wind]
	var storm: Array = span.call("blizzard")
	var windy: Array = span.call("wind")
	snow.free()
	if storm[0] > 0.0 or storm[1] < 1.0 or windy[1] > 0.0 or storm[2] < windy[2] * 1.2:
		return "squalls: a blizzard has %s, a windy night %s (least, most, wind)" % [storm, windy]
	return ""


func _cold(player: Node3D, inn: Node3D) -> String:
	var fire: Fire = inn.get_node("Fire")
	var n := GameState.n
	SkyLook.squall = 0.0
	SkyLook.sheltered = false
	var stay := func(ev: String, at: Vector3, from: float, secs: int) -> float:
		n["event"] = ev
		n["body"] = from
		player.global_position = inn.to_global(at)
		for i in secs:
			n["fire"] = 85.0
			fire.simulate(1.0)
		return Fire.frozen()
	var yard := Vector3(2.0, 0.1, 9.0)
	var soon: float = stay.call("blizzard", yard, 75.0, 20)
	var long: float = stay.call("blizzard", yard, 75.0, 120)
	n["cabin"] = 62.0
	var home: float = stay.call("blizzard", Vector3(0.4, 0.1, 0.5), 0.0, 60)
	var calm: float = stay.call("", yard, 75.0, 200)
	SkyLook.sheltered = true
	var car: float = stay.call("blizzard", yard, 10.0, 20)
	SkyLook.sheltered = false
	if soon > 0.05 or long < 0.95 or home > 0.1 or calm > 0.0 or car > 0.1:
		return "freezing: 20 s out %.2f, 120 s %.2f, a minute by the fire %.2f, a calm night %.2f, in the car %.2f" % [soon, long, home, calm, car]
	n["event"] = ""
	return ""


func _night(nf: NightFlow, night := 12) -> void:
	GameState.g.night = night
	GameState.g.plan = {"night": night, "event": "blizzard", "challenge": null}
	nf.start_night(true)
	GameState.n.merge({"open": true, "day": 20.0, "live": true, "body": 75.0}, true)
	for i in 3:
		await get_tree().process_frame


func _door(nf: NightFlow, player: Node3D, inn: Node3D) -> String:
	await _night(nf)
	var n := GameState.n
	player.global_position = inn.to_global(Vector3(0.4, 0.1, 0.5))
	inn.get_node("Fire").set_door(false)
	nf._door_in = 0.0
	SkyLook.squall = 0.0
	nf._storm_door(0.1)
	if n.doorOpen:
		return "the door blew open between squalls"
	SkyLook.squall = 1.0
	nf._storm_door(0.1)
	if not n.doorOpen:
		return "a squall did not throw the door open (sign open %s, drift %s, next in %.1f, %.1f m off, cinematic %s)" % [n.open, n.get("drift"), nf._door_in, player.global_position.distance_to(inn.global_position), nf.cine]
	inn.get_node("Fire").set_door(false)
	nf._storm_door(0.1)
	SkyLook.squall = 0.0
	return "the door blew open twice running" if n.doorOpen else ""


## Up to the traveler standing lost out there.
func _lose_one(gs: Guests, nf: NightFlow, sl: StormLost, back: bool) -> String:
	await _night(nf)
	nf._door_in = INF
	GameState.n.outage = {"at": INF, "out": false, "done": false}
	GameState.n.time = 21.0
	if not await _until(func(): return StormLost.stage() != StormLost.Lost.NO, 5.0) or sl.who == null:
		return "nobody was picked to get lost (stage %d, %d guests)" % [StormLost.stage(), gs.guests.size()]
	if gs.guests.size() < 2 or is_finite(sl.who.knock_at):
		return "the lost traveler is the only guest, or would knock all the same"
	sl.start(back)
	if gs._label(sl.who) != "E: call out" or nf._bed_label() != "" or not StoryNights.out_there():
		return "lost: the prompt is '%s', the bed says '%s'" % [gs._label(sl.who), nf._bed_label()]
	return ""


func _rescue(gs: Guests, nf: NightFlow, sl: StormLost, player: Node3D, inn: Node3D, back: bool) -> String:
	var where := "behind the cabin" if back else "past the gate"
	var why := await _lose_one(gs, nf, sl, back)
	if why != "":
		return why
	var g := sl.who
	GameState.n["lantern"] = true
	gs.act(g)
	for i in 40:
		gs.convo.advance()
	var t0: float = GameState.n.time
	NightClock.tick(5.0)
	if StormLost.stage() != StormLost.Lost.HOME or gs.convo.on or GameState.n.time != t0:
		return "%s: finding them did not start the walk home (stage %d, talk %s)" % [where, StormLost.stage(), gs.convo.on]
	var stood := g.position
	player.global_position = inn.to_global(Vector3(2.0, 0.1, 5.0))
	await _until(func(): return false, 2.0)
	if g.position.distance_to(stood) > 0.5:
		return "%s: they walked on without your light" % where
	if not await _until(func():
			player.global_position = inn.to_global(g.position + Vector3(1.5, 0.2, 0))
			return g.state != "lost", 90.0):
		return "%s: they never reached the door (at %s)" % [where, g.position]
	if StormLost.out() or GameState.n.clockHeld or GameState.n.lantern or not g in gs.guests or not g.needs.has("cold") or g.position.distance_to(Vector3(2.0, 0.07, 4.35)) > 0.6:
		return "%s: at the door the night did not go on (stage %d, at %s)" % [where, StormLost.stage(), g.position]
	return ""


func _too_late(gs: Guests, nf: NightFlow, sl: StormLost) -> String:
	var why := await _lose_one(gs, nf, sl, false)
	if why != "":
		return why
	var count := gs.guests.size()
	sl.left = 0.5
	if not await _until(func(): return not StormLost.out(), 5.0) or gs.guests.size() != count - 1 or GameState.n.get("clockHeld", false):
		return "too late: the patrol did not take them (stage %d, %d guests of %d)" % [StormLost.stage(), gs.guests.size(), count]
	return ""
