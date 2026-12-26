class_name Rocking
extends Node
## A chair on runners that really rocks: it rolls along the floor on the arc of its runners, goes on when whoever sat in it gets
## up, and is set going by the keeper brushing past, a snowball, Biscuit hopping on or off and, out on the porch, the wind.
## E sits the keeper down in it. Its front is +z, as the models have it.

const R := 0.98            ## m, the runners' arc (build_props.py, upgrades.py)
const PULL := 13.0         ## rad/s2 per rad: a rock takes about 1.7 s
const DAMP := 0.33         ## per second: a good shove is still going after 10 s
const MOST := 0.24         ## rad
const SEAT := Vector3(0, 0.5, 0.02)
const EYE := 1.12          ## the keeper's eye over the floor, seated
const LULL := 0.075        ## rad, how far they keep it rocking while they sit

var a := 0.0               ## rad: + tips it back
var w := 0.0
var air := 0.0
var _node: Node3D
var _rest: Transform3D
var _cat := false          ## Biscuit is on it
var _cat_at := Vector3.ZERO
var _keeper: Node3D
var _stand := Vector3.ZERO
var _creak := 0.0


static func on(n: Node3D, wind := 0.0) -> Rocking:
	var r := Rocking.new()
	r.name = "Rocking"
	r.air = wind
	n.add_child(r)
	return r


func _ready() -> void:
	add_to_group("rockers")
	_node = get_parent()
	_rest = _node.transform
	var u := Usable.new()
	u.position = SEAT
	u.radius = 1.3
	u.pick_radius = 0.35
	u.label = func(): return "E: get up" if _keeper else ("" if _cat or GameState.ui_open or _others_seat() else "E: sit in the rocker")
	u.used.connect(_use)
	_node.add_child(u)


func _others_seat() -> bool:
	var p := get_tree().get_first_node_in_group("player")
	return p != null and p.seated


func _use(p: Node3D) -> void:
	if _keeper:
		up()
		return
	if p.seated:
		return
	_keeper = p
	_stand = p.global_position
	p.sit(_seat_at(), _node.global_rotation.y + PI, EYE)
	w += 0.5   # it goes back as you sit down
	Sfx.play("creak_small", _node.global_position, 0.7)


func up() -> void:
	if _keeper and is_instance_valid(_keeper) and _keeper.seated:
		_keeper.stand(_stand)
	_keeper = null
	w += 0.75
	Sfx.play("creak_small", _node.global_position, 0.6)


func _seat_at() -> Vector3:
	return _node.global_transform * SEAT - Vector3.UP * SEAT.y


## A shove of `v` m/s at `at`, world space.
func push(v: Vector3, at: Vector3) -> void:
	var fwd := _node.global_basis.z.normalized()
	w -= v.dot(fwd) * clampf((at.y - _node.global_position.y) / 0.8, 0.2, 1.2)


func _physics_process(dt: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if _keeper and (not is_instance_valid(_keeper) or not _keeper.seated):   # something else stood them up
		_keeper = null
		w += 0.6
	if p == null or not _node.is_visible_in_tree() or p.global_position.distance_squared_to(_node.global_position) > 900.0:
		return
	var fwd := _node.global_basis.z.normalized()
	if _keeper:
		if absf(a) < LULL and absf(w) < LULL * 3.5 and not _lap():
			w += (signf(w) if w != 0.0 else 1.0) * 0.22 * dt
	else:
		var to := _node.global_position - p.global_position
		if absf(to.y) < 1.0 and Vector2(to.x, to.z).length() < 0.72 and p.velocity.dot(Vector3(to.x, 0, to.z)) > 0.0:
			w -= p.velocity.dot(fwd) * 1.6 * dt
	if air > 0.0:
		w -= (Snowfall.wind.x * fwd.x + Snowfall.wind.y * fwd.z) * air * (1.0 + sin(Time.get_ticks_msec() * 0.0021)) * dt
	_ride()
	step(dt)
	if _keeper:
		_keeper.global_position = _seat_at()


func step(dt: float) -> void:
	if absf(a) < 0.0004 and absf(w) < 0.0015:
		return
	var was := w
	w -= a * PULL * dt
	w *= exp(-DAMP * dt)
	a += w * dt
	if absf(a) > MOST:
		a = signf(a) * MOST
		w *= -0.2
	if absf(a) < 0.0004 and absf(w) < 0.0015:
		a = 0.0
	_node.transform = _rest * Transform3D(Basis(Vector3.RIGHT, -a), Vector3(0, R, -R * a) - Basis(Vector3.RIGHT, -a) * Vector3(0, R, 0))
	_creak -= dt
	if signf(was) != signf(w) and absf(a) > 0.045 and _creak <= 0.0 and _node.is_inside_tree():   # it creaks as it turns back
		_creak = 0.7
		Sfx.play("creak_small", _node.global_position, clampf(absf(a) * 3.0, 0.1, 0.45), randf_range(0.8, 0.95))


func _lap() -> bool:
	return get_tree().get_nodes_in_group("cat").any(func(c): return c.get("spot") == "lap")


## Biscuit asleep on the seat goes with it.
func _ride() -> void:
	for c in get_tree().get_nodes_in_group("cat"):
		if not "hop" in c:
			continue
		var seat: Vector3 = c.get_parent().to_local(_node.get_parent_node_3d().to_global(_rest * SEAT))
		var on_it: bool = c.spot == "rocker" and c.path.is_empty() and c.hop.is_empty() and not c.carried \
				and Vector2(c.position.x - seat.x, c.position.z - seat.z).length() < 0.5 and c.position.y > 0.3
		if on_it != _cat:
			_cat = on_it
			w += 0.55 if on_it else -0.7
			_cat_at = c.position
		if on_it:
			c.position = _cat_at + _node.transform * SEAT - _rest * SEAT
