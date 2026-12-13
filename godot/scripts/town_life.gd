class_name TownLife
extends Node3D
## The townsfolk of Maplewood Falls (docs/superpowers/specs/2026-12-12-town-life-design.md). town.gd adds it as `Life`.
## For now the base the rest builds on: named places (data/town_places.gd) turned into world positions, and paths
## between them on the town navmesh (town_nav.gd), and `meet` (g.townMet). Clerks are the shops' (town_clerk.gd); regulars
## and the crowd come in later PRs.


func _init() -> void:
	name = "Life"


func check() -> String:
	return CheckTownLife.run(self)


## A place from TownPlaces.PLACES, in world space (it sits in town space, and this node at the town's origin).
func to_world(place: String) -> Vector3:
	return to_global(TownPlaces.PLACES[place].pos)


func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(get_world_3d().navigation_map, from, to, true)


## The keeper met `key` (a TownFolk clerk, later a regular): g.townMet counts nights met, bumped at most once a night
## (g.townMetDay holds the night of the last meeting). Returns the count.
func meet(key: String) -> int:
	var g := GameState.g
	if int(g.townMetDay.get(key, -1)) != int(g.night):
		g.townMetDay[key] = int(g.night)
		g.townMet[key] = int(g.townMet.get(key, 0)) + 1
	return int(g.townMet[key])
