class_name CarChassis
extends RefCounted
## What moves under the keeper's car (blender/car_chassis.py): two live axles on leaf springs and coil-over dampers. Nothing
## here is physics: drive_car._fit_wheels has already put the four hubs where the road holds them, and fit() hangs the rest
## off those. Each axle sits on its two hubs and tilts with them, the leaves bend and the coils squeeze to match, the
## knuckles and tie rod follow the steering, and the propshafts reach from the transfer case to the axles, turning.

const CORNERS := ["FL", "FR", "BL", "BR"]
const FLEX := 0.10              ## m the axle rises for a whole step of the leaves' "flex" shape key
const SPRING_X: Array[float] = [0.405, 0.512]   ## the front and rear springs' distance from the middle
const KINGPIN := 0.10           ## m the front wheels' turning point sits inboard of their middles
const STEER_ARM := 0.15         ## m the tie rod runs behind the kingpins
const FINAL_DRIVE := 3.7        ## propshaft turns per turn of the wheels

var axles: Array[Node3D] = []
var springs: Array[MeshInstance3D] = []
var links: Array[Array] = []    ## [part, the node it points at, its rest basis, rest direction, rest length, stretches]
var _knuckles: Array[Node3D] = []
var _tie: Node3D
var _tie_x := 0.0
var _car: Node3D
var _rest := 0.0                ## the axles' height with the car standing on the flat
var _spin := 0.0


func _init(car: Node3D, model: Node) -> void:
	_car = car
	var part := func(n: String) -> Node3D: return model.find_child(n)
	axles.assign(["AxleF", "AxleR"].map(part))
	_knuckles.assign(["KnuckleFL", "KnuckleFR"].map(part))
	springs.assign(CORNERS.map(func(c): return part.call("Spring" + c)))
	_tie = part.call("TieRod")
	_tie_x = _tie.position.x
	_rest = axles[0].position.y
	for c in CORNERS:
		_link(part.call("Shock" + c), part.call("Shock%sEnd" % c), false)
		_link(part.call("Shock%sLow" % c), part.call("Shock" + c), false)
		_link(part.call("Shock%sCoil" % c), part.call("Shock" + c), true)
	for s in ["ShaftF", "ShaftR"]:
		_link(part.call(s), part.call(s + "End"), true)


func _link(part: Node3D, to: Node3D, stretch: bool) -> void:
	var d := _at(to) - _at(part)
	links.append([part, to, _local(part).basis, d.normalized(), d.length(), stretch])


## A model part's place in the car, whatever it hangs on.
func _local(n: Node3D) -> Transform3D:
	var t := n.transform
	var p := n.get_parent() as Node3D
	while p and p != _car:
		t = p.transform * t
		p = p.get_parent() as Node3D
	return t


func _at(n: Node3D) -> Vector3:
	return _local(n).origin


## Moves it all to four hubs (car-local wheel transforms FL FR BL BR, which it tilts with their axle), for a steering angle
## and how fast the wheels turn (rad/s).
func fit(hubs: Array[Transform3D], steering: float, turning: float, dt: float) -> void:
	for a in 2:
		var l := hubs[a * 2].origin
		var r := hubs[a * 2 + 1].origin
		var roll := atan2(r.y - l.y, r.x - l.x)
		var tilt := Basis(Vector3.BACK, roll)
		axles[a].position.y = (l.y + r.y) / 2.0
		axles[a].basis = tilt
		for k in 2:
			var i := a * 2 + k
			var side := -1.0 if k == 0 else 1.0
			hubs[i].basis = tilt * hubs[i].basis
			if a == 0:   # the wheel swings round its kingpin, not its own middle
				hubs[i].origin += Basis(Vector3.UP, steering) * Vector3(side * KINGPIN, 0, 0) - Vector3(side * KINGPIN, 0, 0)
			springs[i].set_blend_shape_value(0, (axles[a].position.y + sin(roll) * side * SPRING_X[a] - _rest) / FLEX)
	for k in _knuckles:
		k.basis = Basis(Vector3.UP, steering)
	_tie.position.x = _tie_x + sin(steering) * STEER_ARM
	_spin = fposmod(_spin + clampf(turning * FINAL_DRIVE * dt, -1.0, 1.0), TAU)   # past a radian a tick it would seem to turn backwards
	for l in links:
		var part: Node3D = l[0]
		var d := _at(l[1]) - _at(part)
		var b := Basis(Quaternion(l[3], d.normalized())) * (l[2] as Basis)
		if l[5]:
			b = b * Basis.from_scale(Vector3(1, d.length() / l[4], 1))
		if part.name.begins_with("Shaft"):
			b = b * Basis(Vector3.UP, _spin)
		part.basis = _local(part.get_parent()).basis.inverse() * b
