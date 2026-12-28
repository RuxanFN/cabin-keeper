class_name TaxiMeets
extends TownTraffic
## Other cars coming down the mountain road while the taxi takes the keeper up it (taxi.gd; Christian, 2026-12-27): each fades in round a bend well ahead,
## passes in its own lane and is put away behind. They never cost the taxi a second: neither they nor it look out for the other, and nothing else sees them
## (they are not in "road_traffic"). The taxi steps them.

const AT := [0.97, 0.78, 0.58, 0.40]   ## how far up the road from the inn the taxi is, of its whole length, when each sets off
const AHEAD := 125.0          ## m ahead of it they appear
const FROM := 20.0           ## m up the road from the inn their way starts
const BEHIND := 95.0          ## m past it they are put away, out of its mirrors (TaxiView.FAR)
const TOP := 9.0              ## m/s

var road: Node3D
var passed := 0
var closest := INF            ## m between a car's middle and the taxi's, side to side, as they passed (Taxi.check_ride)


func _init() -> void:
	super(CarModel.SCENES.keys().filter(func(k): return k != "taxi"), "taxi")
	name = "Meets"
	manual = true   # nobody but the taxi steps it


func _ready() -> void:
	pass   # not in "road_traffic"


## Down the road from the inn's lane, on its own right.
func lay(road_: Node3D) -> void:
	road = road_
	var pts: Array[Vector3] = []
	for i in road.path.size():
		var p: Vector3 = road.path[i] + road.path_r(i) * GuestCar.KEEP_RIGHT
		if road.path_s[i] > FROM:
			pts.append(to_local(road.to_global(p)))
	var w := {"stops": [], "pts": PackedVector3Array()}
	var even := PackedVector3Array([pts[0]])
	for p in pts:
		while _flat(even[-1], p) > step_m:
			var to := p - even[-1]
			even.append(even[-1] + to * (step_m / Vector2(to.x, to.z).length()))
	var v := PackedFloat32Array()
	v.resize(even.size())
	v.fill(TOP)
	for i in range(4, even.size() - 4):
		var a := even[i] - even[i - 4]
		var b := even[i + 4] - even[i]
		v[i] = clampf(sqrt(Taxi.SIDE / maxf(absf(Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z))) / (4.0 * step_m), 0.0001)), 3.0, TOP)
	_settle(w, even, v, 0, 0)
	ways = {"down": w}


## `up`: how far up the road from the inn the taxi is, m.
func go(dt: float, taxi: Node3D, up: float) -> void:
	for i in AT.size():
		var c: Dictionary = pool[i]
		if not c.get("sent", false) and up < AT[i] * road.path_s[-1]:
			c.sent = true
			_set_off(c, up - AHEAD - FROM, i)
	for c in live():
		_drive(c, dt)
		var gone: float = c.s + FROM - up   # along the road, whatever way it bends
		if gone > 0.0 and not c.met:
			c.met = true
			passed += 1
			closest = minf(closest, absf(taxi.basis.x.dot(c.node.position - taxi.position)))
		if gone > BEHIND:
			_put_away(c)


func clear() -> void:
	for c in live():
		_put_away(c)


func _set_off(c: Dictionary, s: float, i: int) -> void:
	var n: Node3D = c.node
	if n.get_parent() == null:
		add_child(n)
	c.merge({"out": true, "way": "down", "s": maxf(4.0, s), "v": TOP, "fade": 0.0, "met": false, "order": i, "lay": ways.down}, true)
	n.visible = true
	c.engine.play()
	_place(c)
	n.reset_physics_interpolation()


func _look(_c: Dictionary, _w: Dictionary) -> float:
	return INF
