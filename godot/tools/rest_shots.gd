extends Node
## Dev helper: `godot --path godot -- --inn --rest-shots <existing dir>` seats everyone who can come to the cabin in every pose they rest in
## (scripts/rest_poses.gd), prints how far their arms stick out and saves a sheet of each person. RS_KEYS=opal,santa and RS_POSES=doze,bed: only
## those; RS_SHOTS=0: the numbers alone; RS_FLOW=1: everyone's whole evening, the widest their arms get in each part of it; RS_FACE=1: everyone's face instead, mouth shut, half open, open and sad. Added by Guests when the flag is given.

var dir := ""


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	var gs: Guests = get_parent()
	var vp := SubViewport.new()
	vp.size = Vector2i(300, 340)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.42, 0.46, 0.52)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.82, 0.88)
	env.environment.ambient_light_energy = 0.7
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 34
	vp.add_child(cam)
	GameState.n = GameState.fresh_night()
	gs.set_process(false)
	await get_tree().create_timer(1.0).timeout
	if OS.get_environment("RS_FACE") != "":
		await _faces(gs, vp, cam)
		get_tree().quit()
		return
	if OS.get_environment("RS_FLOW") != "":
		_flow(gs)
		get_tree().quit()
		return
	var env_keys := OS.get_environment("RS_KEYS")
	var env_poses := OS.get_environment("RS_POSES")
	var poses: Array = Array(env_poses.split(",")) if env_poses != "" else RestPoses.ALL
	var looks := RestPoses.looks(gs)
	for k: String in looks:
		if env_keys != "" and not k in env_keys.split(","):
			continue
		var sheet := Image.create(300 * mini(8, poses.size()), 340 * ceili(poses.size() / 8.0), false, Image.FORMAT_RGB8)
		for i in poses.size():
			var g := RestPoses.rest(gs, looks[k], poses[i], [0, 1, 2, 3][i % 4] if not String(poses[i]).begins_with("bed") else 1)
			var o := RestPoses.out(g)
			print("REST %s %s elbow %.3f hand %.3f back %.3f" % [k, poses[i], o[0], o[1], o[2]])
			if OS.get_environment("RS_SHOTS") != "0":
				var bed := g.lying
				if g.blanket:
					g.blanket.visible = false
				g.reparent(vp)
				g.skin._process(0.0)
				var mid := g.to_global(Vector3(0, 0.95, 0.1))
				cam.look_at_from_position(mid + (Vector3(0.9, 2.6, 0.6) if bed else g.global_basis.orthonormalized() * Vector3(1.0, 0.7, 2.7)), mid)
				for f in 3:
					await RenderingServer.frame_post_draw
				var im := vp.get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(im, Rect2i(0, 0, 300, 340), Vector2i(i % 8 * 300, i / 8 * 340))
			g.free_extras()
			g.free()
		if OS.get_environment("RS_SHOTS") != "0":
			sheet.save_jpg(dir.path_join("rest_%s.jpg" % k), 0.88)
	print("REST done")
	get_tree().quit()


func _faces(gs: Guests, vp: SubViewport, cam: Camera3D) -> void:
	var looks := RestPoses.looks(gs)
	var keys := looks.keys().filter(func(k): return k != "snowman" and (OS.get_environment("RS_KEYS") == "" or k in OS.get_environment("RS_KEYS").split(",")))
	cam.fov = 14
	for n in ceili(keys.size() / 6.0):
		var sheet := Image.create(300 * 8, 340 * 3, false, Image.FORMAT_RGB8)
		for j in 6:
			if n * 6 + j >= keys.size():
				break
			var g := RestPoses.rest(gs, looks[keys[n * 6 + j]], "neutral", 0, 0.5)
			g.reparent(vp)
			g.rotation = Vector3.ZERO
			g.head.rotation = Vector3.ZERO
			print("FACE sheet %d cell %d %s" % [n, j, keys[n * 6 + j]])
			for i in 4:
				g.mouth.visible = i in [1, 2]
				g.mouth.scale = Vector3(0.85, [0.3, 0.6, 1.1, 0.3][i], 0.4)
				g.face.cur.smile = -1.0 if i == 3 else 0.3
				for f in 20:
					g.skin._process(0.05)
				var at: Vector3 = g.head.to_global(g.mouth_off + Vector3(0, 0.04, 0))
				cam.look_at_from_position(at + Vector3(0.25, 0.05, 1.9), at)
				for f in 3:
					await RenderingServer.frame_post_draw
				var im := vp.get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(im, Rect2i(0, 0, 300, 340), Vector2i((j % 2 * 4 + i) * 300, j / 2 * 340))
			g.free_extras()
			g.free()
		sheet.save_jpg(dir.path_join("face_%d.jpg" % n), 0.9)


func _flow(gs: Guests) -> void:
	var looks := RestPoses.looks(gs)
	GameState.g.up = {"cot": 1, "loft": 1}
	var i := 0
	for k: String in looks:
		i += 1
		if OS.get_environment("RS_KEYS") != "" and not k in OS.get_environment("RS_KEYS").split(","):
			continue
		for seat in ([0, 1, 2, 3] if OS.get_environment("RS_KEYS") != "" else [i % 4]):
			var worst := {}
			RestPoses.evening(gs, looks[k], seat, func(g: Guest) -> void:
				var at := "%s%s%s" % [g.state, "_" + g.anim if g.anim != "" else "_lying" if g.lying else "", "_" + String(g.course.k) if g.course else ""]
				var o := RestPoses.out(g)
				var w: Array = worst.get_or_add(at, [0.0, 0.0, 0.0, 0])
				w[3] += 1
				for j in 3:
					w[j] = maxf(w[j], o[j]))
			for at in worst:
				print("FLOW %s seat %d %s elbow %.3f hand %.3f back %.3f frames %d" % [k, seat, at, worst[at][0], worst[at][1], worst[at][2], worst[at][3]])
