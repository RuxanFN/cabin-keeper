extends Node
## Dev helper: `godot --path godot -- --inn --arrival --mute --taxi-shots <dir>` skips the opening and saves pictures of what comes after it: the map stand, the
## map as it opens, the taxi waiting, its driver, the seat, the ride (from the seat and from outside, every STEP of the way), the lay-by and it leaving. Then quits. `TAXI_EVENT=fog` for a foggy night.

const STEP := 0.07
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
	await get_tree().create_timer(0.45).timeout
	await _from("b6_door", n.global_transform, Vector3(3.2, 1.7, 3.4), Vector3(0.4, 0.8, 0.8))
	await get_tree().create_timer(0.8).timeout
	await _save("c0_in")
	await get_tree().create_timer(1.2).timeout
	x.manual = true
	await _seat_views("c", x, p)
	var next := 0.02
	var k := 0
	var lit := -9.0
	while x.state != "drop":
		x.step(1.0 / 60.0)
		var st: Dictionary = x.car.lay.stops[x.car.stop] if x.car.stop < x.car.lay.stops.size() else {"s": INF, "light": -1}
		while st.light >= 0 and st.s - x.car.s < 20.0 and st.s - x.car.s > 12.0 and TrafficSignal.phase(st.light, Time.get_ticks_msec() / 1000.0) != "Red":   # film it at red
			await get_tree().process_frame
		if x.car.v < 0.05 and x.car.why == "" and absf(x.car.s - lit) > 3.0 and x.car.s > 20.0:   # stood at a light or a sign: what you see of it from the seat
			lit = x.car.s
			await get_tree().create_timer(0.5).timeout
			p.rotation.y = x.car.node.global_rotation.y
			p.cam.rotation.x = -0.04
			await _save("s%03d_stopped" % int(lit))
			print("TAXI stopped %.1f m along, next stop %s, gap %.1f, may %.1f m/s" % [lit, x.car.lay.stops[x.car.stop], x.car.gap, x.car.lay.v[int(lit / x.step_m)]])
		if x.car.v < 0.05:   # the lights keep real time
			await get_tree().physics_frame
		elif x.car.wait > 0.0:   # for somebody in its way, who has to have the time to go
			await get_tree().physics_frame
		if x.car.s / float(x.ways.taxi.stops[-1].s) >= next:
			next += STEP
			k += 1
			await get_tree().create_timer(0.5).timeout
			await _save("d%02d_seat" % k)
			await _from("d%02d_out" % k, n.global_transform, Vector3(3.2, 2.6, 6.5), Vector3(0, 0.8, -2.0))
	await get_tree().create_timer(0.5).timeout
	await _save("e0_there")
	await _from("e1_slot", n.global_transform, Vector3(5.0, 5.0, 6.0), Vector3(0, 0.5, 0))
	x.manual = false
	await get_tree().create_timer(4.0).timeout
	await _save("e2_out")
	for i in 4:
		await get_tree().create_timer(2.0).timeout
		await _from("e%d_leaves" % (3 + i), Transform3D(Basis(), Vector3(Driveway.cx(38.0), n.global_position.y, 42.0)), Vector3(-7.0, 6.0, -6.0), Vector3(2.0, 0, 5.0))
	get_tree().quit()


func _seat_views(tag: String, x: Taxi, p: Node3D) -> void:
	for v in [["1_left", 1.1, -0.1], ["2_right", -1.2, -0.1], ["3_down", 0.0, -0.95], ["4_back", 2.5, -0.1]]:
		p.rotation.y += v[1]
		p.cam.rotation.x = v[2]
		await get_tree().create_timer(0.4).timeout
		await _save(tag + v[0])
		p.rotation.y -= v[1]
	p.cam.rotation.x = -0.04
	await _from(tag + "5_through", x.car.node.global_transform, Vector3(0.9, 1.5, -3.2), Vector3(0.1, 1.0, 0.2))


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
