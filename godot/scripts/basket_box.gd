class_name BasketBox
extends SubViewport
## What lies in the shopping basket (shop_basket.gd), for real: each potato, the bunch of carrots, the sack and the box are bodies in a small physics
## world of their own, in which the basket stands still and gravity does the moving. Walk, turn or stop and it pulls the other way, so they fall in,
## roll, topple and pile up. (Loose, for cookies on a plate, keeps everything to its own spot: that only jiggles.)
## The basket drawn may change (in your hand, on its way to the counter, on it): `draw_in` says which.

const BIG := 10.0            ## the little world is this much larger: Jolt lets bodies sink 2 cm into each other, here 2 mm
const HALF := Vector2(0.150, 0.102)    ## the basket's floor inside, half of it, ...
const LEAN := 0.16           ## ... how much wider it is a metre up, ...
const FLOOR := 0.0095        ## ... and where the floor lies
const HIGH := 0.5            ## its walls go on up unseen, so nothing hops out
const FEEL := 1.25           ## a push is felt this much more than it is: you see them go
const MASS := {"potatoes": 0.2, "carrots": 0.35, "flour": 0.9, "oats": 0.6, "barley": 0.6, "honey": 0.4, "cream": 0.4, "milk": 0.5, "corn": 0.2, "mushrooms": 0.1, "onions": 0.15, "turnip": 0.3}

var basket: Node3D           ## the one drawn
var push = null              ## tests: the pull on them (m/s2, in the basket's space) instead of your walking
var _of := {}                ## kind -> [{body, node}]
var _was := Transform3D()
var _vel := Vector3.ZERO
var _acc := Vector3.ZERO
var _fresh := true
var _quiet := 0.0


func _init() -> void:
	name = "BasketBox"
	own_world_3d = true
	size = Vector2i(2, 2)
	render_target_update_mode = SubViewport.UPDATE_DISABLED


func _ready() -> void:
	var walls := StaticBody3D.new()
	walls.physics_material_override = _feel(0.45, 0.1)
	add_child(walls)
	var thick := 0.4
	_wall(walls, Transform3D(Basis.IDENTITY, Vector3(0, FLOOR - thick / 2.0, 0)), Vector3(2, thick, 2))
	var tip := atan(LEAN)
	for s in [-1.0, 1.0]:
		var side := Basis(Vector3.BACK, -s * tip)
		_wall(walls, Transform3D(side, Vector3(s * HALF.x, 0, 0) + side * Vector3(s * thick / 2.0, HIGH / 2.0 - 0.1, 0)), Vector3(thick, HIGH, 2))
		side = Basis(Vector3.RIGHT, s * tip)
		_wall(walls, Transform3D(side, Vector3(0, 0, s * HALF.y) + side * Vector3(0, HIGH / 2.0 - 0.1, s * thick / 2.0)), Vector3(2, HIGH, thick))
	_pull(Vector3.DOWN * 9.8)


static func _feel(rub: float, hop: float) -> PhysicsMaterial:
	var m := PhysicsMaterial.new()
	m.friction = rub
	m.bounce = hop
	return m


func _wall(on: StaticBody3D, at: Transform3D, box: Vector3) -> void:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = box * BIG
	c.shape = b
	c.transform = Transform3D(at.basis, at.origin * BIG)
	on.add_child(c)


func _pull(g: Vector3) -> void:
	var space := find_world_3d().space
	PhysicsServer3D.area_set_param(space, PhysicsServer3D.AREA_PARAM_GRAVITY, g.length() * BIG)
	PhysicsServer3D.area_set_param(space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, g.normalized())


# ---------------------------------------------------------------- in and out

## The loose pieces of a thing (ShopBasket.thing): three potatoes, or the one sack.
static func parts(kind: String, thing: Node3D) -> Array:
	return thing.get_children() if ShopBasket.GOODS[kind].has("many") else [thing]


## Let go of over the basket: `at` is where the thing is then, in the basket's space. From here on it falls.
func add(kind: String, at: Transform3D) -> void:
	drop(kind)
	var from := ShopBasket.thing(kind)
	var many: bool = ShopBasket.GOODS[kind].has("many")
	var out := []
	for p: Node3D in parts(kind, from):
		var x := at * p.transform if many else at
		var k := x.basis.get_scale()
		var b := RigidBody3D.new()
		b.mass = MASS[kind]
		b.can_sleep = false
		b.continuous_cd = true
		b.linear_damp = 0.15
		b.angular_damp = 0.35 if many else 0.8
		b.physics_material_override = _feel(0.35, 0.18)
		b.transform = Transform3D(x.basis.orthonormalized(), x.origin * BIG)
		b.contact_monitor = true
		b.max_contacts_reported = 2
		b.body_entered.connect(_knock.bind(b))
		for m: MeshInstance3D in [p] + p.find_children("*", "MeshInstance3D", true, false) if p is MeshInstance3D else p.find_children("*", "MeshInstance3D", true, false):
			var c := CollisionShape3D.new()
			var rel := Hands._rel(m, p)
			var pts := PackedVector3Array()
			for v in (m.mesh.create_convex_shape(true, true) as ConvexPolygonShape3D).points:
				pts.append(rel * v * k * BIG)
			var hull := ConvexPolygonShape3D.new()
			hull.points = pts
			hull.margin = 0.01
			c.shape = hull
			b.add_child(c)
		add_child(b)
		b.reset_physics_interpolation()
		out.append({"body": b, "k": k, "node": null})
	from.free()
	_of[kind] = out
	_dress(kind)


func drop(kind: String) -> void:
	for p in _of.get(kind, []):
		p.body.free()
	_of.erase(kind)
	if is_instance_valid(basket) and basket.has_node(NodePath(kind)):
		basket.get_node(NodePath(kind)).free()


func clear() -> void:
	for k in _of.keys():
		drop(k)


func has(kind: String) -> bool:
	return _of.has(kind)


## Where the pieces of a thing are now, in the basket's space.
func where(kind: String) -> Array:
	return _of[kind].map(func(p): return _place(p))


func _place(p: Dictionary) -> Transform3D:
	var x: Transform3D = p.body.get_global_transform_interpolated()
	return Transform3D(x.basis.orthonormalized() * Basis.from_scale(p.k), x.origin / BIG)


## The whole thing as a hand takes it: its middle, and how it lies.
func mid(kind: String) -> Transform3D:
	var all := where(kind)
	if all.size() == 1:
		return all[0]
	var at := Vector3.ZERO
	for x in all:
		at += x.origin / all.size()
	return Transform3D(ShopBasket.lie(kind).basis, at)


## Taken out in one hand: `o` (ShopBasket.thing, at `mid`) stands in for it from here on. Pieces that lay about come together as it is lifted, in `secs`.
func lift_out(kind: String, o: Node3D, secs: float) -> void:
	if ShopBasket.GOODS[kind].has("many"):
		var inv := mid(kind).affine_inverse()
		var now := where(kind)
		for i in now.size():
			var p: Node3D = o.get_child(i)
			var home := p.transform
			var from: Transform3D = inv * now[i]
			p.transform = from
			p.create_tween().tween_method(func(q: float): p.transform = from.interpolate_with(home, q), 0.0, 1.0, secs).set_trans(Tween.TRANS_SINE)
	drop(kind)


# ---------------------------------------------------------------- what you see

func draw_in(b: Node3D) -> void:
	if is_instance_valid(basket) and basket.is_inside_tree() != b.is_inside_tree() or basket != b:
		_fresh = true
	basket = b
	for k in _of:
		_dress(k)


func _dress(kind: String) -> void:
	if not is_instance_valid(basket):
		return
	if basket.has_node(NodePath(kind)):
		basket.get_node(NodePath(kind)).free()
	var o := ShopBasket.thing(kind)
	o.name = kind
	basket.add_child(o)
	var i := 0
	for n in parts(kind, o):
		_of[kind][i].node = n
		i += 1
	_show()


func _show() -> void:
	for k in _of:
		for p in _of[k]:
			if is_instance_valid(p.node):
				p.node.transform = _place(p)


func _process(dt: float) -> void:
	_quiet -= dt
	if _of.is_empty():
		return
	if push != null:
		_pull(push)
	else:
		_ride(dt)
	_show()


## The basket's own speeding up, stopping and tipping, felt by what lies in it as a pull the other way.
func _ride(dt: float) -> void:
	var r: Array = Liquids.ride(basket) if is_instance_valid(basket) else []
	if r.is_empty() or dt <= 0.0:
		_fresh = true
		_pull(Vector3.DOWN * 9.8)
		return
	var xf: Transform3D = r[0]
	if _fresh or xf.origin.distance_to(_was.origin) > 3.0:
		_fresh = false
		_was = xf
		_vel = Vector3.ZERO
		_acc = Vector3.ZERO
	var h := minf(dt, 0.05)
	var vel := _vel.lerp((xf.origin - _was.origin) / dt, 1.0 - exp(-h * 22.0))
	_acc = _acc.lerp((vel - _vel) / dt, 1.0 - exp(-h * 30.0))
	_vel = vel
	_was = xf
	var inv := xf.basis.orthonormalized().inverse()
	_pull(inv * ((r[1] as Vector3) * -9.8) - (inv * _acc).limit_length(12.0) * FEEL)


## One thing meets another, or the side: a soft knock, by how hard.
func _knock(_with: Node, b: RigidBody3D) -> void:
	var hard := b.linear_velocity.length() / BIG
	if _quiet > 0.0 or hard < 0.25 or not is_instance_valid(basket) or not basket.is_visible_in_tree():
		return
	_quiet = 0.14
	Sfx.play("basket_pick", null, clampf(hard * 0.35, 0.06, 0.4), randf_range(0.9, 1.2))
