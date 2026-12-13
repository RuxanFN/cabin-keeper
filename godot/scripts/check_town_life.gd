class_name CheckTownLife
## `--inn --check` (world.gd, after the gas station): the town's life base. Every named place (data/town_places.gd) sits
## on the baked town navmesh and can be walked to from the square, and the opening hours hold (shops to midnight, the
## diner to 2 AM, the gas station all night). Returns "" or why it failed. A place off the mesh usually means a stale
## bake: `godot_console --headless --path godot -- --inn --bake-town-nav`.


static func run(life: TownLife) -> String:
	if TownPlaces.PLACES.is_empty():
		return "town life: no places"
	var map := life.get_world_3d().navigation_map
	var sq := life.to_world("square")
	var bad: Array[String] = []   # every bad place at once, with the nearest mesh point in town space: one fix pass after a rebake
	for name in TownPlaces.PLACES:
		var at := life.to_world(name)
		var near := NavigationServer3D.map_get_closest_point(map, at)
		if near.distance_to(at) > 0.3:
			bad.append("%s is %.2f m off the navmesh (nearest %s)" % [name, near.distance_to(at), life.to_local(near)])
			continue
		if TownPlaces.PLACES[name].get("island", false):
			continue   # on the mesh but walled off on purpose (town_places.gd: the post office's and gas station's clerks)
		var p := life.path(sq, at)
		if p.is_empty() or p[p.size() - 1].distance_to(at) > 0.5:
			bad.append("no path from the square to %s (%s)" % [name, "none" if p.is_empty() else "ends %.1f m short" % p[p.size() - 1].distance_to(at)])
	if not bad.is_empty():
		return "town life (rebake: --inn --bake-town-nav, or move the place): " + "; ".join(bad)
	for c in [["bakery", 23.5, true], ["bakery", 24.5, false], ["diner", 25.5, true], ["diner", 26.5, false], ["gas", 29.0, true]]:
		if TownPlaces.is_open(c[0], c[1]) != c[2]:
			return "town life: is_open(%s, %.1f) should be %s" % c
	return ""
