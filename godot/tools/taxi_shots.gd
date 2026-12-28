extends Node
## Dev helper: `godot --path godot -- --inn --arrival --mute --taxi-shots <dir>` skips the opening and saves pictures of what comes after it: the map stand, the
## map as it opens, the taxi waiting, its driver, the look up to the sky, the taxi coming in at the inn, the lay-by and it leaving. Then quits. `TAXI_EVENT=fog` for a foggy night.

var dir := ""


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var a: Arrival = get_parent().get_node("Arrival")
	while a.t < 0.0:
		await get_tree().process_frame
	a.skip()
	if OS.get_environment("TAXI_EVENT") != "":
		GameState.n.event = OS.get_environment("TAXI_EVENT")
	await get_tree().create_timer(2.0).timeout
	await _save("a0_start")
	var x: Taxi = get_tree().get_first_node_in_group("taxi")
	var p := a.player
	var stand := (get_tree().get_first_node_in_group("station") as Node3D).get_node("MapStand") as Node3D
	await _from("a1_stand", stand.global_transform, Vector3(0.5, 1.5, 2.2), Vector3(0, 1.0, 0))
	await _from("a2_feet", stand.global_transform, Vector3(1.3, 0.6, 1.0), Vector3(0, 0.2, 0))
	p.global_position = stand.global_transform * Vector3(0.1, 0.1, 1.5)
	p.rotation.y = stand.global_rotation.y
	p.cam.rotation.x = -0.25
	await get_tree().create_timer(1.0).timeout
	await _save("a3_prompt")
	(stand.get_child(-1) as Usable).interact(p)
	await get_tree().create_timer(3.0).timeout
	await _save("a4_map")
	(get_parent().find_child("TouristMap", true, false) as TouristMap).close()
	await get_tree().create_timer(1.5).timeout
	var n: Node3D = x.car.node
	for v in [["b0_front", Vector3(3.0, 1.7, -4.2), Vector3(0, 0.7, 0)], ["b1_side", Vector3(5.5, 1.5, 0), Vector3(0, 0.8, 0)], ["b2_back", Vector3(-3.4, 1.9, 4.6), Vector3(0, 0.8, 0)],
			["b3_driver", Vector3(-1.5, 1.35, -1.1), Vector3(-0.33, 1.1, 0.3)], ["b4_top", Vector3(4.0, 11.0, 6.0), Vector3(0, 0, 0)]]:
		await _from(v[0], n.global_transform, v[1], v[2])
	p.global_position = n.global_transform * Vector3(2.4, 0.2, 1.1)
	p.look_at(Vector3(n.global_position.x, p.global_position.y, n.global_position.z))
	p.cam.rotation.x = -0.15
	await get_tree().create_timer(1.0).timeout
	await _save("b5_prompt")
	x.use.interact(p)
	for i in 24:   # the look up, the black, and in at the inn
		await get_tree().create_timer(0.4).timeout
		await _save("d%02d_%s" % [i, x.state])
	while x.state != "drop":
		await get_tree().process_frame
	await _save("e0_there")
	await _from("e1_slot", n.global_transform, Vector3(5.0, 5.0, 6.0), Vector3(0, 0.5, 0))
	await get_tree().create_timer(4.0).timeout
	await _save("e2_out")
	await get_tree().create_timer(5.0).timeout
	await _from("e3_waits", n.global_transform, Vector3(5.0, 3.0, 6.0), Vector3(0, 0.5, 0))
	p.global_position += Vector3(-9.0, 0.3, -14.0)
	for i in 5:
		await get_tree().create_timer(2.0).timeout
		await _from("e%d_leaves" % (4 + i), Transform3D(Basis(), Vector3(Driveway.cx(38.0), n.global_position.y, 42.0)), Vector3(-7.0, 6.0, -6.0), Vector3(2.0, 0, 5.0))
	get_tree().quit()


## A look from outside, then back into the keeper's eyes.
func _from(n: String, xf: Transform3D, eye: Vector3, at: Vector3) -> void:
	var was := get_viewport().get_camera_3d()
	var c := Camera3D.new()
	c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(c)
	c.fov = 50.0
	c.look_at_from_position(xf * eye, xf * at)
	c.make_current()
	await get_tree().create_timer(0.3).timeout
	await _save(n)
	was.make_current()
	c.queue_free()


func _save(n: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(n + ".png"))
