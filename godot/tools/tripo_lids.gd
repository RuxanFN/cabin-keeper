extends Node
## Masks for each Tripo face, in the body texture's UV space (data/tripo_faces.gd places the eyes and smile):
##   <key>_lids.png  white over each painted eye (a blink paints it over in skin colour, flat: no outline)
##   <key>_facecol.png the colour painted there (the skin)
## Run after find_faces.py: godot_console --headless --path . res://tools/tripo_lids.tscn
const TF := preload("res://data/tripo_faces.gd")
const RES := 1024   # the body texture's own size: an eye is only ~10 px across, so a coarser mask left its rim


func _ready() -> void:
	var only := OS.get_cmdline_user_args()
	for key: String in TF.FACES:
		if not only.is_empty() and key not in only:
			continue
		var fc: Dictionary = TF.FACES[key]
		var g := Guest.new()
		g.data = {"look": {"coat": 0x3F5E4A, "tripo": key}, "key": key, "name": key}
		add_child(g)
		g.build()
		var ez := []
		for e: Array in fc.eyes:
			ez.append(float(g.skin.surf(e[0], e[1])[0]))
		var mz := float(g.skin.surf(fc.mouth[0], fc.mouth[1])[0])
		var lids := Image.create(RES, RES, false, Image.FORMAT_L8)
		var mo := Image.create(RES, RES, false, Image.FORMAT_L8)
		for mi: MeshInstance3D in g.person.find_children("*", "MeshInstance3D", true, false):
			if mi.skin == null:
				continue
			var xf: Transform3D = g.skin._rel(mi)
			for si in mi.mesh.get_surface_count():
				var arr: Array = mi.mesh.surface_get_arrays(si)
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
				var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
				var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
				var ml := PackedFloat32Array()
				var mm := PackedFloat32Array()
				ml.resize(vs.size())
				mm.resize(vs.size())
				for v in vs.size():
					var p := xf * vs[v]
					var n := (xf.basis * ns[v]).normalized()
					if n.z < 0.15:
						continue
					for ei in fc.eyes.size():
						var e: Array = fc.eyes[ei]
						if p.z < float(ez[ei]) - 0.09:   # the eye is flattened by smooth_eyes (up to 7 cm back), so it sits behind its measured bulge
							continue
						var r := Vector2((p.x - e[0]) / (e[2] * 0.5 + 0.003), (p.y - e[1]) / (e[3] * 0.5 + 0.003)).length()
						ml[v] = maxf(ml[v], 1.0 - smoothstep(1.45, 1.9, r))
					var m: Array = fc.mouth
					if p.z >= mz - 0.02:
						var r2 := Vector2((p.x - m[0]) / (m[2] * 0.6 + 0.004), (p.y - m[1]) / (m[3] * 0.9 + 0.004)).length()
						mm[v] = 1.0 - smoothstep(1.0, 1.4, r2)
				for t in range(0, ix.size(), 3):
					var a := ix[t]
					var b := ix[t + 1]
					var c := ix[t + 2]
					if ml[a] + ml[b] + ml[c] > 0.0:
						_tri(lids, uv[a], uv[b], uv[c], ml[a], ml[b], ml[c])
					if mm[a] + mm[b] + mm[c] > 0.0:
						_tri(mo, uv[a], uv[b], uv[c], mm[a], mm[b], mm[c])
		_grow(lids)
		_grow(mo)
		var both := Image.create(RES, RES, false, Image.FORMAT_L8)
		var col := Image.create(RES, RES, false, Image.FORMAT_RGB8)
		for y in RES:
			for x in RES:
				var l := lids.get_pixel(x, y).r
				var q := mo.get_pixel(x, y).r
				var v := maxf(l, q)
				both.set_pixel(x, y, Color(v, v, v))
				col.set_pixel(x, y, (fc.skin as Color) if l >= q else (fc.around as Color))
		var dir := "res://assets/models/tripo/"
		lids.save_png(dir + key + "_lids.png")
		col.save_png(dir + key + "_facecol.png")
		print("lids ", key)
		g.free()
	get_tree().quit()


func _tri(img: Image, a: Vector2, b: Vector2, c: Vector2, va: float, vb: float, vc: float) -> void:
	var pa := a * RES
	var pb := b * RES
	var pc := c * RES
	var lo := Vector2i(floori(minf(pa.x, minf(pb.x, pc.x))), floori(minf(pa.y, minf(pb.y, pc.y))))
	var hi := Vector2i(ceili(maxf(pa.x, maxf(pb.x, pc.x))), ceili(maxf(pa.y, maxf(pb.y, pc.y))))
	var d := (pb.y - pc.y) * (pa.x - pc.x) + (pc.x - pb.x) * (pa.y - pc.y)
	if absf(d) < 1e-9:
		return
	for y in range(maxi(0, lo.y), mini(RES, hi.y + 1)):
		for x in range(maxi(0, lo.x), mini(RES, hi.x + 1)):
			var p := Vector2(x + 0.5, y + 0.5)
			var w0 := ((pb.y - pc.y) * (p.x - pc.x) + (pc.x - pb.x) * (p.y - pc.y)) / d
			var w1 := ((pc.y - pa.y) * (p.x - pc.x) + (pa.x - pc.x) * (p.y - pc.y)) / d
			var w2 := 1.0 - w0 - w1
			if w0 < -0.05 or w1 < -0.05 or w2 < -0.05:
				continue
			var v := clampf(va * w0 + vb * w1 + vc * w2, 0.0, 1.0)
			if v > img.get_pixel(x, y).r:
				img.set_pixel(x, y, Color(v, v, v))


## Two pixels out past each island's edge, so mipmaps and filtering show no seam.
func _grow(img: Image) -> void:
	for i in 3:
		var src := img.duplicate() as Image
		for y in range(1, RES - 1):
			for x in range(1, RES - 1):
				if src.get_pixel(x, y).r == 0.0:
					var m := maxf(maxf(src.get_pixel(x - 1, y).r, src.get_pixel(x + 1, y).r), maxf(src.get_pixel(x, y - 1).r, src.get_pixel(x, y + 1).r))
					if m > 0.0:
						img.set_pixel(x, y, Color(m, m, m))
