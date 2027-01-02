class_name World
extends Node
## The seamless world (docs/WORLD_DESIGN.md): the mountain inn scene is the root and never leaves; the car, the keeper, the
## HUD and the sky are its own. The mountain road and the town street are zones streamed in beside it, in the inn's own space:
## the road model is built there (build_road.py), and the street goes where the road's `TownAt` empty says. Zones load on a
## worker thread (`ResourceLoader.load_threaded_request`, then the scene is instanced off the main thread too), so driving
## from the inn to town never fades or stops. `GameState.travel` is only for the title and sleeping now.
## The town loads once, in the inn's first seconds (the loading screen waits for `settled()`), and then stays in the tree:
## hidden with its scripts off until the car is past TOWN_LOAD, hidden again back before TOWN_DROP. Its static colliders
## are in physics the whole time. Streaming it in on the road (adding ~1,800 bodies, building townsfolk) was the hitch
## on the way into town.
## Flags after `--`: `--road` starts in the car at the road's first bay; `--check` with `--inn`, `--road` or `--world` drives
## the autopilot to the town's bay (with `--village`: down the lane from the lookout to the far village instead) (see README.md, "Checks").

const ROAD := "res://scenes/mountain_road.tscn"
const TOWN := "res://scenes/town.tscn"   ## Maplewood Falls (town.gd)
const TOWN_LOAD := 0.55        ## the town shows when the car is this far along the road...
const TOWN_DROP := 0.25        ## ...and is hidden again when it is back before this (by the inn)
const SOLID := preload("res://scripts/static_collision.gd")
const RoadScript := preload("res://scripts/mountain_road.gd")
const STRIP := ["Car", "Player", "HUD", "WorldEnvironment", "Sun"]   ## a zone's own copies of what the world root has
const PIECE := 6               ## a zone is added back in branches of about this many nodes...
const FEED_US := 4000          ## ...for up to this long each frame
const FADE_IN := 0.5          ## a zone (and each town piece) fades in over this many seconds, never pops in
const REVEAL := 250           ## the town shows about this many meshes a frame
const HITCH_BUDGET_MS := 60.0  ## --world --check: no frame while driving may take longer than this
const CHECK_SECONDS := 120.0
const ROAD_HALF := 3.4         ## the car's centre stays this close to the road's centreline
const LOOK_AHEAD := 7.0
const DRIVE_X := 3.0           ## the inn's driveway centre (mountain_inn.gd, build_inn_yard.py DX)

var args := OS.get_cmdline_user_args()
var road: Node3D = null        ## mountain_road.gd once streamed in
var town: Node3D = null        ## town.gd (Maplewood Falls) while it shows
var car: VehicleBody3D
var player: CharacterBody3D
var _pending := {}             ## path -> "loading" | "instancing" while a zone streams in
static var _built := {}        ## path -> the instanced zone, waiting to be added on the main thread
static var _tasks := {}        ## path -> the Job instancing it; shared, as the loading screen starts them before there is a World (build_ahead)
static var _in := {}           ## path -> true once a World has the zone: nothing more to build ahead
var _pieces: Array = []        ## [parent, child] still to add back to the town, a few a frame
var _town_in: Node3D = null    ## the town while its pieces go in (hidden)
var _road_pieces: Array = []   ## the same for the road, fed before the town's
var _road_in: Node3D = null    ## the road while its pieces go in; `road` once it is whole
var _fed_total := {}           ## pieces at the start of each zone's feed, for load_progress
var _resident: Node3D = null   ## the town once all its pieces are in: hidden, or shown as `town`
var keep_town := false         ## tools/qa_town.gd: never hidden, though the car stays by the inn
var _prefetched := false   ## the town was asked for, by the inn
var _fading: Array = []        ## [geometry instances, start ms] fading in
var _asleep: Array = []        ## [part of the town, its own process mode]: all of them, each switched off by itself while the town is hidden
var _wake: Array = []          ## [part of the town, its own process mode] still asleep: all of it waking at once was a 75 to 150 ms physics step
var _woke := 0
var woken := ""                ## the last part to wake (tools/hitch_log.gd)
var _shown := false            ## all of the town has been drawn since the game started
var _reveal: Array = []        ## [part of the town, its geometry count] still to show, a few a frame (_show_town)
var _town_parts: Array = []    ## the town's parts as _parts lists them, found once while it loads hidden

# autopilot (checks and road shots): the whole way from where the car starts to the town's bay
var path: Array[Vector3] = []
var path_s: Array[float] = []
var autopilot := false
var _lat0 := 0.0
var _lat1 := 0.0
var _near := 0
var _t := 0.0
var _worst_lat := 0.0
var _worst_lat_at := 0.0
var _worst_up := 1.0
var _worst_ms := 0.0
var _worst_at := ""
var _top := 0.0
var _last_us := 0
var _scene: Node
var _ask := 0.0   ## s until it looks again how far along you are
var _done := false
var _parked_at := Vector3.ZERO   ## where _park_at_end left the car
var _drive_from := 0.0
var _drive_s := 0.0           ## --inn: where the driveway (and its bend) ends along the autopilot's path
var _lane_s := INF            ## --village: where the lane starts along the autopilot's path (slow down the hairpins from there)


func _init(car_: VehicleBody3D, player_: CharacterBody3D) -> void:
	name = "World"
	car = car_
	player = player_


func _ready() -> void:
	_scene = get_tree().current_scene
	if "--check" in args and not CheckRun.unknown().is_empty():
		push_error("CHECK FAILED: --only takes %s here; not %s" % [", ".join(CheckRun.names()), CheckRun.unknown()])
		get_tree().quit(1)
		return
	CarRadio.warm()
	if "--loading-art" in args or "--loading-art-test" in args:   # tools/loading_art.gd: the loading screen's picture of the valley
		add_child(load("res://tools/loading_art.gd").new())
	if "--hitch-log" in args or "--hitch-bisect" in args or "--hitch-ab" in args:   # tools/hitch_log.gd: every slow frame on the drive, in real time; what each script costs in town
		add_child(load("res://tools/gpu_ab.gd" if OS.has_environment("QA_GPU_AB") else "res://tools/hitch_log.gd").new())
	if "--road" in args:   # the road is needed right away: the car starts on it
		_add_zone(ROAD, (load(ROAD) as PackedScene).instantiate())
		var a: Vector3 = road.tangent(road.path_s[0] + 9.0)
		car.global_transform = Transform3D(Basis.looking_at(a), road.park_start + Vector3.UP * 0.35)
		player.global_position = road.park_start - a.cross(Vector3.UP) * 2.6 + a * 2.5 + Vector3.UP * 0.1
		player.look_at_from_position(player.global_position, Vector3(car.global_position.x, player.global_position.y, car.global_position.z), Vector3.UP)
	else:
		_stream(ROAD)
	if ("--check" in args and "--title" not in args) or ("--shots" in args or "--cockpit-shots" in args or "--patch-shots" in args or "--qa-blizzard" in args) and "--road" in args:
		_start_autopilot.call_deferred()


func _exit_tree() -> void:
	_in.clear()
	if car:   # the title's (title_drone.gd) leaves what is still being built to the inn's World
		stop()


## End the zones still being built (loading_screen.gd calls it too: quitting before there is a World).
static func stop() -> void:
	for t in _tasks.values():   # quitting while a zone is still being built on a worker thread crashed on exit
		Job.finish(t)
	_tasks.clear()
	for z in _built.values():
		z.free()
	_built.clear()


## Under the loading screen, each frame: build the road and then the town on a worker thread as soon as they are read
## (GameState.load_ahead), beside the inn's own build. Waiting for the inn to be whole first took 6 s longer.
## True once there is nothing left to build. The menu calls it too, so a player who waits a moment finds them ready.
static var _packed := {}   ## path -> the zone's file, kept: it is built twice when the menu's drone has taken the first (GameState._build_ahead)
static func build_ahead() -> bool:
	for p in [ROAD, TOWN]:
		if _in.has(p):   # its file stays loaded: the whole road was built a second time here, for nobody, while the town went in
			continue
		if _tasks.has(p):
			if not Job.done(_tasks[p]):
				return false   # one at a time
		elif _built.has(p):   # the title's World left it ready
			continue
		elif _packed.has(p) or ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_LOADED:
			_tasks[p] = Job.start(func():
				if not _packed.has(p):
					_packed[p] = ResourceLoader.load_threaded_get(p)   # here: on the main thread it held a frame for 0.4 s
				_instance_on_thread(p, _packed[p]))
			return false
		else:
			return false
	return true


## Ask for a zone on a worker thread; _process adds it when it is ready.
func _stream(p: String) -> void:
	if _pending.has(p) or (p == ROAD and (road or _road_in)) or (p == TOWN and (_town_in or _resident)):
		return
	if _tasks.has(p):   # under way already (build_ahead)
		_pending[p] = "instancing"
		return
	if _built.has(p):   # the title's World left it ready
		_pending[p] = "ready"
		return
	_pending[p] = "loading"
	var _whole: Resource = load(p) if DisplayServer.get_name() == "headless" else null   # the headless renderer crashes when two threads make meshes at once, so a check loads the zone here first
	# The town on one thread under the loading screen: on all of them Godot makes a 512 MB upload buffer for each, and that stops every
	# program's drawing for up to 0.25 s, the curtain's too (curtain.gd, splash.gd _make_buffers).
	if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:   # not asked for already (GameState.load_ahead)
		ResourceLoader.load_threaded_request(p, "PackedScene", not (p == TOWN and LoadingScreen.covering))


static func _instance_on_thread(p: String, packed: PackedScene) -> void:
	var z := packed.instantiate()   # not in the tree yet, so this is safe off the main thread
	for n in STRIP:
		var c := z.get_node_or_null(n)
		if c:
			z.remove_child(c)
			c.free()
	if z.has_method("prepare_zone"):
		z.prepare_zone()
	if OS.is_debug_build():
		Job.check_queue(z)
	for n in z.find_children("*", "Node3D", true, false):   # the colliders too, the slow part of a zone's _ready
		if n.get_script() == SOLID or (n.get_script() and n.get_script().get_base_script() == SOLID):   # shop.gd too
			SOLID.build(n)
			n.prebuilt = true
	if SOLID.misses:
		print("world: %d collider shapes so far were not in data/colliders.res and were read back from the GPU (a stall): rebake it (static_collision.gd)" % SOLID.misses)
	SOLID.slice(z)
	if p == ROAD:   # the same for the road: adding it whole was a 370 ms frame under the loading screen
		z.set("fed_later", true)
		var road_pieces: Array = []
		_split(z, road_pieces)
		z.set_meta("pieces", road_pieces)
	if p == TOWN:   # added a few pieces a frame (_feed): the whole street at once was a 140 ms hitch
		var pieces: Array = []
		_split(z, pieces)
		z.set_meta("pieces", pieces)
	_built[p] = z


## Detach `node`'s branch into pieces of about PIECE nodes, parents before children, so _feed can add them back over frames.
## Only plain nodes (and prebuilt colliders) are taken apart: a scripted node may read its children in _ready.
static func _split(node: Node, out: Array) -> void:
	for c in node.get_children():
		out.append([node, c, c.owner])
		c.owner = null   # back in _feed: owners must be ancestors when a node is added
		node.remove_child(c)
		var plain: bool = c.get_script() == null or c.get_script() == SOLID
		if plain and (c.find_children("*", "", true, false).size() > PIECE or c.has_meta("slices") or c.find_children("*", "StaticBody3D", true, false).any(func(b): return b.has_meta("slices"))):
			_split(c, out)


## Add detached pieces back (to the hidden town) until this frame's budget is spent.
func _feed() -> void:
	var t0 := Time.get_ticks_usec()
	var for_road := not _road_pieces.is_empty()
	var q: Array = _road_pieces if for_road else _pieces
	while not q.is_empty() and Time.get_ticks_usec() - t0 < LoadingScreen.budget(FEED_US):
		var pc: Array = q.pop_front()
		for b in pc[1].find_children("*", "StaticBody3D", true, false) + ([pc[1]] if pc[1] is StaticBody3D else []):
			b.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE   # in physics now, though the town's scripts are off: they never move
		pc[0].add_child(pc[1])
		pc[1].owner = pc[2]
	if for_road:
		if _road_pieces.is_empty():
			road = _road_in
			_road_in = null
			road.finish_zone()
			road.process_mode = Node.PROCESS_MODE_INHERIT
			# no _fade_in: it is under the loading screen, and turning 2,800 meshes see-through drew 300 ms frames
			print("world: the road is all in at %.1f s" % (Time.get_ticks_msec() / 1000.0))
		return
	if _pieces.is_empty():
		for b in _town_in.find_children("*", "StaticBody3D", true, false):   # the ones scripts made in _ready too: joining when the town shows was a 30 ms physics frame
			b.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
		_town_in.reflect()
		if not "--no-batch" in OS.get_cmdline_user_args():
			var b := StaticBatch.new()
			add_child(b)
			while not _town_in.get_node("Life").homes.built:   # it colours the houses first, or their merged pieces go straight back
				await get_tree().process_frame
			await b.start_town(_town_in, LoadingScreen.budget(12000 if LoadingScreen.covering else 4000))
		PerfTune.fade_lamps(_town_in, 60.0)   # it came after PerfTune had been round: 263 lamps lit the whole town at once, 0.5 ms for the ones past 90 m
		_town_in.add_child(TownInsides.new(road))
		for c in _town_in.get_children():
			if c.process_mode != Node.PROCESS_MODE_DISABLED:
				_asleep.append([c, c.process_mode])
				c.process_mode = Node.PROCESS_MODE_DISABLED
		_resident = _town_in   # only now: nothing shows the town half merged
		_town_in = null
		_parts(_resident, _town_parts)
		print("world: the town is all in (hidden) at %.1f s" % (Time.get_ticks_msec() / 1000.0))


## The town's visible parts, a big plain branch (the buildings, the woods) split into its children: [node, geometry count].
func _parts(n: Node, out: Array) -> void:
	for c in n.get_children():
		if not c is Node3D or not c.visible:
			continue
		var g: int = c.find_children("*", "GeometryInstance3D", true, false).size() + (1 if c is GeometryInstance3D else 0)
		if g > REVEAL and not c.has_meta("batched") and c.get_script() == null and c.get_child_count() > 1:
			_parts(c, out)
		elif g > 0:
			out.append([c, g])


## Show the hidden parts until about REVEAL meshes have gone in this frame.
func _reveal_step() -> void:
	var n := 0
	# the first time each part brings shaders the graphics card has not had yet: a few a frame while you drive (four seconds, 270 m off)
	while not _reveal.is_empty() and n < (REVEAL if _shown or not car or not car.driving else 1):
		var r: Array = _reveal.pop_front()
		if is_instance_valid(r[0]):
			r[0].set_deferred("visible", true)   # at the end of the frame: anything with particles waits for the render thread to be done as it shows
			_fade_in(r[0])
			n += r[1]
	_shown = _shown or _reveal.is_empty()


## How far settled() has got, 0..1, for the loading screen's lights: the road fed in, the town loaded and fed in, then its
## snow read and its townsfolk warmed.
func load_progress() -> float:
	if not _town_first():
		return 1.0 if road else (1.0 - _road_pieces.size() / float(_fed_total[ROAD]) if _road_in else 0.0)
	var p := 0.0
	if road:
		p += 0.3
	elif _road_in:
		p += 0.3 * (1.0 - _road_pieces.size() / float(_fed_total[ROAD]))
	if _resident:
		p += 0.5
	elif _town_in:
		p += 0.1 + 0.4 * (1.0 - _pieces.size() / float(_fed_total[TOWN]))
	if _resident and (SnowTrails.inst == null or SnowTrails.inst.gathered()):
		p += 0.1
	if _resident and _resident.get_node("Life").warmed:
		p += 0.1
	return p


## The road is in, the town is loaded (hidden), its snow surfaces are read for the ground map and its townsfolk's bodies
## are built: nothing is left that stalls the main thread. The loading screen waits for this, but for the town only if it will be
## seen at once (`_town_first`): the rest goes in unseen, a little a frame, while the keeper is in the inn. It held the screen up for 3 s.
func settled(all := true) -> bool:
	if SnowTrails.inst:
		SnowTrails.inst.rush = true   # asked only while the loading screen waits; it stops asking once settled
	var done: bool = road != null and (SnowTrails.inst == null or SnowTrails.inst.gathered()) and Guest.warmed
	if all or _town_first():
		done = done and _resident != null and _resident.get_node("Life").warmed
	if done and SnowTrails.inst:
		SnowTrails.inst.rush = false
	return done


func _town_first() -> bool:
	return GameState.arriving or _town_wanted()


## Past TOWN_LOAD: the resident town shows and its scripts run; back before TOWN_DROP it hides and stops again.
## It shows a few parts a frame, each fading in: all of it at once was a 40-70 ms frame (the renderer pairing every mesh).
func _show_town(on: bool) -> void:
	if on == (town != null):
		return
	_wake.clear()
	for r in _reveal:   # hidden again before it had all shown
		r[0].visible = true
	_reveal.clear()
	if on:
		_reveal = _town_parts.filter(func(r): return is_instance_valid(r[0]) and r[0].visible)
		for r in _reveal:
			r[0].visible = false
		_wake = _asleep.filter(func(r): return is_instance_valid(r[0]) and r[0].process_mode == Node.PROCESS_MODE_DISABLED)
	_resident.visible = on
	_resident.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	town = _resident if on else null
	print("world: the town %s at %.1f s" % ["shows" if on else "hides", Time.get_ticks_msec() / 1000.0])


func _add_zone(p: String, z: Node3D) -> void:
	if car:   # not the menu's: the game wants one of its own
		_in[p] = true
	z.set("zone", true)   # mountain_road.gd / main.gd: no sky, car, keeper or checks of their own
	if p == TOWN:
		z.transform = road.town_at
		z.visible = false   # shown past TOWN_LOAD (_show_town)
		z.process_mode = Node.PROCESS_MODE_DISABLED
		_town_in = z
		_pieces = z.get_meta("pieces")
		_fed_total[TOWN] = maxi(1, _pieces.size())
	elif z.has_meta("pieces"):   # fed in pieces (_feed); `road` once it is whole
		z.process_mode = Node.PROCESS_MODE_DISABLED
		if LoadingScreen.covering:   # this node is no Node3D, so hiding the inn scene does not hide its zones: the road's peaks popped up in the loading view
			z.visible = false   # LoadingScreen._reveal shows it
		_road_in = z
		_road_pieces = z.get_meta("pieces")
		_fed_total[ROAD] = maxi(1, _road_pieces.size())
	else:
		road = z
	var t0 := Time.get_ticks_usec()
	add_child(z)
	if p == ROAD and road and "--road" not in args:   # --road starts on it: nothing to fade (fed in pieces: faded once whole)
		_fade_in(z)
	_pending.erase(p)
	print("world: %s streamed in at %.1f s (%.0f ms on the main thread)" % [z.name, Time.get_ticks_msec() / 1000.0, (Time.get_ticks_usec() - t0) / 1000.0])


## Kevin: no pop-in. Everything under `n` starts see-through and turns solid over FADE_IN (_process).
func _fade_in(n: Node) -> void:
	var g: Array = n.find_children("*", "GeometryInstance3D", true, false)
	if n is GeometryInstance3D:
		g.append(n)
	for m in g:
		m.transparency = 1.0
	_fading.append([g, Time.get_ticks_msec()])


func _fade_step() -> void:
	var now := Time.get_ticks_msec()
	for i in range(_fading.size() - 1, -1, -1):
		var a := clampf((now - _fading[i][1]) / (FADE_IN * 1000.0), 0.0, 1.0)
		for m in _fading[i][0]:
			if is_instance_valid(m):
				m.transparency = 1.0 - a
		if a >= 1.0:
			_fading.remove_at(i)


## Past TOWN_LOAD, or a QA run that keeps it: the prepared town goes into the tree (fed in pieces, _feed).
func _town_wanted() -> bool:
	return keep_town or LookoutTower.up or Zipline.riding or (road != null and _along() > TOWN_LOAD)   # up the lookout tower: the town is in view


## How far toward town the car or the keeper is, whichever is further: they come up from the station without it (arrival.gd, taxi.gd).
func _along() -> float:
	if car == null:
		return 1.0   # no car on the title
	return maxf(road.progress(car.global_position), road.progress(player.global_position))


## The town hides (check_town_life.gd): it stays loaded, only out of sight and still.
func _drop_zone(p: String) -> void:
	if p == TOWN and town:
		_show_town(false)


func _process(_dt: float) -> void:
	if "--hour" in args:   # dev: drive at a chosen sky hour (17.5 = golden hour, 20 = 8 PM, 24 = midnight); held every frame, a scene's exit resets it
		NightClock.hold = float(args[args.find("--hour") + 1])
	var now := Time.get_ticks_usec()
	if _last_us and autopilot:
		var ms := (now - _last_us) / 1000.0
		if ms > _worst_ms:
			_worst_ms = ms
			_worst_at = "%.0f m along" % (path_s[_near] if path_s.size() else 0.0)
	_last_us = now
	if "--hour" in args:   # e.g. `-- --road --shots <dir> --hour 15`: the sky held at that hour (NightClock.sky_hour, 20 is 8 PM)
		NightClock.hold = float(args[args.find("--hour") + 1])
	if SnowTrails.inst:
		SnowTrails.inst.hold = not _pending.is_empty()   # reading a mesh back waits for every upload still under way: 200-300 ms while the town loads
	if not _road_pieces.is_empty() or not _pieces.is_empty():
		_feed()
	if not _reveal.is_empty():
		_reveal_step()
	if not _wake.is_empty() and Engine.get_physics_frames() != _woke:   # one part a physics step
		_woke = Engine.get_physics_frames()
		var r: Array = _wake.pop_front()
		if is_instance_valid(r[0]):
			r[0].process_mode = r[1]
			woken = r[0].name
	elif town == null and _resident:   # hidden again: back to sleep one by one, for the next time
		for r in _asleep:
			if is_instance_valid(r[0]) and r[0].process_mode != Node.PROCESS_MODE_DISABLED:
				r[0].process_mode = Node.PROCESS_MODE_DISABLED
				break
	_fade_step()
	for p in _pending.keys():
		if _pending[p] == "loading" and _tasks.has(p):   # build_ahead took it first
			_pending[p] = "instancing"
		elif _pending[p] == "loading" and ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_LOADED:
			_pending[p] = "instancing"
			var packed := ResourceLoader.load_threaded_get(p) as PackedScene
			_tasks[p] = Job.start(_instance_on_thread.bind(p, packed))
		elif _pending[p] == "instancing" and Job.done(_tasks[p]):
			Job.finish(_tasks.get(p))
			_tasks.erase(p)
			_pending[p] = "ready"
		elif _pending[p] == "ready" and (p == ROAD or road):   # the town goes where the whole road says
			_add_zone(p, _built[p])
			_built.erase(p)
			break   # one zone a frame
	if (road or _road_in) and not _prefetched:   # the town loads once, right away by the inn (under the loading screen)...
		_prefetched = true
		_stream(TOWN)
	elif road:   # ...it shows past about half the road and hides back by the inn
		_ask -= _dt
		if _resident and _ask <= 0.0:   # it goes through the whole road twice, 0.1 to 0.25 ms
			_ask = 0.2
			var f := _along()
			if town == null and f > TOWN_DROP:   # on the way there: its people built before they are wanted (12 ms each), its own scripts still being off
				Guest.make_ahead(_resident.get_node("Life")._looks)
				_resident.get_node("Life").routes_ahead()
			if _town_wanted() and town == null:
				_show_town(true)
			elif f < TOWN_DROP and town and not keep_town and not LookoutTower.up and not Zipline.riding:   # the binoculars keep it shown
				_show_town(false)


# ------------------------------------------------------------ the autopilot (checks, road shots): pure pursuit, only W/S/A/D

func _start_autopilot() -> void:
	while road == null:
		await get_tree().process_frame
	var from_inn := "--road" not in args
	if from_inn:   # the inn's driveway, from the wagon's bay to where the road starts
		for z in range(14, 52, 2):   # round the bend (driveway.gd)
			path.append(Vector3(Driveway.cx(z), 0, z))
	var village := "--village" in args   # down the lane from the lookout to the far village instead (build_road.py, the lane down)
	var up_pass := "--pass" in args      # up the pass road's switchbacks to the saddle instead (build_road.py, the high pass)
	var branch: Array = road.lane_path if village else (road.pass_path if up_pass else [])
	var fork: int = road.path.size()
	if not branch.is_empty():
		var best := INF
		for k in road.path.size():
			var d: float = road.path[k].distance_to(branch[0])
			if d < best:
				best = d
				fork = k
	for q in road.path.slice(0, fork):
		path.append(q)
	if not from_inn:
		path = path.slice(3)
	if not branch.is_empty():
		_lane_s = path.size()   # an index until path_s is filled below
		path.append_array(branch.slice(2))
	else:
		var t: Vector3 = road.tangent(road.path_s[-1])
		for x in range(1, 10):   # on into the street, to the bay at its middle (main.gd BAYS, x 0)
			path.append(road.path[-1] + t * x * 2.0)
	var s := 0.0
	for i in path.size():
		if i > 0:
			s += Vector2(path[i].x - path[i - 1].x, path[i].z - path[i - 1].z).length()
		path_s.append(s)
	if from_inn:
		_drive_s = path_s[range(14, 52, 2).size() - 1]
	if not branch.is_empty():
		_lane_s = path_s[int(_lane_s)] - (60.0 if up_pass else 25.0)   # the pass turns off at full road speed: brake well before
	_lat0 = _lateral(car.global_position, 0)
	var bay: Vector3 = road.town_at * Vector3(0, 0, 2.25)
	_lat1 = 0.0 if not branch.is_empty() else _lateral(bay, path.size() - 1)
	if "--check" in args and from_inn and branch.is_empty() and CheckRun.wants("inn"):   # out in the yard, before the drive
		var bad = await load("res://scripts/check_snowballs.gd").new().run(self, player, get_parent().get_node("Inn"))
		if bad != "":
			CheckRun.fail("snowballs: %s" % bad)
		else:
			print("snowballs: ok")
		bad = await get_tree().get_first_node_in_group("sled_run").check(player, road)
		if bad != "":
			CheckRun.fail("sled run: %s" % bad)
		else:
			print("sled run: ok")
	if "--check" in args and from_inn and branch.is_empty() and CheckRun.wants("map"):
		var bad = await load("res://scripts/check_tourist_map.gd").new().run(self, get_parent().get_node("Inn"))
		if bad != "":
			CheckRun.fail("tourist map: %s" % bad)
		else:
			print("tourist map: ok")
		if player.cam.environment != null or player.cam.far < 1000.0:   # the crystal mine once left the inn in the cave's dark
			CheckRun.fail("the keeper's own camera has lost the sky and the mountains (sees %d m)" % player.cam.far)
	if "--check" in args and from_inn and branch.is_empty() and "--mine" not in args:
		await CheckRun.part("ambient", func(): return await load("res://scripts/check_ambient.gd").new().run(player, get_parent()))
		await CheckRun.part("zip", func(): return await load("res://scripts/check_zipline.gd").new().run(self, player))
		await CheckRun.part("tunnel", func(): return await load("res://scripts/check_tunnel.gd").new().run(self, player, Cellar.inst.get_parent()))
		await CheckRun.part("wood", func(): return await load("res://scripts/check_wood.gd").new().run(player, Cellar.inst.get_parent()))
		await CheckRun.part("solid", func(): return await load("res://scripts/check_solid.gd").new().run(player, Cellar.inst.get_parent()))
	if "--check" in args and "--mine" in args:
		_to_mine()
		return
	if "--check" in args and branch.is_empty() and not CheckRun.wants("drive"):   # `--only`: no drive
		if CheckRun.TOWN.any(CheckRun.wants) or CheckRun.wants("train") or CheckRun.wants("highway"):
			_to_town()
		else:
			while _resident == null:   # quitting while the town still loads crashed on exit
				await get_tree().process_frame
			CheckRun.finish(get_tree(), "the inn")
		return
	if "--check" in args and village and not CheckRun.wants("drive"):   # `--only village`
		_to_village()
		return
	if "--check" in args and from_inn and branch.is_empty():   # getting in and out never flings the car (before the autopilot takes the wheel)
		var bad: String = await load("res://scripts/check_car_door.gd").new().run(self, player)
		if bad != "":
			CheckRun.fail(bad)
	if "--check" in args and not from_inn and branch.is_empty() and "--hitch-log" not in args:   # sitting on the lookout bench and getting up (lookout_bench.gd)
		var bad: String = await load("res://scripts/check_lookout.gd").new().run(self, player)
		if bad != "":
			CheckRun.fail(bad)
	autopilot = true
	if "--check" in args and "--hitch-log" not in args:
		Engine.time_scale = 4.0   # headless runs real time otherwise; the physics step grows 4x too (1/15 s)
	_t = 0.0
	_drive_from = 2.5 if "--shots" in args else 0.0
	car.interact(player)   # in the real game this is E near the car
	if "--patch-shots" in args:   # tools/patch_shots.gd: the road's ice, slush and puddles up close
		var ps: Node = load("res://tools/patch_shots.gd").new()
		ps.dir = args[args.find("--patch-shots") + 1]
		add_child(ps)
	if "--cockpit-shots" in args:   # tools/cockpit_shots.gd: the driver's view on the drive
		var cs: Node = load("res://tools/cockpit_shots.gd").new()
		cs.dir = args[args.find("--cockpit-shots") + 1]
		add_child(cs)
	if "--shots" in args:
		var shots: Node = load("res://tools/shots.gd").new()
		shots.dir = args[args.find("--shots") + 1]
		shots.shots = road.shot_list()
		if OS.get_environment("QA_SHOTS") != "":   # `QA_SHOTS=p_sled,t_shore`: only those
			shots.shots = shots.shots.filter(func(s): return String(s[0]).get_basename() in OS.get_environment("QA_SHOTS").split(","))
		add_child(shots)



func _lateral(p: Vector3, i: int) -> float:
	var j := clampi(i, 1, path.size() - 2)
	var t := path[j + 1] - path[j - 1]
	t.y = 0
	return (p - path[i]).dot(t.normalized().cross(Vector3.UP))


func _tangent_at(i: int) -> Vector3:
	var j := clampi(i, 1, path.size() - 2)
	var t := path[j + 1] - path[j - 1]
	t.y = 0
	return t.normalized()


## index of the path point nearest the car (searched from a hint, so a hairpin never snaps to the wrong stretch)
func _nearest(p: Vector3) -> int:
	var best := INF
	for i in range(maxi(0, _near - 6), mini(path.size(), _near + 25)):
		var d := Vector2(p.x - path[i].x, p.z - path[i].z).length()
		if d < best:
			best = d
			_near = i
	return _near


## `--flat-out` (tools/cockpit_shots.gd `--along`): as fast as the car goes on the straights, 14 m/s through the bends, braking for them in time.
func _fast(i: int, v: float) -> float:
	var ahead := mini(path.size() - 2, i + int((20.0 + v * v / 12.0) / 2.0))
	var turn := 0.0
	for k in range(i, ahead):
		turn = maxf(turn, absf(_tangent_at(k).signed_angle_to(_tangent_at(mini(k + 6, path.size() - 1)), Vector3.UP)))
	return lerpf(car.TOP_SPEED, 13.0, smoothstep(0.08, 0.3, turn)) if path_s[-1] - path_s[i] > 45.0 + v * v / 8.0 else 13.0


func _physics_process(dt: float) -> void:
	if not autopilot:
		return
	_t += dt
	for a in ["forward", "back", "left", "right"]:
		Input.action_release(a)
	if _t < _drive_from:
		Input.action_press("back")
		return
	var i := _nearest(car.global_position)
	var s := path_s[i]
	var total: float = path_s[-1]
	var end := path[-1] + _tangent_at(path.size() - 1).cross(Vector3.UP) * _lat1
	var to_end := Vector2(car.global_position.x - end.x, car.global_position.z - end.z).length()
	var v: float = car.forward_speed()
	if to_end < 4.0 or i == path.size() - 1:
		if v > 0.6:
			Input.action_press("back")   # stop in the bay
	elif _drive_s > 0.0 and s < _drive_s and v > 6.0:
		Input.action_press("back")      # the driveway's bend: at 9 m/s the car ran wide past the post there, and sometimes stuck on it
	elif s > _lane_s and v > (4.2 if "--pass" in args else 2.8):
		Input.action_press("back")      # the lane's hairpins: crawl down (the pass's: climb them steadily)
	elif total - s < 45.0 and v > 3.5:
		Input.action_press("back")      # roll in slowly
	elif "--flat-out" in args and v > _fast(i, v) + 1.0:
		Input.action_press("back")
	elif (total - s >= 45.0 and v < (_fast(i, v) if "--flat-out" in args else 14.0)) or v < 3.0 or (s > _lane_s and v < 3.6):   # 14 m/s, the old top speed: the car does 60 mph now, the bends do not
		Input.action_press("forward")
	var lat := _lat0 * (1.0 - smoothstep(2.0, 14.0, s)) + _lat1 * smoothstep(total - 30.0, total - 8.0, s)
	var j := mini(path.size() - 1, i + (2 if s > _lane_s + 25.0 else int(LOOK_AHEAD / 2.0)))   # the lane's hairpins: aim closer
	var aim := path[j] + _tangent_at(j).cross(Vector3.UP) * lat
	var local := car.global_transform.affine_inverse() * aim
	var ang := atan2(local.x, -local.z)
	if not "--no-steer" in args:
		Input.action_press("right" if ang > 0.0 else "left", clampf(absf(ang) / 0.5, 0.0, 1.0))
	if "--check" in args:
		_judge(i, s, total, to_end, lat)


## What the car could have hit: the bodies within 3 m of it.
func _around() -> Array:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 3.0
	q.shape = ball
	q.transform.origin = car.global_position
	q.exclude = [car.get_rid()]
	return car.get_world_3d().direct_space_state.intersect_shape(q, 8).map(func(h): return str(h.collider.get_path()))


func _judge(i: int, s: float, total: float, to_end: float, lat_aim: float) -> void:
	var p := car.global_position
	var lat := absf(_lateral(p, i) - lat_aim)
	if lat > _worst_lat:
		_worst_lat = lat
		_worst_lat_at = s
	_worst_up = minf(_worst_up, car.global_basis.y.dot(Vector3.UP))
	_top = maxf(_top, car.linear_velocity.length())
	if get_tree().current_scene != _scene:
		_fail("the scene changed while driving (%s)" % get_tree().current_scene)
	elif GameState.get_children().any(func(c): return c is CanvasLayer):
		_fail("a fade came up while driving")
	elif lat > (ROAD_HALF if s > 36.0 and s < total - 36.0 else ROAD_HALF + 3.0):   # pulling out of and into the bays is wider
		_fail("the car left the road (%.1f m off its line at %.0f m along, %.1f s, %.1f m/s)" % [lat, s, _t, car.linear_velocity.length()])
	elif _worst_up < 0.5:
		var tz: Node3D = town if town else _town_in
		_fail("the car tipped over at %.0f m along (up %.2f) at %s%s, worst frame %.0f ms (%s), %.1f m off its line, %.1f m/s, by %s" % [s, _worst_up, car.global_position,
			(" (town space %s)" % tz.to_local(car.global_position)) if tz else "", _worst_ms, _worst_at, lat, car.linear_velocity.length(), _around()])
	elif _t > CHECK_SECONDS * (2.0 if "--pass" in args else 1.0):   # the pass's switchbacks are climbed slowly
		_fail("the car did not reach the town's bay within %.0f s (at %.0f of %.0f m, %.1f m from the bay, car at %s)" % [_t, s, total, to_end, car.global_position])
	elif to_end < 3.0 and car.linear_velocity.length() < 0.6 and not _done:
		_done = true
		autopilot = false
		for a in ["forward", "back", "left", "right"]:
			Input.action_release(a)
		car.get_out()
		var out := player.global_position.distance_to(p)
		if out > 3.0 or car.driving:
			CheckRun.fail("getting out of the car put the keeper %.1f m away" % out)
		while car._blend:   # until they have shut the door and walk again
			await get_tree().process_frame
		if "--village" in args:
			_village_walk.call_deferred(p)
		elif "--pass" in args:
			_pass_walk.call_deferred(p)
		elif town == null:
			_fail("parked in town, but the town never streamed in")
		else:
			for test: Callable in [_steps_wrong, _snow_wrong, _jukebox_wrong, _traffic_wrong, _peaks_wrong, _far_ground_wrong, CheckFalls.wrong.bind(road),
					road.get_node("People").check,   # road_people.gd: the skier, the walker and the sledding kids
					road.get_node("Life").check]:    # road_life.gd: the people at work along the drive, the birds
				var bad: String = test.call()
				if bad != "":
					CheckRun.fail(bad)
			if "--world" in args and _worst_ms > HITCH_BUDGET_MS:
				CheckRun.fail("a %.0f ms hitch while driving (%s), budget %.0f ms" % [_worst_ms, _worst_at, HITCH_BUDGET_MS])
			print("world ok: %.0f m in %.1f s, worst %.1f m off the line (%.0f m along), top %.1f m/s (%.0f mph), tilt %.2f, worst frame %.0f ms (%s)" % [total, _t, _worst_lat, _worst_lat_at, _top, _top * 2.23694, _worst_up, _worst_ms, _worst_at])
			_town_checks("drove %s to the town's bay with no scene change or fade" % ("the road" if "--road" in args else "from the inn"))


## The wagon and the keeper put in the town's bay without the drive (`--only`, or a drive that failed), then the town's checks.
func _to_town() -> void:
	await _park_at_end(func(): return town != null and _reveal.is_empty() and _wake.is_empty())
	if town == null:
		CheckRun.fail("the town never streamed in")
		CheckRun.finish(get_tree(), "")
		return
	_town_checks("the town, without the drive")


## `--road --mine --check`: Glimmer Hollow (check_mine.gd), without the drive; with `--mine-play <dir>` its photos instead (tools/mine_play.gd).
func _to_mine() -> void:
	player.global_position = road.mine.global_position + Vector3(28, 1.0, -2)
	var until := Time.get_ticks_msec() + 120000
	while (not settled() or not Guest.warmed) and Time.get_ticks_msec() < until:
		await get_tree().process_frame
		player.global_position = road.mine.global_position + Vector3(28, 1.0, -2)
	for _k in 90:
		await get_tree().physics_frame
	if "--mine-play" in args:
		var mp: Node = load("res://tools/mine_play.gd").new()
		mp.dir = args[args.find("--mine-play") + 1]
		add_child(mp)
		await mp.run(player, road.mine)
		get_tree().quit()
		return
	var bad: String = await load("res://scripts/check_mine.gd").new().run(player, road.mine)
	if bad != "":
		CheckRun.fail(bad)
	CheckRun.finish(get_tree(), "borrowed a pick, rode down, mined, rode up, cracked, cut and sold at Glimmer Hollow")


## `--village --only village`: the same by the village's signpost, then its walk.
func _to_village() -> void:
	if not await _park_at_end(settled):
		CheckRun.fail("the village: the world was not all in after two minutes")
	_village_walk(_parked_at)


## The wagon stands where the route ends and the keeper gets out of it, once `ready` says the world there is in. False if it
## never was.
func _park_at_end(ready: Callable) -> bool:
	Engine.time_scale = 4.0   # as on the drive (_start_autopilot)
	if not car.driving:
		car.interact(player)
	var t := _tangent_at(path.size() - 1)
	car.global_transform = Transform3D(Basis.looking_at(t), path[-1] + t.cross(Vector3.UP) * _lat1 + Vector3.UP * 0.45)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	var until := Time.get_ticks_msec() + 120000
	var ok: bool = ready.call()
	while (not ok or car._blend) and Time.get_ticks_msec() < until:
		await get_tree().process_frame
		ok = ready.call()
	for _k in 60:   # down on its wheels
		await get_tree().physics_frame
	_parked_at = car.global_position
	car.get_out()
	while car._blend:
		await get_tree().process_frame
	Garage._dents(car).mend_all()   # being dropped here can dent it, and Dell never goes home while it is damaged
	return ok


## Each part of the town (CheckRun.TOWN), one after the other; a failure doesn't stop the rest.
func _town_checks(ok: String) -> void:
	GameState.n.open = false   # the night clock waits while the sign says Closed: the checks outlast a night, and dawn's cutscene froze the keeper
	await CheckRun.part("gas", func():   # gas_station.gd: park by pump A, hold E, fill
		var pace := Engine.time_scale
		Engine.time_scale = 1.0   # the game's own physics step: at 4x the parked wagon's springs can rock it for ever
		var gas = await town.get_node("Gas").check(car, player)
		Engine.time_scale = pace
		return gas)
	await CheckRun.part("syrup", func(): return await CheckSyrup.run(road, player))   # syrup_mill.gd: in at the door, a batch, the counter
	await CheckRun.part("ski", func(): return await CheckSki.run(road, player))   # check_ski.gd: the old ski hill west of Pine Hollow
	await CheckRun.part("roads", func(): return RoadLook.check(road, road.path, town))   # the asphalt and paint, and their baked maps still fit the models
	await CheckRun.part("streets", func(): return CheckStreets.run(town))   # the roads, kerbs and sidewalks: no holes, no steps
	await CheckRun.part("water", func(): return await _water_wrong())   # it runs downstream, its banks are solid snow
	await CheckRun.part("props", func(): return CheckShopProps.run(town) + town.get_node("TownInsides").check())   # the stores' clay props: there, one draw each, off the walkable ground
	await CheckRun.part("life", func(): return town.get_node("Life").check())   # town_life.gd: places on the navmesh, opening hours
	await CheckRun.part("clerks", func(): return await CheckTownLife.clerks(town.get_node("Life"), player))   # clerks, opening hours, closing up
	await CheckRun.part("regulars", func(): return await CheckTownLife.regulars(self, player))   # regulars near and far, a clock jump, the town streamed again
	await CheckRun.part("react", func(): return await CheckTownReact.run(town.get_node("Life"), player))   # the horn, kerbs, stepping aside, storms
	await CheckRun.part("idle", func(): return await CheckTownIdle.run(town.get_node("Life"), player))   # stood about and browsing: no arms in circles, no hands behind; the Open signs flat on their doors
	await CheckRun.part("hold", func(): return await CheckTownHold.run(town.get_node("Life"), player))   # the rod, the knitting, cups and shopping bags
	await CheckRun.part("meet", func(): return await CheckTownMeet.run(town.get_node("Life"), player))   # regulars stopping to talk
	await CheckRun.part("busker", func(): return await CheckBusker.run(town.get_node("Life"), player))   # town_busker.gd: Amos walks up, sits, plays, goes home
	await CheckRun.part("homes", func(): return await CheckTownHome.run(town.get_node("Life"), player))   # house 12: the door, the room, bedtime
	await CheckRun.part("crowd", func(): return await CheckTownLife.crowd(self, player))   # the background crowd: size by hour, out of view, the cap
	await CheckRun.part("hall", func(): return await town.get_node("TownHall").walk_in_check(player))   # shop.gd: in through the town hall's door, the clerk's panel
	await CheckRun.part("clothing", func():   # shop.gd: in through Flannel & Fur's door, its mirror opens
		NightClock.hold = 16.0
		var wrong: String = await town.get_node("Clothing").walk_in_check(player)
		NightClock.hold = -1.0
		return wrong)
	await CheckRun.part("pets", func():   # pet_shop.gd: its animals about in their pens, and Poppy on her round
		NightClock.hold = 16.0
		var wrong = await town.get_node("Pets/PetShop").check()
		NightClock.hold = -1.0
		return wrong)
	await CheckRun.part("east", func():   # shop.gd: in through each of the east side's eight doors, its panel; cinema.gd's bulbs and film
		NightClock.hold = 16.0   # open, whatever the hour the run got to
		for s in CheckShopProps.EAST:
			var why: String = await town.get_node(s).walk_in_check(player)
			if why != "":
				NightClock.hold = -1.0
				return why
		NightClock.hold = -1.0
		return town.get_node("Cinema").check())
	await CheckRun.part("food", func():   # menus.gd: every menu ordered from, everything on it eaten or carried home
		NightClock.hold = 16.0
		var wrong: String = await CheckTownFood.run(town, player)
		NightClock.hold = -1.0
		return wrong)
	await CheckRun.part("wake", func():   # the first night: the cold inn, its jobs, Walt at the till (check_wake.gd)
		NightClock.hold = 16.0
		var wrong: String = await CheckWake.run(get_parent().get_node("Inn"), player)
		NightClock.hold = -1.0
		return wrong)
	await CheckRun.part("hands", func():   # nothing you take, throw or pat makes a hand jump or shows its sleeve's end, wherever you look (check_hands.gd)
		NightClock.hold = 16.0
		var wrong: String = await CheckHands.run(get_parent().get_node("Inn"), player)
		NightClock.hold = -1.0
		return wrong)
	await CheckRun.part("arcade", func(): return await town.get_node("Arcade").check(player))   # arcade.gd: walk in, play every cabinet and the claw, trade tickets
	await CheckRun.part("batch", _batch_wrong)
	await CheckRun.part("church", func(): return await town.get_node("Church").check(player))   # church.gd: in through the tower's door to the candles, the bell rings three
	await CheckRun.part("rooms", func(): return await load("res://scripts/check_ambient.gd").new().rooms(player, get_parent(), town))   # ambient_life.gd: what is heard in the shops
	await CheckRun.part("air", func():   # chimney smoke, pigeons and crows, gusts
		var bad: String = town.get_node("Smoke").check()
		if bad == "":
			bad = town.get_node("Lots").check()
		if bad == "":
			bad = town.get_node("Gusts").check(TownBirds.SQUARE)
		return bad if bad != "" else town.get_node("Birds").check(player))
	await CheckRun.part("traffic", func(): return town.get_node("Traffic").check(player))   # other people's cars round the town
	await CheckRun.part("taxi", func(): return await TaxiHome.check_home(self, player))   # called from the truck, it takes the keeper home
	await CheckRun.part("routines", func(): return await CheckTownRoutines.run(town.get_node("Life"), player))   # shovelling, sweeping, lamps and windows one by one
	await CheckRun.part("train", func(): return CheckTrain.run(road.get_node("ValleyTrain"), player))   # valley_train.gd: its hours, the line, the mountains
	await CheckRun.part("highway", func(): return CheckHighway.run(road.get_node("MountainHighway")))   # mountain_highway.gd: solid, never fogged, lit after dark
	await CheckRun.part("time", func(): return CheckTime.run(get_tree(), road.get_node("ValleyTrain")))   # the F9 cheat's hour, and what follows the clock
	await CheckRun.part("unstuck", func(): return await CheckUnstuck.run(self, player))   # the pause menu's button, on foot and at the wheel
	await CheckRun.part("way", func(): return road.way.check(road))   # town_way.gd: the homes on the way in, the road clear under the gate and the lights
	await CheckRun.part("fair", func(): return await CheckFair.run(road, player))   # carnival.gd and balloon_field.gd: the rides, the food, the water game, a whole flight
	await CheckRun.part("kennel", func(): return await CheckKennel.run(road, player))   # kennel.gd: the trails, a parcel delivered behind the dogs
	await CheckRun.part("guitar", func(): return await (get_tree().get_first_node_in_group("guitar") as Guitar).check())   # guitar.gd: chords in tune, strums in order, bought, held, played
	CheckRun.finish(get_tree(), ok)


## After the doors, shops and arcade were used: nothing but its own test piece may go back (few are merged: a clay building is
## one mesh already).
func _batch_wrong() -> String:
	for b in get_children().filter(func(n): return n is StaticBatch):
		var went: Array = b.dropped.duplicate()
		var bad: String = b.check(1) if went.is_empty() else "the town's merged pieces went back: %s" % [went]
		if bad != "":
			return bad
	return ""


## The road's far terrain (past build_road.py NEAR, 26 m off the road) is solid too: 60 m off each side of the road, every
## 40 m along it, a ray down finds ground where the terrain is drawn.
func _far_ground_wrong() -> String:
	var space := road.get_world_3d().direct_space_state
	var far := road.find_child("Road_terrainfar", true, false) as MeshInstance3D
	if far == null:
		return "far ground: no Road_terrainfar"
	var ab := far.global_transform * far.get_aabb()
	var n := 0
	for i in range(0, road.path.size() - 1, 40):
		var a: Vector3 = road.to_global(road.path[i])
		var side := (road.to_global(road.path[i + 1]) - a).cross(Vector3.UP).normalized()
		for sgn in [-1.0, 1.0]:
			var p: Vector3 = a + side * 60.0 * sgn
			if not ab.has_point(Vector3(p.x, ab.get_center().y, p.z)):
				continue
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, ab.end.y + 5.0, p.z), Vector3(p.x, ab.position.y - 5.0, p.z))
			if space.intersect_ray(q).is_empty():
				return "far ground: nothing to stand on 60 m off the road at %s" % p
			n += 1
	var in_corner := road.to_global(Vector3(237, 25, 116))   # a corner of the apron, by the train's bridge: it had a hole
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(in_corner, in_corner + Vector3.DOWN * 4.0)).is_empty():
		return "far ground: a hole in the snow at %s" % in_corner
	return "" if n > 4 else "far ground: only %d spots probed" % n


## --pass --check: parked on the saddle's turnaround, the keeper must stand on its ground; the hut, the summit cross and the
## benches round it must be planted, and the snow must dent up there like everywhere else.
func _pass_walk(car_at: Vector3) -> void:
	for _k in 120:
		await get_tree().physics_frame
	var y := player.global_position.y
	if y < car_at.y - 1.5:
		_fail("the keeper fell through the pass's ground (y %.1f, the car stood at %.1f)" % [y, car_at.y])
		return
	var climb: float = car_at.y - road.path[0].y
	if climb < 30.0:
		_fail("the pass road only climbed %.1f m" % climb)
		return
	var near := func(kind: String) -> float:   # the nearest planted roadside prop of that kind
		var best := INF
		for n in road.find_children("Road_" + kind + "*", "Node3D", true, false):
			best = minf(best, n.global_position.distance_to(car_at))
		return best
	for kind in ["passhut", "summitcross", "bench"]:
		if near.call(kind) > 30.0:
			_fail("no %s by the summit (nearest %.0f m)" % [kind, near.call(kind)])
			return
	var bad := _snow_wrong()
	if bad != "":
		_fail(bad)
		return
	print("world ok: %.0f m in %.1f s, worst %.1f m off the line, tilt %.2f" % [path_s[-1], _t, _worst_lat, _worst_up])
	CheckRun.finish(get_tree(), "drove up the pass road's switchbacks to the saddle, %.1f m over the road, and stood there" % climb)


## --village --check: parked at the village's signpost, the keeper must stand on the ground there, not fall through it.
func _village_walk(car_at: Vector3) -> void:
	for _k in 120:
		await get_tree().physics_frame
	var args := OS.get_cmdline_user_args()
	if "--village-play" in args:   # tools/village_play.gd: the village through the keeper's eyes
		var vp: Node = load("res://tools/village_play.gd").new()
		vp.dir = args[args.find("--village-play") + 1]
		add_child(vp)
		await vp.run(player, road.village)
		get_tree().quit()
		return
	var y := player.global_position.y
	if y < car_at.y - 1.5:
		_fail("the keeper fell through the village's ground (y %.1f, the car stood at %.1f)" % [y, car_at.y])
		return
	print("world ok: %.0f m in %.1f s, worst %.1f m off the line, tilt %.2f" % [path_s[-1], _t, _worst_lat, _worst_up])
	var deepest: float = SnowTrails.inst.deepest_tyre if SnowTrails.inst else 0.0
	if deepest > -0.05 and CheckRun.wants("drive"):   # `--only village` never drove
		_fail("the tyres left no tracks in the lane's snow (deepest %.3f m)" % deepest)
		return
	var bad := _snow_wrong()
	if bad == "":
		bad = await road.village.check(player)
	if bad == "":
		bad = await _lake_sink_wrong()
	if bad != "":
		_fail(bad)
		return
	CheckRun.finish(get_tree(), "%s, bought bait, fished, took the boat out and stood there (keeper y %.1f); tyre tracks %.0f mm deep" % ["drove down the lane to the far village" if CheckRun.wants("drive") else "the far village, without the drive", y, -deepest * 1000.0])
## The car dropped onto the open lake (lake_sink.gd) must sink, then stand on the lane again, clear of the water and on its wheels.
func _lake_sink_wrong() -> String:
	car.global_position = road.to_global(RoadScript.VALLEY + Vector3(0, 0.6, 0))
	car.linear_velocity = Vector3.ZERO
	var sank := false
	for _k in int((LakeSink.SINK + 2.0) * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		sank = sank or road.to_local(car.global_position).y < RoadScript.VALLEY.y - 0.8
	var p: Vector3 = road.to_local(car.global_position)
	if not sank:
		return "the car on the lake never sank (at %s)" % p
	if car.freeze or Lake.inst.shore(p) > -LakeSink.BACK + 1.0 or p.y < RoadScript.VALLEY.y - 0.3 or car.global_basis.y.y < 0.8:
		return "after sinking the car was not back on the lane (at %s, frozen %s, up %.2f)" % [p, car.freeze, car.global_basis.y.y]
	return ""


## The diner's jukebox (jukebox.gd): it is there, knows the diner's inside from the street, and E turns its dial.
func _jukebox_wrong() -> String:
	var jb: Node3D = town.find_child("Jukebox", true, false)
	if jb == null:
		return "the diner has no jukebox"
	var d := jb.get_parent() as Node3D
	if not jb.is_inside(d.to_global(Vector3(0, 1.5, -3))) or jb.is_inside(d.to_global(Vector3(0, 1.5, 4))):
		return "the jukebox can't tell the diner's inside (%s) from the street" % d.to_global(Vector3(0, 1.5, -3))
	var was: int = jb.station
	jb.interact(player)
	if jb.station == was:
		return "E on the jukebox didn't change its station"
	return ""


## The world's snow dents like the yard's (SnowTrails): the road's hillside and banks, the lane and the town's ground are in
## the ground map, level with what the feet stand on; the asphalt, the town's street and its sidewalk are bare.
func _snow_wrong() -> String:
	var st := SnowTrails.inst
	if st == null:
		return "no SnowTrails in the world"
	var down := SnowLook.upside_down(get_tree().root)
	if down != "":
		return down
	if road.village and road.village.find_child("Shade", true, false) == null:
		return "the fishing village throws no shadows (Fair.cast)"
	st.flush()
	var space := car.get_world_3d().direct_space_state
	var rp: Array = road.path
	var k := rp.size() / 3
	var r: Vector3 = (rp[k + 1] - rp[k - 1]).cross(Vector3.UP).normalized()
	var spots := [["the road's asphalt", rp[k], false], ["the drive's snow on the road", st.inn.to_global(Vector3(3, 0, 54)), true],
		["the road past the drive's snow", st.inn.to_global(Vector3(3, 0, 62)), false]]
	for lat in [5.0, -5.0, 7.0, -7.0, 9.0, -9.0]:   # the first hillside or bank beside the road, either side
		spots.append(["the hillside %.0f m off the road" % lat, rp[k] + r * lat, true])
	var t: Transform3D = road.town_at
	if town:
		spots.append_array([["the town's street", t * Vector3(0, 0, 0), false], ["the town's sidewalk", t * Vector3(3.0, 0, 9.8), false],
			["the town's snowy ground", t * Vector3(3.0, 0, 12.6), true]])   # past the parking lane (build_town.py PK)
	var lane: Array = road.lane_path
	if not lane.is_empty():
		spots.append(["the village lane", lane[lane.size() / 2], true])
	if not road.pass_path.is_empty():
		spots.append(["the pass road's asphalt", road.pass_path[road.pass_path.size() / 2], false])
	var hill := false
	for s in spots:
		var p: Vector3 = s[1]
		var up := 6.0 if String(s[0]).begins_with("the hillside") else 1.0   # the hillside climbs away from the road; the rest lies at p
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * up, p + Vector3.DOWN * up, 1))
		if hit.is_empty():
			if s[2] and not String(s[0]).begins_with("the hillside"):
				return "nothing under %s at %s" % [s[0], p]
			continue
		var snow := st.is_snow(hit.position)
		if String(s[0]).begins_with("the hillside"):
			hill = hill or (snow and String(hit.collider.name).begins_with("Road_"))
			continue
		if snow != s[2]:
			return "%s (%s at %s) %s, ground map %.3f" % [s[0], hit.collider.name, hit.position, "reads as snow" if snow else "is not in the ground map", st.ground_at(hit.position.x, hit.position.z)]
	if town:   # the snow painted into the clay models is the same snow: feet sink into its drifts, tyres and boots dent it
		for want in [["clay_gas", 0.4]]:   # (the rivers' banks: check_rivers.gd)
			var p := SnowLook.clay_spot(town, want[0], want[1])
			if not p.is_finite():
				return "%s has no snow of its own in the ground map (tools/bake_clay_snow.py)" % want[0]
			if not st.is_snow(p) or st.over(p - Vector3.UP * 0.3) < 0.2:
				return "%s's snow at %s takes no footprint: snow %s, %.2f m over a foot 0.3 m down" % [want[0], p, st.is_snow(p), st.over(p - Vector3.UP * 0.3)]
	for want in ["village_cliffs", "village_bowl"]:   # and so is the snow on the fishing village's cliffs and river banks
		var p := SnowLook.clay_spot(road, want, 1.0)
		if not p.is_finite() or not st.is_snow(p):
			return "%s's snow takes no footprint (tools/bake_clay_snow.py), at %s" % [want, p]
	if not hill:
		return "no hillside or bank beside the road %.0f m along is in the ground map" % road.path_s[k]
	return ""


## Oncoming cars (road_traffic.gd): every one sent must have gone by, never touching the keeper's car or waiting long.
## The far peaks' weather and lights (peak_life.gd) found their summits, the plumes and a switchback on the ranges.
func _peaks_wrong() -> String:
	var pl := road.get_node_or_null("PeakLife") as PeakLife
	if pl == null:
		return "the road has no PeakLife"
	print("peaks: %d summits (top %.0f m), %d caps, %d far lights, switchback %d points, fall line %d steps" % [pl.summits.size(),
			pl.summits[0].y if pl.summits.size() > 0 else 0.0, pl.caps.size(), pl.lamps.size(), pl.car_path.size(),
			pl.fall_line(pl.summits[0] + Vector3(20, 0, 20)).size() if pl.summits.size() > 0 else 0])
	if pl.summits.size() < 4:
		return "found only %d summits on the near ranges" % pl.summits.size()
	if pl.plumes.size() < 4:
		return "the summit plumes were not built"
	if pl.car_path.size() < 9:
		return "the far switchback missed the range (%d points)" % pl.car_path.size()
	return ""


func _traffic_wrong() -> String:
	var tr := road.get_node_or_null("Traffic") as RoadTraffic
	if tr == null:
		return "the road has no traffic"
	var sent := tr.cars.filter(func(c): return c.state != "due").size()
	print("traffic: %d sent, %d passed, closest %.2f m, longest wait %.1f s" % [sent, tr.passed, tr.closest, tr.stuck])
	if sent == 0:
		return "no oncoming car was sent on the drive"
	if tr.closest < 0.05:
		return "an oncoming car passed %.2f m from the keeper's car" % tr.closest
	if tr.stuck > 8.0:
		return "an oncoming car stood waiting %.1f s" % tr.stuck
	return ""


## The rivers: the water, their snow, and what a boot sounds like by them.
func _water_wrong() -> String:
	var why := CheckFalls.town(town)
	if why == "":
		why = await CheckRivers.run(road, town)
	return why if why != "" else Reflections.wrong([town, road])


## Footsteps in town: the boot on the street sounds like asphalt, on the sidewalk like stone, on the snowy ground like snow.
func _steps_wrong() -> String:
	var t: Transform3D = road.town_at
	for want in [["step_road", Vector3(0, 0.0, 0)], ["step_walk", Vector3(3.0, 0.15, 9.8)], ["step_out", Vector3(3.0, 0.12, 12.6)]]:   # past the parking lane (build_town.py PK)
		var got: String = Sfx._paved(t * want[1], "step_out")
		if got != want[0]:
			return "a step in town at %s sounded %s, not %s" % [want[1], got, want[0]]
	var rp: Array = road.path
	var k := rp.size() / 3
	var r: Vector3 = (rp[k + 1] - rp[k - 1]).cross(Vector3.UP).normalized()
	for lat in [6.0, -6.0]:   # the snow beside the road is snow, not road
		var p: Vector3 = rp[k] + r * lat
		var hit := car.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 6.0, p + Vector3.DOWN * 6.0, 1))
		if not hit.is_empty() and SnowTrails.inst.is_snow(hit.position) and not Sfx._paved(hit.position, "step_out") in ["step_out", "step_deep"]:
			return "a step on the snow %.0f m off the road sounded %s" % [lat, Sfx._paved(hit.position, "step_out")]
	for want in [["step_out", 54.0], ["step_road", 62.0]]:   # off the drive: snow, then the bare road
		var got: String = Sfx._paved(SnowTrails.inst.inn.to_global(Vector3(3, 0, want[1])), "step_out")
		if got != want[0]:
			return "a step at the drive's end (z %.0f) sounded %s, not %s" % [want[1], got, want[0]]
	return ""


func _fail(why: String) -> void:
	CheckRun.fail(why)
	autopilot = false
	_done = true
	for a in ["forward", "back", "left", "right"]:
		Input.action_release(a)
	if "--village" in args or "--pass" in args or why.begins_with("parked in town"):
		CheckRun.finish(get_tree(), "")
	else:   # the drive failed: the town's checks still have their say
		_to_town()
