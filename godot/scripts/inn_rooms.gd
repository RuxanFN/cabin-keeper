class_name InnRooms
extends RefCounted
## --check: the keeper can reach every part of the inn from the porch (a path on the navmesh baked from the colliders),
## and every Usable inside it has walkable floor within its radius. Points are in the inn's own space (1.0 coordinates).

const SPOTS := {
	"porch": Vector3(2, 0, 4.4), "entry": Vector3(2, 0, 2.0), "hearth": Vector3(0.4, 0, -1.5),
	"armchair": Vector3(0.4, 0, -0.7), "bed": Vector3(2.4, 0, 0.55), "dining": Vector3(-1.3, 0, 1.3),
	"pantry": Vector3(-2.2, 0, -1.8), "counter": Vector3(-2.9, 0, -1.8), "nook": Vector3(-2.7, 0, 0.3), "chest": Vector3(0.4, 0, 2.1),
	"woodpile": Vector3(-2.5, 0, 4.1), "block": Vector3(0.9, 0, 7.4), "shovel": Vector3(2.95, 0, 4.2),
}


## "" when all is well, else what failed.
static func check(inn: Node3D, map: RID) -> String:
	var from: Vector3 = inn.to_global(SPOTS["porch"])
	for k in SPOTS:
		var to: Vector3 = inn.to_global(SPOTS[k])
		var path := NavigationServer3D.map_get_path(map, from, to, true)
		if path.is_empty() or path[path.size() - 1].distance_to(to) > 0.6:
			return "the keeper cannot walk from the porch to the %s (path ends %s)" % [k, path[path.size() - 1] if path.size() else "nowhere"]
	for u in inn.find_children("*", "Usable", true, false):
		if TunnelWay.inside(inn.to_local(u.global_position)):
			continue   # no path is baked underground: check_tunnel.gd walks there
		var near := NavigationServer3D.map_get_closest_point(map, u.global_position)
		if Vector2(near.x, near.z).distance_to(Vector2(u.global_position.x, u.global_position.z)) > u.radius:
			return "a Usable at %s is out of reach (nearest floor %s, radius %.1f)" % [u.global_position, near, u.radius]
	return ""
