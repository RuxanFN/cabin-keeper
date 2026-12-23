extends Node
## Dev helper: `godot --path godot -- --inn --sled-shots <dir> [--event fog] [--ride] [--idle] [--best] [--text 2]`: the sled run from the gate, the lane, the woods and the top,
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
	var L := run.length()
	await _from("b_gate", Vector3(2.2, 1.7, 12.6), run.at(L - 22.0))
	await _from("c_lane", Vector3(3.0, 1.7, 26.0), run.at(L - 24.0))
	await _from("d_finish", run.at(L - 2.0) + Vector3.UP * 1.7, run.at(L - 28.0) + Vector3.UP * 1.5)
	await _from("e_mid", run.at(L * 0.52, 6.0) + Vector3.UP * 1.6, run.at(L * 0.30) + Vector3.UP * 0.5)
	await _from("f_hill", run.at(30.0, 15.0) - Vector3.UP * 2.0, run.at(4.0) + Vector3.UP * 0.5)
	await _from("g_sled", run.at(7.0, 1.6) + Vector3.UP * 0.9, run.at(4.0) + Vector3.UP * 0.3, 45.0)
	await _from("h_above", run.at(L * 0.5) + Vector3(18, 46, 26), run.at(L * 0.5), 60.0)
	cam.current = false
	p.cam.make_current()
	hud.show()
	await _ride(run, p)


func _ride(run: SledRun, p: Node3D) -> void:
	var L := run.length()
	if "--best" in OS.get_cmdline_user_args():
		GameState.g["sledBest"] = 13.1
		GameState.g["sledSplits"] = [4.6, 7.0, 9.5]
	run.sit(p)
	await get_tree().create_timer(1.2).timeout
	await _snap("r0_sat")
	var next := 8.0
	var k := 1
	var top_v := 0.0
	var fly := 0.0
	while not (run.done and run.v < 0.01):
		run.auto = run.steer() if not "--idle" in OS.get_cmdline_user_args() else 0.0
		await get_tree().physics_frame
		top_v = maxf(top_v, run.v)
		fly = maxf(fly, run.air)
		if run.rung.size() == 5 and not has_meta("b"):
			set_meta("b", true)
			await _snap("bell")
		if run.s > next:
			await _snap("r%d" % k)
			k += 1
			next += 11.0
	await get_tree().create_timer(1.8).timeout
	await _snap("s_end")
	print("SCRIPT ride %.2f s, %d hops, %.1f m/s at most, %.2f s longest hop, %d bells, rested at %.1f of %.1f" % [run.time, run.hops, top_v, fly, run.rung.size(), run.s, L])
	get_tree().quit(0)
