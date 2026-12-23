class_name CheckFalls
## `-- --road --check`: Maplewood Falls and its water hang together (Christian, 2026-12-22). The mountain and its falls stand, one river runs
## down to the spring behind the town, the other to the lip over the fishing village, the second falls clear the footbridge under them, the
## village is all clay, and leaves lie on the snow. Returns "" or what is wrong.

const SPRING := Vector3(188.0, 15.15, 615.0)     ## falls_course.py TOWN_SPRING
const LIP := Vector3(147.22, 13.2, 138.84)        ## its V_LIP: 72.5 m out from the lake at bearing V_ANG
const UNDER := Vector3(138.6, 0.0, 142.3)        ## the middle of the footbridge under the falls (63.2 m out)


static func wrong(road: Node3D) -> String:
	var vista := road.get_node("Vista")
	var mesh := {}
	for n in ["FallsMount", "FallsWaterHi", "FallsWaterLo", "FallsPool", "FallsRiverTown", "FallsRiverVillage", "VCliff", "VFallsWater", "VPool", "VRiver", "VRiverWater", "VLake", "VBowl"]:
		var mi := vista.find_child(n, true, false) as MeshInstance3D
		if mi == null or mi.mesh == null:
			return "falls: no %s" % n
		mesh[n] = mi
	for pair in [["FallsRiverTown", SPRING], ["FallsRiverVillage", LIP]]:
		var near := INF
		for v: Vector3 in mesh[pair[0]].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			near = minf(near, v.distance_to(pair[1]))
		if near > 1.0:
			return "falls: %s ends %.1f m short of where it should run to" % [pair[0], near]
	var space := road.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(road.to_global(UNDER + Vector3.UP * 2.0), road.to_global(UNDER + Vector3.DOWN * 22.0)))
	if hit.is_empty() or not String(hit.collider.name).begins_with("V_fallsbridge"):
		return "falls: no footbridge under the second falls (hit %s)" % ("nothing" if hit.is_empty() else String(hit.collider.name))
	var deck: float = road.to_local(hit.position).y
	var out := Vector2(UNDER.x - road.VALLEY.x, UNDER.z - road.VALLEY.z).normalized()
	for v: Vector3 in mesh["VFallsWater"].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var along := Vector2(v.x - road.VALLEY.x, v.z - road.VALLEY.z).dot(out)
		if v.y < deck + 2.1 and along > 62.2:
			return "falls: the water comes down on the footbridge (%.1f m out, %.1f m over the deck)" % [along, v.y - deck]
	for kind: String in road.props_at:
		if kind.begins_with("v") and not kind.begins_with("vmaple") and not kind.begins_with("vlitter") and vista.find_child("V_" + kind.trim_prefix("v").trim_prefix("x") + "Clay", true, false) == null:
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
