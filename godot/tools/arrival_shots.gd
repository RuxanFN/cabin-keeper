extends Node
## `-- --inn --arrival-shots <dir> [--hour 21.5] [--nohud]`: guests arriving by car (guest_car.gd). A lone traveler
## drives up from the road into the first slot, then a couple shares a car into the second; shots follow them through the
## turn in, the doors, climbing out, round the car's tail, up the lane and knocking, then close-ups of the parked cars for
## clipping. Saves each shot and sheet.png, then quits.

var dir := ""
var drive: Driveway
var _cam: Camera3D
var _n := 0
var _sheet := Image.create(1280, 360 * 8, false, Image.FORMAT_RGBA8)


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	NightClock.hold = float(args[args.find("--hour") + 1]) if "--hour" in args else 21.5
	GameState.n["open"] = true
	_cam = Camera3D.new()
	_cam.fov = 60
	get_parent().add_child.call_deferred(_cam)
	await get_tree().create_timer(3.0).timeout
	var mgr := get_tree().get_first_node_in_group("guests_mgr") as Guests
	mgr.clear_guests()
	var solo := mgr.add_guest(mgr.generic_guest(), 0)
	solo.knock_at = mgr.now + 56.0
	solo.approach_door(0.0)
	var car: GuestCar = solo.car
	await _until(func(): return car.d > car.total - 26.0)
	await _shot("lane.png", car.global_position + Vector3(-4.0, 1.6, -9.0), car.global_position + Vector3(0, 0.6, 0))
	await _until(func(): return car.d > car.total - 7.0)
	await _shot("turn_in.png", drive.slot(0).origin + Vector3(-6.5, 2.2, -4.0), car.global_position + Vector3(0, 0.5, 0))
	await _until(func(): return car.state == "doors")
	var side := car.to_global(Vector3(-3.6, 1.5, -1.4))
	await _until(func(): return solo.car_out)
	await get_tree().create_timer(0.5).timeout
	await _shot("climb_out.png", side, car.to_global(Vector3(-0.9, 0.9, 0.3)))
	await get_tree().create_timer(1.4).timeout
	await _shot("step_out.png", side, solo.global_position + Vector3(0, 1.0, 0))
	await get_tree().create_timer(2.2).timeout
	await _shot("round_tail.png", car.to_global(Vector3(-2.6, 1.6, 5.0)), solo.global_position + Vector3(0, 1.0, 0))
	await _until(func(): return solo.global_position.z < 30.0)
	await _shot("up_lane.png", solo.global_position + Vector3(-2.2, 1.7, -5.5), solo.global_position + Vector3(0, 1.0, 0))
	# the couple, sharing the second car (story.gd make_group's "couple")
	var a := mgr.generic_guest()
	var b := mgr.generic_guest()
	a.group = {"kind": "couple", "a": a.key, "b": b.key}
	b.group = a.group
	a.partner = b.key
	b.partner = a.key
	var ga := mgr.add_guest(a, 1)
	var gb := mgr.add_guest(b, 2)
	ga.knock_at = mgr.now + 30.0
	gb.knock_at = ga.knock_at
	ga.approach_door(0.0)
	gb.approach_door(0.0)
	var car2: GuestCar = ga.car
	if car2 != gb.car:
		push_error("arrival shots: the couple took two cars")
	await _until(func(): return solo.state == "knocking")
	await _shot("knock.png", Vector3(4.6, 1.7, 8.6), solo.global_position + Vector3(0, 1.2, 0))
	await _until(func(): return ga.car_out and gb.car_out)
	await get_tree().create_timer(1.1).timeout
	await _shot("pair_out.png", car2.to_global(Vector3(0.0, 2.6, 6.5)), car2.global_position + Vector3(0, 0.7, 0))
	await _until(func(): return car2.state == "parked")
	drive.park(2)
	NightClock.hold = 13.5
	await get_tree().create_timer(0.6).timeout
	await _shot("layby_day.png", drive.slot(1).origin + Vector3(-9.0, 3.0, 5.0), drive.slot(1).origin)
	await _shot("noses_day.png", drive.slot(1).origin + Vector3(4.5, 1.4, 4.0), drive.slot(0).origin + Vector3(0, 0.6, 0))
	await _shot("layby_top.png", drive.slot(1).origin + Vector3(0, 16.0, 0.1), drive.slot(1).origin)
	car.manual = true
	car._door_want[0] = 1
	for i in 40:
		car.step(1.0 / 30.0)
	await _shot("door_open_day.png", car.to_global(Vector3(-3.4, 1.4, -2.2)), car.to_global(Vector3(-0.8, 0.8, 0.0)))
	await _shot("door_inside_day.png", car.to_global(Vector3(-2.3, 1.5, 2.6)), car.to_global(Vector3(-0.8, 0.9, -0.2)))
	_sheet.save_png(dir.path_join("sheet.png"))
	get_tree().quit()


func _until(f: Callable) -> void:
	var t := 0.0
	while not f.call():
		await get_tree().process_frame
		t += get_process_delta_time()
		if t > 120.0:
			push_error("arrival shots: timed out waiting")
			get_tree().quit(1)
			return


func _shot(file: String, from: Vector3, to: Vector3) -> void:
	_cam.current = true
	_cam.look_at_from_position(from, to)
	for k in 3:
		_cam.make_current()
		await RenderingServer.frame_post_draw
	if "--nohud" in OS.get_cmdline_user_args():
		for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
			c.visible = false
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(file))
	img.convert(Image.FORMAT_RGBA8)
	img.resize(640, 360)
	if _n < 16:
		_sheet.blit_rect(img, Rect2i(0, 0, 640, 360), Vector2i((_n % 2) * 640, (_n / 2) * 360))
	_n += 1
	print("saved ", file)
