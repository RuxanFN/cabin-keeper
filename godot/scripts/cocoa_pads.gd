class_name CocoaPads
extends Control
## The little pixel pads of the cookies (1.0 "Cookies"): rolling and cutting the dough (`dough`), icing the cookies (`deco`) and the
## Dutch oven's doneness gauge (`oven`, shown while you look at the oven). The game state (dough, oven) belongs to cocoa.gd, which gets
## called back when a pad finishes. Cocoa is poured by hand: cocoa_mug.gd.

const PAD := Vector2(112, 80)
var _lh := 38.0   ## the label under the pad, as last drawn (`PadFrame.layout` centres the pair)
const CREAM := Color("fff4dc")

var cc: Cocoa
var dough := {}             ## {phase, kinds, sel, t, placed, sd, sel_x, done}
var pad_hold := 0.0         ## the finished pad stays up this long (1.0 MG.padHold)
var _last := ""             ## which pad the hold belongs to: "dough" or "deco"
var _roll_at := Vector2.ZERO   ## the pin (or icing bag) last frame, for how fast it moves
var _dough_last := {}
var deco_state := {}        ## {todo, at, t, cur, hold, dots, stray, res, done, shape, line, hit}
var _deco_last := {}
var _speed_now := 0.0
var _t := 0.0
var _dt := 0.0
var art := CozyCookie.new()  ## every pad here, repainted (art revamp); 1.0's 112x80 numbers doubled when drawn


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = load("res://ui/theme.tres")


func active() -> bool:
	return not dough.is_empty() or not deco_state.is_empty()


func _sens() -> float:
	return float(GameState.settings.get("sens", 1.0))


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
		Sfx.hold("ice", 0.4 + clampf(sp / 120.0, 0.0, 0.6), 0.5 + clampf(sp / 400.0, 0.0, 0.25))   # low: thick and creamy
	var cov := deco_cover()
	if (cov >= 0.9 and not D.hold and D.t > 0.5) or D.t > 8.0:
		var sf: float = D.stray / float(maxi(1, D.dots.size()))
		var grade := "perfect" if cov >= 0.85 and sf < 0.2 else ("good" if cov >= 0.5 else "miss")
		D.res.append(grade)
		art.burst(CozyCookie.DECO_AT.x, CozyCookie.DECO_AT.y - 20, grade)
		if grade != "miss":
			Sfx.play("sprinkles")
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
		if not dough.is_empty() and dough.phase == "pick":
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
		if not dough.is_empty():
			dough_click()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- drawing

func _wanted() -> String:
	if GameState.ui_open:
		return ""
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
		"dough":
			var live := not dough.is_empty()
			var D := dough if live else _dough_last
			if live and D.phase == "pick":
				art.draw_pick(_dt, D, Cocoa.COOKIE, t)
				text = "%s · mouse to choose · click or E" % Cocoa.COOKIE[D.kinds[D.sel]].name
			elif D.phase == "roll":
				art.draw_roll(_dt, D, D.kinds[D.sel], Cocoa.COOKIE, t)
				text = "Roll with mouse · E or click when flat"
			else:
				art.draw_cut(_dt, D, live, D.kinds[D.sel], Cocoa.COOKIE, t)
				text = ("%s · wheel swaps · click or E cuts (%d)" % [Cocoa.SHAPE_NAME[Cocoa.SHAPES[D.shape]], 6 - D.placed.size()]) \
					if live and not D.done else "Six cookies cut"
		"deco":
			var live := not deco_state.is_empty()
			var D := deco_state if live else _deco_last
			art.draw_deco(_dt, D, live, GameState.n.get("cookieType", "choc"), Cocoa.COOKIE, t)
			text = "Hold click or E along the dots · %d/%d" % [mini(D.at + 1, D.todo.size()), D.todo.size()] if live and not D.done else "Iced!"
		"oven":
			var oven: String = n.get("oven", "empty")
			var b := float(n.get("ovenB", 0.0)) if oven == "ready" else 0.0
			art.draw_oven(_dt, oven, b, n.get("ovenType", "choc"), int(n.get("ovenMade", 6)), Cocoa.COOKIE.merged(Cocoa.LOAVES), t, n.get("ovenShapes", []))
			var it := "it" if Cocoa.LOAVES.has(n.get("ovenType", "")) else "them"
			text = "Baking" if oven == "baking" else (("Burning! Take %s out · E" if b > 1.0 else "Take %s out at the gold · E") % it)
	_lh = art.present(self, _dt, text, _lh)
