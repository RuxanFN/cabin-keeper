class_name LoadingScreen
extends CanvasLayer
## The loading screen `GameState.travel` puts up between scenes (the title into the game). It loads the next scene on a worker
## thread (`ResourceLoader.load_threaded_request`) and shows its real progress.
## The picture: the inn late at night from out front, square on to the porch: the gable's string lights, warm windows and
## the porch glow, chimney smoke, stars and light snow, the camera creeping in very slowly. It is the scene we are leaving,
## seen through a camera of our own: the title already has the inn, yard, woods and sky up, so the screen costs no building
## (building its own copy froze for 2 s). A scene without an `Inn` gets a plain night backdrop.
## The view stays live while the new scene is made: it is instanced and prepared (`prepare()`) on a worker thread, then
## built hidden, with its processing off, while the old one goes on (snow, smoke, the creep). A scene that has a `built`
## signal spreads its build over frames (`LoadingScreen.step`), so the view and the lights keep moving. Its road and town
## (world.gd) load next, still behind the live view, only the world and the snow map running. Then a still of
## the view covers the swap and crossfades into the keeper's.
## The progress is a string of lights hung across the bottom right: a bulb lights for every tenth of the load. A keeper's
## tip sits bottom left, a new one every TIP_SECS.
## `--loading-shot <png>` saves a screenshot a moment after the screen comes up (`-- --title --check --loading-shot x.png`).

const CAM_FROM := Vector3(1.0, 3.0, 17.0)   ## out front on the path, inside the fence, a little above eye height
const CAM_TO := Vector3(1.0, 2.9, 16.3)
const LOOK_AT := Vector3(1.0, 2.3, 0.0)       ## the cabin square in the middle
const HOUR := 23.5            ## NightClock.hold: deep night, the moon up and the stars out
const DIP_OUT := 0.3          ## a quick dip from the old view...
const DIP_IN := 0.5           ## ...up into the loading screen
const ARRIVE := 0.8           ## the loading screen fades off the new scene
const LOAD_PART := 0.45       ## the lights' share for the threaded load...
const BUILD_END := 0.7        ## ...then the new scene's build up to here...
const WORLD_END := 0.92       ## ...then the road and the town loading, still behind the live view; the swap and the settle fill the rest
const SETTLE_MAX := 2.0       ## seconds to wait at most for the new scene's frames to come smoothly
const WORLD_MAX := 30.0       ## seconds to wait at most for the world's road and town to load (world.gd settled)
const MIN_SHOW := 2.4         ## seconds the screen stays up at least, so it never flashes past
const FILL_RATE := 0.85       ## how fast the lights catch up with the real progress (per second)
const BULBS := 10
const TIP_SECS := 7.0
const NIGHT := Color(0.04, 0.05, 0.09)
const AMBER := Color("#F2C14E")
const GLASS := Color(0.62, 0.68, 0.8, 0.28)
const WIRE := Color(0.09, 0.07, 0.07, 0.9)
const TIPS := [
	"Your notebook (J) keeps the night's jobs, recipes and notes.",
	"Stir the soup in steady circles, then season it: salt first, herbs after.",
	"Set the lantern down with G. E picks it up again.",
	"E on a curtain draws it shut or opens it.",
	"Old Halvard pays a quarter more for fish than the notebook does.",
	"Porch visitors never come in. The polar bear would like a fish.",
	"A resident with a \"!\" over their head has something to ask you.",
	"Light the bonfire out back with a log to warm up in the yard.",
	"Snow left on the porch tonight is still there tomorrow night.",
	"Wolves only call in the small hours.",
	"Crouch, and the chickadees let you come closer.",
	"B opens the shop and Decorate. The first look in each category is free.",
	"Fresh from the sauna, the hole in the pond ice makes a bracing plunge.",
	"Tap T to skip a tutorial step, hold it to skip them all.",
]

static var active := false     ## a loading screen is covering the new scene's build: builds may spread over frames
static var build_progress := 0.0
static var covering := false   ## from the build until the picture fades: PerfTune leaves the merge to this screen

static var _warm: Array[Material] = []


## The shaders written in code, each one for all, so it compiles once.
static func code_shaders() -> Array[Shader]:
	return [Cooking.soup_shader(), NpcPrints.shader(), PadSplitGpu.shader(), load("res://scripts/pad_cozy.gdshader")]


## Compile every shader once and keep it: each compile held the frame for up to 100 ms as the inn's systems first used
## theirs. One a frame while the first loading screen reads its scene; the title's own are in already (splash.gd).
func _warm_shaders() -> void:
	if _warm:
		return
	for spec in [["", false], ["", true], [Hands.OWN[0], false]]:
		Hands.clone_item(spec[0], spec[1])   # the keeper's hand models (kept in Hands): 100 ms when the player first asked
		await get_tree().process_frame
	var all := code_shaders()
	for f in ResourceLoader.list_directory("res://shaders"):
		if f.ends_with(".gdshader"):
			all.append(load("res://shaders/" + f))
	for s in all:
		var m := ShaderMaterial.new()
		m.shader = s
		_warm.append(m)
		await get_tree().process_frame
	# the built-in material variants the inn's systems make in code: each compiled as it was first used, 60-160 ms a time
	var hands := Hands.new()
	for n: Node3D in [Tutorial.make_gem(), hands._make_arm({"pose": "grip", "at": Vector3.ZERO, "dir": Vector3.BACK}, false)]:
		if n == null:
			continue
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				_warm.append(mi.get_active_material(i))
		n.free()
	hands.free()


var target := ""
var _args := OS.get_cmdline_user_args()
var _cam: Camera3D
var _ui: Control
var _lights: Control
var _tip: PixelHud.Words
var _tip_i := 0
var _fade: ColorRect
var _glow: GradientTexture2D
var _loading := false
var _building := false
var _still: TextureRect      ## the last frame of the loading view, over the new scene's first frames
var _next: Node              ## the new scene while it builds, hidden
var _next_cam: Camera3D      ## the camera the new scene made current while building (the keeper's)
var _hidden: Array[CanvasLayer] = []   ## the new scene's HUD layers, hidden until it is shown
var _shown := 0.0             ## progress the lights show, 0..1; never ahead of the real load
var _goal := 0.0              ## past the build: how far the swap and the settle have got
var _up := 0.0                ## real seconds the screen has been up
var _tip_t := 0.0
var _t := 0.0
var _shot_done := false
var _warmed := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	if "--loading-shot" in _args and "--text" in _args:   # the shot at a text size: 0 Normal, 1 Large, 2 Largest
		GameState.settings["text"] = int(_args[_args.find("--text") + 1])
	_fade = ColorRect.new()
	_fade.color = Color(NIGHT, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	var ok := ResourceLoader.load_threaded_request(target, "PackedScene", true) == OK
	if not ok:
		push_error("loading screen: can't load %s" % target)
	await _tween(_fade, "color:a", 1.0, DIP_OUT)
	if not ok:
		_leave(null)
		return
	var host := get_tree().current_scene
	if host and host.get_node_or_null("Inn"):
		_cam = Camera3D.new()
		_cam.fov = 34.0   # a long lens flattens the cabin into a picture
		host.add_child(_cam)
		_cam.make_current()
		for l in host.find_children("*", "CanvasLayer", true, false):
			l.visible = false   # the title's menu, the game's HUD
	else:
		var bg := ColorRect.new()
		bg.color = NIGHT
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
	_build_ui()
	move_child(_fade, -1)
	_loading = true
	_process(0.0)   # the camera is in place before the first frame shows
	await get_tree().process_frame   # the new view's first frames (shadows, shaders) render under the dark
	await get_tree().process_frame
	await _tween(_fade, "color:a", 0.0, DIP_IN)
	await _warm_shaders()
	_warmed = true


func _process(dt: float) -> void:
	if not _loading and not _building:
		return
	var real_dt := dt / maxf(Engine.time_scale, 0.001)   # --check runs the title at time_scale 4
	_up += real_dt
	_t += real_dt
	if _building:
		_shown = move_toward(_shown, maxf(_goal, LOAD_PART + (BUILD_END - LOAD_PART) * build_progress), real_dt * FILL_RATE)
		_tick_ui(real_dt)
		_keep_hidden()
	if _cam:
		NightClock.hold = HOUR
		_cam.position = CAM_FROM.lerp(CAM_TO, smoothstep(0.0, 40.0, _t))   # a slow creep in, never quite still
		_cam.look_at(LOOK_AT, Vector3.UP)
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
	_shown = move_toward(_shown, real * LOAD_PART, real_dt * FILL_RATE)
	_tick_ui(real_dt)
	if "--loading-shot" in _args and not _shot_done and _up > 1.6:
		_shot_done = true
		var path := _args[_args.find("--loading-shot") + 1]
		get_viewport().get_texture().get_image().save_png(path)
		print("loading screen shot saved to %s" % path)
	if st == ResourceLoader.THREAD_LOAD_LOADED and _shown >= LOAD_PART and _up >= MIN_SHOW and _warmed:
		_loading = false
		_leave(ResourceLoader.load_threaded_get(target))


func _input(e: InputEvent) -> void:
	if e is InputEventKey or e is InputEventMouseButton:
		get_viewport().set_input_as_handled()   # nothing reaches the old or new scene while this is up


func _tick_ui(real_dt: float) -> void:
	_tip_t += real_dt
	if _tip_t >= TIP_SECS:
		_tip_t = 0.0
		_next_tip()
	_lights.queue_redraw()


## Spread a build over frames under the loading screen: `await LoadingScreen.step(0.4)` sets the lights' build share and
## waits a frame. Without a loading screen it returns at once, so a direct launch (`-- --inn`) builds in one go.
static func step(progress: float) -> void:
	if not active:
		Boot.pump()   # behind the splash
		return
	build_progress = progress
	await (Engine.get_main_loop() as SceneTree).process_frame


## Make the new scene behind the live loading view, then swap. The screen never goes blank.
func _leave(packed: PackedScene) -> void:
	var old := get_tree().current_scene
	if _cam == null:   # no live view (no inn to look at, or the load failed): a plain dark cover
		await _tween(_fade, "color:a", 1.0, DIP_OUT)
	_quiet_old(old)
	var catch_up := Engine.max_physics_steps_per_frame
	Engine.max_physics_steps_per_frame = 1   # a slow frame must not buy eight physics steps for the next one (nothing plays under here)
	_building = true
	covering = true
	active = true
	build_progress = 0.0
	if packed == null:
		packed = load(target)
	var made: Array[Node] = []   # instanced and prepared off the tree on a worker thread, so the view never waits for it
	var task := WorkerThreadPool.add_task(func():
		var n := packed.instantiate()
		if n.has_method("prepare"):
			n.prepare()
		made.append(n))
	while not WorkerThreadPool.is_task_completed(task):
		build_progress = move_toward(build_progress, 0.25, get_process_delta_time() * 0.1)
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	_next = made[0]
	_next.process_mode = Node.PROCESS_MODE_DISABLED   # nothing moves, falls or thinks until it is shown; its bodies stay out of physics
	if _next is Node3D:
		(_next as Node3D).visible = false
	get_tree().node_added.connect(_keep_static)
	get_tree().root.add_child(_next)
	get_tree().current_scene = _next   # before the build goes on: world.gd reads it in _ready
	_keep_hidden()
	if _next.has_signal("built") and not _next.get("is_built"):
		await _next.built
	active = false
	build_progress = 1.0
	get_tree().node_added.disconnect(_keep_static)
	_keep_hidden()
	# The road and the town load (world.gd) with the live view still up, not under the still (it sat frozen there for 8 s)
	# and not on the drive. Only the world and the yard's snow map run for it; the rest of the new scene stays still.
	var world := _next.get_node_or_null("World")
	var running := [world, SnowTrails.inst].filter(func(n): return n != null and _next.is_ancestor_of(n))
	for n in running:
		n.process_mode = Node.PROCESS_MODE_ALWAYS
	var w_wait := 0.0
	while world and world.has_method("settled") and not world.settled() and w_wait < WORLD_MAX:
		var t1 := Time.get_ticks_usec()
		await get_tree().process_frame
		w_wait += (Time.get_ticks_usec() - t1) / 1000000.0
		_goal = maxf(_goal, lerpf(BUILD_END, WORLD_END, world.load_progress()))
	for n in running:
		if is_instance_valid(n):
			n.process_mode = Node.PROCESS_MODE_INHERIT
	if SnowTrails.inst:
		SnowTrails.inst.rush = false   # (world.gd settled set it)
	if world:
		print("loading: the world settled in %.1f s (%s)" % [w_wait, "ok" if w_wait < WORLD_MAX else "gave up waiting"])
	_goal = WORLD_END
	_keep_hidden()
	# The swap. The new inn's first frames are heavy (first draw, every system's first tick), so a still of the loading view
	# covers them, the lights still moving on it. Running on live from this camera drew the whole inn at about 10 fps.
	while _shown < WORLD_END:
		await get_tree().process_frame
	if _ui and _cam and DisplayServer.get_name() != "headless":   # (headless has no picture)
		_ui.visible = false   # the still is the view alone: with the words in it, the live tip drew over an old one
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		_ui.visible = true
		_still = TextureRect.new()
		_still.texture = ImageTexture.create_from_image(img)
		_still.set_anchors_preset(Control.PRESET_FULL_RECT)
		_still.stretch_mode = TextureRect.STRETCH_SCALE
		_still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_still.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_still)
		move_child(_still, 0)
	if _cam:
		_cam.queue_free()
		_cam = null
	NightClock.hold = -1.0
	if is_instance_valid(old) and old != _next:
		await _clear(old)   # its WorldEnvironment leaves, the new scene's takes over
	_goal = 0.95
	if is_instance_valid(_next_cam):
		_next_cam.make_current()
	await _reveal()
	_goal = 0.98
	_next.process_mode = Node.PROCESS_MODE_INHERIT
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
	for tune: PerfTune in _next.get_children().filter(func(n): return n is PerfTune):
		await tune.batch(12000)
	_goal = 1.0
	while _shown < 1.0:   # the last bulb lights only once the game is really ready
		await get_tree().process_frame
	Engine.max_physics_steps_per_frame = catch_up
	_building = false
	covering = false
	var t := create_tween().set_ignore_time_scale(true).set_parallel()
	for c in get_children():
		t.tween_property(c, "modulate:a", 0.0, ARRIVE)
	t.tween_property(_fade, "color:a", 0.0, ARRIVE)
	await t.finished
	queue_free()


## The old scene's inn goes on for the picture, but its insides stop: its Cooking and Cocoa hung their prompts on the new
## scene's guests (found by group), and once it was freed those errored every physics frame.
func _quiet_old(old: Node) -> void:
	var inn := old.get_node_or_null("Inn") if old else null
	for n in inn.get_children() if inn else []:
		if n is Cooking or n is Cocoa or n is Cat or n is Frost or n is Decor or n.name == "Use":
			n.process_mode = Node.PROCESS_MODE_DISABLED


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
		if Time.get_ticks_usec() - t0 > 6000:
			await get_tree().process_frame
			t0 = Time.get_ticks_usec()
	old.free()


## Show the new scene a few parts a frame (under the still), so its first draw is not one long frame.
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


# --- the words and the lights ---------------------------------------------------------------------

func _build_ui() -> void:
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ui)
	var shade := TextureRect.new()   # the bottom fifth darkens a little so the words read over the snow
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([Color(0.03, 0.03, 0.06, 0.0), Color(0.03, 0.03, 0.06, 0.55)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	shade.texture = gt
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.anchor_left = 0.0
	shade.anchor_right = 1.0
	shade.anchor_top = 0.72
	shade.anchor_bottom = 1.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(shade)
	var gg := Gradient.new()   # a small warm halo for a lit bulb
	gg.offsets = PackedFloat32Array([0.0, 1.0])
	gg.colors = PackedColorArray([Color(AMBER, 0.32), Color(AMBER, 0.0)])
	_glow = GradientTexture2D.new()
	_glow.gradient = gg
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	_glow.width = 64
	_glow.height = 64
	_lights = Control.new()
	_lights.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lights.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lights.draw.connect(_draw_lights)
	_ui.add_child(_lights)
	var tip_box := PixelUi.fit(VBoxContainer.new(), Vector2.ZERO, 3) as VBoxContainer   # floating like the HUD: outlined pixel words
	tip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip_box.anchor_top = 1.0
	tip_box.anchor_bottom = 1.0
	tip_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var k := PixelUi.px()
	tip_box.offset_left = floorf(_margin().x / k) * k
	tip_box.offset_bottom = -floorf(_margin().y / k) * k
	_ui.add_child(tip_box)
	tip_box.add_child(PixelHud.text("KEEPER'S TIP", PixelUi.GOLD))
	_tip_i = randi() % TIPS.size()
	_tip = PixelHud.text(TIPS[_tip_i], PixelUi.CREAM, true)
	_tip.wrap = 280   # art pixels: about half the screen
	tip_box.add_child(_tip)


func _next_tip() -> void:
	var t := create_tween().set_ignore_time_scale(true)
	t.tween_property(_tip, "modulate:a", 0.0, 0.4)
	t.tween_callback(func():
		_tip_i = (_tip_i + 1) % TIPS.size()
		_tip.text = TIPS[_tip_i])
	t.tween_property(_tip, "modulate:a", 1.0, 0.5)


## Screen margins: 6% of the width (at least 28 px) and 7% of the height.
func _margin() -> Vector2:
	var s := _ui.get_viewport_rect().size
	return Vector2(maxf(28.0, roundf(s.x * 0.06)), maxf(20.0, roundf(s.y * 0.07)))


## One art pixel in screen pixels: whole numbers only, so the lights stay crisp at every resolution.
func _px() -> float:
	var s := _lights.size
	return maxf(2.0, roundf(minf(s.x, s.y) / 200.0))


## The string of lights: a dark wire swagged between three tacks, a bulb hanging from it every 9 art pixels, lit left to
## right as the load goes on. The bulb being lit fades up; lit bulbs breathe a little.
func _draw_lights() -> void:
	var px := _px()
	var m := _margin()
	var s := _lights.size
	var step := 9
	var span := step * (BULBS - 1) + 6         # art pixels from the first tack to the last
	var x0 := s.x - m.x - span * px
	var y0 := s.y - m.y - 14.0 * px             # the tack line; the bulbs hang below it
	var swags := 2
	var sag := 3.0
	var wire_y := func(i: float) -> float:      # art-pixel x along the string -> sag in art pixels
		var k := fposmod(i / (span / float(swags)), 1.0)
		return sag * 4.0 * k * (1.0 - k)
	for i in span + 1:
		var y: float = roundf(wire_y.call(float(i)))
		_lights.draw_rect(Rect2(x0 + i * px, y0 + y * px, px, px), WIRE)
	for i in swags + 1:   # tacks
		var tx := x0 + roundf(i * span / float(swags)) * px
		_lights.draw_rect(Rect2(tx - px, y0 - px, px * 3.0, px * 2.0), Color(0.16, 0.11, 0.09))
	var lit := _shown * BULBS
	for b in BULBS:
		var ax := 3 + b * step
		var ay: float = roundf(wire_y.call(float(ax)))
		var bx := x0 + (ax - 1) * px
		var by := y0 + (ay + 1.0) * px
		var k := clampf(lit - b, 0.0, 1.0)
		var breathe := 0.5 + 0.5 * pow(0.5 + 0.5 * sin(_t * 2.4 - b * 0.7), 2.0)   # a soft glow travels along the lit bulbs
		if k > 0.0:
			var gw := px * 14.0
			_lights.draw_texture_rect(_glow, Rect2(bx + px * 1.5 - gw * 0.5, by + px * 2.5 - gw * 0.5, gw, gw), false, Color(1, 1, 1, k * breathe))
		_lights.draw_rect(Rect2(bx + px, by, px, px), Color(0.2, 0.15, 0.12))   # the socket, then 3x2 of glass and a tip
		var glass := GLASS.lerp(Color(AMBER, 1.0), k * breathe)
		_lights.draw_rect(Rect2(bx, by + px, px * 3.0, px * 2.0), glass)
		_lights.draw_rect(Rect2(bx + px, by + px * 3.0, px, px), glass)
		if k > 0.0:   # the hot spot
			_lights.draw_rect(Rect2(bx, by + px, px, px), Color(PixelUi.CREAM, k * 0.85))
