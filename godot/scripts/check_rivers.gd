class_name CheckRivers
## `-- --inn --check --only water`: the rivers' snow is one solid thing with the rest (tools/bake_river_snow.py), the village's paths are stone, and
## steps, jumps and landings sound like what is underfoot, water too (Christian, 2026-12-24).


static func run(road: Node3D, town: Node3D) -> String:
	SnowTrails.inst.flush()
	var space := road.get_world_3d().direct_space_state
	for zone: Node3D in [road, town]:
		var seen := 0
		var off := 0
		var unmarked := 0
		var where: Array[String] = []
		for mi: MeshInstance3D in zone.get_node("RiverSnow").find_children("RiverBank*", "MeshInstance3D", true, false):
			if mi.mesh == null:
				continue
			var v: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for i in range(0, v.size(), 97):
				var p := mi.to_global(v[i])
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.6, p + Vector3.DOWN * 0.6, ~SnowTrails.DRIFT_BLOCK))
				if not hit.is_empty() and hit.normal.y < 0.75:   # a rock's side: nobody stands there
					continue
				seen += 1
				if hit.is_empty() or hit.position.y < p.y - 0.06:   # you would sink through what you see
					off += 1
					where.append("soft %s" % zone.to_local(p).snappedf(0.1))
				elif hit.position.y < p.y + 0.03 and not SnowTrails.inst.is_snow(hit.position):
					unmarked += 1
					where.append("unmarked %s, map %.2f, %s" % [zone.to_local(hit.position).snappedf(0.01), SnowTrails.inst.ground_at(hit.position.x, hit.position.z) - hit.position.y, hit.collider.get_parent().name])
		if seen < 200 or off > seen * 0.03 or unmarked > seen * 0.05:
			return "%s river snow: of %d spots %d are not solid and %d take no footprint: %s" % [zone.name, seen, off, unmarked, "; ".join(where.slice(0, 40))]
		print("river snow ok in %s: %d spots, %d soft, %d unmarked" % [zone.name, seen, off, unmarked])
	var bad := _shelves(town, space)
	if bad != "":
		return bad
	if road.find_child("Village_paths", true, false) != null:
		return "the village still has its snow paths"
	return await _sounds(road, town, space)


## The town river's clay itself, where the snow sheet does not cover it: its ice shelves, its rocks and the pond hold you up where you see them
## (Christian, 2026-12-24: he sank 20 cm through them), and the snow painted on it takes prints.
static func _shelves(town: Node3D, space: PhysicsDirectSpaceState3D) -> String:
	var mi: MeshInstance3D
	var v := PackedVector3Array()
	var nv := PackedVector3Array()
	for block in town.get_node("ClayRiver").find_children("NoColRiver*", "MeshInstance3D", true, false):   # (tools/import_blocks.gd)
		mi = block
		var arr := mi.mesh.surface_get_arrays(0)
		v.append_array(arr[Mesh.ARRAY_VERTEX])
		nv.append_array(arr[Mesh.ARRAY_NORMAL])
	var seen := 0
	var soft: Array[String] = []
	for i in range(0, v.size(), 23):
		var p := mi.to_global(v[i])
		var at := town.to_local(p)
		if at.y < -0.48 or at.y > 0.15 or at.z < -74.0 or nv[i].y < 0.85:   # under the water, the cattails, the falls' cliff, a side
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.6, p + Vector3.DOWN * 0.8, ~SnowTrails.DRIFT_BLOCK))
		seen += 1
		if hit.is_empty() or hit.position.y < p.y - 0.08:
			soft.append(str(at.snappedf(0.1)))
	if seen < 200 or soft.size() > seen * 0.03:
		return "the town river's ice and rocks: of %d spots you sink into %d: %s" % [seen, soft.size(), "; ".join(soft.slice(0, 20))]
	var st := SnowTrails.inst
	var pond := town.to_global(Vector3(55, 0, 30.5))
	var marks := 0
	for x in range(-10, 11):
		for z in range(-6, 7):
			var g := st._top(pond.x + x, pond.z + z, SnowTrails.LAYER)
			if not is_nan(g):
				marks += int(st.is_snow(Vector3(pond.x + x, g, pond.z + z)))
	if marks < 10:
		return "the pond's snow takes no footprint (tools/bake_clay_snow.py): %d spots" % marks
	print("river shelves ok: %d spots, %d soft, %d on the pond take prints" % [seen, soft.size(), marks])
	return ""


static func _sounds(road: Node3D, town: Node3D, space: PhysicsDirectSpaceState3D) -> String:
	var p := road.get_tree().get_first_node_in_group("player") as CharacterBody3D
	var was := p.global_transform
	var seated: bool = p.seated
	if seated:
		p.stand(was.origin)
	var stone: Vector3 = _middle(road.find_child("VillageStones0", true, false))
	var river := road.find_child("VRiverWater", true, false) as MeshInstance3D
	var f := river.mesh.get_faces()
	var k := f.size() / 6 * 3
	var water := river.to_global((f[k] + f[k + 1] + f[k + 2]) / 3.0)
	var inn := road.get_tree().current_scene.get_node("Inn") as Node3D
	var bad := ""
	for want in [["walk", stone], ["water", water], ["road", town.to_global(Vector3.ZERO)], ["walk", town.to_global(Vector3(3.0, 0.15, 9.8))],
			["out", town.to_global(Vector3(3.0, 0.12, 12.6))], ["in", inn.to_global(Vector3(0, 0, 1.0))]]:
		var from: Vector3 = want[1]
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.8, from + Vector3.DOWN * 2.0, ~SnowTrails.DRIFT_BLOCK, [p.get_rid()]))
		if hit.is_empty():
			bad = "nothing under the %s spot at %s" % want
			break
		p.global_position = hit.position + Vector3.UP * 0.03
		p.velocity = Vector3.ZERO
		for i in 20:
			await p.get_tree().physics_frame
		if Sfx.underfoot(p.global_position) != want[0]:
			bad = "underfoot at the %s spot (%s) is %s" % [want[0], p.global_position, Sfx.underfoot(p.global_position)]
			break
		Sfx.played.clear()
		Sfx.jump(p.global_position)
		p.velocity.y = 3.3   # what Space does
		for i in 90:
			await p.get_tree().physics_frame
			if Sfx.played.has("land_" + want[0]):
				break
		if not Sfx.played.has("step_" + want[0]) or not Sfx.played.has("land_" + want[0]):   # (a lump off the inn's roof may thump meanwhile)
			bad = "a jump on %s sounded %s" % [want[0], Sfx.played.keys()]
			break
	for kind in ["in", "out", "deep", "boards", "dock", "road", "walk", "water"]:
		if int(Sfx.index.get("step_" + kind, 0)) == 0 or int(Sfx.index.get("land_" + kind, 0)) == 0:
			bad = "no step or landing sound for %s (tools/bake_walk_steps.py)" % kind
	p.global_transform = was
	p.velocity = Vector3.ZERO
	if seated:
		p.sit(was.origin, was.basis.get_euler().y, p.eye_now)
	return "" if bad == "" else "footing: " + bad


## The spot on a stone of `mi` nearest its middle.
static func _middle(mi: MeshInstance3D) -> Vector3:
	var f := mi.mesh.get_faces()
	var mid := mi.mesh.get_aabb().get_center()
	var best := Vector3.INF
	for i in range(0, f.size(), 3):
		var c := (f[i] + f[i + 1] + f[i + 2]) / 3.0
		if (f[i + 2] - f[i]).cross(f[i + 1] - f[i]).normalized().y > 0.9 and c.distance_to(mid) < best.distance_to(mid):
			best = c
	return mi.to_global(best)
