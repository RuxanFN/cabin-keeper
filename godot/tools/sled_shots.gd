extends Node
## Dev helper: `godot --path godot -- --inn --sled-shots <dir> [--event fog] [--ride] [--idle] [--best] [--text 2]`: the sled run from the main road, the High Pass pull-out, the woods and the top,
## then a ride with a little steering, seen from the sled.

var dir := ""
var cam: Camera3D


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	get_tree().create_timer(6.0).timeout.connect(_go)


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])


func _from(name: String, at: Vector3, look: Vector3, fov := 62.0) -> void:
	cam.fov = fov
	cam.global_position = at
	cam.look_at(look)
	await get_tree().create_timer(0.6).timeout
	await _snap(name)


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	if "--event" in args:
		GameState.n["event"] = args[args.find("--event") + 1]
	GameState.g["tutDone"] = true
	var run: SledRun = get_tree().get_first_node_in_group("sled_run")
	var p: Node3D = get_tree().get_first_node_in_group("player")
	p.hands.set_shown(false)
	if "--text" in args:
		GameState.settings["text"] = int(args[args.find("--text") + 1])
		PixelUi.refresh()
	if "--ride" in args:   # only the ride
		cam = Camera3D.new()
		add_child(cam)
		await _ride(run, p)
		return
	p.global_position = run.to_global(run.at(SledRun.LEAD - 1.5, 1.0) + Vector3.UP * 0.2)
	p.rotation.y = run.yaw(SledRun.LEAD)
	await get_tree().create_timer(1.0).timeout
	var hud := get_tree().get_first_node_in_group("hud") as CanvasLayer
	await _snap("a_top_eye")
	hud.hide()
	cam = Camera3D.new()
	add_child(cam)
	cam.make_current()
	while SnowTrails.inst and not (SnowTrails.inst.gathered() and SnowTrails.inst._jobs.is_empty() and SnowTrails.inst._task == -1):   # half a snow map shows gaps where the run meets the hillside
		await get_tree().process_frame
	var L := run.length()
	await _from("b_road", Vector3(-11.0, 9.9, 316.0), run.at(L - 17.0) + Vector3.UP * 1.5)
	await _from("b_sign", Vector3(-6.5, 9.8, 324.5), Vector3(-12.0, 9.5, 328.5), 55.0)
	await _from("c_pullout", Vector3(-62.0, 19.5, 374.0), run.at(74.0))
	await _from("c_hill", Vector3(-68.0, 19.5, 384.0), run.at(30.0))
	await _from("d_finish", run.at(L - 2.0) + Vector3.UP * 1.7, run.at(L - 28.0) + Vector3.UP * 1.5)
	await _from("e_hut", run.at(12.5, -1.0) + Vector3.UP * 1.6, run.at(3.0) + Vector3.UP * 1.7)
	await _from("f_inside", run.at(4.5, 0.4) + Vector3.UP * 1.7, run.at(-1.5) + Vector3.UP * 1.4)
	await _from("f_map", run.at(0.6, 0.3) + Vector3.UP * 1.65, run.at(-1.8) + Vector3.UP * 1.6, 50.0)
	await _from("g_sled", run.at(7.0, 1.6) + Vector3.UP * 0.9, run.at(4.0) + Vector3.UP * 0.3, 45.0)
	await _from("i_bear", run.at(34.6, -1.6) + Vector3.UP * 1.5, run.at(37.0, -5.2) + Vector3.UP * 1.2)
	await _from("j_bridge", run.at(47.0, 1.0) + Vector3.UP * 1.7, run.at(59.0) + Vector3.UP * 1.9)
	await _from("k_folk", run.at(77.0, -1.0) + Vector3.UP * 1.6, run.at(79.0, 5.0) + Vector3.UP * 1.0)
	await _from("l_ice", run.at(98.5, 0.5) + Vector3.UP * 1.6, run.at(107.0) + Vector3.UP * 1.8)
	await _from("m_log", run.at(127.0, 1.0) + Vector3.UP * 1.7, run.at(135.0) + Vector3.UP * 1.9)
	await _from("n_door", run.at(133.2, 8.0) + Vector3.UP * 1.2, run.at(135.3, 4.2) + Vector3.UP * 0.4)
	await _from("o_stall", run.at(152.6, -2.6) + Vector3.UP * 1.6, run.at(153.8, -6.4) + Vector3.UP * 1.1)
	await _from("p_camp", run.at(152.5, 5.0) + Vector3.UP * 1.7, run.at(156.5, 8.2) + Vector3.UP * 0.5)
	await _from("h_above", run.at(L * 0.55) + Vector3(34, 40, 34), run.at(L * 0.5), 60.0)
	cam.current = false
	p.cam.make_current()
	hud.show()
	await _ride(run, p)


func _ride(run: SledRun, p: Node3D) -> void:
	var L := run.length()
	if "--best" in OS.get_cmdline_user_args():
		GameState.g["sledBest"] = 15.1
		GameState.g["sledSplits"] = [4.6, 8.0, 11.5]
	var night := OS.get_cmdline_user_args()
	if "--event" in night:   # after the night has set up its own
		GameState.n["event"] = night[night.find("--event") + 1]
	run.sit(p)
	await get_tree().create_timer(1.2).timeout
	await _snap("r0_sat")
	var next := 8.0
	var k := 1
	var top_v := 0.0
	var fly := 0.0
	var gpu := []
	var view := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	while not (run.done and run.v < 0.01):
		run.auto = run.steer() if not "--idle" in OS.get_cmdline_user_args() else 0.0
		await get_tree().physics_frame
		top_v = maxf(top_v, run.v)
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
		fly = maxf(fly, run.air)
		if run.rung.size() == 5 and not has_meta("b"):
			set_meta("b", true)
			await _snap("bell")
		if run.done and not has_meta("p"):   # the paper off the arch
			set_meta("p", true)
			await get_tree().create_timer(1.1).timeout
			await _snap("paper")
		if run.s > next:
			await _snap("r%d" % k)
			k += 1
			next += 11.0
	await get_tree().create_timer(1.8).timeout
	await _snap("s_end")
	gpu.sort()
	print("SCRIPT gpu %.1f ms as a rule, %.1f at the worst" % [gpu[gpu.size() / 2], gpu[int(gpu.size() * 0.99)]])
	print("SCRIPT ride %.2f s, %d hops, %.1f m/s at most, %.2f s longest hop, %d bells, rested at %.1f of %.1f" % [run.time, run.hops, top_v, fly, run.rung.size(), run.s, L])
	get_tree().quit(0)
