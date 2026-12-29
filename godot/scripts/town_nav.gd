class_name TownNav
extends NavigationRegion3D
## Maplewood Falls' walkable ground for townsfolk (town life, docs/superpowers/specs/2026-12-12-town-life-design.md):
## the street, sidewalks, square, lanes and the shop floors through their doors. Baked offline from the town's static
## colliders (town.gd's Solids, the ground's and the shops' static_collision.gd shapes) into BAKED, so streaming the
## town in never bakes. town.gd adds it as `Nav`. Rebake when the town map changes:
## `godot_console --headless --path godot -- --inn --bake-town-nav` (the town_life check fails on a stale one).

const BAKED := "res://data/town_nav.res"
const WEST := -45.0   ## the gas station stands past the layout box's west edge (-20): bake out to here
const SRC := "town_nav_src"   ## the group the bake parses: the town node and everything under it, never the road
## The asphalt (the street, lanes and the mountain road's end) is baked into its own region, `Road`, which costs ROAD_COST
## times as much to walk and ROAD_ENTER m extra to step onto: nobody walks along it where there's any other way (Main
## Street's stone bridge has no sidewalk), and a road crossed off a crossing is crossed square (the least asphalt). Made
## costlier, the sidewalks' gaps at junction mouths sent walks zigzagging three times as far. Crossings are cheaper still:
## NavigationLinks from kerb to kerb, straight across, about every SPACING m (CROSSINGS, found at bake time from the kerb edges between the two halves). Painted
## lines lie on the asphalt, so they count as road too.
const BAKED_ROAD := "res://data/town_nav_road.res"
const CROSSINGS := "res://data/town_crossings.json"
const ROAD_MATS := {"Asphalt": true, "RoadAsphalt": true, "EdgeLine": true, "RoadDash": true, "LaneDash": true, "BayLine": true, "ParkPaint": true}
const ROAD_COST := 4.0
const ROAD_ENTER := 2.0
const CROSS_ENTER := 3.0   ## m: a crossing costs a little more than its width, so nobody zigzags over the road
const CROSS_COST := 3.0    ## times as much to walk as a sidewalk: people cross where they need to, not back and forth
const SPACING := 7.0   ## m: at 10 a crossing over one road kept its neighbour over the next one out (the square)
const WIDEST := 17.5   ## m: Main Street is 16.8 kerb to kerb over its parking lanes
const GRID := 0.25

const CELL := 0.5    ## m: walk_point's lookup grid
const REACH := 0.3   ## m: how far off the walkable ground the grid still answers (its callers care about 0.2 and 0.25)

var crossings: Array = []   ## [[a, b], ...] kerb to kerb, region space
var _cells := {}            ## Vector2i -> PackedVector3Array: the triangles (three points each) within REACH of the cell, region space


func _init() -> void:
	name = "Nav"
	if ResourceLoader.exists(BAKED):   # loaded on world.gd's worker thread (town.gd _dress)
		navigation_mesh = load(BAKED)
		_cells = cells_of(navigation_mesh)
	var road := NavigationRegion3D.new()
	road.name = "Road"
	road.travel_cost = ROAD_COST
	road.enter_cost = ROAD_ENTER
	if ResourceLoader.exists(BAKED_ROAD):
		road.navigation_mesh = load(BAKED_ROAD)
	add_child(road)
	if FileAccess.file_exists(CROSSINGS):
		for c in JSON.parse_string(FileAccess.get_file_as_string(CROSSINGS)):
			var a := Vector3(c[0], c[1], c[2])
			var b := Vector3(c[3], c[4], c[5])
			crossings.append([a, b])
			var l := NavigationLink3D.new()
			l.start_position = a
			l.end_position = b
			l.bidirectional = true
			l.enter_cost = CROSS_ENTER
			l.travel_cost = CROSS_COST
			add_child(l)


## The closest point on the walkable ground, never the road (world space in and out). The navigation server looks through all
## 14,000 polygons (0.3 ms), and every walker asks up to three times a tick, so the grid answers near the ground.
## `near`: the caller only wants a point within REACH; with none, it gets one a metre off instead of the slow search.
func walk_point(p: Vector3, near := false) -> Vector3:
	var l := global_transform.affine_inverse() * p
	var tris: PackedVector3Array = _cells.get(Vector2i(floori(l.x / CELL), floori(l.z / CELL)), PackedVector3Array())
	var best := l
	var best_d := REACH * REACH
	var found := false
	for i in range(0, tris.size(), 3):
		var q := _on_triangle(l, tris[i], tris[i + 1], tris[i + 2])
		var d := l.distance_squared_to(q)
		if d < best_d:
			best_d = d
			best = q
			found = true
	if found:
		return global_transform * best
	return p + Vector3.RIGHT if near else NavigationServer3D.region_get_closest_point(get_rid(), p)


static func _on_triangle(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var n := (b - a).cross(c - a).normalized()
	var q := p - n * n.dot(p - a)
	if (b - a).cross(q - a).dot(n) >= 0.0 and (c - b).cross(q - b).dot(n) >= 0.0 and (a - c).cross(q - c).dot(n) >= 0.0:
		return q
	var e := Geometry3D.get_closest_point_to_segment(p, a, b)
	for f: Vector3 in [Geometry3D.get_closest_point_to_segment(p, b, c), Geometry3D.get_closest_point_to_segment(p, c, a)]:
		if p.distance_squared_to(f) < p.distance_squared_to(e):
			e = f
	return e


## walk_point's lookup grid for one navmesh (see _cells).
static func cells_of(nm: NavigationMesh) -> Dictionary:
	var cells := {}
	var vs := nm.get_vertices()
	for i in nm.get_polygon_count():
		var poly := nm.get_polygon(i)
		for k in range(1, poly.size() - 1):
			var tri := PackedVector3Array([vs[poly[0]], vs[poly[k]], vs[poly[k + 1]]])
			var lo := tri[0].min(tri[1]).min(tri[2]) - Vector3.ONE * REACH
			var hi := tri[0].max(tri[1]).max(tri[2]) + Vector3.ONE * REACH
			for x in range(floori(lo.x / CELL), floori(hi.x / CELL) + 1):
				for z in range(floori(lo.z / CELL), floori(hi.z / CELL) + 1):
					cells.get_or_add(Vector2i(x, z), PackedVector3Array()).append_array(tri)
	return cells


## Squared distance from `l` (region space) to the nearest ground in `cells`; REACH * REACH when there is none that close.
static func near_sq(cells: Dictionary, l: Vector3) -> float:
	var tris: PackedVector3Array = cells.get(Vector2i(floori(l.x / CELL), floori(l.z / CELL)), PackedVector3Array())
	var best := REACH * REACH
	for i in range(0, tris.size(), 3):
		best = minf(best, l.distance_squared_to(_on_triangle(l, tris[i], tris[i + 1], tris[i + 2])))
	return best


## Bake the streamed-in town (in the tree) and save it to BAKED. `extra`: other zones whose ground joins the town's
## (the road zone: the street west of the town box and the gas station's forecourt meet it there).
static func bake(town: Node3D, extra: Array = []) -> Error:
	for d in town.find_children("*", "Node", true, false):   # every shop door wide open, held there (DoorSwing shuts with nobody near)
		if d is DoorSwing:
			d.set_physics_process(false)
			d.hinge.rotation.y = DoorSwing.OPEN
	var r := town.get_node("Nav") as TownNav
	var nm := NavigationMesh.new()
	nm.cell_size = 0.1   # project navigation/3d/default_cell_size and _height
	nm.cell_height = 0.05
	nm.agent_height = 1.7
	nm.agent_radius = 0.2   # two cells, slimmer than the inn's 0.3 (0.22 rounds up to 0.3): the gaps behind shop counters are narrow
	nm.agent_max_climb = 0.3
	nm.agent_max_slope = 40.0
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 0xFFFFFFFF & ~Fire.DOOR_BLOCK
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nm.geometry_source_group_name = SRC
	var box: Array = town.layout.get("box", [-20, 110, -96, 42])   # town_layout.json: x min, x max, z min, z max
	var x0 := minf(float(box[0]), WEST)
	nm.filter_baking_aabb = AABB(Vector3(x0, -6, box[2]), Vector3(box[1] - x0, 30, box[3] - box[2]))
	for n in [town] + extra:
		n.add_to_group(SRC)
	r.navigation_mesh = nm
	r.bake_navigation_mesh(false)
	for n in [town] + extra:
		n.remove_from_group(SRC)
	for d in town.find_children("*", "Node", true, false):
		if d is DoorSwing:
			d.set_physics_process(true)
	if nm.get_polygon_count() == 0:
		push_error("town nav: the bake came out empty")
		return ERR_CANT_CREATE
	var parts := _split(nm, r, [town] + extra)
	var cross := _crossings(parts[0], parts[1], parts[2])
	print("town nav: %d polygons, %d of them road, %d crossings" % [nm.get_polygon_count(), parts[1].get_polygon_count(), cross.size()])
	var f := FileAccess.open(CROSSINGS, FileAccess.WRITE)
	if f == null:
		return ERR_CANT_CREATE
	f.store_string(JSON.stringify(cross.map(func(c): return [snappedf(c[0].x, 0.01), snappedf(c[0].y, 0.01), snappedf(c[0].z, 0.01), snappedf(c[1].x, 0.01), snappedf(c[1].y, 0.01), snappedf(c[1].z, 0.01)])))
	f.close()
	var err := ResourceSaver.save(parts[1], BAKED_ROAD, ResourceSaver.FLAG_COMPRESS)
	return err if err else ResourceSaver.save(parts[0], BAKED, ResourceSaver.FLAG_COMPRESS)


## Crossings: from every kerb edge (one a walk polygon and a road polygon share), every 1.5 m, straight out over the
## asphalt (the grid) to the first ground that isn't road, landing on a walk polygon 2.5 to WIDEST m off. The shortest win
## (the most nearly square to the kerb), none within SPACING m of another. The last bake's that still work come first.
static func _crossings(walk: NavigationMesh, road: NavigationMesh, grid: Dictionary) -> Array:
	var vs := walk.get_vertices()
	var road_edge := {}   # Vector2i(min, max) vertex ids -> the road polygon's middle
	for i in road.get_polygon_count():
		var p := road.get_polygon(i)
		var c := Vector3.ZERO
		for k in p:
			c += vs[k]
		c /= p.size()
		for k in p.size():
			road_edge[Vector2i(mini(p[k], p[(k + 1) % p.size()]), maxi(p[k], p[(k + 1) % p.size()]))] = c
	var cells := {}   # Vector2i (2 m) -> walk polygon ids touching it
	for i in walk.get_polygon_count():
		var p := walk.get_polygon(i)
		var lo := Vector2(INF, INF)
		var hi := -lo
		for k in p:
			lo = lo.min(Vector2(vs[k].x, vs[k].z))
			hi = hi.max(Vector2(vs[k].x, vs[k].z))
		for gx in range(floori(lo.x / 2.0), floori(hi.x / 2.0) + 1):
			for gz in range(floori(lo.y / 2.0), floori(hi.y / 2.0) + 1):
				cells.get_or_add(Vector2i(gx, gz), []).append(i)
	var cand := []
	for i in walk.get_polygon_count():
		var p := walk.get_polygon(i)
		for k in p.size():
			var key := Vector2i(mini(p[k], p[(k + 1) % p.size()]), maxi(p[k], p[(k + 1) % p.size()]))
			if not road_edge.has(key):
				continue
			var A := vs[p[k]]
			var B := vs[p[(k + 1) % p.size()]]
			var e := Vector3(B.x - A.x, 0, B.z - A.z)
			if e.length() < 0.05:
				continue
			var n := Vector3(-e.z, 0, e.x).normalized()
			if n.dot(road_edge[key] - A) < 0.0:
				n = -n
			for t in range(maxi(1, int(e.length() / 1.5))):
				var P := A.lerp(B, (t + 0.5) / maxi(1, int(e.length() / 1.5)))
				var s := 0.3
				while s < WIDEST and grid.has(Vector2i(floori((P.x + n.x * s) / GRID), floori((P.z + n.z * s) / GRID))):
					s += GRID
				if s < 2.5 or s >= WIDEST:
					continue
				var Q := P + n * (s + 0.35)
				var h := _walk_y(walk, vs, cells, Q)
				if is_nan(h) or absf(h - P.y) > 1.0:   # nothing there, or a roof
					continue
				cand.append([P, Vector3(Q.x, h, Q.z), s])
	print("town nav: %d crossing candidates" % cand.size())
	cand.sort_custom(func(a, b): return a[2] < b[2])
	var out := []
	var was = JSON.parse_string(FileAccess.get_file_as_string(CROSSINGS)) if FileAccess.file_exists(CROSSINGS) else []
	for c in was if was is Array else []:   # the last bake's, while both ends still meet a walk: a small change elsewhere must not move the town's crossings
		var a := Vector3(c[0], c[1], c[2])
		var b := Vector3(c[3], c[4], c[5])
		var back := (a - b).slide(Vector3.UP).normalized()
		var ya := NAN
		var on := a
		for off in [0.0, 0.1, 0.3, 0.5]:   # the kerb's edge moves a little from bake to bake; some walks are only 0.2 m deep there
			if is_nan(ya):
				on = a + back * off   # on the walk itself: left out on the asphalt, the link joins the road and nobody takes it
				ya = _walk_y(walk, vs, cells, on)
		var yb := _walk_y(walk, vs, cells, b)
		if not is_nan(ya) and not is_nan(yb) and absf(ya - a.y) < 1.0 and absf(yb - b.y) < 1.0:
			out.append([Vector3(on.x, ya, on.z), b])
	print("town nav: kept %d of the last bake's %d crossings" % [out.size(), was.size() if was is Array else 0])
	for c in cand:
		var mid: Vector3 = (c[0] + c[1]) / 2.0
		if out.all(func(o): return ((o[0] + o[1]) / 2.0).distance_to(mid) > SPACING):
			out.append([c[0], c[1]])
	return out


## The height of the walk polygon under Q (x and z), or NAN if none.
static func _walk_y(walk: NavigationMesh, vs: PackedVector3Array, cells: Dictionary, Q: Vector3) -> float:
	for i in cells.get(Vector2i(floori(Q.x / 2.0), floori(Q.z / 2.0)), []):
		var p := walk.get_polygon(i)
		var sgn := 0.0
		var inside := true
		var y := 0.0
		for k in p.size():
			var a := vs[p[k]]
			var b := vs[p[(k + 1) % p.size()]]
			var c := (b.x - a.x) * (Q.z - a.z) - (b.z - a.z) * (Q.x - a.x)
			y += a.y
			if absf(c) > 1e-6:
				if sgn == 0.0:
					sgn = signf(c)
				elif signf(c) != sgn:
					inside = false
					break
		if inside:
			return y / p.size()
	return NAN


## The baked mesh in two: polygons on asphalt (their middle over a road surface's triangle) and the rest. Shared corners
## keep the same positions, so the two regions join edge to edge.
static func _split(nm: NavigationMesh, r: Node3D, zones: Array) -> Array:
	var grid := {}   # Vector2i (GRID m cells, region space) -> true over asphalt
	for z in zones:
		for mi in (z as Node).find_children("*", "MeshInstance3D", true, false):
			var m := (mi as MeshInstance3D).mesh
			if m == null or not (mi as MeshInstance3D).is_visible_in_tree():
				continue
			for s in m.get_surface_count():
				var mat := m.surface_get_material(s)
				if mat == null or not ROAD_MATS.has(mat.resource_name):
					continue
				var xf: Transform3D = r.global_transform.affine_inverse() * (mi as MeshInstance3D).global_transform
				var a := m.surface_get_arrays(s)
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
				for t in range(0, idx.size(), 3):
					_fill(grid, xf * v[idx[t]], xf * v[idx[t + 1]], xf * v[idx[t + 2]])
	var walk := _empty_like(nm)
	var road := _empty_like(nm)
	var vs := nm.get_vertices()
	walk.vertices = vs
	road.vertices = vs
	for i in nm.get_polygon_count():
		var p := nm.get_polygon(i)
		var c := Vector3.ZERO
		for k in p:
			c += vs[k]
		c /= p.size()
		(road if grid.has(Vector2i(floori(c.x / GRID), floori(c.z / GRID))) else walk).add_polygon(p)
	return [walk, road, grid]


## Mark every grid cell whose middle lies in the triangle (x and z only).
static func _fill(grid: Dictionary, a: Vector3, b: Vector3, c: Vector3) -> void:
	var A := Vector2(a.x, a.z)
	var B := Vector2(b.x, b.z)
	var C := Vector2(c.x, c.z)
	var d := (B - A).cross(C - A)
	if absf(d) < 1e-6:
		return
	for gx in range(floori(minf(A.x, minf(B.x, C.x)) / GRID), floori(maxf(A.x, maxf(B.x, C.x)) / GRID) + 1):
		for gz in range(floori(minf(A.y, minf(B.y, C.y)) / GRID), floori(maxf(A.y, maxf(B.y, C.y)) / GRID) + 1):
			var P := Vector2((gx + 0.5) * GRID, (gz + 0.5) * GRID)
			var u := (B - P).cross(C - P) / d
			var v := (C - P).cross(A - P) / d
			if u >= 0.0 and v >= 0.0 and u + v <= 1.0:
				grid[Vector2i(gx, gz)] = true


static func _empty_like(nm: NavigationMesh) -> NavigationMesh:
	var o := NavigationMesh.new()
	o.cell_size = nm.cell_size
	o.cell_height = nm.cell_height
	o.agent_height = nm.agent_height
	o.agent_radius = nm.agent_radius
	o.agent_max_climb = nm.agent_max_climb
	o.agent_max_slope = nm.agent_max_slope
	return o
