extends Node
## Dev helper: `godot --path godot -- --inn --perf-walk` walks the keeper in a few directions and prints, per run, how far
## the path strayed from straight ahead (degrees) and the slowest frames, so drift and hitches show up as numbers.
## Also counts the static colliders. Added by mountain_inn.gd.

const RUNS := [
	["yard north", Vector3(-4, 0.2, 11), PI, 5.0],      # open snow, facing -Z... back at the inn? faces +Z when rotation.y = PI
	["yard east", Vector3(-10, 0.2, 12), -PI / 2.0, 5.0],
	["porch into wall", Vector3(0.9, 0.2, 8.0), 0.0, 3.0],
	["path to door", Vector3(2.35, 0.2, 11.0), 0.0, 2.5],
	["inside", Vector3(1.5, 0.2, 2.2), PI, 1.5],
	["pines", Vector3(10, 0.2, 5), -PI / 2.0, 4.0],
]


## Fixed viewpoints for `--perf-spots`: [name, position, yaw, pitch, night hour override or -1, storm cloud or -1]
const SPOTS := [
	["indoors hearth", Vector3(1.5, 0.2, 2.2), PI, 0.0, -1.0, -1.0],
	["indoors table", Vector3(-1.0, 0.2, 1.0), PI * 0.5, 0.0, -1.0, -1.0],
	["porch", Vector3(0.9, 0.2, 5.0), 0.0, 0.0, -1.0, -1.0],
	["yard", Vector3(-4.0, 0.2, 11.0), 0.6, 0.0, -1.0, -1.0],
	["yard looking at woods", Vector3(0.0, 0.2, 12.0), 0.0, 0.0, -1.0, -1.0],
	["night snow indoors", Vector3(1.5, 0.2, 2.2), PI, 0.0, 24.0, 1.0],
	["night snow yard", Vector3(-4.0, 0.2, 11.0), 0.6, 0.0, 24.0, 1.0],
]


## Windowed only (headless draws nothing): vsync off, 600 frames per spot after a settle, prints mean/p95/worst frame ms,
## draw calls, objects and primitives, one `PERF spot` line each.
func _spots() -> void:
	while GameState.get_children().any(func(c): return c is LoadingScreen):   # `--title --check --perf-spots`: the way a player starts
		await get_tree().create_timer(3.0).timeout
	while get_tree().current_scene.get_node("World")._resident == null:   # the town still loading in and merging (StaticBatch)
		await get_tree().create_timer(1.0).timeout
	Engine.time_scale = 1.0   # the title's check runs at 4x: everything on a timer came four times as often
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(OS.get_environment("QA_FPS"))   # QA_FPS=120: does it hold a steady 120?
	var p: CharacterBody3D = get_tree().get_first_node_in_group("player")
	if "--perf-census" in OS.get_cmdline_user_args():   # it reads every mesh back from the graphics card: minutes, with the town in
		_census()
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for sp in SPOTS + [SPOTS[0]]:   # the first spot again at the end: was it the view, or the world still settling?
		if "--qa-presets" in OS.get_cmdline_user_args() and sp[0] not in ["indoors hearth", "yard looking at woods", "night snow yard"]:
			continue
		NightClock.hold = sp[4]
		NightSky.cloud_hold = sp[5]
		p.global_position = sp[1]
		p.rotation.y = sp[2]
		p.velocity = Vector3.ZERO
		await get_tree().create_timer(2.0).timeout
		if "--qa-presets" in OS.get_cmdline_user_args():
			await presets(get_tree(), sp[0])
			continue
		var ts: Array = []
		var calls := 0
		var gpu := 0.0
		var cpu := 0.0
		var last := Time.get_ticks_usec()
		RenderingServer.viewport_set_measure_render_time(vp, false)
		for i in 600:   # timed alone: with a render thread, asking the renderer anything makes the frame wait for it
			await RenderingServer.frame_pre_draw   # as the frame goes to the renderer; `process_frame` comes after the physics tick, late every other frame
			var now := Time.get_ticks_usec()
			if i > 0:
				ts.append((now - last) / 1000.0)
			last = now
		RenderingServer.viewport_set_measure_render_time(vp, true)
		for i in 120:
			await RenderingServer.frame_post_draw
			calls += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		print("PERF spot %-24s %s | draw calls %d objects %d primitives %d | physics %.2f ms process %.2f ms | render cpu %.2f gpu %.2f" % [
			sp[0], spread(ts), calls / 120,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			cpu / 120, gpu / 120])
	NightClock.hold = -1.0
	NightSky.cloud_hold = -1.0
	get_tree().quit(0)


## The Quality presets by turns at one viewpoint: median frame and GPU ms of each. `--inn --perf-spots --qa-presets` (three spots) and
## `--inn --qa-town x --perf-town --qa-presets`; add `--gpu-index 1` before the `--` for a weaker graphics chip, if the PC has one.
static func presets(tr: SceneTree, where: String) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vp := tr.root.get_viewport_rid()
	tr.root.disable_3d = false
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var res := {}
	for round in 2:
		for q in ["High", "Med", "Low"]:
			GameState.settings["gfx"] = {"High": 2, "Med": 1, "Low": 0}[q]
			Quality.follow_preset()
			Quality.apply(tr)
			await tr.create_timer(1.5).timeout
			var r: Array = res.get_or_add(q, [[], [], [], []])
			var until := Time.get_ticks_msec() + 2500
			while Time.get_ticks_msec() < until:
				var last := Time.get_ticks_usec()
				await RenderingServer.frame_post_draw
				r[0].append((Time.get_ticks_usec() - last) / 1000.0)
				r[1].append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
				r[2].append(RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu())
				r[3].append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			if round == 0 and OS.get_environment("QA_PRESET_PICS"):   # a folder: a picture of each
				tr.root.get_texture().get_image().save_png(OS.get_environment("QA_PRESET_PICS").path_join("%s_%s.png" % [where.replace(" ", "_"), q]))
	for q in res:
		for a in res[q]:
			a.sort()
		var m: Array = res[q].map(func(a): return a[a.size() / 2])
		print("PRESET %-22s %-5s frame %.2f ms (%.0f fps) p95 %.2f | gpu %.2f | render cpu %.2f | draws %d | %s" % [where, q, m[0], 1000.0 / m[0], res[q][0][int(res[q][0].size() * 0.95)], m[1], m[2], m[3], tr.root.size])


## How steady a run of frame times (ms) was. 120 fps is 8.3 ms.
static func spread(ts: Array) -> String:
	var s := ts.duplicate()
	s.sort()
	return "mean %.2f ms median %.2f p95 %.2f worst %.2f, over 8.3 ms %d%%, over 9.5 ms %.1f%%, p99 %.2f, over 16.7 ms %d" % [s.reduce(func(a, b): return a + b) / s.size(), s[s.size() / 2],
		s[int(s.size() * 0.95)], s[-1], 100 * s.filter(func(t): return t > 8.33).size() / s.size(), 100.0 * s.filter(func(t): return t > 9.5).size() / s.size(), s[int(s.size() * 0.99)], s.filter(func(t): return t > 16.7).size()]


## Engine features switched off and on by turns: the median GPU and frame ms with and without each (QA_PERF_ONLY=a,b: just those). `--perf-ablate` at the inn's
## yard; qa_town.gd's `--perf-town --perf-ablate` calls it on Main Street.
static func ablate(tr: SceneTree) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(OS.get_environment("QA_FPS"))   # QA_FPS=120: does it hold a steady 120?
	var root := tr.root
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	root.disable_3d = false
	var env := root.get_world_3d().environment
	if env == null:
		env = (tr.root.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	var suns := tr.root.find_children("*", "DirectionalLight3D", true, false).filter(func(l): return l.shadow_enabled)
	var omnis := tr.root.find_children("*", "Light3D", true, false).filter(func(l): return l.shadow_enabled and not l is DirectionalLight3D)
	var parts := tr.root.find_children("*", "GPUParticles3D", true, false).filter(func(l): return l.visible)
	var subs := tr.root.find_children("*", "SubViewport", true, false)
	for v in subs:
		print("PERF subviewport %s %s mode %d" % [v.get_path(), v.size, v.render_target_update_mode])
	var modes := subs.map(func(v): return v.render_target_update_mode)
	for l: Light3D in omnis:
		print("PERF shadow lamp %s seen %s, %.0f m off, energy %.2f, fades past %.0f" % [l.get_path(), l.is_visible_in_tree(), l.global_position.distance_to(root.get_camera_3d().global_position),
			l.light_energy, l.distance_fade_begin + l.distance_fade_length if l.distance_fade_enabled else INF])
	var steps := {
		"interpolation": func(on): tr.physics_interpolation = on,
		"occlusion": func(on): root.use_occlusion_culling = on,
		"sun shadow": func(on): suns.map(func(l): l.shadow_enabled = on),
		"lamp shadows": func(on): omnis.map(func(l): l.shadow_enabled = on),
		"particles": func(on): parts.map(func(l): l.visible = on),
		"subviewports": func(on): range(subs.size()).map(func(i): subs[i].render_target_update_mode = modes[i] if on else SubViewport.UPDATE_DISABLED),
		"sdfgi": func(on): env.sdfgi_enabled = on,
		"ssao": func(on): env.ssao_enabled = on,
		"ssil": func(on): env.ssil_enabled = on,
		"ssr": func(on): env.ssr_enabled = on,
		"fog": func(on): env.volumetric_fog_enabled = on,
		"msaa": func(on): root.msaa_3d = Viewport.MSAA_4X if on else Viewport.MSAA_DISABLED,
		"3d": func(on): root.disable_3d = not on,
		"physics": func(on): Engine.physics_ticks_per_second = 60 if on else 1,
	}
	var flat := StandardMaterial3D.new()
	var by_shader := {}   # shader file -> the materials' owners
	for g in tr.root.find_children("*", "GeometryInstance3D", true, false):
		var ms := []
		if g is MeshInstance3D and g.mesh:
			ms = range(g.mesh.get_surface_count()).map(func(i): return g.get_active_material(i))
		elif g is MultiMeshInstance3D and g.multimesh and g.multimesh.mesh:
			ms = [g.material_override] if g.material_override else range(g.multimesh.mesh.get_surface_count()).map(func(i): return g.multimesh.mesh.surface_get_material(i))
		for m in ms:
			if m is ShaderMaterial and m.shader and m.shader.resource_path:
				by_shader.get_or_add(m.shader.resource_path.get_file(), {})[m] = m.shader
	var soft := func(q): RenderingServer.directional_soft_shadow_filter_set_quality(q)
	steps["sun filter very low"] = func(on): soft.call(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if on else RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	steps["cascade blend"] = func(on): suns.map(func(l): l.directional_shadow_blend_splits = on)
	steps["sun filter low"] = func(on): soft.call(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if on else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	steps["lamp filter low"] = func(on): RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if on else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	var plain := Shader.new()
	plain.code = "shader_type spatial;\nvoid fragment() { ALBEDO = vec3(0.5); }"
	for sh in by_shader:
		steps["shader " + sh] = func(on): by_shader[sh].keys().map(func(m): m.shader = by_shader[sh][m] if on else plain)
	steps["ssao high, half size"] = func(on): RenderingServer.environment_set_ssao_quality(4 if on else 3, not on, 0.5, 2, 50.0, 300.0)
	steps["ssil low"] = func(on): RenderingServer.environment_set_ssil_quality(2 if on else 1, true, 0.5, 4, 50.0, 300.0)
	steps["gi half res"] = func(on): RenderingServer.gi_set_use_half_resolution(not on)
	steps["lod 2"] = func(on): root.mesh_lod_threshold = 1.0 if on else 2.0
	steps["rim"] = func(on): tr.root.find_children("*", "CanvasGroup", true, false).map(func(g): g.visible = on)
	steps["sun map 2048"] = func(on): RenderingServer.directional_shadow_atlas_set_size(4096 if on else 2048, true)   # 4096 is what High has (quality.gd)
	steps["msaa 2x"] = func(on): root.msaa_3d = Viewport.MSAA_4X if on else Viewport.MSAA_2X
	steps["smaa"] = func(on): root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if on else Viewport.SCREEN_SPACE_AA_DISABLED
	steps["scale 0.85"] = func(on):
		root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if on else Viewport.SCALING_3D_MODE_FSR
		root.scaling_3d_scale = 1.0 if on else 0.85
	var was := root.scaling_3d_scale
	steps["scale 0.5"] = func(on): root.scaling_3d_scale = was if on else 0.5
	steps["detail low"] = func(on): root.mesh_lod_threshold = 1.0 if on else 4.0
	steps["all shaders plain"] = func(on): by_shader.keys().map(func(sh): by_shader[sh].keys().map(func(m): m.shader = by_shader[sh][m] if on else plain))
	var variants := OS.get_environment("QA_PERF_VARIANTS")   # a folder of <name>__<shader file>: the same materials on a changed copy of their shader
	for f in DirAccess.get_files_at(variants) if variants != "" else PackedStringArray():
		var sh := f.get_slice("__", 1)
		var other := Shader.new()
		other.code = FileAccess.get_file_as_string(variants.path_join(f))
		if by_shader.has(sh):
			steps["variant " + f.get_basename()] = func(on): by_shader[sh].keys().map(func(m): m.shader = by_shader[sh][m] if on else other)
	if "--perf-hide" in OS.get_cmdline_user_args():   # each part of the town and the road zone hidden by itself: what it costs the graphics card
		var todo: Array = [tr.current_scene.get_node("World/Town"), tr.current_scene.get_node("World/MountainRoad")]
		while not todo.is_empty():
			var top: Node = todo.pop_front()
			for c in top.get_children() if not OS.has_environment("QA_SHADERS_ONLY") else []:
				if not c is Node3D or not c.is_visible_in_tree():
					continue
				if String(c.name) in ["Far", "Life"] or (top.name == "MountainRoad" and c.get_child_count() > 0 and c.scene_file_path != ""):
					todo.append(c)
				if c.find_children("*", "GeometryInstance3D", true, false).size() + int(c is GeometryInstance3D) > 0:
					steps["hide %s/%s" % [top.name, c.name]] = func(on): c.visible = on
		for sh in by_shader:   # and everything on one shader
			var all := tr.root.find_children("*", "MeshInstance3D", true, false).filter(func(g): return g.is_visible_in_tree() and g.mesh and range(g.mesh.get_surface_count()).any(func(i): return by_shader[sh].has(g.get_active_material(i))))
			steps["hide shader " + sh] = func(on): all.map(func(g): g.visible = on)
	var throws := tr.root.find_children("*", "GeometryInstance3D", true, false).filter(func(g): return g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and g.is_visible_in_tree())
	for part in ["Town/Ground/", "ClayYards", "ClayRiver", "ClaySquare", "/Town/Houses/", "/Life/", "/MountainRoad/", "/Traffic/", "In", "Out"]:   # who costs what in the sun's shadow
		var some := throws.filter(func(g): return String(g.name).begins_with("NoCol") and String(g.name).ends_with(part) if part in ["In", "Out"] else String(g.get_path()).contains(part))
		steps["cast " + part] = func(on): some.map(func(g): g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	steps["cast all far"] = func(on): throws.map(func(g): g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	var every := tr.root.find_children("*", "Node", true, false)
	steps["tick physics server"] = func(on): PhysicsServer3D.set_active(on)
	steps["tick navigation server"] = func(on): NavigationServer3D.set_active(on)
	var ticking := every.filter(func(n): return is_instance_valid(n) and n.is_physics_processing())
	steps["tick scripts"] = func(on): ticking.map(func(n): if is_instance_valid(n): n.set_physics_process(on))
	var inside := every.filter(func(n): return n.is_physics_processing_internal())
	steps["tick engine nodes"] = func(on): inside.map(func(n): if is_instance_valid(n): n.set_physics_process_internal(on))
	var watch := every.filter(func(n): return n is Area3D and n.monitoring)
	steps["tick areas"] = func(on): watch.map(func(n): if is_instance_valid(n): n.monitoring = on)
	var kinds := {}
	for n in inside:
		kinds[n.get_class()] = kinds.get(n.get_class(), 0) + 1
	print("PERF tick: %d scripts, engine nodes %s, %d areas watching, active bodies %d, pairs %d, islands %d" % [ticking.size(), kinds, watch.size(),
		Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS), Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT)])
	if "--perf-ticks" in OS.get_cmdline_user_args():   # each script's own time in 240 real ticks, called here in their order, and what the engine does after them
		ticking.map(func(n): n.set_physics_process(false))
		var spent := {}
		var after := 0.0
		var worst := {}
		for _k in 240:
			await tr.physics_frame
			for n in ticking:
				if is_instance_valid(n) and n.is_inside_tree() and n.can_process():
					var q: String = n.get_script().resource_path.get_file() if n.get_script() else n.get_class()
					var t0 := Time.get_ticks_usec()
					n._physics_process(1.0 / 60.0)
					var t := (Time.get_ticks_usec() - t0) / 1000.0
					if t > 2.5:
						print("PERF ticks slow %.1f ms, tick %d: %s %s" % [t, _k, q, n.name])
					spent[q] = spent.get(q, 0.0) + t
					worst[q] = maxf(worst.get(q, 0.0), t)
			var t1 := Time.get_ticks_usec()
			await tr.process_frame
			after += (Time.get_ticks_usec() - t1) / 1000.0
		ticking.map(func(n): if is_instance_valid(n): n.set_physics_process(true))
		var order := spent.keys()
		order.sort_custom(func(a, b): return spent[a] > spent[b])
		var sum := 0.0
		for q in order:
			sum += spent[q] / 240.0
		print("PERF ticks: scripts %.2f ms a tick, the engine after them %.2f" % [sum, after / 240.0])
		for q in order.slice(0, 22):
			print("PERF ticks %6.2f ms, worst one call %5.2f  %s" % [spent[q] / 240.0, worst[q], q])
	if "--perf-ticks" in OS.get_cmdline_user_args():   # the same for what runs every frame
		var framing := every.filter(func(n): return is_instance_valid(n) and n.is_processing() and n.get_script() and n.has_method("_process"))
		framing.map(func(n): n.set_process(false))
		var cost := {}
		var top := {}
		for _k in 240:
			await tr.process_frame
			for n in framing:
				if is_instance_valid(n) and n.is_inside_tree() and n.can_process():
					var q: String = n.get_script().resource_path.get_file()
					var t0 := Time.get_ticks_usec()
					n._process(1.0 / 60.0)
					var t := (Time.get_ticks_usec() - t0) / 1000.0
					if t > 2.5:
						print("PERF ticks slow %.1f ms, frame %d: %s %s, bodies %d" % [t, _k, q, n.name, tr.get_nodes_in_group("townfolk").size()])
					cost[q] = cost.get(q, 0.0) + t
					top[q] = maxf(top.get(q, 0.0), t)
		framing.map(func(n): if is_instance_valid(n): n.set_process(true))
		var order := cost.keys()
		order.sort_custom(func(a, b): return cost[a] > cost[b])
		var sum := 0.0
		for q in order:
			sum += cost[q] / 240.0
		print("PERF ticks: every frame, scripts %.2f ms" % sum)
		for q in order.slice(0, 26):
			print("PERF ticks frame %6.2f ms, worst one call %5.2f  %s" % [cost[q] / 240.0, top[q], q])
		var pl := tr.get_first_node_in_group("player")
		var car := tr.root.find_children("*", "VehicleBody3D", true, false)[0]
		var bits := {"pick": func(): pl._pick_target(), "camera": func(): pl._camera(0.016, true), "body": func(): pl.body.update(0.016, Vector2.ZERO, false, 2.0), "slide": func(): pl.move_and_slide(), "deep": func(): pl._deep(0.016),
			"wade": func(): pl._wade(), "unstick": func(): pl._unstick(0.016, false, pl.global_position), "car net": func(): car._net(0.016), "car engine": func(): car._set_engine(0.0), "car brake": func(): car._set_brake(10.0), "car steer": func(): car._steer_to(0.0, 0.016, 0.0)}
		for part in bits:
			var us := 0
			for _k in 60:
				await tr.physics_frame
				var t0 := Time.get_ticks_usec()
				bits[part].call()
				us += Time.get_ticks_usec() - t0
			print("PERF ticks part %-10s %.3f ms" % [part, us / 60000.0])
		var life := tr.current_scene.get_node("World/Town/Life") as TownLife
		for i in 3:
			var stamps := [Time.get_ticks_usec()]
			var b := Guest.new()
			b.data = {"look": TownFolk.OUTFITS[i]}
			life.add_child(b)
			stamps.append(Time.get_ticks_usec())
			b.build(true)
			stamps.append(Time.get_ticks_usec())
			b.stand_still()
			await tr.process_frame
			stamps.append(Time.get_ticks_usec())
			await tr.process_frame
			stamps.append(Time.get_ticks_usec())
			life.path(b.global_position, life.to_world("square"))
			stamps.append(Time.get_ticks_usec())
			life.crowd.spots(17.0)
			stamps.append(Time.get_ticks_usec())
			life.crowd._claimed(null)
			stamps.append(Time.get_ticks_usec())
			var row := []
			for j in range(1, stamps.size()):
				row.append("%.2f" % ((stamps[j] - stamps[j - 1]) / 1000.0))
			print("PERF ticks spawn: new, build, first frame, next frame, a path, spots, claimed: ", row)
			b.free()
		print("PERF ticks car: speed %s, %.0f m off, asleep %s, frozen %s" % [car.linear_velocity, car.global_position.distance_to(pl.global_position), car.sleeping, car.freeze])
	var tick_by := {}
	for n in ticking:
		if is_instance_valid(n) and n.get_script():
			tick_by.get_or_add(n.get_script().resource_path.get_file(), []).append(n)
	for q in tick_by:
		var ns: Array = tick_by[q]
		steps["tick only %s x%d" % [q, ns.size()]] = func(on): ns.map(func(n): if is_instance_valid(n): n.set_physics_process(on))
	var proc_by := {}
	for n in every:
		if is_instance_valid(n) and n.is_processing() and n.get_script():
			proc_by.get_or_add(n.get_script().resource_path.get_file(), []).append(n)
	for q in proc_by:
		var ns: Array = proc_by[q]
		steps["proc only %s x%d" % [q, ns.size()]] = func(on): ns.map(func(n): if is_instance_valid(n): n.set_process(on))
	var busy := every.filter(func(n): return is_instance_valid(n) and n.is_processing_internal())
	var busy_by := {}
	for n in busy:
		busy_by.get_or_add(n.get_class(), []).append(n)
	for q in busy_by:
		var ns: Array = busy_by[q]
		steps["proc engine %s x%d" % [q, ns.size()]] = func(on): ns.map(func(n): if is_instance_valid(n): n.set_process_internal(on))
	if env.sky and env.sky.sky_material is ShaderMaterial:
		var dome: ShaderMaterial = env.sky.sky_material
		var made := dome.shader
		steps["sky"] = func(on): env.background_mode = Environment.BG_SKY if on else Environment.BG_COLOR
		for f in DirAccess.get_files_at(OS.get_environment("QA_SKIES")) if OS.has_environment("QA_SKIES") else PackedStringArray():   # a folder of other sky shaders, each against the game's own
			var other_sky := Shader.new()
			other_sky.code = FileAccess.get_file_as_string(OS.get_environment("QA_SKIES").path_join(f))
			steps["variant sky " + f.get_basename()] = func(on): dome.shader = made if on else other_sky
	var sun: DirectionalLight3D = suns[0]
	var reach := sun.directional_shadow_max_distance
	print("PERF sun shadow reach %.0f m, split %.3f, %d suns" % [reach, sun.directional_shadow_split_1, suns.size()])
	for g in tr.root.find_children("*", "MeshInstance3D", true, false):   # who throws the most triangles into it
		if g.mesh and g.is_visible_in_tree() and g.cast_shadow != 0 and g.global_position.distance_to(root.get_camera_3d().global_position) < 200.0:
			var n := 0
			for i in g.mesh.get_surface_count():
				n += (g.mesh.surface_get_array_index_len(i) if g.mesh is ArrayMesh else 0) / 3
			if n > 60000:
				print("PERF caster %7d %s, %.0f m" % [n, g.get_path(), g.global_position.distance_to(root.get_camera_3d().global_position)])
	var hvs := tr.get_nodes_in_group("quality_hands")
	steps["hands"] = func(on): hvs.map(func(v): v.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE if on else SubViewport.UPDATE_DISABLED)
	steps["hands msaa 2x"] = func(on): hvs.map(func(v): v.msaa_3d = Viewport.MSAA_4X if on else Viewport.MSAA_2X)
	steps["hands shadow"] = func(on): hvs.map(func(v): v.find_children("*", "DirectionalLight3D", true, false)[0].shadow_enabled = on)
	steps["sss"] = func(on): RenderingServer.sub_surface_scattering_set_quality(RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_MEDIUM if on else RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_DISABLED)
	steps["lamp map 4096"] = func(on): root.positional_shadow_atlas_size = 8192 if on else 4096
	var far := tr.root.find_children("FarPines*", "MultiMeshInstance3D", true, false)
	var hills := tr.root.find_children("*", "GeometryInstance3D", true, false).filter(func(g): return g is MeshInstance3D and g.mesh and g.get_active_material(0) is ShaderMaterial and g.get_active_material(0).get_shader_parameter("massif") == 1.0)
	steps["near peaks first"] = func(on):   # QA only: every mountain drawn nearest first
		var eye := root.get_camera_3d().global_position
		var by := hills.duplicate()
		by.sort_custom(func(a, b): return a.global_position.distance_squared_to(eye) < b.global_position.distance_squared_to(eye))
		for i in by.size():
			var g: MeshInstance3D = by[i]
			if on:
				g.material_override = null
			else:
				g.material_override = g.get_active_material(0).duplicate()
				g.material_override.render_priority = -100 + i * 90 / by.size()
	steps["no peaks"] = func(on): hills.map(func(g): g.visible = on)
	var grove := tr.root.find_children("Hill_pines_*", "MultiMeshInstance3D", true, false)
	steps["no hill pines"] = func(on): grove.map(func(g): g.visible = on)
	steps["pine fade"] = func(on): far.map(func(m): m.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DEPENDENCIES if on else GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED)
	steps["far pines"] = func(on): far.map(func(m): m.visible = on)
	steps["glow"] = func(on): env.glow_enabled = on
	steps["2d (HUD; hands; film)"] = func(on): tr.root.find_children("*", "CanvasLayer", true, false).map(func(l): l.visible = on)
	for l: CanvasLayer in tr.root.find_children("*", "CanvasLayer", true, false).filter(func(c): return c.visible):   # and one by one
		steps["layer %d %s" % [l.layer, l.get_parent().name]] = func(on): l.visible = on
	var only := OS.get_environment("QA_PERF_ONLY")   # comma-separated step names: just these
	var frames := maxi(int(OS.get_environment("QA_PERF_FRAMES")), 0)   # frames a turn: 6 on a slow graphics chip
	if frames == 0:
		frames = 40
	for k in ["nothing"] + steps.keys():   # on and off by turns, medians: other programs' load comes and goes
		if only != "" and k not in only.split(",") and not k.begins_with("variant ") and not k.begins_with("hide ") and not (k.begins_with("layer ") and "layers" in only.split(",")) and not (k.begins_with("cast ") and "cast" in only) and not (k.get_slice(" ", 0) in ["tick", "proc"] and k.get_slice(" ", 0) in only.split(",")):
			continue
		var gpu := {true: [], false: []}
		var frame := {true: [], false: []}
		for i in 8:
			var on := i % 2 == 0
			if k != "nothing":
				steps[k].call(on)
			for _i in mini(15, frames):
				await tr.process_frame
			for _i in frames:
				var last := Time.get_ticks_usec()
				await tr.process_frame
				frame[on].append((Time.get_ticks_usec() - last) / 1000.0)
				gpu[on].append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		var shots := OS.get_environment("QA_PERF_SHOT")   # a folder: the same view with and without each step
		if shots != "":
			for on in [true, false]:
				if k != "nothing":
					steps[k].call(on)
				for _i in 12:
					await tr.process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(shots.path_join("%s_%s.png" % [k.validate_filename().replace(" ", "_"), "on" if on else "off"]))
		if k != "nothing":
			steps[k].call(true)
		for d in [gpu, frame]:
			for on in d:
				d[on].sort()
		print("PERF without %-28s gpu %5.2f -> %5.2f ms (%3.0f%%), frame %5.2f -> %5.2f ms" % [k, gpu[true][frames * 2], gpu[false][frames * 2],
			100.0 * gpu[false][frames * 2] / gpu[true][frames * 2], frame[true][frames * 2], frame[false][frames * 2]])


## Who owns the meshes: MeshInstance3D / MultiMesh / light counts per top-level child of the inn, so the biggest owner shows.
func _census() -> void:
	var by := {}
	var lights := []
	for n in get_tree().root.find_children("*", "VisualInstance3D", true, false):
		var top: Node = n
		while top.get_parent() and top.get_parent() != get_tree().current_scene:
			top = top.get_parent()
		var k := String(top.name)
		if k == "Inn":   # the inn is most of the scene: split it by its own children
			var sub: Node = n
			while sub.get_parent() and sub.get_parent() != top:
				sub = sub.get_parent()
			k = "Inn/" + String(sub.name)
		var e: Dictionary = by.get_or_add(k, {"mesh": 0, "multi": 0, "shadow": 0, "inst": 0, "tris": 0})
		if n is MeshInstance3D and n.mesh:
			e.mesh += 1
			if n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				e.shadow += 1
			e.tris += n.mesh.get_faces().size() / 3
		elif n is MultiMeshInstance3D and n.multimesh:
			e.multi += 1
			e.inst += n.multimesh.instance_count
		elif n is Light3D:
			lights.append("%s shadow=%s" % [n.get_path(), n.shadow_enabled])
	var rows: Array = by.keys()
	rows.sort_custom(func(a, b): return by[a].mesh + by[a].multi > by[b].mesh + by[b].multi)
	for k in rows.slice(0, 14):
		print("PERF census %-22s meshes %5d (shadow %5d) tris~%8d multimeshes %3d instances %6d" % [k, by[k].mesh, by[k].shadow, by[k].tris, by[k].multi, by[k].inst])
	print("PERF lights ", lights.size(), " shadowed ", lights.filter(func(l): return l.ends_with("true")).size())
	for l in lights.filter(func(l): return l.ends_with("true")):
		print("PERF   shadow light ", l)


## Which node's per-frame scripts cost the most: switch each child of the scene and of the inn off (process_mode disabled)
## for 90 frames and print the mean frame time against the baseline. Look at the biggest drop.
func _bisect() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(OS.get_environment("QA_FPS"))   # QA_FPS=120: does it hold a steady 120?
	var p: CharacterBody3D = get_tree().get_first_node_in_group("player")
	p.global_position = SPOTS[0][1]
	p.rotation.y = SPOTS[0][2]
	await get_tree().create_timer(2.0).timeout
	var base := await _mean(90)
	print("PERF bisect baseline %.2f ms" % base)
	var cs := get_tree().current_scene
	var kids: Array = []
	for c in cs.get_children():
		if c != self and c != p:
			kids.append(c)
	if "--perf-all" in OS.get_cmdline_user_args():
		for c in cs.get_node("Inn").get_children():
			kids.append(c)
	for c in kids:
		var old: int = c.process_mode
		c.process_mode = Node.PROCESS_MODE_DISABLED
		var m := await _mean(90)
		c.process_mode = old
		var sc: Script = c.get_script()
		print("PERF bisect %-34s %.2f ms (%+.2f) %s" % [c.get_path(), m, m - base, sc.resource_path if sc else c.get_class()])
	get_tree().quit(0)


func _mean(n: int) -> float:
	var sum := 0.0
	var last := Time.get_ticks_usec()
	for i in n:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		sum += (now - last) / 1000.0
		last = now
	return sum / n


## Main menu <-> inn, three rounds: prints nodes, objects, resources and orphans after each, so growth shows as a trend.
static var _cycling := false


func _cycle() -> void:
	if _cycling:   # every new inn adds a runner: only the first one drives
		queue_free()
		return
	_cycling = true
	var tr := get_tree()
	get_parent().remove_child(self)   # outlive the scene we were added to
	tr.root.add_child.call_deferred(self)
	await tr.process_frame
	await tr.process_frame
	for round in 4:
		get_tree().change_scene_to_file("res://scenes/title.tscn")
		await get_tree().create_timer(4.0).timeout
		print("PERF cycle %d at title: nodes %d objects %d orphans %d memory %.0f MB" % [round, Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
		get_tree().change_scene_to_file("res://scenes/mountain_inn.tscn")
		await get_tree().create_timer(4.0).timeout
		print("PERF cycle %d in inn:   nodes %d objects %d orphans %d memory %.0f MB" % [round, Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
	get_tree().quit(0)


func _ready() -> void:
	if "--perf-town" in OS.get_cmdline_user_args():   # qa_town.gd measures: the walk below took the keeper back to the inn
		get_tree().root.disable_3d = "--qa-presets" in OS.get_cmdline_user_args()   # a slow graphics chip loads the world at 3 fps otherwise
		return
	if "--perf-cycle" in OS.get_cmdline_user_args():
		_cycle()
		return
	if "--perf-bisect" in OS.get_cmdline_user_args():
		await get_tree().create_timer(3.0).timeout
		_bisect()
		return
	if "--perf-ablate" in OS.get_cmdline_user_args():
		get_tree().root.disable_3d = OS.get_environment("QA_PERF_FRAMES") != ""   # a slow graphics chip: load without drawing
		await get_tree().create_timer(25.0).timeout   # the road and town are still loading in before that
		var spot: Array = SPOTS[int(OS.get_environment("QA_PERF_SPOT"))]   # which viewpoint, by its number in SPOTS
		var p: CharacterBody3D = get_tree().get_first_node_in_group("player")
		NightClock.hold = spot[4]
		NightSky.cloud_hold = spot[5]
		p.global_position = spot[1]
		p.rotation.y = spot[2]
		await get_tree().create_timer(3.0).timeout
		await ablate(get_tree())
		get_tree().quit(0)
		return
	if "--perf-spots" in OS.get_cmdline_user_args():
		get_tree().root.disable_3d = "--qa-presets" in OS.get_cmdline_user_args()   # a slow graphics chip loads the world at 3 fps otherwise
		await get_tree().create_timer(25.0 if "--settled" in OS.get_cmdline_user_args() else 3.0).timeout   # `--settled`: with the road and town loaded in
		_spots()
		return
	if "--perf-draw" in OS.get_cmdline_user_args():
		await get_tree().create_timer(45.0 if "--settled" in OS.get_cmdline_user_args() else 3.0).timeout
		_draw_split()
		return
	await get_tree().create_timer(3.0).timeout
	var cols := get_tree().root.find_children("*", "CollisionShape3D", true, false)
	var tris := 0
	for c in cols:
		if c.shape is ConcavePolygonShape3D:
			tris += c.shape.get_faces().size() / 3
	print("PERF colliders ", cols.size(), " trimesh triangles ", tris)
	var p: CharacterBody3D = get_tree().get_first_node_in_group("player")
	for r in RUNS:
		p.global_position = r[1]
		p.rotation.y = r[2]
		p.velocity = Vector3.ZERO
		await get_tree().create_timer(0.5).timeout
		var start := p.global_position
		var worst := 0.0
		var t_end := Time.get_ticks_msec() + int(r[3] * 1000)
		var last := Time.get_ticks_usec()
		var frames := 0
		var hops := 0   # frames where the body rose more than 15 cm at once (the old step-up popped 35 cm on any bump)
		var y0 := p.global_position.y
		Input.action_press("forward")
		while Time.get_ticks_msec() < t_end:
			await get_tree().process_frame
			if p.global_position.y - y0 > 0.15:
				hops += 1
			y0 = p.global_position.y
			var now := Time.get_ticks_usec()
			worst = maxf(worst, (now - last) / 1000.0)
			last = now
			frames += 1
		Input.action_release("forward")
		var d := p.global_position - start
		var fwd := Vector3(-sin(p.rotation.y), 0, -cos(p.rotation.y))
		var ang := rad_to_deg(acos(clampf(Vector3(d.x, 0, d.z).normalized().dot(fwd), -1, 1)))
		print("PERF %s: moved %.2f m, off-straight %.1f deg, %d frames, worst frame %.1f ms, hops %d, end y %.2f, physics %.2f ms" % [r[0], Vector2(d.x, d.z).length(), ang, frames, worst, hops, p.global_position.y, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
	# drift scan: walk 1.2 s from a grid of spots at several headings; report the worst bend among runs that were not blocked
	var worst_bend := 0.0
	var worst_at := ""
	for gx in range(-12, 13, 6):
		for gz in range(2, 20, 4):
			for yaw in [1.0, 3.7, 5.0]:
				p.global_position = Vector3(gx, 0.4, gz)
				p.rotation.y = yaw
				p.velocity = Vector3.ZERO
				await get_tree().physics_frame
				await get_tree().physics_frame
				var s0 := p.global_position
				Input.action_press("forward")
				for i in 40:
					await get_tree().physics_frame
				Input.action_release("forward")
				var dd := p.global_position - s0
				dd.y = 0
				if dd.length() > 3.0:
					var f := Vector3(-sin(yaw), 0, -cos(yaw))
					var a2 := rad_to_deg(acos(clampf(dd.normalized().dot(f), -1, 1)))
					if a2 > worst_bend:
						worst_bend = a2
						worst_at = "%s yaw %.1f" % [s0, yaw]
	print("PERF drift scan: worst bend %.1f deg at %s" % [worst_bend, worst_at])
	# what the wall costs: time the casts the keeper makes when blocked, and name what they hit
	await _wall_cost(p, RUNS[2][1] + Vector3(0, 0, -0.9), Vector3(0, 0, -0.2))   # the porch wall
	await _wall_cost(p, Vector3(1.5, 0.0, 2.64), Vector3(0, 0, 0.2))   # the "inside" run's blocker
	get_tree().quit(0)


## What a wall costs: time the casts the keeper makes when blocked there, moving `toward`, and name what they hit.
func _wall_cost(p: CharacterBody3D, spot: Vector3, toward: Vector3) -> void:
	p.global_position = spot
	await get_tree().physics_frame
	var res := KinematicCollision3D.new()
	var hit := false
	var t0 := Time.get_ticks_usec()
	for i in 20:
		hit = p.test_move(p.global_transform, toward, res)
	print("PERF test_move x20: %.1f ms, hit %s" % [(Time.get_ticks_usec() - t0) / 1000.0, res.get_collider() if hit else "nothing"])
	if hit:
		var c: Node = res.get_collider()
		print("PERF hit collider ", c.get_path(), " parent mesh ", c.get_parent().name)
		for sh in c.get_children():
			if sh is CollisionShape3D and sh.shape is ConcavePolygonShape3D:
				print("PERF   triangles ", sh.shape.get_faces().size() / 3)
	t0 = Time.get_ticks_usec()
	for i in 5:
		p.move_and_slide()
	print("PERF move_and_slide x5: %.1f ms" % [(Time.get_ticks_usec() - t0) / 1000.0])


## `--perf-draw`: at two spots, hide each part of the scene in turn (the scene's children, the inn's, the streamed zones', and
## each shadowed light) and print how many draw calls it was costing. Biggest first.
func _draw_split() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var p: CharacterBody3D = get_tree().get_first_node_in_group("player")
	var scene := get_tree().current_scene
	if OS.has_environment("QA_DOOR_PICS"):
		await _door_pics(p, OS.get_environment("QA_DOOR_PICS"))
	var parts: Array = []
	for c in scene.get_children():
		if c.name == "Inn" or c.name == "World":
			parts.append_array(c.get_children())
			for z in c.get_children():
				if z.name in ["MountainRoad", "Town"]:
					parts.append_array(z.get_children())
		else:
			parts.append(c)
	for l in scene.find_children("*", "Light3D", true, false):
		if l.shadow_enabled:
			parts.append(l)
	for path in ["World/MountainRoad/Vista", "World/MountainRoad/Trees", "Inn/Model", "Inn/Forest"]:
		var root := scene.get_node_or_null(path)
		if root == null:
			continue
		var mis := 0
		var mms := 0
		var surf := 0
		var shad := 0
		var big := 0
		for g in root.find_children("*", "GeometryInstance3D", true, false):
			var mesh: Mesh = g.mesh if g is MeshInstance3D else (g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh else null)
			if mesh == null or not g.is_visible_in_tree():
				continue
			if g is MeshInstance3D: mis += 1
			else: mms += 1
			surf += mesh.get_surface_count()
			if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: shad += 1
			if g.get_aabb().size.length() > 60.0: big += 1
		print("PERF parts %s: meshes %d multimeshes %d surfaces %d shadow-casting %d over 60 m %d" % [path, mis, mms, surf, shad, big])
	for sp in [SPOTS[0], SPOTS[3]]:
		NightClock.hold = sp[4]
		p.global_position = sp[1]
		p.rotation.y = sp[2]
		p.velocity = Vector3.ZERO
		await get_tree().create_timer(2.0).timeout
		var base := await _calls()
		var rows: Array = []
		for n in parts:
			if not (n is Node3D) or not n.visible or not is_instance_valid(n):
				continue
			n.visible = false
			var c := await _calls()
			n.visible = true
			if base - c > 30:
				rows.append([base - c, str(scene.get_path_to(n))])
		rows.sort_custom(func(a, b): return a[0] > b[0])
		print("PERF draw at %s: %d calls" % [sp[0], base])
		for r in rows.slice(0, 18):
			print("PERF draw   -%5d %s" % r)
	get_tree().quit(0)


func _calls() -> int:
	for i in 3:
		await get_tree().process_frame
	var sum := 0
	for i in 8:
		await get_tree().process_frame
		sum += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	return sum / 8

## `--perf-draw` with `QA_DOOR_PICS=<folder>`: the front door shut, half open and open, from inside and from the yard, each with its occluder and without: the two must look the same.
func _door_pics(p: CharacterBody3D, dir: String) -> void:
	var door: DoorSwing = get_tree().current_scene.find_children("*", "", true, false).filter(func(x): return x is DoorSwing and x.kind == "door")[0]
	var shut := door.hinge.find_children("*", "OccluderInstance3D", true, false)
	door.set_physics_process(false)
	for sp in [["in", Vector3(1.5, 0.2, 2.2), PI], ["in_side", Vector3(0.0, 0.2, 0.5), PI * 0.85], ["out", Vector3(2.3, 0.2, 6.0), 0.0]]:
		p.global_position = sp[1]
		p.rotation.y = sp[2]
		p.velocity = Vector3.ZERO
		for turn in [0.0, 0.5, DoorSwing.OPEN]:
			door.hinge.rotation.y = turn
			for on in [true, false]:
				for o: OccluderInstance3D in shut:
					o.visible = on
				await get_tree().create_timer(1.0).timeout
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/%s_%d_%s.png" % [dir, sp[0], int(turn * 10), "occ" if on else "none"])
	for o: OccluderInstance3D in shut:
		o.visible = true
	door.set_physics_process(true)
