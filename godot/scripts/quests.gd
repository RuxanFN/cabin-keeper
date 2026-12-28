class_name Quests
extends RefCounted
## Questlines (1.0 "Questlines": QUESTS, questOf, questPull, questEvent, questTalk, questMark). Three steps for each unique
## resident: a step opens in conversation the next time they visit, counts the real thing you do (on any night unless it says
## `self`), and is handed back to them in person. State lives in `GameState.g.quests[key] = {s, st, prog, night}` with st one
## of new, active, ready, wait, done; a finished line sets `g.friends[key]` (+.5 stars, Guests.rate_guest).
## Game actions call `Quests.event(type, info)`; Guests.talk() calls `Quests.talk(g)` first.

const Q := preload("res://data/quests_data.gd")


## 1.0 questKey(): Saga shares Sven's questline.
static func key_of(d: Dictionary) -> String:
	var k: String = d.get("key", "")
	return "sven" if k == "saga" else k


static func of(key: String):
	if not Q.QUESTS.has(key):
		return null
	var qs: Dictionary = GameState.g.get_or_add("quests", {})
	if not qs.has(key):
		qs[key] = {"s": 0, "st": "new", "prog": 0, "night": 0}
	return qs[key]


## A step waiting to be handed out or handed back: they come round a bit more often.
static func pull(key: String) -> bool:
	var q = GameState.g.get("quests", {}).get(key)
	if not Q.QUESTS.has(key) or q == null:
		return false
	return q.st == "ready" or (q.st == "new" and int(q.s) > 0) or (q.st == "wait" and int(GameState.g.night) > int(q.night))


static func status(key: String):
	var q = of(key)
	if q != null and q.st == "wait" and int(GameState.g.night) > int(q.night):
		q.st = "new"
	return q


static func _dish_open(k) -> bool:
	return k == null or Recipes.unlocked_recipes().has(k)


static func _note(text: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		tree.call_group("hud", "note", text)


static func _name(key: String) -> String:
	for u in Q.UNIQUES:
		if u.key == key:
			return u.name
	return key.capitalize()


## Something happened in the game: count it toward any open step. info: {g, dish, tier, k, kind}.
static func event(type: String, info := {}) -> void:
	var qs: Dictionary = GameState.g.get("quests", {})
	for key in qs:
		var q: Dictionary = qs[key]
		if not Q.QUESTS.has(key) or q.st != "active" or int(q.s) >= Q.QUESTS[key].steps.size():
			continue
		var S: Dictionary = Q.QUESTS[key].steps[q.s]
		if S.ev != type:
			continue
		var g = info.get("g")
		if S.get("self", false) and not (g != null and key_of(g.data) == key):
			continue
		if type == "bowl":
			if S.has("dish") and _dish_open(S.dish) and info.get("dish") != S.dish:
				continue
			if S.get("tier", "") == "perfect" and info.get("tier") != "perfect":
				continue
			if S.get("tier", "") == "good" and info.get("tier", "plain") == "plain":
				continue
			if g != null and g.allergic:
				continue
		q.prog = mini(int(S.n), int(q.get("prog", 0)) + 1)
		if q.prog >= S.n:
			q.st = "ready"
			var here = _here(key)
			_note("QUEST STEP DONE: %s. %s" % [S.t, ("Tell " + here.data.name + ".") if here else ("Tell " + _name(key) + " next time they visit.")])
		else:
			_note("%s: %d of %d." % [S.t, q.prog, S.n])
		GameState.save_game()


static func _here(key: String):
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	for g in tree.get_nodes_in_group("guests"):
		if g is Guest and key_of(g.data) == key and g.state != "none":
			return g
	return null


## The greeting conversation for a unique resident: a new step, a step handed back, a reminder, or small talk.
## False when this guest has no conversation (the caller falls back to the bubble).
static func talk(g: Guest) -> bool:
	var d: Dictionary = g.data
	var key := key_of(d)
	if not d.get("unique", false) or not Q.QUESTS.has(key) or d.get("odd", false) or d.get("special", false):
		return false
	var q: Dictionary = status(key)
	var steps: Array = Q.QUESTS[key].steps
	var S = steps[q.s] if int(q.s) < steps.size() else null
	var first := not g.talked
	if not first and not (q.st == "ready" or (q.st == "new" and S != null)):
		return false
	g.talked = true
	var tail: Array = []
	if first:
		var hello: Array = d.get("hello", [])
		if not hello.is_empty():
			tail.append(hello[-1])   # what they'd like to eat
		tail.append_array(g.mgr.need_lines(g).slice(0, 1))
	var script: Array
	var done := Callable()
	if S != null and q.st == "ready":
		script = S.done.duplicate(true)
		done = func():
			GameState.g.coins = int(GameState.g.coins) + int(S.pay)
			if S.pay > 0:
				Sfx.play("ledger_pay", null, 0.85)
			g.face.emote("happy", 4.0)
			q.s = int(q.s) + 1
			q.prog = 0
			q.night = GameState.g.night
			if q.s >= steps.size():
				q.st = "done"
				Sfx.later(0.58, "friend_bell")
				GameState.g.get_or_add("friends", {})[key] = GameState.g.night
				_note("QUESTLINE COMPLETE: %s. %s counts you as a friend now." % [Q.QUESTS[key].name, d.name])
			else:
				q.st = "wait"
				_note("%s handed in (+%d coins). %s will have more to ask next visit." % [S.t, S.pay, d.name])
			GameState.save_game()
	elif S != null and q.st == "new":
		script = S.intro.duplicate(true)
		done = func():
			q.st = "active"
			q.prog = 0
			_note("NEW QUEST from %s: %s" % [d.name, S.goal])
			GameState.save_game()
	elif S != null and q.st == "active":
		script = ["(curious) " + ["How is it going?", "Any luck with what I asked?", "No rush. Well. Some rush."].pick_random(),
			{"you": S.goal + ((" (%d of %d)" % [q.get("prog", 0), S.n]) if S.n > 1 else "")},
			"(happy) " + ["Good. I knew I could count on you.", "I'll be right here.", "Wonderful."].pick_random()]
	else:
		var pool: Array = Q.SMALL_TALK.get(key, [[(d.get("idle", ["Good evening."]) as Array).pick_random()]])
		script = (pool[int(GameState.g.get("met", {}).get(d.key, 0)) % pool.size()] as Array).duplicate(true)
	return g.mgr.convo.start(g, script + tail, done)


## "!" (a step to hand out) or "?" (one to hand back) over their head, or "".
static func mark(g: Guest) -> String:
	var d: Dictionary = g.data
	var key := key_of(d)
	if not d.get("unique", false) or not Q.QUESTS.has(key) or d.get("odd", false) or d.get("special", false):
		return ""
	if not (g.state == "sitting" or g.state == "fed"):
		return ""
	var q = GameState.g.get("quests", {}).get(key)
	var st: String = "new" if q == null else ("new" if q.st == "wait" and int(GameState.g.night) > int(q.night) else q.st)
	if st == "ready":
		return "?"
	return "!" if st == "new" and (0 if q == null else int(q.s)) < Q.QUESTS[key].steps.size() else ""
