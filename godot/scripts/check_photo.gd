extends Node
## `--check`: photo mode. It stops the game, hides the HUD, flies but not through a wall or past its leash, shows the keeper,
## hands the lens to Film, takes a picture into the album (file, small copy and `g.photos`), and puts everything back. The
## notebook's Album shows it and takes it out on the second click. Called by main.gd; run() returns "" or why it failed.


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	process_mode = Node.PROCESS_MODE_ALWAYS   # photo mode pauses the tree
	var keep_g: Dictionary = GameState.g
	GameState.g = GameState.fresh_game()
	GameState.g.night = 5
	GameState.ui_open = false
	var pm := get_tree().get_first_node_in_group("photo_mode") as PhotoMode
	var why := "no photo mode beside the HUD" if pm == null else await _run(pm, player, inn)
	if pm:
		pm.close()
	for f in DirAccess.get_files_at(PhotoMode.folder) if PhotoMode.folder.contains("check") else PackedStringArray():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PhotoMode.folder.path_join(f)))
	GameState.g = keep_g
	GameState.ui_open = false
	queue_free()
	return why


func _run(pm: PhotoMode, player: Node3D, _inn: Node3D) -> String:
	if not PhotoMode.folder.contains("check"):
		return "a check writes its photos into the real folder"
	var was := get_viewport().get_camera_3d()
	var hud := get_tree().get_first_node_in_group("hud") as CanvasLayer
	var key := InputEventKey.new()
	key.physical_keycode = KEY_P
	key.pressed = true
	pm._unhandled_input(key)
	if not pm.on or not get_tree().paused or hud.visible or get_viewport().get_camera_3d() != pm.cam:
		return "P did not open photo mode (on %s, paused %s, HUD %s)" % [pm.on, get_tree().paused, hud.visible]
	var home := pm.cam.global_position
	for i in 400:   # straight up: a ceiling or the leash stops it
		pm.fly(Vector3.UP * 0.1)
	if pm.cam.global_position.distance_to(home) > PhotoMode.LEASH + 0.01 or pm.cam.global_position.y <= home.y:
		return "the camera flew %.1f m" % pm.cam.global_position.distance_to(home)
	pm.cam.global_position = home
	# a wall in front of it stops it
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = Vector3(4, 4, 0.2)
	wall.add_child(cs)
	get_tree().current_scene.add_child(wall)
	wall.global_position = Vector3(0, 60, 0)
	pm._home = Vector3(0, 60, 2)
	pm.cam.global_position = Vector3(0, 60, 2)
	await get_tree().process_frame
	for i in 60:
		pm.fly(Vector3(0, 0, -0.1))
	var z := pm.cam.global_position.z
	wall.queue_free()
	pm._home = home
	pm.cam.global_position = home
	if z < 0.1:
		return "the camera flew through a wall (z %.2f)" % z
	for r in PhotoMode.ROWS.size():   # every setting changes and stays in range
		pm.row = r
		for i in 80:
			pm.change(1)
		pm.change(-1)
	if int(Film.photo.look) != pm.filter or pm.filter >= PhotoMode.FILTERS.size() or pm.pose >= PhotoMode.POSES.size():
		return "the filter is %d, the lens has %s" % [pm.filter, Film.photo]
	if pm.fov < 15.0 or pm.blur != 9 or pm.light != 5 or Film.photo.is_empty():
		return "settings ran off (fov %.0f, blur %d, light %d)" % [pm.fov, pm.blur, pm.light]
	if not player.seated and not pm.keeper:
		pm.row = PhotoMode.ROWS.find("Keeper")
		pm.change(1)
	if pm.can_show_keeper() and not (player.body.visible and player.body._whole.visible and not player.body._legs.visible):
		return "the keeper does not show in the picture"
	if pm.can_show_keeper():   # each pose is its own, and Stand is as before
		var g: Guest = player.body.person
		var seen := []
		for i in PhotoMode.POSES.size():
			pm.pose = i
			pm._show_keeper()
			var now := [g.arms[0].transform, g.arms[1].transform]
			if now in seen:
				return "the pose %s is not a pose" % PhotoMode.POSES[i]
			seen.append(now)
		pm.pose = 0
		pm._show_keeper()
		if not g.arms[1].transform.is_equal_approx(seen[0][1]):
			return "the keeper's arm stays up after a pose"
	for i in PhotoMode.FRAMES.size():   # drawn below, in a real frame each
		pm.frame = i
		pm.logo = true
		pm._apply()
		await get_tree().process_frame
	pm.shape = PhotoMode.SHAPES.size() - 1
	if not is_equal_approx(pm.crop().size.x, pm.crop().size.y):
		return "the square is %s" % pm.crop().size
	var img := Image.create(1200, 800, false, Image.FORMAT_RGB8)
	var a := PhotoMode.save(img)
	var b := PhotoMode.save(img)   # in the same second
	if a == "" or a == b or PhotoMode.small(a) == null or PhotoMode.small(a).get_width() != PhotoMode.SMALL:
		return "two pictures saved as '%s' and '%s'" % [a, b]
	GameState.g.photos = [pm._entry(a), pm._entry(b)]
	GameState.save_game()
	GameState.load_game()
	if GameState.g.photos.size() != 2 or int(GameState.g.photos[0].night) != 5 or String(GameState.g.photos[0].place) == "":
		return "the album came back from the save as %s" % [GameState.g.photos]
	pm.close()
	if get_tree().paused or not hud.visible or GameState.ui_open or not Film.photo.is_empty() or get_viewport().get_camera_3d() != was or player.body.qa_whole:
		return "photo mode did not put everything back"
	var pages := NbContent.album_pages()
	if pages.size() != 2:
		return "two photos make %d album pages" % pages.size()
	var nb := Notebook.new()
	nb.drop_photo(a)
	var first: int = GameState.g.photos.size()
	nb.drop_photo(a)
	nb.free()
	if first != 2 or GameState.g.photos.size() != 1 or not FileAccess.file_exists("%s/%s.png" % [PhotoMode.folder, a]):
		return "taking a photo out: %d after one click, %d after two" % [first, GameState.g.photos.size()]
	return ""
