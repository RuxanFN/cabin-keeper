extends Node
## Dev helper: `godot --path godot -- --road --check --hitch-log` drives the autopilot to town in real time (no 4x) with
## vsync off and prints, every 2 s, the frames over LIMIT ms (20, or QA_HITCH_MS): where along the road, the pipelines compiled that frame, the nodes
## added, and that frame's physics ticks, the previous frame's scripts (_process) and its render and sync. At the end, a
## `HITCH summary` line: frames over 16.7/25/40 ms. (`--inn` drives from the inn, but the autopilot hits the driveway's
## bend at 1x.) `-- --title --check --hitch-log` watches the inn's first 20 s after the loading screen. Also
## `--hitch-bisect` and `--hitch-ab` below. Added by world.gd.

var LIMIT := float(OS.get_environment("QA_HITCH_MS")) if OS.has_environment("QA_HITCH_MS") else 20.0   ## ms

var _last := 0
var _said := 0     ## PACE, every 2 s: the fixed loop takes the same time in every run unless the PC itself is slower
var _sum := 0.0
var _n := 0
var _lines: PackedStringArray = []   ## printed with PACE: a line at every slow frame cost 14 ms, so one slow frame made the next one slow, and a drive at 16 ms was logged as 31 (2026-12-28)
var _owns := false   ## --hitch-drive
var _mine: Array = []
var _skip := ""
var _cost := {}   ## script -> us since the last PACE
var _snow := [0.0, 0, 0.0, 0]   ## ms and frames with SnowTrails' worker busy, and without
var _pipe := 0
var _obj := 0
var _ts: Array = []
var _world: Node
var _phys0 := 0      ## first physics tick of this frame
var _proc1 := 0      ## end of last frame's _process (the late stamp)
var _late: Node
var _proc_ms := 0.0  ## last frame's scripts' _process, ms
var _phys_ms := 0.0  ## this frame's physics ticks, ms


func _ready() -> void:
	_world = get_parent()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	if OS.has_environment("QA_HITCH_SECS"):   # stop after so many seconds (the autopilot can park short of the bay at 1x)
		get_tree().create_timer(float(OS.get_environment("QA_HITCH_SECS"))).timeout.connect(func(): get_tree().quit(0))
	process_priority = -1000   # first in the frame, so its stamp sits between frames
	process_physics_priority = -1000
	get_tree().root.tree_exiting.connect(_summary)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_late = load("res://tools/hitch_late.gd").new()   # last in the frame: where the scripts' _process ends
	_late.process_priority = 1000
	add_child(_late)
	if "--hitch-bisect" in OS.get_cmdline_user_args():
		_bisect.call_deferred()
	if "--hitch-drive" in OS.get_cmdline_user_args():
		_owns = true
	if "--hitch-ab" in OS.get_cmdline_user_args():
		_ab.call_deferred()


func _physics_process(_dt: float) -> void:
	if _phys0 == 0:
		_phys0 = Time.get_ticks_usec()


func _pipes() -> int:
	return int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH)
		+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)
		+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION))


func _process(_dt: float) -> void:
	if _world.autopilot:   # a random night stall would park the run
		_world.car.trip.stalled = false
		_world.car._engine_on = maxf(_world.car._engine_on, 1.0)
	var now := Time.get_ticks_usec()
	var pipe := _pipes()
	var obj := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	if _last and Time.get_ticks_msec() > 4000:
		var ms := (now - _last) / 1000.0
		_ts.append(ms)
		var phys := (now - _phys0) / 1000.0 if _phys0 else 0.0
		_phys_ms = phys
		var after: float = ((_phys0 if _phys0 else now) - int(_late.t)) / 1000.0   # last frame's render and sync, up to this frame's physics
		if ms > LIMIT and not "--hitch-bisect" in OS.get_cmdline_user_args() and not "--hitch-ab" in OS.get_cmdline_user_args():
			var w = _world
			var along := ""
			if w.road and w.car:
				along = "%.2f" % w.road.progress(w.car.global_position)
			_lines.append("HITCH %6.1f ms at %.1f s, road %s | pipelines +%d, nodes +%d | pieces %d | phys %.1f, last proc %.1f, render+sync %.1f" % [
				ms, Time.get_ticks_msec() / 1000.0, along, pipe - _pipe, obj - _obj, w._pieces.size(),
				phys, _proc_ms, after])
	_sum += (now - _last) / 1000.0
	_n += 1
	var st := SnowTrails.inst
	if st:
		var i := 0 if st._task != -1 else 2
		_snow[i] += (now - _last) / 1000.0
		_snow[i + 1] += 1
	if now - _said > 2000000:
		var t0 := Time.get_ticks_usec()
		var x := 0
		for i in 20000:
			x += i
		print("PACE at %.0f s: frame %.1f ms, scripts %.1f, a fixed loop %.2f ms, window %s, snow job: %.1f ms over %d frames, none: %.1f over %d, waiting %d" % [now / 1000000.0, _sum / _n, _proc_ms, (Time.get_ticks_usec() - t0) / 1000.0, "in front" if get_window().has_focus() else "behind",
			_snow[0] / maxf(1.0, _snow[1]), _snow[1], _snow[2] / maxf(1.0, _snow[3]), _snow[3], st._jobs.size() + st._gather.size() if st else 0])
		if _owns:
			var by := _cost.keys()
			by.sort_custom(func(a, b): return _cost[a] > _cost[b])
			print("COST ", ", ".join(by.slice(0, 7).map(func(k): return "%s %.2f" % [k.get_file(), _cost[k] / 1000.0 / _n])))
			_cost.clear()
			var skips := ("none," + OS.get_environment("QA_SKIP")).split(",", false)   # `QA_SKIP=car_parts.gd,car_cockpit.gd`: 2 s with none left out, 2 s without the first...
			_skip = skips[(skips.find(_skip) + 1) % skips.size()]
			print("SKIP ", _skip)
			_own_all()
		var vp := get_viewport().get_viewport_rid()
		_lines.append("RENDER cpu %.1f gpu %.1f" % [RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(), RenderingServer.viewport_get_measured_render_time_gpu(vp)])
		print("\n".join(_lines))
		_lines.clear()
		if "--hitch-kinds" in OS.get_cmdline_user_args():
			_kinds()
		_said = now
		_sum = 0.0
		_n = 0
		_snow = [0.0, 0, 0.0, 0]
		now = Time.get_ticks_usec()
	_last = now
	_phys0 = 0
	if _owns:
		_run_all(_dt)
	(func(): _proc_ms = (int(_late.t) - now) / 1000.0).call_deferred()   # after every _process this frame
	_pipe = pipe
	_obj = obj


func _summary() -> void:
	if _ts.is_empty():
		return
	print("\n".join(_lines))
	var s := _ts.duplicate()
	s.sort()
	var sum := 0.0
	for t in s:
		sum += t
	print("HITCH summary: %d frames, mean %.2f ms, median %.1f, p95 %.1f, p99 %.1f, worst %.1f | over 16.7 ms %d, over 25 ms %d, over 40 ms %d" % [s.size(), sum / s.size(), s[s.size() / 2], s[int(s.size() * 0.95)],
		s[int(s.size() * 0.99)], s[-1], s.filter(func(t): return t > 16.7).size(), s.filter(func(t): return t > 25.0).size(),
		s.filter(func(t): return t > 40.0).size()])


## `-- --inn --hitch-bisect`: the keeper on Main Street at 5 PM with the town in (QA_AT=yard: by the car, the town hidden); per script (every node running it at
## once), its _process and _physics_process switched off for a while: the drop in mean frame, scripts and physics ms, and in
## frames whose scripts took over 8 ms. Biggest first.
func _bisect() -> void:
	var w: World = _world
	while w.road == null:
		await get_tree().process_frame
	var keeper := get_tree().get_first_node_in_group("player") as CharacterBody3D
	NightClock.hold = 17.0
	if OS.get_environment("QA_AT") == "yard":   # by the car, as `--qa-light` stands
		while not w.settled():
			await get_tree().process_frame
		keeper.global_position = w.car.global_position + Vector3(2.4, 0.1, 0.0)
		keeper.rotation.y = PI * 0.5
	else:
		w.keep_town = true
		w._stream(World.TOWN)
		while w.town == null:
			await get_tree().process_frame
		keeper.global_position = w.town.to_global(Vector3(26, 1.0, 3))
		keeper.rotation.y = atan2(-1.0, 0.0)
	await get_tree().create_timer(10.0).timeout
	var base := await _measure(600)
	print("BISECT base: frame %.2f ms, scripts %.2f, physics %.2f, frames with scripts over 8 ms %d / 600" % base)
	var by := {}
	for n in get_tree().root.find_children("*", "", true, false):
		if n.get_script() and n != self and n != _late and (n.is_processing() or n.is_physics_processing()):
			by.get_or_add(n.get_script().resource_path, []).append(n)
	var rows := []
	print("BISECT %d scripts, render cpu %.2f ms, setup %.2f" % [by.size(), RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()), RenderingServer.get_frame_setup_time_cpu()])
	for k in by:
		var was := []
		for n in by[k]:
			if not is_instance_valid(n):
				continue
			was.append([n, n.is_processing(), n.is_physics_processing()])
			n.set_process(false)
			n.set_physics_process(false)
		await get_tree().create_timer(0.3).timeout
		var m := await _measure(90)
		for e in was:
			if is_instance_valid(e[0]):
				e[0].set_process(e[1])
				e[0].set_physics_process(e[2])
		rows.append([k, by[k].size(), base[0] - m[0], base[1] - m[1], base[2] - m[2], base[3] / 6.7 - m[3]])
		if rows[-1][3] + rows[-1][4] > 0.12:   # as it goes: the whole list takes ten minutes
			print("BISECT part %-39s x%-4d frame -%.2f ms, scripts -%.2f, physics -%.2f, spikes -%.0f" % rows[-1])
	rows.sort_custom(func(a, b): return a[3] + a[4] > b[3] + b[4])
	for r in rows.slice(0, 25):
		print("BISECT %-44s x%-4d frame -%.2f ms, scripts -%.2f, physics -%.2f, spikes -%.0f" % r)
	get_tree().quit(0)


## `-- --road --check --hitch-log --hitch-drive`: what each script's _process costs while the car drives, measured: this node calls them
## itself, in their order, with a clock round each. Printed with PACE, the dearest first. (A node that stops its own _process goes on.)
func _own_all() -> void:
	for n in get_tree().root.find_children("*", "", true, false):
		if n.get_script() and n.is_processing() and n.has_method("_process") and n != self and n != _late:
			n.set_process(false)
			_mine.append(n)
	_mine = _mine.filter(func(n): return is_instance_valid(n))
	_mine.sort_custom(func(a, b): return a.process_priority < b.process_priority or (a.process_priority == b.process_priority and a.is_inside_tree() and b.is_inside_tree() and b.is_greater_than(a)))


func _run_all(dt: float) -> void:
	for n in _mine:
		if is_instance_valid(n) and n.is_inside_tree() and n.can_process() and n.get_script().resource_path.get_file() != _skip:
			var t0 := Time.get_ticks_usec()
			n._process(dt)
			var k: String = n.get_script().resource_path if is_instance_valid(n) else "gone"
			_cost[k] = _cost.get(k, 0) + Time.get_ticks_usec() - t0


## `--hitch-kinds`: with PACE, how many nodes of each kind Godot itself works on every frame, and what is on screen.
func _kinds() -> void:
	var by := {}
	for n in get_tree().root.find_children("*", "", true, false):
		if n.is_processing_internal() and n.can_process():
			by[n.get_class()] = by.get(n.get_class(), 0) + 1
			if n is AnimationPlayer and n.is_playing():
				by["playing"] = by.get("playing", 0) + 1
		elif n is AudioStreamPlayer3D and n.playing:
			by["sounds"] = by.get("sounds", 0) + 1
		elif n is SubViewport and n.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			by["viewports"] = by.get("viewports", 0) + 1
	print("KINDS ", by, " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " objects ", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), " nav ", snappedf(Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0, 0.1), " bodies ", Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), " pairs ", Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS), " cam ", get_viewport().get_camera_3d())


## [mean frame ms, mean scripts ms, mean physics ms, frames whose scripts took over 8 ms] over n frames
func _measure(n: int) -> Array:
	var f := 0.0
	var pr := 0.0
	var ph := 0.0
	var spikes := 0
	var last := Time.get_ticks_usec()
	for i in n:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		f += (now - last) / 1000.0
		last = now
		pr += _proc_ms
		ph += _phys_ms
		spikes += 1 if _proc_ms > 8.0 else 0
	return [f / n, pr / n, ph / n, spikes]


## `-- --road --hitch-ab`: parked at the road's first bay once the world has settled: what building a person costs (whole,
## bare, a bare copy), the first frames of the town showing (three times), then frame, scripts and physics ms with the
## hidden town in the tree, taken out, and in again.
func _ab() -> void:
	var w: World = _world
	while not w.settled():
		await get_tree().process_frame
	await get_tree().create_timer(4.0).timeout
	for mode in ["instantiate only", "full, in tree", "bare, new look", "bare, copy"]:
		var ms := []
		for i in 6:
			var look: Dictionary = TownFolk.OUTFITS[i % TownFolk.OUTFITS.size()].duplicate()
			look["w"] = 1.0 + i * 0.001   # a new look each time, unless copying
			if mode == "bare, copy":
				look["w"] = 1.0 + i * 0.001
			await get_tree().process_frame
			var t0 := Time.get_ticks_usec()
			if mode == "instantiate only":
				(load(Guest.tripo_path(look)) as PackedScene).instantiate().free()
			else:
				var g := Guest.new()
				g.data = {"look": look}
				add_child(g)
				g.build(mode != "full, in tree")
				ms.append(0)
				ms[-1] = (Time.get_ticks_usec() - t0) / 1000.0
				g.queue_free()
				continue
			ms.append((Time.get_ticks_usec() - t0) / 1000.0)
		print("AB build %-18s %s ms" % [mode, ms.map(func(x): return "%.1f" % x)])
	for k in 3:
		w._show_town(true)
		var rows := []
		for i in 8:
			await get_tree().process_frame
			rows.append("%.0f/%.0f/%.0f/n%d" % [(Time.get_ticks_usec() - _last) / 1000.0, _phys_ms, _proc_ms, NavigationServer3D.map_get_iteration_id(w._resident.get_world_3d().navigation_map)])
		print("AB show %d frame/phys/proc ms, nav map iteration: %s" % [k, " ".join(rows)])
		await get_tree().create_timer(2.0).timeout
		w._show_town(false)
		await get_tree().create_timer(1.0).timeout
	var t := w._resident
	for step in ["town in (hidden)", "town out", "town in again", "town out again"]:
		if step.begins_with("town out"):
			t.get_parent().remove_child(t)
		elif step == "town in again":
			w.add_child(t)
		await get_tree().create_timer(2.0).timeout
		var m := await _measure(900)
		print("AB %-18s frame %.2f ms, scripts %.2f, physics %.2f, script spikes %d / 900, nodes %d" % [step, m[0], m[1], m[2], m[3], int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
	w.add_child(t)
	get_tree().quit(0)
