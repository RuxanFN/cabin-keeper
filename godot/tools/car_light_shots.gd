extends Node
## Dev helper: `godot --path godot -- --inn --car-light-shots <existing dir>` photographs the keeper's car (car_shine.gd: its reflections
## and the shade under it) at noon, in the late sun, at dusk and at night, clear and in fog. Writes a picture each and
## car_light.png (a row per hour), then quits. `--event fog` for the fog.
## `-- --road --check --hitch-log --hour 16 --car-light-shots <dir>` (QA_HITCH_SECS=40 stops it): on the move, the car the frame before the
## probe draws again and a moment after (car_drive.png, a row each time), to see that nothing jumps.

const HOURS := [13.0, 16.2, 18.2, 23.0]
const VIEWS := [
	[Vector3(3.4, 1.6, -4.4), Vector3(0, 0.7, -0.2)],
	[Vector3(5.6, 1.6, 0.6), Vector3(0, 0.75, 0.2)],
	[Vector3(-3.2, 1.7, 4.6), Vector3(0, 0.7, 0.4)],
	[Vector3(1.5, 1.5, -2.7), Vector3(0.1, 0.85, -1.3)],
]

var dir := ""
var _h := 13.0


func _process(_dt: float) -> void:
	if "--road" in OS.get_cmdline_user_args():
		return
	NightClock.hold = _h
	GameState.n["day"] = minf(_h, 20.0)
	var args := OS.get_cmdline_user_args()
	GameState.n["event"] = args[args.find("--event") + 1] if "--event" in args else ""


func _drive() -> void:
	var car: VehicleBody3D = get_tree().get_first_node_in_group("player_car")
	while car.forward_speed() < 12.0:
		await get_tree().process_frame
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false):
		l.visible = false
	var probe: CarShine = car.find_children("*", "ReflectionProbe", true, false)[0]
	var cam := Camera3D.new()
	cam.fov = 50
	add_child(cam)
	cam.make_current()
	var sheet := Image.create(1280, 1080, false, Image.FORMAT_RGBA8)
	for r in 3:
		var pics: Array[Image] = []
		probe._wait = 100.0
		for c in 2:
			for i in 10:
				await get_tree().process_frame
				var xf := car.get_global_transform_interpolated()
				cam.look_at_from_position(xf * VIEWS[r][0], xf * VIEWS[r][1])
			await RenderingServer.frame_post_draw
			pics.append(get_viewport().get_texture().get_image())
			probe._wait = 0.0
		for c in 2:
			pics[c].convert(Image.FORMAT_RGBA8)
			pics[c].resize(640, 360)
			sheet.blit_rect(pics[c], Rect2i(0, 0, 640, 360), Vector2i(c * 640, r * 360))
	sheet.save_png(dir.path_join("car_drive.png"))
	print("saved car_drive.png")
	get_tree().call_group("chase_cam", "make_current")


func _ready() -> void:
	if "--road" in OS.get_cmdline_user_args():
		_drive()
		return
	await get_tree().create_timer(3.0).timeout
	var car: Node3D = get_tree().get_first_node_in_group("player_car")
	var pl: Node3D = get_tree().get_first_node_in_group("player")
	if "hands" in pl and pl.hands:
		pl.hands.set_shown(false)
	pl.process_mode = Node.PROCESS_MODE_DISABLED   # its camera would take the view back
	var cam := Camera3D.new()
	cam.fov = 50
	add_child(cam)
	cam.make_current()
	if OS.has_environment("CAR_BALL"):   # a mirror ball on the hood: just what the cars are given to mirror
		var ball := MeshInstance3D.new()
		ball.mesh = SphereMesh.new()
		ball.layers = CarShine.LAYER
		var m := StandardMaterial3D.new()
		m.metallic = 1.0
		m.roughness = 0.02
		ball.material_override = m
		add_child(ball)
		ball.global_position = car.to_global(Vector3(0.2, 1.6, -1.4))
	var sheet := Image.create(640 * VIEWS.size(), 360 * HOURS.size(), false, Image.FORMAT_RGBA8)
	for r in HOURS.size():
		if OS.has_environment("CAR_HOUR") and float(OS.get_environment("CAR_HOUR")) != HOURS[r]:   # one hour only
			continue
		_h = HOURS[r]
		for c in VIEWS.size():
			cam.look_at_from_position(car.to_global(VIEWS[c][0]), car.to_global(VIEWS[c][1]))
			for l in get_tree().root.find_children("*", "CanvasLayer", true, false):
				l.visible = false
			while not get_tree().root.find_child("Vista", true, false) and Time.get_ticks_msec() < 60000:   # the mountains stream in
				await get_tree().process_frame
			await get_tree().create_timer(1.6 if c == 0 else 0.35).timeout
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_png(dir.path_join("h%02d_%d.png" % [int(_h), c]))
			img.convert(Image.FORMAT_RGBA8)
			img.resize(640, 360)
			sheet.blit_rect(img, Rect2i(0, 0, 640, 360), Vector2i(c * 640, r * 360))
	sheet.save_png(dir.path_join("car_light.png"))
	print("saved car_light.png")
	get_tree().quit()
