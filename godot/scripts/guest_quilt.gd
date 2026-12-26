class_name GuestQuilt
extends RefCounted
## The quilt from the supply chest round a seated guest (1.0 wrapBlanket + lapQuilt), draped for real: for every point of the
## cloth a ray comes in from outside toward the spine and stops on whatever the guest is wearing (coat, parka or sweater, the
## scarf, the arms as they sit now); the cloth lies a finger's width off that, hangs straight down below the widest point, with
## soft folds that deepen toward the hem, bound in black round the edge. A matching corner lies over the knees. The plaid is
## SleeperQuilt's red and black buffalo check, laid by real distance over the cloth so the squares stay square.

const ROWS := 11
const COLS := 26
const A0 := 0.78
const A1 := TAU - 0.78
const PLAID_P := 0.16
const SKIP := ["Hat_", "Hair_", "Face", "Eye", "Iris", "Glint", "Brow", "Cheek", "Smile", "Nose", "Ear", "Beard", "Mustache", "Glasses", "Goggles", "Antlers"]


static func _skip(n: String) -> bool:
	for s in SKIP:
		if n.begins_with(s):
			return true
	return false


## Every triangle of the visible body meshes under `roots`, in `frame`'s space: [[a, b, c, min_y, max_y], ...].
static func _tris(g, roots: Array, frame: Node3D) -> Array:
	var out := []
	var inv := frame.global_transform.affine_inverse()
	for root in roots:
		for m in root.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh == null or not g.shown(mi) or _skip(mi.name):
				continue
			var xf := inv * mi.global_transform
			var f := mi.mesh.get_faces()
			for i in range(0, f.size(), 3):
				var a := xf * f[i]
				var b := xf * f[i + 1]
				var c := xf * f[i + 2]
				out.append([a, b, c, minf(a.y, minf(b.y, c.y)), maxf(a.y, maxf(b.y, c.y))])
	return out


static func _top_of_scarf(g) -> float:
	return (g.torso.to_local(g.head.global_position)).y - 0.17


## Put the quilt round `g`'s shoulders (and over the knees when they sit). Returns the shawl mesh.
static func wrap(g) -> MeshInstance3D:
	if g.get("person") == null or g.get("torso") == null or g.has_meta("shawl_mesh"):
		return null
	var seed_i: int = (int(g.seat) * 5 + int(g.get_index()) * 3 + 1) if "seat" in g else 1
	var torso: Node3D = g.torso
	# shortcut: a Tripo body is one skinned mesh and get_faces gives its rest pose (standing, arms down), which is close
	# enough for the shoulders; read the skinned pose if the shawl ever floats off a leaning Tripo guest
	var tris := _tris(g, [g.person], torso)
	var s_top := _top_of_scarf(g)
	var y0 := s_top + 0.01
	var y1 := s_top - 0.5
	var R := []   # R[row][col]: the cloth's distance from the spine
	for ri in ROWS + 1:
		var y := y0 + (y1 - y0) * ri / ROWS
		var row_t := tris.filter(func(t): return t[3] <= y + 0.001 and t[4] >= y - 0.001)
		R.append([])
		for ci in COLS + 1:
			var a := A0 + (A1 - A0) * ci / COLS
			var o := Vector3(sin(a) * 0.9, y, cos(a) * 0.9)
			var d := (Vector3(0, y, 0) - o).normalized()
			var best := INF
			for t in row_t:
				var h = Geometry3D.ray_intersects_triangle(o, d, t[0], t[1], t[2])
				if h != null:
					best = minf(best, o.distance_to(h))
			var hit_r: float = (0.9 - best) if best < INF else 0.0
			var r := maxf(hit_r + 0.022, 0.1 if ri == 0 else 0.0)
			if ri > 0:
				r = maxf(r, R[ri - 1][ci] * (0.9 if ri < 3 else 0.995))   # past the shoulder it falls straight, it doesn't tuck in
			R[ri].append(r)
	for ri in range(1, ROWS + 1):
		var row: Array = R[ri].duplicate()
		for ci in COLS + 1:
			R[ri][ci] = maxf(row[ci], (row[maxi(ci - 1, 0)] + row[mini(ci + 1, COLS)]) / 2.0)
	var P := []
	for ri in ROWS + 1:
		P.append([])
		for ci in COLS + 1:
			var a := A0 + (A1 - A0) * ci / COLS
			var t := float(ri) / ROWS
			var fold := 0.016 * t * t * sin(ci * 1.55 + seed_i) + 0.006 * t * sin(ci * 3.7 + seed_i * 2.0)
			var r: float = R[ri][ci] + fold
			var y := y0 + (y1 - y0) * t + (0.012 * sin(ci * 2.3 + seed_i) if ri == ROWS else 0.0) + (-0.02 * t if ci == 0 or ci == COLS else 0.0)
			P[ri].append(Vector3(sin(a) * r, y, cos(a) * r))
	# the plaid by real distance: across each row out from the middle of the back, down each column from the neck
	var U := []
	var V := []
	var mid := COLS >> 1
	for ri in ROWS + 1:
		U.append([])
		V.append([])
		U[ri].resize(COLS + 1)
		V[ri].resize(COLS + 1)
		U[ri][mid] = 0.0
		for ci in range(mid + 1, COLS + 1):
			U[ri][ci] = U[ri][ci - 1] + P[ri][ci].distance_to(P[ri][ci - 1])
		for ci in range(mid - 1, -1, -1):
			U[ri][ci] = U[ri][ci + 1] - P[ri][ci].distance_to(P[ri][ci + 1])
		for ci in COLS + 1:
			V[ri][ci] = (V[ri - 1][ci] + P[ri][ci].distance_to(P[ri - 1][ci])) if ri > 0 else 0.0
	var plaid := SurfaceTool.new()
	var bound := SurfaceTool.new()
	plaid.begin(Mesh.PRIMITIVE_TRIANGLES)
	bound.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in ROWS:
		for ci in COLS:
			var edge := ri == 0 or ri == ROWS - 1 or ci == 0 or ci == COLS - 1   # bound in black all round
			var st := bound if edge else plaid
			for k in [[ri, ci], [ri, ci + 1], [ri + 1, ci + 1], [ri, ci], [ri + 1, ci + 1], [ri + 1, ci]]:
				st.set_uv(Vector2(U[k[0]][k[1]] / PLAID_P, V[k[0]][k[1]] / PLAID_P))
				st.add_vertex(P[k[0]][k[1]])
	plaid.generate_normals()
	bound.generate_normals()
	var mesh := ArrayMesh.new()
	plaid.commit(mesh)
	bound.commit(mesh)
	mesh.surface_set_material(0, SleeperQuilt._material())
	var black := StandardMaterial3D.new()
	black.albedo_color = Color("1C1616")
	black.roughness = 0.95
	black.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(1, black)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.name = "GuestQuilt"
	torso.add_child(mi)
	g.set_meta("shawl_mesh", mi)
	if g.state == "sitting" or g.state == "fed":
		_lap(g)
	return mi


## ClothFall: a point of the quilt while it is swung round their shoulders, and at the top of a ripple. `box`: the quilt's own.
static func billow(v: Vector3, box: AABB) -> Array:
	var t := clampf((box.end.y - v.y) / maxf(box.size.y, 0.01), 0.0, 1.0)   # 0 at the neck, 1 at the hem
	var out := Vector3(v.x, 0, v.z).normalized()
	return [v + out * (0.03 + 0.17 * t) + Vector3.UP * (0.04 + 0.2 * t), v + out * t * (0.022 + 0.02 * sin(atan2(v.x, v.z) * 6.0))]


## knees: a folded corner of the same quilt laid over the thighs and falling past the shins
static func _lap(g) -> void:
	var p: Node3D = g.person
	var inv := p.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	for nm in ["ThighL", "ThighR"]:
		var th := p.find_child(nm, true, false) as Node3D
		if th == null:
			continue
		for m in th.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh == null:
				continue
			var xf := inv * mi.global_transform
			var bb := mi.mesh.get_aabb()
			for i in 8:
				var q := xf * bb.get_endpoint(i)
				if first:
					box = AABB(q, Vector3.ZERO)
					first = false
				else:
					box = box.expand(q)
	if first and g.get("legs") and g.get("knees"):
		# a Tripo body is one skinned mesh, with no thigh meshes to measure: the box from the seated hip and knee joints
		var r := 0.085   # shortcut: a typical Tripo thigh's radius, not measured; measure the leg-weighted vertices if a lap quilt floats or sinks
		for i in 2:
			for j: Node3D in [g.legs[i], g.knees[i]]:
				var q := inv * j.global_position
				for o in [Vector3(r, r, r), Vector3(-r, -r, -r)]:
					if first:
						box = AABB(q + o, Vector3.ZERO)
						first = false
					else:
						box = box.expand(q + o)
	if first:
		return
	var W := maxf(0.34, box.size.x) + 0.02
	var z0 := box.position.z + 0.1
	var L := box.end.z - z0
	if L < 0.1:
		return
	var side := 0.07
	var foot := 0.2
	var seg := Vector2i(10, 12)
	var x0 := -(W / 2.0 + side)
	var dx := (W + side * 2.0) / seg.x
	var dz := (L + foot) / seg.y
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in seg.y:
		for i in seg.x:
			for k in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var fx: float = x0 + (i + k[0]) * dx
				var fz: float = -L / 2.0 + (j + k[1]) * dz
				st.set_uv(Vector2((fx - x0) / PLAID_P, (fz + L / 2.0) / PLAID_P))
				st.add_vertex(_hang(fx, fz, W, L))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = SleeperQuilt._material()
	mi.name = "GuestLapQuilt"
	mi.position = Vector3(box.get_center().x, box.end.y - 0.01, z0 + L / 2.0 - 0.02)
	p.add_child(mi)
	g.set_meta("lap_quilt", mi)


## A cloth laid over a W x L top (a soft ridge over each thigh) that rolls over the edge and falls.
static func _hang(x: float, z: float, W: float, L: float) -> Vector3:
	var ox := absf(x) - W / 2.0
	var oz := z - L / 2.0
	var bump := 0.025 * cos(clampf(absf(absf(clampf(x, -W / 2.0, W / 2.0)) - W / 4.0) / (W / 4.0), 0.0, 1.0) * PI / 2.0)
	var hang := maxf(maxf(ox, oz), 0.0)
	if hang <= 0.0:
		return Vector3(x, bump + sin(x * 19.0 + z * 5.0) * 0.004, z)
	var r := 0.05
	var roll := minf(hang, r * 1.57)
	var fall := maxf(0.0, hang - r * 1.57)
	var y := r - cos(roll / r) * r + fall
	var out := sin(roll / r) * r + fall * 0.12
	if ox >= oz:
		x = signf(x) * (W / 2.0 + out)
	else:
		z = L / 2.0 + out
	return Vector3(x, -y, z)
