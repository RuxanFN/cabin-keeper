class_name LoadingScreen
extends CanvasLayer
## The loading screen `GameState.travel` puts up between scenes (the title into the game). It loads the next scene on a worker
## thread (`ResourceLoader.load_threaded_request`) and shows its real progress.
## The picture: the valley at night from the lookout, the train crossing its bridge (loading_train.gd). It has a small world of its
## own, so nothing of the valley has to be loaded for it, and the scene being left stops running and drawing under it.
## The view stays live while the new scene is made: it is instanced and prepared (`prepare()`) on a worker thread, then
## built hidden, with its processing off. A scene that has a `built` signal spreads its build over frames
## (`LoadingScreen.step`), so the view and the engine keep moving. Its road and town (world.gd) load next, only the world and
## the snow map running. Then it is shown under the view, which fades into the keeper's.
## The view, the progress and the tips are loading_view.gd. The curtain (curtain.gd) draws them in a process of its own, so the load can't
## make them stutter; without one (not Windows, headless, --check) they are drawn here, between the pieces of the load.
## Nothing here holds the game up: the engine's last stretch plays while the picture fades.
## `--loading-shot x.png` saves x_0.png a moment after the screen comes up, then one every 6 s (`-- --title --check --loading-shot x.png`).

const HOUR := 23.5            ## NightClock.hold: deep night, the moon up and the stars out
const DIP_OUT := 0.3          ## a quick dip from the old view...
const DIP_IN := 1.0           ## ...to black, and up into the loading screen
const ARRIVE := 1.1           ## the loading screen fades off the new scene
const LOAD_PART := 0.45       ## the engine's share of the line for the threaded load...
const BUILD_END := 0.7        ## ...then the new scene's build up to here...
const WORLD_END := 0.92       ## ...then the road and the town loading, still behind the live view; the swap and the settle fill the rest
const SETTLE_MAX := 2.0       ## seconds to wait at most for the new scene's frames to come smoothly
const WORLD_MAX := 30.0       ## seconds to wait at most for the world's road and town to load (world.gd settled)
const UNSEEN_FPS := 30        ## under the curtain the whole scene draws no faster than this: flat out it took the graphics card from the train (40 to 140 ms a frame with another game open)
const STEADY := 8             ## under the curtain: even frames in a row before it lifts...
const STEADY_MAX := 3.0       ## ...or this many seconds
const MIN_SHOW := 2.4         ## seconds the screen stays up at least, so it never flashes past
const NIGHT := Color(0.04, 0.05, 0.09)
static var active := false     ## a loading screen is covering the new scene's build: builds may spread over frames
static var build_progress := 0.0
static var covering := false   ## from the build until the picture fades: PerfTune leaves the merge to this screen

static var _warm: Array[Material] = []


## The shaders written in code, each one for all, so it compiles once.
static func code_shaders() -> Array[Shader]:
	return [NpcPrints.shader(), SplitView.SHADER, load("res://scripts/pad_cozy.gdshader")]


const INN := "res://scenes/mountain_inn.tscn"
static var _ahead: Node      ## the inn, made at the menu: 1.2 s this screen need not take
static var _ahead_of := 0    ## the save it was made for: its upgrades are in it
static var _ahead_job := -1
static var _ahead_file: PackedScene

## GameState._build_ahead asks each frame, once the road and the town are built.
static func make_ahead() -> void:
	if _ahead_job != -1:
		if Job.done(_ahead_job):
			Job.finish(_ahead_job)
			_ahead_job = -1
		return
	if _ahead or DisplayServer.get_name() == "headless":
		return
	if _ahead_file == null and ResourceLoader.load_threaded_get_status(INN) != ResourceLoader.THREAD_LOAD_LOADED:
		return
	_ahead_of = GameState.g.hash()
	_ahead_job = Job.start(func():
		if _ahead_file == null:
			_ahead_file = ResourceLoader.load_threaded_get(INN)   # here: on the main thread it held a frame for 0.4 s
		var n := _ahead_file.instantiate()
		n.prepare()
		_ahead = n)


static func made_ahead() -> bool:
	return _ahead != null and _ahead_job == -1


static func drop_ahead() -> void:
	if _ahead_job != -1:
		Job.finish(_ahead_job)
		_ahead_job = -1
	if _ahead:
		_ahead.free()
		_ahead = null


## Compile every shader once and keep it: each compile held the frame for up to 100 ms as the inn's systems first used
## theirs. One a frame while the first loading screen reads its scene; the title's own are in already (splash.gd).
func _warm_shaders() -> void:
	if _warm:
		return
	for spec in [["", false], ["", true], [Hands.OWN[0], false]]:
		Hands.clone_item(spec[0], spec[1])   # the keeper's hand models (kept in Hands): 100 ms when the player first asked
		await get_tree().process_frame
	while Boot.kinds:   # what the splash was too short for
		Boot.make_up(Boot.kinds.pop_back())
		await get_tree().process_frame
	var had: Array = Boot._made.filter(func(m): return m is ShaderMaterial).map(func(m): return m.shader.resource_path)
	var all := code_shaders()
	for f in ResourceLoader.list_directory("res://shaders"):
		if f.ends_with(".gdshader"):
			all.append(load("res://shaders/" + f))
	for s in all:
		var m := ShaderMaterial.new()
		m.shader = s
		_warm.append(m)
		if not s.resource_path in had:
			await get_tree().process_frame
	# the built-in material variants the inn's systems make in code: each compiled as it was first used, 60-160 ms a time
	var hands := Hands.new()
	for n: Node3D in [hands._make_arm({"pose": "grip", "at": Vector3.ZERO, "dir": Vector3.BACK}, false)]:
		if n == null:
			continue
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				_warm.append(mi.get_active_material(i))
		n.free()
	hands.free()


var target := ""
var _args := OS.get_cmdline_user_args()
var _view: Control            ## LoadingView
var _curtain: Node            ## curtain.gd: the view is drawn in its own process, so nothing here can make it stutter; null without one
var _cam: Camera3D           ## stays current in the old scene, so the new one's can be held back (_keep_hidden)
var _fade: ColorRect
var _loading := false
var _building := false
var _next: Node              ## the new scene while it builds, hidden
var _next_cam: Camera3D      ## the camera the new scene made current while building (the keeper's)
var _hidden: Array[CanvasLayer] = []   ## the new scene's HUD layers, hidden until it is shown
var _goal := 0.0              ## past the build: how far the swap and the settle have got
var _up := 0.0                ## real seconds the screen has been up
var _t := 0.0
var _shots := 0
var _last_us := 0
var _frames: Array[float] = []   ## seconds each took, for the line printed at the end
var _warmed := false
var _came := Time.get_ticks_msec()   ## when the screen came up
var _task := -1              ## the worker thread making the new scene
const UNSEEN_SCALE := 0.25    ## under the curtain the finished scene's first draws are small: at full size they held up the card, and the train with it
var _marks := PackedStringArray()   ## when each part of the load was done, for the line printed at the end
var _song: AudioStreamPlayer   ## the menu's, which plays on until the game is there (Kevin, 2026-12-31: "add some music to the load")
const SONG_OUT := 2.5         ## s it takes to go
static var _unseen := false  ## the curtain is up: nobody sees how long a frame takes


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	if "--loading-shot" in _args and "--text" in _args:   # the shot at a text size: 0 Normal, 1 Large, 2 Largest
		GameState.settings["text"] = int(_args[_args.find("--text") + 1])
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	if get_tree().current_scene and get_tree().current_scene.has_method("give_music"):
		_song = get_tree().current_scene.give_music()
		_song.reparent(self)
		_song.finished.connect(Sfx.next_menu_song.bind(_song))
	await _tween(_fade, "color:a", 1.0, DIP_OUT)
	if Boot.curtain and await Boot.curtain.raise({"do": "loading", "settings": JSON.from_native(GameState.settings), "in": DIP_IN}):
		_curtain = Boot.curtain
		_mark("up")
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)   # nobody sees these frames, and the workers wait for one at every mesh they read back
		Engine.max_fps = 480
		_unseen = true
	if get_tree().current_scene and get_tree().current_scene.has_method("leave"):   # the title's drone shots: their road and town go first
		get_viewport().disable_3d = true
		get_tree().current_scene.leave()
	if target.ends_with("/mountain_inn.tscn"):
		await GameState.load_ahead()
		load("res://scripts/sled_run.gd").line()   # shared by the threads below: filled before two of them ask at once
		Fx.noise()
		Fx.bumps()
		if DisplayServer.get_name() != "headless":
			load("res://scripts/town_life.gd").warm_ahead()   # (by path: the title knows this class, and would load the town with it)
	var ok := ResourceLoader.load_threaded_get_status(target) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE \
		or ResourceLoader.load_threaded_request(target, "PackedScene", true) == OK   # after the dip, which it would make stutter
	if not ok:
		push_error("loading screen: can't load %s" % target)
	if not ok:
		_leave(null)
		return
	var host := get_tree().current_scene
	if host is Node3D:
		_cam = Camera3D.new()
		host.add_child(_cam)
		_cam.make_current()
		for l in host.find_children("*", "CanvasLayer", true, false):
			l.visible = false   # the title's menu, the game's HUD
		get_viewport().disable_3d = true   # nobody sees the old scene: the graphics card is the load's
	else:
		var bg := ColorRect.new()
		bg.color = NIGHT
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
	if not _curtain:
		_view = load("res://scripts/loading_view.gd").new()
		_view.with_train = host is Node3D
		add_child(_view)
	move_child(_fade, -1)
	_loading = true
	_process(0.0)   # the camera is in place before the first frame shows
	await get_tree().process_frame   # the new view's first frames (shadows, shaders) render under the dark
	await get_tree().process_frame
	if not _curtain:
		_tween(_fade, "color:a", 0.0, DIP_IN)
	await _warm_shaders()
	_warmed = true
	_mark("shaders")


func _process(dt: float) -> void:
	if not _loading and not _building:
		return
	load("res://scripts/world.gd").build_ahead()
	if _song:
		Sfx.rest_music()   # not two songs at once
	var real_dt := dt / maxf(Engine.time_scale, 0.001)   # --check runs the title at time_scale 4
	_up += real_dt
	var now := Time.get_ticks_usec()   # not dt: the engine cuts that short in a slow frame
	if _last_us:
		_frames.append((now - _last_us) / 1000000.0)
	_last_us = now
	if "--loading-shot" in _args and _up > 1.6 + _shots * 6.0:
		var path := _args[_args.find("--loading-shot") + 1].replace(".png", "_%d.png" % _shots)
		_shots += 1
		get_viewport().get_texture().get_image().save_png(path)
		print("loading screen shot saved to %s" % path)
	_t += real_dt
	if _building:
		_tick(real_dt, maxf(_goal, LOAD_PART + (BUILD_END - LOAD_PART) * build_progress))
		_keep_hidden()
	if _cam:
		NightClock.hold = HOUR
	if _building:
		return
	var p := []
	var st := ResourceLoader.load_threaded_get_status(target, p)
	if st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		push_error("loading screen: %s failed to load" % target)
		_loading = false
		_leave(null)
		return
	var real: float = 1.0 if st == ResourceLoader.THREAD_LOAD_LOADED else float(p[0]) if p.size() > 0 else 0.0
	_tick(real_dt, real * LOAD_PART)
	if st == ResourceLoader.THREAD_LOAD_LOADED:
		_loading = false
		_leave(ResourceLoader.load_threaded_get(target))


func _tick(real_dt: float, goal: float) -> void:
	if _curtain:
		_curtain.tell({"goal": goal})
	elif _view:
		_view.tick(real_dt, goal)


func _input(e: InputEvent) -> void:
	if e is InputEventKey or e is InputEventMouseButton:
		get_viewport().set_input_as_handled()   # nothing reaches the old or new scene while this is up


func _mark(what: String) -> void:
	_marks.append("%s %.1f" % [what, (Time.get_ticks_msec() - _came) / 1000.0])


## Spread a build over frames under the loading screen: `await LoadingScreen.step(0.4)` sets the engine's build share and
## waits a frame. Without a loading screen it returns at once, so a direct launch (`-- --inn`) builds in one go.
static func step(progress: float) -> void:
	if not active:
		Boot.pump()   # behind the splash
		return
	build_progress = progress
	await (Engine.get_main_loop() as SceneTree).process_frame


## Work a frame may do under this screen, in microseconds: ten times as much while the curtain hides the game's own frames.
static func budget(us: int) -> int:
	return us * 10 if _unseen else us


func _exit_tree() -> void:
	_unseen = false
	if _building and covering:   # the game is closing: its worker threads wait on this one's rendering queue (world.gd stop)
		while _task != -1 and not Job.done(_task):
			RenderingServer.force_sync()
			OS.delay_msec(2)
	if _loading or _building and covering:
		load("res://scripts/world.gd").stop()
		load("res://scripts/town_life.gd").stop()


## Make the new scene behind the live loading view, then swap. The screen never goes blank.
func _leave(packed: PackedScene) -> void:
	var old := get_tree().current_scene
	if _cam == null and not _curtain:   # no live view: a plain dark cover
		await _tween(_fade, "color:a", 1.0, DIP_OUT)
	if old:
		old.process_mode = Node.PROCESS_MODE_DISABLED   # its Cooking and Cocoa would hang their prompts on the new scene's guests (found by group)
	var catch_up := Engine.max_physics_steps_per_frame
	Engine.max_physics_steps_per_frame = 1   # a slow frame must not buy eight physics steps for the next one (nothing plays under here)
	_building = true
	_mark("read")
	covering = true
	active = true
	build_progress = 0.0
	if packed == null:
		packed = load(target)
	var made: Array[Node] = []   # instanced and prepared off the tree on a worker thread, so the view never waits for it
	var make := func():
		var n := packed.instantiate()
		if n.has_method("prepare"):
			n.prepare()
		if OS.is_debug_build():
			Job.check_queue(n)
		made.append(n)
	while _ahead_job != -1 and not Job.done(_ahead_job):
		await get_tree().process_frame
	if _ahead and _ahead_of == GameState.g.hash() and target == INN:   # made at the menu
		made.append(_ahead)
		_ahead = null
	drop_ahead()
	if made:
		pass
	elif _unseen:   # here, though it holds a frame for long: a worker waits a frame for every mesh it reads back, which took 5 s
		make.call()
	else:
		_task = Job.start(make)
	while (_task != -1 and not Job.done(_task)) or not _warmed:
		build_progress = move_toward(build_progress, 0.25, get_process_delta_time() * 0.1)
		await get_tree().process_frame
	if _task != -1:
		Job.finish(_task)
		_task = -1
	_next = made[0]
	_mark("made")
	_next.process_mode = Node.PROCESS_MODE_DISABLED   # nothing moves, falls or thinks until it is shown; its bodies stay out of physics
	if _next is Node3D:
		(_next as Node3D).visible = false
	get_tree().node_added.connect(_keep_static)
	get_tree().root.add_child(_next)
	get_tree().current_scene = _next   # before the build goes on: world.gd reads it in _ready
	_keep_hidden()
	if _next.has_signal("built") and not _next.get("is_built"):
		await _next.built
	_mark("built")
	active = false
	build_progress = 1.0
	get_tree().node_added.disconnect(_keep_static)
	_keep_hidden()
	# The road and the town load (world.gd) with the live view still up, not on the drive. Only the world and the yard's snow map run for it; the rest of the new scene stays still.
	var world := _next.get_node_or_null("World")
	var running := [world, SnowTrails.inst].filter(func(n): return n != null and _next.is_ancestor_of(n))
	for n in running:
		n.process_mode = Node.PROCESS_MODE_ALWAYS
	var w_wait := 0.0
	while world and world.has_method("settled") and not world.settled(false) and w_wait < WORLD_MAX:
		var t1 := Time.get_ticks_usec()
		await get_tree().process_frame
		w_wait += (Time.get_ticks_usec() - t1) / 1000000.0
		_goal = maxf(_goal, lerpf(BUILD_END, WORLD_END, world.load_progress()))
	var guests := get_tree().get_first_node_in_group("guests_mgr")
	while guests and guests.seating:
		await get_tree().process_frame
	for n in running:
		if is_instance_valid(n):
			n.process_mode = Node.PROCESS_MODE_INHERIT
	if SnowTrails.inst:
		SnowTrails.inst.rush = false   # (world.gd settled set them)
		SnowTrails.inst.hold = false
	if world:
		print("loading: the world settled in %.1f s (%s)" % [w_wait, "ok" if w_wait < WORLD_MAX else "gave up waiting"])
	_goal = WORLD_END
	_mark("world")
	_keep_hidden()
	# The swap. The new inn's first frames are heavy (first draw, every system's first tick): the view covers them.
	if _cam:
		_cam.queue_free()
		_cam = null
	NightClock.hold = -1.0
	if is_instance_valid(old) and old != _next:
		await _clear(old)   # its WorldEnvironment leaves, the new scene's takes over
	_goal = 0.95
	_mark("cleared")
	if is_instance_valid(_next_cam):
		_next_cam.make_current()
	if _unseen:
		get_viewport().scaling_3d_scale = UNSEEN_SCALE
	get_viewport().disable_3d = false
	await _reveal()
	_goal = 0.98
	_mark("shown")
	if _unseen:
		Engine.max_fps = UNSEEN_FPS * 2
	_next.process_mode = Node.PROCESS_MODE_INHERIT
	Rank.refresh(get_tree())   # _keep_static kept what is not earned yet in the physics: invisible walls in the yard
	for l in _hidden:
		if is_instance_valid(l):
			l.visible = true
	var waited := 0.0
	var smooth := 0
	while smooth < 3 and waited < SETTLE_MAX:   # shaders compile over the first frames
		var t0 := Time.get_ticks_usec()
		await get_tree().process_frame
		var dt := (Time.get_ticks_usec() - t0) / 1000000.0
		waited += dt
		smooth = smooth + 1 if dt < 0.05 else 0
	_mark("settled")
	for tune: PerfTune in _next.get_children().filter(func(n): return n is PerfTune):
		await tune.batch(budget(12000))
	if world and world.car and world.player:
		await world.car.warm(world.player)
		await ShaderWarm.run(_next, self)
	while Time.get_ticks_msec() - _came < MIN_SHOW * 1000.0:
		await get_tree().process_frame
	_goal = 1.0
	_mark("batched")
	if "--list-materials" in _args:
		var splash: GDScript = load("res://scripts/splash.gd")
		splash.list_materials(_next, splash.GAME, load(splash.WARM).get_meta("kinds"))
	if _view:
		_view.done()
	Engine.max_physics_steps_per_frame = catch_up
	covering = false
	print("loading: %.1f s, %d frames, %d over 50 ms, %d over 100 ms, the worst %.0f ms" % [_frames.reduce(func(a, b): return a + b, 0.0), _frames.size(), _frames.filter(func(f): return f > 0.05).size(),
		_frames.filter(func(f): return f > 0.1).size(), _frames.max() * 1000.0])
	if _curtain:
		visible = false
		get_viewport().scaling_3d_scale = Quality.scale()   # full size again
		Engine.max_fps = UNSEEN_FPS
		await _steady()   # the game draws under the curtain first, or its first frames would show through the fade
		Quality.display()
		_mark("steady")
		_end_song()
		print("loading: s since it came up: %s" % ", ".join(_marks))
		await _curtain.lift({"do": "arrive", "secs": ARRIVE})
		Boot.drop_curtain()
		queue_free()
		return
	_end_song()
	var t := create_tween().set_ignore_time_scale(true).set_parallel()
	if _view:
		_view.leave(t, ARRIVE)
	t.tween_property(_fade, "color:a", 0.0, ARRIVE)
	await t.finished
	queue_free()


## It fades as the game comes up, and outlives this screen by a moment; the night's own music waits its rest from here.
func _end_song() -> void:
	if not is_instance_valid(_song):
		return
	var m := _song
	_song = null
	Sfx.rest_music()
	m.reparent(GameState)
	var t := m.create_tween().set_ignore_time_scale(true)
	t.tween_property(m, "volume_db", -60.0, SONG_OUT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(m.queue_free)


## Wait until the game's frames come evenly: STEADY in a row close to the usual one, or STEADY_MAX seconds.
func _steady() -> void:
	var usual := 0.02
	var good := 0
	var t0 := Time.get_ticks_usec()
	var last := t0
	while good < STEADY and Time.get_ticks_usec() - t0 < STEADY_MAX * 1000000.0:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var dt := (now - last) / 1000000.0
		last = now
		usual = lerpf(usual, dt, 0.1)
		good = good + 1 if dt < maxf(usual * 1.6, 0.012) else 0


## The scene's visible parts, the inn's furniture one by one: what the swap takes down or puts up a few a frame.
func _parts(scene: Node) -> Array:
	var out: Array = []
	for path in [".", "Inn", "Inn/Model", "World"]:   # World: the road (world.gd hid it while it loaded)
		var at := scene.get_node_or_null(path)
		for c in at.get_children() if at else []:
			if c is Node3D and not (path == "." and c.name == "Inn") and not (path == "Inn" and c.name == "Model"):
				out.append(c)
	return out


## Free the old scene a little each frame. Freeing it whole, still visible, took up to 3 s in one frame.
func _clear(old: Node) -> void:
	old.process_mode = Node.PROCESS_MODE_DISABLED
	if old is Node3D:
		(old as Node3D).visible = false
	await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	for c in _parts(old):
		if is_instance_valid(c):
			c.free()
		if Time.get_ticks_usec() - t0 > budget(6000):
			await get_tree().process_frame
			t0 = Time.get_ticks_usec()
	old.free()


## Show the new scene a few parts a frame (under the view), so its first draw is not one long frame.
func _reveal() -> void:
	if not _next is Node3D:
		return
	var road = _next.get_node("World").road if _next.has_node("World") else null
	if road:
		road.visible = true
	var hidden := _parts(_next).filter(func(c): return c.visible)
	for c in hidden:
		c.visible = false
	(_next as Node3D).visible = true
	var per := maxi(1, ceili(hidden.size() / 40.0))
	for i in hidden.size():
		_goal = lerpf(0.95, 0.98, float(i) / hidden.size())
		hidden[i].visible = true
		if i % per == per - 1:
			await get_tree().process_frame


## Static colliders join physics as the hidden scene makes them, not all at once when it is shown (that took 160 ms).
## They never move, so nothing changes by having them in early.
func _keep_static(n: Node) -> void:
	if n is StaticBody3D and _next and _next.is_ancestor_of(n):
		(n as StaticBody3D).disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE


## While the new scene builds: our camera stays the view (the keeper's is kept for later) and its HUD stays hidden.
func _keep_hidden() -> void:
	if _next == null or not _next.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	var c := get_viewport().get_camera_3d()
	if _cam and c != _cam:
		_next_cam = c
		_cam.make_current()
	for l in _next.find_children("*", "CanvasLayer", true, false):
		if l.visible:
			l.visible = false
			_hidden.append(l)


func _tween(obj: Object, prop: String, to: float, secs: float) -> void:
	var t := create_tween().set_ignore_time_scale(true)
	t.tween_property(obj, prop, to, secs)
	await t.finished
