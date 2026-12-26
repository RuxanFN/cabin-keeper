extends Node3D
## The check street's guest (main.tscn): a townsperson (Guest) who walks over the navmesh.

signal arrived

const SPEED := 1.3

var walking := false
var _w := {"ph": 0.0}
@onready var agent: NavigationAgent3D = $NavigationAgent3D
@onready var body := Guest.new()


func _ready() -> void:
	add_to_group("walkers")
	body.data = {"look": TownFolk.OUTFITS.pick_random(), "key": "street", "name": ""}
	add_child(body)
	body.build(true)
	body.remove_from_group("guests")   # a body, not a guest: no seat, needs or patience


func walk_to(p: Vector3) -> void:
	agent.target_position = p
	walking = true


func _physics_process(dt: float) -> void:
	if walking and agent.is_navigation_finished():
		walking = false
		arrived.emit()
	if walking:
		var next := agent.get_next_path_position()
		var flat := Vector3(next.x - global_position.x, 0, next.z - global_position.z)
		if flat.length() > 0.01:
			global_position += flat.normalized() * minf(SPEED * dt, flat.length())
			rotation.y = lerp_angle(rotation.y, atan2(flat.x, flat.z), minf(1.0, 8 * dt))   # the model faces +Z
		global_position.y = lerpf(global_position.y, next.y, minf(1.0, 10 * dt))
	body.gait(_w, dt, SPEED if walking else 0.0)
