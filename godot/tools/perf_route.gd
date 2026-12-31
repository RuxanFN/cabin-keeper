extends Node
## Dev helper: `godot --path godot -- --inn --qa-town x --perf-route`: Main Street at 5 PM, stood on, walked and driven with the real
## controls, vsync off. For each part: mean, median, 95th and 99th percentile, the worst frames, and what each slow one spent on physics ticks,
## scripts, drawing and new pipelines. qa_town.gd starts it. QA_ROUTE=stand,walk,drive: some of them; QA_ROUTE_MS=25: what counts as slow.
## `--route-owners`: in the parked car, the draw calls of each part of the scene. `--route-own`: every script is called from here with a clock round it, so a slow frame also names the scripts that took it (a little slower).

const WALK := [Vector2(-14, 6.4), Vector2(18, 6.4), Vector2(26, 3.0), Vector2(31, 0.6), Vector2(41, -3.0), Vector2(50, -8), Vector2(57, -10), Vector2(66, -13),
	Vector2(74, -20), Vector2(67, -33), Vector2(57, -27), Vector2(50, -14), Vector2(40, -3), Vector2(29, 0.6), Vector2(14, -1.5), Vector2(-4, -1.5)]   ## town x, z: Main Street, over the bridge, round the square and back
const WAY := "east"          ## the drive: this one of the town's lanes (town_lanes.json), in from the mountain road, Main Street, the east side and back

var part := ""
var rows := {}               ## part -> [[ms, physics, scripts, drawing, gpu, pipelines, nodes, draws, what else]]
var slow := float(OS.get_environment("QA_ROUTE_MS")) if OS.has_environment("QA_ROUTE_MS") else 25.0
var own := "--route-own" in OS.get_cmdline_user_args()
var w: World
var _phys0 := 0
var _proc0 := 0
var _pre := 0
var _post := 0
var _late: Node
var _pipe := 0
var _nodes := 0
var _spent := {}             ## script -> us this frame (--route-own)
var _total := {}             ## script -> us in this part
var _shine := Vector3.INF
var _shone := 0
var _mirror_was := 0.0
var _extra := {}             ## [part, what was drawn besides the view] -> [frames, ms, ms of drawing, draws]
var _procs: Array = []
var _ticks: Array = []


func run(world: World) -> void:
	w = world
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000   # first in the frame
	process_physics_priority = -1000
	_late = load("res://tools/hitch_late.gd").new()   # last in it
	_late.process_priority = 1000
	add_child(_late)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	RenderingServer.frame_pre_draw.connect(func(): _pre = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(_frame)
	NightClock.hold = float(OS.get_environment("QA_HOUR")) if OS.has_environment("QA_HOUR") else 17.0
	NightSky.cloud_hold = 0.4
	seed(7)
	var only := OS.get_environment("QA_ROUTE").split(",", false)
	var keeper := get_tree().get_first_node_in_group("player") as CharacterBody3D
	_put(keeper, Vector2(26, 3.0), Vector2(60, 3.0))
	await get_tree().create_timer(15.0).timeout   # the street fills up
	await w.car.warm(keeper)   # as the loading screen does for a player; a direct launch skips it
	if "west" in only:   # what of the scene is drawn from Main Street, looking back out of town
		_put(keeper, Vector2(40, -3), Vector2(0, -1.5))
		await get_tree().create_timer(2.0).timeout
		get_tree().paused = true
		print("ROUTE tree base %d" % await _draws())
		for n in [get_tree().current_scene, w.road, w.town]:
			await _tree(n, 0)
		get_tree().paused = false
	if only.is_empty() or "stand" in only:
		await _part("stand", get_tree().create_timer(12.0).timeout)
	if only.is_empty() or "walk" in only:
		_put(keeper, WALK[0], WALK[1])
		await get_tree().create_timer(4.0).timeout
		await _part("walk", _walk.bind(keeper))
	if "planes" in only:   # a plane coming by: each kind, with and without its advertisement
		var planes := get_tree().root.find_children("*", "Planes", true, false)[0] as Planes
		for k in Planes.KINDS:
			for ad in ["", Planes.ADS[0], Planes.ADS[-1]]:
				if not planes.flying.is_empty():
					planes.flying.plane.queue_free()
					planes.flying = {}
				var t := Time.get_ticks_usec()
				await _part("plane %s %s" % [k, ad.left(8)], func():
					planes.send(get_viewport().get_camera_3d().global_position, ad, k)
					print("ROUTE send %s '%s' %.1f ms" % [k, ad, (Time.get_ticks_usec() - t) / 1000.0])
					await get_tree().create_timer(1.5).timeout)
	if only.is_empty() or "drive" in only:
		await _drive(keeper)
	for p in rows:
		_say(p)
	for k in _extra:
		var e: Array = _extra[k]
		print("ROUTE %-10s frames with %-22s %5d, mean %.1f ms, drawing %.1f, draws %d" % [k[0], k[1], e[0], e[1] / e[0], e[2] / e[0], e[3] / e[0]])
	NightClock.hold = -1.0
	NightSky.cloud_hold = -1.0


func _put(n: Node3D, at: Vector2, to: Vector2) -> void:
	n.global_position = w.town.to_global(Vector3(at.x, 1.0, at.y))
	n.look_at(Vector3(w.town.to_global(Vector3(to.x, 0, to.y)).x, n.global_position.y, w.town.to_global(Vector3(to.x, 0, to.y)).z))


func _part(name_: String, what: Variant) -> void:
	_total.clear()
	part = name_
	rows[part] = []
	if what is Signal:
		await what
	else:
		await what.call()
	part = ""
	if own:
		var by := _total.keys()
		by.sort_custom(func(a, b): return _total[a] > _total[b])
		print("ROUTE own %-6s all scripts: %.2f ms a frame" % [name_, _total.values().reduce(func(s, e): return s + e, 0) / 1000.0 / maxi(1, rows[name_].size())])
		for k in by.slice(0, 16):
			print("ROUTE own %-6s %5.2f ms a frame  %s" % [name_, _total[k] / 1000.0 / maxi(1, rows[name_].size()), k])


func _walk(keeper: CharacterBody3D) -> void:
	var life := w.town.get_node("Life") as TownLife
	var way: Array[Vector3] = []
	for i in range(1, WALK.size()):   # round the benches and trees, as the townsfolk go
		for p in life.path(w.town.to_global(Vector3(WALK[i - 1].x, 0, WALK[i - 1].y)), w.town.to_global(Vector3(WALK[i].x, 0, WALK[i].y))):
			way.append(p)
	for goal in way:
		var until := Time.get_ticks_msec() + 25000
		var been := keeper.global_position
		var moved := Time.get_ticks_msec()
		while Time.get_ticks_msec() < until:
			var to := Vector2(goal.x - keeper.global_position.x, goal.z - keeper.global_position.z)
			if to.length() < 1.2:
				break
			if keeper.global_position.distance_to(been) > 0.5:
				been = keeper.global_position
				moved = Time.get_ticks_msec()
			elif Time.get_ticks_msec() - moved > 1500:   # against a bench the townsfolk's way passes close by
				until = 0
			keeper.rotation.y = lerp_angle(keeper.rotation.y, atan2(-to.x, -to.y), 0.06)
			Input.action_press("forward")
			await get_tree().physics_frame
		if Time.get_ticks_msec() >= until:
			print("ROUTE the keeper was set down at ", w.town.to_local(goal), " from ", w.town.to_local(keeper.global_position))
			keeper.global_position = goal + Vector3.UP
	Input.action_release("forward")


func _drive(keeper: Node3D) -> void:
	var traffic := w.town.get_node("Traffic") as TownTraffic
	var pts: PackedVector3Array = traffic.ways[WAY].pts
	var a := w.town.to_global(pts[2])
	var b := w.town.to_global(pts[8])
	keeper.global_position = a + Vector3(2, 1, 2)
	w.car.global_transform = Transform3D(Basis.looking_at((b - a).normalized()), a + Vector3.UP * 0.5)
	w.car.linear_velocity = Vector3.ZERO
	w.car.angular_velocity = Vector3.ZERO
	await get_tree().create_timer(3.0).timeout
	await _part("getting in", func():
		w.car.interact(keeper)
		await get_tree().create_timer(5.0).timeout)
	if "--route-owners" in OS.get_cmdline_user_args():
		await _owners()
		return
	await _part("drive", _steer.bind(traffic, pts))


func _draws() -> int:
	for _i in 3:
		await RenderingServer.frame_post_draw
	return int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))


## The draw calls of each child, and of theirs where there are many.
func _tree(n: Node, deep: int) -> void:
	var rows_ := []
	var with := await _draws()
	for c in n.get_children():
		if is_instance_valid(c) and c is Node3D and c.visible:
			c.visible = false
			rows_.append([with - await _draws(), c])
			c.visible = true
	rows_.sort_custom(func(a, b): return a[0] > b[0])
	for r in rows_.slice(0, 25):
		if r[0] >= 12:
			print("ROUTE tree %s%5d %s" % ["   ".repeat(deep), r[0], r[1].name])
			if is_instance_valid(r[1]) and r[0] >= 60 and deep < 3 and r[1] != w.car:
				await _tree(r[1], deep + 1)


func _owners() -> void:
	var rows_ := []
	var list: Array = w.car.get_node("Model").get_children() + w.car.get_children() + w.road.get_children() + w.road.way.get_children() + w.town.get_children() + w.get_children() + get_tree().current_scene.get_children()
	get_tree().paused = true
	get_viewport().scaling_3d_scale = 0.25   # or the graphics card is what the frame waits for
	for vp in get_tree().root.find_children("*", "SubViewport", true, false):
		print("ROUTE viewport %s %s mode %d, %d draws, %d shadows" % [vp.get_path(), vp.size, vp.render_target_update_mode, vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)])
	print("ROUTE owners, base %d draws, %d of them shadows" % [await _draws(), get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)])
	var env := get_viewport().get_camera_3d().get_world_3d().environment
	var toggles := {"nothing": func(_on): pass, "volumetric fog": func(on): env.volumetric_fog_enabled = on, "ssao": func(on): env.ssao_enabled = on, "ssr": func(on): env.ssr_enabled = on, "sdfgi": func(on): env.sdfgi_enabled = on,
		"glow": func(on): env.glow_enabled = on, "sky": func(on): env.background_mode = Environment.BG_SKY if on else Environment.BG_COLOR,
		"interpolation": func(on): get_tree().physics_interpolation = on, "2D": func(on): get_viewport().set_canvas_cull_mask_bit(0, on)}
	for n in list:
		if n is Node3D and n.visible and n != w.town:
			toggles[str(n.get_path()).trim_prefix("/root/MountainInn/")] = func(on): n.visible = on
	for k: String in toggles:
		var ms := [[], []]
		var draws := [0, 0]
		for _r in 4:
			for on in [1, 0]:
				toggles[k].call(on == 1)
				for _i in 3:
					await RenderingServer.frame_post_draw
				for _i in 10:
					await RenderingServer.frame_post_draw
					ms[on].append((Time.get_ticks_usec() - _pre) / 1000.0)
				draws[on] = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		toggles[k].call(true)
		ms[0].sort()
		ms[1].sort()
		rows_.append([ms[1][20] - ms[0][20], ms[1][20], draws[1] - draws[0], k])
	rows_.sort_custom(func(a, b): return a[0] > b[0])
	for r in rows_.slice(0, 45):
		print("ROUTE owner %6.2f ms of %5.2f, %5d draws  %s" % r)
	get_tree().paused = false


func _steer(traffic: TownTraffic, pts: PackedVector3Array) -> void:
	var car := w.car
	var near := 0
	var until := Time.get_ticks_msec() + 180000
	var still := Time.get_ticks_msec()
	var back := 0
	while near < pts.size() - 24 and Time.get_ticks_msec() < until:
		car.trip.stalled = false
		car._engine_on = maxf(car._engine_on, 1.0)
		var at := w.town.to_local(car.global_position)
		for i in range(near, mini(pts.size(), near + 16)):
			if Vector2(pts[i].x - at.x, pts[i].z - at.z).length() < Vector2(pts[near].x - at.x, pts[near].z - at.z).length():
				near = i
		var v: float = car.forward_speed()
		var aim := car.to_local(w.town.to_global(pts[mini(pts.size() - 1, near + 8 + int(v * 0.6))]))
		var ang := atan2(aim.x, -aim.z)
		var bend := absf(ang) > 0.3
		var held := traffic.live().any(func(c):   # someone waits ahead
			var q := car.to_local(c.node.global_position)
			return q.z < 0.0 and q.z > -11.0 and absf(q.x) < 1.6)
		for k in ["forward", "back", "left", "right"]:
			Input.action_release(k)
		if absf(v) > 0.3:
			still = Time.get_ticks_msec()
		if Time.get_ticks_msec() - still > 6000:   # wedged on the corner: back out and try it again
			print("ROUTE stuck at ", at)
			still = Time.get_ticks_msec()
			back = still + 2500
		if Time.get_ticks_msec() < back:
			Input.action_press("back")
			Input.action_press("left" if ang > 0.0 else "right", 0.6)
			await get_tree().physics_frame
			continue
		if held or v > (4.5 if bend else 9.0):
			if v > 0.3:
				Input.action_press("back")
		elif v < (4.0 if bend else 8.0):
			Input.action_press("forward")
		Input.action_press("right" if ang > 0.0 else "left", clampf(absf(ang) / 0.5, 0.0, 1.0))
		await get_tree().physics_frame
	for k in ["forward", "back", "left", "right"]:
		Input.action_release(k)
	print("ROUTE drove %d of %d m, at %s" % [near * traffic.step_m, pts.size() * traffic.step_m, w.town.to_local(car.global_position)])


func _physics_process(dt: float) -> void:
	if _phys0 == 0:
		_phys0 = Time.get_ticks_usec()
	if own and part != "":
		_call_all(_ticks, "_physics_process", dt)


func _process(dt: float) -> void:
	_proc0 = Time.get_ticks_usec()
	if own and part != "":
		if Engine.get_process_frames() % 60 == 0:
			_take()
		_call_all(_procs, "_process", dt)


func _take() -> void:
	for n in get_tree().root.find_children("*", "", true, false):
		if n.get_script() == null or n == self or n == _late or is_ancestor_of(n):
			continue
		if n.is_processing() and n.has_method("_process"):
			n.set_process(false)
			_procs.append(n)
		if n.is_physics_processing() and n.has_method("_physics_process"):
			n.set_physics_process(false)
			_ticks.append(n)
	_procs = _procs.filter(func(n): return is_instance_valid(n))
	_ticks = _ticks.filter(func(n): return is_instance_valid(n))


func _call_all(all: Array, f: String, dt: float) -> void:
	for n in all:
		if is_instance_valid(n) and n.is_inside_tree() and n.can_process():
			var k: String = n.get_script().resource_path.get_file() + ("" if f == "_process" else " tick")
			var t0 := Time.get_ticks_usec()
			n.call(f, dt)
			var us := Time.get_ticks_usec() - t0
			_spent[k] = _spent.get(k, 0) + us
			_total[k] = _total.get(k, 0) + us


## The end of a frame: what it took since the end of the one before.
func _frame() -> void:
	var now := Time.get_ticks_usec()
	var pipe := int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)
		+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION))
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	if part != "" and _post:
		var ms := (now - _post) / 1000.0
		var vp := get_viewport().get_viewport_rid()
		var row := [ms, (_proc0 - _phys0) / 1000.0 if _phys0 else 0.0, (int(_late.t) - _proc0) / 1000.0, (now - _pre) / 1000.0, RenderingServer.viewport_get_measured_render_time_gpu(vp), pipe - _pipe, nodes - _nodes,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), "", w.town.to_local(get_viewport().get_camera_3d().global_position)]
		if ms > slow:
			var cam := get_viewport().get_camera_3d()
			var by := _spent.keys()
			by.sort_custom(func(x, y): return _spent[x] > _spent[y])
			row[8] = "%s %s" % [w.town.to_local(cam.global_position).snapped(Vector3.ONE) if cam else "", ", ".join(by.slice(0, 4).map(func(k): return "%s %.1f" % [k, _spent[k] / 1000.0]))]
		rows[part].append(row)
		var shine := w.car.find_child("CarShine", false, false) as Node3D
		if shine.global_position != _shine:   # the cars' reflections are taken again, a side a frame
			_shine = shine.global_position
			_shone = 7
		_shone -= 1
		var extra: Array = _extra.get_or_add([part, "the cars' reflections" if _shone >= 0 else "the mirror" if w.car.cockpit._mirror_t > _mirror_was else "neither"], [0, 0.0, 0.0, 0])
		_mirror_was = w.car.cockpit._mirror_t
		extra[0] += 1
		extra[1] += ms
		extra[2] += row[3]
		extra[3] += row[7]
	_spent.clear()
	_post = now
	_phys0 = 0
	_pipe = pipe
	_nodes = nodes


func _say(p: String) -> void:
	var r: Array = rows[p]
	if r.is_empty():
		return
	var ts: Array = r.map(func(e): return e[0])
	ts.sort()
	var mean := func(i: int) -> float: return r.reduce(func(s, e): return s + e[i], 0.0) / r.size()
	var over := func(ms: float) -> int: return ts.filter(func(t): return t > ms).size()
	print("ROUTE %-10s %5d frames, mean %.1f ms (%.0f fps), median %.1f, p95 %.1f, p99 %.1f, worst %.1f | over 8.33 ms %.1f%%, over 16.7 %d, over 25 ms %d, over 40 %d | physics %.1f, scripts %.1f, drawing %.1f, gpu %.1f, draws %d" % [p, r.size(), mean.call(0),
		1000.0 / mean.call(0), ts[r.size() / 2], ts[int(r.size() * 0.95)], ts[int(r.size() * 0.99)], ts[-1], 100.0 * over.call(8.33) / ts.size(), over.call(16.7), over.call(25.0), over.call(40.0), mean.call(1), mean.call(2), mean.call(3), mean.call(4), mean.call(7)])
	for k in 16 if r.size() > 1600 else 0:   # where along the way it is slow
		var bit := r.slice(r.size() * k / 16, r.size() * (k + 1) / 16)
		var m := func(i: int) -> float: return bit.reduce(func(s, e): return s + e[i], 0.0) / bit.size()
		print("ROUTE   %-6s from (%.0f, %.0f): mean %.1f ms, physics %.1f, scripts %.1f, drawing %.1f, gpu %.1f, draws %d" % [p, bit[0][9].x, bit[0][9].z, m.call(0), m.call(1), m.call(2), m.call(3), m.call(4), m.call(7)])
	var worst := range(r.size())
	worst.sort_custom(func(a, b): return r[a][0] > r[b][0])
	for i in worst.slice(0, 12):
		if r[i][0] > slow:
			print("ROUTE   %-10s %6.1f ms at frame %5d: physics %.1f, scripts %.1f, drawing %.1f, gpu %.1f, pipelines +%d, nodes %+d, at %s" % [p, r[i][0], i, r[i][1], r[i][2], r[i][3], r[i][4], r[i][5], r[i][6], r[i][8]])
