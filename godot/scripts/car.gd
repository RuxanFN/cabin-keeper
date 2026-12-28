extends AnimatableBody3D
## A guest's car: drives in along the street, slows into a parking bay by the curb and lets its driver out.

signal parked(car: Node3D)
signal departed(car: Node3D)   ## after depart(): out of sight at the east end, about to be freed

const TOP_SPEED := 9.0
const WHEEL_R := 0.34

@export var from := Vector3(-36, 0, 0.3)   ## the lane: clear of the parked cars (their sides reach z 1.35)
@export var bay := Vector3(0, 0, 2.25)

var _motor: TrafficMotor
var _curve := Curve3D.new()
var _d := 0.0
var _done := false
var _departing := false
@onready var _wheels: Array = ["WheelFL", "WheelFR", "WheelBL", "WheelBR"].map(func(n): return $Model.find_child(n))


func _ready() -> void:
	for mi in find_children("*", "MeshInstance3D", true, false):
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED   # a moving car baked into SDFGI leaves a dark blot trailing it at night
	# straight along the lane, then a gentle S into the bay
	var turn_in := Vector3(bay.x - 7, 0, from.z)
	_curve.add_point(from, Vector3.ZERO, Vector3(8, 0, 0))
	_curve.add_point(turn_in, Vector3(-3, 0, 0), Vector3(3, 0, 0))
	_curve.add_point(bay, Vector3(-3, 0, 0))
	global_position = from
	look_at(from + Vector3.RIGHT)
	_motor = TrafficMotor.new($Model.kind)
	add_child(_motor)
	_motor.play()


func _physics_process(dt: float) -> void:
	if _done:
		return
	var total := _curve.get_baked_length()
	var left := total - _d
	var step := maxf(0.4, TOP_SPEED * clampf(left / 12.0, 0.0, 1.0)) * dt
	if _departing:
		step = minf(step, (0.4 + _d * 0.5) * dt)   # pulls away from standing
	var speed := step / maxf(dt, 0.00001)
	_motor.rev(speed, TOP_SPEED)
	_motor.volume_db = lerpf(-16.0, -9.0, speed / TOP_SPEED)
	_d = minf(total, _d + step)
	global_position = _curve.sample_baked(_d)
	var ahead := _curve.sample_baked(minf(total, _d + 0.6))
	if ahead.distance_to(global_position) > 0.05:
		look_at(ahead)   # the model's front is -Z, which look_at points at the target
	for w in _wheels:
		w.rotate_x(-step / WHEEL_R)
	if _d >= total:
		_done = true
		_motor.stop()
		if _departing:
			departed.emit(self)
			queue_free()
			return
		$HeadlightL.visible = false
		$HeadlightR.visible = false
		parked.emit(self)


func driver_out() -> Vector3:
	return ($Model.find_child("DriverOut") as Node3D).global_position


## Pull out of the bay, along the lane and away east.
func depart() -> void:
	_curve = Curve3D.new()
	_curve.add_point(global_position, Vector3.ZERO, Vector3(3, 0, 0))
	_curve.add_point(Vector3(global_position.x + 9, 0, from.z), Vector3(-3, 0, 0), Vector3(3, 0, 0))
	_curve.add_point(Vector3(40, 0, from.z), Vector3(-8, 0, 0))
	_d = 0.0
	_done = false
	_departing = true
	_motor.play()
	$HeadlightL.visible = true
	$HeadlightR.visible = true
