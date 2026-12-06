extends Node3D
## Gives every mesh under this node a collider, so the player can walk on it and bump into it, and the navmesh (baked
## from static colliders) sees it. Big meshes (walls, floors, the yard) get a trimesh; small ones (the stump, furniture,
## props) a convex hull: a capsule wedged against a small trimesh made the physics step take 60 ms, so every bump into
## the chopping block dropped the frame rate to a few fps.
## shortcut: built at load; switch to import-time colliders once the scenes settle. A small mesh you must walk through
## (an arch, a ladder) has to be bigger than SMALL or hollow-ness is lost.

const SMALL := 2.2   ## longest side, in metres, under which a mesh is collided as a convex hull


func _ready() -> void:
	for m in find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var size := mi.mesh.get_aabb().size * mi.global_transform.basis.get_scale()
		if maxf(size.x, maxf(size.y, size.z)) < SMALL:
			# Raw hulls: simplifying took ~24 ms each (34 s for the inn's 1,412 small meshes). Only flat ones (the stump top) fail
			# in Jolt as raw hulls ("Hull building failed"), so those alone keep the simplified hull.
			mi.create_convex_collision(true, minf(size.x, minf(size.y, size.z)) < 0.03)
			continue
		mi.create_trimesh_collision()
		((mi.get_child(mi.get_child_count() - 1).get_child(0) as CollisionShape3D).shape as ConcavePolygonShape3D).backface_collision = true   # a wheel or a fall from below never sees a hole
