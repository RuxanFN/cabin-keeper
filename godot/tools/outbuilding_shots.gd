extends Node
## Dev helper: `godot --path godot -- --inn --outbuilding-shots <dir>` saves close-ups of the outbuildings at night (porta-potties
## clean and grubby, the sauna lit with its door open, the ice hut's smoke, the telescope and its eyepiece view with a
## constellation), then quits. mountain_inn.gd adds it. Needs `dir` set before it enters the tree.

var dir := ""


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name))
	print("saved ", name)


func _ready() -> void:
	var inn: Node3D = get_parent().get_node("Inn")
	var player: Node3D = get_parent().get_node("Player")
	GameState.g.up = {"potty2": 1, "sauna": 1, "telescope": 1, "icehut": 1}
	inn.dress.refresh()
	GameState.n["day"] = 20.0
	GameState.n["sauna"] = true
	GameState.g["potty"] = [Potties.DIRTY, 0]
	NightClock.hold = 23.0
	NightSky.cloud_hold = 0.0
	var sau: Sauna = inn.get_node("Sauna")
	var sco: Scope = inn.get_node("Scope")
	var cam := Camera3D.new()
	cam.fov = 70
	get_parent().add_child.call_deferred(cam)
	await get_tree().create_timer(2.0).timeout
	sau.booth.want = 1.0
	inn.get_node("Potties").booths[1].want = 1.0
	cam.current = true
	var views := [
		["out_potties.png", Vector3(-7.4, 1.7, 3.6), Vector3(-5.1, 1.1, 2.2)],
		["out_potty_open.png", Vector3(-7.2, 1.4, 1.2), Vector3(-5.2, 1.1, 1.7)],
		["out_potty_top.png", Vector3(-7.6, 3.0, 4.2), Vector3(-5.1, 2.0, 2.2)],
		["out_sauna.png", Vector3(-2.5, 1.8, -3.6), Vector3(-6.5, 1.0, -6.0)],
		["out_sauna_door.png", Vector3(-3.6, 1.6, -5.9), Vector3(-6.0, 1.0, -6.3)],
		["out_icehut.png", Vector3(-1.5, 1.8, -8.6), Vector3(-1.5, 1.2, -12.3)],
		["out_telescope.png", Vector3(-1.2, 1.6, 9.6), Vector3(-3.1, 1.1, 7.9)],
	]
	for v in views:
		cam.look_at_from_position(inn.to_global(v[1]), inn.to_global(v[2]))
		await get_tree().create_timer(0.6).timeout
		await _snap(v[0])
	NightClock.hold = 23.0   # (the night flow resets it at the start of a night)
	sco._use(player)   # the eyepiece
	await get_tree().create_timer(1.5).timeout
	var best: Dictionary = {}
	for R in sco._rows:
		var m: Vector3 = sco._sky.global_basis * R.mid
		if best.is_empty() or m.y > best.m.y:
			best = {"R": R, "m": m}
	player.rotation.y = atan2(-best.m.x, -best.m.z)
	player.cam.rotation = Vector3(asin(best.m.y), 0.0, 0.0)
	player.cam.current = true
	await get_tree().create_timer(0.8).timeout
	await _snap("out_scope_view.png")
	await get_tree().create_timer(1.5).timeout
	await _snap("out_scope_found.png")
	get_tree().quit()
