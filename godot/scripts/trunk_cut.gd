class_name TrunkCut
## The part of a yard pine's trunk the axe can reach (2.0 felling): a grid of radii and colours taken from Kevin's tree
## (yard_boles.json, build_tripo_pines.py `yard`), rebuilt with every blow so the cut is really in the wood.
## A wound is [ang, y, depth]: the side it was struck from (atan2(-z, x) in the tree), how high, and how deep, in tree metres.
## The arrays are worked out apart from the mesh (`bole_arrays`, `split_arrays`), so a swing can have them ready off the main
## thread before its blow lands. UV.x is how far the axe moved a point in, UV.y the trunk's radius there before it did.

const SHADER := preload("res://shaders/trunk_cut.gdshader")
const FILE := "res://assets/models/yard_boles.json"
const CAP := 9            ## rings across a torn end
const SNAP := 0.9         ## rad: a blow this near an open wound goes into it
const LIP := 0.015        ## m: a blow this close outside a wound still slips into it
const COARSE := 0.05      ## m between the rows of whole trunk
const FINE := 0.007       ## m between them where the axe has been
static var _boles := {}


## {y0, y1, seg, rows, r, c} of "Tree_yard1" or "Tree_yard2".
static func grid(kind: String) -> Dictionary:
	if _boles.is_empty():
		_boles = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		for k in _boles:
			_boles[k].r = PackedFloat32Array(_boles[k].r)
			_boles[k].c = PackedFloat32Array(_boles[k].c)
			_boles[k].seg = int(_boles[k].seg)
			_boles[k].rows = int(_boles[k].rows)
	return _boles[kind]


static func dir_of(ang: float) -> Vector3:
	return Vector3(cos(ang), 0, -sin(ang))


## The trunk's radius at `y`, averaged round it.
static func radius(g: Dictionary, y: float) -> float:
	var j := clampi(roundi((y - g.y0) / (g.y1 - g.y0) * g.rows), 0, g.rows) * int(g.seg)
	var t := 0.0
	for i in g.seg:
		t += g.r[j + i]
	return t / g.seg


## Which open wound a blow from `ang` at `y` falls in, -1 for none.
static func lands_in(wounds: Array, ang: float, y: float) -> int:
	for i in wounds.size():
		var up: float = y - wounds[i][1]
		if absf(angle_difference(wounds[i][0], ang)) < SNAP and absf(up) < _open(wounds[i][2], up > 0.0) + LIP:
			return i
	return -1


## Puts a blow into `wounds`: deepens the open wound it falls in, or opens one. Returns which.
static func strike(wounds: Array, ang: float, y: float, deeper: float) -> int:
	var i := lands_in(wounds, ang, y)
	if i >= 0:
		wounds[i][2] += deeper
		return i
	wounds.append([ang, y, deeper])
	return wounds.size() - 1


## The whole bole with its wounds.
static func bole_arrays(g: Dictionary, wounds: Array) -> Array:
	return _build(g, wounds, g.y0, g.y1, false, false)


## Broken through at `y`: [the stump's top, the butt of the fallen trunk], each with a torn end.
static func split_arrays(g: Dictionary, wounds: Array, y: float) -> Array:
	return [_build(g, wounds, g.y0, y, false, true), _build(g, wounds, y, g.y1, true, false)]


static func mesh(arrays: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


static func _hash(a: float, b: float) -> float:
	return fposmod(sin(a * 41.3 + b * 289.1) * 43758.5453, 1.0)


## How far a wound `deep` opens above (`up`) or below its heart: the top face is chopped steeper than the bottom one.
static func _open(deep: float, up: bool) -> float:
	return 0.03 + deep * (0.62 if up else 0.36)


## The heights of the rings from `from` to `to`: close together in the wounds.
static func _rows(wounds: Array, from: float, to: float) -> PackedFloat32Array:
	var ys := PackedFloat32Array([from])
	var y := from
	while y < to - 0.001:
		var step := COARSE
		for w in wounds:
			var lo: float = w[1] - _open(w[2], false) - 0.004
			if y >= lo and y < w[1] + _open(w[2], true):
				step = FINE
			elif y < lo:
				step = minf(step, maxf(FINE * 0.5, lo - y))
		y = minf(to, y + step)
		ys.append(y)
	return ys


## One ring of the trunk at `y`, carved.
static func _ring(g: Dictionary, wounds: Array, near: PackedFloat32Array, y: float, pts: PackedVector3Array, cols: PackedColorArray, uvs: PackedVector2Array) -> void:
	var f: float = clampf((y - g.y0) / (g.y1 - g.y0), 0.0, 1.0) * g.rows
	var j := mini(int(f), g.rows - 1)
	var k := f - j
	var seg: int = g.seg
	for i in seg:
		var a := j * seg + i
		var b := a + seg
		var r0 := lerpf(g.r[a], g.r[b], k)
		var p := dir_of(TAU * i / seg) * r0
		var was := p
		for q in wounds.size():
			var w: Array = wounds[q]
			var up: float = y - w[1]
			var open := _open(w[2], up > 0.0)
			if absf(up) >= open:
				continue
			var d := dir_of(w[0])
			var across := p.x * d.z - p.z * d.x
			# each bite of the axe leaves its own flat, a little deeper or shallower and tipped its own way
			var row := floorf(up / 0.024)
			var col := floorf(across / 0.085 + _hash(row, 3.0))
			var tip := (_hash(row, col) - 0.5) * 0.012 + (_hash(col, row + 9.0) - 0.5) * 0.22 * (up / 0.024 - row - 0.5) * 0.024
			var face: float = near[q] - w[2] * (1.0 - absf(up) / open) + tip * minf(1.0, w[2] * 12.0)
			var over := p.dot(d) - face
			if over > 0.0:
				p -= d * over
		var moved := Vector2(p.x - was.x, p.z - was.z).length()
		if moved > 0.0:   # the radius the whole trunk has on the side this point is on now
			var at := fposmod(atan2(-p.z, p.x) / TAU, 1.0) * seg
			r0 = lerpf(g.r[j * seg + int(at) % seg], g.r[j * seg + (int(at) + 1) % seg], at - int(at))
		p.y = y
		pts.append(p)
		uvs.append(Vector2(moved, r0))
		cols.append(Color(lerpf(g.c[a * 3], g.c[b * 3], k), lerpf(g.c[a * 3 + 1], g.c[b * 3 + 1], k), lerpf(g.c[a * 3 + 2], g.c[b * 3 + 2], k)))


static func _build(g: Dictionary, wounds: Array, from: float, to: float, torn_low: bool, torn_high: bool) -> Array:
	var seg: int = g.seg
	var pts := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var near := PackedFloat32Array()
	for w in wounds:
		near.append(radius(g, w[1]))
	var ys := _rows(wounds, from, to)
	var rows := ys.size() - 1
	for y in ys:
		_ring(g, wounds, near, y, pts, cols, uvs)
	for j in rows:
		for i in seg:
			var a := j * seg + i
			var b := j * seg + (i + 1) % seg
			idx.append_array([a, a + seg, b, b, a + seg, b + seg])
	for end in [0, 1]:
		if not (torn_low if end == 0 else torn_high):
			continue
		# the torn end: rings drawn in to the middle of what was still holding, its fibres standing up in splinters, most of them
		# where it held on longest (away from the cut)
		var rim := 0 if end == 0 else rows * seg
		var mid := Vector3.ZERO
		for i in seg:
			mid += pts[rim + i] / seg
		var last := rim
		for q in range(1, CAP + 1):
			var at := pts.size()
			for i in seg:
				var p := pts[rim + i].lerp(mid, float(q) / CAP)
				var h := _hash(i * 0.37 + q * 3.1, 7.7)
				var held := 1.0
				for w in wounds:
					held = minf(held, clampf(0.55 - p.dot(dir_of(w[0])) * 4.0, 0.12, 1.0))
				p.y += (0.006 + h * h * h * 0.15 * held) * (1.0 if q < CAP else 0.3) * (1.0 if end == 1 else -1.0)
				pts.append(p)
				cols.append(cols[rim + i])
				uvs.append(Vector2(1, uvs[rim + i].y))
			for i in seg:
				var a := last + i
				var b := last + (i + 1) % seg
				var c := at + i
				var d := at + (i + 1) % seg
				idx.append_array([a, c, b, b, c, d] if end == 1 else [a, b, c, b, d, c])
			last = at
	var nrm := PackedVector3Array()
	nrm.resize(pts.size())
	for t in range(0, idx.size(), 3):
		var n := (pts[idx[t + 2]] - pts[idx[t]]).cross(pts[idx[t + 1]] - pts[idx[t]])
		for q in 3:
			nrm[idx[t + q]] += n
	for i in nrm.size():
		nrm[i] = nrm[i].normalized() if nrm[i].length_squared() > 0.0 else Vector3.UP
	_slivers(g, wounds, near, from, to, pts, nrm, cols, uvs, idx)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


## Slivers the axe has lifted along the lower lip of each cut: thin, curling out, still held at one end.
static func _slivers(g: Dictionary, wounds: Array, near: PackedFloat32Array, from: float, to: float, pts: PackedVector3Array, nrm: PackedVector3Array,
		cols: PackedColorArray, uvs: PackedVector2Array, idx: PackedInt32Array) -> void:
	for q in wounds.size():
		var w: Array = wounds[q]
		var d := dir_of(w[0])
		var side := Vector3(d.z, 0, -d.x)
		for k in 12:
			var spread: float = minf(0.85, 0.35 + w[2] * 3.0)
			var a := (_hash(k, w[0] + 1.0) * 2.0 - 1.0) * spread
			var out := (d * cos(a) + side * sin(a)).normalized()
			var r: float = near[q] * 0.975
			# where the cut's face meets the bark on this side
			var deep: float = w[2] - near[q] * (1.0 - cos(a))
			if deep <= 0.01:
				continue
			var y: float = w[1] - _open(w[2], false) * (deep / w[2])
			var long := 0.018 + 0.035 * _hash(k, 5.0)
			if y < from + 0.01 or y + long > to:
				continue
			var wide := out.cross(Vector3.UP) * (0.0025 + 0.004 * _hash(k, 8.0))
			var root := out * r + Vector3.UP * (y - 0.002)
			var at := pts.size()
			for s in 4:
				var t := s / 3.0
				var p := root + Vector3.UP * (long * t * 0.8) + out * (0.004 + 0.03 * t * t * (0.4 + _hash(k, 2.0)))
				for e in [-1.0, 1.0]:
					pts.append(p + wide * e * (1.0 - t * 0.9))
					nrm.append((out - Vector3.UP * t).normalized())
					cols.append(Color(0.1, 0.05, 0.04))
					uvs.append(Vector2(1, near[q] * 1.25))   # sapwood all through
			for s in 3:
				var b := at + s * 2
				idx.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
