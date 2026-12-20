class_name CheckTownReact
## Town people noticing the keeper's car, horn and storms (town_react.gd), part of `-- --inn --check`. Bodies and the car
## are stand-ins put at the first crossing, with the crowd's own spawning off.

const SECS := 5.0


static func run(life: TownLife, player: Node3D) -> String:
	var at := player.global_position
	var event = GameState.n.get("event", "")
	life.crowd.enable(false)
	NightClock.hold = 16.0
	var why = await _run(life, player)   # untyped: a script error inside returns null
	for w in life.crowd.live.duplicate():
		life.crowd._free(w, "checked")
	if life.react.car != null and is_instance_valid(life.react.car) and life.react.car.name == "StandInCar":
		life.react.car.free()
	life.react.car = null
	GameState.n.event = event
	NightClock.hold = -1.0
	life.crowd.enable(true)
	player.global_position = at
	return why if why is String else "town react: the check stopped on a script error"


static func _walker(life: TownLife, at: Vector3, phase: String) -> Guest:
	var c := life.crowd
	var w := c._body()
	w.global_position = at
	c.live.append(w)
	c._st[w] = {"phase": phase, "spot": {"name": "qa", "shop": "", "pose": "stand", "yaw": 0.0, "pos": w.position}, "t": 999.0, "wave": 0.0,
		"sit_k": -1.0, "speed": 0.9, "idle": TownIdle.fresh()}
	return w


static func _car(life: TownLife, at: Vector3, v: Vector3) -> void:
	if life.react.car != null and is_instance_valid(life.react.car) and life.react.car.name == "StandInCar":
		life.react.car.free()
	var car := RigidBody3D.new()
	car.name = "StandInCar"
	car.gravity_scale = 0.0
	car.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	car.can_sleep = false
	life.add_child(car)
	car.global_position = at
	car.linear_velocity = v
	life.react.car = car


static func _run(life: TownLife, player: Node3D):
	var tree := player.get_tree()
	var hz := Engine.physics_ticks_per_second / Engine.time_scale   # physics frames in a game second: --check runs at time_scale 4
	var c := life.crowd
	var nav: TownNav = life._nav()
	var a := nav.to_global(nav.crossings[0][0])
	var b := nav.to_global(nav.crossings[0][1])
	var over := (b - a).normalized()
	var along := Vector3(-over.z, 0, over.x).normalized()
	player.global_position = a - over * 14.0 + Vector3(0, 0.3, 0)
	_car(life, a + along * 300.0, Vector3.ZERO)

	# the horn
	var w := _walker(life, a, "linger")
	for _k in int(hz * 0.5):
		await tree.physics_frame
	life.honked(w.global_position + Vector3(40, 0, 0))
	if w.get_parent() == null or c._st[w].idle.eye_t > 0.0:
		return "town react: a horn 40 m off was heard"
	c._st[w].idle.merge({"do": "watch", "left": 5.0}, true)   # even someone looking at their watch
	var side := w.global_basis.x.normalized()
	life.react.honk_at = -1e9
	life.honked(w.global_position + side * 8.0)
	for _k in int(hz * 1.2):
		await tree.physics_frame
	if w.head.rotation.y < 0.4:
		return "town react: nobody looked round at the horn (head %.2f)" % w.head.rotation.y
	c._st[w].idle.say = 0.0
	for _i in 10:
		life.honked(w.global_position + side * 8.0)
		if c._st[w].idle.word != "":
			return "town react: words again for a horn held on"
	c._free(w, "checked")

	# the kerb: wait for a moving car, then cross
	w = _walker(life, a, "walk")
	w.path = [w.position, life.to_local(b)]
	w.walk = null
	_car(life, (a + b) * 0.5 - along * 24.0, along * 8.0)
	for _k in int(hz * 2.0):
		await tree.physics_frame
	if w.global_position.distance_to(a) > 1.0:
		return "town react: a walker stepped out in front of the car (%.1f m)" % w.global_position.distance_to(a)
	for _k in int(hz * SECS):
		await tree.physics_frame
	if is_instance_valid(w) and w.global_position.distance_to(a) < 1.5:
		return "town react: the car went by and the walker still waits"
	c._free(w, "checked")

	# a parked car holds nobody
	w = _walker(life, a, "walk")
	w.path = [w.position, life.to_local(b)]
	w.walk = null
	_car(life, (a + b) * 0.5 - along * 6.0, Vector3.ZERO)
	for _k in int(hz * SECS):
		await tree.physics_frame
	if w.global_position.distance_to(a) < 1.5:
		return "town react: a parked car holds a walker at the kerb"
	c._free(w, "checked")

	# in the car's line: out of it before it comes
	w = _walker(life, (a + b) * 0.5, "linger")
	_car(life, (a + b) * 0.5 - along * 20.0, along * 8.0)
	var off := 99.0
	for _k in int(hz * 4.0):
		await tree.physics_frame
		var d: Vector3 = w.global_position - life.react.car.global_position
		if absf(d.dot(along)) < 1.0:
			off = minf(off, absf(d.dot(over)))
	if off < 1.6 or off > 90.0:
		return "town react: the car passed %.1f m from someone in the road, want 1.6" % off
	c._free(w, "checked")

	# a storm
	GameState.n.event = "calm"
	if life.stormy() or c.wanted(16.0) != 12:
		return "town react: a calm night counts as a storm"
	GameState.n.event = "blizzard"
	if not life.stormy() or c.wanted(16.0) != 6 or c.wanted(25.0) != 1:
		return "town react: a blizzard does not thin the crowd"
	for s in c.spots(16.0):
		if s.pose == "sit" or s.name == "bridge_rail":
			return "town react: off to %s in a blizzard" % s.name
	return ""
