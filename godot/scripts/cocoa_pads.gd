class_name CocoaPads
extends Control
## The four little pixel pads of the sweet side of the kitchen (1.0 "Pouring", "Marshmallows" and "Cookies" blocks): tipping the
## kettle (`pour`), dropping marshmallows into a sliding mug (`drop`), scooping cookie dough onto the tray (`dough`) and the
## Dutch oven's doneness gauge (`oven`, shown while you look at the oven). Same 112x80 pad as stir_game.gd, to the right of the
## crosshair. The game state (kettle, cup, dough, oven) belongs to cocoa.gd, which gets called back when a pad finishes.
## shortcut: no hearts, coin flies or camera punch on a perfect pour; the cat does not lick up a spill (cat PR).

const PAD := Vector2(112, 80)
var _lh := 38.0   ## the label under the pad, as last drawn (`PadFrame.layout` centres the pair)
const CREAM := Color("fff4dc")
const DOUGH_SPOTS := [[30, 34], [56, 34], [82, 34], [30, 56], [56, 56], [82, 56]]

var cc: Cocoa
var pour := {}              ## {fill, tilt, by_key, stop, c, brim, g, p}; empty when not pouring
var drop := {}              ## {t, hx, left, fall, in_mug, gold, sd, wob}
var dough := {}             ## {phase, kinds, sel, t, placed, sd, sel_x, done}
var pad_hold := 0.0         ## the finished pad stays up this long (1.0 MG.padHold)
var _last := ""             ## which pad the hold belongs to: "drop" or "dough"
var _drop_last := {}
var _dough_last := {}
var _t := 0.0
var _dt := 0.0
var art := CozyCocoa.new()  ## every pad here, repainted (art revamp); 1.0's 112x80 numbers doubled when drawn


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = load("res://ui/theme.tres")


func active() -> bool:
	return not pour.is_empty() or not drop.is_empty() or not dough.is_empty()


func _sens() -> float:
	return float(GameState.settings.get("sens", 1.0))


# ---------------------------------------------------------------- pouring (1.0 startPour, finishPour)

func start_pour(by_key: bool, brim: bool) -> void:
	var c := 0.93 if brim else 0.7 + randf() * 0.2
	pour = {"fill": 0.0, "tilt": 0.3, "by_key": by_key, "stop": false, "c": c, "brim": brim,
		"g": Vector2(0.86, 0.99) if brim else Vector2(c - 0.1, c + 0.1), "p": Vector2(0.915, 0.95) if brim else Vector2(c - 0.03, c + 0.03)}
	Sfx.play("ladle")


func _pouring() -> bool:
	return Input.is_physical_key_pressed(KEY_E) if pour.by_key else not pour.stop


func update_pour(dt: float) -> void:
	if _pouring():
		pour.fill += dt * (0.03 + pour.tilt * 0.62)
	if not _pouring() or pour.fill >= 1.06 or not cc.near(Cocoa.KETTLE_AT, 2.6):
		var p := pour
		var f: float = p.fill
		art.burst(124, 100, "perfect" if f >= p.p.x and f <= p.p.y else ("good" if f >= p.g.x and f <= p.g.y else "miss"))
		pour = {}
		cc.on_pour_done(p)


# ---------------------------------------------------------------- marshmallows (1.0 startDrop ... finishDrop)

func start_drop(gold: bool) -> void:
	drop = {"t": 0.0, "hx": 56.0, "left": 3, "fall": [], "in_mug": [], "gold": gold, "sd": randf() * 6.0, "wob": randf() < 0.4}


static func mug_x(d: Dictionary) -> float:
	if d.wob:
		return 56.0 + 22.0 * sin(d.t * 1.2 + d.sd) + 10.0 * sin(d.t * 3.1 + d.sd)
	return 56.0 + 30.0 * sin(d.t * 1.25 + d.sd)


func drop_one() -> void:
	if drop.is_empty() or drop.left <= 0:
		return
	drop.left -= 1
	drop.fall.append({"x": drop.hx, "y": 12.0, "vy": 0.0, "vx": 0.0, "gold": drop.gold and drop.left == 0, "done": false, "in": false, "off": 0.0})
	Sfx.play("tick")


func update_drop(dt: float) -> void:
	var D := drop
	D.t += dt
	var mx := mug_x(D)
	for m in D.fall:
		if m.done:
			continue
		m.vy += 260.0 * dt
		var py: float = m.y
		m.y += m.vy * dt
		m.x += m.vx * dt
		if m.vy > 0.0 and py < 49.0 and m.y >= 49.0:
			var d := absf(m.x - mx)
			if d <= (3.5 if m.gold else 8.0):
				m.done = true
				m["in"] = true
				m.off = clampf(m.x - mx, -6.0, 6.0)
				D.in_mug.append(m)
				art.burst(m.x * 2.0, 98, "perfect" if m.gold else "good")
				Sfx.play("plop")
			elif d <= 13.0:
				m.vx = (-1.0 if m.x < mx else 1.0) * 45.0   # clips the rim and bounces off
				m.vy = -75.0
				Sfx.play("tick")
		if not m.done and m.y >= 68.0:
			m.done = true
			m.y = 68.0
			m.vx = 0.0
			art.burst(m.x * 2.0, 136, "miss")
	if (D.left <= 0 and D.fall.all(func(m): return m.done)) or D.t > 14.0:
		_drop_last = D
		drop = {}
		pad_hold = 0.7
		_last = "drop"
		cc.on_drop_done(D)


# ---------------------------------------------------------------- dough (1.0 startDough, doughClick, finishDough)

func start_dough(kinds: Array) -> void:
	dough = {"phase": "pick" if kinds.size() > 1 else "scoop", "kinds": kinds, "sel": maxi(0, kinds.find(GameState.n.get("lastDough", "choc"))),
		"t": 0.0, "placed": [], "sd": randf() * 6.0, "sel_x": 0.0, "done": false}


static func dough_x(D: Dictionary) -> float:
	return 56.0 + 38.0 * sin(D.t * (1.6 + D.placed.size() * 0.08) + D.sd)


func dough_click() -> void:
	var D := dough
	if D.is_empty():
		return
	if D.phase == "pick":
		D.phase = "scoop"
		D.t = 0.0
		GameState.n["lastDough"] = D.kinds[D.sel]
		Sfx.play("pickup")
		return
	if D.placed.size() >= 6 or D.done:
		return
	var spot: Array = DOUGH_SPOTS[D.placed.size()]
	var hx := dough_x(D)
	var d := absf(hx - spot[0])
	var grade := "perfect" if d <= 4.0 else ("good" if d <= 8.0 else "miss")
	D.placed.append({"x": hx, "y": spot[1], "grade": grade})
	art.burst(hx * 2.0, spot[1] * 2.0, grade)
	Sfx.play("plop")
	if grade != "miss":
		Sfx.combo(D.placed.filter(func(q): return q.grade != "miss").size(), grade == "perfect")   # 1.0 comboNote
	if D.placed.size() >= 6:
		D.done = true
		pad_hold = 0.7
		_last = "dough"
		get_tree().create_timer(0.45).timeout.connect(_finish_dough.bind(D))


func _finish_dough(D: Dictionary) -> void:
	if dough != D:
		return
	_dough_last = D
	dough = {}
	_last = "dough"
	cc.on_dough_done(D)


func update_dough(dt: float) -> void:
	dough.t += dt
	if not cc.near(Cocoa.KIT_AT, 2.6):
		dough = {}
		cc.note("You leave the dough for later.")


# ---------------------------------------------------------------- frame and input

func _process(dt: float) -> void:
	_t += dt
	_dt = dt
	pad_hold = maxf(0.0, pad_hold - dt)
	if not pour.is_empty():
		update_pour(dt)
	if not drop.is_empty():
		update_drop(dt)
	if not dough.is_empty():
		update_dough(dt)
	queue_redraw()


func _input(e: InputEvent) -> void:
	if GameState.ui_open or not active():
		return
	var click: bool = (e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_E) \
		or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT)
	if e is InputEventMouseMotion:
		if not pour.is_empty():
			pour.tilt = clampf(pour.tilt - e.relative.y * 0.004 * _sens(), 0.0, 1.0)
		elif not drop.is_empty():
			drop.hx = clampf(drop.hx + e.relative.x * 0.09 * _sens(), 8.0, 104.0)
		elif not dough.is_empty() and dough.phase == "pick":
			dough.sel_x += e.relative.x * 0.02 * _sens()
			if absf(dough.sel_x) > 1.0:
				dough.sel = clampi(dough.sel + int(signf(dough.sel_x)), 0, dough.kinds.size() - 1)
				dough.sel_x = 0.0
				Sfx.play("tick")   # 1.0 stirs the cookie choice with a tick
		get_viewport().set_input_as_handled()   # the view does not turn while a pad is up
	elif click:
		if not pour.is_empty():
			if not pour.by_key and e is InputEventMouseButton:
				pour.stop = true
		elif not drop.is_empty():
			drop_one()
		elif not dough.is_empty():
			dough_click()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- drawing

func _wanted() -> String:
	if GameState.ui_open:
		return ""
	if not pour.is_empty():
		return "pour"
	if not drop.is_empty() or (pad_hold > 0.0 and _last == "drop" and not _drop_last.is_empty()):
		return "drop"
	if not dough.is_empty() or (pad_hold > 0.0 and _last == "dough" and not _dough_last.is_empty()):
		return "dough"
	if cc.oven_pad_wanted():
		return "oven"
	return ""


func _draw() -> void:
	var kind := _wanted()
	if kind == "":
		art.hide()
		return
	var n: Dictionary = GameState.n
	var t := float(n.get("time", 0.0))
	var text := ""
	match kind:
		"pour":
			var P := pour
			art.draw_pour(_dt, P, _pouring(), t)
			text = "Mouse up tips the kettle further · %s%s" % ["let go of E" if P.by_key else "click", " right at the brim" if P.brim else " on the gold line"]
		"drop":
			var live := not drop.is_empty()
			var D := drop if live else _drop_last
			art.draw_drop(_dt, D, live, mug_x(D), t)
			text = "Line up with the mouse · E or click to drop" + (" · the last one is golden!" if D.gold and D.left == 1 else "") if live else ""
		"dough":
			var live := not dough.is_empty()
			var D := dough if live else _dough_last
			if live and D.phase == "pick":
				art.draw_pick(_dt, D, Cocoa.COOKIE, t)
				text = "%s · mouse left or right to choose · click or E to pick" % Cocoa.COOKIE[D.kinds[D.sel]].name
			else:
				art.draw_dough(_dt, D, live, D.kinds[D.sel], Cocoa.COOKIE, dough_x(D), t)
				text = "Drop the dough on each mark · " + ("click or E" if live and not D.done else "all six on the tray")
		"oven":
			var oven: String = n.get("oven", "empty")
			var b := float(n.get("ovenB", 0.0)) if oven == "ready" else 0.0
			art.draw_oven(_dt, oven, b, n.get("ovenType", "choc"), int(n.get("ovenMade", 6)), Cocoa.COOKIE, t)
			text = "Baking · they start to brown soon" if oven == "baking" else ("Burning! Take them out · E" if b > 1.0 else "Take them out while they are golden · E")
	_lh = art.present(self, _dt, text, _lh)
