extends Node
## Dev helper: `python godot/tools/quiet_run.py godot_console --path godot --fixed-fps 30 --resolution 1280x720 -- --inn --arrival --mute --taxi-shots <dir>` skips the
## opening and films what comes after it, ten pictures a second of game time: a town car round the square (`town_`), then the taxi as the player sees it (`eye_`:
## getting in, the film of the town, pulling in) and from above meanwhile (`top_`), it leaving (`out_`) and a guest's car parking (`guest_`). Then quits.
## TAXI_EVENT=fog for a foggy night, TAXI_ONLY=town,eye,guest for some of it, TAXI_RATE=30 for every frame, TAXI_SKIP=1 presses Esc in the second shot. TAXI_PERF=1 (without
## --fixed-fps) takes no pictures: it prints the frame times of each part instead.

var dir := ""
var _top: SubViewport
var _cam: Camera3D
var _lamp: OmniLight3D
var _n := 0
var _every := 1.0 / float(OS.get_environment("TAXI_RATE")) if OS.get_environment("TAXI_RATE") != "" else 0.1
var _perf := OS.get_environment("TAXI_PERF") != ""


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var a: Arrival = get_parent().get_node("Arrival")
	while a.t < 0.0:
		await get_tree().process_frame
	a.skip()
	if OS.get_environment("TAXI_EVENT") != "":
		GameState.n.event = OS.get_environment("TAXI_EVENT")
	_top = SubViewport.new()
	_top.size = Vector2i(960, 540)
	_top.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_top)
	_top.world_3d = get_viewport().world_3d
	_cam = Camera3D.new()
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cam.fov = 45.0
	_top.add_child(_cam)
	_lamp = OmniLight3D.new()   # the pictures from outside are to see the car by
	_lamp.omni_range = 18.0
	_lamp.light_energy = 2.0
	_lamp.visible = false
	_cam.add_child(_lamp)
	await get_tree().create_timer(2.0).timeout
	var x: Taxi = get_tree().get_first_node_in_group("taxi")
	var p := a.player
	var n: Node3D = x.car.node
	if _wants("town"):
		_lamp.visible = true
		await _town_car()
		_lamp.visible = false
	if not _wants("eye"):
		x._go("in")
		x.view.cam.make_current()
	else:
		for v in [["a0_side", Vector3(5.5, 1.5, 0), Vector3(0, 0.8, 0)], ["a1_driver", Vector3(-1.5, 1.35, -1.1), Vector3(-0.33, 1.1, 0.3)]]:
			_look_at(n.global_transform, v[1], v[2])
			await _save(v[0], true)
		p.global_position = n.global_transform * Vector3(2.6, 0.2, 2.3)
		p.look_at(Vector3(n.global_position.x, p.global_position.y, n.global_position.z))
		p.cam.rotation.x = -0.15
		await get_tree().create_timer(1.0).timeout
		if _perf:   # what the place itself costs, to compare with
			var t0 := Time.get_ticks_msec()
			await _time("standing there", func(): return Time.get_ticks_msec() - t0 < 4000)
		x.use.interact(p)
		if OS.get_environment("TAXI_SKIP") != "":
			while x.view.shown != "shot" or x.view.shot < 1:
				await get_tree().process_frame
			var e := InputEventKey.new()
			e.physical_keycode = KEY_ESCAPE
			e.pressed = true
			Input.parse_input_event(e)
			while x.state == "tour":
				await get_tree().process_frame
			print("taxi: Esc took it to '%s'" % x.state)
		for k in ["board", "off", "tour"]:
			await _film("eye", func(): return x.state == k, Callable(), k)
	await _film("eye", func(): return x.state == "in", func(): _look_at(x.slot_at(), Vector3(-5.0, 9.0, 8.0), Vector3(-1.0, 0, 3.0)))
	await _film("eye", func(): return x.state == "drop" and x._t < 4.0, Callable())
	_lamp.visible = true
	p.global_position += Vector3(-9.0, 0.3, -14.0)
	await _film("out", func(): return is_instance_valid(x) and x.state != "home" or is_instance_valid(x) and x._t < 7.0, func(): _look_at(Transform3D(Basis(), x.slot_at().origin), Vector3(-8.0, 5.0, 1.0), Vector3(-1.5, 0, 4.0)))
	if _wants("guest"):
		await _guest_car(x.world.road if is_instance_valid(x) else null)
	get_tree().quit()


func _wants(k: String) -> bool:
	var only := OS.get_environment("TAXI_ONLY")
	return only == "" or k in only.split(",")


func _town_car() -> void:
	var t: TownTraffic = get_tree().get_nodes_in_group("road_traffic").filter(func(q): return q is TownTraffic and not q is Taxi)[0]
	var c := t.send("square")
	c.s += 196.0
	c.stop = 9
	c.fade = 1.0
	t._place(c)
	c.node.reset_physics_interpolation()
	var t0 := Time.get_ticks_msec()
	var end := Engine.get_process_frames() + 30 * 6
	await _film("town", func(): return Engine.get_process_frames() < end and Time.get_ticks_msec() - t0 < 120000, func(): _look_at((c.node as Node3D).get_global_transform_interpolated(), Vector3(-3.4, 2.0, -4.2), Vector3(0, 0.4, -0.4)))


func _guest_car(road: Node3D) -> void:
	var drive := get_parent().find_child("Driveway", true, false) as Driveway
	var c := Driveway.GUEST_CAR.instantiate()
	c.set_script(GuestCar)
	c.slot = 1
	drive.add_child(c)
	c.setup(drive, 1, road)
	while c.total - c.d > 24.0:
		await get_tree().process_frame
	await _film("guest", func(): return c.state == "drive", func(): _look_at(drive.global_transform * drive.slot(1), Vector3(-7.0, 4.5, 2.0), Vector3(-0.5, 0, 3.5)))


func _look_at(xf: Transform3D, eye: Vector3, at: Vector3) -> void:
	_cam.look_at_from_position(xf * eye, xf * at)


## Ten pictures a second of game time while `on`; `top` places the camera outside, which then films too.
func _film(n: String, on: Callable, top: Callable, part := "") -> void:
	if _perf:
		await _time(n + " " + part, on)
		return
	var t := 0.0
	var shot := 0.0
	while on.call():
		if top.is_valid():
			top.call()
		t += get_process_delta_time()
		if t >= shot:
			shot += _every
			await _save("%s_%04d" % [n, _n], top.is_valid(), n == "eye")
			_n += 1
		else:
			await get_tree().process_frame


func _save(n: String, top: bool, eye := false) -> void:
	_top.render_target_update_mode = SubViewport.UPDATE_ONCE if top else SubViewport.UPDATE_DISABLED
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if top:
		_top.get_texture().get_image().save_jpg(dir.path_join(("top_" if eye else "") + n + ".jpg"), 0.85)
	if eye:
		var i := get_viewport().get_texture().get_image()
		i.resize(960, 540)
		i.save_jpg(dir.path_join(n + ".jpg"), 0.85)


func _time(n: String, on: Callable) -> void:
	var ms := []
	var late := []
	var start := Time.get_ticks_usec()
	var was := start
	while on.call():
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		ms.append((now - was) / 1000.0)
		if ms.size() <= 14:
			print("taxi perf: %s frame %d: %.0f ms, scripts %.0f, physics %.0f, draws %d" % [n, ms.size(), ms[-1], Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		if ms[-1] > 25.0:
			late.append("%.1f s: %.0f" % [(now - start) / 1000000.0, ms[-1]])
		was = now
	if ms.size() > 1:
		var slow := ms.filter(func(q): return q > 25.0)
		var sum: float = ms.reduce(func(a, b): return a + b)
		ms.sort()
		print("taxi perf: %s: %d frames, %.0f fps, median %.1f ms, 99th %.1f, worst %.1f, %d over 25 ms" % [n, ms.size(), 1000.0 * ms.size() / sum, ms[ms.size() / 2], ms[int(ms.size() * 0.99)], ms[-1], slow.size()], ", ".join(late.slice(0, 12)))
