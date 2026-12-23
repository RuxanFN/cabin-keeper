class_name Lake
extends Node
## The valley's lake as the game knows it: how high its water stands, where it is open, and the rings and wakes on it.
## shaders/lake_water.gdshader draws the same swell from the same clock, so what floats (fishing_village.gd's moored boats, lake_boat.gd)
## sits in the water. mountain_road.gd adds it with the water's material.

const Y := -18.93            ## the water's level, zone space (build_road.py FLOOR + .07)
const SHELF := 1.9           ## m inside the shore the shelf ice reaches
const RINGS := 8
const WAKE := 32
const WAKE_LIFE := 9.0

const GRID := 1.25           ## m, the water mesh's grid (build_road.py WG), out from the lake's middle
const HALF := 72             ## its cells each way

static var inst: Lake

var mat: ShaderMaterial
var now := 0.0
var _far := PackedFloat32Array()   ## metres from the shore at each grid point, 0 off the water
var amp := 0.02
var _rings := PackedVector4Array()
var _wake := PackedVector4Array()
var _ri := 0


func _init(m: ShaderMaterial, mesh: Mesh) -> void:
	name = "Lake"
	mat = m
	_far.resize((HALF * 2 + 1) * (HALF * 2 + 1))
	var a := mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in vs.size():
		var x := roundi((vs[i].x - LakeSink.road_valley().x) / GRID) + HALF
		var z := roundi((vs[i].z - LakeSink.road_valley().z) / GRID) + HALF
		_far[z * (HALF * 2 + 1) + x] = uv[i].x * 100.0
	_rings.resize(RINGS)
	_wake.resize(WAKE)


func _enter_tree() -> void:
	inst = self


func _exit_tree() -> void:
	if inst == self:
		inst = null


func _physics_process(dt: float) -> void:   # the boats step on the same tick
	now += dt
	amp = lerpf(amp, lerpf(0.012, 0.045, smoothstep(0.3, 4.0, Snowfall.wind.length())), 1.0 - exp(-dt * 0.2))


func _process(_dt: float) -> void:   # drawn where the interpolated boats are, between ticks
	mat.set_shader_parameter("now", now - (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second)
	mat.set_shader_parameter("swell_amp", amp)


## The water's height at a zone-space point (the shader's `swell`).
func height(x: float, z: float) -> float:
	var s := 0.5 * sin(x * 0.42 + z * 0.26 - now * 0.9) + 0.32 * sin(-x * 0.31 + z * 0.66 - now * 1.15) + 0.18 * sin(x * 1.07 - z * 0.48 - now * 1.6)
	return Y + amp * s * smoothstep(1.5, 5.0, shore(Vector3(x, 0, z)))


## Metres from the shore, as the water's mesh carries it (UV.x, what the shader goes by); on land the radial distance, negative.
func shore(p: Vector3) -> float:
	var c := LakeSink.road_valley()
	var gx := (p.x - c.x) / GRID + HALF
	var gz := (p.z - c.z) / GRID + HALF
	var i := floori(gx)
	var k := floori(gz)
	if i >= 0 and k >= 0 and i < HALF * 2 and k < HALF * 2:
		var n := HALF * 2 + 1
		var d := lerpf(lerpf(_far[k * n + i], _far[k * n + i + 1], gx - i), lerpf(_far[k * n + n + i], _far[k * n + n + i + 1], gx - i), gz - k)
		if d > 0.0:
			return d
	return minf(LakeSink.lake_r(atan2(p.x - c.x, p.z - c.z)) - Vector2(p.x - c.x, p.z - c.z).length(), 0.0)


## Metres of open water between a point and the shelf ice. Negative: ice or land.
func open(p: Vector3) -> float:
	return shore(p) - SHELF


## Which way open water lies from a point (flat).
func out_from(p: Vector3) -> Vector3:
	var e := 0.4
	var g := Vector3(open(p + Vector3(e, 0, 0)) - open(p - Vector3(e, 0, 0)), 0, open(p + Vector3(0, 0, e)) - open(p - Vector3(0, 0, e)))
	return g.normalized() if g.length() > 0.001 else (LakeSink.road_valley() - p).normalized()


func ring(x: float, z: float, strength := 1.0) -> void:
	_rings[_ri % RINGS] = Vector4(x, z, now, strength)
	_ri += 1
	mat.set_shader_parameter("rings", _rings)


## One more point of a boat's wake, at its stern. `strength` 0 breaks the trail.
func wake(x: float, z: float, strength: float, ago := 0.0) -> void:
	_wake.remove_at(0)
	_wake.append(Vector4(x, z, now - ago, strength))
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for w in _wake:
		if w.w > 0.0 and now - w.z < WAKE_LIFE:
			lo = lo.min(Vector2(w.x, w.y))
			hi = hi.max(Vector2(w.x, w.y))
	mat.set_shader_parameter("wake", _wake)
	mat.set_shader_parameter("wake_box", Vector4(lo.x - 6.0, lo.y - 6.0, hi.x + 6.0, hi.y + 6.0) if lo.x < hi.x + 0.01 and lo.x != INF else Vector4.ZERO)
