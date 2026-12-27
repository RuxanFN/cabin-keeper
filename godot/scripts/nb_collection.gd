class_name NbCollection
extends RefCounted
## The notebook's Collection section (2.0): how far along everything the save tracks is, the keeper's own numbers, a star map
## for each of Ada's constellations, and what guests left behind. It only reads `g`; a new thing to collect is a new row in `rows()`.

const D := preload("res://data/guests_data.gd")
const SD := preload("res://data/story_data.gd")
const QD := preload("res://data/quests_data.gd")
const SHOP := preload("res://scripts/shop.gd")
const STARS_PER_PAGE := 2
const ON_SHELF := " goes on the visitors' shelf."


static func pages() -> Array:
	var P := [{"kind": "coll"}, {"kind": "numbers"}]
	for i in range(0, Scope.CONSTS.size(), STARS_PER_PAGE):
		P.append({"kind": "stars", "from": i})
	P.append_array([{"kind": "gifts"}, {"kind": "shelf"}, {"kind": "keeps"}])
	for p in P:
		p["tab"] = 7
	return P


## [what, how many you have, how many there are (0: no end to it)], in the order of the page.
static func rows() -> Array:
	var g: Dictionary = GameState.g
	var caught: Dictionary = g.get("fish", {}).get("caught", {})
	var quests: Dictionary = g.get("quests", {})
	var prizes: Dictionary = g.get("prizes", {})
	var R := NbContent.roster()
	var stock: Array = SHOP.STOCK.arcade
	return [
		["Guests met", R.filter(func(r): return NbContent.log_met(r.key)).size(), R.size()],
		["Friends made", QD.QUESTS.keys().filter(func(k): return quests.get(k, {}).get("st", "") == "done").size(), NbContent.friends_total()],
		["Recipes", Recipes.unlocked_recipes().size(), Recipes.RECIPES.size()],
		["Fish", FishData.ORDER.filter(func(k): return int(caught.get(k, 0)) > 0).size(), FishData.ORDER.size()],
		["Gems", GemData.ORDER.filter(func(k): return int(GemData.book().found.get(k, 0)) > 0).size(), GemData.ORDER.size()],
		["Stars", Scope.found_count(), Scope.CONSTS.size()],
		["Gifts", gifts().filter(func(x): return x[1]).size(), gifts().size()],
		["Visitors' shelf", shelf().filter(func(x): return x[1]).size(), shelf().size()],
		["Arcade prizes", stock.filter(func(s): return int(prizes.get(s.id, 0)) > 0).size(), stock.size()],
		["Keepsakes", g.get("keepsakes", []).size(), 0],
		["Postcards", g.get("postcards", []).size(), 0],
		["Photos", g.get("photos", []).size(), 0],
	]


## The regulars' gifts: [name, have it, who from].
static func gifts() -> Array:
	return D.TRAVELERS.map(func(t): return [t.gift.name, bool(GameState.g.get("gifts", {}).get(t.gift.id, false)), t.name if NbContent.log_met(t.key) else ""])


## The visitors' shelf, by its own order: [what, have it, who from].
static func shelf() -> Array:
	var got: Dictionary = GameState.g.get("visitGifts", {})
	return SD.SHELF_ORDER.map(func(k):
		var who := MailCarrier.NAME if k == "mailman" else ""
		var what := ""
		for d in SD.SPECIALS:
			if d.key == k:
				who = d.name
				what = String(d.get("gift", {}).get("toast", ""))
		what = what.trim_suffix(ON_SHELF) if what.ends_with(ON_SHELF) else "A little post box" if k == "mailman" else "A gift from " + who
		return [what, got.has(k), who if NbContent.log_met(k) else ""])


static func numbers() -> Array:
	var g: Dictionary = GameState.g
	var fish: Dictionary = g.get("fish", {})
	var h := float(g.get("playtime", 0.0)) / 3600.0
	return [["Nights at the inn", str(maxi(0, int(g.get("night", 1)) - 1))],
		["Guests looked after", str(int(g.get("guestsServed", 0)))],
		["Stars, on average", "%.1f of 5" % (float(g.starSum) / int(g.ratings)) if int(g.get("ratings", 0)) else "none yet"],
		["Wishes granted", str(int(g.get("needsMet", 0)))],
		["Coins earned", str(int(g.get("earned", 0)))],
		["Fish landed", str(int(fish.get("total", 0)))],
		["Stones mined", str(int(GemData.book().total))],
		["Sold to Halvard", str(int(fish.get("sold", 0)))],
		["%s petted" % g.get("catName", "Biscuit"), str(int(g.get("petted", 0)))],
		["Cold plunges", str(int(g.get("plunges", 0)))],
		["Porch visitors fed", str(int(g.get("porchFed", 0)))],
		["Hours by the fire", "%.1f" % h]]


# ---------------------------------------------------------------- the pages

static func draw(p: NbPage, x: NbInk) -> void:
	match p.page.kind:
		"coll":
			_overview(p, x)
		"numbers":
			_numbers(p, x)
		"stars":
			_stars(p, x)
		"gifts":
			_list(p, x, "Gifts", "From the regulars, for the cabin.", gifts())
		"shelf":
			_list(p, x, "Visitors' shelf", "Special visitors leave one each.", shelf())
		"keeps":
			_keepsakes(p, x)


static func _overview(p: NbPage, x: NbInk) -> void:
	var m := NbInk.margins(p.side)
	x.title("Collection", p.side)
	var R := rows()
	var have := 0
	var all := 0
	for i in R.size():
		var r: Array = R[i]
		var y := NbInk.rule(i)
		x.text(r[0], m.x, y, NbInk.FS.body * 0.9, NbInk.INK, true)
		if r[2] == 0:
			x.text(str(r[1]), m.y, y, NbInk.FS.body * 0.9, NbInk.PENCIL, false, 2)
			continue
		have += r[1]
		all += r[2]
		x.text("%d of %d" % [r[1], r[2]], m.y - (34.0 if r[1] >= r[2] else 0.0), y, NbInk.FS.small, NbInk.PENCIL, false, 2)
		if r[1] >= r[2]:
			x.tick(m.y - 14, y - 10, 1.0, 0.62)
		var bar := Rect2(m.x + 262, y - 22, 172, 18)   # a pencilled bar, inked in as far as you are
		var k := clampf(float(r[1]) / r[2], 0.0, 1.0)
		if k > 0.0:
			p.draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), Color("C98B4A") if k < 1.0 else Color("7E9A5B"))
		var w := (NbInk.wob(r[0]) - 0.5) * 3.0
		x.poly(PackedVector2Array([bar.position, Vector2(bar.end.x, bar.position.y + w), bar.end, Vector2(bar.position.x, bar.end.y - w), bar.position]), NbInk.INK, 2.5)
	x.text("%d%% of it all" % floori(100.0 * have / maxi(1, all)), m.x, NbInk.rule(R.size() + 1), NbInk.FS.head, NbInk.BROWN, true)


static func _numbers(p: NbPage, x: NbInk) -> void:
	var m := NbInk.margins(p.side)
	x.title("By the numbers", p.side)
	var L := numbers()
	for i in L.size():
		x.text(L[i][0], m.x, NbInk.rule(i), NbInk.FS.body * 0.86, NbInk.INK)
		x.text(L[i][1], m.y, NbInk.rule(i), NbInk.FS.body * 0.86, NbInk.BROWN, true, 2)


## A star map glued to the page: night-blue paper, the stars, and the lines once you have found it.
static func _stars(p: NbPage, x: NbInk) -> void:
	var m := NbInk.margins(p.side)
	x.title("Stars", p.side, "%d of %d found" % [Scope.found_count(), Scope.CONSTS.size()])
	for i in STARS_PER_PAGE:
		var C: Dictionary = Scope.CONSTS[int(p.page.from) + i]
		var known := Scope.found(C.key)
		var row := i * 6
		var box := Rect2(m.x + 4, NbInk.rule(row) - 44, 214, 214)
		p.draw_rect(Rect2(box.position + Vector2(4, 5), box.size), Color(60 / 255.0, 40 / 255.0, 20 / 255.0, 0.17))
		p.draw_rect(box, Color("24335C") if known else Color("8C93A6"))
		var lo := Vector2(INF, INF)
		var hi := -lo
		for q in C.pts:
			lo = lo.min(Vector2(q[0], q[1]))
			hi = hi.max(Vector2(q[0], q[1]))
		var k := 150.0 / maxf(hi.x - lo.x, hi.y - lo.y)
		var at := func(q: Array) -> Vector2: return box.get_center() + Vector2(q[0] - (lo.x + hi.x) / 2.0, (lo.y + hi.y) / 2.0 - q[1]) * k
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(C.key)
		for j in 26:   # the faint ones behind
			var s := Vector2(rng.randf(), rng.randf())
			p.draw_rect(Rect2((box.position + Vector2(8, 8) + s * (box.size - Vector2(20, 20))).round(), Vector2(3, 3)), Color(1, 1, 1, 0.35))
		if known:
			for l in C.ln:
				x.line(at.call(C.pts[l[0]]), at.call(C.pts[l[1]]), Color(1.0, 0.9, 0.62, 0.75), 2.5)
			for q in C.pts:
				p.draw_circle(at.call(q), 5.5, Color("FFF3CF"))
		else:
			x.text("?", box.get_center().x, box.get_center().y + 34, 96, Color(1, 1, 1, 0.55), true, 1)
		var tx := box.end.x + 24
		x.text(C.name if known else "???", tx, NbInk.rule(row), _fit(C.name, m.y - tx, NbInk.FS.head), NbInk.BROWN if known else Color(0.29, 0.17, 0.11, 0.6), true)
		var words: String = C.story if known else "Not found yet. It shows on a clear night, through a telescope."
		var lines := x.wraps(words, m.y - tx, NbInk.FS.small * 0.92)
		for j in lines.size():   # past the map's foot the writing would still have the right-hand column to itself
			x.text(lines[j], tx, NbInk.rule(row + 1) + j * 34.0 - 12.0, NbInk.FS.small * 0.92, NbInk.INK if known else NbInk.PENCIL)
		if known:
			x.text("Night %d" % int(GameState.g.consts[C.key]), box.position.x, NbInk.rule(row + 4) - 6, NbInk.FS.small * 0.9, NbInk.PENCIL)


## The biggest size up to `fs` that `s` fits `w` in.
static func _fit(s: String, w: float, fs: float) -> float:
	while fs > 22 and NbInk.tw(s, fs, true) > w:
		fs -= 1
	return fs


static func _list(p: NbPage, x: NbInk, title: String, under: String, L: Array) -> void:
	var m := NbInk.margins(p.side)
	x.title(title, p.side, "%d of %d" % [L.filter(func(e): return e[1]).size(), L.size()])
	x.pencil(under, m.x, m.y, 0)
	for i in L.size():
		var y := NbInk.rule(i + 2)
		x.box(m.x + 16, y - 11, 11, title + str(i))
		if L[i][1]:
			x.tick(m.x + 18, y - 11, 1.0)
		var words: String = L[i][0] if L[i][1] else "Something from " + L[i][2] if L[i][2] != "" else "?"
		x.text(words, m.x + 50, y, _fit(words, m.y - m.x - 50, NbInk.FS.body * 0.86), NbInk.INK if L[i][1] else NbInk.PENCIL, bool(L[i][1]))


static func _keepsakes(p: NbPage, x: NbInk) -> void:
	var m := NbInk.margins(p.side)
	x.title("Keepsakes", p.side)
	var ks: Array = GameState.g.get("keepsakes", [])
	if ks.is_empty():
		x.pencil("Nothing on the mantel yet but Biscuit's mouse. Guests who leave happy sometimes leave something behind.".replace("Biscuit", String(GameState.g.get("catName", "Biscuit"))), m.x, m.y, 0)
		x.snowflake(NbInk.W / 2.0, NbInk.H / 2.0 + 60, 60)
		return
	for i in mini(6, ks.size()):
		var k: Dictionary = ks[ks.size() - 1 - i]   # the newest first
		var nm := String(SD.KEEPSAKES.get(k.kind, k.kind))
		nm = nm[0].to_upper() + nm.substr(1)
		x.text(nm, m.x, NbInk.rule(i * 2), _fit(nm, m.y - m.x, NbInk.FS.body * 0.9), NbInk.INK, true)
		x.text("From %s, night %d" % [k.get("from", "a guest"), int(k.get("night", 1))], m.x + 20, NbInk.rule(i * 2 + 1), NbInk.FS.small, NbInk.PENCIL)
	if ks.size() > 6:
		x.text("and %d more on the mantel" % (ks.size() - 6), m.x, NbInk.rule(12), NbInk.FS.small, NbInk.PENCIL)
