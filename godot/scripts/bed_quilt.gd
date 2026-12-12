class_name BedQuilt
extends RefCounted
## The keeper's bed like 1.0 dresses it (cabin-keeper.html after `into(bed, 'Item_bed', 'bed')`): the model's stiff patch blocks (materials
## Q1..Q7) and pillow blob are hidden and replaced by a draped, flat-shaded, vertex-coloured quilt (`drapeGeo`) and two puffed pillows
## (`pillowGeo`). `dress(item_bed)` takes the Item_bed node. Port PR 23.

const QC := [0xB9483B, 0xE2C28A, 0x557A8C, 0xE8DCC7, 0x8E5A7A, 0xD07A3E, 0x6E8B5B]
const W := 1.12
const L := 1.36
const TOP := 0.515
const SIDE := 0.22
const FOOT := 0.2
const SEG := Vector2i(22, 26)


static func dress(bed: Node3D) -> void:
	for m in bed.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i)
			var n: String = mat.resource_name if mat else ""
			if n.length() == 2 and n[0] == "Q" and n[1].is_valid_int() or n == "Pillow":
				mi.visible = false
	var quilt := MeshInstance3D.new()
	quilt.name = "DrapedQuilt"
	quilt.mesh = _quilt()
	quilt.position.z = 0.32
	var cloth := StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo = true
	cloth.vertex_color_is_srgb = true
	cloth.roughness = 0.95
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	Hands.wool(cloth)
	quilt.material_override = cloth
	bed.add_child(quilt)
	var pm := StandardMaterial3D.new()
	pm.vertex_color_use_as_albedo = true
	pm.vertex_color_is_srgb = true
	pm.roughness = 1.0
	Hands.wool(pm)
	for sx in [-1, 1]:
		var pl := MeshInstance3D.new()
		pl.name = "Pillow%d" % sx
		pl.mesh = _pillow(0.46, 0.15, 0.32)
		pl.material_override = pm
		pl.position = Vector3(sx * 0.23, 0.57, -0.8)
		pl.rotation.y = sx * 0.06
		bed.add_child(pl)


## Hide the meshes painted `mat_name` under `root` and put 1.0's puffed pillow (pillowGeo) in their place: at the given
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


static func _bump(x: float, z: float) -> float:
	return 0.018 * sin(x * 7.0) * sin(z * 5.0) + 0.02


static func _color(x: float, z: float) -> Color:
	var i := (floori((x + 0.78) / 0.28) * 3 + floori((z + 0.68) / 0.28) * 5) % 7
	return Color.hex((QC[(i + 7) % 7] << 8) | 0xff)


## Where flat-cloth point (x, z) ends up (drapeGeo's vertex loop): over the mattress top, rolling over the edge, then falling.
static func _drape(x: float, z: float) -> Vector3:
	var ox := absf(x) - W / 2.0
	var oz := z - L / 2.0
	var cx := clampf(x, -W / 2.0, W / 2.0)
	var cz := minf(L / 2.0, z)
	var y := TOP + _bump(cx, cz)
	var hang := maxf(maxf(ox, oz), 0.0)
	if hang > 0.0:
		var r := 0.05
		var roll := minf(hang, r * 1.57)
		var fall := maxf(0.0, hang - r * 1.57)
		var dy := r - cos(roll / r) * r + fall
		var out := sin(roll / r) * r + fall * 0.12
		y = TOP - dy + sin(z * 31.0 + x * 9.0) * 0.01 * minf(1.0, fall * 8.0)
		if ox >= oz and ox > 0.0:
			x = signf(x) * (W / 2.0 + out) + sin(z * 26.0) * 0.012 * minf(1.0, fall * 8.0)
		if oz > ox and oz > 0.0:
			z = L / 2.0 + out + sin(x * 24.0) * 0.01 * minf(1.0, fall * 8.0)
	else:
		y += sin(x * 19.0 + z * 5.0) * 0.006 + sin(z * 13.0 - x * 7.0) * 0.005
	return Vector3(x, y, z)


static func _quilt() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)   # flat shaded like clothMat
	var tw := W + SIDE * 2.0
	var dx := tw / SEG.x
	var dz := (L + FOOT) / SEG.y
	var x0 := -tw / 2.0
	var z0 := -L / 2.0
	for j in SEG.y:
		for i in SEG.x:
			var xa := x0 + i * dx
			var xb := xa + dx
			var za := z0 + j * dz
			var zb := za + dz
			var col := _color(x0 + (i + 0.5) * dx, z0 + (j + 0.5) * dz)
			for p in [[xa, za], [xb, za], [xb, zb], [xa, za], [xb, zb], [xa, zb]]:
				st.set_color(col)
				st.add_vertex(_drape(p[0], p[1]))
	st.generate_normals()
	return st.commit()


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
