extends Node
## Dev helper: `godot --path godot -- --inn --car-shots <existing dir>` saves close-ups of the keeper's car parked at the inn:
## a turnaround by day, the wheels in their arches, the bed, the interior through the glass, the driver's door open
## as the keeper gets out, and the headlights at night. Writes car_sheet.png (all at half size), then quits.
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
	var args := OS.get_cmdline_user_args()
	if "--event" in args:   # `--event fog`; every frame, the night sets up its own
		GameState.n["event"] = args[args.find("--event") + 1]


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


func _ready() -> void:
	if "--road" in OS.get_cmdline_user_args():
		_drive_shots()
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
	await get_tree().create_timer(1.5).timeout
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
