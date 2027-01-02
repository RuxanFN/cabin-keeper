class_name Cooking
extends Node3D
## Cooking in the inn (1.0 "Cooking", cabin-keeper.html): the stocked pantry shelves, the ingredient basket, the soup pot
## and the slow pot (`n.pot` / `n.cook`, `n.pot2`; soup_pot.gd is the soup you see), ladling bowls,
## F to drink one and serving a bowl to a guest. Child of the inn: every position is in the 1.0 cabin's coordinates.
## What you carry is registered in `Hands.carried` ("veg" = the basket, "bowl"). The stir and seasoning minigame is
## stir_game.gd. Guests: any node in group `guests` gets a Usable that calls `guest.receive("food", dish)` while a bowl is held
## (`dish` = {dish, ings, q, sp, cold, tier}; receive returns true when the guest took it).
## shortcut: the fish ingredient (`ing_prompt("fish")`, the pond's bucket) shows no fish in the basket model, no
## pop-up text or sounds (notes go to the HUD line, audio PR).

const GOLDEN_STIRS := 5   ## perfect circles in a row for the golden swirl
const POT_AT := Vector3(0.38, 0.55, -2.5)
const STIR_ROCK := 0.35   ## m/s2 the ladle leans on the hanging pot
const POT2_AT := Vector3(-0.44, 0.3, -2.58)
const BLOCK_AT := Vector3(-3.50, 0.86, -1.83)   ## the chopping board, on the counter between the sink and the tea towel (Kevin, 2026-12-28)
const VIEW_AT := Vector3(0.38, 1.70, -1.40)   ## the set view over the pot (_pot_view)
const VIEW_FOV := 40.0
const STIR_AT := Vector3(0.38, 1.36, -1.72)   ## and nearer, stirring: from where you stood your arm looked far too long (Christian, 2026-12-29)
const STIR_FOV := 50.0
const CUT_AT := Vector3(0.0, 0.64, 0.31)     ## the set view over the cutting board, in the board's own space: square to it, its middle in the middle
const CUT_TO := Vector3(0.0, 0.02, 0.015)
const CUT_FOV := 33.0
const COOL := 110.0            ## seconds ready soup lasts before it goes lukewarm
const BIG := ["Ing_oats", "Ing_barley", "Ing_milk", "Ing_cream"]

var prep: PrepGame
var block_use: Usable
var block_board: Node3D       ## the board while it lies on the block
var _board_home: Transform3D
var block_knife: Node3D
var pot_use: Usable
var pot2_use: Usable
var ing_use := {}              ## ingredient key -> [Usable, ...]
var stir: StirGame
var soup: MeshInstance3D       ## the soup surface
var pot_swing: Swing
var _stir_view := 0.0       ## 0 the view that brushes and pours, 1 the one that stirs
var _stir_arms: WorldArms
var _stir_arm: Node3D
var ladle: Node3D              ## the ladle's pivot, at the pot's middle
var pot: SoupPot               ## the soup, what floats in it and how it all moves
var _slow_soup: MeshInstance3D
var _built := {}               ## held key -> what the held model was built from (a change rebuilds it)
var _kitchen: Node3D


var _pot_cam: Camera3D
var _view := 0.0            ## 0 your own eyes, 1 the set view
var _at_board := false      ## the set view is the one over the cutting board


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
	block_use = _usable(BLOCK_AT, 2.0, 0.24, 0.05)
	block_use.label = func(): return _fmt(block_prompt())
	block_use.used.connect(func(_p): _use_block())
	block_board = kitchen_part("Kitchen_board")
	block_board.position = BLOCK_AT + Vector3(-0.04, 0, -0.06)
	block_board.rotation.y = PI / 2 + 0.05
	add_child(block_board)
	_board_home = block_board.transform
	block_knife = kitchen_part("Kitchen_knife")
	block_knife.position = BLOCK_AT + Vector3(0.125, 0, -0.03)
	block_knife.rotation.y = -PI / 2 + 0.03   # its handle to your right, for your right hand
	add_child(block_knife)
	var shine := ShaderMaterial.new()
	shine.shader = preload("res://shaders/steel_shine.gdshader")
	for m: MeshInstance3D in block_knife.find_children("*", "MeshInstance3D", true, false):
		m.material_overlay = shine
	prep = PrepGame.new()
	prep.cook = self
	stir = StirGame.new()
	stir.cook = self
	stir.stir_result.connect(_on_stir_result)
	stir.season_done.connect(_on_season_done)
	var layer := CanvasLayer.new()
	layer.layer = 3
	layer.add_child(stir)
	layer.add_child(prep)
	add_child(layer)
	Hands.carried["veg"] = {"has": func(): return not _basket().is_empty(), "build": _build_basket,
		"name": func(): return (("%s board" if GameState.n.get("cutUp") else "%s basket") % Recipes.RECIPES[GameState.n.veg].short) if GameState.n.get("veg") else "Unfinished basket"}
	Hands.carried["bowl"] = {"has": func(): return bool(GameState.n.get("bowl")), "build": _build_bowl,
		"name": func(): return "%s %s · F" % [Recipes.TIER_WORD[_tier(GameState.n)], Recipes.RECIPES[GameState.n.bowlDish].short.to_lower() if GameState.n.get("bowlDish") else "soup"]}
	var args := OS.get_cmdline_user_args()
	if "--cook-shots" in args:
		_shots(args[args.find("--cook-shots") + 1])
	if "--cut-shots" in args:
		_cut_shots(args[args.find("--cut-shots") + 1], args[args.find("--cut-shots") + 2])
	if "--stir-shots" in args:
		_stir_shots(args[args.find("--stir-shots") + 1])
	if "--qa-cook" in args:   # play the cooking by hand, at the board with a full basket (tools/qa_cook.gd)
		var q: Node = load("res://tools/qa_cook.gd").new()
		q.cooking = self
		add_child(q)
	if "--soup-shots" in args:
		_soup_shots(args[args.find("--soup-shots") + 1])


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
	var head: String = p[0] if p[2] else ("Hold E: " if p.size() > 3 else "E: ") + String(p[0]).left(1).to_lower() + String(p[0]).substr(1)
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


## A part of the kitchen, ready to add: the clay one, or kitchen.glb's.
func kitchen_part(part: String) -> Node3D:
	return Hands.clone_item(part) if Hands.clay_file(part) != "" else _kitchen.find_child(part, true, false).duplicate()


func near(at: Vector3, r: float) -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var q := to_global(at)
	return p != null and Vector2(p.global_position.x - q.x, p.global_position.z - q.z).length() <= r


func near_pot(r: float) -> bool:
	return near(POT_AT, r)


static func _tier(n: Dictionary) -> String:
	return Recipes.dish_tier(n.get("bowlQ", 0), n.get("bowlSp", 0))


func _note(text: String) -> void:
	get_tree().call_group("hud", "note", text)


# ---------------------------------------------------------------- carrying (1.0 carrying, handsFull, takeBowl)

func carry_slots() -> int:
	return 5 + (2 if GameState.has_up("backpack") else 0) + (2 if GameState.has_up("backpack2") else 0)


func carrying() -> int:
	var n := _n()
	var c := 0
	if n.get("bowl"):
		c += 1 + (n.get("spareBowls", []) as Array).size()
	for k in ["cup", "log", "dough", "blanket", "crate"]:
		c += 1 if n.get(k) else 0
	c += 1 if n.get("tray") == "hand" else 0
	c += 1 if not _basket().is_empty() else 0
	c += 1 if int(n.get("cookies", 0)) > 0 else 0
	c += 1 if not Treats.held().is_empty() else 0
	return c


func hands_full() -> bool:
	return carrying() >= carry_slots()


func full_why() -> String:
	return "A rucksack from the store holds more" if not GameState.has_up("backpack") else ("A bigger pack from the store holds more" if not GameState.has_up("backpack2") else "")


func take_bowl(b: Dictionary) -> void:
	Sfx.play("ladle")
	var n := _n()
	if n.get("bowl"):
		if not n.has("spareBowls"):
			n["spareBowls"] = []
		n.spareBowls.append(b)
		_note("%d bowls to hand out." % (1 + n.spareBowls.size()))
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
	Sfx.play("bowl_spoon")
	Sfx.later(0.4, "eat_soup")
	Sfx.later(1.3, "bowl_down")
	n["body"] = minf(100.0, float(n.get("body", 75.0)) + 35.0)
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

## One thing on a shelf. `goods`: what it is, a Pantry kind (it shows while there are that many, the first put the last to go) or "flour" / "cocoa".
func _put(goods: String, model: String, at: Vector3, s: float, ry: float, shelf: Node3D) -> Node3D:
	var o := Hands.clone_item(model)
	if o == null:
		return null
	o.position = at
	o.scale = Vector3.ONE * s
	o.rotation.y = ry
	shelf.add_child(o)
	if goods == "":
		return o
	o.set_meta("goods", goods)
	o.set_meta("moves", true)   # comes and goes with what you have: StaticBatch leaves it alone
	_goods.get_or_add(goods, []).append(o)
	if Pantry.FULL.has(goods):
		var u := Usable.new()
		u.position = at + Vector3.UP * 0.03
		u.radius = 1.7
		u.pick_radius = 0.055
		var first: bool = _goods[goods].size() == 1   # an empty place says so once
		u.label = func(): return _fmt(ing_prompt(goods)) if o.visible or first and (GameState.g.get("shelves") == null or goods in _basket()) else ""
		u.used.connect(func(_p): _use_ing(goods))
		shelf.add_child(u)
		ing_use.get_or_add(goods, []).append(u)
	return o


func _stock_pantry() -> void:
	var sh := Node3D.new()
	sh.name = "PantryStock"
	sh.position = InnDress.PANTRY_AT
	sh.rotation.y = InnDress.PANTRY_YAW
	add_child(sh)
	add_to_group("cooking")
	var S1 := 0.139
	var S2 := 0.639
	var S3 := 1.139
	var S4 := 1.639
	var F := 0.014
	# bottom shelf: four crates of roots, a second layer on the first
	var heap := func(goods: String, z: float, s: float, layers: Array) -> void:   # layers: [across, deep, dx, dz, up]
		_put("", "Item_crate", Vector3(-0.02, S1, z), 1.0, 0.0, sh)
		for L in layers:
			for i in L[0]:
				for j in L[1]:
					_put(goods, "Ing_" + goods, Vector3(-0.02 + (i - (L[0] - 1) / 2.0) * L[2], S1 + F + L[4], z + (j - (L[1] - 1) / 2.0) * L[3]), s, 0.4 if (i + j) % 2 else -0.3, sh)
	heap.call("potato", -0.48, 0.9, [[2, 3, 0.07, 0.075, 0.0], [2, 2, 0.07, 0.075, 0.045]])
	heap.call("onion", -0.16, 0.9, [[2, 3, 0.07, 0.075, 0.0], [1, 3, 0.07, 0.075, 0.05]])
	heap.call("turnip", 0.16, 0.95, [[2, 2, 0.085, 0.1, 0.0], [1, 2, 0.0, 0.1, 0.055]])
	heap.call("mushroom", 0.48, 1.05, [[2, 3, 0.07, 0.075, 0.0], [1, 2, 0.0, 0.075, 0.045]])
	# second shelf, fresh things: milk at one end, cream at the other, carrots and corn in between
	for at in [[0.06, -0.63], [0.06, -0.49], [0.06, -0.35], [-0.10, -0.56], [-0.10, -0.42]]:
		_put("milk", "Ing_milk", Vector3(at[0], S2, at[1]), 1.0, 0.3 - at[1], sh)
	for at in [[0, 0], [0, 1], [0, 2], [0, 3], [1, 0.5], [1, 1.5], [1, 2.5], [2, 1.5]]:
		_put("carrot", "Ing_carrot", Vector3(-0.04, S2 + at[0] * 0.045, -0.23 + at[1] * 0.07), 1.0, PI + 0.06 * (at[1] - 1.5), sh)
	for at in [[0, 0], [0, 1], [0, 2], [1, 0.5], [1, 1.5], [2, 1]]:
		_put("corn", "Ing_corn", Vector3(-0.02, S2 + at[0] * 0.05, 0.10 + at[1] * 0.075), 1.0, 0.05 * (at[1] - 1), sh)
	for at in [[0.06, 0.38], [0.06, 0.50], [0.06, 0.62], [-0.09, 0.44], [-0.09, 0.56]]:
		_put("cream", "Ing_cream", Vector3(at[0], S2, at[1]), 1.0, 0.5 - at[1], sh)
	# third shelf, the dry stores: sacks at each end, honey in the middle
	_put("oats", "Grocery_oats", Vector3(0.05, S3, -0.27), 0.9, PI / 2.0 + 0.1, sh)
	for at in [[0.05, -0.62], [0.05, -0.45], [-0.12, -0.56], [-0.12, -0.39]]:
		_put("oats", "Ing_oats", Vector3(at[0], S3, at[1]), 0.85, 0.3 + at[1], sh)
	for at in [[0.05, 0.62], [0.05, 0.45], [0.05, 0.28], [-0.12, 0.54], [-0.12, 0.37]]:
		_put("barley", "Ing_barley", Vector3(at[0], S3, at[1]), 0.85, at[1] - 0.6, sh)
	for at in [[0.05, -0.12], [0.05, 0.0], [0.05, 0.12], [-0.07, -0.12], [-0.07, 0.0], [-0.07, 0.12]]:
		_put("honey", "Ing_honey", Vector3(at[0], S3, at[1]), 1.0, at[1] * 9.0, sh)
	# top shelf: flour for baking and the cocoa tins, which never run out. Only food stands in here (Kevin, 2026-12-28)
	_put("flour", "Grocery_flour", Vector3(-0.05, S4, 0.0), 0.9, PI / 2.0 - 0.1, sh)
	_put("cocoa", "Ing_cocoa", Vector3(-0.04, S4, 0.32), 1.0, 0.3, sh)
	_put("cocoa", "Ing_cocoa", Vector3(-0.06, S4, 0.43), 1.0, -0.2, sh)
	_put("cocoa", "Ing_cocoa", Vector3(-0.05, S4 + 0.11, 0.375), 1.0, 0.6, sh)
	show_shelves()


var _goods := {}   ## kind -> its things on the shelves, the last one the first to go
var _shown = null  ## what the shelves were last laid out for: [g.pantry, g.shelves]


## Exactly what you have stands there. The first night the pantry starts bare, and flour and cocoa wait too (`g.shelves`; null: stocked as always).
func show_shelves() -> void:
	var s = GameState.g.get("shelves")
	_shown = [GameState.g.pantry.duplicate(), s.duplicate() if s is Array else s]
	for k in _goods:
		var n: int = Pantry.of(k) if Pantry.FULL.has(k) else (99 if s == null or k in s else 0)
		for i in _goods[k].size():
			_goods[k][i].visible = i < n


## Where a kind of groceries goes (ShopBasket.unpack), in the world.
func shelf_spot(kind: String) -> Transform3D:
	var k: String = Pantry.BOUGHT.get(kind, [kind])[0]
	var all: Array = _goods[k]
	var o: Node3D = all[mini(Pantry.of(k), all.size() - 1)]   # the next free place
	return (get_node("PantryStock") as Node3D).global_transform * o.transform


## 1.0 promptFor 'ing_*': [title, sub line, blocked].
func ing_prompt(k: String) -> Array:
	var I: Dictionary = Recipes.ING[k]
	if k == "fish":   # the pond's pail (port PR 16, pond.gd)
		var fish_n: int = (GameState.g.get("fishBag", []) as Array).size()
		if fish_n == 0:
			return ["No fish", "Catch something at the pond behind the cabin", true]
		if not GameState.has_up("fishstew"):
			return ["%d fish in the bucket" % fish_n, "You'll need the fisherman's stew recipe to cook them. Or sell them to Old Halvard.", true]
	var b := _basket()
	if _n().get("crate") or not TownFood.pile("togo").is_empty():
		return []   # a crate in your arms, or food from town: the pantry offers to take it (visitors.gd)
	if b.is_empty() and hands_full():
		return ["Your hands are full", full_why(), true]
	if k in b:
		return ["On your board", "Cut up already", true] if _n().get("cutUp") else ["Put back " + I.word, "", false]
	if k != "fish" and Pantry.of(k) <= 0:
		return ["No %s left" % I.word, "Walt's grocery in town has it", true]
	if _n().get("cutUp") and not b.is_empty():
		return ["Your board is full", "Take it to the pot", true]
	if b.size() >= 3:
		return ["Your basket is full", "Take it to the chopping block", true]
	if b.is_empty() and not Recipes.can_add_ing(b, k):
		return ["No recipe yet", "Recipes unlock in the store (B)", true]
	if not Recipes.can_add_ing(b, k):
		return ["Doesn't fit this recipe", "Check the Recipes page in your notebook (J)", true]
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
		sub = "%d left" % Pantry.of(k)
	return ["Add " + I.word, sub, false]


const I_WORD := {"potato": "potatoes", "carrot": "carrots", "onion": "onions", "turnip": "turnips", "mushroom": "mushrooms", "corn": "ears of corn", "milk": "jugs of milk",
	"cream": "jugs of cream", "honey": "jars of honey", "oats": "sacks of oats", "barley": "sacks of barley"}

func _use_ing(k: String) -> void:
	var p := ing_prompt(k)
	if p.is_empty() or p[2]:
		return
	var n := _n()
	var b := _basket()
	if k in b:
		_put_back(k)
		return
	if Pantry.take(k) and Pantry.of(k) == Pantry.LOW:
		_note("Only %d %s left. Walt sells more in town." % [Pantry.LOW, I_WORD.get(k, k)])
	var was = n.get("veg")
	if k == "fish":   # the cheapest fish leaves the pail (1.0 fishTake)
		var pond := get_parent().get_node_or_null("Pond") as Pond
		if pond:
			n["fishIn"] = pond.take_fish()
		n["fishUsed"] = int(n.get("fishUsed", 0)) + 1
	b.append(k)
	n["veg"] = Recipes.basket_dish(b)
	if n.veg and not was:
		var P: Dictionary = Recipes.RECIPE_PARTS[n.veg]
		_note("That makes %s.%s" % [Recipes.RECIPES[n.veg].name.to_lower(),
			(" Add %s, or go chop." % Recipes.ING[P.extra].a) if b.size() < 3 else " Now chop it."])


## Out of your basket again, whole, and onto its shelf (or into the pail).
func _put_back(k: String) -> void:
	var n := _n()
	_basket().erase(k)
	n["veg"] = Recipes.basket_dish(_basket())
	if k == "fish":
		(GameState.g.fishBag as Array).append(n.fishIn)
		n["fishUsed"] = int(n.get("fishUsed", 1)) - 1
		var pond := get_parent().get_node_or_null("Pond") as Pond
		if pond:
			pond.sync_pail()
	else:
		GameState.g.pantry[k] = Pantry.of(k) + 1
	Sfx.play("shelf_put")


# ---------------------------------------------------------------- the pot (1.0 case 'pot')

func pot_prompt() -> Array:
	if prep.at_pot():
		return []
	var n := _n()
	var st: String = n.get("pot", "empty")
	var rn := float(n.get("readyT", 0.0))
	if st == "ready" and rn >= COOL and n.get("veg"):
		return ["Empty the pot", "", false]
	if st == "ready":
		if hands_full():
			return ["Your hands are full", full_why(), true]
		return ["Stir", "", false]
	if st == "cooking":
		if float(n.get("fire", 100.0)) < 25.0:
			return ["Fire too low", "Feed the fire", true]
		return ["Stir", "%d%%" % int(float(n.cook) * 100.0), false, true]
	if n.get("veg"):
		if not n.get("cutUp"):
			return ["Chop it first", "On the block by the hearth", true]
		var solid := _basket().filter(func(k): return not k in PrepGame.POURED)
		return ["Add to pot" if not solid.is_empty() else "Pour " + Recipes.ING[_basket()[0]].word, "", false, true]
	if not _basket().is_empty():
		return ["Needs more ingredients", "You have " + Recipes.ings_word(_basket()), true]
	return ["Needs ingredients", "Fill a basket at the pantry", true]


# ---------------------------------------------------------------- the chopping block

func block_prompt() -> Array:
	var n := _n()
	if prep and not prep.chop.is_empty():
		return []
	if _basket().is_empty():
		return ["Needs ingredients", "Fill a basket at the pantry", true]
	if n.get("cutUp"):
		return ["All chopped", "Take the board to the pot", true]
	if not n.get("veg"):
		return ["Needs more ingredients", "You have " + Recipes.ings_word(_basket()), true]
	return ["Chop", "", false]


func _use_block() -> void:
	var p := block_prompt()
	if not p.is_empty() and not p[2]:
		prep.start_chop()


## One ingredient off the board (or out of its jug) is all in the pot; the last one starts it cooking.
func put_in(k: String) -> void:
	var n := _n()
	pot.took(k)
	if n.get("pot") == "empty" and int(n.get("potCount", 0)) == 0:
		n["potDish"] = n.veg
		n["potIngs"] = []
	(n.potIngs as Array).append(k)
	n["potCount"] = mini(int(n.potCount) + 1, 3)
	_basket().erase(k)
	if not _basket().is_empty():
		return
	n["seasonN"] = 0
	n["seasonPts"] = 0.0
	n["goodStirs"] = 0
	n["potQ"] = 0
	n["stirPts"] = int(n.get("prepPts", 0))
	n["stirCombo"] = 0
	n["stirPerf"] = 0
	n["boilAt"] = (0.3 + randf() * 0.3) if randf() < 0.3 else 0.0
	n["boilDone"] = false
	n["boilT"] = 0.0
	n["veg"] = null
	n["cutUp"] = false
	n["prepPts"] = 0
	n["potCount"] = 3
	n["pot"] = "cooking"
	n["cook"] = 0.0
	_note("The %s is on. Keep the fire going." % Recipes.RECIPES[n.potDish].name.to_lower())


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
	if n.get("veg") and n.get("cutUp"):
		prep.grab()


# ---------------------------------------------------------------- the slow pot (1.0 case 'pot2')

func pot2_prompt() -> Array:
	var n := _n()
	var P: Dictionary = n.get("pot2", {})
	if not GameState.has_up("pot2") or P.is_empty():
		return []
	if P.state == "ready" and float(P.readyT) >= COOL and n.get("veg"):
		return ["Empty the pot", "", false]
	if P.state == "ready":
		if hands_full():
			return ["Your hands are full", full_why(), true]
		return ["Stir", "", false]
	if P.state == "cooking":
		if float(n.get("fire", 100.0)) < 25.0:
			return ["Fire too low", "Feed the fire", true]
		return ["Cooking", "%d%%" % int(float(P.cook) * 100.0), true]
	if n.get("cutUp") and int(n.get("potCount", 0)) > 0 and n.get("pot") == "empty":
		return ["Use the other pot", "", true]
	if n.get("veg") and not n.get("cutUp"):
		return ["Chop it first", "On the block by the hearth", true]
	if n.get("veg"):
		return ["Add to pot", "", false]
	if not _basket().is_empty():
		return ["Needs more ingredients", "You have " + Recipes.ings_word(_basket()), true]
	return ["Needs ingredients", "Fill a basket at the pantry", true]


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
		n["cutUp"] = false
		n["basket"] = []
		P.state = "cooking"
		P.cook = 0.0
		_note("%s in the slow pot. Keep fire hot." % Recipes.RECIPES[P.dish].name.to_lower())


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
			_note("The soup has gone lukewarm.")
	if n.get("pot") == "cooking" and fire >= 25.0:
		n["cook"] = float(n.cook) + dt / 35.0
		if float(n.get("boilAt", 0.0)) > 0.0 and not n.get("boilDone") and n.cook >= n.boilAt:
			n["boilDone"] = true
			n["boilT"] = 7.0
			n["boilTamed"] = 0
			_note("Boiling! Stir fast for double points.")
		if float(n.get("boilT", 0.0)) > 0.0:
			n["boilT"] = float(n.boilT) - dt
			if n.boilT <= 0.0 and int(n.get("boilTamed", 0)) >= 2:
				_note("Boil tamed!")
		if n.cook >= 1.0:
			n["readyT"] = 0.0
			n["pot"] = "ready"
			n["bowls"] = 4 if GameState.has_up("bigpot") else 2
			if n.has("chores"):
				n.chores["soup"] = true
			_note("The %s is ready." % Recipes.RECIPES[n.potDish].name.to_lower())
	var P: Dictionary = n.get("pot2", {})
	if GameState.has_up("pot2") and not P.is_empty():
		if P.state == "cooking" and fire >= 25.0:
			P.cook = float(P.cook) + dt / 55.0
			if P.cook >= 1.0:
				P.state = "ready"
				P.readyT = 0.0
				P.bowls = 3 if GameState.has_up("bigpot") else 2
				_note("The slow pot of %s is ready." % Recipes.RECIPES[P.dish].name.to_lower())
		if P.state == "ready":
			var was2 := float(P.readyT)
			P.readyT = was2 + dt * (0.5 if fire > 50.0 else 1.0)
			if was2 < COOL and P.readyT >= COOL:
				_note("The slow pot has gone lukewarm.")


func _on_stir_result(grade: String, why: String) -> void:
	var n := _n()
	n["stirHit"] = true
	Sfx.play("soup_slop" if grade == "miss" and why == "fast" else "spoon_pot")
	if grade == "miss":
		n["stirCombo"] = 0
		n["stirPerf"] = 0
		n["stirPts"] = maxi(0, int(n.get("stirPts", 0)) - 1)
		n["cook"] = minf(0.99, float(n.cook) + 0.01)
		_note("Too fast. It's sloshing." if why == "fast" else "Too slow. Stir quicker.")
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
	var before := int(n.get("potQ", 0))
	n["potQ"] = mini(3, int(n.stirPts) / 3)
	if golden:
		pot.golden()
		_note("Golden swirl! " + ("A three-star pot, guests will notice" if n.potQ >= 3 else "%d perfect in a row" % n.stirPerf))
	elif n.potQ > before:
		_note("Chef's touch! A three-star pot, guests will notice" if n.potQ >= 3 else "Pot %s%s  Keep the rhythm" % ["*".repeat(n.potQ), "-".repeat(3 - n.potQ)])
	else:
		_note(("Lovely stir" + (" x%d" % n.stirCombo if n.stirCombo > 1 else "")) if perfect else "Good. Find the gold pace.")


func _on_season_done(grade: String, kind: String) -> void:
	var what := "salt" if kind == "salt" else "herbs"
	match grade:
		"perfect":
			_note("Salt is right. Now herbs." if what == "salt" else "Perfect herbs!")
		"good":
			_note("Nice. Gold is better." if what == "salt" else "Nice. Gold is better.")
		"salty":
			_note("Too salty.")
		_:
			_note("A little bland.")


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
	if GameState.ui_open or Hands.cat_in_arms() or _hands() and _hands().held_key_now() == "food":   # town_food.gd eats that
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
	Hands.fill_soup(o, n.get("bowlDish"))
	g.add_child(o)
	var arm := hands._make_arm({"at": Vector3(0.0, -0.05, 0.07), "dir": Vector3(0.32, -0.35, 1.0), "roll": 3.34, "pose": "flat"}, false)
	if arm:
		g.add_child(arm)
	_built["bowl"] = str(n.get("bowlDish"))
	return g


func _build_basket(hands: Hands) -> Node3D:
	var g := Node3D.new()
	if _n().get("cutUp"):
		return _build_board(hands, g)
	var o := Hands.clone_item("Item_basket")
	if o == null:
		return null
	o.scale = Vector3.ONE * 0.95
	o.position = Vector3(-0.42, -0.14, -0.04)   # in your left hand, so the right one is free to throw; by its handle, the basket in view (lower and it sits under the screen edge)
	g.add_child(o)
	var b := _basket()
	var loose := []
	for i in b.size():
		var model = Recipes.ING[b[i]].model
		var ing := Hands.clone_item(model) if model else null
		if ing == null:
			continue
		ing.scale = Vector3.ONE * (0.55 if model in BIG else 0.85)
		ing.position = Vector3((i - 1) * 0.072, 0.106 + (0.004 if i == 1 else 0.0), (i % 2) * 0.035 - 0.015)
		ing.rotation.y = i * 1.3
		o.add_child(ing)
		loose.append(ing)
	Loose.fill(o, loose, {"give": 0.02, "grip": 0.5, "spring": 32.0, "damp": 3.0, "roll": true, "ranks": [0.85, 1.0, 0.9], "knock": "basket_pick"})
	var S := {"part": "HandleCore", "top": true, "r": 0.0115, "shoulder": Hands.SHOULDER_L}
	var spec := hands._seat_spec(g, g, S)
	if not spec.is_empty():
		var arm := hands._make_arm(spec, true)
		if arm:
			g.add_child(arm)
			hands._seat_contact(g, arm, S)
	_built["veg"] = _held_key()
	return g


func _held_key() -> String:
	return "%s %s %d" % [",".join(_basket()), _n().get("cutUp"), prep.bits.size()]


## The board with what you chopped on it, its grip in your left hand, any jug standing at the back.
func _build_board(hands: Hands, g: Node3D) -> Node3D:
	prep.lay_out()
	var o := Node3D.new()
	o.position = Vector3(-0.44, -0.03, -0.20)
	o.rotation = Vector3(0.10, PI / 2.0 + 0.15, 0.0)
	g.add_child(o)
	o.add_child(kitchen_part("Kitchen_board"))
	for q in prep.bits:
		o.add_child(prep.piece(q))
	var i := 0
	for k in _basket():
		if k in PrepGame.POURED:
			var j := Hands.clone_item(Recipes.ING[k].model)
			j.position = Vector3(0.115, PrepGame.TOP, -0.045 + i * 0.09)
			o.add_child(j)
			i += 1
	var arm := hands._make_arm({"at": PrepGame.GRIP, "dir": Vector3.DOWN, "along": Vector3.RIGHT, "pose": "clamp"}, true)
	if arm:
		Hands.hold_board(arm, PrepGame.GRIP, Vector3.LEFT, Vector3.UP)
		arm.set_meta("tilt", true)
		o.add_child(arm)
	_built["veg"] = _held_key()
	return g


## A held model is built once; when what it shows changes (another bowl, another ingredient) rebuild it.
func _refresh_held() -> void:
	var h := _hands()
	if h == null or not _built.has(h.held_key):
		return
	var now := _held_key() if h.held_key == "veg" else str(_n().get("bowlDish"))
	if now != _built[h.held_key]:
		h.held_key = "~"   # Hands._process sees a different key and builds again


# ---------------------------------------------------------------- the soup you see (1.0 pot.userData, updateSoup)

func _build_pot() -> void:
	pot = SoupPot.new(_kitchen)
	pot.position = POT_AT
	add_child(pot)
	_hang_pot.call_deferred()
	soup = pot.surface
	ladle = pot.ladle


## The pot hangs in the hearth: stirring and bumping it rock it a little on its hook.
func _hang_pot() -> void:
	var iron := get_parent().find_child("Item_cauldron", true, false) as Node3D
	if iron == null:
		return
	for mi: MeshInstance3D in iron.find_children("*", "MeshInstance3D", true, false) + ([iron] if iron is MeshInstance3D else []):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # the hearth light is barely over the rim: it drew a hard line across the soup
	var hook := Node3D.new()
	hook.name = "PotHook"
	hook.position = POT_AT + Vector3(0, 0.6, 0)   # the top of its bail
	add_child(hook)
	pot_swing = Swing.hang(hook, {"length": 0.6, "damp": 1.1, "most": 0.07, "free": 0.8, "with": [iron, pot]})


func _look(dt: float) -> void:
	var n := _n()
	if pot_swing and not stir.stir.is_empty():
		pot_swing.push((global_basis * ladle.basis.x) * STIR_ROCK * dt)
	block_board.visible = not n.get("cutUp")
	pot.scale = Vector3.ONE * (1.2 if GameState.has_up("bigpot") else 1.0)   # as InnDress._lived scales the iron
	var held := not stir.stir.is_empty()
	if prep.at_pot():   # out of the way, against the far side
		stir.stir_base = lerp_angle(stir.stir_base, PI / 2.0, 1.0 - exp(-dt * 6.0))
		ladle.rotation.y = stir.stir_base
	elif not held:   # let go of, it drifts round with the broth
		stir.stir_base = fmod(stir.stir_base + pot.spin_at(pot.reach) * 0.55 * dt, TAU)
		ladle.rotation.y = stir.stir_base + sin(Time.get_ticks_msec() / 1000.0 * 0.7) * 0.06
	_ladle_hand(held)
	pot.look(n, dt, Vector2(stir.stir.cx, stir.stir.cy).length() / 26.0 if held else -1.0, near_pot(SoupPot.NEAR))
	if _slow_soup == null:
		_slow_soup = get_parent().find_child("SlowSoup", true, false) as MeshInstance3D
		if _slow_soup:
			_slow_soup.material_override = (_slow_soup.get_active_material(0).duplicate() if _slow_soup.get_active_material(0) else StandardMaterial3D.new())
	if _slow_soup:
		var P: Dictionary = n.get("pot2", {})
		_slow_soup.visible = not P.is_empty() and P.state != "empty"
		if _slow_soup.visible and _slow_soup.material_override is BaseMaterial3D:
			_slow_soup.material_override.albedo_color = Recipes.color(P.dish)


## Your right mitten on the ladle's grip while you stir, thumb up, going round with it.
func _ladle_hand(held: bool) -> void:
	if held and _stir_arms == null:
		_stir_arms = WorldArms.new(_hands(), pot.global_position + Vector3(-0.45, 0.75, 0.55))
		pot.add_child(_stir_arms)
		_stir_arm = _stir_arms.arm("grip", false, 0.014)
	elif not held and _stir_arms:
		_stir_arms.queue_free()
		_stir_arms = null
	if _stir_arms:
		var cam := get_viewport().get_camera_3d()
		var g := pot.spoon_at()
		_stir_arms.reach(_stir_arm, g * SoupPot.GRIP, g.basis.y.normalized(), Vector3.ZERO, cam.global_basis.x if cam else null)


## With the ladle in hand you lean over the pot: the view turns to it and closes in.
func _lean_in(dt: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null or not "still" in p:
		return
	_pot_view(p, dt)
	p.hands.stow = move_toward(p.hands.stow, 1.0 if prep.at_pot() or not prep.chop.is_empty() or not stir.stir.is_empty() else 0.0, dt * 5.0)
	if stir.stir.is_empty():   # the mouse is yours again
		return
	var to: Vector3 = to_global(POT_AT + Vector3(0, 0.07, 0)) - p.cam.global_position
	var k := 1.0 - exp(-dt * 4.0)
	p.rotation.y = lerp_angle(p.rotation.y, atan2(-to.x, -to.z) - 0.13, k)
	p.cam.rotation.x = lerpf(p.cam.rotation.x, atan2(to.y, Vector2(to.x, to.z).length()), k)


## While you cut, brush and pour, the view glides to one set spot over the board or before the hearth, wherever you stand, and back when you let go.
func _pot_view(p: Node3D, dt: float) -> void:
	var cutting := not prep.chop.is_empty()
	var on := prep.at_pot() or stir.active() or cutting
	p.still = prep.at_pot() or not stir.stir.is_empty() or cutting
	if on:
		_at_board = cutting
	var was := _view
	_view = move_toward(_view, 1.0 if on else 0.0, dt / 0.5)
	if on and not cutting:
		_stir_view = move_toward(_stir_view, 0.0 if prep.at_pot() else 1.0, dt / 0.5 if was > 0.0 else 1.0)
	if _view == 0.0:
		if was > 0.0 and _pot_cam.current:
			p.cam.make_current()
		return
	if _pot_cam == null:
		_pot_cam = Camera3D.new()
		_pot_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_pot_cam)
	if was == 0.0:
		_pot_cam.near = p.cam.near
		_pot_cam.far = p.cam.far
		_pot_cam.cull_mask = p.cam.cull_mask
		_pot_cam.attributes = p.cam.attributes
		_pot_cam.make_current()
	var e := smoothstep(0.0, 1.0, _view)
	var eye := to_global(VIEW_AT.lerp(STIR_AT, _stir_view))
	var there := Transform3D(Basis.looking_at(to_global(POT_AT + Vector3(0.05 * _stir_view, 0.15, 0)) - eye), eye)   # a hair right of it, for the gauge beside it
	if _at_board:
		eye = global_transform * _board_home * CUT_AT
		there = Transform3D(Basis.looking_at(global_transform * _board_home * CUT_TO - eye), eye)
	_pot_cam.global_transform = (p.cam.get_global_transform_interpolated() as Transform3D).orthonormalized().interpolate_with(there, e)
	_pot_cam.fov = lerpf(p.cam.fov, CUT_FOV if _at_board else lerpf(VIEW_FOV, STIR_FOV, _stir_view), e)


func _process(dt: float) -> void:
	_tick(dt)
	if _shown[0] != GameState.g.pantry or _shown[1] != GameState.g.get("shelves"):   # food comes and goes in many scripts
		show_shelves()
	_look(dt)
	_lean_in(dt)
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
	await snap.call("cook_pantry.png", Vector3(-2.0, 0.1, -1.1), 0.1, 0.0)
	await snap.call("cook_crates.png", Vector3(-2.15, 0.1, -1.6), 0.1, -0.85)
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
	n["bowlQ"] = 3
	n["bowlSp"] = 2.0
	n["handsFree"] = false
	n["sel"] = "bowl"
	for dish in Recipes.RECIPES:
		n["bowlDish"] = dish
		await snap.call("cook_bowl_%s.png" % dish, Vector3(0.38, 0.1, -0.6), 0.0, -0.15)
	get_tree().quit()


## `godot --path godot --fixed-fps 60 -- --inn --cut-shots <dir> carrot,potato,onion`: each thing in the basket cut by a steady hand: a sheet of it, and close looks.
func _cut_shots(dir: String, list: String) -> void:
	await get_tree().create_timer(2.0).timeout
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var n := _n()
	var grab := func() -> Image:
		await RenderingServer.frame_post_draw
		return get_viewport().get_texture().get_image()
	n["fire"] = 70.0
	n["basket"] = Array(list.split(","))
	n["veg"] = "soup"
	n["sel"] = "veg"
	p.global_position = to_global(BLOCK_AT + Vector3(0.95, -0.76, 0))
	var to: Vector3 = to_global(BLOCK_AT) - p.global_position
	p.rotation.y = atan2(-to.x, -to.z)
	p.cam.rotation.x = -0.75
	await get_tree().create_timer(1.0).timeout
	prep.start_chop()
	var sheet: Image
	var of := ""
	var i := 0
	while i < 90 or not prep.chop.is_empty():
		var C := prep.chop
		n["fire"] = 80.0
		var k: String = (C.kind if C.kind != "" else "end") if not C.is_empty() else "after"
		if k != of:
			if sheet:
				sheet.save_png(dir.path_join("cut_%s.png" % of))
			sheet = Image.create(1920, 1080, false, Image.FORMAT_RGB8)
			of = k
			i = 0
		var open: Array = C.cuts.filter(func(c): return not c.done) if not C.is_empty() else []
		if not open.is_empty() and C.slide <= 0.0:
			var off: float = open[0].x + prep.board.shift(open[0].x) - C.x
			prep.aim(clampf(off, -0.8, 0.8))
			if absf(off) < 0.1 and C.down > 0.7:
				(await grab.call() as Image).save_png(dir.path_join("cut_%s_aim%d.png" % [k, open.size()]))
				var us := Time.get_ticks_usec()
				prep.cut()
				var cut_ms := (Time.get_ticks_usec() - us) / 1000.0
				us = Time.get_ticks_usec()
				prep.board.fall()
				print("cut %s: %.1f ms, falling %.1f ms" % [k, cut_ms, (Time.get_ticks_usec() - us) / 1000.0])
		elif not C.is_empty() and k != "end" and C.cuts.is_empty() and C.down > 0.8:
			prep.cut()
		if not C.is_empty() and C.wait > 0.0 and C.wait < 0.6 and not C.has("seen"):   # all the slices down, their insides up
			C["seen"] = true
			(await grab.call() as Image).save_png(dir.path_join("cut_%s_inside.png" % k))
		elif C.get("wait", 0.0) <= 0.0:
			C.erase("seen")
		await get_tree().process_frame
		if i % 15 == 0 and i / 15 < 16:
			var im: Image = await grab.call()
			if i / 15 in [6, 9, 12, 15]:
				im.save_png(dir.path_join("cut_%s_%02d.png" % [k, i / 15]))
			im.convert(Image.FORMAT_RGB8)
			im.resize(480, 270, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(im, Rect2i(0, 0, 480, 270), Vector2i(i / 15 % 4 * 480, i / 15 / 4 * 270))
		i += 1
		if k == "after" and i >= 90:
			break
	sheet.save_png(dir.path_join("cut_after.png"))
	(await grab.call() as Image).save_png(dir.path_join("cut_held.png"))
	p.global_position = to_global(Vector3(0.38, 0.1, -1.0))   # and into the pot with it: two strokes, near side and far
	to = to_global(POT_AT) - p.global_position
	p.rotation.y = atan2(-to.x, -to.z)
	GameState.g.wake["fire"] = true   # lit, as it is when you cook
	prep.grab()
	for f in 16 * 12:
		n["fire"] = 80.0
		if prep.at_pot() and f > 50:
			var g := (f - 50) % 70
			prep.move(Vector2(0, -12) if g < 30 else Vector2((-9 if f < 120 else 9) if g < 45 else 0, 24))
		await get_tree().process_frame
		if f % 12 == 0:
			var im: Image = await grab.call()
			im.save_png(dir.path_join("sweep_%02d.png" % (f / 12)))
			im.convert(Image.FORMAT_RGB8)
			im.resize(480, 270, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(im, Rect2i(0, 0, 480, 270), Vector2i(f / 12 % 4 * 480, f / 12 / 4 * 270))
	sheet.save_png(dir.path_join("cut_sweep.png"))
	stir.grab(true)
	for f in 100:
		n["fire"] = 80.0
		stir.stir.cx = 22.0 * cos(f * TAU / 60.0)
		stir.stir.cy = 22.0 * sin(f * TAU / 60.0)
		await get_tree().process_frame
	(await grab.call() as Image).save_png(dir.path_join("stirred.png"))
	stir.pad.grade("perfect")
	var strip := Image.create(1920, 420, false, Image.FORMAT_RGB8)
	for f in 16:   # the gauge through a perfect turn, every other frame
		var im: Image = await grab.call()
		im.convert(Image.FORMAT_RGB8)
		strip.blit_rect(im, Rect2i(im.get_width() * 2 / 3, im.get_height() / 5, 120, 420), Vector2i(f * 120, 0))
		for w in 2:
			await get_tree().process_frame
	strip.save_png(dir.path_join("pop.png"))
	get_tree().quit()


## `godot --path godot --fixed-fps 60 -- --inn --stir-shots <dir>`: taking the ladle, too slow, at the right pace up to the golden swirl, too fast, boiling.
func _stir_shots(dir: String) -> void:
	await get_tree().create_timer(2.0).timeout
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var n := _n()
	n.merge({"fire": 70.0, "pot": "cooking", "potDish": "soup", "potIngs": ["potato", "carrot", "onion"], "potCount": 3, "cook": 0.0, "boilAt": 0.0}, true)
	p.global_position = to_global(Vector3(0.38, 0.1, -1.0))
	p.rotation.y = 0.0
	p.cam.rotation.x = -0.6
	await get_tree().create_timer(1.5).timeout
	stir.grab(true)
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	var a := 0.0
	for i in 16 * 40:
		var turns := 0.0 if i < 60 else (0.3 if i < 160 else (1.0 if i < 500 else (2.6 if i < 560 else 1.9)))
		n["cook"] = minf(float(n.cook), 0.5)
		n["fire"] = 80.0
		if i == 560:
			n["boilT"] = 7.0
		a += turns * TAU / 60.0
		stir.stir.cx = 22.0 * cos(a)
		stir.stir.cy = 22.0 * sin(a)
		await get_tree().process_frame
		if i % 40 == 0:
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			if i / 40 in [3, 7, 11, 13, 15]:
				im.save_png(dir.path_join("stir_%02d.png" % (i / 40)))
			im.convert(Image.FORMAT_RGB8)
			im.resize(480, 270, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(im, Rect2i(0, 0, 480, 270), Vector2i(i / 40 % 4 * 480, i / 160 * 270))
	sheet.save_png(dir.path_join("stir.png"))
	get_tree().quit()


## `godot --path godot -- --inn --soup-shots <dir>`: the pot close up: just tipped in, simmering, mid-stir, let go, boiling, and each dish.
func _soup_shots(dir: String) -> void:
	await get_tree().create_timer(2.0).timeout
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var n := _n()
	var cam := Camera3D.new()   # its own eye, nearer than the keeper's
	cam.fov = 40.0
	add_child(cam)
	cam.look_at_from_position(to_global(POT_AT + Vector3(-0.12, 0.72, 0.85)), to_global(POT_AT + Vector3(0, 0.05, 0)))
	var shown := get_tree().root.find_children("*", "CanvasLayer", true, false).filter(func(l): return l.visible)
	var hud := func(on: bool) -> void:
		for l in shown:
			l.visible = on
	var wait := func(secs: float, turns := 0.0) -> void:
		var t := 0.0
		while t < secs:
			await get_tree().process_frame
			t += get_process_delta_time()
			if turns != 0.0 and not stir.stir.is_empty():
				stir.stir.cx = 22.0 * cos(t * TAU * turns)
				stir.stir.cy = 22.0 * sin(t * TAU * turns)
	var snap := func(file: String) -> void:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(file))
	p.global_position = to_global(Vector3(0.38, 0.1, -1.0))
	n["fire"] = 70.0
	var look := func(y: float) -> void:
		var to: Vector3 = to_global(POT_AT) - p.global_position
		p.rotation.y = atan2(-to.x, -to.z)
		p.cam.rotation.x = y
	var args := OS.get_cmdline_user_args()
	for list in [["potato", "carrot", "onion"], ["oats", "honey", "milk"]]:   # chopped, brushed in and poured, seen by the keeper
		if "--prep" in args and not list[0] in args:   # one list a run, so two can run side by side
			continue
		n["pot"] = "empty"
		n["potCount"] = 0
		n["cutUp"] = false
		n["basket"] = list.duplicate()
		n["veg"] = "soup" if "carrot" in list else "porridge"   # known or not
		n["sel"] = "veg"
		p.global_position = to_global(BLOCK_AT + Vector3(0.95, -0.76, 0))
		var bk: Vector3 = to_global(BLOCK_AT) - p.global_position
		p.rotation.y = atan2(-bk.x, -bk.z)
		p.cam.rotation.x = -0.75
		await wait.call(1.0)
		await snap.call("prep_%s_0.png" % list[0])
		var film := func(name: String, frames: int, every: int, step: Callable) -> void:   # what moves, frame by frame, on one sheet
			var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
			for i in frames * every:
				step.call(i)
				await get_tree().process_frame
				if i % every == 0:
					await RenderingServer.frame_post_draw
					var im := get_viewport().get_texture().get_image()
					im.convert(Image.FORMAT_RGB8)
					im.resize(480, 270, Image.INTERPOLATE_BILINEAR)
					sheet.blit_rect(im, Rect2i(0, 0, 480, 270), Vector2i(i / every % 4 * 480, i / every / 4 * 270))
			sheet.save_png(dir.path_join("film_%s_%s.png" % [list[0], name]))
		prep.start_chop()
		await wait.call(0.6)
		await snap.call("prep_%s_1.png" % list[0])
		await film.call("chop", 16, 18, func(_i):   # a cut on every notch, then its pieces hop over to their heap
			var C := prep.chop
			if C.is_empty():
				return
			var open: Array = C.cuts.filter(func(c): return not c.done)
			if not open.is_empty() and C.down > 0.6:
				C.x = open[0].x + prep.board.shift(open[0].x)
				prep.cut()
			elif C.cuts.is_empty() and C.down > 0.4:
				prep.cut())
		prep.chop = {}
		n["cutUp"] = true
		await wait.call(0.9)
		await snap.call("prep_%s_2.png" % list[0])
		p.global_position = to_global(Vector3(0.38, 0.1, -1.0) if list[0] == "potato" else Vector3(-0.55, 0.1, -1.45))   # and from up close at the side
		look.call(-0.62)
		await wait.call(0.4)
		await snap.call("prep_%s_3.png" % list[0])
		if "--prep" in args:
			hud.call(false)
		prep.grab()
		await film.call("up", 8, 5, func(_i): pass)
		await wait.call(0.8)
		await snap.call("prep_%s_4.png" % list[0])
		await film.call("sweep", 16, 4, func(i): prep.move(Vector2(0, -8) if i % 40 < 34 else Vector2(30, 45)))
		await snap.call("prep_%s_5.png" % list[0])
		for i in 9:
			prep.move(Vector2(i * 20 - 80, 260))
			for j in 13:
				prep.move(Vector2(0, -20))
		await wait.call(0.6)
		for i in 2:
			if prep.jug != "":
				await film.call(prep.jug, 16, 8, func(_i): prep.move(Vector2(0, -5) if prep.tilt < 0.95 else Vector2.ZERO))
				await wait.call(1.5)
		prep.release()
	n["handsFree"] = true
	hud.call(false)
	cam.make_current()
	cam.look_at_from_position(to_global(Vector3(-0.3, 0.70, -1.85)), to_global(Vector3(0.02, 0.26, -2.68)))
	for f in [70.0, 20.0, 3.0]:
		n["fire"] = f
		await wait.call(1.2)
		await snap.call("hearth_%d.png" % f)
	if "--prep" in args:   # only the board and the jugs
		get_tree().quit()
		return
	cam.look_at_from_position(to_global(POT_AT + Vector3(-0.12, 0.72, 0.85)), to_global(POT_AT + Vector3(0, 0.05, 0)))
	n["fire"] = 70.0
	p.global_position = to_global(Vector3(0.38, 0.1, -1.0))
	n["pot"] = "cooking"
	n["potDish"] = "soup"
	n["potIngs"] = ["potato", "carrot", "onion"]
	n["potCount"] = 3
	n["cook"] = 0.0
	n["boilAt"] = 0.0
	cam.make_current()
	hud.call(false)
	await wait.call(0.25)
	await snap.call("soup_1_tip.png")
	await wait.call(2.5)
	await snap.call("soup_2_simmer.png")
	stir.grab(true)
	await wait.call(2.6, 1.0)
	n["cook"] = 0.2
	await snap.call("soup_3_stir.png")
	await wait.call(1.2, 2.4)
	await snap.call("soup_4_fast.png")
	stir.release()
	stir.season = {}
	await wait.call(0.7)
	await snap.call("soup_5_letgo.png")
	n["seasonN"] = 2
	n["goodStirs"] = 8
	n["boilT"] = 7.0
	await wait.call(2.0)
	await snap.call("soup_6_boil.png")
	n["boilT"] = 0.0
	for dish in Recipes.RECIPES.keys().slice(1):
		n["potDish"] = dish
		n["potIngs"] = Recipes.RECIPE_PARTS[dish].core + [Recipes.RECIPE_PARTS[dish].extra]
		await wait.call(1.6)
		await snap.call("soup_7_%s.png" % dish)
	p.cam.make_current()
	hud.call(true)
	n["potDish"] = "soup"
	n["potIngs"] = ["potato", "carrot", "onion"]
	stir.grab(true)
	await wait.call(2.5, 1.0)
	await snap.call("soup_8_keeper.png")
	get_tree().quit()
