class_name DriveMap
extends RefCounted
## The roads as a network, for the car's minimap (hud_minimap.gd) and the routes you plot on the tourist map (tourist_map.gd): every road's line in
## the world and as it is drawn on the map, the ways between them (AStar2D) and the places to go. World places are (x, z).
## The town and the side roads come from data/drive_map.json (tools/bake_drive_map.py); the drive, the village lane and the pass from
## the road's model (mountain_road.gd). `GameState.g.route` is where you are headed: {name, x, z}, empty for nowhere.

const DATA := "res://data/drive_map.json"
const STEP := 4.0        ## m between the points of a road
const MEET := 4.0        ## m: roads whose points come this near meet
const REACH := 17.0      ## m: a road's end joins the road it stops short of (Maple Lane starts at the street's parking lane)
const ARRIVE := 14.0     ## m from the end of the route
const NAMES := {"TownHall": "Town Hall", "IceCream": "Ice Cream", "Post": "Post Office", "Records": "Record Shop", "Pets": "Pet Shop", "Fire": "Fire Station",
	"Police": "Police Station", "Music": "Music Shop", "Inn": "Town Inn", "Gas": "Gas Station", "Hardware": "Hardware Store", "Clothing": "Clothing Store", "Burger": "Burgers", "Pizza": "Summit Pies"}

static var _now: DriveMap

var roads: Array[PackedVector2Array] = []   ## in the world
var places: Array = []                      ## {name, at, uv}
var net := AStar2D.new()
var _uv := PackedVector2Array()             ## per point of `net`: where it is drawn on the map's sheet, 0..1


## The one of this world; null until its road is in.
static func of(tree: SceneTree) -> DriveMap:
	var w := tree.current_scene.get_node_or_null("World") if tree.current_scene else null
	var road: Node3D = w.road if w else null
	if road == null or not road.is_inside_tree() or road.path.is_empty():
		return null
	if _now == null:
		_now = DriveMap.new()
		_now._read(road)
	return _now


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _read(road: Node3D) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TouristMap.ART + "tourist_map.json"))
	var out := func(q): return _flat(road.to_global(Vector3(q[0], 0, q[1])))
	var line := func(P): return PackedVector2Array(P.map(func(p): return _flat(road.to_global(p))))
	var lane := range(int(DriveLane.Z0) + 4, int(DriveLane.Z1), 2).map(func(z): return out.call([DriveLane.cx(z), z]))   # from the truck's bay, round the pines; the road's own line starts where it ends
	for s in TouristMap.stretches(road, m):
		_lay(PackedVector2Array(lane + s[0].map(_flat)), s[1])
		lane = []
	_lay(line.call(road.lane_path), m.village)
	_lay(line.call(road.pass_path), m["pass"])
	for k in d.spurs:
		_lay(PackedVector2Array(d.spurs[k].map(out)), m[k])
	# the town: drawn to scale, so two of its known points give the rest
	var town: Transform3D = road.global_transform * road.town_at
	var lo: Array = m.town[0]
	var hi: Array = m.town[0]
	var top: Array = m.town[0]
	var foot: Array = m.town[0]
	for q in m.town:
		lo = q if q[0] < lo[0] else lo
		hi = q if q[0] > hi[0] else hi
		top = q if q[1] < top[1] else top
		foot = q if q[1] > foot[1] else foot
	var k := Vector2((hi[2] - lo[2]) / (hi[0] - lo[0]), (foot[3] - top[3]) / (foot[1] - top[1]))
	var sheet := func(x: float, z: float): return Vector2(lo[2] + (x - lo[0]) * k.x, lo[3] + (z - lo[1]) * k.y)
	var there := func(q): return _flat(town * Vector3(q[0], 0, q[1]))
	for P in d.town:
		_add(PackedVector2Array(P.map(there)), PackedVector2Array(P.map(func(q): return sheet.call(q[0], q[1]))))
	_join()
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/town_layout.json"))
	for key in m.places:
		var s: Dictionary = plan.place[key]
		var at: Vector2 = there.call([s.x, s.z])
		_place(NAMES.get(key, key), at, sheet.call(s.x, s.z))
	_place("Home", out.call([0, 0]), TouristMap._uv(m.home))
	var lots := {"mine": "Crystal Mine", "syrup": "Syrup Mill", "carnival": "Carnival", "balloons": "Balloon Field", "ski": "Ski Hill"}
	for key: String in lots:
		var q := MapSites.at(key)
		_place(lots[key], out.call([q.x, q.y]), TouristMap._uv(m.lots[key]))
	_place("Fishing Village", _flat(road.to_global(road.lane_path[-1])), TouristMap._uv(m.village[-1]))
	_place("High Pass", _flat(road.to_global(road.pass_path[-1])), TouristMap._uv(m["pass"][-1]))
	_place("Station", there.call([Station.AT.origin.x, Station.AT.origin.z]), sheet.call(Station.AT.origin.x, Station.AT.origin.z))


func _place(name: String, at: Vector2, uv: Vector2) -> void:
	places.append({"name": name, "at": at, "uv": uv})


## A road whose line on the sheet has its own points: both cut evenly, start to end.
func _lay(way: PackedVector2Array, sheet: Array) -> void:
	var s := 0.0
	for i in way.size() - 1:
		s += way[i].distance_to(way[i + 1])
	var n := maxi(1, roundi(s / STEP))
	var P := PackedVector2Array()
	var U := PackedVector2Array()
	for i in n + 1:
		var t := float(i) / n
		P.append(_along(way, t))
		var j := t * (sheet.size() - 1)
		U.append(TouristMap._uv(sheet[int(j)]).lerp(TouristMap._uv(sheet[mini(int(j) + 1, sheet.size() - 1)]), j - int(j)))
	_add(P, U)


static func _along(P: PackedVector2Array, t: float) -> Vector2:
	var j := t * (P.size() - 1)
	return P[int(j)].lerp(P[mini(int(j) + 1, P.size() - 1)], j - int(j))


func _add(P: PackedVector2Array, U: PackedVector2Array) -> void:
	var first := _uv.size()
	var near := Array(P).map(func(p): return net.get_closest_point(p))   # of the roads before this one, -1 for the first
	roads.append(P)
	_uv.append_array(U)
	for i in P.size():
		net.add_point(first + i, P[i])
		if i > 0:
			net.connect_points(first + i, first + i - 1)
		if near[i] >= 0 and net.get_point_position(near[i]).distance_to(P[i]) < MEET:
			net.connect_points(first + i, near[i])


## Each road's two ends, to the nearest point of any other road.
func _join() -> void:
	var first := 0
	for P in roads:
		for i in P.size():
			net.set_point_disabled(first + i, true)
		for id: int in [first, first + P.size() - 1]:
			var at := net.get_point_position(id)
			var near := net.get_closest_point(at)
			if net.get_point_position(near).distance_to(at) < REACH:
				net.connect_points(id, near)
		for i in P.size():
			net.set_point_disabled(first + i, false)
		first += P.size()


# ---------------------------------------------------------------- the way there

## The roads from one place to another, in the world. It starts where you are, and never sends you back to a point just behind you.
func way(from: Vector2, to: Vector2) -> PackedVector2Array:
	var P := net.get_point_path(net.get_closest_point(from), net.get_closest_point(to))
	while P.size() > 1 and Geometry2D.get_closest_point_to_segment(from, P[0], P[1]) != P[0]:
		P.remove_at(0)
	P.insert(0, from)
	return P


## The same on the sheet, from the road nearest `from`.
func way_drawn(from: Vector2, to: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for id in net.get_id_path(net.get_closest_point(from), net.get_closest_point(to)):
		out.append(_uv[id])
	return out


static func length(P: PackedVector2Array) -> float:
	var s := 0.0
	for i in P.size() - 1:
		s += P[i].distance_to(P[i + 1])
	return s


## Where a place picked before is drawn.
func spot(at: Vector2) -> Vector2:
	for p in places:
		if p.at.distance_to(at) < 1.0:
			return p.uv
	return _uv[net.get_closest_point(at)]


## What is under a spot on the sheet: a place by name, or else the road there. {} far from both.
func pick(uv: Vector2) -> Dictionary:
	var k := Vector2(1.6, 1.0)   # the sheet is wider than tall
	var best := {}
	var near := 0.045
	for p in places:
		var far: float = ((p.uv - uv) * k).length()
		if far < near:
			near = far
			best = p
	if not best.is_empty():
		return best
	near = 0.06
	for i in _uv.size():
		var far := ((_uv[i] - uv) * k).length()
		if far < near:
			near = far
			best = {"name": "", "at": net.get_point_position(i), "uv": _uv[i]}
	return best
