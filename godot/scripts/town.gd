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
## The light of the lanterns and sign lamps modelled on the fronts (clay_*.glb: BakeryLamp, PorchFlame...), in each building's own space, its
## front at z 0: a step out from the wall, so it falls on the wall, the sign and the ground. A pair of lamps shares one. The cinema, the
## arcade, the gas station, the station and the inn have their own.
const WALL_LIGHTS := {
	"Bakery": [Vector3(0, 4.1, 1.2)], "Cafe": [Vector3(0, 4.1, 1.2)], "Burger": [Vector3(-2.3, 2.4, 1.2), Vector3(2.3, 2.4, 1.2)],
	"Church": [Vector3(-1.4, 2.7, 0.9), Vector3(1.4, 2.7, 0.9)], "Clothing": [Vector3(0, 2.8, 1.3)],
	"Diner": [Vector3(-3.0, 2.7, 1.2), Vector3(2.5, 2.7, 1.2)], "Doctor": [Vector3(0.9, 2.2, 1.1)],
	"Fire": [Vector3(-4.0, 2.7, 1.2), Vector3(2.2, 2.5, 1.2)], "Grocery": [Vector3(0, 2.5, 1.4), Vector3(0, 3.9, 1.5)],
	"Hardware": [Vector3(0, 2.5, 1.0)], "Library": [Vector3(-1.45, 2.6, 1.0), Vector3(1.45, 2.6, 1.0)],
	"Music": [Vector3(0.2, 4.8, 1.2), Vector3(3.5, 2.3, 1.0)], "Pets": [Vector3(-2.6, 2.6, 1.3), Vector3(2.6, 2.6, 1.3)],
	"Pizza": [Vector3(0.9, 2.2, 1.1)], "Police": [Vector3(-2.0, 2.6, 2.0), Vector3(2.0, 2.6, 2.0)], "Post": [Vector3(-1.7, 2.1, 1.0)],
	"Records": [Vector3(0, 2.5, 1.0)], "TownHall": [Vector3(-1.45, 3.1, 1.0), Vector3(1.45, 3.1, 1.0)],
	"Inn": [Vector3(-4.2, 2.6, 0.9), Vector3(4.2, 2.6, 0.9), Vector3(-3.4, 5.4, 3.4), Vector3(3.4, 5.4, 3.4)],
	"IceCream": [Vector3(-2.4, 2.5, 1.3), Vector3(2.4, 2.5, 1.3), Vector3(-0.2, 6.0, 1.6)],
	"mill": [Vector3(-0.95, 2.1, 0.8)], "boathouse": [Vector3(1.9, 2.5, 0.8)],
	"house01": [PORCH], "house02": [PORCH], "house03": [PORCH], "house04": [PORCH], "house06": [PORCH],
	"house08": [PORCH], "house09": [PORCH], "house12": [PORCH], "house14": [PORCH], "house15": [PORCH],
}
## The windows over the river that are always lit (ShopGlass in town_buildings.glb), in each building's own space: they show in the water (reflect).
const WATER_PANES := {
	"mill": [Vector3(-2.3, 4.65, 0), Vector3(0, 4.65, 0), Vector3(2.3, 4.65, 0), Vector3(0, 7.0, 0), Vector3(3.5, 1.85, -1.4), Vector3(3.5, 4.65, -6.6)],
	"boathouse": [Vector3(0, 4.7, 0), Vector3(3.3, 1.85, -1.4)],
}
const PORCH := Vector3(0.85, 2.1, 0.8)   ## the lantern by a house's front door

var zone := false   ## set by world.gd
var layout := {}
var _dressed := false
var _lights := {}   ## Reflections.lights


## world.gd, on its worker thread before the town is split into pieces: placements, signs, lamps, trees, colliders.
func prepare_zone() -> void:
	_dress()


func _ready() -> void:
	add_to_group("music_town")
	if not _dressed:
		_dress()


## The lamps and windows in the river and stream, and damp spots under every third street lamp (reflections.gd). world.gd, once all the town's
## pieces are back in.
func reflect() -> void:
	var all := await Reflections.light_water(self, _lights)
	var spots := []
	var lamps := get_children().filter(func(c): return c.get_script() == LAMP_SCRIPT and c.get_node("Light") is SpotLight3D)
	for i in range(0, lamps.size(), 3):
		spots.append([(lamps[i] as Node3D).to_global(Vector3(0, 0, -2.3)), lamps[i].global_basis.x])   # in the gutter
	await get_tree().physics_frame   # its last colliders have only just gone in
	Reflections.wet(self, spots, all)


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
	for g: GeometryInstance3D in get_node("Ground").find_children("*", "GeometryInstance3D", true, false):   # every curb stone and paving slab, a hand high: a million triangles in the
		for flat in ["Curb", "Sidewalk", "RoadNetwork", "Dash"]:   # sun's shadow maps for a shade nobody can see
			if String(g.name).begins_with(flat):
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for g: GeometryInstance3D in get_node("Street/Road").find_children("*", "GeometryInstance3D", true, false):   # and Main Street's own, all but its drifts
		if not String(g.name).begins_with("WalkDrift"):
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	RoadLook.dress(self, true)
	_uplights(get_node("Welcome"))
	var lots := TownLots.fill(self, layout)   # before _houses: it stands theirs too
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
		bl.by_day = 3.0   # its roof and walls keep the day out: dark, you drove into a black hole
		e.add_child(bl)
	_wall_lights(lots)
	add_child(lots)
	for l in layout.get("signals", []):   # the traffic lights where Main Street meets the square (traffic_signal.gd)
		var sg := SIGNAL.instantiate()
		sg.group = int(l.group)
		sg.transform = Transform3D(Basis(Vector3.UP, float(l.yaw)), Vector3(float(l.x), 0.14, float(l.z)))
		add_child(sg)
	_lights = Reflections.lights(self)
	for k in WATER_PANES:
		var house := find_child("Bld_" + k, true, false) as Node3D
		for at: Vector3 in WATER_PANES[k]:
			Reflections._add(_lights, Reflections._under(self, house) * at, 0.7)


## On at dusk with the street lamps (lamp.gd). No shadows, and gone past 75 m, where only the glowing glass shows.
func _wall_lights(lots: TownLots) -> void:
	var lights := WALL_LIGHTS.duplicate()
	for o in lots.homes:
		lights[o.key] = [PORCH]
	for k in lights:
		var house := find_child(k, true, false) as Node3D
		for at: Vector3 in lights[k]:
			var w := Node3D.new()
			w.name = "WallLight"
			var model := Node3D.new()
			model.name = "Model"
			w.add_child(model)
			var o := OmniLight3D.new()
			o.name = "Light"
			o.light_color = Color(1, 0.76, 0.48)
			o.light_energy = 1.1
			o.omni_range = 5.5
			o.omni_attenuation = 1.2
			o.light_specular = 0.2
			o.light_volumetric_fog_energy = 0.4
			o.distance_fade_enabled = true
			o.distance_fade_begin = 55.0
			o.distance_fade_length = 20.0
			w.add_child(o)
			w.set_script(LAMP_SCRIPT)
			w.late = clampf(remap(house.position.x, -20.0, 190.0, 0.0, 0.4), 0.0, 0.4)   # with the street lamps beside it
			w.add_to_group("wall_lights")
			w.position = at
			house.add_child(w)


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
		mi.add_to_group(Reflections.WATER)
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
	Pines.plant(woods, spots, func(_xf): return true, 120.0)   # past there a cluster is one plain tree many times over, as along the road (TREE_LOD)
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
	var meshes := {}
	for kind in by_kind:
		var mi := src.find_child(kind[0] + "Mesh", true, false) as MeshInstance3D
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		if not meshes.has(kind[0]):
			meshes[kind[0]] = Pines.one_wood(mi.mesh)
		mm.mesh = meshes[kind[0]]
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
