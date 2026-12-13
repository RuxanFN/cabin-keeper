extends Node
## Dev helper: `godot --path godot -- --inn --qa-edge-shots <dir>` stands the keeper off the road at several distances each
## side, looking away from it, and saves edge_<along>_<side>_<dist>.png: what the walkable far terrain looks like up close.

var dir := ""


func _ready() -> void:
	while get_parent().get_node_or_null("World") == null:
		await get_tree().process_frame
	var w: World = get_parent().get_node("World")
	w.keep_town = true
	while w.road == null or w.town == null:
		await get_tree().process_frame
	NightClock.hold = 7.0
	for _k in 30:
		await get_tree().physics_frame
	var road: Node3D = w.road
	var space := get_viewport().world_3d.direct_space_state
	var pl := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var only := OS.get_environment("QA_DISTS")
	var dists := [40.0, 80.0, 130.0] if only == "" else Array(only.split(",")).map(func(s): return float(s))
	for f in [0.15, 0.35, 0.55, 0.8]:
		var i := int(road.path.size() * f)
		var a: Vector3 = road.to_global(road.path[i])
		var side: Vector3 = (road.to_global(road.path[i + 1]) - a).cross(Vector3.UP).normalized()
		for sgn in [-1.0, 1.0]:
			for d: float in dists:
				var p: Vector3 = a + side * d * sgn
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, 600, p.z), Vector3(p.x, -300, p.z)))
				if hit.is_empty():
					print("QA EDGE %d %+d %d: no ground" % [i, sgn, d])
					continue
				pl.global_position = hit.position + Vector3.UP * 0.1
				pl.velocity = Vector3.ZERO
				pl.rotation.y = atan2(side.x * sgn, side.z * sgn) + PI
				pl.cam.rotation.x = -0.12
				for _k in 20:
					await get_tree().physics_frame
				if OS.get_environment("QA_WALK") != "":   # walk on outward till stopped: where the keeper may go ends
					Input.action_press("forward")
					var last := pl.global_position
					for _k in 1200:
						await get_tree().physics_frame
						if _k % 60 == 59:
							if pl.global_position.distance_to(last) < 0.3:
								break
							last = pl.global_position
					Input.action_release("forward")
					print("QA EDGE walk %d %+d from %d: stopped %.0f m off the road, y %.1f" % [i, sgn, d, Vector2(pl.global_position.x - a.x, pl.global_position.z - a.z).length(), pl.global_position.y])
				await RenderingServer.frame_post_draw
				var name := "edge_%d_%s_%d.png" % [i, "L" if sgn < 0 else "R", d]
				get_viewport().get_texture().get_image().save_png(dir.path_join(name))
				print("QA EDGE %s at %s" % [name, pl.global_position])
	get_tree().quit()
