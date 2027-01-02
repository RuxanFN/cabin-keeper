extends Node
## `--check` for story_nights.gd: baking night (Tilly's recipe opens the counter, the cookies bring a second guest in), then the power cut (dinner, candles,
## the fire, Biscuit's scene, the lantern, Wren found and walked home) with the bed and the clock waiting for her; night 5's call and the talk at the police station the next
## day (story_phone.gd); nights 5 and 6 as ordinary nights after that; then night 7
## (lost_cat.gd: she slips out, the trail, the shed, one in each hand, home), the same night loaded again partway, and the night after it. run() returns "" or why it failed.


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
	if why == "":
		why = await _phone(gs, nf, player, inn)
	if why == "":
		why = await _plain(nf, sn)
	if why == "":
		why = await _lost(gs, nf, player, inn)
	if why == "":
		why = await _mend(inn)
	if why == "":
		why = await _case(gs, nf, player, inn)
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
	for i in 3:   # on a busy PC the 0.3 s were one long frame, and the story had not seen the new night yet
		await get_tree().process_frame


func _talk_out(gs: Guests) -> void:
	for i in 80:
		if gs.convo.opts != null:
			gs.convo.choose(0)
		gs.convo.advance()


func _seat(g: Guest) -> void:
	g.state = "sitting"
	g.visible = true


## The list, as far as story_phone.gd asks it (tutorial.gd).
class Slip extends RefCounted:
	var at: Node3D

	func outside() -> bool: return false
	func _player() -> Node3D: return at
	func in_town(_r: float) -> bool: return false
	func _car_at(): return null


## Night 5: the phone rings once somebody has eaten, again the next evening if nobody picks up, and never after the call. The day after, Moss waits at his desk, and the talk there ends it.
func _phone(gs: Guests, nf: NightFlow, player: Node3D, inn: Node3D) -> String:
	var sp := StoryPhone.new(inn)
	inn.add_child(sp)
	sp.mgr = gs
	var slip := Slip.new()
	slip.at = player
	var why := await _phone_run(gs, nf, player, inn, sp, slip)
	sp.free()
	return why


func _phone_run(gs: Guests, nf: NightFlow, player: Node3D, inn: Node3D, sp: StoryPhone, slip: Slip) -> String:
	for night in [5, 6]:   # rung and not answered, then the evening after
		GameState.n.open = false
		await _until(func(): return false, 0.2)   # a day in between
		await _open(nf, night)
		player.global_position = inn.to_global(Vector3(0.9, 0.1, 1.9))
		if gs.guests.any(func(g): return g.data.key == "detective"):
			return "Inspector Moss is a guest before he has rung"
		await _until(func(): return false, 6.0)
		if sp.ringing or not sp.rows(slip).is_empty():
			return "night %d: the phone rang before anybody had eaten" % night
		_seat(gs.guests[0])
		gs.guests[0].state = "fed"
		if not await _until(func(): return sp.ringing, 8.0) or sp.rows(slip).size() != 1 or sp.rows(slip)[0].done.call():
			return "night %d: a guest has eaten and the phone does not ring, or the list does not say so" % night
	var n := GameState.n
	GameState.g.keeper = "f"
	n.wood = 2
	n.sel = "wood"
	await _until(func(): return false, 1.0)
	sp.answer()
	if not await _until(func(): return gs.convo.on, 8.0) or not sp._off or sp._set.visible:
		return "picking up did not start the talk (handset off %s)" % sp._off
	if not JSON.stringify(StoryPhone.call_script()).contains("Ada's granddaughter"):
		return "Moss does not ask for Ada's granddaughter"
	_talk_out(gs)
	if gs.convo.on or not await _until(func(): return not GameState.ui_open and not sp._off, 8.0) or not sp._set.visible or sp._set.position.distance_to(StoryPhone.HOOK) > 0.001:
		return "after the call the handset is not back (off %s, ui %s)" % [sp._off, GameState.ui_open]
	if not await _until(func(): return player.hands.stow <= 0.0 and player.hands.held_key == "wood", 4.0):
		return "after the call your wood did not come back up (%s, %.2f)" % [player.hands.held_key, player.hands.stow]
	n.wood = 0
	await _until(func(): return false, 10.0)
	if sp.ringing or not sp.rows(slip).all(func(r): return r.done.call()) or JSON.parse_string(JSON.stringify(GameState.g)).moss != "rang":
		return "after the call it rang again, or the save does not know of it (%s)" % GameState.g.moss
	# the next day
	await _open(nf, 7)
	if gs.guests.any(func(g): return g.data.key == "detective"):
		return "Moss is a guest on the day he waits at the station"
	GameState.n.merge({"open": false, "day": 9.0}, true)
	var day := sp.rows(slip)
	if day.size() != 2 or day[1].done.call() or sp.ringing:
		return "the next day the list does not send you to the station (%d rows)" % day.size()
	var moss: Dictionary = TownFolk.everyone().filter(func(f): return f.key == "police_clerk")[0]
	var where := func() -> String: return TownFolk.where(moss, 12.5, func(_a, _b, _h): return 0.0).place
	if where.call() != "police_clerk":
		return "Moss went to lunch with you on your way (%s)" % where.call()
	GameState.g.keeper = "m"
	if not JSON.stringify(StoryPhone.visit_script()).contains("Ada's grandson"):
		return "Moss does not know Ada's grandson"
	if not StoryPhone.visit(gs) or not gs.convo.on:
		return "Moss did not talk to you at the station"
	_talk_out(gs)
	GameState.g.keeper = "f"
	if StoryPhone.stage() != "met" or GameState.ui_open or not sp.rows(slip).all(func(r): return r.done.call()) or where.call() == "police_clerk" or StoryPhone.visit(gs):
		return "after the talk: %s, ui %s, he is at %s" % [StoryPhone.stage(), GameState.ui_open, where.call()]
	await _until(func(): return false, 0.3)
	GameState.n.open = true
	_seat(gs.guests[0])
	gs.guests[0].state = "fed"
	await _until(func(): return false, 6.0)
	return "having met Moss, the phone rang again" if sp.ringing else ""


## Nights 5 and 6 have no story: nothing holds the clock, the bed or Biscuit.
## Night 10: everybody fed, she finds the bookcase, once; before that the book is stuck, and the bed waits for it.
func _case(gs: Guests, nf: NightFlow, player: Node3D, inn: Node3D) -> String:
	var lc := LostCat.new(inn)
	inn.add_child(lc)
	lc.mgr = gs
	lc.flow = nf
	var cell := Cellar.inst
	GameState.g.erase("wake")
	GameState.g["cellarFound"] = false
	GameState.g["caseShown"] = false
	var why := ""
	await _open(nf, 9)
	if LostTrail.case_due() or not LostTrail.case_shut():
		why = "case: night 9 opens it"
	await _open(nf, 10)
	var c := lc.cat()
	player.global_position = inn.to_global(Vector3(0.6, 0.1, 1.0))
	await _until(func(): return false, 5.0)
	if why == "" and lc._away != null:
		why = "case: the scene begins before anybody has eaten"
	for g in gs.guests:
		_seat(g)
		g.state = "fed"
		for k in g.needs:
			g.needs[k].done = true
	if why == "" and (not LostTrail.case_shut() or nf._bed_label() == "E: sleep"):
		why = "case: open before she found it, or the bed lets you miss it ('%s')" % nf._bed_label()
	if why == "" and not await _until(func(): return lc._away is CatCase and lc._away._cam != null, 12.0):
		why = "case: everybody had eaten and she never went to the bookcase"
	if why == "" and not await _until(func(): return lc._away == null or cell.hinge.rotation.x > 1.5, 30.0) or why == "" and lc._away == null:
		why = "case: the floor never opens"
	if why == "" and not await _until(func(): return lc._away == null, 20.0):
		why = "case: the scene does not end"
	if why == "" and (GameState.ui_open or not player.cam.current or not player.body.visible or not c.can_process() or c.has_meta("lost") or cell.hinge.rotation.x != 0.0 or cell.room.visible or LostTrail.case_shut()):
		why = "case: not all is as it was after the scene (ui %s, cat %s, hatch %.2f, shut %s)" % [GameState.ui_open, c.can_process(), cell.hinge.rotation.x, LostTrail.case_shut()]
	await _until(func(): return false, 5.0)
	if why == "" and lc._away != null:
		why = "case: the scene comes twice"
	lc.queue_free()
	return why


## The day of night 8: the gap is there, four nails close it, whatever the blows, and it stays closed.
func _mend(inn: Node3D) -> String:
	var fence := YardFence.new()
	inn.add_child(fence)
	if not await _until(func(): return fence.has_node(^"FenceMend"), 10.0):
		return "fence: nothing to mend it with"
	var f: FenceMend = fence.get_node(^"FenceMend")
	var slip := Slip.new()
	GameState.g.night = 8
	GameState.g["fenceMended"] = false
	GameState.g.learned.erase("how_fence")
	GameState.n = GameState.fresh_night()
	fence._process(0.0)
	var why := ""
	if fence.stretch != "snap" or f.use.label.call() == "" or f.rows(slip).size() != 1 or f.rows(slip)[0].done.call():
		why = "fence: no hole to mend the morning after (%s, '%s', %d rows)" % [fence.stretch, f.use.label.call(), f.rows(slip).size()]
	else:
		f.begin()
		var worst := ""
		var told := false
		var t := 0.0
		while f.busy and t < 90.0:
			t += get_process_delta_time()
			await get_tree().process_frame
			if f._cam == null:
				continue
			told = told or f._say != null
			if worst == "":
				worst = FpArm.wrong(f.arm)
				if worst != "":
					worst += " (nail %d, lift %.2f, %.2f s after the last)" % [f.at, f.lift(), f._end]
			if f._blow.is_empty() and f.lift() > (0.95 if f.at < 2 else 0.2):
				f.strike()
		if f.busy or not FenceMend.mended() or GameState.ui_open or fence.stretch != "whole" or not f.rows(slip)[0].done.call() or f.use.label.call() != "":
			why = "fence: not whole after the last nail (busy %s, mended %s, %s)" % [f.busy, FenceMend.mended(), fence.stretch]
		elif worst != "":
			why = "fence: " + worst
		elif f.log_.perfect < 2 or f.log_.weak < 2 or not told or HowTo.wanted("fence"):
			why = "fence: the blows are counted wrong, or how to do it was not told (%s, told %s)" % [f.log_, told]
	fence.queue_free()
	return why


func _plain(nf: NightFlow, sn: StoryNights) -> String:
	for night in [5, 6]:
		await _open(nf, night)
		await _until(func(): return false, 3.0)
		if GameState.n.is_empty() or GameState.n.get("clockHeld", false) or StoryNights.out_there() or LostCat.is_lost_night() or not sn.rows(null).is_empty() and not StoryNights.is_power_night():
			return "night %d is not an ordinary night (held %s, out %s)" % [night, GameState.n.get("clockHeld"), StoryNights.out_there()]
	return ""


func _lost(gs: Guests, nf: NightFlow, player: Node3D, inn: Node3D) -> String:
	var lc := LostCat.new(inn)
	inn.add_child(lc)
	lc.mgr = gs
	lc.flow = nf
	var why := await _lost_run(gs, nf, player, inn, lc)
	var c: Cat = lc.cat()
	if c.has_meta("lost"):
		lc._give_back()
	lc.free()
	GameState.g.kittens = 0
	for k in c.kittens.list:
		k.o.free()
	c.kittens.list.clear()
	c.place_cat()
	return why


## The night up to where she has slipped out.
func _slip_out(gs: Guests, nf: NightFlow, player: Node3D, inn: Node3D) -> String:
	await _open(nf, 7)
	var c: Cat = inn.get_node("Cat")
	if GameState.n.event != "clear" or LostCat.stage() != LostCat.Lost.NO or not c.can_process() or not nf.guests.guests.size() > 0:
		return "night 7 starts with event '%s', stage %d, Biscuit there: %s" % [GameState.n.event, LostCat.stage(), c.can_process()]
	player.global_position = inn.to_global(Vector3(0.6, 0.1, 1.0))
	await _until(func(): return false, 9.0)
	if LostCat.stage() != LostCat.Lost.NO:
		return "Biscuit slipped out before anybody opened the door"
	for g in gs.guests:
		_seat(g)
	await _until(func(): return false, 6.0)
	if LostCat.stage() != LostCat.Lost.NO:
		return "Biscuit slipped out before anybody had eaten"
	for g in gs.guests:
		g.state = "fed"
		for k in g.needs:
			g.needs[k].done = true
	if nf._bed_label() == "E: sleep":
		return "everybody has eaten and Biscuit is about to go, and the bed says '%s'" % nf._bed_label()
	c.pick_up()   # in your arms she stays
	await _until(func(): return false, 5.0)
	if LostCat.stage() != LostCat.Lost.NO:
		return "Biscuit vanished out of your arms"
	c.put_down()
	var lc := LostCat.inst
	if not await _until(func(): return lc._away != null and lc._away._cam != null, 12.0):
		return "everybody had eaten and Biscuit never ran away"
	if not GameState.ui_open or player.cam.current or c.can_process():
		return "the scene of Biscuit running away is not seen"
	if not await _until(func(): return lc._away._shot == 1 and lc._away._door.hinge.rotation.y > 0.5, 12.0) or c.position.distance_to(CatAway.TO_DOOR[-1]) > 0.8:
		return "in the scene Biscuit is at %s and the door is open %.2f" % [c.position, lc._away._door.hinge.rotation.y]
	if not await _until(func(): return lc._away == null, 25.0) or GameState.ui_open or not player.cam.current or lc._kit == null:
		return "the scene of Biscuit running away does not end"
	return ""


func _lost_run(gs: Guests, nf: NightFlow, player: Node3D, inn: Node3D, lc: LostCat) -> String:
	GameState.g.learned.erase("kitten")
	GameState.g.trust = 0.2
	GameState.g.kittens = 0
	var why := await _slip_out(gs, nf, player, inn)
	if why != "":
		return why
	var c: Cat = lc.cat()
	var t0: float = GameState.n.time
	NightClock.tick(5.0)
	nf.sleep()
	if GameState.n.time != t0 or not nf.cine.is_empty() or nf._bed_label() != "":
		return "with Biscuit out in the snow the clock ran %s, the bed says '%s'" % [GameState.n.time != t0, nf._bed_label()]
	if c.can_process() or c.usable.can_process() or c.global_position.distance_to(lc._shed.global_position) > 1.6 or lc._kit == null:
		return "Biscuit is not curled up in the shed (%.1f m from it)" % c.global_position.distance_to(lc._shed.global_position)
	# the trail: unbroken, from the porch steps to the shed's door, clear of the cabin and the pond, and through the gap in the fence
	var st := lc.steps()
	var last := inn.to_global(Vector3(2.0, 0, 5.4))
	var gap := INF
	for s in st:
		var p := Vector3(s[0], last.y, s[1])
		var at := inn.to_local(p)
		if p.distance_to(last) > (1.0 if last.z == inn.to_global(Vector3(2.0, 0, 5.4)).z else 0.4):
			return "the paw prints break off at %s" % at
		if absf(at.x) < 4.3 and at.z > -3.3 and at.z < 5.3 or pow((at.x + 0.3) / 3.8, 2) + pow((at.z + 9.6) / 2.45, 2) < 1.0:
			return "a paw print at %s is in the cabin or on the pond" % at
		gap = minf(gap, Vector2(at.x, at.z).distance_to(LostCat.FENCE_GAP))
		last = p
	var step := lc._shed.to_global(Vector3(-0.14, 0, 1.4))
	if Vector2(last.x - step.x, last.z - step.z).length() > 1.2 or gap > 0.5:
		return "the paw prints end %.1f m from the shed's door and miss the gap in the fence by %.1f m" % [Vector2(last.x - step.x, last.z - step.z).length(), gap]
	if lc._lamp.get_child(1).label.call() != "E: light":
		return "Ada's lantern is not offered"
	lc.take_lamp()
	var took := await _in_fist(player, "night 7")
	if took != "":
		return took
	# the shed
	lc.tuck()
	if LostCat.stage() != LostCat.Lost.OUT:
		return "you reached Biscuit through a shut door"
	player.global_position = lc._shed.to_global(Vector3(-0.2, 0.2, 2.2))
	lc.open_door()
	if not await _until(func(): return lc._hinge.rotation.y > LostCat.HINGE_OPEN - 0.01, 6.0) or not lc._shut.disabled:
		return "the shed's door did not open"
	why = _loads_clean(nf)
	if why != "":
		return why
	player.global_position = lc._shed.to_global(Vector3(-0.1, 0.1, 0.5))   # on the shed's own floor: this scene has no ground behind the cabin
	await _until(func(): return false, 1.0)
	lc.tuck()
	if LostCat.stage() != LostCat.Lost.HOME or not LostCat.tucked() or not await _until(func(): return lc._k >= 1.0, 6.0):
		return "they are not in your hands (stage %d, %.2f)" % [LostCat.stage(), lc._k]
	if Hands.cat_in_arms() != null or nf._bed_label() != "":
		return "on the way home the bed says '%s'" % nf._bed_label()
	GameState.g["hasAxe"] = true
	player.hands.select_slot("axe")
	await _until(func(): return false, 0.3)
	GameState.g["hasAxe"] = false
	if player.hands.held_key != "" or not player.hands._carry_light.visible:
		return "with one in each hand you hold '%s', and the lantern on your belt is lit: %s" % [player.hands.held_key, player.hands._carry_light.visible]
	for x in [c, lc._kit, lc._hands[0].arm, lc._hands[1].arm]:
		if x.global_position.distance_to(player.cam.global_position) > 1.1 or not x.is_visible_in_tree():
			return "%s is at %s in your hands, your eyes at %s, shown %s" % [x.name, x.global_position, player.cam.global_position, x.is_visible_in_tree()]
	# the inn is built again under them: still in your hands
	lc._night = {}
	await _until(func(): return false, 0.3)
	if LostCat.stage() != LostCat.Lost.HOME or lc._kit == null or lc._hands.size() != 2 or lc._k < 1.0:
		return "with the inn built again they are not in your hands"
	lc.set_down()
	player.global_position = inn.to_global(Vector3(0.3, 0.1, -0.2))
	if not await _until(func(): return LostCat.stage() == LostCat.Lost.DONE, 8.0):
		return "they were not set down at home"
	await _until(func(): return false, 0.5)
	if not c.can_process() or c.top_level or not c.visible or c.position.distance_to(lc._bed().p) > 0.8 or c.scale != Vector3.ONE:
		return "home again Biscuit is at %s, can move %s" % [c.position, c.can_process()]
	if int(GameState.g.kittens) != 1 or c.kittens.list.size() != 1 or not GameState.g.learned.get("kitten", false) or c.bond() < 2:
		return "home again there are %s kittens, %d on the floor, and the bond is %d" % [GameState.g.kittens, c.kittens.list.size(), c.bond()]
	if GameState.n.clockHeld or GameState.n.lantern or StoryNights.out_there():
		return "home again the night does not go on"
	if player.crouching or not lc._hands.is_empty() or c.aloft or c.kittens.list[0].rig.root.get_parent() != c.kittens.list[0].o:
		return "home again you kneel on (%s), or %d hands are still on them" % [player.crouching, lc._hands.size()]
	# loaded after that, the night is an ordinary one, with one kitten
	await _open(nf, 7)
	for g in gs.guests:
		_seat(g)
	player.look_at(player.global_position + (player.global_position - c.global_position) * Vector3(1, 0, 1))
	await _until(func(): return false, 10.0)
	if LostCat.is_lost_night() or LostCat.stage() != LostCat.Lost.NO or GameState.g.kittens != 1 or c.kittens.list.size() != 1 or not c.can_process():
		return "night 7 played again: stage %d, %d kittens" % [LostCat.stage(), c.kittens.list.size()]
	# loaded with her still out there: she is at home, and slips out again
	GameState.g.learned.erase("kitten")
	why = await _slip_out(gs, nf, player, inn)
	if why != "":
		return "the second time: " + why
	await _open(nf, 7)
	if LostCat.stage() != LostCat.Lost.NO or not c.can_process() or c.top_level or not c.inside() and c.position.length() > 6.0 or lc._kit != null or lc.door or not lc._lamp.visible:
		return "night 7 loaded partway: stage %d, Biscuit at %s, able to move %s" % [LostCat.stage(), c.position, c.can_process()]
	await _open(nf, 8)
	if lc._lamp != null or LostCat.is_lost_night():
		return "night 8 still looks for Biscuit"
	return ""


## What a save made now would hold: nothing of tonight, so that loading it starts the night over.
func _loads_clean(_nf: NightFlow) -> String:
	var kept: Dictionary = JSON.parse_string(JSON.stringify(GameState.g))
	if kept.learned.has("kitten") or int(kept.kittens) != 0 or kept.has("lost") or int(kept.night) != 7:
		return "a save partway through night 7 already holds its end (%s, %s kittens)" % [kept.learned, kept.kittens]
	return ""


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
	if not cc.dough_prompt()[0].begins_with("Put down"):
		return "with the tray in hand the counter says %s" % [cc.dough_prompt()]
	cc._use_dough()
	if not await _until(func(): return GameState.n.get("tray") == "counter" and cc._tray != null, 8.0) or not cc.dough_prompt()[0].begins_with("Cut"):
		return "the tray did not get onto the counter (%s, %s)" % [GameState.n.get("tray"), cc.dough_prompt()]
	if t.face.mood_of() != "sad" or not await _until(func(): return t.skin._sad > 0.9, 6.0):
		return "before her cookies Tilly looks %s, her mouth down %.2f" % [t.face.mood_of(), t.skin._sad]
	GameState.n.cookies = 6
	if not await _until(func(): return gs.guests.size() == 2, 3.0) or not gs.guests[1].needs.has("sweet"):
		return "the smell brought nobody in (%d guests)" % gs.guests.size()
	if not t.receive("cookie", {"tip": 1}) or not await _until(func(): return GameState.has_up("sugarcookie"), 3.0):
		return "Tilly's cookie did not land"
	if t.snack == null or not await _until(func(): return t.face.mood_of() in ["happy", "excited"] and t.skin._sad < 0.1, 8.0):
		return "with her cookie (in hand: %s) Tilly looks %s" % [t.snack != null, t.face.mood_of()]
	GameState.n.cookies = 0
	return ""


func _dark(gs: Guests, nf: NightFlow, sn: StoryNights, player: Node3D, inn: Node3D) -> String:
	await _open(nf, 4)
	if GameState.n.event != "blizzard" or sn.wren == null or is_finite(sn.wren.knock_at) or gs.guests.size() < 2:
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
	await _until(func(): return false, 0.3)
	if not sn._candles.all(func(c): return c[4].visible) or sn.rows(null)[0].at.call() != null:
		return "the candles to light have no gold edge, or a marker hangs over one"
	# with wood in your arms it goes down before the matches come up, and comes back after
	var h: Hands = player.hands
	GameState.n.wood = 2
	GameState.n.sel = "wood"
	if not await _until(func(): return h.held_key == "wood" and h._swap >= 1.0, 5.0):
		return "the wood is not in hand (%s)" % h.held_key
	sn.light(0)
	var strike: MatchStrike = h.view_root().get_children().filter(func(c): return c is MatchStrike)[0]
	while is_instance_valid(strike) and strike._t < MatchStrike.END - 0.1:
		if strike._t > 0.1 and h._stowed < 0.99 or strike._t <= 0.0 and strike._box.position.y > MatchStrike.BOX_LOW.y + 0.001:
			return "three arms: at %.2f s of the strike your wood is %.2f lowered" % [strike._t, h._stowed]
		await get_tree().process_frame
	if not await _until(func(): return sn._candles[0][3] and not sn._busy and h.stow <= 0.0, 5.0) or h.held_key != "wood" or sn._candles[0][4].visible:
		return "after the match your wood is not up again (%s, %.2f), or the lit candle still has its edge" % [h.held_key, h.stow]
	GameState.n.wood = 0
	for i in [1, 2]:
		sn.light(i)
		if not await _until(func(): return sn._candles[i][3] and not sn._busy, 20.0):
			return "candle %d did not light" % i
	GameState.n.fire = 80.0
	if not await _until(func(): return StoryNights.stage() == StoryNights.Dark.LOST, 40.0) or GameState.ui_open or not player.cam.current:
		return "Biscuit's scene did not hand the keeper back (stage %d, ui %s)" % [StoryNights.stage(), GameState.ui_open]
	sn.take_lamp()
	var took := await _in_fist(player, "night 4")
	if took != "":
		return took
	if StoryNights.WREN_AT.distance_to(StoryNights.TRAIL[0]) < 20.0 or absf(StoryNights.WREN_AT.x - DriveLane.cx(StoryNights.WREN_AT.z)) > DriveLane.DW / 2.0:
		return "Wren is not far down the road (%s)" % StoryNights.WREN_AT
	await _until(func(): return false, 2.0)
	if _lantern(sn) != "":
		return "standing, " + _lantern(sn)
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
	var held := [""]
	if not await _until(func():
			player.global_position = inn.to_global(sn.wren.position + Vector3(1.5, 0.2, 0))
			if held[0] == "" and sn.wren.state == "lost":
				held[0] = _lantern(sn)
			return sn.wren.state != "lost" or held[0] != "", 90.0):
		return "Wren never reached the door (at %s)" % sn.wren.position
	if held[0] != "":
		return "walking, " + held[0]
	_seat(sn.wren)
	if not await _until(func(): return StoryNights.stage() == StoryNights.Dark.DONE, 5.0) or GameState.n.clockHeld or GameState.n.lantern or StoryNights.out_there():
		return "with Wren by the fire the night did not go on (stage %d)" % StoryNights.stage()
	if NightEvents.power_on() or nf.can_sleep():
		return "Wren only sat down, and the power is %s, the bed %s" % [NightEvents.power_on(), nf._bed_label()]
	sn.wren.state = "asleep"
	o.state = "asleep"   # his own wish seen to
	if not await _until(func(): return NightEvents.power_on(), 12.0):
		return "Wren is asleep and the power never came back"
	if not nf.can_sleep():
		return "all fed, and the bed says '%s'" % nf._bed_label()
	return ""


## m from your fist to the lantern's bail, as both are drawn, or -1 while no hand is on it.
func _bail_gap(h: Hands) -> float:
	var l: Node3D = null
	var arm: Node3D = null
	for m in get_tree().get_nodes_in_group("hand_move"):
		if m is HandMove and m._s == 1 and m.model.find_child("LanternBail*", true, false):
			l = m.model
			arm = m.arm
	if l == null and h.held_key == "lantern" and h.held:
		l = h.held.get_node("LanternRing").get_child(0)
		arm = h._held_arms()[0]
	return -1.0 if l == null else (arm.global_transform * (arm.get_meta("cup") as Vector3)).distance_to(l.global_transform * Vector3(0, Hands.BAIL, 0))


## Ada's lantern in your fist from the moment it closes on it: up from the floor, a turn and a look down, put away and taken out again, set down and taken up. "" or how far the two came apart.
func _in_fist(player: Node3D, night: String) -> String:
	var h: Hands = player.hands
	var worst := [0.0, "", 0]
	var look := func(part: String):
		var d := _bail_gap(h)
		if d >= 0.0:
			worst[2] += 1
			if d > worst[0]:
				worst[0] = d
				worst[1] = part
	if not await _until(func():
			look.call("on the way up")
			return GameState.n.get("lantern", false), 20.0):
		return "the lantern was not taken"
	var pitch: float = player.cam.rotation.x
	var yaw := player.rotation.y
	for part in [["just up", 1.5], ["looking down", 2.0], ["turning", 2.0], ["away", 1.5], ["out again", 2.0]]:
		if part[0] == "looking down":
			player.cam.rotation.x = -1.0
		elif part[0] == "away":
			h.toggle_hands()
		elif part[0] == "out again":
			h.toggle_hands()
		await _until(func():
			if part[0] == "turning":
				player.rotation.y += get_process_delta_time() * 1.5
			look.call(part[0])
			return false, part[1])
		if part[0] == "away" and (h.held_key == "lantern" or not h._held_arms().is_empty()):
			return "%s: the lantern is put away and an arm is still out" % night
	# set down with G, and up again with E: the same hold
	player.cam.rotation.x = -0.9
	player.rotation.y = yaw
	if LanternDown.inst == null:
		player.get_parent().add_child(LanternDown.new())
	await _until(func(): return LanternDown.spot() != null, 3.0)
	if not LanternDown.inst.put_down():
		return "%s: the lantern cannot be set down" % night
	await _until(func(): return HandMove.running == 0 and not GameState.n.lantern, 3.0)
	await _until(func(): return false, 0.5)
	LanternDown.inst.take()
	await _until(func():
		look.call("up again after G")
		return GameState.n.lantern, 5.0)
	await _until(func():
		look.call("held after G")
		return false, 1.5)
	player.cam.rotation.x = pitch
	print("%s: fist to bail %.3f m at most (%s), %d frames" % [night, worst[0], worst[1], worst[2]])
	if h.held_key != "lantern" or player.crouching or worst[2] < 40:
		return "%s: after the lantern you hold '%s', crouching %s, %d frames seen" % [night, h.held_key, player.crouching, worst[2]]
	return "" if worst[0] < 0.04 else "%s: the fist is %.2f m from the lantern's bail, %s" % [night, worst[0], worst[1]]


## Wren's lantern hangs from the right fist, before the body and off the ground. "" or what is wrong.
func _lantern(sn: StoryNights) -> String:
	var w := sn.wren
	var fist: Vector3 = sn.to_local((w.elbows[1] as Node3D).to_global(w.hand_offs[1]))
	var off := (sn._glow.position - w.position).rotated(Vector3.UP, -w.rotation.y)
	if (sn._glow.position - Vector3(0, StoryNights.LANTERN_TOP, 0)).distance_to(fist) > 0.06 or off.z < 0.12 or off.y < 0.2 or off.y > 0.9:
		return "Wren's lantern is at %s from the feet, %.2f m from the fist" % [off, sn._glow.position.distance_to(fist)]
	return ""
