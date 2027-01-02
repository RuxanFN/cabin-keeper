extends Node
## `--check` for port PR 9: the plan tables, then three nights back to back with events forced: a power cut (night 3, the
## bed), snow drifting against the door (night 4, the clock running out), a late traveler (night 5, the bed with the real
## cinematic), each ending in the morning tally and the ledger, the next night starting from its button. Then a save round
## trip. Called by main.gd after the sky-free checks; run() returns "" or why it failed.

var _inn: Node3D
var _player: Node3D
var _nf: NightFlow
var _gs: Guests
var ranks := 0   ## new names shown


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	_inn = inn
	_player = player
	var keep_g: Dictionary = GameState.g
	var keep_n: Dictionary = GameState.n
	GameState.g = GameState.fresh_game()
	GameState.g.up = {"cot": 1, "loft": 1}
	GameState.n = GameState.fresh_night()
	inn.dress.refresh()
	var why := _tables()
	if why == "":
		why = await _nights(host)
	if _gs:
		_gs.clear_guests()
		_gs.queue_free()
	if _nf:
		_nf.end_cine()
		_nf.queue_free()
	Engine.time_scale = 1.0
	GameState.ui_open = false
	GameState.g = keep_g
	GameState.n = keep_n
	inn.dress.refresh()
	queue_free()
	return why


func _tables() -> String:
	var p1 := NightEvents.make_plan(1)
	var p2 := NightEvents.make_plan(2)
	if p1.event != null or p1.challenge != null or p2.event != null or p2.challenge == null:
		return "nights 1 and 2 have no event; night 2 has a challenge (%s, %s)" % [p1, p2]
	var sol := NightEvents.make_plan(GameState.FINAL_NIGHT)
	if sol.event != "solstice" or sol.challenge != "needs" or NightEvents.make_plan(28).event != "reunion":
		return "the solstice and the weekly reunion are wrong"
	for i in 60:
		var p := NightEvents.make_plan(9)
		if p.event != null and not NightEvents.EVENTS.has(p.event) or not NightEvents.CHALLENGES.has(p.challenge):
			return "plan names an unknown event or challenge: %s" % p
	GameState.n.event = "blizzard"
	if Fire.storm() < 0.9 or NightSky.cloud() < 0.7:
		return "a blizzard should blow hard and cloud over (%s, %s)" % [Fire.storm(), NightSky.cloud()]
	GameState.n.event = "fog"
	if NightSky.cloud() < 0.3 or Fire.storm() > 0.45:
		return "fog should cloud the sky and keep the wind down"
	GameState.n.event = "clear"
	if NightSky.cloud() > 0.05:
		return "a clear night should have no cloud (%s)" % NightSky.cloud()
	GameState.n.event = ""
	if NightEvents.word(0.0, NightEvents.SNOW_WORDS) != "Light snow" or NightEvents.word(100.0, NightEvents.SNOW_WORDS) != "A real blizzard":
		return "snow words"
	return ""


func _frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


## Everyone fed and asleep, wishes met, so the tally has something to pay.
func _serve_all() -> void:
	for g in _gs.guests:
		g.state = "asleep"
		g.liked = true
		g.dish_key = g.data.likes
		g.seated_at = 10.0
		g.fed_at = 40.0
		g.warm_sum = 80.0
		g.warm_n = 1.0
		for k in g.needs:
			g.needs[k].done = true


func _start(night: int, event, challenge) -> String:
	GameState.g.night = night
	GameState.g.plan = {"night": night, "event": event, "challenge": challenge}
	_nf.start_night(true)
	await _frames()
	var n := GameState.n
	if not n.planned or n.event != (event if event else "") or n.challenge != (challenge if challenge else ""):
		return "night %d: the plan did not reach the night (%s / %s)" % [night, n.event, n.challenge]
	if n.open or _gs.guests.is_empty():
		return "night %d: should start closed with guests on the road" % night
	var t0: float = n.time
	NightClock.tick(5.0)
	if n.time != t0:
		return "night %d: the clock ran while the sign said Closed" % night
	var early := float(n.day) < 19.5 and not GameState.tut_active() and not _nf.skip_cine
	_nf.open_for_the_night()
	if early:   # flipped by day: the time-lapse runs the sky on into the night, then hands the keeper back
		if _nf._open_lapse.is_empty():
			return "night %d: flipping the sign by day played no time-lapse" % night
		var dark := 0.0   # as late as the sky got while it was seen
		for i in 200:
			if not _nf._open_lapse.is_empty():
				_nf._open_lapse_update(0.05)
				dark = maxf(dark, NightClock.hold if _nf._open_lapse else 0.0)
		if dark < 19.99:
			return "night %d: the time-lapse stopped at %.2f h, before the night" % [night, dark]
		if not _nf._open_lapse.is_empty() or float(n.day) != 20.0 or GameState.ui_open or NightClock.hold >= 0.0:
			return "night %d: the open time-lapse did not end at 8 PM with the keeper free (day %.2f)" % [night, n.day]
	n.day = 20.0
	n.live = true
	GameState.ui_open = false
	await _frames()
	return "" if n.open else "night %d: flipping the sign did not open the night" % night


## What the crosshair offers from `from`, looking at `to` (both in the inn's space).
func _looking(from: Vector3, to: Vector3) -> String:
	_player.global_position = _inn.to_global(from)
	_player.velocity = Vector3.ZERO
	var d: Vector3 = _inn.to_global(to) - (_player.global_position + Vector3.UP * _player.eye_now)
	_player.rotation.y = atan2(-d.x, -d.z)
	_player.cam.position = Vector3(0, _player.eye_now, 0)
	_player.cam.rotation = Vector3(atan2(d.y, Vector2(d.x, d.z).length()), 0, 0)
	_player._pick_target()
	return _player._target.label.call() if _player._target is Usable else ""


## Nothing is used through a wall or a window, the door works from both sides, and its sign is offered on its own board only, shut or open.
func _reach() -> String:
	var n := GameState.n
	var fire: Fire = _inn.get_node("Fire")
	var was_open: bool = n.open
	n.open = false
	fire.set_door(false)
	fire._door_swing.set_physics_process(false)   # by hand: a guest in the doorway would hold it open
	fire._door_swing.hinge.rotation.y = 0.0
	await get_tree().physics_frame
	var hearth := Vector3(0.2, 0.8, -2.45)
	if _looking(Vector3(0.2, 0.1, -0.9), hearth) == "":
		return "reach: the hearth cannot be used from in front of it"
	var got := _looking(Vector3(0.2, 0.1, -4.4), hearth)
	if got != "":
		return "reach: '%s' from behind the cabin's back wall" % got
	var sill := _inn.to_local(_inn.find_child("Decor_plantSmall", true, false).global_position)
	got = _looking(Vector3(-5.2, 0.1, 0.2), sill)
	if got != "" and not got.contains("frost"):
		return "reach: '%s' through the window" % got
	var low := Vector3(2.35, 0.55, 3.08)   # the door, clear of its sign
	for side in [["indoors", 1.5], ["the porch", 4.7]]:
		got = _looking(Vector3(2.0, 0.1, side[1]), low)
		if got != "E: open":
			return "reach: the shut door offers '%s' from %s" % [got, side[0]]
	var board := _inn.to_local(_nf._sign.global_position) + Vector3.DOWN * 0.145
	got = _looking(Vector3(2.0, 0.1, 4.7), board)
	if got != "E: open the cabin":
		return "reach: the sign on the shut door offers '%s'" % got
	fire.set_door(true)
	fire._door_swing.hinge.rotation.y = DoorSwing.OPEN
	await get_tree().physics_frame
	board = _inn.to_local(_nf._sign.global_position) + Vector3.DOWN * 0.145
	for from in [Vector3(2.0, 0.1, 4.2), Vector3(2.2, 0.1, 3.4)]:   # the porch, the doorway
		for at in [[board, "E: open the cabin"], [board + Vector3.DOWN * 0.5, "E: close"], [board + Vector3.UP * 0.6, "E: close"], [low, "E: close"]]:
			got = _looking(from, at[0])
			if got != at[1]:
				return "reach: from %s the open door offers '%s' at %s, not '%s'" % [from, got, at[0], at[1]]
	_player.global_position = _inn.to_global(Vector3(-2.0, 0.1, 0.0))   # left open, and nobody at it: it shuts by itself
	for s in [[DoorSwing.AFTER - 1.0, true], [2.0, false]]:
		for i in int(s[0] * 10.0):
			fire._door_swing._physics_process(0.1)
		if n.doorOpen != s[1] or fire._door_swing.keeper_open != s[1]:
			return "reach: the cabin's door left open is %s %.0f s on" % ["open" if n.doorOpen else "shut", DoorSwing.AFTER + 1.0]
	fire.set_door(false)
	fire._door_swing.set_physics_process(true)
	n.open = was_open
	return ""


func _nights(host: Node) -> String:
	_gs = Guests.new(_inn, false)
	host.add_child(_gs)
	_nf = NightFlow.new()
	_nf.inn = _inn
	_nf.player = _player
	_nf.guests = _gs
	host.add_child(_nf)
	await _frames()
	if _nf._sign == null or _inn.find_child("OpenSign", true, false) == null:
		return "the door sign is not on the door"
	Engine.time_scale = 4.0
	var coins0: int = GameState.g.coins
	# ---- night 3: a power cut, the challenge "warm" (the fire never dropped), ending in bed
	var why := await _start(3, "outage", "warm")
	if why != "":
		return why
	var n := GameState.n
	if _nf.can_sleep() or _nf._bed_label() == "E: sleep":
		return "night 3: the bed should say not yet while guests are waiting and it is early"
	why = await _reach()
	if why != "":
		return why
	n.time = 175.0
	await _frames()
	if not n.outage.out or NightEvents.power_on() or _nf._bulbs.is_empty() or _nf._bulbs[0][0].emission_energy_multiplier != 0.0:
		return "night 3: the power cut did not darken the string lights (%s)" % n.get("outage")
	var cold := 0
	for g in _gs.guests:
		if g.state == "sitting" or g.state == "fed":
			cold += 1 if g.needs.has("cold") else 0
	n.time = 355.0
	await _frames()
	if n.outage.out or not NightEvents.power_on() or _nf._bulbs[0][0].emission_energy_multiplier == 0.0:
		return "night 3: the lights should come back before dawn"
	_serve_all()
	var last: Guest = _gs.guests[0]   # fed is not enough: no bed while somebody up still hopes for something
	last.state = "fed"
	last.needs["cocoa"] = {"t": 50.0, "max": 50.0, "done": false, "failed": false}
	if _nf.can_sleep() or not _nf.still_to_do().ends_with("still has a wish"):
		return "night 3: a fed guest still wants cocoa and the bed says '%s'" % _nf.still_to_do()
	last.needs.cocoa.failed = true
	if not _nf.can_sleep():
		return "night 3: a wish nobody can meet any more keeps you up ('%s')" % _nf.still_to_do()
	last.state = "asleep"
	_nf.skip_cine = true
	var served := _gs.guests.size()
	var guests_before: int = GameState.g.guestsServed
	_nf.ask_sleep()   # the bed asks first: Esc leaves you up, "Go to bed" ends the night
	if _nf._ask == null or not GameState.ui_open or n.get("over", false):
		return "night 3: the bed did not ask first"
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	_nf._unhandled_input(esc)
	if _nf._ask or GameState.ui_open or n.get("over", false):
		return "night 3: Esc did not leave the keeper up"
	_nf.ask_sleep()
	_nf._ask.find_children("*", "MenuBtn", true, false)[0].pressed.emit()
	await _frames()
	_past_rank()
	why = _morning_ok(3, served, guests_before)
	if why != "" or int(_nf.tally.earned) <= 10 or GameState.n.bonusWon != 10:
		return why if why != "" else "night 3: the warm challenge should pay its 10 coin bonus (earned %s, bonus %s)" % [_nf.tally.earned, GameState.n.bonusWon]
	if GameState.g.coins <= coins0:
		return "night 3: the tips were not paid"
	# ---- night 4: snow drifts against the door, the clock runs out (no bed), the challenge "pets" is missed
	_nf.next_night()
	await _frames()
	if GameState.g.night != 4:
		return "the next night did not start (%s)" % GameState.g.night
	why = await _start(4, "drift", "pets")
	if why != "":
		return why
	n = GameState.n
	n.driftAt = 5.0
	n.time = 6.0
	await _frames()
	if float(n.drift) != 4.0 or not _nf._drift.visible:
		return "night 4: the drift did not pile against the door (%s)" % n.drift
	for i in 4:
		_nf.dig_drift(1)
	await _frames()
	if float(n.drift) != 0.0:
		return "night 4: four scoops should clear the drift"
	n.time = GameState.NIGHT_LEN - 0.3
	n.open = true
	GameState.g.shelves = ["oats"]   # a first night's bare pantry, and dawn comes before bed
	_serve_all()
	served = _gs.guests.size()
	guests_before = GameState.g.guestsServed
	await get_tree().create_timer(0.6).timeout   # the clock runs out by itself and `dawn` ends the night
	_past_rank()
	if not n.over or not _nf.morning.visible:
		return "night 4: the clock ran out but the morning did not open (over %s)" % n.over
	if GameState.g.shelves != null:
		return "night 4: dawn left the pantry with only %s" % [GameState.g.shelves]
	why = _morning_ok(4, served, guests_before)
	if why != "" or GameState.n.bonusWon != 0:
		return why if why != "" else "night 4: nobody petted the cat, so no bonus"
	# ---- night 5: a late traveler, ending in bed with the real cinematic
	_nf.next_night()
	await _frames()
	_nf.skip_cine = false
	why = await _start(5, "late", "needs")
	if why != "":
		return why
	n = GameState.n
	var count := _gs.guests.size()
	var free := _gs.available_seats().size() > count
	n.time = 175.0
	await _frames()
	if free and _gs.guests.size() != count + 1:
		return "night 5: the late traveler did not come (%d guests, was %d)" % [_gs.guests.size(), count]
	n.time = 200.0
	_serve_all()
	served = _gs.guests.size()
	guests_before = GameState.g.guestsServed
	var bed: MeshInstance3D = _nf._bed_node()
	var whole := bed.mesh
	var decor := get_tree().get_first_node_in_group("decor") as Decor
	decor.state().sel.merge({"fabric": "plaid", "furn": "honey"}, true)   # bought finishes are another kind of material
	decor.apply()
	var cat := get_tree().get_first_node_in_group("cat") as Cat   # asleep where you will lie
	cat.place_cat()
	cat.spot = "bed"
	cat.position = cat.spots().bed.p
	_nf.sleep()
	await _frames()
	if _nf.cine.is_empty() or not _nf._cam.current:
		return "night 5: the bed did not start the cinematic"
	var climb: BedClimb = _nf.bed
	if climb == null:
		return "night 5: you did not get into the bed"
	var throw_mat := climb._throw.material_override as ShaderMaterial if climb._throw else null
	if throw_mat == null or throw_mat.get_shader_parameter("pat") != DecorData.PATS.plaid or not bed.get_surface_override_material(0) is ShaderMaterial:
		return "night 5: getting into bed, the plaid throw or the honey wood was lost"
	var held := false
	var moved := false
	var t := 0.0
	while not _nf.morning.visible and t < 60.0:
		_past_rank()
		await get_tree().process_frame
		t += get_process_delta_time()
		if is_instance_valid(climb):
			moved = moved or cat.hop.is_empty() and cat.pose == "sleep" and cat.position.z > 1.0
			for a in climb._arms:
				held = held or a.visible
				if FpArm.palm_up(a):
					return "night 5: a hand turned palm up, getting into bed"
		if _nf.cine.get("cut", 0) == 1 and NightClock.hold < 20.0:
			return "night 5: the sky hour did not move during the time-lapse"
	if not moved:
		return "night 5: Biscuit did not curl up at the foot of the bed (%s at %s)" % [cat.pose, cat.position]
	if not held or bed.mesh != whole or is_instance_valid(climb):
		return "night 5: the bed was not put back as it was (hands on the quilt: %s)" % held
	decor.state().sel.clear()
	decor.apply()
	if not _nf.morning.visible:
		return "night 5: the cinematic never reached the morning"
	var eye := _nf._cam.global_transform
	var spot: Vector3 = _nf.inn.to_local(eye.origin)
	if spot.z < 6.0 or absf(spot.x) > 4.0 or (-eye.basis.z).dot((_nf.inn.to_global(NightFlow.CINE_FRONT) - eye.origin).normalized()) < 0.95:
		return "night 5: the morning should look at the front of the cabin (from %s)" % spot
	if NightClock.hold < NightFlow.H_END - 0.05:   # 5 AM: the next day starts there
		return "night 5: the morning should be at dawn (%s)" % NightClock.hold
	why = _morning_ok(5, served, guests_before)
	if why != "":
		return why
	if GameState.n.bonusWon != 12:
		return "night 5: every wish was granted, so the needs bonus should pay (%s)" % GameState.n.bonusWon
	if ranks != int(GameState.g.rank) or ranks == 0:
		return "three nights brought %d new names, the save says %s" % [ranks, GameState.g.rank]
	# ---- the save round trip with all three nights in it
	var g := GameState.g
	var expect := {"night": g.night, "coins": g.coins, "guests": g.guestsServed, "reviews": g.reviews.size(), "plan": g.plan.night, "journal": g.journal.size(), "trust": g.trust}
	GameState.save_game()
	GameState.g = {}
	if not GameState.load_game():
		return "the save did not load back"
	g = GameState.g
	if g.night != expect.night or g.coins != expect.coins or g.guestsServed != expect.guests or g.reviews.size() != expect.reviews \
			or int(g.plan.night) != expect.plan or g.journal.size() != expect.journal or not is_equal_approx(g.trust, expect.trust):
		return "the save came back different: night %s coins %s plan %s" % [g.night, g.coins, g.plan]
	if g.night != 5 or g.reviews.is_empty() or g.coins <= 0:
		return "three nights should have left their mark (night %s, %d reviews, %s coins)" % [g.night, g.reviews.size(), g.coins]
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.save_path))
	if Guests.returning({"key": "x", "pref": null}).has("pref") or Guests.returning({"key": "x", "pref": "warm"}).pref != "warm":
		return "a regular saved without a seat preference should come back to pick one, and one with it should keep it"
	# ---- the next night from the button
	_nf.morning.buttons[0].pressed.emit()
	await _frames()
	if GameState.g.night != 6 or GameState.n.get("morningDone", false) or _nf.rise == null or _player.cam.current or _nf.morning.visible:
		return "the morning's button did not wake you in bed on night 6 (current %s)" % _player.cam.current
	# the day goes by: the sky starts from the morning it left (not a jump to the afternoon), then hands back to the clock
	if NightClock.hold < NightClock.WAKE - 0.01 or NightClock.hold > NightClock.WAKE + 0.5:   # 5 AM, never back to the afternoon
		return "the day after the ledger should start from the morning (hour %s)" % NightClock.hold
	var up_in := 0.0
	while _nf.rise and up_in < 20.0:
		await get_tree().process_frame
		up_in += get_process_delta_time()
		if _nf.rise and _nf.rise._arms.any(func(a): return FpArm.palm_up(a)):
			return "a hand turned palm up, getting out of bed"
	var stood := _player.global_position
	await get_tree().create_timer(maxf(0.5, _nf.DAY_LAPSE + 0.5 - up_in)).timeout
	if _nf.rise or not _player.cam.current or GameState.ui_open or bed.mesh != whole or Film.cine:
		return "getting up did not hand over cleanly (current %s, menu %s)" % [_player.cam.current, GameState.ui_open]
	if _player.global_position.distance_to(stood) > 0.1 or _nf.inn.to_local(stood).distance_to(NightFlow.BED_AT) > 2.0:
		return "you got up somewhere you cannot stand (%s, then %s)" % [stood, _player.global_position]
	if NightClock.hold >= 0.0 or absf(NightClock.sky_hour() - float(GameState.n.day)) > 0.01:
		return "the day's time-lapse did not hand back to the clock (hold %s, hour %.2f, day %.2f)" % [NightClock.hold, NightClock.sky_hour(), GameState.n.day]
	why = await _mid_night()
	if why != "":
		return why
	# ---- Esc: past the night to the ledger, and out of bed
	GameState.n.over = false
	GameState.n.morningDone = false   # _mid_night left it on
	_nf.end_night(true)
	await _frames()
	_nf.skip()
	var gone := 0.0
	while not _nf.morning.visible and gone < 4.0:
		_past_rank()
		await get_tree().process_frame
		gone += get_process_delta_time()
	if not _nf.morning.visible or _nf.bed or bed.mesh != whole:
		return "Esc did not skip the night to the ledger"
	_nf.next_night()
	await _frames()
	_nf.skip()
	if _nf.rise or not _player.cam.current or GameState.ui_open:
		return "Esc did not get you out of bed"
	print("night flow check ok: 3 nights, %d coins, %d reviews, plan for night %d is %s" % [GameState.g.coins, GameState.g.reviews.size(), GameState.g.plan.night, GameState.g.plan.event])
	return ""


## Saved at 2 AM and loaded again: the same night, the same hour, the guests where they were (night_save.gd).
func _mid_night() -> String:
	var why := await _start(7, "fog", "needs")
	if why != "":
		return why
	var n := GameState.n
	n.time = 240.0
	n.wood = 3
	n.fire = 61.5
	n.neverFilled = INF
	GameState.g.hasAxe = true
	_gs.now = 200.0
	while _gs.guests.size() < 2:
		_gs.add_guest(_gs._pick_guests()[0][0], _gs.guests.size())
	var states := ["asleep", "sitting"]
	for i in _gs.guests.size():
		_gs.guests[i].state = states[i] if i < 2 else "none"
		_gs.guests[i].knock_at = 300.0
	_gs.guests[1].seated_at = 150.0
	var names: Array = _gs.guests.map(func(x): return x.data.name)
	if NightSave.blocked(get_tree()):
		return "a quiet night at 2 AM cannot be saved"
	GameState.save_game()
	GameState.n = {}
	GameState.night = {}
	_gs.clear_guests()
	if not GameState.load_game():
		return "the night's save did not load"
	GameState.begin_night()
	n = GameState.n
	if n.get("time") != 240.0 or n.get("wood") != 3 or n.get("fire") != 61.5 or n.get("neverFilled") != INF or n.get("event") != "fog" or not n.get("saved") is Dictionary:
		return "the night came back at %s with %s wood, fire %s, %s" % [n.get("time"), n.get("wood"), n.get("fire"), n.get("event")]
	var saved: Dictionary = n.saved
	n.erase("saved")
	NightSave.seat(_gs, saved)
	await _frames()
	if _gs.guests.map(func(x): return x.data.name) != names or _gs.guests[0].state != "asleep" or _gs.guests[1].state != "sitting" or _gs.guests[1].seated_at != 150.0 or not _gs.guests[1].visible:
		return "the guests came back as %s" % [_gs.guests.map(func(x): return [x.data.name, x.state])]
	n.morningDone = true   # the ledger is up: the night is over, and the save must not bring it back
	GameState.save_game()
	if not GameState.night.is_empty():
		return "a night that is over stayed in the save"
	# the next morning the tools are back where they live
	GameState.g.hasShovel = true
	CarTrunk.items().append("rod")
	ToolSpots.tidy()
	if GameState.g.hasAxe or GameState.g.hasShovel or CarTrunk.away("rod"):
		return "the tools were not put back for the morning"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.save_path))
	return ""


## The cabin has a new name: every one the night brought is shown, a press to its end and a press on, and then the ledger.
func _past_rank() -> void:
	if _nf.rank_up.visible:
		ranks += _nf.tally.ups.size()
		for r in _nf.tally.ups:
			_nf.rank_up.press()
			_nf.rank_up.press()


## The morning screen is up with the ledger for `night`: a row per guest, the tips paid, the forecast for the next night.
func _morning_ok(night: int, served: int, guests_before: int) -> String:
	var t: Dictionary = _nf.tally
	if not _nf.morning.visible or t.is_empty() or t.night != night:
		return "night %d: the morning screen is not up" % night
	if t.rows.size() != _gs.guests.size() or t.served != served or GameState.g.guestsServed != guests_before + served:
		return "night %d: the ledger has %d rows for %d guests, served %s" % [night, t.rows.size(), _gs.guests.size(), t.served]
	var sum := 0
	for r in t.rows:
		sum += r.tip
	for r in t.ups:
		sum += Rank.LIST[r].coins
	if t.earned != sum + int(GameState.n.bonusWon) or t.coins != GameState.g.coins:
		return "night %d: earned %s is not the tips %d plus the bonus %s" % [night, t.earned, sum, GameState.n.bonusWon]
	if GameState.g.plan.night != night + 1 or t.plan != GameState.g.plan:
		return "night %d: the next night's plan was not made (%s)" % [night, GameState.g.plan]
	if _nf.morning.buttons.is_empty() or _nf.morning.buttons[0].text != "Start night %d" % (night + 1):
		return "night %d: the morning's button is missing" % night
	return ""
