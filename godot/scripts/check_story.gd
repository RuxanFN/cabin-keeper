extends Node
## `--check` for port PR 13: night 4's story traveler arrives with the partner and beat 1.0 gives them, takes a bowl, and
## says thanks and hands over their gift; a special visitor (Mr. Flurry) sits, says hello, and his gift lands on the visitors'
## shelf; Dot's arc moves on a stage and the last stage hangs Ada's globe on the mantel; an oddball's trick runs; a keepsake
## stands on the mantel; two guests chat and a quarrel can be settled; groups are made; Ada's note is the night's letter.
## Called by main.gd after the quests check; run() returns "" or why it failed.


func run(host: Node, _player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	var keep_g: Dictionary = GameState.g
	var keep_n: Dictionary = GameState.n
	GameState.g = GameState.fresh_game()
	GameState.g.night = 4
	GameState.n = GameState.fresh_night()
	Engine.time_scale = 4.0
	var gs := Guests.new(inn, false)
	inn.get_parent().add_child(gs)
	var why := await _run(gs)
	Engine.time_scale = 1.0
	gs.clear_guests()
	gs.queue_free()
	GameState.g = keep_g
	GameState.n = keep_n
	GameState.ui_open = false
	queue_free()
	return why


func _sit(gs: Guests, d: Dictionary, seat: int) -> Guest:
	var g := gs.add_guest(d, seat)
	g.state = "sitting"
	g.visible = true
	return g


func _until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while not cond.call():
		t += get_process_delta_time()
		if t > secs:
			return false
		await get_tree().process_frame
	return true


func _run(gs: Guests) -> String:
	var S: Story = gs.story
	var G_: Dictionary = GameState.g
	# night 4: Wren, the story traveler, is on the list, then thanks and a gift for the bowl
	gs.reset_guests()
	var wren: Guest = null
	for g in gs.guests:
		if g.data.get("isStory", false):
			wren = g
	if wren == null or wren.data.key != "wren":
		return "no story traveler Wren on night 4 (%s)" % [gs.guests.map(func(x): return x.data.key)]
	gs.clear_guests()
	wren = _sit(gs, gs.traveler(1), 0)
	if not wren.receive("soup", {"dish": "soup", "tier": "good", "ings": []}):
		return "the story traveler did not take a bowl"
	if not await _until(func(): return G_.gifts.get("lantern", false), 60.0):
		return "Wren's lantern was never handed over"
	gs.clear_guests()
	# a special visitor: hello, then the gift on the visitors' shelf
	var flurry: Dictionary = {}
	for o in S.SD.SPECIALS:
		if o.key == "snowman":
			flurry = S.special_guest(o)
	var f := _sit(gs, flurry, 0)
	G_.visitMet["snowman"] = 3
	if (flurry.hello as Array).size() != 3 or not f.data.special:
		return "Mr. Flurry's hello is %s" % [flurry.hello]
	gs.talk(f)
	if not await _until(func(): return G_.visitGifts.has("snowman"), 30.0):
		return "Mr. Flurry's gift never reached the shelf"
	S.props.build_shelf()
	var cubbies := 0
	for c in S.props._shelf.get_children():
		if c.has_meta("gift"):
			cubbies += 1
	if cubbies != 1:
		return "%d gifts on the visitors' shelf, wanted 1" % cubbies
	gs.clear_guests()
	# Old Halvard, night 2: first at the door, his pick for the pond, and his ship in a bottle once he has it back
	G_.night = 2
	gs.reset_guests()
	var hal: Guest = gs.guests[0]
	if hal.data.key != "fisherman" or gs.guests.size() > gs.available_seats().size():
		return "night 2 starts with %s" % [gs.guests.map(func(x): return x.data.key)]
	hal.state = "sitting"
	hal.visible = true
	gs.talk(hal)
	if not gs.convo.on:
		return "Old Halvard has nothing to say about the ice"
	for i in 60:
		gs.convo.advance()
	if gs.convo.on or G_.icePick != "lent" or gs._label(hal).contains("pick"):
		return "Old Halvard's talk: still on %s, the pick '%s', label '%s'" % [gs.convo.on, G_.icePick, gs._label(hal)]
	if S.pick_due(3) or not S.pick_due(4):
		return "with his pick out Halvard should come again after two nights, not one"
	# fed first: he still stays up until his pick is back (Christian, 2027-01-01)
	hal.avoid = null
	for k in hal.needs:
		hal.needs[k].done = k != "food"
	hal.receive("soup", {"dish": "soup", "tier": "good", "ings": []})
	hal.eat = {"ph": 0.0, "len": 3.6, "bite": 5, "bites": 5, "pause": 0.0, "look": 0.0, "look_y": 0.0, "full": false, "put": false, "hot": false, "drink": 0.0, "hold": 0.0, "from": null, "arms": hal._arm_pose(), "in": 1.0}   # the last of it
	if not await _until(func(): return hal.course == null and gs.now >= hal.talk_until, 60.0):
		return "Old Halvard never finished his bowl (%s)" % [hal.eat]
	await _until(func(): return hal.state == "asleep", 4.0)
	if hal.state != "fed" or not hal.wait_needs:
		return "fed before he had his pick back, Old Halvard is %s" % hal.state
	G_.ice = 3
	if gs._label(hal) != "E: give Old Halvard the ice pick back":
		return "with the ice open his prompt is '%s'" % gs._label(hal)
	gs.talk(hal)
	for i in 60:
		gs.convo.advance()
	if G_.icePick != "back" or S.pick_due(9) or not await _until(func(): return G_.visitGifts.has("fisherman"), 30.0):
		return "the pick is '%s', his gift given %s" % [G_.icePick, G_.visitGifts.has("fisherman")]
	if not await _until(func(): return hal.state == "asleep", 40.0):
		return "with his pick back Old Halvard never went to sleep (pending %s, speech %s)" % [hal.pending(), hal.speech]
	G_.visitGifts.erase("fisherman")
	gs.clear_guests()
	# Dot's arc: stage 0 due on night 4, moves on a stage once she was in the inn
	G_.night = 4
	if S.arc_due(4) != "dot":
		return "arc due on night 4 is '%s'" % S.arc_due(4)
	var dot := _sit(gs, S.arc_guest("dot"), 0)
	dot.state = "fed"
	S.advance_arcs()
	if int(G_.arcs.dot.stage) != 1:
		return "Dot's arc stage %s after her first visit" % G_.arcs.dot.stage
	gs.clear_guests()
	G_.arcs.dot.stage = 2
	var dot3 := _sit(gs, S.arc_guest("dot"), 0)
	dot3.state = "fed"
	S.advance_arcs()
	if int(G_.arcs.dot.stage) != 3 or not G_.arcs.dot.paid or not G_.keepsakes.any(func(k): return k.kind == "globe"):
		return "Dot's last visit: stage %s, paid %s, keepsakes %s" % [G_.arcs.dot.stage, G_.arcs.dot.get("paid"), G_.keepsakes]
	if S.props._keep.get_child_count() != 3:   # the globe, and Biscuit's mouse with its Usable
		return "the globe is not on the mantel"
	var mice := get_tree().get_nodes_in_group("mantel_mouse")
	if mice.size() != 1 or not mice[0].visible:
		return "Biscuit's mouse is not on the mantel (%d)" % mice.size()
	S.props._toss_mouse()
	if mice[0].visible or S.props._toy().st != "fly":
		return "E on the mantel did not toss the mouse"
	S.props._toy().home()
	if not mice[0].visible:
		return "the mouse did not come back to the mantel"
	gs.clear_guests()
	# an oddball: Old Pell's staff keeps the fire burning slowly
	var pell: Dictionary = {}
	for o in S.SD.ODDBALLS:
		if o.key == "pell":
			pell = S.odd_guest(o)
	var pg := _sit(gs, pell, 0)
	S.odd_fx(pg)
	if not GameState.n.get("fireMagic", false):
		return "Pell's trick did nothing"
	gs.clear_guests()
	# two guests chat; a quarrel is settled by talking to one of them
	var a := _sit(gs, gs.generic_guest(), 0)
	var b := _sit(gs, gs.generic_guest(), 2)
	a.position = Vector3(0, 0, 0)
	b.position = Vector3(2, 0, 0)
	if S.remark_for(a) == "":
		return "a guest had nothing to say"
	S._chat_t = 0.0
	GameState.g.night = 4
	S._chatter(0.1)
	if S.chat == null:
		return "two guests did not start a chat"
	S.chat = null
	S.argue = {"a": a, "b": b, "until": gs.now + 99.0}
	a.arguing = true
	b.arguing = true
	if not S.mediate(a) or a.arguing or S.argue != null or not a.has_meta("mediated"):
		return "the quarrel was not settled"
	gs.clear_guests()
	# groups: a couple, a family or rivals within a hundred tries
	var made := ""
	for i in 200:
		var c1: Dictionary = gs.generic_guest()
		var c2: Dictionary = gs.generic_guest()
		S.make_group([c1, c2])
		if c1.has("group"):
			made = c1.group.kind
			if made == "family" and not c2.get("kid", false):
				return "the family's second guest is no kid"
			break
	if made == "":
		return "no group was ever made"
	# Ada's note
	G_.night = 1
	if S.props.note_index() != 0 or S.props.note_index() == 18:
		return "Ada's note on night 1"
	G_.night = 21
	if S.props.note_index() != S.SD.ADA_NOTES.size() - 1:
		return "Ada's note on the solstice"
	# a solstice: the friends whose gifts you have come back (Wren's lantern)
	G_.gifts = {"lantern": true}
	var list: Array = []
	S.start_list(list, 3)
	if list.size() != 1 or not String(list[0].key).ends_with("-sol"):
		return "the solstice friends are %s" % [list.map(func(x): return x.key)]
	return ""
