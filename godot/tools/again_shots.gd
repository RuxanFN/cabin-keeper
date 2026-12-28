extends Node
## Title, game, title, game in one run, as a player goes: the night sky must be there every time.
## `godot --path godot res://tools/again_shots.tscn -- <dir>` saves a picture of each and prints how bright its sky is.

var _dir := ""


func _ready() -> void:
	_dir = OS.get_cmdline_user_args()[0]
	process_mode = Node.PROCESS_MODE_ALWAYS
	if get_tree().current_scene == self:   # this one goes with its scene: a second one stays
		get_tree().root.add_child.call_deferred(get_script().new())
	else:
		_run()


func _run() -> void:
	for i in 2:
		get_tree().change_scene_to_file("res://scenes/title.tscn")
		await _secs(6.0)
		await _shot("title%d" % i)
		get_tree().current_scene._begin_new("mara")
		GameState.arriving = false   # not the ride in: the yard at once
		await _secs(3.0)
		while LoadingScreen.covering or LoadingScreen.active or not get_tree().current_scene.has_node("Player"):
			await _secs(0.5)
		await _secs(3.0)
		var inn: Node3D = get_tree().current_scene.get_node("Inn")
		var player: Node3D = get_tree().current_scene.get_node("Player")   # their own camera: whatever dims or cuts their view shows
		player.global_position = inn.to_global(Vector3(3, 0.4, 24))
		player.look_at(inn.to_global(Vector3(3, 0.4, 0)))
		player.cam.rotation = Vector3(0.12, 0, 0)
		for h in [20.0, 27.0, 36.0]:
			NightClock.hold = h
			await _secs(2.0)
			await _shot("game%d_%d" % [i, h])
		NightClock.hold = -1.0
	get_tree().quit()


func _secs(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.save_jpg(_dir.path_join(n + ".jpg"), 0.9)
	var top := im.get_region(Rect2i(im.get_width() / 4, 0, im.get_width() / 2, im.get_height() / 3))
	top.resize(1, 1, Image.INTERPOLATE_LANCZOS)
	print("AGAIN %s: sky %.4f" % [n, top.get_pixel(0, 0).get_luminance()])
