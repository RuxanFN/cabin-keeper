extends Node3D
## The mountain road, a zone of the seamless world (world.gd streams it in beside the mountain inn). The model is built in the
## inn's own space (build_road.py), so it needs no transform. This plants the 1.0 pines where the model's TreeAt_* empties
## are and reads the centreline (RoadPt_*), the two bays and where the town goes (TownAt) for the world and its autopilot.

var zone := false               ## set by world.gd; the road is never run on its own any more
var path: Array[Vector3] = []   ## the centreline, every 2 m, from the model's RoadPt_* empties
var path_s: Array[float] = []   ## distance along it
var park_start: Vector3
var park_end: Vector3
var town_at: Transform3D        ## the town street's transform (main.tscn), at the road's end
var props_at := {}              ## kind -> [Transform3D] from the model's PropAt_<kind>_<n> empties (zone space)

const ROADSIDE := preload("res://assets/models/roadside.glb")    ## build_roadside.py: snowman, shrine, bench, cabins
const PROPS := preload("res://assets/models/props.gltf")         ## the 1.0 yard props: the hare, the boulders
const POND := preload("res://assets/models/pond.gltf")           ## the 1.0 pond pieces: shore reeds and stones
const VISTA := preload("res://assets/models/road_vista.glb")     ## build_road.py: the valley's lake, the far ridges, fog bands
const PROPS_ROAD := preload("res://assets/models/road_props.glb")   ## build_road_props.py: clutter and birches
const LAMP := preload("res://scenes/lamp.tscn")
const VISTA_SHADER := preload("res://shaders/vista.gdshader")
const SOLID := preload("res://scripts/static_collision.gd")
const VALLEY := Vector3(80, -19, 166)   ## the frozen lake's centre (build_road.py BASIN, FLOOR), for the shots
const HARE_RUN := 13.0          ## the hare hops this far across the road when the car comes...
const HARE_NEAR := 38.0         ## ...this close
var wildlife: RoadWildlife
var scatter: RoadScatter       ## the day's rules and ground probe, for the wildlife too
var _prepared := false
var _hare: Node3D
var _hare_from: Transform3D
var _hare_t := -1.0             ## < 0 waiting, 0..1 hopping across, > 1 sat on the far side
var _flames: Array[OmniLight3D] = []


## Plant the roadside props and the vista. world.gd calls this on its worker thread before the zone enters the tree (then
## builds the Props colliders there too); --road adds the zone directly, so _ready calls it.
func prepare_zone() -> void:
	if _prepared:
		return
	_prepared = true
	_read_path()
	var road_model: Node = $Ground/Road
	for n in road_model.find_children("PropAt_*", "Node3D", true, false):
		var parts := String(n.name).split("_")
		props_at.get_or_add(parts[1], []).append(_local_xf(n))
	_scatter_scenery()
	var solid := Node3D.new()
	solid.name = "Props"
	solid.set_script(SOLID)
	add_child(solid)
	var far := Node3D.new()
	far.name = "Vista"
	add_child(far)
	var far_ground: Node3D = road_model.find_child("Road_terrainfar", false, false)
	if far_ground:   # looks only: out of the Ground's colliders (a trimesh that size cost the main thread ~40 ms going in)
		road_model.remove_child(far_ground)
		far_ground.owner = null
		far.add_child(far_ground)
	var side := ROADSIDE.instantiate()
	var yard := PROPS.instantiate()
	var pond := POND.instantiate()
	for kind in props_at:
		for xf in props_at[kind]:
			var village: bool = kind.begins_with("v") or (xf.origin.y < VALLEY.y + 9.0 and not kind.begins_with("outcrop"))   # a crag on the fogged slope would float   # down in the valley, under the fog
			var p: Node3D
			if kind == "lamp":
				p = LAMP.instantiate()
			elif kind == "hare" or kind.begins_with("boulder"):
				p = yard.find_child("Prop_" + kind, false, false).duplicate()
			elif kind.begins_with("cover"):
				p = yard.find_child("Prop_" + kind.trim_prefix("cover"), false, false).duplicate()
			elif kind.begins_with("pond"):
				p = pond.find_child("Pond_" + kind.trim_prefix("pond"), false, false).duplicate()
			else:
				p = side.find_child("Road_" + kind.trim_prefix("v"), false, false).duplicate()
			p.transform = xf
			# only what the car can reach gets a collider: grass, reeds and far rocks are looks only
			var looks: bool = village or kind == "hare" or kind.begins_with("cover") or kind.begins_with("pond") 				or (kind.begins_with("outcrop") and _dist_to_path(xf.origin) > 14.0)
			(far if looks else solid).add_child(p)
			if village:
				_vista(p, 0.3, 2.5)   # hazier than the lake, but the windows glow through
			elif kind.begins_with("outcrop"):
				for mi in p.find_children("*", "MeshInstance3D", true, false):
					mi.set_meta("solid_box", true)
			elif kind.begins_with("cabin"):   # nobody goes in: a box, not a trimesh of every log
				for mi in p.find_children("*", "MeshInstance3D", true, false):
					mi.set_meta("solid_box", true)
			if kind == "hare":
				_hare = p
				_hare_from = xf
	side.free()
	yard.free()
	pond.free()
	var v := VISTA.instantiate()
	far.add_child(v)
	for mi in v.find_children("Vista_*", "MeshInstance3D", true, false):
		if mi.name.begins_with("Vista_fog"):
			var ab: AABB = mi.mesh.get_aabb()
			var m := ShaderMaterial.new()
			m.shader = VISTA_SHADER
			m.set_shader_parameter("band", 0.55)
			m.set_shader_parameter("band_lo", ab.position.y)
			m.set_shader_parameter("band_hi", ab.end.y)
			mi.material_override = m
		else:
			_vista(mi, 0.15 if mi.name.begins_with("Vista_lake") else 0.05)


## A node's transform relative to this zone, walking up the parents (works off the tree, where global_transform does not).
func _local_xf(n: Node3D) -> Transform3D:
	var xf := n.transform
	var p := n.get_parent()
	while p != self and p is Node3D:
		xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


## Every surface under `root` on the vista shader (its own light haze, drawn after the night fog), keeping colour and glow.
func _vista(root: Node, haze_k: float, glow := 1.0) -> void:
	var cache := {}
	var mis: Array = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		mis.append(root)
	for mi in mis:
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if src == null:
				continue
			if not cache.has(src):
				var m := ShaderMaterial.new()
				m.shader = VISTA_SHADER
				m.set_shader_parameter("albedo", src.albedo_color)
				if src.emission_enabled:
					m.set_shader_parameter("emission", src.emission)
					m.set_shader_parameter("emission_energy", src.emission_energy_multiplier * glow)
				if src.resource_name == "HillSnow":   # the valley floor round the lake: soft light, so it reads as one pale snowfield
					m.set_shader_parameter("facet", 0.7)
				if src.resource_name.begins_with("Ridge"):   # toon facets: a lit flank and a shaded one on every peak; far rings never fade out
					m.set_shader_parameter("haze_max", 0.7)
					m.set_shader_parameter("facet", 0.12)
				if src.resource_name.begins_with("RidgeSnow"):   # snow in shade stays bright and sky-blue, so the crest, not the snow line, is the silhouette
					m.set_shader_parameter("facet", 0.55)
					m.set_shader_parameter("sky_glow", 0.45)
				m.set_shader_parameter("haze_k", haze_k)
				cache[src] = m
			mi.set_surface_override_material(i, cache[src])


func _ready() -> void:
	prepare_zone()
	_apply_weather()
	_light_props()


## The centreline, the bays and where the town goes, from the model's empties (zone space: the zone sits at the origin).
func _read_path() -> void:
	var pts := []
	for n in $Ground/Road.find_children("RoadPt_*", "Node3D", true, false):
		pts.append(n)
	pts.sort_custom(func(a, b): return a.name.naturalnocasecmp_to(b.name) < 0)
	var s := 0.0
	for i in pts.size():
		path.append(_local_xf(pts[i]).origin)
		if i > 0:
			s += path[i].distance_to(path[i - 1])
		path_s.append(s)
	park_start = _local_xf($Ground/Road.find_child("ParkStart")).origin
	park_end = _local_xf($Ground/Road.find_child("ParkEnd")).origin
	var t := _local_xf($Ground/Road.find_child("TownAt"))
	town_at = Transform3D(Basis(Vector3.UP, t.basis.get_euler().y), t.origin)


## The day's weather on the road (DriveSeed.weather): deep snow lightens the packed road, and fresh snow covers the old tyre tracks.
## Falling snow follows the same seed (snowfall.gd); the drifts and how far the clutter sinks come from it in road_scatter.gd.
func _apply_weather() -> void:
	var w := DriveSeed.weather()
	var road_model: Node = $Ground/Road
	var snow := Color(0.93, 0.95, 0.98)
	for mi in road_model.find_children("Road_surface*", "MeshInstance3D", true, false) + road_model.find_children("Road_tracks*", "MeshInstance3D", true, false):
		var src := (mi as MeshInstance3D).mesh.surface_get_material(0) as BaseMaterial3D
		if src == null:
			continue
		var m := src.duplicate() as BaseMaterial3D
		if String(mi.name).begins_with("Road_tracks"):
			m.albedo_color = src.albedo_color.lerp(snow, (1.0 - w.fresh) * 0.85)   # an old track fills in with snow
		else:
			m.albedo_color = src.albedo_color.lerp(snow, w.depth * 0.3)
		(mi as MeshInstance3D).material_override = m


## Lights and smoke for the props (on the main thread: the smoke's cloud sheet is a texture).
func _light_props() -> void:
	var marks := find_children("*", "Node3D", true, false).filter(func(m): return m.get_class() == "Node3D")   # the model's empties
	for m in marks:
		var shrine: bool = String(m.name).begins_with("ShrineLamp")
		if not shrine and (not String(m.name).begins_with("Lamp") or m.has_node("Light") or m.get_parent().get_parent() == $Vista):
			continue   # lamp.tscn brings its own light; the far village's porch lamps glow without one
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.72, 0.42)
		l.light_energy = 1.4 if shrine else 1.0
		l.omni_range = 4.5 if shrine else 6.0
		l.shadow_enabled = false
		m.add_child(l)
		if shrine:
			_flames.append(l)
	for m in marks:
		if not String(m.name).begins_with("Smoke"):
			continue
		var village: bool = m.get_parent().get_parent() == $Vista
		var puffs := ChimneySmoke.make_puffs(7.5, 4.0, 0.7, 2.2 if village else 1.0)
		m.add_child(puffs)


func _process(_dt: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for l in _flames:
		l.light_energy = 1.3 + 0.15 * sin(t * 7.3) + 0.1 * sin(t * 13.1)
	_hop_hare()


## The snowshoe hare (1.0's Prop_hare) waits by the road and hops across in front of the car, then sits up on the far side; it is back in its
## spot by the time anyone comes again.
func _hop_hare() -> void:
	var cam := get_tree().get_first_node_in_group("chase_cam") as Node3D   # the car coming, not the keeper on foot
	if _hare == null or cam == null:
		return
	var d := cam.global_position.distance_to(_hare_from.origin)
	if _hare_t < 0.0:
		if d < HARE_NEAR:
			_hare_t = 0.0
		return
	if _hare_t > 1.0:
		if d > 90.0:
			_hare_t = -1.0
			_hare.transform = _hare_from
		return
	_hare_t = minf(_hare_t + get_process_delta_time() / 2.4, 1.01)
	var hops := 9.0
	var f := _hare_t * hops
	var along := (floorf(f) + smoothstep(0.0, 1.0, fmod(f, 1.0))) / hops   # each hop is a quick bound, then a pause
	var xf := _hare_from
	xf.origin += _hare_from.basis.z.normalized() * HARE_RUN * minf(along, 1.0) + Vector3.UP * absf(sin(f * PI)) * 0.22
	_hare.transform = xf


func tangent(s: float) -> Vector3:
	var i := clampi(path_s.bsearch(s), 1, path.size() - 2)
	var t := path[i + 1] - path[i - 1]
	t.y = 0
	return t.normalized()


## How far along the road the point nearest `p` is, 0 at the inn's end and 1 at the town's.
func progress(p: Vector3) -> float:
	var best := INF
	var bi := 0
	for i in path.size():
		var d := Vector2(p.x - path[i].x, p.z - path[i].z).length_squared()
		if d < best:
			best = d
			bi = i
	return path_s[bi] / path_s[-1]


## The seeded scenery (road_scatter.gd): trees by rules (pines through Pines.plant, with a trunk collider near the road), birches,
## roadside clutter and drifts. Runs on the worker thread, after the props are read.
func _scatter_scenery() -> void:
	var sc := RoadScatter.new(self)
	scatter = sc
	var spots := sc.trees()
	var birches: Array = spots["birch"]
	spots.erase("birch")
	Pines.plant($Trees, spots, func(xf): return _dist_to_path(xf.origin) < 16.0)   # trunks the car can reach: each body costs the main thread when the zone goes in
	var props := PROPS_ROAD.instantiate()
	var look := Node3D.new()
	look.name = "Clutter"
	add_child(look)
	var bk := [[], []]
	for i in birches.size():
		bk[i % 2].append(birches[i])
	for k in 2:
		_multi(look, props, "Tree_birch%d" % (k + 1), bk[k], true)
	var clutter := sc.clutter()
	for kind in clutter:
		_multi(look, props, kind, clutter[kind], false)
	props.free()
	wildlife = RoadWildlife.new()
	wildlife.name = "Wildlife"
	add_child(wildlife)
	wildlife.setup(self)
	var d := sc.drifts()
	print_verbose("road scenery: day %d, %d trees, %d birches, clutter %s" % [DriveSeed.day(), spots[1].size() + spots[2].size() + spots[3].size() + spots[4].size() + spots["Tree_young"].size(), birches.size(), clutter.keys().map(func(k): return "%s %d" % [k, clutter[k].size()])])
	if d:
		var mi := MeshInstance3D.new()
		mi.name = "Drifts"
		mi.mesh = d
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		look.add_child(mi)


## One MultiMesh of a road_props.glb prop (its mesh node's own offset applied), at each transform.
func _multi(parent: Node3D, props: Node, kind: String, xfs: Array, shadows: bool) -> void:
	if xfs.is_empty():
		return
	var mi: MeshInstance3D = props.find_child(kind + "Mesh", true, false)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mi.mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i] * mi.transform)
	var inst := MultiMeshInstance3D.new()
	inst.name = kind
	inst.multimesh = mm
	if not shadows:
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:   # birches: fade out (not pop) past the distance the fog hides them
		inst.visibility_range_end = 170.0
		inst.visibility_range_end_margin = 25.0
		inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	parent.add_child(inst)


func _dist_to_path(p: Vector3) -> float:
	var best := INF
	for i in range(0, path.size(), 3):   # every 6 m is close enough for "near the road"
		best = minf(best, Vector2(p.x - path[i].x, p.z - path[i].z).length_squared())
	return sqrt(best)


## Shots while the autopilot drives (`-- --road --shots <dir>`; add `--hour 15` for daylight). Static ones first (the car
## is parked until 2.5 s; the beats are framed from their props), then the chase ones along the drive.
func shot_list() -> Array:
	var a := tangent(9.0)
	var r := a.cross(Vector3.UP)
	var up := Vector3.UP
	var bench: Transform3D = props_at["bench"][0]
	var snow: Transform3D = props_at["snowman"][0]
	var shrine: Transform3D = props_at["shrine"][0]
	var cabin: Transform3D = props_at["cabinA"][0]
	var hare: Transform3D = props_at["hare"][0]
	var lamp: Transform3D = props_at["lamp"][0]
	var rock: Transform3D = props_at["outcropA"][0]
	for xf in props_at["outcropA"] + props_at["outcropB"]:   # the one nearest the road
		if _dist_to_path(xf.origin) < _dist_to_path(rock.origin):
			rock = xf
	var village := Vector3.ZERO
	for k in ["vcabinA", "vcabinB"]:
		for xf in props_at[k]:
			village += xf.origin / 7.0
	var br := path[130]   # the bridge, 260 m along (build_road.py BRIDGE_S)
	var bt := tangent(260.0)
	var ridge := path[200]
	return [
		["parked.png", park_start + r * 1.5 + a * 7 + up * 1.5, park_start + up * 0.8, 0.5],
		["b1_woods.png", path[35] + up * 2.2 - tangent(70.0).cross(up) * 1.5, Vector3(0, 4.5, -3.45), 1.0],
		["b2_lookout.png", bench.origin + up * 1.6 - bench.basis.z * 1.2, VALLEY + up * 6.0, 1.5],
		["b2_village.png", bench.origin + up * 1.6 + bench.basis.z * 2.0, village + up * 2.0, 2.0],
		["b2_bench.png", bench.origin + bench.basis.z * 1.8 + bench.basis.x * 1.0 + up * 1.1, bench.origin + up * 0.4, 2.5],
		["b3_snowman.png", snow.origin + snow.basis.z * 2.4 + up * 1.3, snow.origin + up * 0.9, 3.0],
		["b3_bridge.png", br + bt.cross(up) * 11.0 - up * 0.6 - bt * 2.0, br - up * 0.6, 3.5],
		["b3_deck.png", path[126] + up * 1.7 + bt.cross(up) * 1.5, path[133] + up * 0.6, 4.0],
		["b3_shrine.png", shrine.origin + shrine.basis.z * 2.2 + up * 1.7, shrine.origin + up * 1.45, 4.5],
		["b3_hare.png", hare.origin + hare.basis.z * 1.3 + hare.basis.x * 0.6 + up * 0.5, hare.origin + up * 0.2, 4.7],
		["b3_creek.png", br + bt.cross(up) * 4.0 + bt * 9.0 + up * 1.2, br + bt.cross(up) * 9.0 - up * 1.5, 4.8],
		["b5_lamp.png", lamp.origin + lamp.basis.z * 3.0 + up * 1.4, lamp.origin + up * 1.5, 4.9],
		["mtn_close.png", Vector3(90, 40, 400) + Vector3(sin(deg_to_rad(80.0)), 0, cos(deg_to_rad(80.0))) * 290.0, Vector3(90, 55, 400) + Vector3(sin(deg_to_rad(80.0)), 0, cos(deg_to_rad(80.0))) * 440.0, 4.95],
		["b4_ridge.png", ridge + up * 3.0, ridge + tangent(400.0) * 100.0 + up * 14.0, 5.0],
		["b5_cabins.png", path[243] + up * 2.2, path[272] + up * 1.5, 5.5],
		["b5_cabin.png", cabin.origin + cabin.basis.z * 8.0 + cabin.basis.x * 3.0 + up * 2.2, cabin.origin + up * 1.6, 6.0],
		["t_outcrop.png", rock.origin + rock.basis.z * 7.0 + up * 1.8, rock.origin + up * 1.0, 6.2],
		["t_shore.png", VALLEY + Vector3(-27, 2.5, -6), VALLEY + Vector3(0, -1, 0), 6.4],
		["t_junction.png", path[5] + up * 2.2 + r * 1.5, path[0] - a * 12.0 + up * 1.0, 6.6],   # back up the road to the inn's driveway
		] + _wildlife_shots() + _clutter_shots() + [
		["chase_woods.png", null, null, 10.0],
		["chase_lookout.png", null, null, 17.0],
		["chase_hare.png", null, null, 21.8],
		["chase_bridge.png", null, null, 28.0],
		["chase_ridge.png", null, null, 40.0],
		["chase_cabins.png", null, null, 50.0],
		["town_from_road.png", path[-8] + up * 6.0 - tangent(path_s[-1]) * 6.0, town_at.origin + up, 60.0],
		["t_edge.png", path[-14] + up * 3.0 - tangent(path_s[-1]).cross(up) * 12.0, town_at.origin + up * 1.0, 61.0],
	]


## Close-ups of the first animals the day's seed sends across, staged mid-road (a shot's fifth entry runs before it is taken).
func _wildlife_shots() -> Array:
	var out := []
	for i in mini(3, wildlife.events.size()):
		var e: Dictionary = wildlife.events[i]
		var cam: Vector3 = wildlife._at(e.s - 6.0, -e.side * 0.8) + Vector3.UP * 1.1
		var look: Vector3 = wildlife._at(e.s, 1.2 * e.side) + Vector3.UP * (1.2 if e.kind == "moose" else 0.5)
		out.append(["w%d_%s.png" % [i, e.kind], cam, look, 6.7 + i * 0.1, func(): wildlife.stage(i, cam)])
	return out


## Close-ups of the first of each kind of clutter and a birch, from the road's side (floating or sunken props show here).
func _clutter_shots() -> Array:
	var out := []
	var i := 0
	for n in ["Prop_branch1", "Prop_woodpile", "Prop_mailbox", "Prop_sledhay", "Prop_sledwood", "Prop_fencepost1", "Prop_fencepost2", "Tree_birch1", "Tree_birch2"]:
		var mm := get_node_or_null("Clutter/" + n) as MultiMeshInstance3D
		if mm == null:
			continue
		var p := mm.multimesh.get_instance_transform(0).origin
		var near := path[0]
		for q in path:
			if Vector2(q.x - p.x, q.z - p.z).length() < Vector2(near.x - p.x, near.z - p.z).length():
				near = q
		var to_road := Vector3(near.x - p.x, 0, near.z - p.z).normalized()
		var d := 3.5 if n.begins_with("Tree") else 2.2
		out.append(["c_%s.png" % n.trim_prefix("Prop_"), p + to_road * d + Vector3.UP * (2.2 if n.begins_with("Tree") else 1.0), p + Vector3.UP * (2.0 if n.begins_with("Tree") else 0.3), 6.9 + i * 0.05])
		i += 1
	return out
