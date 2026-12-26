class_name Icicles
extends Node3D
## The icicles baked into the cabin's eaves and the road's rock walls, one by one: a snowball snaps one off, it drops, and
## shatters where it lands. They grow back by the next night. A broken one is folded up into its own root in the mesh's vertex
## buffer, so the models stay as they are and nothing is drawn twice.

const REACH := 0.11        ## m from its line that counts as a hit
const G := 9.8
const SHARDS := 7
const LIE := 4.0           ## s the bits lie before they are gone

var all: Array = []        ## {rid, s, idx, root, len, mi, off}, world space
var falling: Array = []    ## {node, v, w, floor}
var bits: Array = []       ## {node, v, w, floor, t, size}
var _find: Callable
var _old := {}             ## [mesh, surface] -> its whole vertex buffer
var _night := 0
var _rng := RandomNumberGenerator.new()


## `find`: () -> [[MeshInstance3D, surface]], the meshes with icicles in them as things stand.
func _init(find: Callable) -> void:
	_find = find
	name = "Icicles"
	add_to_group("icicles")


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_night = int(GameState.g.get("night", 1))
	again.call_deferred()


## Whole again, and looked for afresh (Winter has grown them).
func again() -> void:
	for k in _old:
		if is_instance_valid(k[0]):
			k[0].surface_update_vertex_region(k[1], 0, _old[k])
	_old.clear()
	all.clear()
	for m in _find.call():
		_take(m[0], m[1])


func _take(mi: MeshInstance3D, s: int) -> void:
	var A := mi.mesh.surface_get_arrays(s)
	var P: PackedVector3Array = A[Mesh.ARRAY_VERTEX]
	var of := MeshParts._pieces(P, A[Mesh.ARRAY_INDEX])
	var each := {}
	for i in P.size():
		each.get_or_add(of[i], PackedInt32Array()).append(i)
	for r in each:
		var top := -INF
		var low := INF
		var at := Vector3.ZERO
		var tip := Vector3.ZERO
		for i in each[r]:
			var p := mi.global_transform * P[i]
			at += p
			if p.y > top:
				top = p.y
			if p.y < low:
				low = p.y
				tip = p
		at /= each[r].size()
		if top - low < 0.08 or Vector2(tip.x - at.x, tip.z - at.z).length() > 0.12:   # a crust along the edge, not an icicle
			continue
		all.append({"mi": mi, "s": s, "idx": each[r], "root": Vector3(tip.x, top, tip.z), "len": top - low, "off": false})


## Anything hanging in the way of the flight a..b comes off. True if something did.
static func struck(tree: SceneTree, a: Vector3, b: Vector3, v: Vector3) -> bool:
	var any := false
	for n: Icicles in tree.get_nodes_in_group("icicles"):
		var fell := []
		for q in n.all:
			if q.off or absf(q.root.x - b.x) > 2.0 or absf(q.root.z - b.z) > 2.0:
				continue
			var pts := Geometry3D.get_closest_points_between_segments(a, b, q.root, q.root + Vector3.DOWN * q.len)
			if pts[0].distance_to(pts[1]) < REACH:
				fell.append(q)
		for q in fell:
			n.snap(q, v)
			any = true
	return any


func snap(q: Dictionary, v: Vector3) -> void:
	var seen := falling.any(func(f): return f.root.distance_to(q.root) < 0.05)   # the one grown over it is already on its way
	q.off = true
	if not is_instance_valid(q.mi):
		return
	var mi: MeshInstance3D = q.mi
	if not seen:
		_let_go(q, v)
	var mesh := mi.mesh as ArrayMesh
	var data: PackedByteArray = RenderingServer.mesh_get_surface(mesh.get_rid(), q.s).get("vertex_data", PackedByteArray())
	if data.is_empty():   # headless
		return
	if not _old.has([mesh, q.s]):
		_old[[mesh, q.s]] = data
	var each := 8 if mesh.surface_get_format(q.s) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES else 12
	var idx: PackedInt32Array = q.idx
	var one := data.slice(idx[0] * each, (idx[0] + 1) * each)
	for i in idx:
		mesh.surface_update_vertex_region(q.s, i * each, one)
	for d in get_tree().get_nodes_in_group("icicle_drips"):
		d.lose(q.root - Vector3(0, q.len, 0))


## A piece of its own, hung from its root, drops.
func _let_go(q: Dictionary, v: Vector3) -> void:
	var mi: MeshInstance3D = q.mi
	var A := mi.mesh.surface_get_arrays(q.s)
	var mine := {}
	for i in q.idx:
		mine[i] = true
	var tri := PackedInt32Array()
	var I: PackedInt32Array = A[Mesh.ARRAY_INDEX]
	for t in range(0, I.size(), 3):
		if mine.has(I[t]):
			tri.append_array([I[t], I[t + 1], I[t + 2]])
	var B := MeshParts._only(A, tri)
	var P: PackedVector3Array = B[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = B[Mesh.ARRAY_NORMAL]
	var mid: Vector3 = q.root - Vector3(0, q.len * 0.5, 0)
	var turn := mi.global_basis.orthonormalized()
	for i in P.size():
		P[i] = mi.global_transform * P[i] - mid
		N[i] = turn * N[i]
	B[Mesh.ARRAY_VERTEX] = P
	B[Mesh.ARRAY_NORMAL] = N
	B[Mesh.ARRAY_TANGENT] = null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, B)
	m.surface_set_material(0, mi.get_active_material(q.s))
	var n := MeshInstance3D.new()
	n.mesh = m
	add_child(n)
	n.global_position = mid
	var way := Vector3(v.x, 0, v.z)
	falling.append({"node": n, "root": q.root, "len": q.len, "v": way * 0.09 + Vector3(0, 0.2, 0), "w": Vector3(way.z, 0, -way.x).normalized() * _rng.randf_range(0.8, 2.2), "floor": _floor(mid)})
	Sfx.play("arc_ice", mid, 0.6, _rng.randf_range(1.25, 1.45))


func _floor(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.DOWN * 0.25, at + Vector3.DOWN * 9.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if not hit.is_empty() else at.y - 2.4


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	if int(GameState.g.get("night", 1)) != _night:
		_night = int(GameState.g.get("night", 1))
		again.call_deferred()
	for i in range(falling.size() - 1, -1, -1):
		var f: Dictionary = falling[i]
		f.v.y -= G * dt
		var n: MeshInstance3D = f.node
		n.global_position += f.v * dt
		n.basis = Basis(f.w.normalized(), f.w.length() * dt) * n.basis
		if n.global_position.y - f.len * 0.35 * absf(n.basis.y.y) < f.floor:
			_shatter(f)
			falling.remove_at(i)
	for i in range(bits.size() - 1, -1, -1):
		var b: Dictionary = bits[i]
		var n: MeshInstance3D = b.node
		b.t += dt
		if b.v != Vector3.ZERO:
			b.v.y -= G * dt
			n.global_position += b.v * dt
			n.basis = Basis(b.w.normalized(), b.w.length() * dt) * n.basis
			if n.global_position.y < b.floor + 0.012 and b.v.y < 0.0:
				n.global_position.y = b.floor + 0.012
				b.v = Vector3(b.v.x * 0.5, -b.v.y * 0.28, b.v.z * 0.5) if b.v.y < -0.7 else Vector3.ZERO
				b.w *= 0.5
		elif b.t > LIE:   # it goes under in the snow
			var k: float = 1.0 - (b.t - LIE) / 0.8
			if k <= 0.0:
				n.queue_free()
				bits.remove_at(i)
			else:
				n.scale = b.size * k


## The same ice in pieces: a few lengths of it, whittled down, thrown out over the ground.
func _shatter(f: Dictionary) -> void:
	var n: MeshInstance3D = f.node
	var at := Vector3(n.global_position.x, f.floor + 0.03, n.global_position.z)
	for i in SHARDS:
		var b := MeshInstance3D.new()
		b.mesh = n.mesh
		add_child(b)
		var a := _rng.randf() * TAU
		var size := Vector3(_rng.randf_range(0.35, 0.75), _rng.randf_range(0.12, 0.34), _rng.randf_range(0.35, 0.75))
		b.global_position = at + n.basis.y * _rng.randf_range(-0.3, 0.3) * f.len
		b.global_position.y = maxf(b.global_position.y, at.y)
		b.basis = Basis(Vector3(cos(a), 0, sin(a)), _rng.randf_range(1.2, 1.9)).scaled_local(size)
		bits.append({"node": b, "v": Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.4, 1.5) + Vector3(f.v.x * 0.4, _rng.randf_range(0.8, 2.0), f.v.z * 0.4),
			"w": Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn() + 0.01) * 5.0, "floor": f.floor, "t": 0.0, "size": size})
	n.queue_free()
	Sfx.play("arc_shatter", at, 0.55, _rng.randf_range(1.2, 1.4))
