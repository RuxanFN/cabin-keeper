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
	if _on("slope") or _on("ski") or _on("film"):
		await _slope(player)
	if _on("cost"):
		await _cost(w)


## The ski run: `slope` from outside, `ski` from the keeper's eyes on the way down.
func _slope(player: CharacterBody3D) -> void:
	var run := hill.run
	var up := Vector3.UP
	var on := func(l: float, off := 0.0) -> Vector3:
		var p := SkiRun.along(l, off)
		return Vector3(p.x, run.top(p), p.y)
	SkiHill.book()["won"] = ["poster", "skis"] if OS.get_environment("QA_SKI_OWN") != "" else []
	run.reset()
	if OS.get_environment("QA_SKI_KEEPER") != "":   # f or m
		GameState.g.keeper = OS.get_environment("QA_SKI_KEEPER")
		get_tree().call_group("keeper_wear", "redress")
	if _on("slope"):
		await _shot("slope_gate", on.call(-7.5, -1.5) + up * 1.8, on.call(6.0) + up * 0.6)
		await _shot("slope_rack", run._rack[0].global_position + (on.call(0.0) - run._rack[0].global_position) * 0.75 + up * 0.8, run._rack[0].global_position + up * 0.2)
		await _shot("slope_gate1", on.call(9.0, 2.0) + up * 1.7, on.call(17.0, -1.6) + up * 0.9)
		await _shot("slope_jump", on.call(43.0, 3.0) + up * 1.9, on.call(50.0) + up * 0.4)
		await _shot("slope_jump_side", on.call(50.5, 5.0) + up * 1.0, on.call(50.0) + up * 0.3)
		await _shot("slope_finish", on.call(140.0, 1.0) + up * 1.9, on.call(159.0) + up * 1.6)
		await _shot("slope_arch", on.call(150.0) + up * 1.7, on.call(158.5) + up * 2.6)
		await _shot("slope_banks", on.call(168.0) + up * 2.2, on.call(150.0) + up * 0.8)
		await _shot("slope_all", hill.lift.line.foot + hill.lift.line.frame * Vector3(-26, 14, 12), on.call(80.0))
	if _on("poster"):   # won: over the hearth side of the inn's back wall
		get_tree().call_group("ski_poster", "show")
		var inn := get_tree().root.find_child("Inn", true, false) as Node3D
		player.global_position = inn.to_global(Vector3(0.6, 0.3, 0.2))
		await _shot("poster_room", inn.to_global(Vector3(0.4, 1.65, 0.8)), inn.to_global(Vector3(2.6, 1.3, -2.9)))
		await _shot("poster", inn.to_global(Vector3(2.0, 1.6, -1.6)), inn.to_global(Vector3(2.27, 1.62, -2.95)))
		await _shot("poster_side", inn.to_global(Vector3(1.6, 1.65, -2.35)), inn.to_global(Vector3(2.27, 1.62, -2.95)))
	if _on("film"):
		await _film(player, run)
	if not _on("ski"):
		return
	if OS.get_environment("QA_SKI_OWN") != "":   # and the hat
		GameState.g.wear = {"hat": "ski"}
		get_tree().call_group("keeper_wear", "redress")
	player.global_position = hill.gate.origin + up
	run.set_physics_process(false)
	player.cam.current = true   # before the skis go on: the first pose asks whose eyes are open
	run.begin(player)
	var t := 0.0
	for stop in [[0.0, "gate"], [2.0, "off"], [14.0, "first"], [35.0, "turn"], [47.0, "jump_in"], [51.6, "air"], [54.0, "down"], [85.0, "mid"], [120.0, "low"], [150.0, "end"]]:
		while run.s < stop[0] and not run.done:
			run.auto = run.steer()
			run.tuck = stop[1] == "low"
			run._physics_process(1.0 / 60.0)
		await _seen(player, "run_" + stop[1])
		if stop[1] in ["gate", "mid"]:
			var tilt: float = player.cam.rotation.x
			player.cam.rotation.x = -1.0
			run._pose(1.0)
			await _seen(player, "run_%s_feet" % stop[1])
			player.cam.rotation.x = tilt
			run._pose(1.0)
		if stop[1] in ["turn", "air", "mid", "low"]:   # the same from outside
			var a := run.at
			cam.current = true
			var f := Vector3(-sin(run.skis), 0, -cos(run.skis))
			await _shot("run_%s_side" % stop[1], a + f * 1.2 + f.cross(up) * 2.6 + up * 1.2, a + up * 0.9)
			await _shot("run_%s_front" % stop[1], a + f * 3.4 + up * 1.4, a + up * 0.9)
			player.cam.current = true
	while t < 6.0:
		t += 1.0 / 60.0
		run.auto = run.steer()
		run._physics_process(1.0 / 60.0)
	run.auto = INF
	await get_tree().create_timer(2.0).timeout
	await _seen(player, "run_card")
	run.get_off()
	run.set_physics_process(true)
	await get_tree().create_timer(1.0).timeout
	await _seen(player, "run_after")
	cam.current = true


## Each move in small steps, from the side, from ahead and through your own eyes; then your own arms from every way you can look.
func _film(player: CharacterBody3D, run: SkiRun) -> void:
	player.global_position = hill.gate.origin + Vector3.UP
	run.set_physics_process(false)
	run.begin(player)
	while player.blending():
		await get_tree().process_frame
	var go := func(turn: float, low: bool, brake := false) -> void:
		run.auto = turn
		run.tuck = low
		if brake:
			run.auto = INF
			Input.action_press("back")
		run._physics_process(1.0 / 60.0)
		Input.action_release("back")
	var n := 0
	for part in [["push", 2.0, 0.0, 8, 6], ["turn", 33.0, 1.0, 8, 6], ["jump", 47.0, INF, 12, 6], ["tuck", 66.0, INF, 8, 6], ["brake", 100.0, 0.0, 10, 8]]:
		if n > 0:
			while run.s < part[1]:
				go.call(run.steer(), false)
		for k in part[3] if OS.get_environment("QA_SKI_PART") in ["", part[0]] else 0:
			for q in part[4]:
				var turn: float = run.steer() if part[2] == INF else part[2] * (1.0 if k < 4 else -1.0)
				if part[0] == "push":   # auto pushes off by itself below 1 m/s
					turn = 0.0
				go.call(turn, part[0] == "tuck" and k < 6, part[0] == "brake")
			var a := run.at
			var f := Vector3(-sin(run.skis), 0, -cos(run.skis))
			cam.current = true
			cam.fov = 45.0
			for eye in [["side", a + f * 0.9 + f.cross(Vector3.UP) * 3.0 + Vector3.UP * 1.0], ["front", a + f * 3.4 + Vector3.UP * 1.2]]:
				run._pose(0.0001)
				_look(eye[1], a + Vector3.UP * 0.75)
				await _quick("film_%s_%s_%02d" % [part[0], eye[0], k])
			player.cam.current = true
			run._pose(0.0001)
			await _quick("film_%s_eyes_%02d" % [part[0], k])
			if [part[0], k] in [["push", 0], ["push", 3], ["turn", 3], ["jump", 6], ["tuck", 4], ["brake", 4]]:
				var yaw := player.rotation.y
				var pitch: float = player.cam.rotation.x
				for look in [[0, -1.3], [0, -0.8], [0.8, -1.0], [-0.8, -1.0], [1.6, -1.0], [-1.6, -1.0], [3.1, -1.1], [1.2, -0.3], [-1.2, -0.3]]:
					player.rotation.y = yaw + look[0]
					player.cam.rotation.x = look[1]
					run._pose(0.0001)
					await _quick("arms_%s%d_%s_%s" % [part[0], k, look[0], look[1]])
				player.rotation.y = yaw
				player.cam.rotation.x = pitch
		n += 1
	cam.fov = 70.0
	run.auto = INF
	run.tuck = false
	run.get_off()


func _quick(key: String) -> void:
	for i in 3:
		await get_tree().process_frame
	_save(key)


## What the keeper sees, once the flight on to the skis is over.
func _seen(player: CharacterBody3D, key: String) -> void:
	for i in 14:
		await get_tree().process_frame
	while player.blending():
		await get_tree().process_frame
	var layer: Node = hill.run._hud
	while layer and not layer is CanvasLayer:
		layer = layer.get_parent()
	if layer:   # qa_town.gd hides them all
		layer.visible = true
		await get_tree().process_frame
		await get_tree().process_frame
	_save(key)
	if layer:
		layer.visible = false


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
