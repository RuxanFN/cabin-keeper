extends Node
## `--check` for port PR 5's snow: fresh levels, snow falls, the shovel carves a bite out, a shovelled strip stays bare, clearing
## the path and porch pays out ALL CLEAR once, `G.snow` round-trips and a blizzard buries it again, and the keeper's own dig
## (look down, the scoop) takes snow and lands it on a bank; the blade's load, the throw's side, a cut's lip, the banks'
## save and ALL CLEAR's snow off the porch roof (2.0 shovelling feel). The snow lives in a yard of its own, off to the side. Returns "" or why it failed.


func run(host: Node, player: Node3D) -> String:
	host.add_child(self)
	var far := Node3D.new()
	far.position = Vector3(500, 0, 500)
	host.add_child(far)
	player.global_position = far.to_global(Vector3(2.35, 0.1, 9.6))   # past PorchSnow.FAR of the camera nothing is drawn
	var ps := PorchSnow.new()
	GameState.g["snow"] = null
	GameState.n["event"] = ""
	GameState.n["snowMs"] = null
	GameState.n["snowClear"] = false
	GameState.n["clearPaid"] = false
	far.add_child(ps)
	await get_tree().process_frame
	await get_tree().process_frame
	var path_c: Dictionary = ps.cell_at(2.35, 7.5)
	var porch_c: Dictionary = ps.cell_at(0.5, 4.35)
	if path_c.is_empty() or porch_c.is_empty() or ps.cells.size() != 7 + 6:
		return "snow cells: path %s, porch %s, %d cells" % [not path_c.is_empty(), not porch_c.is_empty(), ps.cells.size()]
	var s0 := ps.snowed_in()
	if s0 < 0.2 or s0 > 0.5 or ps.clear_frac > 0.9:
		return "fresh snow: snowed_in %.2f, clear %.2f" % [s0, ps.clear_frac]
	ps._fall_acc = 60.0   # a minute of falling
	ps._fall(0.0)
	if ps.snowed_in() <= s0 + 0.001:
		return "snow did not fall (%.3f -> %.3f)" % [s0, ps.snowed_in()]
	# one bite
	var lvl := lvl_of(ps, 2.35, 7.5)
	var moved := ps.carve(2.35, 7.5, 0.0)
	await get_tree().process_frame
	if moved <= 0.0 or lvl_of(ps, 2.35, 7.5) >= lvl or ps.vis_at(ps.cell_at(2.35, 7.5), 2.35, 7.5):
		return "a bite left level %.2f (was %.2f), moved %.3f" % [lvl_of(ps, 2.35, 7.5), lvl, moved]
	if not ps.cell_at(2.35, 7.5).mi.visible:
		return "the cell with snow left in it was hidden"
	# 2.0 shovelling feel: the blade's load follows the depth, the throw goes to the swing side, a cut leaves a lip
	if ps.load_at(Vector3(2.35, 0, 9.0)) <= ps.load_at(Vector3(2.35, 0, 7.5)) + 0.05:
		return "blade load: fresh %.2f vs dug %.2f" % [ps.load_at(Vector3(2.35, 0, 9.0)), ps.load_at(Vector3(2.35, 0, 7.5))]
	if absf(ps.bank_target(Vector3(2.35, 0, 8.0), 0.0).x - 3.275) > 0.01 or absf(ps.bank_target(Vector3(2.35, 0, 8.0), PI).x - 1.425) > 0.01:
		return "path throws go to %s / %s" % [ps.bank_target(Vector3(2.35, 0, 8.0), 0.0), ps.bank_target(Vector3(2.35, 0, 8.0), PI)]
	var bt: Vector3 = ps.bank_target(Vector3(2.3, 0, 4.4), 0.0)
	if bt.z < 5.1 or (bt.x > 0.85 and bt.x < 3.85):
		return "a porch throw lands on the path mouth or the porch: %s" % bt
	var lip_before := lvl_of(ps, 2.35, 9.6 + 0.54)
	ps.carve(2.35, 9.6, 0.0)
	if lvl_of(ps, 2.35, 9.6 + 0.54) <= lip_before:
		return "no lip beside the cut (%.3f -> %.3f)" % [lip_before, lvl_of(ps, 2.35, 9.6 + 0.54)]
	# the keeper's own dig: stand on the path looking down, hold the shovel
	GameState.g["hasShovel"] = true
	GameState.n["sel"] = "shovel"
	GameState.n["handsFree"] = false
	player.global_position = far.to_global(Vector3(2.35, 0.1, 9.6))
	player.rotation.y = 0.0
	player.cam.rotation.x = -0.8
	await get_tree().physics_frame
	await get_tree().physics_frame
	if ps.snow_under_aim() == null:
		return "no snow under the aim on the path"
	var before := ps.snowed_in()
	ps.start_scoop()
	for i in 90:
		await get_tree().physics_frame
	if not ps._scoop.is_empty() or ps.snowed_in() >= before - 0.0005:
		return "the scoop took nothing (%.4f -> %.4f, scoop %s)" % [before, ps.snowed_in(), ps._scoop]
	if not ps._clumps.is_empty() or bank_sum(ps) <= 0.0:
		return "the shovelful did not land on a bank (%d in the air, bank %.3f)" % [ps._clumps.size(), bank_sum(ps)]
	if absf(player.cam.v_offset) > 0.0001:
		return "the view stayed dipped after the scoop (%.3f)" % player.cam.v_offset
	player.cam.rotation.x = 0.0
	# clear the path and porch
	var coins: int = GameState.g.coins
	var z := 5.5
	while z < 11.2:
		for x in [2.0, 2.35, 2.7]:
			ps.shovel_at(Vector3(x, 0, z), 0.0)
		z += 0.45
	if ps.clear_area.path < PorchSnow.ALL_CLEAR and int(GameState.n.snowMs.path) != 4:
		return "the path is %.2f clear after digging the lot" % ps.clear_area.path
	var x := -2.3
	while x < 4.5:
		for zz in [3.8, 4.35, 4.9]:
			ps.shovel_at(Vector3(x, 0, zz), 0.0)
		x += 0.4
	if not GameState.n.snowClear or int(GameState.g.coins) < coins + 4:
		return "ALL CLEAR did not pay out (snowClear %s, coins %d -> %d, path %.2f porch %.2f)" % [GameState.n.snowClear, coins, GameState.g.coins, ps.clear_area.path, ps.clear_area.porch]
	var clean: float = ps.clear_area.path
	var banked0 := bank_sum(ps)
	var ticks := player.is_physics_processing()
	player.set_physics_process(false)   # no floor in this yard: the keeper fell out of reach of the snow (Paced's and PorchSnow.FAR), and it stood still
	player.global_position = far.to_global(Vector3(2.35, 0.1, 9.6))
	var t0 := Time.get_ticks_msec()
	while ps.slides == 0 and Time.get_ticks_msec() - t0 < 8000:
		await get_tree().process_frame
	await get_tree().create_timer(2.2).timeout
	player.set_physics_process(ticks)
	if ps.slides != 1 or not ps._clumps.is_empty():
		return "ALL CLEAR let the porch roof's snow go %d times, %d still in the air" % [ps.slides, ps._clumps.size()]
	ps.measure_clear()
	if bank_sum(ps) <= banked0 or ps.clear_area.path < clean or ps.clear_area.porch < PorchSnow.ALL_CLEAR:
		return "the roof's snow fell on the clean path or porch, or nowhere (bank %.3f -> %.3f, path %.2f -> %.2f)" % [banked0, bank_sum(ps), clean, ps.clear_area.path]
	var paid: int = GameState.g.coins
	ps.shovel_at(Vector3(2.35, 0, 7.5), 0.0)
	if GameState.g.coins != paid:
		return "ALL CLEAR paid twice"
	# G.snow round trip: a dug strip and a fall of fresh snow survive a save, a blizzard buries it again
	var lvs: PackedFloat32Array = ps.cell_at(2.35, 7.5).lv
	lvs[10] = 0.6
	ps.save_snow()
	var saved: Array = GameState.g.snow
	lvs[10] = 0.0
	ps.reset_snow()
	if absf(ps.cell_at(2.35, 7.5).lv[10] - 0.6) > 0.02 or saved.size() != ps.cells.size():
		return "saved snow came back as %.2f" % ps.cell_at(2.35, 7.5).lv[10]
	ps.deposit(3.275, 8.0, 0.05)
	var banked := bank_sum(ps)
	ps.save_snow()
	ps.reset_snow()
	if absf(bank_sum(ps) - banked) > banked * 0.08:
		return "the banks came back as %.3f (were %.3f)" % [bank_sum(ps), banked]
	GameState.n["event"] = "blizzard"
	ps.reset_snow()
	GameState.n["event"] = ""
	if ps.snowed_in() < 0.25 or ps.clear_frac > 0.5:
		return "a blizzard left the snow at %.2f (clear %.2f)" % [ps.snowed_in(), ps.clear_frac]
	if bank_sum(ps) > 0.0:
		return "a blizzard left the banks standing"
	far.queue_free()
	print("snow check ok")
	return ""


func lvl_of(ps: PorchSnow, x: float, z: float) -> float:
	return ps.lvl_at(x, z)


func bank_sum(ps: PorchSnow) -> float:
	var a := 0.0
	for k in ps.banks:
		for v in ps.banks[k].acc:
			a += v
	return a
