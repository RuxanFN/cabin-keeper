class_name CheckFalls
## `-- --road --check`: Maplewood Falls and its water hang together (Christian, 2026-12-22). The mountain and its falls stand, one river runs
## down to the spring behind the town, the other to the lip over the fishing village, the second falls clear the footbridge under them, the
## village is all clay, and leaves lie on the snow. Returns "" or what is wrong.

const SPRING := Vector3(188.0, 15.15, 615.0)     ## falls_course.py TOWN_SPRING
const LIP := Vector3(147.22, 13.2, 138.84)        ## its V_LIP: 72.5 m out from the lake at bearing V_ANG
const JOIN := Vector3(237.4, 18.68, 295.5)       ## where the brook from under the train's bridge runs into the river to the village
const UNDER := Vector3(138.6, 0.0, 142.3)        ## the middle of the footbridge under the falls (63.2 m out)


static func wrong(road: Node3D) -> String:
	var vista := road.get_node("Vista")
	var mesh := {}
	for n in ["FallsMount", "FallsWaterHi", "FallsWaterLo", "FallsPool", "FallsRiverTown", "FallsRiverVillage", "FallsRiverBridge", "VCliff", "VFallsWater", "VPool", "VRiver", "VRiverWater", "VBowl"]:
		var mi := vista.find_child(n, true, false) as MeshInstance3D
		if mi == null or mi.mesh == null:
			return "falls: no %s" % n
		mesh[n] = mi
	for pair in [["FallsRiverTown", SPRING], ["FallsRiverVillage", LIP], ["FallsRiverBridge", JOIN]]:
		var near := INF
		for v: Vector3 in mesh[pair[0]].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			near = minf(near, v.distance_to(pair[1]))
		if near > 1.0:
			return "falls: %s ends %.1f m short of where it should run to" % [pair[0], near]
	for n in ["FallsWaterHi", "FallsWaterLo", "FallsRiverTown", "FallsRiverVillage", "FallsRiverBridge", "VFallsWater", "VRiverWater"]:
		if _runs(mesh[n], Vector3.DOWN) < 0.7:
			return "falls: %s does not run downhill (%.2f)" % [n, _runs(mesh[n], Vector3.DOWN)]
	var banks := vista.find_child("Look_runbanks", true, false) as MeshInstance3D   # one stray point far off and the game snaps every other to coarse steps: walls of snow
	if banks == null or banks.mesh.get_aabb().size.y > 100.0:
		return "falls: the rivers' banks are %s" % ["gone" if banks == null else "%.0f m tall" % banks.mesh.get_aabb().size.y]
	var space := road.get_world_3d().direct_space_state
	var farm: Transform3D = road.global_transform * (road.props_at["fvfarm"][0] as Transform3D)   # the carrot farm by the river: on level, dry ground, its chimney smoking
	for c in [Vector3(-3.2, 0, 7), Vector3(5, 0, 10), Vector3(0, 0, 10), Vector3(-4, 0, -5), Vector3(4, 0, -5)]:
		var spot: Vector3 = farm * c
		var under := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.6, spot + Vector3.DOWN * 3.0))
		if under.is_empty() or absf(under.position.y - spot.y) > 0.15:
			return "farm: the ground is %s off its floor at %s" % ["nowhere" if under.is_empty() else "%.2f m" % (under.position.y - spot.y), c]
	if road.village._farm.find_child("Smoke_0", true, false).get_child_count() == 0:
		return "farm: no smoke from its chimney"
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(road.to_global(UNDER + Vector3.UP * 2.0), road.to_global(UNDER + Vector3.DOWN * 22.0)))
	if hit.is_empty() or not String(hit.collider.name).begins_with("V_fallsbridge"):
		return "falls: no footbridge under the second falls (hit %s)" % ("nothing" if hit.is_empty() else String(hit.collider.name))
	var deck: float = road.to_local(hit.position).y
	var out := Vector2(UNDER.x - road.VALLEY.x, UNDER.z - road.VALLEY.z).normalized()
	for v: Vector3 in mesh["VFallsWater"].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var along := Vector2(v.x - road.VALLEY.x, v.z - road.VALLEY.z).dot(out)
		if v.y < deck + 2.1 and along > 62.2:
			return "falls: the water comes down on the footbridge (%.1f m out, %.1f m over the deck)" % [along, v.y - deck]
	var roar := 0
	for n in ["FallsWaterHi", "FallsWaterLo", "VFallsWater"]:   # they splash where they land (falls_spray.gd)
		var s := vista.find_child(n + "Spray", true, false) as FallsSpray
		if s == null or s.find_children("*", "GPUParticles3D", true, false).size() < 4:
			return "falls: %s does not splash" % n
		if s.find_children("*", "GPUParticles3D", true, false).any(func(p): return p.process_material == null):
			return "falls: %s has spray with no material (FallsSpray._puffs gives it on ready)" % n
		roar += int(s.voice != null and s.voice.stream != null)
	if roar != 2:
		return "falls: %d of the 2 roars outside the town" % roar
	for kind: String in road.props_at:
		if kind.begins_with("v") and kind not in ["vfirepit", "vclerk"] and not kind.begins_with("vmaple") and not kind.begins_with("vlitter") and vista.find_child("V_" + kind.trim_prefix("v").trim_prefix("x") + "Clay", true, false) == null:
			return "village: %s is not clay" % kind
	if vista.find_children("Wild_wrock*", "MultiMeshInstance3D", true, false).size() != 3:
		return "falls: no rocks along the wild rivers"
	var leaves := 0
	for m in road.find_children("MapleLitter_*", "MultiMeshInstance3D", true, false):
		leaves += (m as MultiMeshInstance3D).multimesh.instance_count
	if leaves < 400:
		return "maples: only %d fallen leaves along the road" % leaves
	print("falls ok: both rivers join, the footbridge is dry, %d leaves on the snow" % leaves)
	return ""


## The town's river, falls and stream (town_water.gdshader): away from the ridge (-z), and down it.
static func town(t: Node3D) -> String:
	for w in [["TownFalls", Vector3.DOWN], ["NoColRiverWater", Vector3.BACK], ["NoColStreamWater", Vector3.BACK]]:
		var mi := t.find_child(w[0], true, false) as MeshInstance3D
		if mi == null or _runs(mi, w[1]) < 0.7:
			return "town water: %s is missing or runs the wrong way" % w[0]
	if t.find_child("TownFallsSpray", true, false) == null:
		return "town water: the falls do not splash"
	var banks := t.get_node("ClayRiver").find_child("NoColRiver", true, false) as MeshInstance3D   # nothing of them stands up through a road's bridge
	for v: Vector3 in banks.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		for b in [[Vector2(32.94, -0.81), Vector2(0.969, -0.246), 6.5], [Vector2(36.4, -41.1), Vector2(1.0, -0.03), 6.0]]:
			var o: Vector2 = Vector2(v.x, v.z) - b[0]
			if absf(o.dot(b[1])) < b[2] and absf(o.cross(b[1])) < 3.4 and v.y > -0.02:
				return "town river: its bank stands %.2f m up through the road at %.1f, %.1f" % [v.y, v.x, v.z]
	return ""


## How well the way a water mesh is drawn to run (run_water.gdshaderinc rw_down: 1 - UV.y) agrees with `way`: 1 the same, -1 backwards.
static func _runs(mi: MeshInstance3D, way: Vector3) -> float:
	var a := mi.mesh.surface_get_arrays(0)
	var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var mx := 0.0
	var my := 0.0
	for i in p.size():
		mx += (1.0 - uv[i].y) / p.size()
		my += p[i].dot(way) / p.size()
	var xy := 0.0
	var xx := 0.0
	var yy := 0.0
	for i in p.size():
		var x := 1.0 - uv[i].y - mx
		var y := p[i].dot(way) - my
		xy += x * y
		xx += x * x
		yy += y * y
	return xy / sqrt(maxf(xx * yy, 1e-9))
