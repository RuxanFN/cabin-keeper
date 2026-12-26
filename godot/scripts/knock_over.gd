class_name KnockOver
extends RigidBody3D
## Something small that stands about in the inn (a mug, a spice jar, the kettle, a book) and can be knocked over: by a snowball,
## by Biscuit's paw, by something else falling on it, or kicked along once it is on the floor. It tips, rolls and falls for real
## and never breaks. E sets it right again; so does the next night. The piece itself stays where it was in the tree and follows.

const LAYER := 1 << 9      ## their own: they do not stop the keeper or anything else
const NEAR := 0.09         ## m from its middle that counts as a hit, on top of its own size

var piece: Node3D
var kind := "mug"          ## its sound: SOUNDS
var size := 0.05           ## m, half its longest side
var loose := false
var _rest: Transform3D     ## the piece's, in its parent
var _off: Transform3D      ## the piece in the body
var _fly := -1.0           ## 0..1 on its way back to its place
var _from: Transform3D
var _quiet := 0.0
var _night := 0
var _use: Usable
const SOUNDS := {"mug": ["bowl_down", 1.25], "jar": ["bowl_down", 1.6], "tin": ["rattle", 0.9], "book": ["thud", 1.5]}


## Make `p`, standing in the tree, something that can be knocked over.
static func make(p: Node3D, sort: String, heavy := 0.3) -> KnockOver:
	var b := KnockOver.new()
	b.name = String(p.name) + "Body"
	b.piece = p
	b.kind = sort
	b.mass = heavy
	return b


func _ready() -> void:
	add_to_group("knockables")
	top_level = true
	freeze = true
	collision_layer = LAYER
	collision_mask = 1 | LAYER
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 3
	linear_damp = 0.3
	angular_damp = 0.9
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = 0.22
	physics_material_override.friction = 0.6
	piece.set_meta("moves", true)
	_rest = piece.transform
	var pts := PackedVector3Array()
	var box := AABB()
	for m in InnDress.meshes(piece):
		if not m.visible or m.mesh == null:
			continue
		var xf := piece.global_transform.affine_inverse() * m.global_transform
		for f in m.mesh.get_faces():
			var q := piece.global_basis * (xf * f)   # its own size and turn, about its origin
			box = AABB(q, Vector3.ZERO) if pts.is_empty() else box.expand(q)
			pts.append(q)
	var mid := box.get_center()
	size = box.get_longest_axis_size() * 0.5
	var hull := ConvexPolygonShape3D.new()
	var few := PackedVector3Array()
	for d in 60:   # the outermost points, evenly all round: plenty for a mug
		var y := 1.0 - 2.0 * (d + 0.5) / 60.0
		var dir := Vector3(cos(d * 2.39996) * sqrt(1.0 - y * y), y, sin(d * 2.39996) * sqrt(1.0 - y * y))
		var best := pts[0]
		for q in pts:
			if q.dot(dir) > best.dot(dir):
				best = q
		if best - mid not in few:
			few.append(best - mid)
	hull.points = few
	var cs := CollisionShape3D.new()
	cs.shape = hull
	add_child(cs)
	if kind in ["tin", "mug"]:   # heavy in the foot
		center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
		center_of_mass = Vector3(0, -size * (0.4 if kind == "tin" else 0.15), 0)
	global_transform = Transform3D(Basis.IDENTITY, piece.global_position + mid)
	_off = global_transform.affine_inverse() * piece.global_transform
	_night = int(GameState.g.get("night", 1))
	body_entered.connect(_bang)
	_use = Usable.new()
	_use.radius = 1.6
	_use.pick_radius = 0.2
	_use.label = func(): return "E: set it right" if loose and _fly < 0.0 and not GameState.ui_open else ""
	_use.used.connect(func(_p): put_back())
	add_child(_use)


## Whatever stands within reach of the flight a..b is knocked with `v` m/s. True if something was.
static func struck(tree: SceneTree, a: Vector3, b: Vector3, v: Vector3) -> bool:
	var any := false
	for k: KnockOver in tree.get_nodes_in_group("knockables"):
		if not k.piece.is_visible_in_tree():
			continue
		var p := Geometry3D.get_closest_point_to_segment(k.global_position, a, b)
		if p.distance_to(k.global_position) < k.size + NEAR:
			k.hit(v, p)
			any = true
	return any


func hit(v: Vector3, at: Vector3) -> void:
	loose = true
	_fly = -1.0
	freeze = false
	sleeping = false
	apply_impulse(v * mass, (at - global_position).limit_length(size) + Vector3.UP * size * 0.5)   # high up: it tips
	Sfx.play(SOUNDS[kind][0], global_position, 0.5, SOUNDS[kind][1])


func put_back() -> void:
	_from = piece.global_transform
	_fly = 0.0
	freeze = true
	Sfx.play("cookie_place", global_position, 0.5)


## Back on its place at once.
func home() -> void:
	loose = false
	_fly = -1.0
	freeze = true
	piece.transform = _rest
	piece.reset_physics_interpolation()
	global_transform = piece.global_transform * _off.affine_inverse()
	reset_physics_interpolation()


func _bang(o: Node) -> void:
	var v := linear_velocity.length()
	if o is KnockOver and not o.loose and v > 0.3:   # it takes its neighbour with it
		o.hit.call_deferred(linear_velocity * 0.6, global_position)
	if _quiet <= 0.0 and v > 0.25:
		_quiet = 0.14
		Sfx.play(SOUNDS[kind][0], global_position, clampf(v * 0.25, 0.08, 0.7), SOUNDS[kind][1] * randf_range(0.93, 1.07))


func _physics_process(dt: float) -> void:
	if not loose:
		return
	_quiet -= dt
	var night := int(GameState.g.get("night", 1))
	if night != _night or global_position.y < piece.get_parent_node_3d().global_position.y - 2.0:
		_night = night
		home()
		return
	if _fly >= 0.0:
		_fly = minf(1.0, _fly + dt / 0.45)
		var k := _fly * _fly * (3.0 - 2.0 * _fly)
		var to := (piece.get_parent() as Node3D).global_transform * _rest
		var xf := _from.interpolate_with(to, k)
		xf.origin.y += sin(PI * k) * 0.12
		piece.global_transform = xf
		if _fly >= 1.0:
			home()
		return
	var p := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if p:   # a foot against it
		var off := global_position - p.global_position
		if absf(off.y) < 0.4 and Vector2(off.x, off.z).length() < 0.27 + size and p.velocity.length() > 0.5:
			sleeping = false
			linear_velocity = linear_velocity.move_toward((p.velocity * Vector3(1, 0, 1)).limit_length(1.6) + Vector3(off.x, 0, off.z).normalized() * 0.5, 12.0 * dt)
	piece.global_transform = global_transform * _off
