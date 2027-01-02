class_name RoadScatter
## The road's seeded scenery (DriveSeed): trees by rules, roadside clutter and drifts. Runs on the zone's worker thread (mountain_road.gd
## prepare_zone), reading the ground from the model's triangles (TerrainProbe). Every spot is checked against the same rules:
## never on the road, its bays, the rails and fences, the bridge, the creek, a prop or another tree; keep a margin from the road;
## the ground must exist and be gentle; each prop's footprint is sampled and the lowest point wins, so nothing floats.
##   Trees: density follows the slope (steep ground thins out), a seeded noise field makes clearings that differ from day to day,
##   young pines stand at the clearings' edges, birches by the creek. The model's TreeAt_* empties are the pool of old-growth spots.
##   Clutter: fallen branches, woodpiles, a mailbox, sleds, runs of buried fence posts. Drifts bank up with the day's weather.

const PROPS := preload("res://assets/models/road_props.glb")
const MARGIN := 6.2            ## clutter keeps this far from the road's centreline (the banks and rails sit inside it)
const BAY_CLEAR := 10.0        ## and this far from the parking bays
const TREE_CAP := 1250
const BLOCKERS := ["Road_rail", "Road_railsnow", "Road_fence", "Road_fencesnow", "Road_posts", "Road_bridge", "Road_bridgesnow",
		"Road_bridgestone", "Road_signboard", "Road_signpost", "Road_berm", "Road_lane", "Road_laneberm", "Road_lanefence"]   ## meshes whose vertices mark ground that is taken

var road: Node3D                ## mountain_road.gd
var probe := TerrainProbe.new()
var weather := DriveSeed.weather()
var placed: Array[Vector3] = []   ## trees and clutter put down so far (x, z, radius), for spacing
var _blocked := {}              ## 2 m cells holding a rail, fence, bank or bridge vertex
var _hard := {}                 ## 2 m cells holding a rail, fence or bridge vertex (the bank does not count)
var _creek := {}                ## 3 m cells holding the creek ice
var _creek_pts: Array[Vector2] = []
var _taken := {}                ## 2 m cells holding a tree or a prop
var _prop_marks: Array = []     ## [Vector2, radius] from the model's PropAt empties
var _ground_mat: Material       ## the terrain's snow, for the drifts


func _init(road_: Node3D) -> void:
	road = road_
	var model: Node3D = road.get_node("Ground/Road")
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		var xf: Transform3D = road._local_xf(mi)
		var base := n.get_slice(".", 0)
		if base in ["Road_terrain", "Road_terrainvalley", "Road_terrainfar", "Road_terrainupland", "Road_surface", "Road_berm", "Road_lane"]:
			probe.add(mi.mesh, xf)
			if base == "Road_terrain" and _ground_mat == null:
				_ground_mat = mi.mesh.surface_get_material(0)
		if base in BLOCKERS or base == "Road_creekice" or base.begins_with("Road_surface_") or base.begins_with("Road_spurberm"):   # the side roads too
			for si in mi.mesh.get_surface_count():
				for v: Vector3 in mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
					var p := xf * v
					if base == "Road_creekice":
						var c := Vector2i(floori(p.x / 3.0), floori(p.z / 3.0))
						if not _creek.has(c):
							_creek[c] = true
							_creek_pts.append(Vector2(p.x, p.z))
					else:
						_blocked[Vector2i(floori(p.x / 2.0), floori(p.z / 2.0))] = true
						if base != "Road_berm":
							_hard[Vector2i(floori(p.x / 2.0), floori(p.z / 2.0))] = true
	for kind in road.props_at:
		if kind.begins_with("pond"):
			continue
		for xf: Transform3D in road.props_at[kind]:
			if kind.begins_with("tw"):   # the way into town: a gate or a string of lights stands on both sides of the road
				for off in ([-TownWay.POST, TownWay.POST] if kind in ["twgate", "twstring"] else [0.0]):
					var q: Vector3 = xf.origin + xf.basis.x.normalized() * off
					_prop_marks.append([Vector2(q.x, q.z), 2.4 if off else TownWay.room(kind)])
				continue
			var r := 1.5 if kind.begins_with("cover") else (8.0 if kind.contains("cabin") else 3.2 * maxf(xf.basis.get_scale().x, 1.0))
			_prop_marks.append([Vector2(xf.origin.x, xf.origin.z), r])


func _cell_has(grid: Dictionary, x: float, z: float, size: float, r: float) -> bool:
	var k := ceili(r / size)
	var cx := floori(x / size)
	var cz := floori(z / size)
	for i in range(-k, k + 1):
		for j in range(-k, k + 1):
			if grid.has(Vector2i(cx + i, cz + j)):
				return true
	return false


func near_creek(x: float, z: float, r: float) -> bool:
	return _cell_has(_creek, x, z, 3.0, r)


func _near_placed(x: float, z: float, r: float) -> bool:
	for a in range(-1, 2):
		for b in range(-1, 2):
			var cell: Vector2i = Vector2i(floori(x / 4.0) + a, floori(z / 4.0) + b)
			if _taken.has(cell):
				for q: Vector3 in _taken[cell]:
					if Vector2(x - q.x, z - q.y).length() < r + q.z:
						return true
	return false


func _take(x: float, z: float, r: float) -> void:
	_taken.get_or_add(Vector2i(floori(x / 4.0), floori(z / 4.0)), []).append(Vector3(x, z, r))


## Nearest road sample to (x, z): [index, distance].
func _nearest(x: float, z: float) -> Array:
	var best := INF
	var bi := 0
	for i in road.path.size():
		var d := Vector2(x - road.path[i].x, z - road.path[i].z).length_squared()
		if d < best:
			best = d
			bi = i
	return [bi, sqrt(best)]


## The rules every spot must pass (trees and clutter alike). `lat` is the least distance from the road's centreline.
func ground_ok(x: float, z: float, lat: float, r: float, slope_max := 0.45, to_town := false) -> bool:   ## to_town: up to the town's edge
	var ni := _nearest(x, z)
	var i: int = ni[0]
	if Vector2(x, z).length() < 45.0:
		return false   # the inn's own yard and woods (forest.gd)
	if SledRun.on_run(x, z, 1.0 + r):
		return false
	if ni[1] < lat or road.path_s[i] < 20.0 or road.path_s[i] > road.path_s[-1] - (2.0 if to_town else 45.0):
		return false
	if Vector2(x - road.park_start.x, z - road.park_start.z).length() < BAY_CLEAR or Vector2(x - road.park_end.x, z - road.park_end.z).length() < BAY_CLEAR:
		return false
	if _cell_has(_blocked, x, z, 2.0, r + 1.5) or near_creek(x, z, r + 3.0):
		return false
	for m in _prop_marks:
		if Vector2(x, z).distance_to(m[0]) < m[1] + r:
			return false
	var h := probe.height(x, z)
	if is_nan(h) or h < road.path[i].y - 1.4 or h > road.path[i].y + 4.0 or h < -4.0:
		return false   # off the model, a drop below the road, a cliff above it, or down in the valley
	return probe.slope(x, z) < slope_max


## Ground an animal can stand on beside the road: it exists, is within a few metres of the road's height, not steep, and is clear of rails,
## fences, the bridge and the creek.
func walkable(x: float, z: float) -> bool:
	var i: int = _nearest(x, z)[0]
	var h := probe.height(x, z)
	return not is_nan(h) and h - road.path[i].y > -5.0 and h - road.path[i].y < 3.5 and probe.slope(x, z) < 1.3 and not _cell_has(_hard, x, z, 2.0, 1.0) and not near_creek(x, z, 3.0) and not SledRun.on_run(x, z)


func fenced(x: float, z: float) -> bool:
	return _cell_has(_hard, x, z, 2.0, 1.5)


# ----------------------------------------------------------------------------------------------------------- trees

const MAPLE_LAT := 8.0     ## the maples stand this far either side of the centreline (clear of the banks)...
const MAPLE_RUN := 130.0   ## ...along the last this many metres of road...
const MAPLE_GAP := 11.0    ## ...this far apart along the road, each side offset by half a gap, like a planted avenue


## The maples lining the way into Maplewood Falls (build_maples.py): its last MAPLE_RUN m, or from where its heading last
## turned more than a few degrees if that is further out. Spots must pass ground_ok (right up to the town's edge) and stay
## out of the town and the gas station's lot; between the homes on the way in they stand at the marks left for them. Call it
## before trees(): the spots are taken, so the pines and the clutter keep clear of them. Returns {kind: [Transform3D]}.
func maples() -> Dictionary:
	var rng := DriveSeed.rng("maples")
	var out := {"Maple_1": [], "Maple_2": [], "Maple_3": []}
	var n: int = road.path.size()
	var ps: Array = road.path_s
	var end_dir := road.tangent(ps[n - 1]) as Vector3
	var i0: int = n - 2
	while i0 > 0 and (road.tangent(ps[i0]) as Vector3).dot(end_dir) > cos(deg_to_rad(4.0)):
		i0 -= 1
	var s0: float = minf(ps[i0], ps[n - 1] - MAPLE_RUN) + 4.0
	for side in [1.0, -1.0]:
		var s := s0 + (MAPLE_GAP * 0.5 if side < 0.0 else 0.0)
		while s < ps[n - 1]:
			var ss := s + rng.randf_range(-1.2, 1.2)
			var i := clampi(ps.bsearch(ss) - 1, 0, n - 2)
			var c: Vector3 = (road.path[i] as Vector3).lerp(road.path[i + 1], clampf((ss - ps[i]) / maxf(ps[i + 1] - ps[i], 0.01), 0.0, 1.0))
			var g: Vector3 = c + (road.tangent(ss) as Vector3).cross(Vector3.UP) * side * (MAPLE_LAT + rng.randf_range(-0.4, 0.6))
			if not (ss > TownWay.FROM and ss < TownWay.TO) and _maple_ok(g) and not _near_placed(g.x, g.z, 2.0) and not _in_town(road, g):
				g.y = probe.height(g.x, g.z) - 0.05
				var kind := "Maple_%d" % (1 + rng.randi() % 3)
				out[kind].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.1)), g))
				_take(g.x, g.z, 2.6)
			s += MAPLE_GAP
	for xf: Transform3D in road.props_at.get("twmaple", []):   # the front yards' own (town_way.gd)
		out["Maple_%d" % (1 + rng.randi() % 3)].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.05)), Vector3(xf.origin.x, probe.height(xf.origin.x, xf.origin.z) - 0.05, xf.origin.z)))
		_take(xf.origin.x, xf.origin.z, 2.6)
	print_verbose("maples: %d along s %.0f..%.0f (from %s to %s)" % [out.values().reduce(func(a, v): return a + v.size(), 0), s0, ps[n - 1], road.path[i0], road.path[n - 1]])
	return out


## Fallen maple leaves on the snow (build_maples.py MapleLitter_1..3, a leaf 1 m across): thick under each maple of the avenue, a few blown
## up to 60 m on along the road (further off they were red specks with no tree in sight). Returns {kind: [Transform3D]}.
func litter(under: Dictionary) -> Dictionary:
	var rng := DriveSeed.rng("litter")
	var out := {"MapleLitter_1": [], "MapleLitter_2": [], "MapleLitter_3": []}
	var add := func(x: float, z: float):
		var h := probe.height(x, z)
		if is_nan(h) or _nearest(x, z)[1] < 5.6 or near_creek(x, z, 2.0):   # on snow, not the asphalt or the bank's lip
			return
		var e := 0.3
		var up := Vector3(probe.height(x - e, z) - probe.height(x + e, z), 2.0 * e, probe.height(x, z - e) - probe.height(x, z + e)).normalized()
		if not up.is_finite():
			return
		var b := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, rng.randf() * TAU)
		out["MapleLitter_%d" % (1 + rng.randi() % 3)].append(Transform3D(b.scaled(Vector3.ONE * rng.randf_range(0.16, 0.27)), Vector3(x, h, z)))
	for kind in under:
		for xf: Transform3D in under[kind]:
			for k in 38:
				var a := rng.randf() * TAU
				var r := 0.7 + 5.0 * pow(rng.randf(), 0.8)
				add.call(xf.origin.x + cos(a) * r, xf.origin.z + sin(a) * r)
	var trees := []
	for kind in under:
		trees.append_array((under[kind] as Array).map(func(xf: Transform3D): return xf.origin))
	for k in 700:   # and the wind's
		var i := rng.randi_range(int(road.path.size() * 0.35), road.path.size() - 2)
		var c: Vector3 = road.path[i]
		if not trees.any(func(t: Vector3): return Vector2(t.x - c.x, t.z - c.z).length() < 60.0):
			continue
		var side: Vector3 = road.path_r(i) * (rng.randf_range(6.0, 16.0) * (1.0 if rng.randf() < 0.5 else -1.0))
		add.call(c.x + side.x, c.z + side.z)
	return out


## A maple's spot: on the model, near the road's height, not steep, clear of rails, fences, posts and the bridge (the
## snowbank's outer edge may run under its foot, unlike ground_ok), off the creek, and a cabin's porch away from any cabin.
func _maple_ok(g: Vector3) -> bool:
	var ni := _nearest(g.x, g.z)
	if ni[1] < MAPLE_LAT - 1.5 or _cell_has(_hard, g.x, g.z, 2.0, 1.5) or near_creek(g.x, g.z, 3.0):
		return false
	for m in _prop_marks:
		if Vector2(g.x, g.z).distance_to(m[0]) < (5.5 if m[1] >= 8.0 else m[1] + 0.6):
			return false
	var h := probe.height(g.x, g.z)
	return not is_nan(h) and absf(h - (road.path[ni[0]] as Vector3).y) < 1.6 and probe.slope(g.x, g.z) < 0.6


## Replaces the hand-placed spread. Returns {kind: [Transform3D]} for Pines.plant (kinds 1..4 and "Tree_young") and `birches`.
func trees() -> Dictionary:
	var rng := DriveSeed.rng("trees")
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.011
	noise.fractal_octaves = 2
	var spots := {1: [], 2: [], 3: [], 4: [], "Tree_young": [], "birch": []}
	var count := [0]   # (a lambda copies plain ints)
	var towers: Array = road.props_at.get("tower", [])
	var add := func(kind, xf: Transform3D, r: float):
		if LookoutTower.cut(towers, road.town_at, xf.origin) or Zipline.under(xf.origin) or SledRun.on_run(xf.origin.x, xf.origin.z, 1.0) or SkiLine.on_hill(xf.origin.x, xf.origin.z, 1.5):   # the tower's line of sight to the town stays open, the sled run, and the ski hill (it plants its own)
			return
		spots[kind].append(xf)
		_take(xf.origin.x, xf.origin.z, r)
		count[0] += 1
	var cands: Array = []
	for n in road.get_node("Ground/Road").find_children("TreeAt_*", "Node3D", true, false):
		var parts := String(n.name).split("_")
		if parts[2].begins_with("g"):   # the far village's groves (build_road.py): placed by hand, never thinned into a clearing
			add.call(int(parts[1]), road._local_xf(n), 1.3)
			continue
		cands.append([road._local_xf(n), int(parts[1])])
	for c in cands:
		var xf: Transform3D = c[0]
		var o := xf.origin
		var s_i: int = _nearest(o.x, o.z)[0]
		var woods: bool = road.path_s[s_i] < 100.0
		var f := 0.5 + 0.5 * noise.get_noise_2d(o.x, o.z)
		var clear := 0.2 if woods else 0.36
		var p := 1.0 - smoothstep(0.5, 1.1, probe.slope(o.x, o.z)) * 0.9
		if f < clear:
			p *= 0.06          # a clearing
		elif f < clear + 0.1:
			p *= 0.9           # its edge
		if rng.randf() >= p or _cell_has(_blocked, o.x, o.z, 2.0, 1.2) or _near_placed(o.x, o.z, 1.3):   # (the maples are taken first)
			continue
		if f >= clear and f < clear + 0.1 and rng.randf() < 0.75:   # young pines at the clearing's edge
			add.call("Tree_young", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.3)), o), 1.2)
		elif near_creek(o.x, o.z, 14.0) and rng.randf() < 0.55:
			add.call("birch", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.25)), o), 1.0)
		else:
			add.call(c[1], xf, 1.3)
	# infill: more old growth where the field is dense, birches round the creek
	for _k in 700:
		if count[0] >= TREE_CAP:
			break
		var i := rng.randi_range(0, road.path.size() - 1)
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var tg: Vector3 = road.tangent(road.path_s[i])
		var g: Vector3 = road.path[i] + tg.cross(Vector3.UP) * side * rng.randf_range(8.0, 45.0)
		if 0.5 + 0.5 * noise.get_noise_2d(g.x, g.z) < 0.5 or _near_placed(g.x, g.z, 3.2) or not ground_ok(g.x, g.z, 8.0, 1.0, 0.7):
			continue
		if Vector2(g.x, g.z).distance_to(Vector2(road.VALLEY.x, road.VALLEY.z)) < 34.0 or _in_town(road, g):
			continue
		var y := probe.height(g.x, g.z) - 0.05
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.4))
		add.call(rng.randi_range(1, 4), Transform3D(b, Vector3(g.x, y, g.z)), 1.3)
	if not _creek_pts.is_empty():
		for _k in 260:
			var c: Vector2 = _creek_pts[rng.randi_range(0, _creek_pts.size() - 1)]
			var a := rng.randf() * TAU
			var d := rng.randf_range(4.5, 13.0)
			var q := c + Vector2(cos(a), sin(a)) * d
			if _near_placed(q.x, q.y, 2.4) or not ground_ok(q.x, q.y, 7.5, 0.6, 0.7) or near_creek(q.x, q.y, 4.0):
				continue
			var y := probe.height(q.x, q.y) - 0.05
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.25))
			add.call("birch", Transform3D(b, Vector3(q.x, y, q.y)), 1.0)
			if spots["birch"].size() >= 90:
				break
	return spots


# --------------------------------------------------------------------------------------------------------- clutter

## {kind: [Transform3D]} for the roadside props. `sink` buries each prop in the day's snow; a footprint's lowest ground point is used.
func clutter() -> Dictionary:
	var rng := DriveSeed.rng("clutter")
	var depth: float = weather.depth
	var out := {}
	var plant := func(kind: String, x: float, z: float, yaw: float, foot: float, sink: float, sc := 1.0) -> void:
		var y := INF
		for o in [Vector2.ZERO, Vector2(foot, 0), Vector2(-foot, 0), Vector2(0, foot), Vector2(0, -foot)]:
			y = minf(y, probe.height(x + o.x, z + o.y))
		out.get_or_add(kind, []).append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(x, y - sink, z)))
		_take(x, z, foot + 0.4)
	var spot := func(lat_lo: float, lat_hi: float, s_lo: float, s_hi: float, r: float, side := 0.0) -> Variant:
		for _k in 60:
			var i := rng.randi_range(0, road.path.size() - 1)
			if road.path_s[i] < s_lo or road.path_s[i] > s_hi:
				continue
			var sd := side if side != 0.0 else (1.0 if rng.randf() < 0.5 else -1.0)
			var tg: Vector3 = road.tangent(road.path_s[i])
			var right := tg.cross(Vector3.UP)
			var g: Vector3 = road.path[i] + right * sd * rng.randf_range(lat_lo, lat_hi)
			if _near_placed(g.x, g.z, r) or not ground_ok(g.x, g.z, MARGIN, r):
				continue
			return [g, (road.path[i] - g).normalized(), tg, i]
		return null
	var last: float = road.path_s[-1]
	for _k in roundi(lerpf(18.0, 8.0, depth)):   # fewer show once the snow is deep
		var sp = spot.call(MARGIN, 16.0, 20.0, last - 45.0, 1.0)
		if sp:
			plant.call("Prop_branch%d" % rng.randi_range(1, 2), sp[0].x, sp[0].z, rng.randf() * TAU, 0.7, 0.03 + depth * 0.08, rng.randf_range(0.85, 1.3))
	for _k in rng.randi_range(2, 3):
		var sp = spot.call(7.0, 10.0, 40.0, last - 60.0, 1.2)
		if sp:
			plant.call("Prop_woodpile", sp[0].x, sp[0].z, atan2(sp[1].x, sp[1].z), 0.6, 0.02 + depth * 0.06)
	var mb = spot.call(MARGIN, 7.2, 50.0, last * 0.7, 0.8, 1.0)   # the mailbox stands on the right, box turned to the road
	if mb:
		plant.call("Prop_mailbox", mb[0].x, mb[0].z, atan2(mb[1].x, mb[1].z), 0.25, 0.04 + depth * 0.1)
	for kind in ["Prop_sledhay", "Prop_sledwood"]:
		var sp = spot.call(8.0, 15.0, 30.0, last - 60.0, 1.4)
		if sp:
			plant.call(kind, sp[0].x, sp[0].z, atan2(sp[2].x, sp[2].z) + rng.randf_range(-0.5, 0.5), 0.55, 0.03 + depth * 0.08)
	for _line in 2:   # a dead fence line: posts along the road, most of each one drowned
		var sp = spot.call(9.0, 12.0, 30.0, last - 80.0, 1.0)
		if sp == null:
			continue
		var i: int = sp[3]
		var side := signf((sp[0] - road.path[i]).dot(sp[2].cross(Vector3.UP)))
		var lat: float = (sp[0] - road.path[i]).length()
		var s: float = road.path_s[i]
		for k in rng.randi_range(4, 6):
			s += rng.randf_range(3.0, 3.8)
			var j := clampi(road.path_s.bsearch(s), 1, road.path.size() - 2)
			var g: Vector3 = road.path[j] + road.tangent(s).cross(Vector3.UP) * side * (lat + rng.randf_range(-0.3, 0.3))
			if _near_placed(g.x, g.z, 0.6) or not ground_ok(g.x, g.z, MARGIN, 0.5, 0.6):
				continue
			plant.call("Prop_fencepost%d" % rng.randi_range(1, 2), g.x, g.z, rng.randf() * TAU, 0.3, 0.05 + depth * 0.2)
	return out


# ---------------------------------------------------------------------------------------------------------- drifts

## One mesh of low snow drifts banked along the verges: bigger and thicker the deeper and windier the day. Every vertex sits on the
## ground (the rim a little under it), so none floats.
func drifts() -> ArrayMesh:
	var rng := DriveSeed.rng("drifts")
	var w: float = weather.drift
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var made := 0
	for _k in roundi(lerpf(8.0, 34.0, w)):
		var i := rng.randi_range(0, road.path.size() - 1)
		var tg: Vector3 = road.tangent(road.path_s[i])
		var sd := 1.0 if rng.randf() < 0.5 else -1.0
		var a := rng.randf_range(2.0, 4.5) * (0.6 + 0.8 * w)   # half-length along the road
		var b := a * rng.randf_range(0.35, 0.55)
		var top := lerpf(0.18, 0.8, w) * rng.randf_range(0.7, 1.2)
		var g: Vector3 = road.path[i] + tg.cross(Vector3.UP) * sd * (MARGIN - 0.6 + b + rng.randf_range(0.0, 3.0))
		if _near_placed(g.x, g.z, a * 0.7) or not ground_ok(g.x, g.z, MARGIN - 0.4 + b, a * 0.5, 0.5):
			continue
		mound(st, g, tg, a, b, top)
		_take(g.x, g.z, a * 0.7)
		made += 1
	if made == 0:
		return null
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, _ground_mat)
	return mesh


## One soft heap of snow at `g`, `a` long (half) along `tg`, `b` wide and `top` high, laid on the ground it stands on.
func mound(st: SurfaceTool, g: Vector3, tg: Vector3, a: float, b: float, top: float) -> void:
	var rings := [1.0, 0.7, 0.4, 0.0]
	var segs := 10
	var grid: Array = []
	for ri in rings.size():
		var row: PackedVector3Array = []
		for si in (1 if rings[ri] == 0.0 else segs):
			var ang := TAU * si / segs
			var f: float = rings[ri]
			var lx := cos(ang) * a * f
			var lz := sin(ang) * b * f
			var px := g.x + tg.x * lx + tg.z * lz * -1.0
			var pz := g.z + tg.z * lx + tg.x * lz
			var h := probe.height(px, pz)
			if is_nan(h):
				h = g.y
			row.append(Vector3(px, h + top * pow(1.0 - f * f, 0.8) - (0.12 if ri == 0 else 0.0), pz))
		grid.append(row)
	for ri in 3:
		var n0: PackedVector3Array = grid[ri]
		var n1: PackedVector3Array = grid[ri + 1]
		for si in segs:
			var sj := (si + 1) % segs
			if ri == 2:
				for v: Vector3 in [n0[si], n0[sj], n1[0]]:
					st.add_vertex(v)
			else:
				for v: Vector3 in [n0[si], n0[sj], n1[si], n0[sj], n1[sj], n1[si]]:   # clockwise from above, or the drift is lit from underneath
					st.add_vertex(v)


## Inside Maplewood Falls (town_map.py TB, the town's own woods) or within a few metres of its edge.
static func _in_town(road, g: Vector3) -> bool:
	if MapSites.near(g.x, g.z) < 3.0 or SkiLine.on_hill(g.x, g.z, 1.5):   # the mine's, the carnival's, the balloons' and the syrup mill's lots
		return true
	var q: Vector3 = road.town_at.affine_inverse() * g
	return q.x > -26.0 and q.x < 214.0 and q.z > -102.0 and q.z < 126.0 or q.x > -45.0 and q.x < -18.0 and q.z > 2.0 and q.z < 32.0 or q.x > -48.0 and q.x < -18.0 and q.z > -27.0 and q.z < -2.0   # and the gas station's and the arcade's lots (build_road.py GAS_PAD, ARC_PAD)
