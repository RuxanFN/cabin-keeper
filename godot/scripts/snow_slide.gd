class_name SnowSlide
extends Node3D
## The snow on the car's roof comes forward when you brake hard: the slab breaks loose at the back first, goes over the edge
## in lumps, slides down the windscreen onto the hood, and some of it goes on over the nose. What it leaves on the glass is the wipers'
## to clear. Once a night, or until the roof is snowed over again; brushing it off first (CarBrush) saves you from it.
## A child of the car, working in the car's own space (+Z is back).

const HARD := 2.8          ## m/s2 of braking (the full brake is about 3.6), held for HOLD
const HOLD := 0.3
const FAST := 7.0          ## m/s you must have been doing
const LAST := 0.7          ## s the slab takes to go
const LUMPS := 34
const WIDE := 0.62
const LINE := [Vector2(1.7, 1.55), Vector2(0.02, 1.53), Vector2(-0.41, 1.07), Vector2(-0.6, 1.04), Vector2(-1.1, 1.02), Vector2(-1.72, 0.96)]   ## z, y: over the roof, down the glass, along the hood

var going := -1.0          ## s into the slide, -1 still
var lumps: Array = []      ## {n, x, z, y, v, vy, w, s, t (s lying), off}
var _made := 0
var _cells := PackedInt32Array()   ## the brush map's cells on the roof
var _back := PackedFloat32Array()  ## each one's place along the car, the slab's ragged edge in it
var _stay := PackedFloat32Array()  ## and what is left lying on it
var _held := 0.0
var _v := Vector3.ZERO
var _dec := 0.0
var _dusted := false
var _hood := 0.0
var _car: Node3D
var _shapes: Array[Mesh] = []
var _powder: GPUParticles3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_car = get_parent()
	for y in range(_row(0.0), _row(1.7)):
		for x in CarBrush.RES.x:
			if absf(CarBrush.BOX.x + (x + 0.5) / CarBrush.RES.x * CarBrush.BOX.z) < 0.74:
				var z := CarBrush.BOX.y + (y + 0.5) / CarBrush.RES.y * CarBrush.BOX.w
				_cells.append(y * CarBrush.RES.x + x)
				_back.append(z - (Drifts.g_noise(x * 0.17, z * 6.0) - 0.5) * 0.3)
				_stay.append(0.28 * Drifts.g_noise(x * 0.3 + 5.0, z * 9.0))
	var src := BoughSnow.MODEL.instantiate()
	var snow := SnowLook.make()
	for k in 3:
		var m := (src.find_child("SnowClump%d" % k, true, false) as MeshInstance3D).mesh.duplicate() as Mesh
		m.surface_set_material(0, snow)
		_shapes.append(m)
	src.free()
	_powder = Fx.powder(18, 1.1, 0.3, 0.2)
	add_child(_powder)
	_powder.position = Vector3(0, 1.45, -0.1)
	var pm := _powder.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(WIDE, 0.05, 0.12)


static func height(z: float) -> float:
	for i in LINE.size() - 1:
		if z >= LINE[i + 1].x:
			return lerpf(LINE[i + 1].y, LINE[i].y, clampf(inverse_lerp(LINE[i + 1].x, LINE[i].x, z), 0.0, 1.0))
	return LINE[-1].y


## How much snow the roof still has, 0..1.
func on_roof() -> float:
	var s := 0.0
	for i in _cells:
		s += _car.brush.map[i]
	return s / _cells.size()


static func _row(z: float) -> int:
	return clampi(int((z - CarBrush.BOX.y) / CarBrush.BOX.w * CarBrush.RES.y), 0, CarBrush.RES.y)


func go() -> void:
	going = 0.0
	_made = 0
	_dusted = false
	Sfx.play("snow_thump", _car.to_global(Vector3(0, 1.5, 0.6)), 0.8, 0.62)


func _physics_process(dt: float) -> void:
	var v: Vector3 = _car.linear_velocity
	var was := _v
	_v = v
	if was.distance_to(v) > 6.0:   # put somewhere else
		return
	_dec = lerpf(_dec, (_car.global_basis.inverse() * ((v - was) / dt)).z, 1.0 - exp(-dt * 20.0))   # + braking
	var ahead := -_car.global_basis.z.dot(v)
	_held = _held + dt if _dec > HARD and ahead > 1.0 and (_held > 0.0 or ahead > FAST) else 0.0
	if _held > HOLD and going < 0.0:
		_held = -9.0 if on_roof() < 0.45 else 0.0
		if _held == 0.0:
			go()


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	if going >= 0.0:
		going += dt
		_slab(going / LAST)
		if going > LAST + 0.1:
			going = -1.0
	for i in range(lumps.size() - 1, -1, -1):
		if not _slide(lumps[i], dt):
			lumps[i].n.queue_free()
			lumps.remove_at(i)


## The slab `k` of the way off: bare behind its back edge, which is ragged; a few crumbs stay.
func _slab(k: float) -> void:
	var br: CarBrush = _car.brush
	var edge := lerpf(1.75, -0.1, clampf(k * k * 0.4 + k * 0.6, 0.0, 1.0))
	for j in _cells.size():
		if _back[j] > edge:
			br.map[_cells[j]] = minf(br.map[_cells[j]], _stay[j])
	br._dirty = true
	var due := mini(LUMPS, int(k * LUMPS) + 1)
	while _made < due:
		_lump()
	if k > 0.3 and not _dusted:
		_dusted = true
		_powder.restart()
		_powder.emitting = true
		_car.parts.slump(0.42)
		Sfx.play("snow_thump", _car.to_global(Vector3(0, 1.1, -0.5)), 1.0, 0.75)


func _lump() -> void:
	_made += 1
	var n := MeshInstance3D.new()
	n.mesh = _shapes[_rng.randi() % 3]
	add_child(n)
	var small := _rng.randf()
	var s := 0.45 + small * small * 0.9
	n.basis = Basis(Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn() + 0.01).normalized(), _rng.randf() * TAU).scaled(Vector3.ONE * s)
	var l := {"n": n, "x": _rng.randf_range(-WIDE, WIDE), "z": _rng.randf_range(0.0, 0.25), "v": -_rng.randf_range(1.0, 2.6), "y": 0.0, "vy": 0.0, "s": s, "t": 0.0, "off": false,
		"w": _rng.randf_range(0.5, 1.4), "stop": _rng.randf_range(0.0, 1.0)}
	lumps.append(l)
	_place(l)


func _place(l: Dictionary) -> void:
	l.n.position = Vector3(l.x, (l.y if l.off else height(l.z) + l.y) + 0.03 * l.s, l.z)


## One lump on its way: down the slope, dragging along the hood, over the nose or lying there till it has blown off. False when it is gone.
func _slide(l: Dictionary, dt: float) -> bool:
	if l.off:
		l.vy -= 9.8 * dt
		l.y += l.vy * dt
		l.z += l.v * dt
		l.v *= exp(-dt * 0.6)
		if l.y < 0.02:
			return false
	else:
		var slope := (height(l.z + 0.03) - height(l.z - 0.03)) / 0.06
		l.v -= slope * 7.5 * dt
		if slope < 0.3:   # it drags on the flat; the car's own braking carries it on
			l.v += minf(absf(l.v), (1.1 + 1.6 * l.stop) * dt)
			l.v -= clampf(_dec, 0.0, 6.0) * 0.18 * dt
		l.z += l.v * dt
		if l.z < LINE[-1].x:
			l.off = true
			l.y = height(l.z)
		if absf(l.v) < 0.03:   # it lies there a while
			l.t += dt
			if l.t > 6.0 + 5.0 * l.stop:
				l.s -= dt * 0.4
				if l.s <= 0.05:
					return false
				l.n.basis = (l.n.basis as Basis).orthonormalized().scaled(Vector3.ONE * l.s)
	_place(l)
	var turn: float = l.v * dt * l.w / (0.06 * l.s + 0.03)
	l.n.basis = Basis(Vector3.RIGHT, turn) * l.n.basis
	return true
