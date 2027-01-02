extends Node
## The game's main scene: the Godot logo, the KC Interactive splash, then the title, as one camera move.
## Biscuit taps a snow globe, its snow swirls up, and the camera goes through the glass and between the letters into the little
## cabin's own night, which is the menu's. boot.gd draws the pictures. Here:
##   logo   the Godot screen, still and silent, while the title's scripts load on a worker (at least LOGO_MIN).
##   show   the splash, 4 s, once. The title is built behind it, then shown a few parts a frame (its first draw compiles shaders).
##   land   the snow clears off the live title, whose camera flies in and slows into the menu.
## With the curtain (curtain_show.gd) the splash plays at once, whatever is loading, and comes out on a picture of the menu's view
## (menu_wait.gd), which stays until the live one is ready behind it. Nothing may make the splash wait (Kevin, 2026-12-31).
## Without one (it can fail, or not be there) loading would freeze the film, so all of it comes first, behind the Godot screen and the
## word "Loading", and the film then runs straight into the live menu.
## It can't be skipped (Kevin, 2026-12-29): the game is read behind it, or the loading screen would take that much longer. Nothing here may name a heavy script (Cheats, Guest, LoadingScreen...): see boot.gd.
## Launch flags that mean "go straight to a scene" (`Boot.DIRECT`) skip it all, unless `--title` is given.

const TITLE := "res://scenes/title.tscn"
const MAIN := "res://scenes/main.tscn"
const LOGO_MIN := 1.5      ## seconds the Godot screen is up, the engine's own start included
const CUT := 116 / 30.0     ## between the letters, in the thick of the snow: the live title comes out of it
const BUILD := 0.45        ## the title's build starts here, once the splash has faded in
const REVEAL := 1.9        ## the title is first drawn from here, behind the picture: its first frames take 0.1 s each, so they come while only the snow moves
const BLEND := 0.5         ## the snow clears off the live title
const FLY := 2.5           ## the title's camera slows into the menu
const FROM := 0.9          ## how far back it starts (`title.far`)
const T_UI := 1.15         ## the menu comes up, seconds into the landing
const WARM := "res://assets/splash/materials.res"   ## one of each kind of material in the title: `-- --list-materials` writes it (`list_materials`)
const GAME := "res://assets/splash/game_materials.res"   ## the same for the inn, the road and the town, less what the title has: written behind the loading screen (loading_screen.gd)
const SMOOTH := 3          ## smooth frames in a row that say the title is ready...
const WAKE := 0.6          ## under the curtain: the most seconds to wait for SMOOTH
## The cabin's furniture (InnDress.lib_path), read beside the title's scripts, which take as long
const LIBS := ["clay_furniture.glb", "clay_cabin.glb", "furniture.gltf", "decor.gltf", "extras.gltf", "items.gltf", "props.gltf", "kitchen.glb", "treats.glb", "clay_snowman.glb", "clay_inside.glb", "clay_beds.glb", "clay_lamps.glb"]
const SOLID := preload("res://scripts/static_collision.gd")
const BUFFERS := 4         ## `_make_buffers`
const SORT_MS := 50        ## ms of sorting collision shapes a frame, which only the curtain hides
const FIRST := 4.0         ## s after the start the reading begins, though the curtain is not up
const FILL_MAX := 40.0     ## s `_fill` may take: a slow computer builds the rest at the menu
const UNSEEN_SCALE := 0.25 ## under the curtain the title is first drawn small (as LoadingScreen.UNSEEN_SCALE): at full size a busy graphics card took 10 s, and the snow stood still
const SETTLE_MAX := 1.5    ## ...or this many seconds: a slow computer never gets three

var _args := OS.get_cmdline_user_args()
var _fast := false         ## --check / --shot: skip the splash after a moment
var _ahead := false        ## the game is being read (GameState.load_ahead)
var _state := ""           ## logo, show, land
var _canvas: Control       ## the pictures
var _hint: Control         ## "Loading...", where there is no curtain
var _sound: AudioStreamPlayer
var _buffers := false      ## `_make_buffers` is done
var _sorted := false       ## the physics has sorted the collision shapes (SOLID.presort)
var _raising := false      ## waiting for the curtain to come up
var _far := false          ## the curtain (curtain.gd) shows the splash, over this window: here the Godot screen stays up under it
var _title: Node
var _tune: AudioStreamPlayer   ## the menu's music, before there is a title
var _job := -1             ## the worker's task: the keepers' bodies for the menu's two photos, a second each
var _kinds: Array = []     ## [class, its properties] of the materials to make up behind the Godot screen
var _kept: Array = []
var _hidden: Array = []    ## the title's parts still to show
var _per := 1              ## how many a frame
var _smooth := 0
var _settle := 0.0
var _over := 0.0           ## how far the live title has come through, 0 to 1
var _land := 0.0           ## seconds into the landing


func _ready() -> void:
	if Boot.is_curtain():
		var show: GDScript = load("res://scripts/curtain_show.gd")
		if show and show.can_instantiate():
			add_child(show.new())
		else:   # at once, so the game does without it
			get_tree().quit(1)
		return
	if Boot.direct():
		load("res://scripts/cheats.gd").install(get_tree())
		# --road / --inn / --world start in the seamless world, whose root is the mountain inn (world.gd)
		var to := "res://scenes/mountain_inn.tscn" if ("--road" in _args or "--inn" in _args or "--world" in _args) else MAIN
		get_tree().change_scene_to_file.call_deferred(to)
		return
	_fast = "--check" in _args or "--shot" in _args
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)   # the logo stands still, and the loading waits for a frame at every read (loading_screen.gd)
	Engine.max_fps = 480
	RenderingServer.set_default_clear_color(Boot.NIGHT)
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(func(): Boot.paint(_canvas.get_canvas_item(), _canvas.size, 1.0 - smoothstep(0.0, 1.0, _over)))
	layer.add_child(_canvas)
	ResourceLoader.load_threaded_request(TITLE)   # its scripts, one thread for 12 s: the longest of it all, so first
	if not _fast:
		_make_buffers()
	if not Boot.curtain and not _fast:
		_say_loading()
	if Boot.curtain:
		_raise()
		while _raising and Time.get_ticks_msec() < FIRST * 1000.0:   # reading at once, on every core, held it up by 1.5 s
			await get_tree().process_frame
	_kinds = kinds_in(WARM)
	Boot.kinds = kinds_in(GAME) if not _fast else []
	if not _fast and ResourceLoader.exists(SOLID.BAKED):
		ResourceLoader.load_threaded_request(SOLID.BAKED)
	if DisplayServer.get_name() != "headless":   # its renderer crashes when two threads make meshes at once
		for l in LIBS:
			ResourceLoader.load_threaded_request("res://assets/models/" + l)
	_state = "logo"


func _process(dt: float) -> void:
	match _state:
		"logo":
			_wait()
		"show":
			Boot.advance()
			if not _far and (not _title or (Boot.time < REVEAL and not _fast)):
				return _canvas.queue_redraw()
			_live()
			if _reveal(dt) and (_at_cut() or _fast):
				_state = "land"
				Quality.display()
				_title._ui.visible = false
				_title._t = 0.0   # the drift starts from the front
				if _title._drone:
					_title._drone.t = 0.0
				if _far:   # the live title shows at once, and the curtain fades off it
					_over = 1.0
					_land = FLY - 1.0   # the picture's camera has flown in already
					_title.show_menu(true)
					Boot.curtain.tell({"do": "land", "secs": BLEND})
		"land":
			if not is_instance_valid(_title):   # already on its way to a game
				return _done()
			Boot.advance()
			_come_in(minf(dt, 0.05))
	if _state:
		_canvas.queue_redraw()


## Behind the Godot screen: one shader a frame (up to 100 ms each, and nothing moves) until the title's scripts are in, then
## the game's once the models are read. Those hold the title up by 3 to 4 s but spare the loading screen 5 to 6. Tried and no better: on
## a worker here (4 s), under the splash's film (no time left there), on a worker at the menu (it stuttered, 105 ms a frame).
func _wait() -> void:
	if _kinds:
		Boot.make_up(_kinds.pop_back())
	elif Boot.kinds and LIBS.all(func(l): return ResourceLoader.load_threaded_get_status("res://assets/models/" + l) != ResourceLoader.THREAD_LOAD_IN_PROGRESS):
		Boot.make_up(Boot.kinds.pop_back())
	elif not _fast and not _sorted and ResourceLoader.load_threaded_get_status(SOLID.BAKED) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		var t0 := Time.get_ticks_msec()
		while not _sorted and Time.get_ticks_msec() - t0 < SORT_MS:
			_sorted = SOLID.presort()
	if ResourceLoader.load_threaded_get_status(TITLE) == ResourceLoader.THREAD_LOAD_IN_PROGRESS or (Time.get_ticks_msec() < LOGO_MIN * 1000.0 and not _fast):
		return
	if not _ahead and not _fast and DisplayServer.get_name() != "headless":
		_ahead = true
		GameState.load_ahead()   # the inn, its road and town: beside the shaders still to come and the film
	if Boot.kinds or (not _fast and not _sorted):   # those stop this thread for up to 0.3 s, which only the curtain or a still picture hides
		return
	if DisplayServer.get_name() != "headless":   # its renderer can't make meshes on two threads at once
		var guest: GDScript = load("res://scripts/guest.gd")
		var robe: GDScript = load("res://scripts/wardrobe.gd")
		var own: Array = robe.OWN.keys()
		_job = Job.start(func(i):
			guest.warm({"tripo": robe.model(own[i], {}), "coat": robe.OWN[own[i]].coat}), own.size(), own.size())
	var dress: GDScript = load("res://scripts/inn_dress.gd")
	for l in dress.LIBS:
		_kept.append(load(dress.lib_path(l)))
	dress.make_grain()
	for sh in [load("res://shaders/soup.gdshader"), load("res://shaders/soup_bit.gdshader"), load("res://shaders/hearth.gdshader"), load("res://scripts/pad_split_gpu.gd").shader()]:
		var m := ShaderMaterial.new()
		m.shader = sh
		_kept.append(m)
	_show.call_deferred()   # after the grain, which Godot draws at the end of this frame


## The curtain plays the splash as soon as it can, and the title loads behind it and the picture it comes out on.
func _raise() -> void:
	_raising = true
	Boot.weather = Boot.pick_weather()
	Boot.curtain.heard.connect(func(what):
		if what == "cut":
			_early_music()
		elif what == "at" and is_instance_valid(_title):   # the live camera goes on from where the picture's is
			_title._t = Boot.curtain.drift.x
			_title.way = Boot.curtain.drift.y
			for s: GPUParticles3D in _title.find_children("ChimneySmoke", "", true, false):   # as tall as the picture's
				s.preprocess = s.lifetime
				s.restart())
	var up: bool = await Boot.curtain.raise({"do": "splash", "volume": _volume(), "weather": Boot.weather, "saved": GameState.load_game()})
	_raising = false
	if not up:
		Boot.open_frames()
		_say_loading()
		return
	_far = true


## No curtain: the Godot screen stays until the film can run without a stop, so it says why.
func _say_loading() -> void:
	_hint = load("res://ui/pixel_hud.gd").text("Loading...")
	_canvas.add_child(_hint)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE)
	_hint.position.y -= _canvas.size.y * 0.12


## The road, the town and the inn, for the menu's drone and for the game, go in behind the picture of the menu. At the menu they froze it for up to a second at a time, for 12 s (Kevin, 2026-12-31: "stutters like crazy").
func _fill() -> void:
	var world: GDScript = load("res://scripts/world.gd")
	var ls: GDScript = load("res://scripts/loading_screen.gd")
	var t0 := Time.get_ticks_msec()
	ls._unseen = true   # bigger pieces a frame
	get_viewport().disable_3d = true   # the graphics card is the curtain's
	while Time.get_ticks_msec() - t0 < FILL_MAX * 1000.0 and is_instance_valid(_title):
		if _title.fill() and world.build_ahead() and ls.made_ahead():
			break
		await get_tree().process_frame
	ls._unseen = false
	get_viewport().disable_3d = false
	if is_instance_valid(_title) and _title.fill():
		await _title._drone.warm()


func _volume() -> float:
	return Sfx._db(float(GameState.settings.get("sfx", 0.8)) / 0.8)


func _show() -> void:
	if _fast:
		Quality.display()
	else:   # the title is built and first drawn behind the still Godot screen: its first frames keep the graphics card from the curtain too
		_state = "build"
		while not _buffers:
			await get_tree().process_frame
		_build()
		get_viewport().scaling_3d_scale = UNSEEN_SCALE
		await get_tree().process_frame
		_live()
		while not _reveal(get_process_delta_time()):
			await get_tree().process_frame
		while _raising:
			await get_tree().process_frame
		await _fill()
		_settle = 0.0
		_smooth = 0
		_full()
	_state = "show"
	if _far:
		return
	if _hint:
		_hint.queue_free()
	get_viewport().disable_3d = not _fast   # until REVEAL: the graphics card is the film's
	Boot.play()
	_sound = AudioStreamPlayer.new()
	_sound.stream = load("res://assets/splash/splash.wav")
	_sound.volume_db = _volume()
	add_child(_sound)
	if _fast:
		return _build()
	_sound.play()
	if _title:
		return
	get_tree().create_timer(BUILD).timeout.connect(_build)


## The title at its full size and frame rate again, just before it is seen.
func _full() -> void:
	Quality.display()
	get_viewport().scaling_3d_scale = Quality.scale()


## Godot copies pictures to the graphics card through upload buffers that it makes when it needs them and then keeps: 512 MB for an
## 8192 x 8192 picture, and one more whenever the others are busy. Making one as the town started to load stopped every program's
## drawing for 0.03 to 0.25 s, the curtain's too. So the few it ends up with are made here, where nothing moves.
func _make_buffers() -> void:
	var img := Image.create_empty(8192, 8192, true, Image.FORMAT_BPTC_RGBA)
	var job := WorkerThreadPool.add_group_task(func(_i): ImageTexture.create_from_image(img), BUFFERS, BUFFERS, true)
	while not WorkerThreadPool.is_group_task_completed(job):   # they wait for this thread's drawing
		await get_tree().process_frame
	WorkerThreadPool.wait_for_group_task_completion(job)
	_buffers = true


## The title behind the picture. The build holds the main thread, so Boot draws meanwhile (`Boot.pump`).
func _build() -> void:
	if _fast:
		RenderingServer.viewport_set_active(get_viewport().get_viewport_rid(), false)
		Boot.hold(true)
		get_tree().node_added.connect(_tick)
	_join()
	_title = load(TITLE).instantiate()
	get_tree().root.add_child(_title)
	get_tree().current_scene = _title
	_title._music.stop()   # it starts as the camera comes out of the snow
	_title._ui.visible = false
	_title.far = 0.0 if _far else FROM
	for path in [".", "Inn", "Inn/Model"]:
		for c in _title.get_node(path).get_children():
			if c is Node3D and c.visible and c.name != "Inn" and c.name != "Model":
				c.visible = false
				_hidden.append(c)
	var slow := func(c: Node) -> bool: return c is Light3D or not c.find_children("*", "GPUParticles3D", true, false).is_empty() or c is GPUParticles3D
	_hidden = _hidden.filter(func(c): return not slow.call(c)) + _hidden.filter(slow)   # `_reveal` takes them from the end: these first, well before the dive
	get_viewport().disable_3d = true   # and nothing in it moves, until REVEAL
	_title.process_mode = Node.PROCESS_MODE_DISABLED
	_hand_over.call_deferred()   # behind everything the build put off


## The scene draws the picture itself again.
func _hand_over() -> void:
	if not _fast:
		load("res://scripts/guest.gd").drop_bare()
		return
	get_tree().node_added.disconnect(_tick)
	_canvas.queue_redraw()   # or the picture from before the build flashes up for a frame
	Boot.hold(false)
	load("res://scripts/guest.gd").drop_bare()
	RenderingServer.viewport_set_active(get_viewport().get_viewport_rid(), true)


## Every node that joins the tree gives the picture a chance to move on.
func _tick(_n: Node) -> void:
	Boot.pump()


## Waits for the worker, which itself waits on this thread's drawing.
func _join() -> void:
	if _job == -1:
		return
	while not Job.done(_job):
		Boot.pump()
		RenderingServer.force_sync()
		OS.delay_msec(2)
	Job.finish(_job)
	_job = -1


func _exit_tree() -> void:
	_join()   # quit during the splash


## The splash's last frame is up. The curtain says so itself: its opening round may have had a little to go.
func _at_cut() -> bool:
	return Boot.curtain.said("cut") or not Boot.curtain.alive() if _far else Boot.time >= CUT


## The title runs and draws, behind the picture.
func _live() -> void:
	get_viewport().disable_3d = false
	_title.process_mode = Node.PROCESS_MODE_INHERIT
	_title._ui.visible = true   # drawing the menu the first time takes 0.1 s


## A few more of the title's parts each frame, then wait for its frames to come smoothly. True when it is ready.
func _reveal(dt: float) -> bool:
	if _hidden:
		_per = _per * 2 if _state == "build" or dt < 0.05 and (_far or Boot.time > CUT) else 1   # one at a time while there is time for it; under the curtain nobody sees a slow frame
		for i in mini(_per, _hidden.size()):
			var c = _hidden.pop_back()
			if is_instance_valid(c):
				c.visible = true
		return false
	_settle += dt
	_smooth = _smooth + 1 if dt < 0.05 else 0
	return _smooth >= SMOOTH or _settle >= (WAKE if _far else SETTLE_MAX)


## Out of the snow: the live title, its camera flying in and slowing into the menu.
func _come_in(dt: float) -> void:
	if _tune:
		_title.take_music(_tune)
		_tune = null
	elif not _title._music.playing:
		_music_in(_title._music)
	_over = minf(1.0, _over + dt / BLEND)
	_land += dt
	if _fast:
		_land = FLY
	_title.far = 0.0 if _far else FROM * pow(1.0 - minf(1.0, _land / FLY), 2.6)
	if not _title._ui.visible and _land >= T_UI:
		_title.show_menu()
	if _land >= FLY and _over >= 1.0 or _fast:
		_done()


## The splash has come out on the menu's picture: its music starts there, and the title takes it over.
func _early_music() -> void:
	_tune = AudioStreamPlayer.new()
	_tune.stream = load(Sfx.record_path(Sfx.menu_songs()[0]))   # the one title.gd starts at
	var v: float = GameState.settings.get("music", 0.55)
	_tune.volume_db = -80.0 if v <= 0.0 else linear_to_db(v)   # title.gd _apply_volume
	add_child(_tune)
	_music_in(_tune)


func _music_in(m: AudioStreamPlayer) -> void:
	var to := m.volume_db
	m.volume_db = -40.0
	m.play()
	create_tween().tween_property(m, "volume_db", to, 1.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


## The kinds of material kept in a file; none if it does not load (it names a shader that is gone): that costs a stutter, not the launch.
static func kinds_in(path: String) -> Array:
	var r: Resource = load(path) if ResourceLoader.exists(path) else null
	return r.get_meta("kinds") if r else []


## Godot compiles a shader for every new mix of material settings, 0.1 s each, and most of the title's materials are made in code as
## it is built. So its mixes are kept in a file, made up behind the Godot screen instead. Run this again when the title gets new kinds
## of material: a missing one only costs a short stutter. `but`: kinds to leave out.
static func list_materials(root: Node, path: String, but: Array = []) -> void:
	var seen := {}
	var kinds := []
	for k: Array in but:
		seen[k[1].shader if k[1].has("shader") else str(k[0], k[1])] = true
	var add := func(m: Material) -> void:
		while m:
			if m is ShaderMaterial:
				if m.shader.resource_path.begins_with("res://shaders/") and not seen.has(m.shader):   # the rest are written in code: `_wait`
					seen[m.shader] = true
					kinds.append([m.get_class(), {"shader": m.shader}])
			else:
				var plain: Material = ClassDB.instantiate(m.get_class())
				var mix := {}   # the switches and choices: those make the shader, the numbers and pictures don't
				for p in m.get_property_list():
					if p.usage & PROPERTY_USAGE_STORAGE and p.type in [TYPE_BOOL, TYPE_INT] and p.name != "render_priority" and not p.name.begins_with("metadata") and m.get(p.name) != plain.get(p.name):
						mix[p.name] = m.get(p.name)
				if not seen.has(str(m.get_class(), mix)):
					seen[str(m.get_class(), mix)] = true
					kinds.append([m.get_class(), mix])
			m = m.next_pass
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		add.call(n.material_override)
		add.call(n.material_overlay)
		var meshes: Array = []
		if n is MeshInstance3D and n.mesh:
			for i in n.mesh.get_surface_count():
				add.call(n.get_active_material(i))
		elif n is MultiMeshInstance3D and n.multimesh:
			meshes = [n.multimesh.mesh]
		elif n is GPUParticles3D:
			add.call(n.process_material)
			for i in n.draw_passes:
				meshes.append(n.get_draw_pass_mesh(i))
		for mesh in meshes:
			for i in mesh.get_surface_count() if mesh else 0:
				add.call(mesh.surface_get_material(i))
	if path == GAME:   # and what only shows later
		for f in ResourceLoader.list_directory("res://shaders"):
			if f.ends_with(".gdshader") and not seen.has(load("res://shaders/" + f)):
				kinds.push_front(["ShaderMaterial", {"shader": load("res://shaders/" + f)}])   # last made up
	var r := Resource.new()
	r.set_meta("kinds", kinds)
	ResourceSaver.save(r, path)
	print("materials: %d kinds in %s" % [kinds.size(), path])


func _done() -> void:
	if "--check" in _args and is_instance_valid(_title) and (Boot.frame < 0 or _title.far > 0.0 or not _title._ui.visible):
		push_error("CHECK FAILED: the splash showed no frames, or left the title's camera or menu behind")
		get_tree().quit(1)
	if "--check" in _args and (kinds_in(WARM).is_empty() or kinds_in(GAME).is_empty()):
		push_error("CHECK FAILED: a list of materials names a shader that is gone: run `-- --list-materials` again")
		get_tree().quit(1)
	if "--list-materials" in _args:
		list_materials(_title, WARM)
	_state = ""
	Boot.finish()
	if Boot.curtain:
		Boot.curtain.tell({"do": "warm"})   # the loading screen next
	queue_free()


func _input(e: InputEvent) -> void:
	if _state == "" or not (e is InputEventKey or e is InputEventMouseButton):
		return
	if _state == "land" and is_instance_valid(_title) and _title._ui.visible:   # the menu is up: it is the player's
		return
	get_viewport().set_input_as_handled()
