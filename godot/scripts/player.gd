extends CharacterBody3D
## The keeper in first person: WASD, mouse look (click to capture, Esc to free), E on whatever offers a prompt.

const SPEED := 3.2
const LOOK := 0.0025
const STEP := 0.35   ## tallest step walked up without jumping (porch and shop thresholds)

var _target: Node = null
var seated := false
var _eye := 1.6
@onready var cam: Camera3D = $Camera3D
@onready var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	add_to_group("player")
	add_to_group("walkers")


func _unhandled_input(e: InputEvent) -> void:
	if GameState.ui_open:
		return
	if e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-e.relative.x * LOOK)
		cam.rotation.x = clampf(cam.rotation.x - e.relative.y * LOOK, -1.4, 1.4)
	elif e.is_action_pressed("interact") and _target:
		get_viewport().set_input_as_handled()   # so a car that takes you in doesn't see this same E and put you out
		_target.interact(self)


func sit(at: Vector3, yaw: float, eye: float) -> void:
	seated = true
	global_position = at
	rotation.y = yaw
	velocity = Vector3.ZERO
	$Shape.set_deferred("disabled", true)
	cam.position.y = eye


func stand(at: Vector3) -> void:
	seated = false
	global_position = at
	$Shape.set_deferred("disabled", false)
	cam.position.y = _eye


func _physics_process(dt: float) -> void:
	if seated:
		velocity = Vector3.ZERO
		_pick_target()
		return
	if not is_on_floor():
		velocity.y -= _gravity * dt
	var dir := Vector2.ZERO if GameState.ui_open else Input.get_vector("left", "right", "forward", "back")
	var v := transform.basis * Vector3(dir.x, 0, dir.y) * SPEED
	velocity.x = v.x
	velocity.z = v.z
	_step_up(Vector3(v.x, 0, v.z) * dt)
	move_and_slide()
	_pick_target()


## CharacterBody3D won't climb steps on its own: if a low edge blocks the way but the path is clear a step higher, hop up.
func _step_up(motion: Vector3) -> void:
	if not is_on_floor() or motion.length() < 0.001:
		return
	var up := global_transform.translated(Vector3.UP * STEP)
	if test_move(global_transform, motion) and not test_move(global_transform, Vector3.UP * STEP) and not test_move(up, motion):
		global_position.y += STEP


func _pick_target() -> void:
	_target = null
	var text := ""
	for n in get_tree().get_nodes_in_group("interactables"):
		text = n.prompt_for(self)
		if text != "":
			_target = n
			break
	get_tree().call_group("hud", "show_prompt", "" if GameState.ui_open else text)
