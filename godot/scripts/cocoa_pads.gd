class_name CocoaPads
extends Control
## The four little pixel pads of the sweet side of the kitchen (1.0 "Pouring", "Marshmallows" and "Cookies" blocks): holding the
## kettle over a mug (`pour`), dropping marshmallows into a sliding mug (`drop`), rolling and cutting cookie dough (`dough`), icing the cookies (`deco`) and the
## Dutch oven's doneness gauge (`oven`, shown while you look at the oven). Same 112x80 pad as stir_game.gd, to the right of the
## crosshair. The game state (kettle, cup, dough, oven) belongs to cocoa.gd, which gets called back when a pad finishes.
## shortcut: no hearts, coin flies or camera punch on a perfect pour; the cat does not lick up a spill (cat PR).

const PAD := Vector2(112, 80)
var _lh := 38.0   ## the label under the pad, as last drawn (`PadFrame.layout` centres the pair)
const CREAM := Color("fff4dc")

var cc: Cocoa
var pour := {}              ## {sim, fill, brim, g, p, hold, calm}; empty when not pouring
var drop := {}              ## {t, hx, left, fall, in_mug, gold, sd, wob}
var dough := {}             ## {phase, kinds, sel, t, placed, sd, sel_x, done}
var pad_hold := 0.0         ## the finished pad stays up this long (1.0 MG.padHold)
var _last := ""             ## which pad the hold belongs to: "drop" or "dough"
var _pour_last := {}
var pour_hold := 0.0        ## the graded mug stays up this long, its cocoa settling, before the marshmallows
var _roll_at := Vector2.ZERO   ## the pin (or icing bag) last frame, for how fast it moves
var _drop_last := {}
var _dough_last := {}
var deco_state := {}        ## {todo, at, t, cur, hold, dots, stray, res, done, shape, line, hit}
var _deco_last := {}
var _speed_now := 0.0
var _t := 0.0
var _dt := 0.0
var art := CozyCocoa.new()  ## every pad here, repainted (art revamp); 1.0's 112x80 numbers doubled when drawn


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = load("res://ui/theme.tres")


func active() -> bool:
	return not pour.is_empty() or not drop.is_empty() or not dough.is_empty() or not deco_state.is_empty()


func _sens() -> float:
	return float(GameState.settings.get("sens", 1.0))


# ---------------------------------------------------------------- pouring (Kevin 2026-12-25, after Dave the Diver's tea)
## Hold E or the mouse button and the kettle leans in and pours; let go to stop. What is in the air still lands, so you let
## go a little before the line. The cocoa itself is CocoaPour. `hold` is null for the real buttons; checks set true or false.

const POUR_MIN := 0.12      ## less than this is a slip of the finger: the pour goes on
const POUR_SHOW := 1.25     ## the graded mug and its sign stay up this long

func start_pour(brim: bool) -> void:
	var c := 0.93 if brim else 0.7 + randf() * 0.2
	pour = {"sim": CocoaPour.new(), "fill": 0.0, "brim": brim, "hold": null, "calm": 0.0,
		"g": Vector2(0.86, 0.99) if brim else Vector2(c - 0.1, c + 0.1), "p": Vector2(0.915, 0.95) if brim else Vector2(c - 0.03, c + 0.03)}
	Sfx.play("kettle_lid")


func _pouring() -> bool:
	if pour.hold != null:
		return pour.hold
	return Input.is_physical_key_pressed(KEY_E) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)


func update_pour(dt: float) -> void:
	var sim: CocoaPour = pour.sim
	var near := cc.near(Cocoa.KETTLE_AT, 2.6)
	var hold: bool = near and pour.fill < 1.06 and _pouring()
	sim.step(dt, hold)
	pour.fill = sim.fill()
	if not sim.air.is_empty():   # higher as the mug fills: you can stop by ear
		Sfx.hold("cocoa", 0.6, 0.8 + minf(pour.fill, 1.0) * 0.75)
	if not near and pour.fill < POUR_MIN:
		pour = {}
		cc.note("You leave the kettle for later.")
		return
	pour.calm = pour.calm + dt if not hold and sim.quiet() and pour.fill >= POUR_MIN else 0.0
	if pour.calm < 0.12 and near:
		return
	var p := pour
	var f: float = p.fill
	p["grade"] = "perfect" if f >= p.p.x and f <= p.p.y else ("good" if f >= p.g.x and f <= p.g.y else "miss")
	p["gt"] = 0.0
	art.burst_quiet(CocoaPour.MX, CocoaPour.level_y(minf(f, 1.0)), p.grade)
	pour = {}
	_pour_last = p
	pour_hold = POUR_SHOW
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
	Sfx.play("mallow_take")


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
				Sfx.play("mallow_plop")
			elif d <= 13.0:
				m.vx = (-1.0 if m.x < mx else 1.0) * 45.0   # clips the rim and bounces off
				m.vy = -75.0
				Sfx.play("pick_look")
		if not m.done and m.y >= 68.0:
			m.done = true
			m.y = 68.0
			m.vx = 0.0
			art.burst(m.x * 2.0, 136, "miss")
	if (D.left <= 0 and D.fall.all(func(m): return m.done)) or D.t > 14.0:
		_drop_last = D
		drop = {}
		pad_hold = 1.3   # long enough to see the last one bob and soften
		_last = "drop"
		cc.on_drop_done(D)


# ---------------------------------------------------------------- dough: roll it out, then cut six cookies (Kevin 2026-12-15)
## The roll: the dough starts as a ball in the middle of a 14 x 8 grid of thickness cells. Moving the pin pushes the thick
## dough the way you roll and evens it out under the pin; dough is never lost, so a good sheet is one that is spread
## evenly. The cut: a cutter (round, star, tree, mitten; wheel or right click swaps) on the mouse; each click cuts one, six in
## all. A cut over even dough is perfect, over a thick lump good (puffy), over too little dough or an earlier cut a miss.

func start_dough(kinds: Array) -> void:
	dough = {"phase": "pick" if kinds.size() > 1 else "roll", "kinds": kinds, "sel": maxi(0, kinds.find(GameState.n.get("lastDough", "choc"))),
		"t": 0.0, "placed": [], "sd": randf() * 6.0, "sel_x": 0.0, "done": false, "grid": DoughSheet.ball(), "cur": Vector2(112, 88), "shape": 0}


func dough_click() -> void:
	var D := dough
	if D.is_empty():
		return
	match D.phase:
		"pick":
			D.phase = "roll"
			D.t = 0.0
			GameState.n["lastDough"] = D.kinds[D.sel]
			Sfx.play("pick_take")
		"roll":
			if D.t < 0.4:
				return
			D.phase = "cut"
			D.t = 0.0
			D.look = D.grid.duplicate()   # drawn as rolled; the cuts show as holes
			var e := DoughSheet.evenness(D.grid)
			art.burst(112, 60, "perfect" if e >= 0.8 else ("good" if e >= 0.55 else "miss"))
			Sfx.play("cookie_peel")
		"cut":
			dough_cut(D.cur)


func dough_cut(p: Vector2) -> void:
	var D := dough
	if D.is_empty() or D.phase != "cut" or D.placed.size() >= 6 or D.done:
		return
	var grade := DoughSheet.cut_grade(D.grid, p)
	D.placed.append({"px": p.x, "py": p.y, "grade": grade, "shape": Cocoa.SHAPES[D.shape]})
	DoughSheet.cut(D.grid, p)   # the cutter takes the dough under it, good or not
	art.burst(p.x, p.y, grade)
	Sfx.play("cookie_cut")
	if grade != "miss":
		Sfx.combo(D.placed.filter(func(q): return q.grade != "miss").size(), grade == "perfect")   # 1.0 comboNote
	if D.placed.size() >= 6:
		D.done = true
		pad_hold = 0.7
		_last = "dough"
		get_tree().create_timer(0.45).timeout.connect(_finish_dough.bind(D))


func dough_swap(step: int) -> void:
	if not dough.is_empty() and dough.phase == "cut":
		dough.shape = posmod(dough.shape + step, Cocoa.SHAPES.size())
		Sfx.play("pick_look")


## How fast a pad's cursor moves, in pad pixels a second, smoothed (mouse events land unevenly between frames).
func _speed(at: Vector2, dt: float) -> float:
	var v := at.distance_to(_roll_at) / maxf(dt, 0.001)
	_roll_at = at
	_speed_now = lerpf(_speed_now, minf(v, 900.0), 1.0 - exp(-dt * 14.0))
	return _speed_now


func _finish_dough(D: Dictionary) -> void:
	if dough != D:
		return
	_dough_last = D
	dough = {}
	_last = "dough"
	cc.on_dough_done(D)


func update_dough(dt: float) -> void:
	dough.t += dt
	if dough.phase == "roll":
		Sfx.hold("roll", clampf(_speed(dough.cur, dt) / 260.0, 0.0, 1.0), clampf(0.8 + _speed_now / 900.0, 0.8, 1.35))
	if not cc.near(Cocoa.KIT_AT, 2.6):
		dough = {}
		cc.note("You leave the dough for later.")


# ---------------------------------------------------------------- decorating: pipe icing along the dotted line (bonus tips)
## Up to three plain cookies, one at a time, big in the middle with a dotted line inside its edge. Hold the click (or E)
## to pipe; covering the line and not much else is perfect. A cookie moves on once its line is nearly all covered and you
## let go, or after 8 s.

func start_deco() -> void:
	var n: Dictionary = GameState.n
	var todo := []
	var shapes: Array = n.get("cookieShapes", [])
	var deco: Array = n.get("cookieDeco", [])
	for i in shapes.size():
		if i >= deco.size() or not deco[i]:
			todo.append(i)
	if todo.is_empty():
		return
	deco_state = {"todo": todo.slice(0, 3), "at": 0, "t": 0.0, "cur": Vector2(112, 84), "hold": false, "dots": [], "stray": 0,
		"res": [], "done": false}
	_deco_cookie()


func _deco_cookie() -> void:
	var D := deco_state
	var i: int = D.todo[D.at]
	var shape: String = GameState.n.cookieShapes[i]
	D.shape = shape
	D.line = CozyCookie.icing_line(shape, GameState.n.get("cookieType", "choc"), CozyCookie.DECO_AT, CozyCookie.DECO_R)
	D.hit = []
	D.hit.resize(D.line.size())
	D.hit.fill(false)
	D.dots = []
	D.stray = 0
	D.t = 0.0


func deco_cover() -> float:
	var D := deco_state
	return D.hit.count(true) / float(maxi(1, D.hit.size()))


func _pipe(p: Vector2) -> void:
	var D := deco_state
	if not D.dots.is_empty() and p.distance_to(D.dots[D.dots.size() - 1]) < 1.5:
		return
	D.dots.append(p)
	var near := false
	for k in D.line.size():
		if p.distance_to(D.line[k]) <= 3.5:
			D.hit[k] = true
			near = true
	if not near:
		D.stray += 1


func update_deco(dt: float) -> void:
	var D := deco_state
	if D.done:
		return
	D.t += dt
	var sp := _speed(D.cur, dt)
	if D.hold:
		_pipe(D.cur)
		Sfx.hold("ice", 0.4 + clampf(sp / 120.0, 0.0, 0.6), 0.9 + clampf(sp / 400.0, 0.0, 0.35))
	var cov := deco_cover()
	if (cov >= 0.9 and not D.hold and D.t > 0.5) or D.t > 8.0:
		var sf: float = D.stray / float(maxi(1, D.dots.size()))
		var grade := "perfect" if cov >= 0.85 and sf < 0.2 else ("good" if cov >= 0.5 else "miss")
		D.res.append(grade)
		art.burst(CozyCookie.DECO_AT.x, CozyCookie.DECO_AT.y - 20, grade)
		Sfx.play("sprinkles" if grade != "miss" else "aw")
		D.at += 1
		if D.at >= D.todo.size():
			D.done = true
			D.hold = false
			pad_hold = 0.8
			_last = "deco"
			get_tree().create_timer(0.5).timeout.connect(_finish_deco.bind(D))
		else:
			_deco_cookie()
	if not cc.near(Cocoa.KIT_AT, 2.6):
		deco_state = {}
		cc.note("You leave the icing for later.")


func _finish_deco(D: Dictionary) -> void:
	if deco_state != D:
		return
	_deco_last = D
	deco_state = {}
	cc.on_deco_done(D)


# ---------------------------------------------------------------- frame and input

func _process(dt: float) -> void:
	_t += dt
	_dt = dt
	pad_hold = maxf(0.0, pad_hold - dt)
	if not pour.is_empty() and not GameState.ui_open:   # a menu holds the pour, it does not end it
		update_pour(dt)
	if pour_hold > 0.0:
		pour_hold -= dt
		_pour_last.gt += dt
		_pour_last.sim.step(dt, false, true)   # the kettle goes, the cocoa settles
	elif not drop.is_empty():
		update_drop(dt)
	if not dough.is_empty():
		update_dough(dt)
	if not deco_state.is_empty():
		update_deco(dt)
	queue_redraw()


func _input(e: InputEvent) -> void:
	if GameState.ui_open or not active():
		return
	var click: bool = (e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_E) \
		or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT)
	if e is InputEventMouseMotion:
		if not drop.is_empty():
			drop.hx = clampf(drop.hx + e.relative.x * 0.09 * _sens(), 8.0, 104.0)
		elif not dough.is_empty() and dough.phase == "pick":
			dough.sel_x += e.relative.x * 0.02 * _sens()
			if absf(dough.sel_x) > 1.0:
				dough.sel = clampi(dough.sel + int(signf(dough.sel_x)), 0, dough.kinds.size() - 1)
				dough.sel_x = 0.0
				Sfx.play("pick_look")   # 1.0 stirs the cookie choice with a tick
		elif not dough.is_empty():
			var was: Vector2 = dough.cur
			dough.cur = (was + e.relative * 0.22 * _sens()).clamp(Vector2(14, 30), Vector2(210, 148))
			if dough.phase == "roll":
				DoughSheet.roll(dough.grid, was, dough.cur)
		elif not deco_state.is_empty():
			deco_state.cur = (deco_state.cur + e.relative * 0.16 * _sens()).clamp(Vector2(20, 20), Vector2(204, 150))
		get_viewport().set_input_as_handled()   # the view does not turn while a pad is up
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_RIGHT]:
		if not dough.is_empty():
			dough_swap(-1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		get_viewport().set_input_as_handled()   # not the hotbar
	elif not deco_state.is_empty() and ((e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT) \
			or (e is InputEventKey and not e.echo and e.physical_keycode == KEY_E)):
		deco_state.hold = e.pressed and not deco_state.done   # hold to pipe
		get_viewport().set_input_as_handled()
	elif click:
		if not drop.is_empty():
			if pour_hold <= 0.0:   # not while the full mug is still showing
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
	if pour_hold > 0.0:
		return "pour"
	if not drop.is_empty() or (pad_hold > 0.0 and _last == "drop" and not _drop_last.is_empty()):
		return "drop"
	if not dough.is_empty() or (pad_hold > 0.0 and _last == "dough" and not _dough_last.is_empty()):
		return "dough"
	if not deco_state.is_empty() or (pad_hold > 0.0 and _last == "deco" and not _deco_last.is_empty()):
		return "deco"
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
			var live := not pour.is_empty()
			var P := pour if live else _pour_last
			art.draw_pour(_dt, P, t)
			text = "" if not live else "Hold E or click to pour · let go just before the gold line" + (", right at the brim" if P.brim else "")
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
			elif D.phase == "roll":
				art.draw_roll(_dt, D, D.kinds[D.sel], Cocoa.COOKIE, t)
				text = "Roll the dough out evenly with the mouse · E or click when it is flat"
			else:
				art.draw_cut(_dt, D, live, D.kinds[D.sel], Cocoa.COOKIE, t)
				text = ("%s cutter · wheel or right click swaps · E or click to cut (%d left)" % [Cocoa.SHAPE_NAME[Cocoa.SHAPES[D.shape]], 6 - D.placed.size()]) \
					if live and not D.done else "Six cookies cut"
		"deco":
			var live := not deco_state.is_empty()
			var D := deco_state if live else _deco_last
			art.draw_deco(_dt, D, live, GameState.n.get("cookieType", "choc"), Cocoa.COOKIE, t)
			text = "Hold click or E to pipe icing along the dots · cookie %d of %d" % [mini(D.at + 1, D.todo.size()), D.todo.size()] if live and not D.done else "Iced!"
		"oven":
			var oven: String = n.get("oven", "empty")
			var b := float(n.get("ovenB", 0.0)) if oven == "ready" else 0.0
			art.draw_oven(_dt, oven, b, n.get("ovenType", "choc"), int(n.get("ovenMade", 6)), Cocoa.COOKIE.merged(Cocoa.LOAVES), t, n.get("ovenShapes", []))
			var it := "it" if Cocoa.LOAVES.has(n.get("ovenType", "")) else "them"
			text = "Baking · it starts to brown soon" if oven == "baking" else (("Burning! Take %s out · E" if b > 1.0 else "Take %s out at the gold · E") % it)
	_lh = art.present(self, _dt, text, _lh)
