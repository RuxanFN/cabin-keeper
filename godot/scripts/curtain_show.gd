extends Node
## The curtain itself (curtain.gd says what it is and starts it): this program run with `-- --curtain <port> <key> <the game's process>`. splash.gd puts this
## node up instead of the game. It draws the splash (Boot has its frames) and the loading screen (loading_view.gd) in a window of its own
## over the game's, and does what the game tells it: `place`, `splash`, `land`, `loading`, `goal`, `arrive`.
## Its own window from the engine can't be moved (`--wid`), so it stays tiny and off the screen; `_win` is the one you see.
## Nothing slow may run here while a picture is up: what the loading screen needs is loaded and drawn once, unseen, after the splash.

const IDLE_FPS := 20
const CUT := 116 / 30.0       ## splash.gd
const LOGO_HOLD := 2.0        ## the Godot screen, held here: without it, it was gone as soon as the window had gone full screen (Kevin, 2026-12-31: "theres no godot screen")
const BLEND := 0.5            ## s the film takes to clear off what is under it
const TAKE := 0.1             ## s the game has to put its camera where the picture's is, before the picture fades
const VIEW := "res://scripts/loading_view.gd"

var _link := StreamPeerTCP.new()
var _text := ""
var _win: Window
var _splash: Control
var _load: Control            ## loading_view.gd
var _dark: ColorRect
var _sound: AudioStreamPlayer
var _wait: Control            ## under the film: what it comes out on, until the title is ready
var _goal := 0.0
var _fade := 1.0              ## the splash, going
var _cut := false             ## the last frame has come
var _film := 0                ## frames of the film shown, for tools/startup_log.gd
var _landing := 0.0           ## seconds it takes to go; 0: not yet
var _take := 0.0              ## s of TAKE left
var _smoking := false         ## the cabin in the picture has its smoke
var _warmed := false
var _met := false
var _last := 0
var _part := ""               ## the picture that is up
var _times := {}              ## part -> ms of every frame, for tools/startup_log.gd
var _log := "--curtain-log" in OS.get_cmdline_user_args()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	_link.connect_to_host("127.0.0.1", int(args[args.find("--curtain") + 1]))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)   # the tiny one: it must not hold the other's frames up
	RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))   # added to what is behind a see-through window, so black
	get_viewport().disable_3d = true
	get_tree().root.gui_embed_subwindows = false
	NightClock.hold = 23.5   # LoadingScreen.HOUR
	_sound = AudioStreamPlayer.new()
	_sound.stream = load("res://assets/splash/splash.wav")
	add_child(_sound)
	_win = Window.new()
	_win.visible = false
	_win.borderless = true
	_win.transparent = true
	_win.transparent_bg = true
	_win.unfocusable = true
	_win.mouse_passthrough = true   # clicks go to the game
	_win.transient = true
	_win.exclusive = true   # only then does Godot tell Windows whose it is: without an owner it falls behind the game when you tab out and back
	_win.disable_3d = true   # the train has a viewport of its own
	_win.size = Vector2i(640, 360)
	add_child(_win)
	PixelUi.window = _win
	_idle()
	ResourceLoader.load_threaded_request(VIEW)   # it brings most of the game's scripts: 5 s, so on a worker from the start


func _idle() -> void:
	_part = ""
	_win.visible = false
	Engine.max_fps = IDLE_FPS


func _show(part: String) -> void:
	_win.visible = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED, _win.get_window_id())
	Engine.max_fps = 0
	_last = 0
	_part = part


func _say(what: String) -> void:
	_tell({"say": what})


func _tell(msg: Dictionary) -> void:
	_link.put_data((JSON.stringify(msg) + "\n").to_utf8_buffer())


func _process(_dt: float) -> void:
	_link.poll()
	var st := _link.get_status()
	if st == StreamPeerTCP.STATUS_CONNECTING:
		return
	if st != StreamPeerTCP.STATUS_CONNECTED:   # the game has ended
		get_tree().quit()
		return
	if not _met:
		_met = true
		_link.set_no_delay(true)
		var args := OS.get_cmdline_user_args()
		DisplayServer.enable_for_stealing_focus(int(args[args.find("--curtain") + 3]))   # this window took the keyboard as it came up: the game may have it back (curtain.gd _hear)
		_tell({"key": args[args.find("--curtain") + 2]})
	var n := _link.get_available_bytes()
	if n > 0:
		_text += _link.get_utf8_string(n)
		while "\n" in _text:
			var line := _text.get_slice("\n", 0)
			_text = _text.substr(line.length() + 1)
			_do(JSON.parse_string(line))
	var now := Time.get_ticks_usec()
	var dt := (now - _last) / 1000000.0 if _last else 0.0
	if _part and _last and _log:
		_times.get_or_add(_part, []).append(dt * 1000.0)
	_last = now
	if _wait and not _smoking and (_part == "still" or _cut) and ResourceLoader.load_threaded_get_status(VIEW) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		_smoking = true   # 70 ms: behind the Godot screen, or at least not in the film
		_wait.light_fire()
	if _part == "splash":
		var was := Boot.frame
		Boot.advance()
		_film += int(Boot.frame != was)
		if Boot.time >= CUT and not _cut:
			_cut = true
			_wait.dive = 0.0
			_say("cut")
		if _cut and _fade > 0.0:
			_fade = maxf(0.0, _fade - dt / BLEND)
			_splash.visible = _fade > 0.0
		elif _take > 0.0:
			_take -= dt
		elif _landing > 0.0:   # the live title is behind it, from the same spot
			_wait.modulate.a = maxf(0.0, _wait.modulate.a - dt / _landing)
			if _wait.modulate.a <= 0.0:
				_splash_over()
				return
		_splash.queue_redraw()
	elif _part == "loading":
		_load.tick(dt, _goal)


func _do(msg: Variant) -> void:
	if not msg is Dictionary:
		return
	if msg.has("goal"):
		_goal = msg.goal
	match msg.get("do", ""):
		"place":
			var r: Array = msg.rect
			if msg.shown:
				_win.position = Vector2i(r[0], r[1])
				_win.size = Vector2i(r[2], r[3])
			if _part:
				_win.visible = msg.shown
		"splash":
			_play(msg)
		"land":
			_landing = msg.secs
			_take = TAKE
			_tell({"say": "at", "drift": _wait.drift(), "way": _wait.way()})
		"warm":
			_warm()
		"loading":
			_start_loading(msg)
		"arrive":
			_arrive(msg.secs)


# --- the splash -----------------------------------------------------------------------------------

func _play(msg: Dictionary) -> void:
	_wait = load("res://scripts/menu_wait.gd").new(msg.weather, msg.saved)
	_win.add_child(_wait)
	_splash = Control.new()
	_splash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splash.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_splash.draw.connect(func(): Boot.paint(_splash.get_canvas_item(), _splash.size, smoothstep(0.0, 1.0, _fade)))
	_win.add_child(_splash)
	_show("still")
	var smooth := 0
	var t0 := Time.get_ticks_msec()
	while smooth < 10 and Time.get_ticks_msec() - t0 < 1000:   # a new window's first frames are slow: they show the Godot screen, as the game does under it
		var was := Time.get_ticks_usec()
		await get_tree().process_frame
		smooth = smooth + 1 if Time.get_ticks_usec() - was < 15000 else 0
	_say("up")   # the game starts reading now, behind the Godot screen
	await get_tree().create_timer(LOGO_HOLD).timeout
	_part = "splash"
	Boot.play()
	_sound.volume_db = msg.volume
	_sound.play()


func _splash_over() -> void:
	_idle()
	_splash.queue_free()
	_wait.queue_free()
	_wait = null
	Boot.finish()
	_report("splash")
	_say("gone")


# --- the loading screen ---------------------------------------------------------------------------

## Draw the loading screen once where nobody sees it: its scripts, pictures and shaders are in when it is needed.
func _warm() -> void:
	if _warmed:
		return
	_warmed = true
	while ResourceLoader.load_threaded_get_status(VIEW) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var vp := SubViewport.new()
	vp.size = Vector2i(320, 180)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var v: Control = (load(VIEW) as GDScript).new()
	v.set("silent", true)
	vp.add_child(v)
	for i in 30:
		v.tick(0.05, 0.5)
		await get_tree().process_frame
	vp.queue_free()


func _start_loading(msg: Dictionary) -> void:
	GameState.settings.merge(JSON.to_native(msg.settings), true)   # as they are now, not as they were when this started; plain JSON turned the resolution into text, and the train was drawn at a quarter size
	Sfx.apply_volumes()
	Quality.renderer(_win)
	_goal = 0.0
	_dark = ColorRect.new()
	_dark.color = Color.BLACK   # the game has just gone dark too
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dark.z_index = 100
	_win.add_child(_dark)
	_load = (load(VIEW) as GDScript).new()
	_win.add_child(_load)
	_show("dark")
	for i in 8:   # its first frames, under the dark
		_load.tick(0.01, 0.0)
		await get_tree().process_frame
	_say("up")
	_part = "loading"
	create_tween().tween_property(_dark, "color:a", 0.0, msg["in"])


func _arrive(secs: float) -> void:
	_goal = 1.0
	_load.done()
	var t := create_tween().set_parallel()
	_load.leave(t, secs)
	await t.finished
	_idle()
	_report("loading")
	_say("gone")


func _report(what: String) -> void:
	if not _log:
		return
	var s: Array = _times.get(what, [])
	if what == "loading":
		s = s.duplicate()
	_tell({"stats": {"what": what, "ms": s, "scale": Quality.scale(), "film": _film}})
