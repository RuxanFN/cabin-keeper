class_name StirGame
extends Control
## The soup minigame in two halves (1.0 "stirGrab ... startSeason" in cabin-keeper.html). Hold E at the cooking pot to take the
## ladle: mouse circles stir, the needle on the little gauge wants the gold band; let go of E after a good stir and the
## seasoning follows, a pinch of salt then a pinch of herbs at the right moment (E or click). You stir the real pot (cooking.gd's
## ladle and view, soup_pot.gd's broth, where a pale arrow runs round at the right pace while you are off it); beside it is only the gauge.
## Owned by cooking.gd, which reads `stir` (grab state) and `season` back.
## shortcut: stirring is started with E only (1.0 also let you hold left click).

signal stir_result(grade: String, why: String)
signal season_done(grade: String, kind: String)

const PAD := Vector2(112, 80)
var _lh := 38.0   ## the label under the pad, as last drawn (`PadFrame.layout` centres the pair)
const CREAM := Color("fff4dc")
const STIR_WINDOW := 0.5            ## seconds of stirring the needle averages
const POT_RANGE := 2.8              ## 1.0: seasoning and stirring stop when you walk this far from the pot

var cook: Cooking
var stir := {}                      ## {by_key, cx, cy, w, acc, last_a, spin, good}; empty when not stirring
var season := {}                    ## {t, kind, c, sd, fall}; empty when not seasoning
var stir_base := 0.0                ## where the ladle rests between stirs (1.0 MG.stirBase)
var _t := 0.0
var _dt := 0.0
var art := CozySeason.new()          ## the seasoning pad (art revamp)
var pad := CozyStir.new()           ## the gauge beside the pot
var pad_hold := 0.0                 ## the seasoning pad stays up this long after the pinch (1.0 MG.padHold)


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
	stir = {"by_key": by_key, "cx": 20.0, "cy": 0.0, "w": 0.0, "acc": 0.0, "last_a": 0.0, "spin": 0.0, "good": 0, "tt": 0.0, "n": 0, "hist": []}
	Sfx.play("spoon_in")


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
	cook.pot.pace(0.0, false, 1.0, 9.0)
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
	else:
		s.tt += dt
	s.acc += da
	s.spin += da
	# the needle reads turns a second over the last half second, eased: mouse events land unevenly between frames, so
	# a one-frame reading (1.0's) jumps about
	var hist: Array = s.hist
	hist.append(Vector2(_t, absf(da)))
	while hist.size() > 1 and _t - hist[0].x > STIR_WINDOW:
		hist.pop_front()
	var turned := 0.0
	for h in hist:
		turned += h.y
	var span := maxf(STIR_WINDOW if _t - hist[0].x >= STIR_WINDOW * 0.9 else _t - hist[0].x + dt, 0.1)
	s.w = lerpf(s.w, turned / span / TAU, 1.0 - exp(-dt * 6.0))
	cook.ladle.rotation.y = stir_base - s.spin   # the real ladle goes round with you
	var band := stir_band()
	var slack := (band.y - band.x) * 0.15
	cook.pot.pace((band.x + band.y) * 0.5, s.w < band.x + slack or s.w > band.y - slack, -1.0 if s.spin < 0.0 else 1.0, dt)
	if s.w > 0.08:   # the broth goes round as fast as you do
		Sfx.hold("stir", clampf(0.25 + 0.5 * s.w / band.y, 0.0, 1.0), clampf(0.8 + 0.3 * s.w / band.y, 0.8, 1.35))
	if absf(s.acc) >= TAU:
		s.acc = 0.0
		# 1.0: graded on how long the whole circle took, not the needle, so one twitch doesn't spoil a turn
		var w := 1.0 / maxf(s.tt, 0.05)
		s.tt = 0.0
		var m := (band.y - band.x) * 0.15
		var grade := "perfect" if w >= band.x + m and w <= band.y - m else ("good" if w >= band.x and w <= band.y else "miss")
		s.n += 1
		if s.n == 1 and grade == "miss":
			return   # the first circle includes getting going: never a miss
		if grade != "miss":
			s.good += 1
		stir_result.emit(grade, "fast" if w > band.y else "slow")
		pad.grade(grade)
		if grade == "perfect":
			Sfx.play("perfect_run" if int(GameState.n.get("stirPerf", 0)) % 3 == 0 else "perfect_hit")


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
	Sfx.play("salt" if season.kind == "salt" else "herbs")
	if season.kind == "herbs":
		Sfx.later(0.12, "pepper")
	Sfx.later(0.3, "broth_fizz")


func _finish_season() -> void:
	var s := season
	season = {}
	var n: Dictionary = GameState.n
	n["seasonN"] = int(n.get("seasonN", 0)) + 1
	var g: String = s.fall.grade
	var pts := 1.0 if g == "perfect" else (0.5 if g == "good" else (-1.0 if g == "salty" else 0.0))
	n["seasonPts"] = clampf(float(n.get("seasonPts", 0.0)) + pts, -1.0, 2.0)
	art.burst(CozySeason.drop_x(float(s.fall.v)), CozyStir.CY + 4, g if g == "perfect" or g == "good" else "miss")
	pad_hold = 0.6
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
	_dt = dt
	pad_hold = maxf(0.0, pad_hold - dt)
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
		elif e is InputEventKey and not e.pressed and e.physical_keycode == KEY_E:
			release()
		elif e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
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
		return ("Boiling! Circle faster" if boil else "Circle the mouse") + " · keep the heart in the gold"
	if not season.is_empty() and season.fall == null:
		return "Add %s in the gold · click or E" % season.kind
	return "Seasoning"


func _season_held() -> bool:
	return pad_hold > 0.0 and art.shown


func _draw() -> void:
	var t := float(GameState.n.get("time", 0.0))
	if not season.is_empty() or stir.is_empty() and _season_held():
		pad.hide()
		art.rich = mini(CozyStir.RICH, int(GameState.n.get("goodStirs", 0)))
		art.draw_season(_dt, season, Recipes.color(GameState.n.get("potDish")), int(GameState.n.get("seasonN", 0)), season_pos(season) if not season.is_empty() else 0.0, t, GameState.n.get("potIngs", []))
		_lh = art.present(self, _dt, _pad_text(), _lh)
	elif not stir.is_empty():
		art.hide()
		pad.draw(_dt, stir, stir_band(), float(GameState.n.get("boilT", 0.0)) > 0.0, t)
		pad.tug = Vector2(-90, 0)   # clear of the task list
		pad.present(self, _dt, "", 0.0)
		var vp := get_viewport_rect().size
		PadFrame.label(self, {"o": Vector2(vp.x * 0.5 - 280.0, vp.y * 0.67 - 560.0 * PadFrame.H / PadFrame.W), "k": 1.0, "cw": 560.0}, Keys.say(_pad_text(), true))
	else:
		art.hide()
		pad.hide()
