class_name ClothFall
extends Node
## A cloth that has just been put down comes to rest: it starts billowed out, falls onto what it covers with the air going out
## from under it, and ripples once or twice. The cloth's own mesh is where it ends; while it falls it wears a copy with two
## blend shapes (the billow and the ripple), so the bodies under it and its materials stay as they are.

const LAST := 1.9          ## s

var _mi: MeshInstance3D
var _mesh: Mesh
var _t := 0.0


## `shapes`: func(v: Vector3) -> [Vector3, Vector3], where a point of the cloth is billowed out, and at the top of a ripple.
static func fall(mi: MeshInstance3D, shapes: Callable) -> ClothFall:
	var old := mi.get_node_or_null("ClothFall") as ClothFall
	if old:
		old._t = 0.0
		return old
	var f := ClothFall.new()
	f.name = "ClothFall"
	f._mi = mi
	f._mesh = mi.mesh
	var am := ArrayMesh.new()
	am.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	am.add_blend_shape("Air")
	am.add_blend_shape("Wave")
	for s in mi.mesh.get_surface_count():
		var A := mi.mesh.surface_get_arrays(s)
		var air: PackedVector3Array = A[Mesh.ARRAY_VERTEX].duplicate()
		var wave := air.duplicate()
		for i in air.size():
			var q: Array = shapes.call(air[i])
			air[i] = q[0]
			wave[i] = q[1]
		var to := []
		for v in [air, wave]:
			var b := []
			b.resize(Mesh.ARRAY_MAX)
			b[Mesh.ARRAY_VERTEX] = v
			b[Mesh.ARRAY_NORMAL] = A[Mesh.ARRAY_NORMAL]
			if A[Mesh.ARRAY_TANGENT] != null and not A[Mesh.ARRAY_TANGENT].is_empty():
				b[Mesh.ARRAY_TANGENT] = A[Mesh.ARRAY_TANGENT]
			b.resize(3)
			to.append(b)
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A, to)
		am.surface_set_material(s, mi.mesh.surface_get_material(s))
	mi.mesh = am
	mi.add_child(f)
	f._process(0.0)
	return f


## How far it is still up, and how high it ripples, `t` s after it was let go.
static func at(t: float) -> Vector2:
	var left := clampf((LAST - t) / 0.5, 0.0, 1.0)
	return Vector2(exp(-4.5 * t * t), 0.5 * (1.0 - cos(t * 12.0)) * exp(-1.9 * t) * left)


func _process(dt: float) -> void:
	_t += dt
	if _t >= LAST:
		_mi.mesh = _mesh
		queue_free()
		return
	var k := at(_t)
	_mi.set_blend_shape_value(0, k.x)
	_mi.set_blend_shape_value(1, k.y)
