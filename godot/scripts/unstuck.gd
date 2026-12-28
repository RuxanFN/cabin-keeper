class_name Unstuck
## The pause menu's "Unstuck": the keeper stands on solid ground close by. First back along the way they walked (`player.trail`,
## so never through a wall), the newest spot at least MIN_D off; with no trail near (just out of the car, put somewhere by a
## script), a free spot around them; else the nearest of the whole trail and the car's two sides; else the inn's hearth. Pressed
## again it goes further back. Sitting, sledding or in a boat they get up first; at the wheel the car goes back (drive_car.gd).

const MIN_D := 1.5
const NEAR := 30.0   ## m, flat: a trail spot farther off is not "close by"


## Returns what to tell the player.
static func go(tree: SceneTree) -> String:
	var p := tree.get_first_node_in_group("player") as CharacterBody3D
	if p == null:
		return ""
	var car := tree.get_first_node_in_group("player_car")
	if car and car.driving:
		return "The truck is back where it last drove well." if car.unstuck() else "Give the truck a moment."
	if p.seated:
		p.stand(p.global_position)   # the sled, the boats, the benches and the telescope all notice and let go
	var to := _spot(p, car)
	p.global_position = to
	p.velocity = Vector3.ZERO
	p.crouching = false
	p.reset_physics_interpolation()
	return "Back on solid ground."


static func _spot(p: CharacterBody3D, car: Node3D) -> Vector3:
	var at := p.global_position
	for i in range(p.trail.size() - 1, -1, -1):
		var s: Vector3 = p.trail[i]
		if s.distance_to(at) < MIN_D or _flat(s, at) > NEAR:
			continue
		var g := ground(p, s)
		if g != Vector3.INF:
			p.trail.resize(i + 1)   # what came after it led to where you were stuck
			return g
	var inn := p.get_parent().get_node_or_null("Inn") as Node3D
	for r in [1.5, 2.2, 3.0, 4.0, 5.5, 7.0]:
		for up in [0.5, 2.0]:   # 2: under a drift or sunk in the ground
			for k in 12:
				var a: float = TAU * k / 12.0
				var g := ground(p, at + Vector3(cos(a), 0, sin(a)) * r, up)
				if g != Vector3.INF and (_indoors(inn, at) and _indoors(inn, g) or clear(p, g)):
					return g
	var far: Array = p.trail.duplicate()
	if car:
		for x in [-1.6, 1.6]:
			far.append(car.to_global(Vector3(x, 0.15, 0.75)))
	far.sort_custom(func(a, b): return _flat(a, at) < _flat(b, at))
	for s in far:
		var g := ground(p, s)
		if g != Vector3.INF and g.distance_to(at) >= MIN_D:
			return g
	return inn.to_global(NightFlow.START_AT) + Vector3.UP * 0.05 if inn else at


## In the cabin itself, which has a door to walk out of.
static func _indoors(inn: Node3D, s: Vector3) -> bool:
	var l := inn.to_local(s) if inn else Vector3.INF
	return absf(l.x) < 4.2 and absf(l.z) < 3.2


## Some way off is open for 8 m: not shut in a house's front room or a hollow rock.
static func clear(p: CharacterBody3D, s: Vector3) -> bool:
	for k in 12:
		var from := s + Vector3.UP
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 12.0) * 8.0, p.collision_mask, [p.get_rid()])
		q.hit_back_faces = true
		if p.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return true
	return false


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Where the keeper would stand at `s`: on something level that does not move, not open water, with room for the body. INF if
## they can't. `up`: a spot they never stood on, looked for from this high over `s`, and not on the furniture.
static func ground(p: CharacterBody3D, s: Vector3, up := 0.0) -> Vector3:
	var space := p.get_world_3d().direct_space_state
	var down := PhysicsRayQueryParameters3D.create(s + Vector3.UP * maxf(up, 0.5), s + Vector3.DOWN * (2.0 if up > 0.0 else 0.6), p.collision_mask, [p.get_rid()])
	var hit := space.intersect_ray(down)
	if hit.is_empty() or hit.normal.y < 0.7 or hit.collider is RigidBody3D or hit.collider is CharacterBody3D:
		return Vector3.INF
	if up > 0.0:
		var body := hit.collider as CollisionObject3D
		var shape := body.shape_owner_get_owner(body.shape_find_owner(hit.shape)) as CollisionShape3D
		if shape and shape.shape is ConvexPolygonShape3D:   # furniture and props (static_collision.gd hulls)
			return Vector3.INF
	var lake := Lake.inst
	if lake:
		var l: Vector3 = (lake.get_parent() as Node3D).to_local(hit.position)
		if l.y < Lake.Y + 0.4 and lake.open(l) > -0.5:
			return Vector3.INF
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	q.shape = cap
	q.collision_mask = p.collision_mask
	q.exclude = [p.get_rid()]
	q.transform = Transform3D(Basis(), hit.position + Vector3.UP * (0.85 + 0.13))   # clear of a slope under the round end
	return hit.position + Vector3.UP * 0.13 if space.intersect_shape(q, 1).is_empty() else Vector3.INF
