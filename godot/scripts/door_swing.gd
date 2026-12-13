class_name DoorSwing
extends Node
## Swings a door's hinge open while anyone in the "walkers" group is close, and shut once they have gone.
## It starts open, so the navmesh is baked with the doorway clear.

const REACH := 2.0
const OPEN := 1.5   ## radians; positive swings the door into the building, for the inn and the shop alike

var hinge: Node3D
var manual := false        ## the inn's door: the keeper opens and shuts it with E (`keeper_open`); guests still open it by walking up
var keeper_open := false
var locked := false        ## a shop after hours (shop.gd): shut for everyone outside; it still opens for anyone inside (the keeper, the clerk leaving)
var inside_test := Callable()   ## (world point) -> bool, for `locked`


func _init(h: Node3D = null) -> void:
	hinge = h


func _ready() -> void:
	hinge.rotation.y = OPEN


## Is `p` (world) on the inside of the doorway? `inside_test` says (shop.gd sets it from its door places); without one, never.
func inside(p: Vector3) -> bool:
	return inside_test.is_valid() and inside_test.call(p)


func _physics_process(dt: float) -> void:
	var near := false
	for w in get_tree().get_nodes_in_group("walkers"):
		if manual and w.is_in_group("player"):
			continue
		if locked and not inside((w as Node3D).global_position):
			continue
		if (w as Node3D).global_position.distance_to(hinge.global_position) < REACH:
			near = true
			break
	hinge.rotation.y = move_toward(hinge.rotation.y, OPEN if near or (manual and keeper_open) else 0.0, dt * 2.5)
