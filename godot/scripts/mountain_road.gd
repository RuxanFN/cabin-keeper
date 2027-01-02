extends Node3D
## The mountain road, a zone of the seamless world (world.gd streams it in beside the mountain inn). The model is built in the
## inn's own space (build_road.py), so it needs no transform. This plants the 1.0 pines where the model's TreeAt_* empties
## are and reads the centreline (RoadPt_*), the two bays and where the town goes (TownAt) for the world and its autopilot.

var zone := false               ## set by world.gd; the road is never run on its own any more
var path: Array[Vector3] = []   ## the centreline, every 2 m, from the model's RoadPt_* empties
var path_s: Array[float] = []   ## distance along it
var lane_path: Array[Vector3] = []   ## the lane down to the far village, every 2 m (LanePt_*), from the road's left side by the lookout
var pass_path: Array[Vector3] = []   ## the high pass road, every 2 m (PassPt_*), from the road's right side after the bridge up to the saddle
var pass_views: Array[Transform3D] = []   ## the pass's two pull-outs and its summit turnaround (PassView_*), +Z toward the view
var park_start: Vector3
var park_end: Vector3
var town_at: Transform3D        ## the town street's transform (main.tscn), at the road's end
var props_at := {}              ## kind -> [Transform3D] from the model's PropAt_<kind>_<n> empties (zone space)

const SIGNS := preload("res://assets/models/road_signs.glb")   ## build_road_signs.py: each place's own board, the STOP and junction signs
const ROADSIDE := preload("res://assets/models/roadside.glb")    ## build_roadside.py: snowman, shrine, bench, cabins
const PROPS := preload("res://assets/models/props.gltf")         ## the 1.0 yard props: the hare, the boulders
const POND := preload("res://assets/models/pond.gltf")           ## the 1.0 pond pieces: shore reeds and stones
const RIVER_SNOW := preload("res://assets/models/river_snow.glb")   ## tools/bake_river_snow.py: the snow along the rivers
const ROCK_TEX := preload("res://assets/models/mountain_rock.png")
const ROCK_N := preload("res://assets/models/mountain_rock_Normal.png")
const STONE := preload("res://assets/models/cliff_rock.png")   ## build_cliff_rock.py: the village cliffs' stone seen close
const FALLS_WATER := preload("res://shaders/falls_water.gdshader")
const MAPLES := preload("res://assets/models/road_maples.glb")   ## build_maples.py: the maples lining the way into town
const PROPS_ROAD := preload("res://assets/models/road_props.glb")   ## build_road_props.py: clutter and birches
const LAMP := preload("res://scenes/streetlight.tscn")   ## full-size road streetlight (build_street.py)
const VISTA_SHADER := preload("res://shaders/vista.gdshader")
const LAKE_SHADER := preload("res://shaders/lake_water.gdshader")
const SOLID := preload("res://scripts/static_collision.gd")
## The far scenery draws first in the transparent pass, then the peaks' clouds (peak_life.gd, one step later), then
## everything near (falling snow, the car's glass), so a cloud cap is never cut by the range behind it nor drawn over the windscreen.
const VISTA_PRIORITY := -2
const VALLEY := Vector3(80, -19, 166)   ## the frozen lake's centre (build_road.py BASIN, FLOOR), for the shots
const HARE_RUN := 13.0          ## the hare hops this far across the road when the car comes...
const HARE_NEAR := 38.0         ## ...this close
var wildlife: RoadWildlife
var traffic: RoadTraffic       ## oncoming cars (road_traffic.gd)
var scatter: RoadScatter       ## the day's rules and ground probe, for the wildlife too
var _prepared := false
var fed_later := false   ## world.gd adds this zone's children back a few a frame (all at once was a 370 ms frame), then calls finish_zone
var _hare: Node3D
var _hare_from: Transform3D
var _hare_t := -1.0             ## < 0 waiting, 0..1 hopping across, > 1 sat on the far side
var _flames: Array[OmniLight3D] = []
var _lamps: Array[OmniLight3D] = []   ## the lanterns on their posts: out by day, when they burned a white patch into the snow
var _probe: ReflectionProbe
var models: Node   ## the heavy models (road_models.gd)
var village: FishingVillage
var mine: CrystalMine
var way: TownWay
var syrup: SyrupMill
var ski: SkiHill
var kennel: Kennel
var _probe_hour := -99.0       ## the sky hour the lake's reflection was last rendered at


## Plant the roadside props and the vista. world.gd calls this on its worker thread before the zone enters the tree (then
## builds the Props colliders there too); --road adds the zone directly, so _ready calls it.
func prepare_zone() -> void:
	if _prepared:
		return
	_prepared = true
	models = $Models
	_read_path()
	_bridge_deck()
	var road_model: Node = $Ground/Road
	RoadLook.dress(road_model, false)
	_rock_cuts(road_model)
	# the village lane's packed snow (Look_lanesnow) is ground snow like the yard's drive: SnowLook gives it the snow look and
	# SnowTrails dents it under boots and tyres, lying on Road_lane, its collider, which is never seen
	for mi in road_model.find_children("Road_lane", "MeshInstance3D", true, false):
		mi.visible = false
	var banks := river_snow("Village")
	for n in road_model.find_children("PropAt_*", "Node3D", true, false):
		var on := banks.find_child("On_" + n.name, false, false) as Node3D
		if on:   # it stands in the rivers' snow, not under it
			n.position.y += on.position.y - _local_xf(n).origin.y
		var parts := String(n.name).split("_")
		props_at.get_or_add(parts[1], []).append(_local_xf(n))
	village = FishingVillage.new()   # the lakeside houses, the harbour, its boats and the bait shop (fishing_village.gd); first: it adds the spots of its people (road_life.gd)
	village.build(props_at, models)
	Fair.cast(village)   # or its houses, piers and boats stand on the snow with no shadow
	_draw_distances(village)
	add_child(village)
	mine = CrystalMine.new()   # Glimmer Hollow and the yeti's den (crystal_mine.gd)
	mine.build(props_at)
	_draw_distances(mine)
	add_child(mine)
	syrup = SyrupMill.new()   # the maple syrup mill on the mine's road (syrup_mill.gd)
	syrup.build()
	add_child(syrup)
	way = TownWay.new()   # the gate, the homes and the yards on the way into town (town_way.gd); before the trees, which keep off its lots
	way.build(props_at, models)
	_draw_distances(way)
	add_child(way)
	_scatter_scenery()
	kennel = Kennel.new()   # the husky kennel by the fair's road and its sled trails (kennel.gd)
	kennel.build(self, models)
	add_child(kennel)
	Fair.prepare(self)   # the carnival and the balloon field (carnival.gd, balloon_field.gd)
	add_child(LookoutBench.new(props_at.get("bench", []) + [ski.bench]))   # sit at the lookout with the thermos (lookout_bench.gd)
	add_child(Zipline.new())   # the old cable from the tower down to the cabin (zipline.gd)
	add_child(LookoutTower.new(props_at.get("tower", []) + [ski.tower()]))   # climb the tower, the town through the binoculars (lookout_tower.gd)
	var solid := Node3D.new()
	solid.name = "Props"
	solid.set_script(SOLID)
	add_child(solid)
	var boards := SIGNS.instantiate()
	for n in road_model.find_children("SignAt_*", "Node3D", true, false):   # SignAt_<key>_<n>: Sign_<key>
		var b: Node3D = boards.find_child("Sign_" + String(n.name).split("_")[1], false, false).duplicate()
		b.transform = _local_xf(n)
		solid.add_child(b)
	boards.free()
	var far := Node3D.new()
	far.name = "Vista"
	add_child(far)
	var far_hm: HeightMapShape3D = null
	# looks only, out of the Ground's colliders: the far terrain (a trimesh that size cost the main thread ~40 ms going in) and
	# the Look_* dressing (snow chunks, marker poles, icicles, telephone poles and wires)
	for n in road_model.get_children():
		if String(n.name).begins_with("Road_terrainfar") or String(n.name).begins_with("Look_"):   # it and the blocks it is drawn in (tools/import_blocks.gd)
			road_model.remove_child(n)
			n.owner = null
			far.add_child(n)
			if n.name == &"Road_terrainfar":   # walkable all the same: a heightmap, cheap where its trimesh was not
				far_hm = SOLID.heightmap(n, 2.0)   # build_road.py GR
		elif n.name == &"Road_terrainupland":   # the rise to Maplewood Falls' mountain: a heightmap too, on its own grid
			SOLID.heightmap(n, 4.0)   # build_road.py UG
			road_model.remove_child(n)
			n.owner = null
			far.add_child(n)
	var side := ROADSIDE.instantiate()
	var yard := PROPS.instantiate()
	var pond := POND.instantiate()
	var clutter := PROPS_ROAD.instantiate()
	var clay := (models.VILLAGE as PackedScene).instantiate()   # the fishing village in clay (build_falls_village.py V_<kind>): the bridges, the ice house, the stall, the rocks
	var maples := MAPLES.instantiate()
	for kind in props_at:
		if kind.begins_with("wrock"):   # the wild rivers' rocks: one MultiMesh a kind
			_wild_rocks(far, clay, kind)
			continue
		if kind in ["brokencar", "vfirepit", "vclerk"] or kind.begins_with("fv") or kind.begins_with("tw"):   # a spot, not a prop: road_life.gd puts the stranded wagon and the people there; the fishing village and the way into town build their own
			continue
		for xf in props_at[kind]:
			if (kind.begins_with("outcrop") or kind.begins_with("cover")) and (SledRun.on_run(xf.origin.x, xf.origin.z) or SkiLine.on_hill(xf.origin.x, xf.origin.z, 1.0)):
				continue   # a rock or grass where the sled run's hill lies now, or on the ski hill
			var down: bool = kind.begins_with("v") or (xf.origin.y < VALLEY.y + 9.0 and not kind.begins_with("outcrop"))   # a crag on the fogged slope would float   # down in the valley, under the fog
			var p: Node3D
			var own: Node3D = clay.find_child("V_" + kind.trim_prefix("v").trim_prefix("x"), false, false) if kind.begins_with("v") else null
			if own:
				p = own.duplicate()
			elif kind.begins_with("outcrop") and Vector2(xf.origin.x - VALLEY.x, xf.origin.z - VALLEY.z).length() < 125.0:   # the crags on the bowl's walls
				p = clay.find_child("V_rock3", false, false).duplicate()
				xf = xf.scaled_local(Vector3.ONE * 1.5).translated_local(Vector3.DOWN * 0.35)
			elif kind.begins_with("vmaple"):   # vmaple2: Maple_2; vlitter2: a fallen leaf of it
				p = maples.find_child("Maple_" + kind.trim_prefix("vmaple"), false, false).duplicate()
				Pines.tell(self, [xf], (maples.find_child("Maple_%sMesh" % kind.trim_prefix("vmaple"), true, false) as MeshInstance3D).mesh, Pines.Mini.MAPLE)
			elif kind.begins_with("vlitter"):
				p = maples.find_child("MapleLitter_" + kind.trim_prefix("vlitter"), false, false).duplicate()
			elif kind == "lamp":
				p = LAMP.instantiate()
			elif kind == "hare" or kind.begins_with("boulder"):
				p = yard.find_child("Prop_" + kind, false, false).duplicate()
			elif kind.begins_with("cover"):
				p = yard.find_child("Prop_" + kind.trim_prefix("cover"), false, false).duplicate()
			elif kind.begins_with("vx"):   # the village's woodpiles and sleds: road_props.glb Prop_<name>
				p = clutter.find_child("Prop_" + kind.trim_prefix("vx"), false, false).duplicate()
			elif kind.begins_with("pond"):
				p = pond.find_child("Pond_" + kind.trim_prefix("pond"), false, false).duplicate()
			else:
				p = side.find_child("Road_" + kind.trim_prefix("v"), false, false).duplicate()
			p.transform = xf
			if kind.begins_with("cover") or kind.begins_with("pond"):
				p.set_meta("tuft", kind + (" down" if down else ""))   # down in the valley it wears the vista's shader
			# only what the car can reach gets a collider: grass, reeds and far rocks are looks only
			var looks: bool = down or kind == "hare" or kind.begins_with("cover") or kind.begins_with("pond") 				or (kind.begins_with("outcrop") and _dist_to_path(xf.origin) > 14.0)
			(far if looks else solid).add_child(p)
			if down:
				_vista(p, 0.3, 2.5)   # hazier than the lake, but the windows glow through
				if not p.has_meta("tuft") and not kind.begins_with("vlitter"):
					Fair.cast(p)
				if kind.begins_with("vmaple"):   # its trunk
					var tb := StaticBody3D.new()
					var tc := CollisionShape3D.new()
					var cyl := CylinderShape3D.new()
					cyl.radius = 0.35
					cyl.height = 3.0
					tc.shape = cyl
					tc.position = Vector3.UP * 1.5
					tb.add_child(tc)
					p.add_child(tb)
				elif kind.begins_with("v") and not kind.begins_with("vlitter"):   # the village lane (build_road.py) drives down there: its cabins and props are solid
					SOLID.build(p)
			elif kind.begins_with("outcrop"):
				for mi in p.find_children("*", "MeshInstance3D", true, false):
					mi.set_meta("solid_box", true)
			if kind == "tower":   # it walks on its own plain collider (build_roadside.py TowerCol), never seen
				p.find_child("TowerCol", true, false).visible = false
			if kind == "hare":
				_hare = p
				_hare_from = xf
	side.free()
	yard.free()
	pond.free()
	clutter.free()
	clay.free()
	maples.free()
	_falls(far)
	_spray(far)
	var v := (models.VISTA as PackedScene).instantiate()
	far.add_child(v)
	for mi in v.find_children("Vista_*", "MeshInstance3D", true, false):
		if mi.name.begins_with("Vista_fog") or mi.name.begins_with("Vista_bay"):   # the glowing haze bands read as a wall in the distance (Kevin, 2026-12-11): gone
			mi.free()
		elif mi.name.begins_with("Vista_lake"):   # open water (lake_water.gdshader), mirroring the village, the groves and the probe below
			var lm := ShaderMaterial.new()
			lm.shader = LAKE_SHADER
			lm.render_priority = VISTA_PRIORITY
			mi.material_override = lm
			mi.lod_bias = 100.0   # never simplified: its flat grid carries the distance to the shore
			add_child(Lake.new(lm, mi.mesh, village.posts()))   # its waves (lake.gd)
		else:
			_vista(mi, 0.05)
	_ranges(far)
	v.find_child("Village_paths", true, false).free()   # stone now, laid along it (build_village_stones.py)
	add_child(solid_ground(models.VILLAGE_STONES.instantiate()))
	add_child(solid_ground(banks))
	# the lake mirrors the valley: a box-projected probe over it (sky, ridges, groves, the village's lit windows), rendered once
	# and again when the hour has moved on (_process), so it costs nothing between
	_probe = ReflectionProbe.new()
	_probe.name = "LakeProbe"
	_probe.position = VALLEY + Vector3(2, 5, -14)   # reaching down the arm
	_probe.size = Vector3(130, 44, 164)
	_probe.origin_offset = Vector3(-2, -3.5, 14)
	_probe.box_projection = true
	_probe.max_distance = 1600.0
	_probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED   # reflections only: the village keeps its own light
	_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	far.add_child(_probe)
	_draw_distances(far)
	_apron(road_model, far, far_hm)   # after the ranges (it lies under them) and after the draw distances (its centre is far off: it faded out in patches)


## Snow past the terrain's end (Kevin, 2026-12-13: "fill in the missing snow", "make it vary like the rest, with
## footprints"): an apron APRON_PAD m wide on an APRON_GR grid round the road's terrain and the inn yard. Every point
## outside them (and outside the town's ground) takes the height of the nearest terrain edge (a flood out from the edge,
## so the gaps beside the yard, round the town and round the corners fill too), rising APRON_RISE per metre toward
## the ranges, with drifts and dunes growing in over the first DUNE_IN m. It runs on under the nearest ring of ranges
## (Vista_ridge0 and the snow under the pass's and the mine's peaks); its collider climbs their slopes: the keeper walks out to real mountains, never to an edge or an invisible wall. Its edge vertices tuck UNDER m under the
## terrain's own so no crack shows. HillSnow material (SnowLook's ground look), a heightmap collider, and SnowTrails
## fields for it and the far hillside, so they take prints. Built on the worker thread; the fields go in at _ready.
const APRON_GR := 8.0
const APRON_PAD := 600.0   ## out past the foot of the nearest ring of ranges (Vista_ridge0, solid), so it never ends in view
const APRON_RISE := 0.06
const DUNE_IN := 60.0
const UNDER := 0.35
var _snow_fields: Array = []   ## [origin, step, nx, nz, heights, albedo] for SnowTrails.add_field, from the worker

func _apron(road_model: Node, far: Node3D, far_hm: HeightMapShape3D) -> void:
	var known := {}   # Vector2i on the 2 m grid -> height
	var mat: Material = null
	var srcs: Array = []
	for nm in ["Road_terrain", "Road_terrainvalley", "Road_terrainfar", "Road_terrainupland"]:
		var mi := road_model.find_child(nm, true, false) as MeshInstance3D
		if mi == null:
			mi = far.find_child(nm, true, false) as MeshInstance3D
		if mi and mi.mesh:
			srcs.append([mi, _local_xf(mi)])
			if mat == null:
				mat = mi.mesh.surface_get_material(0)
	var yard_scene: Node = load("res://assets/models/inn_yard.glb").instantiate()   # the yard's terrain, in the same space (mountain_inn.gd)
	for mi in yard_scene.find_children("Yard_terrain*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != yard_scene and n is Node3D:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		srcs.append([mi, xf])
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for sx in srcs:
		var m := (sx[0] as MeshInstance3D).mesh
		for si in m.get_surface_count():
			for v: Vector3 in m.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
				var g: Vector3 = sx[1] * v
				var k := Vector2i(roundi(g.x / 2.0), roundi(g.z / 2.0))
				known[k] = maxf(known.get(k, -INF), g.y)
				lo = lo.min(Vector2(g.x, g.z))
				hi = hi.max(Vector2(g.x, g.z))
	yard_scene.free()
	for k: Vector2i in known.keys():   # the upland's grid is 4 m: the point between two of its own (the apron's grid falls there)
		if not known.has(k + Vector2i(1, 0)) and known.has(k + Vector2i(2, 0)):
			known[k + Vector2i(1, 0)] = (known[k] + known[k + Vector2i(2, 0)]) * 0.5
	if known.is_empty():
		return
	var o := ((lo - Vector2.ONE * APRON_PAD) / APRON_GR).floor() * APRON_GR
	var nx := int((hi.x - o.x + APRON_PAD) / APRON_GR) + 2
	var nz := int((hi.y - o.y + APRON_PAD) / APRON_GR) + 2
	var n := nx * nz
	var kh := PackedFloat32Array()   # the terrain's height at each point, NAN off it
	kh.resize(n)
	var step := int(APRON_GR / 2.0)
	for iz in nz:
		for ix in nx:
			var k := Vector2i(roundi(o.x / 2.0) + ix * step, roundi(o.y / 2.0) + iz * step)
			kh[iz * nx + ix] = known.get(k, NAN)
	# the town's ground (at the road's end, town_at) is terrain too: its triangles on the grid, so the apron meets its edge
	var town_scene: Node = load("res://assets/models/town_ground.glb").instantiate()
	for tm in town_scene.find_children("*", "MeshInstance3D", true, false):
		if String(tm.name).begins_with("Curb") or String(tm.name).begins_with("Sidewalk"):   # thousands of small stones, none of them the ground
			continue
		var xf := town_at
		var tn: Node = tm
		var chain := Transform3D.IDENTITY
		while tn != town_scene and tn is Node3D:
			chain = (tn as Node3D).transform * chain
			tn = tn.get_parent()
		xf = town_at * chain
		var tmesh := (tm as MeshInstance3D).mesh
		for si in tmesh.get_surface_count():
			var arr := tmesh.surface_get_arrays(si)
			var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ii: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var tn_ := ii.size() if ii.size() > 0 else vv.size()
			for t in range(0, tn_ - 2, 3):
				var a := xf * vv[ii[t] if ii.size() > 0 else t]
				var b := xf * vv[ii[t + 1] if ii.size() > 0 else t + 1]
				var c := xf * vv[ii[t + 2] if ii.size() > 0 else t + 2]
				var den := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
				if absf(den) < 1e-6:
					continue
				for j in range(maxi(0, floori((minf(a.z, minf(b.z, c.z)) - o.y) / APRON_GR)), mini(nz - 1, ceili((maxf(a.z, maxf(b.z, c.z)) - o.y) / APRON_GR)) + 1):
					var pz := o.y + j * APRON_GR
					for i in range(maxi(0, floori((minf(a.x, minf(b.x, c.x)) - o.x) / APRON_GR)), mini(nx - 1, ceili((maxf(a.x, maxf(b.x, c.x)) - o.x) / APRON_GR)) + 1):
						var px := o.x + i * APRON_GR
						var w1 := ((b.z - c.z) * (px - c.x) + (c.x - b.x) * (pz - c.z)) / den
						var w2 := ((c.z - a.z) * (px - c.x) + (a.x - c.x) * (pz - c.z)) / den
						if w1 < 0.0 or w2 < 0.0 or w1 + w2 > 1.0:
							continue
						var k := j * nx + i
						var y := w1 * a.y + w2 * b.y + (1.0 - w1 - w2) * c.y
						kh[k] = y if is_nan(kh[k]) else maxf(kh[k], y)
	town_scene.free()
	# out: every point off the terrain, the yard and the town, holes between them included (a gap showed beside the town)
	var out := PackedByteArray()
	out.resize(n)
	var q: Array[int] = []
	for c in n:
		if is_nan(kh[c]):
			out[c] = 1
	# heights out there: the nearest edge point's, by a flood out from the edge (distance in steps)
	var h := PackedFloat32Array()
	h.resize(n)
	h.fill(NAN)
	var dist := PackedInt32Array()
	dist.resize(n)
	q.clear()
	for c in n:
		if not is_nan(kh[c]):
			var edge := false
			for d in [-1, 1, -nx, nx, -nx - 1, -nx + 1, nx - 1, nx + 1]:   # corners too, or the square between them is left out: a hole in the snow
				var e: int = c + d
				if e >= 0 and e < n and out[e] == 1:
					edge = true
			if edge:
				h[c] = kh[c] - UNDER
				q.append(c)
	var qi := 0
	while qi < q.size():
		var c := q[qi]
		qi += 1
		for d in [-1, 1, -nx, nx]:
			var e: int = c + d
			if e < 0 or e >= n or (absi(d) == 1 and e / nx != c / nx):
				continue
			if out[e] == 1 and is_nan(h[e]):
				h[e] = h[c] if dist[c] > 0 else h[c] + UNDER
				dist[e] = dist[c] + 1
				q.append(e)
	var noise := FastNoiseLite.new()
	noise.seed = 1213
	noise.frequency = 0.011
	noise.fractal_octaves = 3
	var ripple := FastNoiseLite.new()
	ripple.seed = 77
	ripple.noise_type = FastNoiseLite.TYPE_CELLULAR   # wind-cut drifts
	ripple.frequency = 0.03
	for c in n:
		if out[c] == 1 and not is_nan(h[c]):
			var x := o.x + (c % nx) * APRON_GR
			var z := o.y + (c / nx) * APRON_GR
			var dd := dist[c] * APRON_GR
			var grow := smoothstep(0.0, DUNE_IN, dd)
			h[c] += dd * APRON_RISE * grow + grow * (noise.get_noise_2d(x, z) * 3.2 + absf(ripple.get_noise_2d(x, z)) * 1.4)
	# under the nearest ranges: never above their slopes (it showed through them in dark slivers), and past them sunk out of
	# sight (points the flood cannot reach from the terrain without passing under a mountain)
	var rh := PackedFloat32Array()
	rh.resize(n)
	rh.fill(NAN)
	for rm in far.find_children("Vista_ridge*", "MeshInstance3D", true, false).filter(func(m): return String(m.name).left(12) in ["Vista_ridge0", "Vista_ridgeQ", "Vista_ridgeM"]):
		var rxf := _local_xf(rm)
		var rmesh := (rm as MeshInstance3D).mesh
		for si in rmesh.get_surface_count():
			var arr := rmesh.surface_get_arrays(si)
			var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ii: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var tn := ii.size() if ii.size() > 0 else vv.size()
			for t in range(0, tn - 2, 3):
				var a := rxf * vv[ii[t] if ii.size() > 0 else t]
				var b := rxf * vv[ii[t + 1] if ii.size() > 0 else t + 1]
				var c := rxf * vv[ii[t + 2] if ii.size() > 0 else t + 2]
				var den := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
				if absf(den) < 1e-6:
					continue
				var i0 := maxi(0, floori((minf(a.x, minf(b.x, c.x)) - o.x) / APRON_GR))
				var i1 := mini(nx - 1, ceili((maxf(a.x, maxf(b.x, c.x)) - o.x) / APRON_GR))
				var j0 := maxi(0, floori((minf(a.z, minf(b.z, c.z)) - o.y) / APRON_GR))
				var j1 := mini(nz - 1, ceili((maxf(a.z, maxf(b.z, c.z)) - o.y) / APRON_GR))
				for j in range(j0, j1 + 1):
					var pz := o.y + j * APRON_GR
					for i in range(i0, i1 + 1):
						var px := o.x + i * APRON_GR
						var w1 := ((b.z - c.z) * (px - c.x) + (c.x - b.x) * (pz - c.z)) / den
						var w2 := ((c.z - a.z) * (px - c.x) + (a.x - c.x) * (pz - c.z)) / den
						if w1 < 0.0 or w2 < 0.0 or w1 + w2 > 1.0:
							continue
						var y := w1 * a.y + w2 * b.y + (1.0 - w1 - w2) * c.y
						var k := j * nx + i
						rh[k] = y if is_nan(rh[k]) else maxf(rh[k], y)   # the top face: the mountain's skin
	var under := PackedByteArray()   # under a range's slope: the snow stops just inside it
	under.resize(n)
	for c in n:
		if out[c] == 1 and not is_nan(h[c]) and not is_nan(rh[c]) and rh[c] > h[c] + 1.0:
			under[c] = 1
			h[c] = minf(h[c], rh[c] - 25.0)   # well inside: 3 m under poked out between the ranges' big faces in dark slivers
	var inside := PackedByteArray()   # out-points reached from the terrain without passing under a range
	inside.resize(n)
	q.clear()
	for c in n:
		if out[c] == 1 and dist[c] == 1 and under[c] == 0:
			inside[c] = 1
			q.append(c)
	qi = 0
	while qi < q.size():
		var c := q[qi]
		qi += 1
		for d in [-1, 1, -nx, nx]:
			var e: int = c + d
			if e < 0 or e >= n or (absi(d) == 1 and e / nx != c / nx):
				continue
			if out[e] == 1 and inside[e] == 0:
				inside[e] = 1
				if under[e] == 0:
					q.append(e)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if mat:
		st.set_material(mat)
	for iz in nz - 1:
		for ix in nx - 1:
			var cs := [iz * nx + ix, iz * nx + ix + 1, (iz + 1) * nx + ix + 1, (iz + 1) * nx + ix]
			var drawn := false
			var ok := true
			var open_ := false
			for c: int in cs:
				drawn = drawn or out[c] == 1
				ok = ok and not is_nan(h[c])
				open_ = open_ or (out[c] == 0 or (inside[c] == 1 and under[c] == 0))
			if not drawn or not ok or not open_:   # past the ranges' feet: nobody sees it
				continue
			for t in [[0, 1, 2], [0, 2, 3]]:   # clockwise from above (Godot's front): the other way it was invisible from above
				for k in t:
					var c: int = cs[k]
					var v := Vector3(o.x + (c % nx) * APRON_GR, h[c], o.y + (c / nx) * APRON_GR)
					st.set_uv(Vector2(v.x, v.z) * 0.05)
					st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Road_apron"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # it lies past the 45 m the sun's shadows reach nearly everywhere, and was 880,000 triangles in them
	mi.mesh = st.commit()
	_skirt(mi.mesh, mat, known, func(p: Vector2) -> bool:   # does the apron lie there?
		var i := clampi(floori((p.x - o.x) / APRON_GR), 0, nx - 2)
		var c := clampi(floori((p.y - o.y) / APRON_GR), 0, nz - 2) * nx + i
		return out[c] == 1 or out[c + 1] == 1 or out[c + nx] == 1 or out[c + nx + 1] == 1)
	mi.layers = PerfTune.FAR_LAYER
	far.add_child(mi)
	# the collider: the apron's heights; on the terrain (where its own colliders are) sunk well out of the way
	var low := 1e9
	for c in n:
		if not is_nan(h[c]):
			low = minf(low, h[c])
	var solid := PackedFloat32Array()
	solid.resize(n)
	for c in n:
		# under a range the ground is the mountain's own slope (a trimesh of the ranges reached into the town's doors)
		solid[c] = ((rh[c] if out[c] == 1 and not is_nan(rh[c]) and rh[c] > h[c] else h[c]) if not is_nan(h[c]) else low - 40.0) / APRON_GR
	var hs := HeightMapShape3D.new()
	hs.map_width = nx
	hs.map_depth = nz
	hs.map_data = solid
	var body := StaticBody3D.new()
	body.name = "Road_apron_col"
	var col := CollisionShape3D.new()
	col.shape = hs
	col.scale = Vector3.ONE * APRON_GR
	col.position = Vector3(o.x + (nx - 1) * APRON_GR * 0.5, 0.0, o.y + (nz - 1) * APRON_GR * 0.5)
	body.add_child(col)
	far.add_child(body)
	var albedo: Color = (mat as BaseMaterial3D).albedo_color if mat is BaseMaterial3D else Color("E6EBF3")
	var fh := PackedFloat32Array(h)
	for c in n:   # prints only where the apron is the ground (its tucked-under edge is the terrain's)
		if out[c] == 0:
			fh[c] = NAN
	_snow_fields.append([o, APRON_GR, nx, nz, fh, albedo])
	if far_hm:   # the far hillside: its heightmap, NAN where it has no ground (the cells it filled low)
		var fm := far.find_child("Road_terrainfar", true, false) as MeshInstance3D
		var ab := fm.mesh.get_aabb()
		var xf := _local_xf(fm)
		var d2 := far_hm.map_data
		var mn := INF
		for v in d2:
			mn = minf(mn, v)
		var g2 := PackedFloat32Array()
		g2.resize(d2.size())
		for c in d2.size():
			g2[c] = NAN if d2[c] <= mn + 0.001 else d2[c] * 2.0 + xf.origin.y
		_snow_fields.append([Vector2(ab.position.x + xf.origin.x, ab.position.z + xf.origin.z), 2.0, far_hm.map_width, far_hm.map_depth, g2, albedo])


## The far village, groves and roadside dressing are 1,900 meshes, all drawn wherever they were in view (through the inn's
## door, 2,400 draw calls a pass). Each is now drawn only within DRAW_K times its size (a reed 90 m, a cabin 700 m), fading out
## over the last 30% so nothing pops. Meshes with their own range (the LOD pines) and the huge far terrain keep theirs.
const DRAW_K := 100.0
const DRAW_MIN := 80.0   ## m: at 40 the snow clumps and stakes by the road came up in front of the car

static func _draw_distances(root: Node) -> void:
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if g.visibility_range_end > 0.0 or g.visibility_range_begin > 0.0:
			continue
		var size := g.get_aabb().size
		var sc := Vector3.ONE
		var p: Node = g
		while p is Node3D:
			sc *= (p as Node3D).transform.basis.get_scale()
			p = p.get_parent()
		var r := maxf(size.x * sc.x, maxf(size.y * sc.y, size.z * sc.z)) * DRAW_K
		if r > 1500.0:
			continue   # the ranges, the far terrain, the lake: always drawn
		g.visibility_range_end = maxf(r, 40.0 if g is GPUParticles3D else DRAW_MIN)   # the falls' spray has no buffers the first frame it is drawn (an engine error each): not from the yard
		g.visibility_range_end_margin = g.visibility_range_end * 0.3
		g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		g.add_to_group("fades")


## Right of travel at path point k (flat).
func path_r(k: int) -> Vector3:
	var t := path[mini(k + 1, path.size() - 1)] - path[maxi(k - 1, 0)]
	t.y = 0
	return t.normalized().cross(Vector3.UP)


## A node's transform relative to this zone, walking up the parents (works off the tree, where global_transform does not).
func _local_xf(n: Node3D) -> Transform3D:
	var xf := n.transform
	var p := n.get_parent()
	while p != self and p is Node3D:
		xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


const PEAK_MAPS := "res://assets/models/peaks/%s.png"   ## trace_peaks.py: each kind's snow, hollows and rock, and (_n) which way it faces
const FAR_ROW := 1150.0   ## metres from the valley's middle: the mountains past this stand in the second row, hazed toward the sky

## The mountains (build_ranges.py): one mesh and one set of maps a kind, and the snowfields between them. Only the high pass's (Q) and the
## mine's (M) are solid: you can walk to those. The apron's collider climbs the near hills (Vista_ridge0).
func _ranges(far: Node3D) -> void:
	var r: Node3D = models.RANGES.instantiate()
	far.add_child(r)
	var mats := {}
	for mi: MeshInstance3D in r.find_children("Vista_*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # hundreds of metres off, past the 45 m the shadows reach; their boxes put them in every shadow map
		var close := n.begins_with("Vista_peakQ") or n.begins_with("Vista_peakM") or n.begins_with("Vista_ridgeQ") or n.begins_with("Vista_ridgeM")
		if close:
			mi.create_trimesh_collision()
		var kind := mi.mesh.surface_get_material(0).resource_name
		var back := Vector2(mi.position.x - 50.0, mi.position.z - 330.0).length() > FAR_ROW
		var key := [kind, close, back]
		if not mats.has(key):
			var m := ShaderMaterial.new()
			m.shader = VISTA_SHADER
			m.render_priority = VISTA_PRIORITY
			m.set_shader_parameter("massif", 1.0)
			m.set_shader_parameter("massif_h", 90.0 if close else (600.0 if back else 420.0))
			m.set_shader_parameter("foot_lo", 30.0 if close else 10.0)
			m.set_shader_parameter("foot_hi", 55.0 if close else 90.0)
			m.set_shader_parameter("far_tint", 0.3 if back else 0.0)
			var map := kind.trim_prefix("Peak_") if kind.begins_with("Peak_") else "hill"
			m.set_shader_parameter("mapped", map != "hill")
			m.set_shader_parameter("painted", n == "Vista_pine_low")
			m.set_shader_parameter("peak_tex", load(PEAK_MAPS % map))
			m.set_shader_parameter("peak_n", load(PEAK_MAPS % (map + "_n")))
			mats[key] = m
		if n == "Vista_pine_low":
			_hill_pines(far, mi.mesh, mats[key])
			mi.free()   # not queue_free: on a worker thread the main one would free it under the worker (Job.check_queue)
			continue
		mi.set_surface_override_material(0, mats[key])

## The apron tucks UNDER below the terrain's edge: from the low side you saw the sky through that step, a bright line across the snow. So the
## edge hangs down past it, lit as the flat snow it belongs to. `known`: the terrain on its 2 m grid; `over`: is this spot the apron's?
func _skirt(mesh: ArrayMesh, mat: Material, known: Dictionary, over: Callable) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	st.set_normal(Vector3.UP)
	var drop := Vector3.DOWN * (UNDER + 1.0)
	for k: Vector2i in known:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			if not known.has(k + d):
				continue
			var side := Vector2i(d.y, d.x)
			var one: bool = known.has(k + side) and known.has(k + d + side)
			var two: bool = known.has(k - side) and known.has(k + d - side)
			if one == two or not over.call(Vector2(2 * k + d) + Vector2(side) * (-1.0 if one else 1.0)):
				continue
			var a := Vector3(k.x * 2.0, known[k], k.y * 2.0)
			var b := Vector3((k.x + d.x) * 2.0, known[k + d], (k.y + d.y) * 2.0)
			for v: Vector3 in [a, b, b + drop, a, b + drop, a + drop, b, a, a + drop, b, a + drop, b + drop]:   # seen from both sides
				st.set_uv(Vector2(v.x, v.z) * 0.05)
				st.add_vertex(v)
	st.commit(mesh)


## Kevin's own pines on the near hills (build_ranges.py `forest` says where), one kind to a grove of HILL_CELL metres and a second mixed in.
const HILL_CELL := 80.0
const HILL_PATCH := 3   ## groves a side drawn as one patch: each grove on its own was 1,000 draw calls on the road
func _hill_pines(far: Node3D, low: Mesh, mat: ShaderMaterial) -> void:
	var kinds := []
	for k in ["Tree_pine1", "Tree_pine2", "Tree_pine5", "Tree_pine6", "Tree_pine4", "Tree_pine7"]:
		kinds.append(Pines.hill_mesh(k, low, mat))
	var cells := {}
	for s: Array in JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/peaks/pines.json")):
		var c := Vector2i(floori(s[0] / HILL_CELL), floori(s[2] / HILL_CELL))
		var k := posmod(c.x * 7 + c.y * 3 + (2 if fposmod(s[4] * 7.0, 1.0) < 0.35 else 0), kinds.size())
		var up: float = s[3] / (kinds[k] as Mesh).get_aabb().end.y
		cells.get_or_add([Vector2i(floori(c.x / float(HILL_PATCH)), floori(c.y / float(HILL_PATCH))), k], []).append(Transform3D(Basis(Vector3.UP, s[4]).scaled(Vector3(up * (0.9 + 0.25 * fposmod(s[4] * 3.0, 1.0)), up, up)), Vector3(s[0], s[1], s[2])))
	for c in cells:
		var mi := Pines._mmi(kinds[c[1]], cells[c])
		mi.name = "Hill_pines_%d_%d_%d" % [c[0].x, c[0].y, c[1]]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = PerfTune.FAR_LAYER
		far.add_child(mi)
		Pines.tell(far, cells[c], kinds[c[1]])

## Rocks along the wild rivers' banks (build_road.py PropAt_wrock1..3), one MultiMesh a kind.
func _wild_rocks(far: Node3D, clay: Node, kind: String) -> void:
	var src := clay.find_child("V_" + kind.trim_prefix("w"), false, false).find_child("*Clay", true, false) as MeshInstance3D
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = src.mesh
	mm.instance_count = props_at[kind].size()
	for i in mm.instance_count:
		mm.set_instance_transform(i, props_at[kind][i])
	_vista(src, 0.15)
	var inst := MultiMeshInstance3D.new()
	inst.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # MultiMesh: see PERF.md, the render thread
	inst.name = "Wild_" + kind
	inst.multimesh = mm
	inst.material_override = src.get_surface_override_material(0)
	far.add_child(inst)


## The rock cuts beside the road (Kevin, 2027-01-02): hewn like the village's cliffs (build_rock_cuts.py). The old wall under them is what you bump into.
func _rock_cuts(road_model: Node) -> void:
	for old in ["Road_rockcut*", "Road_cutsnow*", "Look_icicles*"]:   # the icicles hung off the old ledges
		for mi: MeshInstance3D in road_model.find_children(old, "MeshInstance3D", true, false):
			mi.visible = false
	var cuts: Node3D = models.ROCK_CUTS.instantiate()
	cuts.name = "RockCuts"
	add_child(cuts)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/rock_cut.gdshader")
	m.set_shader_parameter("stone_tex", STONE)
	for mi: MeshInstance3D in cuts.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = SnowLook.make() if mi.name == &"CutCap" else m


## Maplewood Falls (Christian, 2026-12-22): the mountain behind the town with its two-step falls (build_falls.py), and the fishing village's cliffs,
## second falls and river (build_village_cliffs.py). Both models are in the zone's own space.
func _falls(far: Node3D) -> void:
	for sc: PackedScene in [models.FALLS, models.VILLAGE_CLIFFS, models.VILLAGE_BOWL]:
		var model := sc.instantiate()
		far.add_child(model)
		for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var n := String(mi.name)
			if n.ends_with("Col") or n == "VRiver":
				mi.create_trimesh_collision()
				if n.ends_with("Col"):
					mi.mesh = null
					continue
			var big := n.begins_with("Falls")
			if n.contains("Water") or n.contains("Pool") or n.begins_with("FallsRiver"):
				var m := ShaderMaterial.new()
				m.shader = FALLS_WATER
				var river := n.contains("River")
				m.set_shader_parameter("kind", 1 if river else (0 if n.contains("Pool") else 2))
				m.set_shader_parameter("grain", 3.6 if big else 1.0)
				m.set_shader_parameter("massif_h", 185.0 if big else 0.0)   # lit with its mountain, below
				m.render_priority = VISTA_PRIORITY
				mi.material_override = m
				if river or n.contains("Pool"):
					mi.add_to_group(Reflections.WATER)
					Shallows.add(mi)
			else:
				_vista(mi, 0.1 if big else 0.2)
				(mi.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("shaded", false)
				if big:   # one more peak of the ranges: the same rock, snow, light and air
					(mi.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("massif", 1.0)
					(mi.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("massif_h", 185.0)
					(mi.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("foot_lo", 26.0)
					(mi.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("foot_hi", 60.0)
					_clay_rock(mi.get_surface_override_material(0))
				else:
					(mi.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("lift", 0.84)
					(mi.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("rocky", 1.0)
					(mi.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("stone_tex", STONE)
					(mi.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("ringed", n != "VRiver")   # its banks lie under river_snow.glb


## The snow on the banks of the river in `where` ("Village" or "Town"), in that zone's own space.
static func river_snow(where: String) -> Node3D:
	var all := RIVER_SNOW.instantiate()
	var part := all.find_child(where, false, false) as Node3D
	all.remove_child(part)
	part.owner = null
	all.free()
	part.name = "RiverSnow"
	return part


## Its ...Col meshes are what you stand on, never drawn.
static func solid_ground(model: Node3D) -> Node3D:
	for mi: MeshInstance3D in model.find_children("*Col*", "MeshInstance3D", true, false):
		mi.create_trimesh_collision()
		mi.mesh = null
	return model


## Drops, mist and the roar where each fall lands (falls_spray.gd). The great falls have two: the ledge half way down, and the pool.
func _spray(far: Node3D) -> void:
	var by := func(n: String) -> MeshInstance3D: return far.find_child(n, true, false) as MeshInstance3D
	FallsSpray.on(by.call("FallsWaterHi"), null, 3.6)
	FallsSpray.on(by.call("FallsWaterLo"), by.call("FallsPool"), 3.6, 34.0, 420.0, -5.0)
	FallsSpray.on(by.call("VFallsWater"), by.call("VPool"), 1.0, 7.0, 95.0, -5.0, true)


## The clay rock of the falls' mountain's bare ribs (build_mountain_rock.py).
func _clay_rock(m: ShaderMaterial) -> void:
	m.set_shader_parameter("rock_tex", ROCK_TEX)
	m.set_shader_parameter("rock_n", ROCK_N)
	m.set_shader_parameter("lift", 0.72)
	m.set_shader_parameter("peak_tex", load(PEAK_MAPS % "hill"))   # and the other mountains' rock, seen from afar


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
				m.set_shader_parameter("shaded", not src.resource_name in ["MapleLeaves", "TreeSnow"])   # a crown's own cards would shade it black
				if src.emission_enabled:
					m.set_shader_parameter("emission", src.emission)
					m.set_shader_parameter("emission_energy", src.emission_energy_multiplier * glow)
				if src.resource_name == "HillSnow":   # the valley floor round the lake: soft light, so it reads as one pale snowfield
					m.set_shader_parameter("facet", 0.7)
					m.set_shader_parameter("fade", 1.0)
				elif src.resource_name == "ShoreIce":
					m.set_shader_parameter("ice", 1.0)
				elif src.resource_name == "TrailSnow":
					m.set_shader_parameter("fade", 2.0)
				if src.albedo_texture:   # baked clay
					m.set_shader_parameter("clay", 1.0)
					m.set_shader_parameter("tex", src.albedo_texture)
					m.set_shader_parameter("ntex", src.normal_texture)
					m.set_shader_parameter("facet", 0.6)
				elif src.resource_name in ["Bark", "MapleLeaves", "TreeSnow"]:
					m.set_shader_parameter("vcol", 1.0)
					m.set_shader_parameter("facet", 0.45)
				m.set_shader_parameter("haze_k", haze_k)
				m.render_priority = VISTA_PRIORITY
				cache[src] = m
			if src.resource_name == "HillSnow" and (mi.name == "Vista_shore" or mi.name == "Vista_drifts"):
				continue   # you walk here: the ground's own snow (SnowLook), or its edge shows as a white seam
			mi.set_surface_override_material(i, cache[src])


## Kevin: the inn's fog (sky.gd, 1.0's FogExp2) made the drive bland. On the road it is thinned so pines and rocks within
## about 80 m keep their colour, and capped so the far ranges keep only a light haze (fog.gdshader, vista.gdshader).
const DRIVE_FOG := Vector2(0.16, 0.7)
const VALLEY_LOD := 150.0   ## the valley's tree clusters (seen only from the lookout, 75-115 m off)
const TREE_LOD := 120.0   ## Pines.plant: detailed pines inside this, Tree_far clusters past it, crossfaded


func _ready() -> void:
	prepare_zone()
	if fed_later:
		return
	if not $Props.prebuilt:   # --road adds the zone straight into the tree: Props' own _ready built nothing, before anything was planted
		SOLID.build($Props)
		$Props.prebuilt = true
	finish_zone()


const TUFT_SEEN := 200.0   ## m: a tuft under a metre tall is thinner than a pixel there

## Every tuft of grass and reeds as one mesh: blade by blade they were 2,000 meshes with a shadow each, 700 draw calls on the road, looked through on
## every frame wherever you were. Here, not in prepare_zone: off the main thread each blade read back waits for a frame to be drawn.
func _whole_tufts() -> void:
	var known := {}
	for p: Node3D in $Vista.find_children("*", "Node3D", false, false).filter(func(n): return n.has_meta("tuft")):
		var key: String = p.get_meta("tuft")
		if not known.has(key):
			var by := {}
			for mi: MeshInstance3D in p.find_children("*", "MeshInstance3D", true, false):
				var xf := mi.transform
				var up := mi.get_parent() as Node3D
				while up != p:
					xf = up.transform * xf
					up = up.get_parent() as Node3D
				for i in mi.mesh.get_surface_count():
					var m := mi.get_active_material(i)
					if not by.has(m):
						by[m] = SurfaceTool.new()
					by[m].append_from(mi.mesh, i, xf)
			var whole := ArrayMesh.new()
			for m in by:
				by[m].commit(whole)
				whole.surface_set_material(whole.get_surface_count() - 1, m)
			known[key] = whole
		for c in p.get_children():
			c.free()
		var one := MeshInstance3D.new()
		one.mesh = known[key]
		one.visibility_range_end = TUFT_SEEN
		p.add_child(one)


## What needs the zone's whole tree in: the lights and smoke on its marks, the peaks' life on the far ranges.
func finish_zone() -> void:
	_whole_tufts()
	_apply_weather()
	_light_props()
	_reflections()
	village.open()
	mine.open()
	syrup.open()
	ski.open()
	way.open()
	Fair.open(self)
	kennel.open()
	if SnowTrails.inst:   # the far hillside and the apron take prints (_apron)
		for f in _snow_fields:
			SnowTrails.inst.add_field(Vector2(f[0].x, f[0].y) + Vector2(global_position.x, global_position.z), f[1], f[2], f[3], f[4], f[5])
	add_child(RoadLift.new(self))   # a resident hitching to town, some days (road_lift.gd)
	add_child(LakeSink.new(self))   # drive into the valley lake: the car sinks, then it is back on the lane (lake_sink.gd)
	add_child(PeakLife.new(self))   # cloud caps, spindrift, far lights, the odd avalanche (peak_life.gd)
	add_child(ValleyTrain.new())   # crosses the valley at set hours (valley_train.gd)
	add_child(MountainHighway.new())   # the highway along the south range, beyond the town (mountain_highway.gd)
	# no RoadPatches (road_patches.gd): Kevin wants the road clear, no ice, slush or puddles (2026-12-10)
	RenderingServer.global_shader_parameter_set("ck_fog_drive", DRIVE_FOG)


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("ck_fog_drive", Vector2.ONE)


## The bridge's planks (build_road.py: 0.29 m wide every 0.32 m, their tops on the centreline +-8 mm) leave 3 cm gaps with
## the creek half a metre below: a wheel's ray fell through one about every tenth tick, the wheel dropped, the car jolted
## and now and then swerved into the parapet. A slab just under the lowest plank top fills them, one piece per path step.
const BRIDGE_S := Vector2(253.3, 266.7)   ## m along the path: the deck (build_road.py BRIDGE_S 260 +- BRIDGE_HALF 6.5)
const BRIDGE_HALF_W := 3.2               ## m either side of the centreline, inside the parapet posts (W 3.5)

func _bridge_deck() -> void:
	var body := StaticBody3D.new()
	body.name = "BridgeDeck"
	var at := [BRIDGE_S.x]
	for s in range(ceili(BRIDGE_S.x / 2.0) * 2, int(BRIDGE_S.y) + 1, 2):   # the path's own points (every 2 m) in between
		if s < BRIDGE_S.y:
			at.append(float(s))
	at.append(BRIDGE_S.y)
	for k in range(1, at.size()):
		var a := _path_at(at[k - 1])
		var b := _path_at(at[k])
		var side := (b - a).cross(Vector3.UP).normalized() * BRIDGE_HALF_W
		var pts := PackedVector3Array()
		for p in [a, b]:
			for d in [-0.012, -0.16]:
				pts.append_array([p + side + Vector3.UP * d, p - side + Vector3.UP * d])
		var cs := CollisionShape3D.new()
		cs.shape = ConvexPolygonShape3D.new()
		cs.shape.points = pts
		body.add_child(cs)
	add_child(body)


## The centreline point `s` m along the path.
func _path_at(s: float) -> Vector3:
	var i := clampi(path_s.bsearch(s), 1, path.size() - 1)
	return path[i - 1].lerp(path[i], (s - path_s[i - 1]) / maxf(path_s[i] - path_s[i - 1], 0.001))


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
	var lp := $Ground/Road.find_children("LanePt_*", "Node3D", true, false)
	lp.sort_custom(func(a, b): return a.name.naturalnocasecmp_to(b.name) < 0)
	for n in lp:
		lane_path.append(_local_xf(n).origin)
	var pp := $Ground/Road.find_children("PassPt_*", "Node3D", true, false)
	pp.sort_custom(func(a, b): return a.name.naturalnocasecmp_to(b.name) < 0)
	for n in pp:
		pass_path.append(_local_xf(n).origin)
	var pv := $Ground/Road.find_children("PassView_*", "Node3D", true, false)
	pv.sort_custom(func(a, b): return a.name.naturalnocasecmp_to(b.name) < 0)
	for n in pv:
		pass_views.append(_local_xf(n))
	park_start = _local_xf($Ground/Road.find_child("ParkStart")).origin
	park_end = _local_xf($Ground/Road.find_child("ParkEnd")).origin
	var t := _local_xf($Ground/Road.find_child("TownAt"))
	town_at = Transform3D(Basis(Vector3.UP, t.basis.get_euler().y), t.origin)


## The road is bare asphalt whatever the weather.
## Falling snow follows the same seed (snowfall.gd); the drifts and how far the clutter sinks come from it in road_scatter.gd.
func _apply_weather() -> void:
	# the slushy wheel-track strips read as sludge on the asphalt: the road stays clear (Kevin, 2026-12-10)
	for mi in $Ground/Road.find_children("Road_tracks*", "MeshInstance3D", true, false):
		mi.visible = false


## The lamps and windows in the village's water, and a damp spot on the road by every other lamp that stands at it (reflections.gd).
func _reflections() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var all := await Reflections.light_water(self, Reflections.lights(self))
	var spots := []
	var seen := 0
	for l: Node3D in find_children("*", "Light3D", true, false):
		var street := l is SpotLight3D and l.get_parent().has_method("lit")
		if not street and not l in _lamps:
			continue
		var best := Vector3.INF
		for p in path:
			var q := to_global(p)
			if q.distance_squared_to(l.global_position) < best.distance_squared_to(l.global_position):
				best = q
		var off := (l.global_position - best) * Vector3(1, 0, 1)
		if off.length() > 8.0:
			continue
		seen += 1
		if seen % 2 == 1:
			spots.append([best + off.limit_length(1.8), off.cross(Vector3.UP)])
	Reflections.wet(self, spots, all)


## Lights and smoke for the props (on the main thread: the smoke's cloud sheet is a texture).
func _light_props() -> void:
	var marks := find_children("*", "Node3D", true, false).filter(func(m): return m.get_class() == "Node3D")   # the model's empties
	for m in marks:
		var shrine: bool = String(m.name).begins_with("ShrineLamp")
		var lamp_scene: Node = m.get_parent()
		while lamp_scene and not lamp_scene.has_method("lit"):
			lamp_scene = lamp_scene.get_parent()
		if not shrine and (not String(m.name).begins_with("Lamp") or lamp_scene or m.get_parent().get_parent() == $Vista or village.is_ancestor_of(m) or mine.is_ancestor_of(m) or way.is_ancestor_of(m)):
			continue   # streetlight.tscn brings its own light (lamp.gd lights it at dusk); the far village's porch lamps glow without one
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.72, 0.42)
		l.light_energy = 1.4 if shrine else 1.0
		l.omni_range = 4.5 if shrine else 6.0
		l.shadow_enabled = false
		m.add_child(l)
		if shrine:
			_flames.append(l)
		else:
			_lamps.append(l)
	for m in marks:
		if not String(m.name).begins_with("Smoke"):
			continue
		var puffs := ChimneySmoke.make_puffs(7.5, 4.0, 0.7, 2.2 if m.get_parent().get_parent() == $Vista else (1.3 if village.is_ancestor_of(m) else 1.0))
		m.add_child(puffs)


func _process(_dt: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	_refresh_probe()
	for l in _flames:
		l.light_energy = 1.3 + 0.15 * sin(t * 7.3) + 0.1 * sin(t * 13.1)
	var dark := NightSky.lamp_dark()
	for l in _lamps:
		l.light_energy = dark
		l.visible = dark > 0.01
	_hop_hare()


## The lake's reflection follows the sky: once the hour has moved a quarter on (dusk, the moon rising, the windows lighting), the
## probe renders again, then holds.
func _refresh_probe() -> void:
	if _probe == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(_probe.global_position) > 600.0:   # nobody sees the lake from town
		return
	var h := NightClock.sky_hour()
	if absf(h - _probe_hour) > 0.25:
		_probe_hour = h
		_probe.update_mode = ReflectionProbe.UPDATE_ONCE   # set again it renders again, a side a frame: all six at once, the valley six times over, was a stutter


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
	for m in _asked:   # the car's place is asked for by half a dozen scripts a frame, 40 us each
		if Vector2(p.x - m.x, p.z - m.y).length_squared() < 0.01:
			return m.z
	var best := INF
	var bi := 0
	for i in path.size():
		var d := Vector2(p.x - path[i].x, p.z - path[i].z).length_squared()
		if d < best:
			best = d
			bi = i
	_asked[_ask_at] = Vector3(p.x, p.z, path_s[bi] / path_s[-1])
	_ask_at = (_ask_at + 1) % _asked.size()
	return path_s[bi] / path_s[-1]


var _asked: Array[Vector3] = [Vector3.INF, Vector3.INF, Vector3.INF, Vector3.INF]   ## progress()'s last answers: x, z, how far
var _ask_at := 0


## The seeded scenery (road_scatter.gd): trees by rules (pines through Pines.plant, with a trunk collider near the road), birches,
## roadside clutter and drifts. Runs on the worker thread, after the props are read.
func _scatter_scenery() -> void:
	var sc := RoadScatter.new(self)
	scatter = sc
	ski = SkiHill.new()   # the old ski hill west of Pine Hollow (ski_hill.gd); before the trees, which keep off it
	ski.build(sc, models, ROADSIDE)
	add_child(ski)
	var maples := sc.maples()   # first: the avenue into town takes its spots before the pines
	var spots := sc.trees()
	for kind in spots:   # the sled trails and the kennel's yard stay clear
		spots[kind] = spots[kind].filter(func(xf): return not SledTrails.near(xf.origin))
	var birches: Array = spots["birch"]
	spots.erase("birch")
	# trunks the car can reach (each body costs the main thread when the zone goes in); the valley's clusters stay detailed
	# from the whole lookout (75-115 m off): at TREE_LOD they sat in the crossfade and shimmered as the head moved
	Pines.plant($Trees, spots, func(xf): return _dist_to_path(xf.origin) < 16.0, TREE_LOD,
		func(c: Vector3): return VALLEY_LOD if Vector2(c.x - VALLEY.x, c.z - VALLEY.z).length() < 90.0 else TREE_LOD)
	var props := PROPS_ROAD.instantiate()
	var look := Node3D.new()
	look.name = "Clutter"
	add_child(look)
	var bk := [[], []]
	for i in birches.size():
		bk[i % 2].append(birches[i])
	var birch_src := Pines.TREES.instantiate()   # the snowy birches (build_trees.py), not build_road_props.py's thin ones
	for k in 2:
		_multi(look, birch_src, "Tree_snowbirch%d" % (k + 1), bk[k], true)
	birch_src.free()
	var maple_src := MAPLES.instantiate()   # build_maples.py: the avenue into Maplewood Falls, a trunk each for the car to hit
	Pines.maple_leaves(maple_src)
	for kind in maples:
		_multi(look, maple_src, kind, maples[kind], true)
		for xf: Transform3D in maples[kind]:
			var body := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.35
			cyl.height = 3.0
			shape.shape = cyl
			body.add_child(shape)
			body.position = xf.origin + Vector3.UP * 1.5
			look.add_child(body)
	var leaves := sc.litter(maples)
	for kind in leaves:
		_multi(look, maple_src, kind, leaves[kind], false)
	maple_src.free()
	var clutter := sc.clutter()
	for kind in clutter:
		if kind == "Prop_mailbox":   # the inn's own clay one, no letter in it
			for xf in clutter[kind]:
				var box := Hands.clone_item(kind)
				box.transform = xf
				(box.find_child("Envelope", true, false) as Node3D).hide()
				look.add_child(box)
			continue
		_multi(look, props, kind, clutter[kind], false)
	props.free()
	wildlife = RoadWildlife.new()
	wildlife.name = "Wildlife"
	add_child(wildlife)
	wildlife.setup(self)
	traffic = RoadTraffic.new()
	traffic.name = "Traffic"
	add_child(traffic)
	traffic.setup(self)
	RoadPeople.add_to(self)   # skiers, dog walkers, the kids' sledding hill (road_people.gd)
	RoadLife.add_to(self)   # the fire ring, the bait shop's keeper, the woodcutter, the mail, cocoa, birds, the stranded wagon (road_life.gd)
	var d := sc.drifts()
	print_verbose("road scenery: day %d, %d trees, %d birches, clutter %s" % [DriveSeed.day(), spots[1].size() + spots[2].size() + spots[3].size() + spots[4].size() + spots["Tree_young"].size(), birches.size(), clutter.keys().map(func(k): return "%s %d" % [k, clutter[k].size()])])
	if d:
		var mi := MeshInstance3D.new()
		mi.name = "Drifts"
		mi.mesh = d
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		look.add_child(mi)


## A road_props.glb prop (its mesh node's own offset applied) at each transform: a MultiMesh for every Pines.CELL metres of the world. One for the
## whole road was drawn or not as a whole, by how far its middle was: every birch along the road came up at once.
func _multi(parent: Node3D, props: Node, kind: String, xfs: Array, shadows: bool) -> void:
	if xfs.is_empty():
		return
	var mi: MeshInstance3D = props.find_child(kind + "Mesh", true, false)
	var mesh := Pines.dress(mi.mesh) if kind.begins_with("Tree_") else mi.mesh   # birches sway with the pines
	if kind.begins_with("Tree_") or kind.begins_with("Maple_"):
		Pines.tell(parent, xfs, mesh, Pines.Mini.MAPLE if kind.begins_with("Maple_") else Pines.Mini.BIRCH if kind.contains("birch") else Pines.Mini.PINE)
	var cells := {}
	for xf: Transform3D in xfs:
		cells.get_or_add(Vector2i(floori(xf.origin.x / Pines.CELL), floori(xf.origin.z / Pines.CELL)), []).append(xf * mi.transform)
	for c: Vector2i in cells:
		var inst := Pines._mmi(mesh, cells[c])
		inst.name = "%s_%d_%d" % [kind, c.x, c.y]
		if not shadows:
			inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:   # birches and maples: fade out, not pop
			inst.visibility_range_end = 320.0
			inst.visibility_range_end_margin = 80.0
			inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			inst.add_to_group("fades")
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
	var cabin: Transform3D = props_at["twfarm"][0]
	var hare: Transform3D = props_at["hare"][0]
	var lamp: Transform3D = props_at["lamp"][0]
	var rock: Transform3D = props_at["outcropA"][0]
	for xf in props_at["outcropA"] + props_at["outcropB"]:   # the one nearest the road
		if _dist_to_path(xf.origin) < _dist_to_path(rock.origin):
			rock = xf
	var village := self.village.harbour.origin
	if "--village-only" in OS.get_cmdline_user_args():
		return _village_shots()
	var br := path[130]   # the bridge, 260 m along (build_road.py BRIDGE_S)
	var bt := tangent(260.0)
	var ridge := path[200]
	if "--seq" in OS.get_cmdline_user_args():   # pop-in proof: chase frames through a dense wood and while the town streams in
		var seq := []
		for i in 10:
			seq.append(["seq_wood_%02d.png" % i, null, null, 8.0 + i * 0.5])
		for i in 16:   # the town streams in at about 38-41 s
			seq.append(["seq_town_%02d.png" % i, null, null, 36.0 + i * 0.4])
		return seq
	if "--falls" in OS.get_cmdline_user_args():   # the fishing village, its cliffs, second falls, river and ice, and the great falls (check_falls.gd)
		var q := func(deg: float, r: float, y: float) -> Vector3: return VALLEY + Vector3(sin(deg_to_rad(deg)) * r, y, cos(deg_to_rad(deg)) * r)
		return [
			["f_lookout.png", bench.origin + up * 1.6 - bench.basis.z * 1.2, q.call(105.0, 45.0, 6.0), 1.5],
			["f_lake.png", q.call(290.0, 16.0, 6.0), q.call(108.0, 60.0, 9.0), 1.7],
			["f_river.png", q.call(107.0, 30.0, 3.0), q.call(112.0, 62.0, 6.0), 1.9],
			["f_bridge.png", q.call(105.0, 55.0, 4.6), q.call(113.0, 64.0, 5.0), 2.1],
			["f_behind.png", q.call(119.5, 63.6, 6.2), q.call(108.0, 61.0, 5.5), 2.3],
			["f_lane.png", q.call(97.0, 38.5, 1.9), q.call(122.0, 42.0, 2.0), 2.5],
			["f_lane2.png", q.call(84.0, 37.5, 1.9), q.call(58.0, 42.0, 1.5), 2.7],
			["f_lane3.png", q.call(125.0, 39.0, 1.9), q.call(155.0, 34.0, 1.0), 2.9],
			["f_shore.png", q.call(92.0, 25.5, 2.0), q.call(70.0, 36.0, 1.5), 3.1],
			["f_dock.png", q.call(76.0, 14.0, 2.4), q.call(90.0, 32.0, 1.0), 3.3],
			["f_ice.png", q.call(10.0, 21.0, 2.6), q.call(300.0, 8.0, 0.0), 3.5],
			["f_cliff_n.png", q.call(97.0, 52.0, 3.4), q.call(84.0, 70.0, 9.0), 3.7],
			["f_cliff_s.png", q.call(290.0, 4.0, 3.0), q.call(250.0, 60.0, 12.0), 3.9],   # the bowl across the lake
			["f_top.png", q.call(128.0, 84.0, 38.0), q.call(112.0, 72.0, 31.0), 4.1],
			["f_air.png", q.call(290.0, 30.0, 46.0), q.call(112.0, 52.0, 4.0), 4.3],
			["f_great.png", Vector3(300, 34, 640), Vector3(440, 96, 643), 4.5],
			["f_pool.png", Vector3(338, 38, 650), Vector3(385, 60, 643), 4.7],
			["f_wild.png", Vector3(258, 46, 395), Vector3(310, 24, 520), 4.9],
			["f_wild_near.png", Vector3(236, 33, 296), Vector3(258, 27, 352), 5.1],
			["f_spring.png", Vector3(205, 24, 600), Vector3(188, 15, 616), 5.3],
			["f_mount_side.png", Vector3(330, 110, 470), Vector3(450, 90, 640), 5.5],
		]
	if "--surface" in OS.get_cmdline_user_args():   # the roads themselves: eye level, the driver's seat, the climb, a side road's mouth, then the town's streets
		var eye := func(k: int, h: float, lat: float) -> Vector3: return path[k] + up * h + path_r(k) * lat
		var P := pass_path
		var w: World = get_tree().root.find_children("*", "World", true, false)[0]
		w.keep_town = true   # shown from the start, not from halfway along the drive
		w._stream(World.TOWN)
		return [
			["r_join.png", eye.call(1, 1.7, 0.0), eye.call(8, 0.0, 0.0), 1.5],
			["r_seat.png", eye.call(60, 1.5, 1.4), eye.call(75, 0.6, 0.8), 2.0],
			["r_down.png", eye.call(60, 1.6, 0.6), eye.call(62, 0.0, 0.2), 2.5],
			["r_edge.png", eye.call(110, 1.4, 1.0), eye.call(113, 0.0, 2.9), 3.0],
			["r_climb.png", eye.call(190, 1.7, 1.4), eye.call(205, 0.8, 0.8), 3.5],
			["r_side.png", eye.call(130, 2.2, 0.0), P[8] + up * 0.3, 4.0],
			["r_pass.png", P[30] + up * 1.7, P[38] + up * 0.6, 4.5],
			["r_air.png", eye.call(150, 14.0, 6.0), eye.call(165, 0.0, 0.0), 5.0],
			["s_street.png", town_at * Vector3(-14.0, 1.7, 1.4), town_at * Vector3(6.0, 0.2, 0.6), 6.6],
			["s_down.png", town_at * Vector3(-3.0, 1.6, 0.8), town_at * Vector3(1.0, 0.0, 0.2), 7.2],
			["s_kerb.png", town_at * Vector3(24.0, 1.2, 0.0), town_at * Vector3(29.0, 0.0, 3.0), 7.8],
			["s_main.png", town_at * Vector3(28.0, 1.7, 1.0), town_at * Vector3(44.0, 0.4, -2.4), 8.4],
			["s_cross.png", town_at * Vector3(130.0, 5.0, -4.0), town_at * Vector3(140.0, 0.0, -11.0), 9.0],
			["s_cedar.png", town_at * Vector3(140.5, 1.7, 14.0), town_at * Vector3(138.5, 0.2, 38.0), 9.6],
			["s_air.png", town_at * Vector3(20.0, 16.0, 12.0), town_at * Vector3(32.0, 0.0, -2.0), 10.2],
			["s_in.png", eye.call(path.size() - 12, 1.7, 1.4), town_at * Vector3(-14.0, 0.3, 0.0), 10.8],
		]
	if "--lane" in OS.get_cmdline_user_args():   # the lane down to the far village: from the lookout, the fork, both hairpins, the bottom
		var L := lane_path
		var n := L.size()
		var h1 := L[n * 37 / 100]
		var h2 := L[n * 66 / 100]
		return [
			["l_lookout.png", bench.origin + up * 1.6 - bench.basis.z * 1.2, h1 - up * 4.0, 1.5],
			["l_fork.png", L[0] + (L[0] - L[5]) * 1.2 + up * 2.0, L[7] + up * 0.5, 2.0],
			["l_fork_top.png", L[4] + up * 26.0 + Vector3(0, 0, -6), L[4], 2.2],
			["l_rim.png", L[n / 6] + up * 1.7, L[n / 6 + 6] + up * 0.3, 2.5],
			["l_hairpin1.png", h1 + (h1 - VALLEY) * Vector3(1, 0, 1).normalized() * 16.0 + up * 14.0, h1, 3.0],
			["l_hairpin2.png", h2 + (h2 - VALLEY) * Vector3(1, 0, 1).normalized() * 16.0 + up * 14.0, h2, 3.5],
			["l_bank.png", L[n / 2] + up * 1.2 + (L[n / 2 + 1] - L[n / 2 - 1]).cross(up).normalized() * 1.5, L[n / 2 + 4] - (L[n / 2 + 5] - L[n / 2 + 3]).cross(up).normalized() * 3.0, 4.0],
			["l_down.png", L[n * 3 / 4] + up * 1.8, L[n - 1] + up * 0.5, 4.5],
			["l_end.png", L[n - 1] + up * 2.0 + (L[n - 1] - L[n - 6]).normalized() * 6.0, L[n - 8] + up * 0.5, 5.0],
			["l_end_in.png", L[n - 9] + up * 1.7, L[n - 1] + (L[n - 1] - L[n - 3]).normalized() * 6.0, 5.2],   # where the lane meets the village's snow
			["l_join.png", L[0] + (L[0] - L[3]).normalized() * 9.0 + up * 5.0 + (L[3] - L[0]).cross(up).normalized() * 6.0, L[2], 5.4],   # the lookout fence runs on into the lane's
			# with --village the autopilot has driven down by now: the tyre tracks close up (SnowTrails.press_tyre)
			["l_tracks.png", L[n / 5] + up * 1.1 + (L[n / 5 + 1] - L[n / 5 - 1]).cross(up).normalized() * 1.6, L[n / 5 + 3] + up * 0.0, 80.0],
			["l_tracks_low.png", L[n / 2] + up * 0.45 - (L[n / 2 + 1] - L[n / 2]).normalized() * 1.5, L[n / 2 + 3], 81.0],
			["l_tracks_down.png", L[n * 3 / 4] + up * 3.0, L[n * 3 / 4 + 5], 82.0],
		]
	if "--pass" in OS.get_cmdline_user_args() and not pass_path.is_empty():   # the high pass: the fork, the switchbacks, the gallery, the pull-outs, the saddle
		var P := pass_path
		var n := P.size()
		var at := func(s: float) -> Vector3: return P[clampi(int(s / 2.0), 0, n - 1)]
		var side := func(s: float) -> Vector3: return (at.call(s + 2.0) - at.call(s - 2.0)).cross(up).normalized()   # the road's right there
		var top: Vector3 = P[n - 1]
		var hut := top
		var cross := top
		for k in props_at:
			if k == "passhut":
				hut = props_at[k][0].origin
			elif k == "summitcross":
				cross = props_at[k][0].origin
		var view := func(i: int, back: float) -> Array:   # from a pull-out's bench (or the saddle), out toward its view
			var xf: Transform3D = pass_views[i]
			var d := xf.basis.z.normalized() * back
			return [xf.origin + up * 1.6 - d * 3.0, xf.origin + d * 40.0 - up * (6.0 if i < 2 else 14.0)]
		var shots := [
			["p_fork.png", path[134] + up * 2.2, at.call(14.0) + up * 1.0, 1.5],
			["p_leg1.png", at.call(50.0) + up * 1.7, at.call(70.0) + up * 1.2, 1.8],
			["p_hairpin1.png", at.call(130.0) - side.call(130.0) * 22.0 + up * 18.0, at.call(130.0), 2.1],
			["p_switchbacks.png", (at.call(120.0) + at.call(250.0)) * 0.5 + Vector3(60, 70, 10), (at.call(120.0) + at.call(250.0)) * 0.5, 2.4],
			["p_gallery_in.png", at.call(283.0) + up * 1.6, at.call(300.0) + up * 1.4, 2.7],
			["p_gallery_inside.png", at.call(302.0) + up * 1.5 - side.call(302.0) * 1.0, at.call(316.0) + up * 1.2, 3.0],
			["p_gallery_side.png", at.call(304.0) - side.call(304.0) * 14.0 + up * 3.0, at.call(304.0) + up * 2.5, 3.3],
			["p_gallery_portal.png", at.call(276.0) + up * 2.0 + side.call(276.0) * 1.2, at.call(292.0) + up * 3.0, 3.35],
			["p_gallery_above.png", at.call(304.0) + side.call(304.0) * 18.0 + up * 16.0, at.call(304.0) + up * 3.0, 3.4],
			["p_treeline.png", at.call(250.0) + up * 1.7, at.call(330.0) + up * 6.0, 3.6],   # up the last legs past the krummholz
			["p_summit_in.png", at.call(330.0) + up * 1.7, top + up * 1.5, 3.9],
			["p_hut.png", hut + Vector3(-5.5, 2.2, -6.5), hut + up * 1.6, 4.2],
			["p_hut_door.png", hut + (top - hut).normalized() * 4.0 + up * 1.4, hut + up * 1.3, 4.5],
			["p_cross.png", cross + (top - cross).normalized() * 4.0 + up * 1.8, cross + up * 1.6, 4.8],
			["p_peaks.png", top + up * 1.7, top + Vector3(-100.0, 30.0, 0.0), 4.9],   # the peaks round the saddle (Vista_peakQ_*)
		]
		for i in pass_views.size():
			var v: Array = view.call(i, -1.0 if i == pass_views.size() - 1 else 1.0)   # the saddle's empty faces on along the road: its view is back down
			shots.append(["p_view%d.png" % i, v[0], v[1], 5.1 + i * 0.3])
		shots.append(["p_from_road.png", path[160] + up * 1.8, top + up * 10.0, 6.2])   # the mountain from the main road
		return shots
	if "--cuts" in OS.get_cmdline_user_args():   # the rock cuts beside the road (build_rock_cuts.py), from the driver's seat and close up
		var cuts := []
		for s_: int in [72, 179, 328, 470]:   # metres along the road, build_road.py CUTS
			var k := s_ / 2   # the path has a point every 2 m
			cuts.append(["c_%d.png" % s_, path[k - 5] + up * 1.6 - path_r(k - 5) * 1.5, path[k] + path_r(k) * 6.0 + up * 1.7, 1.5 + cuts.size() * 0.2])
			if "--beams" in OS.get_cmdline_user_args():   # as a car's headlights light it
				var beam := SpotLight3D.new()
				beam.light_color = Color(1.0, 0.86, 0.66)
				beam.light_energy = 6.0
				beam.spot_range = 40.0
				beam.spot_angle = 38.0
				add_child(beam)
				beam.look_at_from_position(path[k - 7] + up * 0.8, path[k + 4] + path_r(k + 4) * 3.0 + up * 0.8)
			cuts.append(["c_%d_near.png" % s_, path[k] + up * 1.7 + path_r(k) * 2.2, path[k + 2] + path_r(k + 2) * 6.5 + up * 1.5, 1.5 + cuts.size() * 0.2])
		return cuts
	if "--ranges" in OS.get_cmdline_user_args():   # the mountains (build_ranges.py): over the lake, along the drive, all the way round from the inn and the road, and up close
		var out := []
		var add := func(n: String, from: Vector3, to: Vector3) -> void: out.append(["g_%s.png" % n, from, to, 1.5 + out.size() * 0.2])
		add.call("lake", bench.origin + up * 1.7, bench.origin + Vector3(100.0, 16.0, -4.0))
		add.call("falls", path[128] + up * 1.8, Vector3(500, 130, 660))
		add.call("falls2", path[170] + up * 1.8, Vector3(520, 130, 640))
		for i in 4:
			var d := Vector3(sin(i * PI / 2.0), 0.12, cos(i * PI / 2.0))
			add.call("inn%d" % i, Vector3(0, 9, 14), Vector3(0, 9, 14) + d * 100.0)
			add.call("mid%d" % i, path[150] + up * 9.0, path[150] + up * 9.0 + d * 100.0)
		add.call("town", town_at * Vector3(-20, 3, 0), town_at * Vector3(60, 14, 0))
		add.call("town_back", town_at * Vector3(20, 3, 0), town_at * Vector3(-60, 14, 0))
		if not pass_path.is_empty():
			var t: Vector3 = pass_path[pass_path.size() - 1]
			add.call("pass_w", t + up * 1.7, t + Vector3(-100, 30, 0))
			add.call("pass_n", t + up * 1.7, t + Vector3(-60, 26, -80))
			add.call("pass_s", t + up * 1.7, t + Vector3(-50, 26, 90))
			add.call("pass_e", t + up * 1.7, t + Vector3(100, 8, 0))
			add.call("pass_far", path[160] + up * 1.8, t + up * 25.0)
		var pines: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/peaks/pines.json"))
		for i in 2:   # the hills' pines, from 40 and 150 m
			var s: Array = pines[[0, 700][i]]
			var q := Vector3(s[0], s[1], s[2])
			var off: Vector3 = (Vector3(50, 0, 330) - q).slide(up).normalized() * [40.0, 150.0][i]
			add.call("hill%d" % i, q + off + up * [30.0, 60.0][i], q + up * 5.0)
		for i in 3:   # the snow underfoot, at eye level
			var s: Vector3 = path[[70, 95, 150][i]] + tangent([140.0, 190.0, 300.0][i]).cross(up) * [9.0, -9.0, 9.0][i]
			add.call("snow%d" % i, s + up * 1.7, s + Vector3([1, -1, 0][i], 0, [1, 1, 1][i]) * 14.0)
		add.call("mine", Vector3(-185, 34, 480), Vector3(-300, 60, 540))
		add.call("great", Vector3(330, 45, 610), Vector3(470, 105, 643))   # the falls' mountain, from the upland and from its pool
		add.call("pool", Vector3(372, 40, 655), Vector3(470, 90, 643))
		add.call("high", Vector3(60, 180, 250), Vector3(500, 120, 560))
		var only := OS.get_environment("RANGES")   # `RANGES=falls,great`: only those
		if only != "":
			out = out.filter(func(o): return Array(only.split(",")).any(func(k): return String(o[0]).begins_with("g_" + k)))
		return out
	if "--mtn" in OS.get_cmdline_user_args():   # the far ranges only: the lookout, the postcard ridge, and chase views on the drive
		var pl := get_node_or_null("PeakLife") as PeakLife
		var peaks := []
		if pl and pl.summits.size() > 1:   # the peaks' weather and lights (peak_life.gd), from the road
			var near := func(p: Vector3) -> Vector3:   # the road point with the clearest view: nearest the target
				var b := path[0]
				for q in path:
					if Vector2(q.x - p.x, q.z - p.z).length() < Vector2(b.x - p.x, b.z - p.z).length():
						b = q
				return b + up * 4.0
			peaks = [["m_peak0.png", near.call(pl.summits[0]), pl.summits[0] + up * 20.0, 2.6],
					["m_peak1.png", near.call(pl.summits[1]), pl.summits[1] + up * 20.0, 2.7]]
			# the switchback climbs the face below the second summit, toward the road (built a frame or two after this list)
			peaks.append(["m_switchback.png", near.call(pl.summits[1]), pl.summits[1] - up * 70.0, 2.8])
			peaks.append(["m_lights.png", path[200] + up * 4.0, pl.summits[2] - up * 60.0, 3.0])
			if "--avalanche" in OS.get_cmdline_user_args():
				var s0: Vector3 = pl.summits[1]
				peaks.append(["m_avalanche.png", near.call(s0), s0 - up * 40.0, 9.0])
		return peaks + [
			["m_lookout.png", bench.origin + up * 1.6 - bench.basis.z * 1.2, VALLEY + up * 6.0, 1.5],
			["m_bench.png", bench.origin + up * 1.3, bench.origin + (VALLEY - bench.origin) * Vector3(1, 0, 1) * 8.0 + up * 70.0, 1.55],   # the bench's view over the lake
			["m_inn.png", path[12] + up * 2.0, path[12] + (Vector3.ZERO - path[12]) * Vector3(1, 0, 1) * 4.0 + up * 60.0, 1.6],   # from the road's start back over the inn
			["m_close.png", Vector3(90, 40, 400) + Vector3(sin(deg_to_rad(80.0)), 0, cos(deg_to_rad(80.0))) * 290.0, Vector3(90, 55, 400) + Vector3(sin(deg_to_rad(80.0)), 0, cos(deg_to_rad(80.0))) * 440.0, 2.0],
			["m_ridge.png", ridge + up * 3.0, ridge + tangent(400.0) * 100.0 + up * 14.0, 2.5],
			["m_junction.png", path[5] + up * 2.2 + r * 1.5, path[0] - a * 12.0 + up * 1.0, 3.0],
			["m_chase_lookout.png", null, null, 17.0],
			["m_chase_ridge.png", null, null, 40.0],
		]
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
		["b5_lamp.png", lamp.origin - lamp.basis.z * 7.0 + lamp.basis.x * 7.0 + up * 2.0, lamp.origin - lamp.basis.z * 1.5 + up * 4.2, 4.9],   # the whole streetlight from across the road
		["mtn_close.png", Vector3(90, 40, 400) + Vector3(sin(deg_to_rad(80.0)), 0, cos(deg_to_rad(80.0))) * 290.0, Vector3(90, 55, 400) + Vector3(sin(deg_to_rad(80.0)), 0, cos(deg_to_rad(80.0))) * 440.0, 4.95],
		["b4_ridge.png", ridge + up * 3.0, ridge + tangent(400.0) * 100.0 + up * 14.0, 5.0],
		["b5_cabins.png", path[243] + up * 2.2, path[272] + up * 1.5, 5.5],
		["b5_cabin.png", cabin.origin + cabin.basis.z * 8.0 + cabin.basis.x * 3.0 + up * 2.2, cabin.origin + up * 1.6, 6.0],
		["t_outcrop.png", rock.origin + rock.basis.z * 7.0 + up * 1.8, rock.origin + up * 1.0, 6.2],
		["t_shore.png", VALLEY + Vector3(-27, 2.5, -6), VALLEY + Vector3(0, -1, 0), 6.4],
		] + _village_shots() + [
		["t_junction.png", path[5] + up * 2.2 + r * 1.5, path[0] - a * 12.0 + up * 1.0, 6.6],   # back up the road to the inn's driveway
		["p_cut.png", path[33] + up * 1.6 - path_r(33) * 1.0, path[40] + path_r(40) * 4.5 + up * 1.5, 6.7],
		["p_rail.png", path[190] + up * 1.4 + path_r(190) * 0.5, path[197] - path_r(197) * 3.5 + up * 0.6, 6.8],
		["p_poles.png", path[48] + up * 1.8 - path_r(48) * 2.0, path[62] + path_r(62) * 8.0 + up * 4.0, 6.9],
		["p_bank.png", path[110] + up * 1.2 + path_r(110) * 1.2, path[114] - path_r(114) * 3.2 + up * 0.4, 7.0],
		] + _wildlife_shots() + _traffic_shots() + _clutter_shots() + $People.shots() + [
		["chase_woods.png", null, null, 10.0],
		["chase_lookout.png", null, null, 17.0],
		["chase_hare.png", null, null, 21.8],
		["chase_bridge.png", null, null, 28.0],
		["chase_ridge.png", null, null, 40.0],
		["chase_cabins.png", null, null, 50.0],
		["town_from_road.png", path[-8] + up * 6.0 - tangent(path_s[-1]) * 6.0, town_at.origin + up, 60.0],
		["t_edge.png", path[-14] + up * 3.0 - tangent(path_s[-1]).cross(up) * 12.0, town_at.origin + up * 1.0, 61.0],
		["s_kerb.png", town_at * Vector3(-4.0, 0.35, -2.5), town_at * Vector3(4.0, 0.05, -3.15), 62.0],
		["s_street.png", town_at * Vector3(-14.0, 2.2, 0.0), town_at * Vector3(2.0, 0.4, 0.0), 63.0],
		["s_manhole.png", town_at * Vector3(-7.3, 1.0, -1.0), town_at * Vector3(-6.0, 0.0, -1.6), 64.0],
		["s_drain.png", town_at * Vector3(3.0, 0.8, 2.3), town_at * Vector3(4.0, 0.0, 3.07), 65.0],
	]


## The fishing village up close: the harbour from the water, every building, the boat out on the lake (floating or sunken things show here).
func _village_shots() -> Array:
	var up := Vector3.UP
	var h := func(x: float, y: float, z: float) -> Vector3: return village.harbour * Vector3(x, z, -y)   # build_village.py's axes
	var hatch: Vector3 = village.hatch.origin
	var hf: Vector3 = village.hatch.basis.z.normalized()
	$Life.pin = hatch   # the shopkeeper and the two at the fire are there
	var out: Array = [
		["v_village.png", h.call(3.0, -36.0, 4.5), h.call(2.0, 4.0, 2.0)],
		["v_above.png", h.call(-26.0, -34.0, 24.0), h.call(4.0, 6.0, 0.0)],
		["v_quay.png", h.call(-3.0, 9.0, 2.4), h.call(1.5, -8.0, 1.0)],
		["v_bait.png", h.call(1.2, -6.5, 2.5), h.call(6.0, -3.0, 1.9)],
		["v_hatch.png", hatch + up * 1.55, hatch - hf * 2.0 + up * 1.35],
		["v_boathouse.png", h.call(-1.6, -15.5, 2.2), h.call(-6.4, -8.0, 1.4)],
		["v_slip.png", h.call(-6.4, -1.2, 2.4), h.call(-6.4, -8.0, 0.4)],
		["v_doors.png", h.call(-10.5, 3.6, 2.2), h.call(-6.4, -3.0, 1.3)],
		["v_pier.png", h.call(0.0, -5.5, 2.5), h.call(-1.0, -16.0, 0.6)],
		["v_trawler.png", h.call(6.5, -16.5, 2.2), h.call(2.9, -11.0, 1.0)],
		["v_lake.png", h.call(-1.3, -12.2, 2.45), h.call(-26.0, -60.0, 1.0)],
	]
	for k in [["fvcota", 9.0, 2.0], ["fvcotb", 9.0, 2.0], ["fvcotc", 8.0, 2.0], ["fvcotd", 8.0, 2.0], ["fvnetloft", 9.5, 2.2], ["fvsmoke", 7.0, 2.0],
			["fvsauna", 6.0, 1.9], ["fvfire", 5.0, 1.8], ["fvgwell", 3.6, 1.6], ["fvgrack", 4.0, 1.6], ["fvgsign", 4.0, 1.7], ["fvgdory", 4.0, 1.6]]:
		if props_at.has(k[0]):
			out.append(_close(k[0], k[1], k[2], 0.0))
	var bench: Transform3D = props_at["bench"][0]
	out.append(["v_lookout.png", bench.origin + up * 1.5 + bench.basis.z * 0.6, VALLEY + Vector3(8, 0, 0)])
	out.append(["v_lane.png", lane_path[lane_path.size() * 6 / 10] + up * 2.2, VALLEY + Vector3(6, 0, 0)])
	var mid := VALLEY + Vector3(-1, Lake.Y - VALLEY.y, -24)
	out += [
		["v_boat.png", mid + Vector3(5.5, 1.7, 3.5), mid + up * 0.3, 0.0, func(): _stage_boat(mid, 2.6, true)],
		["v_wake.png", mid + Vector3(9.0, 7.0, 10.0), mid + Vector3(-1, 0, 2), 0.0, func(): _stage_boat(mid, 2.6, true)],
		["v_helm.png", mid + up * (LakeBoat.EYE + 0.14) + Vector3(sin(2.6), 0, cos(2.6)) * -1.42, mid + up * 0.7 + Vector3(sin(2.6), 0, cos(2.6)) * 4.0, 0.0, func(): _stage_boat(mid, 2.6, false)],
		["v_home.png", mid + Vector3(0, 1.5, 0), village.harbour.origin + up * 2.0, 0.0, func():
			village.boat._sitter.visible = false
			village.boat.go_home()],
	]
	for i in out.size():
		if out[i].size() < 4:
			out[i].append(0.0)
		out[i][3] = 45.0 + i * 0.01   # the people are in by then (Guest.warmed)
	return out


## The launch out on the lake with somebody at the tiller (her wake: tools/village_play.gd).
func _stage_boat(at: Vector3, yaw: float, body: bool) -> void:
	var b := village.boat
	b.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	b.speed = 0.0
	b.reset_physics_interpolation()
	if b._sitter == null:
		b.seat_body(get_tree().get_first_node_in_group("player"))
	b._sitter.visible = body


## A shot of the first `kind` from `d` metres in front of it (its +Z), a little to the side.
func _close(kind: String, d: float, h: float, t: float) -> Array:
	var xf: Transform3D = props_at[kind][0]
	return ["v_%s.png" % kind.trim_prefix("v"), xf.origin + xf.basis.z.normalized() * d + xf.basis.x.normalized() * d * 0.35 + Vector3.UP * h, xf.origin + Vector3.UP * h * 0.4, t]


## Close-ups of the first animals the day's seed sends across, staged mid-road (a shot's fifth entry runs before it is taken).
func _wildlife_shots() -> Array:
	var out := []
	for i in mini(3, wildlife.events.size()):
		var e: Dictionary = wildlife.events[i]
		var cam: Vector3 = wildlife._at(e.s - 6.0, -e.side * 0.8) + Vector3.UP * 1.1
		var look: Vector3 = wildlife._at(e.s, 1.2 * e.side) + Vector3.UP * (1.2 if e.kind == "moose" else 0.5)
		out.append(["w%d_%s.png" % [i, e.kind], cam, look, 6.7 + i * 0.1, func(): wildlife.stage(i, cam)])
	return out


## An oncoming car staged in its lane on a straight: from the keeper's lane ahead of it, and low beside its wheels (floating or sunk).
func _traffic_shots() -> Array:
	var st := 200.0
	var at := func(ds: float, lat: float, h: float) -> Vector3: return traffic._at(st + ds, lat) + Vector3.UP * h
	return [["t0_oncoming.png", at.call(-16.0, 1.6, 1.3), at.call(0.0, RoadTraffic.LANE, 0.9), 7.05, func(): traffic.stage(st)],
		["t1_wheels.png", at.call(-2.5, 0.6, 0.45), at.call(0.5, RoadTraffic.LANE - 0.6, 0.3), 7.1, func(): traffic.stage(st)]]


## Close-ups of the first of each kind of clutter and a birch, from the road's side (floating or sunken props show here).
func _clutter_shots() -> Array:
	var out := []
	var i := 0
	for n in ["Prop_branch1", "Prop_woodpile", "Prop_mailbox", "Prop_sledhay", "Prop_sledwood", "Prop_fencepost1", "Prop_fencepost2", "Tree_birch1", "Tree_birch2"]:
		var mm := get_node("Clutter").find_child(n + "_*", false, false) as MultiMeshInstance3D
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

