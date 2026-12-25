class_name CheckHighway
## The `highway` part of the checks (check_run.gd): the highway beyond the town (mountain_highway.gd) is solid under its whole open
## line, no fog reaches it, its lanterns light it after dark and not by day, and its cars (highway_traffic.gd) keep to their lanes, apart,
## as many as the hour and the weather want, coming and going only inside the tunnels.

static func run(hw: MountainHighway) -> String:
	var n: Dictionary = GameState.n
	var was := [n.get("day"), n.get("time"), n.get("live"), n.get("event"), NightClock.hold]
	n.live = false   # the clock stands still under us
	NightClock.hold = -1.0
	var why := _wrong(hw)
	n.day = was[0]
	n.time = was[1]
	n.live = was[2]
	n.event = was[3]
	NightClock.hold = was[4]
	hw._process(0.0)
	hw.traffic.keeper = Vector2.INF
	hw.traffic.fill()
	hw.traffic._place()
	return why


static func _wrong(hw: MountainHighway) -> String:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MountainHighway.LINE))
	var space := hw.get_world_3d().direct_space_state
	for i in range(ceili(data.mouths[0] / 2.0) + 1, int(data.mouths[1] / 2.0) - 1, 2):   # a point every 2 m
		var s := i * 2.0
		var at := hw.to_global(hw.line[i])
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 0.6))
		if hit.is_empty():
			return "highway: no road under its line %.0f m along" % s
		if hit.position.y > at.y + 0.3:
			return "highway: something lies %.1f m over the road %.0f m along" % [hit.position.y - at.y, s]
	var over: Array[Vector3] = [hw.line[150] + Vector3(0, 90, 160), hw.line[150] + Vector3(0, 60, 100), hw.line[150], hw.line[150] + Vector3(0, -40, -90)]
	if hw.short_of(over).size() != 2:
		return "highway: an avalanche coming down on it is not stopped short"
	if hw.lanterns.multimesh.instance_count < 600:   # two lanterns at each tunnel mouth, the rest on the strings
		return "highway: only %d lanterns and bulbs" % hw.lanterns.multimesh.instance_count
	var stone: ShaderMaterial = (hw.find_child("HighwayF0", true, false) as MeshInstance3D).get_surface_override_material(0)
	for w in [[12.0, "", 0.0], [23.0, "fog", MountainHighway.LAMPLIGHT]]:
		GameState.n.day = minf(w[0], 20.0)
		GameState.n.time = maxf(0.0, w[0] - 20.0) / NightClock.NIGHT_HOURS * GameState.NIGHT_LEN
		GameState.n.event = w[1]
		hw._process(0.0)
		if stone.get_shader_parameter("haze_k") != 0.0:
			return "highway: fog on it at %s h" % w[0]
		if not is_equal_approx(stone.get_shader_parameter("lamplight"), w[2]) or hw.lanterns.visible != (w[2] > 0.0) or not is_equal_approx(hw.bulbs.get_shader_parameter("level"), signf(w[2])):
			return "highway: its lantern light is %s at %s h" % [stone.get_shader_parameter("lamplight"), w[0]]
	return _traffic(hw.traffic)


static func _hour(h: float, event: String) -> void:
	GameState.n.day = minf(h, 20.0)
	GameState.n.time = maxf(0.0, h - 20.0) / NightClock.NIGHT_HOURS * GameState.NIGHT_LEN
	GameState.n.event = event


static func _traffic(t: HighwayTraffic) -> String:
	t.rng.seed = 7
	t.keeper = Vector2.INF
	var whole := t.to - t.from
	for w in [[12.0, "", 12.0], [19.0, "", 18.0], [23.5, "", 7.0], [27.0, "", 1.5], [19.0, "fog", 9.0], [19.0, "blizzard", 1.0]]:   # hour, weather, how many
		_hour(w[0], w[1])
		for i in 400:   # 40 s: those of the hour before are through
			t.tick(0.1)
		var sum := 0.0
		for i in 6000:   # ten minutes
			t.tick(0.1)
			for l in 2:
				var lane: Array = t.lanes[l]
				sum += lane.size() / 6000.0
				for j in lane.size():
					var c: Dictionary = lane[j]
					if j > 0 and lane[j - 1].u - lane[j - 1].half < c.u + c.half + 2.0:
						return "highway: a %s runs into a %s at %s h" % [c.kind, lane[j - 1].kind, w[0]]
					if w[1] == "blizzard" and c.kind != "Plow":
						return "highway: a %s is out in a blizzard" % c.kind
				if not lane.is_empty() and (lane[0].u > whole + 4.0 or lane[-1].u < 0.0):
					return "highway: a car is past the tunnels' dark ends"
		if absf(sum - w[2]) > maxf(0.8, w[2] * 0.2):
			return "highway: %.1f cars on it at %s h %s, not about %s" % [sum, w[0], w[1], w[2]]
	_hour(23.0, "")
	t.fill()
	for l in 2:
		for c in t.lanes[l]:
			var xf := t.transform_of(l, c)
			var wide: float = t.kinds[c.kind].wide
			for sd in [-1.0, 1.0]:   # both sides over the asphalt, on its own side of the yellow line
				var off := INF
				for e in [-1.0, 0.0, 1.0]:
					var p: Vector3 = xf * Vector3(e * c.half, 0.0, sd * wide)
					for i in range(1, t.line.size()):
						var q := Geometry3D.get_closest_point_to_segment(p, t.line[i - 1], t.line[i])
						if p.distance_to(q) < 5.0:
							var x := (t.line[i] - t.line[i - 1]).normalized()
							off = (p - q).dot(x.cross(Vector3.UP).normalized()) * (1.0 if l == 0 else -1.0)
							if off < -0.15 or off > 3.95:
								return "highway: a %s is %.1f m off the middle line, out of its lane" % [c.kind, off]
							if absf(p.y - q.y) > 0.35:
								return "highway: a %s stands %.1f m off the road" % [c.kind, p.y - q.y]
							break
				if off == INF:
					return "highway: a %s is not on the road" % c.kind
	t._place()
	if t.lamps.visible_instance_count < 4:
		return "highway: %d car lights at 23 h" % t.lamps.visible_instance_count
	_hour(12.0, "")
	t._place()
	if t.lamps.visible_instance_count > 0:
		return "highway: car lights on at noon"
	_hour(19.0, "")
	t.keeper = Vector2(400.0, 1.5)   # someone in the eastbound lane
	for i in 900:
		t.tick(0.1)
		for c in t.lanes[0]:
			if c.u - c.half < 400.0 - t.from and c.u + c.half > 400.0 - t.from - 1.0 and i > 100:
				return "highway: a %s drives through the keeper" % c.kind
	if t.lanes[0].is_empty() or t.lanes[0][0].v > 0.1:
		return "highway: nobody waits for a keeper on the road"
	t.keeper = Vector2.INF
	for i in 100:
		t.tick(0.1)
	if t.lanes[0][0].v < 5.0:
		return "highway: they do not drive on once the keeper is off the road"
	return ""
