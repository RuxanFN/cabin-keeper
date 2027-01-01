class_name TaxiCall
## When the taxi home (taxi_home.gd) can be called, and the call. On its own, and that one loaded by its path: the truck's own script asks here,
## and the town's traffic is built on the truck's scripts.

const COST := 15

static var _calling := false


static func in_town(world: Node, at: Vector3) -> bool:
	return world != null and world.road != null and (world.road.town_at.affine_inverse() * at).x > -30.0


static func can_call(car: Node3D) -> bool:
	if not GameState.g.get("droveHome", false) or GameState.n.get("open", false) or GameState.tut_active() or _calling:
		return false
	var world := car.get_parent().get_node_or_null("World")
	return in_town(world, car.global_position) and world.town != null and car.get_tree().get_first_node_in_group("taxi") == null


## What the truck's prompt says of it, or "".
static func offer(car: Node3D) -> String:
	return "  (T: taxi home, %d coins)" % COST if can_call(car) else ""


## Whether that prompt is up: the keeper looks at the truck.
static func looked_at(car: Node3D) -> bool:
	var p := car.get_tree().get_first_node_in_group("player")
	return p != null and p._target == car.seat and can_call(car)


## T, looking at the truck.
static func call_from(car: Node3D) -> void:
	if not can_call(car):
		return
	var tree := car.get_tree()
	if int(GameState.g.coins) < COST:
		tree.call_group("hud", "note", "The taxi home costs %d coins." % COST)
		return
	_calling = true
	var world := car.get_parent().get_node("World")
	var script: GDScript = load("res://scripts/taxi_home.gd")
	var made := []
	var job := Job.start(func(): made.append(script.new(world)))   # its model takes a while: not on a frame
	while not Job.done(job):
		await tree.process_frame
	Job.finish(job)
	_calling = false
	if is_instance_valid(world) and world.is_inside_tree():
		world.add_child(made[0])
	else:
		made[0].free()
