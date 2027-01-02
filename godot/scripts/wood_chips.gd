class_name WoodChips
extends Node3D
## What the axe knocks out of a pine (2.0 felling; build_wood_chips.py's wood_chips.glb): modelled chips, splinters, flakes of bark and
## broken twigs. They fly, tumble, come down flat on whatever is under them and stay there, so the snow round a stump shows the work
## done; the oldest are used again once a shape has EACH lying about. Positions are in this node's space.

const MODEL := preload("res://assets/models/wood_chips.glb")
const EACH := 72
const WOOD := ["Chip0", "Chip2", "Chip0", "Splinter0", "Splinter1"]
const BARKED := ["Chip1", "Chip3", "Bark0", "Bark1"]
const SPLINTERS := ["Splinter0", "Splinter1", "Splinter0", "Chip2"]
const TWIGS := ["Twig0", "Twig1", "Twig1"]
const SETTLE := 0.14      ## s from touching down to lying flat
var _mm := {}             ## shape -> its MultiMesh
var _next := {}           ## shape -> the slot its next piece takes
var _air: Array = []      ## pieces on the move: {shape, slot, p, v, q, w, s, floor, t (since touching down, -1 in the air), from, flat}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	var src := MODEL.instantiate()
	for mi in src.find_children("*", "MeshInstance3D", true, false):
		var m := (mi.mesh as Mesh).duplicate() as Mesh
		var mat := m.surface_get_material(0).duplicate() as StandardMaterial3D
		mat.vertex_color_use_as_albedo = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.metallic_specular = 0.2
		m.surface_set_material(0, mat)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m
		mm.instance_count = EACH
		mm.visible_instance_count = 0
		var shown := MultiMeshInstance3D.new()
		shown.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # MultiMesh: see PERF.md, the render thread
		shown.multimesh = mm
		shown.layers = 1 | SplitView.LIT
		shown.custom_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 14, 40))
		add_child(shown)
		_mm[String(mi.name)] = mm
		_next[String(mi.name)] = 0
	src.free()


## A new night: the yard is clean again.
func clear() -> void:
	_air.clear()
	for k in _mm:
		_mm[k].visible_instance_count = 0
		_next[k] = 0


func count() -> int:
	var c := 0
	for k in _mm:
		c += _mm[k].visible_instance_count
	return c


## `n` pieces out of `shapes` fly from round `at` (within `spread`), each with `vel.call()`.
func fling(at: Vector3, n: int, shapes: Array, spread: Vector3, vel: Callable) -> void:
	for i in n:
		var shape: String = shapes[_rng.randi() % shapes.size()]
		var mm: MultiMesh = _mm[shape]
		var slot: int = _next[shape] % EACH
		_next[shape] += 1
		_air = _air.filter(func(a): return a.shape != shape or a.slot != slot)
		mm.visible_instance_count = mini(_next[shape], EACH)
		var flat := Quaternion(Vector3.UP, _rng.randf() * TAU) * Quaternion(Vector3.RIGHT, (PI if _rng.randf() < 0.4 else 0.0) + _rng.randf_range(-0.3, 0.3)) \
			* Quaternion(Vector3.BACK, _rng.randf_range(-0.2, 0.2))
		var a := {"shape": shape, "slot": slot, "s": _rng.randf_range(1.0, 1.55), "v": vel.call(), "floor": INF, "t": -1.0, "flat": flat, "from": flat,
			"p": at + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * spread,
			"q": Quaternion(Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn() + 0.01).normalized(), _rng.randf() * TAU),
			"w": Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn() + 0.01) * (4.0 if shape.begins_with("Twig") else 9.0)}
		_air.append(a)
		_place(a)


func _place(a: Dictionary) -> void:
	(_mm[a.shape] as MultiMesh).set_instance_transform(a.slot, Transform3D(Basis(a.q as Quaternion).scaled(Vector3.ONE * float(a.s)), a.p))


func _process(dt: float) -> void:
	for i in range(_air.size() - 1, -1, -1):
		var a: Dictionary = _air[i]
		if a.t < 0.0:
			a.v.y -= 9.8 * dt
			a.v *= maxf(0.0, 1.0 - (1.6 if (a.shape as String).begins_with("Twig") else 0.5) * dt)   # needles catch the air
			a.p += a.v * dt
			var w: Vector3 = a.w
			a.q = (Quaternion(w.normalized(), w.length() * dt) * (a.q as Quaternion)).normalized()
			if a.v.y < 0.0 and a.floor == INF:
				a.floor = _under(a.p)
			if a.v.y < 0.0 and a.p.y <= a.floor:
				a.p.y = a.floor
				a.t = 0.0
				a.from = a.q
		else:   # it drops onto its flat side, sliding a hand's breadth
			a.t += dt
			var k := minf(1.0, a.t / SETTLE)
			a.q = (a.from as Quaternion).slerp(a.flat, smoothstep(0.0, 1.0, k))
			a.p += Vector3(a.v.x, 0, a.v.z) * dt * (1.0 - k) * 0.4
			if k >= 1.0:
				_place(a)
				_air.remove_at(i)
				continue
		_place(a)


## The height of what lies under `p`.
func _under(p: Vector3) -> float:
	var from := to_global(p)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 6.0)
	var keeper := get_tree().get_first_node_in_group("player") as CollisionObject3D
	if keeper:
		q.exclude = [keeper.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (to_local(hit.position).y if hit else 0.0) + 0.006
