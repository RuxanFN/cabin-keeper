extends Node
## Dev helper: `godot --screen 1 --path godot --audio-driver Dummy -- --inn --snow-look-shots <dir> [--hour 13] [--clear]` saves views of
## the ground snow (the yard, its drifts and hills, tree wells, banks against the fence and the walls, animal tracks) and the
## keeper wading a trench through deep snow, then quits. Added by mountain_inn.gd; positions are in the Inn node's space.

var dir := ""
var cam: Camera3D


func _shot(name: String, at: Vector3, look: Vector3, wait := 3) -> void:
	var inn := get_parent().get_node("Inn") as Node3D
	cam.make_current()
	cam.global_position = inn.to_global(at)
	cam.look_at(inn.to_global(look))
	for f in wait:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))


func _ready() -> void:
	await get_tree().create_timer(7.0).timeout
	var inn := get_parent().get_node("Inn") as Node3D
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	cam = Camera3D.new()
	cam.fov = 62
	get_tree().root.add_child(cam)
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		c.visible = false   # no HUD or tutorial card in the shots
	if OS.get_cmdline_user_args().has("--prints-walk"):
		await _prints_walk(inn, player)
		get_tree().quit()
		return
	await _shot("yard_wide", Vector3(6, 3.5, 10), Vector3(-6, 0, -2))
	await _shot("yard_low", Vector3(0.5, 1.0, 9), Vector3(-6, 0, 2))
	await _shot("woods_hills", Vector3(0, 2.2, 14), Vector3(-20, 0, 22))
	await _shot("woods_back", Vector3(6, 2.5, -10), Vector3(18, 0, -22))
	await _shot("fence_side", Vector3(6.5, 1.6, 2), Vector3(8.2, 0.2, -8))
	await _shot("cabin_side", Vector3(7.0, 1.6, -1), Vector3(4.1, 0.3, 0))
	await _shot("cabin_back", Vector3(0, 1.8, -8), Vector3(0, 0.3, -3.2))
	var dress := inn.get_node_or_null("SnowDress") as SnowDress
	if dress and not dress.wells.is_empty():
		var w: Vector3 = dress.wells[3].position
		await _shot("tree_base", w + Vector3(2.5, 1.6, 2.5), w)
	await _shot("ground_close", Vector3(6.5, 0.6, -6), Vector3(5, 0, -8))
	# clipping hunt: each kind of dressing up close
	await _shot("cl_wall_left", Vector3(-6.2, 0.9, 1.5), Vector3(-4.2, 0.1, -0.5))
	await _shot("cl_wall_back", Vector3(-1.5, 0.9, -5.2), Vector3(-1.0, 0.1, -3.2))
	await _shot("cl_fence_left", Vector3(-6.5, 0.8, -6), Vector3(-8.2, 0.1, -3.5))
	await _shot("cl_fence_back", Vector3(2, 0.9, -11), Vector3(0, 0.1, -13))
	if dress and not dress.dunes.is_empty():
		var d: MeshInstance3D = dress.dunes[0]
		await _shot("cl_dune", d.position + Vector3(d.scale.x * 1.4, 1.2, d.scale.x * 0.6), d.position)
	if dress and dress.wells.size() > 8:
		var w2: Vector3 = dress.wells[8].position
		await _shot("cl_well", w2 + Vector3(1.6, 0.8, 1.2), w2)
	await _shot("tracks", Vector3(-1, 2.2, -6), Vector3(-4, 0.0, -10))
	# the keeper walks the open yard (boot prints), then wades across the biggest drift heap (post-holes); then look back
	if player and dress:
		var heap: MeshInstance3D = null
		for h in (inn.get_node("Drifts") as Drifts).heaps:
			var inside := absf(h.position.x) < YardFence.FX - 2.5 and h.position.z < YardFence.FZ1 - 1.5 and absf(h.position.x) > 3.5
			if inside and (heap == null or h.scale.x * h.scale.z > heap.scale.x * heap.scale.z):
				heap = h
		for h in (inn.get_node("Drifts") as Drifts).heaps:
			print("heap ", h.position, " ", h.scale)
		if heap == null:
			print("no heap inside the fence")
			get_tree().quit()
			return
		var c := heap.position
		var path := [c + Vector3(-4.5, 0, 1.2), c + Vector3(-2.2, 0, 0.6), c + Vector3(0.2, 0, 0), c + Vector3(2.4, 0, -0.4)]
		player.global_position = inn.to_global(path[0]) + Vector3.UP * 0.6
		await get_tree().create_timer(0.5).timeout
		for i in range(1, path.size()):
			var b: Vector3 = inn.to_global(path[i])
			for f in 400:
				var to := Vector3(b.x - player.global_position.x, 0, b.z - player.global_position.z)
				if to.length() < 0.15:
					break
				player.look_at(player.global_position + to)
				Input.action_press("forward")
				await get_tree().physics_frame
		Input.action_release("forward")
		await get_tree().create_timer(1.0).timeout
		print("wade shots at heap ", c, " scale ", heap.scale, " keeper ", inn.to_local(player.global_position), " sink ", player.get("sink"))
		var back := c + Vector3(3.6, 1.3, -1.2)
		await _shot("wade_trench", back, c + Vector3(-2.5, 0, 0.8), 4)
		await _shot("wade_trench_low", c + Vector3(2.0, 0.75, -1.4), c + Vector3(-0.5, 0.1, 0.4), 4)
		await _shot("prints_open", c + Vector3(-5.5, 1.1, 2.6), c + Vector3(-3.0, 0, 1.0), 4)
		var pc := player.get("cam") as Camera3D
		if pc:
			player.global_position = inn.to_global(c + Vector3(0.1, 0, 0.0)) + Vector3.UP * 0.4
			player.look_at(player.global_position + (inn.global_basis * Vector3(-1, 0, 0.25)))
			await get_tree().create_timer(0.6).timeout
			pc.make_current()
			pc.rotation.x = -1.05
			for f in 6:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(dir.path_join("wade_legs.png"))
	get_tree().quit()


## The keeper walks up the drive, through the gate, to the porch, then round the cabin's side; where does each footfall print?
func _prints_walk(inn: Node3D, player: CharacterBody3D) -> void:
	var kp: Node = get_tree().root.find_child("KeeperPrints", true, false)
	for m in get_tree().root.find_children("Yard_*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var sm := mi.mesh.surface_get_material(0)
		var ov := mi.get_surface_override_material(0)
		print("yard mesh %s mat %s override %s mo %s in_tree %s path %s" % [mi.name, sm.resource_name if sm else "-", ov.resource_name if ov else "-", mi.material_override, mi.is_inside_tree(), mi.get_path()])
	print("trails inst ", SnowTrails.inst.get_path(), " seen ", SnowTrails.inst._seen.size())
	var route := [Vector3(-5.2, 0.8, 2.2), Vector3(-5.2, 0, 0.0), Vector3(-5.6, 0, -2.4), Vector3(-6.5, 0, -5.0)]
	player.global_position = inn.to_global(route[0]) + Vector3.UP * 0.5
	await get_tree().create_timer(0.5).timeout
	for i in range(1, route.size()):
		var b: Vector3 = inn.to_global(route[i])
		for f in 500:
			var to := Vector3(b.x - player.global_position.x, 0, b.z - player.global_position.z)
			if to.length() < 0.2:
				break
			player.look_at(player.global_position + to)
			Input.action_press("forward")
			await get_tree().physics_frame
		Input.action_release("forward")
		var l := inn.to_local(player.global_position)
		var tr := SnowTrails.inst
		var gy := tr.ground_at(player.global_position.x, player.global_position.z)
		var q := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 0.3, player.global_position + Vector3.DOWN * 0.3)
		q.exclude = [player.get_rid()]
		var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
		print("  under: ", hit.collider.name if not hit.is_empty() else "nothing", " trail ", tr.depth_at(player.global_position.x, player.global_position.z))
		print("  queue: gather %d jobs %d task %d" % [tr._gather.size(), tr._jobs.size(), tr._task])
		var ci := floori(player.global_position.x / SnowTrails.CELL)
		var cj := floori(player.global_position.z / SnowTrails.CELL)
		var key := Vector2i(floori(float(ci) / SnowTrails.GT), floori(float(cj) / SnowTrails.GT))
		var raw: PackedFloat32Array = tr._raw.get(key, PackedFloat32Array())
		if raw.is_empty():
			print("  raw: no tile ", key, " tiles ", tr.tiles.size())
		else:
			var o := ((cj - key.y * SnowTrails.GT) * SnowTrails.GT + ci - key.x * SnowTrails.GT) * 5
			print("  raw: snow %.3f blocker %.3f  inn at %s" % [raw[o], raw[o + 4], inn.global_transform.origin])
		print("leg %d at %s placed %s sink %.2f ground %.3f keeper y %.3f snow %s" % [i, l, kp.get("placed") if kp else "?", float(player.get("sink")), gy, player.global_position.y, tr.is_snow(player.global_position)])
	print("n: storm %s event %s clock %.1f amt %.2f ring %s" % [GameState.n.get("storm"), GameState.n.get("event"), SnowTrails.inst.clock, Snowfall.amt, SnowTrails.inst.ring.visible])
	var pcam := player.get("cam") as Camera3D
	pcam.make_current()
	player.rotation.y += PI
	pcam.rotation.x = -0.7
	for f in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("pw_own_eye.png"))
	await _shot("pw_side_a", Vector3(-6.0, 1.7, 4.5), Vector3(-5.2, 0, 0.0), 4)
	await _shot("pw_side_b", Vector3(-3.0, 1.7, 6.0), Vector3(-5.5, 0, 0.0), 4)
	await _shot("pw_path", Vector3(-7.5, 1.6, -6.5), Vector3(-5.0, 0, -1.0), 4)

