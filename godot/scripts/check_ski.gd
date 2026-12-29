class_name CheckSki
## The old ski hill west of Pine Hollow (docs/superpowers/specs/2026-12-28-ski-hill-design.md), part of `-- --road --check` (alone: `--only ski`).


static func run(road: Node3D, player: CharacterBody3D) -> String:
	var at := player.global_position
	var yaw := player.rotation.y
	var keep := GameState.g.duplicate(true)
	var why = await _run(road, player)   # untyped: a script error inside returns null
	GameState.g = keep
	player.global_position = at
	player.rotation.y = yaw
	player.velocity = Vector3.ZERO
	if why == null:
		return "the ski hill's check stopped on a script error"
	return why


static func _run(road: Node3D, _player: CharacterBody3D) -> String:
	var why := _land(road)
	if why != "":
		return why
	return ""


## The ground's height at a world x, z; NAN where there is none.
static func _ground(road: Node3D, x: float, z: float) -> float:
	var hit := road.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 90, z), Vector3(x, -20, z), 1))
	return NAN if hit.is_empty() else hit.position.y


## The lot is level and the Pine Hollow road runs on to it without a step.
static func _land(road: Node3D) -> String:
	if not MapSites._all.has("ski"):
		return "the ski hill has no lot in map_sites.json"
	var c := MapSites.at("ski")
	var mid := _ground(road, c.x, c.y)
	if is_nan(mid):
		return "no ground in the middle of the ski lot"
	for i in 12:
		var q := c + Vector2.from_angle(i * TAU / 12.0) * 30.0
		var h := _ground(road, q.x, q.y)
		if is_nan(h) or absf(h - mid) > 0.25:
			return "the ski lot at %.0v is at %.2f, its middle at %.2f" % [q, h, mid]
	var way := [Vector2(-33, 129), Vector2(-46, 120), Vector2(-60, 121), Vector2(-72, 128), c]   # up the road's middle, over its turnaround, onto the lot
	var last := _ground(road, way[0].x, way[0].y)
	for k in way.size() - 1:
		for i in range(1, int(way[k].distance_to(way[k + 1])) + 1):
			var q: Vector2 = way[k].move_toward(way[k + 1], i)
			var h := _ground(road, q.x, q.y)
			if is_nan(h) or absf(h - last) > 0.3:
				return "the way into the ski lot steps from %.2f to %.2f at %.0v" % [last, h, q]
			last = h
	return ""
