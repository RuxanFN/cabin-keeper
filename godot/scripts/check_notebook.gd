extends Node
## `--check` for port PR 18: J raises the book (the hands drop what they hold, the mouse is freed), every tab that has pages
## is reachable and draws its pages, a page turns (the sheet shows, then the new spread lands), a toast from the HUD lands in
## the Notes, a job the game marked done ticks itself off, a ray through a tab finds that tab, and J lowers the book again.
## Called by main.gd after the quests check; run() returns "" or why it failed.


func run(host: Node, _player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	var keep_g: Dictionary = GameState.g
	var keep_n: Dictionary = GameState.n
	GameState.g = GameState.fresh_game()
	GameState.g.night = 6
	GameState.g["hasRod"] = true
	GameState.g["fish"] = {"caught": {"perch": 2}, "total": 2, "sold": 0, "soldCoins": 0}
	GameState.g["logbook"] = {"bram": 3}
	GameState.g["quests"] = {"bram": {"s": 1, "st": "active", "prog": 2, "night": 4}}
	GameState.n = GameState.fresh_night()
	GameState.ui_open = false
	var why := await _run(inn)
	GameState.g = keep_g
	GameState.n = keep_n
	GameState.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_free()
	return why


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Run frames until `cond` holds (false after `max` frames).
func _until(cond: Callable, max := 240) -> bool:
	for i in max:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()


func _run(inn: Node3D) -> String:
	var nb := inn.get_node_or_null("Notebook") as Notebook
	if nb == null:   # the street scene the checks run in has no notebook of its own
		nb = Notebook.new()
		nb.name = "Notebook"
		inn.add_child(nb)
	var hands: Hands = (get_tree().get_first_node_in_group("player") as Node).hands
	if nb.busy():
		return "the notebook says it is busy before anything is going on"
	nb.toggle()   # what J does
	if not nb.open or not GameState.ui_open or Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		return "J did not raise the book and free the mouse (open %s, ui_open %s)" % [nb.open, GameState.ui_open]
	if not await _until(func(): return nb.k >= 1.0 and hands.drop > 0.49):
		return "the book did not come all the way up (k %.2f, hands dropped %.2f)" % [nb.k, hands.drop]
	if nb.rig == null or not nb.rig.visible or nb.rig.get_child_count() < 3:
		return "the book and its two mittens are not in view"
	# every tab that has pages draws them
	var pages := NbContent.book_pages()
	if pages.size() % 2 != 0 or pages.size() < 12:
		return "the book has %d pages" % pages.size()
	var seen := {}
	for t in NbContent.TABS.size():
		if not NbContent.has_tab(t):
			continue
		nb.go_tab(t)
		if not await _until(func(): return nb.flip.is_empty() and NbContent.tab_of_spread(nb.spread) == t):
			return "tab %d (%s) could not be turned to" % [t, NbContent.TABS[t]]
		await _frames(3)
		var pl: NbPage = nb._pg[0]
		if pl.page.get("tab") != t:
			return "tab %s: the left page shows tab %s" % [NbContent.TABS[t], pl.page.get("tab")]
		if NbPage.draws.get(pl.page.kind, 0) < 1 and DisplayServer.get_name() != "headless":
			return "the %s page never drew" % pl.page.kind
		seen[t] = true
	for t in NbContent.TABS.size():
		if not seen.has(t):
			return "tab %s has no pages (rod, quest and logbook were set up)" % NbContent.TABS[t]
	# the logbook knows who is met
	if not NbContent.log_met("bram") or NbContent.log_met("zzz") or NbContent.roster().size() < 20:
		return "logbook: bram met %s, roster %d" % [NbContent.log_met("bram"), NbContent.roster().size()]
	var qs := NbContent.quest_list()
	if qs.size() != 1 or qs[0].key != "bram":
		return "quest list %s" % [qs.map(func(e): return e.key)]
	# the Collection counts what the save holds, and is full when everything is found
	var R := NbCollection.rows()
	var cnt := {}
	for r in R:
		cnt[r[0]] = r[1]
		if r[2] and (r[1] < 0 or r[1] > r[2]):
			return "collection: %s has %d of %d" % r
	if cnt["Fish"] != 1 or cnt["Guests met"] != 1 or cnt["Stars"] != 0 or cnt["Friends made"] != 0:
		return "collection counts %s (one fish and one guest were set up)" % cnt
	for C in Scope.CONSTS:
		GameState.g.consts[C.key] = 4
	for t in NbCollection.D.TRAVELERS:
		GameState.g.gifts[t.gift.id] = true
	for k in NbCollection.SD.SHELF_ORDER:
		GameState.g.visitGifts[k] = 5
	for r in NbCollection.rows():
		if r[0] in ["Stars", "Gifts", "Visitors' shelf"] and r[1] != r[2]:
			return "collection: everything found, but %s says %d of %d" % r
	# a page turns
	nb.go_tab(0)
	await _until(func(): return nb.flip.is_empty() and nb.spread == 0)
	nb.go(1)
	if nb.flip.is_empty() or nb.spread != 1:
		return "go(1) did not start a page turn (flip %s, spread %d)" % [nb.flip, nb.spread]
	await _frames(4)
	if not nb._sheet.visible or float(nb._sheet_mat.get_shader_parameter("k")) <= 0.0:
		return "the turning sheet is not showing"
	if not await _until(func(): return nb.flip.is_empty()):
		return "the page never landed"
	await _frames(6)   # the landed sheet stays a few frames over the page meshes while their viewports re-render
	if nb._sheet.visible or nb.spread != 1:
		return "after the turn: sheet visible %s, spread %d" % [nb._sheet.visible, nb.spread]
	nb.go(0)
	await _until(func(): return nb.flip.is_empty() and nb.spread == 0)
	# a toast writes into the notes
	var tag := "Notebook check %d" % Time.get_ticks_msec()
	if get_tree().has_group("hud"):
		get_tree().call_group("hud", "note", tag)
	else:
		nb.add_note(tag)
	var notes: Array = GameState.n.get("nbNotes", [])
	if notes.is_empty() or notes[0].text != tag or String(notes[0].clock).is_empty():
		return "the toast did not land in the notes (%s)" % [notes]
	var count := notes.size()
	nb.add_note(tag)
	if GameState.n.nbNotes.size() != count:
		return "the same note twice in a row was written twice"
	# a job the game marked done ticks itself off while the book is in view
	GameState.n.chores.fire = true
	nb._last_tick = 0.0
	if not await _until(func(): return GameState.n.get("nbTicks", {}).has("fire")):
		return "the 'fire' job was never ticked off"
	if GameState.n.chores.soup or GameState.n.get("nbTicks", {}).has("soup"):
		return "the notebook ticked a job the game had not finished"
	# a ray through a tab finds it
	nb.go_tab(1)
	await _until(func(): return nb.flip.is_empty() and nb.spread > 0)
	var cam := hands.view_camera()
	for i in nb._tabs.size():
		var tb = nb._tabs[i]
		if tb == null or not tb.mesh.visible:
			continue
		var c: Vector3 = tb.mesh.global_transform * tb.mesh.get_aabb().get_center()
		var o := cam.global_position
		var got := nb.tab_hit(o, (c - o).normalized())
		if got != i:
			return "a ray at tab %d found tab %d" % [i, got]
	# the Fish page's sell button is armed by the first click and sells on the second
	GameState.g["fishBag"] = ["perch", "trout"]
	nb.go_tab(5)
	await _until(func(): return nb.flip.is_empty() and NbContent.tab_of_spread(nb.spread) == 5)
	var coins0 := int(GameState.g.coins)
	var pond := get_tree().get_first_node_in_group("pond") as Pond
	if pond != null:
		nb.sell_fish("perch")
		if not nb.fish_armed("perch") or int(GameState.g.coins) != coins0:
			return "the first click on 'Sell one' sold or did not arm"
		nb.sell_fish("perch")
		if int(GameState.g.coins) != coins0 + FishData.price("perch", false) or Pond.bag() != ["trout"]:
			return "the second click did not sell one perch (coins %d, pail %s)" % [GameState.g.coins, Pond.bag()]
	# Esc lowers it
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	nb._unhandled_input(esc)
	if nb.open or GameState.ui_open:
		return "Esc did not close the book"
	if not await _until(func(): return nb.k <= 0.0 and hands.drop < 0.01 and not nb.rig.visible):
		return "the book did not lower (k %.2f)" % nb.k
	return ""
