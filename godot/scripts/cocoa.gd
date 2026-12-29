class_name Cocoa
extends Node3D
## The sweet side of the kitchen (1.0 kettle, "Cookies", "Pouring", "Marshmallows", giftAction, the supply chest): the kettle on
## the hearth (`n.kettle` empty / heating / ready, `n.kheat`), pouring a mug and dropping marshmallows into it (`n.cup`,
## `n.cupQ`), cookie dough on the kitchen counter, the Dutch oven (`n.dough`, `n.oven`, `n.ovenT`, `n.ovenB`, `n.cookies`), the
## quilt from the chest by the door (`n.blanket`), and handing cocoa, a cookie or the quilt to a guest. Child of the inn: every
## position is in the 1.0 cabin's coordinates. What you carry is registered in `Hands.carried` ("cup", "dough", "cookies",
## "blanket"). The pour / marshmallow / dough / oven pads are cocoa_pads.gd; the quilt round a guest is guest_quilt.gd.
## Guests: any node in group `guests` gets a Usable that calls `guest.receive("cocoa" | "cookie" | "blanket", dish)`.
## shortcut: no steam, whistle or hearts (particles and audio PRs), no coin fly-ups, notes go to the HUD line, no quest events
## (quests PR), the cocoa tip lines for a golden marshmallow wait for the morning-picks PR.

const KETTLE_AT := Vector3(-1.02, 0.14, -2.18)
const OVEN_AT := Vector3(1.02, 0.14, -2.18)
const KIT_AT := Vector3(-3.13, 0.86, -2.76)   ## the corner by the pantry, behind the bread
const CHEST_AT := Vector3(0.38, 0.0, 2.68)
const COOKIE := {
	"choc": {"name": "Chocolate chip", "a": "a chocolate chip cookie", "pl": "chocolate chip cookies", "up": "", "dough": 0xE9C690, "gold": 0xD49A55, "burnt": 0x6B3E1E},
	"sugar": {"name": "Sugar", "a": "a sugar cookie", "pl": "sugar cookies", "up": "sugarcookie", "dough": 0xF6E5C2, "gold": 0xEFD39C, "burnt": 0x7A4A26},
	"snick": {"name": "Snickerdoodle", "a": "a snickerdoodle", "pl": "snickerdoodles", "up": "snickerdoodle", "dough": 0xE7C089, "gold": 0xD9A866, "burnt": 0x6E4020},
	"ginger": {"name": "Gingerbread", "a": "a gingerbread man", "pl": "gingerbread men", "up": "gingerbread", "dough": 0xC98A52, "gold": 0xA8642E, "burnt": 0x5A3018},
}
const COOKIE_FAV := {
	"choc": ["Chocolate chip! The proper kind. You have no idea how much I needed this.", "Still melty in the middle. Oh, that is my favourite."],
	"sugar": ["Sprinkles! Sugar cookies are the best cookies. Everyone knows that.", "A sugar cookie! I always pick these first."],
	"snick": ["A snickerdoodle! Nobody makes these anymore. My favourite.", "Cinnamon sugar. Oh, you have made my whole week."],
	"ginger": ["A gingerbread man! I always bite the head off first. Is that terrible?", "Gingerbread. Now it really feels like winter."],
}
## What else bakes in the Dutch oven (treats.gd): colours for its gauge, as COOKIE's.
const LOAVES := {
	"bread": {"name": "Bread", "pl": "bread", "it": "The loaf is", "dough": 0xF3E3BE, "gold": 0xD0893F, "burnt": 0x4A2A1A},
	"pie": {"name": "Berry pie", "pl": "berry pie", "it": "The pie is", "dough": 0xF3E0B4, "gold": 0xCF8F45, "burnt": 0x4A2A1A},
}
## Cookie cutters (Kevin 2026-12-15): every guest has a shape they love (`cookie_shape`); that shape tips +1, and an iced
## cookie tips +1 more. A gingerbread "round" is the gingerbread man.
const SHAPES := ["round", "star", "tree", "mitten"]
const SHAPE_NAME := {"round": "Round", "star": "Star", "tree": "Tree", "mitten": "Mitten"}
const SHAPE_A := {"round": "a round one", "star": "a star", "tree": "a little tree", "mitten": "a mitten"}
const SHAPE_LINES := {"star": "A star! How did you know? I wished on one on the drive up.", "tree": "A little tree! Like the ones outside, but sweeter.",
	"mitten": "A mitten cookie! I lost one of mine on the road. This is better.", "round": "A nice round one. The classic. Thank you."}
const ICED_LINES := ["Look at that icing! Too pretty to eat. Almost.", "You iced it by hand? I am keeping the crumbs.", "The icing is perfect. Did you study this?"]
const COOKIE_CRISP := ["A little crispy round the edges. I like them that way. Mostly.", "Well done, as they say. Very well done. Thank you, though."]
const COOKIE_LINES := ["A cookie? Still warm! You spoil your guests.", "Oh, these are lovely. Did you bake them here?", "My grandmother made cookies like this. Thank you.", "Is that icing? I am going to remember this place."]
const COCOA_LINES := ["Cocoa? For me? That is the nicest thing anyone has done all week.", "I could get used to this inn."]
const BLANKET_LINES := ["Oh, that is heaven. Thank you.", "I can feel my toes again. Both of them. All of them.", "Warm. Finally warm. You are very kind."]
const TRAY_SPOTS := [[-0.12, -0.065], [0.0, -0.065], [0.12, -0.065], [-0.12, 0.065], [0.0, 0.065], [0.12, 0.065]]
const PLATE_SPOTS := [[-0.05, 0.004, -0.03, 0.0], [0.05, 0.004, -0.035, 0.0], [0.045, 0.004, 0.05, 0.0], [-0.05, 0.004, 0.045, 0.0], [-0.01, 0.02, 0.0, 0.18], [0.02, 0.032, 0.015, -0.14]]

var pads: CocoaPads
var kettle_use: Usable
var oven_use: Usable
var dough_use: Usable
var chest_use: Usable
var _built := {}               ## held key -> what the held model was built from (a change rebuilds it)


func _init() -> void:
	name = "Cocoa"


func _ready() -> void:
	kettle_use = _usable(KETTLE_AT + Vector3(0, 0.12, 0), 2.2, 0.3)
	kettle_use.label = func(): return _fmt(kettle_prompt())
	kettle_use.used.connect(func(_p): _use_kettle())
	oven_use = _usable(OVEN_AT + Vector3(0, 0.13, 0), 2.2, 0.28)
	oven_use.label = func(): return _fmt(oven_prompt())
	oven_use.used.connect(func(_p): _use_oven())
	dough_use = _usable(KIT_AT + Vector3(0, 0.04, 0), 2.2, 0.17)
	dough_use.label = func(): return _fmt(dough_prompt())
	dough_use.used.connect(func(_p): _use_dough())
	chest_use = _usable(CHEST_AT + Vector3(0, 0.25, 0), 2.0, 0.4)
	chest_use.label = func(): return _fmt(chest_prompt())
	chest_use.used.connect(func(_p): _use_chest())
	pads = CocoaPads.new()
	pads.cc = self
	var layer := CanvasLayer.new()
	layer.layer = 3
	layer.add_child(pads)
	add_child(layer)
	Hands.carried["cup"] = {"has": func(): return bool(_n().get("cup")), "build": _build_mug, "name": "Cocoa · F"}
	Hands.carried["blanket"] = {"has": func(): return bool(_n().get("blanket")), "build": _build_blanket, "name": "Quilt & scarf"}
	Hands.carried["dough"] = {"has": func(): return bool(_n().get("dough")), "build": _build_tray, "name": func(): return {"bread": "Loaf to bake", "pie": "Pie to bake"}.get(_n().get("doughType", ""), "Cookie dough")}
	Hands.carried["tray"] = {"has": func(): return _n().get("tray") == "hand", "build": _build_tray, "name": "Tilly's dough"}
	Hands.carried["cookies"] = {"has": func(): return int(_n().get("cookies", 0)) > 0, "build": _build_cookies, "name": "Cookies · F"}
	var args := OS.get_cmdline_user_args()
	if "--cocoa-shots" in args:
		_shots(args[args.find("--cocoa-shots") + 1])


func _exit_tree() -> void:
	for k in ["cup", "blanket", "dough", "tray", "cookies"]:   # only ours: the title's backdrop inn leaves after the game's inn registered its own
		if Hands.carried.get(k, {}).get("build", Callable()).get_object() == self:
			Hands.carried.erase(k)


func _usable(at: Vector3, radius: float, pick_r: float) -> Usable:
	var u := Usable.new()
	u.position = at
	u.radius = radius
	u.pick_radius = pick_r
	add_child(u)
	return u


## [title, sub line, blocked] as one HUD line (same as cooking.gd).
func _fmt(p: Array) -> String:
	if p.is_empty():
		return ""
	var head: String = p[0] if p[2] else ("Hold E: " if p.size() > 3 else "E: ") + String(p[0]).left(1).to_lower() + String(p[0]).substr(1)
	return head + (" · " + p[1] if p[1] != "" and String(p[1]).length() <= 14 else "")   # only a short status (42%, golden: now!) rides along; the how-to lives in the notebook


func _n() -> Dictionary:
	return GameState.n


func _coins(k: int) -> void:
	GameState.g["coins"] = int(GameState.g.coins) + k
	Sfx.later(0.42, "extra_tip", 0.8)
	GameState.g["earned"] = int(GameState.g.get("earned", 0)) + k


func note(text: String) -> void:
	get_tree().call_group("hud", "note", text)


func _hands() -> Hands:
	var p := get_tree().get_first_node_in_group("player")
	return p.hands if p and "hands" in p else null


func near(at: Vector3, r: float) -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var q := to_global(at)
	return p != null and Vector2(p.global_position.x - q.x, p.global_position.z - q.z).length() <= r


func _cook() -> Cooking:
	return get_parent().get_node_or_null("Cooking")


func _hands_full() -> bool:
	var c := _cook()
	return c != null and c.hands_full()


func _full_why() -> String:
	var c := _cook()
	return c.full_why() if c else ""


func _seated() -> Array:
	return get_tree().get_nodes_in_group("guests").filter(func(g): return g.get("state") == "sitting" or g.get("state") == "fed")


func _cold_guest():
	for g in _seated():
		if g.pending().has("cold") and not g.shawl:
			return g
	return null


func _chore(k: String) -> void:
	if _n().has("chores"):
		_n().chores[k] = true


# ---------------------------------------------------------------- the kettle (1.0 case 'kettle')

func kettle_prompt() -> Array:
	var n := _n()
	var st: String = n.get("kettle", "empty")
	if st == "empty":
		return ["You already have a mug", "Press F to drink it", true] if n.get("cup") else ["Put the kettle on", "for hot cocoa", false]
	if st == "heating":
		if float(n.get("fire", 100.0)) < 20.0:
			return ["The kettle needs a hotter fire", "Feed the fire", true]
		return ["Heating up", "%d%%" % int(float(n.kheat) * 100.0), true]
	return ["You already have a mug", "Press F to drink it", true] if n.get("cup") else ["Pour a mug of hot cocoa", "with marshmallows", false, true]


func _use_kettle() -> void:
	var p := kettle_prompt()
	if p[2] or pads.active():
		return
	var n := _n()
	if n.get("kettle", "empty") == "empty":
		n["kettle"] = "heating"
		n["kheat"] = 0.0
		Sfx.play("thud")
		note("The kettle is on. It boils while the fire is going.")
	elif n.kettle == "ready":
		var wants = null
		for g in _seated():
			if g.pending().has("cocoa") and not g.cocoa:
				wants = g
				break
		var brim: bool = wants != null and (wants.data.get("trait", "") == "grumpy" or wants.data.get("cocoaFan", false) or randf() < 0.3)
		pads.start_pour(brim)
		if brim:
			note("%s likes it filled right to the brim. Hold on a little longer than feels safe." % wants.data.name)


## 1.0 finishPour: the cup is yours, graded by how full it got.
func on_pour_done(P: Dictionary) -> void:
	var n := _n()
	var f: float = P.fill
	var pg: Vector2 = P.g
	var pp: Vector2 = P.p
	n["kettle"] = "empty"
	n["cup"] = true
	Sfx.play("cup_spill" if f > 1.0 else "cup_lift", null, 0.82)
	if f > 1.0 or f < pg.x:
		n["pourStreak"] = 0
	if f > 1.0:
		n["cupQ"] = "spill"
		note("SPLOSH! Too full. Oops, it sloshes over the rim.")
	elif f >= pp.x and f <= pp.y:
		n["cupQ"] = "perfect"
		n["pourStreak"] = int(n.get("pourStreak", 0)) + 1
		var s := int(n.pourStreak)
		_coins(mini(3, s))
		note(("FILLED TO THE BRIM!" if P.brim else "PERFECT POUR!") + (" x%d" % s if s > 1 else "") + " Now drop the marshmallows!")
		pads.start_drop(randf() < 0.14)
	elif f >= pg.x and f <= pg.y:
		n["cupQ"] = "ok"
		note("NICE POUR. Hit the gold for marshmallows")
	elif f < 0.5:
		n["cupQ"] = "half"
		note("HALF A MUG. Hold a little longer next time")
	else:
		n["cupQ"] = "ok"
		note("Hot cocoa with two marshmallows. Press F to drink.")


## 1.0 finishDrop.
func on_drop_done(D: Dictionary) -> void:
	var n := _n()
	var c: int = D.in_mug.size()
	if D.in_mug.any(func(m): return m.gold):
		n["cupQ"] = "deluxe"
		n["goldMallow"] = true
		_coins(3)
		note("GOLDEN MARSHMALLOW! Whoever drinks this will talk about it all winter")
	elif c >= 3:
		n["cupQ"] = "deluxe"
		_coins(3)
		note("DELUXE COCOA! All three, right in the mug")
	elif c == 2:
		note("MARSHMALLOWS! Two in the mug")
	else:
		note("PLIP. Only one made it in" if c else "PLOP. They all bounced off the rim")


# ---------------------------------------------------------------- the dough table (1.0 'dough', startDough, finishDough)

static func cookie_kinds() -> Array:
	return COOKIE.keys().filter(func(k): return COOKIE[k].up == "" or GameState.has_up(COOKIE[k].up))


func dough_prompt() -> Array:
	var n := _n()
	if not GameState.has_up("cookies") or not pads.dough.is_empty() or n.get("tray") == "going":
		return []
	if n.get("tray") == "hand":
		return ["Set Tilly's tray down", "", false]
	if StoryNights.no_recipe():
		return ["Ada's baking counter", "You have no recipe yet", true]
	if n.get("dough"):
		return ["You have something to bake", "Bake it in the Dutch oven on the hearth", true]
	if int(n.get("cookies", 0)) > 0 and _hands() and _hands().held_key_now() == "cookies" and _plain() > 0:
		return ["Ice the cookies", "%d plain · iced ones tip more" % _plain(), false]
	if n.get("oven", "empty") != "empty" or int(n.get("cookies", 0)) > 0:
		return ["One batch at a time", "", true]
	if _hands_full():
		return ["Your hands are full", _full_why(), true]
	return ["Cut out the cookies", "Tilly's dough", false] if n.get("tray") == "counter" else ["Make cookie dough", ", ".join(cookie_kinds().map(func(k): return COOKIE[k].pl)), false]


func _use_dough() -> void:
	var p := dough_prompt()
	if p.is_empty() or p[2] or pads.active():
		return
	if _n().get("tray") == "hand":
		_set_tray_down()
		return
	if int(_n().get("cookies", 0)) > 0:
		pads.start_deco()
		return
	pads.start_dough(cookie_kinds())


const TRAY_HELD := Transform3D(Basis(Vector3(0.522, 0, 0.252), Vector3(-0.110, 0.522, 0.227), Vector3(-0.227, -0.252, 0.470)), Vector3(-0.04, -0.005, 0.02))   ## as `_build_tray` holds it, near enough to ease from
const TRAY_AT := Vector3(-3.2, 0.875, -2.5)   ## Tilly's, in front of the baking set

## Tilly's tray (story_nights.gd): six lumps of dough on the baking tray.
static func dough_tray() -> Node3D:
	var o := Hands.clone_item("Item_bakingtray")
	for i in 6:
		var d := Hands.clone_item("Item_dough_choc")
		d.position = Vector3(TRAY_SPOTS[i][0], 0.006, TRAY_SPOTS[i][1])
		d.rotation.y = i * 1.9
		o.add_child(d)
	return o


## On the counter with it, by hand.
func _set_tray_down() -> void:
	if HandMove.running > 0:
		return
	var h := _hands()
	if h.held_key_now() != "tray":
		h.select_slot("tray")
		h.held_key = "~"
		h._process(0.0)
	var from := h.hand_at() * TRAY_HELD
	_n()["tray"] = "going"
	HandMove.go(h, dough_tray(), func(): return from, HandMove.world(func(): return global_transform * _tray_place()),
		{"at": Vector3(0.19, 0.0, 0.0), "along": Vector3.BACK, "in_hand": true, "out_t": 0.05, "move_t": 0.7, "was": h.hand_off(),
		"put": func():
			_n()["tray"] = "counter"
			Sfx.play("plate_serve", to_global(TRAY_AT))})


static func _tray_place() -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * 0.8), TRAY_AT)


var _tray: Node3D

## It stands there until you have cut the cookies.
func _show_tray() -> void:
	var on: bool = _n().get("tray") == "counter"
	if on and _tray == null:
		_tray = dough_tray()
		_tray.transform = _tray_place()
		add_child(_tray)
	elif not on and _tray != null:
		_tray.queue_free()
		_tray = null


## Cookies in the hands with no icing yet.
func _plain() -> int:
	var n := _n()
	var deco: Array = n.get("cookieDeco", [])
	return int(n.get("cookies", 0)) - deco.count(true)


func on_deco_done(D: Dictionary) -> void:
	var n := _n()
	var deco: Array = n.get("cookieDeco", [])
	deco.resize(int(n.get("cookies", 0)))
	for k in D.res.size():
		deco[D.todo[k]] = D.res[k] != "miss"
	n["cookieDeco"] = deco.map(func(v): return v == true)
	var iced: int = D.res.count("perfect") + D.res.count("good")
	if D.res.count("perfect") == D.res.size():
		note("BEAUTIFULLY ICED! %d cookies · guests tip more for these" % iced)
	elif iced > 0:
		note("ICED. %d of %d came out nicely" % [iced, D.res.size()])
	else:
		note("The icing went everywhere. Still tasty.")


func on_dough_done(D: Dictionary) -> void:
	var n := _n()
	var perf := 0
	var good := 0
	for q in D.placed:
		perf += 1 if q.grade == "perfect" else 0
		good += 1 if q.grade == "good" else 0
	var miss := 6 - perf - good
	n["dough"] = true
	if n.has("tray"):
		n["tray"] = "used"
	n["doughType"] = D.kinds[D.sel]
	n["doughMade"] = maxi(2, perf + good + miss / 2)
	n["doughPerf"] = perf
	var shapes := []   # the cut shapes, then the scraps rolled again into rounds
	for q in D.placed:
		if q.grade != "miss":
			shapes.append(q.get("shape", "round"))
	while shapes.size() < n.doughMade:
		shapes.append("round")
	n["doughShapes"] = shapes.slice(0, n.doughMade)
	Sfx.play("cookie_peel")
	var nm: String = COOKIE[n.doughType].pl
	if perf >= 5:
		note("PERFECT CUTS! %s neat %s · bake them on the hearth" % ["Six" if n.doughMade == 6 else str(n.doughMade), nm])
	elif miss == 0:
		note("NICELY CUT. %d %s on the tray" % [n.doughMade, nm])
	else:
		note("%s. The scraps were rolled again · %d %s" % ["A BIT RAGGED" if miss > 2 else "ONE TORN", n.doughMade, nm])
	note("A tray of %s. Bake them in the Dutch oven on the hearth." % nm)


# ---------------------------------------------------------------- the Dutch oven (1.0 case 'oven', takeCookies)

func oven_prompt() -> Array:
	var n := _n()
	if not GameState.has_up("cookies"):
		return []
	var st: String = n.get("oven", "empty")
	if st == "empty":
		return ["Slide the %s into the Dutch oven" % {"bread": "loaf", "pie": "pie"}.get(n.get("doughType", ""), "tray"), "", false] if n.get("dough") else ["The Dutch oven is empty", "Make dough at the counter", true]
	if st == "baking":
		if float(n.get("fire", 100.0)) < 25.0:
			return ["Too cold to bake", "Feed the fire", true]
		return ["Baking", "%d%%" % int(float(n.ovenT) * 100.0), true]
	var b := float(n.get("ovenB", 0.0))
	if int(n.get("cookies", 0)) > 0:
		return ["Your hands are full of cookies", "", true]
	var loaf := LOAVES.has(n.get("ovenType", ""))
	if loaf and (_hands_full() or not Treats.held().is_empty()):
		return ["Your hands are full", _full_why(), true]
	return ["Take out the %s" % ({"bread": "bread", "pie": "pie"}[n.ovenType] if loaf else "cookies"), "still pale" if b < 0.37 else ("golden: now!" if b <= 0.63 else ("getting dark" if b <= 1.0 else "burning!")), false]


func oven_pad_wanted() -> bool:
	var n := _n()
	var p := get_tree().get_first_node_in_group("player")
	if p == null or p._target != oven_use or not GameState.has_up("cookies"):
		return false
	return n.get("oven") == "ready" or (n.get("oven") == "baking" and float(n.get("ovenT", 0.0)) > 0.7 and float(n.get("fire", 100.0)) >= 25.0)


func _use_oven() -> void:
	var p := oven_prompt()
	if p.is_empty() or p[2]:
		return
	var n := _n()
	if n.get("oven", "empty") == "empty" and n.get("dough"):
		n["dough"] = false
		n["oven"] = "baking"
		n["ovenT"] = 0.0
		n["ovenB"] = 0.0
		n["ovenType"] = n.get("doughType", "choc")
		n["ovenMade"] = n.get("doughMade", 6)
		n["ovenPerf"] = n.get("doughPerf", 0)
		n["ovenShapes"] = n.get("doughShapes", [])
		n["ovenQ"] = n.get("doughQ", 0.0)
		Sfx.play("cookie_place")
		var it := "it" if LOAVES.has(n.ovenType) else "them"
		note("Into the Dutch oven. Keep the fire hot, and pull %s out when golden." % it)
	elif n.get("oven") == "ready":
		_take_cookies()


func _take_cookies() -> void:
	var n := _n()
	var b := float(n.get("ovenB", 0.0))
	var made := int(n.get("ovenMade", 6))
	var k: String = n.get("ovenType", "choc")
	if LOAVES.has(k):
		n["oven"] = "empty"
		n["ovenB"] = 0.0
		get_parent().get_node("Treats").baked(k, made, float(n.get("ovenQ", 0.0)), b)
		return
	var d := absf(b - 0.5)
	var nm: String = COOKIE[k].pl
	n["oven"] = "empty"
	Sfx.play("pick_metal")
	_chore("cookies")
	n["cookieType"] = k
	if b > 1.0:
		n["cookies"] = maxi(2, ceili(made / 2.0))
		n["cookieQ"] = "crisp"
		pads.art.burst(206, 24, "miss")
		note("A BIT CRISPY. The worst ones go to the birds · pull them sooner")
	elif d <= 0.13:
		n["cookies"] = made
		n["cookieQ"] = "perfect" if int(n.get("ovenPerf", 0)) >= 4 else "good"
		pads.art.burst(206, 80, "perfect")
		note(("GOLDEN AND PERFECT! %d %s · guests will love these" if n.cookieQ == "perfect" else "GOLDEN! %d warm %s") % [made, nm])
	elif d <= 0.3:
		n["cookies"] = made
		n["cookieQ"] = "good"
		pads.art.burst(206, 80, "good")
		note("NICELY BAKED. %d %s" % [made, nm])
	else:
		n["cookies"] = maxi(2, made - 1)
		n["cookieQ"] = "good"
		pads.art.burst(206, 80, "miss")
		note("%s. One crumbled · %d left" % ["A LITTLE PALE" if b < 0.5 else "A LITTLE DARK", n.cookies])
	n["ovenB"] = 0.0
	var shapes: Array = n.get("ovenShapes", [])
	shapes = shapes.slice(0, n.cookies)
	while shapes.size() < int(n.cookies):
		shapes.append("round")
	n["cookieShapes"] = shapes
	n["cookieDeco"] = []
	note("Warm %s! Share them with guests, ice them at the counter, or press F to eat one." % nm)


# ---------------------------------------------------------------- the supply chest (1.0 case 'chest')

func chest_prompt() -> Array:
	var n := _n()
	if n.get("blanket"):
		return ["Put the quilt back", "", false]
	if _hands_full():
		return ["Supply chest", "Your hands are full", true]
	var c = _cold_guest()
	return ["Take a quilt and scarf", ("for %s, who is freezing" % c.data.name) if c else "for a guest who comes in cold", false]


func _use_chest() -> void:
	var p := chest_prompt()
	if p[2]:
		return
	var n := _n()
	if n.get("blanket"):
		n["blanket"] = false
		note("You fold the quilt back into the chest.")
		return
	n["blanket"] = true
	var c = _cold_guest()
	note(("A quilt and a wool scarf. Bring them to %s." % c.data.name) if c else "A quilt and a wool scarf, for anyone who comes in frozen.")


# ---------------------------------------------------------------- the clock (1.0 updateNight, kettle and oven)

func _tick(dt: float) -> void:
	var n := _n()
	var fire := float(n.get("fire", 100.0))
	if n.get("oven") == "baking" and fire >= 25.0:
		n["ovenT"] = float(n.get("ovenT", 0.0)) + dt / 18.0
		if n.ovenT >= 1.0:
			n["oven"] = "ready"
			n["ovenB"] = 0.0
	if n.get("oven") == "ready" and fire >= 15.0:
		var was := float(n.get("ovenB", 0.0))
		n["ovenB"] = minf(1.4, was + dt / 11.0)   # about four golden seconds in an eleven-second bake
		if was < 0.37 and n.ovenB >= 0.37:
			var k: String = n.get("ovenType", "choc")
			note("Ding! %s golden. Take it out!" % LOAVES[k].it if LOAVES.has(k) else "Ding! The %s are golden. Take them out!" % COOKIE[k].pl)
	if n.get("kettle") == "heating" and fire >= 20.0:
		n["kheat"] = float(n.get("kheat", 0.0)) + dt / (8.0 if GameState.has_up("kettle2") else 16.0)
		if n.kheat >= 1.0:
			n["kettle"] = "ready"
			n["whistleT"] = 0.0
			note("The kettle is whistling. Cocoa time.")


# ---------------------------------------------------------------- guests: cocoa, a cookie, the quilt (1.0 giftAction)

static func cookie_fav(g) -> String:
	if g.data.get("kid", false):
		return "sugar"
	var h := 0
	for c in String(g.data.get("key", g.data.name)):
		h = (h * 31 + c.unicode_at(0)) & 0xFFFFFFFF
	return ["choc", "sugar", "snick", "ginger"][h % 4]


## The shape a guest loves, from their name (as `cookie_fav`, salted so it is not the same pick).
static func cookie_shape(g) -> String:
	var h := 7
	for c in String(g.data.get("key", g.data.name)):
		h = (h * 37 + c.unicode_at(0) + 11) & 0xFFFFFFFF
	return SHAPES[h % SHAPES.size()]


## Which cookie to hand over: the wanted shape (iced first), else an iced one, else the last. `plain_first` (eating one
## yourself) keeps the iced ones for guests.
static func pick_cookie(n: Dictionary, want: String, plain_first := false) -> int:
	var shapes: Array = n.get("cookieShapes", [])
	var deco: Array = n.get("cookieDeco", [])
	var cnt := int(n.get("cookies", 0))
	var best := cnt - 1
	var score := -1
	for i in cnt:
		var iced: bool = i < deco.size() and deco[i]
		var sc := (4 if i < shapes.size() and shapes[i] == want else 0) + ((0 if iced else 2) if plain_first else (1 if iced else 0))
		if sc > score:
			score = sc
			best = i
	return maxi(best, 0)


static func _take_cookie(n: Dictionary, i: int) -> void:
	n["cookies"] = int(n.cookies) - 1
	for k in ["cookieShapes", "cookieDeco"]:
		var a: Array = n.get(k, [])
		if i < a.size():
			a.remove_at(i)
		n[k] = a


func gift_prompt(g) -> Array:
	var n := _n()
	var h := _hands()
	if h == null or not (g.state == "sitting" or g.state == "fed"):
		return []
	var nm: String = g.data.name
	match h.held_key_now():
		"cup":
			if g.cocoa:
				return ["%s already has cocoa" % nm, "", true]
			return ["Give %s your cocoa" % nm, "they asked for some" if g.pending().has("cocoa") else "a little treat", false]
		"cookies":
			var ck: String = n.get("cookieType", "choc")
			if g.cookie:
				return ["%s already had a cookie" % nm, "", true]
			var want := cookie_shape(g)
			var has_want := (n.get("cookieShapes", []) as Array).has(want)
			return ["Give %s %s" % [nm, COOKIE[ck].a], ("their favourite! · " if cookie_fav(g) == ck else "") \
				+ ("they love %s! · " % SHAPE_A[want] if has_want else "") + "%d left" % int(n.cookies), false]
		"treat":
			return get_parent().get_node("Treats").gift_prompt(g)
		"blanket":
			if g.pending().has("cold") and not g.shawl:
				return ["Tuck the quilt around %s" % nm, "and the scarf", false]
			return ["%s is warm enough" % nm, "Find a guest who is freezing", true]
	return []


func give_cocoa(g) -> bool:
	var n := _n()
	if not n.get("cup") or not g.receive("cocoa", {"tier": n.get("cupQ", "ok")}):
		return false
	n["cup"] = false
	if n.get("goldMallow"):
		g.set_meta("goldMallow", true)
	n["goldMallow"] = false
	g.say(COCOA_LINES[0] + " " + (COCOA_LINES[1] if g.data.get("key", "") != "pip" else "Marmalade, look, it has marshmallows!"))
	return true


func give_cookie(g) -> bool:
	var n := _n()
	if int(n.get("cookies", 0)) <= 0:
		return false
	var ck: String = n.get("cookieType", "choc")
	var q: String = n.get("cookieQ", "good")
	var fav := cookie_fav(g) == ck
	var i := pick_cookie(n, cookie_shape(g))
	var shape: String = (n.get("cookieShapes", []) as Array)[i] if i < (n.get("cookieShapes", []) as Array).size() else "round"
	var iced: bool = i < (n.get("cookieDeco", []) as Array).size() and n.cookieDeco[i]
	var loved := shape == cookie_shape(g)
	var tip := (2 if fav else 0) + (1 if q == "perfect" else 0) - (1 if q == "crisp" else 0) + (1 if loved else 0) + (1 if iced else 0)
	if not g.receive("cookie", {"tip": tip}):
		return false
	_take_cookie(n, i)
	g.say(SHAPE_LINES[shape] if loved and not fav else (ICED_LINES.pick_random() if iced and not fav else \
		(COOKIE_FAV[ck].pick_random() if fav else (COOKIE_CRISP.pick_random() if q == "crisp" else COOKIE_LINES.pick_random()))))
	return true


func give_blanket(g) -> bool:
	if not _n().get("blanket") or not g.receive("blanket"):
		return false
	_n()["blanket"] = false
	g.say(BLANKET_LINES.pick_random())
	return true


func _gift(g) -> void:
	match _hands().held_key_now() if _hands() else "":
		"cup":
			give_cocoa(g)
		"cookies":
			give_cookie(g)
		"treat":
			get_parent().get_node("Treats").give(g)
		"blanket":
			give_blanket(g)


func _guest_usables() -> void:
	for g in get_tree().get_nodes_in_group("guests"):
		if g is Node3D and "state" in g and not g.has_meta("cocoa_use"):
			var u := Usable.new()
			u.radius = 2.4
			u.pick_radius = 0.5
			u.pick_height = 1.1
			u.label = func():
				var p := gift_prompt(g)
				return _fmt(p) if not p.is_empty() else ""
			u.used.connect(func(_p): _gift(g))
			g.add_child(u)
			g.set_meta("cocoa_use", u)


# ---------------------------------------------------------------- F: a cookie or a sip of cocoa (1.0 drinkSoup)

func eat_cookie() -> bool:
	var n := _n()
	if int(n.get("cookies", 0)) <= 0:
		return false
	_take_cookie(n, pick_cookie(n, "", true))
	Sfx.play("eat_crunch")
	n["body"] = minf(100.0, float(n.get("body", 75.0)) + 15.0)
	note(("Still warm. %d left." % n.cookies) if n.cookies > 0 else "The last cookie. Worth it.")
	return true


func sip_cocoa() -> bool:
	var n := _n()
	if not n.get("cup"):
		return false
	n["cup"] = false
	Sfx.play("eat_drink")
	n["body"] = minf(100.0, float(n.get("body", 75.0)) + {"deluxe": 60.0, "perfect": 50.0, "half": 22.0}.get(n.get("cupQ", "ok"), 40.0))
	n["cozy"] = 90.0
	n["drankCocoa"] = true
	_chore("cocoa")
	note("Sweet, hot, a little marshmallowy. You stay toasty for a while.")
	return true


func _unhandled_input(e: InputEvent) -> void:
	if GameState.ui_open or Hands.cat_in_arms() or not (e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F):
		return
	var n := _n()
	var h := _hands()
	var held := h.held_key_now() if h else ""
	var done := false
	if held == "food":
		return   # town_food.gd eats that
	if held == "cookies":
		done = eat_cookie()
	elif held == "cup":
		done = sip_cocoa()
	elif n.get("bowl"):
		return   # cooking.gd drinks the bowl
	elif int(n.get("cookies", 0)) > 0 and not n.get("cup"):
		done = eat_cookie()
	elif n.get("cup"):
		done = sip_cocoa()
	if done:
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- what you hold (1.0 buildHeld 'mug', 'blanket', 'tray', 'cookies')

static func _eul(x: float, y: float, z: float) -> Basis:
	return Basis.from_euler(Vector3(x, y, z), EULER_ORDER_XYZ)


func _arms(g: Node3D, hands: Hands, spec_r: Dictionary, spec_l := {}) -> void:
	var a := hands._make_arm(spec_r, false)
	if a:
		g.add_child(a)
	if not spec_l.is_empty():
		var b := hands._make_arm(spec_l, true)
		if b:
			g.add_child(b)


func _build_mug(hands: Hands) -> Node3D:
	var g := Node3D.new()
	var o := Hands.clone_item("Item_mug")
	if o == null:
		return null
	o.scale = Vector3.ONE * 1.35
	o.position = Vector3(-0.06, -0.02, 0.06)
	o.rotation.y = 0.18   # handle to the right, across your forearm
	g.add_child(o)
	# 1.0 SEATS_FP.mug: the hold is worked out from the handle, so the fingers go through it
	var spec := hands._seat_spec(g, g, {"part": "MugHandle", "upright": true, "body": "MugBody", "scale": 1.45,
		"armDir": Vector3(0.62, -0.5, 0.6), "backDir": Vector3(1, 0.15, -0.55)})
	var arm := hands._make_arm(spec, false) if not spec.is_empty() else null
	if arm:
		g.add_child(arm)
	g.position = Hands.MUG_LOW
	g.rotation.x = Hands.MUG_TIP
	_built["cup"] = "mug"
	return g


func _build_blanket(hands: Hands) -> Node3D:
	var g := Node3D.new()
	var q := Hands.clone_item("Item_quiltbundle")
	if q == null:
		return null
	q.scale = Vector3.ONE * 0.62
	q.position = Vector3(-0.06, -0.04, 0.02)
	q.basis = _eul(0.5, -0.5, 0.05) * Basis.from_scale(q.scale)
	g.add_child(q)
	_arms(g, hands, {"at": Vector3(0.07, -0.05, 0.05), "dir": Vector3(0.45, -0.3, 1), "roll": 3.44, "pose": "flat"},
		{"at": Vector3(-0.16, -0.04, 0), "dir": Vector3(-0.4, -0.3, 1), "roll": 2.84, "pose": "flat"})
	g.position = Vector3(-0.03, 0.08, 0)   # 1.0's numbers left the fold under the screen edge here: only a strip showed, the hands looked empty
	_built["blanket"] = "quilt"
	return g


func _build_tray(hands: Hands) -> Node3D:
	var n := _n()
	var g := Node3D.new()
	var o := Node3D.new()
	g.add_child(o)
	var k: String = n.get("doughType", "choc")
	if k != "pie":   # it has its own dish
		var tray := Hands.clone_item("Item_bakingtray")
		if tray == null:
			return null
		o.add_child(tray)
	if LOAVES.has(k):
		var l := Hands.clone_item("Treat_raw" + ("loaf" if k == "bread" else "pie"))
		l.position.y = 0.006
		o.add_child(l)
	var loose := []
	for i in 0 if LOAVES.has(k) else mini(int(n.get("doughMade", 6)), 6):
		var d := Hands.clone_item("Item_dough_" + k)
		if d:
			d.position = Vector3(TRAY_SPOTS[i][0], 0.006, TRAY_SPOTS[i][1])
			d.rotation.y = i * 1.9
			o.add_child(d)
			loose.append(d)
	Loose.fill(o, loose, {"give": 0.007, "grip": 1.6, "ranks": [0.7, 0.9, 0.8, 1.0, 0.75, 0.95]})   # raw dough sticks
	o.scale = Vector3.ONE * 0.58
	o.position = Vector3(-0.04, -0.005, 0.02)
	o.rotation = Vector3(0.45, -0.45, 0)   # tipped toward you so you can see the dough
	_arms(g, hands, {"at": Vector3(0.09, -0.035, 0.04), "dir": Vector3(0.45, -0.3, 1), "roll": 3.44, "pose": "flat"},
		{"at": Vector3(-0.13, -0.03, 0), "dir": Vector3(-0.4, -0.3, 1), "roll": 2.84, "pose": "flat"})
	_built["dough"] = "%s|%s" % [k, n.get("doughMade", 6)]
	return g


func _build_cookies(hands: Hands) -> Node3D:
	var n := _n()
	var g := Node3D.new()
	var o := Node3D.new()
	g.add_child(o)
	var plate := Hands.clone_item("Item_cookieplate")
	if plate == null:
		return null
	o.add_child(plate)
	var k: String = n.get("cookieType", "choc")
	var crisp: bool = n.get("cookieQ", "good") == "crisp"
	var loose := []
	for i in mini(int(n.get("cookies", 0)), PLATE_SPOTS.size()):   # a loose pile: four flat on the plate, the rest leaning on top
		var s: Array = PLATE_SPOTS[i]
		var c := Hands.clone_item("Item_cookie_" + k)
		if c == null:
			continue
		c.position = Vector3(s[0], s[1], s[2])
		c.basis = _eul(s[3], i * 2.3, s[3] * 0.6)
		if crisp:
			_burn(c)
		o.add_child(c)
		loose.append(c)
	Loose.fill(o, loose, {"give": 0.02, "grip": 0.5, "ranks": [0.6, 0.55, 0.62, 0.58, 0.85, 1.0], "knock": "cookie_place"})   # the ones on top slide the farthest
	o.scale = Vector3.ONE * 0.6
	o.position = Vector3(-0.04, 0.0, 0.03)
	o.rotation = Vector3(0.5, -0.4, 0)
	_arms(g, hands, {"at": Vector3(0.04, -0.035, 0.07), "dir": Vector3(0.35, -0.35, 1), "roll": 3.39, "pose": "flat"})
	_built["cookies"] = _cookie_sig()
	return g


func _burn(c: Node3D) -> void:
	for m in c.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i)
			if mat is BaseMaterial3D and (mat.resource_name.begins_with("Cookie") or mi.name.begins_with("Cookie")):
				var b := mat.duplicate() as BaseMaterial3D
				b.albedo_color = Color(b.albedo_color.r * 0.58 * 1.06, b.albedo_color.g * 0.58, b.albedo_color.b * 0.58)
				mi.set_surface_override_material(i, b)


func _cookie_sig() -> String:
	var n := _n()
	return "%s|%s|%s" % [n.get("cookieType", "choc"), n.get("cookies", 0), n.get("cookieQ", "good")]


## A held model is built once; when what it shows changes (more or fewer cookies, a new tray) rebuild it.
func _refresh_held() -> void:
	var h := _hands()
	if h == null or not _built.has(h.held_key):
		return
	var n := _n()
	var now: String = _cookie_sig() if h.held_key == "cookies" else ("%s|%s" % [n.get("doughType", "choc"), n.get("doughMade", 6)] if h.held_key == "dough" else _built[h.held_key])
	if now != _built[h.held_key]:
		h.held_key = "~"   # Hands._process sees a different key and builds again


func _process(dt: float) -> void:
	_tick(dt)
	_guest_usables()
	_refresh_held()
	_show_tray()


# ---------------------------------------------------------------- dev: screenshots

## `godot --path godot -- --inn --cocoa-shots <dir>`: the mug, the quilt, the tray, the cookies in the mittens, and the pads.
func _shots(dir: String) -> void:
	await get_tree().create_timer(2.0).timeout
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var n := _n()
	var snap := func(file: String, at: Vector3, yaw: float, pitch: float) -> void:
		p.global_position = to_global(at)
		p.rotation.y = yaw
		p.cam.rotation.x = pitch
		for i in 40:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(file))
	GameState.g["up"] = GameState.g.get("up", {}).merged({"cookies": 1, "sugarcookie": 1, "gingerbread": 1, "snickerdoodle": 1})
	get_parent().dress.refresh()
	n["fire"] = 70.0
	n["handsFree"] = false
	n["kettle"] = "ready"
	await snap.call("cocoa_kettle.png", Vector3(-0.9, 0.1, -1.2), 0.0, -0.55)
	n["cup"] = true
	n["cupQ"] = "perfect"
	n["sel"] = "cup"
	await snap.call("cocoa_mug.png", Vector3(-0.9, 0.1, -0.6), 0.0, -0.15)
	n["cup"] = false
	n["blanket"] = true
	n["sel"] = "blanket"
	await snap.call("cocoa_quilt.png", Vector3(0.4, 0.1, 1.8), PI, -0.15)
	n["blanket"] = false
	n["dough"] = true
	n["doughType"] = "ginger"
	n["doughMade"] = 6
	n["sel"] = "dough"
	await snap.call("cocoa_tray.png", Vector3(-2.2, 0.1, 0.5), PI / 2, -0.15)
	n["dough"] = false
	n["cookies"] = 6
	n["cookieType"] = "choc"
	n["cookieQ"] = "good"
	n["sel"] = "cookies"
	await snap.call("cocoa_cookies.png", Vector3(-2.2, 0.1, 0.5), PI / 2, -0.15)
	n["cookies"] = 0
	n["handsFree"] = true
	n["oven"] = "ready"
	n["ovenType"] = "sugar"
	n["ovenB"] = 0.5
	await snap.call("cocoa_oven.png", Vector3(1.0, 0.1, -1.3), 0.0, -0.8)
	pads.start_pour(false)
	pads.pour.sim.set_fill(0.4)
	pads.pour.hold = true
	await snap.call("cocoa_pour.png", Vector3(-0.9, 0.1, -1.2), 0.0, -0.55)
	pads.pour = {}
	pads.start_drop(false)
	pads.drop.fall.append({"x": 40.0, "y": 25.0, "vy": 0.0, "vx": 0.0, "gold": false, "done": false, "in": false, "off": 0.0})
	await snap.call("cocoa_drop.png", Vector3(-0.9, 0.1, -1.2), 0.0, -0.55)
	pads.drop = {}
	pads.start_dough(Cocoa.cookie_kinds())
	pads.dough.phase = "cut"
	pads.dough.grid.fill(1.0)
	for i in 3:
		pads.dough.shape = i
		pads.dough_cut(Vector2(60 + i * 52, 70))
	await snap.call("cocoa_dough.png", Vector3(-3.0, 0.1, -1.7), 0.0, -0.6)
	get_tree().quit()
