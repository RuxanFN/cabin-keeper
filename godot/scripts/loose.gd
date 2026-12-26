class_name Loose
extends Node
## Things lying loose in or on something that moves: cookies on their plate, pancakes in a stack, vegetables in the basket, crates in the car.
## Each keeps to its own spot (a weak spring), sticks there while the ride is gentle (friction), slides, leans or rolls when it is not,
## and hops when the ride drops away and lands. Spots, not collisions: they all feel the same push, so neighbours keep out of each other.
## `Loose.fill(box, pieces, opts)` once the pieces stand where they rest; it is a child of `box` and works in `box`'s own space.

var give := 0.012      ## how far the loosest slides (m in the box's space)
var grip := 0.7        ## m/s2 of push before anything moves
var spring := 45.0
var damp := 4.5
var roll := false      ## round things roll as far as they slide
var tilt := 0.0        ## rad a piece leans at the end of its slide (a stack)
var flat := false      ## the box rides level or not and gravity counts from the world's up (the car); else from how it is first held
var ranks := []        ## 0..1 for each piece: how loose it is (the top of a stack is 1)
var knock := ""        ## sound of a piece meeting its stop
var pieces: Array[Dictionary] = []
var _was := Transform3D()
var _vel := Vector3.ZERO
var _rest := Vector3.UP   ## the world's up as the box holds it at rest
var _fresh := true
var _quiet := 0.0


static func fill(box: Node3D, what: Array, opts := {}) -> Loose:
	var l := Loose.new()
	for k in opts:
		l.set(k, opts[k])
	for i in what.size():
		var n: Node3D = what[i]
		var b := _bounds(n)
		var rank: float = l.ranks[i] if i < l.ranks.size() else 1.0
		l.pieces.append({"n": n, "home": n.transform, "mid": n.transform * b.get_center(), "long": _long(n, b.size),
			"r": maxf(0.012, minf(b.size.x, minf(b.size.y, b.size.z)) * 0.5 * n.transform.basis.get_scale().x), "rank": rank, "x": Vector2.ZERO, "v": Vector2.ZERO, "y": 0.0, "vy": 0.0})
	box.add_child(l)
	return l


## Which way a long thing (a carrot) lies in the box: it rolls only about its length. ZERO for a round one.
static func _long(n: Node3D, size: Vector3) -> Vector2:
	var k := size.max_axis_index()
	if size[k] < 1.6 * size[(k + 1) % 3] and size[k] < 1.6 * size[(k + 2) % 3]:
		return Vector2.ZERO
	var d: Vector3 = n.transform.basis[k]
	return Vector2(d.x, d.z).normalized()


## What `n` fills, in its own space.
static func _bounds(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m in [n] + n.find_children("*", "MeshInstance3D", true, false):
		if not (m is MeshInstance3D and m.mesh):
			continue
		var x := Transform3D.IDENTITY
		var p: Node = m
		while p != n:
			x = (p as Node3D).transform * x
			p = p.get_parent()
		var b: AABB = x * m.mesh.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


func _process(dt: float) -> void:
	var ride: Array = Liquids.ride(get_parent())
	if ride.is_empty() or dt <= 0.0:
		_fresh = true
		return
	step(ride[0], ride[1], minf(dt, 0.05))


## `xf`: the box in the world, `up`: the world's up as the box is drawn.
func step(xf: Transform3D, up: Vector3, dt: float) -> void:
	var size := xf.basis.get_scale().y
	var b := xf.basis.orthonormalized()
	var n := b.inverse() * up
	if _fresh or xf.origin.distance_to(_was.origin) > 3.0:
		_fresh = false
		_was = xf
		_vel = Vector3.ZERO
		_rest = Vector3.UP if flat else n
	var vel := _vel.lerp((xf.origin - _was.origin) / dt, 1.0 - exp(-dt * 25.0))
	var acc := (b.inverse() * ((vel - _vel) / dt)).limit_length(16.0)
	_vel = vel
	_was = xf
	_quiet -= dt
	var push := -Vector2(acc.x, acc.z) - Vector2(n.x - _rest.x, n.z - _rest.z) * 9.8
	for p in pieces:
		move(p, push, acc.y, dt, size)


func move(p: Dictionary, push: Vector2, lift: float, dt: float, size: float) -> void:
	var most: float = give * p.rank
	if most <= 0.0 or not is_instance_valid(p.n):
		return
	var h := dt / 2.0
	for i in 2:
		var f: Vector2 = push * lerpf(0.75, 1.0, p.rank) - p.x * size * spring
		if p.v.length() < 0.01 and f.length() < grip and p.y <= 0.0:
			p.v = Vector2.ZERO
		else:
			var drag: Vector2 = p.v.normalized() * grip if p.y <= 0.0 else Vector2.ZERO
			var v0: Vector2 = p.v
			p.v += (f - p.v * damp) * h
			p.v = p.v - (drag * h).limit_length(p.v.length())
			if v0.dot(p.v) < 0.0 and f.length() < grip:
				p.v = Vector2.ZERO
		p.x += p.v * h / size
		if p.x.length() > most:   # against its neighbour or the side
			var out: Vector2 = p.x.normalized()
			var hard: float = p.v.dot(out)
			p.x = out * most
			p.v -= out * maxf(hard, 0.0) * 1.3
			if hard > 0.12 and knock != "" and _quiet <= 0.0:
				_quiet = 0.25
				Sfx.play(knock, (get_parent() as Node3D).global_position if not get_viewport().own_world_3d else null, clampf(hard * 0.6, 0.08, 0.4), randf_range(0.9, 1.15))
		p.vy += (-9.8 - lift * 1.1) * h
		p.y += p.vy * h / size
		if p.y <= 0.0:
			p.y = 0.0
			p.vy = -p.vy * 0.25 if p.vy < -0.25 else 0.0
		p.y = minf(p.y, give * p.rank * 0.8)
	show(p)


func show(p: Dictionary) -> void:
	var x: Vector2 = p.x
	var by := Vector3(x.x, p.y, x.y)
	var turn := Basis.IDENTITY
	if roll and p.long != Vector2.ZERO:
		x -= p.long * x.dot(p.long)
	var far := x.length()
	if far > 0.00001:
		turn = Basis(Vector3(x.y, 0, -x.x) / far, far / p.r if roll else tilt * far / give)
	var mid: Vector3 = p.mid
	p.n.transform = Transform3D(turn, mid + by - turn * mid) * (p.home as Transform3D)
