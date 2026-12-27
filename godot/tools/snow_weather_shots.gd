extends Node
## Dev helper: `godot --screen 1 --path godot --audio-driver Dummy -- --inn --snow-weather <dir>` saves the ground snow in every weather, settled,
## at noon and at 11 PM, from the same spots, and a blizzard's powder veils frame by frame, then quits.

const VIEWS := [["yard", Vector3(6.5, 1.6, -3.5), Vector3(1, 0, -11)], ["dune", Vector3(0, 1.7, 14), Vector3(-16, 0.3, 21)],
	["lane", Vector3(3, 1.7, 40), Vector3(5, 0.6, 75)]]
var dir := ""
var cam: Camera3D


func _shot(file: String) -> void:
	for f in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	img.save_png(dir.path_join(file + ".png"))


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await get_tree().create_timer(7.0).timeout
	var inn := get_parent().get_node("Inn") as Node3D
	var look := get_parent().get_children().filter(func(n): return n is SnowLook)[0] as SnowLook
	cam = Camera3D.new()
	cam.fov = 62
	get_tree().root.add_child(cam)
	cam.make_current()
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	for hour in [12.0, 23.0]:
		NightClock.hold = hour
		for ev: String in ["", "blizzard", "wind", "clear", "fog"]:
			GameState.n["event"] = ev
			await get_tree().create_timer(3.0 if ev == "fog" else 1.5).timeout   # the wind and the sky ease over
			look.settle()
			for v in VIEWS:
				cam.global_position = inn.to_global(v[1])
				cam.look_at(inn.to_global(v[2]))
				await _shot("%s_%02d_%s" % [v[0], int(hour), ev if ev else "snow"])
		GameState.n["event"] = "wind"
		await get_tree().create_timer(2.0).timeout
		look.settle()
		cam.global_position = inn.to_global(VIEWS[1][1])
		cam.look_at(inn.to_global(VIEWS[1][2]))
		for k in 4:
			await _shot("veil_%02d_%d" % [int(hour), k])
			await get_tree().create_timer(0.35).timeout
	NightClock.hold = -1.0
	get_tree().quit()
