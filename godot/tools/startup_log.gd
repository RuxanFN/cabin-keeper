extends Node
## Dev helper: `godot --path godot -- --qa-startup` plays the way in like a player (splash, title, Continue on a scratch save, loading
## screen, the inn) and prints every picture that stayed up over LIMIT ms (12, or QA_HITCH_MS), then a summary per part. A frame is
## what reached the screen: a normal frame or one of Boot.pump()'s. `--qa-startup new` presses New game's way in (intro skipped).
## `menu` stops at the menu, `wait=` s in, and fails if it stood still for over MENU_BUDGET; with `cuts` it goes through the drone's shots there.
## Added by boot.gd. Quits 5 s after the loading screen has gone.

var LIMIT := float(OS.get_environment("QA_HITCH_MS")) if OS.has_environment("QA_HITCH_MS") else 12.0
const LIMIT_S := 140       ## a first start, with no shaders kept yet, takes this long to give up on
const BUDGET := 25.0      ## ms: what the player sees may never stand still longer
const MENU_BUDGET := 60.0 ## ms: the same for the menu
const JERK := 9.0         ## ms: two frames of a 240 Hz screen; listed, with the time on this log's clock
var _curtain_stats := {}
var _last := 0
var _ts := {}             ## part -> [ms]
var _late: Node
var _phys0 := 0
var _proc_ms := 0.0
var _pipe := 0
var _nodes := 0
var _was := ""
var _vm := Vector3.ZERO
var _bad := false
var _up_at: Array[float] = []   ## when the curtain put up the splash, then the loading screen: its frames on this log's clock
var _began := 0.0
var _gone := 0.0
var note := ""            ## a build step names itself here


var WAIT := float((Array(OS.get_cmdline_user_args()).filter(func(a): return a.begins_with("wait=")) + ["wait=5"])[0].trim_prefix("wait="))   ## s at the menu: `wait=20` for the drone shots


func _ready() -> void:
	GameState.ready.connect(func():   # the save Continue goes on with, there before the splash asks, like a player's
		GameState.g = GameState.fresh_game()
		GameState.g.tut = {}
		GameState.save_game()
		GameState.settings.full = true   # a resolution picked, as in the Display settings: the curtain has to get it whole
		GameState.settings.res = DisplayServer.screen_get_size())
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100000
	process_physics_priority = -100000
	DisplayServer.window_set_current_screen(mini(1, DisplayServer.get_screen_count() - 1))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	if OS.has_environment("QA_FPS"):
		Engine.max_fps = int(OS.get_environment("QA_FPS"))
	_late = load("res://tools/hitch_late.gd").new()
	_late.process_priority = 100000
	_late.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_late)
	Boot.drew.connect(_mark.bind("pump"))
	if Boot.curtain:
		Boot.curtain.heard.connect(func(what):
			if what == "up":
				_up_at.append(Time.get_ticks_msec() / 1000.0)
			_say("AT %6.2f s: the curtain says %s" % [Time.get_ticks_msec() / 1000.0, what]))


## Kept until the end: a print waits for the disk, up to a second on a busy one, and that made the next slow frame.
var _lines := PackedStringArray()
func _say(line: String) -> void:
	_lines.append(line)


func _physics_process(_dt: float) -> void:
	if not _phys0:
		_phys0 = Time.get_ticks_usec()


func _process(_dt: float) -> void:
	_mark("")
	_phys0 = 0
	_drive()


func _part() -> String:
	for c in GameState.get_children():
		if c is CanvasLayer and "_building" in c:
			return "loading"
	var cs := get_tree().current_scene
	if cs and cs.name == "MountainInn":
		return "inn"
	var sp := get_tree().root.get_node_or_null("Splash")
	if sp:
		return "splash:" + sp._state
	return "title"


func _mark(how: String) -> void:
	var now := Time.get_ticks_usec()
	var part := _part()
	if part != _was:
		_say("AT %6.2f s: %s, focus %s" % [now / 1e6, part, DisplayServer.window_is_focused()])
		_was = part
	var pipe := 0
	for m in [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		pipe += int(Performance.get_monitor(m))
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	if _last:
		var ms := (now - _last) / 1000.0
		_ts.get_or_add(part, []).append(ms)
		if ms > LIMIT:
			var ls: Node = null
			for c in GameState.get_children():
				if "_building" in c:
					ls = c
			var world: Node = ls._next.get_node_or_null("World") if ls and is_instance_valid(ls._next) else null
			var p0 := _phys0 if _phys0 else now
			_say("SLOW %6.1f ms at %6.2f s %s %s| scripts %.1f, draw %.1f, physics %.1f | pipelines +%d nodes %+d%s%s" % [ms, now / 1e6, part, how + " " if how else "",
				(int(_late.t) - _last) / 1000.0, (p0 - int(_late.t)) / 1000.0, (now - p0) / 1000.0, pipe - _pipe, nodes - _nodes,
				" | build %.2f goal %.3f" % [load("res://scripts/loading_screen.gd").build_progress, ls._goal] if ls else "",
				" road %d town %d %s" % [world._road_pieces.size(), world._pieces.size(), world._pending] if world else ""])
	var vm := Vector3(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED), Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED), Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)) / 1048576.0
	if vm.x - _vm.x - (vm.y - _vm.y) - (vm.z - _vm.z) > 60.0:
		_say("MEM %6.2f s %.1f ms: upload buffers %+.0f, tex %+.0f" % [now / 1e6, (now - _last) / 1000.0, vm.x - _vm.x - (vm.y - _vm.y) - (vm.z - _vm.z), vm.y - _vm.y])
	_vm = vm
	_last = now
	_pipe = pipe
	_nodes = nodes


func _drive() -> void:
	if Time.get_ticks_msec() > LIMIT_S * 1000:
		push_error("CHECK FAILED: not in the inn after %d s" % LIMIT_S)
		_summary()
		get_tree().quit(1)
	if Boot.curtain:
		_curtain_stats = Boot.curtain.stats
	var now := Time.get_ticks_msec() / 1000.0
	var part := _part()
	if part == "title" and _began == 0.0:
		_began = now
	var t := get_tree().current_scene
	if part == "title" and "cuts" in OS.get_cmdline_user_args() and now - _began > 2.0 and t._drone and t._drone.train and not t._drone._cutting and t._drone.t > 1.0:
		_say("AT %6.2f s: cut from shot %d" % [now, t._drone.at])
		t._drone.cut((t._drone.at + 1) % t._drone.SHOTS.size())
	if part == "title" and _began > 0.0 and now - _began > WAIT and t and t.has_method("_go") and not t._busy:
		if "menu" in OS.get_cmdline_user_args():
			set_process(false)
			_summary()
			get_tree().quit(1 if _bad else 0)
			return
		if "new" in OS.get_cmdline_user_args():
			t._check = true
			t._begin_new("f")
		else:
			t._go()
	if part == "inn":
		if _gone == 0.0:
			_gone = now
		elif now - _gone > 5.0:
			set_process(false)
			_summary()
			get_tree().quit(1 if _bad else 0)


func _summary() -> void:
	print("\n".join(_lines))
	_lines.clear()
	_bad = false
	var menu := "menu" in OS.get_cmdline_user_args()
	for what in ["splash"] if menu else ["splash", "loading"]:
		var st: Dictionary = _curtain_stats.get(what, {})
		if st.is_empty():
			print("CURTAIN %s: none (drawn by the game)" % what)
			_bad = true
			continue
		if what == "loading" and not is_equal_approx(st.scale, Quality.scale()):
			push_error("CHECK FAILED: the loading screen drew its train at %.2f of full size, not %.2f" % [st.scale, Quality.scale()])
			_bad = true
		if what == "splash":
			print("FILM: %d of %d frames shown" % [st.film, Boot.LAST + 1])
		var c: Array = st.ms
		var slow := []
		var jerks := []
		var i := ["splash", "loading"].find(what)
		var at := _up_at[i] * 1000.0 if i < _up_at.size() else 0.0
		for ms in c:
			at += ms
			if ms > BUDGET:
				slow.append("%.0f ms at %.1f s" % [ms, at / 1000.0])
			if ms > JERK:
				jerks.append("%.0f@%.2f" % [ms, at / 1000.0])
		_ts["CURTAIN " + what] = c
		var top := c.duplicate()
		top.sort()
		print("CURTAIN %s: the five longest frames %s ms, %d over 11 ms" % [what, top.slice(-5).map(func(x): return snappedf(x, 0.1)), c.filter(func(x): return x > 11.0).size()])
		print("CURTAIN %s: %d frames over %.0f ms (ms@s): %s" % [what, jerks.size(), JERK, " ".join(jerks)])
		if slow:
			_bad = true
			print("CURTAIN %s: %d frames over %.0f ms: %s" % [what, slow.size(), BUDGET, ", ".join(slow)])
	var worst: float = _ts.get("title", [0.0]).slice(2).max() if menu else 0.0
	if worst > MENU_BUDGET:
		push_error("CHECK FAILED: the menu stood still for %.0f ms" % worst)
		_bad = true
	if _bad:
		push_error("CHECK FAILED: the splash or the loading screen stuttered")
	else:
		print("CHECK OK: no frame of the splash or the loading screen took over %.0f ms" % BUDGET)
	for part in _ts:
		var s: Array = _ts[part].duplicate()
		s.sort()
		print("STARTUP %-12s %5d frames, %5.1f s, median %.1f, p99 %.1f, worst %.1f ms | over 16.7: %d, over 25: %d, over 50: %d" % [part, s.size(), s.reduce(func(a, b): return a + b, 0.0) / 1000.0, s[s.size() / 2], s[int(s.size() * 0.99)], s[-1],
			s.filter(func(t): return t > 16.7).size(), s.filter(func(t): return t > 25.0).size(), s.filter(func(t): return t > 50.0).size()])
