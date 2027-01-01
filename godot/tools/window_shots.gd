extends Node
## Dev helper: the cabin's windows. `-- --inn --window-shots <dir> [curtains] [wipe] [cocoa]` writes a sheet for each (all three when none is named).
## curtains: each window open and shut, night and day, close up, then every curtain finish. wipe: a strip of each window wiped by hand, from
## indoors, the front one with the second sash on and from the porch too. cocoa: from the kettle to the mug in your hand.

const S := Vector2i(640, 360)
var dir := ""
var inn: Node3D
var _shots: Array = []
var _cam: Camera3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	inn = get_node("../Inn")
	_run.call_deferred(["curtains", "wipe", "cocoa"].filter(func(k): return k in args or not ("curtains" in args or "wipe" in args or "cocoa" in args)))


func _run(what: Array) -> void:
	await get_tree().create_timer(3.0).timeout
	inn.get_node("Fire").set_fire(70.0)
	for k: String in what:
		await call("_" + k)
	get_tree().quit()


func snap(full := "") -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if full != "":
		img.save_png(dir.path_join(full))
	img.convert(Image.FORMAT_RGB8)
	img.resize(S.x, S.y, Image.INTERPOLATE_LANCZOS)
	_shots.append(img)


func sheet(file: String, cols := 4) -> void:
	var out := Image.create(S.x * cols, S.y * ceili(_shots.size() / float(cols)), false, Image.FORMAT_RGB8)
	for i in _shots.size():
		out.blit_rect(_shots[i], Rect2i(Vector2i.ZERO, S), Vector2i(i % cols, i / cols) * S)
	out.save_png(dir.path_join(file))
	print("saved ", file)
	_shots = []


func look(at: Vector3, to: Vector3) -> void:
	if _cam == null:
		_cam = Camera3D.new()
		_cam.fov = 60
		add_child(_cam)
	_cam.look_at_from_position(inn.to_global(at), inn.to_global(to))
	_cam.make_current()
	await get_tree().create_timer(0.25).timeout


func _curtains() -> void:
	var eyes := [[Vector3(-2.05, 1.6, 1.0), Vector3(-2.05, 1.5, 3.0)], [Vector3(-2.3, 1.6, 0.3), Vector3(-4.0, 1.5, 0.3)], [Vector3(2.5, 1.6, -1.6), Vector3(4.0, 1.5, -1.9)]]
	for hour in [22.0, 13.0]:
		NightClock.hold = hour
		await get_tree().create_timer(0.8).timeout
		for shut in [false, true]:
			GameState.g["curtains"] = [shut, shut, shut]
			await look(eyes[0][0], eyes[0][1])
			await get_tree().create_timer(2.5).timeout
			for i in 3:
				await look(eyes[i][0], eyes[i][1])
				await snap("curtain_%d_%s_%d.png" % [hour, "shut" if shut else "open", i])
			await look(Vector3(-3.3, 1.5, 0.75), Vector3(-3.74, 1.4, 0.75))
			await snap()
	sheet("curtains.png")
	var decor: Decor = get_tree().get_first_node_in_group("decor")
	for shut in [true, false]:
		GameState.g["curtains"] = [shut, shut, shut]
		for o in decor.category("curt").opts:
			decor.apply({"cat": "curt", "id": o.id})
			await get_tree().create_timer(1.5).timeout
			await look(eyes[1][0], eyes[1][1])
			await snap()
	sheet("curtain_colours.png")
	decor.apply()
	_cam.queue_free()
	_cam = null


func _wipe() -> void:
	NightClock.hold = 20.0
	GameState.g["curtains"] = []
	var frost: Frost = get_tree().get_first_node_in_group("frost")
	var p: Node3D = get_tree().get_first_node_in_group("player")
	frost.qa_hold = true
	for run in 5:   # the three windows from indoors, the front one with its second sash, and from the porch
		var wi: int = [0, 1, 2, 0, 0][run]
		var F: Dictionary = frost.panes[wi]
		var m: MeshInstance3D = F.m
		var out := m.global_basis.z * signf((inn.global_position - m.global_position).dot(m.global_basis.z)) * (-1.0 if run == 4 else 1.0)
		if run == 3:
			m.get_parent().get_node("Sash").visible = true
		p.cam.make_current()
		frost.cheat()
		p.global_position = m.global_position + out * 1.3 + Vector3.DOWN * 1.52
		p.rotation.y = atan2(out.x, out.z)
		p.cam.rotation.x = 0.0
		await get_tree().create_timer(0.6).timeout
		await snap()
		var hit := frost.pane_under_aim()
		if hit.is_empty():
			print("no pane under the eye, run ", run)
			continue
		frost.qa_hold = true
		frost.start_wipe(hit)
		frost._lean_in(hit)
		await get_tree().create_timer(0.25).timeout
		await snap()
		await get_tree().create_timer(0.4).timeout
		await snap("wipe_%d_near.png" % run)
		var full := Vector2(F.w, F.h) / Frost.WIPE_K
		var path := [Vector2(-0.45, -0.4), Vector2(0.9, 0.0), Vector2(0.0, 0.2), Vector2(-0.9, 0.0), Vector2(0.0, 0.2), Vector2(0.9, 0.0), Vector2(0.0, 0.22), Vector2(-0.9, 0.0), Vector2(0.0, 0.15), Vector2(0.95, 0.0)]
		for i in path.size():
			var step: Vector2 = path[i] * full / 24.0
			for f in 24:
				if frost._wipe:
					frost._move(step)
				await get_tree().process_frame
				if f == 12 and i % 2 == 1 or f == 23 and i % 2 == 1:
					await snap("wipe_%d_%d_%d.png" % [run, i, f])
		frost.qa_hold = false
		await get_tree().create_timer(0.3).timeout
		await snap()
		await get_tree().create_timer(1.6).timeout
		await snap()
		sheet("wipe_%d.png" % run, 5)
		if run == 3:
			m.get_parent().get_node("Sash").visible = false


func _cocoa() -> void:
	NightClock.hold = 20.0
	var c: Cocoa = inn.get_node("Cocoa")
	var p: Node3D = get_tree().get_first_node_in_group("player")
	var n: Dictionary = GameState.n
	n["handsFree"] = false
	for run in 2:   # a perfect mug with its marshmallows, then one poured over the brim
		p.cam.make_current()
		p.global_position = inn.to_global(Cocoa.KETTLE_AT + Vector3(0.1, -0.04, 1.05))
		p.rotation.y = 0.0
		p.cam.rotation.x = -0.75
		n["kettle"] = "ready"
		n["cup"] = false
		await get_tree().create_timer(0.8).timeout
		await snap("cocoa_%d_before.png" % run)
		var m := c.mug
		m.start_pour(run == 1)
		m.pour.hold = false
		for i in 5:
			await get_tree().create_timer(0.24).timeout
			await snap("cocoa_%d_in%d.png" % [run, i])
		var P := m.pour
		P.hold = true
		var stop: float = (P.p.x + P.p.y) * 0.5 - 0.088 if run == 0 else 2.0
		var t := 0
		while not m.pour.is_empty() and t < 60:
			if P.fill >= stop:
				P.hold = false
			await get_tree().create_timer(0.1).timeout
			t += 1
			if t % (4 if run == 0 else 8) == 0:
				await snap("cocoa_%d_pour%02d.png" % [run, t])
		print("poured ", P.fill, " of ", P.p, " ", n.cupQ)
		for i in 3:
			await snap("cocoa_%d_full%d.png" % [run, i])
			await get_tree().create_timer(0.42).timeout
		if not m.drop.is_empty():
			m.drop.gold = true
		t = 0
		while not m.drop.is_empty() and t < 400:
			await get_tree().process_frame
			t += 1
			if t % 30 == 0:
				await snap("cocoa_%d_drop%03d.png" % [run, t])
			if m._next >= 1.0 and m.drop.get("left", 0) > 0 and m.drop.t > 0.8:
				m.drop.aim = move_toward(m.drop.aim, CocoaMug.sway(m.drop), 0.012)
				if absf(CocoaMug.off(m.drop)) < 0.008:
					m.drop_one()
		for i in 8:
			await snap("cocoa_%d_take%d.png" % [run, i])
			await get_tree().create_timer(0.22).timeout
		await get_tree().create_timer(1.0).timeout
		p.cam.rotation.x = -0.2
		await get_tree().create_timer(0.5).timeout
		await snap("cocoa_%d_held.png" % run)
		sheet("cocoa_%d.png" % run, 5)
