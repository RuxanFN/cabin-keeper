class_name DriveMap
extends RefCounted
## The roads as a network, for the car's minimap (hud_minimap.gd) and the routes you plot on the tourist map (tourist_map.gd): every road's line in
## the world and as it is drawn on the map, the ways between them (AStar2D) and the places to go. World places are (x, z).
## The town and the side roads come from data/drive_map.json (tools/bake_drive_map.py); the drive, the village lane and the pass from
## the road's model (mountain_road.gd). `GameState.g.route` is where you are headed: {name, x, z, u, v (the same on the sheet)}, empty for nowhere.

const DATA := "res://data/drive_map.json"
const STEP := 4.0        ## m between the points of a road
const MEET := 4.0        ## m: roads whose points come this near meet
const REACH := 17.0      ## m: a road's end joins the road it stops short of (Maple Lane starts at the street's parking lane)
const ARRIVE := 14.0     ## m from the end of the route
const WIDE := Vector2(1.6, 1.0)   ## the sheet is wider than tall
const NAMES := {"TownHall": "Town Hall", "IceCream": "Ice Cream", "Post": "Post Office", "Records": "Record Shop", "Pets": "Pet Shop", "Fire": "Fire Station",
	"Police": "Police Station", "Music": "Music Shop", "Inn": "Town Inn", "Gas": "Gas Station", "Hardware": "Hardware Store", "Clothing": "Clothing Store", "Burger": "Burgers", "Pizza": "Summit Pies"}

static var _now: DriveMap

var _valley: Transform3D                    ## the road's space: what the sheet is drawn in
var roads: Array[PackedVector2Array] = []   ## in the world
var places: Array = []                      ## {name, at, uv, kind (TownFolk.CLERKS, for its hours)}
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
	var later: String = GameState.g.get("routeTo", "")
	if later != "":   # asked for before the road was in
		GameState.g.erase("routeTo")
		_now._plant(later)
	return _now


## The flag at a place of `places` by its name ("Grocery", "Home", "Police Station"), as a click on the map plants it: over any other flag.
## "" takes it down. Callable from anywhere, also while the road is not in yet: then it stands as soon as it is.
static func route_to(place: String) -> void:
	GameState.g.route = {}
	GameState.g["routeTo"] = place
	of(Engine.get_main_loop() as SceneTree)


func _plant(place: String) -> void:
	for p in places:
		if p.name == place:
			GameState.g.route = flag(p)
			return
	push_error("no such place on the map: " + place)


## `g.route` for a place, or a spot picked on the sheet.
static func flag(p: Dictionary) -> Dictionary:
	return {"name": p.name, "x": p.at.x, "z": p.at.y, "u": p.uv.x, "v": p.uv.y}


## Getting into the car: where you have to go anyway is on the map by itself (drive_car.gd), unless you plotted a way of your own.
static func errand(car: Node3D) -> void:
	var town := TaxiCall.in_town(car.get_parent().get_node_or_null("World"), car.global_position)
	var on: String = GameState.g.get("routeTo", "") + GameState.g.get("route", {}).get("name", "")
	var free: bool = on == "" and (GameState.g.get("route", {}) as Dictionary).is_empty()
	if not town:
		GameState.n.erase("shopped")
		if (free or on == "Home") and not "groceries" in TownFood.pile("togo") and Pantry.due() and TownPlaces.is_open("grocery", NightClock.sky_hour()):
			route_to("Grocery")
	elif (free or on == "Grocery") and GameState.n.get("shopped", false):
		route_to("Home")


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _read(road: Node3D) -> void:
	_valley = road.global_transform
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	var out := func(q): return _flat(road.to_global(Vector3(q[0], 0, q[1])))
	var line := func(P): return PackedVector2Array(P.map(func(p): return _flat(road.to_global(p))))
	var lane := range(int(DriveLane.Z0) + 4, int(DriveLane.Z1), 2).map(func(z): return out.call([DriveLane.cx(z), z]))   # from the truck's bay, round the pines; the road's own line starts where it ends
	_lay(PackedVector2Array(lane) + line.call(Array(road.path)))
	_lay(line.call(Array(road.lane_path)))
	_lay(line.call(Array(road.pass_path)))
	for k in d.spurs:
		_lay(PackedVector2Array(d.spurs[k].map(out)))
	var town: Transform3D = road.global_transform * road.town_at
	var there := func(q): return _flat(town * Vector3(q[0], 0, q[1]))
	for P in d.town:
		_add(PackedVector2Array(P.map(there)))
	_join()
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/town_layout.json"))
	for key in plan.place:
		if key not in ["ForSale", "SquareTree"]:
			_place(NAMES.get(key, key), there.call([plan.place[key].x, plan.place[key].z]))
			places[-1].kind = key.to_lower()
	_place("Home", out.call([0, 0]))
	var lots := {"mine": "Crystal Mine", "syrup": "Syrup Mill", "carnival": "Carnival", "balloons": "Balloon Field", "ski": "Ski Hill"}
	for key: String in lots:
		_place(lots[key], out.call([MapSites.at(key).x, MapSites.at(key).y]))
	_place("Fishing Village", line.call([road.lane_path[-1]])[0], out.call([114, 166]))
	_place("High Pass", line.call([road.pass_path[-1]])[0], out.call([-181, 294]))
	_place("Husky Kennel", out.call([SledTrails.YARD.x - 8.0, SledTrails.YARD.y]))
	_place("Lookout", out.call([37, 184]))
	_place("Lookout Tower", out.call([-188, 337]))
	_place("Farm", out.call([105, 447]))
	_place("Lake", out.call([80, 166]))
	var run: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SledRun.COURSE))   # its sign by the main road is where you get on
	for q in [[run.sign[0], run.sign[2]], [run.x[-1], run.z[-1]]]:
		_place("Sled Run", out.call([run.sign[0], run.sign[2]]), out.call(q))
	for q in [["Waterfall", d.river[0]], ["Pond", [55, 30.5]], ["Town Square", [plan.place.SquareTree.x, plan.place.SquareTree.z]], ["Station", [Station.AT.origin.x, Station.AT.origin.z]]]:
		_place(q[0], there.call(q[1]))


## Where a spot in the world is on the sheet.
func sheet(at: Vector2) -> Vector2:
	return TouristMap.place(_flat(_valley.affine_inverse() * Vector3(at.x, 0, at.y)))


## `seen`: where it stands, if that is not where you drive to.
func _place(name: String, at: Vector2, seen := Vector2.INF) -> void:
	places.append({"name": name, "kind": "", "at": at, "uv": sheet(at if seen == Vector2.INF else seen)})


## A road cut evenly, start to end.
func _lay(way: PackedVector2Array) -> void:
	var n := maxi(1, roundi(length(way) / STEP))
	var P := PackedVector2Array()
	for i in n + 1:
		P.append(_along(way, float(i) / n))
	_add(P)


static func _along(P: PackedVector2Array, t: float) -> Vector2:
	var j := t * (P.size() - 1)
	return P[int(j)].lerp(P[mini(int(j) + 1, P.size() - 1)], j - int(j))


func _add(P: PackedVector2Array) -> void:
	var first := _uv.size()
	var near := Array(P).map(func(p): return net.get_closest_point(p))   # of the roads before this one, -1 for the first
	roads.append(P)
	for p in P:
		_uv.append(sheet(p))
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


## Plants the flag at a place (one of `places`, or what `pick` gave).
static func head_for(p: Dictionary) -> void:
	GameState.g.route = flag(p)


## The place called that; {} for none.
func named(name: String) -> Dictionary:
	for p in places:
		if p.name == name:
			return p
	return {}


## What is under a spot on the sheet: {name, at, uv}. A place by its picture or its printed name; else the road there, or the very spot, with no name.
func pick(uv: Vector2) -> Dictionary:
	for p in places:
		var label := label_of(p.name)
		if absf(uv.x - label.x) < 0.004 + 0.0046 * p.name.length() and absf(uv.y - label.y - 0.007) < 0.02:
			return p
	var best := {}
	var near := 0.024
	for p in places:
		var far: float = ((p.uv - uv) * WIDE).length()
		if far < near:
			near = far
			best = p
	if not best.is_empty():
		return best
	near = 0.012
	for i in _uv.size():
		var far := ((_uv[i] - uv) * WIDE).length()
		if far < near:
			near = far
			best = {"name": "", "at": net.get_point_position(i), "uv": _uv[i]}
	return best if not best.is_empty() else {"name": "", "at": _flat(_valley * Vector3(TouristMap.ground(uv).x, 0, TouristMap.ground(uv).y)), "uv": uv}


## The middle of a place's name as it is printed on the sheet; nowhere for one without.
static func label_of(name: String) -> Vector2:
	var at: Array = TouristMap.data().names.get(name, [INF, INF])
	return Vector2(at[0], at[1])
