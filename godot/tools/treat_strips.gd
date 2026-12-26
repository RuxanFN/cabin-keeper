extends RefCounted
## Frame strips of the treat pads (CozyTreat), played by a scripted hand, like pad_strips.gd. Runs headless, one pad or all:
## godot_console --headless --path godot --script tools/run_late.gd -- treat_strips.gd <out dir> [skillet fish bread score mallow sausage cheesetoast pie coffee pick oven syrup]

const DT := 1.0 / 60.0
const Check := preload("res://scripts/check_treats.gd")   ## its hand plays them
const ALL := ["skillet", "fish", "bread", "score", "mallow", "sausage", "cheesetoast", "pie", "coffee", "pick", "oven", "syrup"]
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


func _play(_i: int, t: float, pad: CozyTreat) -> void:
	Check.hand(pad, t)


func _pan(k: String) -> void:
	var pad := CozySkillet.new(k)
	_strip(k if k == "fish" else "skillet", pad, 60.0, [0.3, 2.0, 5.0, 7.2, 7.6, 8.1, 10.0, 11.8, 12.0, 12.2, 12.4, 12.6, 12.8, 13.0, 13.2, 15.5, 17.3, 17.5, 17.7, 40.0], _play.bind(pad))


func _skillet() -> void:
	_pan("pancakes")


func _fish() -> void:
	_pan("fish")


func _bread() -> void:
	var pad := CozyBread.new()
	_strip("bread", pad, 30.0, [0.5, 1.33, 1.42, 1.5, 1.6, 1.8, 2.72, 2.8, 2.9, 3.0, 3.1, 3.3, 4.05, 4.12, 4.2, 4.3, 5.4, 6.7, 9.4, 12.0], _play.bind(pad))


func _score() -> void:
	var pad := CozyBread.new(true)
	_strip("score", pad, 12.0, [0.1, 0.4, 0.7, 1.0, 1.5, 1.9, 2.4, 2.8, 3.1, 3.4, 3.8, 4.1], _play.bind(pad))


func _toasting(k: String) -> void:
	var pad := CozyToast.new(k)
	_strip(k, pad, 40.0, [0.2, 0.7, 1.4, 2.0, 2.6, 3.2, 3.8, 4.4, 5.0, 5.6, 6.2, 7.0, 7.4, 8.4, 11.0, 12.0, 14.0, 14.3, 14.6, 15.0], func(i: int, t: float) -> void:
		if pad.burn > 0.0:
			if t > 14.2 and i % 5 == 0:
				pad.move(Vector2(12 if (i / 5) % 2 else -12, 0))
			return
		if t < 10.0:
			Check.hand(pad, t)
		else:
			pad.ang_v = 0.85
			pad.hold_ = 1.0)


func _mallow() -> void:
	_toasting("mallow")


func _sausage() -> void:
	_toasting("sausage")


func _cheesetoast() -> void:
	_toasting("cheesetoast")


func _pie() -> void:
	var pad := CozyPie.new()
	_strip("pie", pad, 40.0, [0.1, 0.4, 0.7, 1.0, 1.3, 1.6, 1.9, 2.3, 4.0, 6.0, 8.0, 10.0, 11.5, 12.3, 12.7, 13.4, 15.5, 18.0, 20.5, 21.6], _play.bind(pad))


func _coffee() -> void:
	var pad := CozyCoffee.new()
	_strip("coffee", pad, 60.0, [0.2, 1.0, 1.15, 1.3, 1.45, 6.0, 11.0, 12.6, 12.9, 13.4, 13.7, 14.0, 14.5, 15.5, 17.0, 19.0, 21.0, 23.0, 25.0, 27.5], _play.bind(pad))


func _pick() -> void:
	var pad := CozyPick.new(["cheesetoast", "sausage", "mallow"])
	_strip("pick", pad, 3.0, [0.1, 0.6, 1.1, 1.6], func(i: int, _t: float) -> void:
		if i in [30, 60]:
			pad.move(Vector2(180, 0)))
	var two := CozyPick.new(["pancakes", "panfish"])
	_strip("pick2", two, 3.0, [0.3, 0.9], func(i: int, _t: float) -> void:
		if i == 30:
			two.move(Vector2(180, 0)))


## The Dutch oven's pad with a loaf and a pie in it, raw to burnt.
func _oven() -> void:
	var sheet := Image.create(4 * (CozyPad.W + 4), 2 * (CozyPad.H + 4), false, Image.FORMAT_RGBA8)
	for r in 2:
		var pad := CozyCookie.new()
		for i in 4:
			var b: float = [0.0, 0.3, 0.5, 1.15][i]
			for f in 30:
				pad.draw_oven(DT, "ready", b, ["bread", "pie"][r], 5, Cocoa.LOAVES, i + f * DT)
			sheet.blend_rect(pad.img, Rect2i(0, 0, CozyPad.W, CozyPad.H), Vector2i(i * (CozyPad.W + 4), r * (CozyPad.H + 4)))
	sheet.save_png(out + "/strip_oven.png")


func _syrup() -> void:
	var pad := CozySyrup.new()
	_strip("syrup", pad, 40.0, [0.4, 3.0, 8.0, 13.0, 15.0, 16.5, 17.6, 18.0, 19.5, 20.0, 21.0, 23.5], _play.bind(pad))
