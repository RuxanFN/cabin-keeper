class_name CheckTrain
## The `train` part of the checks (check_run.gd): the valley train (valley_train.gd) runs on its hours and only then, stays on
## its line, and starts and ends inside the mountains. Drives the clock through n.day / n.time and ticks the train by hand.

static func run(train: ValleyTrain, player: Node3D) -> String:
	var n: Dictionary = GameState.n
	var was := [n.get("day"), n.get("time"), n.get("live"), n.get("event"), NightClock.hold, player.global_position, train.dir]
	train.set_process(false)
	n.live = false   # the clock stands still under us
	n.event = ""
	NightClock.hold = -1.0
	player.global_position = train.to_global(Vector3(0, -500, 0))
	var why := _wrong(train, player)
	train._stop()
	train._last_h = -1.0
	train.dir = was[6]
	train.set_process(true)
	n.day = was[0]
	n.time = was[1]
	n.live = was[2]
	n.event = was[3]
	NightClock.hold = was[4]
	player.global_position = was[5]
	return why


static func _at(train: ValleyTrain, h: float) -> void:
	GameState.n.day = minf(h, 20.0)
	GameState.n.time = maxf(0.0, h - 20.0) / NightClock.NIGHT_HOURS * GameState.NIGHT_LEN
	train.tick(0.0)


## Over the whole day in small steps: the hours it started at, each crossing run out at once.
static func _day(train: ValleyTrain) -> Array:
	var out := []
	train._last_h = -1.0
	for i in 1200:
		var h := 5.0 + i * 0.02 + 0.01
		_at(train, h)
		if train.running:
			out.append(roundf(h))
			train.tick(1000.0)
	return out


static func _wrong(train: ValleyTrain, player: Node3D) -> String:
	if train.cars.size() < 2 or train.cars[0].wheels.is_empty():
		return "train: the model has %d vehicles, or no wheels" % train.cars.size()
	var total := train.track_s[-1]
	if train.mouths.x < train.length + 1.0 or total - train.mouths.y < train.length + 1.0:
		return "train: %.0f m of train does not fit inside the mountain (%.0f and %.0f m)" % [train.length, train.mouths.x, total - train.mouths.y]
	var space := train.get_world_3d().direct_space_state
	for s in range(ceili(train.mouths.x), int(train.mouths.y), 5):   # the bridge is under the whole line, and solid
		var at := train.to_global(train.point(s))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.6))
		if hit.is_empty():
			return "train: no bridge under the track %d m along" % s
	var hill := train.get_tree().root.find_child("Vista_ridge0", true, false) as MeshInstance3D   # the hillside each tunnel goes into, over its roof and never in its bore
	var land := hill.mesh.generate_triangle_mesh()
	for way in [[train.mouths.x, -1.0], [train.mouths.y, 1.0]]:
		for d in [[-1.0, -40.0, -0.5], [12.0, 8.4, 200.0], [30.0, 8.4, 200.0]]:   # m in from where the bore goes black, how high over the rail the hill may be there
			var rail: Vector3 = hill.to_local(train.to_global(train.point(way[0] + way[1] * d[0])))
			var top := land.intersect_ray(rail + Vector3.UP * 300.0, Vector3.DOWN)
			var up: float = top.position.y - rail.y if not top.is_empty() else -INF
			if up < d[1] or up > d[2]:
				return "train: the hill is %.1f m over the rail, %.0f m into the tunnel at %.0f m" % [up, d[0], way[0]]
	var lamps := train.bridge_lights.multimesh.instance_count
	if lamps < 900:
		return "train: only %d lights on the bridge" % lamps
	for n in ["ViaductN0", "ViaductF0"]:   # their light, baked on the stone
		var uv2 = (train.find_child(n, true, false) as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
		if uv2 == null or not Array(uv2).any(func(v): return v.x > 0.3):
			return "train: no string light baked on %s" % n
	var stone: ShaderMaterial = (train.find_child("ViaductN0", true, false) as MeshInstance3D).get_surface_override_material(0)
	for h in [[12.0, 0.0], [23.0, ValleyTrain.LAMPLIGHT]]:
		_at(train, h[0])
		if not is_equal_approx(stone.get_shader_parameter("lamplight"), h[1]):
			return "train: the bridge's glow is %s at %s h" % [stone.get_shader_parameter("lamplight"), h[0]]
	if stone.get_shader_parameter("haze_from") != ValleyTrain.CLEAR:
		return "train: the bridge is hazed nearer than the ground round it"
	var got := _day(train)
	if got != ValleyTrain.SLOTS:
		return "train: a day should start one crossing at each of %s, got %s" % [ValleyTrain.SLOTS, got]
	GameState.n.event = "blizzard"
	got = _day(train)
	GameState.n.event = ""
	if not got.is_empty():
		return "train: it ran in a blizzard, at %s" % [got]
	var worst := 0.0
	for way in 2:   # once each way
		var whistles := [0]
		var count := func(_late): whistles[0] += 1
		train.whistled.connect(count)
		train._last_h = -1.0
		_at(train, 7.99)
		_at(train, 8.01)
		if not train.running:
			return "train: none at 8 AM"
		if not _inside(train, train.dir):
			return "train: it did not start wholly inside the mountain"
		var d := train.dir
		var ticks := 0
		var loudest := -80.0
		while train.running and ticks < 2000:
			train.tick(0.25)
			ticks += 1
			if train.roll.playing:
				loudest = maxf(loudest, train.roll.volume_db)
			for c in train.cars:
				for w in c.wheels:
					var foot: Vector3 = c.node.transform * Vector3(w[2].x, w[2].y - w[3], w[2].z)
					worst = maxf(worst, train.nearest(foot).x)
		train.whistled.disconnect(count)
		if train.running or train.cars.any(func(c): return c.node.visible) or train.steam.emitting:
			return "train: still there after its crossing"
		if not _inside(train, -d):
			return "train: it did not end wholly inside the far mountain"
		if train.dir != -d:
			return "train: it did not turn round"
		if loudest < -60.0 or train.roll.playing:
			return "train: its rolling was not heard, or went on after it (loudest %.0f dB)" % loudest
		if whistles[0] != 1:
			return "train: %d whistles in a crossing" % whistles[0]
	print("train: %d vehicles, %.0f m long, wheels at most %.1f cm off the line" % [train.cars.size(), train.length, worst * 100.0])
	if worst > 0.05:
		return "train: a wheel %.1f cm off the line" % (worst * 100.0)
	train._last_h = -1.0
	_at(train, 12.99)
	_at(train, 13.01)
	train.tick(20.0)
	NightClock.hold = 14.0
	train.tick(0.1)
	if train.running or train.cars.any(func(c): return c.node.visible):
		return "train: a hold sweep left it out on the line"
	for h in [7.9, 8.1, 12.9, 13.1]:
		NightClock.hold = h
		train.tick(0.1)
		if train.running:
			return "train: one started during a hold sweep"
	NightClock.hold = -1.0
	_at(train, 13.1)
	if train.running:
		return "train: one started as the sweep ended"
	# the keeper on the line: a running train stops short, and none starts
	_at(train, 15.99)
	_at(train, 16.01)
	var mid := total * 0.5   # the same from either end
	player.global_position = train.to_global(train.point(total * 0.5) + Vector3.UP * 0.1)
	train.tick(1000.0)
	if not train.running or train.u > mid - 2.0 or train.u < mid - 6.0:
		return "train: it did not stop short of the keeper (front %.0f m, keeper %.0f m)" % [train.u, mid]
	train._stop()
	got = _day(train)
	if not got.is_empty():
		return "train: it started with the keeper on the line, at %s" % [got]
	return ""


## Every vehicle wholly beyond the mouth it starts from, going `way`.
static func _inside(train: ValleyTrain, way: int) -> bool:
	for c in train.cars:
		var s := train.nearest(c.node.position).y
		if (way > 0 and s + c.half > train.mouths.x) or (way < 0 and s - c.half < train.mouths.y):
			return false
	return true
