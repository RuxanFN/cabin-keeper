class_name FloorDust
extends Node3D
## The dust, cat hair and leaves on the inn's floor on the first night (wake.gd has the broom). The broom does not rub them out, it pushes them: what
## it takes off the boards it lays down ahead of itself, so a soft bank builds up and rolls along in front. Dust balls, tufts of Biscuit's hair and dry leaves skitter off.
## Boots and paws leave prints in it. A drift counts as swept once the broom has been all over it, wherever the dust went: `away()` blows the rest out
## of the door.

signal drift_done(i: int, at: Vector3)

const FLOOR := Rect2(-4.0, -2.9, 8.0, 5.9)          ## x, z, and how far
const RES := Vector2i(240, 177)
## It lies over the whole floor (Christian, 2026-12-28: not in patches). What has to be swept: x, z, radius: a real heap of it each, with a warm
## rim round it till it is done (Christian, 2027-01-01: clear where to sweep). By the door, in the middle, by the
## armchair (Kevin, 2026-12-26: not a chore); the gust takes the rest
const DRIFTS := [[1.5, 1.8, 0.55], [0.0, 0.7, 0.56], [2.15, -0.1, 0.48]]
const DOOR := Vector3(2.0, 0.0, 3.08)
const HALF_W := 0.23         ## half the broom's width on the floor, ...
const HALF_D := 0.075        ## ... and half its depth
const MOST := 3.2            ## a bank gets no higher than this, it spills to the sides
const SWEPT := 0.75          ## this much of a drift brushed over, and it is done
const PRINT := Vector2i(1000, 738)     ## the prints' picture: 8 mm to a dot
const LEAF := 0
const BALL := 1         ## a ball of dust: fluff and hair in a tangle
const HAIR := 2         ## one of Biscuit's hairs
const MANY := [10, 40, 340]

var gone := false
var _d := PackedFloat32Array()     ## per cell: how much dust, and when the broom was last there (s, below 0 never)
var _of := PackedByteArray()       ## per cell: which drift it is part of (1..), 0 none or brushed over
var _cells := []                   ## per drift: how many cells it had, ...
var _left := []                    ## ... how many the broom has not been over, ...
var _next := -1                    ## the cell to sweep next (`nearest`)
var _img: Image
var _tex: ImageTexture
var _changed := false
var _prints: Image
var _ptex: ImageTexture
var _mat: ShaderMaterial
var _t := 0.0
var _bits: Array = []              ## [{k, i, p, v, q, w, s, on}]
var _mm: Array[MultiMesh] = []
var _puff: GPUParticles3D
var _motes: GPUParticles3D
var _gust: GPUParticles3D
var _rng := RandomNumberGenerator.new()
var _wind := -1.0                  ## s since the gust came in
var _ring := -1.0                  ## s since a drift was done
var _ring_v := 2.2
var _swept := -1                   ## the heap that gleam clears away as it runs out
var _rims := PackedVector4Array()  ## per drift: its middle, its radius, how bright its rim is
var _feet := {}                    ## who -> [where the last print was, which foot]
var flew := {}                     ## what the last stroke sent off: kind -> how many (wake.gd plays their sounds)
var last_leaf := Vector3.INF       ## where a leaf last took off (Biscuit goes for it)


func _init() -> void:
	name = "FloorDust"
	_rng.seed = 5


func _ready() -> void:
	_lay()
	_scatter()
	_puff = Fx.vapor(40, 1.1, 0.3, Color(0.56, 0.60, 0.68, 0.34), 2.4)
	var pm := _puff.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(HALF_W, 0.01, 0.05)
	pm.spread = 28.0
	pm.initial_velocity_min = 0.15
	pm.initial_velocity_max = 0.55
	pm.damping_min = 0.5
	pm.damping_max = 0.9
	_puff.emitting = false
	add_child(_puff)
	_motes = _make_motes()
	add_child(_motes)


# ---------------------------------------------------------------- laying it down

func _at(x: float, z: float) -> Vector2i:
	return Vector2i(clampi(int((x - FLOOR.position.x) / FLOOR.size.x * RES.x), 0, RES.x - 1), clampi(int((z - FLOOR.position.y) / FLOOR.size.y * RES.y), 0, RES.y - 1))


func _lay() -> void:
	_d.resize(RES.x * RES.y * 2)
	_of.resize(RES.x * RES.y)
	for q in DRIFTS:
		_cells.append(0)
		_left.append(0)
	var ragged := FastNoiseLite.new()   # ragged drifts, not round spots
	ragged.seed = 3
	ragged.frequency = 0.9
	for y in RES.y:
		for x in RES.x:
			var p := Vector2(FLOOR.position.x + (x + 0.5) / RES.x * FLOOR.size.x, FLOOR.position.y + (y + 0.5) / RES.y * FLOOR.size.y)
			var v := 0.0
			var who := 0
			for k in DRIFTS.size():
				var q: Array = DRIFTS[k]
				var off := p.distance_to(Vector2(q[0], q[1])) / float(q[2])
				if off < 1.9:
					var edge := off + 0.9 * ragged.get_noise_2d(p.x, p.y)
					var a := maxf(smoothstep(1.3, 0.6, edge), 0.3 * smoothstep(1.75, 1.2, edge))   # thick, and a film round it
					if a > v:
						v = a
						who = k + 1 if a > 0.5 else 0
			var i := y * RES.x + x
			var film := 0.62 + 0.5 * ragged.get_noise_2d(p.x * 0.6 + 40.0, p.y * 0.6)   # everywhere, thicker here and there
			_d[i * 2] = maxf(film, v * (1.9 + 0.7 * ragged.get_noise_2d(p.x * 3.0, p.y * 3.0 + 20.0))) * clampf(minf(minf(x, RES.x - 1 - x), minf(y, RES.y - 1 - y)) / 9.0, 0.0, 1.0)
			_d[i * 2 + 1] = -100.0
			_of[i] = who
			if who:
				_cells[who - 1] += 1
				_left[who - 1] += 1
	_img = Image.create_from_data(RES.x, RES.y, false, Image.FORMAT_RGF, _d.to_byte_array())
	_tex = ImageTexture.create_from_image(_img)
	_prints = Image.create_empty(PRINT.x, PRINT.y, false, Image.FORMAT_L8)
	_ptex = ImageTexture.create_from_image(_prints)
	var mi := MeshInstance3D.new()
	mi.name = "Dust"
	var pm := PlaneMesh.new()
	pm.size = FLOOR.size
	pm.subdivide_width = RES.x - 1
	pm.subdivide_depth = RES.y - 1
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/floor_dirt.gdshader")
	_mat.set_shader_parameter("map", _tex)
	_mat.set_shader_parameter("prints", _ptex)
	_mat.set_shader_parameter("noise", Fx.noise())
	_mat.set_shader_parameter("size", FLOOR.size)
	_mat.set_shader_parameter("door", Vector2(DOOR.x, DOOR.z) - FLOOR.get_center())
	for q in DRIFTS:
		_rims.append(Vector4(q[0] - FLOOR.get_center().x, q[1] - FLOOR.get_center().y, q[2], 1.0))
	_mat.set_shader_parameter("rims", _rims)
	pm.material = _mat
	mi.mesh = pm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(FLOOR.get_center().x, 0.012, FLOOR.get_center().y)
	add_child(mi)


func _bit_mesh(k: int) -> Mesh:
	if k == LEAF:
		var o := Hands.clone_item("Wake_leaf")
		var src := o.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var m := src.mesh.duplicate() as Mesh
		for s in m.get_surface_count():
			var was := src.get_active_material(s)
			if was is StandardMaterial3D:
				was = was.duplicate()
				was.vertex_color_use_as_albedo = true
				was.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.surface_set_material(s, was)
		o.free()
		return m
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if k == BALL:
		for i in 30:   # a loose tangle, flattened: curls on a ball, thinner outside
			var r := 0.034 * pow(_rng.randf(), 0.7)
			var on := Quaternion(Vector3(_rng.randf() - 0.5, _rng.randf() - 0.5, _rng.randf() - 0.5).normalized(), _rng.randf() * TAU)
			_strand(st, func(t: float) -> Vector3: return (on * Vector3(cos(t * 3.6) * r, 0.004 * sin(t * 9.0 + i), sin(t * 3.6) * r)) * Vector3(1.0, 0.4, 1.0), 0.0015)
	else:
		_strand(st, func(t: float) -> Vector3: return Vector3((t - 0.5) * 0.09, 0, 0.02 * sin(t * 3.4) + 0.006 * sin(t * 8.0)), 0.002)   # `_show` bends each its own way
	st.set_material(mat)
	return st.commit()


## One hair along `at`(0..1), tapering to its ends, lit as the floor is.
static func _strand(st: SurfaceTool, at: Callable, wide: float) -> void:
	const N := 7
	for i in N:
		var a: Vector3 = at.call(float(i) / N)
		var b: Vector3 = at.call(float(i + 1) / N)
		var side := (b - a).cross(Vector3.UP).normalized() * wide * 0.5
		var wa := sin(PI * (0.08 + 0.84 * i / N))
		var wb := sin(PI * (0.08 + 0.84 * (i + 1) / N))
		for p: Vector3 in [a - side * wa, b - side * wb, b + side * wb, a - side * wa, b + side * wb, a + side * wa]:
			st.set_normal(Vector3.UP)
			st.add_vertex(p)


func _scatter() -> void:
	var tints := [[Color("ffffff"), Color("ffd9a0"), Color("e2a48c")], [Color("5c6679"), Color("4d576a"), Color("6d778b")], [Color("ff9a55"), Color("fff0e2"), Color("f58a45"), Color("e3e8f2")]]
	for k in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _bit_mesh(k)
		mm.instance_count = MANY[k]
		_mm.append(mm)
		var n := MultiMeshInstance3D.new()
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # MultiMesh: see PERF.md, the render thread
		n.multimesh = mm
		n.custom_aabb = AABB(Vector3(-5, -0.1, -4), Vector3(10, 3, 9))
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if k == LEAF else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		for i in MANY[k]:
			var q: Array = DRIFTS[i % DRIFTS.size()]
			var r := sqrt(_rng.randf()) * float(q[2]) * 1.0
			var a := _rng.randf() * TAU
			var at := Vector3(q[0] + cos(a) * r, 0.0, q[1] + sin(a) * r)
			if i % 2:   # the rest anywhere on the floor
				at = Vector3(_rng.randf_range(-3.7, 3.7), 0.0, _rng.randf_range(-2.4, 2.8))
			var b := {"k": k, "i": i, "p": at, "v": Vector3.ZERO, "w": Vector3.ZERO, "on": false,
				"yaw": _rng.randf() * TAU, "s": _rng.randf_range(0.7, 1.15) if k == LEAF else _rng.randf_range(0.55, 1.5)}
			b.q = _flat(b)
			b.p.y = _rest(b)
			mm.set_instance_color(i, (tints[k][_rng.randi() % tints[k].size()] as Color).lightened(_rng.randf() * 0.08))
			_bits.append(b)
			_show(b)


## How it lies when it is still.
func _flat(b: Dictionary) -> Quaternion:
	return Quaternion(Vector3.UP, b.yaw)


func _amount(p: Vector3) -> float:
	var c := _at(p.x, p.z)
	return _d[(c.y * RES.x + c.x) * 2]


## The top of the dust, where a bit comes to lie.
func _rest(b: Dictionary) -> float:
	return 0.014 + 0.018 * maxf(0.0, _amount(b.p) - 0.35) + [0.002, 0.009, 0.001][b.k]


func _show(b: Dictionary) -> void:
	var size: Vector3 = Vector3(b.s, b.s, b.s * 1.6 * sin(b.i * 2.4)) if b.k == HAIR else Vector3.ONE * b.s   # curled one way, straight, or the other
	if b.s > 0.0 and absf(size.z) < 0.1:
		size.z = 0.1
	_mm[b.k].set_instance_transform(b.i, Transform3D(Basis(b.q as Quaternion) * Basis.from_scale(size), b.p))


## Specks of dust hanging in the firelight where you have been sweeping.
func _make_motes() -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.3, 0.05, 0.3)
	pm.direction = Vector3.UP
	pm.spread = 50.0
	pm.initial_velocity_min = 0.1
	pm.initial_velocity_max = 0.45
	pm.gravity = Vector3(0, 0.02, 0)
	pm.damping_min = 0.2
	pm.damping_max = 0.4
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.5
	pm.turbulence_noise_scale = 1.6
	pm.turbulence_influence_min = 0.02
	pm.turbulence_influence_max = 0.06
	pm.scale_min = 0.4
	pm.scale_max = 1.0
	pm.color_ramp = Fx.ramp([0.0, 0.15, 0.7, 1.0], [Color(1, 0.78, 0.48, 0), Color(1, 0.8, 0.5, 0.75), Color(1, 0.78, 0.48, 0.5), Color(1, 0.75, 0.45, 0)])
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = Fx.dot()
	var q := QuadMesh.new()
	q.size = Vector2(0.009, 0.009)
	q.material = m
	var p := Fx._emitter(70, 3.4, pm, q)
	p.local_coords = false
	p.emitting = false
	return p


# ---------------------------------------------------------------- the broom

## One step of a stroke: the broom's head is at `p` and moves along `dir` by `far` m. How much dust it had in front of it (about 0-1).
func sweep(p: Vector3, dir: Vector2, far: float, dt: float) -> float:
	if gone:
		return 0.0
	var side := Vector2(-dir.y, dir.x)
	var cell := FLOOR.size.x / RES.x
	var r := HALF_W + 0.04
	var a := _at(p.x - r, p.z - r)
	var b := _at(p.x + r, p.z + r)
	var took := 0.0
	var ahead := HALF_D + far + 0.02
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var o := Vector2(FLOOR.position.x + (x + 0.5) * cell - p.x, FLOOR.position.y + (y + 0.5) * cell - p.z)
			var u := o.dot(dir)
			var w := o.dot(side)
			# the straw's front is round, and its ends are ragged
			if absf(w) > HALF_W - 0.03 * absf(sin((u + p.x + p.z) * 43.0)) or absf(u + 1.1 * w * w) > HALF_D + far * 0.5:
				continue
			var i := y * RES.x + x
			if _of[i]:
				var k := _of[i] - 1
				_of[i] = 0
				_left[k] -= 1
			var had := _d[i * 2]
			_d[i * 2 + 1] = _t
			if had <= 0.02:
				continue
			# the ends of the head brush lighter, and each lock of straw leaves its own faint line
			var keep := 0.03 * absf(sin(w * 190.0)) + 0.5 * smoothstep(HALF_W * 0.8, HALF_W, absf(w)) * minf(had, 0.5)
			var move := maxf(0.0, had - keep)
			_d[i * 2] = had - move
			took += move
			var heap := maxf(0.0, move - 0.6)
			var q := o + dir * (ahead + _rng.randf() * (0.03 + 0.03 * heap)) + side * _rng.randf_range(-1.0, 1.0) * (0.02 + 0.05 * heap)
			# shared out over the four cells round where it lands, or every grain shows as a square
			var gx := clampf((p.x + q.x - FLOOR.position.x) / cell - 0.5, 0.0, RES.x - 1.001)
			var gy := clampf((p.z + q.y - FLOOR.position.y) / cell - 0.5, 0.0, RES.y - 1.001)
			var fx := gx - floorf(gx)
			var fy := gy - floorf(gy)
			var j := (int(gy) * RES.x + int(gx)) * 2
			move *= 0.965
			_d[j] = minf(MOST, _d[j] + move * (1.0 - fx) * (1.0 - fy))
			_d[j + 2] = minf(MOST, _d[j + 2] + move * fx * (1.0 - fy))
			_d[j + RES.x * 2] = minf(MOST, _d[j + RES.x * 2] + move * (1.0 - fx) * fy)
			_d[j + RES.x * 2 + 2] = minf(MOST, _d[j + RES.x * 2 + 2] + move * fx * fy)
	_rub(Vector2(p.x, p.z), dir, HALF_D + far * 0.5)
	_changed = true
	var load_ := clampf(took / 40.0, 0.0, 1.0)
	_puff.position = p + Vector3(dir.x * 0.14, 0.05, dir.y * 0.14)
	_puff.rotation.y = atan2(-dir.x, -dir.y)
	(_puff.process_material as ParticleProcessMaterial).direction = Vector3(0, 0.7, -1).normalized()
	_puff.emitting = load_ > 0.12
	_puff.amount_ratio = clampf(load_ * 1.4, 0.15, 1.0)
	_motes.position = p + Vector3(0, 0.2, 0)
	_motes.emitting = load_ > 0.08
	var speed := far / maxf(dt, 0.001)
	for e in _bits:
		if e.s <= 0.0:
			continue
		var o: Vector2 = Vector2(e.p.x - p.x, e.p.z - p.z)
		var u := o.dot(dir)
		if u < -0.04 or u > HALF_D + far + 0.03 or absf(o.dot(side)) > HALF_W + 0.02 or e.p.y > 0.14:
			continue
		if e.on and Vector2(e.v.x, e.v.z).dot(dir) > speed * 0.7:   # on its way already
			continue
		var f: float = speed * _rng.randf_range(0.75, 1.15)
		var s := _rng.randf_range(-0.4, 0.4)
		var up: float = [_rng.randf_range(0.35, 1.0), _rng.randf_range(0.1, 0.6), _rng.randf_range(0.1, 0.5)][e.k]
		if not e.on:
			flew[e.k] = int(flew.get(e.k, 0)) + 1
		if e.k == LEAF:
			last_leaf = e.p
		e.v = Vector3(dir.x * f + side.x * s, up, dir.y * f + side.y * s)
		e.w = Vector3(_rng.randf_range(-9, 9), _rng.randf_range(-6, 6), _rng.randf_range(-9, 9))
		e.on = true
	for k in _left.size():
		if _left[k] > 0 and _left[k] <= _cells[k] * (1.0 - SWEPT):
			_finish(k)
	return load_


## The broom is off the floor.
func lift() -> void:
	_puff.emitting = false
	_motes.emitting = false


func _finish(k: int) -> void:
	_left[k] = 0
	for i in _of.size():
		if _of[i] == k + 1:
			_of[i] = 0
	var q: Array = DRIFTS[k]
	_shine(Vector3(q[0], 0.0, q[1]), 2.2)
	_swept = k
	drift_done.emit(k, Vector3(q[0], 0.1, q[1]))


## What is left of a heap that is done goes with the gleam, `r` m out by now.
func _clear(k: int, r: float) -> void:
	var q: Array = DRIFTS[k]
	r = minf(r, float(q[2]) * 1.6)
	var a := _at(q[0] - r, q[1] - r)
	var b := _at(q[0] + r, q[1] + r)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var c := _spot(y * RES.x + x)
			if Vector2(c.x - q[0], c.z - q[1]).length() < r:
				var i := (y * RES.x + x) * 2
				_d[i] = minf(_d[i], 0.1)
	_changed = true


## A gleam runs out over the clean boards from here.
func _shine(at: Vector3, speed: float) -> void:
	_ring = 0.0
	_ring_v = speed
	_mat.set_shader_parameter("ring_at", Vector2(at.x, at.z) - FLOOR.get_center())


func done() -> int:
	return _left.count(0)


## 1 untouched, 0 all swept.
func left() -> float:
	var s := 0.0
	for k in _left.size():
		s += float(_left[k]) / _cells[k]
	return s / _left.size()


## Where to sweep next: a spot well inside what is left, near `p`. It stays the same until the broom has been there.
func nearest(p: Vector3):
	if _next >= 0 and _of[_next]:
		return _spot(_next)
	var best := -INF
	_next = -1
	for y in range(3, RES.y - 3, 4):
		for x in range(3, RES.x - 3, 4):
			var i := y * RES.x + x
			if _of[i] == 0:
				continue
			var round := 0   # how much of it is around there: not the last crumbs of an edge first
			for o in [-3, 3, -3 * RES.x, 3 * RES.x]:
				round += int(_of[i + o] > 0)
			var c := _spot(i)
			var v := round * 0.12 - Vector2(c.x - p.x, c.z - p.z).length()
			if v > best:
				best = v
				_next = i
	return _spot(_next) if _next >= 0 else null


func _spot(i: int) -> Vector3:
	return Vector3(FLOOR.position.x + (i % RES.x + 0.5) / RES.x * FLOOR.size.x, 0.25, FLOOR.position.y + (i / RES.x + 0.5) / RES.y * FLOOR.size.y)


# ---------------------------------------------------------------- out of the door

## The wind that brought it in takes it out again: everything streams to the door and is gone, and the floor gleams.
func away() -> void:
	if gone:
		return
	gone = true
	_wind = 0.0
	lift()
	_gust = Fx.vapor(90, 1.0, 0.42, Color(0.60, 0.64, 0.72, 0.3), 2.0)
	_gust.position = Vector3(0.0, 0.12, -0.3)
	var to := (DOOR - _gust.position).normalized()
	var pm := _gust.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(1.7, 0.05, 1.3)
	pm.direction = Vector3(to.x, 0.06, to.z)
	pm.spread = 12.0
	pm.initial_velocity_min = 1.4
	pm.initial_velocity_max = 2.6
	add_child(_gust)


func _blow(dt: float) -> void:
	_wind += dt
	_mat.set_shader_parameter("wind", maxf(0.0, _wind - 0.35) / 2.1)
	if _wind > 1.7:
		_gust.emitting = false
	if _ring < 0.0 and _wind > 2.3:
		_shine(DOOR + Vector3(0, 0, -0.2), 3.6)
	for e in _bits:
		if e.s <= 0.0:
			continue
		var to := DOOR + Vector3(0, 0.25, 0.9) - (e.p as Vector3)
		var d := to.length()
		if _wind < 0.4 + 0.07 * (e.i % 9):
			continue
		e.on = true
		var aim: Vector3 = Vector3(to.x, 0, to.z).normalized() * (2.6 + 0.25 * (e.i % 5))
		var swirl := Vector3(-aim.z, 0, aim.x) * 0.35 * sin(_wind * 7.0 + e.i)
		e.v = (e.v as Vector3).lerp(aim + swirl + Vector3.UP * (0.5 * sin(_wind * 5.0 + e.i * 1.7) + (0.25 - e.p.y) * 2.0), 1.0 - exp(-4.0 * dt))
		if d < 0.55 or e.p.z > DOOR.z + 0.3 or _wind > 3.6:
			e.s = 0.0
			e.on = false
			_show(e)
	if _wind > 4.8:
		queue_free()


# ---------------------------------------------------------------- the frame

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if not gone and _ring < 0.0 and cam and cam.global_position.distance_squared_to(global_position) > 6400.0:
		return   # nobody within 80 m to see it; a gust on its way out is let finish
	_t += dt
	_mat.set_shader_parameter("now", _t)
	if _ring >= 0.0:
		_ring += dt
		_mat.set_shader_parameter("ring", _ring * _ring_v)
		_mat.set_shader_parameter("ring_on", 1.0 - smoothstep(0.5, 1.5, _ring))
		if _swept >= 0:
			_clear(_swept, _ring * _ring_v)
		if _ring > 1.0:
			_swept = -1
		if _ring > 1.6 and not gone:
			_ring = -1.0
	for k in _rims.size():
		_rims[k].w = move_toward(_rims[k].w, 1.0 if _left[k] > 0 and not gone else 0.0, dt * 2.5)
	_mat.set_shader_parameter("rims", _rims)
	if gone:
		_blow(dt)
	else:
		_print_feet()
	for e in _bits:
		if e.on:
			_fly(e, dt)
	if _changed:
		_changed = false
		_img.set_data(RES.x, RES.y, false, Image.FORMAT_RGF, _d.to_byte_array())
		_tex.update(_img.duplicate())   # a copy: the render thread reads it while this one is painted on


## A leaf rocks down through the air, a dust ball floats down, hair hangs in the air a while.
func _fly(e: Dictionary, dt: float) -> void:
	var v: Vector3 = e.v
	var low := _rest(e)
	if not gone:
		v.y -= [3.4, 2.2, 1.6][e.k] * dt
	if e.k == LEAF and e.p.y > low + 0.02:
		var drag := exp(-1.6 * dt)
		v.x *= drag
		v.z *= drag
		v.y = maxf(v.y, -0.55)
		v += Vector3(cos(e.yaw + _t * 6.0), 0, sin(e.yaw + _t * 6.0)) * 0.9 * dt
	var p: Vector3 = e.p + v * dt
	var x0 := FLOOR.position.x + 0.14
	var x1 := FLOOR.end.x - 0.14
	var z0 := FLOOR.position.y + 0.35
	var z1 := FLOOR.end.y - 0.1
	if not gone:
		if p.x < x0 or p.x > x1:
			v.x *= -0.3
		if p.z < z0 or p.z > z1:
			v.z *= -0.3
		p.x = clampf(p.x, x0, x1)
		p.z = clampf(p.z, z0, z1)
	var spin: Vector3 = e.w
	if spin.length() > 0.01:
		e.q = (Quaternion(spin.normalized(), spin.length() * dt) * (e.q as Quaternion)).normalized()
	if p.y <= low:
		p.y = low
		v.y = -v.y * [0.12, 0.1, 0.0][e.k]
		if v.y < 0.12:
			v.y = 0.0
		var flat := Vector2(v.x, v.z)
		var slow := flat.move_toward(Vector2.ZERO, (3.2 if e.k == LEAF else 4.5) * dt)
		v.x = slow.x
		v.z = slow.y
		e.w = spin * exp(-9.0 * dt)
		e.yaw += e.w.y * dt + slow.length() * dt * (2.0 if e.i % 2 else -2.0)
		e.q = (e.q as Quaternion).slerp(_flat(e), 1.0 - exp(-14.0 * dt))
		if slow.length() < 0.02 and v.y == 0.0 and not gone and (e.q as Quaternion).angle_to(_flat(e)) < 0.05:
			e.on = false
			e.q = _flat(e)
	e.p = p
	e.v = v
	_show(e)


# ---------------------------------------------------------------- footprints

func _print_feet() -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p:
		_step(p, 0.34, 0.1, p.global_rotation.y, false)
	var c := get_tree().get_first_node_in_group("cat") as Cat
	if c and not c.carried:
		_step(c, 0.13, 0.035, c.global_rotation.y, true)


func _step(who: Node3D, stride: float, half: float, _yaw: float, paw: bool) -> void:
	var q := to_local(who.global_position)
	if absf(q.y) > 0.25 or not FLOOR.has_point(Vector2(q.x, q.z)):
		return
	var at := Vector2(q.x, q.z)
	if not _feet.has(paw):
		_feet[paw] = [at, 1.0]
		return
	var go: Vector2 = at - _feet[paw][0]
	if go.length() < stride:
		return
	var foot: float = -_feet[paw][1]
	_feet[paw] = [at, foot]
	if go.length() > stride * 3.0:   # set down somewhere else
		return
	var dir := go.normalized()
	var out := Vector2(-dir.y, dir.x) * half * foot
	if not paw:
		_stamp(at + out, dir, false)
		return
	for hind in [0.0, 1.0]:   # a cat walks on four: the front paw, and the back one of that side just behind its print
		_stamp(at + out * randf_range(0.8, 1.2) * (1.0 - 0.2 * hind) + dir * (0.05 - 0.062 * hind + randf_range(-0.008, 0.008)), dir.rotated(foot * randf_range(0.0, 0.2)), true)


## The prints where the broom's head has just been are gone too, or they would show again in the next bank of dust.
func _rub(at: Vector2, dir: Vector2, deep: float) -> void:
	var dot := FLOOR.size.x / PRINT.x
	var side := Vector2(-dir.y, dir.x)
	var c := (at - FLOOR.position) / dot
	var n := int(HALF_W / dot) + 2
	var any := false
	for y in range(maxi(0, int(c.y) - n), mini(PRINT.y, int(c.y) + n + 1)):
		for x in range(maxi(0, int(c.x) - n), mini(PRINT.x, int(c.x) + n + 1)):
			var o := Vector2(x + 0.5 - c.x, y + 0.5 - c.y) * dot
			if absf(o.dot(dir)) < deep and absf(o.dot(side)) < HALF_W and _prints.get_pixel(x, y).r > 0.0:
				_prints.set_pixel(x, y, Color.BLACK)
				any = true
	if any:
		_ptex.update(_prints.duplicate())


## A boot (sole and heel) or a paw (a pad and four toes) pressed into the dust.
func _stamp(at: Vector2, dir: Vector2, paw: bool) -> void:
	var dot := FLOOR.size.x / PRINT.x
	var side := Vector2(-dir.y, dir.x)
	var r := 0.03 if paw else 0.16
	var c := (at - FLOOR.position) / dot
	var n := int(r / dot) + 1
	var parts := [[Vector2(-0.006, 0), Vector2(0.011, 0.012)], [Vector2(0.012, 0.0055), Vector2(0.0062, 0.0055)], [Vector2(0.012, -0.0055), Vector2(0.0062, 0.0055)],
		[Vector2(0.005, 0.0145), Vector2(0.0062, 0.0055)], [Vector2(0.005, -0.0145), Vector2(0.0062, 0.0055)]] if paw else \
		[[Vector2(0.05, 0), Vector2(0.095, 0.05)], [Vector2(-0.095, 0), Vector2(0.045, 0.04)]]
	for y in range(maxi(0, int(c.y) - n), mini(PRINT.y, int(c.y) + n + 1)):
		for x in range(maxi(0, int(c.x) - n), mini(PRINT.x, int(c.x) + n + 1)):
			var o := Vector2(x + 0.5 - c.x, y + 0.5 - c.y) * dot
			var u := Vector2(o.dot(dir), o.dot(side))
			var deep := 0.0
			for s in parts:
				deep = maxf(deep, 1.0 - smoothstep(0.75, 1.15, ((u - s[0]) / (s[1] as Vector2)).length()))
			if deep > 0.0:
				if not paw:   # the tread
					deep *= 0.72 + 0.28 * float(sin(u.x * 330.0) > -0.3)
				_prints.set_pixel(x, y, Color.WHITE * maxf(deep, _prints.get_pixel(x, y).r))
	_ptex.update(_prints.duplicate())
