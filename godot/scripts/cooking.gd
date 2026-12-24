class_name Cooking
extends Node3D
## Cooking in the inn (1.0 "Cooking", cabin-keeper.html): the stocked pantry shelves, the ingredient basket, the soup pot
## and the slow pot (`n.pot` / `n.cook`, `n.pot2`), the soup surface with its bubbles, bits and ladle, ladling bowls,
## F to drink one and serving a bowl to a guest. Child of the inn: every position is in the 1.0 cabin's coordinates.
## What you carry is registered in `Hands.carried` ("veg" = the basket, "bowl"). The stir and seasoning minigame is
## stir_game.gd. Guests: any node in group `guests` gets a Usable that calls `guest.receive("food", dish)` while a bowl is held
## (`dish` = {dish, ings, q, sp, cold, tier}; receive returns true when the guest took it).
## shortcut: the fish ingredient (`ing_prompt("fish")`, the pond's bucket) shows no fish in the basket model, no steam or splash droplets (particles PR), no
## pop-up text or sounds (notes go to the HUD line, audio PR).

const GOLDEN_STIRS := 5   ## perfect circles in a row for the golden swirl
const POT_AT := Vector3(0.38, 0.55, -2.5)
const POT2_AT := Vector3(-0.44, 0.3, -2.58)
const PANTRY_AT := Vector3(-3.72, 0.0, -2.15)
const COOL := 110.0            ## seconds ready soup lasts before it goes lukewarm
const SOUP_R := 0.18
const BIG := ["Ing_oats", "Ing_barley", "Ing_milk", "Ing_cream"]

var pot_use: Usable
var pot2_use: Usable
var ing_use := {}              ## ingredient key -> [Usable, ...]
var stir: StirGame
var soup: MeshInstance3D       ## the soup surface (rotates with the stir)
var ladle: Node3D              ## the ladle's pivot, at the pot's middle
var _pot: Node3D
var _mat: ShaderMaterial
var _bubbles: Array[MeshInstance3D] = []
var _bits: Array[MeshInstance3D] = []
var _slow_soup: MeshInstance3D
var _built := {}               ## held key -> what the held model was built from (a change rebuilds it)
var _kitchen: Node3D


func _init() -> void:
	name = "Cooking"


func _ready() -> void:
	_kitchen = (load("res://assets/models/kitchen.glb") as PackedScene).instantiate()
	_build_pot()
	_stock_pantry()
	pot_use = _usable(POT_AT, 2.4, 0.35, 0.05)
	pot_use.label = func(): return _fmt(pot_prompt())
	pot_use.used.connect(func(_p): _use_pot())
	pot2_use = _usable(POT2_AT + Vector3(0, 0.15, 0), 2.2, 0.3, 0.0)
	pot2_use.label = func(): return _fmt(pot2_prompt())
	pot2_use.used.connect(func(_p): _use_pot2())
	stir = StirGame.new()
	stir.cook = self
	stir.stir_result.connect(_on_stir_result)
	stir.season_done.connect(_on_season_done)
	var layer := CanvasLayer.new()
	layer.layer = 3
	layer.add_child(stir)
	add_child(layer)
	Hands.carried["veg"] = {"has": func(): return not _basket().is_empty(), "build": _build_basket,
		"name": func(): return ("%s basket" % Recipes.RECIPES[GameState.n.veg].short) if GameState.n.get("veg") else "Unfinished basket"}
	Hands.carried["bowl"] = {"has": func(): return bool(GameState.n.get("bowl")), "build": _build_bowl,
		"name": func(): return "%s %s · F" % [Recipes.TIER_WORD[_tier(GameState.n)], Recipes.RECIPES[GameState.n.bowlDish].short.to_lower() if GameState.n.get("bowlDish") else "soup"]}
	var args := OS.get_cmdline_user_args()
	if "--cook-shots" in args:
		_shots(args[args.find("--cook-shots") + 1])


func _exit_tree() -> void:
	if is_instance_valid(_kitchen) and not _kitchen.is_inside_tree():   # the model library was never added: free it with the scene
		_kitchen.free()
	for k in ["veg", "bowl"]:   # the registrations point at this node; only ours: a newer inn (the title's backdrop inn leaves after the game's is built) has its own
		if Hands.carried.get(k, {}).get("build", Callable()).get_object() == self:
			Hands.carried.erase(k)


func _usable(at: Vector3, radius: float, pick_r: float, pick_h: float) -> Usable:
	var u := Usable.new()
	u.position = at
	u.radius = radius
	u.pick_radius = pick_r
	u.pick_height = pick_h
	add_child(u)
	return u


## [title, sub line, blocked] as 1.0's promptFor returns it, as one HUD line.
func _fmt(p: Array) -> String:
	if p.is_empty():
		return ""
	var head: String = p[0] if p[2] else "E: " + String(p[0]).left(1).to_lower() + String(p[0]).substr(1)
	return head + (" · " + p[1] if p[1] != "" and String(p[1]).length() <= 14 else "")   # only a short status (42%, golden: now!) rides along; the how-to lives in the notebook


func _n() -> Dictionary:
	return GameState.n


func _basket() -> Array:
	if not _n().has("basket"):
		_n()["basket"] = []
	return _n().basket


func _hands() -> Hands:
	var p := get_tree().get_first_node_in_group("player")
	return p.hands if p and "hands" in p else null


func near_pot(r: float) -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var q := to_global(POT_AT)
	return p != null and Vector2(p.global_position.x - q.x, p.global_position.z - q.z).length() <= r


static func _tier(n: Dictionary) -> String:
	return Recipes.dish_tier(n.get("bowlQ", 0), n.get("bowlSp", 0))


func _note(text: String) -> void:
	get_tree().call_group("hud", "note", text)


# ---------------------------------------------------------------- carrying (1.0 carrying, handsFull, takeBowl)

func carry_slots() -> int:
	return 1 + (1 if GameState.has_up("backpack") else 0) + (1 if GameState.has_up("backpack2") else 0)


func carrying() -> int:
	var n := _n()
	var c := 0
	if n.get("bowl"):
		c += 1 + (n.get("spareBowls", []) as Array).size()
	for k in ["cup", "log", "dough", "blanket", "crate"]:
		c += 1 if n.get(k) else 0
	c += 1 if not _basket().is_empty() else 0
	c += 1 if int(n.get("cookies", 0)) > 0 else 0
	return c


func hands_full() -> bool:
	return carrying() >= carry_slots()


func full_why() -> String:
	return "A rucksack from the store holds more" if carry_slots() == 1 else ("A bigger pack from the store holds more" if carry_slots() == 2 else "")


func take_bowl(b: Dictionary) -> void:
	Sfx.play("ladle")
	var n := _n()
	if n.get("bowl"):
		if not n.has("spareBowls"):
			n["spareBowls"] = []
		n.spareBowls.append(b)
		_note("Into the pack. %d bowls to hand out." % (1 + n.spareBowls.size()))
		return
	_set_bowl(b)


func _set_bowl(b: Dictionary) -> void:
	var n := _n()
	n["bowl"] = true
	n["bowlDish"] = b.dish
	n["bowlIngs"] = b.ings
	n["bowlQ"] = b.q
	n["bowlSp"] = b.get("sp", 0)
	n["bowlCold"] = b.cold


## 1.0 drinkSoup(), bowl part: warm all the way down.
func drink() -> bool:
	var n := _n()
	if not n.get("bowl"):
		return false
	n["bowl"] = false
	Sfx.play("sip")
	n["body"] = minf(100.0, float(n.get("body", 75.0)) + 35.0)
	_note("Warm all the way down.")
	return true


## The bowl in your hands as the dish a guest is given.
func dish_now() -> Dictionary:
	var n := _n()
	return {"dish": n.bowlDish, "ings": n.get("bowlIngs", []), "q": n.get("bowlQ", 0), "sp": n.get("bowlSp", 0),
		"cold": n.get("bowlCold", false), "tier": _tier(n)}


func serve(g: Node) -> bool:
	if not _n().get("bowl") or not g.has_method("receive"):
		return false
	var took = g.receive("food", dish_now())
	if took:
		Sfx.play("serve")
		_n()["bowl"] = false
		_n()["served"] = int(_n().get("served", 0)) + 1
	return bool(took)


# ---------------------------------------------------------------- the pantry (1.0 stockPantry) and ingredients

func _put(model: String, y: float, z: float, s := 1.0, ry := 0.0, x := 0.0, shelf: Node3D = null) -> void:
	var o := Hands.clone_item(model)
	if o == null:
		return
	o.position = Vector3(x, y, z)
	o.scale = Vector3.ONE * s
	o.rotation.y = ry
	shelf.add_child(o)
	if model.begins_with("Ing_") and model != "Ing_cocoa":   # cocoa is the kettle's: it is only stocked here
		var k := model.trim_prefix("Ing_")
		var u := Usable.new()
		u.position = Vector3(x, y + 0.03, z)
		u.radius = 1.7
		u.pick_radius = 0.055
		u.label = func(): return _fmt(ing_prompt(k))
		u.used.connect(func(_p): _use_ing(k))
		shelf.add_child(u)
		if not ing_use.has(k):
			ing_use[k] = []
		ing_use[k].append(u)


func _stock_pantry() -> void:
	var sh := Node3D.new()
	sh.name = "PantryStock"
	sh.position = PANTRY_AT
	add_child(sh)
	var S1 := 0.139
	var S2 := 0.639
	var S3 := 1.139
	var S4 := 1.639
	var F := 0.014
	# bottom shelf: four crates of root vegetables, neatly packed
	var grid := func(name: String, z: float, cols: int, rows: int, s: float, y: float, dx := 0.07, dz := 0.075) -> void:
		for i in cols:
			for j in rows:
				_put(name, y, z + (j - (rows - 1) / 2.0) * dz, s, 0.4 if (i + j) % 2 else -0.3, -0.02 + (i - (cols - 1) / 2.0) * dx, sh)
	for zc in [-0.48, -0.16, 0.16, 0.48]:
		_put("Item_crate", S1, zc, 1.0, 0.0, -0.02, sh)
	grid.call("Ing_potato", -0.48, 2, 3, 0.9, S1 + F)
	_put("Ing_potato", S1 + F + 0.045, -0.48, 0.9, 1.2, -0.02, sh)
	grid.call("Ing_onion", -0.16, 2, 3, 0.9, S1 + F)
	_put("Ing_onion", S1 + F + 0.05, -0.16 + 0.03, 0.9, 0.5, -0.02, sh)
	grid.call("Ing_turnip", 0.16, 2, 2, 0.95, S1 + F, 0.085, 0.1)
	grid.call("Ing_mushroom", 0.48, 2, 3, 1.05, S1 + F)
	# second shelf, fresh things: milk at one end, cream at the other, carrots and corn in between
	_put("Ing_milk", S2, -0.52, 1, 0.3, -0.04, sh)
	_put("Ing_milk", S2, -0.38, 1, -0.4, -0.04, sh)
	for k in 4:
		_put("Ing_carrot", S2, -0.2 + k * 0.048, 1, (k - 1.5) * 0.12, -0.04, sh)
	_put("Ing_corn", S2, 0.1, 1, 0.06, -0.04, sh)
	_put("Ing_corn", S2, 0.19, 1, -0.05, -0.04, sh)
	_put("Ing_corn", S2 + 0.05, 0.145, 1, 0.01, -0.045, sh)
	_put("Ing_cream", S2, 0.38, 1, 0.5, -0.04, sh)
	_put("Ing_cream", S2, 0.5, 1, -0.2, -0.04, sh)
	# third shelf, the dry stores: a sack at each end, cocoa and honey lined up in the middle
	_put("Ing_oats", S3, -0.47, 0.95, 0.3, -0.06, sh)
	_put("Ing_barley", S3, 0.47, 0.95, -0.4, -0.06, sh)
	_put("Ing_cocoa", S3, -0.25, 1, 0.2, -0.05, sh)
	for k in 3:
		_put("Ing_honey", S3, -0.11 + k * 0.11, 1, k * 0.9, -0.05, sh)
	_put("Ing_cocoa", S3, 0.25, 1, -0.3, -0.05, sh)
	# top shelf, the spares: a basket, a stack of mugs for cocoa nights, spare honey, a stack of cocoa tins
	var bk := Hands.clone_item("Item_basket")
	if bk:
		bk.position = Vector3(-0.03, S4, -0.47)
		bk.scale = Vector3.ONE * 0.7
		bk.rotation.y = 1.2
		sh.add_child(bk)
	for i in 3:   # the third mug balanced on the first two, rim down
		var mz: float = [-0.17, -0.06, -0.115][i]
		var up := i == 2
		var m := Hands.clone_item("Item_mug")
		if m == null:
			continue
		m.position = Vector3(-0.03, S4 + 0.21 if up else S4, mz)
		m.rotation = Vector3(PI if up else 0.0, i * 1.4 + 0.3, 0)
		sh.add_child(m)
		for c in m.find_children("CocoaTop", "Node3D", true, false):
			c.visible = false
	_put("Ing_honey", S4, 0.15, 1, 0.4, -0.05, sh)
	_put("Ing_honey", S4, 0.26, 1, 1.1, -0.05, sh)
	_put("Ing_cocoa", S4, 0.44, 1, 0.3, -0.04, sh)
	_put("Ing_cocoa", S4, 0.55, 1, -0.2, -0.06, sh)
	_put("Ing_cocoa", S4 + 0.11, 0.495, 1, 0.6, -0.05, sh)


## 1.0 promptFor 'ing_*': [title, sub line, blocked].
func ing_prompt(k: String) -> Array:
	var I: Dictionary = Recipes.ING[k]
	if k == "fish":   # the pond's pail (port PR 16, pond.gd)
		var fish_n: int = (GameState.g.get("fishBag", []) as Array).size()
		if fish_n == 0:
			return ["The fish bucket is empty", "Catch something at the pond behind the cabin", true]
		if not GameState.has_up("fishstew"):
			return ["%d fish in the bucket" % fish_n, "You'll need the fisherman's stew recipe to cook them. Or sell them to Old Halvard.", true]
	var b := _basket()
	if _n().get("crate"):
		return []   # a crate in your arms: the pantry offers to unpack it (port PR 14, visitors.gd)
	if int(GameState.g.get("stock", 10)) <= 0 and b.is_empty():
		return ["The pantry is bare", "Order a supply crate from the store (B)", true]
	if b.is_empty() and hands_full():
		return ["Your hands are full", full_why(), true]
	if k in b:
		return ["Already in your basket", Recipes.ings_word(b), true]
	if b.size() >= 3:
		return ["Your basket is full", "Tip it into the pot", true]
	if b.is_empty() and not Recipes.can_add_ing(b, k):
		return ["You have no recipe for " + I.word + " yet", "Recipes unlock in the store (B)", true]
	if not Recipes.can_add_ing(b, k):
		return ["That doesn't go with " + Recipes.ings_word(b), "Check the Recipes page in your notebook (J)", true]
	var next = Recipes.basket_dish(b + [k])
	var sub := ""
	if next != null:
		var P: Dictionary = Recipes.RECIPE_PARTS[next]
		sub = "makes " + Recipes.RECIPES[next].name.to_lower()
		if b.size() + 1 < 3 and P.extra != "" and not (b + [k]).has(P.extra):
			sub += " · %s optional" % P.extra
	elif not b.is_empty():
		sub = "with " + Recipes.ings_word(b)
	else:
		sub = "%d baskets left" % int(GameState.g.get("stock", 10))
	return ["Add " + I.word, sub, false]


func _use_ing(k: String) -> void:
	var p := ing_prompt(k)
	if p.is_empty() or p[2]:
		return
	var n := _n()
	var b := _basket()
	if b.is_empty():
		GameState.g["stock"] = maxi(0, int(GameState.g.get("stock", 10)) - 1)
		if GameState.g.stock == 2:
			_note("The pantry is running low. Only 2 baskets left. Order a supply crate from the store (B).")
	var was = n.get("veg")
	if k == "fish":   # the cheapest fish leaves the pail (1.0 fishTake)
		var pond := get_parent().get_node_or_null("Pond") as Pond
		if pond:
			pond.take_fish()
		n["fishUsed"] = int(n.get("fishUsed", 0)) + 1
	b.append(k)
	n["veg"] = Recipes.basket_dish(b)
	if n.veg and not was:
		var P: Dictionary = Recipes.RECIPE_PARTS[n.veg]
		_note("That makes %s.%s" % [Recipes.RECIPES[n.veg].name.to_lower(),
			(" Add %s if you like, or take it to the pot." % Recipes.ING[P.extra].a) if b.size() < 3 else " Take it to the pot."])


# ---------------------------------------------------------------- the pot (1.0 case 'pot')

func pot_prompt() -> Array:
	var n := _n()
	var st: String = n.get("pot", "empty")
	var rn := float(n.get("readyT", 0.0))
	if st == "ready" and rn >= COOL and n.get("veg"):
		return ["Tip out the cold soup and start fresh", Recipes.RECIPES[n.veg].name.to_lower(), false]
	if st == "ready":
		if hands_full():
			return ["Your hands are full", full_why(), true]
		return ["Ladle a bowl of " + Recipes.RECIPES[n.potDish].name.to_lower(), "%d left%s" % [n.bowls, " · into your pack" if n.get("bowl") else ""], false]
	if st == "cooking":
		if float(n.get("fire", 100.0)) < 25.0:
			return ["Too cold to simmer", "Feed the fire", true]
		return ["Stir the pot", "%d%%" % int(float(n.cook) * 100.0), false]
	if n.get("veg"):
		return ["Tip the basket into the pot", Recipes.RECIPES[n.veg].name.to_lower() + " · " + Recipes.ings_word(_basket()), false]
	if not _basket().is_empty():
		return ["Not a whole recipe yet", "You have " + Recipes.ings_word(_basket()), true]
	return ["The pot is empty", "Fill a basket at the pantry", true]


func _use_pot() -> void:
	var p := pot_prompt()
	if p.is_empty() or p[2]:
		return
	var n := _n()
	if n.get("pot") == "ready" and float(n.get("readyT", 0.0)) >= COOL and n.get("veg"):
		n["pot"] = "empty"
		n["bowls"] = 0
		n["potCount"] = 0
		n["readyT"] = 0.0
	if n.get("pot") == "ready":
		take_bowl({"dish": n.potDish, "ings": (n.get("potIngs", []) as Array).duplicate(), "q": n.get("potQ", 0),
			"sp": n.get("seasonPts", 0.0), "cold": float(n.get("readyT", 0.0)) >= COOL})
		n["bowls"] = int(n.bowls) - 1
		if n.bowls <= 0:
			n["pot"] = "empty"
			n["potCount"] = 0
			n["cook"] = 0.0
		return
	if n.get("pot") == "cooking":
		stir.grab(true)
		return
	if n.get("veg"):
		n["seasonN"] = 0
		n["seasonPts"] = 0.0
		n["goodStirs"] = 0
		n["potQ"] = 0
		n["stirPts"] = 0
		n["stirCombo"] = 0
		n["stirPerf"] = 0
		n["boilAt"] = (0.3 + randf() * 0.3) if randf() < 0.3 else 0.0
		n["boilDone"] = false
		n["boilT"] = 0.0
		n["potDish"] = n.veg
		n["potIngs"] = _basket().duplicate()
		n["veg"] = null
		n["basket"] = []
		n["potCount"] = 3
		n["pot"] = "cooking"
		n["cook"] = 0.0
		_note("The %s is on. Keep the fire going." % Recipes.RECIPES[n.potDish].name.to_lower())


# ---------------------------------------------------------------- the slow pot (1.0 case 'pot2')

func pot2_prompt() -> Array:
	var n := _n()
	var P: Dictionary = n.get("pot2", {})
	if not GameState.has_up("pot2") or P.is_empty():
		return []
	if P.state == "ready" and float(P.readyT) >= COOL and n.get("veg"):
		return ["Tip out the cold pot and start fresh", Recipes.RECIPES[n.veg].name.to_lower(), false]
	if P.state == "ready":
		if hands_full():
			return ["Your hands are full", full_why(), true]
		return ["Ladle a bowl of " + Recipes.RECIPES[P.dish].name.to_lower(), "%d left · slow-cooked%s" % [P.bowls, " · into your pack" if n.get("bowl") else ""], false]
	if P.state == "cooking":
		if float(n.get("fire", 100.0)) < 25.0:
			return ["The slow pot is off the boil", "Feed the fire", true]
		return ["The slow pot is simmering", "%d%% · it looks after itself" % int(float(P.cook) * 100.0), true]
	if n.get("veg"):
		return ["Tip the basket into the slow pot", Recipes.RECIPES[n.veg].name.to_lower() + " · cooks by itself, no stirring", false]
	if not _basket().is_empty():
		return ["Not a whole recipe yet", "You have " + Recipes.ings_word(_basket()), true]
	return ["The slow pot is empty", "Fill a basket at the pantry", true]


func _use_pot2() -> void:
	var p := pot2_prompt()
	if p.is_empty() or p[2]:
		return
	var n := _n()
	var P: Dictionary = n.pot2
	if P.state == "ready" and float(P.readyT) >= COOL and n.get("veg"):
		P.state = "empty"
		P.bowls = 0
		P.readyT = 0.0
	if P.state == "ready":
		take_bowl({"dish": P.dish, "ings": (P.ings as Array).duplicate(), "q": 1, "sp": 0, "cold": float(P.readyT) >= COOL})
		P.bowls = int(P.bowls) - 1
		if P.bowls <= 0:
			P.state = "empty"
			P.dish = null
		return
	if P.state == "empty" and n.get("veg"):
		P.dish = n.veg
		P.ings = _basket().duplicate()
		n["veg"] = null
		n["basket"] = []
		P.state = "cooking"
		P.cook = 0.0
		_note("The %s goes in the slow pot. It will simmer by itself while the fire is hot." % Recipes.RECIPES[P.dish].name.to_lower())


# ---------------------------------------------------------------- the clock (1.0 updateNight, soup and slow pot)

func _tick(dt: float) -> void:
	var n := _n()
	var fire := float(n.get("fire", 100.0))
	if not n.get("bowl") and not (n.get("spareBowls", []) as Array).is_empty():
		_set_bowl(n.spareBowls.pop_front())   # the next bowl out of the pack
	if n.get("pot") == "ready":
		var was := float(n.get("readyT", 0.0))
		n["readyT"] = was + dt * (0.5 if fire > 50.0 else 1.0)   # a hot fire keeps it warm longer
		if was < COOL and n.readyT >= COOL:
			_note("The soup in the pot has gone lukewarm. Serve it anyway, or cook a fresh pot.")
	if n.get("pot") == "cooking" and fire >= 25.0:
		n["cook"] = float(n.cook) + dt / 35.0
		if float(n.get("boilAt", 0.0)) > 0.0 and not n.get("boilDone") and n.cook >= n.boilAt:
			n["boilDone"] = true
			n["boilT"] = 7.0
			n["boilTamed"] = 0
			_note("The pot is boiling hard! Quick stirs tame it, and each perfect one counts double.")
		if float(n.get("boilT", 0.0)) > 0.0:
			n["boilT"] = float(n.boilT) - dt
			if n.boilT <= 0.0 and int(n.get("boilTamed", 0)) >= 2:
				_note("BOIL TAMED! The pot settles to a happy simmer")
		if n.cook >= 1.0:
			n["readyT"] = 0.0
			n["pot"] = "ready"
			n["bowls"] = 4 if GameState.has_up("bigpot") else 2
			if n.has("chores"):
				n.chores["soup"] = true
			_note("The %s is ready. It smells like Ada's." % Recipes.RECIPES[n.potDish].name.to_lower())
			Sfx.play("gift")
	var P: Dictionary = n.get("pot2", {})
	if GameState.has_up("pot2") and not P.is_empty():
		if P.state == "cooking" and fire >= 25.0:
			P.cook = float(P.cook) + dt / 55.0
			if P.cook >= 1.0:
				P.state = "ready"
				P.readyT = 0.0
				P.bowls = 3 if GameState.has_up("bigpot") else 2
				_note("The slow pot of %s is ready." % Recipes.RECIPES[P.dish].name.to_lower())
				Sfx.play("ding")
		if P.state == "ready":
			var was2 := float(P.readyT)
			P.readyT = was2 + dt * (0.5 if fire > 50.0 else 1.0)
			if was2 < COOL and P.readyT >= COOL:
				_note("The slow pot has gone lukewarm.")


func _on_stir_result(grade: String, why: String) -> void:
	var n := _n()
	n["stirHit"] = true
	Sfx.play("bubble")   # 1.0 stirResult: SFX.bubble(), and again 110 ms later
	get_tree().create_timer(0.11).timeout.connect(Sfx.play.bind("bubble"))
	if grade == "miss":
		n["stirCombo"] = 0
		n["stirPerf"] = 0
		n["stirPts"] = maxi(0, int(n.get("stirPts", 0)) - 1)
		n["cook"] = minf(0.99, float(n.cook) + 0.01)
		_note("SLOSH! Easy, it's slopping over the rim" if why == "fast" else "TOO SLOW. Stir a little quicker")
		return
	var boil := float(n.get("boilT", 0.0)) > 0.0
	var perfect := grade == "perfect"
	n["stirCombo"] = int(n.get("stirCombo", 0)) + 1
	n["stirPerf"] = int(n.get("stirPerf", 0)) + 1 if perfect else 0
	var golden: bool = perfect and int(n.stirPerf) % GOLDEN_STIRS == 0   # five perfect circles in a row: the broth swirls gold
	n["stirPts"] = int(n.get("stirPts", 0)) + (2 if perfect else 1) * (2 if boil else 1)
	n["goodStirs"] = int(n.get("goodStirs", 0)) + 1
	if boil:
		n["boilTamed"] = int(n.get("boilTamed", 0)) + 1
	n["cook"] = minf(0.99, float(n.cook) + (0.07 if perfect else 0.04))
	Sfx.combo(n.stirCombo, perfect)   # 1.0 comboNote: Good rings a fifth, Great an octave with a high shimmer, rising with the combo
	var before := int(n.get("potQ", 0))
	n["potQ"] = mini(3, int(n.stirPts) / 3)
	if golden:
		stir.pad.golden()
		Sfx.jackpot()
		_note("GOLDEN SWIRL! " + ("A three-star pot, guests will notice" if n.potQ >= 3 else "%d perfect circles in a row" % n.stirPerf))
	elif n.potQ > before:
		_note("CHEF'S TOUCH! A three-star pot, guests will notice" if n.potQ >= 3 else "POT %s%s  Keep that steady rhythm" % ["*".repeat(n.potQ), "-".repeat(3 - n.potQ)])
	else:
		_note(("LOVELY STIR" + (" x%d" % n.stirCombo if n.stirCombo > 1 else "")) if perfect else "GOOD STIR. Find the gold pace")


func _on_season_done(grade: String, kind: String) -> void:
	var what := "salt" if kind == "salt" else "herbs"
	match grade:
		"perfect":
			Sfx.combo(3 + int(_n().get("seasonN", 0)), true)   # 1.0 finishSeason: comboNote(3 + seasonN, true)
			_note("JUST ENOUGH SALT. Now a pinch of herbs" if what == "salt" else "PERFECT HERBS. This pot is going to sing")
		"good":
			_note("A PINCH OF SALT. Nice, gold is even better" if what == "salt" else "A PINCH OF HERBS. Nice, gold is even better")
		"salty":
			_note("TOO SALTY. Easy on the pinch next time")
		_:
			_note("A LITTLE BLAND. A touch more next time")


# ---------------------------------------------------------------- guests and F

func _guest_usables() -> void:
	for g in get_tree().get_nodes_in_group("guests"):
		if g is Node3D and not g.has_meta("cook_use"):
			var u := Usable.new()
			u.radius = 2.4
			u.pick_radius = 0.5
			u.pick_height = 1.1
			u.label = func():
				var h := _hands()
				if not _n().get("bowl") or h == null or h.held_key_now() != "bowl":
					return ""
				var who = g.get("data")
				return "E: give %s the %s" % [who.name if who else "them", Recipes.RECIPES[_n().bowlDish].short.to_lower()]
			u.used.connect(func(_p): serve(g))
			g.add_child(u)
			g.set_meta("cook_use", u)


func _unhandled_input(e: InputEvent) -> void:
	if GameState.ui_open or Hands.cat_in_arms():
		return
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F and drink():
		get_viewport().set_input_as_handled()   # F is also the car's: drinking comes first when you hold a bowl


# ---------------------------------------------------------------- what you hold (1.0 buildHeld 'bowl' and 'basket')

func _build_bowl(hands: Hands) -> Node3D:
	var n := _n()
	var g := Node3D.new()
	var o := Hands.clone_item("Item_bowl")
	if o == null:
		return null
	o.scale = Vector3.ONE * 1.25
	o.position = Vector3(-0.06, -0.02, 0.05)
	o.rotation.y = -0.4
	for m in o.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i)
			if mat is BaseMaterial3D and mat.resource_name == "Soup":
				var c := mat.duplicate() as BaseMaterial3D
				c.albedo_color = Recipes.color(n.get("bowlDish"))
				mi.set_surface_override_material(i, c)
	g.add_child(o)
	var arm := hands._make_arm({"at": Vector3(0.0, -0.05, 0.07), "dir": Vector3(0.32, -0.35, 1.0), "roll": 3.34, "pose": "flat"}, false)
	if arm:
		g.add_child(arm)
	_built["bowl"] = str(n.get("bowlDish"))
	return g


func _build_basket(hands: Hands) -> Node3D:
	var g := Node3D.new()
	var o := Hands.clone_item("Item_basket")
	if o == null:
		return null
	o.scale = Vector3.ONE * 0.95
	o.position = Vector3(-0.08, -0.13, -0.04)   # by its handle, the handle top in your fist, the basket in view (lower and it sits under the screen edge)
	g.add_child(o)
	var b := _basket()
	for i in b.size():
		var model = Recipes.ING[b[i]].model
		var ing := Hands.clone_item(model) if model else null
		if ing == null:
			continue
		ing.scale = Vector3.ONE * (0.55 if model in BIG else 0.85)
		ing.position = Vector3((i - 1) * 0.072, 0.106 + (0.004 if i == 1 else 0.0), (i % 2) * 0.035 - 0.015)
		ing.rotation.y = i * 1.3
		o.add_child(ing)
	var S := {"part": "HandleCore", "top": true}
	var spec := hands._seat_spec(g, g, S)
	if not spec.is_empty():
		var arm := hands._make_arm(spec, false)
		if arm:
			g.add_child(arm)
			hands._seat_contact(g, arm, S)
	_built["veg"] = ",".join(b)
	return g


## A held model is built once; when what it shows changes (another bowl, another ingredient) rebuild it.
func _refresh_held() -> void:
	var h := _hands()
	if h == null or not _built.has(h.held_key):
		return
	var now := ",".join(_basket()) if h.held_key == "veg" else str(_n().get("bowlDish"))
	if now != _built[h.held_key]:
		h.held_key = "~"   # Hands._process sees a different key and builds again


# ---------------------------------------------------------------- the soup you see (1.0 pot.userData, updateSoup)

const SOUP_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 tint : source_color = vec4(0.79, 0.47, 0.18, 1.0);
uniform float hot = 1.0;
float wave(vec2 p, float t) {
	float r = length(p);
	return (sin(p.x * 40.0 + t * 3.1) * 0.5 + sin(p.y * 34.0 - t * 2.4) * 0.5 + sin(r * 55.0 - t * 5.0) * 0.4) * 0.0035 * hot * (1.0 - r / 0.19);
}
void vertex() {
	vec2 p = VERTEX.xz;
	float t = TIME;
	VERTEX.y += wave(p, t);
	float e = 0.004;
	NORMAL = normalize(vec3(wave(p - vec2(e, 0.0), t) - wave(p + vec2(e, 0.0), t), 2.0 * e, wave(p - vec2(0.0, e), t) - wave(p + vec2(0.0, e), t)));
}
void fragment() {
	ALBEDO = tint.rgb;
	EMISSION = vec3(0.227, 0.102, 0.02);
	ROUGHNESS = 0.35;
}
"""


func _disc(r: float, seg: int, rings: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var ring := func(i: int, k: int) -> Vector3:
		var a := k / float(seg) * TAU
		var rr := r * i / float(rings)
		return Vector3(cos(a) * rr, 0, sin(a) * rr)
	for i in rings:
		for k in seg:
			var a: Vector3 = ring.call(i, k)
			var b: Vector3 = ring.call(i, k + 1)
			var c: Vector3 = ring.call(i + 1, k + 1)
			var d: Vector3 = ring.call(i + 1, k)
			if i == 0:
				for v in [a, d, c]:
					st.add_vertex(v)
			else:
				for v in [a, d, c, a, c, b]:
					st.add_vertex(v)
	return st.commit()


static var _soup_shader: Shader


static func soup_shader() -> Shader:   # one for all, so it compiles once (LoadingScreen._warm_shaders)
	if _soup_shader == null:
		_soup_shader = Shader.new()
		_soup_shader.code = SOUP_SHADER
	return _soup_shader


func _build_pot() -> void:
	_pot = Node3D.new()
	_pot.name = "PotSoup"
	_pot.position = POT_AT
	add_child(_pot)
	soup = MeshInstance3D.new()
	soup.mesh = _disc(SOUP_R, 24, 6)
	_mat = ShaderMaterial.new()
	_mat.shader = soup_shader()
	soup.material_override = _mat
	soup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	soup.visible = false
	_pot.add_child(soup)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.91, 0.66, 0.38, 0.85)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.roughness = 0.2
	var sphere := SphereMesh.new()   # tiny effect specks, not props: a few triangles each
	sphere.radius = 0.012
	sphere.height = 0.024
	sphere.radial_segments = 8
	sphere.rings = 4
	sphere.material = bm
	for i in 7:
		var b := MeshInstance3D.new()
		b.mesh = sphere
		b.visible = false
		b.set_meta("t", -randf())
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		soup.add_child(b)
		_bubbles.append(b)
	var chunk := SphereMesh.new()
	chunk.radius = 0.016
	chunk.height = 0.03
	chunk.radial_segments = 5
	chunk.rings = 3
	var cols := [0xE07B2C, 0xF2E6C8, 0x6E8B4A, 0xE07B2C, 0xD9A55A]
	for i in 5:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color.hex((cols[i] << 8) | 0xFF)
		m.roughness = 0.8
		var c := MeshInstance3D.new()
		c.mesh = chunk
		c.material_override = m
		c.set_meta("a", i * 1.26)
		c.set_meta("r", 0.05 + (i % 3) * 0.035)
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		soup.add_child(c)
		_bits.append(c)
	# a wooden ladle resting in the pot; it sweeps round the pot when you stir (kitchen.glb, built in Blender)
	ladle = Node3D.new()
	ladle.name = "LadlePivot"
	_pot.add_child(ladle)
	var ld := _kitchen.find_child("Kitchen_ladle", true, false)
	if ld:
		var l := ld.duplicate() as Node3D
		l.transform = Transform3D(Basis(Vector3.BACK, -0.42), Vector3(0.075, -0.05, 0))
		ladle.add_child(l)


func _look(dt: float) -> void:
	var n := _n()
	var count := int(n.get("potCount", 0))
	soup.visible = count > 0
	var t := Time.get_ticks_msec() / 1000.0
	var hot := 1.0 if n.get("pot") == "cooking" and float(n.get("fire", 100.0)) >= 25.0 else (0.55 if n.get("pot") == "ready" else 0.15)
	if soup.visible:
		soup.position.y = -0.05 + mini(count, 3) * 0.03
		_mat.set_shader_parameter("tint", Recipes.color(n.get("potDish")))
		_mat.set_shader_parameter("hot", hot)
		for b in _bubbles:
			var k: float = b.get_meta("t") + dt * (0.6 + hot * 1.4)
			if k >= 1.0:
				k = -randf() * (1.5 - hot)
				var a := randf() * TAU
				var r := randf() * 0.13
				b.position = Vector3(cos(a) * r, 0, sin(a) * r)
			b.set_meta("t", k)
			b.visible = k > 0.0 and hot > 0.2
			if b.visible:
				b.scale = Vector3.ONE * (0.3 + k * 1.1)
				b.position.y = 0.004 + k * 0.006
		for i in _bits.size():
			var c := _bits[i]
			var a: float = c.get_meta("a") + t * 0.25 * (1.0 + hot)
			c.position = Vector3(cos(a) * c.get_meta("r"), 0.004 + sin(t * 2.0 + i) * 0.003 * (1.0 + hot), sin(a) * c.get_meta("r"))
			c.rotation = Vector3(t + i, t * 0.7, 0)
	if stir.stir.is_empty():
		ladle.rotation.y = stir.stir_base + sin(t * 0.7) * 0.12   # idles with a lazy sway
	if _slow_soup == null:
		_slow_soup = get_parent().find_child("SlowSoup", true, false) as MeshInstance3D
		if _slow_soup:
			_slow_soup.material_override = (_slow_soup.get_active_material(0).duplicate() if _slow_soup.get_active_material(0) else StandardMaterial3D.new())
	if _slow_soup:
		var P: Dictionary = n.get("pot2", {})
		_slow_soup.visible = not P.is_empty() and P.state != "empty"
		if _slow_soup.visible and _slow_soup.material_override is BaseMaterial3D:
			_slow_soup.material_override.albedo_color = Recipes.color(P.dish)


func _process(dt: float) -> void:
	_tick(dt)
	_look(dt)
	_guest_usables()
	_refresh_held()


# ---------------------------------------------------------------- dev: screenshots

## `godot --path godot -- --inn --cook-shots <dir>`: the pantry, the basket and the bowl in the mittens, the soup and ladle.
func _shots(dir: String) -> void:
	await get_tree().create_timer(2.0).timeout
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var n := _n()
	var snap := func(file: String, at: Vector3, yaw: float, pitch: float) -> void:
		p.global_position = to_global(at)
		p.rotation.y = yaw
		p.cam.rotation.x = pitch
		for i in 40:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(file))
	n["handsFree"] = true
	await snap.call("cook_pantry.png", Vector3(-2.4, 0.1, -1.7), PI / 2 + 0.25, 0.0)
	await snap.call("cook_crates.png", Vector3(-2.75, 0.1, -1.65), PI / 2 + 0.3, -0.85)
	n["basket"] = ["potato", "carrot", "onion"]
	n["veg"] = "soup"
	await snap.call("cook_basket.png", Vector3(-0.6, 0.1, -0.2), 0.0, -0.1)
	n["basket"] = []
	n["veg"] = null
	n["pot"] = "cooking"
	n["potDish"] = "soup"
	n["potCount"] = 3
	n["fire"] = 70.0
	n["cook"] = 0.2
	await snap.call("cook_soup.png", Vector3(0.38, 0.1, -1.2), 0.0, -0.75)
	stir.grab(true)
	stir.stir.spin = 1.0
	await snap.call("cook_ladle.png", Vector3(0.38, 0.1, -1.4), 0.0, -0.7)
	stir.release()
	n["bowl"] = true
	n["bowlDish"] = "soup"
	n["bowlQ"] = 3
	n["bowlSp"] = 2.0
	n["handsFree"] = false
	n["sel"] = "bowl"
	await snap.call("cook_bowl.png", Vector3(0.38, 0.1, -0.6), 0.0, -0.15)
	get_tree().quit()
