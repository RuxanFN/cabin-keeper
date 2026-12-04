class_name DoorSwing
extends Node
## Swings a door's hinge open while anyone in the "walkers" group is close, and shut once they have gone.
## It starts open, so the navmesh is baked with the doorway clear.

const REACH := 2.0
const OPEN := 1.5   ## radians; positive swings the door into the building, for the inn and the shop alike

var hinge: Node3D


func _init(h: Node3D = null) -> void:
	hinge = h


func _ready() -> void:
	hinge.rotation.y = OPEN


func _physics_process(dt: float) -> void:
	var near := false
	for w in get_tree().get_nodes_in_group("walkers"):
		if (w as Node3D).global_position.distance_to(hinge.global_position) < REACH:
			near = true
			break
	hinge.rotation.y = move_toward(hinge.rotation.y, OPEN if near else 0.0, dt * 2.5)
