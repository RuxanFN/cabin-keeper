extends Node
## Dev helper: `godot --screen 1 --path godot --audio-driver Dummy -- --inn --qa-blizzard <dir>` saves a blizzard at night and at noon, between squalls and at the
## height of one: from the yard, the porch, indoors at the window, frozen through, the lost traveler's light, and a clear and a foggy night to compare. Writes sheet.png too, then quits.
## With `--road` in place of `--inn`: the drive, from the seat and from behind, and how far the wind carries the car in 1.5 s with the wheel let go.

var dir := ""
var _squall := 0.0
var _event := "blizzard"
var _snow: Snowfall
var _shots: Array[Image] = []


func _process(_dt: float) -> void:
	GameState.n["event"] = _event
	GameState.ui_open = false
	if _snow:   # held where the picture wants it
		_snow._squalling = _squall > 0.5
		_snow._squall_in = 99.0
		SkyLook.squall = _squall


func _snap(file: String) -> void:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(file + ".png"))
	img.convert(Image.FORMAT_RGBA8)
	img.resize(640, 360, Image.INTERPOLATE_LANCZOS)
	_shots.append(img)
	print("saved ", file, "  fps ", Engine.get_frames_per_second())


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await get_tree().create_timer(5.0).timeout
	var inn := get_parent().get_node("Inn") as Node3D
	var player := get_parent().get_node("Player") as Node3D
	_snow = inn.find_children("*", "Snowfall", true, false)[0]
	GameState.g["tutDone"] = true
	inn.get_node("Fire").set_fire(70.0)
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if not c is Film and not c.get_parent() is Hands:
			c.visible = false
	if "--road" in OS.get_cmdline_user_args():
		await _drive()
		return
	var at := func(p: Vector3, look: Vector3) -> void:
		player.global_position = inn.to_global(p)
		var d := look - p - Vector3(0, 1.62, 0)
		player.rotation.y = atan2(-d.x, -d.z)
		player.cam.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	for hour in [23.0, 12.0]:
		NightClock.set_hour(hour)
		for sq in [0.0, 1.0]:
			_squall = sq
			var tag := "%d_%s" % [int(hour), "squall" if sq > 0.5 else "lull"]
			at.call(Vector3(2.4, 0.1, 12.0), Vector3(1.5, 1.8, 3))
			await get_tree().create_timer(5.0 if sq == 0.0 else 2.5).timeout
			GameState.n["body"] = 75.0
			await _snap("yard_" + tag)
			at.call(Vector3(5, 0.1, 24.0), Vector3(1.5, 1.8, 3))
			await get_tree().create_timer(0.6).timeout
			await _snap("far_" + tag)
			at.call(Vector3(2.0, 0.1, 4.5), Vector3(3, 1.5, 20))
			await get_tree().create_timer(0.6).timeout
			await _snap("porch_" + tag)
			at.call(Vector3(0.5, 0.1, 0.0), Vector3(-2.3, 1.4, 3.1))
			await get_tree().create_timer(0.6).timeout
			await _snap("indoors_" + tag)
	NightClock.set_hour(23.0)
	_squall = 0.0
	var lost := StormLost.inst
	lost.who = lost.mgr.add_guest(lost.mgr.generic_guest(), lost.mgr.available_seats()[-1])
	lost.start(false)
	GameState.n["lantern"] = true
	for v in [["lost_far", Vector3(2.46, 0.1, 13.0), 1.0], ["lost_near", Vector3(-3.6, 0.1, 18.6), 1.0], ["lost_squall", Vector3(-1.5, 0.1, 16.8), 2.5]]:
		_squall = 1.0 if v[0] == "lost_squall" else 0.0
		at.call(v[1], lost.who.position + Vector3(0, 1.2, 0))
		await get_tree().create_timer(4.0 if v[0] == "lost_far" else v[2]).timeout
		GameState.n["body"] = 75.0
		await _snap(v[0])
	_squall = 0.0
	at.call(Vector3(2.4, 0.1, 12.0), Vector3(1.5, 1.8, 3))
	for b in [24.0, 2.0]:
		for i in 25:
			GameState.n["body"] = b
			await get_tree().create_timer(0.12).timeout
		await _snap("frozen_%d" % int(b))
	GameState.n["body"] = 100.0
	GameState.n["lantern"] = false
	at.call(Vector3(2.0, 0.1, 4.5), Vector3(3, 1.5, 20))
	for e in ["fog", "calm"]:
		_event = e
		await get_tree().create_timer(6.0).timeout
		await _snap("compare_" + e)
	_finish()


func _drive() -> void:
	var car: VehicleBody3D = get_tree().get_first_node_in_group("player_car")
	var world: Node = get_tree().root.find_children("*", "World", true, false)[0]
	NightClock.set_hour(21.0)
	world.road.traffic.cars.clear()   # an empty road: let go of the wheel, the car ends up in the oncoming lane
	var road: Node3D = world.road
	var best := 0   # the straightest 60 m of the road
	var least := INF
	for k in range(20, road.path.size() - 60):
		var bend := 0.0
		for m in range(k, k + 30):
			bend += absf(road.path_r(m).signed_angle_to(road.path_r(m + 1), Vector3.UP))
		if bend < least:
			least = bend
			best = k
	var way: Vector3 = (road.path[best + 1] - road.path[best]).normalized()
	for c in [["", 0.0], ["blizzard", 0.0], ["blizzard", 1.0]]:
		_event = c[0]
		_squall = c[1]
		await get_tree().create_timer(3.0).timeout
		world.autopilot = false
		for a in ["left", "right", "back", "forward"]:
			Input.action_release(a)
		car._put(Transform3D(Basis.looking_at(way), road.path[best]))
		await get_tree().create_timer(1.0).timeout
		car.linear_velocity = way * 12.0
		Input.action_press("forward")
		var from: Transform3D = car.global_transform
		var side := []
		for i in 3:
			await get_tree().create_timer(0.5).timeout
			side.append(snappedf((from.affine_inverse() * car.global_position).x, 0.01))
		print("wind: '%s' squall %.0f: %.1f m/s after 1.5 s, metres sideways each half second %s, turned %.1f deg, wind %s" % [_event, _squall, car.forward_speed(), side,
			rad_to_deg(wrapf(car.global_rotation.y - from.basis.get_euler().y, -PI, PI)), SkyLook.wind])
		if _event != "":
			await _snap("seat_%s" % ("squall" if _squall > 0.5 else "lull"))
			car._set_view(false)
			await get_tree().create_timer(0.6).timeout
			await _snap("behind_%s" % ("squall" if _squall > 0.5 else "lull"))
			car._set_view(true)
	car._put(Transform3D(Basis.looking_at(way), road.path[best]))
	world.autopilot = true
	for i in 4:   # squalls on and off, the autopilot steering against them
		_squall = float(i % 2)
		var off := 0.0
		for m in 20:
			await get_tree().create_timer(0.1).timeout
			var at: int = world._nearest(car.global_position)
			off = maxf(off, absf(world._lateral(car.global_position, at)))
		print("autopilot: squall %.0f, %.1f m/s, at most %.2f m from the road's middle, at %s" % [_squall, car.forward_speed(), off, car.global_position])
	_finish()


func _finish() -> void:
	var rows := ceili(_shots.size() / 4.0)
	var sheet := Image.create(640 * 4, 360 * rows, false, Image.FORMAT_RGBA8)
	for i in _shots.size():
		sheet.blit_rect(_shots[i], Rect2i(0, 0, 640, 360), Vector2i(i % 4 * 640, i / 4 * 360))
	sheet.save_png(dir.path_join("sheet.png"))
	get_tree().quit()
