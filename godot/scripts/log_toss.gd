class_name LogToss
extends Node3D
## The piece of firewood in your hand, thrown on a fire (`throw`: the hearth, the brazier, the fire pit, the sauna stove; and wake.gd): the arm draws back, swings, and lets go; from there the log flies through the room itself, turning
## over once, and knocks down on the andirons. Lives in the hands' view space, like HandMove; what flies is in the world.

signal landed   ## it lies where `to` is
signal done     ## and the hand is away

const BACK := 0.19     ## s: drawn back, ...
const THROW := 0.14    ## ... swung, ...
const FLY := 0.32      ## ... through the air, ...
const LIT := 0.08      ## s of it in the hand's own light still: changed over as it turns edge-on, where the room's light on its broad side was a pale flash
const HOP := 0.13      ## ... one short hop, ...
const HAND := 0.36     ## and the hand out of sight after it lets go
const SIZE := Vector3(0.72, 0.78, 0.66)       ## of a split third of a log (thick, long, wide): one size on the floor, in the hand, in the air and on the fire
const GRIP := Vector3(0, 0.043, 0)            ## its middle, over its foot
const CUP := Vector3(0, -0.0325, -0.004)     ## the hollow of the 'log' mitten (keeper_arms.py mitt_log), in the arm's own space
const PALM := Vector3(0, 0.073, 0.007)        ## the mitten on the piece, for picking it up
static var HOLD := Transform3D(Basis.from_euler(Vector3(0.35, 0.95, 0.3), EULER_ORDER_XYZ) * Basis(Vector3.RIGHT, 2.3), Vector3(0.02, -0.05, 0.05))   ## about how it lies, for the hand to turn to

var hands: Hands
var to: Callable       ## where it comes to lie, in the world
var pace := 1.0         ## how fast all of it goes
var spin := TAU         ## rad it turns over in the air
var rigid := false      ## the hand and the piece go as they are, without turning (log_rack.gd)
var _t := 0.0
var from: Transform3D   ## where the log was held, ...
var was: Transform3D    ## ... and how the arm was drawn (Hands.hand_off)
var _model: Node3D     ## in the hand
var _log: Node3D       ## in the air
var _start: Transform3D
var _arm: Node3D
var _open: Array = []   ## the same arm with its hand opening: half way, then flat
var _down := false


## One split piece, lying along x with its bark up: the next one you hold, or a birch one or not as asked.
static func piece(birch: bool = int(GameState.n.get("birchWood", 0)) > 0) -> Node3D:
	var o := Node3D.new()
	var s := Hands.clone_item("Item_birchsplit" if birch else "Item_split")
	s.basis = Basis(Vector3.BACK, PI / 2.0) * Basis.from_scale(SIZE)
	s.position = GRIP
	o.add_child(s)
	return o


## The piece where the mitten of `arm` closes, in the space the arm is in.
static func in_hand(arm: Transform3D) -> Transform3D:
	var b := arm.basis.orthonormalized()
	return Transform3D(b, arm.origin + b * (CUP * Hands.ARM_SCALE - GRIP))


## What you hold goes on the fire at `at` (in the world), and `then` runs as it lands, with the wood yours again until that moment so the fire takes it as before.
static func throw(h: Hands, at: Callable, then: Callable) -> void:
	if HandMove.running > 0 or int(GameState.n.get("wood", 0)) <= 0:
		return
	if h.held_key_now() != "wood":
		h.select_slot("wood")
		h.held_key = "~"
		h._process(0.0)
	var t := LogToss.new()
	t.hands = h
	t.to = at
	t.from = held(h)
	t.landed.connect(func():
		GameState.n.wood = int(GameState.n.wood) + 1
		then.call())
	GameState.n.wood = int(GameState.n.wood) - 1
	t._model = piece()
	t._log = piece()
	t.was = h.hand_off()
	h.view_root().add_child(t)


## The firewood as the hands hold it (hands.gd "wood"), under Hands._hand.
static func held(h: Hands) -> Transform3D:
	var p := h.held.get_node_or_null(^"Piece") as Node3D if h.held else null
	return p.global_transform if p else h.hand_at() * HOLD


func _ready() -> void:
	HandMove.running += 1
	add_to_group("hand_move")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _model == null:
		_model = piece()
		_log = piece()
	add_child(_model)
	_arm = hands._make_arm({"at": Vector3.ZERO, "dir": Vector3.BACK, "along": Vector3.RIGHT, "pose": "log"}, false)
	add_child(_arm)
	for k in ["cradle", "flat"]:
		var o := hands._make_arm({"at": Vector3.ZERO, "dir": Vector3.BACK, "along": Vector3.RIGHT, "pose": k}, false)
		o.visible = false
		add_child(o)
		_open.append(o)
	_process(0.0)


func _exit_tree() -> void:
	HandMove.running -= 1
	if is_instance_valid(hands) and is_instance_valid(hands.held):
		hands.held.visible = true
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
	_t += dt * pace
	hands.stow = maxf(hands.stow, 1.0)   # the next piece waits until this one is thrown (cooking.gd raises it again)
	if is_instance_valid(hands.held):
		hands.held.visible = false   # lowered alone, its end still showed under the one you throw
	var go := BACK + THROW
	var x := _swing(_t)
	var away := smoothstep(go + 0.18, go + HAND, _t)   # the open hand is seen before it drops
	var p := (x * GRIP).lerp(HandMove.REST, away)
	var dir := HandMove.SHOULDER - p
	if was != Transform3D.IDENTITY:   # out of the way it carried it
		dir = was.basis.z.normalized().lerp(dir.normalized(), smoothstep(0.0, BACK, _t))
	hands._aim_arm(_arm, p, dir, x.basis.orthonormalized() * Vector3.RIGHT, false, Hands.ARM_SCALE, Vector3.RIGHT)   # turned as it carried the wood, the wrist straight
	if rigid and was != Transform3D.IDENTITY:
		_arm.transform = was.translated(p - from * GRIP)
	else:
		_arm.global_position = p - _arm.global_basis.orthonormalized() * CUP * Hands.ARM_SCALE
	hands.sleeve(_arm)
	if _t >= go:   # the fingers open as it lets go
		var o: Node3D = _open[0 if _t < go + 0.05 else 1]
		for a: Node3D in [_arm] + _open:
			a.visible = a == o
		o.transform = _arm.transform
		hands.sleeve(o)
	if _t < go:
		_model.global_transform = in_hand(_arm.global_transform)
	if _t >= go and not _log.is_inside_tree() and not _down:   # let go: the same thing in the same place, in the room from here on
		var cam := get_tree().root.get_camera_3d()
		_start = cam.get_global_transform_interpolated() * _model.global_transform
		_log.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		get_tree().get_first_node_in_group("player").get_parent().add_child(_log)
		_log.visible = false
		Sfx.play("toy_toss", null, 0.7, 0.75)
	if _t >= go and not _down:
		_fly(_t - go)
		_log.visible = not _down and _t >= go + LIT
		_model.visible = not _down and not _log.visible
		_model.global_transform = get_tree().root.get_camera_3d().get_global_transform_interpolated().affine_inverse() * _log.global_transform
	if _down and _t > go + HAND:
		done.emit()
		queue_free()


func _fly(t: float) -> void:
	var q := clampf(t / FLY, 0.0, 1.0)
	var end: Transform3D = to.call()
	end.origin -= end.basis * GRIP   # `piece` rides GRIP over its foot
	var over := Basis(end.basis.x.normalized(), -spin * (1.0 - pow(1.0 - q, 1.4)))
	var rot := Basis(_start.basis.get_rotation_quaternion().slerp(end.basis.get_rotation_quaternion(), q))
	var hop := clampf((t - FLY) / HOP, 0.0, 1.0)
	var at := _start.origin.lerp(end.origin, q) + Vector3.UP * (0.16 * 4.0 * q * (1.0 - q) + 0.035 * 4.0 * hop * (1.0 - hop))
	_log.global_transform = Transform3D(over * rot * Basis(Vector3.UP, 0.12 * sin(hop * PI)), at)
	if t >= FLY and t - get_process_delta_time() * pace < FLY:
		Sfx.play("wood", end.origin)
	if hop >= 1.0:
		_down = true
		_log.visible = false
		landed.emit()
