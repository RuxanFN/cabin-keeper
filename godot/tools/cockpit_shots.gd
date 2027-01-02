extends Node
## Dev helper: `godot --path godot -- --road --cockpit-shots <existing dir> [--hour 21]` lets the autopilot drive the road
## from the driver's seat and saves the first-person view: climbing in, sat at the bay, then on the move (bends, the
## straight), with snow on the glass mid-wipe, a look out of the side window, and the chase view (V). Writes
## cockpit_sheet.png (all at half size); `--with-hud --radio` tunes the radio for the seated shot and prints what the wheel, the dials and the head are doing, then quits.

var dir := ""
var _sheet: Image
var _n := 0
var _steer = null   ## held each physics frame for the mitten close-ups (the car eases its own steering back)
var _car: VehicleBody3D


func _physics_process(_dt: float) -> void:
	if _steer != null and _car != null:
		_car.steering = _steer
		_car.steer_prev = _steer
		_car.wheel = _steer / _car.STEER_MAX   # the cabin draws the driver's wheel
		_car.wheel_prev = _car.wheel


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var car: VehicleBody3D = get_tree().get_first_node_in_group("player_car")
	var ck: CarCockpit = car.cockpit
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(name))
	if OS.get_cmdline_user_args().has("--snow-map"):   # the windscreen's depth map beside the shot, white = 1.4 deep
		var pn: CarParts.Pane = car.parts._panes[0]
		var dm := Image.create(pn.res.x, pn.res.y, false, Image.FORMAT_L8)
		for i in pn.depth.size():
			dm.set_pixel(i % pn.res.x, i / pn.res.x, Color.from_hsv(0, 0, clampf(pn.depth[i] / 1.4, 0, 1)))
		dm.save_png(dir.path_join(name.replace(".png", "_map.png")))
	img.convert(Image.FORMAT_RGBA8)
	img.resize(640, 360)
	_sheet.blit_rect(img, Rect2i(0, 0, 640, 360), Vector2i((_n % 3) * 640, (_n / 3) * 360))
	_n += 1
	print("saved %s  v %.1f m/s  steer %.2f  wheel %.0f deg  speed dial %.2f  fuel %.2f  head %s  frost %.2f mist %.2f" % [name,
		car.forward_speed(), car.steering, rad_to_deg(car.wheel * CarCockpit.WHEEL_TURN), ck._speed_k, ck._fuel_k,
		ck._head, ck.frost, ck.mist])
	print("  fan snow %.2f  rest of glass %.2f  strokes %d  wiping %s" % [car.parts.fresh, car.parts.glass_snow, car.parts.strokes, car.parts.wiping])
	if ck.driver:
		print("  elbows %s %s  knees %s %s  soles %s %s" % [car.to_local(ck.driver.elbows[0].global_position), car.to_local(ck.driver.elbows[1].global_position),
			car.to_local(ck.driver.knees[0].global_position), car.to_local(ck.driver.knees[1].global_position),
			car.to_local(ck.driver.knees[0].global_transform * Vector3(0, -0.34, 0)), car.to_local(ck.driver.knees[1].global_transform * Vector3(0, -0.34, 0))])
	for i in ck.arms.size():
		var ar: Node3D = ck.arms[i]
		print("  arm %d at %s  sleeve %s  to elbow %s  det %.2f" % [i, car.to_local(ar.global_position), (car.global_basis.inverse() * ar.global_basis.z).normalized(),
			(ck._shoulder(i) - car.to_local(ar.global_position)).normalized(), ar.global_basis.determinant()])


func _ready() -> void:
	_sheet = Image.create(640 * 3, 360 * 5 if not "--mitts" in OS.get_cmdline_user_args() else 360 * 6, false, Image.FORMAT_RGBA8)
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if c.get_parent() is not Hands and not "--with-hud" in OS.get_cmdline_user_args():
			c.visible = false
	var car: VehicleBody3D = get_tree().get_first_node_in_group("player_car")
	if "--event" in OS.get_cmdline_user_args():   # tonight's weather, e.g. `--event blizzard` or `--event calm` (Snowfall reads it)
		GameState.n.event = OS.get_cmdline_user_args()[OS.get_cmdline_user_args().find("--event") + 1]
	if "--hud" in OS.get_cmdline_user_args():   # HUD size, 0.5 to 2
		GameState.settings["hud"] = float(OS.get_cmdline_user_args()[OS.get_cmdline_user_args().find("--hud") + 1])
	if "--fsr" in OS.get_cmdline_user_args():   # the same pictures with Upscaling on
		GameState.settings["q_up"] = 1
		Quality.apply(get_tree())
	if not "--road" in OS.get_cmdline_user_args():
		await _at_inn(car)
		return
	if "--wipers" in OS.get_cmdline_user_args():
		await _wipers(car)
		return
	if "--along" in OS.get_cmdline_user_args():
		await _along(car)
		return
	var t0 := 0.0
	for s in [[0.55, "fp_climb_in.png"], [2.4, "fp_seated.png"], [9.0, "fp_drive_a.png"], [15.0, "fp_drive_b.png"], [21.0, "fp_drive_c.png"]]:
		await get_tree().create_timer(s[0] - t0).timeout
		t0 = s[0]
		if s[1] == "fp_seated.png" and "--radio" in OS.get_cmdline_user_args():   # the station banner, Shift+R from off
			car.trip.next_station(-1)
			await get_tree().create_timer(0.3).timeout
		await _snap(s[1])
		if s[1] == "fp_seated.png" and "--wipe" in OS.get_cmdline_user_args():   # breath mist, then the left mitten wipes a streak, then F and Z
			car.cockpit.heat = 0.0
			car.cockpit.mist = 0.8
			car.parts.sweep_to(1.0)
			await get_tree().create_timer(0.5).timeout
			await _snap("fp_misted.png")
			car.cockpit.wiping = true
			await get_tree().create_timer(1.2).timeout
			await _snap("fp_wiping.png")
			car._look = Vector2(0.25, 0.0)
			await get_tree().create_timer(1.5).timeout
			car.cockpit.wiping = false
			car._look = Vector2.ZERO
			await get_tree().create_timer(0.8).timeout
			await _snap("fp_wiped.png")
			car.lamps.indicate(-1)
			car.lamps.toggle_headlights()
			while not car.lamps.blink_on:
				await get_tree().process_frame
			await _snap("fp_signal.png")
			_sheet.save_png(dir.path_join("cockpit_sheet.png"))
			get_tree().quit()
			return
	# the glass starts snowy (fp_seated), so the wipers come on as you pull away; then the snow builds up again between strokes
	var waited := 0.0
	var built := false
	while not car.parts.wiping and waited < 90.0:
		if not built and car.parts.fresh > CarParts.WIPE_AT * 0.85:
			built = true
			await _snap("fp_built_up.png")
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
	print("wipers came on after %.1f s more driving" % waited)
	await get_tree().create_timer(0.6).timeout
	await _snap("fp_wipe_mid.png")
	await get_tree().create_timer(2.4).timeout
	await _snap("fp_wipers.png")
	if "--strokes" in OS.get_cmdline_user_args():   # the wipers on by hand (Q) for N strokes, then off: the glass after a while
		var want: int = car.parts.strokes + int(OS.get_cmdline_user_args()[OS.get_cmdline_user_args().find("--strokes") + 1])
		car.parts.wipers_on = true
		var t := 0.0   # every wait has a cap: if the car stops at the road's end the wipers stop and the snow builds slowly
		while car.parts.strokes < want and t < CarParts.STROKE * 12.0:
			await get_tree().create_timer(0.1).timeout
			t += 0.1
		await _snap("fp_strokes_mid.png")   # the last stroke on its way up
		car.parts.wipers_on = false
		t = 0.0
		while car.parts.wiping and t < CarParts.STROKE * 2.0:
			await get_tree().create_timer(0.1).timeout
			t += 0.1
		await get_tree().create_timer(1.0).timeout
		await _snap("fp_strokes_after.png")
		t = 0.0
		while car.parts.fresh < CarParts.WIPE_AT * 0.95 and t < 25.0:
			await get_tree().create_timer(0.1).timeout
			t += 0.1
		await _snap("fp_strokes_before.png")   # built up again, just before the next wipe (or 25 s on)
		print("snowfall amt %.2f" % Snowfall.amt)
	car._look = Vector2(1.2, 0.15)   # a glance out of the passenger window
	car._look_idle = 0.0
	await get_tree().create_timer(0.05).timeout
	await _snap("fp_look.png")
	car._look = Vector2(-0.35, 0.85)   # down at your own lap, the gear lever and the cocoa
	car._look_idle = 0.0
	await get_tree().create_timer(0.05).timeout
	await _snap("fp_lap.png")
	car._look = Vector2.ZERO
	await get_tree().create_timer(3.0).timeout
	await _snap("fp_drive_d.png")
	car._set_view(false)
	await get_tree().create_timer(1.0).timeout
	await _snap("chase.png")
	_sheet.save_png(dir.path_join("cockpit_sheet.png"))
	get_tree().quit()


## `--road --cockpit-shots <dir> --along [--flat-out] [--hour 21] [--event fog]`: the whole drive to town, a picture every 4 s and another two
## frames later (a picture that differs from its pair by more than the road moved is flickering), every third one out of a side window.
func _along(car: VehicleBody3D) -> void:
	await get_tree().create_timer(5.0).timeout
	var world := get_tree().root.find_child("World", true, false) as World
	var i := 0
	var last := car.global_position
	var fast := "--flat-out" in OS.get_cmdline_user_args()   # no traffic, a picture a second
	if fast and world.road.get_node_or_null("Traffic"):
		world.road.get_node("Traffic").queue_free()
	while i < (70 if fast else 40):
		if i % (6 if fast else 3) == 2:
			car._look = Vector2(1.1 if i % 2 else -1.1, 0.05)
			car._look_idle = 0.0
			await get_tree().create_timer(0.4).timeout
		for k in 2:
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_jpg(dir.path_join("along_%02d%s.jpg" % [i, "ab"[k]]), 0.92)
			await get_tree().process_frame
		print("along %02d at %s, %.1f m/s" % [i, car.global_position.snapped(Vector3.ONE * 0.1), car.forward_speed()])
		car._look = Vector2.ZERO
		var tr := world.road.get_node_or_null("Traffic")
		if i > 2 and absf(car.forward_speed()) < 0.3 and tr:   # nose to nose with the plough: neither gives way to an autopilot
			tr.queue_free()
		i += 1
		await get_tree().create_timer(0.8 if fast else 3.4).timeout
		if not world.autopilot and car.global_position.distance_to(last) < 0.5:
			break
		last = car.global_position
	get_tree().quit()


## `--road --cockpit-shots <dir> --wipers`: the glass buried on the move, then the wipers through their first strokes from the
## driver's seat, the glass after them and after 20 s more snow, and the same from outside. Prints what the glass holds.
func _wipers(car: VehicleBody3D) -> void:
	await get_tree().create_timer(9.0).timeout
	var parts := car.parts as CarParts
	parts.dust(1.0)
	await _snap("wipe_0_buried.png")
	var from := parts.strokes
	for s in [[1, 0.15], [1, 0.3], [1, 0.5], [1, 0.75], [2, 0.3], [3, 0.3], [3, 0.98]]:
		var t := 0.0
		while (parts.strokes - from < s[0] or parts._phase < s[1]) and t < 6.0 and (parts.wiping or parts.strokes == from):
			await get_tree().process_frame
			t += get_process_delta_time()
		await _snap("wipe_%d_%02d.png" % [s[0], roundi(s[1] * 100)])
	await get_tree().create_timer(20.0).timeout
	await _snap("wipe_later.png")
	var cam := Camera3D.new()
	cam.fov = 40
	car.add_child(cam)
	cam.position = Vector3(0.6, 2.0, -2.3)
	cam.look_at(car.to_global(Vector3(0, 1.2, -0.6)))
	cam.make_current()
	parts.dust(1.0)
	from = parts.strokes
	for s in [[1, 0.3], [1, 0.5], [1, 0.8], [2, 0.5]]:
		var t := 0.0
		while (parts.strokes - from < s[0] or parts._phase < s[1]) and t < 6.0:
			await get_tree().process_frame
			t += get_process_delta_time()
		cam.make_current()
		await _snap("wipe_out_%d_%02d.png" % [s[0], roundi(s[1] * 100)])
	_sheet.save_png(dir.path_join("cockpit_sheet.png"))
	get_tree().quit()


## At the inn, as a player would: walk up, E, wait for the engine, hold W, steer a little. Prints what the car does.
func _at_inn(car: VehicleBody3D) -> void:
	await get_tree().create_timer(3.0).timeout
	var pl: Node3D = get_tree().get_first_node_in_group("player")
	pl.global_position = car.to_global(Vector3(-1.6, 0.15, 0.75))
	await get_tree().physics_frame
	car.interact(pl)
	for i in 8:
		await get_tree().create_timer(0.5).timeout
		_state(car, "in %.1f s" % ((i + 1) * 0.5))
	if "--mitts" in OS.get_cmdline_user_args():
		await _mitts(car)
		return
	await _snap("inn_seated.png")
	if "--keys" in OS.get_cmdline_user_args():   # the list of keys (K), shut and open, from the seat and from behind
		GameState.g.hasMap = true
		for fp in [true, false]:
			car._set_view(fp)
			for open in [false, true]:
				GameState.settings["car_keys"] = open
				await get_tree().create_timer(1.0).timeout
				await _snap("keys_%s_%s.png" % ["seat" if fp else "chase", "open" if open else "shut"])
		get_tree().quit()
		return
	if "--map" in OS.get_cmdline_user_args():   # the tourist map up at the wheel (M)
		if "--mini" in OS.get_cmdline_user_args():
			await _minis(car)
			get_tree().quit()
			return
		var tm: TouristMap = get_tree().get_first_node_in_group("tourist_map")
		GameState.g.hasMap = true
		tm.open_map()
		tm.card.visible = true
		await get_tree().create_timer(1.0).timeout
		await _snap("inn_map.png")
		while DriveMap.of(get_tree()) == null:   # the road streams in
			await get_tree().create_timer(0.2).timeout
		var map := DriveMap.of(get_tree())
		var goals := {"woods": Vector2(0.56, 0.28), "fall": map.places.filter(func(p): return p.name == "Waterfall")[0].uv, "way": map.places.filter(func(p): return p.name == "Diner")[0].uv}
		for k in goals:   # a spot off the roads, a landmark, a shop
			tm._mouse = goals[k] * tm._ink.size
			for i in 3:
				await get_tree().process_frame
			tm._click()
			await get_tree().create_timer(0.6).timeout
			await _snap("inn_map_%s.png" % k)
		tm._drop_card()
		await get_tree().create_timer(1.0).timeout
		await _snap("mini_inn.png")
		var road: Node3D = (get_tree().root.find_child("World", true, false) as World).road
		var town: Transform3D = road.global_transform * road.town_at
		for s in [[road.to_global(road.path[road.path.size() / 3]), road.to_global(road.path[road.path.size() / 3 + 4]), "road"], [town * Vector3(-45, 0, 1.5), town * Vector3(-30, 0, 1.5), "town"],
				[town * Vector3(66, 0, 3), town * Vector3(64, 0, -5), "lake"], [Vector3(158, 12, 372), Vector3(200, 12, 378), "fair"], [Vector3(-60, 12, 124), Vector3(-120, 12, 146), "ski"],
				[Vector3(112, 12, 205), Vector3(110, 12, 165), "village"], [Vector3(-165, 12, 505), Vector3(-215, 12, 505), "mine"], [town * Vector3(178, 0, -35), town * Vector3(182, 0, -70), "station"], [town * Vector3(138, 0, -30), town * Vector3(139, 0, -5), "east"], [road.to_global(road.lane_path[road.lane_path.size() / 3]), road.to_global(road.lane_path[road.lane_path.size() / 3 + 4]), "lane"]]:   # set down at places along the way; `--at lane` for one of them
			if "--at" in OS.get_cmdline_user_args() and OS.get_cmdline_user_args()[OS.get_cmdline_user_args().find("--at") + 1] != s[2]:
				continue
			car.freeze = true
			car.global_transform = Transform3D(Basis.looking_at((s[1] - s[0]) * Vector3(1, 0, 1)), s[0] + Vector3(0, 0.6, 0))
			car._set_view(s[2] == "town")
			await get_tree().create_timer(2.0).timeout
			for h: float in [23.0, 13.0]:   # the map by night and by day
				NightClock.hold = h
				await get_tree().create_timer(0.3).timeout
				await _snap("mini_%s_%d.png" % [s[2], h])
			var rid: RID = (get_tree().root.find_children("*", "HudMinimap", true, false)[0] as HudMinimap)._vp.get_viewport_rid()
			RenderingServer.viewport_set_measure_render_time(rid, true)
			var cost := Vector2.ZERO
			for i in 40:
				await get_tree().process_frame
				cost += Vector2(RenderingServer.viewport_get_measured_render_time_cpu(rid), RenderingServer.viewport_get_measured_render_time_gpu(rid)) / 40.0
			print("minimap at the %s: %.2f ms cpu, %.2f ms gpu" % [s[2], cost.x, cost.y])
			print("route ", GameState.g.route, "  ", get_tree().root.find_children("*", "HudMinimap", true, false).map(func(m): return [m.visible, m.words.text, m.position, m.size]))
		get_tree().quit()
		return
	car.cockpit.dome_on = true   # the cabin light (L)
	await get_tree().create_timer(0.6).timeout
	await _snap("inn_dome.png")
	car.cockpit.dome_on = false
	Input.action_press("forward")
	for i in 8:
		await get_tree().create_timer(0.5).timeout
		_state(car, "W %.1f s" % ((i + 1) * 0.5))
	await _snap("inn_pull_away.png")
	Input.action_release("forward")
	await get_tree().create_timer(2.0).timeout
	var ec := Camera3D.new()   # stopped and idling, from the side: the tailpipe and its puffs in the cold
	add_child(ec)
	var ex: Node3D = car.get_node("Model").find_child("Exhaust")
	ec.global_position = ex.global_position + car.global_basis * Vector3(2.4, 0.6, 1.4)
	ec.look_at(ex.global_position + car.global_basis * Vector3(0, 0.35, 0.6))
	ec.make_current()
	await get_tree().create_timer(0.1).timeout
	await _snap("inn_exhaust.png")
	var tc := Camera3D.new()   # behind and above: the tyre tracks in the yard snow and the exhaust puffs
	add_child(tc)
	tc.global_position = car.to_global(Vector3(1.4, 2.6, 6.0))
	tc.look_at(car.to_global(Vector3(0, 0, 2.0)))
	tc.make_current()
	await get_tree().create_timer(0.1).timeout
	await _snap("inn_tracks.png")
	_sheet.save_png(dir.path_join("cockpit_sheet.png"))
	get_tree().quit()


func _state(car: VehicleBody3D, t: String) -> void:
	print("%s: v %.2f engine_on %.2f stalled %s drive_k %.2f force %.0f brake %.1f gear %d driving %s blend %s" % [t, car.forward_speed(),
		car._engine_on, car.trip.stalled, car.drive_k, car.get_node("BL").engine_force, car.get_node("BL").brake, car.gear, car.driving, car._blend.keys()])


## `--inn --cockpit-shots <dir> --with-hud --map --mini [--at village,cut]`: only the minimap itself, big, by day and by night, at every kind of
## place: under the village's cliffs, in the road's rock cuts, up the pass, at the mine, by the viaducts. A minute or two.
func _minis(car: Node3D) -> void:
	var only: PackedStringArray = OS.get_cmdline_user_args()[OS.get_cmdline_user_args().find("--at") + 1].split(",") if "--at" in OS.get_cmdline_user_args() else PackedStringArray()
	var hud: HudMinimap = get_tree().root.find_children("*", "HudMinimap", true, false)[0]
	while not hud._full or DriveMap.of(get_tree()) == null:
		await get_tree().create_timer(0.2).timeout
	var road: Node3D = (get_tree().root.find_child("World", true, false) as World).road
	var on := func(P, k: float) -> Array: return [P[int(P.size() * k)], P[mini(int(P.size() * k) + 2, P.size() - 1)]]
	var spots := {"yard": on.call(road.path, 0.02), "cut": on.call(road.path, 0.13), "cut2": on.call(road.path, 0.35), "lookout": on.call(road.path, 0.28), "road": on.call(road.path, 0.55), "farm": on.call(road.path, 0.8),
			"lane": on.call(road.lane_path, 0.35), "hairpin": on.call(road.lane_path, 0.6), "village": [Vector3(112, 0, 205), Vector3(110, 0, 165)], "villageback": [Vector3(108, 0, 150), Vector3(112, 0, 190)], "pass": on.call(road.pass_path, 0.4),
			"passtop": on.call(road.pass_path, 0.9), "passdown": [road.pass_path[int(road.pass_path.size() * 0.8)], road.pass_path[int(road.pass_path.size() * 0.75)]], "mine": [Vector3(-165, 0, 505), Vector3(-215, 0, 505)], "ski": [Vector3(-60, 0, 124), Vector3(-120, 0, 146)],
			"fair": [Vector3(158, 0, 372), Vector3(200, 0, 378)], "rail": [Vector3(205, 0, 372), Vector3(240, 0, 340)], "highway": [Vector3(120, 0, 735), Vector3(120, 0, 780)], "falls": [Vector3(110, 0, 610), Vector3(150, 0, 612)], "station": [Vector3(150, 0, 740), Vector3(170, 0, 742)], "town": [Vector3(100, 0, 560), Vector3(100, 0, 580)]}
	for k: String in spots:
		if not only.is_empty() and k not in only:
			continue
		var a: Vector3 = road.to_global(spots[k][0])
		var b: Vector3 = road.to_global(spots[k][1])
		if k in ["cut2", "road", "hairpin", "passdown"]:
			DriveMap.head_for(DriveMap.of(get_tree()).named("Diner"))
		else:
			GameState.g.route = {}
		car.freeze = true
		car.global_transform = Transform3D(Basis.looking_at((b - a) * Vector3(1, 0, 1)), Vector3(a.x, a.y + 0.6, a.z))
		for h: float in [13.0, 23.0]:
			NightClock.hold = h
			hud._turn = INF
			hud.show_when(true, 0.0)
			hud.show_when(true, 0.5)
			for i in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			hud._vp.get_texture().get_image().save_png(dir.path_join("mini_%s_%d.png" % [k, h]))
		var rid := hud._vp.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(rid, true)
		var cost := Vector2.ZERO
		for i in 20:
			await get_tree().process_frame
			cost += Vector2(RenderingServer.viewport_get_measured_render_time_cpu(rid), RenderingServer.viewport_get_measured_render_time_gpu(rid)) / 20.0
		print("minimap at the %s: %.2f ms cpu, %.2f ms gpu" % [k, cost.x, cost.y])


## `--inn --cockpit-shots <dir> --mitts`: the mittens on the rim up close, from the seat, from beside the wheel and from
## the windscreen side, straight and at half lock either way.
func _mitts(car: VehicleBody3D) -> void:
	var ck: CarCockpit = car.cockpit
	var cam := Camera3D.new()
	cam.near = 0.01
	cam.fov = 40
	add_child(cam)
	var w := ck.wheel.global_position
	DirAccess.make_dir_recursive_absolute(dir)
	_car = car
	for st in [0.0, 0.32, -car.STEER_MAX]:
		_steer = st
		for f in 8:
			await get_tree().physics_frame
		var views := [["seat", car.to_global(ck.eye), w], ["left", car.to_global(Vector3(-0.85, 1.36, 0.05)), w], ["right", car.to_global(Vector3(0.15, 1.41, 0.05)), w], ["front", car.to_global(Vector3(-0.36, 1.46, -0.42)), w]]
		if st == 0.0:   # the seated keeper: your lap, from the passenger seat, the feet at the pedals, the door side
			views += [["lap", car.to_global(ck.eye), car.to_global(Vector3(-0.36, 0.76, -0.05))], ["passenger", car.to_global(Vector3(0.36, 1.41, 0.35)), car.to_global(Vector3(-0.36, 1.06, 0.15))],
				["feet", car.to_global(Vector3(0.05, 0.99, 0.2)), car.to_global(Vector3(-0.36, 0.71, -0.12))], ["console", car.to_global(Vector3(0.2, 1.36, 0.2)), car.to_global(Vector3(0, 0.76, 0.3))],
				["door", car.to_global(Vector3(-0.1, 1.41, 0.45)), car.to_global(Vector3(-0.75, 0.93, 0.05))], ["chase_side", car.to_global(Vector3(-2.2, 1.61, 0.3)), car.to_global(Vector3(-0.36, 1.21, 0.3))]]
		for v in views:
			cam.look_at_from_position(v[1], v[2])
			cam.current = true
			for f in 3:   # let the new camera's frames reach the screen
				await RenderingServer.frame_post_draw
			await _snap("mitt_%s_%d.png" % [v[0], roundi(st * 100)])
	_sheet.save_png(dir.path_join("cockpit_sheet.png"))
	get_tree().quit()
