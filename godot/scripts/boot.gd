extends Node
## Draws the two opening screens while the main menu is built behind them: the Godot logo, then the KC Interactive splash
## (Biscuit taps the snow globe; rendered in Blender, cabin-keeper/blender/splash2). splash.gd runs the show. Its pictures come
## through here because a long build holds the main thread: call `pump()` between the pieces, and the picture moves on.
## The engine shows the first screen by itself (project.godot boot_splash) until the tree is up. That takes about a second, and
## only as long as this script, game_state.gd and audio.gd name no other game script that pulls in the rest (57,000 lines, 5 s).

signal drew   ## a picture `pump` put on the screen (tools/startup_log.gd)

const NIGHT := Color("#0B1020")
const DIVE := 3.45       ## seconds into the splash: the camera starts for the globe
const LOGO := "res://assets/splash/godot.png"
const FRAMES := "res://assets/splash/globe.bin"   ## packed by cabin-keeper/blender/splash2/pack.py
const FPS := 30.0
const AHEAD := 8           ## frames decoded in advance
const IDLE := "res://assets/splash/idle.bin"      ## splash2/idle.py: goes round from HOLD until `go`
const HOLD := 76           ## the film waits before this frame, the snow whirling: the tap is done and the camera has not moved yet
const PERIOD := 24         ## the film goes on only after a whole one of these, or the snow would jump
const MELT := 0.25         ## the idle picture melts into the film, seconds (Biscuit has moved)
const ROOM := Vector2(0.12, 0.9)   ## seconds of splash.wav with only the room in them: it goes round with the idle picture
const WORKERS := 3         ## threads that decode: one 1440p frame takes about as long as it is on screen
const FADE := 0.4          ## the Godot screen into the splash, seconds
const DIRECT := ["--check", "--inn", "--road", "--world", "--shots", "--drive-lab"]   ## go straight to a scene, unless `--title` is given

var kinds: Array = []      ## the game's kinds of material still to make up: behind the splash as far as it lasts (splash.gd), the rest behind the loading screen
var _made: Array[Material] = []   ## one of each, kept, or Godot throws their shaders away again
var curtain: Node          ## curtain.gd, while there is one: it draws the splash and the loading screen, and `pump` has nothing to do
var frame := -1            ## the splash's frame on screen; -1 while the Godot screen is up
var time := 0.0            ## seconds into the splash
var _vp: RID               ## the viewport `pump` draws in, while the scene can't
var _canvas: RID
var _item: RID
var _last := 0
var _logo: Texture2D

var _sizes := PackedInt32Array()
var _starts := PackedInt64Array()
var _threads: Array[Thread] = []
var _lock := Mutex.new()
var _stop := false
var looping := false       ## stay in the idle picture until `go`: set it before `play`
var _base := 0             ## idle frames shown before the film goes on
var _film := 0             ## how many frames the film has; the idle ones follow in _sizes
var _next := 0             ## the next frame to decode, counting the idle ones
var _queue: Array = []     ## [frame, counting the idle ones, Image]
var _old: RID              ## the last idle picture, melting away
var _wrapped := 0          ## when that began, us
var _tex: RID
var _playing := false
var _began := 0
var _sound: AudioStreamPlayer
var _room: AudioStreamPlayer
var _volume := 0.0
var _waiting := false      ## the idle picture is up
var _hush := 0.0           ## how far the room has taken over from the film's sound
var _mixed := 0


static func direct() -> bool:
	var args := OS.get_cmdline_user_args()
	return "--title" not in args and DIRECT.any(func(f): return f in args)


## This is the curtain's own process (curtain_show.gd), not the game's.
static func is_curtain() -> bool:
	return "--curtain" in OS.get_cmdline_user_args()


## Start the curtain, if there can be one and it isn't up already.
func start_curtain(warm := false) -> void:
	var script: GDScript = load("res://scripts/curtain.gd")
	if curtain == null and script.can():
		curtain = script.new()
		curtain.warm = warm
		add_child(curtain)


## Its work is done: it quits, and its memory is the game's again.
func drop_curtain() -> void:
	if curtain:
		curtain.queue_free()
		curtain = null


func _init() -> void:
	for a in OS.get_cmdline_args():   # a tool scene or script, not the game
		if a.ends_with(".tscn") or a.begins_with("uid://") or a in ["-s", "--script"]:
			return
	if direct():
		return
	_logo = load(LOGO)
	if is_curtain():
		open_frames()
		return
	start_curtain()
	if curtain == null:
		open_frames()
	_warm_3d()


## One tiny empty 3D frame with SDFGI. The first frame with SDFGI makes Godot load its "advanced" shaders for
## every material there is, all in that frame: 3.7 s at the title. Asked for before any material exists, each one brings its own
## as it loads, on the worker thread.
func _warm_3d() -> void:
	var rs := RenderingServer
	var vp := rs.viewport_create()
	var world := rs.scenario_create()
	var cam := rs.camera_create()
	var env := rs.environment_create()
	rs.environment_set_sdfgi(env, true, 4, 0.2, RenderingServer.ENV_SDFGI_Y_SCALE_75_PERCENT, false, 0.5, false, 1.0, 1.1, 1.1)
	rs.scenario_set_environment(world, env)
	rs.viewport_set_size(vp, 64, 64)
	rs.viewport_set_scenario(vp, world)
	rs.viewport_attach_camera(vp, cam)
	rs.viewport_set_update_mode(vp, RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	rs.viewport_set_active(vp, true)
	rs.force_draw(false)
	for rid in [vp, cam, world, env]:
		rs.free_rid(rid)


func _ready() -> void:
	if "--qa-startup" in OS.get_cmdline_user_args():
		add_child(load("res://tools/startup_log.gd").new())


# --- the frames -----------------------------------------------------------------------------------

func open_frames() -> void:
	if _threads:
		return
	for path in [FRAMES, IDLE]:
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null or f.get_buffer(4).get_string_from_ascii() != "KCSP":
			push_error("splash: can't read %s" % path)   # the night stays up, and the title follows
			return
		var first := _sizes.size()
		for i in f.get_32():
			_sizes.append(f.get_32())
		var at := f.get_position()
		for s in _sizes.slice(first):
			_starts.append(at)
			at += s
		if path == FRAMES:
			_film = _sizes.size()
	for i in WORKERS:
		var t := Thread.new()
		t.start(_decode)
		_threads.append(t)


## A worker: takes the next frame nobody has yet, and keeps the queue in order.
func _decode() -> void:
	var film := FileAccess.open(FRAMES, FileAccess.READ)
	var idle := FileAccess.open(IDLE, FileAccess.READ)
	while true:
		_lock.lock()
		var stop := _stop
		var i := _next
		var full := _queue.size() >= AHEAD or (not looping and i - _base >= _film)
		var at_frame := i
		if i >= HOLD:
			at_frame = _film + (i - HOLD) % (_sizes.size() - _film) if looping or i < HOLD + _base else i - _base
		if not stop and not full:
			_next = i + 1
		_lock.unlock()
		if stop:
			return
		if full:
			OS.delay_msec(3)
			continue
		var f := film if at_frame < _film else idle
		f.seek(_starts[at_frame])
		var img := Image.new()
		img.load_jpg_from_buffer(f.get_buffer(_sizes[at_frame]))
		img.convert(Image.FORMAT_RGBA8)   # here, or the upload does it on the main thread
		_lock.lock()
		var at := _queue.size()
		while at > 0 and _queue[at - 1][0] > i:
			at -= 1
		_queue.insert(at, [i, img])
		_lock.unlock()


## Start the splash.
func play() -> void:
	_playing = true
	_began = Time.get_ticks_usec()
	if _sound:
		_sound.play()


## The splash's sound, from the next `play` on.
func sound(db: float) -> void:
	_volume = db
	_sound = AudioStreamPlayer.new()
	_sound.stream = load("res://assets/splash/splash.wav")
	_room = AudioStreamPlayer.new()
	var room: AudioStreamWAV = _sound.stream.duplicate()
	room.loop_mode = AudioStreamWAV.LOOP_PINGPONG
	room.loop_begin = int(ROOM.x * room.mix_rate)
	room.loop_end = int(ROOM.y * room.mix_rate)
	_room.stream = room
	for p: AudioStreamPlayer in [_sound, _room]:
		p.volume_db = db
		add_child(p)


## The film's sound gives way to the room's while the picture waits, and comes in again where the film goes on.
func _mix(waiting: bool) -> void:
	var now := Time.get_ticks_usec()
	var dt := minf((now - _mixed) / 1000000.0, 0.05)
	_mixed = now
	if waiting != _waiting:
		_waiting = waiting
		if waiting:
			_room.play()
		else:
			_sound.play(time)
	_hush = move_toward(_hush, float(waiting), dt / (0.8 if waiting else 0.15))
	_sound.volume_db = _volume + linear_to_db(1.0 - _hush)
	_room.volume_db = _volume + linear_to_db(_hush)


## The title is ready: the film goes on to its end.
func go() -> void:
	_lock.lock()
	if looping:
		_base = ceili(maxi(0, _next - HOLD) / float(PERIOD)) * PERIOD
		looping = false
	_lock.unlock()


## Whether the splash is on now.
func showing() -> bool:
	return _playing and not over()


## Whether its last frame is up (at once if there are no frames to read).
func over() -> bool:
	return _playing and (time >= _film / FPS)


## Move the picture on to now. It keeps time with the sound: behind, it leaves frames out.
func advance() -> void:
	if not _playing:
		return
	var up := (Time.get_ticks_usec() - _began) / 1000000.0
	var hold := minf(up, HOLD / FPS)
	time = hold if looping else maxf(hold, up - _base / FPS)
	if _sound:
		_mix(up * FPS >= HOLD and (looping or up * FPS < HOLD + _base))
	var got: Array = []
	_lock.lock()
	while _queue and (_queue[0][0] <= up * FPS):
		got = _queue.pop_front()
	_lock.unlock()
	if got.is_empty() or got[0] < frame:   # a late one never takes the picture back
		return
	if _base and not looping and frame < HOLD + _base and got[0] >= HOLD + _base:   # from the idle picture into the film
		if _old.is_valid():
			RenderingServer.free_rid(_old)
		_old = _tex
		_tex = RID()
		_wrapped = Time.get_ticks_usec()
	frame = got[0]
	if _tex.is_valid():
		RenderingServer.texture_2d_update(_tex, got[1], 0)
	else:
		_tex = RenderingServer.texture_2d_create(got[1])


## Draws the picture as it stands on a canvas item, filling `s`.
func paint(ci: RID, s: Vector2, alpha := 1.0) -> void:
	RenderingServer.canvas_item_add_rect(ci, Rect2(Vector2.ZERO, s), Color(NIGHT, alpha))
	var size := Vector2(1920, 1080) * maxf(s.x / 1920.0, s.y / 1080.0)
	var up := smoothstep(0.0, FADE, (Time.get_ticks_usec() - _began) / 1000000.0) if frame >= 0 else 0.0
	if up < 1.0 and _logo:
		RenderingServer.canvas_item_add_texture_rect(ci, Rect2((s - size) * 0.5, size), _logo.get_rid(), false, Color(1, 1, 1, alpha))
	if not _tex.is_valid():
		return
	# a screen wider than 16:9 shows the whole picture, or it would lose the name and her ears; the camera's dive widens it to fill
	size *= lerpf(minf(1.0, s.y / size.y), 1.0, smoothstep(DIVE, DIVE + 0.45, time))
	var side := (s.x - size.x) * 0.5
	RenderingServer.canvas_item_add_texture_rect(ci, Rect2(Vector2(side, (s.y - size.y) * 0.5), size), _tex, false, Color(1, 1, 1, up * alpha))
	var melt := 1.0 - (Time.get_ticks_usec() - _wrapped) / 1000000.0 / MELT
	if _old.is_valid() and melt > 0.0:
		RenderingServer.canvas_item_add_texture_rect(ci, Rect2(Vector2(side, (s.y - size.y) * 0.5), size), _old, false, Color(1, 1, 1, up * alpha * melt))
	if side > 1.0:   # its edges melt into the night
		var soft := size.x * 0.09
		for e: Array in [[side - 2.0, side + soft], [s.x - side + 2.0, s.x - side - soft]]:
			var dark := Color(NIGHT, up * alpha)
			var clear := Color(NIGHT, 0.0)
			RenderingServer.canvas_item_add_polygon(ci, [Vector2(e[0], 0), Vector2(e[1], 0), Vector2(e[1], s.y), Vector2(e[0], s.y)], [dark, clear, clear, dark])


## Make up one kind of material (splash.gd list_materials): [class, its properties].
func make_up(kind: Array) -> void:
	var m: Material = ClassDB.instantiate(kind[0])
	for k in kind[1]:
		m.set(k, kind[1][k])
	m.get_rid()   # or Godot leaves the shader until something is drawn with it
	_made.append(m)


# --- drawing without a scene ----------------------------------------------------------------------

## `pump` takes the screen from the scene, or gives it back.
func hold(on: bool) -> void:
	if on and not _vp.is_valid() and _logo:
		_vp = RenderingServer.viewport_create()
		_canvas = RenderingServer.canvas_create()
		_item = RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(_item, _canvas)
		RenderingServer.canvas_item_set_default_texture_filter(_item, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_LINEAR)
		RenderingServer.viewport_attach_canvas(_vp, _canvas)
		RenderingServer.viewport_set_disable_3d(_vp, true)
		RenderingServer.viewport_set_active(_vp, true)
		_last = Time.get_ticks_usec()
	elif not on and _vp.is_valid():
		for rid in [_item, _canvas, _vp]:
			RenderingServer.free_rid(rid)
		_vp = RID()


## Draw one more frame, if it is time for one. Call it between the pieces of a long build; does nothing otherwise.
func pump() -> void:
	var now := Time.get_ticks_usec()
	if not _vp.is_valid() or now - _last < 12000:
		return
	var dt := (now - _last) / 1000000.0
	_last = now
	advance()
	var s := DisplayServer.window_get_size()
	RenderingServer.viewport_set_size(_vp, s.x, s.y)
	RenderingServer.viewport_attach_to_screen(_vp, Rect2(Vector2.ZERO, s))
	RenderingServer.canvas_item_clear(_item)
	paint(_item, s)
	DisplayServer.process_events()   # or Windows calls the window "not responding"
	RenderingServer.force_draw(true, dt)
	drew.emit()


## The splash is over.
func finish() -> void:
	hold(false)
	if _threads:
		_lock.lock()
		_stop = true
		_lock.unlock()
		for t in _threads:
			t.wait_to_finish()
		_threads.clear()
	_queue.clear()
	_logo = null
	for p in [_sound, _room]:
		if p:
			p.queue_free()
	_sound = null
	_room = null
	for rid: RID in [_tex, _old]:
		if rid.is_valid():
			RenderingServer.free_rid(rid)
	_tex = RID()
	_old = RID()


func _exit_tree() -> void:
	finish()   # quit while it still plays
