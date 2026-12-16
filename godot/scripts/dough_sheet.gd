class_name DoughSheet
## The cookie dough on the sheet (Kevin 2026-12-15), as a 14 x 8 grid of thickness cells: the roll and the cuts. No game
## state here, so the pads, their art and the checks all share it. cocoa_pads.gd drives it; CozyCookie draws it.

const COLS := 14
const ROWS := 8
const CELL := 12.0
const GRID0 := Vector2(28, 40)   ## the grid's corner, in pad pixels (224 x 160)
const CUT_R := 14.0              ## the cells a cutter takes, by their centres

## A ball of dough in the middle: enough to cover the whole grid at an even 0.85, well inside the good range.
static func ball() -> PackedFloat32Array:
	var g := PackedFloat32Array()
	g.resize(COLS * ROWS)
	var cells := []
	for r in ROWS:
		for c in COLS:
			if Vector2((c + 0.5 - COLS / 2.0) / 3.6, (r + 0.5 - ROWS / 2.0) / 2.2).length() <= 1.0:
				cells.append(r * COLS + c)
	var each := COLS * ROWS * 0.85 / cells.size()
	for i in cells:
		g[i] = each * randf_range(0.85, 1.15)
	return g


static func cell_at(p: Vector2) -> Vector2i:
	return Vector2i(floori((p.x - GRID0.x) / CELL), floori((p.y - GRID0.y) / CELL))


static func cell_mid(c: int, r: int) -> Vector2:
	return GRID0 + Vector2((c + 0.5) * CELL, (r + 0.5) * CELL)


## The pin moved from `a` to `b`: under it (4 cells wide, 2 high) the thick dough is pushed on ahead and the rest evens out.
static func roll(g: PackedFloat32Array, a: Vector2, b: Vector2) -> void:
	var mv := (b - a) / CELL
	var dist := minf(mv.length(), 1.0)
	if dist <= 0.0:
		return
	var c0 := cell_at(b)
	var foot := []
	var sum := 0.0
	for r in range(c0.y - 1, c0.y + 1):
		for c in range(c0.x - 2, c0.x + 2):
			if c >= 0 and r >= 0 and c < COLS and r < ROWS:
				foot.append(Vector2i(c, r))
				sum += g[r * COLS + c]
	if foot.is_empty():
		return
	var mean := sum / foot.size()
	var sx := int(signf(mv.x))
	var sy := int(signf(mv.y))
	var fx := absf(mv.x) / (absf(mv.x) + absf(mv.y))
	for f in foot:   # it evens out under the pin (the footprint keeps its dough)
		var i: int = f.y * COLS + f.x
		g[i] += (mean - g[i]) * minf(1.0, dist * 0.9)
	for f in foot:
		var i: int = f.y * COLS + f.x
		var extra := g[i] - 1.0
		if extra <= 0.0:
			continue
		var m := extra * minf(1.0, dist * 1.4)
		for k in 2:   # the rest is pushed ahead, split by how the pin moved
			var to: Vector2i = f + (Vector2i(sx, 0) if k == 0 else Vector2i(0, sy))
			var share := m * (fx if k == 0 else 1.0 - fx)
			if share > 0.0 and to != f and to.x >= 0 and to.y >= 0 and to.x < COLS and to.y < ROWS:
				g[i] -= share
				g[to.y * COLS + to.x] += share


## How even a rolled sheet is: the share of the dough's cells (any dough at all) that lie between 0.6 and 1.5.
static func evenness(g: PackedFloat32Array) -> float:
	var n := 0
	var ok := 0
	for v in g:
		if v > 0.15:
			n += 1
			if v >= 0.6 and v <= 1.5:
				ok += 1
	return ok / float(maxi(n, 1))


## What a cut at `p` would be: "perfect", "good" (a thick lump under it) or "miss" (too little dough, or cut already).
static func cut_grade(g: PackedFloat32Array, p: Vector2) -> String:
	var lo := 9.0
	var hi := 0.0
	var any := false
	for r in ROWS:
		for c in COLS:
			if cell_mid(c, r).distance_to(p) <= CUT_R:
				any = true
				lo = minf(lo, g[r * COLS + c])
				hi = maxf(hi, g[r * COLS + c])
	if not any or lo < 0.5:
		return "miss"
	return "good" if hi > 1.7 else "perfect"


## The cutter takes the dough under it.
static func cut(g: PackedFloat32Array, p: Vector2) -> void:
	for r in ROWS:
		for c in COLS:
			if cell_mid(c, r).distance_to(p) <= CUT_R:
				g[r * COLS + c] = 0.0
