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
	for extra in ["Bonfire", "Sauna", "Potties", "Chopping", "Scope", "Model/Prop_barrelsauna", "Model/Prop_portapotty"]:
		var e := inn.get_node_or_null(extra)
		if e is Node3D:
			var gp: Vector3 = e.global_position
			print("QA GROUND %-16s (%.1f, %.1f) base %.3f ground %.3f gap %+.3f" % [extra, gp.x, gp.z, gp.y, _ground(gp, []), gp.y - _ground(gp, [])])
	var vis_l := get_parent().get_children().filter(func(c): return c is Visitors)
	if not vis_l.is_empty():   # the snowman and the supply crates: their lowest point against the ground under it
		GameState.g["crates"] = 3
		vis_l[0].place_crates()
		await get_tree().physics_frame
		var low_list: Array = vis_l[0].crates.duplicate()
		var sm := inn.find_child("Item_snowman", true, false)
		if sm:
			low_list.append(sm)
		for n in low_list:
			var lo := INF
			for m in (n as Node3D).find_children("*", "MeshInstance3D", true, false):
				var mi := m as MeshInstance3D
				var bb := mi.global_transform * mi.get_aabb()
				for k in 8:
					lo = minf(lo, bb.get_endpoint(k).y)
			var gp: Vector3 = n.global_position
			var gy := _ground(gp, [])
			print("QA LOW %-16s (%.2f, %.2f) lowest %.3f ground %.3f gap %+.3f" % [n.name, gp.x, gp.z, lo, gy, lo - gy])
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
	if OS.get_environment("QA_SCOPE") != "":   # sit at the telescope and stand, again and again, turning during the blends; then W must walk where you look
		var sc: Node = get_parent().find_children("*", "", true, false).filter(func(c): return c is Scope)[0]
		var pl: Node3D = get_parent().get_node("Player")
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		pl.cam.make_current()
		var worst := 0.0
		for round_i in 5:
			pl.global_position = inn.to_global(Scope.SEAT + Vector3(0.6 * (round_i % 2), 0.1, 1.0))
			pl.rotation.y = round_i * 1.3
			await get_tree().physics_frame
			sc._use(pl)
			for f in 20:   # look about while the view eases down to the eyepiece
				var mm := InputEventMouseMotion.new()
				mm.relative = Vector2(14, -3)
				Input.parse_input_event(mm)
				await get_tree().physics_frame
			await get_tree().create_timer(0.8).timeout
			sc._use(pl)   # stand
			for f in 20:
				var mm := InputEventMouseMotion.new()
				mm.relative = Vector2(-9, 2)
				Input.parse_input_event(mm)
				await get_tree().physics_frame
			await get_tree().create_timer(0.8).timeout
			var p0: Vector3 = pl.global_position
			Input.action_press("forward")
			await get_tree().create_timer(0.5).timeout
			Input.action_release("forward")
			var moved: Vector3 = pl.global_position - p0
			var look: Vector3 = -pl.cam.global_basis.z
			var ang := rad_to_deg(Vector2(moved.x, moved.z).angle_to(Vector2(look.x, look.z)))
			worst = maxf(worst, absf(ang))
			print("QA SCOPE round %d: moved %.2f m, %.1f deg off the view, cam local yaw %.3f" % [round_i, Vector2(moved.x, moved.z).length(), ang, pl.cam.rotation.y])
		print("QA SCOPE worst %.1f deg" % worst)
		get_tree().quit()
		return
	if OS.get_environment("QA_FROST") != "":   # freeze the panes, rub a band clear on the front one: cloth strokes while it moves
		var fr: Frost = inn.get_node("Frost") if inn.has_node("Frost") else inn.find_children("*", "", true, false).filter(func(c): return c is Frost)[0]
		fr.cheat()
		await get_tree().create_timer(0.5).timeout
		Sfx.played.clear()
		var keeper: Node3D = get_parent().get_node("Player")
		keeper.global_position = inn.to_global(Vector3(-1.7, 0.1, 2.2))
		for round_i in 2:
			var press := InputEventMouseButton.new()
			press.button_index = MOUSE_BUTTON_LEFT
			press.pressed = true
			Input.parse_input_event(press)
			fr.qa_hold = true   # _update_wipe ends the wipe when the button is up
			fr.start_wipe({"wi": 0, "u": 0.3, "v": 0.5 - round_i * 0.2, "mirror": false})
			for f in 40:
				fr._move(Vector2(9 if (f / 10) % 2 == 0 else -9, 0))
				await get_tree().process_frame
			await get_tree().create_timer(0.5).timeout
			var up := InputEventMouseButton.new()
			up.button_index = MOUSE_BUTTON_LEFT
			Input.parse_input_event(up)   # frost._input ends the wipe on this release
			fr.qa_hold = false
			await get_tree().process_frame
			print("QA FROST round %d released: squeaks %d, scribbles %d, front level %.2f" % [round_i, int(Sfx.played.get("squeak", 0)), int(Sfx.played.get("scribble", 0)), fr.panes[0].level])
	if OS.get_environment("QA_FACES") != "":   # "who:seat:act,...": seat people (a special's or resident's key, else a traveler), set
		# each going (sleep, talk, convo, sit), wait QA_WAIT s, then photograph each face close and the body from further back
		var gm: Guests = get_parent().find_children("*", "", true, false).filter(func(c): return c is Guests)[0]
		if not GameState.g.has("up"):
			GameState.g["up"] = {}
		GameState.g.up["cot"] = 1
		gm.clear_guests()
		var hud := get_tree().get_first_node_in_group("hud")
		if hud is CanvasItem:
			hud.visible = false
		var people := []
		for spec in OS.get_environment("QA_FACES").split(","):
			var p := spec.split(":")
			var sp: Array = (load("res://data/story_data.gd") as GDScript).get("SPECIALS").filter(func(o): return o.key == p[0])
			var un: Array = (load("res://data/quests_data.gd") as GDScript).get("UNIQUES").filter(func(o): return o.key == p[0])
			var d: Dictionary = gm.story.special_guest(sp[0]) if not sp.is_empty() else (gm.unique_guest(un[0]) if not un.is_empty() else gm.generic_guest())
			var g := gm.add_guest(d, int(p[1]))
			var s: Dictionary = gm.seat(g.seat)
			g.visible = true
			g.position = Vector3(s.p.x, 0.02, s.p.z)
			g.rotation.y = s.ry
			g.pose_sit(true, s.h)
			g.state = "sitting"
			people.append([g, p[0], p[2]])
		await get_tree().create_timer(0.5).timeout
		for e in people:
			var g: Guest = e[0]
			if e[2] == "sleep":
				g.state = "fed"
				g.go_to_sleep()
			elif e[2] == "talk":
				g.say("Oh, the snow tonight! I walked all the way up from the valley and my boots are full of it.", 30.0)
			elif (load("res://data/guests_data.gd") as GDScript).get("EXPR").has(e[2]):   # a mood held for the shot (curious puts a hand under the chin)
				g.face.emote(e[2], 60.0)
			elif e[2] == "arrive":   # the real way in: from the door with their bag, sit, then the conversation after QA_WAIT
				g.position = Vector3(2.0, 0, 2.2)
				g.attach_carry()
				g.arrive_knocking(0)
			elif e[2] == "convo":
				gm.convo.start(g, ["(happy) I can't knit blankets for everyone. But you can. Would you keep an eye out for me?", "(curious) It would mean a great deal to the valley, truly it would."])
		var wait := float(OS.get_environment("QA_WAIT")) if OS.get_environment("QA_WAIT") != "" else 4.0
		var cam := Camera3D.new()
		cam.fov = 40
		get_parent().add_child(cam)
		cam.make_current()
		var shots := 0
		var tw := 0.0
		while tw < wait:   # early frames too, for how a doze begins
			await get_tree().create_timer(0.5).timeout
			tw += 0.5
			if OS.get_environment("QA_EARLY") != "" and tw <= 2.0:
				for e in people:
					var g: Guest = e[0]
					if g.lying:
						cam.look_at_from_position(g.head.global_position + g.global_basis.z.normalized() * 1.6 + Vector3(0, 0.4, 0), g.head.global_position - Vector3(0, 0.3, 0))
					else:
						cam.look_at_from_position(g.head.global_position + g.global_basis.z.normalized() * 1.1 + g.global_basis.x.normalized() * 0.5 - Vector3(0, 0.2, 0), g.head.global_position - Vector3(0, 0.5, 0))
					await _snap("%s_%s_t%.1f.png" % [e[1], e[2], tw])
		if OS.get_environment("QA_CARD") != "":   # stand the keeper in front of the first guest with the HUD on: their wish card
			var g0: Guest = people[0][0]
			if g0.needs.is_empty():
				g0.needs = {"food": {"t": 50.0, "max": 60.0, "done": false, "failed": false}, "cold": {"t": 12.0, "max": 60.0, "done": false, "failed": false}, "cocoa": {"t": 0.0, "max": 60.0, "done": true, "failed": false}}
			print("QA CARD needs %s" % [g0.needs])
			if hud is CanvasItem:
				hud.visible = true
			var pl: Node3D = get_parent().get_node("Player")
			var hp: Vector3 = g0.head.global_position - Vector3(0, 0.2, 0)
			var eye := hp + g0.global_basis.z.normalized() * 1.4 + Vector3(0, 0.45, 0)
			pl.global_position = eye - Vector3(0, pl.cam.position.y, 0)
			pl.rotation = Vector3(0, atan2(-(hp.x - eye.x), -(hp.z - eye.z)), 0)
			pl.cam.rotation.x = atan2(hp.y - eye.y, Vector2(hp.x - eye.x, hp.z - eye.z).length())
			pl.cam.make_current()
			await get_tree().create_timer(1.0).timeout
			print("QA CARD target %s" % [pl.get("_target")])
			await _snap("card.png")
		for e in people:
			if e[2] == "arrive":
				gm.convo.start(e[0], ["(happy) I can't knit blankets for everyone. But you can.", "(curious) It would mean a great deal."])
				await get_tree().create_timer(1.5).timeout
		for e in people:
			var g: Guest = e[0]
			var hp: Vector3 = g.head.global_position
			var tag := "%s_%s_%d" % [e[1], e[2], shots]
			shots += 1
			print("QA FACES %s state %s anim '%s' lap %s shawl %s hearth %s knock %.2f hands %s" % [tag, g.state, g.anim, g.lap, g.shawl, g.hearth, g.knock_anim, g.face.hands])
			if g.lying:
				cam.look_at_from_position(hp + Vector3(0.35, 0.75, 0.15), hp)
				await _snap(tag + "_face.png")
				cam.look_at_from_position(hp + Vector3(1.1, 1.3, 0.9), hp + Vector3(0, -0.2, 0.7))
				await _snap(tag + "_body.png")
			else:
				var fwd: Vector3 = g.global_basis.z.normalized()
				cam.look_at_from_position(hp + fwd * 0.75 + Vector3(0, 0.05, 0), hp)
				await _snap(tag + "_face.png")
				cam.look_at_from_position(hp + fwd * 2.0 + Vector3(0, 0.3, 0), hp - Vector3(0, 0.55, 0))
				await _snap(tag + "_body.png")
				if not g.lying:
					cam.look_at_from_position(hp + g.global_basis.z.normalized() * 1.1 + g.global_basis.x.normalized() * 0.5 - Vector3(0, 0.2, 0), hp - Vector3(0, 0.5, 0))
					await _snap(tag + "_arms.png")
					cam.look_at_from_position(hp - g.global_basis.x.normalized() * 1.3 + g.global_basis.z.normalized() * 0.3 - Vector3(0, 0.4, 0), hp - Vector3(0, 0.5, 0))
					await _snap(tag + "_side.png")
		get_tree().quit()
		return
	if OS.get_environment("QA_SIGN") != "":   # look at the door sign from indoors (no prompt, E does nothing), then from the porch
		var pl: Node3D = get_parent().get_node("Player")
		GameState.n["open"] = false
		for side in [["inside", Vector3(2.0, 0.1, 2.2), 0.0], ["porch", Vector3(2.0, 0.1, 4.6), PI]]:
			pl.global_position = inn.to_global(side[1])
			pl.rotation = Vector3(0, side[2], 0)   # rotation 0 looks along -z; PI along +z... aim at the sign
			var to: Vector3 = (inn.find_child("OpenSign", true, false) as Node3D).global_position - pl.cam.global_position   # aim at the board, not the doorway
			pl.rotation.y = atan2(-to.x, -to.z)
			pl.cam.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
			await get_tree().physics_frame
			await get_tree().physics_frame
			pl._pick_target()
			var tgt: Node = pl._target
			var lab: String = tgt.label.call() if tgt else ""
			if tgt and side[0] == "porch":   # E indoors would open the door and swing the sign away
				tgt.interact(pl)
			for n in get_tree().get_nodes_in_group("interactables").filter(func(n): return n is Usable and n.global_position.distance_to(pl.global_position) < 3.0 and n.label.is_valid() and n.label.call() != ""):
				var rel: Vector3 = n.pick_point() - pl.cam.global_position
				var fw: Vector3 = -pl.cam.global_basis.z
				print("QA SIGN cand %s at %s off %.3f reach %.3f dist %.2f" % [n.label.call(), inn.to_local(n.pick_point()), (rel - fw * rel.dot(fw)).length(), n.pick_reach(rel.dot(fw)), n.global_position.distance_to(pl.global_position)])
			print("QA SIGN %s: prompt '%s', open after E %s" % [side[0], lab, GameState.n.get("open")])
		get_tree().quit()
		return
	if OS.get_environment("QA_SELF") != "":   # the keeper's own body: walk the open yard looking down, then a look from beside
		var pl: Node3D = get_parent().get_node("Player")
		var hud_n := get_tree().get_first_node_in_group("hud")
		if hud_n is CanvasItem:
			hud_n.visible = false
		GameState.n["handsFree"] = true
		pl.global_position = inn.to_global(Vector3(-2.2, 0.3, 7.6))
		pl.rotation.y = inn.global_rotation.y - PI / 2.0   # facing +x along the yard
		pl.cam.rotation.x = -1.25
		await get_tree().create_timer(0.6).timeout
		var bd: Node3D = pl.body
		var vis_m: Array = bd.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.is_visible_in_tree())
		for m in vis_m:
			var mm: MeshInstance3D = m
			if mm.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and mm.global_position.y - pl.global_position.y > 1.0:
				print("QA SELF high mesh %s parent %s y %.2f" % [mm.name, mm.get_parent().name, mm.global_position.y - pl.global_position.y])
		print("QA SELF body visible %s in tree %s, %d meshes shown, at %s, player %s" % [bd.visible, bd.is_visible_in_tree(), vis_m.size(), bd.global_position, pl.global_position])
		Input.action_press("forward")
		for k in 4:   # looking down further and further while walking: the boots show, the tops of the legs never do
			pl.cam.rotation.x = [-0.7, -1.0, -1.3, -1.3][k]
			await get_tree().create_timer(0.37).timeout
			await _snap("self_down_%d.png" % k)
		Input.action_release("forward")   # walking sideways, facing ahead: the legs turn with the walk, their tops still hidden
		Input.action_press("left")
		for pt in [-0.6, -0.9, -1.3]:
			pl.cam.rotation.x = pt
			for k in 3:
				await get_tree().create_timer(0.13).timeout
				await _snap("self_strafe_%d_%d.png" % [roundi(-pt * 100), k])
		Input.action_release("left")
		Input.action_press("forward")
		pl.cam.rotation.x = -0.45
		await get_tree().create_timer(0.3).timeout
		await _snap("self_ahead.png")
		GameState.g["hasRod"] = true   # holding a tool: it stays out in front looking a little down, tucks away looking steeply down
		GameState.g["hasShovel"] = true
		GameState.n["handsFree"] = false
		for tool in ["rod", "shovel"]:
			GameState.n["sel"] = tool
			for pt in [-0.2, -0.6, -0.9, -1.25]:
				pl.cam.rotation.x = pt
				await get_tree().create_timer(0.8).timeout
				await _snap("self_%s_%d.png" % [tool, roundi(-pt * 100)])
		GameState.n["handsFree"] = true
		pl.body.qa_whole = true
		var cam := Camera3D.new()   # stop and look at the keeper from the side, with the prints behind
		get_parent().add_child(cam)
		await get_tree().create_timer(0.9).timeout
		var at: Vector3 = pl.global_position + Vector3(0, 0.8, 0)
		var side_v: Vector3 = pl.global_basis.x
		cam.look_at_from_position(at + side_v * 2.6 + Vector3(0, 0.4, 0) - pl.global_basis.z * 0.6, at)
		cam.make_current()
		await _snap("self_side_walk.png")
		Input.action_release("forward")
		await get_tree().create_timer(0.8).timeout
		cam.look_at_from_position(at + side_v * 2.4 + Vector3(0, 1.4, 0) + pl.global_basis.z * 1.8, at - Vector3(0, 0.6, 0) + pl.global_basis.z * 1.2)
		await _snap("self_prints.png")
		print("QA SELF prints placed %s at %s" % [str(get_parent().find_children("*", "KeeperPrints", true, false).map(func(k): return k.placed)), inn.to_local(pl.global_position)])
		get_tree().quit()
		return
	if OS.get_environment("QA_GATE") != "":   # walk out through the gate and back twice: it opens as the keeper comes, shuts behind
		var fence: YardFence = inn.get_node("YardFence")
		var pl: Node3D = get_parent().get_node("Player")
		Sfx.played.clear()
		for trip in 2:
			for k in 24:   # 6 m in 6 s, along the gate's middle
				var z := lerpf(8.2, 14.2, k / 23.0) if trip == 0 else lerpf(14.2, 8.2, k / 23.0)
				pl.global_position = inn.to_global(Vector3(2.46, 0.3, z))
				await get_tree().create_timer(0.25).timeout
				if k % 4 == 0:
					print("QA GATE trip %d z %.1f open %.2f" % [trip, z, fence.open])
			await get_tree().create_timer(2.5).timeout
			print("QA GATE trip %d after: open %.2f, clacks %d" % [trip, fence.open, int(Sfx.played.get("thock", 0))])
		get_tree().quit()
		return
	if OS.get_environment("QA_DECOR") != "":   # decorate for the views, "cat=id,...", e.g. curt=plaid
		var kv := OS.get_environment("QA_DECOR").split("=")
		for dn in get_tree().root.find_children("*", "", true, false):
			if dn is Decor:
				dn.apply({"cat": kv[0], "id": kv[1]})
	if OS.get_environment("QA_INBOX") != "":   # every shown mesh whose bounds reach into an inn box "x0,y0,z0,x1,y1,z1": what could cast a shadow there
		var b := OS.get_environment("QA_INBOX").split(",")
		var box := AABB(Vector3(float(b[0]), float(b[1]), float(b[2])), Vector3(float(b[3]) - float(b[0]), float(b[4]) - float(b[1]), float(b[5]) - float(b[2])))
		for mi in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
			var m := mi as GeometryInstance3D
			if not m.is_visible_in_tree() or m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				continue
			var wb: AABB = inn.global_transform.affine_inverse() * m.global_transform * m.get_aabb()
			if wb.intersects(box):
				print("QA INBOX %s %s" % [m.get_path(), wb])
	if OS.get_environment("QA_FIND") != "":   # every node matching a name pattern: path, shown or not, where
		for fnode in get_tree().root.find_children(OS.get_environment("QA_FIND"), "", true, false):
			print("QA FIND %s shown %s at %s" % [fnode.get_path(), fnode.is_visible_in_tree() if fnode is Node3D else "-", inn.to_local(fnode.global_position) if fnode is Node3D else "-"])
	for hn in OS.get_environment("QA_HIDE").split(",", false):   # hide named nodes, to see what is under them
		var hnode := inn.find_child(hn, true, false) as Node3D
		if hnode:
			hnode.visible = false
	if OS.get_environment("QA_NOSHADOW") != "":   # that light's shadows off, to tell a shadow from a dark material
		(inn.find_child(OS.get_environment("QA_NOSHADOW"), true, false) as Light3D).shadow_enabled = false
	if OS.get_environment("QA_MESHES") != "":   # each mesh under a node: its layers, mirroring and mean world normal (which way it faces)
		for mi in inn.find_child(OS.get_environment("QA_MESHES"), true, false).find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			var nsum := Vector3.ZERO
			var arr: Array = m.mesh.surface_get_arrays(0)
			for nv in (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array):
				nsum += nv
			print("QA MESH %s layers %d det %.2f normal %s mat %s" % [m.name, m.layers, m.global_basis.determinant(), (m.global_basis * nsum).normalized(), m.get_active_material(0).resource_name if m.get_active_material(0) else "-"])
	if OS.get_environment("QA_LIGHTS") != "":   # every light within 3 m of an inn point "x,y,z": what lights a spot
		var p := OS.get_environment("QA_LIGHTS").split(",")
		var at: Vector3 = inn.to_global(Vector3(float(p[0]), float(p[1]), float(p[2])))
		for l in get_tree().root.find_children("*", "Light3D", true, false):
			if l is DirectionalLight3D or (l as Node3D).global_position.distance_to(at) > 3.0:
				continue
			print("QA LIGHT %s %s at %s energy %.2f range %.1f shadow %s visible %s" % [l.get_path(), l.get_class(), inn.to_local(l.global_position), l.light_energy, l.get("omni_range") if l is OmniLight3D else l.get("spot_range"), l.shadow_enabled, l.is_visible_in_tree()])
	if OS.get_environment("QA_NORING") != "" and SnowTrails.inst:   # the yard without the dented ring, to compare its shading
		SnowTrails.inst.set_process(false)
		SnowTrails.inst.ring.visible = false
		RenderingServer.global_shader_parameter_set("snow_ring", Vector4.ZERO)
	if OS.get_environment("QA_FIRE") != "":   # the hearth at this level (0: out), to see what its light reaches
		get_tree().get_first_node_in_group("fire").set_fire(float(OS.get_environment("QA_FIRE")))
	if OS.get_environment("QA_OPEN") != "":   # the front door open for the views (the floor seen from the porch)
		get_tree().get_first_node_in_group("fire").set_door(true)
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
		var shots := {0.2: "shovel_load", 0.3: "shovel_lift", 0.5: "shovel_bar", 0.6: "shovel_throw"}
		while not ps._scoop.is_empty():
			for k in shots.keys():
				if not ps._scoop.is_empty() and ps._scoop.t >= k:
					var lump := pl.hands.held.find_child("lump", true, false) as Node3D if pl.hands.held else null
					print("QA SHOVEL t %.2f lump %s scale %.2f bar want %s frac %.2f" % [ps._scoop.t, lump != null and lump.visible, lump.scale.x if lump else 0.0, ps.bar.want, ps.bar.frac])
					await _snap(shots[k] + ".png")
					shots.erase(k)
			await get_tree().process_frame
		await get_tree().create_timer(0.8).timeout
		var eye := Camera3D.new()   # a free camera for the cut, the banks and the ALL CLEAR shimmer
		inn.add_child(eye)
		pl.hands.set_shown(false)
		ps.carve(2.35, 6.4, 0.0)   # one clean bite in fresh snow: its wall and lip, low and close
		await get_tree().create_timer(0.4).timeout
		eye.look_at_from_position(inn.to_global(Vector3(1.55, 0.55, 5.6)), inn.to_global(Vector3(2.35, 0.05, 6.4)))
		eye.make_current()
		await _snap("shovel_edge.png")
		var played0: int = Sfx.played.get("combop8", 0)
		var z := 5.5   # then clear the rest of the path through shovel_at (the scoop's own bite), each shovelful onto a bank
		var side := 0.0
		while z < 11.2:
			for x in [2.0, 2.35, 2.7]:
				ps.shovel_at(Vector3(x, 0, z), side)
				ps.deposit(ps.bank_target(Vector3(x, 0, z), side).x, ps.bank_target(Vector3(x, 0, z), side).z, ps._last_moved * 0.0045)
				side = PI - side
			z += 0.45
		var px := -2.3
		while px < 4.5:
			for pz in [3.8, 4.35, 4.9]:
				ps.shovel_at(Vector3(px, 0, pz), 0.0)
				var bt: Vector3 = ps.bank_target(Vector3(px, 0, pz), 0.0)
				ps.deposit(bt.x, bt.z, ps._last_moved * 0.0045)
			px += 0.4
		pl.hands.set_shown(false)
		for n3 in get_parent().find_children("*", "Node3D", true, false):   # props standing where a bank piles up
			var q: Vector3 = inn.to_local((n3 as Node3D).global_position)
			for k in ps.banks:
				var b: Dictionary = ps.banks[k]
				if q.x > b.x0 and q.x < b.x1 and q.z > b.z0 and q.z < b.z1 and not ps.is_ancestor_of(n3) and n3.get_child_count() > 0 and q.y < 1.5:
					print("QA BANK PROP %s in %s at (%.2f, %.2f, %.2f)" % [n3.get_path(), k, q.x, q.y, q.z])
		for k in ps.banks:
			var b: Dictionary = ps.banks[k]
			var mx := 0.0
			for v in b.acc:
				mx = maxf(mx, v)
			var mid := inn.to_global(Vector3((b.x0 + b.x1) / 2.0, 0, (b.z0 + b.z1) / 2.0))
			print("QA BANK %s max acc %.3f shown %.3f visible %s ground %.3f (inn y %.3f)" % [k, mx, ps.bank_h((b.x0 + b.x1) / 2.0, (b.z0 + b.z1) / 2.0), b.mi.visible, _ground(mid, []), inn.global_position.y])
		eye.look_at_from_position(inn.to_global(Vector3(5.5, 2.2, 12.5)), inn.to_global(Vector3(2.3, 0.0, 6.5)))
		await get_tree().create_timer(0.7).timeout
		print("QA SHOVEL all clear %s, shimmer at %.2f" % [GameState.n.get("snowClear", false), ps._sweep])
		await _snap("shovel_allclear.png")
		await get_tree().create_timer(2.5).timeout
		await _snap("shovel_banks.png")
		eye.look_at_from_position(inn.to_global(Vector3(4.3, 0.7, 9.8)), inn.to_global(Vector3(3.2, 0.05, 8.0)))
		await _snap("shovel_bank_close.png")
		eye.look_at_from_position(inn.to_global(Vector3(0.1, 1.0, 7.6)), inn.to_global(Vector3(1.5, 0.1, 5.9)))
		await _snap("shovel_bank_block.png")
		pl.global_position = inn.to_global(Vector3(2.35, 0.05, 8.5))   # a shovelful in the air, seen from the side
		pl.rotation = Vector3(0, PI, 0)
		await get_tree().process_frame
		ps._throw(Vector3(2.35, 0, 7.5), pl, 40.0)
		eye.look_at_from_position(inn.to_global(Vector3(4.0, 1.2, 6.6)), inn.to_global(Vector3(1.9, 0.6, 8.3)))
		await get_tree().create_timer(0.16).timeout
		for c in ps._clumps:
			var cn: Node3D = c.node
			print("QA CLUMP at %s scale %.2f visible %s meshes %d T %.2f" % [inn.to_local(cn.global_position), cn.scale.x, cn.is_visible_in_tree(), cn.find_children("*", "MeshInstance3D", true, false).size(), c.T])
		await _snap("shovel_throw_side.png")
		pl.cam.make_current()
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
		if OS.get_environment("QA_TRAIL") != "":   # a keeper's walk curving over the open west yard, and a bear's beside it (SnowTrails)
			for j in 9:
				var t := j / 8.0
				var c := Vector3(-6.0 + t * 4.5, 0, 10.5 - sin(t * PI) * 1.2)
				var yaw := inn.global_rotation.y - PI / 2.0 + cos(t * PI) * 0.5
				var side := -1.0 if j % 2 else 1.0
				var w := inn.to_global(c + Vector3(0, 0, 0.1 * side))
				np.print_at("boot", w.x, w.z, yaw, side, 1.0)
				var b := inn.to_global(c + Vector3(0.3, 0, 1.1 + 0.14 * side))
				np.print_at("paw", b.x, b.z, yaw, side, 1.0)
			var pv := get_parent().get_node("Inn/PorchSnow")   # a walk up the shovelable path, its snow deep enough to hold prints
			for c in pv.cells:
				pv.set_cell_level(c, 1.0)
			for j in 10:
				var side := -1.0 if j % 2 else 1.0
				var w := inn.to_global(Vector3(2.35 + 0.1 * side, 0, 10.4 - j * 0.45))
				np.print_at("boot", w.x, w.z, inn.global_rotation.y, side, 1.0)
			pv.carve(2.6, 8.4, PI / 2.0)   # one shovel bite across the trail: it takes the part of each print it lifts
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
