class_name TerrainProbe
## Ground height under any x, z on the road zone, read from the model's own triangles (a TriangleMesh per ground mesh), so the
## scatter can run on the zone's worker thread, off the tree, where physics rays do not work.

var _tms: Array = []   ## [TriangleMesh, the mesh's transform in zone space, and its inverse]


func add(mesh: Mesh, xf: Transform3D) -> void:
	var tm := mesh.generate_triangle_mesh()
	if tm != null:
		_tms.append([tm, xf, xf.affine_inverse()])


## The highest ground at x, z (road, bank or terrain); NAN where there is none.
func height(x: float, z: float) -> float:
	var best := NAN
	for e in _tms:
		var inv: Transform3D = e[2]
		var from: Vector3 = inv * Vector3(x, 300.0, z)
		var hit: Dictionary = (e[0] as TriangleMesh).intersect_ray(from, inv.basis * Vector3.DOWN)
		if not hit.is_empty():
			var y: float = (e[1] as Transform3D * (hit.position as Vector3)).y
			if is_nan(best) or y > best:
				best = y
	return best


## Slope as rise over run (0 flat, 1 is 45 degrees): the gradient's size by central differences `d` either side.
func slope(x: float, z: float, d := 2.0) -> float:
	var hx := height(x + d, z) - height(x - d, z)
	var hz := height(x, z + d) - height(x, z - d)
	if is_nan(hx) or is_nan(hz):
		return 0.0   # off the model: callers that care check height() for NAN
	return Vector2(hx, hz).length() / (2.0 * d)
