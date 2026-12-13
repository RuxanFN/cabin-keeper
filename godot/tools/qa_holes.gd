extends Node
## Dev helper: `godot_console --path godot -- --inn --qa-holes <png>` streams the road and the town in, then casts a ray down
## every 2 m over the whole world and saves a map: green ground you can stand on, red nothing under you (you fall out of the
## world), orange the far terrain drawn more than 0.5 m above the collider (you sink into it). Prints the counts.

const CELL := 2.0
const FAR_LAYER := 1 << 19

var out := ""


func _ready() -> void:
	while get_parent().get_node_or_null("World") == null:
		await get_tree().process_frame
	var w: World = get_parent().get_node("World")
	w.keep_town = true
	while w.road == null or w.town == null:
		await get_tree().process_frame
	for _k in 10:
		await get_tree().physics_frame
	var space := get_viewport().world_3d.direct_space_state
	var bb := AABB()
	var first := true
	var far: Array = []
	for mi in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var nm := String(m.name)
		if m.mesh == null or nm.begins_with("Vista_"):
			continue
		var g := m.global_transform * m.get_aabb()
		if g.size.x > 1500 or g.size.z > 1500:
			continue
		bb = g if first else bb.merge(g)
		first = false
		if nm == "Road_terrainfar":
			far.append(m)
	for m in far:   # the far terrain on its own layer, to compare against
		var b := StaticBody3D.new()
		b.collision_layer = FAR_LAYER
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		var s := (m as MeshInstance3D).mesh.create_trimesh_shape() as ConcavePolygonShape3D
		s.backface_collision = true
		cs.shape = s
		b.add_child(cs)
		m.add_child(b)
	for _k in 3:
		await get_tree().physics_frame
	var nx := int(bb.size.x / CELL) + 1
	var nz := int(bb.size.z / CELL) + 1
	print("QA HOLES bounds %s, grid %d x %d, far terrain meshes %d" % [bb, nx, nz, far.size()])
	var img := Image.create(nx, nz, false, Image.FORMAT_RGB8)
	var top := bb.end.y + 50.0
	var bot := bb.position.y - 50.0
	var hm: Array = []   # the far terrain's own heightmap is not "other ground"
	for b in get_tree().root.find_children("Road_terrainfar_col", "StaticBody3D", true, false):
		hm.append((b as StaticBody3D).get_rid())
	var bumps: Array = []
	var n_ok := 0
	var n_hole := 0
	var n_sink := 0
	var holes: Array = []
	for iz in nz:
		for ix in nx:
			var x := bb.position.x + ix * CELL
			var z := bb.position.z + iz * CELL
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, bot, z), 0xFFFFFFFF & ~FAR_LAYER)
			q.exclude = hm
			var h := space.intersect_ray(q)   # other ground
			var hq := PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, bot, z))
			hq.exclude = []
			var hh := {}
			for _r in 8:   # the heightmap alone
				var t := space.intersect_ray(hq)
				if t.is_empty() or t.rid in hm:
					hh = t
					break
				hq.exclude = hq.exclude + [t.rid]
			var fq := PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, bot, z), FAR_LAYER)
			var ff := space.intersect_ray(fq)
			if not hh.is_empty():
				var bad := -1.0
				if not ff.is_empty():
					bad = absf(hh.position.y - ff.position.y) - 0.1
				elif not h.is_empty():
					bad = hh.position.y - h.position.y + 0.05
				if bad > 0.0:
					bumps.append(Vector4(x, z, hh.position.y, bad))
			if h.is_empty():
				h = hh
			q.collision_mask = FAR_LAYER
			var f := space.intersect_ray(q)
			var c := Color(0.08, 0.08, 0.1)   # nothing at all, nothing drawn: outside the map
			if h.is_empty() and not f.is_empty():
				c = Color.RED
				n_hole += 1
				if holes.size() < 4000:
					holes.append(Vector3(x, f.position.y, z))
			elif not h.is_empty() and not f.is_empty() and f.position.y - h.position.y > 0.5:
				c = Color.ORANGE
				n_sink += 1
			elif not h.is_empty():
				c = Color(0.2, 0.6, 0.25).lerp(Color.WHITE, clampf((h.position.y - bb.position.y) / maxf(bb.size.y, 1.0), 0, 1) * 0.6)
				n_ok += 1
			img.set_pixel(ix, iz, c)
	if out != "":
		img.save_png(out)
	bumps.sort_custom(func(a, b): return a.w > b.w)
	print("QA HOLES heightmap above other ground: %d cells, worst %s" % [bumps.size(), str(bumps.slice(0, 15))])
	print("QA HOLES ground %d, holes %d, sink %d (cells of %.0f m)" % [n_ok, n_hole, n_sink, CELL])
	var road: Node3D = w.road
	var spots := {}
	for p: Vector3 in holes:   # the holes nearest the road, by 20 m tiles
		var key := Vector2i(int(p.x / 20), int(p.z / 20))
		if not spots.has(key):
			spots[key] = p
	var near: Array = spots.values().filter(func(p): return road.has_method("progress"))
	print("QA HOLES first tiles: %s" % str(near.slice(0, 40)))
	# the keeper on the far terrain, then walking off the world's edge: they must stay up
	var pl := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var a: Vector3 = road.to_global(road.path[road.path.size() / 3])
	var side: Vector3 = (road.to_global(road.path[road.path.size() / 3 + 1]) - a).cross(Vector3.UP).normalized()
	var at := a + side * 60.0
	var dn := func(p: Vector3) -> Dictionary:
		return space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.z), Vector3(p.x, bot, p.z)))
	pl.global_position = dn.call(at).position + Vector3.UP * 0.2
	for _k in 60:
		await get_tree().physics_frame
	var far_m := road.find_child("Road_terrainfar", true, false)
	var fq := PhysicsRayQueryParameters3D.create(pl.global_position + Vector3.UP * 50, pl.global_position + Vector3.DOWN * 50, FAR_LAYER)
	print("QA HOLES far terrain stand: keeper %s, drawn ground under them %.2f, on floor %s" % [pl.global_position, space.intersect_ray(fq).get("position", Vector3.INF).y, pl.is_on_floor()])
	var e := at
	while not dn.call(e + side * 2.0).is_empty():
		e += side * 2.0
	pl.global_position = dn.call(e).position + Vector3.UP * 0.2
	pl.rotation.y = atan2(side.x, side.z) + PI   # -z is forward: face along side
	for _k in 30:
		await get_tree().physics_frame
	Input.action_press("forward")
	for _k in 240:
		await get_tree().physics_frame
	Input.action_release("forward")
	print("QA HOLES edge walk: edge at %s, keeper now %s, %.1f m past the edge, on floor %s" % [e, pl.global_position, (pl.global_position - e).dot(side), pl.is_on_floor()])
	get_tree().quit()
