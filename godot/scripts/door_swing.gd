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
var _in := Vector3.ZERO    ## which way is into the building, in the hinge's parent space (the way the leaf swings open)


func _init(h: Node3D = null) -> void:
	hinge = h


func _ready() -> void:
	var c := AABB()   # the leaf, in hinge space: it swings by OPEN about the hinge, so its middle moves into the building
	for mi in hinge.find_children("*", "MeshInstance3D", true, false) + ([hinge] if hinge is MeshInstance3D else []):
		var b: AABB = Hands._rel(mi as Node3D, hinge) * (mi as MeshInstance3D).get_aabb()
		c = b if c.size == Vector3.ZERO else c.merge(b)
	var m := Vector3(c.get_center().x, 0, c.get_center().z)
	_in = Basis(Vector3.UP, OPEN) * m - m
	_in = (_in - _in.project(m)).normalized()
	hinge.rotation.y = OPEN


## Is `p` (world) on the inside of the doorway?
func inside(p: Vector3) -> bool:
	var par := hinge.get_parent() as Node3D
	return (par.to_local(p) - hinge.position).dot(_in) > 0.0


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
