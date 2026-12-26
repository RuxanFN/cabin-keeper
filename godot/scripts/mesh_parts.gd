class_name MeshParts
extends RefCounted
## Takes a model's mesh apart where its pieces touch nowhere, so one of them (a jar in the spice rack, the towel on the counter's
## rail) can move on its own without the model being made again.


## For each of `wants` (func(box: AABB) -> bool, the box in the mesh's own space) a new MeshInstance3D beside `mi` with the pieces
## it wants, null where none is; `mi` keeps the rest. A scrap inside a wanted piece's box (a label) goes with it.
static func apart(mi: MeshInstance3D, wants: Array) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var meshes: Array[ArrayMesh] = []
	for i in wants.size() + 1:
		meshes.append(ArrayMesh.new())
	for s in mi.mesh.get_surface_count():
		var A := mi.mesh.surface_get_arrays(s)
		var P: PackedVector3Array = A[Mesh.ARRAY_VERTEX]
		var I: PackedInt32Array = A[Mesh.ARRAY_INDEX]
		var of := _pieces(P, I)
		var boxes := {}
		for i in P.size():
			boxes[of[i]] = (boxes[of[i]] as AABB).expand(P[i]) if boxes.has(of[i]) else AABB(P[i], Vector3.ZERO)
		var goes := {}
		var taken := []   # [box, which want]
		for r in boxes:
			for w in wants.size():
				if wants[w].call(boxes[r]):
					goes[r] = w
					taken.append([(boxes[r] as AABB).grow(0.004), w])
					break
		for r in boxes:
			for t in taken:
				if not goes.has(r) and t[0].encloses(boxes[r]):
					goes[r] = t[1]
		var idx := []
		for i in meshes.size():
			idx.append(PackedInt32Array())
		for t in range(0, I.size(), 3):
			var w: int = goes.get(of[I[t]], wants.size())
			for k in 3:
				idx[w].append(I[t + k])
		for w in meshes.size():
			if not idx[w].is_empty():
				meshes[w].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _only(A, idx[w]))
				meshes[w].surface_set_material(meshes[w].get_surface_count() - 1, mi.get_active_material(s))
	for w in wants.size():
		var n: MeshInstance3D = null
		if meshes[w].get_surface_count() > 0:
			n = MeshInstance3D.new()
			n.name = "%s_%d" % [mi.name, w]
			n.mesh = meshes[w]
			n.layers = mi.layers
			mi.add_sibling(n)
			n.transform = mi.transform
		out.append(n)
	mi.mesh = meshes[-1]
	return out


## Every corner's piece, by its lowest corner. Corners at one place are one corner, whatever their UVs.
static func _pieces(P: PackedVector3Array, I: PackedInt32Array) -> PackedInt32Array:
	var first := {}
	var up := PackedInt32Array()
	for i in P.size():
		up.append(first.get_or_add(P[i].snappedf(0.00001), i))
	var top := func(i: int) -> int:
		while up[i] != i:
			up[i] = up[up[i]]
			i = up[i]
		return i
	for t in range(0, I.size(), 3):
		var a: int = top.call(I[t])
		for k in [1, 2]:
			var b: int = top.call(I[t + k])
			up[maxi(a, b)] = mini(a, b)
			a = mini(a, b)
	var out := PackedInt32Array()
	for i in P.size():
		out.append(top.call(i))
	return out


## The surface with only the corners these triangles use, so its box is its own.
static func _only(A: Array, idx: PackedInt32Array) -> Array:
	var to := {}
	var keep := PackedInt32Array()
	var ni := PackedInt32Array()
	for i in idx:
		if not to.has(i):
			to[i] = keep.size()
			keep.append(i)
		ni.append(to[i])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var n: int = A[Mesh.ARRAY_VERTEX].size()
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		if A[k] == null or A[k].is_empty():
			continue
		var each: int = A[k].size() / n
		var B = A[k].duplicate()
		B.resize(keep.size() * each)
		for i in keep.size():
			for e in each:
				B[i * each + e] = A[k][keep[i] * each + e]
		out[k] = B
	out[Mesh.ARRAY_INDEX] = ni
	return out
