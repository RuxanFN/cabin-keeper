extends Node
## Dev helper: `godot --path godot -- --inn --qa-ground <dir>` prints, for every outdoor prop, how far its base sits above or below the
## ground under it (`QA GROUND`; floating if > 3 cm), and saves daylight close-ups of the yard props to <dir>.

var dir := ""


func _ground(at: Vector3, skip: Array) -> float:
	var space := get_viewport().world_3d.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 4.0, at + Vector3.DOWN * 4.0)
	q.exclude = skip
	for i in 12:
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return INF
		var c: Node = hit.collider
		if String(c.get_path()).contains("Yard_terrain") or String(c.get_path()).contains("Porch") or String(c.get_path()).contains("Cabin_floor"):
			return hit.position.y
		q.exclude = q.exclude + [hit.rid]
	return INF


func ps_open_door(fire: Node) -> void:   # as the keeper's E on the door does
	fire.toggle_door()


static func _rel(n: Node3D, top: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n != null and n != top:
		t = n.transform * t
		n = n.get_parent() as Node3D
	return t


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name))


func _ready() -> void:
	await get_tree().create_timer(3.0).timeout
	var inn: Node3D = get_parent().get_node("Inn")
	for extra in ["Bonfire", "Sauna", "Potties", "Chopping", "IceHut", "Scope", "Model/Prop_sauna", "Model/Prop_portapotty"]:
		var e := inn.get_node_or_null(extra)
		if e is Node3D:
			var gp: Vector3 = e.global_position
			print("QA GROUND %-16s (%.1f, %.1f) base %.3f ground %.3f gap %+.3f" % [extra, gp.x, gp.z, gp.y, _ground(gp, []), gp.y - _ground(gp, [])])
	for parent_name in ["OutsideProps"]:
		var par := inn.get_node_or_null(parent_name)
		if par == null:
			continue
		for c in par.get_children():
			if c is Node3D and not c is StaticBody3D and c.name.begins_with("Prop_"):
				var p: Vector3 = c.global_position
				var gy := _ground(p, [])
				print("QA GROUND %-16s (%.1f, %.1f) base %.3f ground %.3f gap %+.3f" % [c.name, p.x, p.z, p.y, gy, p.y - gy])
	for l in get_tree().root.find_children("*", "OmniLight3D", true, false):   # lights that reach the sauna
		var ol := l as OmniLight3D
		var d := ol.global_position.distance_to(inn.to_global(Sauna.AT + Vector3(0, 1, 0)))
		if ol.is_visible_in_tree() and ol.light_energy > 0.0 and d < ol.omni_range:
			print("QA LIGHT %s d %.1f range %.1f energy %.2f att %.2f col %s" % [ol.get_path(), d, ol.omni_range, ol.light_energy, ol.omni_attenuation, ol.light_color])
	if dir == "":
		get_tree().quit()
		return
	var hour := float(OS.get_environment("QA_HOUR")) if OS.get_environment("QA_HOUR") != "" else 17.0   # 17 dusk, 23 night
	NightClock.hold = hour
	GameState.n["day"] = minf(hour, 19.99)
	if OS.get_environment("QA_CHEATS") != "":   # press the two cheats that were greyed out, through the cheat screen itself
		var ch: Cheats = get_tree().root.get_node_or_null("Cheats")
		if ch == null:
			ch = Cheats.new()
			ch.name = "Cheats"
			get_tree().root.add_child(ch)
			await get_tree().process_frame
		var gm: Guests = get_parent().find_children("*", "", true, false).filter(func(c): return c is Guests)[0]
		var n0: int = gm.guests.size()
		ch._who.select(0)
		ch._press("spawn")
		print("QA CHEAT spawn traveler: %s | guests %d -> %d" % [ch._coins.text, n0, gm.guests.size()])
		ch._press("guests")
		print("QA CHEAT knock now: waiting guests with knock_at <= now: %d of %d" % [gm.guests.filter(func(x): return x.state == "none" and x.knock_at <= gm.now).size(), gm.guests.filter(func(x): return x.state == "none").size()])
		for i in ch._who.item_count:
			if ch._who.get_item_metadata(i) == "reindeer":
				ch._who.select(i)
		ch._press("spawn")
		var vs: Visitors = get_parent().get_children().filter(func(c): return c is Visitors)[0]
		print("QA CHEAT spawn porch: %s | porch visitor %s" % [ch._coins.text, vs.porch.v.kind if vs.porch.v else "none"])
		for t in [6, 25]:
			await get_tree().create_timer(t - (6 if t == 25 else 0)).timeout
			print("QA CHEAT after %d s: states %s at %s" % [t, gm.guests.map(func(x): return x.state), gm.guests.map(func(x): return Vector2(x.position.x, x.position.z).snapped(Vector2.ONE * .1))])
	if OS.get_environment("QA_CLOCK") != "":   # the clock runs with the notebook open (1.0 stays in 'play'), stops in the pause menu
		var n: Dictionary = GameState.n
		n["day"] = 20.0
		n["open"] = true
		n["time"] = 60.0
		NightClock.hold = -1.0
		var nb := get_tree().get_first_node_in_group("notebook")
		var t0: float = n.time
		if nb:
			nb.open_book()
		await get_tree().create_timer(3.0, true, false, true).timeout
		print("QA CLOCK notebook open %s: %.2f s of night in 3 real s, reads %s" % [nb != null and nb.open, float(n.time) - t0, NightClock.clock_text()])
		if nb:
			nb.close()
		GameState.ui_open = true   # as the pause menu does
		var t1: float = n.time
		await get_tree().create_timer(2.0, true, false, true).timeout
		print("QA CLOCK paused: %.2f s of night in 2 real s" % (float(n.time) - t1))
		GameState.ui_open = false
		NightClock.hold = hour
	if OS.get_environment("QA_DOOR") != "":   # a guest knocks, the keeper opens the door, the guest walks in through the doorway
		var gm: Guests = get_parent().find_children("*", "", true, false).filter(func(c): return c is Guests)[0]
		var fire: Node = get_tree().get_first_node_in_group("fire")
		fire.set_door(false)
		GameState.n["open"] = true
		NightClock.hold = 21.0
		var ch: Cheats = Cheats.new()
		get_tree().root.add_child(ch)
		await get_tree().process_frame
		ch._who.select(0)
		ch._press("spawn")
		var g: Guest = gm.guests[gm.guests.size() - 1]
		for i in 900:
			if g.state == "knocking":
				break
			await get_tree().create_timer(0.1).timeout
		print("QA DOOR knocking %s at %s door open %s" % [g.state == "knocking", g.position, GameState.n.doorOpen])
		var hinge: Node3D = fire._door_swing.hinge
		print("QA DOOR hinge at %s (inn %s)" % [hinge.global_position, inn.to_local(hinge.global_position)])
		var cam := Camera3D.new()
		cam.fov = 60
		get_parent().add_child(cam)
		cam.look_at_from_position(inn.to_global(Vector3(3.6, 1.6, 6.2)), inn.to_global(Vector3(2.0, 1.0, 3.2)))
		cam.make_current()
		var hud := get_tree().get_first_node_in_group("hud")
		if hud is CanvasItem:
			hud.visible = false
		await _snap("door_0_knock.png")
		ps_open_door(fire)
		print("QA DOOR after open: %s" % g.state)
		var last := g.position
		var maxjump := 0.0
		var shot := 0
		var t := 0.0
		while g.state == "arriving" and t < 40.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			var d := Vector2(g.position.x - last.x, g.position.z - last.z).length()
			if d > maxjump:
				maxjump = d
				print("QA DOOR step %.3f at %s t %.2f vis %s sit_a %s" % [d, g.position, t, g.visible, g.sit_a != null])
			if (shot == 0 and absf(g.position.z - 3.3) < 0.25) or (shot == 1 and g.position.z < 2.6):
				print("QA DOOR pass z %.2f x %.2f y %.3f hinge rot %.2f" % [g.position.z, g.position.x, g.position.y, hinge.rotation.y])
				await _snap("door_%d.png" % (shot + 1))
				shot += 1
			last = g.position
		print("QA DOOR end state %s after %.1f s, largest step per frame %.3f m" % [g.state, t, maxjump])
		await _snap("door_3_seated.png")
		g.say("Oh, it's lovely and warm in here. Thank you for letting me in!")   # the speech bubble in 1.0's Nunito
		var say := Visitors.Say.new()
		inn.add_child(say)
		say.position = g.position + Vector3(-0.9, 1.6, 0.6)
		say.say(["A polar bear huffs at the steps."])
		cam.look_at_from_position(inn.to_global(g.position + Vector3(0.4, 1.9, 2.4)), inn.to_global(g.position + Vector3(-0.3, 1.7, 0)))
		cam.make_current()
		await get_tree().create_timer(3.0).timeout
		await _snap("say_bubble.png")
		get_tree().quit()
		return
	if OS.get_environment("QA_SHOVEL") != "":   # the keeper digs the path with the real scoop: snow on the blade, the HOLD bar, the finish
		var ps: PorchSnow = inn.get_node("PorchSnow")
		var pl: Node3D = get_parent().get_node("Player")
		GameState.g["hasShovel"] = true
		GameState.n["sel"] = "shovel"
		GameState.n["handsFree"] = false
		pl.global_position = inn.to_global(Vector3(2.35, 0.05, 9.4))
		pl.rotation = Vector3(0, 0, 0)
		pl.cam.rotation.x = -0.75
		pl.cam.make_current()
		for f in 6:
			await get_tree().process_frame
		ps.start_scoop()
		var shots := {0.2: "shovel_load", 0.3: "shovel_lift", 0.5: "shovel_bar"}
		while not ps._scoop.is_empty():
			for k in shots.keys():
				if ps._scoop.t >= k:
					var lump := pl.hands.held.find_child("lump", true, false) as Node3D if pl.hands.held else null
					print("QA SHOVEL t %.2f lump %s scale %.2f bar want %s frac %.2f" % [ps._scoop.t, lump != null and lump.visible, lump.scale.x if lump else 0.0, ps.bar.want, ps.bar.frac])
					await _snap(shots[k] + ".png")
					shots.erase(k)
			await get_tree().process_frame
		var played0: int = Sfx.played.get("combop8", 0)
		var z := 5.5   # then clear the rest of the path through shovel_at (the scoop's own bite)
		while z < 11.2:
			for x in [2.0, 2.35, 2.7]:
				ps.shovel_at(Vector3(x, 0, z), 0.0)
			z += 0.45
		print("QA SHOVEL path %.2f clear, milestone %s, finish chime played %d, bar word '%s'" % [ps.clear_area.path, GameState.n.snowMs.path, Sfx.played.get("combop8", 0) - played0, ps.bar.word])
		await get_tree().create_timer(0.3).timeout
		await _snap("shovel_done.png")
		get_tree().quit()
		return
	if OS.get_environment("QA_DEER") != "":   # a real reindeer walks in, so its own hoof trail is in the views
		var vs := get_parent().get_children().filter(func(c): return c is Visitors)
		if not vs.is_empty():
			vs[0].porch.spawn("reindeer")
			for i in 600:
				if vs[0].porch.v != null and vs[0].porch.v.ph == "wait":
					break
				await get_tree().create_timer(0.1).timeout
			print("QA DEER hoof prints %d" % vs[0].prints.count_of("hoof"))
	var cam := Camera3D.new()
	cam.fov = 60   # same as the 1.0 render
	get_parent().add_child(cam)
	cam.current = true
	var views: Array = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("views.json")))   ## [[name, eye, at], ...] in inn coordinates, shared with the 1.0 render
	var hud := get_tree().get_first_node_in_group("hud")
	if hud is CanvasItem:
		hud.visible = false
	GameState.n["sel"] = ""
	var np := NpcPrints._inst
	if np:   # a short trail of each kind on the open east yard, as the 1.0 render stamps them
		var kinds := ["boot", "paw", "yeti", "hoof", "hop"]
		for ki in kinds.size():
			for j in 4:
				var w := inn.to_global(Vector3(4.0 + ki * 0.45 + (0.08 if j % 2 else -0.08), 0, 7.2 + j * 0.35))
				np.print_at(kinds[ki], w.x, w.z, inn.global_rotation.y, -1.0 if j % 2 else 1.0, 1.0)
	for v in views:
		var eye := inn.to_global(Vector3(v[1][0], v[1][1], v[1][2]))
		var tgt := inn.to_global(Vector3(v[2][0], v[2][1], v[2][2]))
		var pl: Node3D = get_parent().get_node("Player")
		if v.size() > 3:   # first person, holding v[3]: through the keeper's own eyes so the mittens show
			GameState.g["hasShovel"] = true
			GameState.n["wood"] = 3
			GameState.n["sel"] = v[3]
			for f in 3:
				await get_tree().process_frame
			pl.hands.select_slot(v[3])   # again: the hands switch to a newly added item (the shovel) on their next frame
			GameState.n["handsFree"] = false
			pl.global_position = eye - Vector3(0, pl.cam.position.y, 0)
			pl.rotation = Vector3(0, atan2(-(tgt.x - eye.x), -(tgt.z - eye.z)), 0)
			pl.cam.rotation.x = atan2(tgt.y - eye.y, Vector2(tgt.x - eye.x, tgt.z - eye.z).length())
			GameState.settings["fov"] = 60.0
			pl.cam.make_current()
		else:
			GameState.n["sel"] = ""
			cam.make_current()
		cam.look_at_from_position(eye, tgt)
		await get_tree().create_timer(0.5).timeout
		await _snap(v[0] + ".png")
		if v.size() > 3 and pl.hands.held:
			for a in pl.hands.held.find_children("arm*", "Node3D", true, false):
				var cp: Vector3 = pl.cam.global_transform.affine_inverse() * (a as Node3D).global_position
				var rel := _rel(a, pl.hands.held)
				print("QA HAND %s %s pos %s quat %s held at %s" % [v[3], a.name, rel.origin, rel.basis.get_rotation_quaternion(), pl.hands.held.transform])
			for n in pl.hands.held.find_children("*", "Node3D", true, false):
				var r2 := _rel(n, pl.hands.held)
				var mi := n as MeshInstance3D
				print("QA NODE %s %s %s pos %s quat %s" % [v[3], n.name, mi.mesh.resource_name if mi and mi.mesh else "", r2.origin, r2.basis.get_rotation_quaternion()])
	get_tree().quit()
