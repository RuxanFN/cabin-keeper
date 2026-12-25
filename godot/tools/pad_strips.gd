extends SceneTree
## Frame strips of the repainted pads (CozyPad): runs each pad at 60 fps through a short scripted moment (a hit, a new star,
## a pour, a plop) and saves every few frames side by side, 2x, as screenshots/pads/strip_<pad>.png. Pixels only (what
## `present` adds on screen, the pop and hit-stop, is not in it). Runs headless:
## godot_console --headless --path godot --script tools/pad_strips.gd [-- stir fish pour drop dough deco oven season chop]

const OUT := "res://screenshots/pads/"
const DT := 1.0 / 60.0
const COLS := 6


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var want := OS.get_cmdline_user_args()
	for k in ["stir", "fish", "pour", "drop", "dough", "deco", "oven", "season", "chop"]:
		if want.is_empty() or k in want:
			call("_" + k)
	quit()


## Runs `frames` frames of `step` (frame index, t) and keeps the frames in `keep`.
func _strip(name: String, pad: CozyPad, frames: int, keep: Array, step: Callable) -> void:
	var shots: Array[Image] = []
	for i in frames:
		step.call(i, i * DT)
		if i in keep:
			shots.append(pad.img.duplicate())
	var rows := ceili(shots.size() / float(COLS))
	var sheet := Image.create(COLS * (CozyPad.W + 4), rows * (CozyPad.H + 4), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.12, 0.1, 0.12))
	for j in shots.size():
		sheet.blend_rect(shots[j], Rect2i(0, 0, CozyPad.W, CozyPad.H), Vector2i((j % COLS) * (CozyPad.W + 4), (j / COLS) * (CozyPad.H + 4)))
	sheet.resize(sheet.get_width() * 2, sheet.get_height() * 2, Image.INTERPOLATE_NEAREST)
	sheet.save_png(OUT + "strip_" + name + ".png")
	print("saved strip_", name, " (", shots.size(), " frames)")


static func _every(a: int, b: int, s: int) -> Array:
	return range(a, b, s)


func _stir() -> void:
	var pad := CozyStir.new()
	var S := {"cx": 20.0, "cy": 0.0, "w": 1.3, "spin": 0.0, "by_key": false}
	_strip("stir", pad, 190, [0, 6, 12, 18, 21, 24, 30, 38, 42, 48, 56, 66, 80, 100, 130, 160, 180, 189], func(i: int, t: float) -> void:
		S.spin = t * 3.0
		S.cx = cos(S.spin) * 20.0
		S.cy = sin(S.spin) * 20.0
		pad.rich = mini(CozyStir.RICH, i / 5)   # a thin broth to a rich one
		if i == 20:
			pad.burst(112, 90, "perfect")
		if i == 40:
			pad.golden()
		pad.draw(DT, S, Vector2(0.9, 1.7), false, Color("c9792e"), 1 if i < 52 else 2, 3.0 + t, ["potato", "carrot", "onion"]))


func _season() -> void:
	var pad := CozySeason.new()
	var S := {"c": 0.58, "kind": "salt", "fall": null}   # a live pinch: the mitten slides, drops at frame 12, lands
	_strip("season", pad, 60, _every(0, 60, 4), func(i: int, t: float) -> void:
		if i == 12:
			S.fall = {"t": 0.0, "v": 0.4 + t * 0.4, "grade": "good"}
		elif S.fall != null:
			S.fall.t += DT
		if i == 45:
			pad.burst(CozySeason.drop_x(S.fall.v), CozyStir.CY + 4, "good")
			S.fall = null
		pad.draw_season(DT, S, Color("c9792e"), 0 if i < 45 else 1, 0.4 + t * 0.4, 3.0 + t, ["potato", "carrot", "onion"]))


func _fish() -> void:
	var pad := CozyFish.new()
	var F := {"fx": 50.0, "fy": 36.0, "cx": 46.0, "cy": 40.0, "vx": 1.0, "run": 0.0, "tension": 0.5, "prog": 0.3, "fish": "trout"}
	_strip("fish", pad, 72, _every(0, 72, 4), func(i: int, t: float) -> void:
		F.fx = 50.0 + sin(t * 2.0) * 14.0
		F.vx = 1.0 if cos(t * 2.0) > 0.0 else -1.0
		F.run = 0.5 if i > 40 else 0.0
		F.tension = 0.5 + (0.45 if i > 50 else 0.0)
		F.prog = 0.3 + t * 0.2
		if i == 30:
			pad.burst(104, 74, "perfect")
		pad.draw(DT, F, Vector2(0.22, 0.76), 2.0 + t))


func _pour() -> void:   # a perfect pour, then one that goes over the rim
	for over in [false, true]:
		var pad := CozyCocoa.new()
		var sim := CocoaPour.new()
		var PP := {"sim": sim, "p": Vector2(0.77, 0.83)}
		var S := {"off": -1}
		_strip("pour_over" if over else "pour", pad, 390, _every(0, 390, 13), func(i: int, t: float) -> void:
			var hold: bool = S.off < 0 and sim.fill() < (1.06 if over else 0.71)
			if not hold and S.off < 0:
				S.off = i
			sim.step(DT, hold, PP.has("grade"))
			if PP.has("grade"):
				PP.gt += DT
			elif S.off >= 0 and sim.quiet():
				PP["grade"] = "miss" if over else "perfect"
				PP["gt"] = 0.0
				print("let go at frame ", S.off, ", settled at ", snappedf(sim.fill(), 0.001))
				pad.burst_quiet(CocoaPour.MX, CocoaPour.level_y(minf(sim.fill(), 1.0)), PP.grade)
			pad.draw_pour(DT, PP, 2.0 + t))


func _drop() -> void:
	var pad := CozyCocoa.new()
	var D := {"t": 0.0, "hx": 56.0, "left": 2, "fall": [], "in_mug": [], "gold": true, "sd": 0.0, "wob": false}
	var m := {"x": 56.0, "y": 12.0, "vy": 0.0, "vx": 0.0, "gold": false, "done": false, "in": false, "off": 0.0}
	_strip("drop", pad, 324, _every(0, 72, 6) + _every(72, 324, 42), func(i: int, t: float) -> void:
		if i == 6:
			D.left = 1
			D.fall.append(m)
		if not m.done and D.fall.size() > 0:
			m.vy += 260.0 * DT
			m.y += m.vy * DT
			if m.y >= 49.0:
				m.done = true
				m["in"] = true
				D.in_mug.append(m)
				pad.burst(m.x * 2.0, 98, "good")
		pad.draw_drop(DT, D, true, 56.0, 2.0 + t))


func _dough() -> void:   # rolling the ball out (frames 0-35), then cutting: a star, a tree, a mitten, a miss
	var pad := CozyCookie.new()
	var D := {"phase": "roll", "kinds": ["choc"], "sel": 0, "t": 0.0, "placed": [], "sd": 0.0, "sel_x": 0.0, "done": false,
		"grid": DoughSheet.ball(), "cur": Vector2(112, 88), "shape": 1}
	_strip("dough", pad, 72, _every(0, 72, 4), func(i: int, t: float) -> void:
		D.t = t
		if i < 36:
			var a: Vector2 = D.cur
			D.cur = Vector2(112 + sin(t * 9.0) * 60.0, 88 + sin(t * 9.0 + 1.2) * 30.0 + sin(t * 2.3) * 10.0)
			DoughSheet.roll(D.grid, a, D.cur)
			pad.draw_roll(DT, D, "choc", Cocoa.COOKIE, t)
			return
		if i == 36:
			D.phase = "cut"
			D.grid.fill(1.0)   # show clean cuts
			D.grid[DoughSheet.COLS * 2 + 3] = 2.2   # and one lump
			D.look = D.grid.duplicate()
		D.cur = Vector2(60 + (i - 36) * 3.0, 70)
		for k in [[40, Vector2(64, 70), 1], [50, Vector2(100, 70), 2], [60, Vector2(136, 70), 3], [66, Vector2(64, 70), 0]]:
			if i == k[0]:
				D.shape = k[2]
				var gr := DoughSheet.cut_grade(D.grid, k[1])
				D.placed.append({"px": k[1].x, "py": k[1].y, "grade": gr, "shape": Cocoa.SHAPES[k[2]]})
				DoughSheet.cut(D.grid, k[1])
				pad.burst(k[1].x, k[1].y, gr)
		pad.draw_cut(DT, D, true, "choc", Cocoa.COOKIE, t))


func _deco() -> void:   # piping round a star, then a mitten
	var pad := CozyCookie.new()
	var D := {"todo": [0, 1], "at": 0, "t": 0.0, "cur": Vector2(112, 80), "hold": true, "dots": [], "res": [], "done": false,
		"shape": "star", "line": CozyCookie.icing_line("star", "sugar", CozyCookie.DECO_AT, CozyCookie.DECO_R)}
	_strip("deco", pad, 72, _every(0, 72, 4), func(i: int, t: float) -> void:
		var line: Array = D.line
		if i == 44:
			D.res.append("perfect")
			pad.burst(112, 60, "perfect")
			D.at = 1
			D.shape = "mitten"
			D.line = CozyCookie.icing_line("mitten", "sugar", CozyCookie.DECO_AT, CozyCookie.DECO_R)
			D.dots = []
			line = D.line
		var k := (i % 44) * 3
		for j in range(k, mini(k + 3, line.size())):
			D.dots.append(line[j])
		D.cur = line[mini(k + 2, line.size() - 1)]
		D.hit = line.map(func(q): return D.dots.has(q))
		pad.draw_deco(DT, D, true, "sugar", Cocoa.COOKIE, t))


func _oven() -> void:
	var pad := CozyCookie.new()
	_strip("oven", pad, 72, _every(0, 72, 6), func(i: int, t: float) -> void:
		pad.draw_oven(DT, "ready", 0.5 + t * 0.5, "choc", 6, Cocoa.COOKIE, 2.0 + t))


func _chop() -> void:
	for k in ["carrot", "potato", "onion", "turnip", "mushroom", "fish", "corn", "oats"]:
		var pad := CozyChop.new()
		var cuts := []
		if CozyChop.LOOK.has(k):
			for x in [-0.5, 0.0, 0.48]:
				cuts.append({"x": roundf(CozyChop.LOOK[k][0] * x), "done": false, "gap": 0.0})
		var C := {"kind": k, "cuts": cuts, "x": 86.0, "down": 9.0, "slide": 0.0, "shaken": 0.0, "did": (["potato", "onion"] if k != "potato" else ["carrot", "mushroom"]), "stars": 2, "wait": 0.0}
		_strip("chop_" + k, pad, 60, [2, 13, 15, 17, 19, 21, 23, 26, 30, 36, 46, 59], func(i: int, _t: float) -> void:
			C.down += DT
			var was: float = C.down - DT
			if i in [12, 40]:
				C.down = 0.0
				if cuts.is_empty():
					C.shaken += 0.34
					pad.spill(k)
				else:
					C["hit"] = cuts[0 if i == 12 else 1]
					C.hit.done = true
					C.x = CozyChop.CX + C.hit.x + pad._shift(cuts.filter(func(c): return c.done and c != C.hit), C.hit.x, 0.0)
			elif C.get("hit") != null and was < CozyChop.THROUGH and C.down >= CozyChop.THROUGH:
				pad.chips(C.x, k)
				pad.burst(C.x, CozyChop.CY - CozyChop._height(k) - 4.0, "perfect" if i < 40 else "good")
			for c in cuts:
				if c.done and c == C.get("hit") and C.down < CozyChop.THROUGH:
					c.gap = 2.5 * clampf((C.down - CozyChop.TOUCH) / (CozyChop.THROUGH - CozyChop.TOUCH), 0.0, 1.0)
				elif c.done:
					c.gap = lerpf(c.gap, CozyChop.GAP, 1.0 - exp(-DT * 13.0))
			if C.down >= CozyChop.LIFT:
				C["hit"] = null
			pad.draw(DT, C, true))
