extends Node
## Dev helper: `godot --path godot -- --inn --visitor-shots <existing dir>` runs Hob's delivery and each porch visitor and
## saves close-ups (clipping hunt: crates in his arms, mittens on the crate, sled, paws, hooves, Yeti's hands on the bowl).
## Added by Visitors when the flag is given.

var dir := ""
var vs: Visitors
var cam: Camera3D


func _ready() -> void:
	vs = get_parent()
	cam = Camera3D.new()
	cam.fov = 60
	vs.get_parent().add_child.call_deferred(cam)
	run.call_deferred()


func _wait(cond: Callable, secs := 90.0) -> void:
	var t0 := Time.get_ticks_msec()
	while not cond.call() and (Time.get_ticks_msec() - t0) / 1000.0 * Engine.time_scale < secs:
		await get_tree().process_frame


func _snap(name: String, from: Vector3, to: Vector3) -> void:
	cam.current = true
	cam.look_at_from_position(vs.to_global(from), vs.to_global(to))
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))
	print("saved ", name)


func _at(p: Node3D, off: Vector3, aim := Vector3(0, 1.0, 0)) -> Array:
	return [p.position + off, p.position + aim]


func run() -> void:
	await get_tree().create_timer(1.5).timeout
	if "--supply-shot" in OS.get_cmdline_user_args():   # the Supplies row on the B board, for the 1.0 side-by-side
		GameState.g.coins = 100
		GameState.g.crates = 1
		GameState.g.crateOrder = 1
		var board: UpgradeBoard = get_tree().root.find_children("*", "UpgradeBoard", true, false)[0]
		board.open()
		await get_tree().process_frame
		board._scroll.scroll_vertical = 100000
		await get_tree().create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join("supply_row.png"))
		get_tree().quit()
		return
	GameState.g.night = 6
	GameState.g.coins = 100
	GameState.n = GameState.fresh_night()
	get_tree().call_group("hud", "hide")
	var player: Node3D = get_tree().get_first_node_in_group("player")
	player.global_position = vs.to_global(Vector3(-3, 0.3, 11))
	GameState.g.crateOrder = 3
	vs.mail.ph = "off"
	vs.mail.due(0.0)
	GameState.n["time"] = 5.0
	Engine.time_scale = 3.0
	await _wait(func(): return vs.mail.ph == "in" and vs.mail.p.position.z < 12.0)
	Engine.time_scale = 1.0
	var m := vs.mail
	await _snap("mail_road", Vector3(-1.5, 1.7, 7.5), Vector3(2.5, 0.9, 12.5))
	if "--hob-legs" in OS.get_cmdline_user_args():   # his legs and hips close up, walking then bending (D7)
		for k in 3:
			await _snap("hob_walk%d" % k, Vector3(m.p.position.x - 1.3, 0.7, m.p.position.z + 0.2 * k), m.p.position + Vector3(0, 0.6, 0))
			await get_tree().create_timer(0.17).timeout
		Engine.time_scale = 3.0
		await _wait(func(): return m.ph == "unload" and m.U.get("ph") == "lift" and float(m.U.t) > 0.45)
		Engine.time_scale = 1.0
		await _snap("hob_bend", Vector3(m.p.position.x - 1.3, 0.8, m.p.position.z), m.p.position + Vector3(0, 0.6, 0))
		get_tree().quit()
		return
	Engine.time_scale = 3.0
	await _wait(func(): return m.ph == "unload" and m.U.get("ph") == "lift" and float(m.U.t) > 0.45)
	Engine.time_scale = 1.0
	await _snap("mail_lift", Vector3(m.p.position.x - 1.6, 1.2, m.p.position.z + 0.6), m.p.position + Vector3(0.4, 0.6, 0))
	await _snap("mail_lift_top", Vector3(m.p.position.x - 0.4, 2.2, m.p.position.z - 1.4), m.p.position + Vector3(0.4, 0.5, 0))
	Engine.time_scale = 3.0
	await _wait(func(): return m.ph == "unload" and m.U.get("carry") == true and m.U.get("ph") == "walk")
	Engine.time_scale = 1.0
	await _snap("mail_carry", m.p.position + Vector3(-1.5, 1.3, 1.0), m.p.position + Vector3(0.1, 0.8, 0))
	await _snap("mail_carry_front", m.p.position + Vector3(0.4, 1.3, 1.8), m.p.position + Vector3(0.0, 0.8, 0))
	Engine.time_scale = 3.0
	await _wait(func(): return m.ph == "unload" and m.U.get("ph") == "drop" and float(m.U.t) > 0.5)
	Engine.time_scale = 1.0
	await _snap("mail_drop", m.p.position + Vector3(-1.4, 1.1, 0.9), m.p.position + Vector3(0.3, 0.4, 0.2))
	Engine.time_scale = 3.0
	await _wait(func(): return m.ph == "linger")
	Engine.time_scale = 1.0
	await _snap("mail_crates", Vector3(0.5, 1.5, 8.4), Vector3(3.8, 0.4, 6.0))
	await _snap("mail_hob", m.p.position + Vector3(-1.2, 1.5, 1.8), m.p.position + Vector3(0, 1.1, 0))
	await _snap("mail_sled", m.sled.position + Vector3(-2.0, 1.4, 1.0), m.sled.position + Vector3(0, 0.3, 0))
	await _snap("prints_path", Vector3(1.0, 1.6, 12.2), Vector3(2.6, 0.0, 9.0))
	m.clear()
	GameState.g.crateOrder = 0
	# porch visitors
	for kind in ["polarbear", "reindeer", "rudolph", "yeti"]:
		vs.porch.spawn(kind)
		Engine.time_scale = 3.0
		await _wait(func(): return vs.porch.v != null and vs.porch.v.ph == "wait")
		Engine.time_scale = 1.0
		var p: Node3D = vs.porch.v.p
		var h: float = vs.porch.v.K.head
		await _snap(kind + "_wait", Vector3(p.position.x - 2.6, 1.5, p.position.z + 2.4), p.position + Vector3(0, h * 0.5, 0))
		await _snap(kind + "_side", Vector3(p.position.x + 3.0, 1.3, p.position.z + 0.2), p.position + Vector3(0, h * 0.5, 0))
		var w: String = vs.porch.v.K.wants
		GameState.n["basket"] = ["fish"] if w == "fish" else (["carrot"] if w == "carrot" else [])
		if w == "bowl":
			GameState.n["bowl"] = true
			GameState.n["sel"] = "bowl"
			GameState.n["bowlDish"] = "stew"
		vs.porch.feed()
		await get_tree().create_timer(0.35 if w == "bowl" else 3.2).timeout
		await _snap(kind + "_eat", Vector3(p.position.x - 2.0, 1.1, p.position.z + 1.6), p.position + Vector3(0, h * 0.35, 0))
		if w == "bowl":
			await get_tree().create_timer(1.8).timeout
			await _snap(kind + "_drink", Vector3(p.position.x - 1.8, 1.9, p.position.z + 1.8), p.position + Vector3(0, h * 0.7, 0))
			await get_tree().create_timer(1.6).timeout
			await _snap(kind + "_tilt", Vector3(p.position.x + 1.8, 2.0, p.position.z + 2.0), p.position + Vector3(0, h * 0.7, 0))
		Engine.time_scale = 3.0
		await _wait(func(): return vs.porch.v != null and vs.porch.v.ph == "out")
		Engine.time_scale = 1.0
		if kind == "yeti":
			await _snap("prints_yeti", Vector3(1.0, 1.6, 12.2), Vector3(2.8, 0.0, 8.0))
		vs.porch.clear()
	await _snap("prints_all", Vector3(0.6, 2.2, 12.6), Vector3(2.8, 0.0, 7.2))
	get_tree().quit()
