extends Node3D
## Maplewood Falls, the town at the end of the mountain road (Christian's map, 2026-12-06): a waterfall drops off a rocky
## ridge in the north into a river that winds south through town into a frozen lake with docks. The street the road comes
## in on carries on east as Main Street, over a stone bridge, to the market square (gazebo, cocoa stalls, the big pine)
## with the town hall on its north side. Lanes curve off it to the houses, a covered bridge, the falls overlook and the
## mill, the chapel, and the lake. world.gd streams this in as a zone (`zone`), placed by the road's TownAt empty.
## Models: build_town.py + town_map.py (Town_ground, Town_buildings, the shops, Town_inn, Town_welcome) and the clay_*.glb you see over them;
## town_map.py also writes data/town_layout.json: where the shops, inn and sign stand, the buildings' box colliders, the
## lamps, the traffic lights, the trees and the invisible walls round the town. The buildings have outsides only.

const LAYOUT := "res://data/town_layout.json"
const LAMP := preload("res://scenes/lamp.tscn")
const LAMP_SCRIPT := preload("res://scripts/lamp.gd")
const SIGNAL := preload("res://scenes/signal.tscn")
const OLD_RIVER := ["RiverIce", "LakeIce", "CliffFace", "CliffBoulders", "CliffSnow", "FallsIce", "SpringRocks", "LakeSnow", "NoColFoam", "NoColFalls"]
const WATER := preload("res://shaders/town_water.gdshader")
const FALLS_WATER := preload("res://shaders/falls_water.gdshader")

## The town sign's uplights: the street lamps' tint (lamp.tscn), aimed at the board's middle (its SignAim empty).
const UPLIGHT := Color(1, 0.8, 0.55)

var zone := false   ## set by world.gd
var layout := {}
var _dressed := false


## world.gd, on its worker thread before the town is split into pieces: placements, signs, lamps, trees, colliders.
func prepare_zone() -> void:
	_dress()


func _ready() -> void:
	add_to_group("music_town")
	if not _dressed:
		_dress()


func _dress() -> void:
	_dressed = true
	var f := FileAccess.open(LAYOUT, FileAccess.READ)
	layout = JSON.parse_string(f.get_as_text()) if f else {}
	var place: Dictionary = layout.get("place", {})
	for k in place:   # the shops, the inn, its sign and the square's pine
		var n := get_node_or_null(String(k)) as Node3D
		if n:
			var p: Dictionary = place[k]
			n.transform = Transform3D(Basis(Vector3.UP, float(p.yaw)), Vector3(float(p.x), float(p.y), float(p.z)))
	for room in find_children("Inside", "Node3D", true, false):   # the shops' rooms, behind walls that cast already
		for g: GeometryInstance3D in room.find_children("*", "GeometryInstance3D", true, false):
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	RoadLook.dress(self, true)
	_uplights(get_node("Welcome"))
	_houses()
	_water()
	_trees()
	_solids()
	add_child(TownNav.new())    # the townsfolk's walkable ground, baked (town_nav.gd)
	add_child(TownLife.new())   # the townsfolk (town_life.gd)
	add_child(TownSmoke.new())   # the chimneys, by who is home; pigeons and crows; powder blown about in a gust
	add_child(TownBirds.new())
	add_child(TownGusts.new())
	add_child(TownTraffic.new())   # other people's cars
	for l in layout.get("lamps", []):
		var lamp := LAMP.instantiate()
		lamp.transform = Transform3D(Basis(Vector3.UP, float(l.yaw)), Vector3(float(l.x), 0.15, float(l.z)))
		lamp.late = clampf(remap(float(l.x), -20.0, 190.0, 0.0, 0.4), 0.0, 0.4)   # 40 s from one end of town to the other
		add_child(lamp)
	for e in find_children("BridgeLight_*", "", true, false):   # the covered bridge's string lights (town_map.py): the lamps' warm light, on at dusk
		var bl := Node3D.new()
		var model := Node3D.new()
		model.name = "Model"
		bl.add_child(model)
		var o := OmniLight3D.new()
		o.name = "Light"
		o.light_color = Color(1, 0.8, 0.55)
		o.light_energy = 0.9
		o.omni_range = 6.0
		o.omni_attenuation = 1.4
		bl.add_child(o)
		bl.set_script(LAMP_SCRIPT)
		bl.late = 0.1
		e.add_child(bl)
	for l in layout.get("signals", []):   # the traffic lights where Main Street meets the square (traffic_signal.gd)
		var sg := SIGNAL.instantiate()
		sg.group = int(l.group)
		sg.transform = Transform3D(Basis(Vector3.UP, float(l.yaw)), Vector3(float(l.x), 0.14, float(l.z)))
		add_child(sg)


## A spotlight in each Uplight empty, aimed at the sign's text (both are children of the model's root, so local maths
## works on the worker thread, before the town is in the tree).
func _uplights(sign: Node) -> void:
	var text := sign.find_child("SignAim", true, false) as Node3D
	for e in sign.find_children("Uplight*", "", true, false):
		var at := e as Node3D
		var spot := SpotLight3D.new()
		spot.light_color = UPLIGHT
		spot.light_energy = 0.45
		spot.spot_range = 5.0
		spot.spot_angle = 55.0
		spot.spot_attenuation = 0.5
		spot.shadow_enabled = false
		var aim: Vector3 = text.position - at.position
		spot.transform = Transform3D(Basis.looking_at(aim, Vector3.UP), at.position)
		at.get_parent().add_child(spot)


## The river, the pool, the lake's open patch, the stream over the lip on town_water.gdshader, the falls and their pool on falls_water.gdshader.
func _water() -> void:
	for n in OLD_RIVER:   # clay now (build_river.py): these stay for their colliders and the snow's and the footsteps' sake
		for mi in $Ground.find_children(n + "*", "MeshInstance3D", true, false):
			mi.visible = false
	for mi in $Ground.find_children("NoCol*", "MeshInstance3D", true, false):
		var m := ShaderMaterial.new()
		m.shader = WATER
		var n := String(mi.name)
		if n.begins_with("NoColFalls") or n.begins_with("NoColFoam"):
			continue
		elif n.begins_with("NoColPool"):   # the falls land in it (falls_spray.gd)
			m.shader = FALLS_WATER
		elif n.begins_with("NoColRiver") or n.begins_with("NoColStream"):
			m.set_shader_parameter("flow", 0.18)
		for s in mi.mesh.get_surface_count():
			mi.set_surface_override_material(s, m)
		if n.begins_with("NoColRiver") or n.begins_with("NoColStream") or n.begins_with("NoColPool"):
			Shallows.add(mi)
	var road := preload("res://scripts/mountain_road.gd")
	add_child(road.solid_ground(road.river_snow("Town")))
	var falls := find_child("TownFalls", true, false) as MeshInstance3D   # build_river.py's, over town_map.py's flat one
	var fm := ShaderMaterial.new()
	fm.shader = FALLS_WATER
	fm.set_shader_parameter("kind", 2)
	fm.set_shader_parameter("grain", 0.62)
	falls.material_override = fm
	FallsSpray.on(falls, $Ground.find_child("NoColPoolWater*", true, false), 0.62, 5.0, 80.0, -8.0, true)


## The woods round the town and on the ridge, and young pines in the yards (town_map.py picks the spots).
func _trees() -> void:
	var spots := {}
	for t in layout.get("trees", []):
		if Station.covers(Vector3(float(t.x), float(t.y), float(t.z))):
			continue
		var kind = int(t.kind) if not (t.kind is String) else "Tree_young"
		var b := Basis(Vector3.UP, float(t.r)).scaled(Vector3.ONE * float(t.s))
		spots.get_or_add(kind, []).append(Transform3D(b, Vector3(float(t.x), float(t.y), float(t.z))))
	var woods := Node3D.new()
	woods.name = "Woods"
	add_child(woods)
	Pines.plant(woods, spots, func(_xf): return true)
	_maples(woods)
	var src := (load("res://assets/models/trees.gltf") as PackedScene).instantiate()
	var tree := MeshInstance3D.new()   # the square's big pine
	tree.mesh = Pines.look("Tree_pine1", (src.find_child("Tree_pine1Mesh", true, false) as MeshInstance3D).mesh)
	tree.scale = Vector3.ONE * 1.6
	$SquareTree.add_child(tree)
	src.free()


## The maples through the town and the old giant on the cul-de-sac's island (town_map.py LAYOUT maples, build_maples.py),
## one MultiMesh a kind and cluster, and a trunk to walk into each.
func _maples(parent: Node3D) -> void:
	var src := (load("res://assets/models/road_maples.glb") as PackedScene).instantiate()
	Pines.maple_leaves(src)
	var by_kind := {}
	var body := StaticBody3D.new()
	body.name = "MapleTrunks"
	parent.add_child(body)
	for t in layout.get("maples", []):
		var xf := Transform3D(Basis(Vector3.UP, float(t.r)).scaled(Vector3.ONE * float(t.s)), Vector3(float(t.x), float(t.y), float(t.z)))
		by_kind.get_or_add([String(t.kind), floori(xf.origin.x / Pines.CELL), floori(xf.origin.z / Pines.CELL)], []).append(xf)   # clusters, as the pines
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = float(t.trunk) * float(t.s)
		cyl.height = 3.0
		cs.shape = cyl
		cs.position = xf.origin + Vector3.UP * 1.5
		body.add_child(cs)
	for kind in by_kind:
		var mi := src.find_child(kind[0] + "Mesh", true, false) as MeshInstance3D
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mi.mesh
		mm.instance_count = by_kind[kind].size()
		for i in by_kind[kind].size():
			mm.set_instance_transform(i, by_kind[kind][i] * mi.transform)
		var inst := MultiMeshInstance3D.new()
		inst.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # MultiMesh: see PERF.md, the render thread
		inst.name = "%s_%d_%d" % kind
		inst.multimesh = mm
		parent.add_child(inst)
	for k in 3:   # their fallen leaves on the snow, all through the town (town_map.py LAYOUT litter: x, y, z, turn, size)
		var spots: Array = layout.get("litter", []).filter(func(l): return int(l[5]) == k + 1)
		var mi := src.find_child("MapleLitter_%dMesh" % (k + 1), true, false) as MeshInstance3D
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mi.mesh
		mm.instance_count = spots.size()
		for i in spots.size():
			var l: Array = spots[i]
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(l[3])).scaled(Vector3.ONE * float(l[4])), Vector3(float(l[0]), float(l[1]), float(l[2]))))
		var inst := MultiMeshInstance3D.new()
		inst.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # MultiMesh: see PERF.md, the render thread
		inst.name = "Litter%d" % (k + 1)
		inst.multimesh = mm
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(inst)
	src.free()


## The houses, the mill and the boathouse in clay (build_houses.py), each over its shell; a home's front door goes on the
## hinge town_home.gd swings.
func _houses() -> void:
	for b in layout.get("buildings", []):
		var clay := get_node_or_null("Houses/" + String(b.key)) as Node3D
		if clay == null:
			continue
		var basis := Basis(Vector3.UP, float(b.yaw))
		clay.transform = Transform3D(basis, Vector3(float(b.x), 0.12, float(b.z)) + basis.z * float(b.d) / 2.0)
		var leaf := clay.find_child("HomeLeafClay*", true, false) as Node3D
		if leaf:
			leaf.owner = null
			leaf.reparent($Buildings.find_child("Bld_" + String(b.key), true, false).find_child("HomeDoor*", false, false), false)
			leaf.transform = Transform3D.IDENTITY


## Box colliders for the buildings (their meshes have none: thousands of siding boards) and the walls round the town.
func _solids() -> void:
	var body := StaticBody3D.new()
	body.name = "Solids"
	add_child(body)
	for b in layout.get("buildings", []):
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(float(b.w), float(b.h), float(b.d))
		cs.shape = bx
		cs.transform = Transform3D(Basis(Vector3.UP, float(b.yaw)), Vector3(float(b.x), 0.12 + float(b.h) / 2.0, float(b.z)))
		body.add_child(cs)
	for w in layout.get("walls", []):
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(float(w.sx), float(w.h), float(w.sz))
		cs.shape = bx
		cs.position = Vector3(float(w.x), float(w.h) / 2.0 - 4.0, float(w.z))
		body.add_child(cs)
