extends Node3D
## The mountain road: plants the 1.0 pines where the model's TreeAt_* empties are, parks the car at ParkStart and
## puts the keeper beside it. Flags after `--`: `--check` (drive it end to end headless, exit 0/1), `--no-steer`
## (with --check: don't steer, so the check must fail), `--shots <dir>` (screenshots while an autopilot drives).

const TREES := preload("res://assets/models/trees.gltf")
const CHECK_SECONDS := 70.0     ## the whole road at ~9 m/s takes about 35 s; this is the time limit
const ROAD_HALF := 3.4          ## the car's centre must stay this close to the centreline
const LOOK_AHEAD := 7.0

var args := OS.get_cmdline_user_args()
var path: Array[Vector3] = []   ## the centreline, every 2 m, from the model's RoadPt_* empties
var path_s: Array[float] = []   ## distance along it
var park_start: Vector3
var park_end: Vector3
var autopilot := false
var _t := 0.0
var _drive_from := 0.0
var _worst_lat := 0.0
var _worst_up := 1.0
var _top := 0.0
var _wrote_leave := false
var _tripped := false
@onready var car: VehicleBody3D = $Car
@onready var player: CharacterBody3D = $Player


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
	_plant_trees()
	var from_town := GameState.trip_from == "town" or "--from-town" in args
	GameState.trip_from = ""
	var spot := park_end if from_town else park_start
	var ahead := _tangent(path_s[0] + 9.0) * (-1.0 if from_town else 1.0)   # coming back from town the car faces up the mountain
	car.global_transform = Transform3D(Basis.looking_at(ahead), spot + Vector3.UP * 0.35)
	var right := ahead.cross(Vector3.UP)
	player.global_position = spot - right * 2.6 + ahead * 2.5 + Vector3.UP * 0.1
	player.look_at_from_position(player.global_position, Vector3(car.global_position.x, player.global_position.y, car.global_position.z), Vector3.UP)
	car.trip_to = "town"
	car.trip_at = park_end
	car.trip.connect(func(_dest): GameState.travel("res://scenes/main.tscn", "road"))
	if "--check" in args:
		Engine.time_scale = 4.0   # headless runs real time otherwise; 4 physics ticks a frame, same steps
	if "--check" in args or "--shots" in args:
		autopilot = true
		_drive_from = 2.5 if "--shots" in args else 0.0
		car.interact(player)   # in the real game this is E near the car
		Input.action_press("forward")
	if "--shots" in args:
		var shots: Node = load("res://tools/shots.gd").new()
		shots.dir = args[args.find("--shots") + 1]
		shots.shots = _shot_list()
		add_child(shots)


func _tangent(s: float) -> Vector3:
	var i := clampi(path_s.bsearch(s), 1, path.size() - 2)
	var t := path[i + 1] - path[i - 1]
	t.y = 0
	return t.normalized()


## Plant Tree_pine1..4 (the 1.0 models) at the TreeAt_<kind>_<n> empties: one MultiMesh per kind, a trunk collider near the road.
func _plant_trees() -> void:
	var src := TREES.instantiate()
	var spots := {1: [], 2: [], 3: [], 4: []}
	for n in $Ground/Road.find_children("TreeAt_*", "Node3D", true, false):
		spots[int(String(n.name).split("_")[1])].append(n.global_transform)
	for kind in spots:
		var mesh: Mesh = src.find_child("Tree_pine%dMesh" % kind).mesh
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = spots[kind].size()
		for i in spots[kind].size():
			mm.set_instance_transform(i, spots[kind][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		$Trees.add_child(mi)
		for xf in spots[kind]:
			if _dist_to_path(xf.origin) < 14.0:
				var body := StaticBody3D.new()
				var shape := CollisionShape3D.new()
				var cyl := CylinderShape3D.new()
				cyl.radius = 0.4
				cyl.height = 4.0
				shape.shape = cyl
				body.add_child(shape)
				body.position = xf.origin + Vector3.UP * 2.0
				$Trees.add_child(body)
	src.free()


func _dist_to_path(p: Vector3) -> float:
	var best := INF
	for q in path:
		best = minf(best, Vector2(p.x - q.x, p.z - q.z).length())
	return best


## index of the centreline point nearest the car (searched from a hint, so a hairpin never snaps to the wrong stretch)
var _near := 0

func _nearest(p: Vector3) -> int:
	var best := INF
	for i in range(maxi(0, _near - 6), mini(path.size(), _near + 25)):
		var d := Vector2(p.x - path[i].x, p.z - path[i].z).length()
		if d < best:
			best = d
			_near = i
	return _near


func _physics_process(dt: float) -> void:
	_t += dt
	if not autopilot:
		return
	if _t < _drive_from:
		Input.action_release("forward")
		Input.action_press("back")
		return
	var i := _nearest(car.global_position)
	var s := path_s[i]
	var total: float = path_s[-1]
	var to_end := car.global_position.distance_to(park_end)
	var v: float = car.forward_speed()
	Input.action_release("forward")
	Input.action_release("back")
	if to_end < 6.0:
		if v > 0.6:
			Input.action_press("back")   # stop in the bay
	elif s > total - 50.0 and v > 3.0:
		Input.action_press("back")      # roll in slowly
	elif s <= total - 50.0 or v < 2.5:
		Input.action_press("forward")
	# pull out of the bay, follow the road, and slide into the far bay (lateral offset = the bay's distance from the centreline)
	var bay_lat := Vector2(park_start.x - path[int(9 / 2.0)].x, park_start.z - path[int(9 / 2.0)].z).length()
	var lat := bay_lat * (1.0 - smoothstep(6.0, 34.0, s) + smoothstep(total - 38.0, total - 12.0, s))
	var j := mini(path.size() - 1, i + int(LOOK_AHEAD / 2.0))
	var tang := _tangent(path_s[j])
	var aim := path[j] + tang.cross(Vector3.UP) * lat
	var local := car.global_transform.affine_inverse() * aim
	var ang := atan2(local.x, -local.z)
	Input.action_release("left")
	Input.action_release("right")
	if not "--no-steer" in args:
		Input.action_press("right" if ang > 0.0 else "left", clampf(absf(ang) / 0.5, 0.0, 1.0))
	if "--check" in args:
		_judge(i, s, total)


func _judge(i: int, s: float, total: float) -> void:
	var p := car.global_position
	var lat := Vector2(p.x - path[i].x, p.z - path[i].z).length()
	_worst_lat = maxf(_worst_lat, lat)
	_worst_up = minf(_worst_up, car.global_basis.y.dot(Vector3.UP))
	_top = maxf(_top, car.linear_velocity.length())
	if not _wrote_leave and p.distance_to(park_start) > 6.0:
		_wrote_leave = true
		print("car left the start spot at %.1f s" % _t)
	var limit := ROAD_HALF if s > 36.0 and s < total - 36.0 else ROAD_HALF + 3.0   # the pull-ins at both ends are wider
	if lat > limit:
		_fail("the car left the road (%.1f m from the centreline at %.0f m along, %.1f s)" % [lat, s, _t])
	elif _worst_up < 0.5:
		_fail("the car tipped over at %.0f m along (up %.2f)" % [s, _worst_up])
	elif _t > CHECK_SECONDS:
		_fail("the car did not stop in the far bay within %.0f s (at %.0f of %.0f m, %.1f m from the bay, %.1f m/s)" % [CHECK_SECONDS, s, total, p.distance_to(park_end), car.linear_velocity.length()])
	elif _tripped:
		return
	elif p.distance_to(park_end) < 3.5 and car.linear_velocity.length() < 1.0:
		# parked: the keeper can get out, then back in and on to town (the town scene prints the final CHECK OK)
		var out := Vector3.INF
		car.get_out()
		out = player.global_position
		if out.distance_to(p) > 3.0 or car.driving:
			_fail("getting out of the car put the keeper %.1f m away" % out.distance_to(p))
		print("road ok: reached the far spot in %.1f s, worst %.1f m off the centreline, top %.1f m/s (%.0f km/h), tilt %.2f" % [_t, _worst_lat, _top, _top * 3.6, _worst_up])
		autopilot = false
		_tripped = true
		car.interact(player)
		if not car.trip_ready():
			_fail("F should drive on to town from the far bay")
		else:
			car.trip.emit(car.trip_to)
			get_tree().create_timer(10.0).timeout.connect(_fail.bind("the drive on to town never happened"))


func _fail(why: String) -> void:
	push_error("CHECK FAILED: " + why)
	get_tree().quit(1)
	set_physics_process(false)


## Shots while the autopilot drives. Static ones come first (the car is parked until 2.5 s), the chase ones follow.
func _shot_list() -> Array:
	var a := _tangent(9.0)
	var r := a.cross(Vector3.UP)
	var rail_i := 100   # about 200 m along: the second guardrail stretch
	var mid := path[rail_i]
	var rt := _tangent(path_s[rail_i])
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
	]

