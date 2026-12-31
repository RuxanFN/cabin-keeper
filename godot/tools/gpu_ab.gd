extends Node
## `QA_GPU_AB=1 godot --path godot -- --inn --hitch-log`: what each part of the picture costs the graphics card, on Main Street and three more places in town. The game
## stands still and each part goes off and on by turns, QA_TURNS times (6): the median of the card's own clock both ways, so a drift of the clock speed falls out.
## QA_ONLY="msaa|clay": only the parts with one of these in their name. QA_HOUR=20. QA_SHOTS=<folder>: a picture of each place, and one with each part off.

const PLACES := {   ## town's own metres: where the keeper stands, which way he looks
	"main street west": [Vector3(26, 1.0, 3), Vector3(-1, 0, 0)],
	"main street east": [Vector3(-10, 1.0, 3), Vector3(1, 0, 0)],
	"by the shops": [Vector3(8, 1.0, 3), Vector3(0.4, 0, -1)],
}
var world: World
var vp: RID


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	world = get_parent()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	vp = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	_run()


func _run() -> void:
	NightClock.hold = float(OS.get_environment("QA_HOUR")) if OS.has_environment("QA_HOUR") else 20.0
	world.keep_town = true
	while world.road == null:
		await get_tree().process_frame
	world._stream(World.TOWN)
	while world.town == null or not world._reveal.is_empty():
		await get_tree().process_frame
	var only := OS.get_environment("QA_ONLY").split("|", false)
	var pics := OS.get_environment("QA_SHOTS")
	for place: String in PLACES:
		if OS.has_environment("QA_PLACE") and not place.contains(OS.get_environment("QA_PLACE")):
			continue
		var keeper := get_tree().get_first_node_in_group("player") as Node3D
		keeper.global_position = world.town.to_global(PLACES[place][0])
		var way: Vector3 = world.town.global_basis * PLACES[place][1]
		keeper.rotation.y = atan2(-way.x, -way.z)
		await get_tree().create_timer(10.0).timeout
		if OS.has_environment("QA_HOUR"):   # the arrival let go of it
			NightClock.hold = float(OS.get_environment("QA_HOUR"))
		await get_tree().create_timer(2.0).timeout
		if OS.has_environment("QA_CPU"):
			await _cpu(place, only)
			continue
		get_tree().paused = true
		await _ms(60)
		var info := []
		for t in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
			info.append(RenderingServer.viewport_get_render_info(vp, t, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1e6)
			info.append(RenderingServer.viewport_get_render_info(vp, t, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
		print("AB %s: card %.2f ms, %s | seen %.1f M in %d draws, shadows %.1f M in %d" % ([place, await _ms(120), get_window().size] + info))
		if pics:
			get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pics, place])
		if OS.has_environment("QA_TRIS"):   # who the triangles in view (and in the shadows) are, millions
			await _tris(world, info[0], info[2], 0)
			get_tree().paused = false
			continue
		if OS.has_environment("QA_PASSES"):   # with Godot's own --gpu-profile before the --, which prints each pass of the frame about once a second
			var secs := float(OS.get_environment("QA_PASSES"))
			await _passes(place, secs * 2.0)
			var parts := _steps()
			for k: String in parts:
				if Array(only).any(func(o): return k.contains(o)):
					parts[k].call(false)
					await _ms(20)
					await _passes("%s without %s" % [place, k], secs)
					parts[k].call(true)
					await _ms(20)
			await _passes(place + " again", secs * 2.0)
			get_tree().paused = false
			continue
		var steps := _steps() if not only.has("nothing") else {}
		var out := []
		for k: String in steps:
			if not only.is_empty() and not Array(only).any(func(o): return k.contains(o)):
				continue
			var on := []
			var off := []
			for i in int(OS.get_environment("QA_TURNS")) if OS.has_environment("QA_TURNS") else 6:
				steps[k].call(false)
				await _ms(8)
				off.append(await _ms(25))
				if pics and i == 0:
					get_viewport().get_texture().get_image().save_png("%s/%s without %s.png" % [pics, place, k.validate_filename()])
				steps[k].call(true)
				await _ms(8)
				on.append(await _ms(25))
			on.sort()
			off.sort()
			out.append([on[on.size() / 2] - off[off.size() / 2], k])
			print("AB   %-28s %5.2f ms  (%.2f to %.2f)" % [k, out[-1][0], on[on.size() / 2], off[off.size() / 2]])
		get_tree().paused = false
	get_tree().quit(0)


## QA_CPU=1: the processor's side instead. The picture is drawn tiny, so the card never holds a frame up, and the game goes on running: mean ms from frame to frame with each part on and off.
func _cpu(place: String, only: PackedStringArray) -> void:
	var root := get_viewport()
	root.scaling_3d_scale = 0.25
	var nodes := get_tree().root.find_children("*", "", true, false).filter(func(n): return n != self and n.get_script())
	var steps := {}
	steps["scripts, frame"] = _switch(nodes.filter(func(n): return n.is_processing()), "set_process")
	steps["scripts, tick"] = _switch(nodes.filter(func(n): return n.is_physics_processing()), "set_physics_process")
	steps["ticks 60 to 30"] = func(on): Engine.physics_ticks_per_second = 60 if on else 30
	steps["physics server"] = func(on): PhysicsServer3D.set_active(on)
	steps["interpolation"] = func(on): get_tree().physics_interpolation = on
	var kind := func(c): return get_tree().root.find_children("*", c, true, false).filter(func(n): return n.is_visible_in_tree())
	for c in ["GPUParticles3D", "Skeleton3D", "Light3D", "MultiMeshInstance3D", "Decal", "Label3D", "Sprite3D"]:
		var all: Array = kind.call(c)
		steps["%d %s" % [all.size(), c]] = func(on): for n in all: if is_instance_valid(n): n.visible = on
	var views := get_tree().root.find_children("*", "SubViewport", true, false).filter(func(s): return s.render_target_update_mode != SubViewport.UPDATE_DISABLED)
	var modes := views.map(func(s): return s.render_target_update_mode)
	for i in views.size():
		print("CPU viewport %s %s mode %d" % [views[i].get_path(), views[i].size, modes[i]])
	steps["%d viewports" % views.size()] = func(on): for i in views.size(): views[i].render_target_update_mode = modes[i] if on else SubViewport.UPDATE_DISABLED
	steps["whole 3D picture"] = func(on): root.disable_3d = not on
	steps["what is in view"] = func(on): root.get_camera_3d().cull_mask = 0xfffff if on else 0
	steps["occlusion"] = func(on): root.use_occlusion_culling = on
	var suns: Array = kind.call("DirectionalLight3D").filter(func(l): return l.shadow_enabled)
	steps["sun shadow"] = func(on): for l in suns: l.shadow_enabled = on
	var layers := get_tree().root.find_children("*", "CanvasLayer", true, false).filter(func(c): return c.visible)
	steps["HUD"] = func(on): for c in layers: if is_instance_valid(c): c.visible = on
	for r in [64, 128, 256, 1024]:
		steps["occlusion rays 512 to %d" % r] = func(on): RenderingServer.viewport_set_occlusion_rays_per_thread(512 if on else r)
	for w in [world, world.town, world.road]:
		for n in w.get_children():
			if n is Node3D and n.visible and not n.find_children("*", "VisualInstance3D", true, false).is_empty():
				steps["%s/%s" % [w.name, n.name]] = func(on): if is_instance_valid(n): n.visible = on
	if OS.get_environment("QA_CPU") == "self":   # what is still run every frame and every tick, each call timed for a second
		var t := {}
		for n in nodes:
			for f in ["_process", "_physics_process"]:
				if n.is_processing() if f == "_process" else n.is_physics_processing():
					t[[n, f]] = 0
		for i in 100:
			await get_tree().process_frame
			for k in t:
				if is_instance_valid(k[0]) and k[0].can_process():
					var at := Time.get_ticks_usec()
					k[0].call(k[1], 0.0001)
					t[k] += Time.get_ticks_usec() - at
		var sum := {}
		for k in t:
			if is_instance_valid(k[0]):
				var s: Array = sum.get_or_add([k[0].get_script().resource_path.get_file(), k[1]], [0, 0.0])
				s[0] += 1
				s[1] += t[k] / 1e5
		var rows := sum.keys()
		rows.sort_custom(func(a, b): return sum[a][1] > sum[b][1])
		for f in ["_process", "_physics_process"]:
			print("CPU self, all %s: %.2f ms" % [f, rows.filter(func(r): return r[1] == f).reduce(func(a, r): return a + sum[r][1], 0.0)])
		for r in rows.slice(0, 90):
			print("CPU self %-18s %-28s x%-3d %.3f" % [r[1], r[0], sum[r][0], sum[r][1]])
		return
	var turns := 5
	if OS.get_environment("QA_CPU") == "scripts":   # each script on its own, with whatever its work sets off in the engine
		steps = {}
		turns = int(OS.get_environment("QA_TURNS")) if OS.has_environment("QA_TURNS") else 3
		var by := {}
		for n in nodes:
			if n.is_processing() or n.is_physics_processing():
				by.get_or_add(n.get_script().resource_path.get_file(), []).append(n)
		for k in by:
			var a := _switch(by[k].filter(func(n): return n.is_processing()), "set_process")
			var b := _switch(by[k].filter(func(n): return n.is_physics_processing()), "set_physics_process")
			steps["%s x%d" % [k, by[k].size()]] = func(on): a.call(on); b.call(on)
	print("CPU %s: %.2f ms a frame" % [place, await _wall(400)])
	for k: String in steps:
		if not only.is_empty() and not Array(only).any(func(o): return k.contains(o)):
			continue
		var gain := []
		for i in turns:
			steps[k].call(false)
			await _wall(6)
			var off := await _wall(50)
			steps[k].call(true)
			await _wall(6)
			gain.append(await _wall(50) - off)
		gain.sort()
		print("CPU   %-32s %5.2f ms  (%.2f to %.2f)" % [k, gain[turns / 2], gain[turns / 2 - 1], gain[turns / 2 + 1]])
	root.scaling_3d_scale = 1.0


func _switch(nodes: Array, what: String) -> Callable:
	return func(on): for n in nodes: if is_instance_valid(n): n.call(what, on)


func _wall(n: int) -> float:
	await get_tree().process_frame
	var t := Time.get_ticks_usec()
	for i in n:
		await get_tree().process_frame
	return (Time.get_ticks_usec() - t) / 1000.0 / n


## Hides each branch in turn: what it has on the screen and in the shadow maps. Goes on into whatever holds more than QA_TRIS million.
func _tris(n: Node, seen: float, cast: float, depth: int) -> void:
	for c in n.get_children():
		if not is_instance_valid(c):
			continue
		if not c is Node3D:
			await _tris(c, seen, cast, depth)
			continue
		if not c.visible or not c is GeometryInstance3D and c.find_children("*", "GeometryInstance3D", true, false).is_empty():
			continue
		c.visible = false
		for i in 3:
			await get_tree().process_frame
		var s := seen - RenderingServer.viewport_get_render_info(vp, 0, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1e6
		var k := cast - RenderingServer.viewport_get_render_info(vp, 1, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1e6
		c.visible = true
		if maxf(s, k) > float(OS.get_environment("QA_TRIS")):
			print("TRIS %s%-44s %6.2f %6.2f" % ["  ".repeat(depth), String(c.name).left(44), s, k])
			if c.name != "Skeleton3D":
				await _tris(c, seen, cast, depth + 1)


func _passes(what: String, secs: float) -> void:
	print("PASSES of ", what)
	await get_tree().create_timer(secs).timeout
	print("PASSES end")


func _ms(n: int) -> float:
	var t := []
	for i in n:
		await get_tree().process_frame
		t.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	t.sort()
	return t[t.size() / 2]


func _steps() -> Dictionary:
	var root := get_viewport()
	var e: Environment = root.world_3d.environment if root.world_3d.environment else root.get_camera_3d().environment
	var steps := {}
	for k in ["sdfgi_enabled", "ssao_enabled", "ssil_enabled", "ssr_enabled", "volumetric_fog_enabled", "glow_enabled"]:
		if e.get(k):
			steps[k] = func(on): e.set(k, on)
	steps["ssao half"] = func(on): RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_ULTRA, not on, 0.5, 2, 50.0, 300.0)
	steps["ssao high"] = func(on): RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_ULTRA if on else RenderingServer.ENV_SSAO_QUALITY_MEDIUM, false, 0.5, 2, 50.0, 300.0)
	steps["msaa 4x to none"] = func(on): root.msaa_3d = Viewport.MSAA_4X if on else Viewport.MSAA_DISABLED
	steps["msaa 4x to 2x"] = func(on): root.msaa_3d = Viewport.MSAA_4X if on else Viewport.MSAA_2X
	steps["smaa"] = func(on): root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if on else Viewport.SCREEN_SPACE_AA_DISABLED
	var all := get_tree().root.find_children("*", "Light3D", true, false).filter(func(l): return l.is_visible_in_tree() and l.get_viewport() == root)
	var suns := all.filter(func(l): return l is DirectionalLight3D and l.shadow_enabled)
	for c: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if c.visible and c.get_viewport() == root:
			steps["canvas %s %d" % [c.name, c.layer]] = func(on): c.visible = on
	steps["sun shadow"] = func(on): for l in suns: l.shadow_enabled = on
	steps["sun shadow, blended splits"] = func(on): for l in suns: l.directional_shadow_blend_splits = on
	steps["sun shadow, medium to low filter"] = func(on): RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if on else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	steps["sun shadow, 4096 to 2048"] = func(on): RenderingServer.directional_shadow_atlas_set_size(4096 if on else 2048, true)
	var casters := {}   # by branch
	for g: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and g.is_visible_in_tree():
			casters.get_or_add("/".join(String(world.get_path_to(g)).split("/").slice(0, 3)).rstrip("0123456789"), []).append(g)
			casters.get_or_add("all", []).append(g)
	for k in casters:
		var some: Array = casters[k]
		steps["casts %s x%d" % [k, some.size()]] = func(on): for g in some: if is_instance_valid(g): g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lamps := all.filter(func(l): return not l is DirectionalLight3D)
	var kinds := {}   # which lamps they are, how far they reach, how many are near enough to be shone at all
	var eye := root.get_camera_3d().global_position
	for l: Light3D in lamps:
		var k := "%s/%s %.0f m" % [l.get_parent().get_parent().name.rstrip("0123456789"), l.name.rstrip("0123456789"), l.omni_range if l is OmniLight3D else l.spot_range]
		kinds.get_or_add(k, []).append(eye.distance_to(l.global_position) < l.distance_fade_begin + l.distance_fade_length and l.light_energy > 0.01)
	for k in kinds:
		print("LAMPS %4d, %4d shining: %s" % [kinds[k].size(), kinds[k].count(true), k])
	steps["%d lamps" % lamps.size()] = func(on): for l in lamps: l.visible = on
	var cast := lamps.filter(func(l): return l.shadow_enabled)
	steps["%d lamps' shadows" % cast.size()] = func(on): for l in cast: l.shadow_enabled = on
	var dust := get_tree().root.find_children("*", "GPUParticles3D", true, false).filter(func(p): return p.is_visible_in_tree())
	steps["%d particles" % dust.size()] = func(on): for p in dust: p.visible = on
	for m: MeshInstance3D in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		if m.is_visible_in_tree() and m.mesh is QuadMesh and m.extra_cull_margin > 1000.0:
			steps["sheet " + m.name] = func(on): m.visible = on
	for s: SubViewport in get_tree().root.find_children("*", "SubViewport", true, false):
		if s.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
			steps["viewport %s %s" % [s.get_parent().name, s.size]] = func(on): s.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	var fine := root.mesh_lod_threshold
	steps["lod 1 px"] = func(on): root.mesh_lod_threshold = fine if on else 1.0
	steps["lod 30 px"] = func(on): root.mesh_lod_threshold = fine if on else 30.0
	steps["fine clay"] = func(on): RenderingServer.global_shader_parameter_set("ck_cheap", 0.0 if on else 1.0)
	steps["fine snow"] = func(on): RenderingServer.global_shader_parameter_set("snow_cheap", 0.0 if on else 1.0)
	steps["44% of the pixels"] = func(on): root.scaling_3d_scale = 1.0 if on else 0.667
	for n in ["Woods", "Houses", "Ground", "Life", "ClayYards", "Inside"]:
		var b := world.town.get_node_or_null(n) as Node3D
		if b:
			steps["town " + n] = func(on): b.visible = on
	var hide := get_tree().root.find_children("*", "OccluderInstance3D", true, false)
	steps["%d occluders" % hide.size()] = func(on): for o in hide: o.visible = on
	steps["town"] = func(on): world.town.visible = on
	steps["road"] = func(on): world.road.visible = on
	# each shader drawn as flat grey instead: what its own sums cost
	var by := {}
	for g: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree():
			continue
		var mats := [g.material_override]
		var mesh: Mesh = g.mesh if g is MeshInstance3D else g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh else null
		if mesh:
			for i in mesh.get_surface_count():
				mats.append(mesh.surface_get_material(i))
				if g is MeshInstance3D:
					mats.append(g.get_surface_override_material(i))
		for m in mats:
			if m is ShaderMaterial and m.shader and m.shader.resource_path:
				by[m.shader] = by.get(m.shader, 0) + 1
	for s: Shader in by:
		var src := s.code
		if not src.contains("shader_type spatial") or src.contains("depth_test_disabled"):
			continue
		if src.contains("cull_disabled") and s.resource_path.get_file() in ["clay.gdshader", "vista.gdshader", "clay_vista.gdshader"]:
			var one := src.replace("cull_disabled", "cull_back")
			steps["back faces %s" % s.resource_path.get_file()] = func(on): s.code = src if on else one
		if s.resource_path.get_file() == "clay.gdshader":
			var cut := {"no light()": src.left(src.find("void light()")),
				"no light, no snow": src.left(src.find("void light()")).replace("uniform bool snowy = false;", "const bool snowy = false;"),
				"no snow": src.replace("uniform bool snowy = false;", "const bool snowy = false;"),
				"no stuff": src.replace("uniform int stuff = 0;", "const int stuff = 0;"),
				"no dent": src.replace("if (snowy && cp.y < LOW)", "if (false)")}
			for k: String in cut:
				steps["clay " + k] = func(on): s.code = src if on else cut[k]
		var plain := _plain(src)
		if plain:
			steps["shader %s x%d" % [s.resource_path.get_file(), by[s]]] = func(on): s.code = src if on else plain
	return steps


## The same shader with its fragment() and light() empty (the vertices still move): grey clay.
func _plain(src: String) -> String:
	var at := src.find("void fragment()")
	if at < 0 or src.contains("blend_"):
		return ""
	return src.left(at) + "void fragment() {\n\tALBEDO = vec3(0.5);\n\tROUGHNESS = 0.9;\n%s}\n" % ("\tALPHA = 1.0;\n" if src.contains("ALPHA") else "")
