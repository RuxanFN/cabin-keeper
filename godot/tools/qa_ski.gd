extends Node
## `godot_console --path godot -- --inn --qa-town <dir> --qa-ski`: the old ski hill (scripts/ski_hill.gd) from close by: the motor with parts missing,
## the fallen chair, the trail map, the first start frame by frame, a ride up seen from the seat, a chair passing a tower, and what the hill
## costs a frame, as ski_<view>.png. `QA_SKI_HOUR=21` for another hour, `QA_SKI_EVENT=fog` for other weather, `QA_TOWN_ONLY=ride` for some.

var dir := ""
var hill: SkiHill
var cam: Camera3D


func run(w: World, the_cam: Camera3D) -> void:
	cam = the_cam
	hill = w.road.ski
	var hour := OS.get_environment("QA_SKI_HOUR")
	NightClock.hold = float(hour) if hour != "" else 14.0
	GameState.n.event = OS.get_environment("QA_SKI_EVENT")
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	player.global_position = hill.lift.line.foot + Vector3(6, 0.3, -6)
	if _on("close"):
		GameState.g.erase("ski")
		hill.reset()
		var m: Vector3 = hill.fits.gear.global_position + Vector3.UP * 0.6
		var side: Basis = hill.lift.line.frame
		await _shot("motor0", m + side * Vector3(1.9, 1.0, 1.9), m)
		for p in ["belt", "gear"]:
			SkiHill.give(p)
		hill.fit()
		await _shot("motor2", m + side * Vector3(1.9, 1.0, 1.9), m)
		await _shot("motor2_back", m + side * Vector3(-1.9, 1.0, 1.6), m)
		await _shot("lever", hill.lever.global_position + side * Vector3(-1.4, 0.9, 1.0), hill.lever.global_position)
		var c: Vector3 = hill.lift.chairs[0].node.global_transform * Vector3(0, -1.5, 0)
		await _shot("fallen", c + Vector3(2.6, 0.9, 2.6), c)
		await _shot("fallen_far", c + side * Vector3(0, 1.4, 5.5), c)
		var map: Vector3 = hill._rings.belt.global_position
		await _shot("map", Vector3.UP * 0.3 + map + hill._rings.belt.global_basis.z.normalized() * 1.5, map)
	if _on("start"):
		GameState.g.erase("ski")
		for p in SkiHill.PARTS:
			SkiHill.give(p)
		hill.reset()
		hill.fit()
		hill.hang(true)
		hill.pull()
		var f := hill.lift.line.foot
		_look(f + hill.lift.line.frame * Vector3(9, 2.0, 5), f + hill.lift.line.frame * Vector3(1, 4, -18))
		for i in 6:
			await get_tree().create_timer(1.6).timeout
			_save("start%d" % i)
	SkiHill.book().merge({"fitted": SkiHill.PARTS.duplicate(), "chair": true, "runs": true}, true)
	hill.reset()
	hill._fresh = true
	if _on("tower"):
		_skip(6.0)
		var t := hill.lift.line.towers()[1]
		_look(t.origin + t.basis * Vector3(6.5, 5.2, 1.0), t.origin + t.basis * Vector3(1.6, 5.0, 0))
		await get_tree().create_timer(1.0).timeout
		for i in 6:
			await get_tree().create_timer(0.45).timeout
			_save("tower%d" % i)
	if _on("ride"):
		_skip(6.0)
		hill.lift.board(player, false)
		while not hill.lift.riding():
			_skip(0.1)
		player.cam.current = true
		for at in [[2.5, 0.0, "off"], [14.0, 0.0, "up"], [2.0, PI, "back"], [2.0, -0.9, "side"], [0.5, -0.5, "lap"], [20.0, 0.0, "high"], [0.5, PI, "high_back"], [15.0, 0.0, "nearly"]]:
			_skip(at[0])
			if not hill.lift.riding():
				break
			var was := player.rotation.y
			player.rotation.y += at[1]
			player.cam.rotation.x = -1.05 if at[2] == "lap" else -0.06
			for i in 20:
				await get_tree().process_frame
			while player.blending():
				await get_tree().process_frame
			_save("ride_" + at[2])
			player.rotation.y -= at[1]
		while hill.lift.riding():
			_skip(0.1)
		for i in 60:
			await get_tree().process_frame
		_save("ride_landed")
		cam.current = true
	if _on("cost"):
		await _cost(w)


func _on(part: String) -> bool:
	var only := OS.get_environment("QA_TOWN_ONLY")
	return only == "" or part in only.split(",")


## `s` seconds of the lift at once.
func _skip(s: float) -> void:
	for i in roundi(s * 60.0):
		hill._physics_process(1.0 / 60.0)
		hill.lift._physics_process(1.0 / 60.0)


func _look(eye: Vector3, at: Vector3) -> void:
	cam.look_at_from_position(eye, at, Vector3.UP)
	cam.reset_physics_interpolation()


func _shot(key: String, eye: Vector3, at: Vector3) -> void:
	_look(eye, at)
	for i in 25:
		await get_tree().process_frame
	_save(key)


func _save(key: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/ski_%s.png" % [dir, key])
	print("QA SKI saved ", key)


## Mean frame ms with the hill and without it, in turn, from the lot and from the seat's height halfway up.
func _cost(_w: World) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var L := hill.lift.line
	var mid := L.at(L.top_s() / 2.0).origin
	for v in [["lot", L.foot + Vector3(24, 1.7, -30), L.foot + Vector3(0, 3, 0)], ["halfway", mid + Vector3.DOWN * 1.4, L.top], ["halfway_back", mid + Vector3.DOWN * 1.4, L.foot]]:
		_look(v[1], v[2])
		var best := {true: INF, false: INF}   # the fastest lap: another program on the PC only ever slows one
		for lap in 10:
			for on: bool in [true, false]:
				hill.visible = on
				hill.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
				for i in 12:
					await get_tree().process_frame
				var t0 := Time.get_ticks_usec()
				for i in 40:
					await get_tree().process_frame
				best[on] = minf(best[on], (Time.get_ticks_usec() - t0) / 40000.0)
		print("PERF ski %s: %.2f ms with the hill, %.2f without" % [v[0], best[true], best[false]])
		var c0 := Time.get_ticks_usec()
		for i in 100:
			hill._physics_process(0.0)
			hill.lift._physics_process(0.0)
		print("PERF ski %s: its tick %.2f ms, %d draw calls" % [v[0], (Time.get_ticks_usec() - c0) / 100000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	hill.visible = true
	hill.process_mode = Node.PROCESS_MODE_INHERIT
	if OS.get_environment("QA_SKI_BISECT") == "":
		return
	var groups := {"fences": hill._fences, "lift": [hill.lift], "lamps": hill.find_children("*", "Light3D", true, false),
		"pines": hill.get_children().filter(func(n): return n is MultiMeshInstance3D and n not in hill._fences),
		"models": hill.get_children().filter(func(n): return n is MeshInstance3D)}
	for v in [["lot", L.foot + Vector3(24, 1.7, -30), L.foot + Vector3(0, 3, 0)], ["halfway_back", mid + Vector3.DOWN * 1.4, L.foot]]:
		_look(v[1], v[2])
		for g in groups:
			var was: Array = groups[g].map(func(n): return n.visible)
			var best := {true: INF, false: INF}
			for lap in 10:
				for on: bool in [true, false]:
					for i in groups[g].size():
						groups[g][i].visible = on and was[i]
					for i in 12:
						await get_tree().process_frame
					var t0 := Time.get_ticks_usec()
					for i in 40:
						await get_tree().process_frame
					best[on] = minf(best[on], (Time.get_ticks_usec() - t0) / 40000.0)
			for i in groups[g].size():
				groups[g][i].visible = was[i]
			print("PERF ski %s: %s (%d) cost %.2f ms" % [v[0], g, groups[g].size(), best[true] - best[false]])
