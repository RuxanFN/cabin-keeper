extends Node
## `--inn --check --only zip`: the zipline (zipline.gd). Its tower still stands where the script says, nothing solid is in the way of the seat and its
## rider, and it is mended and ridden as a player would: three clamps, the winch, the seat, home, with the truck in its bay.

func run(world: Node, p: CharacterBody3D):   # untyped: a script error comes back as null, which fails the part
	world.add_child(self)
	var g0: Dictionary = GameState.g.duplicate(true)
	var at := p.global_transform
	var car: VehicleBody3D = world.car
	var car_at := car.global_transform
	var z: Zipline = get_tree().get_first_node_in_group("zipline")
	var why = "there is no zipline" if z == null else await _run(world, p, z, car)
	if z:
		z.auto = Vector2.INF
		if p.seated:
			z.get_off()
	GameState.g = g0
	if z:
		z.refresh()
	car.global_transform = car_at
	p.global_transform = at
	queue_free()
	return why


func _run(world: Node, p: CharacterBody3D, z: Zipline, car: VehicleBody3D):
	var tower: Transform3D = world.road.props_at.tower[0]
	if tower.origin.distance_to(Zipline.TOWER.origin) > 0.01 or tower.basis.x.distance_to(Zipline.TOWER.basis.x) > 0.01:
		return "the lookout tower has moved to %s: put it in Zipline.TOWER" % tower
	var wait := func(t): await get_tree().create_timer(t).timeout
	GameState.g["zip"] = 0
	z.refresh()
	var space := z.get_world_3d().direct_space_state
	var ground: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(z.to_global(Zipline.LAND + Vector3(2.0, 2, 1)), z.to_global(Zipline.LAND + Vector3(2.0, -2, 1))))
	if ground.is_empty() or absf(ground.position.y - z.to_global(Zipline.LAND).y) > 0.25:
		return "the landing is at %s, the ground at %s" % [Zipline.LAND, ground.get("position")]
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.6, 2.1, 0.6)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	var l := 2.6
	while l < Zipline.length() - 2.9:
		q.transform = Transform3D(Basis.looking_at(Zipline.way()), z.to_global(Zipline.at(l)) + Vector3.DOWN * 1.15)
		for hit in space.intersect_shape(q, 2):
			return "%s is in the way %.0f m along, at %s" % [hit.collider.get_path(), l, q.transform.origin]
		l += 0.4
	var near := func(u: Usable, off: Vector3): p.global_position = u.global_position + off
	var uses: Array = []
	for n in [z.jetty, z.land, z._swing]:
		uses.append(n.get_children().filter(func(c): return c is Usable)[0])
	near.call(uses[2], Vector3(0, 0, 0.5))
	if uses[2].prompt_for(p) != "":
		return "the seat offers '%s' before the cable is mended" % uses[2].prompt_for(p)
	near.call(uses[1], Vector3(0.8, -0.8, 0))
	if not uses[1].prompt_for(p).contains("lookout tower"):
		return "the winch says '%s' while the far end is loose" % uses[1].prompt_for(p)
	near.call(uses[0], Vector3(0, -1.1, 0))
	for i in Zipline.CLAMPS:
		if not uses[0].prompt_for(p).begins_with("E: "):
			return "clamp %d is not offered (%s)" % [i + 1, uses[0].prompt_for(p)]
		uses[0].interact(p)
		await wait.call(0.5)
	if Zipline.state() != Zipline.CLAMPS or uses[0].prompt_for(p) != "" or not uses[1].takes_press():
		return "after the clamps it is at %d" % Zipline.state()
	# the winch, held as a player holds it
	p.global_position = z.land.global_transform * Vector3(1.75, 0.1, 0.1)
	await wait.call(0.4)
	var to: Vector3 = uses[1].global_position - p.cam.global_position
	p.rotation.y = atan2(-to.x, -to.z)
	p.cam.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await wait.call(0.3)
	Input.action_press("interact")
	await wait.call(Zipline.TURNS + 1.0)
	Input.action_release("interact")
	if Zipline.state() != Zipline.READY:
		return "holding E at the winch wound %.2f of it in (aimed at %s)" % [z.turn, p._target]
	await wait.call(0.2)
	# the ride
	car._put(Transform3D(Basis(), z.jetty.global_position + Vector3(14, -13.0, 14)))
	p.global_position = z.jetty.global_transform * Vector3(0, 0.1, 0.4)
	await wait.call(0.2)
	uses[2].interact(p)
	if not Zipline.riding or not p.seated:
		return "E on the seat did not sit the keeper down"
	z.auto = Vector2.ZERO
	var t := 0.0
	var fast := 0.0
	while not z.arrived and t < 90.0:
		await get_tree().physics_frame
		t += z.get_physics_process_delta_time()
		fast = maxf(fast, z.v)
		if absf(z._tilt.x) > 0.6 or absf(z._tilt.y) > 0.4:
			return "the seat swings %s, %.0f m along" % [z._tilt, z.s]
	if not z.arrived or t < 15.0 or t > 60.0:
		return "%.0f s got it to %.0f of %.0f m, %.1f m/s at most" % [t, z.s, Zipline.length(), fast]
	print("zipline: %.0f m in %.1f s, %.1f m/s at most" % [Zipline.length(), t, fast])
	z.get_off()
	z.auto = Vector2.INF
	await wait.call(0.8)
	if p.seated or not p.is_on_floor() or p.global_position.distance_to(z.land.global_position) > 3.0:
		return "it left the keeper at %s, on the floor: %s" % [p.global_position, p.is_on_floor()]
	if car.global_position.distance_to(world.get_parent().BAY) > 2.0:
		return "the truck is at %s, not in its bay" % car.global_position
	p.global_position = z.land.global_position + Vector3(0, 0.3, 40)
	await wait.call(0.3)
	if z.arrived or z.s != Zipline.START:
		return "the seat did not go back up"
	return ""
