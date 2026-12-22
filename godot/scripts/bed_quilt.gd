class_name BedQuilt
extends RefCounted
## The cot's and the loft bed's puffed pillows. (The keeper's own bed comes whole from Blender: upgrades.py bed().)


## Hide the meshes painted `mat_name` under `root` and put a puffed pillow in their place: at the given
## [position, yaw, size] spots, or (none given) where each hidden pillow was, sized to it.
static func swap_pillows(root: Node3D, mat_name: String, spots: Array) -> void:
	var found := []
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i)
			if mat and mat.resource_name == mat_name:
				mi.visible = false
				found.append(mi)
				break
	if spots.is_empty():
		for mi in found:
			var bb: AABB = Hands._rel(mi, root) * (mi as MeshInstance3D).get_aabb()
			var wide := bb.size.x >= bb.size.z
			spots.append([bb.get_center() - Vector3(0, bb.size.y * 0.1, 0), 0.0 if wide else PI / 2.0, Vector3(0.5, 0.14, 0.3)])
	var pm := StandardMaterial3D.new()
	pm.vertex_color_use_as_albedo = true
	pm.vertex_color_is_srgb = true
	pm.roughness = 1.0
	Hands.wool(pm)
	for s in spots:
		var pl := MeshInstance3D.new()
		pl.name = "PuffedPillow"
		pl.mesh = _pillow(s[2].x, s[2].y, s[2].z)
		pl.material_override = pm
		pl.position = s[0]
		pl.rotation.y = s[1]
		root.add_child(pl)


static func _pillow(w: float, h: float, d: float) -> ArrayMesh:
	# a stuffed pillow: two cloth faces sewn at a seam all round, fullest in the middle and thinning to the seam, the
	# edges drawn in a little between the corners, which pinch out, a darker sewn seam. It was built inside out: the top
	# was culled and you saw the inside of the bottom half, an optical illusion with the mattress showing through.
	# (1.0's pillowGeo with its dished middle read as a tray with a rim.)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var n := 22
	for side: float in [1.0, -1.0]:
		var pts: Array = []
		var cols: Array = []
		for j in n + 1:
			for i in n + 1:
				var u := -1.0 + 2.0 * i / n
				var v := -1.0 + 2.0 * j / n
				var x := u * w / 2.0 * (1.0 - 0.07 * (1.0 - v * v))   # the edges drawn in between the corners
				var z := v * d / 2.0 * (1.0 - 0.09 * (1.0 - u * u))
				var full := pow(maxf(0.0, 1.0 - u * u), 0.7) * pow(maxf(0.0, 1.0 - v * v), 0.7)   # domed all the way to the seam
				var y: float = side * h / 2.0 * full
				pts.append(Vector3(x, y, z))
				cols.append(Color("#F7F1E6").lerp(Color("#C9B89C"), clampf((maxf(absf(u), absf(v)) - 0.86) / 0.14, 0.0, 1.0)))   # the sewn seam
		for j in n:
			for i in n:
				var ia := j * (n + 1) + i
				var idx := [ia, ia + 1, ia + n + 1, ia + 1, ia + n + 2, ia + n + 1] if side > 0.0 else [ia, ia + n + 1, ia + 1, ia + 1, ia + n + 1, ia + n + 2]   # outward (it was inside out: the top culled, the bottom's inside showing)
				for q in idx:
					st.set_color(cols[q])
					st.add_vertex(pts[q])
	st.generate_normals()
	return st.commit()
