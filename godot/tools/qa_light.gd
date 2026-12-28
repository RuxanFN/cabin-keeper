extends Node
## Dev helper: `godot --path godot --audio-driver Dummy -- --inn --qa-light <existing dir>` from the keeper's own eyes, once the world has settled.
## QA_LIGHT picks the parts (all by default, comma-separated):
## `hearth`: stand by the fire and turn all the way round: prints how bright each view is (a light that drops out shows as a step);
## `shadow`: stand still with your back to the fire: how much the picture moves from frame to frame, and the most in one spot;
## `far`: the haze and the fog: over the valley, the yard and up the road, by hour and weather, in one sheet (`far.png`);
## `looks`: the inn, yard, road and town at set hours; `walk`: along the drive, a picture every 2 m; `car`: getting in and driving off, every slow frame.

const HOURS := {"dusk": 18.2, "night": 23.0, "dawn": 29.4, "noon": 12.0, "three": 15.0}
const LOOKS := [   # name, eye, target (the inn's space), hours
	["room_hearth", Vector3(1.6, 1.6, 1.9), Vector3(-0.4, 1.1, -2.6), ["night", "noon"]],
	["room_table", Vector3(1.0, 1.65, -1.2), Vector3(-3.0, 1.0, 1.6), ["night", "noon"]],
	["room_bed", Vector3(-1.2, 1.65, 0.6), Vector3(3.3, 0.9, 0.2), ["night"]],
	["broom", Vector3(2.0, 1.5, 1.7), Vector3(2.9, 1.0, 2.9), ["night"]],
	["broom_top", Vector3(2.45, 1.75, 2.35), Vector3(2.89, 1.3, 2.93), ["night"]],
	["porch", Vector3(-2.5, 1.7, 9.5), Vector3(2, 1.4, 3.5), ["night", "dusk"]],
	["yard", Vector3(9, 1.9, 17), Vector3(1, 1.9, 4), ["night", "dusk", "dawn", "noon", "three"]],
	["woods", Vector3(-3, 1.7, 12), Vector3(-16, 3.0, 22), ["night", "dusk", "noon", "three"]],
	["drive", Vector3(3, 1.7, 14), Vector3(5, 1.0, 40), ["night", "dusk", "noon"]],
]

var dir := ""
var _p: CharacterBody3D
var _cam: Camera3D


func _ready() -> void:
	_go()


func _wants(k: String) -> bool:
	var only := OS.get_environment("QA_LIGHT")
	return only == "" or k in only.split(",")


func _go() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var w := get_tree().root.find_children("*", "World", true, false)
	while w.is_empty() or not w[0].settled():
		await get_tree().process_frame
		w = get_tree().root.find_children("*", "", true, false).filter(func(n): return n is World)
	await get_tree().create_timer(3.0).timeout
	_p = get_tree().get_first_node_in_group("player")
	print("QA settled at %.1f s" % (Time.get_ticks_msec() / 1000.0))
	var inn := get_parent().get_node("Inn") as Node3D
	if Wake.inst:   # night 1 starts with the hearth cold and the power off
		Wake.inst.all_for_you()
	for f in 10:
		await get_tree().process_frame
	inn.get_node("Fire").set_fire(80.0)
	print("QA fire %.0f, asleep %s, power %.1f" % [GameState.n.fire, Wake.asleep(), Wake.power()])
	if _wants("hearth"):
		await _hearth()
	if _wants("shadow"):
		await _shadow()
	if _wants("looks"):
		await _looks(inn)
	if _wants("far"):
		await _far(inn)
	if _wants("walk"):
		await _walk()
	if _wants("car"):
		await _car()
	get_tree().quit()


func _shot(name := "") -> Image:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if name:
		img.save_png(dir.path_join(name + ".png"))
	return img


static func _mean(img: Image) -> float:
	var i := img.duplicate() as Image
	i.convert(Image.FORMAT_RGB8)
	i.resize(32, 18, Image.INTERPOLATE_TRILINEAR)
	var s := 0.0
	for y in 18:
		for x in 32:
			s += i.get_pixel(x, y).get_luminance()
	return s / 576.0


func _stand(at: Vector3, yaw: float, pitch := 0.0) -> void:
	_p.global_position = at
	_p.velocity = Vector3.ZERO
	_p.rotation.y = yaw
	_p.cam.rotation.x = pitch


func _hearth() -> void:
	NightClock.hold = 23.0
	_p.cam.make_current()
	var sheet := Image.create(320 * 6, 180 * 4, false, Image.FORMAT_RGB8)
	for at in [Vector3(0.2, 0.05, -1.25), Vector3(0.2, 0.05, -0.6)]:
		_stand(at, 0.0)
		await get_tree().create_timer(2.0).timeout
		var row := []
		for i in 72:
			_stand(at, TAU * i / 72.0, -0.1)
			for f in 4:
				await get_tree().process_frame
			var img := await _shot()
			row.append(snappedf(_mean(img), 0.001))
			if i % 3 == 0:
				img.convert(Image.FORMAT_RGB8)
				img.resize(320, 180, Image.INTERPOLATE_TRILINEAR)
				sheet.blit_rect(img, Rect2i(0, 0, 320, 180), Vector2i((i / 3 % 6) * 320, (i / 18) * 180))
		print("QA hearth at %s, brightness by 5 degrees: %s" % [at, row])
		sheet.save_png(dir.path_join("hearth_turn_%.0f.png" % absf(at.z * 100)))


func _shadow() -> void:
	NightClock.hold = 23.0
	_p.cam.make_current()
	for v in [["back", PI, -0.55], ["side", PI * 0.5, -0.5], ["fire", 0.0, -0.5]]:
		_stand(Vector3(0.2, 0.05, -1.25), v[1], v[2])
		await get_tree().create_timer(2.0).timeout
		var a := await _shot("shadow_%s_0" % v[0])
		var sum := 0.0
		var most := 0.0
		for k in 12:
			await get_tree().create_timer(0.1).timeout
			var b := await _shot("shadow_%s_1" % v[0] if k == 5 else "")
			var x := a.duplicate() as Image
			var y := b.duplicate() as Image
			for i in [x, y]:
				i.convert(Image.FORMAT_RGB8)
				i.resize(96, 54, Image.INTERPOLATE_TRILINEAR)
			var gain := _mean(b) / maxf(_mean(a), 0.001)   # the flicker of the whole picture is not a moving shadow
			for py in 54:
				for px in 96:
					var d := absf(y.get_pixel(px, py).get_luminance() / gain - x.get_pixel(px, py).get_luminance())
					sum += d
					most = maxf(most, d)
			a = b
		print("QA shadow %s: moves %.5f on the whole, at most %.3f in one spot" % [v[0], sum / 12.0 / (96 * 54), most])


func _looks(inn: Node3D) -> void:
	_cam = Camera3D.new()
	_cam.fov = 70
	add_child(_cam)
	_cam.make_current()
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if not c is Film:
			c.visible = false
	NightSky.cloud_hold = 0.1
	for l in LOOKS:
		if not l[0].begins_with(OS.get_environment("QA_LOOK")):   # `QA_LOOK=yard`: only those
			continue
		for h in l[3]:
			NightClock.hold = HOURS[h]
			_cam.look_at_from_position(inn.to_global(l[1]), inn.to_global(l[2]))
			for f in 90:
				_cam.make_current()
				await get_tree().process_frame
			await _shot("look_%s_%s" % [l[0], h])
			print("QA look %s %s" % [l[0], h])
	NightClock.hold = -1.0


func _far(inn: Node3D) -> void:
	_cam = Camera3D.new()
	_cam.fov = 65
	add_child(_cam)
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if not c is Film:
			c.visible = false
	var views := [[Vector3(228, 47, 0), Vector3(190, 14, 380)], [inn.to_global(Vector3(9, 1.9, 17)), inn.to_global(Vector3(-6, 6, -14))],
		[Vector3(Driveway.cx(46.0), 2.2, 46.0), Vector3(Driveway.cx(46.0) + 60.0, 6.0, 130.0)]]
	var sky := get_tree().get_first_node_in_group("night_sky") as NightSky
	var rows := [[13.0, "clear"], [13.0, "fog"], [17.6, "clear"], [23.0, "clear"], [23.0, "fog"], [23.0, "blizzard"]]
	if OS.get_environment("QA_ROWS") != "":   # `QA_ROWS=9:clear,15:fog`: only these
		rows = Array(OS.get_environment("QA_ROWS").split(",")).map(func(r): return [float(r.get_slice(":", 0)), r.get_slice(":", 1)])
	var sheet := Image.create(640 * views.size(), 360 * rows.size(), false, Image.FORMAT_RGB8)
	for r in rows.size():
		NightClock.hold = rows[r][0]
		for v in views.size():
			GameState.n["event"] = rows[r][1]
			_cam.look_at_from_position(views[v][0], views[v][1])
			_cam.make_current()
			await get_tree().process_frame
			for k in 40:
				sky._fog_step(0.2)   # it eases in over seconds
			for f in 40:
				_cam.make_current()
				await get_tree().process_frame
			var img := await _shot()
			img.convert(Image.FORMAT_RGB8)
			img.resize(640, 360, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(img, Rect2i(0, 0, 640, 360), Vector2i(v * 640, r * 360))
	sheet.save_png(dir.path_join("far.png"))
	print("QA far done")
	NightClock.hold = -1.0


## Down the drive from the yard, a picture every 2 m of the same stretch ahead.
func _walk() -> void:
	NightClock.hold = 12.0
	if _cam == null:
		_cam = Camera3D.new()
		_cam.fov = 70
		add_child(_cam)
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if not c is Film:
			c.visible = false
	for i in 24:
		var z := 8.0 + i * 2.0
		_cam.look_at_from_position(Vector3(Driveway.cx(z), 1.7, z), Vector3(Driveway.cx(z + 12.0), 0.6, z + 12.0))
		for f in 30:
			_cam.make_current()
			await get_tree().process_frame
		await _shot("walk_%02d" % i)
	NightClock.hold = -1.0


func _car() -> void:
	NightClock.hold = 12.0
	var car := get_tree().get_first_node_in_group("player_car") as VehicleBody3D
	_p.cam.make_current()
	_stand(car.global_position + Vector3(2.4, 0.1, 0.0), PI * 0.5)
	await get_tree().create_timer(3.0).timeout
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	await _frames("on foot by the car", 3.0)
	GameState.g["carFuel"] = 1.0
	await car.warm(_p)   # as the loading screen does
	await _frames("on foot, the car warmed", 2.0)
	car.interact(_p)
	await _frames("getting in (first person)", 4.0)
	await _frames("sat at the wheel", 3.0)
	await _shot("car_seat")
	car._set_view(false)
	await _frames("chase view", 3.0)
	car._set_view(true)
	await _frames("first person again", 3.0)
	Input.action_press("forward")
	await _frames("driving off", 8.0)
	Input.action_release("forward")
	await _shot("car_drive")


func _frames(what: String, secs: float) -> void:
	var ts: Array = []
	var until := Time.get_ticks_msec() + secs * 1000.0
	while Time.get_ticks_msec() < until:
		var last := Time.get_ticks_usec()
		await RenderingServer.frame_pre_draw   # and nothing asked of the renderer in between: with a render thread, that waits for it
		ts.append((Time.get_ticks_usec() - last) / 1000.0)
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())   # the last frame's
	print("QA %-28s %s | gpu %.1f | draws %d | slow frames %s" % [what, load("res://tools/perf_walk.gd").spread(ts), gpu, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		ts.filter(func(t): return t > 25.0).map(func(t): return roundi(t))])
