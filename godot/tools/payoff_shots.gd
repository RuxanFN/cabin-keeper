extends Node
## Dev helper: `-- --inn --all-up --payoff-shots <dir> jar|gold|rockets`: the big payoffs, step by step, one sheet each (tip_jar.gd, golden_guest.gd, fireworks.gd).

const S := Vector2i(640, 360)
var dir := ""
var inn: Node3D
var p: Node3D
var _shots: Array = []


func _ready() -> void:
	inn = get_node("../Inn")
	p = get_tree().get_first_node_in_group("player")
	var args := OS.get_cmdline_user_args()
	_run.call_deferred(["jar", "gold", "rockets"].filter(func(k): return k in args))


func _run(what: Array) -> void:
	await get_tree().create_timer(3.0).timeout
	if Wake.inst:
		for j in Wake.JOBS:
			Wake.inst.do_for_you(j)
	GameState.g["tutDone"] = true
	GameState.g.night = 6
	await get_tree().create_timer(3.0).timeout
	inn.get_node("Fire").set_fire(85.0)
	for k: String in what:
		await call("_" + k)
	get_tree().quit()


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func snap(full := "") -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if full != "":
		img.save_png(dir.path_join(full + ".png"))
	img.convert(Image.FORMAT_RGB8)
	img.resize(S.x, S.y, Image.INTERPOLATE_LANCZOS)
	_shots.append(img)


func sheet(file: String, cols := 3) -> void:
	var out := Image.create(S.x * cols, S.y * ceili(_shots.size() / float(cols)), false, Image.FORMAT_RGB8)
	for i in _shots.size():
		out.blit_rect(_shots[i], Rect2i(Vector2i.ZERO, S), Vector2i(i % cols, i / cols) * S)
	out.save_png(dir.path_join(file + ".png"))
	print("saved ", file)
	_shots = []


func _jar() -> void:
	var j := TipJar.inst
	p.global_position = inn.to_global(Vector3(-2.75, 0.05, -0.95))
	p.rotation.y = PI / 2
	p.cam.rotation.x = -0.55
	for n in [0, 4, 14, 25]:
		GameState.g.tipJar.n = n
		j.shown = n
		j._fill_to(n)
		await wait(0.3)
		await snap()
	j.begin(p)
	for s in [0.25, 0.6]:
		await wait(s)
		await snap()
	j.press()
	while j.state != "pour":
		await get_tree().process_frame
	await snap("blow")
	for s in [0.05, 0.12, 0.2, 0.5]:
		await wait(s)
		await snap()
	while j.state != "wait":
		await get_tree().process_frame
	await snap("spill")
	j.press()
	for s in [0.3, 0.3, 0.3, 0.3]:
		await wait(s)
		await snap("sweep" if _shots.size() == 14 else "")
	for k in 2:
		while j.state != "wait":
			await get_tree().process_frame
		j.press()
		await wait(0.1)
	while j.state != "brush":
		await get_tree().process_frame
	await wait(0.5)
	await snap()
	while j.state != "set":
		await get_tree().process_frame
	for s in [0.45, 0.45, 0.25]:
		await wait(s)
		await snap("set" if _shots.size() == 19 else "")
	await wait(1.5)
	await snap()
	print("coins ", GameState.g.coins, " jar ", GameState.g.tipJar)
	sheet("jar", 4)


func _gold() -> void:
	var gs := get_tree().get_first_node_in_group("guests_mgr") as Guests
	gs.clear_guests()
	GameState.n.open = true
	inn.get_node("Fire").set_door(false)
	for k in 3:
		gs.clear_guests()
		var d: Dictionary = GoldenGuest.WHO[k].duplicate(true)
		d.gold = true
		d.visits = 0
		var g := gs.add_guest(d, 0)
		g.state = "knocking"
		g.visible = true
		g.position = Vector3(2.0, 0.07, 3.95)
		g.rotation.y = PI
		g.pose_sit(false)
		p.global_position = inn.to_global(Vector3(1.2, 0.05, 0.3))
		p.rotation.y = PI - 0.25
		p.cam.rotation.x = -0.25
		await wait(2.5)
		if k == 0:
			await snap("door")
			p.global_position = inn.to_global(Vector3(0.9, 0.1, 6.2))
			p.rotation.y = -0.45
			p.cam.rotation.x = 0.0
			await wait(0.8)
			await snap("porch")
		p.global_position = inn.to_global(Vector3(-0.2, 0.05, 0.9))
		p.rotation.y = PI + 1.0
		p.cam.rotation.x = -0.1
		inn.get_node("Fire").set_door(true)
		g.arrive_knocking(0)
		await wait(1.7)
		await snap("in%d" % k)
		while g.state != "sitting":
			await get_tree().process_frame
		await wait(1.0)
		var s: Dictionary = gs.seat(0)
		var eye := gs.seat_front(s) + Vector3(sin(s.ry), 0, cos(s.ry)) * 0.9
		p.global_position = inn.to_global(eye + Vector3(0, 0.05, 0))
		var to := gs.to_global(g.position) - p.global_position
		p.rotation.y = atan2(-to.x, -to.z)
		p.cam.rotation.x = -0.2
		await wait(0.6)
		await snap("sit%d" % k)
		if k == 0:
			g.talked = true
			(get_tree().get_first_node_in_group("snowballs") as Snowballs)._hit_person(g, g.global_position + Vector3.UP, Vector3(0, 0, -5))
			await wait(1.1)
			while not HandMove.running:
				await get_tree().process_frame
			for t in [0.3, 0.3, 0.2, 0.15, 0.35, 0.9, 0.4]:
				await wait(t)
				await snap("purse" if t == 0.35 else "")
	sheet("gold", 4)
