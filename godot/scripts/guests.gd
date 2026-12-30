class_name Guests
extends Node3D
## The night's guests (1.0 "Guests": resetGuests, updateGuests, makeNeeds, rateGuest, repTier). A sibling of the Inn node that
## takes the inn's transform, so the 1.0 cabin coordinates (SEATS, LOFT, door, path) are this node's local space and every guest
## is a child of it. Guests are in group `guests`; see Guest.receive() for what serving them calls.
##
## Hooks into the rest of the game (all read with a default, so this runs before those PRs land):
##   GameState.n.time    the night clock (PR 4); until it runs, `now` counts real seconds from `start`
##   GameState.n.open    the door sign (PR 9), default open
##   GameState.n.cabin   warmth (PR 5), default 62; `storm`, `snowedIn`, `frontFrosted`, `stars`, `herbs` likewise
##   GameState.n.cat_pos where Biscuit is (PR 11), a Vector3 in the world; `convoOn` / `tutRunning` freeze patience
## Nothing here saves; `settle()` pays the tips into GameState.g like 1.0's showMorning and returns the tally.

const D := preload("res://data/guests_data.gd")
const QD := preload("res://data/quests_data.gd")
const FINAL_NIGHT := 21

## 1.0 SEATS. p: where they sit, h: seat height, ry: facing, via: the way in from the door, front: where they stand before
## sitting (default: in front of the seat). A seat number is its place in this list; availableSeats() says which exist.
const SEATS := [
	{"p": Vector3(1.19, 0, -0.69), "h": 0.52, "ry": -2.56, "via": [Vector3(2, 0, 2.2), Vector3(0.45, 0, 0.1), Vector3(0.45, 0, -0.8)]},
	{"p": Vector3(-3.42, 0, 0.30), "h": 0.41, "ry": PI / 2.0, "via": [Vector3(2, 0, 2.2), Vector3(0.3, 0, 0.5), Vector3(-2.0, 0, 0.3), Vector3(-2.80, 0, 0.30)]},
	{"p": Vector3(-1.62, 0, 2.52), "h": 0.52, "ry": PI, "via": [Vector3(2, 0, 2.2), Vector3(-1.0, 0, 1.9)], "front": Vector3(-1.25, 0, 2.0)},
	{"p": Vector3(-2.5, 0, 0.93), "h": 0.47, "ry": 0.0, "via": [Vector3(2, 0, 2.2), Vector3(0.3, 0, 0.55), Vector3(-1.6, 0, 0.6)],
		"front": Vector3(-1.95, 0, 0.75)},   # the loft guest eats at the table
]

signal event(kind: String, g: Guest)   ## "seated", "fed", "asleep", "left"

var inn: Node3D
var guests: Array = []
var seating := false   ## tonight's bodies are still being made (_first_night): the loading screen waits
var _job := -1
var now := 0.0
var open := true
var frozen := false
var auto_start := true
var guest_seq := 0
var _own := 0.0
var _t := 0.0
var _used := {}
var _helped := 0
var convo: Conversations   ## the unique residents' subtitle conversations (port PR 12)
var story: Story           ## story beats, specials, keepsakes, guests' own chats (port PR 13)
var _marks := {}           ## guest -> Label3D "!" / "?" over their head


func _init(the_inn: Node3D = null, auto := true) -> void:
	inn = the_inn
	auto_start = auto
	name = "Guests"
	convo = Conversations.new()
	add_child(convo)
	story = Story.new(self)
	add_child(story)


func _ready() -> void:
	add_to_group("guests_mgr")
	global_transform = inn.global_transform
	var args := OS.get_cmdline_user_args()
	if "--quest-shots" in args:
		var qs: Node = load("res://tools/quest_shots.gd").new()
		qs.dir = args[args.find("--quest-shots") + 1]
		add_child(qs)
		return
	if "--ice-shots" in args:
		var ic: Node = load("res://tools/ice_shots.gd").new()
		ic.dir = args[args.find("--ice-shots") + 1]
		add_child(ic)
		return
	if "--story-shots" in args:
		var ss: Node = load("res://tools/story_shots.gd").new()
		ss.dir = args[args.find("--story-shots") + 1]
		add_child(ss)
		return
	if "--guest-shots" in args:
		var shots: Node = load("res://tools/guest_shots.gd").new()
		shots.dir = args[args.find("--guest-shots") + 1]
		add_child(shots)
		return
	if auto_start and "--check" not in args:
		_first_night.call_deferred()


## The night the game opens on. Under the loading screen its guests' bodies are made on worker threads first: over a second each.
func _first_night() -> void:
	var who := _pick_guests()
	if LoadingScreen.covering and DisplayServer.get_name() != "headless":
		seating = true
		var looks: Array = who.map(func(o): return o[0].look)
		_job = Job.start(func(i: int) -> void: Guest.warm(looks[i]), looks.size(), looks.size())
		while not Job.done(_job):
			await get_tree().process_frame
		Job.finish(_job)
		_job = -1
		seating = false
	_seat_guests(who)


func _exit_tree() -> void:
	if _job != -1:
		Job.finish(_job)


func _process(dt: float) -> void:
	_own += dt
	_t += dt
	now = maxf(_own, float(GameState.n.get("time", 0.0)))
	open = bool(GameState.n.get("open", true))
	frozen = bool(GameState.n.get("convoOn", false)) or bool(GameState.n.get("tutRunning", false)) or GameState.tut_active()   # nobody runs out of patience while you are learning (port PR 20)
	for g in guests:
		g.tick(dt, _t)
	story.tick(dt)
	_update_marks()


## 1.0 updateQuestMarks(): a bobbing "!" (a step to hand out) or "?" (one to hand back) over a resident's head.
func _update_marks() -> void:
	for g in guests:
		var m := "" if (convo.on and convo.g == g) else Quests.mark(g)
		var l: Label3D = _marks.get(g)
		if m == "":
			if l:
				l.visible = false
			continue
		if l == null:
			l = Label3D.new()
			l.font = load("res://assets/fonts/silkscreen-latin-400-normal.woff2")
			l.font_size = 64
			l.pixel_size = 0.004
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.shaded = false
			l.no_depth_test = true
			l.outline_size = 14
			l.outline_modulate = Color(0.18, 0.12, 0.1, 0.95)
			add_child(l)
			_marks[g] = l
		l.text = m
		l.modulate = Color("FFE3A0") if m == "?" else Color("FFD27A")
		l.visible = true
		if g.head:
			l.global_position = g.head.global_position + Vector3(0, (0.86 if g.bubble and g.bubble._sp and g.bubble._sp.visible else 0.42) * g.scale.y + sin(_t * 3.0 + g.seat) * 0.03, 0)


# ---------------------------------------------------------------- the world the guests read

func seat(i: int) -> Dictionary:
	return SEATS[i]


func seat_front(s: Dictionary) -> Vector3:
	return s.front if s.has("front") else Vector3(s.p.x + sin(s.ry) * 0.62, 0, s.p.z + cos(s.ry) * 0.62)


## The seats you have: the armchair always, then whatever furniture you have bought.
func available_seats() -> Array:
	var out := [0]
	if GameState.has_up("cot"):
		out.append(1)
	if GameState.has_up("bench"):
		out.append(2)
	if GameState.has_up("loft"):
		out.append(3)
	return out


func cabin() -> float:
	return float(GameState.n.get("cabin", 62.0))


func storm() -> float:
	return float(GameState.n.get("storm", 0.0))


func snowed_in() -> float:
	return float(GameState.n.get("snowedIn", 0.0))


func player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func player_local() -> Vector3:
	var p := player()
	return to_local(p.global_position) if p else Vector3(2, 0, 8)


func player_seated() -> bool:
	var p := player()
	return p != null and p.seated


## In the cabin (not on the porch or in the yard).
func player_inside() -> bool:
	var v := player_local()
	return v.x > -4.0 and v.x < 4.0 and v.z > -3.0 and v.z < 3.0


func cat_near(g: Guest, d: float) -> bool:
	var c = GameState.n.get("cat_pos")
	return c is Vector3 and to_local(c).distance_to(g.position) < d


func toast(text: String) -> void:
	get_tree().call_group("hud", "note", text)


func is_u(id: String) -> bool:
	return GameState.has_up(id)


# ---------------------------------------------------------------- making a night's guests

func _pick_line(a: Array) -> String:
	return a[randi() % a.size()]


## 1.0 genericGuest(): a made-up traveler. Nobody shares a name or a trade with someone else at the inn tonight.
const TRIPO_FEMALE := ["librarian", "countrygirl", "skier", "ranger", "crowd2", "crowd3", "crowd5", "crowd6", "crowd7", "crowd10", "crowd11", "crowd13"]   ## assets/models/tripo/<key>.glb for made-up guests
const TRIPO_MALE := ["gentleman", "lumberjack", "traveler", "hardhat", "crowd1", "crowd4", "crowd8", "crowd9", "crowd12"]


func generic_guest() -> Dictionary:
	var G_: Dictionary = D.GENERIC
	var night: int = GameState.g.night
	var i := night * 7 + guest_seq * 5 + randi() % 100
	guest_seq += 1
	var free_names: Array = G_.names.filter(func(n): return not _used.has(n))
	var free_roles: Array = G_.roles.filter(func(r): return not _used.has(r))
	var nm: String = free_names.pick_random() if not free_names.is_empty() else G_.names[i % G_.names.size()]
	var role: String = free_roles.pick_random() if not free_roles.is_empty() else G_.roles[i % G_.roles.size()]
	_used[nm] = true
	_used[role] = true
	var dishes: Array = D.DISHES.keys().filter(func(k): return k in ["soup", "stew", "porridge", "chowder"] or is_u(k))   # the rest only once you can cook them
	var likes: String = dishes.pick_random()
	var cat_lover := randf() < 0.45
	var col := func(): return G_.coats.pick_random()
	var vo: String = G_.voices.get(nm, "gf1")
	var male := vo[1] == "m"
	var carry = null
	if randf() < 0.7:
		carry = D.CARRY_BY_ROLE[role] if (D.CARRY_BY_ROLE.has(role) and randf() < 0.75) else ["suitcase", "duffel", "suitcase"].pick_random()
	var trait_key: String = D.TRAITS.keys().pick_random()
	var look := {"coat": col.call(), "hat": G_.hats.pick_random(), "hatColor": col.call(), "hatTrim": 0xF4E8D4 if randf() < 0.5 else col.call(),
		"scarf": col.call(), "mitt": col.call(), "trim": 0xE2C28A if randf() < 0.6 else col.call(), "skin": G_.skins.pick_random(),
		"hair": G_.hairs.pick_random(), "hairStyle": G_.styles.pick_random(), "beard": male and randf() < 0.35, "glasses": randf() < 0.22,
		"mustache": male and randf() < 0.3, "earmuffs": randf() < 0.3, "backpack": carry == null and randf() < 0.35,
		"coatStyle": "parka" if randf() < 0.25 else ("sweater" if randf() < 0.25 else null),
		"boots": [0x5A3A26, 0x2A211C, 0x7A4E31, 0x4A3B2E].pick_random(), "pants": [0x3B3A4A, 0x4A3B2E, 0x2F3A4A, 0x5A4A3A].pick_random(),
		"scale": 0.92 + randf() * 0.12, "h": 0.94 + randf() * 0.12, "w": 0.92 + randf() * 0.2}
	look.tripo = (TRIPO_MALE if male else TRIPO_FEMALE).filter(func(k): return not _used.has(k)).pick_random()   # nobody at the inn tonight looks the same
	_used[look.tripo] = true
	var hello := [_pick_line(D.TRAITS[trait_key].hello), D.LIKE_LINES[likes]]
	if cat_lover:
		hello.append("Oh! Is that your cat? Can I say hello to her later?")
	return {"key": "g%d" % i, "name": nm, "role": role, "vo": vo, "voice": (120 if male else 230) + randf() * 120, "likes": likes,
		"catLover": cat_lover, "isStory": false, "carry": carry, "trait": trait_key, "look": look, "hello": hello}


## A made-up traveler who comes in from the ski hill: cold, hungry and full of it.
func skier_guest() -> Dictionary:
	var d := generic_guest()
	d.skier = true
	d.role = ["Skier", "Weekend skier", "Ski racer"].pick_random()
	d.carry = "skis"
	d.hello = [_pick_line(["I skied until my knees gave up. Is that supper I smell?", "Somebody got the old lift running! I rode it nine times today.",
		"I learned to ski on that hill. I never thought I'd see it open again.", "My gloves are frozen solid. Best day I've had all winter."]), d.hello[1]]
	return d


## A story traveler from TRAVELERS, with what 1.0 adds after the table (vo, likes, isStory, catLover).
func traveler(index: int) -> Dictionary:
	var t: Dictionary = D.TRAVELERS[index].duplicate(true)
	t.vo = t.key
	t.likes = D.LIKES[t.key]
	t.isStory = true
	t.catLover = t.key == "pip" or t.key == "opal"
	if t.key == "pip":
		t.look.tripo = "girl"   # the hooded kid (assets/models/tripo/girl.glb)
	return t


func unlocked_recipes() -> Array:
	return D.DISHES.keys().filter(func(k): return D.DISHES[k].up == null or is_u(D.DISHES[k].up))


## 1.0 makeNeeds(): always a meal, plus one or two wishes from what the guest and the night suggest; sometimes a food they
## cannot eat.
func make_needs(data: Dictionary) -> Dictionary:
	var night: int = GameState.g.night
	var pool := ["cold", "cocoa", "company", "cat"]
	if is_u("cookies"):
		pool.append("sweet")
	if GameState.g.gifts.get("record", false):
		pool.append("music")
	if storm() > 0.55:
		pool.append_array(["cold", "cold"])
	if data.get("catLover", false):
		pool.append_array(["cat", "cat"])
	var extra := 0
	if night != 1:
		extra = 2 if data.get("critic", false) else (1 if night <= 3 else (2 if randf() < 0.45 else 1))
	if data.get("ranger", false) or data.get("skier", false):
		pool.append_array(["cold", "cold", "cold"])
	if data.get("kid", false):
		pool = ["cat", "cocoa"]
		if is_u("cookies"):
			pool.append_array(["sweet", "sweet"])
	var tr = D.TRAITS.get(data.get("trait", ""))
	if tr and tr.has("bias"):
		for k in tr.bias:
			if (k != "sweet" or is_u("cookies")) and (k != "music" or GameState.g.gifts.get("record", false)):
				pool.append_array([k, k])
	var list := ["food"]
	while list.size() < 1 + extra:
		var k: String = pool.pick_random()
		if not list.has(k):
			list.append(k)
	if GameState.n.get("event", "") == "coldsnap" and not list.has("cold") and night > 1:
		list.append("cold")
	if data.get("cocoaFan", false) and not list.has("cocoa"):
		list.append("cocoa")
	if data.get("homesick", false) or data.get("sweetTooth", false):
		list = ["food", "sweet"]
	var needs := {}
	for k in list:
		var p: float = D.NEEDS[k].patience * (1.25 if data.get("isStory", false) else 1.0) * (0.7 if data.get("impatient", false) else 1.0) * (1.1 if GameState.g.gifts.get("bell", false) else 1.0)
		if k == "food" and data.get("key", "") == "fisherman":
			p = 1500.0   # he waits while you catch it
		if data.get("homesick", false):
			p = 900.0   # and she while you learn to bake
		needs[k] = {"t": p, "max": p, "done": false, "failed": false}
	# a food they cannot eat: only when there is a choice of recipes, and never their favourite
	var avoid = null
	var open_r := unlocked_recipes()
	if night >= 4 and open_r.size() >= 2 and randf() < 0.3:
		var ok: Array = D.AVOID.filter(func(a): return not a.dishes.has(data.likes) and open_r.any(func(d): return a.dishes.has(d)) and open_r.any(func(d): return not a.dishes.has(d)))
		if not ok.is_empty():
			avoid = ok.pick_random()
	return {"needs": needs, "avoid": avoid}


## 1.0 repTier(): the reputation tier from the average rating and the guests fed.
func rep_tier() -> int:
	var G_: Dictionary = GameState.g
	var avg: float = float(G_.starSum) / G_.ratings if G_.ratings else 0.0
	var n: float = G_.guestsServed + float(G_.get("critics", 0)) * 2.0
	var t := 0
	for i in D.REP_TIERS.size():
		if n >= D.REP_TIERS[i].need and avg >= D.REP_TIERS[i].avg:
			t = i
	return t


## What the inn is known as next, for the ledger: { name, share (0-1 of the way), left } in plain words. The last rank has no `left`.
func next_rank() -> Dictionary:
	var G_: Dictionary = GameState.g
	var t := rep_tier()
	if t == D.REP_TIERS.size() - 1:
		return {"name": D.REP_TIERS[t].name, "share": 1.0, "left": ""}
	var next: Dictionary = D.REP_TIERS[t + 1]
	var avg: float = float(G_.starSum) / G_.ratings if G_.ratings else 0.0
	var n: float = G_.guestsServed + float(G_.get("critics", 0)) * 2.0
	if n < next.need:
		var more := ceili(next.need - n)
		return {"name": next.name, "share": n / next.need, "left": "Feed %d more guest%s to get there" % [more, "" if more == 1 else "s"]}
	return {"name": next.name, "share": minf(avg / next.avg, 0.98), "left": "Your guests give %.1f stars. Reach %.1f to get there" % [floorf(avg * 10.0) / 10.0, next.avg]}


## A remembered regular (g.regulars), back as tonight's guest.
static func returning(saved: Dictionary) -> Dictionary:
	var r := saved.duplicate(true)
	r.regular = true
	r.isStory = false
	if r.get("pref") == null:   # saved without one: drop the empty key, so tonight picks one (it stopped the seating)
		r.erase("pref")
	return r


## 1.0 resetGuests() for the story traveler, regulars and made-up travelers (uniques, specials, arcs and reunions come with
## the conversation and story PRs). Fills the seats you have, each guest on their preferred seat if it is free.
func reset_guests() -> void:
	_seat_guests(_pick_guests())


## Who comes tonight, and where they sit: [data, seat].
func _pick_guests() -> Array:
	clear_guests()
	guest_seq = 0
	_used.clear()
	_helped = 0
	StoryNights.prepare(self)
	var seats := available_seats().size()
	var n: int = GameState.g.night
	var story_t = null
	if D.STORY_NIGHTS.has(str(n)) and n != FINAL_NIGHT:
		story_t = traveler(D.STORY_NIGHTS[str(n)])
	var want: int
	if story.reunion():
		want = seats
	elif n == 1:
		want = 1
	elif n <= 3:
		want = 1 + (1 if randf() < 0.4 else 0)
	elif n <= 8:
		want = 2 + (1 if randf() < 0.35 else 0)
	else:
		want = 2 + (1 if randf() < 0.7 else 0)
	if seats > 3 and n >= 4 and want == 3 and randf() < 0.5:
		want = 4   # with the loft, some nights a fourth traveler
	var list: Array = [story_t] if story_t else []
	if n == 3:   # baking night: Tilly, and whoever the smell brings in (story_nights.gd)
		list = [StoryNights.tilly()]
		want = 1
	story.start_list(list, seats)   # the traveler's partner; on the solstice or a reunion, friends come back
	# a familiar face: one of the mountain's residents drops in, never the same one two nights running (1.0 resetGuests)
	if n >= 3 and not story.reunion() and list.size() < want and randf() < (0.55 if n >= 8 else 0.4):
		var seen: Dictionary = GameState.g.get("metNight", {})
		var tier := rep_tier()
		var pool: Array = QD.UNIQUES.filter(func(u): return Guest.has_body(u.look) and n >= int(u.from) and tier >= int(u.get("minTier", 0)) 			and not list.any(func(x): return x.key == u.key) 			and n - int(seen.get(u.key, -9)) >= (7 if u.get("rare", false) else (2 if Quests.pull(u.key) else 3)) 			and (not u.has("partner") or seats - list.size() >= 2) and (not u.get("rare", false) or randf() < 0.5))
		pool.append_array(pool.filter(func(u): return Quests.pull(u.key)))   # a step to hear about: they come round more often
		if not pool.is_empty():
			var u: Dictionary = pool.pick_random()
			list.append(unique_guest(u))
			if u.has("partner") and QD.PARTNERS.has(u.partner) and Guest.has_body(QD.PARTNERS[u.partner].look):
				list.append(unique_guest(QD.PARTNERS[u.partner]))
	story.extras(list, want)   # Dot or Inge, an oddball, a special visitor
	if list.size() < want and SkiHill.guest_tonight(String(GameState.n.get("event", ""))):
		list.append(skier_guest())
	while list.size() < want:
		var regs: Array = GameState.g.regulars.filter(func(r): return not list.any(func(x): return x.key == r.key))
		if not regs.is_empty() and n >= 4 and randf() < 0.28:
			var r := returning(regs.pick_random())
			r.hello = [_pick_line(["Remember me? I told everyone in the valley about this place.", "Back again! I hoped you'd still be here.", "I could have stopped at the lodge. I came here instead. Do not tell the lodge."]), D.LIKE_LINES[r.likes]]
			list.append(r)
		else:   # now and then a regular with a look of their own instead of a made-up traveler
			var rc: Array = QD.REGULAR_CHARS.filter(func(o): return not list.any(func(x): return x.key == o.key))
			list.append(regular_char(rc.pick_random()) if n >= 2 and randf() < 0.2 and not rc.is_empty() else generic_guest())
	story.make_group(list.slice(0, seats))
	GameState.n.turnedAway = maxi(0, list.size() - seats)
	for d in list.slice(seats):
		story.forget_unmet(d)   # no seat for them: still new next time
	list = list.slice(0, seats)
	# seat guests where they would like to be: by the fire (armchair), somewhere quiet (cot), or by the window (bench)
	for d in list:
		if not d.has("pref"):
			d.pref = ["warm", "quiet", "view"].pick_random()
	var free := available_seats()
	var order: Array = []   # [data, seat or -1]
	for d in list:
		var wanted: int = D.PREF[d.pref].seat
		if free.has(wanted):
			order.append([d, wanted])
			free.erase(wanted)
		else:
			order.append([d, -1])
	for o in order:
		if o[1] == -1:
			o[1] = free.pop_front()
	return order


func _seat_guests(order: Array) -> void:
	var tk := 40.0 + randf() * 25.0 + (25.0 if GameState.n.get("event", "") == "fog" else 0.0)
	for o in order:
		var g := add_guest(o[0], o[1])
		g.knock_at = INF if GameState.g.night == 1 and not GameState.g.tutDone and o == order[0] else tk   # the first traveler waits for the tutorial (1.0 resetGuests)
		tk += 45.0 + randf() * 40.0 + (15.0 if GameState.n.get("event", "") == "fog" else 0.0)
		if GameState.n.get("event", "") == "fog" and not g.needs.has("company") and randf() < 0.5:
			g.needs.company = {"t": D.NEEDS.company.patience, "max": D.NEEDS.company.patience, "done": false, "failed": false}
	story.seat_groups()


## 1.0 uniqueGuest(): a resident, with the hello for how many times you've met.
func unique_guest(u: Dictionary) -> Dictionary:
	var visits: int = GameState.g.get("met", {}).get(u.key, 0)
	var d: Dictionary = u.duplicate(true)
	d.isStory = false
	d.unique = true
	d.visits = visits
	d.vo = "gm1"
	d.voice = 180
	var hello: Array = (u.hello[mini(visits, u.hello.size() - 1)] as Array).duplicate()
	hello.append((_pick_line(["The usual, if you have it.", "You know what I like by now."]) + " " + D.DISHES[u.likes].name + ".") if visits and randf() < 0.5 else D.LIKE_LINES[u.likes])
	d.hello = hello
	return d


## 1.0 regularChar(): a regular with a costume (detective, hockey, farmer).
func regular_char(o: Dictionary) -> Dictionary:
	var d: Dictionary = o.duplicate(true)
	d.isStory = false
	d.unique = false
	d.character = true
	d.visits = GameState.g.get("met", {}).get(o.key, 0)
	return d


## One guest for a seat: built, with a bubble over its head and a Usable to let in or talk to.
func add_guest(data: Dictionary, seat_i: int) -> Guest:
	var g := Guest.new()
	g.mgr = self
	g.data = data
	g.seat = seat_i
	var nd := make_needs(data)
	g.needs = nd.needs
	g.avoid = nd.avoid
	g.visible = false
	add_child(g)
	g.build()
	g.bubble = GuestBubble.new(g)
	add_child(g.bubble)
	var u := Usable.new()
	u.radius = 2.0
	u.pick_height = 1.2
	u.pick_radius = 0.6
	u.label = func(): return _label(g)
	u.used.connect(func(_p): act(g))
	g.add_child(u)
	guests.append(g)
	return g


func clear_guests() -> void:
	convo.end()
	story.chat = null
	story.argue = null
	for l in _marks.values():
		l.queue_free()
	_marks.clear()
	for g in guests:
		g.free_extras()
		g.queue_free()
	guests.clear()
	get_tree().call_group("driveway", "clear_cars")   # last night's cars leave the lay-by with them (GuestCar)


# ---------------------------------------------------------------- the keeper and a guest

func _label(g: Guest) -> String:
	var nm: String = g.data.name
	match g.state:
		"knocking":
			return "E: let %s in" % nm
		"asleep":
			return "%s is asleep" % nm
		"lost":
			return "E: call out" if StoryNights.stage() == StoryNights.Dark.LOST or StormLost.stage() == StormLost.Lost.OUT else ""
		"sitting", "fed":
			return "E: give %s the ice pick back" % nm if story.wants_pick(g) else "E: talk to %s" % nm
	return ""


## E on a guest: let them in (everyone at the door comes in together), or talk.
func act(g: Guest) -> void:
	if g.state == "knocking":   # 1.0: E on a knocking guest opens the door (which lets them in), or lets them in if it is open
		if not GameState.n.get("doorOpen", false) and get_tree().get_first_node_in_group("fire"):
			get_tree().call_group("fire", "set_door", true)
		else:
			let_in()
		return
	if g.state in ["sitting", "fed", "lost"]:
		talk(g)


## 1.0 arriveKnocking: everyone at the door comes in together, one after another.
func let_in() -> void:
	var k := 0
	for x in guests:
		if x.state == "knocking":
			x.arrive_knocking(k)
			k += 1


## 1.0 needLines(): what they ask for.
func need_lines(g: Guest) -> Array:
	var out := []
	if g.data.has("pref") and not g.talked_pref:
		g.talked_pref = true
		out.append(_pick_line(D.PREF[g.data.pref].ask) + ("" if pref_met(g) else " Oh well. This seat is fine too."))
	for k in g.needs:
		if D.NEEDS[k].has("ask") and not g.needs[k].done:
			out.append(_pick_line(D.NEEDS[k].ask))
	if g.avoid:
		out.append(_pick_line(["One thing, and I'm sorry to be a bother: I can't eat " + g.avoid.word + ".", "Oh, and no " + g.avoid.word + " for me, please. They do not agree with me."]))
	return out


func pref_met(g: Guest) -> bool:
	return g.data.has("pref") and D.PREF[g.data.pref].seat == g.seat and not (g.data.pref == "view" and bool(GameState.n.get("frontFrosted", false)))


const CAR_LINES := ["Is that %s parked out front? What a dear old car.", "I saw %s by the steps. Does she start in this cold?",
	"%s! I love a car with a name.", "Mustn't let %s get snowed in tonight."]


## 1.0 talkToGuest() without the quest, fish and special branches (their PRs add them here).
func talk(g: Guest) -> void:
	story.logbook_meet(g.data.key, g.data.name, true)
	if StoryNights.inst and StoryNights.inst.talk(g):
		return
	if story.mediate(g):
		return
	if story.halvard(g):
		return
	if Quests.talk(g):
		return
	var d: Dictionary = g.data
	var dish: String = D.DISHES[d.likes].name.to_lower()
	if not g.talked:
		g.talked = true
		var wish := need_lines(g).slice(0, 1)
		story.say_to(g, story.hello_lines(g, wish))
		story.greeted(g)
	elif g.pending().any(func(k): return k != "food"):
		var lines := need_lines(g).slice(0, 1)
		if g.pending().has("food"):
			lines.append("And if there were " + dish + ", I'd be very grateful.")
		g.say(" ".join(lines))
	elif String(GameState.g.get("carName", "")) != "" and randf() < 0.3:   # the name on the car's plates (PR 147)
		g.say(CAR_LINES.pick_random() % String(GameState.g.carName))
	else:
		g.say("If there were " + dish + ", I'd be very grateful.")


func guest_seated(g: Guest) -> void:
	event.emit("seated", g)


func guest_fed(g: Guest) -> void:
	GameState.n.chores.guest = guests.all(func(x): return x.state == "fed" or x.state == "asleep")
	event.emit("fed", g)


## 1.0 guestHelps(): a happy guest sometimes does a small chore before turning in (at most two a night).
func guest_helps(g: Guest) -> void:
	var met := 0
	for k in g.needs:
		if k != "food" and g.needs[k].done:
			met += 1
	var o := Cat.opinion(g.data)   # Biscuit is never wrong about people: her favourites lend a hand more often
	var kind := 0.8 if o >= Cat.FOND else (0.25 if o <= Cat.DOUBT else 0.5)
	if not (g.liked or met >= 1) or _helped >= 2 or randf() > kind or g.allergic:
		return
	_helped += 1
	var N_: Dictionary = GameState.n
	var opts: Array[Callable] = []
	if float(N_.fire) < 75.0:
		opts.append(func():
			N_.fire = minf(100.0, float(N_.fire) + 20.0)
			return g.data.name + " tosses a log on the fire before turning in.")
	if str(N_.pot) == "cooking":
		opts.append(func():
			N_.cook = minf(0.98, float(N_.cook) + 0.35)
			return g.data.name + " gives the pot a good stir. It is nearly done.")
	var cap := 12 if is_u("shed") else 9
	if int(N_.wood) < cap - 2:
		opts.append(func():
			N_.wood = mini(cap, int(N_.wood) + 3)
			return g.data.name + " splits some kindling for you. +3 firewood.")
	opts.append(func():
		var c := 2 + randi() % 3
		GameState.g.coins += c
		GameState.g.earned += c
		return g.data.name + " washes their own bowl and leaves " + str(c) + " coins on the table.")
	toast(opts.pick_random().call())


# ---------------------------------------------------------------- morning: ratings, tips, the journal

## 1.0 rateGuest(): stars from warmth, the wait, the meal, wishes met and failed, the room and the path, then the tip.
func rate_guest(g: Guest) -> void:
	var G_: Dictionary = GameState.g
	var N_: Dictionary = GameState.n
	if not (g.state == "fed" or g.state == "asleep"):
		g.stars = 0.0 if g.state == "none" else 1.0
		g.tip = 0 if g.state == "none" else 2
		return
	var warm: float = g.warm_sum / g.warm_n if g.warm_n > 0.0 else cabin()
	var wait: float = g.fed_at - g.seated_at
	var decor := 0.0
	for id in ["candles", "plants", "paintings", "garland"]:
		if is_u(id):
			decor += 0.25
	var nd: Dictionary = g.needs
	var met := 0
	var failed := 0
	for k in nd:
		if k != "food" and nd[k].done:
			met += 1
		if nd[k].failed:
			failed += 1
	var pm := pref_met(g)
	var st := 1.0 + (0.75 if warm >= 40.0 else 0.0) + (0.75 if (warm >= 62.0 or (is_u("quilts") and warm >= 45.0)) else 0.0) \
		+ (1.0 if wait < 70.0 else (0.5 if wait < 140.0 else 0.0)) + (1.0 if g.liked else 0.0) + met * 0.75 - failed * 0.5 \
		- (2.0 if g.allergic else 0.0) - (0.5 if g.loo_yuck else 0.0) + (0.5 if g.sauna else 0.0) + (0.5 if N_.get("herbs", false) else 0.0) + (0.25 if g.data.get("regular", false) else 0.0) \
		+ (0.25 if g.well_made else 0.0) + (0.25 if g.chef else 0.0) + (0.5 if g.cocoa_perfect else 0.0) \
		+ ((0.25 + (0.5 if (pm and is_u(D.PREF[g.data.pref].nook)) else 0.0)) if pm else 0.0) - (0.5 if g.lukewarm else 0.0) \
		+ (0.25 if (g.data.get("catLover", false) and int(G_.kittens) > 0) else 0.0) + (0.5 if (g.cocoa and not nd.has("cocoa")) else 0.0) \
		+ (0.5 if (g.cookie and not nd.has("sweet")) else 0.0) + minf(0.5, g.treats.size() * 0.25) + decor \
		+ (0.5 if (g.data.get("catLover", false) and not nd.has("cat") and (is_u("catbed") or g.pet_near)) else 0.0) \
		+ (0.5 if g.has_meta("mediated") else 0.0) - (0.3 if g.has_meta("argued") else 0.0)
	var gr = g.data.get("group")
	var mate := story.group_mate(g)
	var mate_fed := mate != null and (mate.state == "fed" or mate.state == "asleep")
	var group_tip := 0
	var group_note := ""
	if gr and gr.kind == "couple" and mate_fed:
		st += 0.25
		group_tip = 2
		group_note = "a cozy evening for two"
	if gr and gr.kind == "family" and not g.data.get("kid", false) and mate and mate.data.get("kid", false) and mate_fed and mate.pending().is_empty():
		st += 0.5
		group_tip = 3
		group_note = "a very happy kid"
	if g.data.get("critic", false):
		st -= 0.75
	if G_.gifts.get("starter", false):
		st += 0.25
	if G_.friends.get(Quests.key_of(g.data), false):
		st += 0.5   # a friend, after their whole questline
	st += minf(0.5, float(N_.get("stars", 0)) * 0.2)
	if N_.get("event", "") == "solstice":
		st += 0.5
	# a shovelled inn: a clear path when they came in, and a tidy porch by morning, both count
	var snow_in := g.arrive_snow
	var snow_now := snowed_in()
	st += (0.5 if snow_in < 0.15 else (0.25 if snow_in < 0.35 else (-0.5 if snow_in > 0.55 else 0.0))) + (0.25 if snow_now < 0.25 else 0.0)
	var snow_bonus := snow_in < 0.15
	g.stars = clampf(roundf(st * 2.0) / 2.0, 1.0, 5.0)
	g.good = []
	g.bad = []
	if group_note != "":
		g.good.append(group_note)
	if warm >= 62.0:
		g.good.append("lovely and warm")
	elif warm < 40.0:
		g.bad.append("a bit chilly")
	if wait < 70.0:
		g.good.append("fed quickly")
	elif wait >= 140.0:
		g.bad.append("a long wait for supper")
	if g.liked:
		g.good.append("their favourite, " + D.DISHES[g.dish_key].name.to_lower())
	if g.allergic:
		g.bad.append("served something they can't eat")
	if g.loo_yuck:
		g.bad.append("a grubby porta-potty")
	if g.chef:
		g.good.append("a three-star pot")
	if met > 0:
		g.good.append("every little wish looked after" if met > 1 else "you remembered what they needed")
	if failed > 0:
		g.bad.append("a few wishes forgotten" if failed > 1 else "one wish forgotten")
	if snow_in < 0.15:
		g.good.append("a shovelled path")
	elif snow_in > 0.55:
		g.bad.append("knee-deep snow on the way in")
	if g.cocoa:
		g.good.append("hot cocoa")
	if g.cookie:
		g.good.append("warm cookies")
	if not g.treats.is_empty():
		g.good.append(String(Treats.KINDS[g.treats[0]].many).to_lower())
	# economy (rebalanced in 1.0): modest earnings, so upgrades are real choices across a 21-night winter
	var tip := roundf((2.0 + g.stars * 2.6) * (1.2 if is_u("spices") else 1.0) + (3.0 if g.liked else 0.0) + (2.0 if g.cocoa else 0.0)
		+ (maxf(0.0, 2.0 + g.cookie_tip) if g.cookie else 0.0) + met * 2.0 + g.treat_tip)
	if g.well_made:
		tip += 5.0 if g.chef else 2.0   # a good bowl, or a perfect one
	if snow_bonus:
		tip += 1.0
	if g.data.get("critic", false):
		tip = roundf(tip * 1.8)
	if g.data.get("ranger", false) or g.data.get("impatient", false):
		tip = roundf(tip * 1.3)
	if g.data.get("kid", false):
		tip = roundf(tip * 0.4)
		if g.stars >= 4.0:
			G_.critics = float(G_.get("critics", 0)) + 0.5   # kids tell everyone: good for your reputation
	if N_.get("event", "") == "solstice":
		tip = roundf(tip * 1.3)
	tip = roundf(tip * SkiHill.tip_share(g.data))
	g.tip = int(tip) + group_tip   # a couple's evening, a happy kid


## The morning's money: rates everyone, pays the tips, counts the guests fed and the ratings (1.0 showMorning's guest half),
## writes the journal. Returns {earned, served}; the morning tally PR shows it and adds challenge bonuses.
func settle() -> Dictionary:
	var G_: Dictionary = GameState.g
	var earned := 0
	for g in guests:
		rate_guest(g)
		earned += g.tip
	var served: Array = guests.filter(func(g): return g.state == "fed" or g.state == "asleep")
	G_.coins += earned
	G_.earned += earned
	for g in served:
		G_.starSum += g.stars
		G_.ratings += 1
	G_.guestsServed += served.size()
	_record(served)
	return {"earned": earned, "served": served.size()}


## 1.0 recordGuests(): the journal and the regulars; Story adds the gifts, arcs, keepsakes and the logbook.
func _record(served: Array) -> void:
	var G_: Dictionary = GameState.g
	story.record_start()
	for g in guests:
		if g.state == "none":
			story.forget_unmet(g.data)
			continue
		var d: Dictionary = g.data
		if d.get("unique", false) or d.get("companion", false) or d.get("character", false):
			G_.met[d.key] = int(G_.met.get(d.key, 0)) + 1
			G_.metNight[d.key] = G_.night
		if not G_.journal.has(d.key):
			G_.journal[d.key] = {"name": d.name, "role": d.role, "likes": d.likes, "first": G_.night, "visits": 0, "best": 0, "story": bool(d.get("isStory", false))}
		var j: Dictionary = G_.journal[d.key]
		j.visits += 1
		j.best = maxf(j.best, g.stars)
		j.last = G_.night
		if g.avoid:
			j.avoid = g.avoid.word
		if d.has("pref"):
			j.pref = D.PREF[d.pref].word
		if d.has("trait") and D.TRAITS.has(d.trait):
			j.trait = D.TRAITS[d.trait].word
		story.record_guest(g, int(j.visits))
		if not d.get("isStory", false) and g.stars >= 4.0 and not G_.regulars.any(func(r): return r.key == d.key) and randf() < 0.5:
			G_.regulars.append({"key": d.key, "name": d.name, "role": d.role, "vo": d.get("vo", "gm1"), "voice": d.get("voice", 180), "likes": d.likes,
				"catLover": d.get("catLover", false), "look": d.look, "pref": d.get("pref"), "carry": d.get("carry"), "trait": d.get("trait")})
			if G_.regulars.size() > 8:
				G_.regulars.pop_front()
	story.record_end()   # the best guest may leave a keepsake on the mantel


# ---------------------------------------------------------------- little effects

func hearts(g: Guest, count: int) -> void:
	for i in count:   # 1.0 emit(hearts, ...): the same soft pink glows Biscuit gives off (Cat._heart)
		var s := Sprite3D.new()
		s.material_override = Cat._heart()
		s.texture = Cat._heart_tex
		s.pixel_size = 0.0011
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.modulate = Color(1, .45, .55)
		add_child(s)
		s.position = g.position + Vector3((randf() - 0.5) * 0.4, 1.35, (randf() - 0.5) * 0.4)
		var drift := Vector3((randf() - 0.5) * 0.2, 0.6, (randf() - 0.5) * 0.2) * 1.6
		var tw := create_tween().set_parallel()
		tw.tween_property(s, "position", s.position + drift, 1.6)
		tw.tween_property(s, "modulate", Color(0, 0, 0, 0), 1.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.chain().tween_callback(s.queue_free)


func zzz(world_pos: Vector3) -> void:
	SleepZ.spawn(self, world_pos)   # 1.0 spawnZ
