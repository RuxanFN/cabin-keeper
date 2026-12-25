extends RefCounted
## Frame strips of the treat pads (CozyTreat), played by a scripted hand, like pad_strips.gd. Runs headless, one pad or all:
## godot_console --headless --path godot --script tools/run_late.gd -- treat_strips.gd <out dir> [skillet fish bread score mallow sausage cheesetoast pie coffee pick]

const DT := 1.0 / 60.0
const ALL := ["skillet", "fish", "bread", "score", "mallow", "sausage", "cheesetoast", "pie", "coffee", "pick"]
var out := ""


func run(a: Array) -> void:
	out = a[0]
	for k in ALL:
		if a.size() == 1 or k in a:
			call("_" + k)


## Runs `pad` until it is done or `secs` are up. `hand` plays it (frame, seconds); pictures are taken at `at` seconds, `cols` across.
func _strip(name: String, pad: CozyTreat, secs: float, at: Array, hand: Callable, cols := 4) -> void:
	pad.rng.seed = 5
	var shots: Array[Image] = []
	var took := []
	var i := 0
	while i * DT < secs and shots.size() < at.size():
		hand.call(i, i * DT)
		pad.step(DT)
		if i == 0 or i * DT > at[shots.size()] - 0.2:   # only the frames just before a picture: springs and sparks need a few
			var t0 := Time.get_ticks_usec()
			pad.draw(DT)
			if i > 0:
				took.append((Time.get_ticks_usec() - t0) / 1000.0)
		if i * DT >= at[shots.size()]:
			shots.append(pad.img.duplicate())
		i += 1
	var rows := ceili(shots.size() / float(cols))
	var sheet := Image.create(cols * (CozyPad.W + 4), rows * (CozyPad.H + 4), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.12, 0.1, 0.12))
	for j in shots.size():
		sheet.blend_rect(shots[j], Rect2i(0, 0, CozyPad.W, CozyPad.H), Vector2i((j % cols) * (CozyPad.W + 4), (j / cols) * (CozyPad.H + 4)))
	sheet.resize(sheet.get_width() * 2, sheet.get_height() * 2, Image.INTERPOLATE_NEAREST)
	sheet.save_png(out + "/strip_" + name + ".png")
	took.sort()
	print("strip_%s: %d frames, a draw takes %.1f ms, the slowest %.1f, done %s, %s" % [name, shots.size(), took[took.size() / 2], took[-1], pad.done, pad.result()])


func _pan(k: String) -> void:
	var pad := CozySkillet.new(k)
	_strip(k if k == "fish" else "skillet", pad, 60.0, [0.3, 2.0, 5.0, 7.2, 7.6, 8.1, 10.0, 11.8, 12.0, 12.2, 12.4, 12.6, 12.8, 13.0, 13.2, 15.5, 17.3, 17.5, 17.7, 40.0], func(i: int, t: float) -> void:
		if pad.phase == "butter":
			pad.tip = Vector2(cos(t * 3.1), sin(t * 3.1)) * (0.35 + 0.65 * absf(sin(t * 0.55)))
		elif not pad.cake.is_empty():
			if pad.can_flick() and pad.under() > 0.48:
				pad.toss(0.5, 0.0)
			elif pad.cake.air == 1:
				pad.tip.x = clampf(pad.cake.x / CozySkillet.REACH, -1.0, 1.0))


func _skillet() -> void:
	_pan("pancakes")


func _fish() -> void:
	_pan("fish")


func _bread() -> void:
	var pad := CozyBread.new()
	_strip("bread", pad, 30.0, [0.5, 1.33, 1.42, 1.5, 1.6, 1.8, 2.72, 2.8, 2.9, 3.0, 3.1, 3.3, 4.05, 4.12, 4.2, 4.3, 5.4, 6.7, 9.4, 12.0], func(_i: int, _t: float) -> void:
		if pad.beat > 0.96:
			pad.knead(pad.want()))


func _score() -> void:
	var pad := CozyBread.new(true)
	_strip("score", pad, 12.0, [0.1, 0.4, 0.7, 1.0, 1.5, 1.9, 2.4, 2.8, 3.1, 3.4, 3.8, 4.1], func(_i: int, t: float) -> void:
		if pad.cut.size() > 0 and pad.cut[-1].f < 1.0:
			var l: Array = CozyBread.SLASH[pad.cut.size() - 1]
			pad.tip = (l[0] as Vector2).lerp(l[1], minf(1.05, pad.cut[-1].f + 0.02)) + Vector2(sin(t * 5.0) * 2.0, 0))


func _toasting(k: String) -> void:
	var pad := CozyToast.new(k)
	_strip(k, pad, 40.0, [0.2, 0.7, 1.4, 2.0, 2.6, 3.2, 3.8, 4.4, 5.0, 5.6, 6.2, 7.0, 7.4, 8.4, 11.0, 12.0, 14.0, 14.3, 14.6, 15.0], func(i: int, t: float) -> void:
		if pad.burn > 0.0:
			if t > 14.2 and i % 5 == 0:
				pad.move(Vector2(12 if (i / 5) % 2 else -12, 0))
			return
		pad.ang_v = 0.85
		pad.hold_ = 0.62 if t < 10.0 else 1.0
		if pad.share() > 0.9 and pad.can_take() and t < 10.0:
			pad.press(true))


func _mallow() -> void:
	_toasting("mallow")


func _sausage() -> void:
	_toasting("sausage")


func _cheesetoast() -> void:
	_toasting("cheesetoast")


func _pie() -> void:
	var pad := CozyPie.new()
	_strip("pie", pad, 40.0, [0.1, 0.4, 0.7, 1.0, 1.3, 1.6, 1.9, 2.3, 4.0, 6.0, 8.0, 10.0, 11.5, 12.3, 12.7, 13.4, 15.5, 18.0, 20.5, 21.6], func(_i: int, _t: float) -> void:
		if pad.phase == "weave" and pad._wait <= 0.0:
			var c := pad.next_col()
			pad._want = 1.0 if c < 0 or CozyPie.should(pad.row, c) else -1.0
			pad._run(0.0095)
		elif pad.phase == "crimp":
			var m := int(fposmod(roundf(pad.a / TAU * 12.0), 12.0))
			if not pad.hitm[m] and absf(angle_difference(pad.a, m / 12.0 * TAU)) < 0.03:
				pad.press(true))


func _coffee() -> void:
	var pad := CozyCoffee.new()
	_strip("coffee", pad, 60.0, [0.2, 1.0, 1.15, 1.3, 1.45, 6.0, 11.0, 12.6, 12.9, 13.4, 13.7, 14.0, 14.5, 15.5, 17.0, 19.0, 21.0, 23.0, 25.0, 27.5], func(_i: int, t: float) -> void:
		if pad.phase == "grind":
			pad.hand = Vector2.from_angle(t * 7.0) * 20.0
		elif pad.phase == "pour":
			var r := 0.25 + 0.6 * absf(sin(t * 0.8))
			pad.spout = CozyCoffee.F + Vector2(cos(t * 3.0) * r * 46.0, sin(t * 3.0) * r * 20.0)
			pad.press(pad.lvl < (0.68 if pad.pouring else 0.5)))


func _pick() -> void:
	var pad := CozyPick.new(["cheesetoast", "sausage", "mallow"])
	_strip("pick", pad, 3.0, [0.1, 0.6, 1.1, 1.6], func(i: int, _t: float) -> void:
		if i in [30, 60]:
			pad.move(Vector2(180, 0)))
	var two := CozyPick.new(["pancakes", "panfish"])
	_strip("pick2", two, 3.0, [0.3, 0.9], func(i: int, _t: float) -> void:
		if i == 30:
			two.move(Vector2(180, 0)))
