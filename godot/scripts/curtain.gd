extends Node
## The curtain, seen from the game: a second, small copy of this program that draws the splash and the loading screen in a window laid
## exactly over the game's (curtain_show.gd is the other end). Building the title or the inn holds the game's main thread for up to a
## second at a time, in hundreds of places; the curtain has a main thread of its own, so its picture never stops. Boot starts it before
## the splash, title.gd when the menu comes back, and it ends when the loading screen has lifted.
## The two talk over a local socket, one JSON object a line. The curtain sees the socket close if the game ends or crashes.
## Its window belongs to the game's (`--wid`): it stays right above it, goes away with it, and has no place in the taskbar.
## Where there is none (`can`), or it does not answer, the game draws both screens itself, as well as it can.

signal heard(what: String)

const WAIT := 15.0            ## seconds to wait for the curtain to come up, before doing without it: a busy computer took 5.4, and the game reads on meanwhile
const TOKEN := 8

var drift := Vector2(0.0, 1.0)   ## menu_wait.gd `drift` and `way`, as it starts to clear off the live menu
var stats := {}               ## what the curtain measured, for tools/startup_log.gd
var warm := false             ## nothing to show first: get the loading screen ready at once
var _server := TCPServer.new()
var _link: StreamPeerTCP
var _pid := -1
var _key := ""
var _text := ""
var _ready_ := false
var _said := {}               ## what it has said since the last `raise` or `lift`
var _rect := Rect2i()
var _shown := true


static func can() -> bool:
	var args := OS.get_cmdline_user_args()
	return OS.get_name() == "Windows" and DisplayServer.get_name() == "Windows" and not ("--no-curtain" in args or "--check" in args or "--shot" in args or "--ui-shots" in args)


func _init() -> void:
	name = "Curtain"
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _server.listen(0, "127.0.0.1") != OK:
		return
	_key = Crypto.new().generate_random_bytes(TOKEN).hex_encode()
	var args := PackedStringArray()
	if not OS.has_feature("template"):
		args.append_array(["--path", ProjectSettings.globalize_path("res://")])
	args.append_array(["--wid", str(DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE)), "--position", "-20000,-20000", "--resolution", "64x64",
		"--log-file", ProjectSettings.globalize_path("user://logs/curtain.log")])
	args.append_array(["--render-thread", "safe"])   # whatever the game uses: with a render thread of its own Godot 4.7.2 crashes where the curtain hides its window
	if AudioServer.get_driver_name() == "Dummy":
		args.append_array(["--audio-driver", "Dummy"])
	args.append_array(["--", "--curtain", str(_server.get_local_port()), _key, str(OS.get_process_id())])
	if "--qa-startup" in OS.get_cmdline_user_args():
		args.append_array(["--curtain-log", "--mute"])
	_pid = OS.create_process(OS.get_executable_path(), args)


func alive() -> bool:
	return _pid > 0 and OS.is_process_running(_pid) and (_link == null or _link.get_status() == StreamPeerTCP.STATUS_CONNECTED)


func tell(msg: Dictionary) -> void:
	if _link and _link.get_status() == StreamPeerTCP.STATUS_CONNECTED:
		_link.put_data((JSON.stringify(msg) + "\n").to_utf8_buffer())


## Put a screen up over the game. True once it covers the window; false if the curtain can't, and the game must draw it.
func raise(msg: Dictionary) -> bool:
	var t0 := Time.get_ticks_msec()
	while not _ready_ and alive() and Time.get_ticks_msec() - t0 < WAIT * 1000.0:
		await get_tree().process_frame
	if not _ready_ or not alive():
		Boot.drop_curtain()
		return false
	_said.clear()
	_place(true)
	tell(msg)
	if await _until("up", WAIT):
		return true
	Boot.drop_curtain()   # or it might still come up, over the game
	return false


## Take it down; returns when it is gone.
func lift(msg: Dictionary) -> void:
	_said.clear()
	tell(msg)
	await _until("gone", WAIT)


func said(what: String) -> bool:
	return _said.has(what)


func _until(what: String, secs: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while not _said.has(what) and alive() and Time.get_ticks_msec() - t0 < secs * 1000.0:
		await get_tree().process_frame
	return _said.has(what)


## Where the game's window is, whenever it moves, and whether it can be seen.
func _place(now := false) -> void:
	var r := Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())
	var shown := DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_MINIMIZED
	if now or shown != _shown or (shown and r != _rect):
		_rect = r
		_shown = shown
		tell({"do": "place", "rect": [r.position.x, r.position.y, r.size.x, r.size.y], "shown": shown})


func _process(_dt: float) -> void:
	if _link == null:
		if _server.is_connection_available():
			_link = _server.take_connection()
			_link.set_no_delay(true)
		return
	_link.poll()
	if _link.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return
	var n := _link.get_available_bytes()
	if n > 0:
		_text += _link.get_utf8_string(n)
		while "\n" in _text:
			var line := _text.get_slice("\n", 0)
			_text = _text.substr(line.length() + 1)
			_hear(line)
	if _ready_:
		_place()


func _hear(line: String) -> void:
	var msg = JSON.parse_string(line)
	if not msg is Dictionary:
		return
	if not _ready_:   # anything else on this computer could have found the port
		if msg.get("key") == _key:
			_ready_ = true
			heard.emit("ready")
			_server.stop()
			if warm:
				tell({"do": "warm"})
			DisplayServer.window_move_to_foreground()   # a new program's window takes the keyboard
		else:
			_link.disconnect_from_host()
			_link = null
			_text = ""
		return
	if msg.has("stats"):
		stats[msg.stats.what] = msg.stats
	if msg.has("drift"):
		drift = Vector2(msg.drift, msg.way)
	if msg.has("say"):
		_said[msg.say] = true
		heard.emit(msg.say)


func _exit_tree() -> void:
	if _link:
		_link.disconnect_from_host()   # it quits when it sees this
	_server.stop()
