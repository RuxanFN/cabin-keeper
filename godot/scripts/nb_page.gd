class_name NbPage
extends Control
## One page of the journal drawn onto a CanvasItem. Lives in a SubViewport whose texture is the page mesh's paper;
## `paint(page, side)` stores what to draw and redraws. The paper under it is NbPaper. A page is a scrapbook's: a photo
## (NbPortraits) or an icon of the thing itself and as few words as will do. Coordinates are page pixels (768 x 1076).
## Clickable buttons are reported in `buttons` (page pixels).

var page := {}
var side := 0
var nb: Notebook                 ## state: born, anim, ticks, portraits, sell arm
var buttons: Array = []          ## [{rect, act}] of the last draw (1.0 NB.btns)
var live := true                 ## the turning sheet's faces do not take clicks
static var draws := {}           ## page kind -> how many times it has been drawn (the check reads it)


func _init(s := 0, owner_nb: Notebook = null) -> void:
	side = s
	nb = owner_nb
	size = Vector2(NbInk.W, NbInk.H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func paint(p: Dictionary, sd: int) -> void:
	page = p
	side = sd
	queue_redraw()


func _draw() -> void:
	buttons = []
	if page.is_empty():
		return
	var x := NbInk.new(self)
	var m := NbInk.margins(side)
	draws[page.kind] = int(draws.get(page.kind, 0)) + 1
	match page.kind:
		"jobs":
			_jobs(x, m.x, m.y)
		"guests":
			_guests(x, m.x, m.y)
		"cooking":
			_cooking(x, m.x, m.y)
		"menu":
			_menu(x, m.x, m.y)
		"recipe":
			_recipe(x, page.k, m.x, m.y)
		"cookies":
			_cookies(x, m.x, m.y)
		"cocoa":
			_cocoa(x, m.x, m.y)
		"treats":
			_treats(x, m.x, m.y)
		"pantry":
			_pantry(x, m.x, m.y)
		"notes":
			_notes(x, m.x, m.y)
		"controls":
			_controls(x, m.x, m.y)
		"log":
			_log(x, m.x, m.y)
		"quests":
			_quests(x, m.x, m.y)
		"ski":
			_ski(x, m.x, m.y)
		"fish":
			_fish(x, m.x, m.y)
		"album":
			_album(x, m.x, m.y)
		"coll", "numbers", "stars", "gifts", "shelf", "keeps":
			NbCollection.draw(self, x)
	x.text(str(page.get("n", "")), m.y if side == 1 else m.x, NbInk.H - 34, 28, NbInk.PENCIL, false, 2 if side == 1 else 0)


# ---------------------------------------------------------------- photos

## A little photo glued in: cream border, soft shadow, a strip of tape; the `tex` inside, or a dashed "?" frame.
func _photo(x: NbInk, center: Vector2, sz: Vector2, rot: float, tex: Texture2D, known: bool, tint_a: Color, tint_b: Color, tape: float, qsize: int) -> void:
	draw_set_transform(center, rot)
	var r := Rect2(-sz / 2, sz)
	if known:
		draw_rect(Rect2(r.position + Vector2(4, 5), sz), Color(0.2, 0.18, 0.14, 0.3))
		draw_rect(r, Color("FBF4E4"))
		var inset := 8.0 if sz.x < 200 and sz.y > 150 else 7.0
		var inner := r.grow(-inset)
		draw_polygon(PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]),
			PackedColorArray([tint_a, tint_a, tint_b, tint_b]))
		if tex:
			draw_texture_rect(tex, inner, false)
		draw_rect(Rect2(-tape / 2, -sz.y / 2 - 9, tape, 20), Color(235 / 255.0, 225 / 255.0, 190 / 255.0, 0.75))
	else:
		var k := NbInk.FAINT
		draw_dashed_line(r.position, Vector2(r.end.x, r.position.y), k, 2.5, 9.0)
		draw_dashed_line(Vector2(r.end.x, r.position.y), r.end, k, 2.5, 9.0)
		draw_dashed_line(r.end, Vector2(r.position.x, r.end.y), k, 2.5, 9.0)
		draw_dashed_line(Vector2(r.position.x, r.end.y), r.position, k, 2.5, 9.0)
		x.text("?", 0, qsize * 0.36, qsize, NbInk.FAINT, true, 1)
	draw_set_transform(Vector2.ZERO)


## Someone's photo (a roster entry or a guest's own data); null is the empty place kept for them.
func who(x: NbInk, r, center: Vector2, h: float) -> void:
	_photo(x, center, Vector2(h * 0.75, h), (NbInk.wob(str(center)) - 0.5) * 0.06, nb.portrait(r) if nb and r != null else null, r != null,
		Color("D9C6A2"), Color("B79F7A"), h * 0.28, int(h * 0.5))


## An empty page: an icon in the middle and a line under it.
func _blank(x: NbInk, icon: String, words: String, left: float, right: float) -> void:
	x.icon(icon, (left + right) / 2, 440, 200, true)
	var y := 640.0
	for l in x.wraps(words, right - left, NbInk.FS.body):
		x.text(l, (left + right) / 2, y, NbInk.FS.body, NbInk.PENCIL, false, 1)
		y += 56


# ---------------------------------------------------------------- tonight

## A job or a wish with its box: ticked, crossed out, or still to do. New lines fade in. Returns the next baseline.
func _check(x: NbInk, e: Dictionary, left: float, y: float, right: float, fs: float) -> float:
	var now := float(Time.get_ticks_msec())
	var born: float = float(nb.born.get(e.key, 0.0)) if nb else 0.0
	var an: float = float(nb.anim.get(e.key, 0.0)) if nb else 0.0
	var ticked: bool = GameState.n.get("nbTicks", {}).has(e.key)
	var failed: bool = e.get("state", "") == "failed"
	x.alpha = clampf((now - born) / 450.0, 0.0, 1.0) if born > 0.0 else 1.0
	var bx := left + 14
	var tx := left + 48
	var by := y - fs * 0.3
	x.box(bx, by, 12, e.key)
	var L := x.wraps(e.text, right - tx, fs)
	var k2: float = 0.0 if not (ticked or failed) else clampf((now - an - 300.0) / 420.0, 0.0, 1.0) if an > 0.0 else 1.0
	if ticked:
		x.tick(bx + 2, by, clampf((now - an) / 380.0, 0.0, 1.0) if an > 0.0 else 1.0)
	elif failed:
		x.line(Vector2(bx - 9, by - 9), Vector2(bx + 9, by + 9), NbInk.RED, 4)
		x.line(Vector2(bx + 9, by - 9), Vector2(bx - 9, by + 9), NbInk.RED, 4)
	for l in L:
		x.text(l, tx, y, fs, Color(NbInk.PENCIL, 0.75) if ticked or failed else NbInk.INK)
		if k2 > 0.0:
			x.line(Vector2(tx - 4, y - fs * 0.28), Vector2(tx + (NbInk.tw(l, fs) + 6) * k2, y - fs * 0.32), NbInk.PENCIL, 3)
		y += fs * 1.2
	x.alpha = 1.0
	return y


func _jobs(x: NbInk, left: float, right: float) -> void:
	x.title("Night %d" % GameState.g.night, side, NbContent.storm_word())
	var y := 420.0
	for e in NbContent.jobs():
		match e.kind:
			"next":   # what to do now, in its own ring of pencil at the top
				var L := x.wraps(e.text, right - left - 56, NbInk.FS.head, true).slice(0, 2)
				var box := Rect2(left - 4, 172, right - left + 8, 176)
				for i in 2:   # gone round twice, like a thing you mean to remember
					var o := Vector2(3, 4) * i
					var r := StyleBoxFlat.new()
					r.draw_center = false
					r.border_color = Color(NbInk.PENCIL, 0.75 - i * 0.35)
					r.set_border_width_all(3)
					r.set_corner_radius_all(26 + i * 8)
					draw_style_box(r, Rect2(box.position + o, box.size - o))
				x.text("Next", left + 24, 214, NbInk.FS.small, NbInk.RED, true)
				for i in L.size():
					x.text(L[i], left + 24, (290 if L.size() == 1 else 268) + i * 56, NbInk.FS.head, NbInk.BROWN, true)
			"task":
				y = _check(x, e, left, y, right, NbInk.FS.body) + 13
			"extra":
				x.line(Vector2(left, y - 28), Vector2(right, y - 32), NbInk.FAINT, 2)
				x.text("Extra", left, y + 24, NbInk.FS.small, NbInk.RED, true)
				x.text("+%d coins" % e.coins, right, y + 24, NbInk.FS.small, NbInk.PENCIL, false, 2)
				_check(x, e, left, y + 76, right, NbInk.FS.small + 2)


func _guests(x: NbInk, left: float, right: float) -> void:
	var L := NbContent.guest_rows()
	var road := NbContent._all().filter(func(g): return g.state == "none").size()
	x.title("Guests", side, "%d on the road" % road if road else "")
	if L.is_empty():
		_blank(x, "lantern" if GameState.n.get("open", false) else "house", "No guests yet." if GameState.n.get("open", false) else "The sign says Closed.", left, right)
		return
	var h := minf(280.0, 860.0 / L.size())   # a full house gets smaller photos and smaller writing
	for i in L.size():
		var e: Dictionary = L[i]
		var top := 164.0 + i * h
		var k := minf(1.0, (h - 16) / (62.0 + 46.0 * maxi(1, e.wishes.size())))
		var pw := (h - 40) * 0.75
		who(x, NbContent._all()[e.who].data, Vector2(left + pw / 2, top + (h - 16) / 2), h - 40)
		var tx := left + pw + 24
		var y := top + 46 * k
		x.text(e.name, tx, y, NbInk.FS.head * k, NbInk.BROWN, true)
		if e.state != "" and tx + NbInk.tw(e.name, NbInk.FS.head * k, true) + NbInk.tw(e.state, NbInk.FS.small * k) + 16 < right:
			x.text(e.state, right, y, NbInk.FS.small * k, NbInk.PENCIL, false, 2)
		y += 54 * k
		for v in e.wishes:
			y = _check(x, v, tx, y, right, (NbInk.FS.small + 2) * k)


# ---------------------------------------------------------------- recipes

func _cooking(x: NbInk, left: float, right: float) -> void:
	x.title("Cooking", side)
	x.icon("basket", right - 90, 262, 160)
	var y := x.steps(["Fill a basket."], left, 270, right - 230)
	y = maxf(y, 440)
	for s in [["2", "Chop it."], ["3", "Into the pot. Stir circles."], ["4", "Season: click on gold."], ["5", "Ladle and serve."]]:
		x.text(s[0], left, y, NbInk.FS.head, NbInk.PENCIL, true)
		y = x.para(s[1], left + 52, y, right - left - 52, NbInk.FS.body, NbInk.INK) + 30
	x.para(Keys.say("Left click. Hold it to pour."), left, 930, right - left, NbInk.FS.small, NbInk.PENCIL)


func _have(i: String) -> bool:   ## nbHave: is this ingredient to hand right now
	if i == "fish":
		return int(GameState.n.get("fishStock", 0)) > 0
	var basket = GameState.n.get("basket")
	return Pantry.of(i) > 0 or basket is Array and i in basket


## Every recipe you know: ticked when you could cook it now, else what it still needs.
func _menu(x: NbInk, left: float, right: float) -> void:
	x.title("What can I cook?", side)
	var y := 262.0
	for k in Recipes.unlocked_recipes():
		var out := Pantry.missing(k)
		x.icon(Recipes.DISH_PX.get(k, "bowl"), left + 44, y - 4, 84, not out.is_empty())
		x.text(Recipes.RECIPES[k].name, left + 104, y - 8, NbInk.FS.body, NbInk.INK if out.is_empty() else NbInk.PENCIL)
		if out.is_empty():
			x.tick(right - 20, y - 12, 1.0, 0.8)
		else:
			x.text("Needs " + " and ".join(out.map(func(i): return Recipes.ING[i].word)), left + 104, y + 32, NbInk.FS.small, NbInk.RED)
		y += 98


func _recipe(x: NbInk, k: String, left: float, right: float) -> void:
	var R0: Dictionary = Recipes.RECIPES[k]
	var P: Dictionary = Recipes.RECIPE_PARTS[k]
	var has := Recipes.unlocked_recipes().has(k)
	x.title(R0.name, side)
	x.icon(Recipes.DISH_PX.get(k, "bowl"), (left + right) / 2, 292, 260, not has)
	var y := 500.0
	for i in P.core + [P.extra]:
		x.icon(i, left + 50, y - 14, 84, not has)
		x.text(String(Recipes.ING[i].word).capitalize(), left + 124, y, NbInk.FS.body, NbInk.INK if has else NbInk.PENCIL)
		if not has or _have(i):
			if i == P.extra:
				x.text("if you like", right, y, NbInk.FS.small, NbInk.PENCIL, false, 2)
			elif has:
				x.tick(right - 24, y - 10, 1.0, 0.8)
		else:
			x.text("catch one" if i == "fish" else "none left", right, y, NbInk.FS.small, NbInk.RED, false, 2)
		y += 116
	y += 10
	if not has:
		x.para("Sold at the store, %d coins." % UpgradesData.cost(UpgradesData.find(R0.up)), left, y, right - left, NbInk.FS.body, NbInk.PENCIL)
		return
	var gl := NbContent._all().filter(func(g): return g.state != "none" and g.pending().has("food"))
	var likes := gl.filter(func(g): return g.data.likes == k).map(func(g): return g.data.name)
	var avoid := gl.filter(func(g): return g.avoid != null and Recipes.ING[P.extra].get("avoid", "") == g.avoid.key).map(func(g): return g.data.name)
	if likes.size():
		y = x.para("For " + " & ".join(likes) + " tonight.", left, y, right - left, NbInk.FS.body, NbInk.RED, 2, true)
	if avoid.size():
		x.para("No %s for %s." % [Recipes.ING[P.extra].word, " & ".join(avoid)], left, y, right - left, NbInk.FS.body, NbInk.RED, 2)


func _cookies(x: NbInk, left: float, right: float) -> void:
	var has := NbContent.u("cookies")
	x.title("Cookies", side)
	x.icon("cookie", (left + right) / 2, 285, 220, not has)
	if not has:
		x.para("Sold at the store, %d coins." % UpgradesData.cost(UpgradesData.find("cookies")), left, 520, right - left, NbInk.FS.body, NbInk.PENCIL)
		return
	var y := x.steps(["Pick a dough by the table.", "Click on each mark.", "Bake till golden."], left, 490, right)
	var kinds := Cocoa.COOKIE.keys().filter(func(c): return Cocoa.COOKIE[c].up == "" or NbContent.u(Cocoa.COOKIE[c].up)).map(func(c): return Cocoa.COOKIE[c].name)
	y = x.para("You can bake: " + ", ".join(kinds) + ".", left, y + 14, right - left, NbInk.FS.small, NbInk.PENCIL)
	for g in NbContent._all():
		if g.state != "none" and g.pending().has("sweet") and y < 1000:
			y = x.para("%s loves %s." % [g.data.name, Cocoa.COOKIE[Cocoa.cookie_fav(g)].pl], left, y, right - left, NbInk.FS.small, NbInk.RED, 1)


func _cocoa(x: NbInk, left: float, right: float) -> void:
	x.title("Hot cocoa", side)
	x.icon("cocoa", (left + right) / 2, 295, 240)
	var y := x.steps(["Heat the kettle.", "Pour at the whistle, to the line.", "Click to add marshmallows."], left, 510, right)
	var want := NbContent._all().filter(func(g): return g.state != "none" and g.pending().has("cocoa")).map(func(g): return g.data.name)
	if want.size():
		x.para("For " + " & ".join(want) + " tonight.", left, y + 24, right - left, NbInk.FS.body, NbInk.RED, 2, true)


const TREAT_HOW := {"skillet": ["Skillet", "Flick up to flip.", "it_pancakes"], "toastfork": ["Toasting fork", "Keep turning it.", "it_mallow"],
	"bread": ["Bread", "Push, fold, turn, bake.", "it_bread"], "pie": ["Berry pie", "Weave, crimp, bake.", "it_pie"], "coffee": ["Coffee", "Crank, then pour round.", "it_coffee"]}


func _treats(x: NbInk, left: float, right: float) -> void:   # the skillet, the fork, bread, pie and coffee: how each goes, or what it costs
	x.title("Treats", side)
	var y := 240.0
	for id in TREAT_HOW:
		var ok := NbContent.u(id)
		x.icon(TREAT_HOW[id][2], left + 62, y - 6, 110, not ok)
		x.text(TREAT_HOW[id][0], left + 150, y - 10, NbInk.FS.body, NbInk.BROWN if ok else NbInk.PENCIL, true)
		x.text(TREAT_HOW[id][1] if ok else "%d coins at the store" % UpgradesData.cost(UpgradesData.find(id)), left + 150, y + 36, NbInk.FS.small, NbInk.INK if ok else NbInk.PENCIL)
		y += 152
	for g in NbContent._all():
		var k := Treats.fav(g)
		if y < 1010 and g.state != "none" and NbContent.u({"pancakes": "skillet", "panfish": "skillet", "bread": "bread", "pie": "pie", "coffee": "coffee"}.get(k, "toastfork")):
			y = x.para("%s loves %s." % [g.data.name, String(Treats.KINDS[k].many).to_lower()], left, y - 12, right - left, NbInk.FS.small, NbInk.RED, 1) + 12


func _pantry(x: NbInk, left: float, right: float) -> void:
	var fish := int(GameState.n.get("fishStock", 0))
	x.title("The pantry", side)
	x.icon("it_crate", (left + right) / 2, 350, 280)
	var buy := Pantry.to_buy()
	var i := 0
	for k in Pantry.FULL.keys() + ["fish"]:   # two columns: how many of each
		var n := fish if k == "fish" else Pantry.of(k)
		var at := Vector2(left + (right - left) * 0.5 * (i % 2), 530 + (i / 2) * 58)
		x.text(str(n), at.x, at.y, NbInk.FS.body, NbInk.RED if k in buy else NbInk.BROWN, true)
		x.text(k, at.x + 64, at.y, NbInk.FS.body, NbInk.INK)
		i += 1
	if not buy.is_empty():
		x.para("To buy: %s." % ", ".join(buy), left, 912, right - left, NbInk.FS.small, NbInk.RED)


# ---------------------------------------------------------------- notes

func _notes(x: NbInk, left: float, right: float) -> void:   # what has happened tonight, newest first
	var notes: Array = GameState.n.get("nbNotes", [])
	x.title("Notes", side)
	if notes.is_empty():
		_blank(x, "note", "Nothing yet tonight.", left, right)
		return
	var row := 0
	var tx := left + 112
	for nt in notes:
		var L := x.wraps(nt.text, right - tx, NbInk.FS.small).slice(0, 4)
		var rows: int = ceili(L.size() * 46.0 / NbInk.LH + 0.3)
		if row + rows + (LookoutBench.SKETCH_ROWS if nt.get("sketch") else 0) > NbInk.ROWS:
			break
		x.text(nt.get("clock", ""), left, NbInk.rule(row), NbInk.FS.small, NbInk.PENCIL)
		for i in L.size():
			x.text(L[i], tx, NbInk.rule(row) + i * 46, NbInk.FS.small, NbInk.INK)
		row += rows
		if nt.get("sketch"):   # the valley, pencilled at the lookout
			row = LookoutBench.sketch(x, tx, right, row)


const KEYS := [["E", "use"], ["M", "map"], ["F", "eat, drink"], ["B", "shop"], ["Q", "swap tool"], ["P", "photo"],
	["X", "empty hands"], ["H", "hide UI"], ["G", "put down"], ["C", "crouch"]]   ## two to a row
const KEYS_WIDE := [["Right click", "throw a snowball"], ["A  D", "turn a page"], ["1 - 8", "jump to a tab"]]


func _key(x: NbInk, r: Array, left: float, y: float, gap: float, fs: float) -> void:
	var w := maxf(60.0, NbInk.tw(r[0], NbInk.FS.small, true) + 32)
	x.poly(PackedVector2Array([Vector2(left, y - 42), Vector2(left + w, y - 43), Vector2(left + w - 1, y + 13), Vector2(left + 1, y + 14), Vector2(left, y - 42)]), NbInk.PENCIL, 3)
	x.text(r[0], left + w / 2, y - 2, NbInk.FS.small, NbInk.BROWN, true, 1)
	x.text(r[1], left + gap, y, fs, NbInk.INK)


func _controls(x: NbInk, left: float, right: float) -> void:
	x.title("Controls", side)
	for i in KEYS.size():
		_key(x, KEYS[i], left + (i % 2) * 356, 236 + (i / 2) * 96, 80, NbInk.FS.body - 2)
	x.line(Vector2(left, 690), Vector2(right, 686), NbInk.FAINT, 2)
	for i in KEYS_WIDE.size():
		_key(x, KEYS_WIDE[i], left, 768 + i * 96, 232, NbInk.FS.body)


# ---------------------------------------------------------------- the logbook, quests, fish

func _log(x: NbInk, left: float, right: float) -> void:
	var R := NbContent.roster()
	GameState.g.get_or_add("learned", {})["logbookSeen"] = true   # for the lesson that points you here
	x.title("Logbook", side, "%d of %d met" % [R.filter(func(r): return NbContent.log_met(r.key)).size(), R.size()])
	var list := R.slice(page.from, page.from + NbContent.LOG_PER_PAGE)
	if list.is_empty():
		_blank(x, "lantern", "No one met yet.", left, right)
		return
	var cw := (right - left) / 2
	for i in list.size():   # two by two
		var r: Dictionary = list[i]
		var cx := left + cw * (i % 2 + 0.5)
		var y := 290.0 + (i / 2) * 430.0
		var known := NbContent.log_met(r.key)
		who(x, r if known else null, Vector2(cx, y), 270)
		if not known:
			continue
		x.text(r.name, cx, y + 186, NbCollection._fit(r.name, cw - 12, NbInk.FS.body), NbInk.BROWN, true, 1)
		var role: String = String(r.role).get_slice(",", 0)
		x.text(role, cx, y + 228, NbCollection._fit(role, cw - 12, NbInk.FS.small, false), NbInk.PENCIL, false, 1)


func _quests(x: NbInk, left: float, right: float) -> void:
	var L := NbContent.quest_list()
	x.title("Quests", side, "%d of %d friends" % [L.filter(func(e): return e.Q.st == "done").size(), NbContent.friends_total()])
	var list := L.slice(page.from, page.from + NbContent.QUEST_PER_PAGE)
	if list.is_empty():
		_blank(x, "heart", "No more favours." if page.from else "Regulars will ask for favours.", left, right)
		return
	for i in list.size():
		var e: Dictionary = list[i]
		var top := 170.0 + i * 430.0
		var S: Dictionary = e.L.steps[mini(int(e.Q.s), e.L.steps.size() - 1)]
		var fin: bool = e.Q.st == "done"
		for r in NbContent.roster():
			if r.key == e.key:
				who(x, r, Vector2(left + 96, top + 118), 230)
		var tx := left + 236
		x.text(e.who, tx, top + 60, NbCollection._fit(e.who, right - tx, NbInk.FS.head), NbInk.BROWN, true)
		x.text("A friend now" if fin else "Favour %d of 3" % (int(e.Q.s) + 1), tx, top + 112, NbInk.FS.small, NbInk.PENCIL)
		for k in 3:   # a box per favour, ticked when handed in
			x.box(tx + 14 + k * 50, top + 164, 13, "%s%d" % [e.key, k])
			if k < int(e.Q.s):
				x.tick(tx + 16 + k * 50, top + 164, 1.0, 0.9)
		if fin:
			continue
		var what := "Done! Tell them." if e.Q.st == "ready" else NbContent.brief(S.goal) if e.Q.st == "active" else "Wait for their next visit."
		if e.Q.st == "active" and int(S.n) > 1:
			what += " (%d of %d)" % [int(e.Q.get("prog", 0)), int(S.n)]
		x.para(what, left, top + 290, right - left, NbInk.FS.body, NbInk.RED if e.Q.st == "ready" else NbInk.INK, 3, e.Q.st == "ready")


## Mending the ski lift (ski_hill.gd): a photo of each part, where it is and a button that leads you there, then the work at the lift.
func _ski(x: NbInk, left: float, right: float) -> void:
	var b := SkiHill.book()
	var fitted: Array = b.fitted
	var work := [["Fit the parts in the motor", SkiHill.PARTS.all(func(p): return p in fitted)], ["Hang up the fallen chair", b.get("chair", false)], ["Pull the lever", b.runs]]
	var got := SkiHill.PARTS.filter(SkiHill.has)
	x.title("The ski lift", side, "%d of 6 done" % (got.size() + work.filter(func(w): return w[1]).size()))
	for i in SkiHill.PARTS.size():
		var p: String = SkiHill.PARTS[i]
		var E: Array = SkiHill.ERRANDS[p]
		var top := 166.0 + i * 214.0
		_photo(x, Vector2(left + 84, top + 92), Vector2(168, 168), (NbInk.wob(p) - 0.5) * 0.06, nb.part_portrait(p) if nb else null, true, Color("D9C6A2"), Color("B79F7A"), 48.0, 90)
		var tx := left + 194
		x.text(E[0], tx, top + 48, NbInk.FS.head, NbInk.BROWN, true)
		if p in got:
			x.tick(tx + NbInk.tw(E[0], NbInk.FS.head, true) + 40, top + 34, 1.0)
			x.para("In the motor." if p in fitted else "You have it.", tx, top + 100, right - tx, NbInk.FS.small, NbInk.PENCIL)
		else:
			_lead(x, E[2], right, top + 42)
			x.para(E[1], tx, top + 100, right - tx, NbInk.FS.small, NbInk.INK)
	for i in work.size():
		var y := 850.0 + i * 52.0
		x.box(left + 14, y - 11, 12, "ski%d" % i)
		if work[i][1]:
			x.tick(left + 16, y - 11, 1.0, 0.9)
		x.text(work[i][0], left + 48, y, NbInk.FS.small, NbInk.PENCIL if work[i][1] else NbInk.INK)
	if not b.runs and got.size() == SkiHill.PARTS.size():
		_lead(x, SkiHill.PLACE, right, 954.0)


## The button that leads you to a place on the map; none until the roads are in.
func _lead(x: NbInk, place: String, right: float, y: float) -> void:
	if nb == null or DriveMap.of(get_tree()) == null:
		return
	var on: bool = GameState.g.get("route", {}).get("name", "") == place
	buttons.append({"rect": x.button("Clear the route" if on else "Show the way", right, y, on), "act": func(): nb.lead_to(place)})


func _fish(x: NbInk, left: float, right: float) -> void:
	var g: Dictionary = GameState.g
	var fd: Dictionary = g.get("fish", {})
	var caught: Dictionary = fd.get("caught", {})
	g.get_or_add("learned", {})["fishSeen"] = true   # for the lesson that points you here
	var bag := Pond.bag()
	if int(page.from) >= FishData.ORDER.size():
		x.title("Old Halvard", side)
		if int(page.from) > 99:
			x.icon("fish", (left + right) / 2, 470, 260, true)
			return
		x.icon("fish", (left + right) / 2, 330, 240)
		var y := x.para("Sell to him in person: 25% more.", left, 580, right - left, NbInk.FS.body, NbInk.INK) + 24
		x.text("In the pail: %d of %d" % [bag.size(), FishData.BAG_MAX], left, y, NbInk.FS.body, NbInk.BROWN, true)
		if bag.size():   # the whole pail in two clicks (the first arms it), at the notebook price
			var armed := nb.fish_armed("*")
			var r := x.button("Sure? Click again" if armed else "Sell all %d for %d coins" % [bag.size(), Pond.pail_value(false)], right, y + 100, armed)
			buttons.append({"rect": r, "act": func(): nb.sell_fish("*")})
		return
	x.title("Fish", side, "%d of %d caught" % [FishData.ORDER.filter(func(k): return int(caught.get(k, 0)) > 0).size(), FishData.ORDER.size()])
	for i in mini(NbContent.FISH_PER_PAGE, FishData.ORDER.size() - int(page.from)):
		var k: String = FishData.ORDER[int(page.from) + i]
		var F: Dictionary = FishData.TYPES[k]
		var n := int(caught.get(k, 0))
		var top := 160.0 + i * 430.0
		var mid := Vector2((left + right) / 2, top + 105)
		_photo(x, mid, Vector2(420, 204), (NbInk.wob(k) - 0.5) * 0.05, nb.fish_portrait(k) if nb and n > 0 else null, n > 0, Color("C9D8DE"), Color("93ABB6"), 64.0, 110)
		if n == 0:
			x.para("Something golden lives down there." if k == "golden" else "Something whiskered lurks deep down." if k == "sturgeon" else "Not caught yet.",
				left, top + 262, right - left, NbInk.FS.small, NbInk.PENCIL)
			continue
		x.text(F.name, left, top + 262, NbInk.FS.head, NbInk.BROWN, true)
		x.text("caught %d" % n, right, top + 262, NbInk.FS.small, NbInk.PENCIL, false, 2)
		var said: PackedStringArray = String(F.desc).trim_suffix(".").split(". ")
		x.para(said[-1] + ".", left, top + 312, right - left, NbInk.FS.small, NbInk.INK, 1)
		var have := bag.filter(func(b): return b == k).size()
		if have:
			x.text("%d in the pail" % have, left, top + 374, NbInk.FS.small, NbInk.PENCIL)
			var armed := nb.fish_armed(k)
			var r := x.button("Sure? Click again" if armed else "Sell one for %d" % FishData.price(k, false), right, top + 374, armed)
			buttons.append({"rect": r, "act": func(): nb.sell_fish(k)})


## Photo mode's pictures, glued in, two to a page.
func _album(x: NbInk, left: float, right: float) -> void:
	var all: Array = GameState.g.get("photos", [])
	x.title("Album", side, "%d %s" % [all.size(), "photo" if all.size() == 1 else "photos"])
	var at := all.size() - 1 - int(page.from)   # the newest first
	if at < 0:
		if all.is_empty() and int(page.from) == 0:
			_blank(x, "moon", "Press P to take a photo.", left, right)
		return
	for i in mini(NbContent.PHOTOS_PER_PAGE, at + 1):
		var ph: Dictionary = all[at - i]
		var top := 164.0 + i * 420.0
		var tex := PhotoMode.small(ph.file)
		if tex:
			var asp := tex.get_width() / float(tex.get_height())
			var h := minf(300.0, (right - left - 16.0) / asp)
			var sz := Vector2(h * asp + 16.0, h + 16.0)
			draw_set_transform(Vector2((left + right) / 2.0, top + 158.0), (NbInk.wob(ph.file) - 0.5) * 0.04)
			draw_rect(Rect2(-sz / 2 + Vector2(5, 6), sz), Color(0.2, 0.18, 0.14, 0.25))
			draw_rect(Rect2(-sz / 2, sz), Color("EFEBDD"))
			draw_texture_rect(tex, Rect2(-sz / 2, sz).grow(-8), false)
			draw_set_transform(Vector2.ZERO)
		else:
			x.para("Photo file is missing.", left, top + 150, right - left, NbInk.FS.small, NbInk.PENCIL)
		var armed := nb != null and nb.fish_armed("photo " + ph.file)
		var r := x.button("Sure? Click again" if armed else "Take out", right, top + 370, armed)
		buttons.append({"rect": r, "act": func(): nb.drop_photo(ph.file)})
		x.text("Night %d, %s" % [int(ph.night), ph.place], left, top + 370, NbCollection._fit("Night %d, %s" % [int(ph.night), ph.place], r.position.x - left - 16, NbInk.FS.small, false), NbInk.PENCIL)
	if int(page.from) == 0:
		var r := x.button("Open the photo folder", right, NbInk.H - 40, false)
		buttons.append({"rect": r, "act": func(): OS.shell_open(ProjectSettings.globalize_path(PhotoMode.folder))})
