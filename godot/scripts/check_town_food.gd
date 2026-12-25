class_name CheckTownFood
## `--check` part "food": at every food place the menu lies clear on the counter, is asked for, picked up and ordered from; each
## thing on it costs its price, comes into the hands as its own model, is eaten in three mouthfuls or carried to the pantry.

const AT := {"Diner": "diner", "Cafe": "cafe", "Bakery": "bakery", "IceCream": "icecream", "Burger": "burger", "Pizza": "pizza", "Cinema": "cinema", "Gas": "gas"}


static func run(town: Node3D, player: Node3D) -> String:
	var was := {"at": player.global_position, "coins": GameState.g.coins, "stock": GameState.g.get("stock", 0), "food": TownFood.pile("food"), "togo": TownFood.pile("togo")}
	GameState.g.food = []
	GameState.g.togo = []
	var why := ""
	for n in AT:
		why = await _place(town.get_node(n), AT[n], player)
		if why != "":
			why = "town food: %s: %s" % [n, why]
			break
	if why == "":
		why = await _panel(player)
	for k in was:
		if k != "at":
			GameState.g[k] = was[k]
	player.global_position = was.at
	return why


static func _place(shop: Node3D, kind: String, player: Node3D) -> String:
	var tree := shop.get_tree()
	var c: FoodCounter = shop.food
	var convo: Conversations = tree.get_first_node_in_group("guests_mgr").convo
	var hands: Hands = player.hands
	var off := c.wrong(shop)
	if off != "":
		return off
	player.global_position = shop.to_global(shop.counter) + Vector3(0, 0.2, 0) if kind != "gas" else c.global_position + Vector3(0.8, -0.9, 0)
	await tree.physics_frame
	c.asked = false
	c.use("Tester", "", ["Hello."])
	if not convo.on or c.open:
		return "E at the counter didn't make anyone ask for an order"
	_talk(convo)
	if not c.asked or not c.prompt().contains("menu"):
		return "asked, the prompt is '%s', not the menu" % c.prompt()
	GameState.g.coins = 0
	c.use("", "", [])
	for _k in 40:
		await tree.process_frame
	if not c.open or not GameState.ui_open or c._board.visible or not c._rig.visible:
		return "the menu didn't come up off the counter into the hands"
	var cam := hands.view_camera()
	var sheet := c._rig.find_child("Page", true, false) as Node3D
	for i in c.place.items.size():   # the mouse finds each line where it is drawn
		var m := c.page.row_middle(i) / c.page.size - Vector2(0.5, 0.5)
		var p := sheet.global_transform * Vector3(m.x * FoodCounter.PAGE.size.x, 0, m.y * FoodCounter.PAGE.size.y)
		var s := cam.unproject_position(p)
		if c.row_at(cam.project_ray_origin(s), cam.project_ray_normal(s)) != i:
			return "the mouse on line %d of the menu picks line %d" % [i, c.row_at(cam.project_ray_origin(s), cam.project_ray_normal(s))]
	if c.order(0) or not c.open or convo.on:
		return "an empty purse still ordered"
	c.put_down()
	for i in c.place.items.size():
		var it: Dictionary = c.place.items[i]
		c.pick_up()
		GameState.g.coins = int(it.price)
		if not c.order(i) or c.open or not convo.on or convo.cur.who != "you" or convo.cur.text != it.say:
			return "ordering the %s didn't have the keeper say so" % it.name
		_talk(convo)
		if int(GameState.g.coins) != 0:
			return "the %s cost %d coins, not %d" % [it.name, int(it.price) - int(GameState.g.coins), it.price]
		if it.has("watch"):
			continue
		var why := await _have(it.id, "togo" if it.has("stock") else "food", hands)
		if why != "":
			return why
	return ""


## What was just given is in the hands as its own model, and goes the way it should.
static func _have(id: String, k: String, hands: Hands) -> String:
	var tree := hands.get_tree()
	var food := TownFood.inst
	await tree.process_frame
	await tree.process_frame
	if hands.held_key != k or hands.held == null or TownFood.top(k) != id:
		return "the %s is not in the hands (%s)" % [id, hands.held_key]
	if hands.held.find_child(id + "_0", true, false) == null or hands.held.find_child("arm*", true, false) == null:
		return "the %s is held without its model or a hand" % id
	if not ResourceLoader.exists("res://assets/px/%s.png" % HudHotbar.describe(k)[0]):
		return "the %s has no picture for the hotbar" % id
	GameState.save_game()
	GameState.g[k] = []
	GameState.load_game()
	if TownFood.pile(k).size() != 1 or TownFood.top(k) != id:
		return "the %s did not survive a save and load" % id
	if k == "togo":
		var stock := int(GameState.g.stock)
		var n := int(Menus.item(id).stock)
		if TownFood.stock_up() != n or int(GameState.g.stock) != stock + n or not TownFood.pile("togo").is_empty():
			return "the %s put away added %d baskets, not %d" % [id, int(GameState.g.stock) - stock, n]
		return ""
	var line: String = TownFood.pile("food")[-1].line
	for left in [2, 1, 0]:
		food._mouthful()
		if int(TownFood.pile("food")[-1].left) != left:
			return "a mouthful of the %s left %s" % [id, TownFood.pile("food")[-1].left]
	food._swallowed()
	var convo: Conversations = tree.get_first_node_in_group("guests_mgr").convo
	if not TownFood.pile("food").is_empty() or not convo.on or convo.cur.text != line:
		return "the %s was not finished with a word about it" % id
	_talk(convo)
	return ""


## The three free or cheap bites on a shop panel (shop.gd EAST).
static func _panel(player: Node3D) -> String:
	var rows: Array = preload("res://scripts/shop.gd").EAST.values().reduce(func(a, b): return a + b, []).filter(func(i): return i.has("food"))
	if rows.size() != 3:
		return "town food: %d things to eat on the east side's panels, not 3" % rows.size()
	for it in rows:
		TownFood.give(it)
		var why := await _have(it.id, "food", player.hands)
		if why != "":
			return "town food: " + why
	return ""


static func _talk(convo: Conversations) -> void:
	for _k in 40:
		if not convo.on:
			return
		convo.advance()
