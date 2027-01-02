extends Node
## Dev helper: `godot --path godot -- --inn --car-shots <existing dir>` saves close-ups of the keeper's car parked at the inn:
## a turnaround by day, the wheels in their arches, the bed, the interior through the glass, the driver's door open
## as the keeper gets out, and the headlights at night. Writes car_sheet.png (all at half size), then quits.
## `--fix` instead shows a stall put right under the hood (car_fix.gd), every job at its start, middle and end: fix_sheet.png. `--hour 22.5` for the night.
## With `--road --shots <dir2>` as well, it only holds a late-afternoon sky and adds three side shots of the car on the move
## (leaning into a bend, on the straight, braking for the bay) while world.gd's road shots run and quit.

var dir := ""
var _sheet: Image
var _n := 0
const SHEET_COLS := 3


func _shot(cam: Camera3D, car: Node3D, from: Vector3, at: Vector3, name: String, wait := 0.6) -> void:
	cam.current = true
	cam.look_at_from_position(car.to_global(from), car.to_global(at))
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(name))
	img.convert(Image.FORMAT_RGBA8)
	img.resize(640, 360)
	_sheet.blit_rect(img, Rect2i(0, 0, 640, 360), Vector2i((_n % SHEET_COLS) * 640, (_n / SHEET_COLS) * 360))
	_n += 1
	print("saved ", name)


var _h := 15.8


func _hour(h: float) -> void:
	_h = h


func _process(_dt: float) -> void:   # held every frame: the night's start resets the clock's hold
	NightClock.hold = _h
	GameState.n["day"] = minf(_h, 20.0)


func _drive_shots() -> void:
	var car: VehicleBody3D = get_tree().get_first_node_in_group("player_car")
	var cam := Camera3D.new()
	cam.fov = 45
	add_child(cam)
	var t0 := 0.0
	for s in [[11.0, "drive_a.png"], [21.0, "drive_b.png"], [31.5, "drive_c.png"]]:
		await get_tree().create_timer(s[0] - t0).timeout
		t0 = s[0]
		cam.current = true
		for i in 3:   # a tracking camera off the car's left front quarter, level with the horizon
			cam.look_at_from_position(car.to_global(Vector3(-5.5, 0.4, -2.5)) + Vector3.UP * 1.0, car.global_position + Vector3.UP * 0.8)
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(s[1]))
		print("saved ", s[1], " roll %.1f pitch %.1f v %.1f" % [rad_to_deg(asin(car.global_basis.x.y)), rad_to_deg(asin(car.global_basis.z.y)), car.forward_speed()])
		get_tree().call_group("chase_cam", "make_current")


func _fix_shots() -> void:
	_sheet = Image.create(640 * SHEET_COLS, 360 * 5, false, Image.FORMAT_RGBA8)
	var a := OS.get_cmdline_user_args()
	if "--hour" in a:
		_hour(float(a[a.find("--hour") + 1]))
	await get_tree().create_timer(3.0).timeout
	var car: VehicleBody3D = get_tree().get_first_node_in_group("player_car")
	var pl: Node3D = get_tree().get_first_node_in_group("player")
	var fix: CarFix = car.trip.fix
	pl.global_position = car.to_global(Vector3(0, 0.1, -3.1))
	pl.look_at(Vector3(car.global_position.x, pl.global_position.y, car.global_position.z))
	seed(3)
	car.trip.start_stall()
	car.parts.set_hood(true, true)
	# every job, whatever this stall picked
	fix.todo = ["lead", "clamp", "ice", "start"]
	fix.tight = 0.0
	fix.left = 5
	for i in 5:
		fix._n["Ice%d" % i].visible = true
	fix._n.LeadOn.visible = false
	fix._n.LeadBoot.visible = true
	car.parts.toggle_hood()
	await _fix_shot("lead_a", 1.2)
	fix.aim *= 0.45
	await _fix_shot("lead_b", 0.25)
	fix.aim = Vector2.ZERO
	await _fix_shot("lead_c", 0.3)
	await _fix_shot("clamp_a", 1.3)
	fix.move(Vector2(-160, 0))
	await _fix_shot("clamp_b", 0.1)
	fix.move(Vector2(200, 0))
	await _fix_shot("clamp_c", 0.1)
	while fix.tight < 1.0:
		fix.move(Vector2(-300, 0))
		fix.move(Vector2(300, 0))
	await _fix_shot("ice_a", 1.9)
	fix.press()
	await _fix_shot("ice_b", 0.05)
	while fix.left > 0:
		await get_tree().create_timer(0.3).timeout
		for i in 5:
			var q: Node3D = fix._n["Ice%d" % i]
			if q.visible:
				fix.aim = fix._flat(Vector3(q.position.x, -q.position.z, q.position.y) - CarFix.CARB)
				fix.press()
				break
		if fix.left == 2:
			await _fix_shot("ice_c", 0.02)
	await _fix_shot("start_a", 1.6)
	for k in 3:
		while fix.since > 0.2:
			await get_tree().process_frame
		fix.press()
		await _fix_shot("start_%d" % (k + 1), 0.07)
	await _fix_shot("shut", 3.5)
	_sheet.save_png(dir.path_join("fix_sheet.png"))
	print("FIX stalled %s, hood open %s" % [car.trip.stalled, car.parts.hood_open])
	get_tree().quit()


## `--car-shots <dir> --fix-film`: every job played with a moving hand, a picture each tenth of a second (film_<job>.jpg, left to right and down), and the
## widest gap ever drawn between your hand and what it holds.
func _fix_film() -> void:
	await get_tree().create_timer(3.0).timeout
	var car: VehicleBody3D = get_tree().get_first_node_in_group("player_car")
	var pl: Node3D = get_tree().get_first_node_in_group("player")
	var fix: CarFix = car.trip.fix
	pl.global_position = car.to_global(Vector3(0, 0.1, -3.1))
	pl.look_at(Vector3(car.global_position.x, pl.global_position.y, car.global_position.z))
	car.trip.start_stall()
	car.parts.set_hood(true, true)
	fix.todo = ["lead", "clamp", "ice", "start"]
	if "--last" in OS.get_cmdline_user_args():   # only the revs and the hood
		fix.todo = ["start"]
	fix.tight = 0.0
	fix.left = 5
	for i in 5:
		fix._n["Ice%d" % i].visible = true
	fix._n.LeadOn.visible = false
	fix._n.LeadBoot.visible = true
	car.parts.toggle_hood()
	var shots := {}
	var gap := {}
	var t := 0.0
	var next := 0.0
	var was := ""
	var in_job := 0.0
	var tapped := 0.0
	while fix.on and t < 60.0:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		in_job = in_job + dt if fix.job == was else 0.0
		was = fix.job
		tapped += dt
		if in_job > 1.2 and fix._done < 0.0:
			match fix.job:
				"lead":
					fix.move(Vector2(-fix.aim.x, fix.aim.y).normalized() * 220.0 * dt)
				"clamp":
					fix.move(Vector2(-520.0 * dt if fmod(in_job, 1.4) < 0.8 else 700.0 * dt, 0))
				"ice":
					for i in 5:
						var q: Node3D = fix._n["Ice%d" % i]
						if q.visible:
							fix.aim = fix.aim.lerp(fix._flat(Vector3(q.position.x, -q.position.z, q.position.y) - CarFix.CARB), 1.0 - exp(-dt * 9.0))
							break
					if tapped > 0.7:
						tapped = 0.0
						fix.press()
				"start":
					if fix.since > 0.15 and fix.since < 0.4 and tapped > 0.6:
						tapped = 0.0
						fix.press()
		await RenderingServer.frame_post_draw
		if fix.job in ["clamp", "ice"] and fix._fist and fix._fist.visible and fix.view.seen > 0.9:
			var palm: Vector3 = fix._fist.get_global_transform_interpolated() * (fix._fist.get_meta("cup") as Vector3)
			var handle: Vector3 = fix._n.Wrench.get_global_transform_interpolated() * CarFix.GRIP
			gap[fix.job] = maxf(gap.get(fix.job, 0.0), palm.distance_to(handle))
		if t >= next:
			next = t + 0.1
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.resize(480, 270, Image.INTERPOLATE_LANCZOS)
			if not shots.has(fix.job):
				shots[fix.job] = []
			shots[fix.job].append(img)
	for j in shots:
		var l: Array = shots[j]
		for part in ceili(l.size() / 20.0):
			var some: Array = l.slice(part * 20, part * 20 + 20)
			var sheet := Image.create(480 * 4, 270 * ceili(some.size() / 4.0), false, Image.FORMAT_RGB8)
			for i in some.size():
				sheet.blit_rect(some[i], Rect2i(0, 0, 480, 270), Vector2i((i % 4) * 480, (i / 4) * 270))
			sheet.save_jpg(dir.path_join("film_%s_%d.jpg" % [j, part]), 0.9)
	print("FILM %.1f s, stalled %s, widest gap hand to tool (m) %s" % [t, car.trip.stalled, gap])
	get_tree().quit()


func _fix_shot(name: String, wait: float) -> void:
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(name + ".png"))
	img.convert(Image.FORMAT_RGBA8)
	img.resize(640, 360)
	_sheet.blit_rect(img, Rect2i(0, 0, 640, 360), Vector2i((_n % SHEET_COLS) * 640, (_n / SHEET_COLS) * 360))
	_n += 1


func _ready() -> void:
	if "--road" in OS.get_cmdline_user_args():
		_drive_shots()
		return
	if "--fix-film" in OS.get_cmdline_user_args():
		_fix_film()
		return
	if "--fix" in OS.get_cmdline_user_args():
		_fix_shots()
		return
	_sheet = Image.create(640 * SHEET_COLS, 360 * 6, false, Image.FORMAT_RGBA8)
	await get_tree().create_timer(3.0).timeout
	var car: VehicleBody3D = get_tree().get_first_node_in_group("player_car")
	var pl: Node3D = get_tree().get_first_node_in_group("player")
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	if "hands" in pl and pl.hands:
		pl.hands.set_shown(false)
	pl.process_mode = Node.PROCESS_MODE_DISABLED   # its camera would take the view back
	var cam := Camera3D.new()
	cam.fov = 50
	add_child(cam)
	await _shot(cam, car, Vector3(3.6, 1.5, -4.8), Vector3(0, 0.75, 0), "car_front34.png", 1.0)
	await _shot(cam, car, Vector3(6.4, 1.1, 0.2), Vector3(0, 0.8, 0.2), "car_side.png")
	await _shot(cam, car, Vector3(-3.6, 2.0, 4.8), Vector3(0, 0.8, 0), "car_rear34.png")
	await _shot(cam, car, Vector3(3.0, 5.2, 2.6), Vector3(0, 1.0, 0), "car_top.png")
	await _shot(cam, car, Vector3(-2.0, 0.55, -2.6), Vector3(-0.8, 0.45, -1.2), "car_wheel_front.png")
	await _shot(cam, car, Vector3(2.2, 0.55, 2.8), Vector3(0.8, 0.45, 1.7), "car_wheel_rear.png")
	await _shot(cam, car, Vector3(1.9, 2.5, 3.4), Vector3(0, 0.9, 1.5), "car_bed.png")
	await _shot(cam, car, Vector3(-2.0, 1.6, 0.0), Vector3(0, 1.2, 0.2), "car_interior.png")
	# PR 147: the engine under the open hood, snow on the glass mid-wipe, crates in the bed, the name on the plate
	var parts: CarParts = car.parts
	parts.set_hood(true, true)
	await _shot(cam, car, Vector3(0.75, 1.95, -2.35), Vector3(0, 0.92, -1.12), "car_engine.png", 1.0)
	await _shot(cam, car, Vector3(-1.1, 1.6, -1.6), Vector3(0, 0.9, -1.15), "car_engine_side.png")
	await _shot(cam, car, Vector3(0.42, 1.4, -1.6), Vector3(0.05, 0.94, -1.05), "car_engine_close.png")
	parts.set_hood(false, true)
	parts.dust(0.75)
	parts.sweep_to(0.55)
	set_process(false)
	parts.set_process(false)
	await _shot(cam, car, Vector3(0.7, 2.3, -3.4), Vector3(0, 1.4, -0.6), "car_wipers.png")
	await _shot(cam, car, Vector3(-0.6, 2.1, 3.0), Vector3(0, 1.4, 0.8), "car_rearglass.png")
	parts.set_process(true)
	set_process(true)
	GameState.g.carCargo = 2
	parts.place_crates()
	await _shot(cam, car, Vector3(1.8, 2.4, 3.6), Vector3(0, 0.9, 1.6), "car_crates.png")
	parts.name_car("Biscuit")
	await _shot(cam, car, Vector3(0.5, 0.8, 3.9), Vector3(0, 0.5, 2.5), "car_plate.png")
	await _shot(cam, car, Vector3(-0.4, 0.75, -3.4), Vector3(0, 0.5, -1.9), "car_plate_front.png")
	await _shot(cam, car, Vector3(-2.3, 1.6, -1.3), Vector3(-0.7, 1.4, 0.0), "car_door_shut.png")   # the door's window frame meets the A-pillar and the roof
	# getting out: the door swings open, the keeper steps out beside it
	pl.process_mode = Node.PROCESS_MODE_INHERIT
	car.interact(pl)
	while car._blend:
		await get_tree().process_frame
	car.get_out()
	pl.hands.set_shown(false)
	pl.process_mode = Node.PROCESS_MODE_DISABLED
	var door: Node3D = car.get_node("Model").find_child("DoorL")
	await get_tree().create_timer(0.3).timeout
	var tip := door.global_transform * Vector3(0, 0, 1.1)
	print("CAR exit: keeper %.2f m from the open door's edge, %.2f m from the car's centre" % [Vector2(pl.global_position.x - tip.x, pl.global_position.z - tip.z).length(), pl.global_position.distance_to(car.global_position)])
	await _shot(cam, car, Vector3(-3.4, 1.7, -2.8), Vector3(-0.8, 0.9, 0.2), "car_door.png", 0.05)
	await _shot(cam, car, Vector3(-2.3, 1.6, -1.3), Vector3(-0.7, 1.25, -0.1), "car_door_frame.png", 0.02)   # its frame swings with it
	_hour(22.5)
	pl.process_mode = Node.PROCESS_MODE_INHERIT
	car.interact(pl)   # lights on
	pl.process_mode = Node.PROCESS_MODE_DISABLED
	await _shot(cam, car, Vector3(3.8, 1.4, -6.5), Vector3(0, 0.7, -1.0), "car_night.png", 1.5)
	await _shot(cam, car, Vector3(-2.6, 1.5, 6.2), Vector3(0, 0.8, 1.2), "car_night_rear.png", 0.3)
	_sheet.save_png(dir.path_join("car_sheet.png"))
	get_tree().quit()
