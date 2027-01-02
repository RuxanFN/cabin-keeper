extends Node
## `--check` for port PR 12: Bram, a unique resident, sits down with a "!" over his head; talking opens his first quest step in
## a subtitle conversation (a reply is picked); four bowls make it ready ("?"); handing it in pays 12 coins and waits for the
## next night; then a `self` step only counts his own bowl, Saga shares Sven's line, and a finished line makes a friend.
## Called by main.gd after the guests check; run() returns "" or why it failed.


func run(host: Node, _player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	var keep_g: Dictionary = GameState.g
	var keep_n: Dictionary = GameState.n
	GameState.g = GameState.fresh_game()
	GameState.g.night = 5
	GameState.n = GameState.fresh_night()
	var gs := Guests.new(inn, false)
	inn.get_parent().add_child(gs)
	var why := await _run(gs)
	gs.clear_guests()
	gs.queue_free()
	GameState.g = keep_g
	GameState.n = keep_n
	GameState.ui_open = false
	queue_free()
	return why


func _resident(gs: Guests, key: String) -> Guest:
	for u in gs.QD.UNIQUES:
		if u.key == key:
			var g := gs.add_guest(gs.unique_guest(u), 0)
			g.state = "sitting"
			g.visible = true
			return g
	return null


## Click through a conversation, always taking the first reply. False if it never ends.
func _talk_through(gs: Guests) -> bool:
	for i in 200:
		if not gs.convo.on:
			return true
		if gs.convo.opts != null:
			gs.convo.choose(0)
		else:
			gs.convo.advance()
		await get_tree().process_frame
	return false


func _run(gs: Guests) -> String:
	var p := Conversations.parse("(excited) Hello there.")
	if p.mood != "excited" or p.text != "Hello there.":
		return "parse gave %s" % p
	var g := _resident(gs, "bram")
	if g == null or not g.data.unique or (g.data.hello as Array).is_empty():
		return "no unique Bram"
	for i in 2:   # the marks are drawn after the first one
		await get_tree().process_frame
	if Quests.mark(g) != "!" or gs._marks.get(g) == null or not gs._marks[g].visible:
		return "no '!' over Bram (mark '%s')" % Quests.mark(g)
	gs.talk(g)
	if not gs.convo.on or not GameState.ui_open or not GameState.n.get("convoOn", false):
		return "talking to Bram did not open a conversation"
	await get_tree().process_frame
	if gs._marks[g].visible:
		return "the '!' stayed up during the conversation"
	var asked := false
	for i in 200:
		if not gs.convo.on:
			break
		if gs.convo.opts != null:
			asked = true
			gs.convo.choose(1)
		else:
			gs.convo.advance()
		await get_tree().process_frame
	if gs.convo.on or not asked or GameState.ui_open:
		return "the conversation did not end through a reply (on %s, asked %s)" % [gs.convo.on, asked]
	var q: Dictionary = GameState.g.quests.bram
	if q.st != "active" or q.s != 0:
		return "after the intro the quest is %s" % q
	for i in 3:
		Quests.event("bowl", {"dish": "soup", "tier": "plain"})
	Quests.event("chop")
	if q.prog != 3 or q.st != "active":
		return "three bowls and a chop gave %s" % q
	Quests.event("bowl", {"dish": "soup", "tier": "plain"})
	if q.st != "ready" or Quests.mark(g) != "?":
		return "four bowls: %s, mark '%s'" % [q, Quests.mark(g)]
	var coins: int = GameState.g.coins
	gs.talk(g)
	if not await _talk_through(gs):
		return "the hand-in conversation never ended"
	if GameState.g.coins != coins + 12 or q.st != "wait" or q.s != 1 or Quests.mark(g) != "":
		return "hand-in: coins %d -> %d, quest %s" % [coins, GameState.g.coins, q]
	GameState.g.night = 6
	if not Quests.pull("bram") or Quests.mark(g) != "!":
		return "next night Bram has no step to hand out (%s)" % q
	# a `self` step: only Bram's own bowl of stew counts
	q.s = 2
	q.st = "active"
	q.prog = 0
	var other := _resident(gs, "ilse")
	Quests.event("bowl", {"g": other, "dish": "stew", "tier": "good"})
	if q.prog != 0:
		return "someone else's stew counted for Bram"
	Quests.event("bowl", {"g": g, "dish": "stew", "tier": "good"})
	if q.st != "ready":
		return "Bram's own stew did not finish his step (%s)" % q
	gs.talk(g)
	if not await _talk_through(gs):
		return "the last hand-in never ended"
	if q.st != "done" or not GameState.g.friends.has("bram"):
		return "after the last step: %s, friends %s" % [q, GameState.g.friends]
	if Quests.key_of({"key": "saga"}) != "sven":
		return "Saga does not share Sven's line"
	# small talk once the line is done, and met counts on the record
	g.talked = true
	if Quests.talk(g):
		return "a finished, already-greeted resident started another conversation"
	gs._record([])
	if int(GameState.g.met.get("bram", 0)) != 1 or int(GameState.g.metNight.get("bram", 0)) != 6:
		return "met/metNight not recorded: %s %s" % [GameState.g.met, GameState.g.metNight]
	print("quests check ok")
	return ""
