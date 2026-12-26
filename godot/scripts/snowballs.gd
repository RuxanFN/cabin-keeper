class_name Snowballs
extends Node3D
## Snowballs (2.0), beside the keeper wherever they walk. With empty hands on snow, hold the right mouse button: a mitten scoops
## and packs one and draws back the longer you hold; let go and it flies. It bursts where it lands and leaves a white mark that
## crumbles away. Boughs drop their snow, people start and say something, and some throw one back; Biscuit goes looking for one
## that comes in at the door. Nobody minds: ratings never change. Models: snowball.glb (blender/build_snowball.py).

const MODEL := preload("res://assets/models/snowball.glb")
const PACK := 0.35         ## s to scoop one up
const DRAW := 0.7          ## s after that to the longest throw
const SPEED := Vector2(9.0, 16.0)   ## m/s, a toss and a full throw
const LIFT := 0.07         ## how far above the crosshair it leaves (rad)
const G := 9.8
const DOWN := -0.75        ## rad: looking down farther than this you set it down
const BODY := 0.34         ## m round a person's middle that counts as a hit
const LASTS := {"out": 45.0, "in": 9.0, "body": 5.0}   ## s a mark stays
const MARKS := 24
const WORDS := ["Oh! Right on the hat.", "Ha! You'll pay for that.", "Hey! Snow down my collar!", "Good arm!", "Brr! Was that you?", "I saw that.", "Oh, it's like that, is it?"]
const WORDS_IN := ["Indoors? Ada would laugh.", "It's melting down my neck!", "In here? Really?"]
const GOT_YOU := ["Got you!", "Ha! Even.", "There!"]
const WHOOPS := ["Missed.", "Nearly!"]

var throw_odds := 0.45     ## how many of the people you hit throw one back
var balls: Array = []      ## in the air: {node, v, from (who threw it), t}
var marks: Array = []      ## stuck to things: {node, t, last}
var hold := -1.0           ## s the button has been down, -1: nothing in the mitten
var hit := {}              ## what the last ball did, for the check: {on, at}
var _let_go := false       ## released before it was packed: it goes as soon as it is
var _swing := -1.0         ## s into the throw
var _power := 0.0
var _keeper: CharacterBody3D
var _snow: Array[BoughSnow] = []
var _bursts: Array = []    ## [crumbs, powder] pairs, used in turn
var _n := 0
var brush: BoughBrush     ## the boughs you push through
var roll: RollSnow        ## the balls you roll
var _rng := RandomNumberGenerator.new()
var _meshes := {}


func _init(keeper: CharacterBody3D) -> void:
	_keeper = keeper
	name = "Snowballs"
	top_level = true
	add_to_group("snowballs")


func _ready() -> void:
	_rng.randomize()
	if _meshes.is_empty():
		var stuck := Fx.snow_crumb()   # on a dark wall it must not glow
		stuck.emission = Color(0.12, 0.12, 0.15)
		var src := MODEL.instantiate()
		for mi in src.find_children("*", "MeshInstance3D", true, false):
			var m := (mi.mesh as Mesh).duplicate() as Mesh
			m.surface_set_material(0, stuck if String(mi.name).begins_with("Splat") else _white())
			_meshes[String(mi.name)] = m
		src.free()
	Hands.carried["snowball"] = {"has": func(): return false, "build": _build_held, "name": "Snowball"}   # never in the hotbar: `Hands.extra` holds it
	brush = BoughBrush.new(self)
	add_child(brush)
	roll = RollSnow.new(self)
	add_child(roll)
	for i in 3:
		var c := Fx.crumbs(30, 0.9, 0.018, _white())
		var pm := c.process_material as ParticleProcessMaterial
		pm.spread = 65.0
		pm.initial_velocity_min = 0.8
		pm.initial_velocity_max = 3.2
		var p := Fx.powder(12, 1.1, 0.24)
		pm = p.process_material as ParticleProcessMaterial
		pm.spread = 80.0
		pm.initial_velocity_min = 0.3
		pm.initial_velocity_max = 0.9
		pm.damping_min = 0.8
		pm.damping_max = 1.2
		add_child(c)
		add_child(p)
		_bursts.append([c, p])


## In the air its shaded side is toward you as often as not: lighter than Fx's crumbs, or they are dark specks on the snow.
static func _white() -> StandardMaterial3D:
	var m := Fx.snow_crumb()
	m.emission = Color(0.46, 0.48, 0.58)
	return m


# ---------------------------------------------------------------- the keeper's own

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT):
		return
	if e.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		scoop()
	elif not e.pressed:
		_let_go = hold >= 0.0


## Bends one up out of the snow, if there is a free hand and snow underfoot.
func scoop() -> bool:
	if hold >= 0.0 or _swing >= 0.0 or not _free() or not on_snow():
		return false
	hold = 0.0
	_let_go = false
	_keeper.hands.extra = "snowball"
	Sfx.play("shovel_scrape", null, 0.35, 1.7)
	if not GameState.g.get("snowmanTold"):
		GameState.g["snowmanTold"] = true
		get_tree().call_group("hud", "note", "Look down at the snow and let go to set it down. Walk into it to roll it bigger.")
	return true


func _free() -> bool:
	return not GameState.ui_open and not _keeper.seated and _keeper.can_process() and _keeper.visible and _keeper.hands.held_key_now() in ["", "snowball"] and Hands.cat_in_arms() == null


func on_snow() -> bool:
	var tr := SnowTrails.inst
	var q := PhysicsRayQueryParameters3D.create(_keeper.global_position + Vector3.UP * 0.3, _keeper.global_position + Vector3.DOWN * 0.4)
	q.exclude = [_keeper.get_rid()]
	var under := get_world_3d().direct_space_state.intersect_ray(q)
	if tr and not under.is_empty() and (SnowTrails.is_deep(String(under.collider.name)) or tr.is_snow(under.position)):
		return true
	var porch: Node = _keeper.get_parent().get_node_or_null("Inn/PorchSnow")   # or on what is left on the porch and the path
	if porch:
		var at: Vector3 = porch.to_local(_keeper.global_position)
		return porch.lvl_at(at.x, at.z) > 0.25
	return false


## Lets fly along the crosshair; `power` 0 a toss .. 1 a full throw.
func throw(power: float) -> void:
	var cam: Camera3D = _keeper.cam
	if cam.rotation.x < DOWN and _put():
		return
	var b := cam.global_basis
	var dir := (-b.z).rotated(b.x.normalized(), LIFT)
	var from := cam.global_position + b.x * 0.18 - b.y * 0.1 - b.z * 0.7   # out past the mitten: nearer, it filled the view
	# from the hand to where the crosshair points, not beside it
	dir = (cam.global_position + dir * 12.0 - from).normalized()
	launch(from, dir * lerpf(SPEED.x, SPEED.y, power), _keeper)
	Sfx.play("whoosh", null, 0.4, 1.35)


## Looking down at your feet you set it on the snow, to roll it (RollSnow). False if there is no snow there.
func _put() -> bool:
	var cam: Camera3D = _keeper.cam
	var fwd := (-cam.global_basis.z * Vector3(1, 0, 1)).normalized()
	var at := _keeper.global_position + fwd * 0.75
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.8, at + Vector3.DOWN * 0.8)
	q.exclude = [_keeper.get_rid()]
	var hit_ := get_world_3d().direct_space_state.intersect_ray(q)
	var tr := SnowTrails.inst
	if hit_.is_empty() or tr == null or not (tr.is_snow(hit_.position) or SnowTrails.is_deep(String(hit_.collider.name))):
		return false
	roll.set_down(hit_.position)
	return true


func launch(from: Vector3, v: Vector3, who: Node3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes.Snowball
	add_child(mi)
	mi.global_position = from
	mi.reset_physics_interpolation()
	balls.append({"node": mi, "v": v, "from": who, "t": 0.0})


func _drop_it() -> void:
	hold = -1.0
	_swing = -1.0
	if _keeper.hands.extra == "snowball":
		_keeper.hands.extra = ""


func _build_held(hands: Hands) -> Node3D:
	var g := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.name = "Ball"
	mi.mesh = _meshes.Snowball
	mi.scale = Vector3.ONE * 0.95
	mi.position = Vector3(-0.045, 0.03, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(mi)
	var arm := hands._make_arm({"at": Vector3(0.0, -0.05, 0.07), "dir": Vector3(0.32, -0.35, 1.0), "roll": 3.34, "pose": "flat"}, false)   # an open palm, as under a bowl
	if arm:
		g.add_child(arm)
	return g


func _process(dt: float) -> void:
	if hold >= 0.0 or _swing >= 0.0:
		_hands_step(dt)
	for i in range(marks.size() - 1, -1, -1):
		var m: Dictionary = marks[i]
		if not is_instance_valid(m.node):
			marks.remove_at(i)
			continue
		m.t += dt
		var k := clampf((float(m.last) - float(m.t)) / 2.0, 0.0, 1.0)   # it lets go and crumbles over the last two seconds
		if k < 1.0:
			m.node.transform.basis = (m.basis as Basis) * Basis.from_scale(Vector3(maxf(k, 0.01), maxf(k * k, 0.01), maxf(k, 0.01)))
		if m.t >= m.last:
			m.node.queue_free()
			marks.remove_at(i)


func _hands_step(dt: float) -> void:
	if not _free():
		_drop_it()
		return
	var held: Node3D = _keeper.hands.held
	if _swing >= 0.0:   # forward and down, the ball gone at the top
		_swing += dt
		var k := clampf(_swing / 0.3, 0.0, 1.0)
		if held:
			held.position = _drawn(_power).lerp(Vector3(-0.08, 0.02, -0.16), smoothstep(0.0, 0.4, k)) + Vector3(0, -0.5, 0.0) * smoothstep(0.3, 0.9, k)
			held.rotation.x = lerpf(0.35 * _power, -0.3, smoothstep(0.0, 0.4, k))   # further, and the sleeve's open end swings into view
		if k >= 1.0:
			_drop_it()
		return
	hold += dt
	_power = clampf((hold - PACK) / DRAW, 0.0, 1.0)
	if held:
		held.position = _drawn(_power)
		held.rotation.x = 0.35 * _power
	if _let_go and hold >= PACK:
		hold = -1.0
		_swing = 0.0
		if held:
			held.get_node("Ball").visible = false
		throw(_power)


## Where the mitten is, drawn back this far.
static func _drawn(k: float) -> Vector3:
	return Vector3(0.05, 0.1, 0.06) * k * k * (3.0 - 2.0 * k)


func _exit_tree() -> void:
	Hands.carried.erase("snowball")   # its Callables, left in a static past the end of the game, crashed it on the way out


# ---------------------------------------------------------------- in the air

func _physics_process(dt: float) -> void:
	for i in range(balls.size() - 1, -1, -1):
		var b: Dictionary = balls[i]
		var a: Vector3 = b.node.global_position
		b.v += Vector3.DOWN * G * dt
		b.t += dt
		var to: Vector3 = a + b.v * dt
		Swing.knock(get_tree(), to, b.v * 0.12, 0.35)   # a lantern or a sign it flies into
		if KnockOver.struck(get_tree(), a, to, b.v * 0.22) or Icicles.struck(get_tree(), a, to, b.v):   # a mug goes over, an icicle snaps, and the ball is spent
			_burst(a, -(b.v as Vector3).normalized())
			b.t = 99.0
		if b.t > 6.0 or _meets(b, a, to):
			b.node.queue_free()
			balls.remove_at(i)
		else:
			b.node.global_position = to
			b.node.rotate_object_local(Vector3.RIGHT, dt * 9.0)


## Whatever the ball runs into between `a` and `to`, nearest first.
func _meets(b: Dictionary, a: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, to)
	q.exclude = [_keeper.get_rid()]
	var ray := get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = to if ray.is_empty() else ray.position
	if b.from != _keeper:
		var feet := _keeper.global_position
		if _touches(a, end, feet + Vector3.UP * 0.2, feet + Vector3.UP * 1.6, 0.4):
			_hit_keeper(b)
			return true
	else:
		for p in people():
			var s: float = p.global_basis.get_scale().y
			if _touches(a, end, p.global_position + Vector3.UP * 0.3 * s, p.global_position + Vector3.UP * 1.55 * s, BODY * s):
				_hit_person(p, end if end.distance_to(a) < 0.05 else a.lerp(end, 0.5), b.v)
				return true
	var tree := _crown(a, end)
	if not tree.is_empty():
		_hit_tree(tree, a, b.v)
		return true
	if ray.is_empty():
		return false
	_land(ray, b)
	return true


## Do the flight a..b and the upright line c..d pass within `r`?
static func _touches(a: Vector3, b: Vector3, c: Vector3, d: Vector3, r: float) -> bool:
	var pts := Geometry3D.get_closest_points_between_segments(a, b, c, d)
	return pts[0].distance_to(pts[1]) < r


## Everyone who can be hit: the inn's guests and the town's people (live, and in this scene's sight).
func people() -> Array:
	var out := {}
	for grp in ["guests", "townfolk"]:
		for p in get_tree().get_nodes_in_group(grp):
			if p is Guest and p.is_visible_in_tree() and p.global_position.distance_to(_keeper.global_position) < 40.0:
				out[p] = true
	return out.keys()


# ---------------------------------------------------------------- what it hits

func _burst(at: Vector3, normal: Vector3) -> void:
	var pair: Array = _bursts[_n % _bursts.size()]
	_n += 1
	for p in pair:
		p.global_position = at + normal * 0.03
		(p.process_material as ParticleProcessMaterial).direction = (normal + Vector3.UP * 0.4).normalized()
		p.restart()
		p.emitting = true
	Sfx.play("snow_thump", at, 0.8, _rng.randf_range(1.15, 1.35))


func _mark(on: Node3D, at: Vector3, normal: Vector3, last: float, size := 1.0) -> void:
	if marks.size() >= MARKS:
		if is_instance_valid(marks[0].node):
			marks[0].node.queue_free()
		marks.pop_front()
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes["Splat%d" % (_rng.randi() % 2)]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(mi)
	var side := normal.cross(Vector3.RIGHT if absf(normal.x) < 0.9 else Vector3.UP).normalized()
	var up := Basis(side, normal, side.cross(normal)).rotated(normal, _rng.randf() * TAU)
	mi.global_transform = Transform3D(up.scaled(Vector3.ONE * size * _rng.randf_range(0.85, 1.15)), at)   # on what it hit, so it rides along on a door or a car
	mi.reset_physics_interpolation()
	marks.append({"node": mi, "t": 0.0, "last": last, "basis": mi.transform.basis})


func _land(ray: Dictionary, b: Dictionary) -> void:
	var at: Vector3 = ray.position
	var normal: Vector3 = ray.normal
	hit = {"on": "ground" if normal.y > 0.7 else "wall", "at": at}
	_burst(at, normal)
	var tr := SnowTrails.inst
	if normal.y > 0.7 and tr and (tr.is_snow(at) or SnowTrails.is_deep(String(ray.collider.name))):
		tr.plough(Vector2(at.x, at.z), Vector2(at.x, at.z), 0.05)   # snow on snow: only a dent
	else:
		_mark(ray.collider, at, normal, LASTS["in" if _indoors(at) else "out"])
	if b.from == _keeper:
		_cat(at)
	elif is_instance_valid(b.from) and b.from is Guest and _rng.randf() < 0.5:
		_say(b.from, WHOOPS.pick_random())


func _indoors(at: Vector3) -> bool:
	var inn := _keeper.get_parent().get_node_or_null("Inn") as Node3D
	if inn == null:
		return false
	var p := inn.to_local(at)
	return absf(p.x) < 4.0 and p.z > -3.2 and p.z < 3.0 and p.y < 5.0


## Biscuit keeps to the cabin: she hunts for one that lands inside, and one in the yard brings her to the window.
func _cat(at: Vector3) -> void:
	for c in get_tree().get_nodes_in_group("cat"):
		if c.has_method("snowball"):
			c.snowball(c.get_parent().to_local(at), _indoors(at))


func _hit_person(p: Guest, at: Vector3, v: Vector3) -> void:
	hit = {"on": "person", "at": at}
	var n := -v.normalized()
	_burst(at, n)
	var core := p.global_position
	var out := Vector3(at.x - core.x, 0, at.z - core.z).normalized()
	_mark(p.torso, Vector3(core.x, at.y, core.z) + out * 0.17 * p.global_basis.get_scale().y, out if out != Vector3.ZERO else n, LASTS.body, 0.7)
	if p.get("state") == "asleep":
		return
	var inside := _indoors(core)
	_say(p, (WORDS_IN if inside else WORDS).pick_random())
	if inside or _rng.randf() > throw_odds:
		return
	if p.get("state") == "knocking":   # turned to the door: round to the keeper for the throw, and back to it
		var way := p.global_position.direction_to(_keeper.global_position)
		var door := p.rotation.y
		var parent_yaw: float = p.get_parent().global_rotation.y
		var tw := p.create_tween()
		tw.tween_property(p, "rotation:y", door + wrapf(atan2(way.x, way.z) - parent_yaw - door, -PI, PI), 0.5).set_delay(0.6).set_trans(Tween.TRANS_SINE)
		tw.tween_property(p, "rotation:y", door, 0.6).set_delay(2.2).set_trans(Tween.TRANS_SINE)
	get_tree().create_timer(1.7).timeout.connect(func():
		if is_instance_valid(p) and p.is_inside_tree():
			throw_back(p))


## Someone scoops one up and lobs it at the keeper, not always well.
func throw_back(p: Guest) -> void:
	var from := p.global_position + Vector3.UP * 1.45 * p.global_basis.get_scale().y
	var to := _keeper.global_position + Vector3.UP * 1.2
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	if flat.length() > 18.0 or flat.length() < 0.8:
		return
	from += flat.normalized() * 0.45
	flat = Vector3(to.x - from.x, 0, to.z - from.z)
	var t := maxf(flat.length() / 9.0, 0.25)
	var v := flat / t + Vector3.UP * ((to.y - from.y) / t + 0.5 * G * t)
	var miss := 0.35 * _rng.randf() ** 2
	launch(from, v + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)) * miss * 3.0, p)
	Sfx.play("whoosh", from, 0.5, 1.3)


func _hit_keeper(b: Dictionary) -> void:
	hit = {"on": "keeper", "at": _keeper.global_position}
	var cam: Camera3D = _keeper.cam
	_burst(cam.global_position - cam.global_basis.z * 0.9 - Vector3.UP * 0.3, -(b.v as Vector3).normalized())
	_keeper._step_ease -= 0.07   # a start: the eye dips and comes back
	if is_instance_valid(b.from) and b.from is Guest:
		_say(b.from, GOT_YOU.pick_random())


## The town's people have their own way of being startled (TownLife.snowballed); a guest just says it.
func _say(p: Guest, text: String) -> void:
	for life in get_tree().get_nodes_in_group("townfolk_life"):
		if life.snowballed(p, _keeper.global_position, text):
			return
	if p.mgr:
		p.say(text)


## The first pine whose boughs the flight a..b goes into: {foot, tall}. Boughs have no colliders, so each is a cone. One thrown
## from under a pine is already past its boughs, and flies out.
func _crown(a: Vector3, b: Vector3) -> Dictionary:
	for t in _pines():
		if _in_boughs(t, b) and not _in_boughs(t, a):
			return t
	return {}


static func _in_boughs(t: Dictionary, p: Vector3) -> bool:
	var k: float = (p.y - t.foot.y) / float(t.tall)
	return k > 0.18 and k < 0.97 and Vector2(p.x - t.foot.x, p.z - t.foot.z).length() < float(t.wide) * 0.9 * (1.0 - k)


var _woods: Array = []
var _woods_at := Vector3.INF
## The pines within a throw of the keeper, looked up again once they have moved on.
func _pines() -> Array:
	var here := _keeper.global_position
	if _woods_at.distance_to(here) > 4.0:
		_woods_at = here
		_woods = []
		for f in get_tree().get_nodes_in_group("woods"):
			for t in f.crowns():
				if here.distance_to(t.foot) < 34.0:
					_woods.append(t)
	return _woods.filter(func(t): return not t.has("up") or t.up.call())


func _hit_tree(t: Dictionary, at: Vector3, v: Vector3) -> void:
	hit = {"on": "tree", "at": at}
	_burst(at, -v.normalized())
	brush.knock(at, 5.0)
	loosen(t, at, v * 0.06, 16)
	Sfx.play("snow_thump", at, 1.0, _rng.randf_range(0.7, 0.8))


## The snow on the boughs round `at` slides off, and off those below a moment later.
func loosen(t: Dictionary, at: Vector3, v: Vector3, n: int) -> void:
	if _snow.is_empty():
		for i in 2:
			var s := BoughSnow.new()
			s.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF   # it moves every frame, like Felling
			add_child(s)
			_snow.append(s)
	_snow.push_back(_snow.pop_front())   # two in turn, so a second tree does not move the first one's snow
	var s: BoughSnow = _snow[0]
	s.global_position = t.foot   # its ground is y 0
	var p: Vector3 = at - t.foot
	s.drop(p, n, Vector3(0.45, 0.25, 0.45), v, 0.95)
	for i in 2:   # and the boughs below, a moment later
		get_tree().create_timer(0.16 + 0.17 * i).timeout.connect(func():
			var q := p * Vector3(1.0 + 0.12 * i, 0.72 - 0.24 * i, 1.0 + 0.12 * i)
			s.drop(q, n / 2 + 1, Vector3(0.5, 0.2, 0.5), Vector3.ZERO, 0.75))
