extends Node
## Dev helper: `godot --path godot -- --inn --perf-tris`: at the yard, hides each multimesh owner, and each big mesh owner, in turn and
## prints the triangles it was costing in the view and in the shadow maps. Added by mountain_inn.gd.


func _ready() -> void:
	if "--left" in OS.get_cmdline_user_args():   # `--perf-tris --left`: surfaces under the inn still drawn one by one, and why
		await get_tree().create_timer(12.0).timeout
		var b := get_tree().current_scene.get_children().filter(func(n): return n is PerfTune)[0].batched as StaticBatch
		var inn := get_tree().current_scene.get_node("Inn")
		var why := {}
		for mi in inn.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or not mi.is_visible_in_tree() or mi.name.begins_with("StaticBatch") or b._parts.any(func(p): return p[0] == mi):
				continue
			var m: Material = mi.get_active_material(0) if mi.mesh.get_surface_count() else null
			var sc: Vector3 = mi.global_basis.get_scale()
			var k: String = "%s, %s%s%s" % [inn.get_path_to(mi).get_name(0), "not ArrayMesh, " if not mi.mesh is ArrayMesh else "", "stretched, " if sc[sc.max_axis_index()] > sc[sc.min_axis_index()] * 1.01 else "",
				(m.shader.resource_path.get_file() if m is ShaderMaterial else ("plain" if StaticBatch._plain(m) else "see-through"))]
			why[k] = why.get(k, 0) + mi.mesh.get_surface_count()
		var ks := why.keys()
		ks.sort_custom(func(x, y): return why[x] > why[y])
		for k in ks.slice(0, 24):
			print("LEFT %4d %s" % [why[k], k])
		get_tree().quit(0)
		return
	await get_tree().create_timer(25.0).timeout   # the road and town load in before that
	var p: CharacterBody3D = get_tree().get_first_node_in_group("player")
	p.global_position = Vector3(-4.0, 0.2, 11.0)
	p.rotation.y = 0.6
	await get_tree().create_timer(2.0).timeout
	var base := await _count()
	print("TRIS base: view %d k, shadows %d k" % [base.x / 1000, base.y / 1000])
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		if l.shadow_enabled and l.is_visible_in_tree():
			l.shadow_enabled = false
			var c := await _count()
			l.shadow_enabled = true
			print("TRIS light %s: shadows %d k, range %s" % [l.get_path(), (base.y - c.y) / 1000, l.get("omni_range") if l is OmniLight3D else l.get("spot_range")])
	var by := {}
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree():
			continue
		var up: Node = g
		for _i in 1 if g is MultiMeshInstance3D else 2:
			if up.get_parent() is Node3D and up.get_parent() != get_tree().current_scene:
				up = up.get_parent()
		by.get_or_add(up, []).append(g)
	var under := OS.get_cmdline_user_args().find("--under")   # `--under <path below the scene>`: that node's children instead
	if under >= 0:
		by.clear()
		for c in get_tree().current_scene.get_node(OS.get_cmdline_user_args()[under + 1]).get_children():
			by[c] = c.find_children("*", "GeometryInstance3D", true, false)
	var rows := []
	for o in by:
		if not o is Node3D or not o.visible:
			continue
		o.visible = false
		var c := await _count()
		o.visible = true
		rows.append([base.x - c.x, base.y - c.y, by[o].size(), o.get_path()])
	rows.sort_custom(func(a, b): return a[0] + a[1] > b[0] + b[1])
	for r in rows.slice(0, 30):
		print("TRIS view %6d k, shadows %6d k, %4d parts  %s" % [r[0] / 1000, r[1] / 1000, r[2], r[3]])
	get_tree().quit(0)


func _count() -> Vector2:
	for _i in 3:
		await get_tree().process_frame
	var vp := get_viewport().get_viewport_rid()
	return Vector2(RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
