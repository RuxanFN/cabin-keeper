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

var prebuilt := false   ## world.gd built the colliders on its worker thread before this entered the tree


func _ready() -> void:
	if not prebuilt:
		await build(self)


## Colliders for every mesh under `root`. Works off the tree too (world.gd streams zones in on a worker thread), so the
## scale comes from the transforms up the branch, not the global one.
static func build(root: Node) -> void:
	var slice := OS.get_thread_caller_id() == OS.get_main_thread_id()   # world.gd builds zones on a worker thread: never yield there
	var t0 := Time.get_ticks_usec()
	for m in root.find_children("*", "MeshInstance3D", true, false):
		if slice and LoadingScreen.active and Time.get_ticks_usec() - t0 > 8000:   # under a loading screen: ~8 ms a frame, so its view keeps moving
			await (Engine.get_main_loop() as SceneTree).process_frame
			t0 = Time.get_ticks_usec()
		if not is_instance_valid(m):
			continue
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var sc := Vector3.ONE
		var n: Node = mi
		while n is Node3D:
			sc *= (n as Node3D).transform.basis.get_scale()
			n = n.get_parent()
		var size := mi.mesh.get_aabb().size * sc
		if mi.has_meta("solid_box"):   # a stand-in building nobody enters (main.gd prepare_zone)
			_box(mi)
			continue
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
		if big < DENSE_SIZE and mi.mesh.get_faces().size() > DENSE_TRIS * 3:   # a dense mid-size mesh (the sauna: 7000 triangles) cost 15-20 ms per bump as a trimesh
			mi.create_convex_collision(true, true)   # simplified: a 7000-point raw hull was as slow as the trimesh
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
