extends Node
## Dev helper: `godot --path godot -- --inn --snowball-shots <dir>`: a snowball packed and drawn back in the mitten, thrown at the
## cabin wall, the door, into a pine, and at a guest on the porch; marks from close by.

var dir := ""


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	get_tree().create_timer(4.0).timeout.connect(_go)


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	if "--event" in args:
		GameState.n["event"] = args[args.find("--event") + 1]
	GameState.g["tutDone"] = true
	var pl := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var sb := get_tree().get_first_node_in_group("snowballs") as Snowballs
	var inn := get_parent().get_node("Inn") as Node3D
	GameState.n["handsFree"] = true
	(get_tree().get_first_node_in_group("hud") as CanvasLayer).hide()
	# [name, keeper at, looks at]
	for s in [["wall", Vector3(-3.0, 0.4, 7.4), Vector3(-2.6, 1.7, 3.2)], ["tree", Vector3(-3.0, 0.4, 10.5), Vector3.ZERO], ["ground", Vector3(3.0, 0.4, 10.5), Vector3(4.0, 0.0, 7.0)]]:
		pl.global_position = inn.to_global(s[1])
		await _wait(0.8)
		var look: Vector3 = inn.to_global(s[2])
		if s[0] == "tree":
			var best: Dictionary = {}
			for t in sb._pines():
				if t.foot.distance_to(pl.global_position) > 5.5 and (best.is_empty() or t.foot.distance_to(pl.global_position) < best.foot.distance_to(pl.global_position)):
					best = t
			look = best.foot + Vector3.UP * best.tall * 0.4
		var d: Vector3 = look - pl.cam.global_position
		pl.rotation.y = atan2(-d.x, -d.z)
		pl.cam.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
		await _wait(0.6)
		if not sb.scoop():
			push_error("no snowball at %s (on snow: %s)" % [s[0], sb.on_snow()])
			continue
		await _wait(0.5)
		await _snap("sb_%s_0held" % s[0])
		await _wait(0.6)
		await _snap("sb_%s_1drawn" % s[0])
		sb._let_go = true
		for i in 5:
			await _wait(0.05)
			await _snap("sb_%s_2throw%d" % [s[0], i])
		while not sb.balls.is_empty():
			await get_tree().process_frame
		await _wait(0.03)
		await _snap("sb_%s_3burst" % s[0])
		await _wait(0.35)
		await _snap("sb_%s_4after" % s[0])
		await _wait(2.0)
		if s[0] == "wall" and not sb.marks.is_empty():
			var m: Node3D = sb.marks[-1].node
			var cam := Camera3D.new()
			add_child(cam)
			cam.fov = 40.0
			cam.global_position = m.global_position + m.global_basis.y.normalized() * 0.7 + Vector3(0.3, 0.15, 0)
			cam.look_at(m.global_position)
			cam.make_current()
			await _wait(0.3)
			await _snap("sb_mark")
			pl.cam.make_current()
			cam.queue_free()
	# a guest knocking at the door
	var mgr: Guests = get_parent().find_children("*", "", true, false).filter(func(c): return c is Guests)[0]
	var g := mgr.add_guest(mgr.generic_guest(), 1)
	g.knock_at = 0.0
	Engine.time_scale = 4.0
	while g.state != "knocking":
		await get_tree().process_frame
	Engine.time_scale = 1.0
	pl.global_position = g.global_position + Vector3(-1.2, 0.1, 3.2)
	await _wait(0.6)
	var to: Vector3 = g.global_position + Vector3.UP * 1.25 - pl.cam.global_position
	pl.rotation.y = atan2(-to.x, -to.z)
	pl.cam.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	sb.throw_odds = 1.0
	sb.throw(0.8)
	while not sb.balls.is_empty():
		await get_tree().process_frame
	await _wait(0.9)
	print("snowball hit ", sb.hit)
	await _snap("sb_guest")
	while sb.balls.is_empty():
		await get_tree().process_frame
	await _wait(0.15)
	await _snap("sb_guest_back")
	while not sb.balls.is_empty():
		await get_tree().process_frame
	await _wait(0.06)
	await _snap("sb_guest_got")
	pl.global_position = inn.to_global(Vector3(-3.0, 0.4, 10.5))
	await _wait(0.8)
	sb.launch(pl.cam.global_position - pl.cam.global_basis.z * 3.0, pl.cam.global_basis.z * 9.0, inn)
	while not sb.balls.is_empty():
		await get_tree().process_frame
	await _wait(0.06)
	await _snap("sb_got_you")
	get_tree().quit(0)
