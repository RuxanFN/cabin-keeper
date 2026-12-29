extends Node
## Pictures of the carnival and the balloon field: `-- --road --fair-shots <dir>` (added by fair.gd). FAIR_ONLY=name,name for some of VIEWS,
## FAIR_HOURS=14,21 (the default) for the sky's hours, FAIR_EVENT=fog for the weather, FAIR_PERF=1 to time the frames at each view instead.

## name -> [place, eye, look] in the place's space, y over the ground there; or [place, "ride"/"water"/"fly"/"food", ...]
const VIEWS := {
	"road": ["c", Vector3(-46, 1.7, -14), Vector3(0, 6, 0)],
	"far": ["c", Vector3(-130, 6, -50), Vector3(0, 10, 0)],
	"gate": ["c", Vector3(-28, 1.65, 3), Vector3(-12, 3, 0)],
	"gate_in": ["c", Vector3(-11, 1.65, 1), Vector3(-19, 2.4, 0)],
	"midway": ["c", Vector3(-17, 1.65, 0.6), Vector3(10, 3.2, 0)],
	"midway_back": ["c", Vector3(15, 1.65, -1), Vector3(-10, 2.6, 0)],
	"aerial": ["c", Vector3(-34, 26, 30), Vector3(4, 2, 0)],
	"wheel": ["c", Vector3(4, 1.65, 3), Vector3(24, 9, 0)],
	"wheel_deck": ["c", Vector3(17.0, 1.9, -4.0), Vector3(23, 1.7, 0.4)],
	"carousel": ["c", Vector3(-3, 1.65, -9.5), Vector3(2, 2.2, -19)],
	"carousel_close": ["c", Vector3(4.5, 1.6, -12.2), Vector3(1.0, 1.6, -18)],
	"swing": ["c", Vector3(-4, 1.65, 7), Vector3(3, 4.6, 20)],
	"swing_close": ["c", Vector3(3, 1.6, 10.3), Vector3(3, 1.4, 20)],
	"stand": ["c", Vector3(-8.6, 1.6, -6.0), Vector3(-10.2, 1.5, -11)],
	"stand_close": ["c", Vector3(-9.4, 1.62, -8.7), Vector3(-9.6, 1.1, -10.6)],
	"cart": ["c", Vector3(2.2, 1.6, -4.9), Vector3(0.7, 1.2, -8.2)],
	"cart_close": ["c", Vector3(1.0, 1.62, -6.6), Vector3(0.7, 0.95, -8.0)],
	"booth": ["c", Vector3(-7.4, 1.62, 6.6), Vector3(-9.2, 1.6, 12)],
	"booth_close": ["c", Vector3(-9.6, 1.6, 9.6), Vector3(-9.0, 1.3, 12.6)],
	"tables": ["c", Vector3(-2.4, 1.6, -5.4), Vector3(-4.6, 0.7, -8.8)],
	"parking": ["c", Vector3(-31, 1.7, 14), Vector3(-22, 0.8, -4)],
	"staff_clementine": ["c", Vector3(15.4, 1.55, 2.4), Vector3(17.6, 1.15, 1.9)],
	"staff_percival": ["c", Vector3(3.4, 1.55, -9.4), Vector3(3.9, 1.15, -11.7)],
	"staff_zeke": ["c", Vector3(3.6, 1.55, 8.4), Vector3(4.0, 1.15, 10.7)],
	"staff_delphine": ["c", Vector3(-12.4, 1.55, 7.6), Vector3(-12.9, 1.15, 10.0)],
	"field": ["b", Vector3(-27, 1.7, -6), Vector3(0, 6, 0)],
	"field_all": ["b", Vector3(0, 7, 52), Vector3(0, 7, -8)],
	"field_aerial": ["b", Vector3(-34, 24, 30), Vector3(0, 6, 0)],
	"field_hut": ["b", Vector3(1.4, 1.62, 1.0), Vector3(8, 1.5, 4.5)],
	"crates": ["b", Vector3(10.6, 0.9, 3.4), Vector3(13.0, 0.3, 2.0)], "folded": ["b", Vector3(9.4, 0.9, 0.6), Vector3(11.6, 0.2, -0.6)], "folded2": ["b", Vector3(5.6, 0.9, 7.6), Vector3(7.6, 0.2, 9.0)],
	"bales": ["c", Vector3(-15.0, 1.0, 8.4), Vector3(-17.8, 0.3, 5.8)], "logs": ["c", Vector3(-25.4, 1.1, 14.4), Vector3(-22.6, 0.1, 11.4)], "stake": ["b", Vector3(-9.6, 0.8, -6.2), Vector3(-12.4, 0.4, -7.5)],
	"basket": ["b", Vector3(-9.5, 1.65, -4.6), Vector3(-14.1, 1.0, -7.5)],
	"under": ["b", Vector3(-11.3, 1.4, -5.2), Vector3(-14.1, 6.0, -7.5)],
	"pilots": ["b", Vector3(-3.4, 1.6, 7.6), Vector3(-5.6, 1.1, 5.0)],
	"inair": ["b", Vector3(-60, 14, 10), Vector3(-60, 34, -40)],
	"inair_road": ["b", Vector3(-80, 1.7, 30), Vector3(-60, 34, -40)],   # from beside the road into town
	"ride_wheel": ["c", "wheel", 27.0], "ride_wheel_up": ["c", "wheel", 14.0], "ride_wheel_down": ["c", "wheel", 27.0, -1.0],
	"ride_carousel": ["c", "carousel", 20.0], "ride_carousel_down": ["c", "carousel", 20.0, -0.9],
	"ride_swing": ["c", "swing", 24.0], "ride_swing_down": ["c", "swing", 24.0, -0.95],
	"see_carousel": ["c", "carousel", 20.0, "see"], "see_swing": ["c", "swing", 25.0, "see"], "see_wheel": ["c", "wheel", 3.0, "see"],
	"water": ["c", "water", 6.0], "card": ["c", "water", 41.0],
	"eat_corndog": ["c", "food", "corndog"], "eat_funnelcake": ["c", "food", "funnelcake"], "eat_cottoncandy": ["c", "food", "cottoncandy"], "eat_candyapple": ["c", "food", "candyapple"],
	"eat_pretzel": ["c", "food", "pretzel"], "eat_cider": ["c", "food", "cider"], "eat_kettlecorn": ["c", "food", "kettlecorn"], "menu": ["c", "menu", "fair"],
	"fly_start": ["b", "fly", 6.0, 1], "fly_carnival": ["b", "fly", 52.0, 2], "fly_mid": ["b", "fly", 75.0, 1], "fly_down": ["b", "fly", 60.0, 2, -0.9], "fly_up": ["b", "fly", 40.0, 1, 0.9],
	"fly_west": ["b", "fly", 75.0, 0], "fly_east": ["b", "fly", 75.0, 3],
}
var dir := ""


func _ready() -> void:
	run.call_deferred()


func _split(v: String, d: String) -> PackedStringArray:
	return (OS.get_environment(v) if OS.get_environment(v) != "" else d).split(",")


func run() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var tree := get_tree()
	while tree.get_first_node_in_group("player") == null or not Guest.warmed:
		await tree.process_frame
	var p := tree.get_first_node_in_group("player") as CharacterBody3D
	var c: Carnival = get_parent().get_node("Carnival")
	var f: BalloonField = get_parent().get_node("BalloonField")
	var perf := OS.get_environment("FAIR_PERF") != ""
	GameState.n["open"] = false
	GameState.g.coins = 500
	GameState.n["event"] = OS.get_environment("FAIR_EVENT")
	for n in tree.root.find_children("*", "", true, false):   # tonight's tutorial card would cover the lower half
		if n.get_script() and n.get_script().resource_path.get_file() in ["tutorial_card.gd", "tutorial.gd"]:
			n.process_mode = Node.PROCESS_MODE_DISABLED
			if n is CanvasLayer or n is CanvasItem:
				n.visible = false
	var cam := Camera3D.new()
	cam.fov = 68.0
	add_child(cam)
	var before := OS.get_environment("FAIR_HIDE") != ""   # the same view without either place, for the frame rate
	if before:
		for n in [c, f]:
			n.visible = false
			n.process_mode = Node.PROCESS_MODE_DISABLED
	for hs in _split("FAIR_HOURS", "14,21"):
		NightClock.hold = float(hs)
		for name in _split("FAIR_ONLY", ",".join(VIEWS.keys())):
			var v: Array = VIEWS[name]
			var place: Node3D = c if v[0] == "c" else f
			p.global_position = place.global_position + Vector3(-6, 0.6, 0.4)
			var until := Time.get_ticks_msec() + int(OS.get_environment("FAIR_WAIT") if OS.get_environment("FAIR_WAIT") != "" else "60000")
			while not before and not place.people.here() and Time.get_ticks_msec() < until:
				await tree.process_frame
			if v[1] is Vector3:
				var e := _at(place, v[1])
				p.global_position = e + Vector3(0, -v[1].y + 0.1, 0) if v[1].y < 3.0 and not name.begins_with("staff") else p.global_position
				cam.look_at_from_position(e, _at(place, v[2]))
				cam.make_current()
				p.hands.set_shown(false)
				tree.call_group("hud", "toggle_ui", true)
				if name.begins_with("inair"):
					f._next = 0.0
					f.step(0.0)
					for b in f.up("npc"):
						b.t = 40.0
				await _wait(1.6)
			else:
				await _doing(v, place, p, c, f, cam)
			if perf:
				await _time(name, hs)
			elif OS.get_environment("FAIR_BURST") != "":   # so many pictures one after another, every third frame: for things that flicker
				for k in int(OS.get_environment("FAIR_BURST")):
					for j in 3:
						await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png(dir.path_join("%s_%s_%03d.png" % [name, hs, k]))
				print("FAIR BURST ", name, " ", hs)
			else:
				for k in 6:
					await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg(dir.path_join("%s_%s.jpg" % [name, hs]), 0.9)
				print("FAIR SHOT ", name, " ", hs)
			await _undo(p, c, f)
	tree.quit()


func _at(place: Node3D, v: Vector3) -> Vector3:
	var h: float = place._ground.call(place.position.x + v.x, place.position.z + v.z)
	return place.global_position + Vector3(v.x, v.y + (0.0 if is_nan(h) else h - place.position.y), v.z)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _doing(v: Array, place: Node3D, p: CharacterBody3D, c: Carnival, f: BalloonField, cam: Camera3D) -> void:
	p.cam.make_current()
	tree_ui(false)
	match v[1]:
		"wheel", "carousel", "swing":
			var r: FairRide = c.rides[v[1]]
			r.board(p)
			await _wait(1.0)
			r._wait = 0.0
			r.t = v[2]
			await _wait(0.6)
			if v.size() > 3 and v[3] is float:
				p.cam.rotation.x = v[3]
			elif v.size() > 3:   # the keeper from beside, in the seat
				var s := r.mine().global_transform
				cam.look_at_from_position(s * Vector3(1.5, 0.9, 1.9), s * Vector3(0, 0.45, 0))
				cam.make_current()
				r.set_physics_process(false)
				await _wait(0.3)
		"water":
			p.global_position = c._booth.to_global(Vector3(0.7, 0.2, 2.6))
			c.water.play(p)
			c.water.auto = Vector3(0.2, 1.5, -0.8)
			var t := 0.0
			c.water.left = FairWater.ROUND - v[2] + 5.0 if v[2] > 20.0 else FairWater.ROUND
			while t < minf(v[2], 7.0):
				for d in c.water.ducks:
					if d.up > 0.8 and d.flop == 0.0:
						c.water.auto = Vector3(d.x, FairWater.ROWS[d.row][0] + 0.2, FairWater.ROWS[d.row][1])
						break
				t += get_process_delta_time()
				await get_tree().process_frame
		"food":
			p.global_position = c.to_global(c.at(-8, -4)) + Vector3.UP * 0.1
			p.rotation.y = 0.6
			TownFood.give(Menus.item(v[2]))
			await _wait(1.2)
		"menu":
			p.global_position = c.to_global(c.at(-9.4, -8.4)) + Vector3.UP * 0.1
			p.rotation.y = 0.0
			c.counters[v[2]].asked = true
			c.counters[v[2]].pick_up()
			await _wait(1.2)
		"fly":
			var b: Dictionary = f.balloons[v[3]]
			b.t = -1.0
			p.global_position = f.to_global(b.home) + Vector3(-b.way.x, 0.2, -b.way.y) * 2.0
			f.board(b, p)
			await _wait(1.0)
			b.wait = 0.0
			b.t = v[2]
			await _wait(1.4)
			if v.size() > 4:
				p.cam.rotation.x = v[4]
				await _wait(0.2)


func tree_ui(off: bool) -> void:
	get_tree().call_group("hud", "toggle_ui", off)


func _undo(p: CharacterBody3D, c: Carnival, f: BalloonField) -> void:
	p.hands.set_shown(true)
	for k in c.rides:
		c.rides[k].set_physics_process(true)
		c.rides[k].get_off()
	c.water.auto = null
	c.water.leave()
	for k in c.counters:
		c.counters[k].put_down()
	GameState.g.food = []
	if f.player:
		for b in f.balloons:
			if b.who == "you":
				f._step_out(b)
	await _wait(0.5)


## The frame time over 6 s, uncapped: the average, and the slowest one in a hundred.
func _time(name: String, hs: String) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await _wait(3.0)
	var ms: Array[float] = []
	var t0 := Time.get_ticks_usec()
	var last := t0
	while last - t0 < 6000000:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		ms.append((now - last) / 1000.0)
		last = now
	ms.sort()
	var vp := get_viewport().get_viewport_rid()
	print("FAIR PERF %s %s: %.0f fps, 1%% worst %.1f ms, %d draws, %d k triangles, %d MB video" % [name, hs, ms.size() / 6.0, ms[int(ms.size() * 0.99)],
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
