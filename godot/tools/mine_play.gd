extends Node
## Dev helper: Glimmer Hollow through the keeper's own eyes, with the frame rate at each stop. world.gd `_to_mine` adds it:
## `godot --path godot -- --road --mine --check --mine-play <existing dir> [--hour 13]`.

var dir := ""
var _p: CharacterBody3D
var _m: CrystalMine


func run(p: CharacterBody3D, m: CrystalMine) -> void:
	_p = p
	_m = m
	Engine.time_scale = 1.0
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	GameState.g["hasPick"] = false
	GameState.g["mineTold"] = true
	p.cam.make_current()
	var up := Vector3.UP
	for t in get_tree().get_nodes_in_group("tutorial"):
		t.skip_all()
	if "--hud" not in OS.get_cmdline_user_args():
		for l in get_tree().root.find_children("*", "CanvasLayer", true, false):
			l.visible = false
	if "--mine-bench" in OS.get_cmdline_user_args():
		await _bench_and_inn()
		return
	await _air("a1_all", Vector3(48, 34, 30), Vector3(-6, 0, 0))
	await _air("a2_west", Vector3(6, 16, -34), Vector3(-34, 0, 4))
	await _shot("y1_gate", Vector3(34, 0, 0), Vector3(-2, 5, 6))
	await _shot("y2_yard", Vector3(16, 0, -5), Vector3(-10, 2.5, 6))
	await _shot("y3_shop", Vector3(10, 0, -8.5), Vector3(10, 1.7, -16))
	var h: Transform3D = m.hatch
	await _shot("y4_trader", h.origin + h.basis.z.normalized() * 1.1 - up * h.origin.y, m.clerk.origin + up * 1.35)
	await _shot("y5_fire", Vector3(-2.2, 0, -3.2), Vector3(-6.5, 1.0, -6))
	await _shot("y6_rack", Vector3(-5.6, 0, 5.4), Vector3(-5.6, 0.8, 8.6))
	await _shot("y7_track", Vector3(20, 0, 3.5), Vector3(6, 0.8, 8))
	await _shot("y8_bench", Vector3(16.4, 0, -11.6), Vector3(17, 0.8, -14.6))
	await _shot("y9_cabins", Vector3(-9, 0, -9), Vector3(-18, 2.0, -20))
	await _shot("d1_prints", Vector3(-18, 0, 1.0), Vector3(-32, 1.6, 7))
	await _shot("d2_mouth", Vector3(-21.5, 0, 6.0), Vector3(-33, 1.0, 7))
	var bed: Vector3 = m.den.transform * (m.den.find_child("Bed_0", true, false) as Node3D).position
	await _shot("d3_yeti", Vector3(-29.6, bed.y, 7.0), bed + up * 0.4)
	await _shot("d4_yeti", bed + Vector3(1.6, -0.3, 2.0), bed + up * 0.4)
	m._rack()
	await _shot("p1_pick", Vector3(-2, 0, 9.5), Vector3(-2, 1.4, 14))
	_p.global_position = m.cage.global_position + up * 0.1
	await _shot("l1_cage", m.cage.position + up * 0.06, m.cage.position + Vector3(0, 1.4, -5))
	m.ride(p)
	for k in 6:
		await _wait(1.5)
		await _save("l2_ride%d" % k)
	await _wait(2.0)
	await _save("c0_out")
	var c: Transform3D = m.cave.transform
	var V := func(i: int) -> Transform3D: return c * (m.mining.veins[i].node as Node3D).transform
	var at := func(x: float, z: float) -> Vector3: return c * Vector3(x, 0, z)
	var gear: Transform3D = c * m.ski_gear.transform   # the ski lift's gear, frozen into the wall
	await _shot("k1_gear", Vector3(0, c.origin.y, 0) + (gear * Vector3(0.4, 0, 1.7)) * Vector3(1, 0, 1), gear.origin)
	await _shot("k2_gear", Vector3(0, c.origin.y, 0) + (gear * Vector3(1.5, 0, 4.5)) * Vector3(1, 0, 1), gear.origin)
	await _air("s1_shaft_up", m.cage.position + up * 3.5, m.cage.position + up * 20.0 + Vector3(0.3, 0, 0))
	await _air("s2_shaft_down", m.cage.position + up * 14.0, m.cage.position + Vector3(0.3, 0, 0))
	await _air("c5_high", c * Vector3(-4, 7, 0), c * Vector3(20, 0, 0))
	await _shot("c1_hall", at.call(-6, 1), at.call(20, -2) + up * 2.0)
	await _shot("c2_back", at.call(12, 0), at.call(-14, 2) + up * 2.5)
	await _shot("c3_side", at.call(2, -5), at.call(4, 12) + up * 1.5)
	for i in [0, 4, 8, 12]:
		var t: Transform3D = V.call(i)
		await _shot("v%d" % i, t * Vector3(0, 0.0, 1.7), t.origin + up * 0.3)
	var t0: Transform3D = V.call(1)
	_place(t0 * Vector3(0, 0, 1.6), t0 * (m.mining.veins[1].spot as Vector3))
	await _wait(0.6)
	m.mining.wind_up(1, false)
	await _wait(0.3)
	await _save("m1_wind")
	m.mining.let_go()
	await _wait(0.02)
	await _save("m2_hit")
	for k: String in ["dunstan", "tamsin"]:
		var xf: Transform3D = m.people._folk[k].xf
		await _shot("f_" + k, xf * (Vector3(1.6, 0, -1.6) if k == "dunstan" else Vector3(1.3, 0, 2.0)), xf.origin + up * 0.9)
		await _wait(1.0)
		await _save("f_%s2" % k)
	for i in 6:
		var g := m.cave.get_children().filter(func(n): return n is MeshInstance3D and String(n.name).begins_with("Great"))
		if i < g.size():
			var o: Vector3 = c * (g[i] as Node3D).position
			var mid: Vector3 = at.call(4, 0)
			await _shot("g%d" % i, o + (mid - o).normalized() * 4.5 * Vector3(1, 0, 1), o + up * 1.4)


## `--mine-bench`: the shop's panel, both games at the bench, and what the trader makes, down in the inn.
func _bench_and_inn() -> void:
	var g := GameState.g
	await _shot("d2_mouth", Vector3(-18, 0, 1.0), Vector3(-32, 1.6, 7))
	await _shot("d3_yeti", Vector3(-29.6, 0, 7.0), _m.den.position + Vector3.UP * 0.6)
	g.coins = 90
	g["geodes"] = 2
	for k in ["amethyst", "emerald", "topaz", "garnet"]:
		GemData.find(k)
	var bench: Transform3D = CrystalMine._xf(CrystalMine.GEAR.filter(func(P): return P[0] == "bench")[0])
	await _shot("b1_label", bench * Vector3(0, 0, 1.5), bench.origin + Vector3.UP * 0.9)
	_m._bench()
	await _wait(0.6)
	_m.pads.pad.press(true)
	await _wait(0.9)
	await _save("b2_crack")
	for k in 3:
		_m.pads.pad.press(true)
		await _wait(1.0)
		_m.pads.pad.press(false)
		await _wait(0.5)
	await _save("b3_open")
	await _wait(3.0)
	g["geodes"] = 0
	_m._bench()
	for k in 2:
		await _wait(0.7)
		_m.pads.pad.press(true)
	await _wait(0.5)
	await _save("b4_cut")
	_m.pads.close()
	for s in GemData.bag():
		s.q = "good"
	g["geodes"] = 1
	_m.open_shop()
	await _wait(0.5)
	await _save("b5_shop")
	get_tree().get_first_node_in_group("hud").close_shop()
	g["crystalDecor"] = {"Crystal_lamp": true, "Crystal_geode": true, "Crystal_cluster": true}
	var decor := get_tree().get_first_node_in_group("decor")
	decor.show_crystals()
	var room: Node3D = decor.model
	GameState.n["handsFree"] = true
	for q in [["i1_inn", Vector3(-0.6, 0.1, 0.9), Vector3(-0.75, 0.2, 2.6)], ["i2_inn", Vector3(1.4, 0.1, 1.2), Vector3(-0.75, 0.2, 2.6)]]:
		await _shot(q[0], _m.to_local(room.to_global(q[1])), _m.to_local(room.to_global(q[2])))


func _air(n: String, at: Vector3, to: Vector3) -> void:
	var c := Camera3D.new()
	_m.add_child(c)
	c.position = at
	c.look_at(_m.to_global(to))
	c.far = 3000.0
	c.make_current()
	if _m._air:
		c.environment = _m._air if _m.is_down() else null
	await _wait(1.0)
	await _save(n)
	_p.cam.make_current()
	c.queue_free()


func _place(at: Vector3, to: Vector3) -> void:
	_p.global_position = _m.to_global(at + Vector3.UP * 0.12)
	_p.velocity = Vector3.ZERO
	var d := to - (at + Vector3.UP * 1.6)
	d = _m.global_basis * d
	_p.rotation.y = atan2(-d.x, -d.z)
	_p.cam.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


func _shot(n: String, at: Vector3, to: Vector3) -> void:
	_place(at, to)
	await _wait(1.2)
	await _save(n)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _save(n: String) -> void:
	var f := Engine.get_frames_drawn()
	var t := Time.get_ticks_usec()
	await _wait(0.35)
	print("%s: %.0f fps, %d draw calls, y %.2f" % [n, (Engine.get_frames_drawn() - f) * 1e6 / (Time.get_ticks_usec() - t), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), _m.to_local(_p.global_position).y])
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(dir.path_join(n + ".jpg"), 0.9)
