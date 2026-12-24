extends Node
## Dev helper: `godot --path godot -- --inn --photo-shots <dir>` opens photo mode by the fire, in the yard and on foggy nights
## (`--event fog`), saves the screen with its panel, takes real pictures in every frame, then shows them in the Album.

var dir := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(dir)
	get_tree().create_timer(4.0).timeout.connect(_go)


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true).timeout


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	if "--event" in args:
		GameState.n["event"] = args[args.find("--event") + 1]
		await _wait(2.0)
	var pm := get_tree().get_first_node_in_group("photo_mode") as PhotoMode
	var pl := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var i := 0
	# [name, keeper at, keeper yaw, camera offset, look offset, frame, shape, focus, blur, light, fov]
	for s in [["inside", pl.global_position, pl.rotation.y, Vector3(1.5, 1.5, -1.7), Vector3(0, 1.1, 0), 1, 1, 2.0, 5, 0, 60.0],
			["yard", Vector3(-1.5, 0.3, 11.0), PI * 0.85, Vector3(-1.6, 1.3, 3.4), Vector3(0.6, 1.4, 0), 2, 0, 3.6, 4, 1, 60.0],
			["wide", Vector3(2.0, 0.3, 14.0), 0.0, Vector3(2.5, 2.4, 6.0), Vector3(0, 1.6, -4), 0, 0, 12.0, 0, 0, 68.0],
			["square", Vector3(-1.5, 0.3, 11.0), PI, Vector3(0.7, 1.5, 1.6), Vector3(0, 1.35, 0), 1, 2, 1.8, 8, 2, 45.0]]:
		pl.global_position = s[1]
		pl.rotation.y = s[2]
		pl.cam.rotation.x = 0.0
		await _wait(1.5)
		if not pm.open():
			push_error("photo mode did not open: %s" % pm.blocked())
			continue
		pm.cam.global_position = pl.global_position + s[3]
		pm.cam.look_at(pl.global_position + s[4])
		pm.frame = s[5]
		pm.shape = s[6]
		pm.focus = s[7]
		pm.blur = s[8]
		pm.light = s[9]
		pm.fov = s[10]
		pm.keeper = true
		pm.row = i
		pm._show_keeper()
		pm._apply()
		await _wait(0.6)
		await _snap("photo_ui_%s" % s[0])
		var f: String = await pm.take()
		DirAccess.copy_absolute(ProjectSettings.globalize_path("%s/%s.png" % [PhotoMode.folder, f]), "%s/photo_%s.png" % [dir, s[0]])
		pm.close()
		await _wait(0.4)
		await _snap("photo_after_%s" % s[0])
		i += 1
	var nb: Notebook = get_parent().get_node("Inn/Notebook")
	nb.open_book()
	await _wait(1.2)
	nb.go_tab(6)
	await _wait(1.6)
	await _snap("photo_album")
	get_tree().quit(0)
