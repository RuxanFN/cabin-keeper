extends Node
## Dev helper: `godot --path godot -- --inn --arrival --mute --opening-shots <dir>` saves a picture of the opening (arrival.gd) every EVERY s as cut_<s>.png,
## then two of the keeper on the platform (play_0, play_1), and quits. `ARRIVAL_FROM=58` starts that far in; `ARRIVAL_EVERY=1` sets the gap; `ARRIVAL_CLOSE=1`
## adds two views of the keeper from close by at each, for clipping: side_<s> and top_<s>.

var dir := ""


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var a: Arrival = get_parent().get_node("Arrival")
	while a.t < 0.0:
		await get_tree().process_frame
	var from := OS.get_environment("ARRIVAL_FROM")
	if from != "":
		if float(from) >= Arrival.RIDE:   # past the tunnel: in at the station
			a.t = Arrival.RIDE
			await get_tree().process_frame
		a.t = maxf(a.t, float(from))
	var every := float(OS.get_environment("ARRIVAL_EVERY")) if OS.get_environment("ARRIVAL_EVERY") != "" else 2.5
	var at := OS.get_environment("ARRIVAL_AT")   # `ARRIVAL_AT=5,15,38`: only those moments of the ride, one after another
	if at != "":
		a.set_process(false)
		var vp := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(vp, true)
		for s in at.split(","):
			a.t = float(s)
			for f in 45:   # the bounce light and the haze settle
				a.t = float(s)
				a._process(0.0)
				await get_tree().process_frame
			var gpu := []
			for f in 20:
				await get_tree().process_frame
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
			gpu.sort()
			print("QA ride %s s: gpu %.1f ms, camera %s, fov %.1f" % [s, gpu[10], a.world.road.global_transform.affine_inverse() * a.cam.global_transform, a.cam.fov])
			await _save("cut_%04.1f" % a.t)
		if OS.get_environment("ARRIVAL_FARM") != "":
			await _farm(a)
		get_tree().quit()
		return
	var next := a.t
	while not a.done:
		if a.t >= next:
			next += every
			await _save("cut_%04.1f" % a.t)
			if OS.get_environment("ARRIVAL_CLOSE") != "" and a.body.is_visible_in_tree():
				a.set_process(false)
				var keep := [a.cam.global_transform, a.cam.fov]
				var b := a.body.global_transform
				for v in [["side", Vector3(-1.5, 1.5, -0.5) if not a._up else Vector3(0.6, 1.5, -2.2)], ["top", Vector3(0.02, 2.05, -0.75) if not a._up else Vector3(1.6, 1.9, 1.0)]]:
					a.cam.look_at_from_position(b * v[1], b * Vector3(0, 0.75, -0.1))
					a.cam.fov = 60.0
					await _save("%s_%04.1f" % [v[0], a.t])
				a.cam.global_transform = keep[0]
				a.cam.fov = keep[1]
				a.set_process(true)
		await get_tree().process_frame
	await get_tree().create_timer(1.5).timeout
	await _save("play_0")
	a.player.rotation.y += PI * 0.75
	await get_tree().create_timer(0.7).timeout
	await _save("play_1")
	print("arrival: song %.1f s long, over at %.1f s, player at %s, town_at %s, station %s" % [Sfx._music.stream.get_length(), a.ends(), a.player.global_position, a.world.road.town_at, a._station.origin])
	get_tree().quit()


func _save(n: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(n + ".png"))


## `ARRIVAL_FARM=1` after ARRIVAL_AT: the brook and the carrot farm under the bridge from close by, by day and after dark (in the farm's space, +Z its front).
func _farm(a: Arrival) -> void:
	var at: Transform3D = a.world.road.global_transform * a._farm
	a._woods.visible = true
	a.cam.fov = 60.0
	var road: Transform3D = a.world.road.global_transform
	for v in [["join", Vector3(249, 28, 285), Vector3(237, 18.7, 296)], ["bend", Vector3(268, 27, 270), Vector3(285, 19, 288)], ["under", Vector3(303, 23, 284), Vector3(324, 25, 281)],
			["up", Vector3(346, 34, 285), Vector3(375, 25, 266)], ["over", Vector3(300, 60, 240), Vector3(290, 19, 290)], ["spring", Vector3(452, 41, 280), Vector3(474, 33, 297)]]:
		a.cam.look_at_from_position(road * v[1], road * v[2])
		for f in 40:
			await get_tree().process_frame
		await _save("brook_%s" % v[0])
	for hour in [-1.0, 21.0]:
		if hour > 0.0:
			NightClock.hold = hour
		for v in [["front", Vector3(3, 7, 24), Vector3(0, 0.5, 3)], ["side", Vector3(-15, 4, 9), Vector3(0, 0.8, 4)], ["field", Vector3(6.5, 2.2, 10.5), Vector3(1.5, 0.7, 4)],
				["door", Vector3(-4.6, 1.8, 7.5), Vector3(-1.0, 1.2, 0)], ["back", Vector3(9, 5, -11), Vector3(0, 1, 2)], ["top", Vector3(-4, 60, 45), Vector3(-10, 0, 10)]]:
			if hour > 0.0 and v[0] not in ["front", "side"]:
				continue
			a.cam.look_at_from_position(at * v[1], at * v[2])
			for f in 40:
				await get_tree().process_frame
			await _save("%s_%s" % ["night" if hour > 0.0 else "farm", v[0]])
