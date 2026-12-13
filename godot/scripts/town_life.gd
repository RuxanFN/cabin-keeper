class_name TownLife
extends Node3D
## The townsfolk of Maplewood Falls (docs/superpowers/specs/2026-12-12-town-life-design.md). town.gd adds it as `Life`.
## For now the base the rest builds on: named places (data/town_places.gd) turned into world positions, and paths
## between them on the town navmesh (town_nav.gd). Clerks, regulars and the crowd come in later PRs.


func _init() -> void:
	name = "Life"


func check() -> String:
	return CheckTownLife.run(self)


## A place from TownPlaces.PLACES, in world space (it sits in town space, and this node at the town's origin).
func to_world(place: String) -> Vector3:
	return to_global(TownPlaces.PLACES[place].pos)


func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(get_world_3d().navigation_map, from, to, true)
