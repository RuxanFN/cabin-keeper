extends Node3D
## A guest's car: drives in along the street, slows into a parking bay by the curb and lets its driver out.

signal parked(car: Node3D)

const TOP_SPEED := 9.0
const WHEEL_R := 0.34

@export var from := Vector3(-36, 0, 1.5)
@export var bay := Vector3(0, 0, 2.25)

var _curve := Curve3D.new()
var _d := 0.0
var _done := false
@onready var _wheels: Array = ["WheelFL", "WheelFR", "WheelBL", "WheelBR"].map(func(n): return $Model.find_child(n))


func _ready() -> void:
	# straight along the lane, then a gentle S into the bay
	var turn_in := Vector3(bay.x - 7, 0, from.z)
	_curve.add_point(from, Vector3.ZERO, Vector3(8, 0, 0))
	_curve.add_point(turn_in, Vector3(-3, 0, 0), Vector3(3, 0, 0))
	_curve.add_point(bay, Vector3(-3, 0, 0))
	global_position = from
	look_at(from + Vector3.RIGHT)


func _physics_process(dt: float) -> void:
	if _done:
		return
	var total := _curve.get_baked_length()
	var left := total - _d
	var step := maxf(0.4, TOP_SPEED * clampf(left / 12.0, 0.0, 1.0)) * dt
	_d = minf(total, _d + step)
	global_position = _curve.sample_baked(_d)
	var ahead := _curve.sample_baked(minf(total, _d + 0.6))
	if ahead.distance_to(global_position) > 0.05:
		look_at(ahead)   # the model's front is -Z, which look_at points at the target
	for w in _wheels:
		w.rotate_x(-step / WHEEL_R)
	if _d >= total:
		_done = true
		$HeadlightL.visible = false
		$HeadlightR.visible = false
		parked.emit(self)


func driver_out() -> Vector3:
	return ($Model.find_child("DriverOut") as Node3D).global_position
