class_name CocoaPads
extends Control
## The four little pixel pads of the sweet side of the kitchen (1.0 "Pouring", "Marshmallows" and "Cookies" blocks): tipping the
## kettle (`pour`), dropping marshmallows into a sliding mug (`drop`), scooping cookie dough onto the tray (`dough`) and the
## Dutch oven's doneness gauge (`oven`, shown while you look at the oven). Same 112x80 pad as stir_game.gd, to the right of the
## crosshair. The game state (kettle, cup, dough, oven) belongs to cocoa.gd, which gets called back when a pad finishes.
## shortcut: no pad burst sparks, hearts, coin flies or camera punch on a perfect pour; the cat does not lick up a spill (cat PR).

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
				Sfx.play("plop")
			elif d <= 13.0:
				m.vx = (-1.0 if m.x < mx else 1.0) * 45.0   # clips the rim and bounces off
				m.vy = -75.0
				Sfx.play("tick")
		if not m.done and m.y >= 68.0:
			m.done = true
			m.y = 68.0
			m.vx = 0.0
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
	Sfx.play("plop")
	if grade != "miss":
		Sfx.combo(D.placed.filter(func(q): return q.grade != "miss").size(), grade == "perfect")   # 1.0 comboNote
	if D.placed.size() >= 6:
		D.done = true
		get_tree().create_timer(0.45).timeout.connect(_finish_dough.bind(D))


func _finish_dough(D: Dictionary) -> void:
	if dough != D:
		return
	_dough_last = D
	dough = {}
	pad_hold = 0.7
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
		return
	var lay := PadFrame.layout(size, _lh)
	draw_set_transform(lay.o, 0.0, Vector2(lay.k, lay.k))
	PadFrame.card(self)
	var text := ""
	match kind:
		"pour":
			text = _pour_pad()
		"drop":
			text = _drop_pad()
		"dough":
			text = _dough_pad()
		"oven":
			text = _oven_pad()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if text != "":
		_lh = PadFrame.label(self, lay, text)


func _r(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(x, y, w, h), c)


func _e(cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := i / 24.0 * TAU
		pts.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
	draw_colored_polygon(pts, c)


func _ring(cx: float, cy: float, r0: float, r1: float, c: Color) -> void:
	draw_arc(Vector2(cx, cy), (r0 + r1) * 0.5, 0.0, TAU, 28, c, r1 - r0)


func _l(x0: float, y0: float, x1: float, y1: float, c: Color, w := 1.0) -> void:
	draw_line(Vector2(x0, y0), Vector2(x1, y1), c, w)


func _star(x: float, y: float, on: bool) -> void:
	var c := Color("ffd86b") if on else Color(1, 0.94, 0.85, 0.25)
	_r(x + 2, y, 2, 6, c)
	_r(x, y + 2, 6, 2, c)
	_r(x + 1, y + 1, 4, 4, c)


# the pouring pad (1.0 drawPourPad)
func _pour_pad() -> String:
	var P := pour
	var pouring := _pouring()
	var mx := 62.0
	var top := 30.0
	var bot := 73.0
	var in_top := 33.0
	var in_bot := 70.0
	var lvl := func(f: float) -> float: return in_bot - clampf(f, 0.0, 1.06) * (in_bot - in_top)
	var ink := Color("2b1d1a")
	_ring(mx - 17, 51, 4, 8, ink)
	_ring(mx - 17, 51, 5, 7, Color("d24e3c"))
	_r(mx - 15, top - 1, 30, bot - top + 2, ink)
	_r(mx - 14, top, 28, bot - top, Color("d24e3c"))
	_r(mx - 14, top, 3, bot - top, Color("f48a6a"))
	_r(mx + 10, top, 4, bot - top, Color("962f2a"))
	_r(mx - 12, top + 18, 24, 3, Color("fff2da"))
	_r(mx - 11, in_top, 22, in_bot - in_top, Color("3a1e14"))
	var gy0: float = lvl.call(P.g.y)
	var gy1: float = lvl.call(P.g.x)
	var py0: float = lvl.call(P.p.y)
	var py1: float = lvl.call(P.p.x)
	_r(mx + 16, gy0, 3, gy1 - gy0, Color(0.59, 0.78, 0.51, 0.85))
	_r(mx + 16, py0, 4, maxf(1.0, py1 - py0), Color("ffd86b"))
	for i in range(int(mx) - 11, int(mx) + 11, 2):
		_r(i, roundf((py0 + py1) / 2.0), 1, 1, Color(1, 0.85, 0.42, 0.8))
	var fy: float = lvl.call(minf(1.0, P.fill))
	if P.fill > 0.0:
		_r(mx - 11, fy, 22, in_bot - fy, Color("7a4a2a"))
		_r(mx - 11, fy, 22, 1, Color("b98058"))
		for i in range(int(mx) - 11, int(mx) + 11):
			if (i * 7 + int(_t * 8.0)) % 5 == 0:
				_r(i, fy - 1, 1, 1, Color("e8cba8"))
	if P.fill > 1.0:
		for i in 4:
			var yy := top + fmod(_t * 30.0 + i * 9.0, 30.0)
			_r(mx - 15 + (i % 2) * 29, yy, 1, 3, Color("7a4a2a"))
	var tilt: float = P.tilt
	var kx := 26.0
	var ky := 15.0 + tilt * 2.0
	var ang := -0.75 + tilt * 1.25
	var tip_x := kx + 14.0 + cos(ang) * 9.0
	var tip_y := ky + 1.0 + sin(ang) * 9.0
	_l(kx + 9, ky + 2, tip_x, tip_y, ink, 4)
	_l(kx + 9, ky + 2, tip_x, tip_y, Color("c97a3a"), 2)
	_e(kx, ky + 1, 13, 10, ink)
	_e(kx, ky, 12, 9, Color("c97a3a"))
	_e(kx - 3, ky - 3, 6, 4, Color("e8a060"))
	_r(kx - 7, ky - 5, 3, 1, Color("ffe0b0"))
	var kn := -PI / 2.0 + tilt * 0.6
	_r(kx + cos(kn) * 9 - 2, ky + sin(kn) * 8 - 2, 4, 3, ink)
	_l(kx - 10, ky - 4, kx - 2 + tilt * 3, ky - 13, ink, 2)
	if pouring and tilt > 0.03 and P.fill < 1.06:
		var w := 3 if tilt > 0.6 else (2 if tilt > 0.25 else 1)
		var wob := sin(_t * 30.0) * 0.4
		var y := int(tip_y)
		while y < fy:
			_r(tip_x - floorf(w / 2.0) + wob * (y - tip_y) / 40.0, y, w, 1, Color("7a4a2a"))
			y += 1
		_r(tip_x - floorf(w / 2.0), tip_y, 1, maxf(0.0, fy - tip_y), Color(0.78, 0.55, 0.39, 0.6))
		for i in w + 1:
			_r(tip_x - 2 + i * 2 + roundf(sin(_t * 25.0 + i)), fy - 1 - (i % 2), 1, 1, Color("b98058"))
	elif pouring and tilt <= 0.03 and int(_t * 3.0) % 2 == 1:
		_r(tip_x, tip_y + 2 + fmod(_t * 20.0, 8.0), 1, 2, Color("7a4a2a"))
	if P.fill > 0.2:
		for i in 3:
			var ph := fmod(_t * 0.6 + i * 0.33, 1.0)
			_r(mx - 5 + i * 5 + sin(_t * 2.0 + i) * 2, top - 3 - ph * 14, 1, 2, Color(1, 0.97, 0.94, 0.5 - ph * 0.5))
	return "Mouse up tips the kettle further · %s%s" % ["let go of E" if P.by_key else "click", " right at the brim" if P.brim else " on the gold line"]


func _mallow(cx: float, cy: float, gold: bool) -> void:
	_r(cx - 3, cy - 3, 7, 7, Color("2b1d1a"))
	_r(cx - 2, cy - 2, 5, 5, Color("ffd86b") if gold else Color("fff9ee"))
	_r(cx - 2, cy + 1, 5, 1, Color("d9962a") if gold else Color("e6d8cc"))
	_r(cx - 2, cy - 2, 1, 1, Color.WHITE)


# the marshmallow pad (1.0 drawDropPad)
func _drop_pad() -> String:
	var D := drop if not drop.is_empty() else _drop_last
	var live := not drop.is_empty()
	var mx := mug_x(D)
	var ink := Color("2b1d1a")
	_r(4, 72, 104, 4, Color("5e3720"))
	_r(4, 72, 104, 1, Color("bc7f45"))
	_ring(mx + 13, 60, 3, 6, ink)
	_ring(mx + 13, 60, 4, 5, Color("d24e3c"))
	_r(mx - 11, 50, 22, 22, ink)
	_r(mx - 10, 51, 20, 21, Color("d24e3c"))
	_r(mx - 10, 51, 3, 21, Color("f48a6a"))
	_r(mx + 7, 51, 3, 21, Color("962f2a"))
	_r(mx - 9, 51, 18, 2, Color("7a4a2a"))
	_r(mx - 9, 63, 18, 2, Color("fff2da"))
	for i in D.in_mug.size():
		var m: Dictionary = D.in_mug[i]
		_mallow(mx + m.off, 49 + sin(_t * 3.0 + i) * 0.6, m.gold)
	for m in D.fall:
		if not m["in"]:
			_mallow(m.x, m.y, m.gold)
	if live and D.left > 0:
		var g: bool = D.gold and D.left == 1
		var y := 18
		while y < 46:
			_r(D.hx, y, 1, 2, Color(1, 0.96, 0.91, 0.28))
			y += 4
		_mallow(D.hx, 10, g)
		_r(D.hx - 4, 5, 9, 2, Color("e8b48a"))
		_r(D.hx - 4, 4, 9, 1, ink)
	for i in D.left:
		_mallow(PAD.x - 8 - i * 9, 7, false)
	return "Line up with the mouse · E or click to drop" + (" · the last one is golden!" if D.gold and D.left == 1 else "") if live else ""


# ---------------------------------------------------------------- cookies on the pad

static func cookie_col(k: String, b: float) -> Color:
	var C: Dictionary = Cocoa.COOKIE[k]
	var d := Color.hex((C.dough << 8) | 0xFF)
	var g := Color.hex((C.gold << 8) | 0xFF)
	var u := Color.hex((C.burnt << 8) | 0xFF)
	b = maxf(b, 0.0)
	return d.lerp(g, b / 0.5) if b <= 0.5 else g.lerp(u, clampf((b - 0.5) / 0.7, 0.0, 1.0))


func _ginger(cx: float, cy: float, r: float, b: float, raw: bool) -> void:
	var col := cookie_col("ginger", b)
	var parts := [[0, -0.55, 0.36, 0.34], [0, 0.05, 0.42, 0.46], [-0.55, -0.08, 0.34, 0.17], [0.55, -0.08, 0.34, 0.17], [-0.25, 0.62, 0.18, 0.34], [0.25, 0.62, 0.18, 0.34]]
	for p in parts:
		_e(cx + p[0] * r + 0.5, cy + p[1] * r + 1, p[2] * r, p[3] * r, Color(0.08, 0.04, 0.02, 0.35))
	for p in parts:
		_e(cx + p[0] * r, cy + p[1] * r, p[2] * r, p[3] * r, col)
	if raw:
		return
	var ic := Color("fff8ee")
	_r(cx - r * 0.15, cy - r * 0.62, 1, 1, ic)
	_r(cx + r * 0.1, cy - r * 0.62, 1, 1, ic)
	var dy := [-0.1, 0.15, 0.4]
	for i in 3:
		_r(cx, cy + dy[i] * r, 1, 1, Color("4e9a4e") if i == 1 else Color("d23a3a"))
	_r(cx - r * 0.85, cy - r * 0.12, 1, 2, ic)
	_r(cx + r * 0.8, cy - r * 0.12, 1, 2, ic)


func _cookie(cx: float, cy: float, r: float, k: String, b: float, raw: bool) -> void:
	if k == "ginger":
		_ginger(cx, cy, r, b, raw)
		return
	var col := cookie_col(k, b)
	var sd := roundf(cx * 7.0 + cy * 3.0)
	var C: Dictionary = Cocoa.COOKIE[k]
	_e(cx + 0.5, cy + 1, r, r * 0.8, Color(0.08, 0.04, 0.02, 0.35))
	_e(cx, cy, r, r * (0.85 if raw else 0.8), col)
	if not raw and b > 0.25:
		var d := Color.hex((C.dough << 8) | 0xFF)
		var g := Color.hex((C.gold << 8) | 0xFF)
		_e(cx, cy, r * 0.7, r * 0.55, d.lerp(g, minf(1.0, b / 0.5) * 0.6))
	if k == "choc":
		for i in (2 if raw else 4):
			var a := sd + i * 2.1
			var q := r * (0.25 + (i % 2) * 0.3)
			_r(cx + cos(a) * q, cy + sin(a) * q * 0.8, 2, 1, Color("3e2416"))
	if k == "snick":
		for i in 6:
			var a := sd + i * 1.3
			var q := r * (0.2 + (i % 3) * 0.22)
			_r(cx + cos(a) * q, cy + sin(a) * q * 0.8, 1, 1, Color("8e5228"))
	if k == "sugar" and not raw:
		var sp := [Color("f2a0b6"), Color("95c4e8"), Color("f5d677"), Color("fff8ee")]
		for i in 6:
			var a := sd + i * 1.1
			var q := r * (0.2 + (i % 3) * 0.2)
			_r(cx + cos(a) * q, cy + sin(a) * q * 0.8, 1, 1, sp[i % 4])
	_r(cx - r * 0.45, cy - r * 0.5, 2, 1, Color(1, 0.97, 0.9, 0.5))


# the dough pad (1.0 drawDoughPad)
func _dough_pad() -> String:
	var D := dough if not dough.is_empty() else _dough_last
	var live := not dough.is_empty()
	if live and D.phase == "pick":
		var n: int = D.kinds.size()
		for i in n:
			var cx := 34.0 + i * 44.0 if n == 2 else 14.0 + i * (PAD.x - 28.0) / (n - 1)
			var on: bool = i == D.sel
			var bob := sin(_t * 5.0) * 1.2 if on else 0.0
			if on:
				_e(cx, 40, 14, 13, Color(1, 0.85, 0.42, 0.25))
				_ring(cx, 40, 12.6, 13.8, Color("ffd86b"))
			_cookie(cx, 40 + bob, 10, D.kinds[i], 0.5, false)
			if not on:
				_e(cx, 40, 10.5, 10.5, Color(0.102, 0.067, 0.051, 0.45))   # 1.0 draws the others at alpha .55; a pad has no per-draw alpha, so the card colour goes over them
		return "%s · mouse left or right to choose · click or E to pick" % Cocoa.COOKIE[D.kinds[D.sel]].name
	var kind: String = D.kinds[D.sel]
	var placed: Array = D.placed
	_r(9, 19, 94, 54, Color("2b1d1a"))
	_r(10, 20, 92, 52, Color("8e979e"))
	_r(11, 21, 90, 50, Color("b4bcc2"))
	_r(11, 21, 90, 1, Color("e6ebee"))
	_r(11, 21, 1, 50, Color("d3d9dd"))
	for i in 6:
		if i < placed.size():
			continue
		var s: Array = DOUGH_SPOTS[i]
		var cur: bool = i == placed.size() and live and not D.done
		var pulse := 0.5 + 0.5 * sin(_t * 6.0)
		_ring(s[0], s[1], 6, 7, Color(0.75, 0.89, 0.66, 0.85) if cur else Color(1, 1, 1, 0.28))
		if cur:
			_e(s[0], s[1], 3.4 + pulse * 0.6, 3.4 + pulse * 0.6, Color(1, 0.85, 0.42, 0.5))
			_e(s[0], s[1], 2, 2, Color("ffd86b"))
	for i in placed.size():
		var q: Dictionary = placed[i]
		if q.grade == "miss":
			var off: float = (q.x - DOUGH_SPOTS[i][0]) * 0.5
			_e(q.x - off * 0.3, q.y, 8.5, 5, cookie_col(kind, 0.0))
		_cookie(q.x, q.y, 6.0 if q.grade == "perfect" else 5.5, kind, 0.0, true)
	if live and not D.done:
		var row: float = DOUGH_SPOTS[placed.size()][1]
		var hx := dough_x(D)
		_e(hx + 2, row + 3, 5, 3, Color(0.08, 0.04, 0.02, 0.3))
		_l(hx + 3, row - 10, hx + 14, row - 20, Color("2b1d1a"), 3)
		_l(hx + 3, row - 10, hx + 14, row - 20, Color("b0834f"))
		_e(hx, row - 9, 5.5, 4.5, Color("2b1d1a"))
		_e(hx, row - 9.5, 4.5, 3.6, cookie_col(kind, 0.0))
		_r(hx - 2, row - 12, 2, 1, Color("fff8ee"))
	var perf := 0
	for q in placed:
		perf += 1 if q.grade == "perfect" else 0
	for i in 6:
		_star(4 + i * 7, 4, i < perf)
	return "Drop the dough on each mark · " + ("click or E" if live and not D.done else "all six on the tray")


# the oven pad (1.0 drawOvenPad)
func _oven_pad() -> String:
	var n: Dictionary = GameState.n
	var b := float(n.get("ovenB", 0.0)) if n.get("oven") == "ready" else 0.0
	var k: String = n.get("ovenType", "choc")
	var made := int(n.get("ovenMade", 6))
	_e(50, 44, 42, 31, Color("141210"))
	_e(50, 42, 42, 31, Color("3a3634"))
	_e(50, 42, 38, 27, Color("1e1b1a"))
	for i in 14:
		var a := -2.9 + i * 0.11
		_r(50 + cos(a) * 41, 42 + sin(a) * 30, 1, 1, Color("8a827c"))
	_r(22, 26, 56, 33, Color("8e979e"))
	_r(23, 27, 54, 31, Color("a9b1b7"))
	var spots := [[32, 35], [50, 35], [68, 35], [32, 50], [50, 50], [68, 50]]
	for i in mini(made, 6):
		_cookie(spots[i][0], spots[i][1], 6.5, k, b, false)
	if b > 0.9:
		for i in 4:
			var ph := fmod(_t * 0.7 + i * 0.25, 1.0)
			_r(32 + i * 12 + sin(_t * 2.0 + i) * 2, 26 - ph * 20, 2, 2, Color(0.35, 0.31, 0.3, 0.6 - ph * 0.6))
	var gx := 101.0
	var gy0 := 8.0
	var gh := 64.0
	var to_y := func(v: float) -> float: return gy0 + gh - clampf(v / 1.3, 0.0, 1.0) * gh
	_r(gx - 1, gy0 - 1, 7, gh + 2, Color("2b1d1a"))
	for y in int(gh):
		var v := (gh - y) / gh * 1.3
		_r(gx, gy0 + y, 5, 1, cookie_col(k, v))
	_r(gx, to_y.call(0.8), 5, to_y.call(0.2) - to_y.call(0.8), Color(0.59, 0.78, 0.51, 0.55))
	_r(gx, to_y.call(0.63), 5, to_y.call(0.37) - to_y.call(0.63), Color(1, 0.85, 0.42, 0.85))
	if n.get("oven") == "ready":
		var ny: float = to_y.call(b)
		_r(gx - 2, ny - 1, 9, 3, Color("2b1d1a"))
		_r(gx - 1, ny, 7, 1, Color("fff9ee"))
	if n.get("oven") == "baking":
		return "Baking · they start to brown soon"
	return "Burning! Take them out · E" if b > 1.0 else "Take them out while they are golden · E"
