extends Node
## Dev helper: `godot --path godot -- --inn --qa-town x --perf-route`: Main Street at 5 PM, stood on, walked and driven with the real
## controls, vsync off. For each part: mean, median, 95th and 99th percentile, the worst frames, and what each slow one spent on physics ticks,
## scripts, drawing and new pipelines. qa_town.gd starts it. QA_ROUTE=stand,walk,drive: some of them; QA_ROUTE_MS=25: what counts as slow.
## `--route-own`: every script is called from here with a clock round it, so a slow frame also names the scripts that took it (a little slower).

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
var _procs: Array = []
var _ticks: Array = []


func run(world: World) -> void:
	w = world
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
	NightClock.hold = 17.0
	NightSky.cloud_hold = 0.4
	seed(7)
	var only := OS.get_environment("QA_ROUTE").split(",", false)
	var keeper := get_tree().get_first_node_in_group("player") as CharacterBody3D
	_put(keeper, Vector2(26, 3.0), Vector2(60, 3.0))
	await get_tree().create_timer(15.0).timeout   # the street fills up
	if only.is_empty() or "stand" in only:
		await _part("stand", get_tree().create_timer(12.0).timeout)
	if only.is_empty() or "walk" in only:
		_put(keeper, WALK[0], WALK[1])
		await get_tree().create_timer(4.0).timeout
		await _part("walk", _walk.bind(keeper))
	if only.is_empty() or "drive" in only:
		await _drive(keeper)
	for p in rows:
		_say(p)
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
		await get_tree().create_timer(3.0).timeout)
	await _part("drive", _steer.bind(traffic, pts))


func _steer(traffic: TownTraffic, pts: PackedVector3Array) -> void:
	var car := w.car
	var near := 0
	var until := Time.get_ticks_msec() + 180000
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
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), ""]
		if ms > slow:
			var cam := get_viewport().get_camera_3d()
			var by := _spent.keys()
			by.sort_custom(func(x, y): return _spent[x] > _spent[y])
			row[8] = "%s %s" % [w.town.to_local(cam.global_position).snapped(Vector3.ONE) if cam else "", ", ".join(by.slice(0, 4).map(func(k): return "%s %.1f" % [k, _spent[k] / 1000.0]))]
		rows[part].append(row)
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
	print("ROUTE %-10s %5d frames, mean %.1f ms (%.0f fps), median %.1f, p95 %.1f, p99 %.1f, worst %.0f | over 25 ms %d, over 40 %d | physics %.1f, scripts %.1f, drawing %.1f, gpu %.1f, draws %d" % [p, r.size(), mean.call(0),
		1000.0 / mean.call(0), ts[r.size() / 2], ts[int(r.size() * 0.95)], ts[int(r.size() * 0.99)], ts[-1], over.call(25.0), over.call(40.0), mean.call(1), mean.call(2), mean.call(3), mean.call(4), mean.call(7)])
	var worst := range(r.size())
	worst.sort_custom(func(a, b): return r[a][0] > r[b][0])
	for i in worst.slice(0, 12):
		if r[i][0] > slow:
			print("ROUTE   %-10s %6.1f ms at frame %5d: physics %.1f, scripts %.1f, drawing %.1f, gpu %.1f, pipelines +%d, nodes %+d, at %s" % [p, r[i][0], i, r[i][1], r[i][2], r[i][3], r[i][4], r[i][5], r[i][6], r[i][8]])
