extends Node
## `--check` for port PR 7: fill the basket off the pantry shelves, cook a plain, a good and a perfect pot (the good and
## perfect ones stirred and seasoned through StirGame), ladle bowls (the mittens hold them), serve each to a stub guest,
## drink one with F, and cook a slow pot. Called by main.gd after the player check; run() returns "" or why it failed.

const GUEST_SRC := "extends Node3D\nvar got := []\nfunc receive(kind, dish = null) -> bool:\n\tgot.append([kind, dish])\n\treturn true\n"

var _player: Node3D
var _inn: Node3D
var _c: Cooking
var _hands: Hands
var _guest: Node3D
var _board_kids := 0   ## what the cutting board is made of


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	_player = player
	_inn = inn
	_hands = player.hands
	_c = inn.get_node_or_null("Cooking")
	if _c == null:
		return "no Cooking under the inn"
	_board_kids = _c.block_board.get_child_count()
	var n: Dictionary = GameState.n
	GameState.g["pantry"] = Pantry.FULL.duplicate()
	n["fire"] = 70.0
	n["handsFree"] = true
	var s := GDScript.new()
	s.source_code = GUEST_SRC
	s.reload()
	_guest = Node3D.new()
	_guest.set_script(s)
	_guest.add_to_group("guests")
	host.add_child(_guest)
	_guest.global_position = inn.to_global(Vector3(-0.4, 0, -1.2))
	await _frames(3)
	var dish_bad := _every_dish()
	if dish_bad != "":
		return dish_bad
	# the shelves: every ingredient has a Usable, and a mix that is no recipe is turned down
	for k in ["potato", "carrot", "onion", "turnip", "barley", "mushroom", "oats", "honey", "milk", "corn", "cream"]:
		if not _c.ing_use.has(k) or _c.ing_use[k].is_empty():
			return "the pantry has no %s on its shelves" % k
	_stand(InnDress.PANTRY_AT + Vector3(0, 0.1, 1.0))
	var bad := _add("potato")
	if bad != "":
		return bad
	var o: String = _c.ing_use.milk[0].prompt_for(_player)
	if o == "" or o.begins_with("E: "):
		return "milk went in with the potato (prompt '%s')" % o
	bad = _add("carrot")
	if bad != "":
		return bad
	var left := Pantry.of("carrot")   # taken by mistake: back onto its shelf, and in again
	var back: String = _c.ing_use.carrot[0].prompt_for(_player)
	_c.ing_use.carrot[0].interact(_player)
	if back != "E: put back carrot" or n.basket != ["potato"] or n.veg or Pantry.of("carrot") != left + 1:
		return "'%s' left %s in the basket, %s on the shelf (%d before)" % [back, n.basket, Pantry.of("carrot"), left]
	bad = _add("carrot")
	if bad != "":
		return bad
	if n.veg != "soup":
		return "potato and carrot made '%s', not soup" % n.veg
	await _frames(2)
	if _hands.held_key != "veg" or _hands.held == null or _hands.held.find_children("*Mitt", "MeshInstance3D", true, false).is_empty():
		return "the basket is not in the mittens (holding '%s')" % _hands.held_key
	if Hands.item_name("veg") != "Soup basket":
		return "the hotbar calls the basket '%s'" % Hands.item_name("veg")
	bad = _add("onion")
	if bad != "":
		return bad
	for k in ["potato", "carrot", "onion", "milk"]:
		if Pantry.of(k) != Pantry.FULL[k] - (0 if k == "milk" else 1):
			return "after a potato, a carrot and an onion the pantry has %d of %s" % [Pantry.of(k), k]
	bad = await _bare_pantry()
	if bad != "":
		return bad
	# a plain pot
	bad = await _start_pot()
	if bad != "":
		return bad
	bad = await _ready_pot()
	if bad != "":
		return bad
	bad = await _ladle_and_serve("plain")
	if bad != "":
		return bad
	bad = await _ladle_and_drink()
	if bad != "":
		return bad
	if n.pot != "empty" or n.potCount != 0:
		return "the pot should be empty after two bowls (pot '%s', count %s)" % [n.pot, n.potCount]
	# a good pot: three perfect turns of the ladle, then walk off before the seasoning
	_fill_basket(["potato", "carrot"])
	bad = await _start_pot()
	if bad != "":
		return bad
	bad = await _stir(3, false)
	if bad != "":
		return bad
	if n.potQ != 2:
		return "three perfect turns gave %s stars, wanted 2" % n.potQ
	bad = await _ready_pot()
	if bad != "":
		return bad
	bad = await _ladle_and_serve("good")
	if bad != "":
		return bad
	# a perfect pot: five turns, then salt and herbs in the gold
	n["pot"] = "empty"
	n["potCount"] = 0
	n["bowls"] = 0
	_fill_basket(["potato", "carrot", "onion"])
	bad = await _start_pot()
	if bad != "":
		return bad
	bad = await _stir(5, true)
	if bad != "":
		return bad
	if n.stirPerf != 5 or Sfx.played.has("jackpot"):
		return "five perfect turns in a row did not swirl gold (run %s)" % n.stirPerf
	if n.potQ != 3 or n.seasonPts != 2.0:
		return "perfect pot: %s stars, seasoning %s (wanted 3 and 2)" % [n.potQ, n.seasonPts]
	bad = await _ready_pot()
	if bad != "":
		return bad
	bad = await _ladle_and_serve("perfect")
	if bad != "":
		return bad
	bad = _soup_moves()
	if bad != "":
		return bad
	# a cold pot is tipped out for a fresh basket
	n["pot"] = "ready"
	n["readyT"] = Cooking.COOL + 1.0
	n["bowls"] = 1
	_fill_basket(["potato", "carrot"])
	_stand(Cooking.POT_AT + Vector3(0.0, -0.4, 1.0))
	await _frames(1)
	if not _c.pot_use.prompt_for(_player).contains("empty the pot"):
		return "no tip-out prompt for a cold pot ('%s')" % _c.pot_use.prompt_for(_player)
	_c.pot_use.interact(_player)
	if n.pot != "empty" or _c.prep.at_pot():
		return "the cold pot was not tipped out"
	bad = await _start_pot()
	if bad != "":
		return bad
	if n.pot != "cooking" or n.potCount != 3:
		return "the cold pot was not tipped out and restarted (pot '%s')" % n.pot
	n["pot"] = "empty"
	n["potCount"] = 0
	# the slow pot, with its upgrade
	GameState.g.up["pot2"] = 1
	n["pot2"] = {"state": "empty", "dish": null, "ings": [], "cook": 0.0, "bowls": 0, "readyT": 0.0}
	_fill_basket(["potato", "carrot"])
	bad = _chop(5.0)
	if bad != "":
		return bad
	_stand(Cooking.POT2_AT + Vector3(0.0, -0.2, 1.0))
	if not _c.pot2_use.prompt_for(_player).begins_with("E: add to pot"):
		return "no slow pot prompt ('%s')" % _c.pot2_use.prompt_for(_player)
	_c.pot2_use.interact(_player)
	if n.pot2.state != "cooking" or not _basket_empty():
		return "the slow pot did not take the basket (%s)" % n.pot2
	n.pot2["cook"] = 0.999
	await _frames(20)
	if n.pot2.state != "ready" or n.pot2.bowls != 2:
		return "the slow pot did not finish (%s)" % n.pot2
	_c.pot2_use.interact(_player)
	await _frames(2)
	if not n.bowl or n.bowlQ != 1 or n.pot2.bowls != 1:
		return "the slow pot gave no bowl (bowl %s, q %s, left %s)" % [n.bowl, n.bowlQ, n.pot2.bowls]
	n["bowl"] = false
	bad = await _cutting()
	if bad != "":
		return bad
	n["cutUp"] = false
	_fill_basket([])
	n["veg"] = null
	GameState.g.up.erase("pot2")
	n["pot2"] = {"state": "empty", "dish": null, "ings": [], "cook": 0.0, "bowls": 0, "readyT": 0.0}
	await _frames(2)
	n["handsFree"] = true
	_guest.queue_free()
	queue_free()
	return ""


func _frames(k: int) -> void:
	for i in k:
		await get_tree().process_frame


func _stand(at: Vector3) -> void:
	_player.global_position = _inn.to_global(at)
	_player.rotation.y = 0.0


## Every dish: its basket, its place in the tables, its icons, and its own soup in the bowl, on the disc and with the loose pieces liquids.gd wants.
func _every_dish() -> String:
	var D := preload("res://data/guests_data.gd")
	var was = GameState.g.get("up")
	GameState.g["up"] = {}
	for k in Recipes.RECIPES:
		GameState.g.up[k] = 1
	var bad := ""
	var seen := {}
	for k in Recipes.RECIPES:
		var P: Dictionary = Recipes.RECIPE_PARTS[k]
		if Recipes.basket_dish(P.core) != k or Recipes.basket_dish(P.core + [P.extra]) != k or not Recipes.can_add_ing(P.core.slice(0, 1), P.core[1]):
			bad = "its basket makes %s" % Recipes.basket_dish(P.core)
		elif not D.DISHES.has(k) or D.DISHES[k].color != Recipes.RECIPES[k].color or not D.LIKE_LINES.has(k) or D.DISH_PX.get(k) != Recipes.DISH_PX.get(k):
			bad = "guests_data.gd does not know it"
		elif [Recipes.DISH_PX[k], HudHotbar.DISH.get(k, "?")].any(func(i): return not ResourceLoader.exists("res://assets/px/%s.png" % i)):
			bad = "it has no icon"
		else:
			var o := Hands.clone_item("Item_bowl")
			var top := Hands.fill_soup(o, k)
			var bits := Liquids._split((top.get_child(0) as MeshInstance3D).mesh)
			var r: float = Liquids.KINDS.SoupTop.r
			var box := top.mesh.get_aabb()
			if seen.has(top.mesh):
				bad = "it is served as %s" % seen[top.mesh]
			elif absf(box.size.x - 2.0 * r) > 0.003 or absf(box.size.z - 2.0 * r) > 0.003:
				bad = "its soup is %.3f m across, not %.3f" % [box.size.x, 2.0 * r]
			elif bits.mid.size() < 15 or bits.mid.size() > 24:
				bad = "%d pieces float in it" % bits.mid.size()
			seen[top.mesh] = k
			o.free()
		if bad != "":
			bad = "%s: %s" % [k, bad]
			break
	GameState.g["up"] = was if was != null else {}
	return bad


func _basket_empty() -> bool:
	return (GameState.n.get("basket", []) as Array).is_empty() and not GameState.n.get("veg")


func _fill_basket(list: Array) -> void:
	GameState.n["basket"] = list.duplicate()
	GameState.n["veg"] = Recipes.basket_dish(list)


func _add(k: String) -> String:
	var u: Usable = _c.ing_use[k][0]
	var p := u.prompt_for(_player)
	if not p.begins_with("E: add "):
		return "no add prompt for %s (got '%s')" % [k, p]
	u.interact(_player)
	if not (k in GameState.n.basket):
		return "%s did not go in the basket" % k
	return ""


## Chops the basket at the block, every cut `off` pixels beside its notch, as the mouse and clicks do.
func _chop(off := 0.0) -> String:
	var n: Dictionary = GameState.n
	_stand(Cooking.BLOCK_AT + Vector3(1.0, -0.76, 0))
	var p := _c.block_use.prompt_for(_player)
	if not p.begins_with("E: chop"):
		return "no chop prompt at the block (got '%s')" % p
	_c.block_use.interact(_player)
	var g := _c.prep
	if g.chop.is_empty():
		return "the chopping did not start"
	for i in 1500:
		if g.chop.is_empty():
			break
		var C := g.chop
		for c in C.cuts:
			if not c.done:
				C.x = c.x + g.board.shift(c.x) + off
				break
		g.cut()
		g._step_chop(0.05)
	if not n.get("cutUp"):
		return "the basket never got chopped (%s)" % g.chop
	for k in n.basket:   # the slices themselves lie on the board now, as large as they were cut, none off its edge
		var mine: Array = g.bits.filter(func(q): return q.kind == k)
		if PrepGame.CUTS.has(k) and (mine.size() != PrepGame.CUTS[k] + 1 or mine.any(func(q): return not q.has("mesh") or absf(q.turn.determinant() - 1.0) > 0.01 or q.s - q.w < -0.18 or q.s + q.w > 0.185 or absf(q.l) > 0.11)):
			return "cut %s, but on the board lies %s" % [k, mine]
	if int(n.prepPts) != (2 if off <= PrepGame.NEAR.x else (1 if off <= PrepGame.NEAR.y else 0)):
		return "cuts %.0f px off gave %s prep points" % [off, n.prepPts]
	return ""


## Everything you can cut really comes apart: whole pieces with a closed face each side, lying on the board, and the cut where the knife was.
func _cutting() -> String:
	var n: Dictionary = GameState.n
	var g := _c.prep
	for k: String in PrepGame.CUTS:
		n["basket"] = [k]
		n["veg"] = "soup"
		_stand(Cooking.BLOCK_AT + Vector3(1.0, -0.76, 0))
		_c.block_use.interact(_player)
		g.chop.slide = 0.0
		var whole := MeshCut.volume(g.board.pieces[0].part)
		for i in PrepGame.CUTS[k]:
			var c: Dictionary = g.chop.cuts[(i + 1) % PrepGame.CUTS[k]]   # not from one end to the other: in any order
			g.chop.down = 9.0
			g.chop.x = c.x + g.board.shift(c.x) + 4.0
			var want: float = c.x + 4.0
			g.cut()
			if not c.done or absf(c.x - want) > 0.01:
				return "%s: cut at %.1f, the knife was at %.1f" % [k, c.x, want]
			for j in 30:   # not so far that the next thing comes
				g._step_chop(0.02)
		if g.board.pieces.size() != PrepGame.CUTS[k] + 1:
			return "%s: %d cuts made %d pieces" % [k, PrepGame.CUTS[k], g.board.pieces.size()]
		var sum := 0.0
		for p in g.board.pieces:
			var gape := MeshCut.gape(p.part)
			if gape > 0.00002:
				return "%s: a piece is open by %.2f cm2" % [k, gape * 1e4]
			sum += MeshCut.volume(p.part)
			for d in g.board._posed(p, p.to):
				if d.y < -0.003 or d.x + g.board._cx > 0.17:
					return "%s: a slice lies %s, off the board or in it" % [k, d]
		if absf(sum / whole - 1.0) > 0.02:
			return "%s: its slices together are %.2f of it" % [k, sum / whole]
		g.chop = {}
	# you leave in the middle: nothing is lost, and all is back where it was
	_fill_basket(["potato", "carrot"])
	_c.block_use.interact(_player)
	_c._lean_in(1.0)
	if not _c._pot_cam.current or not _player.still:
		return "cutting, but the view over the board is not"
	g.chop.slide = 0.0
	g.chop.x = g.chop.cuts[0].x
	g.cut()
	g._step_chop(0.2)
	Input.action_press("back")
	await _frames(2)
	Input.action_release("back")
	if not g.chop.is_empty() or n.get("cutUp") or n.basket != ["potato", "carrot"] or n.veg != "soup":
		return "left in the middle of cutting: basket %s, cut up %s, still cutting %s" % [n.basket, n.get("cutUp"), not g.chop.is_empty()]
	_c._lean_in(1.0)
	if not _player.cam.current or _player.still:
		return "the keeper's own view did not come back from the board"
	await get_tree().create_timer(0.6).timeout
	if is_instance_valid(g.board) or _c.block_board.get_child_count() != _board_kids or not _c.block_knife.visible:
		return "the board was not put back"
	_fill_basket(["potato", "carrot"])
	return _chop(10.0)   # and uneven cuts give no head start


## The view over the pot is the same from wherever you raise the board, your feet stay put, and your own eyes come back.
func _set_view() -> String:
	var seen: Array[Transform3D] = []
	for at in [Vector3(0.0, -0.4, 1.0), Vector3(-0.9, -0.4, 1.05)]:
		_stand(Cooking.POT_AT + at)
		await _frames(2)
		_c.prep.grab()
		_c._lean_in(1.0)
		seen.append(_c._pot_cam.global_transform)
		if not _c._pot_cam.current or not _player.still:
			return "the board is up, but the set view over the pot is not"
		_c.prep.release()
		_c._lean_in(1.0)
		if not _player.cam.current or _player.still:
			return "the keeper's own view did not come back from the pot"
	return "" if seen[0].is_equal_approx(seen[1]) else "the view over the pot depends on where you stand"


## Holds E at the pot: sweeps the board clean, lane by lane, then empties the jugs. Every piece must end up in the pot.
func _brush_in() -> String:
	var n: Dictionary = GameState.n
	var list: Array = n.basket.duplicate()
	var want := 0
	var g := _c.prep
	var cut: Array = g.bits.filter(func(q): return q.has("mesh")).map(func(q): return q.mesh) if g._of == ",".join(list) else []
	for k in list:
		want += PrepGame.CUTS[k] + 1 if not cut.is_empty() and PrepGame.CUTS.has(k) else int(SoupPot.PIECES.get(k, [0])[0])
	var had := _c.pot.pieces.size() if int(n.potCount) > 0 else 0
	_c.pot_use.interact(_player)
	if not g.at_pot():
		return "E at the pot did not raise the board"
	if g.bits.size() != want:
		return "%d pieces on the board, not %d" % [g.bits.size(), want]
	var sweeps := int(Sfx.played.get("veg_sweep", 0))
	for lane in 9:
		g.move(Vector2(-400, 0))
		g.move(Vector2(lane * 24.0, 0))
		g.move(Vector2(0, 400))
		for i in 40:
			g.move(Vector2(0, -10))
		if g.bits.is_empty():
			break
	if want > 0 and Sfx.played.get("veg_sweep", 0) != sweeps + 1:
		return "audio: rapid passes should produce a single board sweep"
	if not g.bits.is_empty():
		return "%d pieces would not leave the board" % g.bits.size()
	for i in 2:
		if g.jug == "":
			break
		if n.pot != "empty":
			return "the pot cooks before the %s is in" % g.jug
		g.tilt = 0.1
		g.pour(0.5)
		if g.left < 1.0:
			return "the %s runs without being tipped" % g.jug
		g.tilt = 1.0
		for j in 200:
			if g.jug != "" and n.pot == "empty":
				g.pour(0.05)
	if n.potIngs.size() != list.size() or _c.pot.pieces.size() - had != want:
		return "of %s the pot got %s and %d pieces (wanted %d)" % [list, n.potIngs, _c.pot.pieces.size() - had, want]
	for m in cut:
		if not _c.pot.pieces.any(func(q): return q.node.mesh == m):
			return "a slice you cut is not in the pot"
	g.release()
	return ""


func _start_pot() -> String:
	_stand(Cooking.POT_AT + Vector3(0.0, -0.4, 1.0))
	var n: Dictionary = GameState.n
	n["chopped"] = true   # firewood split tonight (chopping.gd) says nothing about the vegetables
	if not _c.pot_use.prompt_for(_player).begins_with("Chop it first"):
		return "the pot takes a basket that is not chopped ('%s')" % _c.pot_use.prompt_for(_player)
	var bad := _chop()
	if bad != "":
		return bad
	_stand(Cooking.POT_AT + Vector3(0.0, -0.4, 1.0))
	await _frames(2)
	if _hands.held_key != "veg" or _hands.held == null or _hands.held.find_children("Kitchen_board*", "MeshInstance3D", true, false).is_empty():
		return "the chopping board is not in the mittens (holding '%s')" % _hands.held_key
	var p := _c.pot_use.prompt_for(_player)
	if not p.begins_with("Hold E: add to pot"):
		return "no brush prompt at the pot (got '%s')" % p
	bad = await _set_view()
	if bad != "":
		return bad
	bad = _brush_in()
	if bad != "":
		return bad
	n["stirPts"] = 0   # the stirring below is graded on its own
	if n.pot != "cooking" or n.potCount != 3 or not _basket_empty():
		return "the pot did not start (pot '%s', count %s)" % [n.pot, n.potCount]
	if not _c.pot_use.prompt_for(_player).begins_with("Hold E: stir"):
		return "no stir prompt while cooking"
	return ""


## Stir with perfect turns (one a second is mid-band), optionally season in the gold, never let the real timer run.
func _stir(turns: int, season: bool) -> String:
	var st := _c.stir
	var n: Dictionary = GameState.n
	st.set_process(false)   # the check turns the ladle itself
	_c.pot_use.interact(_player)
	if st.stir.is_empty():
		return "E at a cooking pot did not take the ladle"
	var a := 0.0
	var dt := 0.02
	while int(n.goodStirs) < turns:
		a += TAU * 1.0 * dt
		st.stir.cx = 20.0 * cos(a)
		st.stir.cy = 20.0 * sin(a)
		st.update_stir(dt)
		if a > TAU * (turns + 3):
			return "the stir never scored (%d good of %d)" % [n.goodStirs, turns]
	if int(n.goodStirs) != turns or n.stirPts != turns * 2:
		return "%d perfect turns scored %s points" % [turns, n.stirPts]
	if absf(_c.ladle.rotation.y - (st.stir_base - st.stir.spin)) > 0.01:
		return "the ladle does not follow the stir"
	if not season:
		_stand(Cooking.POT_AT + Vector3(0.0, -0.4, 4.0))   # out of reach: no seasoning follows
	st.release()
	st.set_process(true)
	if season:
		for round in 2:
			for i in 150:
				if not st.season.is_empty() and st.season.t > 0.4 and st.season.fall == null:
					break
				await get_tree().process_frame
			if st.season.is_empty():
				return "the %s did not start" % ["salt", "herbs"][round]
			if st.season.kind != ["salt", "herbs"][round]:
				return "wanted %s, got %s" % [["salt", "herbs"][round], st.season.kind]
			st.season.c = StirGame.season_pos(st.season)   # the gold is where the needle is
			st.pinch()
			for i in 90:   # 0.55 s to fall, then 0.65 s to the herbs
				if st.season.is_empty():
					break
				await get_tree().process_frame
			if int(n.seasonN) != round + 1:
				return "pinch %d was not counted (seasonN %s)" % [round + 1, n.seasonN]
	elif not st.season.is_empty():
		return "seasoning started with the keeper out of reach"
	return ""


func _ready_pot() -> String:
	var n: Dictionary = GameState.n
	n["cook"] = 0.998
	n["fire"] = 70.0
	for i in 120:
		if n.pot == "ready":
			break
		await get_tree().process_frame
	if n.pot != "ready" or n.bowls != 2:
		return "the pot did not come ready with 2 bowls (pot '%s', bowls %s)" % [n.pot, n.bowls]
	return ""


func _ladle() -> String:
	_stand(Cooking.POT_AT + Vector3(0.0, -0.4, 1.0))
	var p := _c.pot_use.prompt_for(_player)
	if not p.begins_with("E: stir"):
		return "no ladle prompt (got '%s')" % p
	_c.pot_use.interact(_player)
	return ""


func _ladle_and_serve(tier: String) -> String:
	var n: Dictionary = GameState.n
	var bad := _ladle()
	if bad != "":
		return bad
	await _frames(3)
	if not n.bowl or _hands.held_key != "bowl" or _hands.held == null:
		return "the bowl did not come to hand (holding '%s')" % _hands.held_key
	if _hands.held.find_children("*Mitt", "MeshInstance3D", true, false).is_empty():
		return "no mitten under the bowl"
	var c = Liquids.cup_of(_hands.held.find_child("SoupTop", true, false))
	if c == null or c.p.size() < 15 or c.stew == null:
		return "the soup in your hands does not slosh, or its vegetables are not loose"
	var want: String = {"plain": "Plain", "good": "Good", "perfect": "Perfect"}[tier]
	if not Hands.item_name("bowl").begins_with(want):
		return "the hotbar calls a %s bowl '%s'" % [tier, Hands.item_name("bowl")]
	# a full pair of hands: no second ladle, the pot says so
	for k in ["cup", "log", "blanket"]:   # four things on you are no full pair of hands
		n[k] = true
	var four := _c.hands_full()
	var spare: Array = n.get("spareBowls", [])
	n["spareBowls"] = spare + [{}]
	var said := _c.pot_use.prompt_for(_player)
	for k in ["cup", "log", "blanket"]:
		n[k] = false
	n["spareBowls"] = spare
	if four or not said.begins_with("Your hands are full"):
		return "four things are too many: %s; with five the pot says '%s'" % [four, said]
	_stand(Cooking.POT_AT + Vector3(0.0, -0.4, 0.2))
	_guest.global_position = _inn.to_global(Cooking.POT_AT + Vector3(0.0, -0.55, 0.9))
	var gu: Usable = _guest.get_meta("cook_use", null)
	if gu == null:
		return "the stub guest got no serve Usable"
	if not gu.prompt_for(_player).begins_with("E: give "):
		return "no serve prompt at the guest ('%s')" % gu.prompt_for(_player)
	_guest.got.clear()
	gu.interact(_player)
	if _guest.got.size() != 1 or _guest.got[0][0] != "food" or _guest.got[0][1].tier != tier or _guest.got[0][1].dish != "soup":
		return "serving a %s bowl gave the guest %s" % [tier, _guest.got]
	if n.bowl:
		return "the bowl was still in hand after serving"
	await _frames(3)
	if _hands.held_key == "bowl":
		return "the hands still show a bowl after serving"
	if gu.prompt_for(_player) != "":
		return "the guest is offered a bowl you do not hold"
	return ""


func _ladle_and_drink() -> String:
	var n: Dictionary = GameState.n
	var bad := _ladle()
	if bad != "":
		return bad
	n["body"] = 40.0
	if not _c.drink() or absf(float(n.body) - 75.0) > 0.01 or n.bowl:
		return "F did not warm the keeper (body %s)" % n.body
	return ""


## The soup itself (SoupPot): stirred it turns with the ladle, hollows in the middle and keeps its pieces inside the iron; let go it slows down.
func _soup_moves() -> String:
	var night := {"pot": "cooking", "potDish": "stew", "potIngs": ["turnip", "barley", "mushroom"], "potCount": 3, "cook": 0.5, "fire": 70.0, "seasonN": 2}
	var kitchen := (load("res://assets/models/kitchen.glb") as PackedScene).instantiate()
	var s := SoupPot.new(kitchen)
	_c.add_child(s)
	var bad := ""
	s.look(night, 0.0, 0.5, true)
	if s.pieces.size() != 5 + 13 + 4 + 7:
		bad = "a stew floats %d pieces, not 29" % s.pieces.size()
	var t0 := Time.get_ticks_usec()
	for i in 240:
		s.ladle.rotation.y -= TAU / 60.0   # a turn a second, for four seconds
		s.step(-TAU, 1.0, false)
	var ms := (Time.get_ticks_usec() - t0) / 240000.0
	var spun := s.spin_at(0.08)
	if bad == "" and (spun > -1.0 or spun < -TAU):
		bad = "a turn a second carries the soup round at %.2f rad/s" % spun
	if bad == "" and s._hollow[0] >= s._hollow[SoupPot.RINGS - 1]:
		bad = "stirred soup does not hollow in the middle"
	for i in 5:   # a carrot brushed in: every piece falls in and floats
		s.drop("carrot", Vector3(0.02 * i - 0.04, 0.2, 0.1), Vector3(0, 0, -0.2))
	s.took("carrot")
	night.potIngs.append("carrot")
	s.look(night, 0.0, 0.5, true)
	if bad == "" and s.pieces.size() != 34:
		bad = "a carrot brushed in makes %d pieces, not 34" % s.pieces.size()
	for i in 60:
		s.step(0.0, 1.0, false)
	for q in s.pieces:
		if bad == "" and (not q.p.is_finite() or Vector2(q.p.x, q.p.z).length() > s.radius or absf(q.p.y - s.level) > 0.06):
			bad = "a piece of %s left the soup (%s)" % [q.kind, q.p]
	for i in 300:
		s.step(0.0, 0.0, false)
	if bad == "" and absf(s.spin_at(0.08)) > absf(spun) * 0.3:
		bad = "the soup never slows down (%.2f rad/s after five seconds)" % s.spin_at(0.08)
	s.free()
	kitchen.free()
	print("soup step: %.2f ms" % ms)
	return bad


## Only food stands in the pantry (and its crates), and exactly as much of it as you have.
func _bare_pantry() -> String:
	var had: Dictionary = GameState.g.pantry
	for want: Dictionary in [{}, {"potato": 1, "milk": 3, "barley": 5}, Pantry.FULL.duplicate(), {"carrot": 30}]:
		GameState.g.pantry = want
		await _frames(2)
		for k in Pantry.FULL:
			var shown: int = _c._goods[k].filter(func(o): return o.visible).size()
			if shown != mini(int(want.get(k, 0)), Pantry.FULL[k]) or _c._goods[k].size() != Pantry.FULL[k]:
				return "with %s the pantry shows %d of %s" % [want, shown, k]
	GameState.g.pantry = {}
	var basket: Array = GameState.n.get("basket", [])
	GameState.n["basket"] = []
	var none := _c.ing_prompt("onion")
	GameState.n["basket"] = basket
	if not none[0].begins_with("No onion"):
		return "with no onions left the shelf says %s" % [none]
	GameState.g.pantry = had
	await _frames(2)
	return ""
