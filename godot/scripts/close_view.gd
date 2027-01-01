class_name CloseView
extends Camera3D
## Your eyes lean in to a job under your hands (a window to wipe, cocoa to pour) and ease back when it is done. The owner says where
## (`aim`) and lets go (`on = false`); `moved` comes each frame after it, the moment to place the hands.
## Runs after Cooking, which writes the same `still` and `stow` every frame.

signal moved(dt: float)

const EASE := 0.45   ## s, each way

var on := false
var k := 0.0         ## 0 your own eyes, 1 leaned in
var seen := 0.0      ## the same, eased
var _there := Transform3D()
var _fov := 55.0
var _p: Node3D


func _init() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 50


## Look from `eye` at `to` (global).
func aim(eye: Vector3, to: Vector3, f: float) -> void:
	_there = Transform3D(Basis.looking_at(to - eye), eye)
	_fov = f


func begin(p: Node3D) -> void:
	_p = p
	on = true


## Any step away: a fresh press of a walking key, or a push of the left stick.
static func stepped() -> bool:
	return ["forward", "back", "left", "right"].any(func(a): return Input.is_action_just_pressed(a))


func _process(dt: float) -> void:
	if not on and k == 0.0:
		return
	if not is_instance_valid(_p) or k > 0.0 and not current:   # someone else took the view
		on = false
		k = 0.0
		seen = 0.0
		if is_instance_valid(_p):
			_p.still = false
		moved.emit(dt)
		return
	if k == 0.0:
		near = _p.cam.near
		far = _p.cam.far
		cull_mask = _p.cam.cull_mask
		attributes = _p.cam.attributes
		make_current()
	elif not on:
		_p.still = false
	if on:
		_p.still = true
	k = move_toward(k, 1.0 if on else 0.0, dt / EASE)
	seen = smoothstep(0.0, 1.0, k)
	_p.hands.stow = maxf(_p.hands.stow, k)
	if k == 0.0:
		_p.cam.make_current()
	else:
		global_transform = (_p.cam.get_global_transform_interpolated() as Transform3D).orthonormalized().interpolate_with(_there, seen)
		fov = lerpf(_p.cam.fov, _fov, seen)
	moved.emit(dt)


func _exit_tree() -> void:
	if on and is_instance_valid(_p):
		_p.still = false
