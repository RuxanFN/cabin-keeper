extends Node
## `--check` for story_nights.gd: baking night (Tilly's recipe opens the counter, the cookies bring a second guest in), then the power cut (dinner, candles,
## the fire, Biscuit's scene, the lantern, Wren found and walked home) with the bed and the clock waiting for her. run() returns "" or why it failed.


var inn_: Node3D


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	var keep_g: Dictionary = GameState.g
	var keep_n: Dictionary = GameState.n
	var was := player.global_transform
	GameState.g = GameState.fresh_game()
	GameState.g.tutDone = true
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
	sn.mgr = gs   # these test ones are not in the groups it looks in
	sn.flow = nf
	Engine.time_scale = 4.0
	inn_ = inn
	var why := await _baking(gs, nf)
	if why == "":
		why = await _dark(gs, nf, sn, player, inn)
	Engine.time_scale = 1.0
	sn.queue_free()
	gs.clear_guests()
	gs.queue_free()
	nf.queue_free()
	player.global_transform = was
	GameState.ui_open = false
	GameState.g = keep_g
	GameState.n = keep_n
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


func _open(nf: NightFlow, night: int) -> void:
	GameState.g.night = night
	GameState.g.plan = null
	nf.start_night(true)
	GameState.n.merge({"open": true, "day": 20.0, "live": true}, true)
	await _until(func(): return false, 0.3)


func _talk_out(gs: Guests) -> void:
	for i in 80:
		if gs.convo.opts != null:
			gs.convo.choose(0)
		gs.convo.advance()


func _seat(g: Guest) -> void:
	g.state = "sitting"
	g.visible = true


func _baking(gs: Guests, nf: NightFlow) -> String:
	await _open(nf, 3)
	var t: Guest = gs.guests[0]
	if t.data.key != "tilly" or not t.needs.has("sweet") or GameState.n.event != "" or gs.available_seats().size() < 2 or not StoryNights.no_recipe():
		return "night 3 starts with %s, needs %s, event '%s', seats %s" % [t.data.key, t.needs.keys(), GameState.n.event, gs.available_seats()]
	_seat(t)
	gs.talk(t)
	_talk_out(gs)
	if gs.convo.on or StoryNights.no_recipe():
		return "Tilly's talk did not hand over the recipe (on %s)" % gs.convo.on
	if not await _until(func(): return GameState.n.get("tray") == "hand", 12.0):
		return "Tilly never handed over her tray (%s)" % GameState.n.get("tray")
	var cc := inn_.get_node("Cocoa") as Cocoa
	if not cc.dough_prompt()[0].begins_with("Set Tilly"):
		return "with the tray in hand the counter says %s" % [cc.dough_prompt()]
	cc._use_dough()
	if not await _until(func(): return GameState.n.get("tray") == "counter" and cc._tray != null, 8.0) or not cc.dough_prompt()[0].begins_with("Cut"):
		return "the tray did not get onto the counter (%s, %s)" % [GameState.n.get("tray"), cc.dough_prompt()]
	GameState.n.cookies = 6
	if not await _until(func(): return gs.guests.size() == 2, 3.0) or not gs.guests[1].needs.has("sweet"):
		return "the smell brought nobody in (%d guests)" % gs.guests.size()
	if not t.receive("cookie", {"tip": 1}) or not await _until(func(): return GameState.has_up("sugarcookie"), 3.0):
		return "Tilly's cookie did not land"
	GameState.n.cookies = 0
	return ""


func _dark(gs: Guests, nf: NightFlow, sn: StoryNights, player: Node3D, inn: Node3D) -> String:
	await _open(nf, 4)
	if GameState.n.event != "outage" or sn.wren == null or is_finite(sn.wren.knock_at) or gs.guests.size() < 2:
		return "night 4 starts with event '%s', Wren %s, %d guests" % [GameState.n.event, sn.wren, gs.guests.size()]
	player.global_position = inn.to_global(Vector3(0.6, 0.1, 1.0))
	var o: Guest = gs.guests.filter(func(g): return g != sn.wren)[0]
	_seat(o)
	if not o.needs.has("sweet"):
		return "night 4's guest does not want a cookie (%s)" % [o.needs.keys()]
	o.receive("soup", {"dish": "soup", "tier": "good", "ings": []})
	await _until(func(): return false, 12.0)
	if StoryNights.stage() != StoryNights.Dark.NO:
		return "the power went out before the cookie"
	if nf.can_sleep():
		return "the bed let you sleep with Wren still on the way"
	if not o.receive("cookie", {"tip": 1}):
		return "night 4's guest did not take the cookie"
	if not await _until(func(): return StoryNights.stage() == StoryNights.Dark.OUT, 20.0):
		return "the power never went out over the cookie"
	var t0: float = GameState.n.time
	NightClock.tick(5.0)
	if NightEvents.power_on() or GameState.n.time != t0 or nf._bed_label() != "" or not sn._candle_label(0).begins_with("E"):
		return "in the dark: power %s, clock ran %s, bed '%s', candle '%s'" % [NightEvents.power_on(), GameState.n.time != t0, nf._bed_label(), sn._candle_label(0)]
	nf.sleep()
	if not nf.cine.is_empty():
		return "the bed let you sleep with Wren out in the snow"
	for i in 3:
		sn.light(i)
		if not await _until(func(): return sn._candles[i][3] and not sn._busy, 20.0):
			return "candle %d did not light" % i
	GameState.n.fire = 80.0
	if not await _until(func(): return StoryNights.stage() == StoryNights.Dark.LOST, 40.0) or GameState.ui_open or not player.cam.current:
		return "Biscuit's scene did not hand the keeper back (stage %d, ui %s)" % [StoryNights.stage(), GameState.ui_open]
	sn.take_lamp()
	if not await _until(func(): return GameState.n.get("lantern", false), 20.0):
		return "the lantern was not taken"
	if gs._label(sn.wren) != "E: call out":
		return "lost Wren's prompt is '%s'" % gs._label(sn.wren)
	gs.act(sn.wren)
	_talk_out(gs)
	if StoryNights.stage() != StoryNights.Dark.HOME or gs.convo.on:
		return "finding Wren did not start the walk home"
	var stood := sn.wren.position
	player.global_position = inn.to_global(Vector3(2.0, 0.1, 5.0))
	await _until(func(): return false, 2.0)
	if sn.wren.position.distance_to(stood) > 0.5:
		return "Wren walked on without your light"
	if not await _until(func():
			player.global_position = inn.to_global(sn.wren.position + Vector3(1.5, 0.2, 0))
			return sn.wren.state != "lost", 90.0):
		return "Wren never reached the door (at %s)" % sn.wren.position
	_seat(sn.wren)
	if not await _until(func(): return StoryNights.stage() == StoryNights.Dark.DONE, 5.0) or GameState.n.clockHeld or GameState.n.lantern or StoryNights.out_there():
		return "with Wren by the fire the night did not go on (stage %d)" % StoryNights.stage()
	if NightEvents.power_on() or nf.can_sleep():
		return "Wren only sat down, and the power is %s, the bed %s" % [NightEvents.power_on(), nf._bed_label()]
	sn.wren.state = "asleep"
	if not await _until(func(): return NightEvents.power_on(), 12.0):
		return "Wren is asleep and the power never came back"
	if not nf.can_sleep():
		return "all fed, and the bed says '%s'" % nf._bed_label()
	return ""
