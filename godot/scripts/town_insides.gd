class_name TownInsides
extends Node
## The rooms behind the shop windows, about 200,000 triangles each. From down the street a window is a few pixels wide, yet the
## renderer draws a mesh as finely as its nearest corner asks, and these simplify badly: 4 million triangles in view on the way into
## town. So past NEAR m a room makes do with a coarser version, and past FAR with its coarsest: the same colours and light in the
## window. The buildings themselves, 50,000 to 300,000 each, step down one notch early past SHELL m. `World` adds it once the town is whole.

const NEAR := 45.0
const FAR := 85.0
const SHELL := 55.0
const SHELL_COARSE := 0.35
const SHELL_FAR := 80.0
const SHELL_COARSEST := 0.03   ## seen side by side at 1440p: nothing to tell them apart from there
const VALLEY := ["Village", "TownWay", "SkiHill", "Carnival", "SyrupMill", "CrystalMine", "Garage"]
const STILL := 0.5         ## and the town's houses and still scenery at any distance: the difference is a pixel or two. Not the trees, the people or the car, where it showed
const COARSE := 0.2        ## lod_bias between the two
const COARSEST := 0.001
const SLACK := 4.0         ## m closer before it turns fine again
const VIEW := 0.6745       ## tan of half the usual 68 degrees: binoculars and the camera bring a room as much nearer as they zoom

var road: Node3D
var rooms: Array = []      ## [MeshInstance3D, its middle, its size, casts shadows]
var shells: Array = []     ## the same for the buildings' outsides
var _t := 0.0


func _init(road_: Node3D = null) -> void:
	road = road_


func _ready() -> void:
	name = "TownInsides"
	for mi: MeshInstance3D in get_parent().find_children("NoCol*In*", "MeshInstance3D", true, false):
		if String(mi.get_parent().name) == "Inside" or String(mi.name).trim_suffix("_b0").ends_with("In"):
			rooms.append([mi, mi.get_aabb().get_center(), mi.get_aabb().size.length() * 0.5, mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON])
	for kind in ["NoCol*Out*", "NoColHouse*", "NoColInn*", "NoColStation*", "NoColCoach*"]:
		for mi: MeshInstance3D in get_parent().find_children(kind, "MeshInstance3D", true, false):
			if String(mi.get_parent().name) != "Inside" and not String(mi.name).trim_suffix("_b0").ends_with("In") and not String(mi.name).contains("Glow"):
				shells.append([mi, mi.get_aabb().get_center(), mi.get_aabb().size.length() * 0.5])
	for place in VALLEY:   # what stands along the way up, seen from town: 2 million triangles on Main Street
		var p := road.get_node_or_null(place) if road else null
		for mi: MeshInstance3D in p.find_children("*", "MeshInstance3D", true, false) if p else []:
			if mi.skin == null and mi.mesh and mi.mesh is ArrayMesh and range(mi.mesh.get_surface_count()).any(func(i): return mi.mesh.surface_get_array_index_len(i) > 9000):
				shells.append([mi, mi.get_aabb().get_center(), mi.get_aabb().size.length() * 0.5])
	calm(get_parent(), ["Life", "Woods", "SquareTree"])
	for r in rooms:   # up close, all there is
		r[0].lod_bias = 1.0


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or not Paced.turn(-_t):
		return
	_t = 0.2
	var cam := get_viewport().get_camera_3d()
	if cam:
		look(cam.global_position, cam.fov)


func look(eye: Vector3, fov: float) -> void:
	var zoom := tan(deg_to_rad(fov) * 0.5) / VIEW
	for r in rooms:
		if not is_instance_valid(r[0]):
			continue
		var d: float = maxf((r[0].global_transform * r[1]).distance_to(eye) - r[2], 0.0) * zoom
		var was: float = r[0].lod_bias
		if was < 1.0:
			d += SLACK if d < NEAR or (is_equal_approx(was, COARSEST) and d < FAR) else 0.0
		var want := 1.0 if d < NEAR else COARSE if d < FAR else COARSEST
		if not is_equal_approx(want, was):   # lod_bias is kept with fewer digits than a script's number
			r[0].lod_bias = want
			if r[3]:   # from the street nobody sees what a counter shades
				r[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if want == 1.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


	for r in shells:
		if not is_instance_valid(r[0]):
			continue
		var d: float = maxf((r[0].global_transform * r[1]).distance_to(eye) - r[2], 0.0) * zoom
		var want := STILL if d < SHELL - (SLACK if r[0].lod_bias < STILL else 0.0) else SHELL_COARSE if d < SHELL_FAR - (SLACK if r[0].lod_bias < SHELL_COARSE - 0.01 else 0.0) else SHELL_COARSEST
		if not is_equal_approx(want, r[0].lod_bias):
			r[0].lod_bias = want


## The still scenery under `root` a notch simpler, except the branches named in `but`.
static func calm(root: Node, but: Array) -> void:
	for c in root.get_children():
		if String(c.name) in but:
			continue
		for m: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false) + ([c] if c is MeshInstance3D else []):
			if m.lod_bias == 1.0 and m.skin == null:
				m.lod_bias = STILL


## For the check: how many rooms there are, and that one turns coarse from afar and fine again close by.
func check() -> String:
	if rooms.size() < 15 or shells.size() < 25:
		return "town insides: only %d rooms and %d buildings found" % [rooms.size(), shells.size()]
	var r: Array = rooms[0]
	var at: Vector3 = r[0].global_transform * r[1]
	look(at + Vector3(300, 0, 0), 68.0)
	var far: float = r[0].lod_bias
	look(at, 68.0)
	if not is_equal_approx(far, COARSEST) or r[0].lod_bias != 1.0:
		return "town insides: a room's detail was %s from afar and %s inside" % [far, r[0].lod_bias]
	return ""
