class_name LogToss
extends Node3D
## The log in your hand, thrown on the hearth (wake.gd): the arm draws back, swings, and lets go; from there the log flies through the room itself, turning
## over once, and knocks down on the andirons. Lives in the hands' view space, like HandMove; what flies is in the world.

signal landed   ## it lies where `to` is
signal done     ## and the hand is away

const BACK := 0.24     ## s: drawn back, ...
const THROW := 0.17    ## ... swung, ...
const FLY := 0.40      ## ... through the air, ...
const HOP := 0.16      ## ... one short hop, ...
const HAND := 0.36     ## and the hand out of sight after it lets go
const GRIP := Vector3(0, 0.05, 0)

var hands: Hands
var to: Callable       ## where it comes to lie, in the world
var _t := 0.0
var from: Transform3D   ## where the log was held, ...
var was: Transform3D    ## ... and how the arm was drawn (Hands.hand_off)
var _model: Node3D     ## in the hand
var _log: Node3D       ## in the air
var _start: Transform3D
var _arm: Node3D
var _down := false


## The firewood as the hands hold it (hands.gd "wood"), under Hands._hand.
static func held(h: Hands) -> Transform3D:
	var b := Basis.from_euler(Vector3(0.35, 0.95, 0.3), EULER_ORDER_XYZ)
	return h.hand_at() * Transform3D(b.scaled(Vector3.ONE * 0.6), Vector3(0.02, -0.04, 0.05))


func _ready() -> void:
	HandMove.running += 1
	add_to_group("hand_move")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_model = Hands.clone_item("Item_firewood")
	add_child(_model)
	_arm = hands._make_arm({"at": Vector3.ZERO, "dir": Vector3.BACK, "along": Vector3.RIGHT, "pose": "grip"}, false)
	add_child(_arm)
	_process(0.0)
	HandEase.into(hands, _arm, was)


func _exit_tree() -> void:
	HandMove.running -= 1
	if is_instance_valid(_log):
		_log.queue_free()


## The hand's way, from where it held the log: back and down, then up and out ahead, and on a little after letting go.
func _swing(t: float) -> Transform3D:
	var b := smoothstep(0.0, BACK, t)
	var f := clampf((t - BACK) / THROW, 0.0, 1.0)
	f = f * f * (1.6 - 0.6 * f)   # fastest as it lets go
	var on := 1.0 - exp(-maxf(0.0, t - BACK - THROW) * 9.0)
	var at := Vector3(0.05, -0.11, 0.13) * b * (1.0 - f) + Vector3(-0.16, 0.13, -0.24) * f + Vector3(-0.03, 0.02, -0.10) * on
	return Transform3D(Basis(Vector3.RIGHT, 0.45 * b * (1.0 - f) - 0.5 * f - 0.3 * on) * from.basis, from.origin + at)


func _process(dt: float) -> void:
	_t += dt
	var go := BACK + THROW
	var x := _swing(_t)
	if _t < go:
		_model.global_transform = x
	elif _log == null:   # let go: the same thing in the same place, in the room from here on
		_model.visible = false
		var cam := get_tree().root.get_camera_3d()
		_start = cam.get_global_transform_interpolated() * _swing(go)
		_log = Hands.clone_item("Item_firewood")
		_log.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		get_tree().get_first_node_in_group("player").get_parent().add_child(_log)
		Sfx.play("toy_toss", null, 0.7, 0.75)
	if _log and not _down:
		_fly(_t - go)
	var away := smoothstep(go + 0.08, go + HAND, _t)
	var p := (x * GRIP).lerp(HandMove.REST, away)
	hands._aim_arm(_arm, p, HandMove.SHOULDER - p, x.basis.orthonormalized() * Vector3.RIGHT, false, Hands.ARM_SCALE, null)
	hands.sleeve(_arm)
	if _down and _t > go + HAND:
		done.emit()
		queue_free()


func _fly(t: float) -> void:
	var q := clampf(t / FLY, 0.0, 1.0)
	var end: Transform3D = to.call()
	var spin := Basis(end.basis.x.normalized(), -TAU * (1.0 - pow(1.0 - q, 1.4)))
	var rot := Basis(_start.basis.get_rotation_quaternion().slerp(end.basis.get_rotation_quaternion(), q))
	var hop := clampf((t - FLY) / HOP, 0.0, 1.0)
	var at := _start.origin.lerp(end.origin, q) + Vector3.UP * (0.16 * 4.0 * q * (1.0 - q) + 0.035 * 4.0 * hop * (1.0 - hop))
	_log.global_transform = Transform3D((spin * rot * Basis(Vector3.UP, 0.12 * sin(hop * PI))).scaled(Vector3.ONE * lerpf(0.6, 1.0, q)), at)
	if t >= FLY and t - get_process_delta_time() < FLY:
		Sfx.play("wood", end.origin)
	if hop >= 1.0:
		_down = true
		_log.queue_free()
		landed.emit()
