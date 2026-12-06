extends Node3D
## Gives every mesh under this node a collider, so the player can walk on it and bump into it, and the navmesh (baked
## from static colliders) sees it. Big meshes (walls, floors, the yard) get a trimesh; small ones (the stump, furniture,
## props) a convex hull: a capsule wedged against a small trimesh made the physics step take 60 ms, so every bump into
## the chopping block dropped the frame rate to a few fps.
## shortcut: built at load; switch to import-time colliders once the scenes settle. A small mesh you must walk through
## (an arch, a ladder) has to be bigger than SMALL or hollow-ness is lost.

const TINY := 0.15   ## longest side under which a mesh gets no collider at all
const DENSE_SIZE := 4.5
const DENSE_TRIS := 500
const SMALL := 2.2   ## longest side, in metres, under which a mesh is collided as a convex hull


func _ready() -> void:
	for m in find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var size := mi.mesh.get_aabb().size * mi.global_transform.basis.get_scale()
		var big := maxf(size.x, maxf(size.y, size.z))
		if big < TINY:
			continue   # a tassel, a knob: a hull that small wedged the keeper's capsule by the table so they could not back off
		if big < SMALL:
			# Raw hulls: simplifying took ~24 ms each (over 30 s for the inn's 1,412 small meshes). Flat ones (planks, the stump
			# top) fail in Jolt as raw hulls ("Hull building failed"), so they get a thin box of their bounds instead.
			if minf(size.x, minf(size.y, size.z)) < 0.03:
				_box(mi)
			else:
				mi.create_convex_collision(true, false)
			continue
		if big < DENSE_SIZE and not String(mi.name).contains("Roof") and mi.mesh.get_faces().size() > DENSE_TRIS * 3:   # roofs stay exact: a hull of the sauna roof caught the cabin's falling roof snow   # a dense mid-size mesh (the sauna: 7000 triangles) cost 15-20 ms per bump as a trimesh
			mi.create_convex_collision(true, true)   # simplified: a 7000-point hull was as slow as the trimesh
			continue
		mi.create_trimesh_collision()
		((mi.get_child(mi.get_child_count() - 1).get_child(0) as CollisionShape3D).shape as ConcavePolygonShape3D).backface_collision = true   # a wheel or a fall from below never sees a hole


## A box collider on the mesh's own bounds (at least 3 cm thick), laid out like create_convex_collision's (Name_col body).
static func _box(mi: MeshInstance3D) -> void:
	var ab := mi.mesh.get_aabb()
	var body := StaticBody3D.new()
	body.name = String(mi.name) + "_col"
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = ab.size.max(Vector3.ONE * 0.03)
	cs.shape = bx
	cs.position = ab.get_center()
	body.add_child(cs)
	mi.add_child(body)
