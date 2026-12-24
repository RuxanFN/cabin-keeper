class_name Shallows
extends RefCounted
## Water you can wade in (the rivers and the falls' pools): how deep a foot stands in it. The water has no colliders, so its own
## meshes are asked, and only when a boot comes down.

static var _in: Array = []   ## [MeshInstance3D, its faces, its box], in its own space


static func add(mi: MeshInstance3D) -> void:
	_in = _in.filter(func(w): return is_instance_valid(w[0]))
	_in.append([mi, mi.mesh.get_faces(), mi.mesh.get_aabb()])


## Metres of water over world point `at`; 0 where it is dry (on the ice, a bridge, the bank).
static func depth(at: Vector3) -> float:
	var best := 0.0
	for w in _in:
		if not is_instance_valid(w[0]) or not (w[0] as Node3D).is_inside_tree():
			continue
		var p: Vector3 = (w[0] as Node3D).to_local(at)
		var box: AABB = w[2]
		if p.x < box.position.x or p.z < box.position.z or p.x > box.end.x or p.z > box.end.z or p.y > box.end.y or p.y < box.position.y - 1.5:
			continue
		var f: PackedVector3Array = w[1]
		for i in range(0, f.size(), 3):
			var hit = Geometry3D.ray_intersects_triangle(p, Vector3.UP, f[i], f[i + 1], f[i + 2])
			if hit != null:
				best = maxf(best, hit.y - p.y)
	return best if best < 1.5 else 0.0   # far over your head: a stream on the ridge above, not this one
