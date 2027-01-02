class_name SnowTrails
extends Node3D
## Snow that really dents, everywhere in the world: the inn's yard, the mountain road's hillside, banks and village lane, and
## the town's ground, banks and drifts. After the Frost Kin snow system (80.lv, "Creating a Snow Deformation System for Large
## Terrains in Godot"). Three parts, all read by shaders/snow.gdshader through shader globals:
## - The trail map: 2048x2048 at 2.5 cm a texel, wrapped over the world like a tiled floor (51.2 m tiles; each texel
##   remembers which tile it was written for, so a trail never shows up again one tile over). A texel holds how deep it
##   was pressed (or how high the rim was pushed) and when, on the snow clock. The shader fades it from that time, so
##   trails fill back in over FILL seconds of snow clock (which runs faster in a storm) without ever being rewritten.
##   Feet stamp it on the CPU (NpcPrints.print_at wherever `is_snow` says the foot is on snow): a dent with a soft wall and a
##   raised rim; tyres press a groove with tread bars and a rim either side (`press_tyre`). A dent only ever deepens and a rim
##   never fills a dent. It is 64 chunks of 256x256 (a Texture2DArray): only the chunks that changed are uploaded, at most
##   30 times a second.
## - The ground map: the top of the ground snow every 25 cm and its colour, in 16 m tiles over the whole world. SnowLook hands
##   every ground snow surface over as it enters the tree (the yard first, then each zone as world.gd streams it in), and
##   the surfaces that must stay bare (asphalt, sidewalks, kerbs, decks, ice: BLOCKERS). A worker thread rasterises them,
##   one surface at a time, nearest tiles first; a cell where a blocker lies on the snow, or just above it, has no snow. The
##   shaders read a window of WIN x WIN tiles round the camera (re-blitted from the finished tiles when the camera crosses
##   into another tile), so the fine snow knows where the ground is without raycasts.
## - The ring: a 16 m square of snow at 8 cm a vertex round the camera, a little ahead of where it looks, moved in 40 cm
##   steps so its vertices stay on fixed world points. It sits on the ground map, takes each cell's snow colour, and dents
##   for real; under it the ground snow is cut out of the way, and its edge dips under the terrain so the seam does not show.
##   Round it lies the apron, out to FAR at 10 cm a vertex, where the dents rise bit by bit as you come: when the ring was all there was, tracks
##   stood up out of flat snow along a line 8 m ahead of you (Christian, 2026-12-28). Past it the ground snow only shades the trails (mode 1, to 80 m).

const TILE := 51.2              ## was 25.6: new tracks at one end of the drive rubbed out the old ones 25 m on, in plain sight
const RES := 2048
const CHUNK := 256
const ROW := RES / CHUNK        ## chunks side by side (snow_core.gdshaderinc has the same 8)
const FILL := 600.0             ## seconds of snow clock for a trail to fill back in (Kevin: prints vanished before you looked back; ~4 min on a steady night)
const CELL := 0.25              ## ground map spacing, metres
const GT := 64                  ## ground tile side in cells (16 m)
const WIN := 5                  ## the shaders' window: WIN x WIN tiles centred on the camera's tile (80 m)
const HALF := 8.0               ## the ring reaches this far each way
const FAR := 24.0               ## ...and the apron this far (not on Low): inside the shaders' window wherever the camera is in its tile
const STEP := 0.4
const AHEAD := 3.0
const ON_SNOW := 0.05           ## a foot or a tyre this close to the ground snow's top stands on it
const BLOCK_BELOW := -0.02      ## a blocker from just under the snow's top...
const BLOCK_ABOVE := 0.4        ## ...to this far over it takes the snow away (a bench or a roof higher up does not)
const DEPTH := {"boot": 0.06, "keeper": 0.065, "paw": 0.06, "cat": 0.045, "yeti": 0.07, "hoof": 0.05, "hop": 0.06, "tyre": 0.06}
const RIM := 0.012
## a tyre's groove (was lane_tracks.gd, the village lane's own): a floor with tread bars across it, soft walls, a low rim
const TYRE_DEPTH := 0.07
const TYRE_RIM := 0.022
const TYRE_HALF := 0.13         ## half a tyre's width (drive_car.tscn wheels)
const TYRE_WALL := 0.05
const TYRE_RIM_W := 0.08
const TREAD := 0.11             ## tread bars this far apart along the track
const TILES := 4                ## the ring is TILES x TILES meshes, so the view and each lamp's shadow map draw only the ones they reach
const WADE := 0.3               ## super deep snow: how deep a post-hole goes (the ground is cut out under the ring)
const WADE_DRAG := 0.17         ## the channel the shins drag between post-holes...
const WADE_HALF := 0.2          ## ...half its width at the bottom...
const WADE_WALL := 0.1          ## ...its crumbly wall...
const WADE_RIM := 0.05          ## ...and the clods it shoves up either side
const WADE_RIM_W := 0.22
## Super deep snow: colliders (`<mesh>_col`) the keeper wades through instead of printing on (Player._deep)
const DEEP := ["DeepSnow_dune", "DeepSnow_heap", "DeepSnow_bank", "DeepSnow_tail", "Road_berm", "Road_laneberm", "Road_spurberm",
	"InnDrift", "ShopDrift", "SignDrift", "FsDrift"]
const DRIFT_BLOCK := 64         ## physics layer of the clay drifts' boxes: the town's nav bake goes round them, the keeper and the car go in
const SUNK := 0.08              ## standing this far under the snow's top, a foot wades
const SUNK_MAX := 0.65          ## ...and further down than this it is not in it at all (a floor or a road under a bank)
## Ground snow by material: always the ground's look (mode 1); rasterised only on meshes whose name starts with the value
## (the yard's snow materials only on inn_yard.glb's Yard_ meshes, as before the road and town joined in).
const GROUND_MATS := {"YardSnow": "Yard_", "DriveSnow": "Yard_", "DriveSlush": "Yard_", "DriveGrime": "Yard_", "YardPath": "Yard_", "HillSnow": "", "RoadSnow": "", "TrailSnow": ""}
## "Snow" is ground only on these meshes (the road's banks, the town's ground and drifts); elsewhere it is snow lying on props
## and roofs (SnowLook's pile look). The dock's, the cliff's and the planters' snow stand above the ground: out. The drifts in the clay
## models' maps come in by SnowLook._clay_drifts.
const GROUND_SNOW := ["Road_berm*", "Road_laneberm*", "Road_spurberm*", "Ground", "Ground_*", "InnDrift*", "ShopDrift*", "SignDrift*", "FsDrift*", "LakeSnow*",
	"WalkDrift*", "Look_cutdrift*"]
## Ground look, never in the ground map: the far hillside has no collider (nobody stands there), and the lane's collider,
## Road_lane, is never seen: its fine look mesh, Look_lanesnow, is what the ring lies on (it sinks into the village's snow at
## the end, where the collider does not).
const NO_RASTER := ["Road_terrainfar", "Road_terrainupland", "Road_lane", "Road_apron"]   # the far hillside and the apron: fields (add_field)
## Bare surfaces in the road and town zones: no snow on or just under them (the road, street, sidewalks, kerbs, squares,
## bridge decks and walks, the dock, porch decks, shop floors and the ice).
const BLOCKERS := {"RoadAsphalt": true, "EdgeLine": true, "RoadDash": true, "BayLine": true, "BridgePlank": true,
	"BridgePlankDark": true, "BridgeStone": true, "CreekIce": true, "Asphalt": true, "Sidewalk": true, "Curb": true,
	"Flagstone": true, "LaneDash": true, "CBBoards": true, "DockWood": true, "InnWood": true, "ShopFloor": true,
	"GazeboBase": true, "LakeIce": true, "PoConcreteTex": true, "GasConcreteTex": true,
	"HallStepTex": true, "HallLimestoneTex": true}   # the post office's and gas station's forecourts, the town hall's steps and portico
## Drifts too narrow for the ground map's 25 cm: the ring would drape a torn, faceted skin over them (Christian). They keep their own surface and
## dent that (snow.gdshader `narrow`, clay.gdshader); their heights lie in tiles of their own, LAYER away, that feet and tyres read and the ring never sees.
const NARROW := ["RiverBank*", "WalkDrift*", "Look_cutdrift*", "Road_*_mesh"]
const LAYER := Vector2i(1 << 16, 0)
const BANKS := Vector2i(0, 1 << 16)   ## and the rivers' banks in theirs: the village's cliff tops hang out over them, and the highest would win
const BANK_CELL := 0.125        ## the spacing of theirs, as fine as they are modelled: a ring of their own lies on it (snow.gdshader `bank`)
const BATCH := 400000   ## corners of triangles the worker takes at once
const EMPTY := Color(-1.5, 0, 0)   ## floor(-1.5) is no tile id

static var inst: SnowTrails = null

var clock := 0.0
var chunks: Array[Image] = []
var tex := Texture2DArray.new()
var ring: Node3D
var _apron: Array[MeshInstance3D] = []
var inn: Node3D
var deepest_tyre := 0.0         ## the deepest groove a tyre pressed so far (the --village check reads it)
var _new_fields: Array = []    ## handed over while the worker reads `_fields`: they join once it is done
var _fields: Array = []        ## big ground snow given as height grids (add_field), turned into tiles only as they are needed
var _lay: Array[Vector2i] = []  ## window tiles still to look up in fields just added (_lay_fields)
var _field_tried := {}          ## tiles already looked up in the fields
var tiles := {}                 ## Vector2i -> [Image RGF (height x mask, mask), Image RGBA8 (linear colour x mask, mask)]
var win_at := Vector2i(1 << 20, 1 << 20)   ## the window's first tile
var _win_h: Image
var _win_c: Image
var _win_h_tex: ImageTexture
var _win_c_tex: ImageTexture
var _up_now := 0    ## pictures to send this frame, the window having moved: 1 heights, 2 colours, 4 banks
var _up_soon := 0   ## to send one a frame: all three together were 1.8 ms
var bank_at := Vector2i(1 << 20, 1 << 20)   ## the banks' own window, WIN x WIN of their tiles
var _bank_h: Image
var _bank_tex: ImageTexture
var _bank_tiles: Array[MeshInstance3D] = []   ## the banks' ring
var _bank_near := false         ## any bank in its window
var _raw := {}                  ## the worker's: Vector2i -> PackedFloat32Array, 3 a cell (snow top, its colour, blocker top)
var rush := false              ## the loading screen is up (world.gd settled): read meshes for up to 12 ms a frame
var hold := false   ## no reading meshes back just now (world.gd settled)
var _gather: Array = []         ## [Node3D, surface, linear colour, blocker, Mesh, narrow] still to read
var _reading: Array = []        ## those the render thread has now (_gather_some)
var _jobs: Array = []           ## surfaces read, waiting for the worker
var _seen := {}                 ## surfaces already handed over (a zone that streams in again is not done twice)
var _task := -1
var _out := {}                  ## the worker's finished tiles, taken on the main thread once its task is done
var _dirty := {}
var _up := 0.0
var _stamps := {}   ## kind -> [snow clock of each print], so NpcPrints.count_of still counts them
var soon := Vector3.INF   ## where the camera cuts to next (taxi.gd): the ground there is made beforehand too
var ahead := 0.0    ## written this far ahead on the snow clock: old tracks laid at dawn (SnowDress) last longer before they fill


func _ready() -> void:
	inst = self
	top_level = true
	global_transform = Transform3D.IDENTITY
	for i in ROW * ROW:
		var img := Image.create_empty(CHUNK, CHUNK, false, Image.FORMAT_RGF)
		img.fill(EMPTY)
		chunks.append(img)
	tex.create_from_images(chunks)
	RenderingServer.global_shader_parameter_set("snow_trail", tex)
	_win_h = Image.create_empty(WIN * GT, WIN * GT, false, Image.FORMAT_RGF)
	_win_c = Image.create_empty(WIN * GT, WIN * GT, false, Image.FORMAT_RGBA8)
	_win_h_tex = ImageTexture.create_from_image(_win_h)
	_win_c_tex = ImageTexture.create_from_image(_win_c)
	_bank_h = Image.create_empty(WIN * GT, WIN * GT, false, Image.FORMAT_RGF)
	_bank_tex = ImageTexture.create_from_image(_bank_h)
	RenderingServer.global_shader_parameter_set("snow_bank", _bank_tex)
	RenderingServer.global_shader_parameter_set("snow_ground", _win_h_tex)
	RenderingServer.global_shader_parameter_set("snow_ground_col", _win_c_tex)
	_globals(Vector2.ZERO, false)
	call_deferred("_make_ring")


func _exit_tree() -> void:
	if _task != -1:
		Job.finish(_task)
		_task = -1
	if _carver != -1:
		Job.finish(_carver)
		_carver = -1
	if inst == self:
		inst = null
		RenderingServer.global_shader_parameter_set("snow_ring", Vector4.ZERO)


func _make_ring() -> void:
	inn = get_parent().get_node_or_null("Inn") as Node3D
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/snow.gdshader")
	mat.set_shader_parameter("mode", 2)
	mat.set_shader_parameter("use_vertex_color", false)
	var plane := PlaneMesh.new()
	var side := HALF * 2.0 / TILES
	plane.size = Vector2(side, side)
	plane.subdivide_width = int(side / 0.05) - 1   # 5 cm: post-hole walls and clods keep their shape (STEP is a whole number of these)
	plane.subdivide_depth = plane.subdivide_width
	ring = Node3D.new()
	ring.name = "SnowRing"
	ring.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # set every frame: at a film's cut it slid over from the last place, a hole in the snow for a frame
	var bank := mat.duplicate() as ShaderMaterial
	bank.set_shader_parameter("bank", true)
	bank.set_shader_parameter("base_color", SnowLook.SNOW)
	for k in 2 * TILES * TILES:
		var i := k % (TILES * TILES)
		var tile := MeshInstance3D.new()
		tile.mesh = plane
		tile.material_override = mat if k == i else bank
		if k != i:
			tile.visible = false
			_bank_tiles.append(tile)
		tile.layers = Fire.SNOW_LAYER
		tile.position = Vector3((i % TILES + 0.5) * side - HALF, 0.0, (i / TILES + 0.5) * side - HALF)
		tile.custom_aabb = AABB(Vector3(-side / 2.0, -40.0, -side / 2.0), Vector3(side, 80.0, side))   # the vertex shader lifts it onto the ground
		ring.add_child(tile)
	var wide := PlaneMesh.new()
	wide.size = Vector2.ONE * HALF * 2.0
	wide.subdivide_width = int(HALF * 2.0 / 0.1) - 1   # every second vertex of the ring's edge: the shader closes the gaps between (ring_y)
	wide.subdivide_depth = wide.subdivide_width
	for i in 9:
		if i == 4:
			continue   # the ring
		var tile := MeshInstance3D.new()
		tile.mesh = wide
		tile.material_override = mat
		tile.layers = Fire.SNOW_LAYER
		tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tile.position = Vector3(i % 3 - 1, 0.0, i / 3 - 1) * HALF * 2.0
		tile.custom_aabb = AABB(Vector3(-HALF, -40.0, -HALF), Vector3(HALF * 2.0, 80.0, HALF * 2.0))
		ring.add_child(tile)
		_apron.append(tile)
	ring.visible = false
	add_child(ring)


# ---------------------------------------------------------------- what is ground snow

## Does a surface of material `mat_name` on mesh `node_name` get the ground's look (snow.gdshader mode 1)?
static func is_ground(node_name: String, mat_name: String) -> bool:
	if GROUND_MATS.has(mat_name):
		return true
	if mat_name == "SnowShade":   # the skirts round the roadside's things
		return node_name.begins_with("Road_")
	if mat_name != "Snow":
		return false
	for p in GROUND_SNOW:
		if node_name.match(p):
			return true
	return false


static func is_narrow(node_name: String) -> bool:
	return NARROW.any(func(p): return node_name.match(p))


## ...and does it go in the ground map, so the ring lies on it and feet and tyres dent it?
static func rasterises(node_name: String, mat_name: String) -> bool:
	if not is_ground(node_name, mat_name) or node_name in NO_RASTER or node_name.begins_with("Road_terrainfar_b"):
		return false
	return not GROUND_MATS.has(mat_name) or node_name.begins_with(GROUND_MATS[mat_name])


## Hand a ground snow surface (or, `blocker`, a bare one) to the ground map. `albedo` is the material's colour (sRGB), `mesh` the
## mesh to read where `at` is not one itself (a clay model's drifts), `narrow` for NARROW.
func add_ground(at: Node3D, surface: int, albedo: Color, blocker: bool, mesh: Mesh = null, narrow := false) -> void:
	if mesh == null:
		mesh = (at as MeshInstance3D).mesh
	var key := "%d/%d/%s" % [mesh.get_instance_id(), surface, at.global_transform]
	if _seen.has(key):
		return
	_seen[key] = true
	_gather.append([at, surface, albedo.srgb_to_linear(), blocker, mesh, narrow])


## Ground snow too big to rasterise up front (the far hillside and the snow apron past the terrain, hundreds of metres
## out: a tile every 16 m would be hundreds of MB): a height grid, world x z from `origin` every `step` m, NAN where there
## is no snow there. Its tiles are made when the window or a footprint first needs them, and fill the cells a rasterised
## surface left empty. Call on the main thread.
func add_field(origin: Vector2, step: float, nx: int, nz: int, h: PackedFloat32Array, albedo: Color) -> void:
	_new_fields.append({"o": origin, "s": step, "nx": nx, "nz": nz, "h": h, "col": albedo.srgb_to_linear()})   # _process joins them: never while the worker reads the fields (waiting for it here was a 330 ms frame)


func _join_fields() -> void:
	if _new_fields.is_empty():
		return
	_fields.append_array(_new_fields)
	_new_fields.clear()
	_field_tried.clear()
	_lay.clear()
	if win_at != Vector2i(1 << 20, 1 << 20):
		for dz in WIN:
			for dx in WIN:
				_lay.append(win_at + Vector2i(dx, dz))


## The new fields' snow into the window, for about `us` a frame: the whole window at once was a 320 ms frame.
func _lay_fields(us: int) -> void:
	var t0 := Time.get_ticks_usec()
	while not _lay.is_empty() and Time.get_ticks_usec() - t0 < us:
		var key: Vector2i = _lay.pop_back()
		var had := tiles.has(key)
		_field_tile(key)
		if tiles.has(key) and not had:
			_blit(key)
	if _lay.is_empty():
		_up_soon |= 3


## The fields' snow top at (x, z), bilinear, the highest of them; NAN where none has snow.
func _field_h(x: float, z: float) -> Vector2:   # (height, field index), x NAN for none
	var best := Vector2(NAN, -1)
	for fi in _fields.size():
		var f: Dictionary = _fields[fi]
		var u: float = (x - f.o.x) / f.s
		var v: float = (z - f.o.y) / f.s
		var i := floori(u)
		var j := floori(v)
		if i < 0 or j < 0 or i >= f.nx - 1 or j >= f.nz - 1:
			continue
		var hh: PackedFloat32Array = f.h
		var a := hh[j * f.nx + i]
		var b := hh[j * f.nx + i + 1]
		var c := hh[(j + 1) * f.nx + i]
		var d := hh[(j + 1) * f.nx + i + 1]
		if is_nan(a) or is_nan(b) or is_nan(c) or is_nan(d):
			continue
		var fu := u - i
		var fv := v - j
		var y := lerpf(lerpf(a, b, fu), lerpf(c, d, fu), fv)
		if is_nan(best.x) or y > best.x:
			best = Vector2(y, fi)
	return best


## The next of the fields' tiles just outside the window, made on the worker before the window gets there: a new row of them in
## one frame was 10-25 ms, every 16 m of the drive. True if it has taken the worker.
func _field_ahead() -> bool:
	if _fields.is_empty() or win_at == Vector2i(1 << 20, 1 << 20):
		return false
	var at := [win_at]
	if soon != Vector3.INF:
		at.append(Vector2i(floori(soon.x / (GT * CELL)), floori(soon.z / (GT * CELL))) - Vector2i(WIN / 2, WIN / 2))
	for from: Vector2i in at:
		for dz in range(-1, WIN + 1):
			for dx in range(-1, WIN + 1):
				var key := from + Vector2i(dx, dz)
				if not tiles.has(key) and not _field_tried.has(key):
					_field_tried[key] = true
					_task = Job.start(func() -> void:
						var t := _blank_tile(key)
						_out = {key: [t[0], t[1]]} if t[2] else {})
					return true
	return false


## A tile of nothing but the fields' snow: [height image, colour image, any snow at all]
func _blank_tile(key: Vector2i) -> Array:
	var r := PackedFloat32Array()
	r.resize(GT * GT * 3)
	r.fill(-INF)
	return _finish(r, key.x * GT, key.y * GT)


## A tile made from the fields alone (none of the rasterised surfaces reached it), once.
func _field_tile(key: Vector2i) -> void:
	if _fields.is_empty() or tiles.has(key) or _field_tried.has(key):
		return
	_field_tried[key] = true
	var t := _blank_tile(key)
	if t[2]:
		tiles[key] = [t[0], t[1]]


## Read the meshes handed over, at least one and for up to `us`. On the render thread (unless `now`): read from any other, each waits for a
## whole frame to be drawn (static_batch.gd _join), and one a frame made the first 20 s in the world stutter.
func _gather_some(us: int, now := false) -> void:
	_reading = _gather.filter(func(g): return is_instance_valid(g[0]) and (g[0] as Node3D).is_inside_tree())
	_gather = []
	if _reading.is_empty():
		return
	var list := _reading.map(func(g): return [g[4], g[1]])
	if now:
		_read(list, us, _have_read.bind(_reading))
	else:
		RenderingServer.call_on_render_thread(_read.bind(list, us, _have_read.bind(_reading).call_deferred))


static func _read(list: Array, us: int, done: Callable) -> void:
	var t0 := Time.get_ticks_usec()
	var out := []
	for m in list:
		out.append((m[0] as Mesh).surface_get_arrays(m[1]))
		if Time.get_ticks_usec() - t0 > us:
			break
	done.call(out)


func _have_read(out: Array, reading: Array) -> void:
	if not is_same(reading, _reading):
		return   # flush() has read them since
	for i in out.size():
		var g: Array = reading[i]
		if not is_instance_valid(g[0]) or not (g[0] as Node3D).is_inside_tree():
			continue
		var idx: PackedInt32Array = out[i][Mesh.ARRAY_INDEX] if out[i][Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		_jobs.append({"v": out[i][Mesh.ARRAY_VERTEX], "idx": idx, "xf": (g[0] as Node3D).global_transform, "col": g[2], "blk": g[3], "layer": BANKS if String(g[0].name).begins_with("RiverBank") else LAYER if g[5] else Vector2i.ZERO})
	_gather = reading.slice(out.size()) + _gather
	_reading = []


func _start() -> void:
	var some := []
	var n := 0
	while not _jobs.is_empty() and n < BATCH:
		var j: Dictionary = _jobs.pop_front()
		some.append(j)
		n += maxi(j.idx.size(), j.v.size())
	_task = Job.start(_run.bind(some))


## The worker: some surfaces into the raw tiles they touch, then each of those tiles finished as images, once: most surfaces share theirs with
## others, and finishing them after every one was two thirds of the work. It costs the main thread 1.5 ms a frame while it goes on.
## Only this touches `_raw`, and only one runs at a time; the main thread takes `_out` once the task is done.
func _run(jobs: Array) -> void:
	var touched := {}
	for job: Dictionary in jobs:
		_lay_surface(job, touched)
	var out := {}
	for key: Vector2i in touched:
		var at: Vector2i = touched[key]
		var t := _finish(_raw[key], at.x * GT, at.y * GT, key == at)
		out[key] = [t[0], t[1]]
	_out = out


## One surface into the raw tiles; `touched` gets each tile's key -> its place.
func _lay_surface(job: Dictionary, touched: Dictionary) -> void:
	var v: PackedVector3Array = job.v
	var idx: PackedInt32Array = job.idx
	var xf: Transform3D = job.xf
	var blk: bool = job.blk
	var col: Color = job.col
	var n := idx.size() if idx.size() > 0 else v.size()
	var w := PackedVector3Array()
	w.resize(n)
	for k in n:
		w[k] = xf * v[idx[k] if idx.size() > 0 else k]
	var buckets := {}   # tile -> [first vertex of each triangle touching it]
	var cell := BANK_CELL if job.layer == BANKS else CELL
	var span := cell * GT
	for t in range(0, n - 2, 3):
		var a := w[t]
		var b := w[t + 1]
		var c := w[t + 2]
		for tz in range(floori(minf(a.z, minf(b.z, c.z)) / span), floori(maxf(a.z, maxf(b.z, c.z)) / span) + 1):
			for tx in range(floori(minf(a.x, minf(b.x, c.x)) / span), floori(maxf(a.x, maxf(b.x, c.x)) / span) + 1):
				var key := Vector2i(tx, tz)
				if not buckets.has(key):
					buckets[key] = []
				buckets[key].append(t)
	var rgb := float(_byte(col.r) | _byte(col.g) << 8 | _byte(col.b) << 16)   # 24 bits: a float holds them exactly
	for at: Vector2i in buckets:
		var key: Vector2i = at + job.layer
		var r: PackedFloat32Array = _raw.get(key, PackedFloat32Array())
		_raw.erase(key)   # so `r` holds the only reference and is written in place, not copied
		if r.is_empty():
			r.resize(GT * GT * 3)
			r.fill(-INF)
		var ox := at.x * GT
		var oz := at.y * GT
		for t: int in buckets[at]:
			_raster(r, ox, oz, w[t], w[t + 1], w[t + 2], blk, rgb, cell)
		_raw[key] = r
		touched[key] = at


static func _byte(v: float) -> int:
	return clampi(roundi(v * 255.0), 0, 255)


## One triangle into tile `r` (first cell ox, oz): the height at every cell centre it covers (2D barycentric); the highest
## snow wins, with its colour, and the highest blocker is kept apart.
func _raster(r: PackedFloat32Array, ox: int, oz: int, a: Vector3, b: Vector3, c: Vector3, blk: bool, rgb: float, cell: float) -> void:
	var den := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
	if absf(den) < 1e-9:
		return
	var i0 := maxi(floori(minf(a.x, minf(b.x, c.x)) / cell - 0.5), ox)
	var i1 := mini(ceili(maxf(a.x, maxf(b.x, c.x)) / cell - 0.5), ox + GT - 1)
	var j0 := maxi(floori(minf(a.z, minf(b.z, c.z)) / cell - 0.5), oz)
	var j1 := mini(ceili(maxf(a.z, maxf(b.z, c.z)) / cell - 0.5), oz + GT - 1)
	var ax := (b.z - c.z) / den
	var az := (c.x - b.x) / den
	var bx := (c.z - a.z) / den
	var bz := (a.x - c.x) / den
	for j in range(j0, j1 + 1):
		var dz := (j + 0.5) * cell - c.z
		for i in range(i0, i1 + 1):
			var dx := (i + 0.5) * cell - c.x
			var w1 := ax * dx + az * dz
			var w2 := bx * dx + bz * dz
			var w3 := 1.0 - w1 - w2
			if w1 < -1e-4 or w2 < -1e-4 or w3 < -1e-4:
				continue
			var h := w1 * a.y + w2 * b.y + w3 * c.y
			var o := ((j - oz) * GT + i - ox) * 3
			if blk:
				if h > r[o + 2]:
					r[o + 2] = h
			elif h > r[o]:
				r[o] = h
				r[o + 1] = rgb


## A raw tile as the shaders' images: height and mask, colour and mask (no snow where a blocker lies on it). Cells no
## surface covered take the fields' snow (add_field). [height image, colour image, any snow at all]
func _finish(r: PackedFloat32Array, ox: int, oz: int, fields := true) -> Array:
	var hm := PackedFloat32Array()
	hm.resize(GT * GT * 2)
	var cb := PackedByteArray()
	cb.resize(GT * GT * 4)
	var any := false
	fields = fields and _fields.any(func(f): return ox * CELL < f.o.x + (f.nx - 1) * f.s and (ox + GT) * CELL > f.o.x and oz * CELL < f.o.y + (f.nz - 1) * f.s and (oz + GT) * CELL > f.o.y)
	for k in GT * GT:
		var h := r[k * 3]
		if h == -INF and not fields:
			continue
		var bt := r[k * 3 + 2]
		var rgb := int(r[k * 3 + 1]) if h != -INF else 0
		if h == -INF:
			if bt != -INF:
				continue
			var fh := _field_h((ox + k % GT + 0.5) * CELL, (oz + k / GT + 0.5) * CELL)
			if is_nan(fh.x):
				continue
			h = fh.x
			var col: Color = _fields[int(fh.y)].col
			rgb = _byte(col.r) | _byte(col.g) << 8 | _byte(col.b) << 16
		if bt > h + BLOCK_BELOW and bt < h + BLOCK_ABOVE:
			continue
		any = true
		hm[k * 2] = h
		hm[k * 2 + 1] = 1.0
		cb.encode_u32(k * 4, rgb | 0xff000000)
	return [Image.create_from_data(GT, GT, false, Image.FORMAT_RGF, hm.to_byte_array()),
		Image.create_from_data(GT, GT, false, Image.FORMAT_RGBA8, cb), any]


func _take() -> void:
	Job.finish(_task)
	_task = -1
	for key: Vector2i in _out:
		tiles[key] = _out[key]
		var d := key - win_at
		if d.x >= 0 and d.y >= 0 and d.x < WIN and d.y < WIN:
			_blit(key)
			_up_soon |= 3
		d = key - BANKS - bank_at
		if d.x >= 0 and d.y >= 0 and d.x < WIN and d.y < WIN:
			_compose_bank(bank_at)
	_out = {}


func _blit(key: Vector2i) -> void:
	var t: Array = tiles[key]
	var at := (key - win_at) * GT
	_win_h.blit_rect(t[0], Rect2i(0, 0, GT, GT), at)
	_win_c.blit_rect(t[1], Rect2i(0, 0, GT, GT), at)


## The window round tile `first`, from the finished tiles.
func _compose(first: Vector2i) -> void:
	win_at = first
	_lay.clear()   # all of it is laid here
	_win_h.fill(Color(0, 0, 0, 0))
	_win_c.fill(Color(0, 0, 0, 0))
	for dz in WIN:
		for dx in WIN:
			_field_tile(first + Vector2i(dx, dz))
			if tiles.has(first + Vector2i(dx, dz)):
				_blit(first + Vector2i(dx, dz))
	_up_now |= 3
	var size := WIN * GT * CELL
	RenderingServer.global_shader_parameter_set("snow_ground_info", Vector4(first.x * GT * CELL, first.y * GT * CELL, 1.0 / size, 1.0 / size))


## The same for the banks' window, in their own smaller tiles.
func _compose_bank(first: Vector2i) -> void:
	bank_at = first
	_bank_near = false
	_bank_h.fill(Color(0, 0, 0, 0))
	for dz in WIN:
		for dx in WIN:
			var t: Variant = tiles.get(first + Vector2i(dx, dz) + BANKS)
			if t != null:
				_bank_h.blit_rect(t[0], Rect2i(0, 0, GT, GT), Vector2i(dx, dz) * GT)
				_bank_near = true
	_up_now |= 4
	var size := WIN * GT * BANK_CELL
	RenderingServer.global_shader_parameter_set("snow_bank_info", Vector4(first.x * GT * BANK_CELL, first.y * GT * BANK_CELL, 1.0 / size, 1.0 / size))


## Every surface handed over has been read (world.gd settled: the loading screen waits for the reads, which stall the
## main thread; rasterising them goes on in the worker).
func gathered() -> bool:
	return _gather.is_empty() and _reading.is_empty() and _new_fields.is_empty() and _lay.is_empty()


## Rasterise everything handed over so far, now (the checks).
func flush() -> void:
	while true:
		if _task != -1:
			_take()
		_join_fields()
		_lay_fields(1 << 40)
		_gather = _reading + _gather
		_gather_some(1 << 40, true)
		if _jobs.is_empty():
			break
		_start()
	_upload()


func _upload() -> void:
	# shortcut: headless runs (the checks) never upload the window: nothing draws it there, and Godot 4.7.2's dummy renderer
	# corrupts its texture RIDs on ImageTexture.update (pond.gd shows the errors too) until a later update crashed the drive
	# check. Upload there too once the dummy renderer is fixed.
	if DisplayServer.get_name() == "headless":
		return
	var now := _up_now if _up_now > 0 else _up_soon & -_up_soon   # the lowest of them
	if now & 1:
		_win_h_tex.update(_win_h.duplicate())   # a copy: the render thread reads it while this one is painted on
	if now & 2:
		_win_c_tex.update(_win_c.duplicate())
	if now & 4:
		_bank_tex.update(_bank_h.duplicate())
	_up_now = 0
	_up_soon &= ~now


func _globals(centre: Vector2, live: bool) -> void:
	RenderingServer.global_shader_parameter_set("snow_ring", Vector4(centre.x, centre.y, FAR if Quality.level() > 0 else HALF, 1.0 if live else 0.0))
	RenderingServer.global_shader_parameter_set("snow_trail_info", Vector4(TILE, clock, FILL, RES))


func _process(dt: float) -> void:
	if _carver != -1 and Job.done(_carver):
		_carve_done()
	if _carver == -1 and not _to_carve.is_empty():
		_carve_next()
	if not _dig.is_empty():
		_dig_some()
	# trails fill in as fast as it snows: slowly on a clear night, many times faster in a storm (Snowfall.amt is about .4 on an ordinary night)
	clock += dt * (0.25 + 1.9 * Snowfall.amt) * (1.0 + 3.0 * float(GameState.n.get("storm", 0.0)))
	if _task != -1 and Job.done(_task):
		_take()
	if _task == -1:
		_join_fields()
		if not _lay.is_empty():
			_lay_fields(6000)
	if _reading.is_empty() and not _gather.is_empty() and not hold:
		_gather_some(12000 if rush else 0)   # one a frame, more under the loading screen (rush)
	if _task == -1 and not _field_ahead() and not _jobs.is_empty():
		_start()
	var live := false
	var centre := Vector2.ZERO
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var p := cam.global_position
		var first := Vector2i(floori(p.x / (GT * CELL)), floori(p.z / (GT * CELL))) - Vector2i(WIN / 2, WIN / 2)
		if first != win_at:
			_compose(first)
		var span := GT * BANK_CELL
		first = Vector2i(floori(p.x / span), floori(p.z / span)) - Vector2i(WIN / 2, WIN / 2)
		if first != bank_at:
			_compose_bank(first)
	_upload()
	if ring != null and cam != null:
		var f := -cam.global_transform.basis.z
		f.y = 0.0
		var p := cam.global_position + (f.normalized() * AHEAD if f.length() > 0.01 else Vector3.ZERO)
		centre = Vector2(snappedf(p.x, STEP), snappedf(p.z, STEP))
		live = is_visible_in_tree() and not tiles.is_empty() and not _indoors(cam.global_position)   # hidden under the loading screen: the snow there was cut away for a ring nobody saw
		ring.visible = live
		for t in _bank_tiles:
			t.visible = _bank_near
		for t in _apron:
			t.visible = Quality.level() > 0
		ring.global_position = Vector3(centre.x, roundf(cam.global_position.y), centre.y)
	_globals(centre, live)
	_up += dt
	if not _dirty.is_empty() and _up >= 1.0 / 30.0:
		for layer in _dirty:
			tex.update_layer(chunks[layer].duplicate(), layer)
		_dirty.clear()
		_up = 0.0


func _indoors(p: Vector3) -> bool:
	if inn == null:
		return false
	var l := inn.to_local(p)
	return absf(l.x) < 4.2 and l.z > -3.3 and l.z < 3.3


# ---------------------------------------------------------------- the ground map, read back

## (height x mask, mask) of ground cell (i, j), from the finished tiles.
func _cell(i: int, j: int, layer := Vector2i.ZERO) -> Vector2:
	var key := Vector2i(floori(float(i) / GT), floori(float(j) / GT)) + layer
	if layer == Vector2i.ZERO:
		_field_tile(key)
	var t: Variant = tiles.get(key)
	if t == null:
		return Vector2.ZERO
	var c: Color = (t[0] as Image).get_pixel(posmod(i, GT), posmod(j, GT))
	return Vector2(c.r, c.g)


## The ground snow's top at world (x, z), bilinear like the shader's (NAN where there is none, or not yet rasterised),
## or that of a narrow drift lying on it.
func ground_at(x: float, z: float) -> float:
	var bank := _top(x, z, BANKS)
	if not is_nan(bank):
		return bank   # it lies on all the rest (bake_river_snow.py)
	var g := _top(x, z, Vector2i.ZERO)
	var d := _top(x, z, LAYER)
	return g if is_nan(d) else d if is_nan(g) else maxf(g, d)


func _top(x: float, z: float, layer: Vector2i) -> float:
	var cell := BANK_CELL if layer == BANKS else CELL
	var u := x / cell - 0.5
	var v := z / cell - 0.5
	var i := floori(u)
	var j := floori(v)
	var fu := u - i
	var fv := v - j
	var s := _cell(i, j, layer) * (1.0 - fu) * (1.0 - fv) + _cell(i + 1, j, layer) * fu * (1.0 - fv) + _cell(i, j + 1, layer) * (1.0 - fu) * fv + _cell(i + 1, j + 1, layer) * fu * fv
	return s.x / s.y if s.y >= 0.5 else NAN


## Is world point `p` (a foot's or a tyre's contact) on the ground snow, or in it?
func is_snow(p: Vector3) -> bool:
	var h := ground_at(p.x, p.z)
	return p.y - h < ON_SNOW and h - p.y < SUNK_MAX if not is_nan(h) else _thin(p)


## How far the snow's top is over `p`, a foot or a tyre standing on whatever is under it (0 on top, or where there is none).
func over(p: Vector3) -> float:
	var h := ground_at(p.x, p.z)
	return 0.0 if is_nan(h) or h - p.y >= SUNK_MAX else maxf(h - p.y, 0.0)


## The drive's snow running out over the first metres of the road (Look_drivejoin): too thin for the ground map, so it is
## told by where it lies, to the middle of its ragged edge (snow.gdshader `wear` has the same line). Prints and tyres mark
## it like the rest, and wear it through to the asphalt.
func _thin(p: Vector3) -> bool:
	if inn == null:
		return false
	var q := inn.to_local(p)
	var lat := absf(q.x - 3.0) - 1.35
	return absf(q.x - 3.0) < 3.2 and absf(q.y) < 0.2 and q.z >= 52.0 and q.z < 57.0 - 1.6 * exp(-lat * lat / 0.6)


# ---------------------------------------------------------------- stamping

## A footprint of `kind` (NpcPrints.PADS) at world (x, z), toe along `yaw`, mirrored by `side`, scaled by `sc` (across, along).
func stamp(kind: String, pads: Array, x: float, z: float, yaw: float, side := 1.0, sc := Vector2.ONE, extra := 0.0) -> void:
	var depth: float = DEPTH.get(kind, 0.05)   # `extra`: every pad that much deeper (a boot at the bottom of a post-hole)
	var c := cos(yaw)
	var s := sin(yaw)
	for p in pads:
		var dk: float = p[5] if p.size() > 5 else 1.0
		var lx: float = p[0] * side * sc.x
		var lz: float = p[1] * sc.y
		_dent(x + lx * c + lz * s, z - lx * s + lz * c, p[2] * sc.x, p[3] * sc.y, c, s, depth * dk + extra)
	_count(kind)


func _count(kind: String) -> void:
	if not _stamps.has(kind):
		_stamps[kind] = []
	_stamps[kind].append(clock)


## An elliptic dent (half-axes a across, b along, turned by cos/sin c, s) with a soft wall and a pushed-up rim.
func _dent(wx: float, wz: float, a: float, b: float, c: float, s: float, d: float) -> void:
	var tpm := RES / TILE
	var r := maxf(a, b) * 1.5
	var rim := RIM * d / 0.05
	for gz in range(floori((wz - r) * tpm), floori((wz + r) * tpm) + 1):
		var dz := (gz + 0.5) / tpm - wz
		for gx in range(floori((wx - r) * tpm), floori((wx + r) * tpm) + 1):
			var dx := (gx + 0.5) / tpm - wx
			var u := (dx * c - dz * s) / a
			var v := (dx * s + dz * c) / b
			var q := sqrt(u * u + v * v)
			if q >= 1.5:
				continue
			var nd: float
			if q < 0.7:
				nd = -d
			elif q < 1.0:
				nd = -d * (1.0 - smoothstep(0.7, 1.0, q))
			else:
				nd = rim * sin((q - 1.0) / 0.5 * PI)
			_write(gx, gz, nd)


## One tyre rolling from a to b (world x, z): a groove as wide as the tyre with tread bars pressed deeper across it, soft
## walls and a low rim of pushed-up snow either side. `s0` is how far along its track a lies, so the bars run on unbroken; `under`
## how deep the tyre already stands in the snow.
func press_tyre(a: Vector2, b: Vector2, s0: float, under := 0.0) -> void:
	var tpm := RES / TILE
	var ab := b - a
	var l2 := maxf(ab.length_squared(), 1e-8)
	var seg := sqrt(l2)
	var reach := TYRE_HALF + TYRE_WALL + TYRE_RIM_W
	var lo := a.min(b) - Vector2(reach, reach)
	var hi := a.max(b) + Vector2(reach, reach)
	for gz in range(floori(lo.y * tpm), floori(hi.y * tpm) + 1):
		var cz := (gz + 0.5) / tpm
		for gx in range(floori(lo.x * tpm), floori(hi.x * tpm) + 1):
			var c := Vector2((gx + 0.5) / tpm, cz)
			var t := clampf((c - a).dot(ab) / l2, 0.0, 1.0)
			var l := c.distance_to(a + ab * t)
			if l >= reach:
				continue
			var bar := smoothstep(0.18, 0.3, absf(fposmod((s0 + t * seg) / TREAD, 1.0) - 0.5))   # a lug pressed in deeper
			var nd := 0.0
			if l < TYRE_HALF + TYRE_WALL:
				nd = -(TYRE_DEPTH + under) * (0.82 + 0.18 * bar) * (1.0 - smoothstep(TYRE_HALF - 0.02, TYRE_HALF + TYRE_WALL, l))
			if l > TYRE_HALF + TYRE_WALL * 0.4:
				nd += TYRE_RIM * sin(PI * clampf((l - TYRE_HALF - TYRE_WALL * 0.4) / (TYRE_RIM_W + TYRE_WALL * 0.6), 0.0, 1.0))
			if nd != 0.0:
				_write(gx, gz, nd)
				deepest_tyre = minf(deepest_tyre, nd)
	_count("tyre")


## One ski gliding from a to b (world x, z): a shallow flat groove, a crisp edge either side.
func press_ski(a: Vector2, b: Vector2) -> void:
	var tpm := RES / TILE
	var ab := b - a
	var l2 := maxf(ab.length_squared(), 1e-8)
	var reach := 0.11
	var lo := a.min(b) - Vector2(reach, reach)
	var hi := a.max(b) + Vector2(reach, reach)
	for gz in range(floori(lo.y * tpm), floori(hi.y * tpm) + 1):
		for gx in range(floori(lo.x * tpm), floori(hi.x * tpm) + 1):
			var c := Vector2((gx + 0.5) / tpm, (gz + 0.5) / tpm)
			var l := c.distance_to(a + ab * clampf((c - a).dot(ab) / l2, 0.0, 1.0))
			if l < reach:
				_write(gx, gz, -0.04 * (1.0 - smoothstep(0.04, 0.075, l)) + 0.01 * sin(PI * clampf((l - 0.06) / 0.05, 0.0, 1.0)))
	_count("ski")


## The texel at global texel (gx, gz): [chunk, x, y, tile id].
func _texel(gx: int, gz: int) -> Array:
	var cx := posmod(gx, RES)
	var cz := posmod(gz, RES)
	return [(cz / CHUNK) * ROW + cx / CHUNK, cx % CHUNK, cz % CHUNK, posmod(floori(float(gx) / RES), 32) + posmod(floori(float(gz) / RES), 32) * 32]


## What the shader shows at that texel now (0 for another tile's texel or a filled-in one).
func _now(t: Array) -> float:
	var col: Color = chunks[t[0]].get_pixel(t[1], t[2])
	var sid := floorf(col.r)
	if absf(sid - t[3]) > 0.5:
		return 0.0
	return (col.r - sid - 0.5) * clampf(1.0 - (clock - col.g) / FILL, 0.0, 1.0)


func _write(gx: int, gz: int, nd: float) -> void:
	var cx := posmod(gx, RES)
	var cz := posmod(gz, RES)
	var layer := (cz / CHUNK) * ROW + cx / CHUNK
	var id := posmod(floori(float(gx) / RES), 32) + posmod(floori(float(gz) / RES), 32) * 32
	var img := chunks[layer]
	var col := img.get_pixel(cx % CHUNK, cz % CHUNK)
	var sid := floorf(col.r)
	var cur := 0.0 if absf(sid - id) > 0.5 else (col.r - sid - 0.5) * clampf(1.0 - (clock - col.g) / FILL, 0.0, 1.0)
	if nd < 0.0 and nd >= cur:
		return   # a dent only deepens
	if nd >= 0.0 and (cur < -0.0005 or nd <= cur):
		return   # a rim never fills a dent
	img.set_pixel(cx % CHUNK, cz % CHUNK, Color(id + 0.5 + nd, clock + ahead, 0.0))
	_dirty[layer] = true


static func is_deep(collider_name: String) -> bool:
	for p in DEEP:
		if collider_name.begins_with(p):
			return true
	return false


## How deep the keeper wades at world `p`, standing on the collider called `collider_name`: 1 up to WADE, 0 boot prints. All the
## drifts, and the snow nobody plowed along the driveway (DriveLane.undriven).
func wade(collider_name: String, p: Vector3) -> float:
	if is_deep(collider_name):
		return 1.0
	if inn == null or not (collider_name.begins_with("Yard_terrain") or collider_name.begins_with("Yard_berm")):
		return 0.0
	var q := inn.to_local(p)
	return DriveLane.undriven(q.x, q.z)


## Two octaves of crumble at world c: the walls and rims break up into clods, not a ruler line.
static func _crumb(c: Vector2) -> float:
	return (Drifts.g_noise(c.x * 4.0, c.y * 4.0) - 0.5) * 0.3 + (Drifts.g_noise(c.x * 14.0 + 7.0, c.y * 14.0 - 3.0) - 0.5) * 0.16


## Super deep snow: the shins dragging from a to b (world x, z), a channel `depth` deep with a crumbly wall and clods
## shoved up either side. Its own fill clock like any trail, so it drifts shut overnight. Going on from the last one, only what
## that had not reached yet is worked out (four fifths of it was done again every step).
func plough(a: Vector2, b: Vector2, depth := WADE_DRAG) -> void:
	var on := not _ploughed.is_empty() and Time.get_ticks_msec() - int(_ploughed[3]) < 1000 and absf(depth - float(_ploughed[2])) < 0.03 \
		and Geometry2D.get_closest_point_to_segment(a, _ploughed[0], _ploughed[1]).distance_to(a) < 0.05
	_carve(_channel.bind(a, b, depth, _ploughed[0] if on else Vector2.INF, _ploughed[1] if on else Vector2.INF))
	_ploughed = [a, b, depth, Time.get_ticks_msec()]


## [grid x, grid z, depth], texel by texel: read by nobody else while a worker fills it in.
static func _channel(a: Vector2, b: Vector2, depth: float, pa: Vector2, pb: Vector2) -> Array:
	var xs := PackedInt32Array()
	var zs := PackedInt32Array()
	var ds := PackedFloat32Array()
	var tpm := RES / TILE
	var ab := b - a
	var l2 := maxf(ab.length_squared(), 1e-8)
	var pab := pb - pa if pa.is_finite() else Vector2.ZERO
	var pl2 := maxf(pab.length_squared(), 1e-8)
	var full := WADE_HALF + WADE_WALL + WADE_RIM_W
	var reach := full * 1.15
	var lo := a.min(b) - Vector2(reach, reach)
	var hi := a.max(b) + Vector2(reach, reach)
	for gz in range(floori(lo.y * tpm), floori(hi.y * tpm) + 1):
		var cz := (gz + 0.5) / tpm
		for gx in range(floori(lo.x * tpm), floori(hi.x * tpm) + 1):
			var c := Vector2((gx + 0.5) / tpm, cz)
			var l := c.distance_to(a + ab * clampf((c - a).dot(ab) / l2, 0.0, 1.0))
			if l >= reach or pa.is_finite() and c.distance_to(pa + pab * clampf((c - pa).dot(pab) / pl2, 0.0, 1.0)) <= l + 0.001:
				continue
			l /= 1.0 + _crumb(c)
			if l >= full:
				continue
			var nd := 0.0
			if l < WADE_HALF + WADE_WALL:
				nd = -depth * (1.0 - smoothstep(WADE_HALF * 0.6, WADE_HALF + WADE_WALL, l))
			if l > WADE_HALF + WADE_WALL * 0.5:
				var clod := 0.55 + 0.9 * Drifts.g_noise(c.x * 9.0 - 5.0, c.y * 9.0 + 2.0)
				nd += WADE_RIM * minf(depth / WADE_DRAG, 1.0) * clod * sin(PI * clampf((l - WADE_HALF - WADE_WALL * 0.5) / (WADE_RIM_W + WADE_WALL * 0.5), 0.0, 1.0))
			if absf(nd) > 0.001:
				xs.append(gx)
				zs.append(gz)
				ds.append(nd)
	return [xs, zs, ds]


var _ploughed: Array = []        ## [from, to, depth, when] of the last channel
var _to_carve: Array = []        ## channels and post-holes for the worker: [what works it out, what to do once it is pressed in]
var _carving: Array = []         ## those it has now
var _carved: Array = []          ## and what it found for each
var _carver := -1
var _dig: Array[Callable] = []   ## a few texels each, still to be pressed in, and the boots on the post-holes' floors
const DIG_US := 400              ## a frame
const DIG_N := 48                ## texels at a time


## The noise in a channel's walls is 10 ms of work a step, a quarter of the frames walking in deep snow: a worker does it, and the
## frame only presses the depths in. Headless the checks read the snow right after, so there it is all done at once.
func _carve(shape: Callable, after := Callable()) -> void:
	_to_carve.append([shape, after])
	if DisplayServer.get_name() == "headless":
		_carve_next()
		_carve_done()
		for c in _dig:
			c.call()
		_dig.clear()


func _carve_next() -> void:
	_carving = _to_carve
	_to_carve = []
	_carved = []
	_carver = Job.start(_carve_run)


func _carve_run() -> void:
	for c in _carving:
		_carved.append(c[0].call())


func _carve_done() -> void:
	Job.finish(_carver)
	_carver = -1
	for k in _carving.size():
		for i in range(0, _carved[k][0].size(), DIG_N):
			_dig.append(_press.bind(_carved[k], i))
		if _carving[k][1].is_valid():
			_dig.append(_carving[k][1])
	_carving = []


func _press(t: Array, from: int) -> void:
	for i in range(from, mini(from + DIG_N, t[0].size())):
		_write(t[0][i], t[1][i], t[2][i])


func _dig_some() -> void:
	var t0 := Time.get_ticks_usec()
	var i := 0
	while i < _dig.size() and (Time.get_ticks_usec() - t0 < DIG_US or _dig.size() - i > 120):   # never far behind
		_dig[i].call()
		i += 1
	_dig = _dig.slice(i)


## Super deep snow: one leg's post-hole at world (x, z), toe along `yaw` (NpcPrints' convention): an oval shaft `depth` deep with
## steep crumbly walls, the boot's sole and lugs pressed into its floor, and clods heaped round the mouth, most where the shin
## pushed forward.
func posthole(x: float, z: float, yaw: float, side := 1.0, depth := WADE, kind := "keeper", sc := Vector2.ONE) -> void:
	_carve(_shaft.bind(x, z, yaw, depth, sc), stamp.bind(kind, NpcPrints.PADS[kind], x, z, yaw, side, sc, depth))   # then the boot on the floor of the hole


static func _shaft(x: float, z: float, yaw: float, depth: float, sc: Vector2) -> Array:
	var xs := PackedInt32Array()
	var zs := PackedInt32Array()
	var ds := PackedFloat32Array()
	var tpm := RES / TILE
	var c := cos(yaw)
	var s := sin(yaw)
	var a := 0.15 * sc.x   # across
	var b := 0.24 * sc.y   # along
	var reach := (b + 0.2) * 1.2
	for gz in range(floori((z - reach) * tpm), floori((z + reach) * tpm) + 1):
		var dz := (gz + 0.5) / tpm - z
		for gx in range(floori((x - reach) * tpm), floori((x + reach) * tpm) + 1):
			var dx := (gx + 0.5) / tpm - x
			var w := Vector2(x + dx, z + dz)
			var u := (dx * c - dz * s) / a
			var v := (dx * s + dz * c) / b   # toe toward -v
			var q := sqrt(u * u + v * v) / (1.0 + _crumb(w))
			var nd := 0.0
			if q < 1.0:
				nd = -depth * (1.0 - smoothstep(0.55, 1.0, q))
			elif q < 2.0:
				var fwd := 1.0 + 0.8 * clampf(-v / maxf(q, 0.01), 0.0, 1.0)   # the shin shoves the snow ahead of it
				var clod := 0.5 + Drifts.g_noise(w.x * 10.0 + 1.0, w.y * 10.0 - 4.0)
				nd = 0.2 * minf(depth, WADE) * fwd * clod * sin(PI * (q - 1.0))
			if nd != 0.0:
				xs.append(gx)
				zs.append(gz)
				ds.append(nd)
	return [xs, zs, ds]


## The trail depth at world (x, z), nearest texel.
func depth_at(x: float, z: float) -> float:
	var tpm := RES / TILE
	return _now(_texel(floori(x * tpm), floori(z * tpm)))


## Shovelled: the trails in world x0..x1, z0..z1 are gone.
func clear_rect(x0: float, x1: float, z0: float, z1: float) -> void:
	_ploughed = []
	var tpm := RES / TILE
	for gz in range(floori(z0 * tpm), floori(z1 * tpm) + 1):
		for gx in range(floori(x0 * tpm), floori(x1 * tpm) + 1):
			var t := _texel(gx, gz)
			if _now(t) != 0.0:
				chunks[t[0]].set_pixel(t[1], t[2], EMPTY)
				_dirty[t[0]] = true


## One shovel bite (PorchSnow.carve): the trails go where the blade took all the snow (the inner 70% of its ellipse,
## half-length `l` along `fwd`, half-width `w` across). Where it only thinned the snow, the dent shrinks with it (mode 3).
func clear_bite(at: Vector3, fwd: Vector3, l: float, w: float) -> void:
	var tpm := RES / TILE
	var f := Vector2(fwd.x, fwd.z).normalized()
	for gz in range(floori((at.z - w) * tpm), floori((at.z + w) * tpm) + 1):
		for gx in range(floori((at.x - w) * tpm), floori((at.x + w) * tpm) + 1):
			var d := Vector2((gx + 0.5) / tpm - at.x, (gz + 0.5) / tpm - at.z)
			var a := d.dot(f) / l
			var b := (d.x * -f.y + d.y * f.x) / w
			if a * a + b * b >= 0.7:
				continue
			var t := _texel(gx, gz)
			if _now(t) != 0.0:
				chunks[t[0]].set_pixel(t[1], t[2], EMPTY)
				_dirty[t[0]] = true


## Prints of `kind` not yet filled in.
func live_count(kind: String) -> int:
	var times: Array = _stamps.get(kind, [])
	while not times.is_empty() and clock - float(times[0]) >= FILL:
		times.pop_front()
	return times.size()


## --check: the ground map matches the terrain collider and knows snow from air, a print dents with a rim, a rim does not
## fill it, it fills in with the snow clock, a shovel clears it, and a tyre presses a treaded groove with a rim. "" or why.
func check(at: Vector3) -> String:
	flush()
	if tiles.is_empty():
		return "no ground snow reached the ground map"
	if _apron.size() != 8 or FAR != HALF * 3.0 or FAR + AHEAD > (WIN - 1) / 2.0 * GT * CELL:
		return "the denting snow has no apron out to %.0f m, or it reaches past the ground map's window: tracks pop up 8 m ahead" % FAR
	var x := (floorf(at.x / CELL) + 0.5) * CELL   # a ground cell centre
	var z := (floorf(at.z / CELL) + 0.5) * CELL
	var h := ground_at(x, z)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 10, z), Vector3(x, -5, z)))
	if is_nan(h) or hit.is_empty() or not String(hit.collider.name).begins_with("Yard_terrain") or absf(hit.position.y - h) > 0.03:
		return "ground map %.3f at (%.2f, %.2f), terrain collider %s" % [h, x, z, "none" if hit.is_empty() else "%s %.3f" % [hit.collider.name, hit.position.y]]
	if not is_snow(hit.position) or is_snow(hit.position + Vector3(0, 0.2, 0)) or over(hit.position - Vector3(0, 0.2, 0)) < 0.17:
		return "the yard's snow at %s read as %s, 20 cm over it as %s" % [hit.position, is_snow(hit.position), is_snow(hit.position + Vector3(0, 0.2, 0))]
	var saved := clock
	var before := live_count("boot")
	stamp("boot", NpcPrints.PADS.boot, at.x, at.z, 0.0)
	var heel := depth_at(at.x, at.z + 0.115)   # the heel pad sits .115 behind the centre (toe toward -z)
	var rim := depth_at(at.x + 0.108 * 1.2, at.z - 0.085)
	if heel > -0.04 or rim <= 0.0 or live_count("boot") != before + 1:
		return "a boot print pressed %.3f with a rim of %.3f" % [heel, rim]
	_write(floori(at.x * RES / TILE), floori((at.z + 0.115) * RES / TILE), 0.01)
	if depth_at(at.x, at.z + 0.115) > -0.04:
		return "a rim filled a dent"
	clock += FILL * 0.5
	var half := depth_at(at.x, at.z + 0.115)
	clock += FILL
	var gone := depth_at(at.x, at.z + 0.115)
	clock = saved
	if absf(half - heel * 0.5) > 0.004 or gone != 0.0:
		return "a print did not fill in with the snow clock (%.3f at half, %.3f after)" % [half, gone]
	stamp("boot", NpcPrints.PADS.boot, at.x, at.z, 0.0)   # a shovel bite over the heel takes the heel, not the toe
	clear_bite(Vector3(at.x, 0, at.z + 0.115), Vector3.RIGHT, 0.1, 0.1)
	if depth_at(at.x, at.z + 0.115) != 0.0 or depth_at(at.x, at.z - 0.085) > -0.04:
		return "a shovel bite over the heel left %.3f there and %.3f at the toe" % [depth_at(at.x, at.z + 0.115), depth_at(at.x, at.z - 0.085)]
	_stamps["boot"].pop_back()
	clear_rect(at.x - 0.3, at.x + 0.3, at.z - 0.3, at.z + 0.3)
	if depth_at(at.x, at.z + 0.115) != 0.0:
		return "the shovel left the print"
	_stamps["boot"].pop_back()
	var deep0 := deepest_tyre
	var tx := at.x + 1.0
	press_tyre(Vector2(tx, at.z - 0.5), Vector2(tx, at.z + 0.5), 0.0)
	var floor_d := depth_at(tx, at.z)
	var rim_t := depth_at(tx + TYRE_HALF + TYRE_WALL * 0.4 + (TYRE_RIM_W + TYRE_WALL * 0.6) * 0.5, at.z)
	clear_rect(tx - 0.4, tx + 0.4, at.z - 0.8, at.z + 0.8)
	_stamps["tyre"].pop_back()
	deepest_tyre = deep0
	if floor_d > -TYRE_DEPTH * 0.78 or rim_t < TYRE_RIM * 0.8:   # the floor between the tread bars is .82 of the depth
		return "a tyre pressed a groove %.3f deep with a rim of %.3f" % [floor_d, rim_t]
	var cells := 0
	for key in tiles:
		var fa := (tiles[key][0] as Image).get_data().to_float32_array()
		for k in range(1, fa.size(), 2):
			cells += 1 if fa[k] > 0.5 else 0
	print("snow trails ok: ground map %d tiles (%d cells of snow), ring %d verts, a print %.3f deep, rim %.3f, a tyre %.3f" % [tiles.size(), cells, (ring.get_child(0).mesh.subdivide_width + 1) * TILES + 1, heel, rim, floor_d])
	return ""
