class_name Swing
extends Node
## Hangs its parent (a Node3D whose origin is the hook) as a real pendulum: it lags when the hook moves, goes on when it stops,
## leans in the wind and is knocked by the keeper walking into it, a slammed door or a snowball (`Swing.knock`). In the keeper's
## hands the hook moves as the eye does. `axis` (parent's own space) makes it a board on two chains, which only swings one way.
## StaticBatch leaves a piece with one of these alone (the meta "moves").

const G := 9.8
const FAR := 28.0          ## m from the eye: farther off it hangs still
const STEP := 1.0 / 120.0
const PULL := 24.0         ## m/s2, the hardest a hook may jerk it
const BODY := 0.34         ## m, how wide the keeper is

var length := 0.25         ## m, hook to the middle of its weight
var damp := 0.9            ## per second
var most := 0.6            ## rad it may lean
var air := 0.0             ## how much the wind takes it: 0 indoors
var axis := Vector3.ZERO
var free := 0.0            ## m under the hook where the keeper's shoulder can catch it (0: out of reach)
var with: Array = []       ## Node3Ds elsewhere in the tree that hang from the same hook (the iron pot and the soup in it)
var lean := Vector3.ZERO   ## how far it hangs out of true, world space (the check, the lantern's light)

var _node: Node3D
var _rest: Basis
var _d := Vector3.DOWN     ## where it hangs, world space
var _w := Vector3.ZERO     ## and how fast that turns
var _p := Vector3.INF
var _v := Vector3.ZERO
var _kick := Vector3.ZERO
var _t := randf() * 50.0
var _still := false
var _along: Array = []     ## [node, offset from the hook, turn], world space at rest


## Hang `n` by its origin. `opts` sets any of the vars above.
static func hang(n: Node3D, opts := {}) -> Swing:
	var s := Swing.new()
	s.name = "Swing"
	for k in opts:
		s.set(k, opts[k])
	n.set_meta("moves", true)
	n.add_child(s)
	return s


## Put a hook at `at` (in `n`'s parent's space) and hang `n` from it, where it already is.
static func hook(n: Node3D, at: Vector3, opts := {}) -> Swing:
	var p := Node3D.new()
	p.name = String(n.name) + "Hook"
	n.get_parent().add_child(p)
	p.position = at
	n.reparent(p)
	return hang(p, opts)


## Everything hanging within `reach` of `at` is pushed `v` m/s, less the farther off it is.
static func knock(tree: SceneTree, at: Vector3, v: Vector3, reach: float) -> void:
	for s: Swing in tree.get_nodes_in_group("swings"):
		if s._node.is_inside_tree():
			var far := (s._node.global_position + s._d * s.length).distance_to(at)
			if far < reach:
				s.push(v * (1.0 - far / reach))
	for r: Rocking in tree.get_nodes_in_group("rockers"):   # and a chair on runners
		var seat := (r.get_parent() as Node3D).global_transform * Rocking.SEAT
		if r.is_inside_tree() and seat.distance_to(at) < reach + 0.3:
			r.push(v, at)


func push(v: Vector3) -> void:
	_kick += v
	_still = false


func _ready() -> void:
	add_to_group("swings")
	_node = get_parent()
	_rest = _node.basis
	for w: Node3D in with:
		_along.append([w, w.global_position - _node.global_position, w.global_basis.get_rotation_quaternion()])


func reset() -> void:
	_p = Vector3.INF
	_v = Vector3.ZERO
	_w = Vector3.ZERO
	_kick = Vector3.ZERO
	lean = Vector3.ZERO


func _process(dt: float) -> void:
	if dt <= 0.0 or not _node.is_visible_in_tree():
		_p = Vector3.INF
		return
	var cam := get_tree().root.get_camera_3d()
	if cam == null:
		return
	var eye := cam.get_global_transform_interpolated().orthonormalized()
	var frame := (_node.get_parent() as Node3D).get_global_transform_interpolated() if _node.get_parent() is Node3D else Transform3D.IDENTITY
	var up := Vector3.UP
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var held := _node.get_viewport().own_world_3d
	if held:   # in the hands, drawn in the view's own space (as Liquids has it)
		var turn: Basis = player.hands._look if player and player.hands else Basis.IDENTITY
		up = eye.basis * (turn * Vector3.UP)
		frame = eye * frame
	elif frame.origin.distance_squared_to(eye.origin) > FAR * FAR:
		return
	step(frame, up, minf(dt, 0.05), player if not held else null)


## `frame`: the space the hook is in, `up`: the way it hangs from when nothing pulls.
func step(frame: Transform3D, up: Vector3, dt: float, keeper: Node3D = null) -> void:
	var at := frame * _node.position
	if _p == Vector3.INF or _p.distance_to(at) > 1.5:   # just shown, or carried off through a door
		_p = at
		_v = Vector3.ZERO
		_w = Vector3.ZERO
		_d = -up
	var was := _v
	_v = _v.lerp((at - _p) / dt, 1.0 - exp(-dt * 22.0))
	_p = at
	var pull := ((was - _v) / dt).limit_length(PULL)
	_t += dt
	if air > 0.0:
		var g := 1.0 + 0.5 * sin(_t * 1.7) + 0.35 * sin(_t * 3.9 + 1.0)
		pull += Vector3(Snowfall.wind.x, 0.0, Snowfall.wind.y) * air * g
	if keeper is CharacterBody3D and free > 0.0:
		_bump(keeper, at)
	if _still and pull.length_squared() < 0.0004 and _kick == Vector3.ZERO:
		return
	var turned := frame.basis.orthonormalized()
	_w += _kick / length
	_kick = Vector3.ZERO
	var n := ceili(dt / STEP)
	var h := dt / n
	for i in n:
		_w += (pull - up * G) / length * h
		_w *= exp(-damp * h)
		if axis != Vector3.ZERO:
			var ax := turned * _rest.orthonormalized() * axis
			_w -= ax * _w.dot(ax)
		_w -= _d * _w.dot(_d)
		_d = (_d + _w * h).normalized()
		var a := _d.angle_to(-up)
		if a > most:   # as far as its hook lets it: it stops there, and comes back a little
			var side := (_d + up * _d.dot(up)).normalized()
			_d = -up * cos(most) + side * sin(most)
			_w -= side * maxf(0.0, _w.dot(side)) * 1.2
	lean = _d + up
	_still = lean.length_squared() < 4e-6 and _w.length_squared() < 1e-4
	var q := Basis(Quaternion(-up, _d)) if not _still else Basis.IDENTITY
	_node.basis = turned.inverse() * q * turned * _rest
	for w in _along:   # their size is their own
		w[0].global_position = at + q * w[1]
		w[0].quaternion = (w[0].get_parent() as Node3D).global_basis.get_rotation_quaternion().inverse() * (q.get_rotation_quaternion() * w[2])


## The keeper walks into it: it goes the way they go, and is held off their shoulder.
func _bump(keeper: CharacterBody3D, at: Vector3) -> void:
	var bob := at + _d * length
	var to := bob - keeper.global_position
	if to.y < 0.2 or to.y > 1.85 or at.y - keeper.global_position.y > 1.85 + free:
		return
	to.y = 0.0
	var gap := to.length()
	if gap < BODY:
		var out := to / maxf(gap, 0.01)
		_kick += out * (BODY - gap) * 2.0 + keeper.velocity * Vector3(1, 0, 1) * 0.12
