extends Node
## `--check` for the wood-and-paper panels (PR 3 of the pixel UI): the morning ledger, a conversation and the tutorial card,
## at 1280x720 in every text size, sit whole on the screen and on the art-pixel grid; the ledger grows with a short night
## and scrolls a long one, its stars all stamped and its coins counted up; the picked reply is the lit row; the art they draw exists. Called by main.gd; run() returns "" or
## why it failed, and puts the window, text size, mouse and open-UI flag back as it found them.

const ART := ["star", "star_half", "slip", "letter", "glass", "glass_btn", "glass_btn_lit", "glass_btn_down", "glass_btn_off", "glass_card", "glass_pop", "glass_field", "glass_bar", "point_e", "point_se", "bubble", "bubble_tail", "bubble_cross", "bubble_tail_cross", "cursor", "cursor_hand"]


func run(host: Node, _player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	var keep := {"text": GameState.settings.get("text", 0), "size": get_window().size, "mouse": Input.mouse_mode, "open": GameState.ui_open, "convo": GameState.n.get("convoOn", false)}
	get_window().size = Vector2i(1280, 720)   # a headless run's window is 64x64
	var fail := await _run(host)
	if fail == "":
		fail = await _pages(host, inn)
	if fail == "":
		fail = await _counter()
	GameState.settings["text"] = keep.text
	get_window().size = keep.size
	PixelUi.refresh()
	Input.mouse_mode = keep.mouse
	GameState.ui_open = keep.open
	GameState.n["convoOn"] = keep.convo
	queue_free()
	return fail


func _frames(n := 4) -> void:
	for i in n:
		await get_tree().process_frame


## "" if `c` is whole on the screen with its corner on the art grid.
func _placed(what: String, c: Control, t: int) -> String:
	var p := PixelUi.px()
	var r := c.get_global_rect()
	if not Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).encloses(r):
		return "%s runs off the screen at text %d (%s)" % [what, t, r]
	if int(r.position.x) % p != 0 or int(r.position.y) % p != 0:
		return "%s is off the %d px art grid at text %d (%s)" % [what, p, t, r.position]
	return ""


static func tally(guests: int) -> Dictionary:
	var rows := []
	for i in guests:
		rows.append({"who": "Guest %d" % i, "quote": "Good soup, good fire. I slept well.", "bad": "", "stars": "****+", "tip": 5 + i, "dish": "stew"})
	return {"night": 4, "empty": false, "earned": 38, "coins": 162, "rows": rows,
		"story": {"note": "A folded page of music on the mantel.", "gift": "An accordion", "effect": "guests linger warmer"} if guests > 2 else {},
		"letter": "Wren", "news": [["Cat", "The cat slept on a coat all night."]] if guests > 2 else [],
		"extras": [{"art": "flame", "who": "Bonus", "sub": "The fire never burned low", "tip": 10}],
		"rank": Rank.progress({"rank": 3, "guestsServed": 14}, 2), "plan": {"event": "blizzard", "challenge": "pets"}}


func _run(host: Node) -> String:
	for a in ART:
		if not ResourceLoader.exists(PixelUi.ART % a):
			return "the paper panels' art '%s' is missing" % a
	var morning := MorningScreen.new()
	morning.has_shop = true
	host.add_child(morning)
	var convo := Conversations.new()
	host.add_child(convo)
	var rank_up := RankScreen.new()
	host.add_child(rank_up)
	var fail := ""
	for t in [0, 1, 2]:
		GameState.settings["text"] = t
		PixelUi.refresh()
		fail = await _ledger(morning, t)
		if fail == "":
			fail = await _talk(convo, t)
		if fail == "":
			fail = await _ranks(rank_up, t)
		if fail != "":
			break
	morning.free()
	convo.free()
	rank_up.free()
	return fail


## The guide, the cheats and the decorate page (PR 3b): the page and every button on it whole on screen and on the grid,
## at every text size; key caps stay glued to the punctuation round them.
func _pages(host: Node, inn: Node3D) -> String:
	var w := KbdLine.words("{W A S D} walk · ({J}).")
	if w != PackedStringArray(["{W A S D}", "walk", "·", "({J})."]):
		return "KbdLine cut a line with caps into %s" % [w]
	var holder := Control.new()   # the guide hides its parent's other pages: give it one of its own
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(holder)
	var guide := GuideScreen.new()
	holder.add_child(guide)
	var cheats := Cheats.new()
	host.add_child(cheats)
	var decor: DecorScreen = null
	if inn and inn.has_node("Decor"):
		decor = DecorScreen.new(inn)
		host.add_child(decor)
	var fail := ""
	for t in [0, 1, 2]:
		GameState.settings["text"] = t
		PixelUi.refresh()
		guide.open()
		await _frames()
		for i in GuideScreen.pages():
			guide.show_page(i)
			await _frames()
			fail = _all_placed("the guide, page %d" % (i + 1), guide, t) if fail == "" else fail
		guide.close()
		if fail == "":
			cheats._open()
			await _frames()
			fail = _all_placed("the cheats", cheats._panel, t)
			cheats._close()
		if fail == "" and decor:
			if not decor.is_open:
				decor.open(Callable())
			else:
				decor._build()
			await _frames()
			fail = _all_placed("the decorate page", decor._root, t)
		if fail != "":
			break
	if decor and decor.is_open:
		decor.close()
	cheats.free()
	holder.free()
	return fail


## A town shop's counter (hud.gd): on screen and on the grid with the longest list, the HUD out of its way, a prize too dear
## is pale but still says why, and one bought takes its tickets.
func _counter() -> String:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud == null:
		return "there is no HUD to open a shop on"
	var stock: Array = (load("res://scripts/shop.gd") as GDScript).get_script_constant_map().STOCK.arcade
	var keep := [GameState.g.get("tickets", 0), (GameState.g.get("prizes", {}) as Dictionary).duplicate(true)]
	GameState.g["tickets"] = 5
	GameState.n["convoOn"] = false
	var fail := ""
	for t in [0, 1, 2]:
		GameState.settings["text"] = t
		PixelUi.refresh()
		hud.open_shop("Pixel Pines Arcade", stock)
		await _frames()
		fail = _all_placed("the prize counter", hud._shop, t)
		if fail == "" and hud._parts.visible:
			fail = "the HUD still shows behind the prize counter"
		var rows: Array = hud._shop.find_children("*", "Button", true, false).filter(func(b): return b is BuyBtn)
		if fail == "" and (rows.size() != stock.size() or rows[0].dim or not rows[1].dim or rows[1].disabled):
			fail = "with 5 tickets only the %s should look affordable" % stock[0].name
		hud.close_shop()
		await _frames()
		if fail == "" and not hud._parts.visible:
			fail = "the HUD did not come back after the prize counter"
		if fail != "":
			break
	if fail == "":
		hud.open_shop("Pixel Pines Arcade", stock)
		hud._buy("Pixel Pines Arcade", stock[1])
		hud._buy("Pixel Pines Arcade", stock[0])
		if int(GameState.g.tickets) != 0 or int(GameState.g.prizes.get(stock[0].id, 0)) != int(keep[1].get(stock[0].id, 0)) + 1 or GameState.g.prizes.get(stock[1].id, 0) != keep[1].get(stock[1].id, 0):
			fail = "5 tickets did not buy just the %s (%s left, %s)" % [stock[0].name, GameState.g.tickets, GameState.g.prizes]
		hud.close_shop()
	GameState.g["tickets"] = keep[0]
	GameState.g["prizes"] = keep[1]
	return fail


## "" if the paper page under `root` and every button on it is whole on the screen and on the art grid.
func _all_placed(what: String, root: Control, t: int) -> String:
	var sheets := root.find_children("*", "PanelContainer", true, false).filter(func(c): return c.theme_type_variation == "PxPaperSign")
	if sheets.is_empty():
		return "%s has no paper page" % what
	var why := _placed(what, sheets[0], t)
	if why != "":
		return why
	var scroll := root.find_children("*", "ScrollContainer", true, false)
	var clip: Rect2 = scroll[0].get_global_rect() if not scroll.is_empty() else Rect2()
	for b in root.find_children("*", "Button", true, false):
		if not b.is_visible_in_tree() or (clip.size != Vector2.ZERO and scroll[0].is_ancestor_of(b) and not clip.encloses(b.get_global_rect())):
			continue   # scrolled out of sight
		why = _placed("%s's button '%s'" % [what, b.text], b, t)
		if why != "":
			return why
	return ""


func _ledger(m: MorningScreen, t: int) -> String:
	m.show_tally(tally(2))
	await _frames()
	var sheet := m._center.get_child(0) as Control
	var why := _placed("the ledger", sheet, t)
	if why != "":
		return why
	if t == 0 and m._scroll.custom_minimum_size.y < m._both.get_combined_minimum_size().y - 1.0:   # larger text may scroll at 720p
		return "a short night's ledger scrolls at text %d (%s of %s)" % [t, m._scroll.custom_minimum_size.y, m._both.get_combined_minimum_size().y]
	await get_tree().create_timer(0.35 + 0.09 * m._stars.size() + 1.2).timeout
	if m._stars.size() != 10 or m._stars.any(func(s): return s.modulate.a < 1.0 or s.scale != Vector2.ONE):
		return "the ledger's stars were not all stamped in (%d)" % m._stars.size()
	if sheet.find_children("*", "Control", true, false).filter(func(l): return l.get("text") == "38").size() != 1:
		return "the ledger's coins did not count up to 38"
	if m.buttons.size() != 2 or m.buttons[0].text != "Start night 5":
		return "the ledger's buttons are %s" % [m.buttons.map(func(b): return b.text)]
	m.show_tally(tally(14))
	await _frames()
	sheet = m._center.get_child(0) as Control
	why = _placed("a long night's ledger", sheet, t)
	if why != "":
		return why
	if m._scroll.custom_minimum_size.y >= m._both.get_combined_minimum_size().y:
		return "fourteen guests fit the ledger without scrolling at text %d: it should have run past the window" % t
	for b in m.buttons:
		why = _placed("the ledger's button", b, t)
		if why != "":
			return why
	m.close()
	return ""


## Two names in one night: each is shown, and the button under it is in the window.
func _ranks(s: RankScreen, t: int) -> String:
	var out := [0, 0]
	var on_arrived := func(): out[0] += 1
	var on_done := func(): out[1] += 1
	s.arrived.connect(on_arrived)
	s.done.connect(on_done)
	s.show_ups({"ups": [3, 4], "coins": 300, "rank": Rank.progress({"rank": 4, "guestsServed": 20}, 9)})
	if s.up != 3 or s.steps() != 2 or s.coins_before() != 140:
		return "the first new name is %d, %d guests, %d coins before it" % [s.up, s.steps(), s.coins_before()]
	s.press()
	await _frames()
	var why := _placed("the new name's button", s.go, t)
	if why != "":
		return why
	s.press()
	if s.up != 4 or s.go.visible or s.coins_before() != 200:
		return "the second new name did not follow the first (%d)" % s.up
	s.t = s._named + RankScreen.END - 0.05
	await get_tree().create_timer(0.3).timeout   # this one gets to its end by itself
	if not s.go.visible or out != [2, 0]:
		return "the second name did not play out (button %s, arrived and done %s)" % [s.go.visible, out]
	s.press()
	s.arrived.disconnect(on_arrived)
	s.done.disconnect(on_done)
	if s.visible or out[1] != 1:
		return "the new names did not lead on to the ledger"
	return ""


func _talk(c: Conversations, t: int) -> String:
	var said := [false]   # a lambda captures locals by value: an array it can change
	c.start_voice("Grandma Ada", "the old keeper", ["(warm) A long first line to wrap across the page and see that nothing runs off it, however large the words are set.",
		{"ask": [["The first reply, kept short.", []], ["A second reply that is quite a bit longer than the first one, so it wraps.", [{"do": func(): said[0] = true}]]]}])
	await _frames()
	c.advance()   # the line typed out
	c.advance()   # on to the choice
	await _frames()
	var why := _placed("the conversation", c._sub, t)
	if why != "":
		return why
	if c._opts.get_child_count() != 2 or c._opts.get_child(0).theme_type_variation != "PxSubReplyOn" or c._opts.get_child(1).theme_type_variation != "PxSubReply":
		return "the conversation's replies are not two with the first lit at text %d" % t
	c.select(1)
	if c._opts.get_child(1).theme_type_variation != "PxSubReplyOn":
		return "picking the second reply did not light it"
	c.choose(1)
	await _frames()
	c.advance()
	c.advance()
	if not said[0] or c.on:
		return "the second reply did not run its steps and end the conversation (ran %s, on %s)" % [said[0], c.on]
	return ""
