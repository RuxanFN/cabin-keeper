class_name TaxiView
extends Node3D
## The way to the inn as it is filmed (taxi.gd; Christian, 2026-12-28: no ride to sit through): as the taxi's door opens the view goes up from the keeper's eyes to the
## sky and to black, then it is the inn's lay-by, and the taxi pulls in. The HUD is away meanwhile.

const UP := 1.8                ## s the look up takes
const SKY := 1.15              ## how far up, radians
const DARK := Vector2(0.9, 1.7)   ## s: when it starts to go black, and is
const OPEN := 0.9              ## s back out of the black
const EYE := Vector3(-6.5, 2.3, 6.5)   ## in the lay-by's space: where it is filmed from, easing on to EYE_TO in EASE s
const EYE_TO := Vector3(-6.0, 1.9, 5.0)
const EASE := 7.0

var taxi: Taxi
var cam: Camera3D
var black: ColorRect
var there := false            ## at the inn
var _t := 0.0
var _from := Transform3D()    ## the keeper's eyes, level
var _pitch := 0.0


func _init(taxi_: Taxi) -> void:
	name = "View"
	taxi = taxi_
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	cam = Camera3D.new()
	cam.far = taxi.keeper.cam.far
	cam.near = 0.04
	add_child(cam)
	set_process(false)
	var layer := CanvasLayer.new()
	layer.layer = 44   # under the driver's words (taxi.gd)
	add_child(layer)
	black = ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(black)


func start() -> void:
	_t = 0.0
	var own: Camera3D = taxi.keeper.cam
	_pitch = own.global_rotation.x
	_from = Transform3D(Basis(Vector3.UP, own.global_rotation.y), own.global_position)
	cam.fov = own.fov
	_aim()
	cam.make_current()
	set_process(true)
	_hud(true)


## In the black: the lay-by from now on, still black until open().
func arrive() -> void:
	there = true
	_t = 0.0
	cam.fov = 46.0
	black.color.a = 1.0
	_aim()


func open() -> void:
	create_tween().tween_property(black, "color:a", 0.0, OPEN)


## Back to the keeper's own eyes.
func stop() -> void:
	if not is_processing():
		return
	set_process(false)
	_hud(false)
	taxi.keeper.cam.make_current()


func rolling() -> bool:
	return is_processing()


func _exit_tree() -> void:
	if is_processing():
		_hud(false)


func _hud(away: bool) -> void:
	for h in get_tree().get_nodes_in_group("hud"):
		h.drive_fp = away


func _process(dt: float) -> void:
	_t += dt
	if not there:
		black.color.a = smoothstep(DARK.x, DARK.y, _t)
	_aim()


func _aim() -> void:
	if there:
		var eye := EYE.lerp(EYE_TO, smoothstep(0.0, EASE, _t))
		cam.look_at_from_position(taxi.slot_at() * eye, (taxi.car.node as Node3D).get_global_transform_interpolated() * Vector3(0, 0.8, 0))
	else:
		cam.global_transform = _from.rotated_local(Vector3.RIGHT, lerpf(_pitch, SKY, smoothstep(0.0, UP, _t)))
