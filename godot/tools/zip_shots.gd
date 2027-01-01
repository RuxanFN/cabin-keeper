extends Node
## Dev helper: `-- --inn --zip-shots <dir> [--hour 15] [--only ride]`: the zipline's two ends, slack and mended, and the ride from the seat.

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
	var z: Zipline = null
	while z == null:
		await get_tree().create_timer(0.5).timeout
		z = get_tree().get_first_node_in_group("zipline")
	await get_tree().create_timer(4.0).timeout
	var p: Node3D = get_tree().get_first_node_in_group("player")
	cam = Camera3D.new()
	cam.far = 2000.0
	add_child(cam)
	var j := z.jetty.global_transform
	var l := z.land.global_transform
	if "--winch" in args:
		await _winch(z, p, l)
		get_tree().quit()
		return
	if "ride" not in args:
		GameState.g["zip"] = 0
		z.refresh()
		p.global_position = j * Vector3(0, 0.1, -0.6)
		await _from("a_jetty_loose", j * Vector3(0.1, 1.65, 1.5), j * Vector3(-0.3, 1.0, -1.0), 70)
		await _from("b_clamps", j * Vector3(-0.15, 1.5, 1.0), j * Vector3(-0.5, 1.1, 0), 55)
		await _from("b_crate", j * Vector3(0.25, 1.3, 1.4), j * Vector3(-0.35, 0.1, 0.55), 50)
		await _from("c_jetty_side", j * Vector3(-5.5, 2.4, 3.0), j * Vector3(0, 0.4, 0), 60)
		await _from("d_jetty_under", j * Vector3(4.5, -3.5, -4.0), j * Vector3(0, -0.3, 0), 60)
		p.global_position = l * Vector3(2.5, 0.2, 1.5)
		await _from("e_land_loose", l * Vector3(3.4, 1.7, 2.6), l * Vector3(0, 1.1, 0), 60)
		GameState.g["zip"] = 4
		z.refresh()
		await _from("f_land", l * Vector3(-3.6, 1.7, 3.2), l * Vector3(0, 1.3, 0), 60)
		await _from("g_land_gate", Vector3(3.0, 1.7, 9.5), l * Vector3(0, 1.4, 0), 60)
		await _from("h_winch", l * Vector3(1.9, 1.6, 0.7), l * Vector3(0.8, 1.0, 0), 50)
		await _winch(z, p, l)
		await _from("h_winch_up", l * Vector3(4.5, 2.2, 3.5), l * Vector3(0, 1.6, 3.0), 65)
		Input.action_release("interact")
		GameState.g["zip"] = 4
		z.refresh()
		await _from("i_yard", Vector3(10, 7, 27), l * Vector3(0, 1.0, 0), 60)
		p.global_position = j * Vector3(0, 0.1, 1.2)
		await _from("j_seat", j * Vector3(0.9, 1.7, 1.4), j * Vector3(0, 1.3, -0.8), 65)
		await _from("k_line", j * Vector3(0.1, 2.9, 0.6), j * Vector3(0, -2.0, -40), 65)
	GameState.g["zip"] = 4
	z.refresh()
	p.global_position = j * Vector3(0, 0.1, 0.3)
	p.cam.make_current()
	await get_tree().create_timer(0.3).timeout
	z.sit(p)
	z.auto = Vector2.ZERO
	var at := [1.0, 30.0, 90.0, 160.0, 220.0, 262.0, 310.0, 345.0, 360.0]
	for k in at.size():
		while z.s < at[k] and not z.arrived:
			await get_tree().process_frame
		if k == 3:
			p.cam.rotation.x = -0.7
		if k == 4:
			p.cam.rotation.x = -0.15
		await _snap("r%d_%03d" % [k, int(at[k])])
		if k == 2 or k == 7:   # and from beside it
			cam.look_at_from_position(z.trolley.global_transform * Vector3(-2.6, -0.9, -2.8), z.trolley.global_position + Vector3.DOWN * 1.1)
			cam.make_current()
			await get_tree().process_frame
			await _snap("o%d_outside" % k)
			p.cam.make_current()
	while not z.arrived:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	await _snap("s_arrived")
	cam.look_at_from_position(l * Vector3(-3.0, 1.7, 2.6), l * Vector3(0, 1.2, 0.5))
	cam.make_current()
	await get_tree().process_frame
	await _snap("t_arrived_outside")
	get_tree().quit()


func _winch(z: Zipline, p: Node3D, l: Transform3D) -> void:
	GameState.g["zip"] = 3
	z.refresh()
	p.global_position = l * Vector3(1.75, 0.1, 0.1)
	p.cam.make_current()
	await get_tree().create_timer(0.4).timeout
	var to: Vector3 = l * Vector3(1.0, 1.0, 0) - p.cam.global_position
	p.rotation.y = atan2(-to.x, -to.z)
	p.cam.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await get_tree().create_timer(0.3).timeout
	await _snap("h_winch_says")
	Input.action_press("interact")
	for k in 3:
		await get_tree().create_timer(1.3).timeout
		await _snap("h_winch_%d" % k)
