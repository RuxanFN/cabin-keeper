class_name YarnBall
extends CatToy
## Biscuit's ball of yarn (blender/build_clay_props.py, Toy_yarn), on the floor by the indoor rocker. E rolls it: it bounces off
## the furniture, pays its thread out behind and gets smaller as it does. She chases it as she does the mouse, and starts on it
## by herself. E on it with a lot of thread out winds it up again, back the way it came. Wound up and home each night.

const HOME := Vector3(-1.13, 0, -0.98)
const BIG := 0.0545        ## m, the model's radius
const LONG := 9.0          ## m of thread it can lay out
const SMALL := 0.6         ## and how big it is then
const EACH := 0.05         ## m between two points of the thread
const SLOW := 0.75         ## m/s2 it loses to the boards
const THREAD := 0.0032

var v := Vector3.ZERO
var out := PackedVector3Array()   ## where the thread lies, the oldest first
var _ball: Node3D
var _line: MeshInstance3D
var _wobble := 0.0
var _hit := 0.0
var _lift := 0.0


func _init(c: Cat) -> void:
	super(c)
	name = "YarnBall"
	what = "ball of yarn"


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # it moves every frame, as she does
	_ball = Hands.clone_item("Toy_yarn", true)
	add_child(_ball)
	_line = MeshInstance3D.new()
	_line.name = "Thread"
	_line.top_level = true
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("b8352c")
	m.roughness = 1.0
	_line.material_override = m
	add_child(_line)
	_usable = Usable.new()
	_usable.radius = 1.7
	_usable.pick_radius = 0.25
	_usable.label = _label
	_usable.used.connect(func(_p): wind_up() if length() > 2.5 else toss())
	add_child(_usable)
	home()


func _label() -> String:
	if st not in ["home", "floor"] or cat.play > 0 or cat.carried or not cat.is_visible_in_tree() or GameState.ui_open:
		return ""
	return "E: wind up the yarn" if length() > 2.5 else "E: roll the yarn"


func home() -> void:
	st = "home"
	at = HOME
	v = Vector3.ZERO
	out.clear()
	_lay()
	_place()


func _show() -> void:
	pass


## m of thread lying out.
func length() -> float:
	return maxf(0.0, (out.size() - 1) * EACH)


func radius() -> float:
	return BIG * lerpf(1.0, SMALL, clampf(length() / LONG, 0.0, 1.0))


func toss() -> void:
	var pl := cat.player_local()
	var ry := cat._player().rotation.y
	var dir := Vector3(-sin(ry), 0, -cos(ry))
	var away := Vector3(at.x - pl.x, 0, at.z - pl.z)
	if away.length() > 0.15:
		dir = (dir + away.normalized()).normalized()
	roll(dir * 2.3, true)


func roll(to: Vector3, by_you := false) -> void:
	cat.toy = self
	_by_you = by_you
	v = to
	st = "fly"   # as the mouse is in the air: she waits till it lies still
	Sfx.play("dough_fold", global_position, 0.5, 1.3)


func knock(dir: float) -> bool:
	var turn := cat._rng.randf_range(-0.8, 0.8)
	roll(Vector3(cos(dir + turn), 0, -sin(dir + turn)) * cat._rng.randf_range(1.2, 1.8))
	return true


func wind_up() -> void:
	st = "wind"
	v = Vector3.ZERO
	Sfx.play("dough_fold", global_position, 0.6)


func drop(p: Vector3) -> void:
	at = Vector3(p.x, 0, p.z)
	v = Vector3.ZERO
	st = "floor"


## The top of a rug it is on, 0 on the boards. Their size and height are Item_rug's (radius 1.19, .04 high) as InnDress scales it.
func _floor(p: Vector3) -> float:
	for r in InnDress.PLACES:
		if r[0] == "cabin:Item_rug" and Vector2((p.x - r[1].x) / r[3].x, (p.z - r[1].z) / r[3].z).length() < 1.19:
			var dress: InnDress = cat.get_parent().dress
			return 0.041 * r[3].y if dress.gate_open(r[4]) else 0.0
	return 0.0


func _free(x: float, z: float) -> bool:
	return cat.is_free(x, z, 0.0)


func update(dt: float) -> void:
	_hit -= dt
	match st:
		"mouth":
			if not cat.dyn.get("fetch", false):
				drop(cat.position)
			else:
				var inn := cat.get_parent() as Node3D
				var held: Vector3 = inn.to_local(cat.rig.head.global_transform * Vector3(0.15, -0.05, 0))
				at = Vector3(held.x, 0, held.z)
				_pay()
				_place(held.y - radius())
				return
		"wind":
			var go := 3.2 * dt
			while go > 0.0 and not out.is_empty():
				var to: Vector3 = out[-1] - at
				to.y = 0.0
				if to.length() > go:
					_turn(to.normalized() * go)
					at += to.normalized() * go
					break
				_turn(to)
				at += to
				go -= maxf(to.length(), 0.001)
				out.remove_at(out.size() - 1)
			_lay()
			if out.is_empty():
				st = "floor"
		"fly":
			_step(dt)
			if v.length() < 0.06:
				drop(at)
				cat.chase(_by_you)
		_:
			var p := cat._player() as CharacterBody3D
			if p and cat.inside() and not p.seated:   # your boot catches it
				var pl := cat.player_local()
				var off := Vector3(at.x - pl.x, 0, at.z - pl.z)
				var walk: Vector3 = (cat.get_parent() as Node3D).global_basis.inverse() * p.velocity * Vector3(1, 0, 1)
				if off.length() < 0.3 and walk.length() > 0.6:
					roll((walk.normalized() + off.normalized() * 0.6).normalized() * minf(walk.length() * 0.7, 1.9), true)
	_place()


func _step(dt: float) -> void:
	var n := maxi(1, ceili(v.length() * dt / 0.03))
	for i in n:
		var d := v * dt / n
		var stuck := not _free(at.x, at.z)   # tucked in against a chair: it may always roll out
		for ax: int in [0, 2]:
			var to := at
			to[ax] += d[ax]
			if stuck or _free(to.x, to.z):
				at = to
			else:
				if _hit <= 0.0 and absf(v[ax]) > 0.3:
					_hit = 0.15
					Sfx.play("thud", global_position, clampf(absf(v[ax]) * 0.16, 0.05, 0.35), 1.7)
				v[ax] *= -0.55
		_turn(d)
		_pay()
	v = v.move_toward(Vector3.ZERO, SLOW * dt) * exp(-0.25 * dt)


func _turn(d: Vector3) -> void:
	if d.length() > 0.00001:
		_ball.basis = (Basis(Vector3.UP.cross(d).normalized(), d.length() / radius()) * _ball.basis.orthonormalized())


## The thread comes off behind it, not quite straight. Past LONG the loose end is pulled along.
func _pay() -> void:
	if out.is_empty():
		out.append(at)
	var from := out[-1]
	from.y = 0.0
	while from.distance_to(at) >= EACH * 1.4:
		var dir := (at - from).normalized()
		_wobble += EACH
		var p := from + dir * EACH
		var q := p + dir.cross(Vector3.UP) * (sin(_wobble * 9.0) * 0.006 + sin(_wobble * 3.7) * 0.007)
		q.y = _floor(q)
		out.append(q)
		from = p
	while out.size() > LONG / EACH:
		out.remove_at(0)
	_lay()


func _place(y := 0.0) -> void:
	var r := radius()
	_lift = lerpf(_lift, _floor(at) if st != "mouth" else 0.0, 0.3)   # up onto a rug, not in one step
	global_position = (cat.get_parent() as Node3D).to_global(at + Vector3(0, y + r + _lift, 0))
	_ball.scale = Vector3.ONE * (r / BIG)


## The thread, a three-sided cord along the points, up over the ball's foot at the end.
func _lay() -> void:
	if out.size() < 2:
		_line.mesh = null
		return
	_line.global_transform = (cat.get_parent() as Node3D).global_transform
	var pts := out.duplicate()
	pts.append(at + Vector3(0, radius() * 0.3 + _lift, 0))
	var P := PackedVector3Array()
	var N := PackedVector3Array()
	var I := PackedInt32Array()
	for i in pts.size():
		var dir := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := dir.cross(Vector3.UP).normalized() * THREAD
		var c := pts[i] + Vector3(0, FLOOR, 0)
		for q: Vector3 in [-side, side, Vector3(0, THREAD * 1.7, 0)]:
			P.append(c + q)
			N.append((q + Vector3(0, THREAD * 0.6, 0)).normalized())
		if i > 0:
			var b := i * 3
			for f in [[2, 0], [1, 2]]:
				I.append_array([b - 3 + f[0], b - 3 + f[1], b + f[1], b - 3 + f[0], b + f[1], b + f[0]])
	var A := []
	A.resize(Mesh.ARRAY_MAX)
	A[Mesh.ARRAY_VERTEX] = P
	A[Mesh.ARRAY_NORMAL] = N
	A[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A)
	_line.mesh = m


const FLOOR := 0.004       ## m the thread lies over the boards
