extends Node
## `--check` for port PR 16: build the pond under the inn (the town scene has none), take Ada's rod from the rack, cast from the
## dock with E, set the hook on the bite and reel a fish in with an autopilot (it lands in the pail, the collection and
## the bucket model), watch a rod held far off the fish snap the line, land a "find" instead of a fish, sell and take from the
## pail, put a fish in the cooking basket from the bucket, and light the brazier with a log so it warms the keeper.
## Called by main.gd after the guests check; run() returns "" or why it failed.

var _player: Node3D
var _inn: Node3D
var _p: Pond
var _f: Fishing


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	_player = player
	_inn = inn
	var keep_g: Dictionary = GameState.g
	var keep_n: Dictionary = GameState.n
	GameState.g = GameState.fresh_game()
	GameState.g.up = {"fishstew": 1}
	GameState.n = GameState.fresh_night()
	_p = Pond.new()
	_p.name = "Pond"
	inn.add_child(_p)
	_f = _p.fishing
	var why := await _run()
	_p.queue_free()
	GameState.g = keep_g
	GameState.n = keep_n
	queue_free()
	return why


func _frames(k: int) -> void:
	for i in k:
		await get_tree().process_frame


func _stand(at: Vector3) -> void:
	_player.global_position = _inn.to_global(at)
	_player.rotation.y = 0.0


## The prompt on offer at `at` and who offers it, as the player's E would pick it.
## What can be used from `at`: [prompt, usable]. With `want`, only that prompt (the rack is in reach from the end of the dock).
func _offer(at: Vector3, want := "") -> Array:
	_stand(at)
	for n in get_tree().get_nodes_in_group("interactables"):
		var t: String = n.prompt_for(_player)
		if t != "" and (want == "" or t == want) and _p.is_ancestor_of(n):
			return [t, n]
	return ["", null]


func _until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs and not cond.call():
		await get_tree().process_frame
		t += get_process_delta_time()
	return cond.call()


## Frozen over until Old Halvard's pick: no water, no cast; three hits with it, the cracks further each time, and it is open and stays so.
## What the ice itself offers from the dock (the rack's rod is in reach there too).
func _ice_offer(dock: Vector3) -> Array:
	_stand(dock)
	return [_p.ice.use.prompt_for(_player), _p.ice.use]


func _ice(dock: Vector3) -> String:
	var g := GameState.g
	var o := _ice_offer(dock)
	if o[0] != "Frozen solid" or _p.water.visible or _p.is_open() or _p.wet.size() < 11:
		return "the pond is not frozen over (prompt '%s', water shown %s, %d things in it)" % [o[0], _p.water.visible, _p.wet.size()]
	g.hasRod = true
	o = _ice_offer(dock)
	_f.press_or_cast()
	if o[0] != "Frozen solid" or _f.on:
		return "you can cast through the ice (prompt '%s')" % o[0]
	g.hasRod = false
	g.icePick = "lent"
	await _frames(3)
	if _player.hands.held_key != "icepick" or _player.hands.held.find_child("IcePick*", true, false) == null:
		return "the lent ice pick is not in your hand (held %s)" % _player.hands.held_key
	var far := 0.0
	for k in 3:
		o = _ice_offer(dock)
		if o[0] != "E: break ice":
			return "no prompt for hit %d (got '%s')" % [k + 1, o[0]]
		o[1].interact(_player)
		o[1].interact(_player)   # a second press in the same swing is not a second hit
		if not await _until(func(): return _p.ice._swing < 0.0, 4.0) or PondIce.hits() != k + 1:
			return "hit %d left %d" % [k + 1, PondIce.hits()]
		await get_tree().create_timer(0.25).timeout
		var run: float = _p.ice_mat.get_shader_parameter("uCrack")
		if run <= far + 0.2 or _p.water.visible != (k == 2):
			return "after hit %d the cracks have run %.2f (%.2f before), water shown %s" % [k + 1, run, far, _p.water.visible]
		far = run
		if _p.ice._bits.size() != [11, 22, 0][k]:
			return "after hit %d there are %d splinters on the ice" % [k + 1, _p.ice._bits.size()]
	if PondIce.plates().size() != PondIce.PLATES:
		return "the ice breaks into %d plates, not %d" % [PondIce.plates().size(), PondIce.PLATES]
	if not _p.is_open() or not _p.ice.broke or float(_p.ice_mat.get_shader_parameter("uOpen")) < 1.0:
		return "three hits did not open the ice"
	g.icePick = "back"
	await _frames(3)
	if _player.hands.held_key == "icepick":
		return "the ice pick given back is still in your hand"
	var old := {"hasRod": true, "learned": {}}
	GameState.MIGRATIONS[2].call(old)
	var fresh := {"hasRod": false, "fish": {"total": 0}}
	GameState.MIGRATIONS[2].call(fresh)
	if old.get("ice") != 3 or fresh.has("ice"):
		return "an old save: with a rod its pond is %s, without %s" % [old.get("ice"), fresh.get("ice")]
	return ""


## The catch hangs from the tip, comes along as you walk off, waits while another tool is out, and only looked at does E take it.
func _on_the_line(line: LineCatch, dock: Vector3) -> String:
	await _until(func(): return line._age > 2.0, 4.0)
	if not line.visible or line.looked_at():
		return "the catch does not hang clear of where you look (shown %s)" % line.visible
	var o := _offer(dock)
	if String(o[0]).begins_with("E:"):
		return "you can cast with a fish on the line (%s)" % o[0]
	_stand(dock + Vector3(0, 0, 3.0))
	GameState.n["sel"] = null
	await _frames(5)
	if line.visible:
		return "the catch hangs there with the rod put away"
	GameState.n["sel"] = "rod"
	await _frames(90)
	var tip: Vector3 = _player.hands.rod.tip.global_position
	if not line.visible or line.model.global_position.distance_to(tip) > 1.2 or line.model.global_position.y > tip.y:
		return "the catch does not hang under the tip (at %s, the tip %s)" % [line.model.global_position, tip]
	for i in 90:   # turn to it, as with the mouse
		var q := line.model.global_position
		_player.rotation.y -= atan2(q.x, -q.z) * 0.1
		_player.cam.rotation.x += atan2(q.y, -q.z) * 0.1
		await get_tree().process_frame
	if not line.looked_at():
		return "looking at the catch does not count (at %s)" % line.model.global_position
	await get_tree().physics_frame
	await get_tree().physics_frame
	if _player._target != line:
		return "the catch you look at is not what E takes (%s)" % _player._target
	_player._target.interact(_player)
	await _frames(2)
	_player.cam.rotation.x = 0.0
	return "" if LineCatch.key() == "" and not line.visible else "the catch is still on the line"


func _run() -> String:
	await _frames(3)
	if _p.water_mat == null or _p.ice_mat == null or _p.lamp == null or _p.flames == null or _p.rack_rod.is_empty():
		return "the pond is missing its water, ice, dock lantern, brazier or rod rack"
	var dock := Vector3(Pond.DOCK_X, 0.2, Pond.DOCK1 + 0.4)
	var iced := await _ice(dock)
	if iced != "":
		return iced
	var walk := await _on_ice()
	if walk != "":
		return walk
	# the rack: E takes Ada's rod, and the rod on the rack goes
	var rack := Vector3(Pond.DOCK_X + 0.95, 0.1, Pond.DOCK0 + 1.2)
	var o := _offer(rack)
	if o[0] != "E: take rod":
		return "no rod prompt at the rack (got '%s')" % o[0]
	o[1].interact(_player)
	await _frames(3)
	if not GameState.g.hasRod or _p.rack_rod[0].visible or _player.hands.held_key != "rod":
		return "taking the rod: hasRod %s, rack rod shown %s, held %s" % [GameState.g.hasRod, _p.rack_rod[0].visible, _player.hands.held_key]
	o = _offer(rack)   # and back on it goes, and off it again
	if o[0] != "E: put rod back":
		return "no prompt to put the rod back (got '%s')" % o[0]
	o[1].interact(_player)
	await _frames(3)
	if GameState.g.hasRod or not _p.rack_rod[0].visible or _player.hands.held_key == "rod":
		return "putting the rod back: hasRod %s, rack rod shown %s, held %s" % [GameState.g.hasRod, _p.rack_rod[0].visible, _player.hands.held_key]
	o = _offer(rack)
	o[1].interact(_player)
	await _frames(3)
	if not GameState.g.hasRod or _player.hands.held_key != "rod":
		return "the rod did not come off the rack a second time"
	# the dock: E at the water casts
	o = _offer(dock, "E: cast")
	if o[0] != "E: cast":
		return "no cast prompt on the dock (got '%s')" % o[0]
	_f.find_chance = 0.0
	_f.autopilot = true
	o[1].interact(_player)
	if not _f.on or _f.phase != "cast":
		return "E at the water did not cast (on %s, phase '%s')" % [_f.on, _f.phase]
	var rod: RodAnim = _player.hands.rod
	var seen := {"back": -1.0, "whip": 0.0, "slant": 0.0, "off": 0.0}
	var landed_cast := await _until(func():
		seen.back = maxf(seen.back, rod.pivot.rotation.x)
		seen.whip = maxf(seen.whip, absf(rod.bend))
		seen.slant = maxf(seen.slant, _player.hands.rod_slant())
		if _f.t > 0.3 or _f.phase == "wait":
			seen.off = maxf(seen.off, 1.0 if not rod.hand.visible else (rod.hand.global_transform * MatchStrike.PINCH).distance_to(rod.knob.global_position))
		return _f.phase == "wait", 3.0)
	if not landed_cast:
		return "the cast never landed (phase '%s')" % _f.phase
	if seen.back < 0.4 or seen.whip < 0.1:
		return "the cast did not go back over the shoulder and whip the rod (back %.2f, bend %.2f)" % [seen.back, seen.whip]
	if seen.slant > 0.6 or seen.off > 0.02:
		return "the hands did not stay on the rod through the cast: it leans %.2f rad out of the right fist, the left is %.2f m off the crank" % [seen.slant, seen.off]
	await _frames(40)
	var dip: float = (_player.hands.find_child("rpivot", true, false) as Node3D).rotation.x
	if dip > -0.3:   # another water's Fishing posing it too left the line hanging in the air, off the tip
		return "the rod is not held out over the water while the line is in (pitch %.2f)" % dip
	_f.bite_at = 0.2   # the bite comes now
	var landed := []
	_f.landed.connect(func(k): landed.append(k))
	var wound := {"turns": 0.0, "was": rod.spin.rotation.x, "hand": false}
	if not await _until(func():
		wound.turns += wrapf(rod.spin.rotation.x - wound.was, -PI, PI)
		wound.was = rod.spin.rotation.x
		wound.hand = wound.hand or rod.hand.visible
		wound["shadow"] = wound.get("shadow", false) or _f.fight._quad.visible and _f.fight.hint._c.visible
		return not landed.is_empty(), 40.0):
		return "the autopilot reel never landed the fish (phase '%s', prog %.2f, tension %.2f)" % [_f.phase, _f.prog, _f.tension]
	if wound.turns < TAU or not wound.hand:
		return "winding in: the reel turned %.1f rad, the left hand on it %s" % [wound.turns, wound.hand]
	if not wound.get("shadow", false) or _f.fight._quad.visible or _f.fight.hint._c.visible:
		return "the fish's shadow and the line's bar did not show in the fight, or stayed after it"
	if int(Sfx.played.get("hold_reel", 0)) < 1 or int(Sfx.played.get("fish_splash", 0)) < 1:
		return "the reel did not click or the catch did not splash"
	var k: String = landed[0]
	var g := GameState.g
	var line: LineCatch = _player.hands.line
	if LineCatch.key() != k or not Pond.bag().is_empty():
		return "the catch %s is not on the line: that has '%s', the pail %s" % [k, LineCatch.key(), Pond.bag()]
	var why := await _on_the_line(line, dock)
	if why != "":
		return why
	if not FishData.TYPES.has(k) or Pond.bag() != [k] or int(g.fish.total) != 1 or int(g.fish.caught.get(k, 0)) != 1 or GameState.n.fishStock != 1:
		return "the catch %s came out as bag %s, fish %s, stock %s" % [k, Pond.bag(), g.fish, GameState.n.fishStock]
	if _f.on or not _p.bucket.visible or _p.bucket_in._fish.size() != 1:
		return "after the catch: fishing on %s, bucket shown %s, fish in it %d" % [_f.on, _p.bucket.visible, _p.bucket_in._fish.size()]
	print("pond check: caught %s with the autopilot reel" % k)
	# the rod held far to one side while you wind: the line snaps and nothing is caught
	_f.autopilot = false
	_f.force_reel = 1
	o = _offer(dock, "E: cast")
	o[1].interact(_player)
	await _until(func(): return _f.phase == "wait", 3.0)
	_f.bite_at = 0.2
	await _until(func(): return _f.phase == "bite", 3.0)
	var fails := []
	_f.failed.connect(func(w): fails.append(w))
	_f.press()
	if _f.phase != "reel":
		return "pressing E on the bite did not start the reel (phase '%s')" % _f.phase
	if not await _until(func():
		_f.cx = 6.0 if _f.fx > 56.0 else 106.0
		return not fails.is_empty(), 12.0) or fails[0] != "snap" or Pond.bag().size() != 1:
		return "a rod far off the fish did not snap the line (%s, bag %s)" % [fails, Pond.bag()]
	_f.force_reel = -1
	# a click or E too soon costs nothing: the line stays out, the fish comes
	o = _offer(dock, "E: cast")
	o[1].interact(_player)
	await _until(func(): return _f.phase == "wait", 3.0)
	_f.press(false)
	_f.phase = "nibble"
	_f._twitch = _f.t
	_f.nib = 0.0
	_f.press()
	await _until(func(): return _f.phase != "nibble", 2.0)
	_f.press()
	if _f.phase != "wait" or not _f.on:
		return "a strike too soon should do nothing, phase '%s'" % _f.phase
	_f.bite_at = 0.0
	await _until(func(): return _f.phase == "bite", 2.0)
	await get_tree().create_timer(1.5).timeout
	if _f.phase != "bite" or _f.fight.hint.word() != "Left click now!" or _f._bobber.position.y > -0.08:
		return "a bite does not wait 1.5 s with the bobber under and its prompt (phase '%s', '%s', bobber %.2f)" % [_f.phase, _f.fight.hint.word(), _f._bobber.position.y]
	_f.stop()
	why = await _beginner(dock)
	if why != "":
		return why
	_f.press_or_cast()
	await _until(func(): return _f.phase == "wait", 3.0)
	_f.stop()
	if not _f._line.visible or not await _until(func(): return not _f._line.visible and not _f.busy(), 4.0):
		return "the line was not wound in after stopping"
	# something that is not a fish comes up on the line
	_f.find_chance = 1.0
	_f.autopilot = true
	o = _offer(dock, "E: cast")
	o[1].interact(_player)
	await _until(func(): return _f.phase == "wait", 3.0)
	_f.bite_at = 0.2
	landed.clear()
	if not await _until(func(): return not landed.is_empty(), 40.0) or not String(landed[0]).begins_with("find:") or Pond.bag().size() != 1:
		return "the find was not landed (%s, bag %s)" % [landed, Pond.bag()]
	_f.find_chance = 0.0
	_f.autopilot = false
	if LineCatch.key() != landed[0]:
		return "the find is not on the line (%s)" % LineCatch.key()
	g.hasRod = false   # the rod goes in the trunk with it still on
	await _frames(3)
	if LineCatch.key() != "" or Pond.bag().size() != 1:
		return "putting the rod away left '%s' on the line, the pail %s" % [LineCatch.key(), Pond.bag()]
	g.hasRod = true
	# the pail: sell one in person, the cheapest leaves first, sell the rest, the collection stays
	g.fishBag = ["pike", "perch", "trout"]
	_p.sync_pail()
	g.coins = 0
	if _p.take_fish() != "perch" or Pond.bag() != ["pike", "trout"]:
		return "take_fish should give the cheapest first, bag now %s" % [Pond.bag()]
	g.fishBag = ["pike", "perch", "trout"]
	if _p.sell_fish("perch", true) != 3 or g.coins != 3 or _p.sell_fish("perch", true) != 0:
		return "selling one perch in person came out as %d coins" % g.coins
	if _p.sell_all(true) != 15 + 4 or g.coins != 3 + 19 or not Pond.bag().is_empty() or int(g.fish.sold) != 3:   # pike 12 * 1.25 = 15, trout 3 * 1.25 = 4
		return "selling the pail came out as %d coins, sold %s" % [g.coins, g.fish.sold]
	if int(g.fish.caught.get(k, 0)) != 1:
		return "selling a fish removed it from the collection"
	# the bucket feeds the cooking basket
	g.fishBag = ["perch", "trout"]
	_p.sync_pail()
	g.pantry = Pantry.FULL.duplicate()
	o = _offer(Pond.BUCKET_AT + Vector3(0.6, 0.1, 0.4))
	if not String(o[0]).contains("add fish"):
		return "no fish prompt at the bucket (got '%s')" % o[0]
	o[1].interact(_player)
	if GameState.n.get("veg") == null and not (_inn.get_node("Cooking")._basket() as Array).has("fish"):
		return "the fish did not go in the basket"
	if Pond.bag() != ["trout"]:
		return "the pot took the wrong fish, pail now %s" % [Pond.bag()]
	(_inn.get_node("Cooking")._basket() as Array).clear()
	GameState.n["veg"] = null
	# the brazier: a log lights it, and standing by it warms you
	GameState.n["wood"] = 2
	o = _offer(Vector3(Pond.BRAZIER_AT.x, 0.1, Pond.BRAZIER_AT.y + 1.2))
	if o[0] != "E: light":
		return "no brazier prompt (got '%s')" % o[0]
	o[1].interact(_player)
	for i in 600:   # the wood flies there first (log_toss.gd)
		if HandMove.running == 0:
			break
		await get_tree().process_frame
	GameState.n["body"] = 40.0
	await get_tree().create_timer(1.0).timeout
	if not GameState.n.brazier or GameState.n.wood != 1 or not _p.flames.visible or _p.brazier_light.light_energy < 0.5 or float(GameState.n.body) <= 41.0:
		return "the brazier: lit %s, wood %s, flames %s, light %.2f, body %.1f" % [GameState.n.brazier, GameState.n.wood, _p.flames.visible, _p.brazier_light.light_energy, GameState.n.body]
	print("pond check ok")
	return ""


## Somebody who has never fished: strikes 1.2 s late, holds the button the whole time and never moves the mouse. They get every kind of fish but the
## two legends, and are told what to do at each step.
func _beginner(dock: Vector3) -> String:
	var g := GameState.g
	var keep := [g.fish.duplicate(true), g.fishBag.duplicate(), g.learned.duplicate()]
	var got := [0, 0]
	_f.landed.connect(func(_k): got[0] += 1)
	_f.failed.connect(func(_w): got[1] += 1)
	for k in ["perch", "trout", "pike"]:
		g.fish = {"total": 0, "caught": {}, "golden": 0, "sold": 0}
		g.learned.erase("how_fish")
		g["lineCatch"] = ""
		_offer(dock)
		_f.start()
		await _until(func(): return _f.phase == "wait", 3.0)
		if _f.fight.hint.word() == "" or not _f.fight.hint._c.visible:
			return "nobody told a beginner to wait for the bobber"
		_f.bite_at = 0.1
		await _until(func(): return _f.phase == "bite", 3.0)
		await get_tree().create_timer(1.2).timeout
		_f.fish = k
		_f.force_reel = 1
		_f.press(false)
		var was: int = got[0]
		var t := Time.get_ticks_msec()
		if not await _until(func(): return not _f.on, 45.0) or got[0] != was + 1:
			return "a beginner lost a %s (phase '%s', prog %.2f, tension %.2f)" % [k, _f.phase, _f.prog, _f.tension]
		print("pond check: a beginner landed a %s in %.1f s" % [k, (Time.get_ticks_msec() - t) / 1000.0])
	_f.force_reel = -1
	g.fish = keep[0]
	g.fishBag = keep[1]
	g.learned = keep[2]
	g["lineCatch"] = ""
	await _frames(3)
	return ""


## The ice carries the keeper at its own height with nothing in the way, and the open hole stops them.
func _on_ice() -> String:
	_stand(Vector3(Pond.BRAZIER_AT.x, 0.1, Pond.DOCK0 + 2.0))
	for i in 3:
		await get_tree().physics_frame
	await _frames(2)
	await get_tree().physics_frame
	if _hit(Vector3(1.6, 0.6, -9.6), Vector3(1.6, -0.2, -9.6)).distance_to(Vector3(1.6, 0.02, -9.6)) > 0.03:
		return "the pond's ice does not carry the keeper at its real height"
	if absf(_hit(Vector3(Pond.DOCK_X, 1.0, -7.3), Vector3(Pond.DOCK_X, -0.2, -7.3)).y - 0.19) > 0.03:
		return "the dock's planks do not carry the keeper"
	if _hit(Vector3(2.4, 0.6, -9.6), Vector3(0.4, 0.6, -9.6)) != Vector3.INF:
		return "something invisible stands on the pond's ice"
	if _hit(Vector3(0.4, 0.6, Pond.HOLE.y), Vector3(Pond.HOLE.x, 0.6, Pond.HOLE.y)) == Vector3.INF:
		return "the open hole does not stop the keeper"
	return ""


## Where a ray between two cabin points meets something, in cabin coordinates; INF if nothing.
func _hit(from: Vector3, to: Vector3) -> Vector3:
	var h := _p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(_inn.to_global(from), _inn.to_global(to), 1))
	return _inn.to_local(h.position) if h else Vector3.INF
