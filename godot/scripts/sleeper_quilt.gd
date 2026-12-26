class_name SleeperQuilt
extends RefCounted
## The patchwork quilt over a sleeping guest (1.0 sleeperQuilt + drapeGeo): a cloth laid over a W x L top, a soft rise over the
## chest, lower over the legs, two small humps for the feet, a cream sheet folded down at the top, the sides rolling over the
## mattress edge and falling. Red and black buffalo plaid (PLAID).
## shortcut: 1.0 also shapes the cloth over the real body (bodyUnderQuilt, a grid of rays); this uses the usual soft hump only.

const W := 0.62
const L := 1.24
const TOP := 0.42
const SIDE := 0.2
const FOOT := 0.12
const SEG := Vector2i(26, 32)
const PLAID_P := 0.16
const CREAM := Color("F4E8D4")
static var _plaid: StandardMaterial3D = null


static func _sm(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _shape(x: float, z: float) -> float:
	# high and wide enough to hold the whole sleeper (the legs and hands poked through the old .22 m over the legs)
	var h := 0.42 - _sm(-0.05, 0.25, z) * 0.05 - _sm(0.3, 0.5, z) * 0.03
	var hw := 0.31 - _sm(-0.05, 0.25, z) * 0.02   # no wider than the top (W / 2), or the edge steps where the cloth turns down
	var u := maxf(0.0, 1.0 - pow(x / hw, 2.0))
	var toes := _sm(0.36, 0.48, z) * (1.0 - _sm(0.5, 0.6, z)) * 0.05 * maxf(exp(-pow((x - 0.07) / 0.05, 2.0)), exp(-pow((x + 0.07) / 0.05, 2.0)))
	return h * pow(u, 0.55) + toes


static func _material() -> StandardMaterial3D:
	if _plaid:
		return _plaid
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for j in 128:
		for i in 128:
			var a := (i >= 64)
			var b := (j >= 64)
			var col := Color("1C1616") if (a and b) else (Color("5E1C1E") if (a or b) else Color("B8282A"))
			if i % 4 == 0 or (j + 2) % 4 == 0:
				col = col.darkened(0.1)   # the weave: fine threads both ways
			img.set_pixel(i, j, col)
	_plaid = StandardMaterial3D.new()
	_plaid.albedo_texture = ImageTexture.create_from_image(img)
	_plaid.roughness = 0.95
	_plaid.cull_mode = BaseMaterial3D.CULL_DISABLED
	_plaid.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	return _plaid


## The deformed point of the flat cloth point (x, z).
static func _drape(x: float, z: float, wall_neg_x: bool) -> Vector3:
	var ox := absf(x) - W / 2.0
	var oz := z - L / 2.0
	var cx := clampf(x, -W / 2.0, W / 2.0)
	var cz := minf(L / 2.0, z)
	var y := TOP + maxf(_shape(cx, cz), 0.03)
	var hang := maxf(maxf(ox, oz), 0.0)
	if hang > 0.0:
		var r := 0.05
		var roll := minf(hang, r * 1.57)
		var fall := maxf(0.0, hang - r * 1.57)
		var dy := r - cos(roll / r) * r + fall
		var out := sin(roll / r) * r + fall * 0.12
		y = TOP - dy + sin(z * 31.0 + x * 9.0) * 0.01 * minf(1.0, fall * 8.0)
		if ox >= oz and ox > 0.0:
			x = -(W / 2.0 + minf(out, 0.025)) if (x < 0.0 and wall_neg_x) else signf(x) * (W / 2.0 + out) + sin(z * 26.0) * 0.012 * minf(1.0, fall * 8.0)
		if oz > ox and oz > 0.0:
			z = L / 2.0 + out + sin(x * 24.0) * 0.01 * minf(1.0, fall * 8.0)
	else:
		y += sin(x * 19.0 + z * 5.0) * 0.006 + sin(z * 13.0 - x * 7.0) * 0.005
	return Vector3(x, y, z)


## ClothFall: a point of the quilt while it is shaken out over them, and at the top of a ripple.
static func billow(v: Vector3) -> Array:
	var r := minf(1.0, Vector2(v.x / (W * 0.75), v.z / (L * 0.6)).length())
	var flat := Vector3(v.x * (1.0 + 0.25 * r), TOP + 0.42 - 0.2 * r * r + 0.03 * sin(v.z * 7.0 + v.x * 4.0), v.z * 1.04)
	return [flat, v + Vector3(v.x * 0.05, 0.035 + 0.035 * sin(v.z * 9.0 + v.x * 6.0), 0)]


static func make(_seed: int, wall_neg_x: bool) -> MeshInstance3D:
	var x0 := -(W + SIDE * 2.0) / 2.0
	var z0 := -L / 2.0
	var dx := (W + SIDE * 2.0) / SEG.x
	var dz := (L + FOOT) / SEG.y
	var st_plaid := SurfaceTool.new()
	var st_cream := SurfaceTool.new()
	st_plaid.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_cream.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in SEG.y:
		for i in SEG.x:
			var qz := z0 + (j + 0.5) * dz
			var st := st_cream if qz < -0.47 else st_plaid   # a cream sheet folded down over the plaid
			var xs := [x0 + i * dx, x0 + (i + 1) * dx]
			var zs := [z0 + j * dz, z0 + (j + 1) * dz]
			var c := [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]
			for k in c:
				var fx: float = xs[k[0]]
				var fz: float = zs[k[1]]
				st.set_uv(Vector2((fx - x0) / PLAID_P, (fz - z0) / (PLAID_P / 1.12)))   # cut shorter: the blanket is stretched 1.12 along its length
				st.add_vertex(_drape(fx, fz, wall_neg_x))
	st_plaid.generate_normals()
	st_cream.generate_normals()
	var mesh := ArrayMesh.new()
	st_plaid.commit(mesh)
	st_cream.commit(mesh)
	mesh.surface_set_material(0, _material())
	var cream := StandardMaterial3D.new()
	cream.albedo_color = CREAM
	cream.roughness = 0.95
	cream.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(1, cream)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.name = "SleeperQuilt"
	return mi
