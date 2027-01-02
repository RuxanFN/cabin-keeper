extends Node
## `-- --check --only hot_tub` (and in the full run, after the outbuildings): three logs heat the tub, the buff runs out on your feet and never in a menu,
## ten seconds in the water earn it, fed guests soak before bed, and however you get out your hands, the HUD and the night are as they were. run() returns "" or why it failed.

var _player: Node3D
var _tub: HotTub


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	_player = player
	var keep_g: Dictionary = GameState.g
	var keep_n: Dictionary = GameState.n
	var was_ui: bool = GameState.ui_open
	var was_at := player.global_transform
	GameState.g = GameState.fresh_game()
	GameState.g.night = 2
	GameState.g.up = {"hottub": 1}
	GameState.n = GameState.fresh_night()
	GameState.ui_open = false
	inn.dress.refresh()
	_tub = HotTub.new()
	inn.add_child(_tub)
	_tub.set_process(false)   # the check is its clock
	var why := await _heat()
	if why == "":
		why = await _walk(inn)
	if why == "":
		why = await _soak(inn)
	if why == "":
		why = await _guests(inn)
	Input.action_release("forward")
	if player.seated:
		player.stand(was_at.origin)
	_tub.free()
	GameState.g = keep_g
	GameState.n = keep_n
	GameState.ui_open = was_ui
	player.global_transform = was_at
	inn.dress.refresh()
	queue_free()
	return why


func _glow() -> float:
	return float(GameState.n.get("tubGlow", 0.0))


func _heat() -> String:
	var n: Dictionary = GameState.n
	GameState.g.up = {}
	if _tub.stove_prompt() != "" or _tub.step_prompt() != "":
		return "the tub offers something before it is bought"
	GameState.g.up = {"hottub": 1}
	n["wood"] = 0
	if _tub.add_log() or int(n.get("tubLogs", 0)) != 0:
		return "the stove took a log you did not have"
	n["wood"] = 4
	if not (_tub.add_log() and _tub.add_log()):
		return "the stove refused a log"
	_tub._process(60.0)
	if HotTub.hot():
		return "two logs heated the tub"
	if not _tub.add_log() or int(n.wood) != 1 or int(n.tubLogs) != 3:
		return "three logs left %s wood and %s in the stove" % [n.wood, n.get("tubLogs")]
	if _tub.add_log() or int(n.wood) != 1:
		return "the stove took a fourth log"
	_tub._process(44.0)
	if HotTub.hot():
		return "hot before 45 s"
	_tub._process(1.5)
	if not HotTub.hot():
		return "not hot after 45 s"
	return ""


## m/s across the cabin's floor with W down.
func _speed(inn: Node3D) -> float:
	_player.global_position = inn.to_global(Vector3(0.0, 0.1, 1.6))
	_player.rotation.y = 0.0
	Input.action_press("forward")
	for i in 6:
		await get_tree().physics_frame
	Input.action_release("forward")
	return Vector2(_player.velocity.x, _player.velocity.z).length()


func _walk(inn: Node3D) -> String:
	var n: Dictionary = GameState.n
	n["tubGlow"] = 0.0
	var slow := await _speed(inn)
	n["tubGlow"] = 90.0
	var fast := await _speed(inn)
	if slow < 0.5 or absf(fast / slow - 1.2) > 0.03:
		return "walking goes %.2f m/s with the buff, %.2f without" % [fast, slow]
	n["tubGlow"] = 90.0
	HotTub.tick(89.0)
	if HotTub.pace() != 1.2:
		return "the buff ended early"
	HotTub.tick(2.0)
	if HotTub.pace() != 1.0 or _glow() != 0.0:
		return "the buff did not end (%.1f s left)" % _glow()
	n["tubGlow"] = 50.0
	GameState.ui_open = true
	HotTub.tick(10.0)
	GameState.ui_open = false
	if _glow() != 50.0:
		return "the buff ran down in a menu"
	n["tubGlow"] = 0.0
	var fresh := GameState.fresh_night()
	GameState.n = fresh
	if HotTub.pace() != 1.0 or HotTub.hot():
		return "a new night starts with last night's tub"
	GameState.n = n
	return ""


func _soak(inn: Node3D) -> String:
	var n: Dictionary = GameState.n
	var p := _player
	p.global_position = inn.to_global(Vector3(4.0, 0.1, -5.3))
	# the hands busy with something else: no log goes, so the stove's door stays shut
	var wood: int = int(n.get("wood", 0))
	n["tubLogs"] = 1
	n["wood"] = 2
	HandMove.running += 1
	_tub._feed(p)
	HandMove.running -= 1
	var opened: bool = _tub._door_want != 0.0
	_tub._door_want = 0.0
	n["tubLogs"] = HotTub.LOGS
	n["wood"] = wood
	if opened:
		return "the stove's door opens with no log on its way"
	n["tubHeat"] = 20.0
	if _tub.step_prompt() != "Still warming up":
		return "a tub on its way to hot says '%s'" % _tub.step_prompt()
	_tub.get_in(p)
	if _tub.soaking or p.seated:
		return "you can get into cold water"
	n["tubHeat"] = HotTub.HEAT
	if _tub.step_prompt() != "E: get in":
		return "a hot tub says '%s'" % _tub.step_prompt()
	var cat := Node3D.new()   # Biscuit in your arms, as Hands.cat_in_arms looks for her
	var gd := GDScript.new()
	gd.source_code = "extends Node3D\nvar carried := true\nvar perched := false\n"
	gd.reload()
	cat.set_script(gd)
	cat.add_to_group("cat")
	add_child(cat)
	var held := _tub.step_prompt()
	_tub.get_in(p)
	cat.free()
	if held != "" or _tub.soaking:
		return "you can take Biscuit into the water"
	# nine seconds earn nothing; what you held comes back; a blizzard does not chill you in there
	n["sel"] = "wood"
	n["handsFree"] = false
	n["body"] = 40.0
	n["event"] = "blizzard"
	while p.blending():
		await get_tree().physics_frame
	await get_tree().process_frame   # where a key press lands on a fast screen: this picture's physics is over
	var eye: Vector3 = p.cam.global_position
	_tub.get_in(p)
	var jump := [INF]
	(func(): jump[0] = p.cam.global_position.distance_to(eye)).call_deferred()   # what the next picture would show
	await get_tree().process_frame
	if jump[0] > 0.02:
		return "the view jumped %.2f m before it eased over" % jump[0]
	if not _tub.soaking or not p.seated or n.sel != null:
		return "getting in: soaking %s, seated %s, holding %s" % [_tub.soaking, p.seated, n.sel]
	if _tub.step_prompt() != "E: get out":
		return "in the water the prompt is '%s'" % _tub.step_prompt()
	_tub._process(9.0)
	if float(n.body) < 85.0:
		return "nine seconds of hot water left you at %.0f" % n.body
	_tub.get_out()
	if _tub.soaking or p.seated or n.sel != "wood" or n.handsFree or _glow() != 0.0:
		return "out early: soaking %s, seated %s, holding %s, buff %.0f" % [_tub.soaking, p.seated, n.sel, _glow()]
	# an older buff goes on as it was
	n["tubGlow"] = 30.0
	_tub.get_in(p)
	_tub._process(5.0)
	_tub.get_out()
	if _glow() != 30.0:
		return "a short dip left %.0f s of 30" % _glow()
	# ten earn it, and it fills up, never adds up
	for i in 2:
		_tub.get_in(p)
		_tub._process(10.1)
		if _glow() != 90.0:
			return "the chime gave %.0f s (a save made in the water would lose it)" % _glow()
		_tub.get_out()
		if _glow() != 90.0:
			return "soak %d gave %.0f s" % [i + 1, _glow()]
	# the night ends with you in the water (night_flow.gd stands you up)
	n["tubGlow"] = 0.0
	_tub.get_in(p)
	_tub._process(12.0)
	n["over"] = true
	p.stand(inn.to_global(Vector3(0, 0.1, 1.6)))
	_tub._process(0.1)
	var hud := get_tree().get_first_node_in_group("hud")
	if _tub.soaking or _glow() != 0.0 or (hud and hud.ui_off):
		return "the night ended: soaking %s, buff %.0f, HUD hidden %s" % [_tub.soaking, _glow(), hud.ui_off if hud else "-"]
	n["over"] = false
	return ""


func _fed(gs: Guests, seat: int) -> Guest:
	var d := gs.generic_guest()
	d.look.backpack = false
	var g := gs.add_guest(d, seat)
	g.needs = {}
	g.visible = true
	var s: Dictionary = gs.seat(seat)
	g.state = "fed"
	g.position = Vector3(s.p.x, 0.02, s.p.z)
	g.rotation.y = s.ry
	g.pose_sit(true, s.h)
	g.tub_want = 1
	return g


## Fed guests with nothing left to wish for go out for a soak before bed, two at most, and come back to their seats.
func _guests(inn: Node3D) -> String:
	var n: Dictionary = GameState.n
	GameState.g.up = {"hottub": 1, "cot": 1, "bench": 1}
	n["event"] = ""
	n["storm"] = 0.0
	n["tubGlow"] = 0.0
	n["tubLogs"] = HotTub.LOGS
	n["tubHeat"] = HotTub.HEAT
	inn.dress.refresh()
	_player.global_position = inn.to_global(Vector3(-2.0, 0.1, 9.0))
	var pot := Potties.new()
	inn.add_child(pot)
	var gs := Guests.new(inn, false)
	inn.get_parent().add_child(gs)
	var why := await _trip(inn, gs)
	Engine.time_scale = 1.0
	if _tub.soaking:
		_tub.get_out()
	gs.clear_guests()
	gs.queue_free()
	pot.free()
	var fire := inn.get_node_or_null("Fire")
	if fire:
		fire.set_door(false)
	return why


func _trip(inn: Node3D, gs: Guests) -> String:
	var n: Dictionary = GameState.n
	var t := TubGuests.inst
	var g1 := _fed(gs, 0)
	var g2 := _fed(gs, 2)
	# who stays in
	n["tubHeat"] = 10.0
	if t.take(g1):
		return "a guest set off for cold water"
	n["tubHeat"] = HotTub.HEAT
	n["event"] = "blizzard"
	if t.take(g1):
		return "a guest set off for a soak in a blizzard"
	n["event"] = ""
	g1.sauna = true
	if t.take(g1):
		return "a guest who was in the sauna also took the tub"
	g1.sauna = false
	g1.seat = 3
	if t.take(g1):
		return "the loft guest set off for a soak"
	g1.seat = 0
	# the way there is free of walls, trees and chairs
	var space := inn.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.2
	cap.height = 1.1
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.exclude = [_player.get_rid()]
	var way: Array = [Potties.YARD[0]] + TubGuests.WAY + TubGuests.TO_TOWEL
	for i in way.size() - 1:
		for k in 11:
			var at: Vector3 = (way[i] as Vector3).lerp(way[i + 1], k / 10.0)
			q.transform = Transform3D(Basis.IDENTITY, inn.to_global(at + Vector3.UP * 1.1))
			var hit := space.intersect_shape(q, 1)
			if not hit.is_empty():
				return "the way to the tub runs into %s at %s" % [hit[0].collider.name, at]
	# off they go instead of to sleep, still awake in the save
	g1.go_to_sleep()
	g2.go_to_sleep()
	if g1.state != "fed" or g1.loo == null or not g1.wait_needs or g2.loo == null:
		return "a fed guest went to sleep with the tub hot (%s, %s)" % [g1.state, g2.state]
	Engine.time_scale = 8.0
	var t0 := gs.now
	var was := [g1.position, g2.position]
	var both := false
	while g1.loo != null or g2.loo != null:
		var now := gs.now
		await get_tree().process_frame
		var dt := gs.now - now
		for i in 2:
			var g: Guest = [g1, g2][i]
			if g.position.distance_to(was[i]) > 2.6 * dt + 0.03:
				return "%s jumped %.2f m (%s)" % [g.data.name, g.position.distance_to(was[i]), g.loo.ph if g.loo else "-"]
			was[i] = g.position
		if gs.now - t0 > 400.0:
			return "the guests never came back from the tub (%s, %s)" % [g1.loo.ph if g1.loo else "-", g2.loo.ph if g2.loo else "-"]
		if not both and TubGuests.soaking(g1) and TubGuests.soaking(g2):
			both = true
			var top: float = (_tub.node.find_child("TubWater", true, false) as Node3D).global_position.y
			for g: Guest in [g1, g2]:
				var mid := Vector2(g.position.x - 2.0, g.position.z + 5.3).length()
				var sh: float = (g.arms[0] as Node3D).global_position.y - top
				if mid > 0.75 or sh < 0.0 or sh > 0.16 or (g.legs[0] as Node3D).global_position.y > top - 0.1:
					return "%s sits badly in the water: %.2f m out, shoulders %.2f over it" % [g.data.name, mid, sh]
			if g1.position.distance_to(g2.position) < 0.8:
				return "two guests sit on top of each other"
			_tub.get_in(_player)
			_tub._process(10.1)
			if _glow() != HotTub.GLOW_TWO:
				return "a soak in company gave %.0f s" % _glow()
			_tub.get_out()
			_player.global_position = inn.to_global(Vector3(-2.0, 0.1, 9.0))
			g1.loo.dur = 0.0   # seen enough
			g2.loo.dur = 0.0
	Engine.time_scale = 1.0
	if not both:
		return "the two were never in the water together"
	if not g1.sauna or not g2.sauna:
		return "a soak did not count for their rating"
	for i in 3:
		await get_tree().process_frame
	if g1.state != "asleep" or g2.state != "asleep":
		return "back from the tub they are %s and %s, not asleep" % [g1.state, g2.state]
	if n.get("doorOpen", false):
		return "the front door was left open behind them"
	return ""
