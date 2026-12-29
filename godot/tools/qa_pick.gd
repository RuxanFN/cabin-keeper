extends Node
## Dev helper: `godot_console --path godot -- --inn --qa-pick` stands the keeper 1.0 to 1.8 m from every Usable that has a prompt, aims the
## crosshair at it and prints which Usable the keeper's look ray actually picks (`QA PICK ok / WRONG / NONE`). Interaction should not need an
## exact spot. Uses the scene's own player, so it moves them; the labels depend on the state (hands, fire, night), run it on a fresh night.

var player: Node3D
var ok := 0
var wrong := []
var none := []


func _ready() -> void:
	if Engine.has_meta("qa_pick"):
		queue_free()
		return
	Engine.set_meta("qa_pick", true)
	run.call_deferred()


func _floor_y(x: float, z: float, y0: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, y0 + 0.6, z), Vector3(x, y0 - 3.0, z), 1)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else INF


func _try(u: Usable) -> String:
	var p := u.pick_point()
	for d: float in [1.2, 1.6, 1.0, 1.8]:
		for k in 8:
			var a := k * TAU / 8.0
			var x: float = u.global_position.x + cos(a) * d
			var z: float = u.global_position.z + sin(a) * d
			var fy := _floor_y(x, z, u.global_position.y)
			if fy == INF or absf(fy - (u.global_position.y - u.pick_height)) > 1.6 and fy > u.global_position.y + 0.3:
				continue
			player.global_position = Vector3(x, fy + 0.05, z)
			var xf := Transform3D(Basis(), player.global_position)
			if player.test_move(xf, Vector3.ZERO):
				continue
			var eye := Vector3(x, fy + 1.62, z)
			if not Usable.sees(player, eye, p, u.depth):
				continue   # from behind a wall it rightly offers nothing
			player.rotation = Vector3(0, atan2(-(p.x - x), -(p.z - z)), 0)
			player.cam.rotation = Vector3(atan2(p.y - eye.y, Vector2(p.x - x, p.z - z).length()), 0, 0)
			await get_tree().physics_frame
			await get_tree().physics_frame
			if player.global_position.distance_to(Vector3(x, fy + 0.05, z)) > 0.3:
				continue   # shoved away by something
			if player._target == u:
				return "ok"
			if player._target == null:
				return "NONE"
			return "WRONG -> %s '%s'" % [player._target.get_path(), player._target.prompt_for(player, 1.5) if player._target is Usable else "?"]
	return "unreachable"


func run() -> void:
	await get_tree().create_timer(6.0).timeout
	player = get_tree().get_first_node_in_group("player")
	GameState.ui_open = false
	var list := []
	for n in get_tree().get_nodes_in_group("interactables"):
		if n is Usable and n.is_inside_tree() and n.label.is_valid():
			list.append(n)
	print("QA PICK %d usables" % list.size())
	var shown := 0
	for u in list:
		player.global_position = u.global_position + Vector3(0, 0.1, 1.2)
		await get_tree().physics_frame
		var t: String = u.label.call()
		if t == "" and not u.prompt_for(player, 1.5):
			continue
		shown += 1
		var r: String = await _try(u)
		print("QA PICK %-7s %s '%s' %s" % [r.split(" ")[0], u.get_path(), t, r if r.begins_with("WRONG") else ""])
		if r == "ok":
			ok += 1
		elif r.begins_with("WRONG"):
			wrong.append(u.get_path())
		elif r == "NONE":
			none.append(u.get_path())
	print("QA PICK DONE: %d with a prompt, %d picked right, %d wrong, %d none" % [shown, ok, wrong.size(), none.size()])
	get_tree().quit()
