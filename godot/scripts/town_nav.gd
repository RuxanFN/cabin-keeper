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


func _init() -> void:
	name = "Nav"
	if ResourceLoader.exists(BAKED):   # loaded on world.gd's worker thread (town.gd _dress)
		navigation_mesh = load(BAKED)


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
	print("town nav: %d polygons" % nm.get_polygon_count())
	return ResourceSaver.save(nm, BAKED, ResourceSaver.FLAG_COMPRESS)
