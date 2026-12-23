class_name Lake
extends Node
## The valley's lake as the game knows it: how high its water stands, where it is open, and what is touching it. Two waters make one:
## the wind's waves, a sum of long-crested trains that shaders/lake_water.gdshader draws from the same table and clock (`WAVES`), and
## round the keeper the simulated ones (lake_sim.gd): wakes, splashes, and their echoes off the ice and the piles. What floats is a
## LakeHull and feels both. mountain_road.gd adds this with the water's material.

const Y := -18.93            ## the water's level, zone space (build_road.py FLOOR + .07)
const SHELF := 1.9           ## m inside the shore the shelf ice reaches
const GRID := 1.25           ## m, the water mesh's grid (build_road.py WG), out from the lake's middle
const HALF := 72             ## its cells each way
const NEAR := 30.0           ## m from the shore the keeper may be and the water still moves for them
## The wind's waves: length in m, heading in degrees off the wind's usual quarter (+X), share of the height. The first LONG lift the
## whole lake's mesh; the rest only the fine one round the keeper. Each keeps its heading: turning them swept the pattern over the lake.
const WAVES: Array[Vector3] = [Vector3(11.3, 8, 0.27), Vector3(7.9, -27, 0.21), Vector3(5.7, 34, 0.15), Vector3(4.6, -9, 0.11),
	Vector3(3.1, 52, 0.09), Vector3(2.3, -44, 0.07), Vector3(1.7, 19, 0.06), Vector3(1.2, -66, 0.04)]
const LONG := 4
const PACE := 0.62           ## of the speed real waves this long would run at: a sheltered, sleepy lake

static var inst: Lake

var mat: ShaderMaterial
var now := 0.0
var amp := 0.03
var sim: LakeSim
var hulls: Array[LakeHull] = []
var _far := PackedFloat32Array()   ## metres from the shore at each grid point, 0 off the water
var _k := PackedVector4Array()     ## WAVES as the shader wants them: wave number x and z, radians a second, share
var _drops := PackedVector4Array()
var _wash := PackedVector4Array()
var _posts: PackedVector4Array
var _fine: MeshInstance3D
var _on := false


func _init(m: ShaderMaterial, mesh: Mesh, posts: PackedVector4Array) -> void:
	name = "Lake"
	mat = m
	_posts = posts
	var side := HALF * 2 + 1
	_far.resize(side * side)
	var a := mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var c := LakeSink.road_valley()
	for i in vs.size():
		var x := roundi((vs[i].x - c.x) / GRID) + HALF
		var z := roundi((vs[i].z - c.z) / GRID) + HALF
		_far[z * side + x] = uv[i].x * 100.0
	for w in WAVES:
		var n := TAU / w.x
		_k.append(Vector4(cos(deg_to_rad(w.y)) * n, sin(deg_to_rad(w.y)) * n, sqrt(9.8 * n) * PACE, w.z))
	mat.set_shader_parameter("waves", _k)
	mat.set_shader_parameter("grid", _grid())
	mat.set_shader_parameter("shore_tex", ImageTexture.create_from_image(Image.create_from_data(side, side, false, Image.FORMAT_RF, _far.to_byte_array())))


func _grid() -> Vector4:
	var c := LakeSink.road_valley()
	return Vector4(c.x - HALF * GRID, c.z - HALF * GRID, GRID, HALF * 2 + 1)


func _ready() -> void:
	sim = LakeSim.make(_far, HALF * 2 + 1)
	if sim == null:
		return
	# the water round the keeper, fine enough to carry the waves; the shader lays it over the window and cuts the coarse one away there
	var q := PlaneMesh.new()
	q.size = Vector2.ONE
	q.subdivide_width = LakeSim.N / 2 - 1
	q.subdivide_depth = LakeSim.N / 2 - 1
	_fine = MeshInstance3D.new()
	_fine.mesh = q
	_fine.position.y = Y
	_fine.material_override = mat
	_fine.set_instance_shader_parameter("fine", 1.0)
	_fine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fine.custom_aabb = AABB(LakeSink.road_valley() * Vector3(1, 0, 1) - Vector3(120, 1, 120), Vector3(240, 2, 240))
	_fine.visible = false
	add_child(_fine)


func _enter_tree() -> void:
	inst = self


func _exit_tree() -> void:
	if inst == self:
		inst = null
	if sim:
		mat.set_shader_parameter("sim", null)
		sim.free_all()
		sim = null


func _physics_process(dt: float) -> void:   # the boats step on the same tick
	now += dt
	amp = lerpf(amp, lerpf(0.03, 0.085, smoothstep(0.3, 4.0, Snowfall.wind.length())), 1.0 - exp(-dt * 0.2))
	if sim:
		_simulate()
	_drops.clear()
	_wash.clear()


func _simulate() -> void:
	var cam := get_viewport().get_camera_3d()
	var p: Vector3 = (get_parent() as Node3D).to_local(cam.global_position) if cam else Vector3.INF
	_on = p.is_finite() and p.y < Y + 14.0 and shore(p) > -NEAR
	_fine.visible = _on
	if not _on:
		return
	var h := PackedVector4Array()
	var asks := PackedVector4Array()
	for b in hulls:
		h.append_array([b.at, b.was, Vector4(b.half.y, b.half.x, b.deep, b.was_deep)])
		asks.append_array(b.probes)
	sim.step(Vector2(p.x, p.z), now, SHELF, _grid(), h, _wash, _drops, _posts, asks)


func _process(_dt: float) -> void:   # drawn where the interpolated boats are, between ticks
	var k := Engine.get_physics_interpolation_fraction()
	mat.set_shader_parameter("now", now - (1.0 - k) / Engine.physics_ticks_per_second)
	mat.set_shader_parameter("swell_amp", amp)
	mat.set_shader_parameter("tick", k)
	mat.set_shader_parameter("win", Vector3(sim.origin.x, sim.origin.y, LakeSim.SIZE) if _on else Vector3.ZERO)
	if _on:
		mat.set_shader_parameter("sim", sim.tex[sim.at])


## Set something afloat.
func launch(h: LakeHull) -> void:
	h.slot = hulls.size()
	hulls.append(h)


## The height the wind's waves give the water at a zone-space point (the shader's `wind_waves`).
func height(x: float, z: float) -> float:
	var s := 0.0
	for w in _k:
		s += w.w * (exp(sin(x * w.x + z * w.y - now * w.z) - 1.0) - 0.466)
	return Y + amp * 2.0 * s * smoothstep(1.5, 6.0, shore(Vector3(x, 0, z)))


## What the simulated water adds under a hull's point.
func felt(slot: int, i: int) -> float:
	var j := slot * LakeHull.POINTS + i
	return clampf(sim.heights[j], -0.2, 0.2) if sim and _on and slot >= 0 and j < sim.heights.size() else 0.0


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


## Something drops in, or a fish turns: rings spread from it. 1 is a bobber.
func ring(x: float, z: float, strength := 1.0) -> void:
	if _drops.size() < 16:
		_drops.append(Vector4(x, z, 0.13 + 0.07 * strength, 0.022 * strength))


## A propeller's churn, this tick.
func churn(x: float, z: float, radius: float, strength: float) -> void:
	if _wash.size() < 4:
		_wash.append(Vector4(x, z, radius, strength))
