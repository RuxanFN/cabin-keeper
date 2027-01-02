class_name SkiHill
extends Node3D
## The old ski hill west of Pine Hollow (docs/superpowers/specs/2026-12-28-ski-hill-design.md): its lot, its lift (ski_lift.gd), the top with its
## lookout, and mending it. Its motor lacks three parts, each found somewhere the keeper already goes: the belt at the garage (garage.gd), the gear in
## Glimmer Hollow (ski_gear.gd), the key at the bait shop (fishing_village.gd); and one chair has come down. Mended, it runs for good.
## mountain_road.gd calls `build` on its worker thread and `open` once the zone is in the tree. World space, like the zone.
## Models: cabin-keeper/blender/build_skihill.py; the trail map's picture: build_skimap.py, paint_skimap.py.

signal started

const SOLID := preload("res://scripts/static_collision.gd")
const PARTS := ["belt", "gear", "key"]
const FOUND := {
	"belt": "A stiff old ski lift belt.",
	"gear": "A brass ski lift gear, all teeth intact.",
	"key": "A brass key. The tag says SKI LIFT.",
}
const NAMES := {"belt": "the belt", "gear": "the gear", "key": "the key", "chair": "a chair"}
## for the notebook's page: what it is called, how you get it, and the place on the map (drive_map.gd)
const ERRANDS := {
	"belt": ["Belt", "Dell sells one at the gas station garage for 15 coins.", "Gas Station"],
	"gear": ["Gear", "Frozen in the wall down in the Crystal Mine. Borrow a pick there.", "Crystal Mine"],
	"key": ["Key", "Swap any fish for it at the bait shop.", "Fishing Village"],
}
const PLACE := "Ski Hill"
const OPENS := 7.0
const SHUTS := 20.0
const LATE := 24.0                      ## and once the slope lamps are lit
const LAMPS := 80                       ## coins

const HOUSE := Vector3(-127, 137, 1.75)                       ## the lodge: x, z, turn; its porch looks at the way in
const WAY := [Vector2(-72, 128), Vector2(-80, 133.5), Vector2(-91, 140), Vector2(-97, 146)]   ## how the wagon comes in from the turnaround
## what stands about the lot: model, x, z, turn. `h`: x, z are the lodge's own
const LOT := [["Booth", -104.5, 154.5, 2.25], ["SkiRack", -3.4, 5.3, 0.0, "h"], ["Groomer", -97.5, 167.0, 2.6], ["Signpost", -107.5, 148.2, 1.9],
	["Sign", -83.5, 140.5, 2.35], ["table", -110.0, 131.2, 0.5], ["table", -103.6, 136.6, -0.4], ["table", -94.5, 132.5, 0.9], ["sleds", 6.9, 1.4, 0.3, "h"],
	["sleds", -107.0, 158.0, 2.6], ["woodpile", 6.2, -2.2, PI / 2, "h"], ["woodpile", 6.2, -4.4, PI / 2, "h"], ["woodpile", -124.4, 167.6, 0.98],
	["haybale", -92.0, 152.5, 0.5], ["haybale", -91.0, 154.1, 1.6], ["haybale", -99.5, 125.5, 0.3], ["fort", -88.0, 161.0, -2.2], ["birdhouse", -117.6, 128.8, 1.2],
	["birdhouse", -100.8, 181.0, 2.0], ["bench", -114.5, 153.0, 2.4], ["bench", -98.5, 149.5, -2.2], ["driftlog", -124.5, 152.6, 0.4], ["lantern", -90.0, 146.5, 2.2],
	["woodpile", -127.5, 173.5, 0.2], ["birdhouse", -131.0, 160.5, 1.3],
	["barrels", -100.4, 160.6, 0.6], ["barrels", 7.0, 4.0, 0.2, "h"], ["table", 3.4, 8.2, 0.25, "h"], ["bench", 0.2, 9.4, PI, "h"], ["lantern", -102.0, 143.4, 2.2],
	["lantern", -112.4, 153.8, -0.6], ["bench", -103.6, 171.5, -1.4], ["sled", -121.5, 178.0, 0.9], ["sleds", -88.6, 146.2, -1.0], ["haybale", -119.6, 133.0, 0.7]]
const HEAPS := [[-84.6, 130.6, 3.2, 0.9], [-90.6, 134.6, 3.6, 1.0], [-97.0, 139.6, 2.6, 0.7], [-79.0, 138.6, 2.4, 0.9], [-88.2, 143.4, 2.2, 0.7], [-101.6, 151.2, 1.8, 0.5],
	[-106.6, 156.2, 2.0, 0.7], [-94.0, 162.6, 3.0, 0.9], [-124.0, 158.4, 2.2, 0.7], [-114.8, 168.4, 2.4, 0.6], [-122.6, 171.6, 3.4, 0.9], [-131.0, 146.4, 3.0, 1.1],
	[-129.6, 128.2, 3.6, 1.2], [-119.4, 125.6, 3.0, 0.8], [-107.4, 128.2, 2.6, 0.6], [-98.0, 128.6, 2.4, 0.7], [-133.6, 160.0, 3.2, 0.9], [-90.0, 157.6, 2.4, 0.6],
	[-100.8, 176.4, 3.4, 0.9], [-117.4, 153.4, 1.6, 0.4], [-106.8, 143.6, 1.5, 0.4], [-114.6, 135.4, 1.7, 0.4]]   ## ploughed and blown snow: x, z, half its length, height
const FIRE_PIT := Vector3(-111.5, 139.5, 1.2)
const STRINGS := [Vector3(-115.8, 147.0, -0.75), Vector3(-99.8, 142.6, 1.15), Vector3(-110.5, 165.5, 0.45)]
const SNOWMAN := Vector3(-101.4, 157.0, 2.4)
const HATCH := Vector3(0, 1.78, 0.96)                         ## in the booth's own space
const FELL := Transform3D(Basis(Vector3(0.7335, 0.0242, -0.6793), Vector3(-0.6638, 0.2407, -0.7082), Vector3(0.1464, 0.9703, 0.1926)), Vector3(5.1, 0.72, -6.3))   ## where the fallen chair lies on its back, in the lift's frame
const LENGTH := 3.0                                           ## m of one SkiFence

var models: Node
var lift := SkiLift.new()
var run := SkiRun.new()                ## skiing down (ski_run.gd)
var people := SkiPeople.new()         ## who is about (ski_people.gd)
var gate: Transform3D
var deck: Transform3D
var bench: Transform3D
var fits := {}
var lever: Node3D
var _rings := {}
var _snowman: Node3D
var _hatch: Node3D
var _bulbs: Array[ShaderMaterial] = []
var _lights: Array = []                ## [light, full energy]
var _fire: OmniLight3D
var _flames: Node3D
var _smoke: Node3D
var _fences: Array[MultiMeshInstance3D] = []
var slope_lamps: Array[Dictionary] = []   ## node, mat, light, l (m along the run): bought (LAMPS)
var _t := 0.0
const CATCH := 5.0                     ## s: when the motor catches
var _begun := -1.0                     ## s since the lever was thrown for the first time
var _shown := {}                       ## the book() the place looks like
var _fresh := false                    ## just started: it runs whatever the hour until the keeper goes away
var _next := 0                         ## the next chair the first jolt reaches, and the next lamp
var _lamp := 0


# ---------------------------------------------------------------- what the save knows

## `found`: parts carried, `fitted`: parts in the motor, `chair`: the fallen one hangs again, `runs`: it has been started, `read`: the trail map,
## `seen`: you have been here.
## Skiing (ski_run.gd) adds `down`: runs skied, `best` and `splits`: s, `paid`: [the day, stars paid for], `won`: prizes.
## `lamps`: the slope lamps are bought.
static func book() -> Dictionary:
	if not GameState.g.has("ski"):
		GameState.g["ski"] = {"found": [], "fitted": [], "chair": false, "runs": false, "read": false}
	return GameState.g.ski


static func has(part: String) -> bool:
	return part in book().found or part in book().fitted


## Mending it is in the notebook's Quests (nb_page.gd) once you have been here or hold a part.
static func begun() -> bool:
	var b := book()
	return b.get("seen", false) or b.runs or b.get("chair", false) or b.get("read", false) or PARTS.any(has)


static func give(part: String) -> void:
	if has(part):
		return
	book().found.append(part)
	Sfx.play("pickup")
	_note(FOUND[part])
	GameState.save_game()


static func _note(t: String) -> void:
	(Engine.get_main_loop() as SceneTree).call_group("hud", "note", t)


## The sky's hour runs on to 29.
static func open_at(hour: float, event: String) -> bool:
	hour = fmod(hour, 24.0)
	return hour >= OPENS and hour < (LATE if lit() else SHUTS) and event != "blizzard"


## The slope lamps are bought.
static func lit() -> bool:
	return book().get("lamps", false)


## By lamplight, now.
static func after_dark() -> bool:
	return lit() and (NightClock.sky_hour() >= 18.0 or fmod(NightClock.sky_hour(), 24.0) < 6.0)


## Someone has skied it, so others come too.
static func opened() -> bool:
	return book().runs and int(book().get("down", 0)) > 0


## A morning's ticket money, paid; `event` is the night's that ended.
static func tickets(event: String) -> int:
	if not opened() or event == "blizzard":
		return 0
	var c := randi_range(6, 8) if lit() else randi_range(4, 6)
	GameState.g.coins = int(GameState.g.coins) + c
	return c


## False if they are bought already or cost too much.
static func buy_lamps() -> bool:
	if lit() or int(GameState.g.coins) < LAMPS:
		return false
	GameState.g.coins = int(GameState.g.coins) - LAMPS
	book()["lamps"] = true
	return true


## May one of tonight's made-up travelers be a skier? Some evenings have no made-up traveler, so it comes to about one in three.
static func guest_tonight(event: String) -> bool:
	return opened() and event != "blizzard" and randf() < 0.4


## A skier tips more if you skied for three stars that day.
static func tip_share(d: Dictionary) -> float:
	var paid: Array = book().get("paid", [0, 0])
	return 1.2 if d.get("skier", false) and int(paid[0]) == int(GameState.g.night) and int(paid[1]) >= 3 else 1.0


## Metres from the wagon's way in, and from the lot's edge (less than 0 on it).
static func off_way(p: Vector2) -> float:
	return SkiLine._off(p, PackedVector2Array(WAY))


static func off_lot(x: float, z: float) -> float:
	return Vector2(x, z).distance_to(MapSites.at("ski")) - 34.0


# ---------------------------------------------------------------- building it (off the tree)

## `models`: road_models.gd. `roadside`: mountain_road.gd ROADSIDE, for its bench and binoculars.
func build(sc: RoadScatter, the_models: Node, roadside: PackedScene) -> void:
	models = the_models
	name = "SkiHill"
	var high := func(x: float, z: float) -> float: return sc.probe.height(x, z)
	var lib: Node = models.SKI.lift.instantiate()
	var halls: Node = models.SKI.lodge.instantiate()
	var yard: Node = models.SKI.yard.instantiate()
	var side := roadside.instantiate()
	var f := SkiLine.FOOT
	var t := SkiLine.TOP
	var line := SkiLine.new(Vector3(f.x, high.call(f.x, f.y), f.y), Vector3(t.x, high.call(t.x, t.y), t.y), high)
	lift.build(lib, line)
	add_child(lift)
	_station(lib, halls, line)
	_lot(lib, halls, yard, side, high, sc)
	_top(lib, halls, side, line, high)
	add_child(run)
	var slope: Node = models.SKI.slope.instantiate()
	run.build(slope, yard, sc, self)
	_slope_lamps(slope, high, sc)
	slope.free()
	_trees(high, sc)
	for n in [lib, halls, yard, side]:
		n.free()


func _put(src: Node3D, xf: Transform3D, solid := true) -> Node3D:
	var n := src.duplicate() as Node3D
	n.transform = xf
	add_child(n)
	if solid:
		SOLID.build(n)
		if n is MeshInstance3D:   # build looks under its root only
			SOLID._body(n, SOLID._shape(n.mesh, "tri"))
	return n


func _boxed(src: Node3D, xf: Transform3D) -> Node3D:
	var n := _put(src, xf, false)
	for mi in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		SOLID._box(mi)
	return n


func _light(at: Vector3, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = Color(1.0, 0.74, 0.44)
	l.light_energy = 0.0
	l.omni_range = reach
	l.distance_fade_enabled = true
	l.distance_fade_begin = PerfTune.FAR
	l.distance_fade_length = PerfTune.FAR
	add_child(l)
	_lights.append([l, energy])
	return l


## The motor's shed at the foot of the line, with the motor under its great wheel, the lever by the way on, and the chair that came down.
func _station(lib: Node, halls: Node, line: SkiLine) -> void:
	var at := Transform3D(line.frame, line.foot)
	_put(halls.get_node("Station"), at)
	var motor := at * Transform3D(Basis(), Vector3(0, 0.07, 0))
	_boxed(lib.get_node("Motor"), motor)
	for p in PARTS:
		fits[p] = _put(lib.get_node("Fit_" + p), motor, false)
	var box := at * Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(3.35, 0.12, 2.3))
	_put(lib.get_node("LeverBox"), box, false)
	lever = _put(lib.get_node("Lever"), box * Transform3D(Basis(Vector3.RIGHT, -0.45), Vector3(0, 0.22, 0)), false)
	_light(at * Vector3(0, 3.9, 1.6), 1.6, 9.0)


func _lot(lib: Node, halls: Node, yard: Node, side: Node, high: Callable, sc: RoadScatter) -> void:
	var y: float = high.call(HOUSE.x, HOUSE.y)
	var house := Transform3D(Basis(Vector3.UP, HOUSE.z), Vector3(HOUSE.x, y, HOUSE.y))
	_put(halls.get_node("Lodge"), house)
	_put(halls.get_node("LodgeBoards"), house, false)
	var map := house * Transform3D(Basis(), Vector3(-2.9, 1.32, 0.34))   # over the boarded window by the porch bench
	_put(lib.get_node("TrailMap"), map, false)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.84, 1.14)
	var paper := StandardMaterial3D.new()
	paper.albedo_texture = models.SKI.map
	paper.roughness = 0.95
	paper.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	quad.material = paper
	var sheet := MeshInstance3D.new()
	sheet.name = "MapSheet"
	sheet.mesh = quad
	sheet.transform = map * Transform3D(Basis(), Vector3(0, 0.57, 0.052))
	add_child(sheet)
	for p in PARTS:
		_rings[p] = _put(lib.get_node("Mark_" + p), map * Transform3D(Basis(), Vector3(0, 0, 0.012)), false)
	var ways: Node = (models.WAY_YARD as PackedScene).instantiate()
	var gear: Node = (models.GEAR as PackedScene).instantiate()
	for q in LOT:
		var src: Node3D
		for from in [[yard, ""], [halls, ""], [ways, "NoColYard_"], [gear, "NoColGear_"], [side, "Road_"]]:
			if src == null:
				src = from[0].find_child(from[1] + q[0], true, false)
		var own: bool = src.get_parent() in [yard, halls]
		var xf := Transform3D(Basis(Vector3.UP, q[3]), Vector3(q[1], 0, q[2]))
		if q.size() > 4:
			xf = house * xf
		xf.origin.y = high.call(xf.origin.x, xf.origin.z)
		if own and q[0] != "Signpost":
			_put(src, xf)
		else:
			_boxed(src, xf)
		sc._take(xf.origin.x, xf.origin.z, 2.0)
		if q[0] == "Booth":
			_hatch = _put(yard.get_node("BoothHatch"), xf * Transform3D(Basis(), HATCH), false)
			_light(xf * Vector3(0.2, 1.72, 0.86), 0.9, 5.0)   # in the hatch, on the face of whoever looks out
			people.build(self, xf)
			add_child(people)
	_snowman = _boxed(ways.find_child("NoColYard_snowman", true, false), Transform3D(Basis(Vector3.UP, SNOWMAN.z), Vector3(SNOWMAN.x, y, SNOWMAN.y)))
	ways.free()
	gear.free()
	var across := (WAY[1] - WAY[0]).normalized().orthogonal() * 3.2   # two flagged poles where the wagon turns in
	var mid: Vector2 = WAY[0].lerp(WAY[1], 0.7)
	var arch := _stretch(mid - across, mid + across, 4.0, high)
	arch.origin = (arch.origin + _at(mid + across, high)) / 2.0
	_put(halls.get_node("StartGate"), arch, false)
	for p: Vector2 in [mid - across, mid + across]:
		lift._post(_at(p, high), 0.1, 2.4)
	var foot := lift.line.foot
	var lane := func(x: float, z: float) -> Vector2:
		var p := foot + lift.line.frame * Vector3(x, 0, z)
		return Vector2(p.x, p.z)
	for g in [-1.0, 1.0]:   # where you would queue, up to the station's corner posts
		_fence([lane.call(4.9 * g, 9.2), lane.call(3.8 * g, 3.35)], halls, high, false)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for m in HEAPS:
		var turn := Vector3.BACK.rotated(Vector3.UP, m[0] * 1.7 + m[1])
		if off_way(Vector2(m[0], m[1])) < 6.5:   # along the way in
			turn = Vector3(WAY[2].x - WAY[0].x, 0, WAY[2].y - WAY[0].y).normalized()
		sc.mound(st, _at(Vector2(m[0], m[1]), high), turn, m[2], m[2] * 0.52, m[3])
	st.generate_normals()
	var heaps := MeshInstance3D.new()
	heaps.name = "NoColHeaps"
	heaps.mesh = st.commit()
	heaps.mesh.surface_set_material(0, sc._ground_mat)
	add_child(heaps)
	for s in STRINGS:
		var m := (models.WAY["string"] as PackedScene).instantiate() as Node3D
		m.transform = Transform3D(Basis(Vector3.UP, s.z), Vector3(s.x, y, s.y))
		add_child(m)
		_bulbs.append(_glows(m, "VillageLamp"))
		for g in [-1, 1]:
			lift._post(m.transform * Vector3(6.25 * g, 0, 0), 0.14, 3.0)
			_light(m.transform * Vector3(2.8 * g, 4.2, 0), 0.8, 8.0)
	var pit := (models.WAY.fire as PackedScene).instantiate() as Node3D
	pit.transform = Transform3D(Basis(Vector3.UP, FIRE_PIT.z), Vector3(FIRE_PIT.x, y, FIRE_PIT.y))
	add_child(pit)
	SOLID._body(pit.get_node("NoColVFire"), SOLID._shape(pit.get_node("NoColVFire").mesh, "tri"))
	_flames = Node3D.new()
	_flames.position = pit.transform * (pit.get_node("Fire_0") as Node3D).position
	add_child(_flames)
	var ember := pit.get_node("NoColVFireGlow") as MeshInstance3D
	_glows(ember, "VillageEmber").set_shader_parameter("level", 2.2)
	ember.name = "Ember"
	pit.get_node("NoColVFire").layers = Fire.FIREBOX_LAYER   # as town_way.gd: the light hangs just over its own pit
	_fire = _light(_flames.position + Vector3.UP * 1.0, 0.0, 12.0)
	_lights.pop_back()   # the fire keeps its own time
	_fire.light_cull_mask &= ~Fire.FIREBOX_LAYER
	_smoke = Node3D.new()
	_smoke.position = house * Vector3(0, 0, -1)
	add_child(_smoke)


## `src`'s glowing surfaces on village_glow, one material for them all.
func _glows(src: Node, mat: String) -> ShaderMaterial:
	var g := ShaderMaterial.new()
	g.shader = TownWay.GLOW
	for mi: MeshInstance3D in src.find_children("*", "MeshInstance3D", true, false) + ([src] if src is MeshInstance3D else []):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if m and m.resource_name == mat:
				g.set_shader_parameter("tint", m.emission)
				mi.set_surface_override_material(i, g)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return g


## Where you get off: the wheel in the open, a hut to wait in, the lookout, the gate to the run, and fences round all of it and down both sides.
func _top(lib: Node, halls: Node, side: Node, line: SkiLine, high: Callable) -> void:
	_put(lib.get_node("TopFrame"), Transform3D(line.frame, line.top))
	var h := SkiLine.put(Vector2(168, 5))
	_put(halls.get_node("TopHut"), Transform3D(line.frame, Vector3(h.x, high.call(h.x, h.y) + 0.05, h.y)))
	var run := SkiLine.run
	var way := (run[1] - run[0]).normalized()
	var over := Vector2(way.y, -way.x)   # to the left, going down
	var a := run[0] - over * 2.0
	var b := run[0] + over * 2.0
	gate = _stretch(a, b, 4.0, high)
	gate.origin = (gate.origin + _at(b, high)) / 2.0
	_put(halls.get_node("StartGate"), gate, false)
	for p: Vector2 in [a, b]:
		lift._post(_at(p, high), 0.08, 2.4)
	for p: Vector2 in [SkiLine.put(Vector2(166, 1.6)), b + over * 1.0]:   # it is dark up there before the lift stops
		var lamp := Transform3D(line.frame, _at(p, high))
		_boxed(side.find_child("Road_lantern", false, false), lamp)
		_light(lamp * Vector3(0, 1.9, 0.3), 1.6, 9.0)
	var d := SkiLine.put(SkiLine.DECK)
	var lake: Vector2 = Vector2(80, 166) - d
	var out := (lake.normalized() + (d - SkiLine.TOP).normalized() * 0.8).normalized()   # half to the lake, half straight out over the drop
	var turn := Basis(Vector3.UP, atan2(out.x, out.y))
	var back := d - out * 1.9
	deck = Transform3D(turn, Vector3(d.x, high.call(back.x, back.y) + 0.34, d.y))
	_put(halls.get_node("Lookout"), deck)
	_wall(PackedVector3Array([deck * Vector3(-2.3, 0, -1.6), deck * Vector3(-2.3, 0, 1.6), deck * Vector3(2.3, 0, 1.6), deck * Vector3(2.3, 0, -1.6)]))
	bench = deck * Transform3D(Basis(), Vector3(-0.95, 0, -0.55))
	_boxed(side.find_child("Road_bench", false, false), bench)
	var bino := side.find_child("NoColBino", true, false) as Node3D
	var sub := bino.transform
	var up: Node = bino.get_parent()
	while up.name != &"Road_tower":
		sub = (up as Node3D).transform * sub
		up = up.get_parent()
	var seen := _put(bino, tower() * sub, false)
	seen.name = "NoColBino"   # lookout_tower.gd hides it while you look through it
	var ends := [deck * Vector3(-2.3, 0, 0), deck * Vector3(2.3, 0, 0)]
	if Vector2(ends[1].x - run[0].x, ends[1].z - run[0].y).length() < Vector2(ends[0].x - run[0].x, ends[0].z - run[0].y).length():
		ends.reverse()
	var pole := [a, b] if a.distance_to(d) < b.distance_to(d) else [b, a]
	var from := [pole[0]]
	for p: Vector2 in SkiLine.RING_A:
		from.append(SkiLine.put(p))
	_fence(from + [Vector2(ends[0].x, ends[0].z)], halls, high)
	var on := [Vector2(ends[1].x, ends[1].z)]
	for p: Vector2 in SkiLine.RING_B:
		on.append(SkiLine.put(p))
	_fence(on + [pole[1]], halls, high)
	for g in [-1.0, 1.0]:
		_fence(_beside(g), halls, high)


## Down both sides by turns, outside the fence, each reaching its shade in over it.
func _slope_lamps(slope: Node, high: Callable, sc: RoadScatter) -> void:
	var g := 1.0
	var l := 10.0
	while l < SkiRun.length() - SkiRun.RUNOUT:
		var p := Vector2.INF
		for q in [[g, 0.0], [-g, 0.0], [g, 4.0], [-g, 4.0]]:   # a bend's inside or the cable is in the way: across from it, or a little on
			var c := SkiRun.along(l + q[1], q[0] * 9.0)
			if SkiLine.off_run(c.x, c.y) > 8.6 and SkiLine.near(c.x, c.y) > 4.4 and off_lot(c.x, c.y) > -26.0:
				p = c
				g = -q[0]
				l += q[1]
				break
		if p != Vector2.INF:
			var way := SkiRun.along(l) - p
			var n := _put(slope.get_node("SlopeLamp"), Transform3D(Basis(Vector3.UP, atan2(way.x, way.y)), _at(p, high)))
			var glass := slope.get_node("SlopeGlass").duplicate() as MeshInstance3D
			n.add_child(glass)
			var m := ShaderMaterial.new()
			m.shader = Fair.BULB
			m.set_shader_parameter("chase", 0.0)
			glass.material_override = m
			glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var o := OmniLight3D.new()
			o.position = Vector3(0, 3.7, 1.5)
			o.light_color = Color(1.0, 0.80, 0.54)
			o.omni_range = 17.0
			o.distance_fade_enabled = true
			o.distance_fade_begin = PerfTune.FAR
			o.distance_fade_length = PerfTune.FAR
			n.add_child(o)
			slope_lamps.append({"node": n, "mat": m, "light": o, "l": l})
			sc._take(p.x, p.y, 1.5)
		l += 21.0


## There once they are bought.
func _stand_lamps() -> void:
	for l in slope_lamps:
		l.node.visible = lit()
		for b in l.node.find_children("*", "StaticBody3D", true, false):
			b.collision_layer = 1 if lit() else 0


## Just bought: up they go one after another, from the lodge to the top.
func raise_lamps() -> void:
	for i in slope_lamps.size():
		var l := slope_lamps[-1 - i]
		create_tween().tween_callback(func() -> void:
			l.node.visible = true
			Sfx.play("ski_clunk", l.node.global_position + Vector3.UP, 1.0, 0.8 + 0.04 * i)
			if i == slope_lamps.size() - 1:
				_stand_lamps()
				Sfx.play("upgrade_fit")).set_delay(0.5 + 0.4 * i)


func _at(p: Vector2, high: Callable) -> Vector3:
	return Vector3(p.x, high.call(p.x, p.y), p.y)


## One side of the run, from the gate's pole to the lot: it opens out from the gate, and cuts the inside of a bend short.
func _beside(g: float) -> Array:
	var run := SkiLine.run
	var out := []
	var gone := 0.0
	for i in run.size() - 1:
		var way := (run[i + 1] - run[maxi(i - 1, 0)]).normalized()
		var wide := lerpf(2.0, 8.0, smoothstep(0.0, 16.0, gone))
		var p := run[i] + Vector2(way.y, -way.x) * g * wide
		if off_lot(p.x, p.y) < 1.0:
			break
		if SkiLine.off_run(p.x, p.y) > wide - 0.4:
			out.append(p)
		gone += run[i].distance_to(run[i + 1])
	return out


## A 'long' m piece laid from a to b: its posts stay upright, its rails follow the snow.
func _stretch(a: Vector2, b: Vector2, long: float, high: Callable) -> Transform3D:
	var p := _at(a, high)
	var x := (_at(b, high) - p) / long
	return Transform3D(Basis(x, Vector3.UP, Vector3(x.x, 0, x.z).cross(Vector3.UP).normalized()), p)


## Three-metre lengths of fence along `pts`, a birdhouse on the post where it ends free, and a wall in it no jump clears.
func _fence(pts: Array, halls: Node, high: Callable, free := true) -> void:
	var curve := Curve2D.new()
	for p: Vector2 in pts:
		curve.add_point(p)
	var long := curve.get_baked_length()
	var n := maxi(1, roundi(long / LENGTH))
	var xfs: Array[Transform3D] = []
	var feet := PackedVector3Array([_at(pts[0], high)])
	for i in n:
		var a := curve.sample_baked(long * i / n)
		var b := curve.sample_baked(long * (i + 1) / n)
		xfs.append(_stretch(a, b, LENGTH, high))
		feet.append(_at(b, high))
	_wall(feet)
	var mesh := (halls.get_node("SkiFence") as MeshInstance3D).mesh
	for i in range(0, n, 8):
		var mi := Pines._mmi(mesh, xfs.slice(i, i + 8))
		add_child(mi)
		_fences.append(mi)
	if free and off_lot(pts[-1].x, pts[-1].y) < 6.0:
		var ways: Node = (models.WAY_YARD as PackedScene).instantiate()
		_put(ways.find_child("NoColYard_birdhouse", true, false), Transform3D(Basis(Vector3.UP, 0.4), feet[-1]), false)
		ways.free()


## Upright boxes from each point to the next, 2.2 m over the higher one.
func _wall(feet: PackedVector3Array) -> void:
	var body := StaticBody3D.new()
	body.name = "FenceWall"
	for i in feet.size() - 1:
		var a := feet[i]
		var b := feet[i + 1]
		var flat := Vector3(b.x - a.x, 0, b.z - a.z)
		var box := BoxShape3D.new()
		box.size = Vector3(0.16, 3.2 + absf(b.y - a.y), flat.length() + 0.16)
		var cs := CollisionShape3D.new()
		cs.shape = box
		cs.transform = Transform3D(Basis(Vector3.UP, atan2(flat.x, flat.z)), (a + b) / 2.0 + Vector3.UP * 0.6)
		body.add_child(cs)
	add_child(body, true)


## Pines in rings round the lot and in stands either side of the run, off everything that is there.
func _trees(high: Callable, sc: RoadScatter) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var spots := {1: [], 2: [], 3: [], 4: []}
	var add := func(p: Vector2, r: float, lo: float, hi: float) -> void:
		if SkiLine.on_hill(p.x, p.y, 1.2) or off_way(p) < 6.0 or p.distance_to(Vector2(HOUSE.x, HOUSE.y)) < 11.0 or p.distance_to(SkiLine.FOOT) < 8.0 \
				or p.distance_to(Vector2(FIRE_PIT.x, FIRE_PIT.y)) < 6.0 or sc._cell_has(sc._blocked, p.x, p.y, 2.0, 4.0) or sc._near_placed(p.x, p.y, r):
			return
		for m in sc._prop_marks:
			if p.distance_to(m[0]) < m[1] + 1.0:
				return
		for s in STRINGS:
			if p.distance_to(Vector2(s.x, s.y)) < 7.5:
				return
		var y: float = high.call(p.x, p.y)
		if is_nan(y) or sc.probe.slope(p.x, p.y) > 0.85:
			return
		var k := rng.randf_range(lo, hi)
		spots[rng.randi_range(1, 4)].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * k), Vector3(p.x, y - 0.08, p.y)))
		sc._take(p.x, p.y, r)
	var c := MapSites.at("ski")
	for p: Vector2 in [Vector2(-89, 130), Vector2(-86.5, 126.5), Vector2(-99, 130.5), Vector2(-108, 124.5), Vector2(-133, 150), Vector2(-135.5, 155), Vector2(-84, 150),
			Vector2(-81.5, 154.5), Vector2(-116.5, 121.5), Vector2(-128, 147.8), Vector2(-93, 178), Vector2(-138, 141), Vector2(-134.5, 168), Vector2(-124, 123), Vector2(-126.4, 121),
			Vector2(-141, 150), Vector2(-138, 162), Vector2(-103, 120), Vector2(-93, 125), Vector2(-88, 171), Vector2(-90.6, 173.4), Vector2(-117.6, 181), Vector2(-119.6, 183),
			Vector2(-95.4, 154.2), Vector2(-93.4, 128.4), Vector2(-129, 153.6), Vector2(-130.4, 156.4), Vector2(-86, 157), Vector2(-85.4, 165.6)]:
		add.call(p, 1.6, 0.45, 0.8)
	for w in [[33.5, 7.0], [38.5, 5.6], [44.0, 5.6], [50.0, 6.5]]:
		var n := int(TAU * w[0] / w[1])
		for i in n:
			add.call(c + Vector2.from_angle((i + rng.randf_range(-0.3, 0.3)) * TAU / n) * (w[0] + rng.randf_range(-1.8, 1.8)), 1.6, 0.6, 1.1)
	for i in range(0, SkiLine.run.size(), 2):
		for g in [-1.0, 1.0]:
			for far in [12.0, 16.0, 21.0, 27.0]:
				var q: Vector2 = SkiLine.run[i] + (SkiLine.run[mini(i + 1, SkiLine.run.size() - 1)] - SkiLine.run[maxi(i - 1, 0)]).normalized().orthogonal() * g * far
				add.call(q + Vector2(rng.randf_range(-2.4, 2.4), rng.randf_range(-2.4, 2.4)), 1.9, 0.6, 1.15)
	Pines.plant(self, spots, func(xf: Transform3D) -> bool: return off_lot(xf.origin.x, xf.origin.z) < 14.0, 120.0)


# ---------------------------------------------------------------- in the tree

func open() -> void:
	get_parent()._draw_distances(self)   # mountain_road.gd
	for c in lift.chairs:   # over the pines from Pine Hollow: they are how you find the place
		for mi in (c.node as Node3D).find_children("*", "GeometryInstance3D", true, false) + [c.node]:
			mi.visibility_range_end = 400.0
	var clay: Node = models.SKI.lodge.instantiate().get_node("SkiFence")
	add_child(clay.duplicate())   # ClayLook dresses a MeshInstance as it comes in: the fences' MultiMeshes wear what it made
	var dressed: MeshInstance3D = get_child(-1)
	for mi in _fences:
		mi.material_override = dressed.get_active_material(0)
	dressed.queue_free()
	clay.get_parent().free()
	var flames := Fx.flames(30, Vector2(0.17, 0.17), 0.75)
	flames.position.y = 0.1
	_flames.add_child(flames)
	var embers := Fx.sparks(20, 2.4, Vector2(0.15, 0.15), 1.3)
	embers.position.y = 0.4
	embers.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 7, 6))
	_flames.add_child(embers)
	var puffs := ChimneySmoke.make_puffs(6.0, 2.5, 0.8, 0.8, 0.55)
	puffs.position = _stack()
	puffs.windy = true
	puffs.layers = Fire.SNOW_LAYER
	_smoke.add_child(puffs)
	_use("motor", Transform3D(lift.line.frame, lift.line.foot) * Vector3(0, 1.0, 0.6), 2.1, _motor_says, _at_motor)
	_use("lever", lever.position + Vector3.UP * 0.9, 1.7, _lever_says, _at_lever)
	_use("map", find_child("MapSheet", true, false).position, 2.4, func() -> String: return "E: read", read)
	_use("chair", _lain() * Vector3(0, -1.5, 0) + Vector3.UP * 0.4, 2.6, func() -> String: return "" if lift.chairs[0].on else "E: hang up", hang)
	_use("up", lift._mark(0.0).origin + Vector3.UP * 1.0, 1.3, _board_says, func() -> void: _board(false))
	_use("down", lift._mark(lift.line.down_s()).origin + Vector3.UP * 1.0, 1.5, _board_says, func() -> void: _board(true))
	run.open()
	people.road = get_parent()
	reset()


## The top of the lodge's chimney, over the smoke's own node.
func _stack() -> Vector3:
	return Vector3(0, 8.3, 0)


func _use(key: String, at: Vector3, r: float, says: Callable, act: Callable) -> void:
	var u := Usable.new()
	u.name = "Use_" + key
	u.position = at
	u.radius = r
	u.label = says
	u.used.connect(func(_p: Node3D) -> void: act.call())
	add_child(u)


## Everything as the save has it.
func reset() -> void:
	var b := book()
	people.reset()
	_shown = b
	_begun = -1.0
	_fresh = false
	lift.reset(b.get("chair", false), b.runs)
	if not lift.chairs[0].on:
		lift.chairs[0].node.transform = _lain()
	for p in PARTS:
		fits[p].visible = p in b.fitted
		_rings[p].visible = not has(p)
	if b.runs:
		lift.going = running()
		lift.speed = SkiLift.SPEED if lift.going else 0.0
		for l in lift.lamps:
			l.on = lift.going
	_throw(b.runs)
	_alive(b.runs)
	_stand_lamps()
	run.reset()


func _throw(on: bool) -> void:
	var box := Transform3D(lift.line.frame, lift.line.foot) * Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(3.35, 0.34, 2.3))
	lever.transform = box * Transform3D(Basis(Vector3.RIGHT, 0.45 if on else -0.45), Vector3.ZERO)


## The lot once the lift runs: its fire, its smoke, its snowman and the booth's window open.
func _alive(on: bool) -> void:
	_flames.visible = on
	_smoke.visible = on
	_snowman.visible = on
	for b in _snowman.find_children("*", "StaticBody3D", true, false):
		b.collision_layer = 1 if on else 0
	find_child("Ember", true, false).visible = on
	_hatch.rotation.x = 0.0
	if on:
		_hatch.rotate_object_local(Vector3.RIGHT, -1.75)


func _lain() -> Transform3D:
	return Transform3D(lift.line.frame, lift.line.foot) * FELL


## Should it run now? After the first start it does whatever the hour, until you have seen enough and gone.
func running() -> bool:
	return book().runs and (_fresh or open_at(NightClock.sky_hour(), String(GameState.n.get("event", ""))))


# ---------------------------------------------------------------- mending it

## What still keeps it from starting: keys of NAMES, said as in the prompt.
func wrong() -> Array:
	var out := []
	for p in PARTS:
		if p not in book().fitted:
			out.append(NAMES[p])
	if not book().get("chair", false):
		out.append(NAMES.chair)
	return out


static func _list(L: Array) -> String:
	return L[0] if L.size() == 1 else ", ".join(L.slice(0, -1)) + " and " + L[-1]


func _motor_says() -> String:
	if not book().found.is_empty():
		return "E: fit " + _list(book().found.map(func(p): return NAMES[p]))
	return "" if PARTS.all(has) else "E: see what is missing"


func _at_motor() -> void:
	if book().found.is_empty():
		_log()
	else:
		fit()


func _at_lever() -> void:
	pull()
	if not book().runs:
		_log()


## The notebook, open at the lift's own page.
func _log() -> void:
	get_tree().call_group("notebook", "open_at", "ski")


## Every part you carry goes into the motor.
func fit() -> void:
	if book().found.is_empty():
		return
	for p in book().found:
		book().fitted.append(p)
		fits[p].visible = true
	book().found.clear()
	Sfx.play("ski_clunk", fits.gear.position + Vector3.UP, 0.9)
	GameState.save_game()


## Lifts the fallen chair on to the cable; `now` without the climb.
func hang(now := false) -> void:
	var c: Dictionary = lift.chairs[0]
	if c.on or c.get("busy", false):
		return
	book()["chair"] = true
	GameState.save_game(false)
	if now:
		c.on = true
		return
	c["busy"] = true
	var node: Node3D = c.node
	var from := node.transform
	var to := lift.line.at(lift._way + c.home)
	var climb := func(k: float) -> void:
		node.transform = from.interpolate_with(to, smoothstep(0.0, 1.0, k)).translated(Vector3.UP * 0.9 * sin(k * PI))
	Sfx.play("creak_small", from.origin, 0.8)
	var tw := create_tween()
	tw.tween_method(climb, 0.0, 1.0, 1.6)
	tw.tween_callback(func() -> void:
		c.on = true
		c["busy"] = false
		c.swing.knock(1.0)
		Sfx.play("ski_clunk", to.origin, 1.0))


func _lever_says() -> String:
	return "" if book().runs else "E: pull"


func pull() -> void:
	if book().runs:
		return
	Sfx.play("ski_lever", lever.position)
	if not wrong().is_empty():
		_note("It still needs %s." % _list(wrong()))
		return
	start()


func start() -> void:
	book().runs = true
	GameState.save_game(false)
	_begun = 0.0
	_fresh = true
	_next = 0
	_lamp = 0
	_throw(true)
	started.emit()


func read() -> void:
	book()["read"] = true
	_log()


func _board_says() -> String:
	if lift.riding() or not book().runs:
		return ""
	if lift.waiting():
		return "The next chair is coming"
	return "E: ride" if lift.speed > 0.5 and lift.going else "" if running() else "The lift stands still in a blizzard" if String(GameState.n.get("event", "")) == "blizzard" else "The lift runs from 7 AM to %s" % ("midnight" if lit() else "8 PM")


func _board(from_top: bool) -> void:
	lift.board(get_tree().get_first_node_in_group("player"), from_top)


# ---------------------------------------------------------------- every tick

func far_from(eye: Vector3) -> float:   ## Paced
	return SkiLine.near(eye.x, eye.z)


func _physics_process(dt: float) -> void:
	if not is_same(_shown, book()):   # a new winter from the ending (night_flow.gd) starts another game around us
		reset()
	if not begun():
		var who := get_tree().get_first_node_in_group("player") as Node3D
		if who:
			var at := to_local(who.global_position)
			if off_lot(at.x, at.z) < 0.0:
				book()["seen"] = true
	if _begun >= 0.0:
		_begin(dt)
	elif book().runs:
		lift.going = running()
		for l in lift.lamps:
			l.on = lift.going or lift.speed > 0.0
	if _fresh and _begun < 0.0:
		var p := get_tree().get_first_node_in_group("player") as Node3D
		if p and not lift.riding() and SkiLine.near(p.global_position.x, p.global_position.z) > 60.0:
			_fresh = false


## The first start: the motor coughs, coughs again and catches; the jolt runs up the line, and the lamps come on tower by tower.
func _begin(dt: float) -> void:
	var was := _begun
	_begun += dt
	for t in [0.3, 2.2, 4.0]:
		if was < t and _begun >= t:
			Sfx.play("ski_cough", lift.line.foot + Vector3.UP, 1.0, 0.9 + t * 0.05)
			for c in lift.chairs:
				c.swing.knock(0.15)
	if _begun < CATCH:
		return
	lift.going = true
	while _next < lift.chairs.size() and _begun > CATCH + _next * 0.11:
		lift.jerk(_next)
		_next += 1
	while _lamp < lift.lamps.size() and _begun > CATCH + 1.4 + _lamp * 0.9:
		lift.lamps[_lamp].on = true
		Sfx.play("ski_clunk", lift.line.towers()[_lamp].origin + Vector3.UP * 6.0, 0.5, 1.4)
		_lamp += 1
	if _begun > CATCH + 2.4 and was <= CATCH + 2.4:
		_alive(true)
	if _next >= lift.chairs.size() and _lamp >= lift.lamps.size():
		_begun = -1.0


func _process(dt: float) -> void:
	_t += dt
	if lift.going or lift.speed > 0.0:
		Sfx.bed("lift", lift.line.foot + Vector3.UP, 0.35 + 0.2 * lift.speed / SkiLift.SPEED, 4.0)
	var h := NightClock.sky_hour()
	var dusk := smoothstep(15.0, 18.0, h) * (1.0 - smoothstep(30.0, 31.5, h)) + 1.0 - smoothstep(6.5, 8.0, h)
	lift.glow(dusk)
	var live: bool = book().runs and _flames.visible
	for m in _bulbs:
		m.set_shader_parameter("level", lerpf(0.55, 1.7, dusk) if live else 0.10)
	for l in _lights:
		l[0].light_energy = l[1] * dusk if live else 0.0
		l[0].visible = l[0].light_energy > 0.01
	var on := dusk if lit() and (lift.speed > 0.0 or running() or run.riding or people.skiing()) else 0.0
	for l in slope_lamps:
		l.mat.set_shader_parameter("level", 0.05 + on)
		l.light.light_energy = 3.2 * on
		l.light.visible = on > 0.01
	_fire.light_energy = lerpf(2.0, 5.0, dusk) * (1.0 + 0.16 * sin(_t * 7.3) + 0.1 * sin(_t * 17.1)) if live else 0.0
	_fire.visible = live


# ---------------------------------------------------------------- for others

## The deck's viewer, and that viewer as a lookout tower's (lookout_tower.gd works it: the same binoculars, and the town comes in while you are there).
func viewer() -> Vector3:
	return deck * Vector3(1.5, 0, 1.1)


func tower() -> Transform3D:
	var out := deck.basis.z.normalized()
	var b := Basis(-out, Vector3.UP, (-out).cross(Vector3.UP))
	return Transform3D(b, viewer() - b * LookoutTower.BINO)


## The spots before its doors, kept clear.
func doors() -> Array[Vector3]:
	var house := Transform3D(Basis(Vector3.UP, HOUSE.z), Vector3(HOUSE.x, lift.line.foot.y, HOUSE.y))
	return [house * Vector3(0, 0.45, 1.0), house * Vector3(0, 0, 4.2)]
