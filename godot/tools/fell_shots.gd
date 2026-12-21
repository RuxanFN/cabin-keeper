extends Node
## Dev helper: `godot --path godot -- --inn --fell-shots <dir>` fells a yard pine from the keeper's own eyes: the swing, the cut
## after each blow, the fall, the stump, the pine lying and cut up. Then quits. mountain_inn.gd adds it. `--pine <i>` picks one,
## `--no-snap` measures the frame times instead.

var dir := ""
var f: Felling
var player: Node3D


var _quiet := "--no-snap" in OS.get_cmdline_user_args()   ## no pictures: only the frame times, which saving them spoils
var _frames: Array[float] = []


var _steps: Array = []    ## the fall as it is drawn: [s, rad it turned since the last frame]
var _was := 0.0


## How evenly the falling pine moves on screen: its drawn speed frame by frame against the speed it should have.
func _watch(dt: float) -> void:
	if f == null:
		return
	for T in f._trees:
		if T.get("state") == "falling":
			var drawn: Transform3D = T.top.get_global_transform_interpolated()
			var ang := drawn.basis.y.normalized().angle_to(Vector3.UP)
			if _was > 0.0:
				_steps.append([dt, ang - _was, T.vel, T.ang - ang])
			_was = ang


func _evenness() -> void:
	var off := 0.0
	var stuck := 0
	var late := 0.0
	for q in _steps:
		off += absf(q[1] / maxf(q[0], 0.0001) - q[2]) / maxf(q[2], 0.1)
		stuck += 1 if q[1] < 0.0001 else 0
		late = maxf(late, q[3])
	if not _steps.is_empty():
		print("FELL drawn fall: %d frames, %d of them did not move, speed off by %.0f%% on average, up to %.3f rad late" % [_steps.size(), stuck, 100.0 * off / _steps.size(), late])


func _process(dt: float) -> void:
	_watch(dt)
	_frames.append(dt * 1000.0)
	if _quiet and dt > 0.05:
		print("FELL slow %.0f ms at %.2f s, swing %s" % [dt * 1000.0, Time.get_ticks_msec() / 1000.0, f._swing.get("t", "none") if f else "-"])


func _said(what: String) -> void:
	_frames.sort()
	if _quiet and _frames.size() > 20:
		print("FELL %s: median %.1f ms, slowest %.1f, %.1f, %.1f of %d frames" % [what, _frames[_frames.size() / 2], _frames[-1], _frames[-2], _frames[-3], _frames.size()])
	_frames.clear()


func _snap(name: String) -> void:
	if _quiet:
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))


func _stand(at: Vector3, look: Vector3) -> void:
	player.global_position = Vector3(at.x, player.global_position.y, at.z)
	var eye: Vector3 = player.cam.global_position
	player.rotation.y = atan2(-(look.x - at.x), -(look.z - at.z))
	player.cam.rotation = Vector3(atan2(look.y - eye.y, Vector2(look.x - at.x, look.z - at.z).length()), 0, 0)


## A second eye `off` m from `at`, to see the wood close up (0: back in the head).
var _cam := Camera3D.new()
func _lean(at: Vector3, off: float) -> void:
	if off > 0.0:
		var from: Vector3 = player.cam.global_position
		_cam.look_at_from_position(at + (from - at).normalized() * off + Vector3(0, 0.08, 0), at)
		_cam.fov = 50.0
		_cam.near = 0.02
		_cam.make_current()
	else:
		player.cam.make_current()


## `--film` (with Godot's own `--fixed-fps 60` before the `--`): every frame of a blow at the pine (s_*), then of the two blows that
## cut it up on the ground (l_*), at the game's own speed.
func _film(i: int, T: Dictionary) -> void:
	f.wind_up(i, false)
	for k in 70:
		if k == int(Felling.PEAK.x * 60.0) + 6:
			f.let_go()
		await get_tree().process_frame
		await _snap("s_%03d" % k)
	while T.state == "up":
		f.hit_tree(i, f._aim(i), true)
		await get_tree().process_frame
	await get_tree().create_timer(6.0).timeout
	var at: Vector3 = T.at + T.dir * 1.9
	_stand(f.to_global(at + T.dir.cross(Vector3.UP) * 1.35), f.to_global(at + Vector3(0, 0.35, 0)))
	await get_tree().create_timer(0.6).timeout
	for k in 150:
		if k in [8, 78]:
			f.wind_up(i, false)
		await get_tree().process_frame
		await _snap("l_%03d" % k)
	get_tree().quit()


## `--swing-only`: one draw and blow frame by frame (at set times, not the clock's), then the stump. About 20 s.
func _swing_only(i: int, T: Dictionary, out: Vector3, cut: Vector3) -> void:
	Engine.time_scale = 0.01   # a frame moves nothing on its own: each picture is at its own time
	f.wind_up(i, false)
	for k in 22:   # 30 pictures a second
		f._wind.t = k / 30.0
		await get_tree().process_frame
		await _snap("w_%03d" % k)
	f.let_go()
	for k in 28:
		if f._swing.is_empty():
			break
		f._swing.t = k / 30.0
		await get_tree().process_frame
		await _snap("x_%03d" % k)
	f._swing = {"t": 0.0, "i": f._swing.get("i", 0), "hit": true, "over": true, "aim": [], "peak": false, "from": f._pose("rest"), "up": 0.26}   # the blow for a pine on the ground, for its arms only
	for k in 28:
		if f._swing.is_empty():
			break
		f._swing.t = k / 30.0
		await get_tree().process_frame
		await _snap("y_%03d" % k)
	Engine.time_scale = 1.0
	while f.busy():
		await get_tree().process_frame
	while T.state == "up":
		f.hit_tree(i, f._aim(i), true)
		await get_tree().process_frame
	await get_tree().create_timer(5.0).timeout
	_stand(f.to_global(T.at + out * 1.7), f.to_global(T.at + Vector3(0, 0.5, 0)))
	GameState.n["handsFree"] = true
	await get_tree().create_timer(0.8).timeout
	await _snap("stump")
	get_tree().quit()


func _ready() -> void:
	var inn: Node3D = get_parent().get_node("Inn")
	var args := OS.get_cmdline_user_args()
	var i := int(args[args.find("--pine") + 1]) if "--pine" in args else 5
	f = inn.get_node("Chopping").felling
	player = get_parent().get_node("Player")
	GameState.g["hasAxe"] = true
	GameState.n["sel"] = "axe"
	GameState.n["handsFree"] = false
	NightClock.hold = float(args[args.find("--hour") + 1]) if "--hour" in args else 12.0
	GameState.g["tutDone"] = true
	get_parent().add_child.call_deferred(_cam)
	await get_tree().create_timer(3.0).timeout
	GameState.n["wood"] = 0
	GameState.n["log"] = false
	GameState.n["sel"] = "axe"
	GameState.n["handsFree"] = false
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):   # the scene and the hands alone
		if c.layer >= 0:
			c.visible = false
	var T: Dictionary = f._trees[i]
	var out: Vector3 = (Vector3(0.5, 0, 7.8) - T.at).normalized()   # from the middle of the yard
	var stand := f.to_global(T.at + out * 1.55)
	var cut := f.to_global(T.at + Vector3(0, 0.78, 0))
	_stand(f.to_global(T.at + out * 4.5), f.to_global(T.at + Vector3(0, 1.8, 0)))
	await get_tree().create_timer(0.6).timeout
	await _snap("0_stand")
	_stand(stand, cut)
	await get_tree().create_timer(0.5).timeout
	_said("standing")
	if _quiet:
		await get_tree().create_timer(8.0).timeout
		_said("8 s of nothing")
	var hp := Felling.tree_hp()
	var us := Time.get_ticks_usec()
	TrunkCut.bole_arrays(T.grid, [[0.0, 0.75, 0.2]])
	var us2 := Time.get_ticks_usec()
	TrunkCut.split_arrays(T.grid, [[0.0, 0.75, 0.2]], 0.75)
	print("FELL cut %.1f ms, split %.1f ms" % [(us2 - us) / 1000.0, (Time.get_ticks_usec() - us2) / 1000.0])
	await _snap("0_mark")
	if "--film" in args:
		await _film(i, T)
		return
	if "--swing-only" in args:
		await _swing_only(i, T, out, cut)
		return
	hp = ceili(hp / 2.0)   # every blow let go at its peak
	for b in hp:
		f.wind_up(i, false)
		while f._wind.get("t", 9.0) < Felling.PEAK.x + 0.05:
			await get_tree().process_frame
		if b < 2:
			f._wind.t = Felling.PEAK.x + 0.12
			await get_tree().process_frame
			await _snap("%d_peak" % (b + 1))
			f._wind.t = Felling.PEAK.x + 0.15
		f.let_go()
		var t0 := Time.get_ticks_msec()
		if b in [0, hp - 1]:
			for ms in [60, 105, 150, 250, 400]:
				while Time.get_ticks_msec() - t0 < ms:
					await get_tree().process_frame
				await _snap("%d_swing_%03d" % [b + 1, ms])
		while f.busy():
			await get_tree().process_frame
		if b < hp - 1:
			await get_tree().create_timer(0.7).timeout
			await _snap("%d_cut" % (b + 1))
			_lean(cut, 0.75)
			await _snap("%d_close" % (b + 1))
			_lean(cut, 0.0)
	_said("the blows")
	_stand(stand + f.global_basis * out * 1.2, f.to_global(T.at + T.dir * 1.5 + Vector3(0, 1.0, 0)))
	_frames.clear()
	var t1 := Time.get_ticks_msec()
	for ms in [300, 900, 1300, 1700, 2000, 2400, 3200]:
		while Time.get_ticks_msec() - t1 < ms:
			await get_tree().process_frame
		await _snap("fall_%04d" % ms)
	_said("the fall")
	_evenness()
	print("FELL fell toward %s, fall time %.2f s" % [T.dir, Felling.fall_time()])
	_stand(f.to_global(T.at + out * 1.3), f.to_global(T.at + Vector3(0, 0.6, 0)))
	await get_tree().create_timer(0.8).timeout
	await _snap("stump")
	_lean(f.to_global(T.at + Vector3(0, T.cut_y * T.s, 0)), 0.55)
	await _snap("stump_close")
	_lean(Vector3.ZERO, 0.0)
	var side: Vector3 = T.dir.cross(Vector3.UP)
	_stand(f.to_global(T.at + T.dir * 2.0 + side * 3.2), f.to_global(T.at + T.dir * 1.6 + Vector3(0, 0.4, 0)))
	await get_tree().create_timer(0.5).timeout
	await _snap("lie")
	f.cut_up(i)
	await get_tree().create_timer(0.15).timeout
	await _snap("cut_a")
	await get_tree().create_timer(0.5).timeout
	await _snap("cut_a2")
	await get_tree().create_timer(5.0).timeout
	await _snap("cut_b")
	f.cut_up(i)
	for kind in Felling.FINDS:
		f._shake_loose(i, kind)
		await get_tree().create_timer(1.2).timeout
		_lean(f._finds.back().global_position, 0.7)
		await _snap("find_" + kind)
		_lean(Vector3.ZERO, 0.0)
	await _snap("cut_c")
	get_tree().quit()
