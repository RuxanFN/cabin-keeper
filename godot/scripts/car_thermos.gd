class_name CarThermos
extends Node3D
## The cocoa thermos in the keeper's car (Kevin's pick, 2026-12-13). Get in holding a mug of hot cocoa (cocoa.gd `n.cup`) and
## it goes into the thermos: SIPS_PER_MUG sips, up to MAX, kept in `GameState.g.thermos` from scene to scene and night to
## night. The flask (thermos.glb `Item_thermos`, build_thermos.py) stands in the right cup well and its cup (`Item_thermoscup`)
## in the left (car_cabin.py `CupSpotR` / `CupSpotL`), cocoa showing in it while there is any. Left click while driving: the
## right mitten lets go of the wheel, takes the cup, lifts it to your face, tips it, and sets it back (car_cockpit.gd `_grip`
## blends the arm with `arm_pose`). Each sip warms the keeper (`n.body`) and keeps them cosy a while (`n.cozy`).

const THERMOS := preload("res://assets/models/thermos.glb")
const MAX := 6
const SIPS_PER_MUG := 4
const CUP_K := 0.78                ## the cup is a little wider than the well: drawn smaller
const FLASK_K := 0.62
const SPOT_L := Vector3(-0.048, 0.62, 0.27)   ## car-local fallbacks for the markers
const SPOT_R := Vector3(0.048, 0.62, 0.27)
const MOUTH := Vector3(0.05, -0.07, -0.17)    ## from the driver's eye: where the cup's foot is as you drink (low in the view, so you see it)
const GRIP := Vector3(-0.036, 0.03, 0.0)      ## from the cup's foot: where the fist closes round it (driver's side)
const T_REACH := 0.45
const T_LIFT := 1.05
const T_DRINK := 1.85
const T_LOWER := 2.4
const T_DONE := 2.8
const WARM := 12.0                 ## n.body per sip

var car: VehicleBody3D
var cup: Node3D
var flask: Node3D
var tea: Node3D
var k := 0.0                       ## how far the right arm has left the wheel for the cup, 0..1
var t := -1.0                      ## s into a sip, or -1
var sipped := 0                    ## this drive (--check)
var _rest := SPOT_L
var _cup_p := SPOT_L               ## the cup's foot now, car-local
var _tilt := 0.0


static func sips() -> int:
	return int(GameState.g.get("thermos", 0))


func _ready() -> void:
	car = get_parent()
	var model: Node3D = car.get_node("Model")
	var src := THERMOS.instantiate()   # the model's own root stays at this node's origin: its two items are placed in car space
	add_child(src)
	cup = src.get_node("Item_thermoscup")
	flask = src.get_node("Item_thermos")
	var l: Node3D = model.find_child("CupSpotL")
	var r: Node3D = model.find_child("CupSpotR")
	var inv := car.global_transform.affine_inverse()
	_rest = (inv * l.global_position if l else SPOT_L) + Vector3(0, 0.035, 0)   # its foot on the well's floor would hide it: it rides proud of the rim
	_cup_p = _rest
	cup.scale = Vector3.ONE * CUP_K
	cup.rotation.y = PI * 0.75   # the handle toward the driver's side, a little back
	flask.scale = Vector3.ONE * FLASK_K
	flask.position = inv * r.global_position if r else SPOT_R
	flask.rotation.y = 0.6
	tea = cup.find_child("CupTea", true, false)
	_place()


## drive_car.interact: a mug of cocoa in hand goes into the thermos.
func on_get_in() -> void:
	var n := GameState.n
	if not n.get("cup"):
		return
	var was := sips()
	if was >= MAX:
		return
	n["cup"] = false
	GameState.g["thermos"] = mini(MAX, was + SIPS_PER_MUG)
	Sfx.play("ladle", car.global_position + Vector3.UP, 0.6)
	_note("You pour your cocoa into the thermos. Click to sip while you drive." if was == 0 else "You top up the thermos with cocoa.")


func _note(s: String) -> void:
	get_tree().call_group("hud", "note", s)


func sip() -> bool:
	if t >= 0.0 or not car.driving:
		return false
	if sips() <= 0:
		_note("The thermos is empty. Bring a mug of cocoa out to the car to fill it.")
		return false
	Sfx.play("cup_wave", null, 0.75, 0.91)
	t = 0.0
	return true


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and car.driving and not GameState.ui_open \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if sip():
			get_viewport().set_input_as_handled()


func _drink() -> void:
	GameState.g["thermos"] = sips() - 1
	sipped += 1
	var n := GameState.n
	n["body"] = minf(100.0, float(n.get("body", 75.0)) + WARM)
	n["cozy"] = maxf(float(n.get("cozy", 0.0)), 45.0)
	Sfx.play("eat_drink", car.global_position + Vector3.UP, 0.9)
	if sips() == 0:
		_note("The last of the cocoa. Still warm.")


static func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


func _process(dt: float) -> void:
	if t >= 0.0:
		var t0 := t
		t += dt
		if t0 < 1.3 and t >= 1.3:
			_drink()
		if t >= T_DONE or not car.driving:
			t = -1.0
	var mouth: Vector3 = car.cockpit.eye + MOUTH
	var up := 0.0     # 0 in the well, 1 at the mouth
	if t >= 0.0:
		k = _ease(t / T_REACH) if t < T_LOWER else 1.0 - _ease((t - T_LOWER) / (T_DONE - T_LOWER))
		up = _ease((t - T_REACH) / (T_LIFT - T_REACH)) if t < T_DRINK else 1.0 - _ease((t - T_DRINK) / (T_LOWER - T_DRINK))
		_tilt = 0.9 * _ease((t - 1.0) / 0.3) * (1.0 - _ease((t - 1.65) / 0.25))
	else:
		k = move_toward(k, 0.0, dt * 3.0)
		_tilt = 0.0
	var lift := Vector3(0, 0.11, 0) * minf(up * 4.0, 1.0)   # straight up out of the well first, then to the face
	_cup_p = _rest.lerp(mouth, up) + lift * (1.0 - up)
	_place()


func _place() -> void:
	cup.position = _cup_p
	cup.basis = Basis(Vector3.RIGHT, _tilt) * Basis(Vector3.UP, PI * 0.75) * Basis.from_scale(Vector3.ONE * CUP_K)
	if tea:
		tea.visible = sips() > 0 or t >= 0.0


## The right mitten round the cup, in the steering wheel's frame (car_cockpit.gd `_grip` blends arms[1] toward it by `k`).
func arm_pose(cp: CarCockpit, to_wheel: Transform3D) -> Transform3D:
	var axis := Basis(Vector3.RIGHT, _tilt) * Vector3.UP
	var hand := _cup_p + Basis(Vector3.RIGHT, _tilt) * GRIP
	var el := cp._elbow(1, hand)
	var q := Quaternion(Hands._grip_frame(to_wheel.basis * axis, to_wheel.basis * (el - hand), CarCockpit.WRIST))
	var b := Basis(q) * Basis.from_scale(Vector3.ONE * CarCockpit.ARM_K)
	return Transform3D(b, to_wheel * hand - b * CarCockpit.FIST)
