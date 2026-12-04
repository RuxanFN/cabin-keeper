extends Node3D
## Gives every mesh under this node a trimesh collider, so the player can walk on it and bump into it,
## and the navmesh (baked from static colliders) sees it.
## shortcut: one trimesh per mesh, built at load; switch to import-time colliders once the scenes settle.


func _ready() -> void:
	for m in find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).create_trimesh_collision()
		((m.get_child(m.get_child_count() - 1).get_child(0) as CollisionShape3D).shape as ConcavePolygonShape3D).backface_collision = true   # a wheel or a fall from below never sees a hole
