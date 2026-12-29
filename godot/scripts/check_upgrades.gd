extends Node
## `--check` for port PR 10: the board lists all of 1.0's upgrades; buying each one by cheat takes its price (or the
## peddler's 40% off), refuses a locked, owned or too dear one, shows its prop in the inn and moves its number. Called by
## main.gd; run() returns "" or why it failed. It puts the keeper's coins and upgrades back as it found them.

const COUNT := 49   ## 1.0 has 41: the ice-fishing hut is not in 2.0, five for the treats (treats.gd) and three soups and the lamps are new
const PRICE_SUM := 2450   ## 1.0's UPGRADES added up (2130) less the ice hut (90), the treats (205) and the three new soups (160), and the lamps (45)


func run(host: Node, _player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	var g: Dictionary = GameState.g
	var was := {"tut": g.tutDone, "coins": g.coins, "up": g.up.duplicate(), "recipe": g.get("recipe", "soup"), "sale": g.get("sale")}
	var n: Dictionary = GameState.n
	var mouse := Input.mouse_mode
	var board := UpgradeBoard.new(inn)
	host.add_child(board)
	var fail: String = await _run(board, inn, g, n)
	board.free()
	g.coins = was.coins
	g.up = was.up
	g.recipe = was.recipe
	g.sale = was.sale
	g.tutDone = was.tut
	inn.dress.refresh()
	Input.mouse_mode = mouse
	return fail


func _run(board: UpgradeBoard, inn: Node3D, g: Dictionary, n: Dictionary) -> String:
	var dress: InnDress = inn.dress
	if UpgradesData.UPGRADES.size() != COUNT or UpgradesData.cats() != ["Comfort", "Kitchen", "Rooms", "Outdoors", "Decor"]:
		return "the upgrade table has %d upgrades in %s" % [UpgradesData.UPGRADES.size(), UpgradesData.cats()]
	var sum := 0
	for u in UpgradesData.UPGRADES:
		sum += int(u.cost)
	if sum != PRICE_SUM:
		return "the upgrade prices add up to %d, not %d" % [sum, PRICE_SUM]
	for u in UpgradesData.UPGRADES:
		if not ResourceLoader.exists("res://assets/px/%s.png" % UpgradeBoard.icon_of(u.id)):
			return "the shop has no icon for %s" % u.id
	for s in [[1280, 720, 2], [1280, 800, 2], [1920, 1080, 2], [2560, 1440, 3], [3440, 1440, 3], [3840, 2160, 4], [800, 600, 2]]:
		if PixelUi.step_for(Vector2i(s[0], s[1])) != s[2]:
			return "the UI's pixel is %d at %dx%d, not %d" % [PixelUi.step_for(Vector2i(s[0], s[1])), s[0], s[1], s[2]]
	for u in UpgradesData.UPGRADES:   # one line each, beside its picture and price
		for t in [u.name, u.desc]:
			var wide := PixelUi.pixel_font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			if wide > 200.0:
				return "the shop's '%s' is %d art pixels wide: it wraps" % [t, wide]
	g.up = {}
	g.sale = null
	g.coins = 0
	g.tutDone = true   # the tutorial night keeps the fire from dying
	# before: the numbers the upgrades move
	var fire: Fire = inn.get_node("Fire")
	var cook: Cooking = inn.get_node("Cooking")
	var chops0 := Chopping.chops_needed()
	var hp0 := Felling.tree_hp()
	var slots0 := cook.carry_slots()
	var recipes0 := Recipes.unlocked_recipes().size()
	var burn0 := _burn(fire, n)
	# too dear and locked are refused
	g.coins = 29
	if board.buy("insul"):
		return "bought moss insulation with 29 of 30 coins"
	g.coins = 5000
	if board.buy("backpack2") or board.buy("sugarcookie"):
		return "bought an upgrade whose need is missing"
	if board.buy("not_an_upgrade"):
		return "bought an upgrade that does not exist"
	if _count_visible(dress, "backpack2") != 0:
		return "a locked upgrade showed a prop"
	# every upgrade, in table order (a need always comes first)
	g.coins = 5000
	for u in UpgradesData.UPGRADES:
		var before := int(g.coins)
		var cue := "ledger_sign" if Recipes.RECIPES.has(u.id) else "upgrade_fit"
		var sounded := int(Sfx.played.get(cue, 0))
		if not board.buy(u.id):
			return "could not buy %s" % u.id
		if not GameState.has_up(u.id) or before - int(g.coins) != int(u.cost):
			return "%s cost %d, not %d" % [u.id, before - int(g.coins), u.cost]
		if board.buy(u.id):
			return "bought %s twice" % u.id
		if Sfx.played.get(cue, 0) != sounded + 1:
			return "expected one %s for %s" % [cue, u.id]
		var pieces := dress._gated.filter(func(x): return x.gate == u.id)
		for p in pieces:
			if not p.node.visible:
				return "%s is bought but its %s is still hidden" % [u.id, p.node.name]
	if int(g.coins) != 5000 - PRICE_SUM:
		return "buying all left %d coins" % g.coins
	# the numbers
	if Chopping.chops_needed() != chops0 - 1 or Felling.tree_hp() != hp0 - 1:
		return "the sharp axe left %d swings per log and %d per tree" % [Chopping.chops_needed(), Felling.tree_hp()]
	if cook.carry_slots() != slots0 + 2:
		return "the rucksacks carry %d, not %d" % [cook.carry_slots(), slots0 + 2]
	if Recipes.unlocked_recipes().size() != recipes0 + 7 or g.recipe != "fishstew":
		return "the recipes unlocked %d (now cooking %s)" % [Recipes.unlocked_recipes().size(), g.recipe]
	if not (_burn(fire, n) < burn0 * 0.8):
		return "the bigger hearth burns %.3f, was %.3f" % [_burn(fire, n), burn0]
	var pot: Node3D = inn.dress.model.get_node("Item_cauldron")
	if not is_equal_approx(pot.scale.x, 1.2):
		return "the big stockpot is x%.2f" % pot.scale.x
	var kettle_copper := false
	for m in InnDress.meshes(inn.dress.model.get_node("Item_kettle")):
		for i in m.mesh.get_surface_count():
			var o := m.get_surface_override_material(i) as StandardMaterial3D
			kettle_copper = kettle_copper or (o != null and o.albedo_color.is_equal_approx(Color.hex(0xC27A4AFF)))
	if not kettle_copper:
		return "the copper kettle is not copper"
	# a peddler's sale: 40% off, rounded
	g.up = {}
	g.sale = "stove"
	g.coins = 83
	if board.buy("stove"):
		return "bought the stove (140, 84 on sale) with 83 coins"
	g.coins = 85
	if not board.buy("stove") or int(g.coins) != 1:
		return "the 40%% off stove left %d coins" % g.coins
	# the panel itself: opens with B's toggle, lists a row per upgrade, closes handing the keeper back
	g.up = {}
	g.sale = null
	g.coins = 100
	board.open()
	await get_tree().process_frame
	await get_tree().process_frame
	var rows := board._list.find_children("*", "Button", true, false).filter(func(b): return b.has_meta("id"))
	if not GameState.ui_open or rows.size() != COUNT:   # the Supplies (PR 14) and Decorate (PR 19) rows have no id
		return "the board showed %d buy buttons (ui_open %s)" % [rows.size(), GameState.ui_open]
	var affordable := rows.filter(func(b): return not b.disabled and b.has_meta("id")).size()   # not the Decorate row
	var expect := UpgradesData.UPGRADES.filter(func(u): return not UpgradesData.locked(u) and u.cost <= 100).size()
	if affordable != expect:
		return "the board offers %d upgrades for 100 coins, not %d" % [affordable, expect]
	board.close()
	if GameState.ui_open:
		return "closing the board left the panel flag on"
	print("upgrades: %d bought, props shown, numbers moved" % COUNT)
	return ""


func _count_visible(dress: InnDress, gate: String) -> int:
	return dress._gated.filter(func(x): return x.gate == gate and x.node.visible).size()


## How fast the fire falls over one second of simulate().
func _burn(fire: Fire, n: Dictionary) -> float:
	n["fire"] = 70.0
	fire.simulate(1.0)
	return 70.0 - float(n.fire)
