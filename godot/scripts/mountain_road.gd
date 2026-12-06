extends Node3D
## The mountain road, a zone of the seamless world (world.gd streams it in beside the mountain inn). The model is built in the
## inn's own space (build_road.py), so it needs no transform. This plants the 1.0 pines where the model's TreeAt_* empties
## are and reads the centreline (RoadPt_*), the two bays and where the town goes (TownAt) for the world and its autopilot.

var zone := false               ## set by world.gd; the road is never run on its own any more
var path: Array[Vector3] = []   ## the centreline, every 2 m, from the model's RoadPt_* empties
var path_s: Array[float] = []   ## distance along it
var park_start: Vector3
var park_end: Vector3
var town_at: Transform3D        ## the town street's transform (main.tscn), at the road's end


func _ready() -> void:
	var pts := []
	for n in $Ground/Road.find_children("RoadPt_*", "Node3D", true, false):
		pts.append(n)
	pts.sort_custom(func(a, b): return a.name.naturalnocasecmp_to(b.name) < 0)
	var s := 0.0
	for i in pts.size():
		path.append(pts[i].global_position)
		if i > 0:
			s += pts[i].global_position.distance_to(pts[i - 1].global_position)
		path_s.append(s)
	park_start = $Ground/Road.find_child("ParkStart").global_position
	park_end = $Ground/Road.find_child("ParkEnd").global_position
	var t: Node3D = $Ground/Road.find_child("TownAt")
	town_at = Transform3D(Basis(Vector3.UP, t.global_rotation.y), t.global_position)
	_plant_trees()


func tangent(s: float) -> Vector3:
	var i := clampi(path_s.bsearch(s), 1, path.size() - 2)
	var t := path[i + 1] - path[i - 1]
	t.y = 0
	return t.normalized()


## How far along the road the point nearest `p` is, 0 at the inn's end and 1 at the town's.
func progress(p: Vector3) -> float:
	var best := INF
	var bi := 0
	for i in path.size():
		var d := Vector2(p.x - path[i].x, p.z - path[i].z).length_squared()
		if d < best:
			best = d
			bi = i
	return path_s[bi] / path_s[-1]


## Plant Tree_pine1..4 at the TreeAt_<kind>_<n> empties, with a trunk collider near the road.
func _plant_trees() -> void:
	var spots := {1: [], 2: [], 3: [], 4: []}
	for n in $Ground/Road.find_children("TreeAt_*", "Node3D", true, false):
		spots[int(String(n.name).split("_")[1])].append(n.global_transform)
	Pines.plant($Trees, spots, func(xf): return _dist_to_path(xf.origin) < 60.0)


func _dist_to_path(p: Vector3) -> float:
	var best := INF
	for q in path:
		best = minf(best, Vector2(p.x - q.x, p.z - q.z).length())
	return best


## Shots while the autopilot drives (`-- --road --shots <dir>`). Static ones first (the car is parked until 2.5 s), then the chase ones.
func shot_list() -> Array:
	var a := tangent(9.0)
	var r := a.cross(Vector3.UP)
	var rail_i := 100   # about 200 m along: the second guardrail stretch
	var mid := path[rail_i]
	var rt := tangent(path_s[rail_i])
	var rr := rt.cross(Vector3.UP)
	return [
		["parked.png", park_start + r * 1.5 + a * 7 + Vector3.UP * 1.5, park_start + Vector3.UP * 0.8, 0.5],
		["bay.png", park_start - r * 4 - a * 6 + Vector3.UP * 2.4, park_start + a * 4 + Vector3.UP * 0.5, 1.0],
		["wheels.png", park_start - r * 3.6 - a * 0.5 + Vector3.UP * 0.7, park_start + a * 0.8 + Vector3.UP * 0.45, 1.2],
		["rail.png", mid - rr * 2.0 - rt * 7 + Vector3.UP * 1.8, mid + rt * 5 - rr * 3.4, 1.5],
		["road.png", path[40] + Vector3(10, 22, 10), path[56], 2.0],
		["chase_early.png", null, null, 6.0],
		["chase_bend.png", null, null, 18.0],
		["chase_far.png", null, null, 30.0],
		["chase_town.png", null, null, 34.0],
		["town_from_road.png", path[-8] + Vector3.UP * 6.0 - tangent(path_s[-1]) * 6.0, town_at.origin + Vector3.UP, 36.0],
	]
