class_name Treats
extends Node3D
## Skillet, toasting fork, bread, pie and coffee (docs/superpowers/specs/2026-12-25-treat-minigames-design.md): where each is made,
## the plate it gives you (`n.treat` {k, left, q}, one at a time, "treat" in `Hands.carried`) and handing it out. Child of the inn.
## Bread and pie go through the Dutch oven as `n.dough` with `doughType` "bread" / "pie": cocoa.gd bakes them and calls `baked`.
## The pads are treat_pads.gd and the CozyTreat classes; guests are handed a helping through Cocoa's usable (`gift_prompt`, `give`).

const SKILLET_AT := Vector3(-0.25, 0.135, -2.17)
const FORK_AT := Vector3(1.30, 0.135, -2.17)
const BREAD_AT := InnDress.BREAD_AT
const BOWL_AT := Vector3(-3.13, 0.882, -2.405)   ## where the dough rises, clear of the rolling pin
const PIE_AT := InnDress.PIE_AT
const COFFEE_AT := InnDress.COFFEE_AT
const RISE := 25.0            ## seconds for the dough to rise by a going fire
const IN_HAND := 1.0          ## a plate's size in your hands (held things are near the eye)
const IN_LAP := Guest.IN_LAP          ## and in a guest's, whose mittens are big
const MOST := 2               ## extras one guest takes in a night
## `one`: what a guest is handed; `many`: the plate; `meal`: a supper; `sweet`: answers a sweet tooth; `dairy`; `body`: warmth from eating one.
const KINDS := {
	"pancakes": {"one": "a pancake", "many": "Pancakes", "meal": true, "sweet": true, "dairy": true, "body": 30.0},
	"panfish": {"one": "some pan-fried fish", "many": "Pan-fried fish", "meal": true, "body": 30.0},
	"cheesetoast": {"one": "cheese toast", "many": "Cheese toast", "dairy": true, "body": 20.0},
	"sausage": {"one": "a sausage", "many": "Sausages", "body": 20.0},
	"mallow": {"one": "a toasted marshmallow", "many": "Marshmallows", "sweet": true, "body": 12.0},
	"bread": {"one": "a slice of warm bread", "many": "Bread", "body": 18.0},
	"pie": {"one": "a slice of pie", "many": "Berry pie", "sweet": true, "body": 25.0},
	"coffee": {"one": "a mug of coffee", "many": "Coffee", "body": 40.0},
	"cider": {"one": "a mug of cider", "many": "Cider", "sweet": true, "body": 40.0},   # from the secret cellar (cellar.gd)
}
const MUGS := ["coffee", "cider"]   ## two on a tray, carried level
const WORD := {"plain": "", "good": "nicely made", "perfect": "perfect"}
const LINES := {
	"pancakes": ["Pancakes at this hour? Yes, please.", "Butter and syrup. I may never leave."],
	"panfish": ["Straight from the pond? You can taste it.", "Crisp on the outside. Just how it should be."],
	"cheesetoast": ["Look at that cheese stretch.", "Toasted over a real fire. Nothing beats it."],
	"sausage": ["Smoky. I could smell these from the porch.", "My grandfather cooked them just like this."],
	"mallow": ["Gooey in the middle! You have done this before.", "I have not had one of these since I was little."],
	"bread": ["Still warm. Listen to that crust.", "The whole inn smells of it. Thank you."],
	"pie": ["Is that a real lattice? By hand?", "Berry pie in the middle of winter. Imagine."],
	"coffee": ["Oh, that is proper coffee.", "Now I can stay up and watch the snow."],
	"cider": ["Where on earth did you get cider this good?", "Tastes like a whole autumn in one mug."],
}
const FAV_LINES := ["My favourite! How did you know?", "Of all the things on the road, I missed this one most."]

var pads: TreatPads
var uses := {}                ## "skillet", "fork", "bread", "pie", "coffee" -> Usable
var _bowl: Node3D             ## the dough rising on the counter
var _tool := ""              ## which tool you have in hand for a pad
var _built := ""


func _init() -> void:
	name = "Treats"


func _ready() -> void:
	for d in [["skillet", SKILLET_AT, 0.05, 0.2, _skillet_prompt, _use_skillet], ["fork", FORK_AT, 0.16, 0.15, _fork_prompt, _use_fork],
			["bread", BREAD_AT, 0.06, 0.16, _bread_prompt, _use_bread], ["pie", PIE_AT, 0.05, 0.14, _pie_prompt, _use_pie], ["coffee", COFFEE_AT, 0.1, 0.15, _coffee_prompt, _use_coffee]]:
		var u := Usable.new()
		u.position = d[1] + Vector3(0, d[2], 0)
		u.radius = 2.2
		u.pick_radius = d[3]
		var ask: Callable = d[4]
		var act: Callable = d[5]
		u.label = func(): return "" if pads.active() else _cocoa()._fmt(ask.call())
		u.used.connect(func(_p):
			var p: Array = ask.call()
			if not p.is_empty() and not p[2] and not pads.active():
				act.call())
		add_child(u)
		uses[d[0]] = u
	pads = TreatPads.new()
	pads.host = self
	var layer := CanvasLayer.new()
	layer.layer = 3
	layer.add_child(pads)
	add_child(layer)
	TreatHands.offer()
	Hands.carried["treat"] = {"has": func(): return not held().is_empty(), "build": _build, "name": func(): return KINDS[held().k].many + " · F" if not held().is_empty() else ""}


func _exit_tree() -> void:
	if Hands.carried.get("treat", {}).get("build", Callable()).get_object() == self:   # only ours, as cocoa.gd
		Hands.carried.erase("treat")
		TreatHands.withdraw()


func _cocoa() -> Cocoa:
	return get_parent().get_node("Cocoa")


func note(text: String) -> void:
	_cocoa().note(text)


func near(at: Vector3, r: float) -> bool:
	return _cocoa().near(at, r)


## What is on your plate, {} for nothing.
static func held() -> Dictionary:
	var h = GameState.n.get("treat")
	return h if h is Dictionary and int(h.get("left", 0)) > 0 else {}


## Why nothing can be started: a prompt, or [] when it can.
func _busy() -> Array:
	if not held().is_empty():
		return ["You still have %s to hand out" % String(KINDS[held().k].many).to_lower(), "", true]
	return ["Your hands are full", _cocoa()._full_why(), true] if _cocoa()._hands_full() else []


func _fire(least: float) -> bool:
	return float(GameState.n.get("fire", 100.0)) >= least


func _give_me(k: String, left: int, q: String) -> void:
	GameState.n["treat"] = {"k": k, "left": left, "q": q}
	Sfx.play("cup_lift" if k in MUGS else "pickup")


func _head(q: String) -> String:
	return {"perfect": "PERFECT! ", "good": "NICELY DONE. "}.get(q, "")


# ---------------------------------------------------------------- the skillet

func _fish() -> int:
	return (GameState.g.get("fishBag", []) as Array).size()


func _skillet_kinds() -> Array:
	return (["pancakes"] if Pantry.of("milk") > 0 else []) + (["panfish"] if _fish() > 0 else [])


func _skillet_prompt() -> Array:
	if not GameState.has_up("skillet"):
		return []
	if not _fire(20.0):
		return ["The skillet needs a hotter fire", "Feed the fire", true]
	if not _busy().is_empty():
		return _busy()
	if _skillet_kinds().is_empty():
		return ["The pantry is bare", "Order a supply crate from the store (B)", true]
	return ["Cook in the skillet", "", false]


func _use_skillet() -> void:
	_choose(_skillet_kinds(), SKILLET_AT, func(k): pads.open(CozySkillet.new(k), SKILLET_AT, _on_skillet.bind(k)))


func _choose(kinds: Array, at: Vector3, start: Callable) -> void:
	if kinds.size() == 1:
		start.call(kinds[0])
	else:
		pads.open(CozyPick.new(kinds), at, func(p): start.call(p.picked()))


func _on_skillet(p: CozyTreat, k: String) -> void:
	var r := p.result()
	if k == "pancakes":   # the batter takes a jug of milk from the pantry
		Pantry.take("milk")
	else:
		var pond := get_parent().get_node_or_null("Pond") as Pond
		if pond:
			pond.take_fish()
	var sweet: bool = k == "pancakes" and SyrupMill.bottles() > 0   # a bottle from Birch Hill (syrup_mill.gd) makes any batch a step better
	if sweet:
		SyrupMill.give(-1)
		r.q = {"plain": "good"}.get(r.q, "perfect")
	_give_me(k, r.n, r.q)
	var lost := int(r.get("lost", 0))
	note(_head(r.q) + ("%s got what hit the floor. " % GameState.g.get("catName", "Biscuit") if lost > 0 else "") + "%s for the guests, or F to eat one." % KINDS[k].many + (" Maple syrup over them, %d left." % SyrupMill.bottles() if sweet else ""))


# ---------------------------------------------------------------- the toasting fork

func _fork_prompt() -> Array:
	if not GameState.has_up("toastfork"):
		return []
	if not _fire(20.0):
		return ["Too few flames to toast over", "Feed the fire", true]
	return _busy() if not _busy().is_empty() else ["Toast something over the fire", "", false]


func _use_fork() -> void:
	_choose(["cheesetoast", "sausage", "mallow"], FORK_AT, func(k): pads.open(CozyToast.new(k), FORK_AT, _on_fork.bind(k)))


func _on_fork(p: CozyTreat, k: String) -> void:
	var r := p.result()
	_give_me(k, r.n, r.q)
	note(_head(r.q) + "%s, hot off the fork. F to eat one." % KINDS[k].many)


# ---------------------------------------------------------------- bread: knead, rise, score, then the oven

func _oven_busy() -> Array:
	var n := GameState.n
	if n.get("dough"):
		return ["Your hands are full", "Bake what you have first", true]
	return ["The Dutch oven is in use", "", true] if n.get("oven", "empty") != "empty" else _busy()


func _bread_prompt() -> Array:
	if not GameState.has_up("bread"):
		return []
	match GameState.n.get("bread", ""):
		"rising":
			return ["The dough is rising", "%d%%" % int(float(GameState.n.get("breadT", 0.0)) * 100.0), true] if _fire(15.0) else ["Too cold for the dough to rise", "Feed the fire", true]
		"risen":
			return _oven_busy() if not _oven_busy().is_empty() else ["Shape and score the loaf", "", false]
	return ["Knead some bread", "", false]


func _use_bread() -> void:
	if GameState.n.get("bread", "") == "risen":
		pads.open(CozyBread.new(true), BREAD_AT, func(p):
			GameState.n["bread"] = ""
			_to_bake("bread", 5, 0.6 * float(GameState.n.get("breadQ", 0.2)) + 0.4 * share(p.result().q))
			note("A fine loaf. Into the Dutch oven on the hearth with it."))
	else:
		pads.open(CozyBread.new(), BREAD_AT, func(p):
			GameState.n["bread"] = "rising"
			GameState.n["breadT"] = 0.0
			GameState.n["breadQ"] = share(p.result().q)
			Sfx.play("flour_puff")
			note(_head(p.result().q) + "Under a cloth it goes. It rises while the fire is going."))


## A word as a number, so the steps of one bake can be averaged.
static func share(q: String) -> float:
	return {"perfect": 1.0, "good": 0.6}.get(q, 0.2)


func _to_bake(k: String, made: int, q: float) -> void:
	var n := GameState.n
	n["dough"] = true
	n["doughType"] = k
	n["doughMade"] = made
	n["doughQ"] = q
	n["doughPerf"] = 0
	n["doughShapes"] = []
	Sfx.play("pickup")


## Cocoa took it out of the oven: `b` is how far it baked, 0.5 golden.
func baked(k: String, made: int, q: float, b: float) -> void:
	var d := absf(b - 0.5)
	var word := CozyTreat.word_of(0.6 * q + 0.4 * (1.0 if d <= 0.13 else (0.6 if d <= 0.3 else 0.0)))
	if d > 0.3 and word == "perfect":
		word = "good"
	if k == "bread":
		Sfx.later(0.4, "crust_crackle")
	_give_me(k, made if b <= 1.0 else maxi(2, made - 2), word)
	note(("THE CRUST IS BLACK. You cut the worst off. " if b > 1.0 else _head(word)) + "%s for the guests, or F to eat a slice." % KINDS[k].many)


# ---------------------------------------------------------------- pie and coffee

func _pie_prompt() -> Array:
	if not GameState.has_up("pie"):
		return []
	return _oven_busy() if not _oven_busy().is_empty() else ["Make a berry pie", "", false]


func _use_pie() -> void:
	pads.open(CozyPie.new(), PIE_AT, func(p):
		_to_bake("pie", 4, share(p.result().q))
		note(_head(p.result().q) + "Into the Dutch oven on the hearth with it."))


func _coffee_prompt() -> Array:
	if not GameState.has_up("coffee"):
		return []
	if not _busy().is_empty():
		return _busy()
	match GameState.n.get("kettle", "empty"):
		"empty":
			return ["Coffee needs hot water", "Put the kettle on", true]
		"heating":
			return ["Waiting for the kettle", "%d%%" % int(float(GameState.n.get("kheat", 0.0)) * 100.0), true]
	return ["Grind some coffee", "", false]


func _use_coffee() -> void:
	pads.open(CozyCoffee.new(), COFFEE_AT, func(p):
		GameState.n["kettle"] = "empty"
		_give_me("coffee", p.result().n, p.result().q)
		note(_head(p.result().q) + "Two mugs of coffee. F to drink one."))


# ---------------------------------------------------------------- guests

## The one a guest likes best, from their name (as Cocoa.cookie_fav); a child's is marshmallows.
static func fav(g) -> String:
	if g.data.get("kid", false):
		return "mallow"
	var h := 5
	for c in String(g.data.get("key", g.data.name)):
		h = (h * 41 + c.unicode_at(0) + 3) & 0xFFFFFFFF
	var all := KINDS.keys()
	all.erase("cider")   # nobody longs for what they cannot know is there
	return all[h % all.size()]


static func as_meal(g, k: String) -> bool:
	return KINDS[k].get("meal", false) and g.state == "sitting" and g.pending().has("food")


func gift_prompt(g) -> Array:
	var h := held()
	if h.is_empty():
		return []
	var K: Dictionary = KINDS[h.k]
	var nm: String = g.data.name
	if K.get("dairy", false) and g.avoid != null and g.avoid.key == "dairy":
		return ["%s can't have dairy" % nm, "", true]
	if h.k in MUGS and g.data.get("kid", false):
		return ["%s is too young for %s" % [nm, h.k], "", true]
	if not as_meal(g, h.k):
		if g.treats.has(h.k):
			return ["%s already had %s" % [nm, K.one], "", true]
		if g.treats.size() >= MOST:
			return ["%s couldn't eat another bite" % nm, "", true]
	return ["Give %s %s" % [nm, K.one], "favourite!" if fav(g) == h.k else "%d left" % int(h.left), false]


func give(g) -> bool:
	var p := gift_prompt(g)
	if p.is_empty() or p[2]:
		return false
	var h := held()
	var liked: bool = fav(g) == h.k
	var d := {"dish": h.k, "tier": h.q, "sweet": KINDS[h.k].get("sweet", false), "tip": {"perfect": 2, "good": 1}.get(h.q, 0) + (2 if liked else 0)}
	var meal := as_meal(g, h.k)
	if not g.receive("food" if meal else "treat", d):
		return false
	if meal:
		Sfx.play("serve")
		GameState.n["served"] = int(GameState.n.get("served", 0)) + 1
	else:
		g.say((FAV_LINES if liked else LINES[h.k]).pick_random())
	_one_less()
	return true


func _one_less() -> void:
	GameState.n.treat.left = int(GameState.n.treat.left) - 1
	if GameState.n.treat.left <= 0:
		GameState.n["treat"] = null


func eat() -> bool:
	var h := held()
	if h.is_empty():
		return false
	Sfx.play({"coffee": "eat_drink", "cider": "eat_drink", "cheesetoast": "eat_crunch"}.get(h.k, "eat_soft"))
	GameState.n["body"] = minf(100.0, float(GameState.n.get("body", 75.0)) + KINDS[h.k].body)
	_one_less()
	note("Lovely. %d left." % int(h.left) if int(h.left) > 0 else "The last one. Worth it.")
	return true


func _unhandled_input(e: InputEvent) -> void:
	if GameState.ui_open or pads.active() or Hands.cat_in_arms() or not (e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F):
		return
	var h := _cocoa()._hands()
	if h and h.held_key_now() == "treat" and eat():
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- what shows: the plate in the hands or the lap, the dough rising

## A plate with `left` helpings still on it.
static func plate(k: String, left: int) -> Node3D:
	var o := Hands.clone_item("Treat_" + k)
	if o == null:
		return null
	for c in o.get_children():
		if c.name == "Tray":   # under the coffees
			continue
		var last := String(c.name).right(1)
		if not last.is_valid_int():   # the pancakes' butter, on whichever is uppermost
			c.position.y -= (3 - mini(left, 3)) * 0.0112
			c.visible = left > 1 or not String(c.name).ends_with("_drip")   # one is not as tall as the syrup runs
		elif k == "bread":   # three slices, then the loaf they came off (4), which stays until the board is empty
			c.visible = last == "4" or int(last) <= left - 2
		else:
			c.visible = int(last) <= left
	return o


func _build(hands: Hands) -> Node3D:
	var h := held()
	if h.is_empty():
		return null
	var g := Node3D.new()
	var o := plate(h.k, int(h.left))
	if o == null:
		return null
	o.scale = Vector3.ONE * IN_HAND
	o.position = Vector3(-0.04, 0.0, 0.03)
	o.rotation = Vector3(0.5, -0.4, 0)
	if h.k in MUGS:   # nearly level, or it would run out
		o.position = Vector3(-0.04, -0.03, 0.03)
		o.rotation = Vector3(0.17, -0.4, 0)
	g.add_child(o)
	if not h.k in MUGS:
		_loose(o, h.k, int(h.left))
	var under := Vector3(0.0, -0.066, 0.06) if h.k in MUGS else Vector3(0.04, -0.035, 0.07)
	_cocoa()._arms(g, hands, {"at": under, "dir": Vector3(0.35, -0.2 if h.k in MUGS else -0.35, 1), "roll": 3.39, "pose": "flat"})
	_built = "%s|%d" % [h.k, int(h.left)]
	return g


## What is on the plate rides loose: a stack of pancakes leans and wobbles, the top one farthest; the rest slide a little.
static func _loose(o: Node3D, k: String, left: int) -> void:
	var what := []
	var ranks := []
	for c in o.get_children():
		var nm := String(c.name)
		var last := nm.right(1)
		if not c is Node3D or not c.visible or not (nm.contains("_p") or nm.ends_with("_top") or nm.ends_with("_drip")):
			continue
		what.append(c)
		ranks.append(0.25 + 0.25 * (int(last) if last.is_valid_int() else left))   # butter and syrup go with the uppermost
	if k == "pancakes":
		Loose.fill(o, what, {"give": 0.013, "grip": 0.15, "spring": 110.0, "damp": 3.2, "tilt": 0.10, "ranks": ranks})
	else:
		Loose.fill(o, what, {"give": 0.009, "grip": 0.6, "ranks": ranks})


## The skillet, the fork or the mill is in your mittens while its pad is up (treat_hands.gd).
func _tool_in_hand(hands: Hands, dt: float) -> void:
	var k := TreatHands.tool(pads.pad) if hands and pads.pad else ""
	if k != _tool:
		if _tool != "":
			TreatHands.taken(get_parent(), _tool, false)
			if hands and hands.extra == _tool:
				hands.extra = ""
		if k != "":
			TreatHands.taken(get_parent(), k, true)
			hands.extra = k
		_tool = k
	if k != "":
		TreatHands.work(hands, pads.pad, dt)


func _process(dt: float) -> void:
	var n := GameState.n
	if n.get("bread", "") == "rising" and _fire(15.0):
		n["breadT"] = float(n.get("breadT", 0.0)) + dt / RISE
		if n.breadT >= 1.0:
			n["bread"] = "risen"
			note("The bread dough has doubled. Score it at the counter.")
	var rising: bool = n.get("bread", "") != "" and GameState.has_up("bread")
	if rising and _bowl == null:
		_bowl = Hands.clone_item("Treat_doughbowl")
		_bowl.position = BOWL_AT
		add_child(_bowl)
	elif not rising and _bowl:
		_bowl.queue_free()
		_bowl = null
	var hands := _cocoa()._hands()
	_tool_in_hand(hands, dt)
	var h := held()
	if hands and hands.held_key == "treat" and not h.is_empty() and _built != "%s|%d" % [h.k, int(h.left)]:
		hands.held_key = "~"   # built again with one less, as Cocoa._refresh_held
