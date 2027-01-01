class_name MeshCut
extends RefCounted
## Cuts a closed clay model in two across x, for real: the skin is split along the plane and each half gets a face of its own there (cut_board.gd).
## A part is {v, n, uv, t, idx, caps}: the skin's arrays, and the cut faces it has so far, each {x, v, n, uv, uv2}. On a face `uv.x` runs from
## 0 in its middle to 1 at the skin, and `uv2` is the way there from the middle in metres (z, y): shaders/cut_flesh.gdshader paints the inside by them.


## The first surface of `mesh`, laid as `lay` puts it.
static func take(mesh: Mesh, lay: Transform3D) -> Dictionary:
	var a := mesh.surface_get_arrays(0)
	var turn := lay.basis.orthonormalized()
	var t: PackedFloat32Array = a[Mesh.ARRAY_TANGENT] if a[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
	for i in range(0, t.size(), 4):
		var q := turn * Vector3(t[i], t[i + 1], t[i + 2])
		t[i] = q.x
		t[i + 1] = q.y
		t[i + 2] = q.z
	return {"v": lay * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array), "n": Transform3D(turn, Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array),
		"uv": a[Mesh.ARRAY_TEX_UV], "t": t, "idx": a[Mesh.ARRAY_INDEX], "caps": []}


## [what lies left of `x`, what lies right of it].
static func split(p: Dictionary, x: float) -> Array:
	var v: PackedVector3Array = p.v
	var n: PackedVector3Array = p.n
	var uv: PackedVector2Array = p.uv
	var t: PackedFloat32Array = p.t
	var idx: PackedInt32Array = p.idx
	var side := PackedByteArray()
	side.resize(v.size())
	for i in v.size():
		side[i] = 1 if v[i].x >= x else 0
	var half := [PackedInt32Array(), PackedInt32Array()]
	var from := PackedVector3Array()   # the edge of the left half's cut face, piece by piece
	var to := PackedVector3Array()
	for k in range(0, idx.size(), 3):
		var a := idx[k]
		var b := idx[k + 1]
		var c := idx[k + 2]
		if side[a] == side[b] and side[b] == side[c]:
			half[side[a]].append_array([a, b, c])
			continue
		if side[a] == side[c]:   # turned so that `a` is alone on its side
			var q := a
			a = b
			b = c
			c = q
		elif side[a] == side[b]:
			var q := a
			a = c
			c = b
			b = q
		for o in [b, c]:
			var l: int = a if side[a] == 0 else o   # from the left every time, so two triangles that share an edge are cut at the very same point
			var r: int = o if side[a] == 0 else a
			var f := (x - v[l].x) / (v[r].x - v[l].x)
			var at := v[l].lerp(v[r], f)
			at.x = x
			v.append(at)
			n.append(n[l].lerp(n[r], f).normalized())
			uv.append(uv[l].lerp(uv[r], f))
			if not t.is_empty():
				for j in 3:
					t.append(lerpf(t[l * 4 + j], t[r * 4 + j], f))
				t.append(t[l * 4 + 3])
		var ab := v.size() - 2
		var ac := ab + 1
		half[side[a]].append_array([a, ab, ac])
		half[1 - side[a]].append_array([ab, b, c, ab, c, ac])
		from.append(v[ac] if side[a] == 0 else v[ab])
		to.append(v[ab] if side[a] == 0 else v[ac])
	var out := []
	for s in 2:
		out.append({"v": v, "n": n, "uv": uv, "t": t, "idx": half[s], "caps": p.caps.filter(func(q): return (q.x >= x) == (s == 1))})
	if not from.is_empty():
		out[0].caps.append(_cap(from, to, x, 1.0))
		out[1].caps.append(_cap(to, from, x, -1.0))
	return out


## The face that closes a cut: a fan from the middle of every outline its edge makes (a turnip's leaf stalks are outlines of their own).
static func _cap(from: PackedVector3Array, to: PackedVector3Array, x: float, way: float) -> Dictionary:
	var at := {}   # point -> the edges that meet there
	for i in from.size():
		for p: Vector3 in [from[i], to[i]]:
			at.get_or_add(Vector3i((p * 1e5).round()), []).append(i)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var used := PackedByteArray()
	used.resize(from.size())
	for first in from.size():
		if used[first]:
			continue
		used[first] = 1
		var loop := [first]   # everything joined to it, however it runs
		var mid := Vector3.ZERO
		var long := 0.0
		for i: int in loop:
			var l := from[i].distance_to(to[i])
			mid += (from[i] + to[i]) * 0.5 * l
			long += l
			for p: Vector3 in [from[i], to[i]]:
				for j: int in at[Vector3i((p * 1e5).round())]:
					if not used[j]:
						used[j] = 1
						loop.append(j)
		if long <= 0.0:
			continue
		mid /= long
		for i: int in loop:
			for k in 3:
				var p: Vector3 = [mid, from[i], to[i]][k]
				v.append(p)
				n.append(Vector3(way, 0, 0))
				uv.append(Vector2(0.0 if k == 0 else 1.0, 0.0))
				uv2.append(Vector2(p.z - mid.z, p.y - mid.y))
	return {"x": x, "v": v, "n": n, "uv": uv, "uv2": uv2}


## The part as a mesh: its skin, then its cut faces.
static func mesh(p: Dictionary, skin: Material, flesh: Material) -> ArrayMesh:
	var m := ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = p.v
	a[Mesh.ARRAY_NORMAL] = p.n
	a[Mesh.ARRAY_TEX_UV] = p.uv
	if not (p.t as PackedFloat32Array).is_empty():
		a[Mesh.ARRAY_TANGENT] = p.t
	a[Mesh.ARRAY_INDEX] = p.idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, skin)
	for c in p.caps:
		if (c.v as PackedVector3Array).is_empty():
			continue
		var b := []
		b.resize(Mesh.ARRAY_MAX)
		b[Mesh.ARRAY_VERTEX] = c.v
		b[Mesh.ARRAY_NORMAL] = c.n
		b[Mesh.ARRAY_TEX_UV] = c.uv
		b[Mesh.ARRAY_TEX_UV2] = c.uv2
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
		m.surface_set_material(m.get_surface_count() - 1, flesh)
	return m


## Every face of `p`, its corners in a row.
static func _faces(p: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in p.idx:
		out.append(p.v[i])
	for c in p.caps:
		out.append_array(c.v)
	return out


## For the checks: all its faces summed as vectors, m2. Nothing when it is shut all round.
static func gape(p: Dictionary) -> float:
	var f := _faces(p)
	var sum := Vector3.ZERO
	for k in range(0, f.size(), 3):
		sum += (f[k + 1] - f[k]).cross(f[k + 2] - f[k]) * 0.5
	return sum.length()


static func volume(p: Dictionary) -> float:
	var f := _faces(p)
	var sum := 0.0
	for k in range(0, f.size(), 3):
		sum += f[k].dot(f[k + 1].cross(f[k + 2])) / 6.0
	return absf(sum)
