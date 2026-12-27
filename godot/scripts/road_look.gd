class_name RoadLook
## The look of every road: winter asphalt and its worn paint (shaders/road.gdshader, road_paint.gdshader) in place of the
## models' own materials. mountain_road.gd and town.gd call dress() on the worker thread, before the zone enters the tree.

const ROAD := preload("res://shaders/road.gdshader")
const PAINT := preload("res://shaders/road_paint.gdshader")
const GRAIN := preload("res://assets/roads/grain.png")
const EDGES := [preload("res://assets/roads/edge_mountain.png"), preload("res://assets/roads/edge_town.png")]
const RECTS := [Rect2(-184, 50, 345, 498), Rect2(-22, -75, 223, 185)]   ## what tools/bake_road_maps.py printed
const ASPHALTS := ["RoadAsphalt", "Asphalt"]
const PAINTS := ["RoadDash", "EdgeLine", "LaneDash", "ParkPaint"]


## Returns how many surfaces it dressed.
static func dress(root: Node, town: bool) -> int:
	var made := {}
	var n := 0
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null or not (mat.resource_name in ASPHALTS or mat.resource_name in PAINTS):
				continue
			var lane := not town and not String(mi.name).begins_with("Road_surface_pad")   # a turnaround's UVs lie flat
			var key := [mat.resource_name, lane]
			if not made.has(key):
				made[key] = _make(mat, town, lane)
			mi.set_surface_override_material(i, made[key])
			n += 1
	return n


static func _make(mat: BaseMaterial3D, town: bool, lane: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var asphalt := mat.resource_name in ASPHALTS
	m.shader = ROAD if asphalt else PAINT
	m.resource_name = mat.resource_name
	var r: Rect2 = RECTS[int(town)]
	m.set_shader_parameter("grain_tex", GRAIN)
	m.set_shader_parameter("edge_tex", EDGES[int(town)])
	m.set_shader_parameter("edge_rect", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	m.set_shader_parameter("town", town)
	if asphalt:
		m.set_shader_parameter("lane", lane)
	else:
		m.set_shader_parameter("paint", mat.albedo_color)
	return m


## The maps still fit the models: every metre of the road's centreline lies well inside the mountain map's asphalt, 9 m to
## each side is bare somewhere along it, and both zones are dressed. "" when all is well.
static func check(road: Node3D, path: Array[Vector3], town: Node3D) -> String:
	for zone: Node3D in [road, town]:
		var dressed := zone.find_children("*", "MeshInstance3D", true, false).filter(func(mi: MeshInstance3D) -> bool:
			var m := mi.get_surface_override_material(0) as ShaderMaterial if mi.mesh and mi.mesh.get_surface_count() > 0 else null
			return m != null and m.shader in [ROAD, PAINT])
		if dressed.size() < 5:
			return "only %d road meshes of %s have the road's look" % [dressed.size(), zone.name]
	var img: Image = EDGES[0].get_image()
	var r: Rect2 = RECTS[0]
	var bare := 0
	for p in path:
		var at := (Vector2(p.x, p.z) - r.position) / r.size * Vector2(img.get_size())
		if img.get_pixelv(Vector2i(at)).r * 4.0 < 1.8:
			return "edge_mountain.png does not fit the road at %s: run tools/bake_road_maps.py" % p
		bare += int(img.get_pixelv(Vector2i(at + Vector2(36, 0)).clamp(Vector2i.ZERO, img.get_size() - Vector2i.ONE)).r == 0.0)
	if bare < path.size() / 2:
		return "edge_mountain.png has asphalt beside the road: run tools/bake_road_maps.py"
	return ""
