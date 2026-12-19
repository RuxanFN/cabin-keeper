class_name CarRepair
extends Control
## The pixel repair minigames for the keeper's car (car_trip.gd opens one): a 256 x 160 pixel scene drawn at a whole
## number of screen pixels per pixel, worked with the mouse (a pixel mitten is the cursor) by the light of the keeper's
## lantern, which follows it. Three scenes:
##   "dent": the dented panel side on: tap each high spot until it lies flat (car_dents.gd).
##   "engine" (a night stall): looking down into the bay, two to four of these are wrong, picked at random: plug leads
##            popped off (drag each back onto its plug), a crusty battery terminal (scrub it), a frozen fuel line (hold the
##            mitten on it to warm it), a slack fan belt (drag the alternator out until the belt is taut). Then the key on
##            the card: hold to crank, let go while the needle is in the green, and she catches.
##   "flat":  the wheel side on: loosen the five lug nuts in a star (circle the mitten round the lit nut), swap the flat
##            for the spare (drag one off, the other on), then tighten them in the same star.
## A paper card on the right lists the jobs and ticks them off in pencil, with a hint for whatever the mitten is over.
## Esc (or right click) steps away; the progress is kept in `state` (car_trip.gd holds it), so nothing is lost and you
## are never stuck. `done` fires once the last job is finished and the little finish has played.

signal done
signal closed

const W := 256
const H := 160
const BAY_W := 184                 ## the scene; the card (CARD_X, 68 wide) is right of it
const CARD_X := 187.0
## a 3 x 5 pixel font, rows top to bottom, for the card and the tags
const F3 := {
	"A": "010101111101101", "B": "110101110101110", "C": "011100100100011", "D": "110101101101110", "E": "111100110100111",
	"F": "111100110100100", "G": "011100101101011", "H": "101101111101101", "I": "111010010010111", "J": "001001001101010",
	"K": "101101110101101", "L": "100100100100111", "M": "101111111101101", "N": "110101101101101", "O": "010101101101010",
	"P": "110101110100100", "Q": "010101101110011", "R": "110101110101101", "S": "011100010001110", "T": "111010010010010",
	"U": "101101101101111", "V": "101101101101010", "W": "101101111111101", "X": "101101010101101", "Y": "101101010010010",
	"Z": "111001010100111", "0": "111101101101111", "1": "010110010010111", "2": "110001010100111", "3": "110001010001110",
	"4": "101101111001001", "5": "111100110001110", "6": "011100111101111", "7": "111001010010010", "8": "111101111101111",
	"9": "111101111001110", ".": "000000000000010", "!": "010010010000010", "?": "110001010000010", "-": "000000111000000",
	"'": "010010000000000", ":": "000010000010000", "/": "001001010100100", ",": "000000000010100", " ": "000000000000000",
}
# palette: the car's mustard and chrome, a slate-blue block under a red-oxide rocker cover, lantern gold
const INK := Color("1b1412")
const BAY_D := Color("221e1d")
const BAY := Color("332d2b")
const BAY_L := Color("4a4340")
const MUST := Color("d39a2c")
const MUST_D := Color("97681b")
const MUST_L := Color("f0c661")
const CHR_D := Color("6d7279")
const CHR := Color("aeb4bb")
const CHR_L := Color("e8ecef")
const BLK_D := Color("3a4448")
const BLK := Color("566369")
const BLK_L := Color("75858c")
const ROCK_D := Color("5e2219")
const ROCK := Color("93382a")
const ROCK_L := Color("c4594a")
const LEAD := Color("c8402e")
const LEAD_D := Color("7d2117")
const CERA := Color("efe6d4")
const CERA_D := Color("b7ac98")
const COP := Color("c8803f")
const COP_D := Color("85502a")
const FROST := Color("e4f3ff")
const FROST_D := Color("9fc0dc")
const CRUST := Color("8fcf98")
const CRUST_L := Color("e2f4d6")
const BATT := Color("26272a")
const BATT_L := Color("44474c")
const RED := Color("c23a2a")
const BELT := Color("161413")
const TYRE := Color("201e1f")
const TYRE_L := Color("3a3739")
const RIM := Color("eadfc4")
const RIM_D := Color("b5a98c")
const PAPER := Color("f2e9d0")
const PAPER_D := Color("d6c7a2")
const RULE := Color("b7c8dc")
const MARGIN := Color("d98a7a")
const PENCIL := Color("4a3f38")
const TICK := Color("2f7a46")
const LAMP := Color("ffd27a")
const NIGHT := Color(0.03, 0.035, 0.07)
const BAYER := [[0.0, 0.5, 0.125, 0.625], [0.75, 0.25, 0.875, 0.375], [0.1875, 0.6875, 0.0625, 0.5625], [0.9375, 0.4375, 0.8125, 0.3125]]
const PLUGS := [Vector2(131, 44), Vector2(131, 61), Vector2(131, 78), Vector2(131, 95)]   ## where each lead clips on
const DIST := Vector2(158, 120)    ## the distributor cap
const BATT_POS := Vector2(30, 26)  ## the battery's top, centre; + terminal at -9, - at +9
const FUEL := [Vector2(58, 100), Vector2(47, 100), Vector2(40, 93), Vector2(40, 74)]   ## pump to carburettor
const CRANK := Vector2(95, 127)
const PUMP := Vector2(95, 113)
const ALT0 := Vector2(121, 117)    ## the alternator pulley, slack
const ALT_RUN := 13.0              ## px it slides out to the far stop
const ALT_OK := Vector2(0.62, 0.9) ## the taut band along that run
const HUB := Vector2(92, 80)       ## the flat's hub
const NUT_R := 20.0
const STAR := [0, 2, 4, 1, 3]      ## the order the nuts go
const JOBS := {"leads": "PLUG LEADS", "battery": "BATTERY", "fuel": "FUEL LINE", "belt": "FAN BELT", "key": "START HER UP",
	"loosen": "LOOSEN NUTS", "swap": "SWAP WHEELS", "tighten": "TIGHTEN NUTS", "tap": "TAP IT FLAT"}

var mode := "engine"
var state := {}                    ## kept by car_trip between openings
var at := Vector3.ZERO             ## where its sounds play
var _s := 4.0                      ## screen px per pixel
var _o := Vector2.ZERO
var _m := Vector2(92, 80)          ## the mitten, in scene pixels
var _last_m := Vector2(92, 80)
var _down := false
var _t := 0.0
var _drag := ""                    ## lead0..3, alt, flat, spare
var _hover := ""
var _flakes: Array = []
var _drips: Array = []             ## {p, v, life}
var _puffs: Array = []             ## {p, v, life, r}
var _sparks: Array = []
var _ticks := {}                   ## job -> seconds since ticked (the pencil draws in)
var _crank := 0.0                  ## the key: 0..1.2 how far the needle has climbed
var _cranking := false
var _crank_snd := 0.0
var _caught := -1.0                ## s since she caught (or the last nut went home): the finish
var _cough := 0.0
var _shake := 0.0
var _swirl := 0.0                  ## the flat: rad turned round the current nut
var _swirl_prev := 0.0
var _scrub_snd := 0.0
var _wrong := 0.0                  ## a red flash on a nut you tried out of order
var _msg := ""                     ## a line on the card for a moment
var _msg_t := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN   # the pixel mitten is the cursor
	if state.is_empty():
		state = new_state(mode)
	for i in 46:
		_flakes.append({"p": Vector2(randf() * BAY_W, randf() * H), "v": randf_range(9.0, 22.0), "d": randf() * TAU, "big": randf() < 0.2})
	_layout()
	get_viewport().size_changed.connect(_layout)
	Sfx.play("creak", at, 0.4, 1.2)


## A fresh set of faults: two to four of the four for a stall (always the leads or the belt among them), all three jobs
## for a flat, and a handful of high spots for a dent (car_dents.gd), each three taps from flat.
static func new_state(m: String) -> Dictionary:
	if m == "dent":
		var spots: Array = []
		for i in 5:
			spots.append({"p": Vector2(34 + i * 29 + randf_range(-6, 6), randf_range(58, 102)), "left": 3})
		return {"jobs": ["tap"], "spots": spots, "fixed": []}
	if m == "flat":
		return {"jobs": ["loosen", "swap", "tighten"], "nuts": [true, true, true, true, true], "next": 0, "on": "flat", "fixed": []}
	var pool := ["battery", "fuel", "leads", "belt"]
	pool.shuffle()
	var n := randi_range(2, 4)
	var jobs: Array = pool.slice(0, n)
	if not ("leads" in jobs or "belt" in jobs):
		jobs[0] = "leads"
	var order := ["leads", "battery", "fuel", "belt"]
	jobs.sort_custom(func(a, b): return order.find(a) < order.find(b))
	jobs.append("key")
	var off := [0, 1, 2, 3]
	off.shuffle()
	var loose := {}
	for i in off.slice(0, randi_range(1, 2)):
		loose[i] = Vector2(randf_range(142, 170), PLUGS[i].y + randf_range(-6, 9))   # where its end lies
	return {"jobs": jobs, "loose": loose, "crust": 1.0, "frost": 1.0, "alt": 0.0, "fixed": []}


func _layout() -> void:
	var vs := get_viewport_rect().size
	position = Vector2.ZERO   # under a CanvasLayer the anchors gave a 0x0 rect, so no mouse event ever reached it
	size = vs
	_s = maxf(1.0, floorf(minf((vs.x - 40.0) / W, (vs.y - 110.0) / H)))
	_o = ((vs - Vector2(W, H) * _s) / 2.0).floor() + Vector2(0, 10)


func _left() -> Array:
	return state.jobs.filter(func(j): return j not in state.fixed)


func _current() -> String:
	var l := _left()
	return l[0] if l.size() > 0 else ""


func _fix(job: String) -> void:
	if job in state.fixed:
		return
	state.fixed.append(job)
	_ticks[job] = 0.0
	Sfx.play("scribble", at, 0.5, 1.1)
	if _left() == ["key"]:
		_say("ALL SET. TURN THE KEY.")


func _say(t: String) -> void:
	_msg = t
	_msg_t = 3.0


# --- input ---------------------------------------------------------------------------------------------------------

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_m = ((e.position - _o) / _s)
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_down = e.pressed
			if e.pressed:
				_press()
			else:
				_release()
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			_close()
	accept_event()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	if _caught >= 0.0:
		return
	closed.emit()


func _press() -> void:
	if _caught >= 0.0:
		return
	if mode == "engine":
		if "leads" in state.jobs and "leads" not in state.fixed:
			for i in state.loose:
				if _m.distance_to(state.loose[i]) < 7.0:
					_drag = "lead%d" % i
					Sfx.play("knock", at, 0.3, 1.6)
					return
		if "belt" in state.jobs and "belt" not in state.fixed and _m.distance_to(_alt()) < 11.0:
			_drag = "alt"
			Sfx.play("wrench", at, 0.4, 0.9)
			return
		if _left() == ["key"] and _m.distance_to(_key_at()) < 12.0:
			_cranking = true
			_crank = 0.0
	elif mode == "dent":
		for s in state.spots:
			if s.left > 0 and _m.distance_to(s.p) < 10.0:
				s.left -= 1
				Sfx.play("thock", at, 0.6, 1.6 - 0.2 * s.left)
				for k in 5:
					_sparks.append({"p": s.p, "v": Vector2.from_angle(randf() * TAU) * randf_range(15, 35), "life": 0.25})
				break
		if state.spots.all(func(s): return s.left == 0) and "tap" not in state.fixed:
			_fix("tap")
			_caught = 0.0
	else:
		var cur := _current()
		if cur == "swap":
			if state.on == "flat" and _m.distance_to(_wheel_at()) < 50.0:
				_drag = "flat"
			elif state.on == "none" and _m.distance_to(_spare_at()) < 30.0:
				_drag = "spare"
		elif cur in ["loosen", "tighten"]:
			var want: int = STAR[state.next]
			for i in 5:
				if _m.distance_to(_nut(i)) < 7.0 and i != want:
					_wrong = 0.5
					Sfx.play("knock", at, 0.4, 0.7)
					_say("STAR ORDER: THE LIT NUT.")
			_swirl = 0.0
			_swirl_prev = (_m - _nut(want)).angle()


func _release() -> void:
	if _drag.begins_with("lead"):
		var i := int(_drag.substr(4))
		if _m.distance_to(PLUGS[i] + Vector2(1, 0)) < 6.0:
			state.loose.erase(i)
			Sfx.play("thock", at, 0.6, 1.4)
			for k in 6:
				_sparks.append({"p": PLUGS[i] + Vector2(1, 0), "v": Vector2.from_angle(randf() * TAU) * randf_range(15, 40), "life": 0.3})
			if state.loose.is_empty():
				_fix("leads")
		else:
			state.loose[i] = _m.clamp(Vector2(12, 12), Vector2(BAY_W - 12, H - 12))
	elif _drag == "alt":
		if state.alt >= ALT_OK.x and state.alt <= ALT_OK.y:
			Sfx.play("wrench", at, 0.8, 1.1)
			_fix("belt")
		else:
			_say("TOO SLACK" if state.alt < ALT_OK.x else "TOO TIGHT, IT'LL SQUEAL")
			Sfx.play("knock", at, 0.4, 0.8)
			state.alt = minf(state.alt, 0.3)
	elif _drag == "flat":
		if _m.x < 40.0:
			state.on = "none"
			Sfx.play("thud", at, 0.6, 0.8)
	elif _drag == "spare":
		if _m.distance_to(HUB) < 16.0:
			state.on = "spare"
			Sfx.play("thud", at, 0.7, 1.0)
			_fix("swap")
			state.next = 0
	_drag = ""
	if _cranking:
		_cranking = false
		_let_go()


## Let go of the key: in the green she catches, past it she floods and coughs, short of it nothing.
func _let_go() -> void:
	if _crank >= 0.62 and _crank <= 0.86:
		_fix("key")
		_caught = 0.0
		Sfx.play("catch", at, 1.0)
		for k in 8:
			_puffs.append({"p": Vector2(95, 150), "v": Vector2(randf_range(-14, 14), randf_range(-26, -12)), "life": randf_range(0.9, 1.6), "r": randf_range(3, 6)})
	elif _crank > 0.86:
		_cough = 0.6
		_say("FLOODED IT. WAIT, THEN AGAIN.")
		Sfx.play("thud", at, 0.5, 0.6)
		_puffs.append({"p": Vector2(95, 150), "v": Vector2(0, -20), "life": 1.0, "r": 5.0})
	else:
		_say("HOLD IT A BIT LONGER.")
	_crank = 0.0


# --- the frame -----------------------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	_t += dt
	_msg_t = maxf(0.0, _msg_t - dt)
	_wrong = maxf(0.0, _wrong - dt)
	_cough = maxf(0.0, _cough - dt)
	_shake = maxf(0.0, _shake - dt * 3.0)
	for j in _ticks:
		_ticks[j] += dt
	var mv := _m.distance_to(_last_m)
	_scrub_snd -= dt
	if mode == "engine":
		_engine_tick(dt, mv)
	elif mode == "flat":
		_flat_tick(dt)
	_last_m = _m
	for f in _flakes:
		f.p += Vector2(sin(_t * 0.8 + f.d) * 6.0, f.v) * dt
		if f.p.y > H:
			f.p = Vector2(randf() * BAY_W, -2)
	for a in [_drips, _puffs, _sparks]:
		for p in a:
			p.life -= dt
			p.p += p.v * dt
			if a == _drips:
				p.v.y += 120.0 * dt
			elif a == _puffs:
				p.v *= 1.0 - dt * 0.8
				p.r += dt * 4.0
		a.assign(a.filter(func(p): return p.life > 0.0))
	if _caught >= 0.0:
		_caught += dt
		_shake = 0.3 if mode == "engine" else 0.0
		if mode == "engine" and randf() < dt * 6.0:
			_puffs.append({"p": Vector2(95 + randf_range(-6, 6), 152), "v": Vector2(randf_range(-8, 8), randf_range(-24, -14)), "life": 1.2, "r": randf_range(2, 4)})
		if _caught > 1.8:
			_caught = -100.0
			done.emit()
	queue_redraw()


func _engine_tick(dt: float, mv: float) -> void:
	if _drag.begins_with("lead"):
		state.loose[int(_drag.substr(4))] = _m.clamp(Vector2(4, 4), Vector2(BAY_W - 4, H - 4))
	if _drag == "alt":
		state.alt = clampf((_m.x - ALT0.x) / ALT_RUN, 0.0, 1.0)
	# scrub the crust off the + terminal: only moving the mitten while pressed counts
	if _down and _drag == "" and "battery" in state.jobs and "battery" not in state.fixed and _m.distance_to(_term()) < 8.0 and mv > 0.2:
		state.crust = maxf(0.0, state.crust - mv * 0.006)
		if _scrub_snd <= 0.0:
			_scrub_snd = 0.16
			Sfx.play("shovel_rec", at, 0.25, randf_range(1.6, 1.9))
		if randf() < 0.5:
			_sparks.append({"p": _term() + Vector2(randf_range(-3, 3), randf_range(-2, 2)), "v": Vector2(randf_range(-20, 20), randf_range(-30, -5)), "life": 0.35, "crumb": true})
		if state.crust <= 0.0:
			_fix("battery")
			Sfx.play("wrench", at, 0.6, 1.3)
	# warm the fuel line: hold the mitten on it
	if _down and _drag == "" and "fuel" in state.jobs and "fuel" not in state.fixed and _fuel_dist(_m) < 7.0:
		state.frost = maxf(0.0, state.frost - dt * 0.28)
		if randf() < dt * 10.0:
			_drips.append({"p": _m + Vector2(randf_range(-3, 3), 2), "v": Vector2(0, 10), "life": 0.7})
		if randf() < dt * 4.0:
			_puffs.append({"p": _m + Vector2(0, -4), "v": Vector2(randf_range(-4, 4), -14), "life": 0.8, "r": 2.0})
		if state.frost <= 0.0:
			_fix("fuel")
	if _cranking:
		_crank += dt * (0.42 + 0.08 * sin(_t * 11.0))
		_shake = 0.1
		_crank_snd -= dt
		if _crank_snd <= 0.0:
			_crank_snd = 0.55
			Sfx.play("crank", at, 0.8, randf_range(0.95, 1.05))
		if _crank > 1.15:
			_cranking = false
			_let_go()


func _flat_tick(_dt: float) -> void:
	var cur := _current()
	if not (_down and cur in ["loosen", "tighten"]) or state.next >= 5:
		return
	var i: int = STAR[state.next]
	var rel := _m - _nut(i)
	if rel.length() > 16.0 or rel.length() < 2.0:
		return
	var a := rel.angle()
	var d := wrapf(a - _swirl_prev, -PI, PI)
	_swirl_prev = a
	_swirl += -d if cur == "loosen" else d   # anticlockwise to loosen (screen y runs down)
	if absf(d) > 0.05 and _scrub_snd <= 0.0:
		_scrub_snd = 0.12
		Sfx.play("tick", at, 0.35, 1.3 if cur == "loosen" else 1.0)
	if _swirl > TAU * 1.25:
		_swirl = 0.0
		state.nuts[i] = cur == "tighten"
		Sfx.play("wrench", at, 0.8, 1.0)
		state.next += 1
		if state.next >= 5:
			_fix(cur)
			state.next = 0
			if cur == "tighten":
				_caught = 0.0
				Sfx.play("thud", at, 0.6, 1.2)


# --- geometry -----------------------------------------------------------------------------------------------------

func _term() -> Vector2:
	return BATT_POS + Vector2(-9, -12)


func _alt() -> Vector2:
	return ALT0 + Vector2(state.get("alt", 0.0) * ALT_RUN, 0)


func _key_at() -> Vector2:
	return Vector2(CARD_X + 35, 136)


func _fuel_dist(p: Vector2) -> float:
	var best := INF
	for k in FUEL.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, FUEL[k], FUEL[k + 1])))
	return best


func _nut(i: int) -> Vector2:
	return _wheel_at() + Vector2.from_angle(-PI / 2 + i * TAU / 5) * NUT_R


func _wheel_at() -> Vector2:
	if _drag == "flat":
		return _m
	return HUB if state.get("on", "flat") != "none" else Vector2(-200, 0)


func _spare_at() -> Vector2:
	if _drag == "spare":
		return _m
	return Vector2(150, 118) if state.get("on", "flat") == "none" else Vector2(-200, 0)


# --- drawing: helpers in scene pixels ------------------------------------------------------------------------------

func _r(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(floorf(x), floorf(y), w, h), c)


func _px(p: Vector2, c: Color, sz := 1.0) -> void:
	draw_rect(Rect2(p.floor(), Vector2(sz, sz)), c)


func _disc(c: Vector2, r: float, col: Color) -> void:
	var cy := floorf(c.y)
	var cx := floorf(c.x)
	for dy in range(-int(r), int(r) + 1):
		var hw := floorf(sqrt(maxf(r * r - dy * dy, 0.0)) + 0.35)
		draw_rect(Rect2(cx - hw, cy + dy, hw * 2 + 1, 1), col)


func _ring(c: Vector2, r: float, col: Color) -> void:
	var n := int(r * 7.0) + 8
	for k in n:
		_px(c + Vector2.from_angle(k * TAU / n) * r, col)


func _line(a: Vector2, b: Vector2, col: Color, w := 1.0) -> void:
	var n := int(maxf(absf(b.x - a.x), absf(b.y - a.y))) + 1
	for k in n + 1:
		_px(a.lerp(b, float(k) / n) - Vector2(w - 1, w - 1) * 0.5, col, w)


func _curve(a: Vector2, c: Vector2, b: Vector2, col: Color, w := 2.0) -> void:
	var pts := []
	for k in 25:
		var t := k / 24.0
		pts.append(a.lerp(c, t).lerp(c.lerp(b, t), t))
	for k in pts.size() - 1:
		_line(pts[k], pts[k + 1], col, w)


func _text(s: String, x: float, y: float, col: Color) -> void:
	var cx := x
	for ch in s.to_upper():
		var g: String = F3.get(ch, F3[" "])
		for k in 15:
			if g[k] == "1":
				_r(cx + k % 3, y + k / 3, 1, 1, col)
		cx += 4


func _wrap(s: String, chars: int) -> Array:
	var out := []
	var line := ""
	for w in s.split(" "):
		if line.length() + w.length() + 1 > chars and line != "":
			out.append(line)
			line = w
		else:
			line = w if line == "" else line + " " + w
	if line != "":
		out.append(line)
	return out


func _glow(c: Vector2, r: float) -> void:   ## a pulsing gold outline round what the mitten can work on
	_ring(c, r + 1.0 + 0.6 * sin(_t * 6.0), Color(LAMP, 0.75 + 0.25 * sin(_t * 6.0)))


# --- drawing ------------------------------------------------------------------------------------------------------

func _draw() -> void:
	var vs := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.02, 0.015, 0.02, 0.8))   # the world dimmed behind
	var shake := Vector2(roundf(randf_range(-1, 1)), roundf(randf_range(-1, 1))) * (1.0 if _shake > 0.0 else 0.0)
	draw_set_transform(_o + shake * _s, 0.0, Vector2(_s, _s))
	# the frame: a dark border with a soft drop shadow
	_r(-3, -3, W + 6, H + 6, Color(0, 0, 0, 0.5))
	_r(-2, -2, W + 4, H + 4, INK)
	if mode == "engine":
		_draw_bay()
	elif mode == "dent":
		_draw_dent()
	else:
		_draw_wheel()
	_draw_light()
	for f in _flakes:
		_px(f.p, Color(1, 1, 1, 0.85), 2.0 if f.big else 1.0)
	_draw_card()
	_draw_mitten()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_bay() -> void:
	_r(0, 0, BAY_W, H, BAY_D)
	# the bay floor: dark with a faint grid of pressed steel
	for y in range(14, 150, 12):
		_r(10, y, BAY_W - 20, 1, BAY)
	# the fenders' inner edges, mustard with a chrome strip, and the firewall with its ribs
	_r(0, 0, 10, H, MUST_D)
	_r(1, 0, 6, H, MUST)
	_r(2, 0, 2, H, MUST_L)
	_r(9, 0, 1, H, CHR)
	_r(BAY_W - 10, 0, 10, H, MUST_D)
	_r(BAY_W - 7, 0, 6, H, MUST)
	_r(BAY_W - 4, 0, 2, H, MUST_L)
	_r(BAY_W - 10, 0, 1, H, CHR)
	_r(10, 0, BAY_W - 20, 9, BAY_L)
	for x in range(14, BAY_W - 12, 6):
		_r(x, 2, 3, 5, BAY)
	# the radiator and the grille at the front
	_r(12, 140, BAY_W - 24, 12, BLK_D)
	for x in range(14, BAY_W - 14, 2):
		_r(x, 141, 1, 10, BLK)
	_disc(Vector2(95, 140), 4, CHR_D)
	_disc(Vector2(95, 140), 3, CHR)
	_px(Vector2(94, 139), CHR_L)
	_r(10, 152, BAY_W - 20, 8, INK)
	for x in range(16, BAY_W - 16, 5):
		_r(x, 153, 2, 7, CHR)
	# the engine block, the rocker cover with its ribs and the KEEPER cast in it, the oil cap
	_r(56, 26, 80, 88, BLK_D)
	_r(57, 27, 78, 86, BLK)
	_r(57, 27, 78, 2, BLK_L)
	_r(64, 34, 64, 74, ROCK_D)
	_r(65, 35, 62, 72, ROCK)
	_r(65, 35, 62, 2, ROCK_L)
	for y in range(42, 104, 8):
		_r(68, y, 56, 1, ROCK_D)
		_r(68, y + 1, 56, 1, ROCK_L)
	_r(80, 66, 30, 9, ROCK_D)
	_text("KEEPER", 82, 68, ROCK_L)
	_disc(Vector2(73, 46), 4, INK)
	_disc(Vector2(73, 46), 3, CHR)
	_r(71, 46, 5, 1, CHR_D)
	# the air cleaner on the carburettor, left of the block, with its wing nut
	_disc(Vector2(40, 60), 15, CHR_D)
	_disc(Vector2(40, 60), 14, CHR)
	_disc(Vector2(40, 60), 9, CHR_L)
	_disc(Vector2(40, 60), 8, CHR)
	_r(35, 59, 11, 2, CHR_D)
	_disc(Vector2(40, 60), 2, CHR_D)
	_draw_battery()
	_draw_fuel()
	_draw_belt()
	_draw_leads()
	if _caught >= 0.0:   # she's running: the fan spins in the belt's loop
		pass
	for p in _drips:
		_px(p.p, Color(FROST_D, minf(1.0, p.life * 2.0)), 1.0)
	for p in _sparks:
		_px(p.p, (CRUST_L if p.get("crumb", false) else LAMP) * Color(1, 1, 1, minf(1.0, p.life * 4.0)))
	for p in _puffs:
		_disc(p.p, p.r, Color(0.86, 0.88, 0.92, clampf(p.life, 0.0, 1.0) * 0.55))


func _draw_battery() -> void:
	var b := BATT_POS
	_r(b.x - 17, b.y - 12, 34, 26, INK)
	_r(b.x - 16, b.y - 11, 32, 24, BATT)
	_r(b.x - 16, b.y - 11, 32, 2, BATT_L)
	for k in 6:
		_disc(Vector2(b.x - 12 + k * 5, b.y + 2), 1, BATT_L)
	_r(b.x - 6, b.y + 7, 12, 4, RED)
	_text("12V", b.x - 5, b.y + 6, CERA)
	# terminals: + (red cap, the clamp) and - (black)
	var tp := _term()
	_disc(tp, 3, CHR_D)
	_disc(tp, 2, RED)
	_disc(b + Vector2(9, -12), 3, CHR_D)
	_disc(b + Vector2(9, -12), 2, BATT_L)
	_line(tp + Vector2(0, -3), Vector2(tp.x + 2, 4), RED, 2)
	_line(b + Vector2(9, -15), Vector2(b.x + 12, 4), INK, 2)
	var crust: float = state.get("crust", 0.0) if "battery" in state.jobs else 0.0
	if crust > 0.0:   # a fuzz of green-white crust, thinning as it is scrubbed
		for k in 34:
			var h := fmod(sin(k * 12.9898) * 43758.5453, 1.0)
			if absf(h) > crust:
				continue
			var off := Vector2(fmod(k * 7.0, 9.0) - 4.0, fmod(k * 3.0, 7.0) - 3.0)
			_px(tp + off, CRUST_L if k % 3 == 0 else CRUST)
		if "battery" not in state.fixed and _m.distance_to(tp) < 10.0:
			_glow(tp, 6.0)


func _draw_fuel() -> void:
	_r(56, 96, 6, 8, BLK_D)   # the fuel pump on the block's flank
	_r(57, 97, 4, 6, CHR_D)
	for k in FUEL.size() - 1:
		_line(FUEL[k] + Vector2(0, 1), FUEL[k + 1] + Vector2(0, 1), COP_D, 2)
		_line(FUEL[k], FUEL[k + 1], COP, 2)
	var frost: float = state.get("frost", 0.0) if "fuel" in state.jobs else 0.0
	if frost > 0.0:   # rime along the line, a crust of crystals that melts back as you warm it
		var n := 0
		for k in FUEL.size() - 1:
			var L: float = FUEL[k].distance_to(FUEL[k + 1])
			for s in int(L):
				n += 1
				var h := absf(fmod(sin(n * 78.233) * 43758.5453, 1.0))
				if h > frost:
					continue
				var p: Vector2 = FUEL[k].lerp(FUEL[k + 1], s / L)
				_px(p + Vector2(fmod(n * 5.0, 4.0) - 1.5, fmod(n * 3.0, 4.0) - 1.5), FROST if n % 2 == 0 else FROST_D)
		if "fuel" not in state.fixed and _fuel_dist(_m) < 9.0:
			_glow(_m, 5.0)


func _draw_belt() -> void:
	var alt := _alt()
	var taut: float = state.alt if "belt" in state.jobs and "belt" not in state.fixed else 0.76
	var sag := (1.0 - clampf(taut / ALT_OK.x, 0.0, 1.0)) * 7.0
	var run := _t * 30.0 if _caught >= 0.0 else 0.0
	# the belt round crank, alternator and water pump: straight runs, the slack ones bellied
	var cen := (CRANK + PUMP + alt) / 3.0
	var pts := [[CRANK, 8.0], [alt, 5.0], [PUMP, 5.0]]
	for k in 3:
		var a: Vector2 = pts[k][0]
		var b: Vector2 = pts[(k + 1) % 3][0]
		var n := (b - a).orthogonal().normalized()
		if n.dot(a - cen) < 0.0:
			n = -n
		var a2: Vector2 = a + n * pts[k][1]
		var b2: Vector2 = b + n * pts[(k + 1) % 3][1]
		var mid := (a2 + b2) / 2.0 + n * (sag if k != 2 else 0.0)
		_curve(a2, mid, b2, BELT, 2.0)
		if run > 0.0:
			for s in 4:
				var t := fmod(run / 40.0 + s * 0.25, 1.0)
				_px(a2.lerp(mid, t).lerp(mid.lerp(b2, t), t), BAY_L)
	# pulleys
	for p in [[CRANK, 8.0], [PUMP, 5.0]]:
		_disc(p[0], p[1], CHR_D)
		_disc(p[0], p[1] - 2, CHR)
		_disc(p[0], 1.5, INK)
	# the fan on the water pump, turning once she runs
	var fa := _t * 18.0 if _caught >= 0.0 else 0.3
	for k in 4:
		var d := Vector2.from_angle(fa + k * TAU / 4) * 11.0
		_line(PUMP + d * 0.3, PUMP + d, BLK_L, 3)
	_disc(PUMP, 3, CHR_L)
	# the alternator: a ribbed drum on its slotted bracket, the pulley in front
	_r(ALT0.x - 2, alt.y + 9, ALT_RUN + 6, 3, BAY_L)
	_r(ALT0.x, alt.y + 10, ALT_RUN + 2, 1, INK)
	_disc(alt, 9, CHR_D)
	_disc(alt, 8, CHR)
	for k in 6:
		_line(alt + Vector2.from_angle(k * TAU / 6) * 4, alt + Vector2.from_angle(k * TAU / 6) * 7, CHR_D)
	_disc(alt, 4, CHR_L)
	_disc(alt, 2, INK)
	if "belt" in state.jobs and "belt" not in state.fixed:
		# the tension marks on the bracket: the taut band in green
		var x0 := ALT0.x + ALT_OK.x * ALT_RUN
		_r(x0, alt.y + 13, (ALT_OK.y - ALT_OK.x) * ALT_RUN, 1, TICK)
		if _drag == "alt" or _m.distance_to(alt) < 12.0:
			_glow(alt, 9.0)


func _draw_leads() -> void:
	# the distributor: a black cap with four towers, a lead from each to its plug
	_disc(DIST, 10, INK)
	_disc(DIST, 9, BATT)
	_disc(DIST + Vector2(-2, -2), 5, BATT_L)
	_disc(DIST, 3, CHR_D)
	for i in 4:
		var tower := DIST + Vector2.from_angle(-PI * 0.9 + i * 0.55) * 7.0
		var p: Vector2 = PLUGS[i]
		# the plug: hex base in the head, ceramic body, a steel tip where the lead clips on
		_r(p.x - 6, p.y - 2, 3, 5, CHR_D)
		_r(p.x - 3, p.y - 2, 4, 5, CERA_D)
		_r(p.x - 3, p.y - 2, 4, 1, CERA)
		_r(p.x + 1, p.y - 1, 2, 3, CHR)
		var loose = state.get("loose", {}).get(i) if "leads" in state.jobs else null
		var end: Vector2 = loose if loose != null else p + Vector2(2, 0)
		var ctrl := Vector2((tower.x + end.x) / 2.0 + 14.0, (tower.y + end.y) / 2.0 + 6.0)
		_curve(tower, ctrl, end + Vector2(0, 1), LEAD_D, 2.0)
		_curve(tower, ctrl, end, LEAD, 2.0)
		_disc(tower, 2, CHR)
		# the boot on the lead's end: a red rubber cap
		_r(end.x - 1, end.y - 2, 4, 4, LEAD_D)
		_r(end.x - 1, end.y - 2, 3, 3, LEAD)
		if loose != null:
			_px(p + Vector2(1, -1), LAMP if fmod(_t, 0.8) < 0.4 else CHR)   # the bare tip winks
			if _drag == "lead%d" % i or _m.distance_to(end) < 8.0:
				_glow(end, 4.0)
				_ring(p + Vector2(2, 0), 3.0, Color(LAMP, 0.5))
			_text(str(i + 1), p.x - 5, p.y - 8, CERA)


func _draw_wheel() -> void:
	# the car's flank behind the wheel: mustard paint, the arch, the snow on the ground
	_r(0, 0, BAY_W, H, MUST_D)
	_r(0, 0, BAY_W, 40, MUST)
	_r(0, 38, BAY_W, 2, MUST_L)
	_r(0, 16, BAY_W, 3, CHR)
	_disc(HUB, 66, INK)
	_r(0, 136, BAY_W, 24, Color("dfe6ee"))
	_r(0, 136, BAY_W, 2, Color("ffffff"))
	for k in 30:
		_px(Vector2(fmod(k * 37.0, BAY_W), 140 + fmod(k * 13.0, 18.0)), Color("c9d3de"))
	# the jack under the sill
	_r(30, 112, 10, 26, CHR_D)
	_r(31, 112, 8, 24, CHR)
	_r(26, 134, 18, 4, BLK_D)
	var wp := _wheel_at()
	if state.on != "none" or _drag == "flat":
		_draw_tyre(wp, state.on == "flat" or _drag == "flat")
	if state.on == "none" or _drag == "spare":
		_draw_tyre(_spare_at(), false)
		if _drag != "spare":
			_glow(_spare_at(), 30.0)
	if _current() == "swap" and state.on == "flat" and _drag == "":
		_glow(HUB, 50.0)
		_text("DRAG IT OFF", 60, 6, CERA)
	elif _current() == "swap" and state.on == "none" and _drag == "":
		_text("SPARE ON", 70, 6, CERA)


func _draw_tyre(c: Vector2, flat: bool) -> void:
	var squash := 6.0 if flat else 0.0
	# the tyre: chunky tread blocks round the rim, flattened at the bottom when it's the flat
	for dy in range(-48, 49):
		var y := c.y + dy
		var hw := sqrt(maxf(48.0 * 48.0 - dy * dy, 0.0))
		if flat and dy > 48 - squash:
			continue
		hw += (squash * 0.5 if flat and dy > 30 else 0.0)
		_r(c.x - hw, y, hw * 2 + 1, 1, TYRE)
	for k in 28:
		var a := k * TAU / 28.0
		var p := c + Vector2.from_angle(a) * 45.0
		if flat and p.y > c.y + 48 - squash - 2:
			continue
		_disc(p, 2.0, TYRE_L)
	_ring(c, 33.0, INK)
	# the cream steel wheel with its ring of holes, the hub and the nuts
	_disc(c, 32, RIM_D)
	_disc(c, 30, RIM)
	for k in 12:
		_disc(c + Vector2.from_angle(k * TAU / 12) * 25.0, 2, INK)
	_disc(c, 14, RIM_D)
	_disc(c, 12, CHR)
	_disc(c + Vector2(-3, -3), 4, CHR_L)
	if c.distance_to(HUB) < 1.0 and state.on != "none":
		var cur := _current()
		for i in 5:
			var np := c + Vector2.from_angle(-PI / 2 + i * TAU / 5) * NUT_R
			var on: bool = state.nuts[i]
			_disc(np, 2, INK)   # the stud
			if on:
				_disc(np, 4, CHR_D)
				_disc(np, 3, CHR)
				_px(np + Vector2(-1, -1), CHR_L)
			if cur in ["loosen", "tighten"] and state.next < 5 and i == STAR[state.next]:
				_glow(np, 5.0)
				# the arrow round the nut: the way to turn
				var a0 := _t * (-3.0 if cur == "loosen" else 3.0)
				for s in 6:
					_px(np + Vector2.from_angle(a0 + s * 0.35) * 10.0, Color(LAMP, 1.0 - s * 0.14), 2.0)
				var prog := clampf(_swirl / (TAU * 1.25), 0.0, 1.0)
				for s in int(prog * 24):
					_px(np + Vector2.from_angle(-PI / 2 + s * TAU / 24) * 7.0, TICK)
			if _wrong > 0.0 and _m.distance_to(np) < 8.0:
				_ring(np, 5.0, RED)
			if cur in ["loosen", "tighten"]:
				_text(str(STAR.find(i) + 1), np.x + (5 if np.x >= c.x else -8), np.y - 2, CERA)


## The keeper's lantern: everything away from the mitten sinks into the night, in dithered steps.
## The dented panel side on: mustard paint and a chrome strip, each high spot a shaded lump that sinks as you tap.
func _draw_dent() -> void:
	_r(0, 0, BAY_W, H, BAY_D)
	_r(8, 34, BAY_W - 16, 94, MUST_D)
	_r(8, 34, BAY_W - 16, 88, MUST)
	_r(8, 38, BAY_W - 16, 3, MUST_L)
	_r(8, 114, BAY_W - 16, 5, CHR)
	for s in state.spots:
		if s.left > 0:
			var r: float = 3.0 + 2.0 * s.left
			_disc(s.p + Vector2(1, 2), r + 1.0, Color("6b4610"))
			_disc(s.p, r, MUST)
			_disc(s.p - Vector2(r, r) * 0.35, r * 0.35, MUST_L)
			if _m.distance_to(s.p) < 10.0:
				_glow(s.p, r + 1.0)


func _draw_light() -> void:
	var lamp := _m.clamp(Vector2(0, 0), Vector2(BAY_W, H))
	for cy in range(0, H, 2):
		for cx in range(0, BAY_W, 2):
			var d := Vector2(cx + 1, cy + 1).distance_to(lamp)
			var a := clampf((d - 24.0) / 95.0, 0.0, 1.0)
			a = floorf(a * 6.0 + BAYER[(cy / 2) % 4][(cx / 2) % 4]) / 6.0   # six steps, ordered-dithered between them
			if a > 0.0:
				_r(cx, cy, 2, 2, Color(NIGHT, a * 0.8))
	# a warm pool right round it
	for cy in range(0, H, 2):
		for cx in range(0, BAY_W, 2):
			var d := Vector2(cx + 1, cy + 1).distance_to(lamp)
			if d < 22.0 and ((cx / 2 + cy / 2) % 2 == 0 or d < 12.0):
				_r(cx, cy, 2, 2, Color(LAMP, 0.07 * (1.0 - d / 22.0)))


func _draw_card() -> void:
	var x0 := CARD_X
	_r(x0 + 1, 3, 68, 155, Color(0, 0, 0, 0.45))
	_r(x0, 2, 68, 154, PAPER_D)
	_r(x0, 2, 67, 153, PAPER)
	for y in range(20, 152, 8):
		_r(x0 + 2, y, 64, 1, RULE)
	_r(x0 + 7, 2, 1, 153, MARGIN)
	_r(x0 + 28, 0, 12, 4, Color(0.85, 0.8, 0.65, 0.8))   # a strip of tape
	var title: String = {"engine": "UNDER THE HOOD", "flat": "FLAT TYRE", "dent": "DENTED"}[mode]
	_text(title, x0 + 36 - title.length() * 2, 9, PENCIL)
	var y := 22.0
	var cur := _current()
	for j in state.jobs:
		var done_: bool = j in state.fixed
		_r(x0 + 9, y, 5, 5, PENCIL)
		_r(x0 + 10, y + 1, 3, 3, PAPER)
		var nm: String = JOBS[j]
		_text(nm, x0 + 16, y, PENCIL if not done_ else Color(PENCIL, 0.55))
		if done_:   # the pencil tick draws in, then a line through the job
			var k := clampf(_ticks.get(j, 1.0) / 0.25, 0.0, 1.0)
			_line(Vector2(x0 + 9, y + 2), Vector2(x0 + 9, y + 2).lerp(Vector2(x0 + 11, y + 5), minf(k * 2.0, 1.0)), TICK, 1)
			if k > 0.5:
				_line(Vector2(x0 + 11, y + 5), Vector2(x0 + 11, y + 5).lerp(Vector2(x0 + 15, y - 1), (k - 0.5) * 2.0), TICK, 1)
			_r(x0 + 16, y + 2, nm.length() * 4 - 1, 1, Color(PENCIL, 0.6 * k))
		elif j == cur or (mode == "engine" and j != "key"):
			if fmod(_t, 1.2) < 0.9 and j == cur:
				_r(x0 + 3, y + 1, 3, 3, LAMP * Color(0.9, 0.6, 0.2))
		y += 8
	# the hint for whatever the mitten is over, in pencil, under the list
	var hint := _hint_text()
	if _msg_t > 0.0:
		hint = _msg
	var hy := y + 6.0
	for ln in _wrap(hint, 14):
		_text(ln, x0 + 9, hy, Color(PENCIL, 0.85))
		hy += 8
	if mode == "engine":
		_draw_key()
	_text("ESC: STEP AWAY", x0 + 9, 148, Color(PENCIL, 0.55))


func _hint_text() -> String:
	if mode == "dent":
		return "GOOD AS NEW." if _left().is_empty() else "TAP EACH LUMP UNTIL IT LIES FLAT."
	if mode == "flat":
		match _current():
			"loosen": return "TURN THE LIT NUT: CIRCLE THE MITTEN ROUND IT, LEFTWAYS."
			"swap": return "PULL THE FLAT OFF, LIFT THE SPARE ON." if state.on != "none" else "NOW THE SPARE ONTO THE HUB."
			"tighten": return "SAME STAR, RIGHTWAYS ROUND."
		return "GOOD AS NEW."
	if _left() == ["key"]:
		return "HOLD THE KEY. LET GO IN THE GREEN."
	if _left().is_empty():
		return "SHE'S RUNNING!"
	if "leads" not in state.fixed and "leads" in state.jobs:
		for i in state.loose:
			if _m.distance_to(state.loose[i]) < 9.0:
				return "DRAG THE LEAD BACK ONTO PLUG %d." % (i + 1)
	if "battery" not in state.fixed and "battery" in state.jobs and _m.distance_to(_term()) < 10.0:
		return "CRUSTY TERMINAL. HOLD AND SCRUB."
	if "fuel" not in state.fixed and "fuel" in state.jobs and _fuel_dist(_m) < 9.0:
		return "FROZEN LINE. HOLD THE MITTEN ON IT."
	if "belt" not in state.fixed and "belt" in state.jobs and _m.distance_to(_alt()) < 12.0:
		return "SLACK BELT. DRAG IT OUT TO THE GREEN."
	return "MOVE THE LANTERN ROUND. LOOK FOR WHAT'S WRONG."


func _draw_key() -> void:
	var k := _key_at()
	var ready := _left() == ["key"]
	# a little gauge over the key: the needle climbs while you crank, the green is where she catches
	var g := Vector2(k.x, 112)
	_disc(g, 13, PENCIL)
	_disc(g, 12, CERA)
	for s in 13:
		var a := PI + s * PI / 12.0
		var col := TICK if s >= 8 and s <= 10 else PENCIL
		_px(g + Vector2.from_angle(a) * 10.0, col)
		if s >= 8 and s <= 10:
			_px(g + Vector2.from_angle(a) * 9.0, col)
	var na := PI + clampf(_crank / 1.15, 0.0, 1.0) * PI * 1.0
	if _cough > 0.0:
		na = PI + PI * 0.9 * _cough
	_line(g, g + Vector2.from_angle(na) * 9.0, RED, 1)
	_disc(g, 1, PENCIL)
	# the ignition: a chrome bezel, the brass key turned while you hold it
	_disc(k, 9, CHR_D)
	_disc(k, 8, CHR)
	_disc(k, 5, INK)
	var ka := -0.9 if _cranking else 0.0
	var dir := Vector2.from_angle(-PI / 2 + ka)
	_line(k, k + dir * 9.0, Color("c09a48"), 2)
	_disc(k + dir * 10.0, 3, Color("c09a48"))
	_disc(k + dir * 10.0, 1, Color("8a6a28"))
	if ready and not _cranking and _caught < 0.0:
		_glow(k, 10.0)
	if not ready:
		_r(k.x - 12, k.y - 12, 25, 25, Color(PAPER, 0.55))


## The pixel mitten: red wool with a cream cuff, closed into a fist while you press.
func _draw_mitten() -> void:
	var p := _m.floor()
	if p.x < -4 or p.y < -4 or p.x > W + 4 or p.y > H + 4:
		return
	var red := Color("c8402e")
	var dk := Color("8a2a1e")
	var cream := Color("efe2c8")
	var rows := ["..XXXX..", ".XRRRRX.", "XRRRRRRX", "XRRRRRRX", "XRRRRRRXX", "XRRRRRRRX", "XRRRRRRX", "XCCCCCCX", "XCWCWCCX", ".XXXXXX."] if not _down else \
		["........", "..XXXX..", ".XRRRRX.", "XRRRRRRX", "XRRRRRRXX", "XRRRRRRRX", "XRRRRRRX", "XCCCCCCX", "XCWCWCCX", ".XXXXXX."]
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if ch == ".":
				continue
			var c := INK if ch == "X" else (red if ch == "R" else (cream if ch == "C" else Color("d9c9a8")))
			if ch == "R" and x == 1 + (y % 2):
				c = dk
			_r(p.x - 3 + x, p.y - 2 + y, 1, 1, c)


## Checks and QA: finish every job as a player would have, then let the key go in the green. The finish plays on and
## `done` fires about two seconds later (the panel frees itself then: wait on car_trip's `repair` going null).
func qa_solve() -> void:
	for j in _left():
		if j == "key":
			_crank = 0.74
			_cranking = true
			_cranking = false
			_let_go()
		elif j == "leads":
			state.loose.clear()
			_fix("leads")
		elif j in ["loosen", "tighten"]:
			for i in 5:
				state.nuts[i] = j == "tighten"
			state.next = 0
			_fix(j)
			if j == "tighten":
				_caught = 0.0
		elif j == "swap":
			state.on = "spare"
			_fix("swap")
		else:
			_fix(j)
