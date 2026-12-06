extends Node
## `--check` for port PR 17: one guest walks out to the (clean) second porta-potty, the front door opening and shutting behind
## them, and sits back down, the visit is counted and a grubby booth is scrubbed; another goes for a steam once the sauna stove
## is lit with a log; the keeper takes a sauna (body 100, steaming, still warm outside) and a cold plunge; the telescope narrows
## the view, finds a constellation held in the middle, and a day sky hides them. Called by main.gd after the upgrades check;
## run() returns "" or why it failed.

var _inn: Node3D
var _player: Node3D


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	_inn = inn
	_player = player
	var keep_g: Dictionary = GameState.g
	var keep_n: Dictionary = GameState.n
	GameState.g = GameState.fresh_game()
	GameState.g.night = 2
	GameState.g.up = {"potty2": 1, "sauna": 1, "telescope": 1, "icehut": 1}
	GameState.n = GameState.fresh_night()
	inn.dress.refresh()
	var nodes: Array = []
	for n in [Potties.new(), Sauna.new(), Scope.new(), IceHut.new()]:   # mountain_inn.gd adds these in the game; this scene has none
		inn.add_child(n)
		nodes.append(n)
	var gs := Guests.new(inn, false)
	inn.get_parent().add_child(gs)
	var why := await _run(gs)
	Engine.time_scale = 1.0
	NightClock.hold = -1.0
	NightSky.cloud_hold = -1.0
	gs.clear_guests()
	gs.queue_free()
	for n in nodes:
		n.free()
	var fire := inn.get_node_or_null("Fire")
	if fire:
		fire.set_door(false)
	GameState.g = keep_g
	GameState.n = keep_n
	inn.dress.refresh()
	queue_free()
	return why


func _sit(gs: Guests, seat: int) -> Guest:
	var d := gs.generic_guest()
	d.look.backpack = false
	var g := gs.add_guest(d, seat)
	g.needs = {}
	g.visible = true
	var s: Dictionary = gs.seat(seat)
	g.state = "sitting"
	g.position = Vector3(s.p.x, 0.02, s.p.z)
	g.rotation.y = s.ry
	g.pose_sit(true, s.h)
	g.seated_at = -100.0
	return g


func _secs(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout   # real seconds, whatever the time scale


func _until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while not cond.call():
		t += get_process_delta_time()
		if t > secs:
			return false
		await get_tree().process_frame
	return true


func _run(gs: Guests) -> String:
	var pot: Potties = _inn.get_node_or_null("Potties")
	var sau: Sauna = _inn.get_node_or_null("Sauna")
	var sco: Scope = _inn.get_node_or_null("Scope")
	if pot == null or sau == null or sco == null or _inn.get_node_or_null("IceHut") == null:
		return "Potties, Sauna, Scope or IceHut is missing under the inn"
	if pot.booths.size() != 2:
		return "%d porta-potty booths found, wanted 2" % pot.booths.size()
	var n: Dictionary = GameState.n
	Engine.time_scale = 4.0
	n["fire"] = 70.0
	# ---- a grubby first booth is scrubbed; the guest picks the clean second one
	GameState.g.potty = [Potties.DIRTY, 0]
	if not pot.prompt(0).begins_with("E: scrub"):
		return "a dirty booth's prompt was '%s'" % pot.prompt(0)
	var g1 := _sit(gs, 0)
	g1.loo_want = 1
	var pick: Variant = pot.booth_for(g1)
	if pick == null or pick.i != 1:
		return "the guest should pick the clean second booth"
	GameState.g.up.erase("potty2")
	if pot.prompt(1) != "":
		return "the second booth shows without the upgrade"
	GameState.g.up["potty2"] = 1
	# ---- the sauna: a log lights the stove (not without one), then a guest goes out for a steam
	n["wood"] = 0
	_player.global_position = _inn.to_global(Sauna.world(-0.3, 2.0))
	if not sau._prompt().begins_with("E: light the sauna stove"):
		return "sauna prompt without a stove was '%s'" % sau._prompt()
	sau.use()
	if n.get("sauna", false):
		return "the stove lit with no firewood"
	n["wood"] = 2
	sau.use()
	if not n.get("sauna", false) or n.wood != 1:
		return "the stove did not take a log (wood %s)" % n.wood
	var g2 := _sit(gs, 2)
	g2.sauna_want = 1
	if not sau.wants(g2):
		return "a seated guest does not want a steam with the stove lit"
	if not pot.wants(g1):
		return "a seated guest does not want the porta-potty"
	pot.start(g1, pick)
	pot.start(g2, sau.booth)
	var door_seen := false
	var open_seen := 0.0
	var sign_busy := false
	var t0 := gs.now
	while g1.loo != null or g2.loo != null:
		await get_tree().process_frame
		door_seen = door_seen or n.get("doorOpen", false)
		open_seen = maxf(open_seen, float(pick.open))
		sign_busy = sign_busy or (pick.busy != null and pick.busy.visible)
		if gs.now - t0 > 300.0:
			return "the guests never came back (ph %s, %s)" % [g1.loo.ph if g1.loo else "-", g2.loo.ph if g2.loo else "-"]
	if not door_seen:
		return "the front door never opened for the walk"
	if n.get("doorOpen", false):
		return "the front door was left open behind them"
	if open_seen < 0.9 or not sign_busy:
		return "the booth door did not swing open (%.2f) or the sign never went red" % open_seen
	if pot.uses(1) != 1 or pot.uses(0) != Potties.DIRTY:
		return "the visit was not counted on the second booth (%s)" % [GameState.g.potty]
	if not g1.loo_done or g1.loo_yuck or not g2.sauna:
		return "g1 done %s yuck %s, g2 steamed %s" % [g1.loo_done, g1.loo_yuck, g2.sauna]
	for g: Guest in [g1, g2]:
		var s: Dictionary = gs.seat(g.seat)
		if g.position.distance_to(Vector3(s.p.x, 0.02, s.p.z)) > 0.05 or g.legs[0].rotation.x > -1.4:
			return "%s is not sat back in the seat (%s)" % [g.data.name, g.position]
	pot.scrub(0)
	if pot.uses(0) != 0:
		return "scrubbing did not clean the first booth"
	# ---- the keeper: a sauna, still warm outside, a cold plunge
	n["body"] = 20.0
	n["saunaHot"] = 0.0
	sau.take_sauna()
	if not await _until(func(): return float(n.body) >= 99.0 and float(n.saunaHot) > 70.0, 8.0):
		return "the sauna did not warm the keeper (body %.0f, steam %.0f)" % [n.body, n.saunaHot]
	await _secs(0.6)
	var out: Vector3 = _player.global_position - _inn.to_global(sau.booth.A.front)
	if Vector2(out.x, out.z).length() > 0.6:   # (this scene has no yard ground, the keeper drops: only across)
		return "the keeper did not come out on the step (%s)" % _player.global_position
	if float(n.body) < 85.0:
		return "steaming, the keeper still went cold outside (%.0f)" % n.body
	var c: Usable = null
	for u in sau.find_children("*", "Usable", false, false):
		if u.position.distance_to(Vector3(Pond.HOLE.x, 0, Pond.HOLE.y)) < 0.01:
			c = u
	_player.global_position = _inn.to_global(Vector3(Pond.HOLE.x, 0, Pond.HOLE.y + 2.5))
	if c == null or not c.prompt_for(_player).begins_with("E: cold plunge"):
		return "no plunge offered at the hole while steaming"
	c.interact(_player)
	await _secs(2.2)
	if int(GameState.g.plunges) != 1 or float(n.saunaHot) != 0.0 or float(n.cozy) < 100.0 or float(n.body) < 80.0:
		return "the plunge did not land (plunges %s, steam %s, cozy %s, body %s)" % [GameState.g.plunges, n.saunaHot, n.cozy, n.body]
	if c.prompt_for(_player) != "":
		return "the plunge is still offered after the steam is gone"
	# ---- the ice hut puffs
	var hut: IceHut = _inn.get_node("IceHut")
	await get_tree().process_frame
	if hut._smoke == null or not hut._smoke.emitting:
		return "the ice hut's stovepipe is not smoking"
	# ---- the telescope
	NightClock.hold = 23.0
	NightSky.cloud_hold = 0.0
	Engine.time_scale = 1.0
	_player.global_position = _inn.to_global(Scope.AT + Vector3(0, 0, -1.4))
	if not sco._prompt().begins_with("E: use the telescope"):
		return "telescope prompt was '%s'" % sco._prompt()
	sco._use(_player)
	if not _player.seated or not sco.seated:
		return "E at the telescope did not sit the keeper at the eyepiece"
	await _secs(1.2)
	var cam: Camera3D = _player.cam
	if absf(cam.fov - Scope.FOV) > 1.0:
		return "the eyepiece did not narrow the view (fov %.1f)" % cam.fov
	var best: Dictionary = {}
	for R in sco._rows:
		var m: Vector3 = sco._sky.global_basis * R.mid
		if best.is_empty() or m.y > best.m.y:
			best = {"R": R, "m": m}
	if best.m.y < 0.12:
		return "no constellation is above the horizon at 11 PM"
	var key: String = best.R.C.key
	var t := 0.0
	while not Scope.found(key) and t < 4.0:
		var m2: Vector3 = sco._sky.global_basis * best.R.mid
		_player.rotation.y = atan2(-m2.x, -m2.z)
		cam.rotation = Vector3(asin(clampf(m2.y, -1.0, 1.0)), 0.0, 0.0)
		await get_tree().process_frame
		t += get_process_delta_time()
	if not Scope.found(key):
		return "holding %s in the middle of the eyepiece never found it" % key
	if not (sco._rows[0].lm as StandardMaterial3D).albedo_color.a >= 0.0:
		return "constellation lines have no material"
	# ---- daylight hides them
	NightClock.hold = 14.0
	await _secs(0.3)
	if Scope.dark():
		return "the sky counts as dark at 2 PM"
	sco.stand(_player)
	await _secs(1.5)
	if _player.seated or absf(cam.fov - float(GameState.settings.get("fov", 68.0))) > 1.0:
		return "standing up did not give the view back (seated %s, fov %.1f)" % [_player.seated, cam.fov]
	if sco._sky.visible:
		return "the constellations still show by eye, out of the telescope"
	print("outbuildings ok: potty trip, sauna steam, plunge, ice hut smoke, constellation %s found" % key)
	return ""
