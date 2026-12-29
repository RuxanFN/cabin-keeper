class_name HudSled
extends CanvasLayer
## The sled run's own HUD, in place of the keeper's while you ride (hud.gd `sledding`): the clock on a snowy board hung by two ropes
## that jumps when you land, a tally of the bells you ring, a paper map of the run with your sled on it, and the keys that count just now. Passing a
## split says how you do against your best ride; past FINISH a card gives the time and one to three stars. Built by SledRun.
## HudSki changes what is counted, the map and the words.
## Art: `board`, `star_big`, `bell`, `map_*` (tools/bake_ui_art.py), one size of pixel throughout.

const BOARD := Vector2i(112, 38)   ## art pixels
const HANG := 9                    ## of rope over the board
const MAP := Vector2i(121, 107)    ## the paper map (tools/bake_sled_map.py), and inside it the run's surroundings at MAP_K art pixels a metre
const MAP_K := 0.76
const MAP_AT := Vector2(-122.0, 335.0)   ## the inn-space x, z of its corner MAP_IN
const MAP_IN := Vector2i(7, 7)
const GOOD := Color("#A9D98A")
const LATE := PixelUi.BERRY_HI

var _run: Node3D         ## the SledRun, or the SkiRun (hud_ski.gd)
var _root: Control
var _board: Control
var _map: Control
var _keys: HBoxContainer
var _bells: Control
var _ring := 0.0         ## the last bell's swing on the tally
var _black: ColorRect
var _pop: Control
var _pop_tex: Texture2D
var _card: PanelContainer
var _stars: Array[TextureRect] = []
var _k := Vector2i.ZERO
var _on := false
var _drop := 0.0        ## 0 the board is above the screen, 1 it hangs
var _jolt := 0.0
var _keys_for := ""
static var _big := {}


func _init(run: Node3D) -> void:
	_run = run
	layer = 2


func _ready() -> void:
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = PixelUi.theme()
	_root.visible = false
	add_child(_root)
	_board = _area(_draw_board)
	_bells = _area(_draw_bells)
	_map = _area(_draw_map)
	_keys = PixelHud.row(4)
	_root.add_child(_keys)
	PixelHud.backing(_keys)
	_pop = _area(func(): if _pop_tex: _pop.draw_texture(_pop_tex, Vector2.ZERO))


## Black for a moment while `then` moves you.
func blink(then: Callable) -> void:
	if _black:
		return
	_black = ColorRect.new()
	_black.color = Color(0.03, 0.03, 0.06, 0.0)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_black)
	var tw := create_tween()
	tw.tween_property(_black, "color:a", 1.0, 0.18)
	tw.tween_callback(then)
	tw.tween_interval(0.08)
	tw.tween_property(_black, "color:a", 0.0, 0.3)
	tw.tween_callback(func():
		_black.queue_free()
		_black = null)


## A bell rung.
func rang() -> void:
	_ring = 1.0
	if _got().size() == _many():
		_say(_all(), PixelUi.GOLD_HI)


func _area(painter: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(painter)
	_root.add_child(c)
	return c


## Sat down, or back at the top for another go.
func open() -> void:
	if not _on:
		_drop = 0.0
	_on = true
	_drop_card()
	_pop_tex = null
	_pop.queue_redraw()
	get_tree().set_group("hud", "sledding", true)


func close() -> void:
	_on = false
	_drop_card()
	_pop_tex = null
	_pop.queue_redraw()
	get_tree().set_group("hud", "sledding", false)


func _exit_tree() -> void:
	if _on:
		get_tree().set_group("hud", "sledding", false)


## The result card is up.
func shown() -> bool:
	return _card != null


## Down again after `air` s: the board jumps on its ropes, and a real hop gets a word.
func landed(air: float) -> void:
	_jolt = 1.0
	if air > 0.2:
		_say("Whee!" if air > 0.55 else "Hop!", PixelUi.GOLD_HI)


## `d` s behind (or ahead of) your best ride here.
func split(d: float) -> void:
	_say("%s%.1f" % ["-" if d < 0.0 else "+", absf(d)], GOOD if d <= 0.0 else LATE)


func _say(what: String, color: Color) -> void:
	_pop_tex = _digits(what, color, color.lerp(Color.WHITE, 0.35), PixelUi.OUTLINE)
	_pop.size = _pop_tex.get_size()
	_pop.queue_redraw()
	var p := PixelUi.px()
	var vp := PixelHud.area(_root)
	var left := roundf((vp.x - _pop.size.x) / 2.0 / p) * p
	_pop.modulate.a = 1.0
	if _pop.has_meta("tw"):
		(_pop.get_meta("tw") as Tween).kill()
	var tw := _pop.create_tween()
	_pop.set_meta("tw", tw)
	tw.tween_method(func(y: float): _pop.position = Vector2(left, roundf(_word_y() + y) * p), 0.0, 9.0, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_interval(1.0)
	tw.tween_property(_pop, "modulate:a", 0.0, 0.35)


# ---------------------------------------------------------------- what this run counts, and its words (HudSki has its own)

func _many() -> int:
	return SledRun.BELLS


func _got() -> Dictionary:
	return _run.rung


func _icon(i: int) -> String:
	return "bell" if i in _got() else "bell_off"


func _all() -> String:
	return "All bells!"


func _missed() -> String:
	return "ring every bell"


func _par() -> float:
	return SledRun.PAR


func _best() -> float:
	return float(GameState.g.get("sledBest", 0.0))


## More lines on the card.
func _extra() -> Array:
	return []


## The card's keys, and those under the board: waiting at the top, and on the way.
func _after() -> Array:
	return [["E", "Ride again"], ["W", "Get up"]]


func _ways(at_top: bool) -> Array:
	return [["W", "push off"], ["A D", "lean"], ["E", "get off"]] if at_top else [["A D", "lean: ride the blue ice, ring the bells"]]


# ---------------------------------------------------------------- the result

func finish() -> void:
	_drop_card()
	var better: bool = _run.was_best > 0.0 and _run.time < _run.was_best
	_card = _sheet("New best!" if better else "Finish!")
	var star := _star_art()
	_root.add_child(_card)
	var col := PixelUi.fit(VBoxContainer.new(), Vector2(150, 0), 6) as VBoxContainer
	_card.add_child(col)
	var row := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 6) as HBoxContainer
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	_stars.clear()
	for i in 3:
		var st := PixelUi.fit(PixelUi.icon_rect(star[0]), Vector2(star[2], star[2])) as TextureRect
		row.add_child(st)
		_stars.append(st)
	var clock := Control.new()
	clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PixelUi.fit(clock, Vector2(0, 16))
	clock.draw.connect(func():
		var tex := _digits("%.1f" % _run.time, PixelUi.BERRY.darkened(0.12), PixelUi.BERRY, PixelUi.PAPER_LINE)
		clock.set_meta("tex", tex)   # kept: a drawn texture that _digits lets go of turns white
		clock.draw_texture(tex, (Vector2((clock.size.x - tex.get_width()) / 2.0, 0) / PixelUi.px()).round() * PixelUi.px()))
	col.add_child(clock)
	var word := "Your first time down!"
	if better:
		word = "%.1f seconds faster than before." % maxf(_run.was_best - _run.time, 0.1)
	elif _run.was_best > 0.0:
		word = "Your best is %.1f." % _run.was_best
	col.add_child(PixelUi.label(word, "PxBody", HORIZONTAL_ALIGNMENT_CENTER))
	var bells := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 2) as HBoxContainer
	bells.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(bells)
	for i in _many():
		bells.add_child(PixelUi.fit(PixelUi.icon_rect(_icon(i)), Vector2(9, 9)))
	var more := []
	if _run.time > _par():
		more.append("beat %.1f" % _par())
	if _got().size() < _many():
		more.append(_missed())
	if more:
		col.add_child(PixelUi.label("For another star, %s." % " or ".join(more), "PxBody", HORIZONTAL_ALIGNMENT_CENTER))
	for line in _extra():
		col.add_child(PixelUi.label(line, "PxText", HORIZONTAL_ALIGNMENT_CENTER))
	var keys := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 12) as HBoxContainer
	keys.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(keys)
	for k in _after():
		var pair := PixelUi.fit(HBoxContainer.new(), Vector2.ZERO, 4) as HBoxContainer
		pair.add_child(PixelUi.key(k[0]))
		pair.add_child(PixelUi.label(k[1], "PxText"))
		keys.add_child(pair)
	_card.modulate.a = 0.0
	var tw := _card.create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(_card, "modulate:a", 1.0, 0.2)
	for i in _run.stars:   # one after the other, each a little higher
		tw.tween_interval(0.22)
		tw.tween_callback(func():
			_stars[i].set_meta("px_icon", star[1])
			_stars[i].texture = PixelUi.icon(star[1])
			_won(_stars[i]))


## How far the card is pushed down just now.
func _give() -> float:
	return 0.0


## A star just turned up on the card.
func _won(_star: TextureRect) -> void:
	pass


func _drop_card() -> void:
	if _card:
		_card.queue_free()
		_card = null


# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	_drop = move_toward(_drop, 1.0 if _on and _card == null else 0.0, dt / 0.45)
	_root.visible = (_on or _drop > 0.0) and not GameState.ui_open
	if not _root.visible:
		return
	_jolt = move_toward(_jolt, 0.0, dt / 0.5)
	_ring = move_toward(_ring, 0.0, dt / 0.35)
	if _k != PixelHud.sizes():
		_k = PixelHud.sizes()
		_big.clear()
		_keys_for = ""
	var p := PixelUi.px()
	PixelHud.fill(_root)
	var vp := (PixelHud.area(_root) / p).floor()
	var e := 1.0 - pow(1.0 - _drop, 3.0)
	var hop := roundf(sin(_jolt * PI * 3.0) * _jolt * 3.0)
	_lay(vp, e, hop)
	_hint(p, vp)
	if _card:
		_card.reset_size()
		_card.position = Vector2(roundf((vp.x - _card.size.x / p) / 2.0), roundf((vp.y - _card.size.y / p) * 0.42 + _give())) * p


## Where the pieces go: `vp` the view in art pixels, `e` how far in they are, `hop` the jolt of a landing.
func _lay(vp: Vector2, e: float, hop: float) -> void:
	var p := PixelUi.px()
	_put(_board, Vector2(roundf((vp.x - BOARD.x) / 2.0), roundf((e - 1.0) * (HANG + BOARD.y + 2.0)) + hop), Vector2(BOARD.x, HANG + BOARD.y))
	var tally := _many() * 11 - 2
	_put(_bells, Vector2(roundf((vp.x - tally) / 2.0), _board.position.y / p + HANG + BOARD.y + 4), Vector2(tally, 9))
	_bells.modulate.a = e
	_put(_map, Vector2(6, vp.y - MAP.y - 6), Vector2(MAP))
	_map.modulate.a = 1.0 if _on else e


## The words' and the keys' height, art pixels from the top.
func _word_y() -> float:
	return HANG + BOARD.y + 9


func _keys_y(_vp: Vector2) -> float:
	return HANG + BOARD.y + 18


## The result's card, and a star on it before and after it is won.
func _sheet(title: String) -> PanelContainer:
	return PixelUi.panel(title)


func _star_art() -> Array:
	return ["star_big_off", "star_big", 18]


func _put(c: Control, at: Vector2, size: Vector2) -> void:
	c.position = at * PixelUi.px()
	c.size = size * PixelUi.px()
	c.queue_redraw()


## The keys that do something just now, under the board: at the top how to start, then how to steer until you are under way.
func _hint(p: int, vp: Vector2) -> void:
	var want := "" if not _on or _run.done else ("start" if _run.v < 0.1 else "lean")
	if want != _keys_for and want != "":
		_keys_for = want
		for c in _keys.get_children():
			_keys.remove_child(c)
			c.queue_free()
		_keys.add_theme_constant_override("separation", 9 * p)
		for k in (_ways(want == "start")):
			var pair := PixelHud.row(3)
			for one in String(k[0]).split(" "):
				pair.add_child(PixelHud.key(one))
			pair.add_child(PixelHud.text(k[1]))
			_keys.add_child(pair)
	var clear: bool = want == "" or want == "lean" and _run.time > 2.5
	_keys.modulate.a = move_toward(_keys.modulate.a, 0.0 if clear else 1.0, get_process_delta_time() / 0.3)
	_keys.reset_size()
	_keys.position = Vector2(roundf((vp.x - _keys.size.x / p) / 2.0), _keys_y(vp)) * p


# ---------------------------------------------------------------- the pieces

func _draw_board() -> void:
	var p := PixelUi.px()
	for x in [10, BOARD.x - 13]:   # the ropes, twisted
		for y in HANG + 8:
			_board.draw_rect(Rect2(x * p, y * p, 4 * p, p), PixelUi.OUTLINE)
			_board.draw_rect(Rect2((x + 1) * p, y * p, 2 * p, p), Color("#C9A87E") if y % 3 else Color("#8F725B"))
	PixelUi.draw_art(_board, "board", Rect2(0, HANG, BOARD.x, BOARD.y), 16, 22, 18, 15)
	var time := maxf(float(_run.time), 0.0)
	var tex := _digits("%.1f" % time, PixelUi.GOLD_HI, PixelUi.CREAM_HI, PixelUi.OUTLINE)
	_board.draw_texture(tex, Vector2(roundf((BOARD.x - tex.get_width() / float(p)) / 2.0), HANG + 8) * p)
	var best := _best()
	var f := PixelUi.pixel_font()
	var s := 8 * PixelUi.text_px()
	var line := "BEST %.1f" % best if best > 0.0 else "FIRST RUN"
	var w := f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	var at := Vector2(roundf((BOARD.x * p - w) / 2.0 / p), HANG + 33) * p
	_board.draw_string(f, at + Vector2(0, p), line, HORIZONTAL_ALIGNMENT_LEFT, -1, s, PixelUi.WOOD_LO)
	_board.draw_string(f, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, s, PixelUi.GOLD_HI)


## A bell for each on the run, in the order you pass them: gold once rung, the last one hopping.
func _draw_bells() -> void:
	var last := -1
	for i in _got():
		last = maxi(last, i)
	for i in _many():
		var up := roundf(_ring * 3.0) if i == last else 0.0
		_bells.draw_texture(PixelUi.icon(_icon(i)), Vector2(i * 11, -up) * PixelUi.px())


## Where inn-space (x, z) is on the card, in art pixels.
func _on_map(x: float, z: float) -> Vector2:
	return (Vector2(MAP_IN) + (Vector2(x, z) - MAP_AT) * MAP_K).round()


func _draw_map() -> void:
	var p := PixelUi.px()
	_map.draw_texture(PixelUi.icon("map_run"), Vector2.ZERO)
	var l := SledRun.LEAD
	var was := Vector2(-9, -9)
	while l < _run.s:   # the way you have come: a dash every few pixels
		var at: Vector3 = _run.at(l)
		var q := _on_map(at.x, at.z)
		if q.distance_to(was) >= 3.0:
			_map.draw_rect(Rect2((q - Vector2(1, 1)) * p, Vector2(3, 3) * p), Color(PixelUi.BERRY, 0.35))
			_map.draw_rect(Rect2(q * p, Vector2(2, 2) * p), PixelUi.BERRY)
			was = q
		l += 0.5
	for i in SledRun.BELLS:
		if not i in _run.rung:
			var b: Vector3 = _run.at(SledRun.bell_at(i), SledRun.ice(SledRun.bell_at(i)))
			_map.draw_texture(PixelUi.icon("map_bell"), (_on_map(b.x, b.z) - Vector2(2, 2)) * p)
	var here: Vector3 = _run.at(_run.s, _run.x)
	_map.draw_texture(PixelUi.icon("map_sled"), (_on_map(here.x, here.z) - Vector2(4, 4)) * p)


## `PixelUi.big_letters`, the last few kept.
static func _digits(t: String, color: Color, hi: Color, rim: Color) -> Texture2D:
	var id := "%s:%s" % [color.to_html(), t]
	if _big.has(id):
		return _big[id]
	if _big.size() > 24:
		_big.erase(_big.keys()[0])
	_big[id] = PixelUi.big_letters(t, color, hi, rim)
	return _big[id]
