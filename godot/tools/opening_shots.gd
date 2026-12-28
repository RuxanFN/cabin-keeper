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
			print("QA ride %s s: gpu %.1f ms" % [s, gpu[10]])
			await _save("cut_%04.1f" % a.t)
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
