extends Node
## Dev helper: `godot --path godot -- --road --check --hitch-log` drives the autopilot to town in real time (no 4x) with
## vsync off and prints, every 2 s, the frames over LIMIT ms (20, or QA_HITCH_MS): where along the road, the pipelines compiled that frame, the nodes
## added, and that frame's physics ticks, the previous frame's scripts (_process) and its render and sync. At the end, a
## `HITCH summary` line: frames over 16.7/25/40 ms. (`--inn` drives from the inn, but the autopilot hits the driveway's
## bend at 1x.) `-- --title --check --hitch-log` watches the inn's first 20 s after the loading screen. Also
## `--hitch-bisect` and `--hitch-ab` below. Added by world.gd.

var LIMIT := float(OS.get_environment("QA_HITCH_MS")) if OS.has_environment("QA_HITCH_MS") else 20.0   ## ms

var _last := 0
var _road := OS.get_environment("QA_ROAD").split_floats(",", false)   ## `QA_ROAD=0.35,0.97`: only that stretch of the drive is counted, and the run ends after it
var _said := 0     ## PACE, every 2 s: the fixed loop takes the same time in every run unless the PC itself is slower
var _sum := 0.0
var _n := 0
var _lines: PackedStringArray = []   ## printed with PACE: a line at every slow frame cost 14 ms, so one slow frame made the next one slow, and a drive at 16 ms was logged as 31 (2026-12-28)
var _owns := false   ## --hitch-drive
var _drove := false
var _mine: Array = []
var _mine_phys: Array = []   ## the same for _physics_process
var _skip := ""
var _cost := {}   ## script -> us since the last PACE
var _frame_cost := {}   ## the same for the last frame alone
var _snow := [0.0, 0, 0.0, 0]   ## ms and frames with SnowTrails' worker busy, and without
var _pipe := [0, 0, 0, 0, 0]
var _obj := 0
var _ts: Array = []
var _world: Node
var _who_was := ""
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
	if "--hitch-gpu" in OS.get_cmdline_user_args():
		_gpu.call_deferred()


func _physics_process(_dt: float) -> void:
	if _phys0 == 0:
		_phys0 = Time.get_ticks_usec()
	for n in _mine_phys:
		if is_instance_valid(n) and n.is_inside_tree() and n.can_process():
			var t0 := Time.get_ticks_usec()
			n._physics_process(_dt)
			var k: String = "phys " + n.get_script().resource_path.get_file() if is_instance_valid(n) else "gone"
			_cost[k] = _cost.get(k, 0) + Time.get_ticks_usec() - t0
			_frame_cost[k] = _frame_cost.get(k, 0) + Time.get_ticks_usec() - t0


## Made so far: canvas, mesh and surface (as things load), draw (while a frame waits), specialization (in the background).
func _pipes() -> Array:
	return [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE,
		Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION].map(func(m): return int(Performance.get_monitor(m)))


func _process(_dt: float) -> void:
	if get_tree().paused:   # _gpu
		_last = 0
		return
	for k in OS.get_environment("QA_HITCH_OFF").split(",", false):   # `QA_HITCH_OFF=sdfgi_enabled,ssr_enabled`: those off in the sky's Environment for the whole run
		var e := get_viewport().world_3d.environment
		if e == null and get_viewport().get_camera_3d():
			e = get_viewport().get_camera_3d().environment
		if e and e.get(k):
			e.set(k, false)
			print("OFF ", k)
	if _world.autopilot:   # a random night stall would park the run
		_world.car.trip.stalled = false
		_world.car._engine_on = maxf(_world.car._engine_on, 1.0)
	var now := Time.get_ticks_usec()
	var pipe := _pipes()
	var obj := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var counted := _road.is_empty()
	if not counted and _world.road and _world.car:
		var at: float = _world.road.progress(_world.car.global_position)
		counted = at >= _road[0] and at <= _road[1]
		if at > _road[1] and not _ts.is_empty():
			get_tree().quit(0)
			return
	if counted and _last and Time.get_ticks_msec() > 4000:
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
			_lines.append("HITCH %6.1f ms at %.1f s, road %s | pipelines +%d (%s), nodes +%d | pieces %d | phys %.1f, last proc %.1f, render+sync %.1f" % [
				ms, Time.get_ticks_msec() / 1000.0, along, pipe.reduce(func(a, b): return a + b) - _pipe.reduce(func(a, b): return a + b),
				"canvas mesh surface draw spec " + " ".join(range(5).map(func(i): return str(pipe[i] - _pipe[i]))), obj - _obj, w._pieces.size(),
				phys, _proc_ms, after] + _who() + _drawn())
	_sum += (now - _last) / 1000.0
	_n += 1
	var st := SnowTrails.inst
	if st:
		var i := 0 if st._task != -1 else 2
		_snow[i] += (now - _last) / 1000.0
		_snow[i + 1] += 1
	if now - _said > int(1e6 * float(OS.get_environment("QA_PACE") if OS.has_environment("QA_PACE") else "2")):   # printing is itself a slow frame: `QA_PACE=15` for a clean drive
		var t0 := Time.get_ticks_usec()
		var x := 0
		for i in 20000:
			x += i
		print("PACE at %.0f s: frame %.1f ms, scripts %.1f, a fixed loop %.2f ms, window %s, snow job: %.1f ms over %d frames, none: %.1f over %d, waiting %d" % [now / 1000000.0, _sum / _n, _proc_ms, (Time.get_ticks_usec() - t0) / 1000.0, "in front" if get_window().has_focus() else "behind",
			_snow[0] / maxf(1.0, _snow[1]), _snow[1], _snow[2] / maxf(1.0, _snow[3]), _snow[3], st._jobs.size() + st._gather.size() if st else 0])
		_drove = _drove or _world.car != null and _world.car.driving
		if _owns and _drove:   # not before the drive: with this node calling them, the title's own check found its camera standing still
			var by := _cost.keys()
			by.sort_custom(func(a, b): return _cost[a] > _cost[b])
			print("COST all %.2f " % (_cost.values().reduce(func(a, b): return a + b, 0) / 1000.0 / _n), ", ".join(by.slice(0, 40 if OS.has_environment("QA_PACE") else 7).map(func(k): return "%s %.2f" % [k.get_file(), _cost[k] / 1000.0 / _n])))
			_cost.clear()
			var skips := ("none," + OS.get_environment("QA_SKIP")).split(",", false)   # `QA_SKIP=car_parts.gd,car_cockpit.gd`: 2 s with none left out, 2 s without the first...
			_skip = skips[(skips.find(_skip) + 1) % skips.size()]
			print("SKIP ", _skip)
			_own_all()
		var vp := get_viewport().get_viewport_rid()
		if OS.has_environment("QA_DRAWN"):   # see _drawn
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
		_who_was = _who()
		_frame_cost.clear()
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
	print("HITCH summary: %d frames, mean %.2f ms, median %.1f, p95 %.1f, p99 %.1f, worst %.1f | over 8.33 ms %d, over 16.7 ms %d, over 25 ms %d, over 40 ms %d" % [s.size(), sum / s.size(), s[s.size() / 2], s[int(s.size() * 0.95)],
		s[int(s.size() * 0.99)], s[-1], s.filter(func(t): return t > 8.33).size(), s.filter(func(t): return t > 16.7).size(), s.filter(func(t): return t > 25.0).size(),
		s.filter(func(t): return t > 40.0).size()])


## `-- --road --check --hitch-log --hitch-gpu`: on the drive, at each of QA_AT's places along the road (0 to 1; `QA_AT=0.72,0.97`), the game
## stands still and one part of the picture after another goes off: the graphics time each takes, seen from the driver's seat.
func _gpu() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var at := OS.get_environment("QA_AT").split_floats(",", false) if OS.has_environment("QA_AT") else PackedFloat64Array([0.72, 0.97])
	var root := get_viewport()
	for where in at:
		while _world.road == null or _world.car == null or not _world.car.driving or _world.road.progress(_world.car.global_position) < where:
			await get_tree().process_frame
		get_tree().paused = true
		var car: Node3D = _world.car
		var ck = car.cockpit
		var e: Environment = root.world_3d.environment if root.world_3d.environment else root.get_camera_3d().environment
		var sun := get_tree().root.find_children("*", "DirectionalLight3D", true, false).filter(func(l): return l.is_visible_in_tree() and l.shadow_enabled and l.get_viewport() == root)
		if OS.get_environment("QA_DRILL") != "":   # `QA_DRILL=1`: each branch of the town and the road instead, dearest first
			await _drill(where)
			get_tree().paused = false
			continue
		var steps := {}
		for k in ["sdfgi_enabled", "ssao_enabled", "ssil_enabled", "ssr_enabled", "volumetric_fog_enabled", "glow_enabled"]:
			if e.get(k):
				steps[k] = func(on): e.set(k, on)
		steps["msaa"] = func(on): root.msaa_3d = Viewport.MSAA_4X if on else Viewport.MSAA_DISABLED
		var shine := car.get_node_or_null("CarShine") as CarShine
		if shine:   # the picture cars take while you move, against the one with the trees and houses
			steps["shine"] = func(on):
				shine.cull_mask = CarShine.ALL if on else CarShine.AFAR
				shine.global_position.y += 0.02
			steps["shine"].call(true)
		steps["smaa"] = func(on): root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if on else Viewport.SCREEN_SPACE_AA_DISABLED
		steps["sun shadow"] = func(on): for l in sun: l.shadow_enabled = on
		steps["car"] = func(on): car.visible = on
		for vp in get_tree().root.find_children("*", "SubViewport", true, false):
			if vp.render_target_update_mode != SubViewport.UPDATE_DISABLED:
				var was: int = vp.render_target_update_mode
				steps["vp %s %s" % [vp.get_parent().name, vp.size]] = func(on): vp.render_target_update_mode = was if on else SubViewport.UPDATE_DISABLED
		var omni := get_tree().root.find_children("*", "Light3D", true, false).filter(func(l): return not l is DirectionalLight3D and l.is_visible_in_tree())
		steps["%d lamps" % omni.size()] = func(on): for l in omni: l.visible = on
		var eye := root.get_camera_3d().global_position
		var cast_l := omni.filter(func(l): return l.shadow_enabled)
		steps["%d lamps' shadows" % cast_l.size()] = func(on): for l in cast_l: l.shadow_enabled = on
		var kinds := {}
		for l in omni:
			var d: float = l.global_position.distance_to(eye)
			if d < l.distance_fade_begin + l.distance_fade_length or not l.distance_fade_enabled:
				var kk := String(_world.get_path_to(l)).get_slice("/", 0) + "/" + String(_world.get_path_to(l)).get_slice("/", 1)
				kinds[kk] = kinds.get(kk, 0) + 1
		print("LAMPS lit from here: ", kinds)
		for from in [45.0, 90.0]:
			var some := omni.filter(func(l): return l.global_position.distance_to(eye) > from)
			steps["%d lamps past %d m" % [some.size(), from]] = func(on): for l in some: l.visible = on
		var near_l := omni.filter(func(l): return l.global_position.distance_to(eye) <= 45.0)
		var by := {}
		for l in near_l:
			by.get_or_add("car" if car.is_ancestor_of(l) else String(l.get_script().resource_path.get_file()) if l.get_script() else String(l.get_parent().name).rstrip("0123456789") + "/" + String(l.name).rstrip("0123456789"), []).append(l)
		for kk in by:
			var them: Array = by[kk]
			steps["near lamps %s x%d %s" % [kk, them.size(), "/".join(them.slice(0, 10).map(func(l): return "%.0f" % (l.spot_range if l is SpotLight3D else l.omni_range)))]] = func(on): for l in them: l.visible = on
		var ghosts := omni.filter(func(l): return l is OmniLight3D and l.get_parent().get_script() and String(l.get_parent().get_script().resource_path).contains("shop"))
		steps["%d shop lamps" % ghosts.size()] = func(on): for l in ghosts: l.visible = on
		var many := get_tree().root.find_children("*", "GPUParticles3D", true, false).filter(func(l): return l.is_visible_in_tree())
		steps["%d particles" % many.size()] = func(on): for l in many: l.visible = on
		var ui := get_tree().root.find_children("*", "CanvasLayer", true, false).filter(func(l): return l.visible)
		steps["2D"] = func(on): for l in ui: l.visible = on
		if _world.town:
			steps["town"] = func(on): _world.town.visible = on
			for n in ["Woods", "Houses", "Ground", "Life", "ClayYards"]:
				steps["town " + n] = func(on): _world.town.get_node(n).visible = on
			var rooms: Array = _world.town.get_node("TownInsides").rooms
			steps["%d rooms" % rooms.size()] = func(on): for r in rooms: r[0].visible = on
			var cast := rooms.filter(func(r): return r[0].cast_shadow == 1)
			var shells: Array = _world.town.get_node("TownInsides").shells
			steps["%d buildings" % shells.size()] = func(on): for r in shells: r[0].visible = on
			steps["%d rooms' shadows" % cast.size()] = func(on): for r in cast: r[0].cast_shadow = 1 if on else 0
			var town_cast: Array = _world.town.find_children("*", "GeometryInstance3D", true, false).filter(func(g): return g.cast_shadow == 1 and g.is_visible_in_tree())
			steps["%d town shadows" % town_cast.size()] = func(on): for r in town_cast.filter(is_instance_valid): r.cast_shadow = 1 if on else 0
		steps["fine meshes (lod 4 px)"] = func(on): root.mesh_lod_threshold = 1.0 if on else 4.0
		steps["far meshes (lod 30 px)"] = func(on): root.mesh_lod_threshold = 1.0 if on else 30.0
		for px in [1.5, 2.0, 3.0]:
			steps["lod %.1f px" % px] = func(on): root.mesh_lod_threshold = 1.0 if on else px
		var sees := root.get_camera_3d()
		var mask := sees.cull_mask
		steps["everything 3D"] = func(on): sees.cull_mask = mask if on else 0
		var flat := get_tree().root.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.is_visible_in_tree() and m.mesh is QuadMesh and m.extra_cull_margin > 1000.0)
		for m in flat:
			steps["sheet " + m.name] = func(on): m.visible = on
		steps["clay detail"] = func(on): RenderingServer.global_shader_parameter_set("ck_cheap", 0.0 if on else 1.0)
		steps["44% of the pixels"] = func(on): root.scaling_3d_scale = 1.0 if on else 0.667
		for n in ["Windshield"]:
			var w := car.find_child(n, true, false) as Node3D
			if w:
				steps["car " + n] = func(on): w.visible = on
		steps["road"] = func(on): _world.road.visible = on
		for m in car.find_children("*", "MeshInstance3D", true, false):   # see-through parts of the car: the glass covers the whole picture
			if m.is_visible_in_tree() and (String(m.name).contains("lass") or String(m.name).contains("Pane")):
				steps["car " + m.name] = func(on): m.visible = on
		print("GPU at %.2f: all on %.2f ms, sky hour %.1f" % [where, await _gpu_ms(), NightClock.sky_hour()])
		var only := OS.get_environment("QA_ONLY").split("|", false)   # QA_ONLY="lod|sheet": just the steps with one of these in their name
		for k: String in steps:
			if not only.is_empty() and not Array(only).any(func(o): return k.contains(o)):
				continue
			steps[k].call(false)
			var off := await _gpu_ms()
			if OS.has_environment("QA_SAVE"):   # QA_SAVE=<folder>: a picture without each part, and one with all
				root.get_texture().get_image().save_png("%s/%d_%s.png" % [OS.get_environment("QA_SAVE"), int(where * 100), k.validate_filename().replace(" ", "_")])
			steps[k].call(true)
			var t := _tris()
			var back := await _gpu_ms()
			if OS.has_environment("QA_SAVE"):
				root.get_texture().get_image().save_png("%s/%d_all.png" % [OS.get_environment("QA_SAVE"), int(where * 100)])
			print("GPU at %.2f without %-34s %6.2f ms, saves %5.2f (%.1f M seen, %.1f M shadows, %d draws)" % [where, k, off, back - off, t[0] / 1e6, t[1] / 1e6, t[2]])
		get_tree().paused = false
	get_tree().quit(0)


func _drill(where: float) -> void:
	var all := await _gpu_ms()
	var tris := _tris()
	print("DRILL at %.2f: %.2f ms, triangles seen %.2f M, in shadows %.2f M, draws %d" % [where, all, tris[0] / 1e6, tris[1] / 1e6, tris[2]])
	if OS.get_environment("QA_DRILL") == "tris":   # only that line
		return
	var list: Array = []
	for z in [_world.town, _world.road]:
		if z:
			for c in z.get_children():
				if c is Node3D and c.visible:
					var big: bool = c.get_child_count() > 1 and c.find_children("*", "GeometryInstance3D", true, false).size() > 400
					list.append_array(c.get_children().filter(func(k): return k is Node3D and k.visible) if big else [c])
	var rows := []
	for c: Node3D in list:   # three frames each
		c.visible = false
		for i in 3:
			await get_tree().process_frame
		var t := _tris()
		c.visible = true
		rows.append([tris[0] - t[0], tris[1] - t[1], tris[2] - t[2], c])
	rows.sort_custom(func(a, b): return a[0] + a[1] > b[0] + b[1])
	for row in rows.slice(0, 40):
		print("DRILL %-44s seen %7.0f k, shadows %7.0f k, draws %5d" % [String(_world.get_path_to(row[3])).right(44), row[0] / 1e3, row[1] / 1e3, row[2]])


## [triangles in the picture, triangles in the shadow maps, draw calls of both]
func _tris() -> Array:
	var vp := get_viewport().get_viewport_rid()
	var a := RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	var b := RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	return [a, b, RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		+ RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)]


## Frame time, the mean over 0.5 s after the picture has settled: the scripts stand still, so this is the graphics card's.
func _gpu_ms() -> float:
	await get_tree().create_timer(0.25, true).timeout
	var t0 := Time.get_ticks_usec()
	var n := 0
	while Time.get_ticks_usec() - t0 < 500000:
		await get_tree().process_frame
		n += 1
	return (Time.get_ticks_usec() - t0) / 1000.0 / n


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
	for n in get_tree().root.find_children("*", "", true, false):
		if n.get_script() and n.is_physics_processing() and n.has_method("_physics_process") and n != self:
			n.set_physics_process(false)
			_mine_phys.append(n)
	_mine_phys = _mine_phys.filter(func(n): return is_instance_valid(n))
	_mine = _mine.filter(func(n): return is_instance_valid(n))
	_mine.sort_custom(func(a, b): return a.process_priority < b.process_priority or (a.process_priority == b.process_priority and a.is_inside_tree() and b.is_inside_tree() and b.is_greater_than(a)))


func _run_all(dt: float) -> void:
	for n in _mine:
		if is_instance_valid(n) and n.is_inside_tree() and n.can_process() and n.get_script().resource_path.get_file() != _skip:
			var t0 := Time.get_ticks_usec()
			n._process(dt)
			var k: String = n.get_script().resource_path if is_instance_valid(n) else "gone"
			_cost[k] = _cost.get(k, 0) + Time.get_ticks_usec() - t0
			_frame_cost[k] = _frame_cost.get(k, 0) + Time.get_ticks_usec() - t0


## What the picture just drawn took: the main view's own time on both processors, its triangles
func _drawn() -> String:
	if not OS.has_environment("QA_DRAWN"):   # asking makes a render thread of its own stop and answer: only with `--render-thread safe`
		return ""
	var vp := get_viewport().get_viewport_rid()
	var t := _tris()
	var at_work := {}
	for j in Job._jobs:
		for th: Thread in Job._jobs[j]:
			if th.is_alive():
				at_work[Job.what.get(j, "?")] = at_work.get(Job.what.get(j, "?"), 0) + 1
	return " | jobs %s" % [at_work] + " | cpu %.1f gpu %.1f setup %.1f, %.1f M seen %.1f M shadows %d draws" % [RenderingServer.viewport_get_measured_render_time_cpu(vp), RenderingServer.viewport_get_measured_render_time_gpu(vp),
		RenderingServer.get_frame_setup_time_cpu(), t[0] / 1e6, t[1] / 1e6, t[2]]


## `--hitch-drive`: the scripts that took over 2 ms of the frame just logged
func _who() -> String:
	var by := _frame_cost.keys().filter(func(k): return _frame_cost[k] > 2000)
	by.sort_custom(func(a, b): return _frame_cost[a] > _frame_cost[b])
	return " | " + ", ".join(by.map(func(k): return "%s %.1f" % [k.get_file(), _frame_cost[k] / 1000.0])) if not by.is_empty() else ""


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
	w.keep_town = true
	for mode in [] if OS.has_environment("QA_SHOW") else ["instantiate only", "full, in tree", "bare, new look", "bare, copy"]:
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
		for on in [true, false]:
			w._show_town(on)
			var rows := []
			for i in 240 if on else 20:
				var part: String = w.woken
				await get_tree().process_frame
				rows.append([_phys_ms, _proc_ms, i, part + _who_was])
			rows.sort_custom(func(a, b): return a[0] > b[0])
			print("AB %s %d: dearest physics steps %s" % ["show" if on else "hide", k, "  ".join(rows.slice(0, 7).map(func(r): return "%.1f ms (frame %d, %s)" % [r[0], r[2], r[3]]))])
			rows.sort_custom(func(a, b): return a[1] > b[1])
			print("AB %s %d: dearest scripts %s" % ["show" if on else "hide", k, "  ".join(rows.slice(0, 5).map(func(r): return "%.1f ms (frame %d, %s)" % [r[1], r[2], r[3]]))])
			await get_tree().create_timer(1.0).timeout
	if OS.has_environment("QA_SHOW"):   # only that
		get_tree().quit(0)
		return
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
