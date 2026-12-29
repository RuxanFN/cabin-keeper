class_name NbContent
extends RefCounted
## What is in the notebook (1.0 nbBookPages, nbJobs, nbGuests, needInfo, nextJob, logRoster, questList, fishPages): lists
## of pages and of lines, read from the game. Nothing here decides a job is done: the game does.

const D := preload("res://data/guests_data.gd")
const QD := preload("res://data/quests_data.gd")
const LOG_PER_PAGE := 4
const QUEST_PER_PAGE := 2
const FISH_PER_PAGE := 2
const PHOTOS_PER_PAGE := 2
const TABS := ["Jobs", "Recipes", "Notes", "Logbook", "Quests", "Fish", "Album", "Collection"]   ## NB_TABS; past the sixth, 2.0's own, on the left half (Notebook._left_tab)

static var guests: Guests            ## set by Notebook
static var _roster := []


static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


static func _all() -> Array:
	return guests.guests if guests != null else []


static func u(id: String) -> bool:
	return GameState.has_up(id)


# ---------------------------------------------------------------- the pages

static func recipe_order() -> Array:
	var n: Dictionary = GameState.n
	var open := Recipes.unlocked_recipes()
	var out := []
	if n.get("veg") != null:
		out.append(n.veg)
	for g in _all():
		if (g.state == "sitting" or g.state == "arriving") and g.pending().has("food") and open.has(g.data.likes):
			if not out.has(g.data.likes):
				out.append(g.data.likes)
	for k in open:
		if not out.has(k):
			out.append(k)
	return out


static func recipe_keys() -> Array:
	var open := Recipes.unlocked_recipes()
	var out := recipe_order()
	for k in Recipes.RECIPES:
		if not open.has(k):
			out.append(k)
	return out


## nbBookPages(): every page, two to a spread, each with the tab it belongs to. `n` is the page number.
static func book_pages() -> Array:
	var P := [{"tab": 0, "kind": "jobs"}, {"tab": 0, "kind": "guests"}]
	var R := [{"tab": 1, "kind": "cooking"}]   # how to cook, once; the recipes only say what goes in
	for k in recipe_keys():
		R.append({"tab": 1, "kind": "recipe", "k": k})
	R.append({"tab": 1, "kind": "cookies"})
	R.append({"tab": 1, "kind": "cocoa"})
	R.append({"tab": 1, "kind": "treats"})
	if R.size() % 2:
		R.append({"tab": 1, "kind": "pantry"})
	P.append_array(R)
	P.append({"tab": 2, "kind": "notes"})
	P.append({"tab": 2, "kind": "controls"})
	P.append_array(log_pages())
	P.append_array(quest_pages())
	P.append_array(fish_pages())
	P.append_array(album_pages())
	P.append_array(NbCollection.pages())
	for i in P.size():
		P[i]["n"] = i + 1
	return P


static func spreads() -> int:
	return book_pages().size() / 2


static func tab_of_spread(i: int) -> int:
	var p := book_pages()
	return p[clampi(i, 0, p.size() / 2 - 1) * 2].tab


static func has_tab(i: int) -> bool:
	return book_pages().any(func(p): return p.tab == i)


# ---------------------------------------------------------------- jobs and guests

static func storm_word() -> String:   ## the weather word the HUD shows (1.0 #stormWord)
	var ev: String = GameState.n.get("event", "")
	if ev == "fog":
		return "Fog"
	if ev == "calm" or ev == "clear":
		return "Clear and still"
	var s := guests.storm() if guests != null else 0.3
	return NightEvents.word(s * 100.0, ["Light snow", "Steady snow", "Heavy snow", "Blowing snow", "Blizzard"])


static func _here() -> Array:
	return _all().filter(func(g): return ["sitting", "fed", "arriving", "asleep"].has(g.state))


static func _can_sleep() -> bool:
	var nf := _tree().get_first_node_in_group("night_flow")
	return nf != null and nf.can_sleep()


## nbJobs(): tonight's jobs, { key, text, kind: next|task|extra, state: todo|done, coins? }. The first is what to do now.
static func jobs() -> Array:
	var n: Dictionary = GameState.n
	var L := []
	var cat := String(GameState.g.get("catName", "Biscuit"))
	var ch: Dictionary = n.get("chores", {})
	var job := func(key: String, text: String, done: bool) -> void:
		L.append({"key": key, "text": text, "kind": "task", "state": "done" if done else "todo"})
	job.call("open", "Open the inn", bool(n.get("open", false)))
	job.call("fire", "Keep the fire going", bool(ch.get("fire", false)))
	job.call("door", "Let a guest in", bool(ch.get("door", false)))
	job.call("soup", "Cook something hot", bool(ch.get("soup", false)))
	job.call("guest", "Feed every guest", bool(ch.get("guest", false)))
	job.call("cocoa", "Drink a cocoa", bool(ch.get("cocoa", false)))
	if ch.get("cookies", false) or _all().any(func(g): return g.needs.has("sweet")):
		job.call("cookies", "Bake cookies", bool(ch.get("cookies", false)))
	var chal = n.get("challenge")
	if chal != null and chal != "" and NightEvents.CHALLENGES.has(chal):
		var C: Dictionary = NightEvents.CHALLENGES[chal]
		L.append({"key": "ch-" + chal, "text": String(C.text).replace("the cat", cat), "coins": int(C.bonus),
			"kind": "extra", "state": "done" if NightEvents.challenge_done(_all()) else "todo"})
	var nx = "Sleep when you are ready" if _can_sleep() else next_job(_here())
	if nx == null:
		nx = "Listen for a knock" if n.get("open", false) else "Turn the door sign to Open"
		if not _here().is_empty():
			nx = "All quiet. Mind the fire"
	L.push_front({"key": "n-next", "text": nx, "kind": "next"})
	return L


## nbGuests(): who is in and what they want: { key, name, who, state, wishes: [{key, text, state}] }.
static func guest_rows() -> Array:
	return _here().map(func(g):
		var id := "%s%d" % [g.data.get("key", "g"), _all().find(g)]
		return {"key": id, "name": g.data.name, "who": _all().find(g),
			"state": "coming in" if g.state == "arriving" else "asleep" if g.state == "asleep" else "bickering" if g.arguing \
				else "eating" if g.state == "fed" and g.eat != null else "",
			"wishes": g.needs.keys().map(func(k): return {"key": "%s:%s:%s" % [id, k, g.data.name], "text": wish(g, k),
				"state": "done" if g.needs[k].done else "failed" if g.needs[k].failed else "todo"})})


## A wish in two or three words. How to grant it is on the guest's own card (need_info) and in the Next line.
static func wish(g, k: String) -> String:
	if k == "food":
		return Recipes.RECIPES[g.data.likes].name + (", no " + g.avoid.word if g.avoid else "")
	return {"cold": "A warm quilt", "cocoa": "Hot cocoa", "company": "Some company", "sweet": "Something sweet", "music": "Some music",
		"cat": "To meet " + String(GameState.g.get("catName", "Biscuit"))}.get(k, k)


## The first thought of a longer text: up to its first full stop, or to a ", so ...".
static func brief(t: String) -> String:
	return t.get_slice(". ", 0).get_slice(", so ", 0).trim_suffix(".") + "."


## needInfo(g, k): the title and "how" of a wish.
static func need_info(g, k: String) -> Dictionary:
	var n: Dictionary = GameState.n
	var dish: String = String(Recipes.RECIPES[g.data.likes].name).to_lower()
	var cat := String(GameState.g.get("catName", "Biscuit"))
	var catn := _tree().get_first_node_in_group("cat")
	var carried: bool = catn != null and catn.carried
	match k:
		"food":
			var how: String
			var pot2: Dictionary = n.get("pot2", {})
			if n.get("bowl", false):
				how = "Give them the bowl you are holding" if n.get("bowlDish") == g.data.likes else \
					"You have %s. They would rather have %s, but it will do" % [String(Recipes.RECIPES[n.bowlDish].name).to_lower(), dish]
			elif n.get("pot") == "ready" or pot2.get("state") == "ready":
				how = "Ladle a bowl from the %s (E), then give it to them" % ("pot" if n.pot == "ready" else "slow pot")
			elif n.get("pot") == "cooking":
				how = "The pot is simmering. Stir it when it bubbles up"
			elif n.get("veg") != null:
				how = "Brush your board into the pot by the fire" if n.get("cutUp") else "Chop what is in your basket on the block by the fire"
			elif Recipes.unlocked_recipes().has(g.data.likes):
				how = "Fill a basket at the pantry with %s, chop it, then brush it into the pot" % " and ".join(Recipes.RECIPE_PARTS[g.data.likes].core.map(func(i): return Recipes.ING[i].word))
			else:
				how = "You don't know that recipe yet. Any hot bowl will do"
			return {"title": "Hungry for " + dish + ((" (no " + g.avoid.word + ")") if g.avoid else ""), "how": how}
		"cold":
			return {"title": "Freezing", "how": "Give them the quilt you are holding" if n.get("blanket", false) else "Take a quilt from the chest by the door"}
		"cocoa":
			var how: String
			if n.get("cup", false):
				how = "Give them your mug of cocoa"
			elif n.get("kettle") == "empty":
				how = "Put the kettle on (on the hearth, left of the fire)"
			elif n.get("kettle") == "heating":
				how = "The kettle is heating (%d%%). Wait for the whistle" % floori(float(n.get("kheat", 0.0)) * 100.0)
			else:
				how = "Pour a mug at the kettle: hold E, let go before the line"
			return {"title": "Wants hot cocoa", "how": how}
		"company":
			return {"title": "Lonely", "how": "Sit in a chair near them, or stand right beside them (%d%%)" % mini(100, floori(float(g.comp_t) / 12.0 * 100.0))}
		"cat":
			return {"title": "Wants to meet " + cat, "how": ("Carry %s over and press E on them" % cat) if carried else ("Pick up %s (look at her, press E) and bring her over" % cat)}
		"sweet":
			var how: String
			if int(n.get("cookies", 0)) > 0:
				how = "Give them a cookie"
			elif Treats.KINDS.get(Treats.held().get("k", ""), {}).get("sweet", false):
				how = "Give them %s" % Treats.KINDS[Treats.held().k].one
			elif n.get("oven") == "ready":
				how = "Take the %s out of the Dutch oven" % Cocoa.LOAVES.get(n.get("ovenType", ""), {"pl": "cookies"}).pl
			elif n.get("oven") == "baking":
				how = "Something is baking (%d%%)" % floori(float(n.get("ovenT", 0.0)) * 100.0)
			elif n.get("dough", false):
				how = "Bake the dough in the Dutch oven on the hearth"
			else:
				how = "Roll out cookie dough at the kitchen counter"
			return {"title": "Sweet tooth", "how": how}
		"music":
			return {"title": "Wants some music", "how": "Play a record on the record player by the bed"}
	return {"title": k, "how": ""}


## nextJob(here): the one thing to do now, or null.
static func next_job(here: Array) -> Variant:
	var n: Dictionary = GameState.n
	var hungry := here.filter(func(g): return g.pending().has("food"))
	var cocoa := here.filter(func(g): return g.pending().has("cocoa") and not g.cocoa)
	var coldl := here.filter(func(g): return g.pending().has("cold"))
	var cold = coldl[0] if coldl.size() else null
	var nm := func(l: Array) -> String: return " & ".join(l.map(func(g): return g.data.name))
	var pot2: Dictionary = n.get("pot2", {})
	if n.get("bowl", false):
		return "Bring the bowl to " + (nm.call(hungry.slice(0, 1)) if hungry.size() else "a hungry guest")
	if n.get("cup", false) and cocoa.size():
		return "Bring the cocoa to " + nm.call(cocoa.slice(0, 1))
	if n.get("blanket", false) and cold != null:
		return "Tuck the quilt round " + cold.data.name
	if hungry.size() and n.get("pot") == "ready":
		return "Ladle a bowl of " + String(Recipes.RECIPES[n.potDish].name).to_lower() + (" before it cools" if float(n.get("readyT", 0.0)) > 60.0 else "")
	if hungry.size() and u("pot2") and pot2.get("state") == "ready":
		return "Ladle from the slow pot"
	if cocoa.size() and n.get("kettle") == "ready":
		return "Pour a mug of cocoa"
	if n.get("veg") != null:
		if not n.get("cutUp"):
			return "Chop the basket on the block by the fire"
		return "Brush the board into " + ("the pot" if n.pot == "empty" else "the slow pot" if u("pot2") and pot2.get("state") == "empty" else "a pot when one is free")
	if cold != null and not n.get("blanket", false):
		return "Take a quilt from the chest for " + cold.data.name
	if hungry.size() and n.get("pot") == "empty":
		var open := Recipes.unlocked_recipes()
		var d = null
		for g in hungry:
			if open.has(g.data.likes) and Pantry.can_make(g.data.likes):
				d = g.data.likes
				break
		if open.any(Pantry.can_make):
			if d != null:
				return "Cook %s (%s)" % [String(Recipes.RECIPES[d].name).to_lower(), " + ".join(Recipes.RECIPE_PARTS[d].core.map(func(i): return Recipes.ING[i].word))]
			return "Cook something hot"
		return "The pantry is bare. Restock in the morning"
	if cocoa.size() and n.get("kettle") == "empty":
		return "Put the kettle on for cocoa"
	if n.get("pot") == "cooking":
		return "%s is simmering · stir when it bubbles" % Recipes.RECIPES[n.potDish].name
	return null


# ---------------------------------------------------------------- the logbook

## logRoster(): every named character on the mountain, in the order you are likely to meet them. Specials, oddballs, arcs
## and companions (port PR 13) join it when their data lands.
static func roster() -> Array:
	if not _roster.is_empty():
		return _roster
	var e := func(d: Dictionary) -> Dictionary:
		return {"key": d.key, "name": d.name, "role": d.get("role", ""), "look": d.get("look", {}), "animal": d.get("animal", ""), "red": d.get("red", false)}
	var all := []
	for d in D.TRAVELERS:
		all.append(e.call(d))
	for d in QD.UNIQUES:
		all.append(e.call(d))
	for k in QD.PARTNERS:
		all.append(e.call(QD.PARTNERS[k]))
	for d in QD.REGULAR_CHARS:
		all.append(e.call(d))
	for k in ["polarbear", "reindeer", "rudolph"]:
		if PorchVisitors.KINDS.has(k):
			var d: Dictionary = PorchVisitors.KINDS[k].duplicate()
			d["key"] = k
			all.append(e.call(d))
	all.append({"key": "mailman", "name": MailCarrier.NAME, "role": "Mail carrier", "look": {"costume": "mailman", "coat": 0x22355E, "pants": 0x3B4A63, "boots": 0x1C1616, "mitt": 0x22355E,
		"scarf": 0xB8322A, "skin": 0xD9A47E, "hair": 0x5A3720, "hairStyle": "short", "mustache": true, "scale": 1.0}, "animal": "", "red": false})
	var seen := {}
	_roster = all.filter(func(r):   # nobody without a model (Guest.has_body): they do not come by yet
		if seen.has(r.key) or (r.animal == "" and not Guest.has_body(r.look)):
			return false
		seen[r.key] = true
		return true)
	return _roster


## How many friends there are to make: those whose guest can come by (Guest.has_body), and any made before.
static func friends_total() -> int:
	return QD.UNIQUES.filter(func(u): return QD.QUESTS.has(u.key) and (Guest.has_body(u.look) or GameState.g.get("friends", {}).has(u.key))).size()


static func log_met(key: String) -> bool:
	return GameState.g.get("logbook", {}).has(key) or GameState.g.get("journal", {}).has(key)


static func log_pages() -> Array:
	var P := []
	var n := roster().size()
	for i in range(0, n, LOG_PER_PAGE):
		P.append({"tab": 3, "kind": "log", "from": i})
	if P.size() % 2:
		P.append({"tab": 3, "kind": "log", "from": n})   # an empty last page, so the book closes on a whole spread
	return P


# ---------------------------------------------------------------- quests and fish

static func quest_list() -> Array:
	var out := []
	var qs: Dictionary = GameState.g.get("quests", {})
	for key in QD.QUESTS:
		var Q = qs.get(key)
		if Q == null or (int(Q.s) == 0 and Q.st == "new"):
			continue
		var who: String = key
		for r in roster():
			if r.key == key:
				who = r.name
		out.append({"key": key, "Q": Q, "L": QD.QUESTS[key], "who": who})
	var rank := func(e) -> int: return 0 if e.Q.st == "ready" else 1 if e.Q.st == "active" else 3 if e.Q.st == "done" else 2
	for i in out.size():
		out[i]["i"] = i
	out.sort_custom(func(a, b): return rank.call(a) < rank.call(b) or (rank.call(a) == rank.call(b) and a.i < b.i))   # JS sort is stable
	return out


static func quest_pages() -> Array:
	var L := quest_list()
	var P := []
	for i in range(0, maxi(1, L.size()), QUEST_PER_PAGE):
		P.append({"tab": 4, "kind": "quests", "from": i})
	if P.size() % 2:
		P.append({"tab": 4, "kind": "quests", "from": L.size() + 99})
	return P


static func fish_pages() -> Array:
	var f: Dictionary = GameState.g.get("fish", {})
	if not (GameState.g.get("hasRod", false) or int(f.get("total", 0)) > 0):
		return []
	var P := []
	for i in range(0, FishData.ORDER.size(), FISH_PER_PAGE):
		P.append({"tab": 5, "kind": "fish", "from": i})
	P.append({"tab": 5, "kind": "fish", "from": 99})   # Halvard's note
	if P.size() % 2:
		P.append({"tab": 5, "kind": "fish", "from": 100})
	return P


## The Album: the pictures of photo mode, the newest first.
static func album_pages() -> Array:
	var P := []
	for i in range(0, maxi(1, GameState.g.get("photos", []).size()), PHOTOS_PER_PAGE):
		P.append({"tab": 6, "kind": "album", "from": i})
	if P.size() % 2:
		P.append({"tab": 6, "kind": "album", "from": 1 << 20})
	return P
