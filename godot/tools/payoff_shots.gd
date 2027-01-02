extends Node
## Dev helper: `-- --inn --all-up --payoff-shots <dir> jar|gold|rockets|bursts [fog]`: the big payoffs, step by step, one sheet each (tip_jar.gd, golden_guest.gd, fireworks.gd).

const S := Vector2i(640, 360)
var dir := ""
var inn: Node3D
var p: Node3D
var _shots: Array = []


func _ready() -> void:
	inn = get_node("../Inn")
	p = get_tree().get_first_node_in_group("player")
	var args := OS.get_cmdline_user_args()
	_run.call_deferred(["jar", "gold", "rockets", "bursts", "perf"].filter(func(k): return k in args))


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


func look(from: Vector3, to: Vector3) -> void:
	p.global_position = inn.to_global(from)
	var d := inn.to_global(to) - (p.global_position + Vector3.UP * 1.6)
	p.rotation.y = atan2(-d.x, -d.z)
	p.cam.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


func _rockets() -> void:
	var f := Fireworks.inst
	var gs := get_tree().get_first_node_in_group("guests_mgr") as Guests
	GameState.g.rockets = 9
	GameState.n.open = true
	if "fog" in OS.get_cmdline_user_args():
		GameState.n.event = "fog"
		await wait(6.0)
	gs.clear_guests()
	for i in 3:
		var d := gs.generic_guest()
		var g := gs.add_guest(d, i)
		g.state = "sitting"
		g.visible = true
		g.position = gs.seat(i).p
		g.pose_sit(true, gs.seat(i).h)
	look(Vector3(1.0, 0.1, 5.0), Vector3(0.86, 0.3, 3.4))
	await wait(0.8)
	await snap("box")
	f._use_box(p)
	await wait(0.45)
	await snap()
	await wait(1.0)
	look(Vector3(2.6, 0.1, 8.2), Vector3(2.9, 0.0, 9.9))
	await wait(0.8)
	while f._aim == null:
		await get_tree().process_frame
	await snap("held")
	f.plant()
	await wait(0.4)
	await snap()
	await wait(1.0)
	await snap("stands")
	if f.planted.is_empty():
		print("NOT PLANTED, aim ", f._aim)
		return sheet("rockets", 4)
	f.strike(f.planted[0])
	for s in [1.2, 1.1]:
		await wait(s)
		await snap("match" if s == 1.1 else "")
	while f.planted.size() and f.planted[0].lit < 2.0:
		await get_tree().process_frame
	look(Vector3(2.4, 0.1, 7.2), Vector3(2.9, 0.2, 9.9))
	await wait(0.3)
	await snap("fuse")
	while f.sky.is_empty():
		await get_tree().process_frame
	await wait(0.25)
	await snap()
	look(Vector3(3.4, 0.1, 10.6), Vector3(3.2, 26.0, 33.0))
	await wait(0.6)
	await snap("climb")
	while f.bursts.is_empty():
		await get_tree().process_frame
	await wait(0.5)
	await snap("first")
	look(Vector3(2.6, 0.1, 10.2), Vector3(2.6, 1.2, 6.4))
	await wait(6.0)
	f.burst(inn.to_global(Vector3(2.0, 30.0, 24.0)), "double")
	await wait(0.9)
	await snap("guests")
	print("rockets: fps ", Engine.get_frames_per_second(), " guests ", gs.guests.map(func(g): return [g.position, g.loo.ph if g.loo else ""]))
	sheet("rockets", 4)


## Each kind of burst, early and late, and the valley under them.
func _bursts() -> void:
	var f := Fireworks.inst
	if "fog" in OS.get_cmdline_user_args():
		GameState.n.event = "fog"
		await wait(8.0)
	look(Vector3(3.4, 0.1, 10.6), Vector3(3.2, 25.0, 38.0))
	var at := inn.to_global(Vector3(3.2, 31.0, 36.0))
	await wait(0.6)
	for k: String in Fireworks.KINDS:
		f.burst(at, k)
		await wait(0.5)
		await snap(k)
		await wait(1.0)
		await snap()
		await wait(1.4)
	look(Vector3(9.0, 0.1, 16.0), Vector3(2.0, 2.0, 5.0))
	await wait(3.0)
	await snap()
	f.burst(inn.to_global(Vector3(2.0, 30.0, 24.0)), "peony")
	await wait(0.35)
	await snap("yard")
	await wait(3.0)
	look(Vector3(3.4, 0.1, 10.6), Vector3(3.2, 18.0, 38.0))
	for k in 3:
		f.burst(inn.to_global(Vector3(-16.0 + k * 19.0, 30.0 + k * 3, 42.0)), ["willow", "ring", "double"][k])
		await wait(0.25)
	await wait(0.4)
	await snap("three")
	print("bursts: fps ", Engine.get_frames_per_second())
	sheet("bursts", 4)


func _fps(what: String) -> void:
	await wait(1.0)
	var n := Engine.get_process_frames()
	var t := Time.get_ticks_usec()
	await wait(3.0)
	print("perf %s: %.2f ms" % [what, (Time.get_ticks_usec() - t) / 1000.0 / (Engine.get_process_frames() - n)])


## ms a frame with each of them on and off.
func _perf() -> void:
	var j := TipJar.inst
	look(Vector3(-2.3, 0.05, -0.6), Vector3(-3.56, 0.9, -0.92))
	GameState.g.tipJar = {"n": 140, "size": 3, "due": 0}
	j._stand_jar()
	j.shown = 140
	j._fill_to(140)
	await wait(15.0)   # the town is still loading behind the cabin
	for k in 4:
		await _fps("full tip jar")
		j.visible = false
		await _fps("no tip jar")
		j.visible = true
	look(Vector3(3.4, 0.1, 10.6), Vector3(3.2, 18.0, 38.0))
	for k in 2:
		await _fps("night sky")
		for i in 3:
			Fireworks.inst.burst(inn.to_global(Vector3(-16.0 + i * 19.0, 30.0, 42.0)), "willow")
		await _fps("three bursts")
		await wait(3.0)
