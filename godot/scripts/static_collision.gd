extends Node3D
## Gives every mesh under this node a collider, so the player can walk on it and bump into it, and the navmesh (baked
## from static colliders) sees it. Big meshes (walls, floors, the yard) get a trimesh; small ones (the stump, furniture,
## props) a convex hull: a capsule wedged against a small trimesh made the physics step take 60 ms, so every bump into
## the chopping block dropped the frame rate to a few fps.
## Shapes come ready-made from data/colliders.res: reading a mesh back to build one stalls the renderer, which made the
## loading screen stutter. A mesh that is not in the file (new or changed) is built here as before. Bake it again with
## `godot_console --headless --path godot -- --inn --bake-colliders`. Not in git: every PC bakes its own (README, Setup).
## shortcut: baked by hand; switch to import-time colliders once the scenes settle. A small mesh you must walk through
## (an arch, a ladder) has to be bigger than SMALL or hollow-ness is lost.

const TINY := 0.15   ## longest side under which a mesh gets no collider at all
const DENSE_SIZE := 4.5
const DENSE_TRIS := 500
const SLICE := 12000   ## triangles in one slice of a big trimesh (slice())
const SMALL := 2.2   ## longest side, in metres, under which a mesh is collided as a convex hull

const BAKED := "res://data/colliders.res"

static var _baked := {}   ## key (see _shape) -> Shape3D, from BAKED
static var _used := {}    ## every shape this run asked for: what a bake saves
static var _baking := "--bake-colliders" in OS.get_cmdline_user_args()   ## a bake never reuses the old file: a mesh reshaped within the same bounds and counts has the same key
static var misses := 0
static var _space: RID       ## presort's
static var _unsorted: Array = []
static var _sorted := {}     ## shape -> its body there
static var _lock := Mutex.new()   # the loading screen and world.gd build on worker threads

var prebuilt := false   ## the colliders were built before this entered the tree (world.gd, inn.gd prepare)


func _ready() -> void:
	if not prebuilt:
		build(self)


## Colliders for every mesh under `root`. Works off the tree too (world.gd and the loading screen build on a worker
## thread), so the
## scale comes from the transforms up the branch, not the global one.
static func build(root: Node) -> void:
	var skip: Array = []   # a script's NO_COLLIDE name prefixes (shop.gd: nails, tape, sleeves...), read here because world.gd builds
	if root.get_script():  # a streamed zone's colliders on a worker thread, before the node's own _ready could rename anything
		skip = (root.get_script() as Script).get_script_constant_map().get("NO_COLLIDE", [])
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or String(mi.name).begins_with("NoCol"):   # water you wade through (town_map.py)
			continue
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:   # a shadow twin (Fair.cast): the mesh it belongs to has the collider
			continue
		if skip.any(func(p_): return String(mi.name).begins_with(p_)):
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
		if mi.has_meta("tri"):   # a block of a big model (tools/import_blocks.gd)
			_body(mi, _shape(mi.mesh, "tri"))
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
				_body(mi, _shape(mi.mesh, "hull"))
			continue
		if big < DENSE_SIZE and _indices(mi.mesh) > DENSE_TRIS * 3:   # a dense mid-size mesh (the sauna: 7000 triangles) cost 15-20 ms per bump as a trimesh
			_body(mi, _shape(mi.mesh, "simple"))   # simplified: a 7000-point raw hull was as slow as the trimesh
			continue
		_body(mi, _shape(mi.mesh, "tri"))


## A box collider on the mesh's own bounds (at least 3 cm thick), laid out like create_convex_collision's (Name_col body).
static func _box(mi: MeshInstance3D) -> void:
	var ab := mi.mesh.get_aabb()
	var bx := BoxShape3D.new()
	bx.size = ab.size.max(Vector3.ONE * 0.03)
	_body(mi, bx, ab.get_center())


static func _body(mi: MeshInstance3D, shape: Shape3D, at := Vector3.ZERO) -> void:
	var body := StaticBody3D.new()
	body.name = String(mi.name) + "_col"
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = at
	body.add_child(cs)
	mi.add_child(body)


## A heightmap collider for a big terrain laid out on a regular grid (the road's far terrain, build_road.py GR): Jolt takes
## a heightmap that size at no cost, where the trimesh cost the main thread ~40 ms going in. Cells the mesh has no vertex
## for sit LOW below its lowest point, under whatever ground covers them. The mesh's local y must be up.
static func heightmap(mi: MeshInstance3D, gr: float, low := 30.0) -> HeightMapShape3D:
	var key := "height %s %d %.2f" % [mi.mesh.get_aabb(), _indices(mi.mesh), gr]
	_lock.lock()
	if not _baking and _baked.is_empty() and ResourceLoader.exists(BAKED):
		_baked = load(BAKED).get_meta("shapes")
	var hs: HeightMapShape3D = _baked.get(key)
	_lock.unlock()
	var ab := mi.mesh.get_aabb()
	var nx := int(roundf(ab.size.x / gr)) + 1
	var nz := int(roundf(ab.size.z / gr)) + 1
	if hs == null:
		misses += 1
		var floor_y := (ab.position.y - low) / gr
		var h := PackedFloat32Array()
		h.resize(nx * nz)
		h.fill(floor_y)
		for si in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
				var ix := int(roundf((v.x - ab.position.x) / gr))
				var iz := int(roundf((v.z - ab.position.z) / gr))
				h[iz * nx + ix] = v.y / gr
		hs = HeightMapShape3D.new()
		hs.map_width = nx
		hs.map_depth = nz
		hs.map_data = h
	_lock.lock()
	_used[key] = hs
	_lock.unlock()
	var body := StaticBody3D.new()
	body.name = String(mi.name) + "_col"
	var cs := CollisionShape3D.new()
	cs.shape = hs
	cs.scale = Vector3.ONE * gr   # uniform: Jolt scales a heightmap only evenly
	cs.position = Vector3(ab.position.x + (nx - 1) * gr * 0.5, 0.0, ab.position.z + (nz - 1) * gr * 0.5)   # a heightmap is centred on its node
	body.add_child(cs)
	mi.add_child(body)
	return hs


## How many indices the mesh draws (its vertices where it has none), without reading it back.
static func _indices(m: Mesh) -> int:
	var n := 0
	for i in m.get_surface_count():
		var am := m as ArrayMesh
		if am == null:
			return m.get_faces().size()
		var ix := am.surface_get_array_index_len(i)
		n += ix if ix > 0 else am.surface_get_array_len(i)
	return n


## The baked shape for this mesh, else a new one. The key is what a changed model changes: bounds and counts.
static func _shape(m: Mesh, kind: String) -> Shape3D:
	var key := "%s %s %d" % [kind, m.get_aabb(), _indices(m)]
	if m is ArrayMesh:
		for i in m.get_surface_count():
			key += " %d" % (m as ArrayMesh).surface_get_array_len(i)
	_lock.lock()
	if not _baking and _baked.is_empty() and ResourceLoader.exists(BAKED):
		_baked = load(BAKED).get_meta("shapes")
	var s: Shape3D = _baked.get(key)
	_lock.unlock()
	if s == null:
		misses += 1
		if kind == "tri":
			s = m.create_trimesh_shape()
			if s:   # null for a mesh with no faces to collide with
				(s as ConcavePolygonShape3D).backface_collision = true   # a wheel or a fall from below never sees a hole
		else:
			s = m.create_convex_shape(true, kind == "simple")
	_lock.lock()
	_used[key] = s
	_lock.unlock()
	return s


## Behind the splash (splash.gd): the physics sorts a baked trimesh's triangles once, on the main thread (1.1 s for them all), and keeps
## the result as long as any body has the shape. So each gets a body in a space of its own, where nothing happens, and goes into the
## game later at no cost, whole. One a call; true when there are none left.
static func presort() -> bool:
	if not _space.is_valid():
		_space = PhysicsServer3D.space_create()
		_lock.lock()
		if _baked.is_empty() and ResourceLoader.exists(BAKED):
			_baked = load(BAKED).get_meta("shapes")
		_unsorted = _baked.values().filter(func(s): return s is ConcavePolygonShape3D or s is HeightMapShape3D)
		_lock.unlock()
	if _unsorted.is_empty():
		return true
	var s: Shape3D = _unsorted.pop_back()
	var b := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(b, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_space(b, _space)
	PhysicsServer3D.body_add_shape(b, s.get_rid())
	_sorted[s] = b
	return _unsorted.is_empty()


## The game is closing.
static func unsort() -> void:
	for b in _sorted.values():
		PhysicsServer3D.free_rid(b)
	_sorted.clear()
	if _space.is_valid():
		PhysicsServer3D.free_rid(_space)
		_space = RID()


## Cut every big trimesh collider under `root` into slices along its longest side, on the same body: the physics sorts a
## shape's triangles on the main thread the moment it goes in (0.7 ms a thousand, 350 ms for the sled run), so whoever
## adds the branch can put the slices in one a frame. Off the tree only; the cut bodies carry the meta "slices".
static func slice(root: Node) -> void:
	for cs: CollisionShape3D in root.find_children("*", "CollisionShape3D", true, false):
		if _sorted.has(cs.shape):
			continue
		if cs.shape is HeightMapShape3D:
			_strips(cs)
			continue
		var whole := cs.shape as ConcavePolygonShape3D
		if whole == null:
			continue
		var f := whole.get_faces()
		var n := ceili(f.size() / 3.0 / SLICE)
		if n < 2:
			continue
		var key := "model %d %s %s %s" % [f.size(), f[0], f[f.size() / 2], f[-1]]   # one that came with its model (the peaks, the rivers): the baked copy is sorted
		_lock.lock()
		if not _used.has(key) and not whole in _used.values():
			_used[key] = whole
		var ready: Shape3D = _baked.get(key)
		_lock.unlock()
		if _sorted.has(ready):
			cs.shape = ready
			continue
		var box := AABB(f[0], Vector3.ZERO)
		for i in range(0, f.size(), 3):
			box = box.expand(f[i])
		var ax := box.get_longest_axis_index()
		var parts: Array[PackedVector3Array] = []
		parts.resize(n)
		for i in range(0, f.size(), 3):
			var k := clampi(int((f[i][ax] - box.position[ax]) / box.size[ax] * n), 0, n - 1)
			parts[k].append(f[i])
			parts[k].append(f[i + 1])
			parts[k].append(f[i + 2])
		var body := cs.get_parent()
		body.set_meta("slices", true)
		for p in parts:
			if p.is_empty():
				continue
			var s := ConcavePolygonShape3D.new()
			s.backface_collision = whole.backface_collision
			s.set_faces(p)
			var c := cs.duplicate() as CollisionShape3D
			c.shape = s
			body.add_child(c)
		body.remove_child(cs)
		cs.free()


## The same for a heightmap, in strips that share their edge row. One that is not square is a trimesh to the physics.
static func _strips(cs: CollisionShape3D) -> void:
	var hs := cs.shape as HeightMapShape3D
	var w := hs.map_width
	var rows := maxi(1, SLICE / (2 * w))
	if w == hs.map_depth or hs.map_depth - 1 <= rows:
		return
	var body := cs.get_parent()
	body.set_meta("slices", true)
	var from := 0
	while from < hs.map_depth - 1:
		var to := mini(from + rows, hs.map_depth - 1)
		var s := HeightMapShape3D.new()
		s.map_width = w
		s.map_depth = to - from + 1
		s.map_data = hs.map_data.slice(from * w, (to + 1) * w)
		var c := cs.duplicate() as CollisionShape3D
		c.shape = s
		c.position.z += ((from + to) - (hs.map_depth - 1)) * 0.5 * cs.scale.z
		body.add_child(c)
		from = to
	body.remove_child(cs)
	cs.free()


## --check: a sliced trimesh keeps every triangle, a sliced heightmap its ground. "" or what is wrong.
static func check_slices() -> String:
	var f := PackedVector3Array()
	for i in SLICE * 2 + 5:
		f.append_array([Vector3(i, 0, 0), Vector3(i + 1, 0, 0), Vector3(i, 1, 1)])
	var tri := ConcavePolygonShape3D.new()
	tri.set_faces(f)
	var hs := HeightMapShape3D.new()
	hs.map_width = 100
	hs.map_depth = 301
	var h := PackedFloat32Array()
	for k in 100 * 301:
		h.append(k / 100)   # each row stands at its own number
	hs.map_data = h
	var root := Node3D.new()
	for shape in [tri, hs]:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.scale = Vector3.ONE * (2.0 if shape == hs else 1.0)
		body.add_child(cs)
		root.add_child(body)
	slice(root)
	var kept := 0
	for cs in root.get_child(0).get_children():
		kept += cs.shape.get_faces().size()
	var bad := ""
	if root.get_child(0).get_child_count() < 3 or kept != f.size():
		bad = "a sliced collider has %d of its %d corners, in %d slices" % [kept, f.size(), root.get_child(0).get_child_count()]
	var row := 0
	for cs in root.get_child(1).get_children():
		var d: int = cs.shape.map_depth
		if cs.shape.map_data[0] != row or not is_equal_approx(cs.position.z - (d - 1), (row - 150) * 2.0):
			bad = "a heightmap's strip from row %d is out of place" % row
		row += d - 1
	if row != 300:
		bad = "a heightmap's strips end at row %d of 300" % row
	root.free()
	return bad


static func bake() -> Error:
	var r := Resource.new()
	r.set_meta("shapes", _used)
	return ResourceSaver.save(r, BAKED, ResourceSaver.FLAG_COMPRESS)
