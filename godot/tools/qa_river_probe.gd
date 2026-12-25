extends Node
## Dev helper, `-- --inn --qa-town <dir> --qa-river-probe`: every surface you can SEE along the rivers against what you stand on and what takes prints.
const C := 0.25


func run(w: Node, dir: String) -> void:
	var st := SnowTrails.inst
	st.flush()
	while w.town == null or not w._reveal.is_empty():
		await get_tree().process_frame
	for i in 120:
		await get_tree().physics_frame
	for zone in [w.road, w.town]:
		var rs: Node3D = zone.get_node("RiverSnow")
		print("PROBE RiverSnow in %s: shown %s, children %s" % [zone.name, rs.is_visible_in_tree(), rs.get_children().map(func(c): return "%s %s" % [c.name, c.visible])])
	var zones := []
	for want in [[w.road, "VRiverWater", 9.0], [w.town, "NoColRiverWater", 9.0], [w.town, "NoColPool*", 6.0], [w.town, "NoColStream*", 6.0], [w.road, "FallsRiverTown", 7.0], [w.road, "FallsRiverVillage", 7.0], [w.road, "*reekIce*", 7.0]]:
		for mi: MeshInstance3D in want[0].find_children(want[1], "MeshInstance3D", true, false):
			zones.append([mi, want[2]])
	print("PROBE water: ", zones.map(func(z): return "%s %s" % [z[0].name, z[0].global_transform * z[0].get_aabb()]))
	for z in zones:
		_zone(w, z[0], z[1], st, dir)
	print("PROBE done")


func _zone(w: Node, water: MeshInstance3D, pad: float, st: SnowTrails, dir: String) -> void:
	var near := {}   # cells within `pad` of the water
	var wf := water.mesh.get_faces()
	var wat := {}
	_raster(wf, water.global_transform, AABB(), wat, 0, -1.0)
	var r := int(pad / C)
	for c: Vector2i in wat:
		if posmod(c.x, 4) == 0 and posmod(c.y, 4) == 0:
			for i in range(-r, r + 1, 1):
				for k in range(-r, r + 1, 1):
					if i * i + k * k <= r * r:
						near[c + Vector2i(i, k)] = true
	var box: AABB = (water.global_transform * water.get_aabb()).grow(pad)
	var top := {}
	var names: Array[String] = []
	for zone in [w.road, w.town]:
		for mi: MeshInstance3D in zone.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or not mi.is_visible_in_tree() or String(mi.name).contains("Water") or String(mi.name).contains("Falls") or String(mi.name).contains("Pool"):
				continue
			if not box.intersects(mi.global_transform * mi.get_aabb()):
				continue
			names.append(String(mi.name))
			_raster(mi.mesh.get_faces(), mi.global_transform, box, top, names.size() - 1, 0.35)
	var space: PhysicsDirectSpaceState3D = w.road.get_world_3d().direct_space_state
	var tally := {}
	var img := Image.create_empty(int(box.size.x / C) + 2, int(box.size.z / C) + 2, false, Image.FORMAT_RGB8)
	for c: Vector2i in near:
		if not top.has(c) or (wat.has(c) and wat[c].x > top[c].x):
			continue
		var p := Vector3((c.x + 0.5) * C, top[c].x, (c.y + 0.5) * C)
		var nm := names[int(top[c].y)]
		var t: Array = tally.get_or_add(nm, [0, 0, 0, 0, []])
		t[0] += 1
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 40.0, ~SnowTrails.DRIFT_BLOCK))
		var col := Color.WHITE
		if hit.is_empty():
			t[1] += 1
			col = Color.BLACK
		elif hit.position.y < p.y - 0.07:
			t[2] += 1
			col = Color.RED
			if t[4].size() < 6 and randf() < 0.05:
				t[4].append("%s %.2f m on %s" % [w.town.to_local(p).snappedf(0.1), p.y - hit.position.y, hit.collider.get_parent().name])
		elif not st.is_snow(hit.position):
			t[3] += 1
			col = Color.BLUE
		var u := Vector2i(int((p.x - box.position.x) / C), int((p.z - box.position.z) / C))
		if u.x >= 0 and u.y >= 0 and u.x < img.get_width() and u.y < img.get_height():
			img.set_pixelv(u, col if not nm.begins_with("RiverBank") else col * Color(0.85, 1, 0.85))
	img.save_png("%s/probe_%s.png" % [dir, water.name])
	print("PROBE == ", water.name, " (seen, bottomless, sinks >7cm, solid but no print)")
	for nm in tally:
		if tally[nm][0] >= 12:
			print("PROBE  %s %s" % [nm, tally[nm]])


func _raster(f: PackedVector3Array, xf: Transform3D, box: AABB, out: Dictionary, id: int, flat: float) -> void:
	for i in range(0, f.size() - 2, 3):
		var a := xf * f[i]
		var b := xf * f[i + 1]
		var c := xf * f[i + 2]
		var lo := a.min(b).min(c)
		var hi := a.max(b).max(c)
		if box.size != Vector3.ZERO and (hi.x < box.position.x or hi.z < box.position.z or lo.x > box.end.x or lo.z > box.end.z or lo.y > box.end.y + 1.0):
			continue
		if flat > 0.0 and absf((b - a).cross(c - a).normalized().y) < flat:
			continue
		var den := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
		if absf(den) < 1e-9:
			continue
		var j0 := floori(lo.z / C)
		var j1 := floori(hi.z / C)
		var i0 := floori(lo.x / C)
		var i1 := floori(hi.x / C)
		if box.size != Vector3.ZERO:
			i0 = maxi(i0, floori(box.position.x / C)); i1 = mini(i1, floori(box.end.x / C))
			j0 = maxi(j0, floori(box.position.z / C)); j1 = mini(j1, floori(box.end.z / C))
		for j in range(j0, j1 + 1):
			for k in range(i0, i1 + 1):
				var px := (k + 0.5) * C
				var pz := (j + 0.5) * C
				var u := ((b.z - c.z) * (px - c.x) + (c.x - b.x) * (pz - c.z)) / den
				var v := ((c.z - a.z) * (px - c.x) + (a.x - c.x) * (pz - c.z)) / den
				if u < 0.0 or v < 0.0 or u + v > 1.0:
					continue
				var h := u * a.y + v * b.y + (1.0 - u - v) * c.y
				var key := Vector2i(k, j)
				if not out.has(key) or h > out[key].x:
					out[key] = Vector2(h, id)
