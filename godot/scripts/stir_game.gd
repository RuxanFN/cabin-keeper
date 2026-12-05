class_name StirGame
extends Control
## The soup minigame in two halves (1.0 "stirGrab ... startSeason" in cabin-keeper.html). Hold E at the cooking pot to take the
## ladle: mouse circles stir, the needle on the little gauge wants the gold band; let go of E after a good stir and the
## seasoning follows, a pinch of salt then a pinch of herbs at the right moment (E or click). The pads are drawn as 112x80
## pixel art to the right of the crosshair. Owned by cooking.gd, which reads `stir` (grab state) and `season` back.
## shortcut: stirring is started with E only (1.0 also let you hold left click); no pad burst sparks or splash droplets.

signal stir_result(grade: String, why: String)
signal season_done(grade: String, kind: String)

const PAD := Vector2(112, 80)
const PX := 2.0                     ## screen pixels per pad pixel
const CREAM := Color("fff4dc")
const POT_RANGE := 2.8              ## 1.0: seasoning and stirring stop when you walk this far from the pot

var cook: Cooking
var stir := {}                      ## {by_key, cx, cy, w, acc, last_a, spin, good}; empty when not stirring
var season := {}                    ## {t, kind, c, sd, fall}; empty when not seasoning
var stir_base := 0.0                ## where the ladle rests between stirs (1.0 MG.stirBase)
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = load("res://ui/theme.tres")


func stir_band() -> Vector2:
	return Vector2(1.2, 2.6) if float(GameState.n.get("boilT", 0.0)) > 0.0 else Vector2(0.5, 1.55)   # turns a second


func active() -> bool:
	return not stir.is_empty() or not season.is_empty()


# ---------------------------------------------------------------- stirring (1.0 stirGrab, stirRelease, updateStir)

func grab(by_key: bool) -> void:
	if not stir.is_empty():
		return
	stir = {"by_key": by_key, "cx": 20.0, "cy": 0.0, "w": 0.0, "acc": 0.0, "last_a": 0.0, "spin": 0.0, "good": 0}
	Sfx.play("bubble")   # 1.0 stirGrab


## Mouse motion while the ladle is in hand: moves the point you are circling with, kept within 26 pad pixels.
func move(rel: Vector2) -> void:
	if stir.is_empty():
		return
	var k := 0.1 * float(GameState.settings.get("sens", 1.0))
	stir.cx += rel.x * k
	stir.cy += rel.y * k
	var r := Vector2(stir.cx, stir.cy).length()
	if r > 26.0:
		stir.cx *= 26.0 / r
		stir.cy *= 26.0 / r


## Let go. A good stir with you still at the pot goes straight on to the salt.
func release() -> void:
	if stir.is_empty():
		return
	var s := stir
	stir = {}
	stir_base = fmod(cook.ladle.rotation.y, TAU)
	if int(s.good) > 0:
		GameState.n["stirred"] = true
		if cook.near_pot(POT_RANGE):
			start_season()


func update_stir(dt: float) -> void:
	var s := stir
	var r := Vector2(s.cx, s.cy).length()
	var a := atan2(s.cy, s.cx)
	var da := atan2(sin(a - s.last_a), cos(a - s.last_a))
	s.last_a = a
	if r < 8.0:
		da = 0.0   # wiggling in the middle stirs nothing
	s.acc += da
	s.spin += da
	s.w = lerpf(s.w, absf(da) / maxf(dt, 1e-3) / TAU, minf(1.0, dt * 3.5))
	cook.ladle.rotation.y = stir_base - s.spin   # the real ladle goes round with you
	cook.soup.rotation.y -= da * 0.6
	var band := stir_band()
	if absf(s.acc) >= TAU:
		s.acc = 0.0
		var m := (band.y - band.x) * 0.22
		var grade := "perfect" if s.w >= band.x + m and s.w <= band.y - m else ("good" if s.w >= band.x and s.w <= band.y else "miss")
		if grade != "miss":
			s.good += 1
		stir_result.emit(grade, "fast" if s.w > band.y else "slow")


# ---------------------------------------------------------------- seasoning (1.0 startSeason, seasonPinch, finishSeason)

func start_season() -> void:
	var n: Dictionary = GameState.n
	if n.get("pot") != "cooking" or int(n.get("seasonN", 0)) >= 2 or not season.is_empty():
		return
	season = {"t": 0.0, "kind": "salt" if int(n.get("seasonN", 0)) == 0 else "herbs", "c": 0.5 + randf() * 0.18,
		"sd": randf() * 6.0, "fall": null}


static func season_pos(s: Dictionary) -> float:
	return clampf(0.5 + 0.36 * sin(s.t * 1.35 + s.sd) + 0.1 * sin(s.t * 3.7 + s.sd * 2.0), 0.02, 0.98)


func pinch() -> void:
	if season.is_empty() or season.fall != null or season.t < 0.35:   # a moment to see the needle before a pinch counts
		return
	var v := season_pos(season)
	var d: float = v - season.c
	var grade := "perfect" if absf(d) <= 0.045 else ("good" if absf(d) <= 0.13 else ("salty" if d > 0.0 else "bland"))
	season.fall = {"t": 0.0, "v": v, "grade": grade}
	Sfx.play("tick")


func _finish_season() -> void:
	var s := season
	season = {}
	var n: Dictionary = GameState.n
	n["seasonN"] = int(n.get("seasonN", 0)) + 1
	var g: String = s.fall.grade
	var pts := 1.0 if g == "perfect" else (0.5 if g == "good" else (-1.0 if g == "salty" else 0.0))
	n["seasonPts"] = clampf(float(n.get("seasonPts", 0.0)) + pts, -1.0, 2.0)
	season_done.emit(g, s.kind)
	if int(n.seasonN) < 2:
		get_tree().create_timer(0.65).timeout.connect(start_season)   # the herbs follow the salt


func update_season(dt: float) -> void:
	season.t += dt
	if season.fall != null:
		season.fall.t += dt
		if season.fall.t > 0.55:
			_finish_season()
		return
	if GameState.n.get("pot") != "cooking" or not cook.near_pot(POT_RANGE):
		season = {}


# ---------------------------------------------------------------- frame and input

func _process(dt: float) -> void:
	_t += dt
	if not stir.is_empty():
		if GameState.n.get("pot") != "cooking" or not cook.near_pot(3.6):
			release()   # walked off or the pot is done
		else:
			update_stir(dt)
	if not season.is_empty():
		update_season(dt)
	queue_redraw()


func _input(e: InputEvent) -> void:
	if GameState.ui_open:
		return
	if not stir.is_empty():
		if e is InputEventMouseMotion:
			move(e.relative)
			get_viewport().set_input_as_handled()   # the view does not turn while you stir
		elif e is InputEventKey and not e.pressed and e.physical_keycode == KEY_E and stir.by_key:
			release()
		elif e is InputEventMouseButton and e.pressed:
			release()
			get_viewport().set_input_as_handled()
	elif not season.is_empty():
		if (e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_E) \
				or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
			pinch()
			get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- the pads (1.0 drawStirPad, drawSeasonPad)

func _pad_text() -> String:
	var n: Dictionary = GameState.n
	var boil := float(n.get("boilT", 0.0)) > 0.0
	if not stir.is_empty():
		return ("Boiling! Faster · " if boil else "") + "Stir circles with the mouse · keep the needle in the gold · let go of E to stop"
	if not season.is_empty():
		if season.fall == null:
			return "A pinch of %s when the needle is in the gold · click or E" % season.kind
		return "Seasoning"
	return ("It's boiling over! " if boil else "") + "Hold E to take the ladle and stir"


func _wanted() -> bool:
	if active():
		return true
	if GameState.ui_open or GameState.n.get("pot") != "cooking":
		return false
	var p := get_tree().get_first_node_in_group("player")
	return p != null and p._target != null and p._target == cook.pot_use


func _draw() -> void:
	if not _wanted():
		return
	var origin := size * 0.5 + Vector2(70, -90)
	draw_set_transform(origin, 0.0, Vector2(PX, PX))
	if not stir.is_empty() or season.is_empty():
		_stir_pad()
	else:
		_season_pad()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var f := get_theme_default_font()
	var text := _pad_text()
	var at := origin + Vector2(0, PAD.y * PX + 18)
	draw_multiline_string(f, at + Vector2(1, 2), text, HORIZONTAL_ALIGNMENT_LEFT, PAD.x * PX, 16, -1, Color(0, 0, 0, 0.6))
	draw_multiline_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, PAD.x * PX, 16, -1, CREAM)


func _r(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(x, y, w, h), c)


func _e(cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := i / 24.0 * TAU
		pts.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
	draw_colored_polygon(pts, c)


func _star(x: float, y: float, on: bool) -> void:
	var c := Color("ffd86b") if on else Color(1, 0.94, 0.85, 0.25)
	_r(x + 2, y, 2, 6, c)
	_r(x, y + 2, 6, 2, c)
	_r(x + 1, y + 1, 4, 4, c)


func _stir_pad() -> void:
	var n: Dictionary = GameState.n
	var band := stir_band()
	var boil := float(n.get("boilT", 0.0)) > 0.0
	var t := float(n.get("time", 0.0))
	var col := Recipes.color(n.get("potDish"))
	var sw: float = -stir.spin if not stir.is_empty() else t * 0.5
	# the pot from above: iron rim with a lit edge, the soup, chunks riding the swirl
	_e(50, 46, 40, 29, Color("141210"))
	_e(50, 44, 40, 29, Color("4a4644"))
	_e(50, 44, 37.5, 26.5, Color("24211f"))
	for i in 16:
		var a := -2.9 + i * 0.1
		_r(50 + cos(a) * 39, 44 + sin(a) * 28, 1, 1, Color("9a928c"))
	_e(50, 45, 35, 24, col)
	for i in 3:
		for k in 14:
			var ang := sw * (1.4 - i * 0.3) + i * 2.1 + k * 0.1
			var rr := 7.0 + i * 8.0 + k * 0.35
			_r(50 + cos(ang) * rr * 1.45, 45 + sin(ang) * rr, 1, 1, Color(1, 0.96, 0.86, 0.33))
	var chunk := [Color("f07a2e"), Color("eed8a0"), Color("78ac52"), Color("f07a2e"), Color("eed8a0"), Color("c9a06a")]
	for i in chunk.size():
		var ang := sw * (1.2 - (i % 3) * 0.25) + i * 1.05
		var rr := 8.0 + (i % 3) * 8.0
		var cx := 50 + cos(ang) * rr * 1.45
		var cy := 45 + sin(ang) * rr
		_r(cx - 1, cy, 3, 2, Color(0, 0, 0, 0.25))
		_r(cx - 1, cy - 1, 3, 2, chunk[i])
	for i in (6 if boil else 2):   # bubble rings
		var ph := fmod(t * (1.6 if boil else 0.7) + i * 0.37, 1.0)
		var a := i * 2.4 + floorf(t * 0.7 + i * 0.37) * 1.7
		draw_arc(Vector2(50 + cos(a) * 18, 45 + sin(a) * 11), ph * 2.2 + 0.5, 0, TAU, 10, Color(1, 0.97, 0.9, 0.7 - ph * 0.6), 1.0)
	# the ladle: its bowl follows your circle, the handle reaches back to your hand
	var la: float = atan2(stir.cy, stir.cx) if not stir.is_empty() else -0.7 + sin(t * 0.8) * 0.25
	var lr: float = minf(1.0, Vector2(stir.cx, stir.cy).length() / 26.0) if not stir.is_empty() else 0.55
	var lx := 50 + cos(la) * lr * 28.0
	var ly := 45 + sin(la) * lr * 18.0
	draw_line(Vector2(lx, ly), Vector2(92, 4), Color("2b1d1a"), 3)
	draw_line(Vector2(lx, ly), Vector2(92, 4), Color("b0834f"), 1)
	draw_line(Vector2(lx - 1, ly), Vector2(91, 4), Color("d9ad74"), 1)
	_e(lx, ly + 1, 4.5, 3.2, Color("2b1d1a"))
	_e(lx, ly, 3.5, 2.4, Color("8e8884"))
	_r(lx - 2, ly - 1, 2, 1, Color("e6e2de"))
	# how fast you are stirring: a little gauge, gold in the middle of the sweet range
	var gx := 101.0
	var gy0 := 9.0
	var gh := 62.0
	var to_y := func(v: float) -> float: return gy0 + gh - clampf(v / 3.0, 0.0, 1.0) * gh
	var m := (band.y - band.x) * 0.22
	_r(gx - 1, gy0 - 1, 7, gh + 2, Color("2b1d1a"))
	_r(gx, gy0, 5, gh, Color("3a302c"))
	_r(gx, to_y.call(band.y), 5, to_y.call(band.x) - to_y.call(band.y), Color(0.59, 0.78, 0.51, 0.75))
	_r(gx, to_y.call(band.y - m), 5, to_y.call(band.x + m) - to_y.call(band.y - m), Color("ffd86b"))
	if not stir.is_empty():
		var ny: float = to_y.call(stir.w)
		_r(gx - 2, ny - 1, 9, 3, Color("2b1d1a"))
		_r(gx - 1, ny, 7, 1, Color("fff9ee"))
	var q := int(n.get("potQ", 0))
	for i in 3:
		_star(4 + i * 7, 4, i < q)


func _season_pad() -> void:
	var n: Dictionary = GameState.n
	var t := float(n.get("time", 0.0))
	_e(56, 30, 34, 20, Color("141210"))
	_e(56, 28, 34, 20, Color("4a4644"))
	_e(56, 28, 30, 17, Recipes.color(n.get("potDish")))
	for i in 5:
		var a := t * 0.6 + i * 1.3
		_r(56 + cos(a) * 16, 28 + sin(a) * 8, 2, 1, Color(1, 0.96, 0.86, 0.35))
	var bx := 8.0
	var bw := 96.0
	var by := 60.0
	var c: float = season.c
	for i in int(bw):
		var v := i / bw
		_r(bx + i, by, 1, 6, Color("9aa3aa") if v < 0.3 else (Color("c0523f") if v > 0.85 else Color("7d9466")))
	_r(bx + (c - 0.13) * bw, by, 0.26 * bw, 6, Color(0.59, 0.78, 0.51, 0.85))
	_r(bx + (c - 0.045) * bw, by - 1, 0.09 * bw, 8, Color("ffd86b"))
	_r(bx - 1, by - 1, 1, 8, Color("2b1d1a"))
	_r(bx + bw, by - 1, 1, 8, Color("2b1d1a"))
	var fall = season.fall
	var v: float = fall.v if fall != null else season_pos(season)
	var nx0 := bx + v * bw
	_r(nx0 - 1, by - 4, 3, 14, Color("2b1d1a"))
	_r(nx0, by - 3, 1, 12, Color("fff9ee"))
	var fx := 56 + (v - 0.5) * 40
	var fy: float = 6 + fall.t * 46 if fall != null else 6 + sin(t * 4)
	for i in 6:   # the pinch: salt crystals or green flecks, falling into the pot
		_r(fx - 3 + (i * 5) % 7, fy + (i * 3) % 5, 1, 1, Color.WHITE if season.kind == "salt" else (Color("6e8b5b") if i % 2 else Color("8fa88a")))
	for i in 2:
		var done := i < int(n.get("seasonN", 0))
		_e(100, 8 + i * 9, 3, 2, (Color("6e8b5b") if i else Color.WHITE) if done else Color(1, 0.94, 0.85, 0.25))
