extends Node3D
## Only the sky, without the game: `godot --path godot --audio-driver Dummy res://tools/sky_lab.tscn -- --sky-lab <existing dir>`.
## One picture (`sky_lab.png`): a row for each hour, looking west, north, east and up; the last row is a storm at noon.

const HOURS := [12.0, 15.0, 17.2, 18.0, 18.7, 23.0, 29.3, 12.0]
const SIZE := Vector2i(640, 360)


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = Environment.new()
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	add_child(sun)
	var sky := NightSky.new()
	add_child(sky)
	var cam := Camera3D.new()
	cam.fov = 60.0
	cam.position = Vector3(300, 2, 0)   # out on the road
	add_child(cam)
	cam.make_current()
	get_window().size = SIZE
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var sheet := Image.create(SIZE.x * 4, SIZE.y * HOURS.size(), false, Image.FORMAT_RGB8)
	for r in HOURS.size():
		NightClock.hold = HOURS[r]
		NightSky.cloud_hold = 0.8 if r == HOURS.size() - 1 else 0.0
		var c := 0
		for v in [Vector2(14, 90), Vector2(14, 0), Vector2(14, -90), Vector2(50, 40)]:
			cam.rotation_degrees = Vector3(v.x, v.y, 0)
			for f in 12:
				await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.resize(SIZE.x, SIZE.y)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, SIZE), Vector2i(c * SIZE.x, r * SIZE.y))
			c += 1
		print("sky lab %.1f h: gpu %.2f ms" % [HOURS[r], RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())])
	sheet.save_png(args[args.find("--sky-lab") + 1].path_join("sky_lab.png"))
	NightClock.hold = -1.0
	NightSky.cloud_hold = -1.0
	get_tree().quit()
