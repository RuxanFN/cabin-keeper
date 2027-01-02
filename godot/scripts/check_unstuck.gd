class_name CheckUnstuck
## The `unstuck` part of the checks (check_run.gd): the pause menu's own button puts a keeper buried in the ground, shut in a
## house, in the lake, seated indoors, in deep snow or fallen off the world on their feet close by, back along the way they
## walked where there is one; and at the wheel sets a tipped wagon back upright on the way it came, the keeper still driving.

static func run(world: World, player: CharacterBody3D) -> String:
	var tree := world.get_tree()
	var car := world.car
	var pace := Engine.time_scale
	Engine.time_scale = 1.0
	var was := player.global_transform
	var car_was := car.global_transform
	var why := await _pull_out(world, player)
	var kept := world.keep_town
	world.keep_town = true   # the keeper is put in one of its houses
	for i in 900:
		if world.town and world._reveal.is_empty() and world._wake.is_empty():
			break
		await tree.physics_frame
	if why == "":
		why = await _on_foot(world, player)
	world.keep_town = kept
	if why == "":
		why = await _driving(world, player)
	if car.driving:
		while car._blend:
			await tree.process_frame
		car.get_out()
		while car._blend:
			await tree.process_frame
	car._put(car_was)
	player.global_transform = was
	player.velocity = Vector3.ZERO
	await tree.create_timer(0.5).timeout
	Engine.time_scale = pace
	return why


## Off to the shops: from its bay, slept beside or come back to from far away, and through a deep lane at any frame rate, it pulls out.
static func _pull_out(world: World, p: CharacterBody3D) -> String:
	var tree := world.get_tree()
	var car := world.car
	var inn: Node3D = world.get_parent()
	var snow: DriveSnow = inn.find_children("DriveSnow", "", true, false)[0]
	var fps := Engine.max_fps
	var why := ""
	for c in [["as it stands", false, 0.0, 60], ["come back to", true, 0.0, 60], ["in deep snow at 30 fps", false, 1.0, 30], ["in deep snow at 240 fps", false, 1.0, 240]]:
		Engine.max_fps = c[3]
		var at: Vector3 = inn.BAY
		if c[2] > 0.0:   # on the lane, where the snow drags at it
			at = Vector3(Driveway.cx(30.0), 0.0, 30.0)
		car._put(Transform3D(Basis(Vector3.UP, PI + (Driveway.yaw_at(30.0) if c[2] > 0.0 else 0.0)), at))
		p.global_position = at + (Vector3(-90.0, 30.0, 0.0) if c[1] else Vector3(-2.4, 0.3, 0.0))
		p.velocity = Vector3.ZERO
		for i in 300:   # until it is asleep, if it is to be
			p.velocity = Vector3.ZERO
			if c[1]:
				p.global_position = at + Vector3(-90.0, 30.0, 0.0)
			await tree.physics_frame
		var slept := car.sleeping
		p.global_position = at + Vector3(-2.4, 0.3, 0.0)
		for i in snow.lv.size():
			snow.lv[i] = c[2]
		await tree.create_timer(0.6).timeout
		car.interact(p)
		while car._blend:
			await tree.process_frame
		car._engine_on = 1.0
		var from := car.global_position
		Input.action_press("forward")
		await tree.create_timer(6.0).timeout
		Input.action_release("forward")
		var far := Unstuck._flat(from, car.global_position)
		print("unstuck, pulling out %s: %.1f m in 6 s (slept %s, touching %s)" % [c[0], far, slept, car.get_colliding_bodies()])
		if why == "" and (far < 4.0 or c[1] and not slept):
			why = "unstuck: pulling out %s the truck gets %.1f m in 6 s (slept %s)" % [c[0], far, slept]
		car.linear_velocity = Vector3.ZERO
		await tree.create_timer(0.3).timeout
		car.get_out()
		while car._blend:
			await tree.process_frame
	Engine.max_fps = fps
	return why


static func _press(tree: SceneTree) -> void:
	var menu: PauseMenu = tree.get_first_node_in_group("hud").pause_menu
	menu.open()
	for b in menu.find_children("*", "MenuBtn", true, false):
		if (b as Button).text.to_lower() == "unstuck":
			(b as Button).pressed.emit()


## Put at `bad` (sat down there if `sit`) and the button pressed: "" if they are on their feet, free and within `far` m.
static func _try(world: World, p: CharacterBody3D, what: String, bad: Vector3, far: float, sit := false) -> String:
	var tree := world.get_tree()
	if sit:
		p.sit(bad, 0.0, 1.1)
	else:
		p.global_position = bad
		p.velocity = Vector3.ZERO
	if sit:
		await tree.create_timer(0.3).timeout
	_press(tree)
	var put := p.global_position
	await tree.create_timer(0.8).timeout
	print("unstuck, %s: %s -> %s, %.1f m" % [what, bad, p.global_position, Unstuck._flat(bad, p.global_position)])
	if tree.paused or GameState.ui_open:
		return "unstuck, %s: the pause menu stayed" % what
	if p.seated or p._shape.disabled:
		return "unstuck, %s: still sitting" % what
	if not p.is_on_floor() or p._wedged() or absf(p.global_position.y - put.y) > 0.4:
		return "unstuck, %s: put at %s, now at %s (on the floor %s)" % [what, put, p.global_position, p.is_on_floor()]
	if Unstuck._flat(bad, p.global_position) > far:
		return "unstuck, %s: put %.0f m away, at %s" % [what, Unstuck._flat(bad, p.global_position), p.global_position]
	return ""


static func _on_foot(world: World, p: CharacterBody3D) -> String:
	var inn := world.get_parent().get_node("Inn") as Node3D
	var lake := Lake.inst
	var c := LakeSink.road_valley()
	var edge := c
	for i in range(0, 60):   # out from the middle to a metre inside the open water's edge
		edge = c + Vector3(-i, 0, 0)
		if lake.open(edge) < 1.0:
			break
	edge.y = Lake.Y
	var yard := inn.to_global(Vector3(2.4, 0.3, 9.0))
	var house := world.town.find_child("house03", true, false) as Node3D
	var spots := [["under the yard", yard + Vector3.DOWN * 0.9, 3.0], ["in the lake", (lake.get_parent() as Node3D).to_global(edge), 8.0],
		["in the cabin's wall", inn.to_global(Vector3(-4.0, 0.1, 0.0)), 8.0], ["seated in the cabin", inn.to_global(Vector3(-2.5, 0.0, 0.93)), 8.0, true]]
	if house == null:
		return "unstuck: no house03 in the town"
	spots.append(["inside a house", house.to_global(Vector3(0, 0.3, -3.0)), 12.0])
	for s in spots:   # no way they walked: around them
		p.trail.clear()
		var bad := await _try(world, p, s[0], s[1], s[2], s.size() > 3)
		if bad != "":
			return bad
		if s[0] == "inside a house" and not Unstuck.clear(p, p.global_position):
			return "unstuck, inside a house: still shut in at %s" % p.global_position
	# a real walk, then buried at its end: back along it, and further back the second time
	p.global_position = yard
	p.rotation.y = PI
	p.velocity = Vector3.ZERO
	p.trail.clear()
	Input.action_press("forward")
	await world.get_tree().create_timer(4.0).timeout
	Input.action_release("forward")
	var walked: Array = p.trail.duplicate()
	if walked.size() < 4:
		return "unstuck: a 4 s walk left a trail of %d spots" % walked.size()
	var end := p.global_position
	var last := 0.0
	for i in 2:
		var bad := await _try(world, p, "after a walk, press %d" % (i + 1), end + Vector3.DOWN * 0.9 if i == 0 else p.global_position, 8.0)
		if bad != "":
			return bad
		var d := Unstuck._flat(end, p.global_position)
		if d < last + 1.0 or not walked.any(func(w): return Unstuck._flat(w, p.global_position) < 0.4):
			return "unstuck after a walk, press %d: %.1f m from its end at %s, not back along it" % [i + 1, d, p.global_position]
		last = d
	return await _try(world, p, "fallen off the world", end + Vector3.DOWN * 80.0, 8.0)


static func _driving(world: World, p: CharacterBody3D) -> String:
	var tree := world.get_tree()
	var car := world.car
	var road: Node3D = world.road
	var t: Vector3 = road.tangent(road.path_s[20])
	car._put(road.global_transform * Transform3D(Basis.looking_at(t), road.path[20]))
	car._trail.clear()
	p.global_position = car.to_global(Vector3(-1.6, 0.2, 0.5))
	await tree.create_timer(1.5).timeout
	car.interact(p)
	while car._blend:
		await tree.process_frame
	car._engine_on = 1.0
	Input.action_press("forward")
	await tree.create_timer(4.0).timeout
	Input.action_release("forward")
	var way: Array = car._trail.duplicate()
	if way.size() < 3:
		return "unstuck: the wagon's drive left a trail of %d spots" % way.size()
	var at := car.global_position
	car.global_transform = Transform3D(car.global_basis.rotated(car.global_basis.z.normalized(), PI / 2.0), at + Vector3.UP * 0.8)   # on its side
	car.linear_velocity = Vector3.ZERO
	await tree.create_timer(0.5).timeout
	_press(tree)
	await tree.create_timer(1.5).timeout
	var d := at.distance_to(car.global_position)
	print("unstuck, the wagon on its side: %.1f m back, up %.2f" % [d, car.global_basis.y.y])
	if car.global_basis.y.y < 0.9 or not car.driving or d < 3.0 or not way.any(func(w): return w.origin.distance_to(car.global_position) < 1.5):
		return "unstuck: the wagon on its side came back %.1f m off, up %.2f, driving %s" % [d, car.global_basis.y.y, car.driving]
	return ""
