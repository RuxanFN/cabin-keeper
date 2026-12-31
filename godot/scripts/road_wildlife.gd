class_name RoadWildlife
extends Node3D
## Animals that cross the road, a different few each day (DriveSeed): deer, hare, fox, reindeer and, rarely, a moose. Each waits at the
## verge, walks out calmly when the car is about 40 m off, stops mid-road to look at it, and steps aside as it nears. They have no
## colliders (cozy: nothing is ever hit). Never the same animal twice running, not even from one drive to the next.
## Models: assets/models/animals, sculpted by tools/tripo/animals.py.

const KINDS := {   # weight, walk m/s, trot m/s
	"deer": [4, 1.3, 4.2], "hare": [3, 1.2, 4.0], "fox": [3, 1.8, 4.5], "reindeer": [2, 1.3, 3.8], "moose": [1, 1.1, 3.0],
}
const CALLS := {"deer": "deer_snort", "reindeer": "deer_snort", "moose": "moose_grunt", "fox": "fox_yip"}   ## as it stops to look at the car
const SPAWN_AHEAD := 75.0   ## an animal appears at the verge when the car is this far off...
const WALK_AT := 42.0       ## ...starts across at this distance...
const LOOK_AT := 30.0       ## ...stops to look in the road's middle when the car is this close...
const MOVE_ON := 15.0       ## ...and trots off when it is this close
const VERGE := 8.0          ## how far from the centreline it waits and goes

var road: Node3D
var events: Array = []   ## {s, kind, side, state, node, lat, ph, frozen}
var _car_s := 0.0
var _hare_src: Node3D


func setup(road_: Node3D) -> void:
	add_to_group("road_wildlife")
	road = road_
	var rng := DriveSeed.rng("wildlife")
	var last := DriveSeed.last_kind
	var s := rng.randf_range(70.0, 130.0)
	var end: float = road.path_s[-1] - 80.0
	var tries := 0
	while s < end and tries < 200:
		tries += 1
		if abs(s - 232.0) < 28.0 or not _crossable(s):   # the hare beat has its own spot; the bridge and rails are no place
			s += 7.0
			continue
		var pool: Array = KINDS.keys().filter(func(k): return k != last)
		var total := 0.0
		for k in pool:
			total += KINDS[k][0]
		var roll := rng.randf() * total
		var kind: String = pool[0]
		for k in pool:
			roll -= KINDS[k][0]
			if roll <= 0.0:
				kind = k
				break
		events.append({"s": s, "kind": kind, "side": 1.0 if rng.randf() < 0.5 else -1.0, "state": "idle", "node": null, "lat": 0.0, "ph": 0.0, "frozen": false})
		last = kind
		s += rng.randf_range(75.0, 140.0)
	DriveSeed.last_kind = last
	print_verbose("wildlife: ", events.map(func(e): return "%s@%d" % [e.kind, e.s]))


func _crossable(s: float) -> bool:
	var i := clampi(road.path_s.bsearch(s), 1, road.path.size() - 2)
	var right: Vector3 = road.tangent(s).cross(Vector3.UP)
	for sd in [-1.0, 1.0]:
		for ds in [-3.0, 3.0]:
			var g: Vector3 = road.path[i] + right * sd * VERGE + road.tangent(s) * ds
			var mid: Vector3 = road.path[i] + right * sd * 4.5 + road.tangent(s) * ds   # no rail or fence between the road and the verge
			if not road.scatter.walkable(g.x, g.z) or road.scatter.fenced(mid.x, mid.z):
				return false
	return true


## World position of road distance `s` and lateral offset `lat` (right of the direction of travel positive).
func _at(s: float, lat: float) -> Vector3:
	var i := clampi(road.path_s.bsearch(s), 1, road.path.size() - 2)
	var p: Vector3 = road.path[i]
	var g: Vector3 = p + road.tangent(s).cross(Vector3.UP) * lat
	var h: float = road.scatter.probe.height(g.x, g.z)
	g.y = p.y if is_nan(h) else h
	return g


func _spawn(e: Dictionary) -> void:
	var n: Node3D
	var kind: String = e.kind
	if kind == "hare":
		n = Hands.clone_item("Prop_hare")
	else:
		n = Hands.clone_item("Animal_" + kind)
	var u := {"legs": [], "ph": 0.0}
	if kind != "hare":
		var all := n.find_children("*", "Node3D", true, false)
		var pivot := func(k: String):
			var re := RegEx.create_from_string("^%s[._]?\\d*$" % k)
			for o in all:
				if re.search(String(o.name)):
					o.rotation_order = EULER_ORDER_XYZ
					return o
			return null
		u["body"] = pivot.call("Body")
		u["head"] = pivot.call("Head")
		u["tail"] = pivot.call("Tail")
		for k in ["LegFL", "LegFR", "LegBL", "LegBR"]:
			u.legs.append(pivot.call(k))
		u["leg"] = (u.legs[0].position.y + u.legs[2].position.y) / 2.0
	n.set_meta("u", u)
	add_child(n)
	e.node = n
	e.lat = e.side * VERGE
	e.state = "wait"


func far_from(_eye: Vector3) -> float:   ## Paced: with no animal out it only looks who is next
	return 0.0 if events.any(func(e): return e.state not in ["idle", "gone"]) else INF


func _process(dt: float) -> void:
	var cam := get_tree().get_first_node_in_group("chase_cam") as Node3D   # the car coming, not the keeper on foot
	if cam == null or road == null:
		return
	dt = minf(dt, 0.1)
	_car_s = road.progress(cam.global_position) * road.path_s[-1]
	for e in events:
		if e.frozen or e.state == "gone":
			continue
		var ds: float = e.s - _car_s   # metres still to go before the car reaches the animal's spot
		if e.state == "idle":
			if ds < SPAWN_AHEAD and ds > -5.0:
				_spawn(e)
			continue
		var k: Array = KINDS[e.kind]
		var vel := 0.0
		var want: float = -e.side * VERGE   # the far verge
		match e.state:
			"wait":
				if ds < WALK_AT:
					e.state = "walk"
			"walk":
				vel = k[1]
				if absf(e.lat) < 3.2 and ds < LOOK_AT:
					e.state = "look"
					var call: String = CALLS.get(e.kind, "")
					if call != "":
						Sfx.play(call, (e.node as Node3D).global_position + Vector3.UP, 1.0, 1.0, "SFX", 8.0)
				elif absf(e.lat - want) < 0.2:
					e.state = "watch"
			"look":
				if ds < MOVE_ON:
					e.state = "away"
			"away":
				vel = k[2]
				if absf(e.lat - want) < 0.2:
					e.state = "watch"
			"watch":
				if ds < -20.0:
					e.node.queue_free()
					e.node = null
					e.state = "gone"
					continue
		if vel > 0.0:
			e.lat = move_toward(e.lat, want, vel * dt)
		_pose(e, cam.global_position, vel, dt)


## The car's horn at `at`: an animal still waiting at the verge stays there and watches; one on the road trots off it.
func scare(at: Vector3) -> void:
	for e in events:
		if e.node == null or (e.node as Node3D).global_position.distance_to(at) > 70.0:
			continue
		if e.state == "wait":
			e.state = "watch"
		elif e.state in ["walk", "look"]:
			e.state = "away"


## Place and animate one animal: feet on the ground, facing its way (or the car, with its head, when it stops to look).
func _pose(e: Dictionary, cam_pos: Vector3, vel: float, dt: float) -> void:
	var n: Node3D = e.node
	var p := _at(e.s, e.lat)
	var dir: Vector3 = road.tangent(e.s).cross(Vector3.UP) * -e.side   # the way it crosses
	var u: Dictionary = n.get_meta("u")
	var to_cam := cam_pos - p
	to_cam.y = 0
	var face := dir
	var watching: bool = e.state in ["look", "watch", "wait"]
	if watching and e.kind == "hare":
		face = to_cam.normalized()   # a hare sits up and faces you
	var cur: float = n.rotation.y
	var tgt := atan2(face.x, face.z)
	n.rotation.y = lerp_angle(cur, tgt, 1.0 - pow(0.02, dt))
	var hop := 0.0
	if e.kind == "hare":
		u.ph += dt * vel * 3.2
		hop = absf(sin(u.ph * PI)) * 0.2 * (1.0 if vel > 0.0 else 0.0)
	elif u.has("body"):
		var beat := int(u.ph / PI)
		_gait(u, dt, vel)
		if vel > 0.0 and int(u.ph / PI) != beat and e.kind != "fox":
			Sfx.play("hoof", p, 1.0, 1.0, "SFX", 5.0)
		var head: Node3D = u.head
		var look := 0.0
		if watching and to_cam.length() > 0.5:
			look = clampf(angle_difference(n.rotation.y, atan2(to_cam.x, to_cam.z)), -1.1, 1.1)
		head.rotation.y = lerp_angle(head.rotation.y, look, 1.0 - pow(0.01, dt))
		if u.tail:
			(u.tail as Node3D).rotation.z = sin(Time.get_ticks_msec() / 1000.0 * 4.0) * 0.12
	n.position = p + Vector3.UP * hop


## A four-legged walk locked to the animal's speed (porch_visitors.gd quad_gait, without the prints): each leg is planted half its cycle
## while the hip swings the foot back under the body at the body's own speed, so no foot slides, then swings forward.
static func _gait(u: Dictionary, dt: float, vel: float) -> void:
	var amp := smoothstep(0.0, 0.3, vel)
	var f := 0.9 + vel * 0.45
	var leg: float = u.leg
	var sin_a := clampf(vel / (2.0 * f) / (2.0 * leg), 0.0, 0.55)
	var a := asin(sin_a)
	u.ph += dt * TAU * f * (1.0 if vel > 0.0 else 0.0)
	var offs := [0.0, PI, PI + 0.5, 0.5]
	for i in 4:
		var w := atan2(sin(u.ph + offs[i]), cos(u.ph + offs[i]))
		var planted := absf(w) <= PI / 2.0
		var hip := asin(clampf(w / (PI / 2.0) * sin_a, -1.0, 1.0)) if planted else a * cos(w - signf(w) * PI / 2.0) * signf(w)
		var lift := 0.0 if planted else sin((absf(w) - PI / 2.0) * 2.0)
		var l: Node3D = u.legs[i]
		l.rotation.x = hip * amp
		l.scale.y = 1.0 - lift * 0.07 * amp
	var body: Node3D = u.body
	body.position.y = -leg * (1.0 - cos(a)) * 0.5 * amp + absf(cos(u.ph)) * 0.012 * amp
	(u.head as Node3D).rotation.x = sin(u.ph * 2.0) * 0.04 * amp


## For shots: put event `i` mid-road, still, looking at `cam_pos`.
func stage(i: int, cam_pos: Vector3) -> void:
	var e: Dictionary = events[i]
	if e.node == null:
		_spawn(e)
	e.frozen = true
	e.state = "look"
	e.lat = 1.2 * e.side
	_pose(e, cam_pos, 0.0, 1.0)
