class_name MapSites
## The places outside town that stand on their own levelled lots: data/map_sites.json, the same file build_road.py cuts the ground from.

static var _all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_sites.json")).sites


## The middle of a lot (world x, z) and its level part's radius.
static func at(key: String) -> Vector2:
	return Vector2(_all[key].x, _all[key].z)


static func radius(key: String) -> float:
	return _all[key].r


## Metres from the nearest lot's edge, negative on it.
static func near(x: float, z: float) -> float:
	var best := INF
	for key: String in _all:
		best = minf(best, Vector2(x, z).distance_to(at(key)) - radius(key))
	return best
