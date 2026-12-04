extends "res://scripts/static_collision.gd"
## The 1.0 cabin standing in as the inn: only its shell, porch and front door from cabin.gltf (no furniture yet).

const KEEP := ["Cabin_shell", "Cabin_porch", "Item_door"]
const DOOR_HINGE := Vector3(1.45, 0, 3.08)   ## DOOR in cabin-keeper.html: centre x 2.0, width 1.1, front wall z 3.08
const INSIDE := Vector3(2, 0, 1.0)           ## where a guest heads once through the door, in the inn's own space


func _ready() -> void:
	var model := $Model
	for c in model.get_children():
		if String(c.name) not in KEEP:
			c.free()
	var hinge := Node3D.new()
	hinge.name = "DoorHinge"
	hinge.position = DOOR_HINGE
	model.add_child(hinge)
	model.get_node("Item_door").reparent(hinge, false)
	add_child(DoorSwing.new(hinge))
	super()


func inside() -> Vector3:
	return to_global(INSIDE)
