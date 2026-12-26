class_name Wires
extends RefCounted
## Sets the telephone wires along the road swinging (shaders/wire_sway.gdshader): works out for every corner of the model's one
## wire mesh how far along its span it is, and gives each span its own beat. build_road.py lays them span by span.

const SPAN := 8 * 24       ## corners in a span: eight lengths of wire, a box each


static func swing(mi: MeshInstance3D) -> int:
	var A := mi.mesh.surface_get_arrays(0)
	var P: PackedVector3Array = A[Mesh.ARRAY_VERTEX]
	if P.size() % SPAN != 0:
		push_error("Wires: %d corners are not whole spans" % P.size())
		return 0
	var uv := PackedVector2Array()
	uv.resize(P.size())
	var spans := P.size() / SPAN
	for s in spans:
		var a := P[s * SPAN]
		var b := a
		for i in SPAN:   # its two ends: the corners farthest from each other
			if P[s * SPAN + i].distance_squared_to(a) > b.distance_squared_to(a):
				b = P[s * SPAN + i]
		for i in SPAN:
			if P[s * SPAN + i].distance_squared_to(b) > a.distance_squared_to(b):
				a = P[s * SPAN + i]
		var along := Vector2(b.x - a.x, b.z - a.z)
		if along.length() > 70.0:
			push_error("Wires: span %d is %.0f m long" % [s, along.length()])
			return 0
		for i in SPAN:
			var p := P[s * SPAN + i]
			var t := clampf(Vector2(p.x - a.x, p.z - a.z).dot(along) / along.length_squared(), 0.0, 1.0)
			uv[s * SPAN + i] = Vector2(4.0 * t * (1.0 - t), fposmod((s / 2) * 0.618 + (s % 2) * 0.05, 1.0))   # the two on one pair of poles nearly together
	A[Mesh.ARRAY_TEX_UV2] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/wire_sway.gdshader")
	var own := mi.get_active_material(0) as BaseMaterial3D
	if own:
		mat.set_shader_parameter("albedo", own.albedo_color)
	m.surface_set_material(0, mat)
	mi.mesh = m
	mi.extra_cull_margin = 1.0
	return spans
