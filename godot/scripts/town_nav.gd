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
## times as much to walk and ROAD_ENTER m extra to step onto: paths keep to sidewalks, lanes' edges and squares, and cross
## a road short and straight. Painted lines lie on the asphalt, so they count as road too.
const BAKED_ROAD := "res://data/town_nav_road.res"
const ROAD_MATS := {"Asphalt": true, "RoadAsphalt": true, "EdgeLine": true, "RoadDash": true, "LaneDash": true, "BayLine": true}
const ROAD_COST := 2.5
const ROAD_ENTER := 1.0
const GRID := 0.25


func _init() -> void:
	name = "Nav"
	if ResourceLoader.exists(BAKED):   # loaded on world.gd's worker thread (town.gd _dress)
		navigation_mesh = load(BAKED)
	var road := NavigationRegion3D.new()
	road.name = "Road"
	road.travel_cost = ROAD_COST
	road.enter_cost = ROAD_ENTER
	if ResourceLoader.exists(BAKED_ROAD):
		road.navigation_mesh = load(BAKED_ROAD)
	add_child(road)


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
	print("town nav: %d polygons, %d of them road" % [nm.get_polygon_count(), parts[1].get_polygon_count()])
	var err := ResourceSaver.save(parts[1], BAKED_ROAD, ResourceSaver.FLAG_COMPRESS)
	return err if err else ResourceSaver.save(parts[0], BAKED, ResourceSaver.FLAG_COMPRESS)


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
	return [walk, road]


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
