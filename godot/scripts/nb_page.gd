class_name NbPage
extends Control
## One page of the notebook drawn onto a CanvasItem (1.0 nbPaint and the nbDraw* painters). Lives in a SubViewport whose
## texture is the page mesh's paper; `paint(page, side)` stores what to draw and redraws. The paper under it is NbPaper.
## Coordinates are 1.0's page pixels (768 x 1076). Clickable buttons are reported in `buttons` (page pixels).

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
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func paint(p: Dictionary, sd: int) -> void:
	page = p
	side = sd
	queue_redraw()


func _draw() -> void:
	buttons = []
	if page.is_empty():
		return
	var x := NbInk.new(self)
	var now := float(Time.get_ticks_msec())
	draws[page.kind] = int(draws.get(page.kind, 0)) + 1
	match page.kind:
		"jobs":
			x.title("Night %d" % GameState.g.night, side, NbContent.storm_word())
			_draw_list(x, NbContent.jobs(), now)
			var ring := Vector2(NbInk.W - 170, NbInk.H - 150)   # a faint ring where a mug once sat
			draw_arc(ring, 66, 0.3, PI * 1.85, 40, Color(140 / 255.0, 90 / 255.0, 45 / 255.0, 0.12), 7, true)
			draw_arc(ring, 58, 1.0, PI * 1.6, 40, Color(140 / 255.0, 90 / 255.0, 45 / 255.0, 0.12), 2, true)
		"guests":
			x.title("Guests", side)
			_draw_list(x, NbContent.guest_rows(), now)
			x.pine(NbInk.W - 86, NbInk.H - 66, 34)
		"recipe":
			_recipe(x, page.k)
		"cookies":
			_cookies(x)
		"cocoa":
			_cocoa(x)
		"treats":
			_treats(x)
		"pantry":
			_pantry(x)
		"notes":
			_notes(x)
		"controls":
			_controls(x)
		"log":
			_log(x)
		"quests":
			_quests(x)
		"fish":
			_fish(x)
		"album":
			_album(x)
		"coll", "numbers", "stars", "gifts", "shelf", "keeps":
			NbCollection.draw(self, x)
	# the page number, at the outer bottom corner
	var m := NbInk.margins(side)
	x.text(str(page.get("n", "")), m.y if side == 1 else m.x, NbInk.H - 36, 24, Color(74 / 255.0, 66 / 255.0, 60 / 255.0, 0.75), false, 2 if side == 1 else 0)


# ---------------------------------------------------------------- the jobs and guests list (1.0 nbDrawList)

func _draw_list(x: NbInk, list: Array, now: float) -> void:
	var ticks: Dictionary = GameState.n.get_or_add("nbTicks", {})
	var m := NbInk.margins(side)
	var left := m.x
	var right := m.y
	var F := NbInk.FS
	# how many rules each entry takes; on a busy night the pencilled hints go first, then the writing shrinks a little
	var rows := func(e: Dictionary, subs: bool, fs: float) -> int:
		var ind := 84 if e.kind == "need" else 50 if e.kind == "task" else 34 if e.kind == "next" else 0
		var n: int = 1 if e.kind == "head" or e.kind == "guest" else x.wraps(e.text, right - left - ind, fs, true).size()
		if subs and e.get("sub", "") != "" and e.kind != "guest":
			n += mini(3, x.wraps(e.sub, right - left - ind, F.small).size())
		return n
	var subs := true
	var fs: float = F.body
	var total: int = list.reduce(func(s, e): return s + rows.call(e, subs, fs), 0)
	if total > NbInk.ROWS:
		subs = false
		total = list.reduce(func(s, e): return s + rows.call(e, subs, fs), 0)
	var lh: float = NbInk.LH * float(NbInk.ROWS) / total if total > NbInk.ROWS else float(NbInk.LH)
	if lh < NbInk.LH:
		fs = maxf(26.0, roundf(fs * lh / NbInk.LH))
	var y := NbInk.rule(0)
	for e in list:
		var w := NbInk.wob(e.key)
		var born: float = float(nb.born.get(e.key, 0.0)) if nb else 0.0
		x.alpha = clampf((now - born) / 450.0, 0.0, 1.0) if born > 0.0 else 1.0   # a new line gets written in (1.0 clips it left to right)
		draw_set_transform(Vector2(0, y), (w - 0.5) * 0.01)
		match e.kind:
			"head":
				x.head(e.text, left, 0, w)
				y += lh
			"task", "need":
				var ind := 34.0 if e.kind == "need" else 0.0
				var bx := left + ind + 16
				var tx := bx + 34
				var by := -fs * 0.32
				var lines: Array = x.wraps(e.text, right - tx, fs, true)
				x.box(bx, by, 11, e.key)
				var ticked: bool = ticks.has(e.key)
				var an: float = float(nb.anim.get(e.key, 0.0)) if nb else 0.0
				var dim: bool = e.get("state", "") == "failed" or ticked
				var k := Color(110 / 255.0, 100 / 255.0, 95 / 255.0, 0.8) if e.get("state", "") == "failed" else Color(31 / 255.0, 38 / 255.0, 66 / 255.0, 0.55) if ticked else NbInk.INK
				for i in lines.size():
					x.text(lines[i], tx, i * lh, fs, k, true)
				if e.get("state", "") == "failed":   # a cross in the box, and a wavy line through the words
					x.line(Vector2(bx - 8, by - 8), Vector2(bx + 8, by + 8), NbInk.RED, 3.5)
					x.line(Vector2(bx + 8, by - 8), Vector2(bx - 8, by + 8), NbInk.RED, 3.5)
					for i in lines.size():
						var lw := NbInk.tw(lines[i], fs, true)
						var pts := PackedVector2Array()
						var u := 0.0
						while u <= lw:
							pts.append(Vector2(tx + u, i * lh - fs * 0.3 + sin(u * 0.25) * 2.5))
							u += 6.0
						if pts.size() > 1:
							x.poly(pts, NbInk.RED, 3.5)
				elif ticked:
					var kk: float = clampf((now - an) / 380.0, 0.0, 1.0) if an > 0.0 else 1.0
					x.tick(bx + 2, by, kk)
					var k2: float = clampf((now - an - 300.0) / 420.0, 0.0, 1.0) if an > 0.0 else 1.0   # then a line through the job
					if k2 > 0.0:
						for i in lines.size():
							var lw := NbInk.tw(lines[i], fs, true) * k2
							x.line(Vector2(tx - 4, i * lh - fs * 0.32 + w * 3), Vector2(tx + lw + 4, i * lh - fs * 0.3 - w * 2), Color(31 / 255.0, 38 / 255.0, 66 / 255.0, 0.7), 2.5)
				var n := lines.size()
				if subs and e.get("sub", "") != "":   # what it takes, pencilled underneath
					var sub := x.wraps(e.sub, right - tx, F.small).slice(0, 3)
					for i in sub.size():
						x.text(sub[i], tx, (n + i) * lh, F.small, Color(56 / 255.0, 50 / 255.0, 46 / 255.0, 0.5) if dim else NbInk.PENCIL)
					n += sub.size()
				y += lh * n
			"guest":
				var gs := roundf(fs * F.head / F.body)   # each guest's name, a size up from their wishes
				x.text(e.text, left + 4, 0, gs, NbInk.BROWN, true)
				if e.get("sub", "") != "":
					x.text("· " + e.sub, left + 16 + NbInk.tw(e.text, gs, true), 0, F.small, NbInk.PENCIL)
				y += lh
			"next":
				var lines: Array = x.wraps(e.text, right - left - 34, fs)
				x.arrow(left + 10, -fs * 0.3)
				for i in lines.size():
					x.text(lines[i], left + 34, i * lh, fs, Color("6E3F22"))
				y += lh * lines.size()
			"note":
				var lines: Array = x.wraps(e.text, right - left - 8, fs).slice(0, 3)
				for i in lines.size():
					x.text(lines[i], left + 4, i * lh, fs, NbInk.PENCIL)
				y += lh * lines.size()
		draw_set_transform(Vector2.ZERO)
		x.alpha = 1.0


# ---------------------------------------------------------------- recipes

func _have(i: String) -> Array:   ## nbHave: is this ingredient to hand right now
	var n: Dictionary = GameState.n
	if i == "fish":
		var f := int(n.get("fishStock", 0))
		return [true, "%d in the bucket" % f] if f > 0 else [false, "catch one at the pond"]
	var basket = n.get("basket")
	return [true, "on the shelf"] if int(GameState.g.get("stock", 10)) > 0 or (basket is Array and basket.size() > 0) else [false, "pantry is empty"]


func _ingredient(x: NbInk, i: String, opt: bool, has: bool, left: float, right: float, row: int) -> void:
	var y := NbInk.rule(row)
	var I: Dictionary = Recipes.ING[i]
	x.sprite(i, left + 22, y - 12, 48, not has)
	var fs: float = NbInk.FS.body * 0.92
	x.text(I.word, left + 60, y, fs, NbInk.INK if has else NbInk.PENCIL, true)
	var tx := left + 60 + NbInk.tw(I.word, fs, true) + 12
	if opt:
		x.text("(extra)", tx, y, NbInk.FS.small, NbInk.PENCIL)
		tx += NbInk.tw("(extra)", NbInk.FS.small) + 12
	if not has:
		return   # a recipe you have not learned does not say what is on the shelf
	var hv := _have(i)
	var ok: bool = hv[0]
	var word: String = hv[1]
	var rx: float = right - (30.0 if ok else 0.0)
	if rx - NbInk.tw(word, NbInk.FS.small) > tx:   # no room beside a long name: the tick says it
		x.text(word, rx, y, NbInk.FS.small, NbInk.PENCIL if ok else NbInk.RED, false, 2)
	if ok:
		x.tick(right - 12, y - 10, 1.0, 0.62)


func _recipe(x: NbInk, k: String) -> void:
	var m := NbInk.margins(side)
	var left := m.x
	var right := m.y
	var R0: Dictionary = Recipes.RECIPES[k]
	var P: Dictionary = Recipes.RECIPE_PARTS[k]
	var has := Recipes.unlocked_recipes().has(k)
	var w := NbInk.wob(k)
	var up := UpgradesData.find(R0.up) if R0.has("up") else {}
	x.sprite(Recipes.DISH_PX.get(k, "bowl"), right - 76, 112, 144, not has)
	var tfs: float = NbInk.FS.title
	while tfs > 36 and NbInk.tw(R0.name, tfs, true) > right - left - 160:
		tfs -= 2   # a long name is written a little smaller, never over the lines
	x.text(R0.name, left, 120, tfs, NbInk.BROWN if has else Color(0.29, 0.17, 0.11, 0.7), true)
	var t := NbInk.tw(R0.name, tfs, true)
	x.poly(NbInk.quad(Vector2(left, 134), Vector2(left + t / 2, 140 + w * 4), Vector2(left + t + 10, 131)), Color(0.29, 0.17, 0.11, 0.6 if has else 0.4), 3)
	var row := 0
	if not has:
		row = x.locked("Not learned yet. The general store sells it" + ((" for %d coins." % UpgradesData.cost(up)) if not up.is_empty() else "."), left, right, row) + 1
	x.head("You need", left, NbInk.rule(row), w)
	row += 1
	for i in P.core:
		_ingredient(x, i, false, has, left, right, row)
		row += 1
	_ingredient(x, P.extra, true, has, left, right, row)
	row += 1
	if not has:
		return
	x.head("How", left, NbInk.rule(row), w + 0.3)
	row += 1
	var st := []
	if k == "fishstew":
		st.append("Catch a fish off the dock.")
	st.append_array(["E on each one at the pantry.", "Chop it at the block: click on the notches.", "Hold E on the pot, sweep it off the board.", "Hold E on the pot, circle the mouse.",
		"Let go. Click on gold: salt, herbs.", "E on the pot for a bowl.", "E on a guest to serve it."])
	row = x.steps(st, left, right, row)
	var gl := NbContent._all().filter(func(g): return g.state != "none")
	var who := gl.filter(func(g): return g.data.likes == k and g.pending().has("food")).map(func(g): return g.data.name)
	var avoid := gl.filter(func(g): return g.avoid != null and g.pending().has("food") and Recipes.ING[P.extra].get("avoid", "") == g.avoid.key).map(func(g): return g.data.name)
	if who.size() and row < NbInk.ROWS:
		row = x.red_note("♥ " + " & ".join(who) + (" are" if who.size() > 1 else " is") + " hoping for this tonight!", left, right, row)
	if avoid.size() and row < NbInk.ROWS:
		x.red_note("Leave out the " + Recipes.ING[P.extra].word + " for " + " & ".join(avoid) + ".", left, right, row)


func _cookies(x: NbInk) -> void:
	var m := NbInk.margins(side)
	var left := m.x
	var right := m.y
	var has := NbContent.u("cookies")
	var up := UpgradesData.find("cookies")
	x.sprite("cookie", right - 76, 112, 144, not has)
	x.title("Cookies", side)
	var row := 0
	if not has:
		x.locked("No oven yet. Cookie baking is in the general store" + ((" for %d coins." % UpgradesData.cost(up)) if not up.is_empty() else "."), left, right, row)
		return
	x.head("Kinds", left, NbInk.rule(row), 0.2)
	row += 1
	for c in Cocoa.COOKIE:
		var ok: bool = Cocoa.COOKIE[c].up == "" or NbContent.u(Cocoa.COOKIE[c].up)
		var y := NbInk.rule(row)
		row += 1
		x.text("· " + Cocoa.COOKIE[c].name, left + 4, y, NbInk.FS.body * 0.92, NbInk.INK if ok else NbInk.PENCIL)
		if not ok:
			x.text("at the store", right, y, NbInk.FS.small, NbInk.PENCIL, false, 2)
	x.head("How", left, NbInk.rule(row), 0.6)
	row += 1
	row = x.steps(["E on the dough bowl by the table.", "Mouse picks a kind, click to start.", "Click as the scoop is on each mark.",
		"E on the Dutch oven to bake.", "E again when they are golden.", "E on a guest, or F to eat one."], left, right, row)
	for g in NbContent._all():
		if row >= NbInk.ROWS:
			break
		if g.state != "none" and g.pending().has("sweet"):
			row = x.red_note("♥ %s loves %s." % [g.data.name, Cocoa.COOKIE[Cocoa.cookie_fav(g)].pl], left, right, row)


func _cocoa(x: NbInk) -> void:
	var m := NbInk.margins(side)
	var left := m.x
	var right := m.y
	x.sprite("cocoa", right - 76, 112, 144)
	x.title("Hot cocoa", side)
	var row := 0
	x.head("How", left, NbInk.rule(row), 0.4)
	row += 1
	row = x.steps(["E on the kettle by the fire.", "When it whistles, E again.", "Hold to pour. Let go before the line.",
		"Click to drop the marshmallows.", "E on a guest, or F to drink it."], left, right, row) + 1
	row = x.pencil("Some guests want it to the brim.", left, right, row)
	var want := NbContent._all().filter(func(g): return g.state != "none" and g.pending().has("cocoa")).map(func(g): return g.data.name)
	if want.size():
		x.red_note("♥ " + " & ".join(want) + (" want" if want.size() > 1 else " wants") + " a mug tonight!", left, right, row + 1)


const TREAT_HOW := {"skillet": ["Skillet", "Run the butter round. Flick up to flip."], "toastfork": ["Toasting fork", "Turn it above the flames. On fire? Shake!"],
	"bread": ["Bread", "Push, fold, turn. Let it rise, then bake."], "pie": ["Berry pie", "Weave over and under, crimp, then bake."], "coffee": ["Coffee", "Kettle first. Crank steadily, pour round."]}


func _treats(x: NbInk) -> void:   # the skillet, the fork, bread, pie and coffee: how each goes, or where to get it
	var m := NbInk.margins(side)
	x.sprite("it_pancakes", m.y - 76, 112, 112)
	x.title("Treats", side)
	var row := 0
	for id in TREAT_HOW:
		var y := NbInk.rule(row)
		var ok := NbContent.u(id)
		x.text(TREAT_HOW[id][0], m.x, y, NbInk.FS.body, NbInk.INK if ok else NbInk.PENCIL)
		if ok:
			x.text(TREAT_HOW[id][1], m.x + 16, NbInk.rule(row + 1), NbInk.FS.small, NbInk.BROWN)
		else:
			x.text("at the store, %d coins" % UpgradesData.cost(UpgradesData.find(id)), m.x + 16, NbInk.rule(row + 1), NbInk.FS.small, NbInk.PENCIL)
		row += 2
	row = x.pencil("Pancakes and fish make a supper. The rest is an extra: two each at most.", m.x, m.y, row)
	for g in NbContent._all():
		if row >= NbInk.ROWS:
			break
		var k := Treats.fav(g)
		if g.state != "none" and NbContent.u({"pancakes": "skillet", "panfish": "skillet", "bread": "bread", "pie": "pie", "coffee": "coffee"}.get(k, "toastfork")):
			row = x.red_note("%s loves %s." % [g.data.name, String(Treats.KINDS[k].many).to_lower()], m.x, m.y, row)


func _pantry(x: NbInk) -> void:
	var m := NbInk.margins(side)
	var left := m.x
	var right := m.y
	var st := int(GameState.g.get("stock", 10))
	var fish := int(GameState.n.get("fishStock", 0))
	x.sprite("basket", right - 76, 112, 128)
	x.title("The pantry", side)
	x.text("%d %s of food left" % [st, "basket" if st == 1 else "baskets"], left, NbInk.rule(0), NbInk.FS.body, NbInk.INK)
	for i in mini(st, 25):   # a tally, in gates of five
		var gx := left + 20 + (i / 5) * 104
		var j := i % 5
		var by := NbInk.rule(1) - 12
		var jw := (NbInk.wob("t%d" % i) - 0.5) * 5
		if j < 4:
			x.line(Vector2(gx + j * 18, by - 18), Vector2(gx + j * 18 + jw, by + 16), NbInk.INK, 3)
		else:
			x.line(Vector2(gx - 8, by + 10), Vector2(gx + 64, by - 12 + jw), NbInk.INK, 3)
	var row := 3
	x.text("%d fish in the bucket" % fish if fish else "No fish in the bucket", left, NbInk.rule(row), NbInk.FS.body, NbInk.INK)
	row += 2
	if st <= 3:
		row = x.red_note("Running low! Order a supply crate from the store (B).", left, right, row) + 1
	x.pencil("Two main things, plus an extra you can leave out for a guest who can't eat it.", left, right, row)


func _notes(x: NbInk) -> void:   # what has happened tonight, newest first: the time in the margin, the note in ink
	var m := NbInk.margins(side)
	var left := m.x
	var right := m.y
	var notes: Array = GameState.n.get("nbNotes", [])
	x.title("Notes", side)
	if notes.is_empty():
		x.pencil("Nothing yet tonight.", left, right, 0)
		return
	var row := 0
	var tx := left + 96
	for nt in notes:
		var L := x.wraps(nt.text, right - tx, NbInk.FS.small).slice(0, 3)
		if row + L.size() + (LookoutBench.SKETCH_ROWS if nt.get("sketch") else 0) > NbInk.ROWS:
			break
		if row:
			var y := NbInk.rule(row) - NbInk.LH + 22   # a short dash between notes
			x.line(Vector2(left + 4, y), Vector2(left + 54, y + 1), Color(0.29, 0.17, 0.11, 0.22), 2)
		x.text(nt.get("clock", ""), left, NbInk.rule(row), NbInk.FS.small * 0.9, NbInk.BROWN)
		for i in L.size():
			x.text(L[i], tx, NbInk.rule(row + i), NbInk.FS.small, NbInk.INK)
		row += L.size()
		if nt.get("sketch"):   # the valley, pencilled at the lookout
			row = LookoutBench.sketch(x, tx, right, row)


func _controls(x: NbInk) -> void:
	var m := NbInk.margins(side)
	var left := m.x
	var right := m.y
	x.title("Controls", side)
	var rows := [["E / click", "use things"], ["F", "eat or drink"], ["Q / scroll", "switch what you hold"], ["X", "empty your hands"], ["G", "put down what you carry"],
		["Right mouse", "a snowball, empty hands"], ["C", "crouch"], ["B", "the general store"], ["P", "take a photo"], ["H", "hide the screen bits"], ["J", "this notebook"], ["M", "the map of the valley"], ["A / D", "turn its pages"], ["1 to 8", "jump to a tab"]]
	var row := 0
	var fs: float = NbInk.FS.body * 0.86
	for r in rows:
		x.text(r[0], left, NbInk.rule(row), fs, NbInk.BROWN, true)
		for ln in x.wraps(r[1], right - left - 190, fs):
			x.text(ln, left + 190, NbInk.rule(row), fs, NbInk.INK)
			row += 1
	x.pine(NbInk.W - 86, NbInk.H - 66, 34)


# ---------------------------------------------------------------- the logbook, quests, fish

## A little photo glued in: cream border, soft shadow, a strip of tape; the `tex` inside, or a dashed "?" frame.
func _photo(x: NbInk, center: Vector2, sz: Vector2, rot: float, tex: Texture2D, known: bool, tint_a: Color, tint_b: Color, tape: float, qsize: int) -> void:
	draw_set_transform(center, rot)
	var r := Rect2(-sz / 2, sz)
	if known:
		draw_rect(Rect2(r.position + Vector2(4, 5), sz), Color(60 / 255.0, 40 / 255.0, 20 / 255.0, 0.17))
		draw_rect(r, Color("FBF4E4"))
		var inset := 8.0 if sz.x < 200 and sz.y > 150 else 7.0
		var inner := r.grow(-inset)
		var g := Gradient.new()
		g.colors = PackedColorArray([tint_a, tint_b])
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = Vector2(0, 0)
		gt.fill_to = Vector2(0, 1)
		gt.width = 4
		gt.height = 64
		draw_texture_rect(gt, inner, false)
		if tex:
			draw_texture_rect(tex, inner, false)
		draw_rect(Rect2(-tape / 2, -sz.y / 2 - 9, tape, 20), Color(235 / 255.0, 225 / 255.0, 190 / 255.0, 0.75))
	else:
		var k := Color(0.29, 0.17, 0.11, 0.5)
		draw_dashed_line(r.position, Vector2(r.end.x, r.position.y), k, 2.5, 9.0)
		draw_dashed_line(Vector2(r.end.x, r.position.y), r.end, k, 2.5, 9.0)
		draw_dashed_line(r.end, Vector2(r.position.x, r.end.y), k, 2.5, 9.0)
		draw_dashed_line(Vector2(r.position.x, r.end.y), r.position, k, 2.5, 9.0)
		x.text("?", 0, qsize * 0.36, qsize, Color(0.29, 0.17, 0.11, 0.55), true, 1)
	draw_set_transform(Vector2.ZERO)


func _log(x: NbInk) -> void:
	var m := NbInk.margins(side)
	var left := m.x
	var right := m.y
	var R := NbContent.roster()
	var met := R.filter(func(r): return NbContent.log_met(r.key)).size()
	GameState.g.get_or_add("learned", {})["logbookSeen"] = true   # for the lesson that points you here
	x.title("Logbook", side, "%d of %d met" % [met, R.size()])
	var list := R.slice(page.from, page.from + NbContent.LOG_PER_PAGE)
	if list.is_empty():
		x.pencil("Room for whoever comes up the road next.", left, right, 1)
		x.snowflake(NbInk.W / 2.0, NbInk.H / 2.0 + 60, 60)
		return
	for i in list.size():
		var r: Dictionary = list[i]
		var row := i * 4
		var top := NbInk.rule(row) - 44
		var known := NbContent.log_met(r.key)
		var w := NbInk.wob(r.key)
		var pw := 150.0
		var ph := 200.0
		var px := left + 6
		var py := top + 4
		_photo(x, Vector2(px + pw / 2, py + ph / 2), Vector2(pw, ph), (w - 0.5) * 0.06, nb.portrait(r) if nb and known else null, known,
			Color("D9C6A2"), Color("B79F7A"), 56.0, 110)
		var tx := px + pw + 26
		var name: String = r.name if known else "???"
		while NbInk.tw(name, NbInk.FS.head, true) > right - tx and name.length() > 4:
			name = name.substr(0, name.length() - 2) + "."
		x.text(name, tx, NbInk.rule(row), NbInk.FS.head, NbInk.BROWN if known else Color(0.29, 0.17, 0.11, 0.6), true)
		if known:
			var role := x.wraps(r.role, right - tx, NbInk.FS.small).slice(0, 2)
			for k in role.size():
				x.text(role[k], tx, NbInk.rule(row + 1 + k), NbInk.FS.small, NbInk.PENCIL)
			var night = GameState.g.get("logbook", {}).get(r.key)
			if night == null and GameState.g.get("journal", {}).has(r.key):
				night = GameState.g.journal[r.key].get("first")
			if night:
				x.text("First met on night %s" % str(night), tx, NbInk.rule(row + 1 + role.size()), NbInk.FS.small, NbInk.INK)
		else:
			x.text("Not met yet", tx, NbInk.rule(row + 1), NbInk.FS.small, NbInk.PENCIL)
		if i < list.size() - 1:
			var y := NbInk.rule(row + 3) - 22
			x.line(Vector2(left + 40, y), Vector2(right - 40, y + (w - 0.5) * 4), Color(0.29, 0.17, 0.11, 0.2), 2)


func _quests(x: NbInk) -> void:
	var m := NbInk.margins(side)
	var left := m.x
	var right := m.y
	var L := NbContent.quest_list()
	var done := L.filter(func(e): return e.Q.st == "done").size()
	x.title("Quests", side, "%d of %d friends" % [done, NbContent.QD.QUESTS.size()])
	var list := L.slice(page.from, page.from + NbContent.QUEST_PER_PAGE)
	if list.is_empty():
		x.pencil("Room for more favours." if page.from else "Nobody has asked you for anything yet. The regulars will, once they know you.", left, right, 1)
		x.snowflake(NbInk.W / 2.0, NbInk.H / 2.0 + 80, 60)
		return
	for i in list.size():
		var e: Dictionary = list[i]
		var row := i * 5
		var S: Dictionary = e.L.steps[mini(int(e.Q.s), e.L.steps.size() - 1)]
		var fin: bool = e.Q.st == "done"
		var head: String = e.L.name
		while NbInk.tw(head, NbInk.FS.head, true) > right - left - 70 and head.length() > 6:
			head = head.substr(0, head.length() - 2) + "."
		x.text(head, left, NbInk.rule(row), NbInk.FS.head, NbInk.BROWN, true)
		for k in 3:   # three little boxes: one per step, ticked when handed in
			var cx := right - 22 - (2 - k) * 26
			var cy := NbInk.rule(row) - 12
			draw_rect(Rect2(cx - 9, cy - 9, 18, 18), NbInk.INK, false, 2.0)
			if k < int(e.Q.s):
				x.tick(cx, cy, 1.0, 0.45)
		x.text(e.who + (", a friend now" if fin else " · step %d of 3" % (int(e.Q.s) + 1)), left, NbInk.rule(row + 1), NbInk.FS.small, NbInk.PENCIL)
		if fin:
			x.text("Every favour done.", left, NbInk.rule(row + 2), NbInk.FS.body, NbInk.INK, true)
			continue
		var what: String = ("%s: done! Tell them." % S.t) if e.Q.st == "ready" else \
			(S.goal + ((" (%d/%d)" % [int(e.Q.get("prog", 0)), int(S.n)]) if int(S.n) > 1 else "")) if e.Q.st == "active" else "Waiting for their next visit."
		var fs: float = NbInk.FS.body * 0.82
		var lines: Array = x.wraps(what, right - left, fs, true).slice(0, 2)
		for k in lines.size():
			x.text(lines[k], left, NbInk.rule(row + 2 + k), fs, NbInk.RED if e.Q.st == "ready" else NbInk.INK, true)
	for i in list.size() - 1:
		var e: Dictionary = list[i + 1]
		var y := NbInk.rule((i + 1) * 5 - 1) - 20
		var w := NbInk.wob(e.key)
		x.line(Vector2(left + 40, y), Vector2(right - 40, y + (w - 0.5) * 4), Color(0.29, 0.17, 0.11, 0.22), 2)


func _fish(x: NbInk) -> void:
	var m := NbInk.margins(side)
	var left := m.x
	var right := m.y
	var g: Dictionary = GameState.g
	var fd: Dictionary = g.get("fish", {})
	var caught: Dictionary = fd.get("caught", {})
	var caught_n := FishData.ORDER.filter(func(k): return caught.has(k) and int(caught[k]) > 0).size()
	g.get_or_add("learned", {})["fishSeen"] = true   # for the lesson that points you here
	x.title("Fish", side, "%d of %d caught" % [caught_n, FishData.ORDER.size()])
	var bag := Pond.bag()
	if int(page.from) >= FishData.ORDER.size():
		if int(page.from) > 99:
			x.pine(NbInk.W / 2.0, NbInk.H / 2.0 + 40, 70)
			return
		x.head("Old Halvard buys fish", left, NbInk.rule(0), NbInk.wob("halvard"))
		x.pencil("Sell here and he takes them from the pail on his morning round. In person, when he stays the night, he pays a quarter more. Your pages stay filled in.", left, right, 1, 5)
		var sold := int(fd.get("sold", 0))
		x.text("In the pail: %d of %d" % [bag.size(), FishData.BAG_MAX], left, NbInk.rule(7), NbInk.FS.body, NbInk.INK, true)
		if sold:
			x.text("Sold so far: %d fish, %d coins" % [sold, int(fd.get("soldCoins", 0))], left, NbInk.rule(8), NbInk.FS.body, NbInk.INK, true)
		if bag.size():   # the whole pail in two clicks (the first arms it), at the notebook price
			var armed := nb.fish_armed("*")
			var r := x.button("Sure? Sells all %d · click again" % bag.size() if armed else "Sell all %d · %dc" % [bag.size(), Pond.pail_value(false)], right, NbInk.rule(10), armed)
			buttons.append({"rect": r, "act": func(): nb.sell_fish("*")})
			x.text("In person: %dc" % Pond.pail_value(true), left, NbInk.rule(11), NbInk.FS.small, NbInk.PENCIL)
		else:
			x.snowflake(right - 70, NbInk.rule(11), 40)
		return
	for i in mini(NbContent.FISH_PER_PAGE, FishData.ORDER.size() - int(page.from)):
		var k: String = FishData.ORDER[int(page.from) + i]
		var F: Dictionary = FishData.TYPES[k]
		var RY: Dictionary = FishData.RARITY[F.rarity]
		var row := i * 7
		var n := int(caught.get(k, 0))
		var known := n > 0
		var have := bag.filter(func(b): return b == k).size()
		var w := NbInk.wob(k)
		var pw := 250.0
		var ph := 122.0
		var px := left + 2
		var py := NbInk.rule(row) - 42
		_photo(x, Vector2(px + pw / 2, py + ph / 2), Vector2(pw, ph), (w - 0.5) * 0.05, nb.fish_portrait(k) if nb and known else null, known,
			Color("C9D8DE"), Color("93ABB6"), 52.0, 84)
		var tx := px + pw + 24
		var name: String = F.name if known else "???"
		var fs: float = NbInk.FS.head
		while NbInk.tw(name, fs, true) > right - tx and fs > 26:
			fs -= 2   # a long name writes smaller, never cut
		x.text(name, tx, NbInk.rule(row), fs, NbInk.BROWN if known else Color(0.29, 0.17, 0.11, 0.6), true)
		x.text(RY.label, tx, NbInk.rule(row + 1), NbInk.FS.small, Color(RY.col), true)
		if known:
			var lw := NbInk.tw(RY.label, NbInk.FS.small, true)
			var cw := " · caught %d" % n
			x.text(" · ×%d" % n if NbInk.tw(cw, NbInk.FS.small) > right - tx - lw else cw, tx + lw, NbInk.rule(row + 1), NbInk.FS.small, NbInk.PENCIL)
		var note: String = F.desc if known else "They say something golden lives down there." if k == "golden" else \
			"Ada wrote about something old and whiskered, deep down." if k == "sturgeon" else "Not caught yet."
		var nl := x.wraps(note, right - left, NbInk.FS.small).slice(0, 3)
		for j in nl.size():
			x.text(nl[j], left, NbInk.rule(row + 2 + j), NbInk.FS.small, NbInk.INK if known else NbInk.PENCIL)
		if have:
			x.text("In the pail: %d" % have, left, NbInk.rule(row + 5), NbInk.FS.small, NbInk.PENCIL)
			var armed := nb.fish_armed(k)
			var r := x.button("Sure? Click again" if armed else "Sell one · %dc" % FishData.price(k, false), right, NbInk.rule(row + 5), armed)
			buttons.append({"rect": r, "act": func(): nb.sell_fish(k)})
		elif known:
			x.text("None in the pail.", left, NbInk.rule(row + 5), NbInk.FS.small, NbInk.PENCIL)
	var y := NbInk.rule(5) - 18
	x.line(Vector2(left + 40, y), Vector2(right - 40, y + 3), Color(0.29, 0.17, 0.11, 0.22), 2)


## Photo mode's pictures, glued in, two to a page.
func _album(x: NbInk) -> void:
	var m := NbInk.margins(side)
	var left := m.x
	var right := m.y
	var all: Array = GameState.g.get("photos", [])
	x.title("Album", side, "%d %s" % [all.size(), "photo" if all.size() == 1 else "photos"])
	var at := all.size() - 1 - int(page.from)   # the newest first
	if at < 0:
		if all.is_empty() and int(page.from) == 0:
			x.pencil("No photos yet. Press P anywhere, find a view you like and click.", left, right, 1)
		x.snowflake(NbInk.W / 2.0, NbInk.H / 2.0 + 60, 60)
		return
	for i in mini(NbContent.PHOTOS_PER_PAGE, at + 1):
		var ph: Dictionary = all[at - i]
		var row := i * 6
		var top := NbInk.rule(row) - 46.0
		var tex := PhotoMode.small(ph.file)
		var asp := tex.get_width() / float(tex.get_height()) if tex else 1.5
		var h := minf(272.0, (right - left - 14.0) / asp)
		var sz := Vector2(h * asp + 14.0, h + 14.0)
		var w := NbInk.wob(ph.file)
		if tex:
			_photo(x, Vector2((left + right) / 2.0, top + 143.0), sz, (w - 0.5) * 0.04, tex, true, Color("D9C6A2"), Color("B79F7A"), 64.0, 84)
		else:
			x.pencil("This photo's file is gone from the photo folder.", left, right, row + 2)
		x.text("Night %d · %s" % [int(ph.night), ph.clock], left, NbInk.rule(row + 5) - 26, NbInk.FS.small, NbInk.INK)
		x.text(ph.place, left, NbInk.rule(row + 5) + 8, NbInk.FS.small * 0.9, NbInk.PENCIL)
		var armed := nb != null and nb.fish_armed("photo " + ph.file)
		var r := x.button("Sure? Click again" if armed else "Take out", right, NbInk.rule(row + 5), armed)
		buttons.append({"rect": r, "act": func(): nb.drop_photo(ph.file)})
	if int(page.from) == 0:
		var r := x.button("Open the photo folder", right, NbInk.rule(12) + 8, false)
		buttons.append({"rect": r, "act": func(): OS.shell_open(ProjectSettings.globalize_path(PhotoMode.folder))})
