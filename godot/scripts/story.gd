class_name Story
extends Node
## Story beats and the special guests (port PR 13; 1.0 "Travelers + story", SPECIALS, ODDBALLS, ARCS, KEEPSAKES, makeGroup,
## remarkFor, updateChatter, recordGuests). A child of Guests (`mgr.story`), which calls into it from reset_guests (who
## comes tonight), talk (the first hello), Guest.receive (a story traveler's thanks and gift, an oddball's trick) and
## _record (the morning: gifts, arcs, keepsakes). The world pieces (visitors' shelf, mantel, Ada's note) are StoryProps.
## Shortcuts: no sounds (SFX.gift, the audio PR), Ada's letters show as notes, not in a letter box.

const SD := preload("res://data/story_data.gd")
const D := preload("res://data/guests_data.gd")
const FINAL_NIGHT := 21

var mgr: Guests
var props: StoryProps
var chat = null            ## the guests' own conversation: {a, b, argue, i, t, lines}
var argue = null           ## a quarrel that can be settled: {a, b, until}
var _chat_t := -1.0
var _remark_t := {}        ## guest -> seconds to the next remark


func _init(m: Guests = null) -> void:
	mgr = m
	name = "Story"


## Hob's first visit and the Yeti's first bowl: their gifts go on the shelf (called by group "story" from the visitors).
func visitor_gift(key: String) -> void:
	if key == "mailman":
		props.build_shelf()
		return
	for o in SD.SPECIALS:
		if o.key == key and not _g().visitGifts.has(key):
			get_tree().create_timer(1.4).timeout.connect(func(): give_special_gift(o, true))


func _ready() -> void:
	add_to_group("story")
	props = StoryProps.new(mgr)
	add_child(props)


func _g() -> Dictionary:
	return GameState.g


func _n() -> Dictionary:
	return GameState.n


func _pick(a: Array) -> String:
	return a[randi() % a.size()]


func night() -> int:
	return int(_g().night)


func event() -> String:
	return String(_n().get("event", ""))


func reunion() -> bool:
	return night() == FINAL_NIGHT or event() == "reunion"


func chatty() -> float:
	var n := night()
	return 1.0 if n < 5 else (0.6 if n < 10 else 0.4)


func news(tag: String, text: String) -> void:
	var a: Array = _n().get("news", [])
	a.append([tag, text])
	_n()["news"] = a


## 1.0 speak(): a guest says each line in turn over their head (clamp(1.6 + len * .052, 2.6, 7.5) seconds), then `done` runs.
## A guest who has gone just does not say it, but `done` still runs so a gift always lands.
func say_to(g, lines: Array, done := Callable(), i := 0) -> void:
	lines = lines.filter(func(l): return l != null and l != "")
	if g == null or not is_instance_valid(g) or not mgr.guests.has(g) or g.state == "none" or i >= lines.size():
		if done.is_valid():
			done.call()
		return
	var t: String = lines[i]
	var dur := clampf(1.6 + t.length() * 0.052, 2.6, 7.5)
	g.say(t, dur)
	get_tree().create_timer(dur + 0.3).timeout.connect(func(): say_to(g, lines, done, i + 1))


# ---------------------------------------------------------------- who comes tonight

func companion(key: String) -> Dictionary:
	var d: Dictionary = SD.COMPANIONS[key].duplicate(true)
	d.vo = d.get("vo", "gm1")
	return d


## The first thing reset_guests does with the list: the story traveler's partner, and on the solstice or a reunion the friends
## whose gifts you have (1.0 resetGuests, the `n === FINAL_NIGHT || N.event === 'reunion'` block).
func start_list(list: Array, seats: int) -> void:
	if not list.is_empty() and list[0].has("partner") and SD.COMPANIONS.has(list[0].partner):
		list.append(companion(list[0].partner))
	if not reunion():
		return
	var fr: Array = []
	for i in D.TRAVELERS.size():
		if _g().gifts.get(D.TRAVELERS[i].gift.id, false):
			fr.append(i)
	fr.shuffle()
	var fish: Dictionary = _g().get("fish", {})
	for i in fr.slice(0, seats):
		var t: Dictionary = mgr.traveler(i)
		t.isStory = false
		t.key = t.key + "-sol"
		var hi: String
		if night() == FINAL_NIGHT:
			hi = _pick(["Happy solstice! I would not miss this for anything.", "We heard there was a festival at the top of the pass. We heard right!", "I brought nothing, but I brought my appetite."])
		else:
			hi = _pick(["I was passing. That is a lie. I walked four hours to get here.", "Same chair as last time? I have been dreaming about that chair.", "You kept the porch light on. I knew you would."])
		var extra: String = D.LIKE_LINES[t.likes]
		if D.TRAVELERS[i].key == "hollis" and int(fish.get("total", 0)) > 0:
			extra = "I hear you've been out on Ada's pond. " + ("A golden trout? You liar. Show me." if fish.get("golden", 0) else "Caught anything golden yet?")
		t.hello = [hi, extra]
		list.append(t)


func arc_state() -> Dictionary:
	var G_ := _g()
	if not G_.get("arcs") is Dictionary:
		G_["arcs"] = {}
	for k in SD.ARCS:
		if not G_.arcs.has(k):
			G_.arcs[k] = {"stage": 0, "next": SD.ARCS[k].from}
	return G_.arcs


## At most one arc a night, never on the festival or a reunion.
func arc_due(n: int) -> String:
	if reunion():
		return ""
	var A := arc_state()
	for k in SD.ARCS:
		if int(A[k].stage) < 3 and n >= int(A[k].next):
			return k
	return ""


func arc_guest(key: String) -> Dictionary:
	var a: Dictionary = SD.ARCS[key]
	var st := int(arc_state()[key].stage)
	var d: Dictionary = a.data.duplicate(true)
	d.isStory = false
	d.unique = true
	d.arc = key
	d.arcStage = st
	d.visits = st
	d.hello = (a.hello[st] as Array).duplicate()
	d.idle = a.idle
	return d


func odd_guest(o: Dictionary) -> Dictionary:
	var d: Dictionary = o.duplicate(true)
	d.isStory = false
	d.unique = true
	d.visits = 0
	d.look.coat = d.look.get("coat", 0x3F5E4A)
	return d


func special_guest(o: Dictionary) -> Dictionary:
	var visits := 1 if _g().visitMet.has(o.key) else 0
	var d: Dictionary = o.duplicate(true)
	d.isStory = false
	d.unique = true
	d.special = true
	d.visits = visits
	d.vo = "gm1"
	d.look.coat = d.look.get("coat", 0x3F5E4A)
	d.hello = (o.hello[visits] as Array).duplicate()
	d.hello.append(D.LIKE_LINES[o.likes])
	return d


## Dot or Inge for the next part of their story, a stray oddball, a special visitor (new fairly often, an old friend now and
## then): the middle of resetGuests, once the residents are in.
func extras(list: Array, want: int) -> void:
	var G_ := _g()
	var n := night()
	if n != 3 and pick_due(n) and not reunion() and not list.any(func(d): return d.key == "fisherman"):   # the only guest, or behind a story traveler: early on there is one chair
		for o in SD.SPECIALS:
			if o.key == "fisherman":
				list.append(special_guest(o))
				G_.visitMet[o.key] = n
	var a := arc_due(n)
	if a != "" and list.size() < want:
		list.append(arc_guest(a))
	if n >= 4 and not reunion() and list.size() < want and randf() < 0.12:
		var pool: Array = SD.ODDBALLS.filter(func(o): return not G_.oddMet.has(o.key) and n >= int(o.from) and (not o.has("until") or n <= int(o.until)))
		if not pool.is_empty():
			var o: Dictionary = pool.pick_random()
			G_.oddMet[o.key] = n
			list.append(odd_guest(o))
	if n >= 2 and not reunion() and list.size() < want:
		var fresh: Array = SD.SPECIALS.filter(func(o): return not o.get("outdoor", false) and not G_.visitMet.has(o.key) and n >= int(o.from))
		var back: Array = SD.SPECIALS.filter(func(o): return not o.get("outdoor", false) and G_.visitMet.has(o.key) and n - int(G_.visitMet[o.key]) >= 6)
		var o = null
		if not fresh.is_empty() and randf() < 0.45:
			o = fresh.pick_random()
		elif not back.is_empty() and randf() < 0.12:
			o = back.pick_random()
		if o != null:
			list.append(special_guest(o))
			G_.visitMet[o.key] = n


# ---------------------------------------------------------------- Old Halvard's ice pick (Christian, 2026-12-28; the ice itself is pond_ice.gd)

## He comes on night 2 with it (or the first night after), and again every other night while you still have it.
func pick_due(n: int) -> bool:
	var G_ := _g()
	match G_.get("icePick", ""):
		"":
			return n >= 2 and not PondIce.open()
		"lent":
			return n - int(G_.visitMet.get("fisherman", -9)) >= 2
	return false


## The ice is open and he is here and awake: he can have his pick back.
func wants_pick(g: Guest) -> bool:
	return g.data.key == "fisherman" and PondIce.lent() and PondIce.open()


## What he has to say about the ice, in place of the usual talk. False when there is nothing.
func halvard(g: Guest) -> bool:
	if g.data.key != "fisherman":
		return false
	var G_ := _g()
	var taught := not GameState.has_up("fishstew")
	if G_.get("icePick", "") == "" and not PondIce.open():
		g.talked = true
		var hi: Array = (g.data.hello as Array).slice(0, 1) if G_.visitGifts.has("fisherman") else (g.data.hello as Array).slice(0, 2)
		mgr.convo.start(g, hi + [
			"There's trout under that ice, you know. Fat ones. Ada and I pulled out forty in one winter.",
			{"ask": [
				["How do I get to them?", ["(happy) Ha. That's what she asked."]],
				["Under all that ice?", ["(happy) It's only water that's stopped trying."]]]},
			"Here. My ice pick. Off the end of the dock, three good hits, always in the same spot.",
			{"do": _lend},
			"Then Ada's rod, and patience. Bring me the pick back when you're through. It's older than you are.",
			"And I'll have the first one in a stew. Fish, a potato, an onion if you've got it. Here, Ada wrote it down for me.",
			{"do": _teach},
			{"you": "I'll look after it."}])
		return true
	if taught:   # a game from before he brought the recipe
		_teach()
	if wants_pick(g):
		g.talked = true
		var fish: bool = int((G_.get("fish", {}) as Dictionary).get("total", 0)) > 0
		mgr.convo.start(g, [
			{"you": "Here's your ice pick back."},
			{"do": _give_back},
			"(happy) Not a chip on it. Good.",
			"And a fish already! I saw the splash from the window. You've got the hands for it." if fish else "Water's open, then. Now sit still and wait. The trick is patience. And a thick hat.",
			"She'll skin over at night, but she won't close on you again. Not this winter."],
			func(): greeted(g))   # and his ship in a bottle, if you do not have it
		return true
	if PondIce.lent() and g.talked and not g.pending().any(func(k): return k != "food"):
		g.say("Off the end of the dock. Three good hits, same spot. And bring my pick home.")
		return true
	return false


func _lend() -> void:
	_g()["icePick"] = "lent"   # hands.gd: it is in your hand
	Sfx.play("pick_metal")
	toast("Old Halvard lends you his ice pick. The pond is behind the cabin.")
	GameState.save_game()


## He is hungry for fish stew every time he comes (Christian, 2026-12-28), so he sees to it that you can cook it.
func _teach() -> void:
	if GameState.has_up("fishstew"):
		return
	_g().up["fishstew"] = 1
	toast("New recipe: fisherman's stew. Old Halvard is hungry for it.")
	GameState.save_game()


func _give_back() -> void:
	_g()["icePick"] = "back"
	Sfx.play("pick_metal")
	GameState.save_game()


## 1.0 makeGroup(): about a third of nights from night 3 two of the made-up travelers come together as a couple, a parent and
## kid, or old rivals (they bicker, and sit apart).
func make_group(chosen: Array) -> void:
	var n := night()
	if n < 3 or reunion() or randf() >= 0.35:
		return
	var gen: Array = chosen.filter(func(d): return not d.get("isStory", false) and not d.get("unique", false) and not d.get("regular", false) and not d.has("partner") and not d.get("kid", false))
	if gen.size() < 2:
		return
	var a: Dictionary = gen[0]
	var b: Dictionary = gen[1]
	var r := randf()
	var kind := "couple" if r < 0.45 else ("family" if r < 0.75 else "rivals")
	var line := func(k: String, other: Dictionary) -> String: return _pick(SD.GROUP_LINES[k]).replace("{b}", other.name)
	a.group = {"kind": kind, "a": a.key, "b": b.key}
	b.group = a.group
	match kind:
		"couple":
			a.partner = b.key
			b.partner = a.key
			a.hello = [line.call("couple", b)]
		"family":
			a.partner = b.key
			b.partner = a.key
			a.hello = [line.call("parent", b)]
			b.kid = true
			b.catLover = true
			b.role = a.name + "'s kid"
			b.voice = 400.0 + randf() * 60.0
			b.carry = "bear" if randf() < 0.5 else null
			b.hello = [line.call("kid", a)]
			var lk: Dictionary = b.look
			lk.scale = 0.68
			lk.h = 1.0
			lk.w = 0.95
			lk.beard = false
			lk.mustache = false
			lk.glasses = false
			lk.backpack = false
			lk.coatStyle = null
			lk.hairStyle = "pony" if randf() < 0.5 else "curly"
		"rivals":
			a.rival = b.key
			b.rival = a.key
			a.bickers = true
			b.bickers = true
			a.pref = "warm"
			b.pref = "view"
			a.hello = [line.call("rival", b)]
			b.hello = [line.call("rival", a)]


func group_mate(g: Guest) -> Guest:
	var gr = g.data.get("group")
	if gr == null:
		return null
	for x in mgr.guests:
		if x != g and (x.data.key == gr.a or x.data.key == gr.b):
			return x
	return null


## The end of resetGuests: rivals at opposite ends (armchair and bench, the third guest on the cot), a pair arrives together.
func seat_groups() -> void:
	var gs: Array = mgr.guests
	var r = null
	for g in gs:
		if g.data.get("group") and g.data.group.kind == "rivals":
			r = g
			break
	var m: Guest = group_mate(r) if r else null
	var third = null
	if m:
		for x in gs:
			if x != r and x != m:
				third = x
				break
	if r and m and third and mgr.available_seats().size() == 3 and third.seat != 1:
		var mid: Guest = r if r.seat == 1 else m
		var s0: int = third.seat
		third.seat = 1
		mid.seat = s0
	for g in gs:
		var mm := group_mate(g)
		if mm and g.data.group.kind != "rivals":
			g.knock_at = minf(g.knock_at, mm.knock_at)
			mm.knock_at = g.knock_at


## Someone who never came in is still new next time.
func forget_unmet(d: Dictionary) -> void:
	if d.get("special", false) and not _g().visitGifts.has(d.key):
		_g().visitMet.erase(d.key)


# ---------------------------------------------------------------- talking and eating

## 1.0 talkToGuest's argue action: settle a quarrel.
func mediate(g: Guest) -> bool:
	if argue == null or not (g == argue.a or g == argue.b):
		return false
	var a: Guest = argue.a
	var b: Guest = argue.b
	a.arguing = false
	b.arguing = false
	a.set_meta("mediated", true)
	b.set_meta("mediated", true)
	argue = null
	say_to(g, [_pick(["You're right. I'm being silly. It's the snow, it makes everyone prickly.", "Sorry. I am tired and cold and I took it out on them.", "Fine. Fine! We will share the light."])])
	return true


## The first hello (1.0 talkToGuest): a story traveler's first visit and an arc get the first two lines; later on, the
## shorter greeting. Then the arc's last gift and a special's first gift follow.
func hello_lines(g: Guest, wish: Array) -> Array:
	var d: Dictionary = g.data
	var met_before: bool = _g().journal.has(d.key) and int(_g().journal[d.key].visits) > 0
	var hello: Array
	if (d.get("isStory", false) and not met_before) or d.has("arc"):
		hello = (d.hello as Array).slice(0, 2)
	elif chatty() < 0.5 and not wish.is_empty():
		hello = []
	else:
		hello = (d.hello as Array).slice(0, 1)
	return hello + wish


func greeted(g: Guest) -> void:
	var d: Dictionary = g.data
	if d.has("arc") and int(d.arcStage) == 2:
		get_tree().create_timer(2.2).timeout.connect(func(): if mgr.guests.has(g): arc_payoff(d.arc, false))
	if d.get("special", false) and not _g().visitGifts.has(d.key) and not (d.key == "fisherman" and _g().get("icePick", "") == "lent"):   # his is for the pick's return
		get_tree().create_timer(2.4).timeout.connect(func(): if mgr.guests.has(g) and not _g().visitGifts.has(d.key): give_special_gift(d, true))


## What happens when a guest takes their bowl, past the thanks the guest itself says: a story traveler's thanks and gift,
## and an oddball's trick. Returns true when the story said its own thanks (the guest does not repeat one).
func fed(g: Guest) -> bool:
	var d: Dictionary = g.data
	if d.has("odd"):
		get_tree().create_timer(2.6).timeout.connect(func(): if mgr.guests.has(g) and g.state != "none": odd_fx(g))
	if not d.get("isStory", false):
		return false
	var lines: Array = []
	if g.liked:
		lines.append(String(D.DISHES[g.dish_key].name) + "! How did you know?")
	lines.append_array(d.story)
	get_tree().create_timer(0.7).timeout.connect(func():
		say_to(g, lines, func():
			_g().gifts[d.gift.id] = true
			var inn := get_tree().current_scene.get_node_or_null("Inn")
			if inn and inn.get("dress"):
				inn.dress.refresh()   # show the traveler’s gift (1.0 applyUpgrades)
			toast(d.gift.name + ": " + d.gift.effect)
			if is_instance_valid(g):
				g.eat_total = 18.0 + randf() * 8.0
			if d.key == "pip":
				_g().catName = "Marmalade"
			GameState.save_game()))
	return true


func toast(text: String) -> void:
	mgr.toast(text)


func coins(n: int) -> void:
	_g().coins += n
	_g().earned += n


## 1.0 ODD_FX: each oddball's trick, a couple of seconds after their bowl.
func odd_fx(g: Guest) -> void:
	var nm: String = g.data.name
	var N_ := _n()
	match g.data.odd:
		"nick":
			coins(20)
			toast(nm + " slips a little wrapped box under the tree when he thinks you are not looking. +20")
		"bergstrom":
			var ps := get_tree().get_first_node_in_group("snow")
			if ps:
				for c in ps.cells:
					ps.set_cell_level(c, 0.0)
			toast(nm + ' steps out "for some air". The porch and path come back clear, with very large footprints.')
		"rowan":
			N_.wood = Chopping.wood_cap()
			toast(nm + " insists on splitting your firewood, with great ceremony. The pile is full.")
			if _g().sword == null:
				get_tree().create_timer(4.0).timeout.connect(func():
					_g().sword = {"night": night()}
					props.hang_sword()
					say_to(g, ["For your kindness, innkeeper: my sword. It has never once hit a dragon.", "Hang it over your hearth. Let it guard the soup."])
					toast("Sir Rowan's sword now hangs above the fireplace.")
					GameState.save_game())
		"pell":
			N_.fireMagic = true
			toast(nm + " taps the hearth with his staff. The fire will burn slow and steady all night.")
		"lady":
			N_.snowStop = true
			toast("The snow outside goes quiet. It does not fall again tonight.")
		"rudi":
			_g().trust = minf(1.0, float(_g().get("trust", 0.2)) + 0.1)
			var cat := get_tree().get_first_node_in_group("cat")
			if cat:
				cat.follow()
			toast("%s follows %s around all evening, enchanted by the antlers." % [_g().get("catName", "Biscuit"), nm])


# ---------------------------------------------------------------- gifts, arcs, keepsakes

## 1.0 giveSpecialGift(): the visitor's first gift goes on the visitors' shelf for good.
func give_special_gift(d: Dictionary, live: bool) -> void:
	var G_ := _g()
	if G_.visitGifts.has(d.key):
		return
	G_.visitGifts[d.key] = night()
	props.build_shelf()
	if live:
		var g := _guest_of(d)
		if g:
			say_to(g, d.gift.line)
		toast(d.gift.toast)
	else:
		news("Gift", d.name + " left a gift on the visitors' shelf before going.")
	GameState.save_game()


func _guest_of(d: Dictionary) -> Guest:
	for g in mgr.guests:
		if g.data == d:
			return g
	return null


func add_keepsake(kind: String, from: String) -> Dictionary:
	var ks: Array = _g().keepsakes
	if ks.size() >= 9:
		ks.pop_front()
	var k := {"kind": kind, "from": from, "night": night()}
	ks.append(k)
	props.build_keepsakes()
	return k


## The arc's last visit: Dot's parcel from Ada (a snow globe), Inge's painting.
func arc_payoff(key: String, morning: bool) -> void:
	var A: Dictionary = arc_state()[key]
	if A.get("paid", false):
		return
	A.paid = true
	if key == "dot":
		if not morning:
			_n().parcel = true
			props.place_parcel()
			toast("Dot hands you a parcel in brown paper and string. It is from Ada. You set it on the table to open in the morning.")
		add_keepsake("globe", "Ada")
		news("Parcel", "You open Ada's parcel: a snow globe of this very cabin, and a note. “Shake it when the nights get long. — A.” It's on the mantel now.")
	if key == "inge":
		_g().painting = {"night": night(), "from": "Inge"}
		props.hang_painting()
		if not morning:
			toast("Inge hangs the painting on the wall. It is your cabin, windows lit, on a snowy night.")
		news("Painting", "Inge's painting of the cabin hangs on the wall now.")
	GameState.save_game()


func advance_arcs() -> void:
	for g in mgr.guests:
		var d: Dictionary = g.data
		if not d.has("arc") or g.state == "none":
			continue
		var A: Dictionary = arc_state()[d.arc]
		A.stage = maxi(int(A.stage), int(d.arcStage) + 1)
		A.next = night() + 2 + (1 if randf() < 0.5 else 0)
		if int(d.arcStage) == 2:
			arc_payoff(d.arc, true)


## 1.0 recordGuests(), the story half, called by Guests._record before the guests are written up.
func record_start() -> void:
	_n().newKeepsake = null
	advance_arcs()


## Per guest: the special's gift if nobody was around to hand it over, Marit's photograph of Ada, the logbook.
func record_guest(g: Guest, journal_visits: int) -> void:
	var d: Dictionary = g.data
	logbook_meet(d.key, d.name, false)
	if d.get("special", false) and not _g().visitGifts.has(d.key) and not (d.key == "fisherman" and _g().get("icePick", "") != "back"):
		give_special_gift(d, false)
	if d.key == "marit" and int(_g().met.get("marit", 0)) == 1 and g.stars >= 3.0:
		if not _g().keepsakes.any(func(k): return k.kind == "adaphoto"):
			_n().newKeepsake = add_keepsake("adaphoto", "Marit")


## 1.0 logbookMeet(): the notebook's logbook entry fills in the first time you meet someone.
func logbook_meet(key: String, nm: String, announce: bool) -> void:
	var lb: Dictionary = _g().logbook
	if lb.has(key):
		return
	lb[key] = night()
	if announce:
		toast("New in the logbook: %s." % nm)


## After the night's guests: the best-rated made-up traveler may leave a keepsake on the mantel.
func record_end() -> void:
	var best = null
	for g in mgr.guests:
		if not g.data.get("isStory", false) and g.stars >= 4.0 and (best == null or g.stars > best.stars):
			best = g
	if best and _g().keepsakes.size() < 9 and randf() < 0.55:
		var kinds: Array = SD.KEEPSAKES.keys().filter(func(k): return k != "mouse" and not _g().keepsakes.any(func(x): return x.kind == k))
		if not kinds.is_empty():
			_n().newKeepsake = add_keepsake(kinds.pick_random(), best.data.name)
	var nk = _n().get("newKeepsake")
	if nk != null:
		news("Gift", "%s left %s on the mantel." % [nk.from, SD.KEEPSAKES[nk.kind]])


# ---------------------------------------------------------------- remarks, chats and arguments between guests

func _awake(g: Guest) -> bool:
	return g.state == "sitting" or g.state == "fed"


func _speaking(g: Guest) -> bool:
	return g.speech != null and mgr.now < float(g.speech.until)


func _near(g: Guest, o: Node3D, r: float) -> bool:
	return o != null and Vector2(g.global_position.x, g.global_position.z).distance_to(Vector2(o.global_position.x, o.global_position.z)) < r


## 1.0 remarkFor(): something a guest might say aloud, from what is going on around them (urgent first), never the same twice.
func remark_for(g: Guest) -> String:
	var d: Dictionary = g.data
	var N_ := _n()
	var R_: Dictionary = SD.REMARKS
	var urgent: Array = []
	var calm: Array = []
	if N_.get("doorOpen", false):
		urgent.append_array(R_.door)
	if mgr.cabin() < 40.0:
		urgent.append_array(R_.cold)
	if not (N_.get("drafts", []) as Array).is_empty():
		urgent.append_array(R_.draft)
	if float(N_.fire) < 20.0:
		urgent.append_array(R_.fireLow)
	if urgent.is_empty():
		if mgr.cabin() > 70.0:
			calm.append_array(R_.cozy)
		var st := mgr.storm()
		if event() == "fog":
			calm.append_array(R_.fog)
		elif st > 0.7:
			calm.append_array(R_.storm)
		elif st < 0.45:
			calm.append_array(R_.calm)
		var cat := get_tree().get_first_node_in_group("cat") as Node3D
		if _near(g, cat, 1.6) and not cat.get("carried"):
			calm.append_array(R_.cat)
			if d.get("catLover", false):
				calm.append_array(R_.cat)
		if int(_g().kittens) > 0:
			calm.append_array(R_.kittens)
		for k in ["rug", "lantern", "drawing", "record", "bell", "chart"]:
			if _g().gifts.get(k, false) and randf() < 0.3 and R_.has(k):
				calm.append_array(R_[k])
		var fish: Dictionary = _g().get("fish", {})
		if int(fish.get("total", 0)) > 0 and randf() < 0.3:
			calm.append_array(R_.pond)
		var own = d.get("idle")
		if own == null and D.TRAITS.has(d.get("trait", "")):
			own = D.TRAITS[d.trait].get("idle")
		if own != null:
			calm.append_array(own)
			calm.append_array(own)
	var opts: Array = urgent if not urgent.is_empty() else calm
	var said: Array = g.get_meta("said", [])
	var fresh: Array = opts.filter(func(l): return not said.has(l))
	var pool: Array = fresh if not fresh.is_empty() else opts
	if pool.is_empty():
		return ""
	var line: String = pool.pick_random()
	said.append(line)
	g.set_meta("said", said)
	return line


func tick(dt: float) -> void:
	if GameState.n.get("convoOn", false) or GameState.n.get("tutRunning", false) or GameState.n.get("over", false):
		return
	_remarks(dt)
	_chatter(dt)


func _remarks(dt: float) -> void:
	var talking := chat != null or mgr.guests.any(func(x): return _speaking(x))
	for g in mgr.guests:
		if not _awake(g) or g.anim == "tobed" or g.anim == "toloft" or _speaking(g):
			continue
		var t: float = _remark_t.get(g, 18.0 + randf() * 25.0) - dt
		_remark_t[g] = t
		if t > 0.0 or talking:
			continue
		_remark_t[g] = (45.0 + randf() * 50.0) / chatty()
		var p := mgr.player()
		if p == null or Vector2(p.global_position.x, p.global_position.z).distance_to(Vector2(g.global_position.x, g.global_position.z)) > 9.0:
			continue
		var line := remark_for(g)
		if line != "":
			g.say(line, clampf(1.6 + line.length() * 0.052, 2.6, 7.5))
			return


func _is_pair(a: Dictionary, b: Dictionary) -> bool:
	return a.get("partner", "") == b.key or b.get("partner", "") == a.key


func _chatter(dt: float) -> void:
	if chat != null:
		var c: Dictionary = chat
		c.t -= dt
		if c.t > 0.0:
			return
		if c.i >= c.lines.size():
			if c.argue:
				c.a.arguing = true
				c.b.arguing = true
				argue = {"a": c.a, "b": c.b, "until": mgr.now + 25.0}
				toast("%s and %s are bickering. Maybe talk to one of them?" % [c.a.data.name, c.b.data.name])
			else:
				for g in [c.a, c.b]:
					if (g as Guest).pending().has("company"):
						g.comp_t += 6.0
						if g.comp_t >= 12.0:
							g.need_done("company")
			chat = null
			return
		var ln: Array = c.lines[c.i]
		c.i += 1
		var speaker: Guest = c.b if int(ln[0]) == 1 else c.a
		var role := String(c.a.data.role).to_lower()
		speaker.say(String(ln[1]).replace("{role}", role), 3.4)
		c.t = 3.4
		return
	if argue != null and mgr.now > float(argue.until):
		var a: Guest = argue.a
		var b: Guest = argue.b
		a.arguing = false
		b.arguing = false
		a.set_meta("argued", true)
		b.set_meta("argued", true)
		argue = null
		toast(a.data.name + " and " + b.data.name + " sit in a sulky silence.")
	if _chat_t < 0.0:
		_chat_t = 25.0 + randf() * 20.0
	_chat_t -= dt
	if _chat_t > 0.0:
		return
	_chat_t = (35.0 + randf() * 35.0) / chatty()
	var awake: Array = mgr.guests.filter(func(g): return _awake(g) and g.anim != "tobed" and g.anim != "toloft" and not g.arguing and not _speaking(g))
	if awake.size() < 2:
		return
	var a2: Guest = awake.pick_random()
	var near: Array = awake.filter(func(x): return x != a2 and x.position.distance_to(a2.position) < 5.5)
	var b2: Guest = null
	for x in near:
		if x.data.key == a2.data.get("rival", ""):
			b2 = x
	if b2 == null:
		for x in near:
			if _is_pair(a2.data, x.data):
				b2 = x
				break
	if b2 == null and not near.is_empty():
		b2 = near[0]
	if b2 == null:
		return
	var pair := _is_pair(a2.data, b2.data)
	var p_arg := 0.8 if a2.data.get("rival", "") == b2.data.key else (0.4 if (a2.data.get("bickers", false) or b2.data.get("bickers", false) or a2.data.get("trait", "") == "grumpy" or b2.data.get("trait", "") == "grumpy") else 0.12)
	var arg := not pair and argue == null and randf() < p_arg
	var pool: Array = SD.PAIR_CHATS if pair else (SD.ARGUES if arg else SD.CHATS)
	var lines: Array = (pool.pick_random() as Array).duplicate()
	if chatty() < 1.0:
		lines = lines.slice(0, maxi(2, roundi(lines.size() * chatty())))
	chat = {"a": a2, "b": b2, "argue": arg, "i": 0, "t": 0.0, "lines": lines}
