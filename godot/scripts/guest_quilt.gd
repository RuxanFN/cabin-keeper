class_name GuestQuilt
extends RefCounted
## The quilt from the supply chest over a seated guest's knees (Christian, 2026-12-28: the lap only, not the shoulders), in the
## red tartan of the one you carry (Item_quiltbundle, blender/build_clay_props.py).

const TARTAN_P := 0.08   ## one square of the tartan, metres
static var _tartan: StandardMaterial3D = null


## The carried quilt's tartan: red, a dark band each way, a thin gold line beside it.
static func _material() -> StandardMaterial3D:
	if _tartan:
		return _tartan
	var img := Image.create(128, 128, true, Image.FORMAT_RGB8)
	for j in 128:
		for i in 128:
			var u := absf((i + 0.5) / 128.0 - 0.5)
			var v := absf((j + 0.5) / 128.0 - 0.5)
			var col := Color("AC2829")
			for q: float in [u, v]:
				if q < 0.17:
					col = col.lerp(Color("241A1C"), 0.52)
			if absf(u - 0.34) < 0.022 or absf(v - 0.34) < 0.022:
				col = col.lerp(Color("F0C860"), 0.75)
			img.set_pixel(i, j, col)
	img.generate_mipmaps()
	_tartan = StandardMaterial3D.new()
	_tartan.albedo_texture = ImageTexture.create_from_image(img)
	_tartan.roughness = 0.95
	_tartan.cull_mode = BaseMaterial3D.CULL_DISABLED
	_tartan.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return _tartan


## Every frame for a guest who has been given one: laid over their knees as they sit, and off them while they are up or in bed.
static func follow(g) -> void:
	var seated: bool = g.loo == null and (g.state in ["sitting", "fed"] or g.state == "asleep" and g.anim == "" and not g.lying)
	if seated and not g.has_meta("quilted"):
		g.set_meta("quilted", true)
		_lap(g)
	if g.has_meta("lap_quilt"):
		g.get_meta("lap_quilt").visible = seated


## A folded corner of it laid over the thighs and falling past the shins.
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
				st.set_uv(Vector2((fx - x0) / TARTAN_P, (fz + L / 2.0) / TARTAN_P))
				st.add_vertex(_hang(fx, fz, W, L))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _material()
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
