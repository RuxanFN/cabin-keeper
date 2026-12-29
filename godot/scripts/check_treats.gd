extends Node
## `--check` for the treats (treats.gd): every prompt says what is missing, each pad is played by a scripted hand and gives its
## plate, a clumsy go still gives a plain one, walking off costs nothing, bread and pie go through the Dutch oven, the plate is in
## the mittens with as many helpings as are left, and a real guest eats pancakes with a fork, takes two extras and no third.
## Called by main.gd after the cocoa check; run() returns "" or why it failed. `hand` also plays tools/treat_strips.gd.

const DT := 1.0 / 60.0

var _player: Node3D
var _inn: Node3D
var _t: Treats
var _hands: Hands


## One frame of someone good at it.
static func hand(pad: CozyTreat, t: float) -> void:
	if pad is CozyPick:
		pad.press(true)
	elif pad is CozySkillet:
		if pad.phase == "butter":
			pad.tip = Vector2(cos(t * 3.1), sin(t * 3.1)) * (0.35 + 0.65 * absf(sin(t * 0.55)))
		elif not pad.cake.is_empty():
			if pad.can_flick() and pad.under() > 0.48:
				pad.toss(0.5, 0.0)
			elif pad.cake.air == 1:
				pad.tip.x = clampf(pad.cake.x / CozySkillet.REACH, -1.0, 1.0)
	elif pad is CozyBread and pad.scoring:
		if pad.cut.size() > 0 and pad.cut[-1].f < 1.0:
			var l: Array = CozyBread.SLASH[pad.cut.size() - 1]
			pad.tip = (l[0] as Vector2).lerp(l[1], minf(1.05, pad.cut[-1].f + 0.02)) + Vector2(sin(t * 5.0) * 2.0, 0)
	elif pad is CozyBread:
		if pad.beat > 0.96:
			pad.knead(pad.want())
	elif pad is CozyToast:
		pad.ang_v = 0.85
		pad.hold_ = 0.62
		if pad.share() > 0.9 and pad.can_take():
			pad.press(true)
	elif pad is CozyPie:
		if pad.phase == "weave" and pad._wait <= 0.0:
			var c: int = pad.next_col()
			pad._want = 1.0 if c < 0 or CozyPie.should(pad.row, c) else -1.0
			pad._run(0.0095)
		elif pad.phase == "crimp":
			var m := int(fposmod(roundf(pad.a / TAU * 12.0), 12.0))
			if not pad.hitm[m] and absf(angle_difference(pad.a, m / 12.0 * TAU)) < 0.03:
				pad.press(true)
	elif pad is CozyCoffee:
		if pad.phase == "grind":
			pad.hand = Vector2.from_angle(t * 7.0) * 20.0
		elif pad.phase == "pour":
			var r := 0.25 + 0.6 * absf(sin(t * 0.8))
			pad.spout = CozyCoffee.F + Vector2(cos(t * 3.0) * r * 46.0, sin(t * 3.0) * r * 20.0)
			pad.press(pad.lvl < (0.68 if pad.pouring else 0.5))

	elif pad is CozySyrup:
		if pad.phase == "fire":
			if pad.hot + pad._push < 0.60:
				pad.press(true)
		elif pad.phase == "color":
			if pad.shade > 0.54 and pad._wait <= 0.0:
				pad.press(true)
		elif pad.at < 3:
			pad.press(pad.fill[pad.at] < CozySyrup.LINE - 0.04)

func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	_player = player
	_inn = inn
	_hands = player.hands
	_t = inn.get_node_or_null("Treats")
	if _t == null:
		return "no Treats under the inn"
	var keep_g: Dictionary = GameState.g
	var keep_n: Dictionary = GameState.n
	GameState.g = GameState.fresh_game()
	GameState.g.night = 2
	GameState.n = GameState.fresh_night()
	var why := await _run()
	_t.pads.close()
	Engine.time_scale = 1.0
	GameState.g = keep_g
	GameState.n = keep_n
	inn.dress.refresh()
	queue_free()
	return why


func _frames(k: int) -> void:
	for i in k:
		await get_tree().process_frame


func _stand(at: Vector3) -> void:
	_player.global_position = _inn.to_global(Vector3(at.x + 1.0, 0.1, maxf(at.z, -1.9)) if at.x < -3.3 else Vector3(at.x, 0.1, at.z + 1.0))   # the counter on the left wall, or the hearth


func _prompt(k: String) -> String:
	_stand(_t.uses[k].position)
	return _t.uses[k].prompt_for(_player)


## Uses the thing, whose prompt must begin so, then plays what opens. "" or why not.
func _make(k: String, prompt: String, pick := "") -> String:
	var p := _prompt(k)
	if not p.begins_with(prompt):
		return "%s: the prompt was '%s', wanted '%s'" % [k, p, prompt]
	_t.uses[k].interact(_player)
	if not _t.pads.active():
		return "%s: no pad came up" % k
	if _prompt(k) != "":
		return "%s still offers something while its pad is up" % k
	if pick != "":
		var c := _t.pads.pad as CozyPick
		if c == null or pick not in c.kinds:
			return "%s: no choice of %s" % [k, pick]
		c._x = c.kinds.find(pick) + 0.5
		c.move(Vector2.ZERO)
	await _frames(2)   # drawn through the real host
	return _play(k)


func _play(what: String) -> String:
	var t := 0.0
	while _t.pads.active():
		hand(_t.pads.pad, t)
		_t.pads._process(DT)
		t += DT
		if t > 90.0:
			return "%s: the pad was still up after 90 s" % what
	return ""


func _plate(k: String, left: int, least := "good") -> String:
	var h := Treats.held()
	if h.is_empty() or h.k != k or int(h.left) != left or Treats.share(h.q) < Treats.share(least):
		return "made %s, wanted %d of %s, %s or better" % [GameState.n.get("treat"), left, k, least]
	return ""


## The plate is in the mittens, with this many helpings showing.
func _shows(k: String, want: int) -> String:
	GameState.n["sel"] = "treat"
	GameState.n["handsFree"] = false
	await _frames(4)
	if _hands.held_key != "treat" or _hands.held == null or _hands.held.find_children("*Mitt", "MeshInstance3D", true, false).is_empty():
		return "%s is not in the mittens (holding '%s')" % [k, _hands.held_key]
	var got := _hands.held.find_children("Treat_%s_p*" % k, "Node3D", true, false).filter(func(m): return m.visible).size()
	if got != want:
		return "the plate of %s shows %d helpings, not %d" % [k, got, want]
	if not ResourceLoader.exists("res://assets/px/%s.png" % HudHotbar.describe("treat")[0]):
		return "no hotbar icon for %s" % k
	return ""


func _run() -> String:
	var g: Dictionary = GameState.g
	var n: Dictionary = GameState.n
	n["fire"] = 70.0
	for k in _t.uses:
		if _prompt(k) != "":
			return "%s offers '%s' before it is bought" % [k, _prompt(k)]
	g.up = {"cookies": 1, "skillet": 1, "toastfork": 1, "bread": 1, "pie": 1, "coffee": 1}
	_inn.dress.refresh()
	for k in Treats.KINDS:
		if Treats.plate(k, 9) == null:
			return "no model for %s" % k
	# ---- the skillet: needs a fire; pancakes take a basket, walking off does not
	n["fire"] = 10.0
	if not _prompt("skillet").begins_with("The skillet needs"):
		return "the skillet over a dead fire says '%s'" % _prompt("skillet")
	n["fire"] = 70.0
	g["pantry"] = {"milk": 5}
	g["syrupBottles"] = 2
	g["fishBag"] = []
	_t.uses.skillet.interact(_player)
	_player.global_position = _inn.to_global(Vector3(-2.7, 0.1, 2.0))
	_t.pads._process(DT)
	if _t.pads.active() or Pantry.of("milk") != 5 or not Treats.held().is_empty():
		return "walking away from the skillet: pad %s, stock %d, plate %s" % [_t.pads.active(), Pantry.of("milk"), Treats.held()]
	var bad := await _make("skillet", "E: cook in the skillet")
	if bad == "":
		bad = _plate("pancakes", 3)
	if bad == "" and SyrupMill.bottles() != 1:   # syrup_mill.gd: one of the two bottles went over them
		bad = "pancakes left %d of 2 bottles of syrup" % SyrupMill.bottles()
	if bad == "" and Pantry.of("milk") != 4:
		bad = "pancakes left the pantry at %d of 5" % Pantry.of("milk")
	if bad == "":
		bad = await _shows("pancakes", 3)
	if bad == "" and not _prompt("fork").begins_with("You still have pancakes"):
		bad = "with pancakes in hand the fork says '%s'" % _prompt("fork")
	if bad == "" and (not _t.eat() or int(n.treat.left) != 2):
		bad = "eating one left %s" % n.treat
	if bad == "":
		bad = await _shows("pancakes", 2)
	if bad == "":
		bad = await _guest()
	if bad != "":
		return bad
	# ---- fish, the fork
	n["treat"] = null
	if Pond.bag().is_empty():
		g["fishBag"] = ["perch"]
	bad = await _make("skillet", "E: cook in the skillet", "panfish")
	if bad == "":
		bad = _plate("panfish", 2)
	if bad == "" and _inn.get_node_or_null("Pond") and not Pond.bag().is_empty():
		bad = "the fried fish is still in the pail"
	if bad != "":
		return bad
	for k in ["cheesetoast", "sausage", "mallow"]:
		n["treat"] = null
		bad = await _make("fork", "E: toast something", k)
		if bad == "":
			bad = _plate(k, 2)
		if bad == "":
			bad = await _shows(k, 2)
		if bad != "":
			return bad
	# ---- a clumsy go: held in the flames and never shaken, it still ends as a plain plate
	var burnt := CozyToast.new("mallow")
	for i in 60 * 60:
		burnt.hold_ = 1.0
		burnt.step(DT)
		if burnt.can_take():
			burnt.press(true)
		if burnt.done:
			break
	if not burnt.done or burnt.result().q == "perfect" or burnt.result().n != 2:
		return "marshmallows left to burn: done %s, %s" % [burnt.done, burnt.result()]
	# ---- bread: knead, rise, score, bake
	n["treat"] = null
	bad = await _make("bread", "E: knead some bread")
	if bad != "":
		return bad
	if n.bread != "rising" or not _prompt("bread").begins_with("The dough is rising"):
		return "after kneading the dough is '%s': '%s'" % [n.bread, _prompt("bread")]
	await _frames(2)
	if _t._bowl == null:
		return "no dough bowl on the counter"
	_t._process(Treats.RISE + 1.0)
	bad = await _make("bread", "E: shape and score")
	if bad == "":
		bad = await _bake("bread", 5, 4)
	if bad != "":
		return bad
	if n.bread != "" or _t._bowl != null:
		return "the bowl is still out after the loaf was shaped ('%s')" % n.bread
	n["treat"] = null
	bad = await _make("pie", "E: make a berry pie")
	if bad == "":
		bad = await _bake("pie", 4, 4)
	if bad != "":
		return bad
	# ---- coffee: needs the kettle, empties it
	n["treat"] = null
	n["kettle"] = "empty"
	if not _prompt("coffee").begins_with("Coffee needs hot water"):
		return "coffee with a cold kettle says '%s'" % _prompt("coffee")
	n["kettle"] = "ready"
	bad = await _make("coffee", "E: grind some coffee")
	if bad == "":
		bad = _plate("coffee", 2)
	if bad == "":
		bad = await _shows("coffee", 2)
	if bad == "" and n.kettle != "empty":
		bad = "the coffee left the kettle '%s'" % n.kettle
	return bad


## What was just made is raw in the mittens; through the oven, out at golden, and then burnt.
func _bake(k: String, left: int, shown: int) -> String:
	var n: Dictionary = GameState.n
	var c: Cocoa = _inn.get_node("Cocoa")
	if not n.dough or n.doughType != k:
		return "%s: nothing to bake (dough %s of %s)" % [k, n.dough, n.get("doughType")]
	n["sel"] = "dough"
	n["handsFree"] = false
	await _frames(4)
	if _hands.held_key != "dough" or _hands.held.find_children("Treat_raw*", "", true, false).is_empty():
		return "the raw %s is not in the mittens" % k
	_stand(Cocoa.OVEN_AT)
	var q: float = n.doughQ
	c.oven_use.interact(_player)
	n["ovenT"] = 0.99   # one long tick would bake and burn it at once
	c._tick(0.2)
	if n.oven != "ready" or n.dough:
		return "%s: the oven is '%s'" % [k, n.oven]
	c._tick(5.5)
	c.pads.art.draw_oven(DT, "ready", float(n.ovenB), k, left, Cocoa.COOKIE.merged(Cocoa.LOAVES), 1.0)
	if not c.oven_use.prompt_for(_player).begins_with("E: take out the " + k):
		return "the oven says '%s'" % c.oven_use.prompt_for(_player)
	c.oven_use.interact(_player)
	var bad := _plate(k, left)
	if bad == "":
		bad = await _shows(k, shown)
	if bad != "":
		return bad
	_t.baked(k, left, q, 1.2)
	return "" if int(n.treat.left) == left - 2 and n.treat.q != "perfect" else "a burnt %s came out as %s" % [k, n.treat]


## A real guest: no dairy, then a pancake for supper with a fork, then two extras.
func _guest() -> String:
	var gs := Guests.new(_inn, false)
	_inn.get_parent().add_child(gs)
	var why := await _feed(gs)
	gs.clear_guests()
	gs.queue_free()
	return why


func _feed(gs: Guests) -> String:
	var n: Dictionary = GameState.n
	var d := gs.generic_guest()
	d.carry = null
	d["key"] = "treat_check"
	d.erase("kid")
	d.erase("odd")
	d["isStory"] = false
	var a := gs.add_guest(d, gs.available_seats()[0])
	var s: Dictionary = gs.seat(a.seat)
	a.needs = {"food": a.needs.food, "sweet": {"t": 150.0, "max": 150.0, "done": false, "failed": false}}
	a.knock_at = 0.0
	a.position = Vector3(s.p.x, 0.02, s.p.z)
	a.rotation.y = s.ry
	a.visible = true
	a.state = "sitting"
	a.pose_sit(true, s.h)
	a.avoid = {"key": "dairy", "word": "milk or cream", "dishes": ["chowder"]}
	var ask := func(): return _inn.get_node("Cocoa").gift_prompt(a)
	if not ask.call()[2] or _t.give(a) or int(n.treat.left) != 2:
		return "a guest who can't have dairy was offered pancakes: %s" % [ask.call()]
	a.avoid = null
	if ask.call()[2] or not _t.give(a):
		return "a hungry guest did not take a pancake: %s" % [ask.call()]
	if a.state != "fed" or not a.needs.food.done or not a.needs.sweet.done or not a.plated or a.lap == null or int(n.treat.left) != 1:
		return "after a pancake: %s, needs %s, plate %s, left %s" % [a.state, a.needs, a.lap, n.treat]
	if a.lap.find_children("*_p*", "MeshInstance3D", true, false).filter(func(m): return m.visible and String(m.name).right(1).is_valid_int()).size() != 1 or a.spoon.find_child("Treat_eatfork*", true, false) == null:
		return "the plate in the lap does not hold one pancake, or there is no fork"
	Engine.time_scale = 4.0
	var t0 := gs.now
	var least := 1.0
	while a.lap:
		for m in a.lap.get_children():
			if m.visible:
				least = minf(least, m.scale.x)
		if gs.now - t0 > 90.0:
			return "the guest is still at the pancake after 90 s"
		await get_tree().process_frame
	Engine.time_scale = 1.0
	if least > 0.7:
		return "the pancake never got smaller (%.2f)" % least
	a.state = "fed"
	for k in ["mallow", "bread"]:
		n["treat"] = {"k": k, "left": 2, "q": "perfect"}
		if not _t.give(a) or _t.give(a) or int(n.treat.left) != 1:
			return "extras: %s went %s, had %s" % [k, n.treat, a.treats]
	n["treat"] = {"k": "coffee", "left": 2, "q": "plain"}
	if _t.give(a) or a.treat_tip < 6:
		return "a third extra was taken, or the extras tip %d" % a.treat_tip
	gs.rate_guest(a)
	if "marshmallows" not in a.good or MorningTally._dish_word(a) != "pancakes":
		return "the morning says %s, %s" % [MorningTally._dish_word(a), a.good]
	n["treat"] = null
	return ""
