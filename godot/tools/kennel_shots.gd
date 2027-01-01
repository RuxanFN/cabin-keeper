extends Node
## Dev helper: `-- --inn --kennel-shots <dir> [--hour 15] [--only yard|ride]`: the husky kennel, its dogs, the far cabins and the run from the runners.

var dir := ""
var cam: Camera3D


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	_go()


func _snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, n])


func _from(n: String, at: Vector3, look: Vector3, fov := 60.0) -> void:
	cam.fov = fov
	cam.look_at_from_position(at, look)
	cam.make_current()
	for i in 20:
		await get_tree().process_frame
	await _snap(n)


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	if "--event" in args:
		GameState.n["event"] = args[args.find("--event") + 1]
	GameState.g["tutDone"] = true
	var ken := get_parent() as Kennel
	var p: Node3D = null
	while p == null:
		await get_tree().create_timer(0.5).timeout
		p = get_tree().get_first_node_in_group("player")
	await get_tree().create_timer(4.0).timeout
	cam = Camera3D.new()
	cam.far = 2000.0
	add_child(cam)
	Kennel.book().parcels = 9
	p.global_position = ken.on(Vector2(183, 431), 0.2)
	await get_tree().create_timer(3.0).timeout
	var h := ken.on(Kennel.HOUSE)
	if "visit" in args:
		var d := get_tree().get_first_node_in_group("husky_visit") as HuskyVisit
		GameState.g["husky"]["bond"] = 20
		p.global_position = d.global_transform * Vector3(0.6, 0.1, 0.0)
		await get_tree().create_timer(1.0).timeout
		d.come()
		for s: Vector3 in [Vector3(-1.0, 1.3, -1.6), Vector3(0.9, 0.9, 0.9)]:
			await _from("v%d" % int(s.x > 0), d.dog.global_position + s, d.dog.global_position + Vector3.UP * 0.25, 65)
		get_tree().quit()
		return
	if "ride" not in args:
		await _from("a_yard", ken.on(Vector2(178, 437.5), 2.4), h + Vector3(2, 1.0, 2), 65)
		await _from("b_from_road", ken.on(Vector2(152, 430), 1.7), h + Vector3(0, 1.0, 3), 60)
		await _from("c_deck", h + Vector3(-1.2, 1.9, 6.0), h + Vector3(-1.3, 1.1, 1.4), 55)
		await _from("d_rack", ken.on(Kennel.RACK, 1.6) + Vector3(0.6, 0, 3.0), ken.on(Kennel.RACK, 1.0), 60)
		await _from("e_board", ken.on(Kennel.BOARD, 1.6) + Vector3(-1.3, 0, 2.4), ken.on(Kennel.BOARD, 1.4), 60)
		for i in 4:
			var d := ken.dogs[i]
			ken.minds[i].do = ["sit", "lie", "stand", "sleep"][i]
			ken.minds[i].t = 99.0
			d.position = d.position
			await get_tree().create_timer(0.8).timeout
			await _from("f_dog%d" % i, d.global_transform * Vector3(1.0, 0.9, 1.3), d.global_position + Vector3.UP * 0.4, 50)
		await _from("g_bridge", ken.on(Vector2(262, 432), 3.0), ken.on(Vector2(271, 416), 0.5), 65)
		await _from("g_bridge_deck", ken.on(Vector2(258, 422.5), 1.8), ken.on(Vector2(280, 411.5), 0.3), 65)
		for k in 3:
			var c := SledTrails.home(k)
			var t := SledTrails.stop(k)
			await _from("h_home%d" % k, ken.on(SledTrails.at(k, t - 13.0, -signf(SledTrails.HOME_OFF[k]) * 1.5), 2.6), ken.on(c, 1.8).lerp(ken.boxes[k].global_position, 0.4), 65)
			await _from("i_box%d" % k, ken.on(SledTrails.at(k, t - 1.4), 1.6), ken.boxes[k].global_position + Vector3.UP * 0.6, 60)
		ken.dogs[0].position = ken.on(Vector2(183.2, 428.6))
	if "yard" in args:
		get_tree().quit()
		return
	for k in ([2] if "one" in args else [0, 1, 2]):
		p.global_position = ken.on(Vector2(187.5, 427.0), 0.2)
		ken.take(k)
		for i in 60:
			await get_tree().create_timer(0.2).timeout
			if ken.hitched():
				break
		if k == 0 or "one" in args:
			await _from("j_hitched", ken.sled.global_transform * Vector3(3.4, 1.7, -0.5), ken.sled.global_transform * Vector3(0, 0.5, -2.2), 65)
			await _from("j_sled", ken.sled.global_transform * Vector3(-1.6, 1.5, 2.2), ken.sled.global_transform * Vector3(0, 0.5, 0), 60)
		p.cam.make_current()
		ken.sled.sit(p)
		ken.sled.auto = Vector2(0, -1)
		Engine.time_scale = 2.0
		var n := 0
		var paid := false
		while ken.sled.riding and n < 60:
			await get_tree().create_timer(2.5 if n else 1.2).timeout
			if not ken.sled.riding:
				break
			n += 1
			if n % 3 == 1 or n < 3:
				await _snap("r%d_%02d" % [k, n])
			if k == 2 and n == 9 or k == 0 and n == 4:   # from beside
				await _from("r%d_side%d" % [k, n], ken.sled.global_transform * Vector3(4.5, 1.6, -6.0), ken.sled.global_transform * Vector3(0, 0.6, -1.5), 60)
				p.cam.make_current()
			if k == 0 and n == 5:
				p.cam.rotation.x = -1.0
				await get_tree().create_timer(0.3).timeout
				await _snap("r0_down")
				p.cam.rotation.x = -0.22
			if not paid and ken.sled._keys == "give":
				paid = true
				await _snap("s%d_box" % k)
				ken.sled.give()
				await get_tree().create_timer(0.8).timeout
				await _snap("s%d_in" % k)
				await get_tree().create_timer(1.6).timeout
				await _snap("s%d_paid" % k)
		Engine.time_scale = 1.0
		ken.sled.auto = Vector2.INF
		await get_tree().create_timer(1.5).timeout
	await _snap("t_back")
	get_tree().quit()
