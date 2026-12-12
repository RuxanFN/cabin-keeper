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
	# the keeper wades a curve across the yard; then look back down the trench, and down at the legs
	if player:
		var path := [Vector3(-6, 0, 10), Vector3(-5, 0, 8.5), Vector3(-3.5, 0, 7.4), Vector3(-1.8, 0, 7.2)]
		player.global_position = inn.to_global(path[0])
		for i in range(1, path.size()):
			var a: Vector3 = inn.to_global(path[i - 1])
			var b: Vector3 = inn.to_global(path[i])
			player.look_at(Vector3(b.x, player.global_position.y, b.z))
			var t := 0.0
			while t < 1.0:
				t += 0.04
				var p := a.lerp(b, t)
				player.global_position = Vector3(p.x, player.global_position.y, p.z)
				await get_tree().physics_frame
				await get_tree().physics_frame
		await get_tree().create_timer(1.0).timeout
		await _shot("wade_trench", Vector3(-1.0, 1.5, 6.3), Vector3(-5, 0.0, 9.5), 4)
		await _shot("wade_trench_low", Vector3(-1.4, 0.7, 7.9), Vector3(-5, 0.0, 9), 4)
		var pc := player.get("cam") as Camera3D
		if pc:
			pc.make_current()
			pc.rotation.x = -1.0
			for f in 6:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(dir.path_join("wade_legs.png"))
	get_tree().quit()
