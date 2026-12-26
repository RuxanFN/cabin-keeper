class_name RollSnow
extends Node3D
## Your own snowman (2.0). Pack a snowball, look down and let go: it is set on the snow instead of thrown. Walk into it and it
## rolls ahead of you, bigger the farther it goes, and leaves its track. E lifts a smaller one onto a bigger one; the third is
## the head, and gets coals, a carrot and a scarf. Snowmen in the inn's yard are kept in the save (`g.snowmen`); a ball left
## lying on its own is gone the next night. Models: Snow_* in clay_roll.glb (blender/build_clay_props.py).

const START := 0.11        ## m, radius
const MOST := 0.42
const GROW := 0.021        ## m of radius per m rolled
const SINK := 0.9          ## a ball's middle is this much of its radius off the ground
const NEST := 0.8          ## and the next one up this much of both radii over it
const MANY := 12           ## balls at once; past that the oldest lone one goes

var balls: Array = []      ## {body, mesh, r, under (the ball it is on), yaw, whole, t}
var _balls: Snowballs
var _inn: Node3D
var _night := 0
var _told := false


func _init(b: Snowballs) -> void:
	_balls = b
	name = "RollSnow"
	add_to_group("roll_snow")


func _ready() -> void:
	top_level = true
	_night = int(GameState.g.get("night", 1))
	_load.call_deferred()


func set_down(at: Vector3) -> Dictionary:
	if balls.size() >= MANY:
		for b in balls:
			if b.under == null and _on(b) == null:
				_gone(b)
				break
	var b := _make(at + Vector3.UP * START * SINK, START)
	Sfx.play("snow_thump", at, 0.5, 1.4)
	return b


func _make(mid: Vector3, r: float) -> Dictionary:
	var body := StaticBody3D.new()
	body.name = "RolledSnow"
	var cs := CollisionShape3D.new()
	cs.shape = SphereShape3D.new()
	body.add_child(cs)
	var mesh := Hands.clone_item("Snow_roll", true)
	body.add_child(mesh)
	add_child(body)
	body.global_position = mid
	body.reset_physics_interpolation()
	var b := {"body": body, "mesh": mesh, "r": r, "under": null, "yaw": 0.0, "whole": false, "lift": -1.0, "from": Vector3.ZERO}
	mesh.basis = Basis(Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1) + 0.01).normalized(), randf() * TAU)
	_size(b)
	var u := Usable.new()
	u.radius = 1.7
	u.pick_radius = 0.35
	u.label = _label.bind(b)
	u.used.connect(func(_p): _lift(b))
	body.add_child(u)
	balls.append(b)
	return b


func _size(b: Dictionary) -> void:
	(b.body.get_child(0) as CollisionShape3D).shape.radius = b.r * 0.94
	b.mesh.basis = (b.mesh.basis as Basis).orthonormalized().scaled(Vector3.ONE * b.r / 0.1)


## What sits on `b`, null if nothing.
func _on(b: Dictionary) -> Variant:
	for o in balls:
		if o.under != null and is_same(o.under, b):
			return o
	return null


## How many are under it.
func _level(b: Dictionary) -> int:
	return 0 if b.under == null else 1 + _level(b.under)


## The top of the nearest stack it can go on: bigger than it, within reach, not three high.
func place_for(b: Dictionary) -> Variant:
	if b.under != null or _on(b) != null:
		return null
	var best = null
	var far := 2.0
	for o in balls:
		if is_same(o, b) or _on(o) != null or _level(o) >= 2 or o.r < b.r * 1.02 or o.lift >= 0.0:
			continue
		var d := Vector2(o.body.global_position.x - b.body.global_position.x, o.body.global_position.z - b.body.global_position.z).length()
		if d < far:
			far = d
			best = o
	return best


func _label(b: Dictionary) -> String:
	if GameState.ui_open or b.lift >= 0.0 or b.under != null or _balls._keeper.hands.held_key_now() not in ["", "snowball"]:
		return ""
	var on = place_for(b)
	if on == null:
		return ""
	return "E: lift it on top" if _level(on) == 0 else "E: put the head on"


func _lift(b: Dictionary) -> void:
	var on = place_for(b)
	if on == null:
		return
	b.under = on
	b.lift = 0.0
	b.from = b.body.global_position
	Sfx.play("snow_thump", b.from, 0.5, 1.1)


static func _top(on: Dictionary, r: float) -> Vector3:
	return on.body.global_position + Vector3.UP * (on.r + r) * NEST


func _physics_process(dt: float) -> void:
	var night := int(GameState.g.get("night", 1))
	if night != _night:
		_night = night
		for b in balls.duplicate():
			if b.under == null and _on(b) == null:
				_gone(b)
		save()
	var p := _balls._keeper
	for car: Node3D in get_tree().get_nodes_in_group("rolled_over_by"):
		_run_over(car)
	for b in balls:
		if b.lift >= 0.0:
			b.lift = minf(1.0, b.lift + dt / 0.55)
			var k: float = b.lift * b.lift * (3.0 - 2.0 * b.lift)
			var to := _top(b.under, b.r)
			b.body.global_position = b.from.lerp(to, k) + Vector3.UP * sin(PI * k) * 0.28
			if b.lift >= 1.0:
				b.lift = -1.0
				b.body.global_position = to
				Sfx.play("snow_thump", to, 0.7, 0.95)
				if _level(b) == 2:
					_finish(b, atan2(p.global_position.x - to.x, p.global_position.z - to.z))
					get_tree().call_group("hud", "note", "Three high, and he has your spare scarf. He will be here in the morning.")
				save()
		elif b.under == null and _on(b) == null and p.visible and not p.seated:
			var off: Vector3 = b.body.global_position - p.global_position
			var flat := Vector3(off.x, 0, off.z)
			var gap: float = b.r + 0.42 - flat.length()
			if gap > 0.0 and absf(off.y) < 1.0 and p.velocity.dot(flat) > 0.0:
				var way := (flat.normalized() + (p.velocity * Vector3(1, 0, 1)).normalized() * 0.5).normalized()
				roll(b, way * minf(gap, 4.0 * dt))


## The car drives through a ball or a snowman: it goes to powder just ahead of the bumper, so it never stops the car.
func _run_over(car: Node3D) -> void:
	var v: Vector3 = car.linear_velocity
	if v.length() < 0.8:
		return
	for b in balls:
		var l: Vector3 = car.global_transform.affine_inverse() * (b.body.global_position + v * -0.05)
		if b.under == null and absf(l.x) < 1.0 + b.r and absf(l.z) < 2.45 + b.r and absf(l.y) < 1.5:
			var o = b
			while o != null:
				var next = _on(o)
				_balls._burst(o.body.global_position, v.normalized())
				_gone(o)
				o = next
			save()
			return


## Push it `d` along the ground. It stops at whatever is in its way.
func roll(b: Dictionary, d: Vector3) -> void:
	var body: StaticBody3D = b.body
	var from := body.global_position
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + d.normalized() * (d.length() + b.r))
	q.exclude = [body.get_rid(), _balls._keeper.get_rid()]
	if not space.intersect_ray(q).is_empty():
		return
	var to := from + d
	q = PhysicsRayQueryParameters3D.create(to + Vector3.UP * 0.6, to + Vector3.DOWN * 1.2)
	q.exclude = [body.get_rid(), _balls._keeper.get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < 0.6:
		return
	var tr := SnowTrails.inst
	var snowy: bool = tr != null and (tr.is_snow(hit.position) or SnowTrails.is_deep(String(hit.collider.name)))
	if snowy and b.r < MOST:
		b.r = minf(MOST, b.r + d.length() * GROW)
	to.y = hit.position.y + b.r * SINK
	body.global_position = Vector3(to.x, lerpf(from.y, to.y, 0.5), to.z)
	b.mesh.basis = Basis(Vector3.UP.cross(d).normalized(), d.length() / b.r) * b.mesh.basis
	_size(b)
	if snowy:
		tr.plough(Vector2(from.x, from.z), Vector2(to.x, to.z), minf(0.03 + b.r * 0.16, 0.09))
	b["heard"] = float(b.get("heard", 0.0)) + d.length()
	if b.heard > 0.45:
		b.heard = 0.0
		Sfx.play("snow_thump", to, 0.16 + b.r * 0.5, randf_range(0.75, 0.9) + (MOST - b.r))


## The third one is on: it is a snowman, facing `yaw`.
func _finish(head: Dictionary, yaw: float) -> void:
	head.whole = true
	head.yaw = yaw
	var mid: Dictionary = head.under
	for part in [["Snow_face", head, 0.17, Vector3.ZERO], ["Snow_body", mid, 0.235, Vector3.ZERO], ["Snow_scarf", head, 0.17, Vector3(0, -0.132, 0)]]:
		var n := Hands.clone_item(part[0], true)
		var on: Dictionary = part[1]
		var k: float = on.r / part[2]
		on.body.add_child(n)
		n.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * k), part[3] * k)


func _gone(b: Dictionary) -> void:
	b.body.queue_free()
	balls = balls.filter(func(o): return not is_same(o, b))


# ---------------------------------------------------------------- kept in the yard

func _yard() -> Node3D:
	return _balls._keeper.get_parent().get_node_or_null("Inn") as Node3D


## Stacks only, from the ground up: [[x, y, z, radius, level, yaw, whole], ...], in the inn's space.
func save() -> void:
	var inn := _yard()
	if inn == null:
		return
	var out := []
	for b in balls:
		if b.under != null or _on(b) == null:
			continue
		var o = b
		while o != null:
			var at := inn.to_local(o.body.global_position if o.lift < 0.0 else _top(o.under, o.r))
			if at.length() < 60.0:
				out.append([at.x, at.y, at.z, o.r, _level(o), o.yaw - inn.global_rotation.y, o.whole])
			o = _on(o)
	GameState.g["snowmen"] = out


func _load() -> void:
	var inn := _yard()
	if inn == null or not is_inside_tree():
		return
	var last = null
	for s in GameState.g.get("snowmen", []):
		if not s is Array or s.size() < 7:
			continue
		var b := _make(inn.to_global(Vector3(s[0], s[1], s[2])), clampf(float(s[3]), START, MOST))
		b.under = last if int(s[4]) > 0 else null
		last = b
		if s[6] and b.under != null and b.under.under != null:
			_finish(b, float(s[5]) + inn.global_rotation.y)
